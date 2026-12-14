extends BillingBackend
## Google Play Billing through the official GodotGooglePlayBilling plugin
## (addons/GodotGooglePlayBilling, v3.3.0: Play Billing Library 9.1). Used by
## the Google Play build (feature tag "play") when the plugin's Android
## singleton is present; see autoload/store.gd.
##
## Rules it follows (developer.android.com/google/play/billing/integrate):
## - prices come from Play (in the player's currency), never from the catalog;
## - an item is granted only when its purchase state is PURCHASED (a pending
##   payment, e.g. cash at a shop, is granted when it completes);
## - one-time items are acknowledged after granting, consumables (Amber) are
##   consumed first and granted when Play confirms the consume, so a purchase
##   is never granted twice and never refunded for want of an acknowledgement;
## - purchases are re-checked on start-up and when the game comes back to the
##   front, which finishes anything interrupted and restores one-time items
##   after a reinstall.
## The Expedition Pass is a one-time product per season on Play:
## "expedition_pass.<season pass id>" (a one-time item can't be bought twice).

const PURCHASED := 1
const PENDING := 2

var _client: Node = null           # BillingClient (from the plugin)
var _products: Array = []
var _prices := {}                  # local id -> formatted price
var _offered := {}                 # local id -> true once Play returned its details
var _consuming := {}               # purchase token -> local id
var _acknowledging := {}           # purchase token -> local id
var _granted_tokens := {}          # tokens already granted this session
var _user_restore := false
var _connected := false
var _details_loaded := false   # Google Play has answered which products are on sale


func _init() -> void:
	name_label = "google_play"


func available() -> bool:
	return _client != null and _connected


func loading() -> bool:
	return available() and not _details_loaded


func _ready() -> void:
	if not Engine.has_singleton("GodotGooglePlayBilling"):
		return
	# BillingClient is the plugin's class (addons/GodotGooglePlayBilling);
	# loaded by path so this script still compiles where the addon is absent
	_client = load("res://addons/GodotGooglePlayBilling/BillingClient.gd").new()
	add_child(_client)
	_client.connected.connect(_on_connected)
	_client.disconnected.connect(_on_disconnected)
	_client.connect_error.connect(_on_connect_error)
	_client.query_product_details_response.connect(_on_details)
	_client.query_purchases_response.connect(_on_query_purchases)
	_client.on_purchase_updated.connect(_on_purchase_updated)
	_client.consume_purchase_response.connect(_on_consumed)
	_client.acknowledge_purchase_response.connect(_on_acknowledged)
	_client.start_connection()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_on_resume()


func init_catalog(products: Array) -> void:
	_products = products


## The product id on Google Play for a catalog product.
func store_id(product: Dictionary) -> String:
	var gid := String(product.get("store_ids", {}).get("google", product.get("id", "")))
	if String(product.get("type", "")) == "season":
		var pass_id := String(Progress.current_season().get("pass", ""))
		if pass_id != "":
			gid += "." + pass_id
	return gid


## The catalog id for a Google Play product id, or "" when it isn't one of
## ours (or is a past season's pass).
func local_id(gid: String) -> String:
	for p in _products:
		if store_id(p) == gid:
			return String(p.id)
	return ""


func _on_connected() -> void:
	_connected = true
	var ids := PackedStringArray()
	for p in _products:
		ids.append(store_id(p))
	_client.query_product_details(ids, 0)   # BillingClient.ProductType.INAPP
	_client.query_purchases(0)


func _on_disconnected() -> void:
	_connected = false


func _on_connect_error(code: int, message: String) -> void:
	_connected = false
	push_warning("Google Play Billing: can't connect (%d) %s" % [code, message])


## Back in the front (after paying in another app, say): look again.
func _on_resume() -> void:
	if _client == null:
		return
	if _connected:
		_client.query_purchases(0)
	else:
		_client.start_connection()


func _on_details(response: Dictionary) -> void:
	if int(response.get("response_code", -1)) != 0:
		push_warning("Google Play Billing: product details failed: %s" % String(response.get("debug_message", "")))
		return
	for d in response.get("product_details", []):
		var id := local_id(String(d.get("product_id", "")))
		if id == "":
			continue
		_offered[id] = true
		var offers = d.get("one_time_purchase_offer_details_list", null)
		if offers is Array and not offers.is_empty():
			_prices[id] = String(offers[0].get("formatted_price", ""))
	_details_loaded = true
	prices_ready.emit(_prices)


func purchase(product: Dictionary) -> void:
	var id := String(product.get("id", ""))
	if not available():
		failed.emit(id, "Google Play isn't reachable right now. Check your connection and try again.")
		if _client:
			_client.start_connection()
		return
	if not _offered.has(id):
		failed.emit(id, "This item isn't on sale right now. Please try again later.")
		return
	var result: Dictionary = _client.purchase(store_id(product))
	var code := int(result.get("response_code", 0))
	if code != 0:
		failed.emit(id, _message(code, String(result.get("debug_message", ""))))


func _on_purchase_updated(response: Dictionary) -> void:
	var code := int(response.get("response_code", -1))
	if code != 0:
		if code == 7:
			# already owned: it was paid for before, so bring it back
			restore()
		failed.emit("", _message(code, String(response.get("debug_message", ""))))
		return
	for pu in response.get("purchases", []):
		_handle(pu, true)


## One purchase from Play: grant it, then consume or acknowledge it.
func _handle(pu: Dictionary, fresh: bool) -> void:
	var token := String(pu.get("purchase_token", ""))
	for gid in pu.get("product_ids", []):
		var id := local_id(String(gid))
		if id == "":
			continue
		var state := int(pu.get("purchase_state", 0))
		if state == PENDING:
			if fresh:
				failed.emit(id, "Your payment is pending. The item arrives as soon as it goes through.")
			continue
		if state != PURCHASED:
			continue
		var prod: Dictionary = Content.product(id)
		if String(prod.get("type", "")) == "consumable":
			if not _consuming.has(token):
				_consuming[token] = id
				_client.consume_purchase(token)
			continue
		if not Store.owns_product(id) and not _granted_tokens.has(token):
			_granted_tokens[token] = true
			purchased.emit(id, token)
		if not bool(pu.get("is_acknowledged", false)) and not _acknowledging.has(token):
			_acknowledging[token] = id
			_client.acknowledge_purchase(token)


func _on_consumed(response: Dictionary) -> void:
	var token := String(response.get("token", ""))
	var id := String(_consuming.get(token, ""))
	_consuming.erase(token)
	if id == "" or int(response.get("response_code", -1)) != 0:
		return   # still unconsumed: found and finished by the next purchase check
	if not _granted_tokens.has(token):
		_granted_tokens[token] = true
		purchased.emit(id, token)


func _on_acknowledged(response: Dictionary) -> void:
	_acknowledging.erase(String(response.get("token", "")))


func restore() -> void:
	if not available():
		restored.emit([])
		if _client:
			_client.start_connection()
		return
	_user_restore = true
	_client.query_purchases(0)


func _on_query_purchases(response: Dictionary) -> void:
	var user := _user_restore
	_user_restore = false
	if int(response.get("response_code", -1)) != 0:
		if user:
			restored.emit([])
		return
	var owned := []
	for pu in response.get("purchases", []):
		if int(pu.get("purchase_state", 0)) != PURCHASED:
			continue
		var unfinished := not bool(pu.get("is_acknowledged", false))
		for gid in pu.get("product_ids", []):
			var id := local_id(String(gid))
			if id == "":
				continue
			var prod: Dictionary = Content.product(id)
			if String(prod.get("type", "")) == "consumable" or unfinished:
				_handle(pu, false)
			elif not Store.owns_product(id) or user:
				owned.append(id)
	# silent at start-up unless something actually comes back (a reinstall)
	if user or not owned.is_empty():
		restored.emit(owned)


func localized_price(product_id: String) -> String:
	return String(_prices.get(product_id, ""))


func _message(code: int, debug: String) -> String:
	match code:
		1:
			return "Purchase cancelled."
		2, 12, -1, -3:
			return "Google Play isn't reachable right now. Check your connection and try again."
		3:
			return "Purchases aren't available on this device or account."
		4:
			return "This item isn't on sale right now."
		7:
			return "You already own this. Restoring it now."
		_:
			return "Google Play couldn't finish the purchase (%d). %s" % [code, debug]
