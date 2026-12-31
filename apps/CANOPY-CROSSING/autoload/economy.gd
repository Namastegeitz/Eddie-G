extends Node
## Four balances, two of them currencies:
##   Gold     - earned by playing (level clears, distance) and by trading
##              trail pickups; buys animals, early jungles and levels, looks,
##              power-ups and skill upgrades.
##   Diamonds - premium: bought with real money in the store (or a few as
##              gifts); trade for Gold or spend directly on looks and extras.
##   Berries  - everything you pick up on the trail (berries, figs, mangoes,
##              beetles...) by its value; trade 20 Berries for 10 Gold.
##   Amber    - rare trail drops; trade 1 Amber for 25 Gold.
## Prices, trades and run pay live in content/store/catalog.json; this script
## only applies them. Balances never go below zero and nothing is charged
## unless the whole price is there.

signal currency_changed
signal unlocked(kind: String, id: String)

const CURRENCIES := ["gold", "diamonds", "berries", "amber"]
const NAMES := {"gold": "Gold", "diamonds": "Diamonds", "berries": "Berries", "amber": "Amber"}


func gold() -> int:
	return int(Save.data.get("gold", 0))


func diamonds() -> int:
	return int(Save.data.get("diamonds", 0))


func berries() -> int:
	return int(Save.data.get("berries", 0))


func amber() -> int:
	return int(Save.data.get("amber", 0))


func balance(currency: String) -> int:
	return int(Save.data.get(currency, 0)) if currency in CURRENCIES else 0


## "120 Gold", "1 Diamond".
static func label(amount: int, currency: String) -> String:
	var n: String = NAMES.get(currency, currency)
	if amount == 1 and n.ends_with("s"):
		n = n.trim_suffix("s") if currency != "berries" else "Berry"
	return "%d %s" % [amount, n]


func add(currency: String, amount: int, reason := "") -> void:
	if amount == 0 or not currency in CURRENCIES:
		return
	Save.data[currency] = maxi(0, int(Save.data.get(currency, 0)) + amount)
	Save.mark()
	Analytics.event("currency", {"currency": currency, "amount": amount, "reason": reason})
	currency_changed.emit()


func can_afford(price: Dictionary) -> bool:
	if price.is_empty():
		return false
	for c in price:
		if not String(c) in CURRENCIES or int(price[c]) < 0 or balance(String(c)) < int(price[c]):
			return false
	return true


func spend(price: Dictionary, reason := "") -> bool:
	if not can_afford(price):
		return false
	for c in price:
		add(String(c), -int(price[c]), reason)
	return true


## Pick one currency out of a {"gold": a, "diamonds": b} price.
func price_in(price: Dictionary, currency: String) -> Dictionary:
	if price.has(currency):
		return {currency: int(price[currency])}
	return {}


# ------------------------------------------------------------------ animals

## How an animal can be unlocked: {"kind": "owned"|"free"|"gold"|"diamonds"|"pack",
## "price": {...} (the main price), "alt": {...} (the other currency, if any),
## "product": id (pack animals), "discount": f}.
func animal_offer(id: String) -> Dictionary:
	var a := Content.animal(id)
	if a.is_empty():
		return {}
	if Save.owns_animal(id):
		return {"kind": "owned"}
	var u: Dictionary = a.get("unlock", {})
	var discount := Store.animal_discount(id)
	match String(u.get("type", "")):
		"free":
			return {"kind": "free", "price": {}}
		"gold":
			return {"kind": "gold", "price": {"gold": _disc(int(u.price), discount)}, "alt": {}, "discount": discount}
		"diamonds":
			return {"kind": "diamonds", "price": {"diamonds": _disc(int(u.price), discount)},
				"alt": {"gold": _disc(int(u.get("gold", 0)), discount)} if u.has("gold") else {}, "discount": discount}
		"pack":
			var prod := Store.pack_product_for_animal(id)
			return {"kind": "pack", "price": {"gold": _disc(int(u.get("gold", 1500)), discount)},
				"alt": {"diamonds": _disc(int(u.get("diamonds", 150)), discount)}, "product": prod, "discount": discount}
	return {}


func _disc(price: int, discount: float) -> int:
	return int(roundf(price * (1.0 - discount)))


## Unlock with the main price, or with `currency` when given ("gold" or
## "diamonds", whichever of price/alt has it).
func unlock_animal(id: String, currency := "") -> bool:
	var offer := animal_offer(id)
	if offer.is_empty() or offer.kind == "owned":
		return false
	if offer.kind != "free":
		var price: Dictionary = offer.price
		if currency != "" and not price.has(currency):
			price = offer.get("alt", {})
		if currency != "" and not price.has(currency):
			return false
		if not spend(price, "unlock_" + id):
			return false
	give_animal(id, "currency")
	return true


func give_animal(id: String, source: String) -> void:
	if Save.owns_animal(id) or not Content.animals.has(id):
		return
	Save.data.owned_animals.append(id)
	Save.mark()
	Analytics.event("unlock", {"kind": "animal", "id": id, "source": source})
	Analytics.funnel("first_unlock", {"id": id})
	unlocked.emit("animal", id)


func give_map(id: String, source: String) -> void:
	if Save.owns_map(id) or not Content.maps.has(id):
		return
	Save.data.owned_maps.append(id)
	Save.mark()
	Analytics.event("unlock", {"kind": "map", "id": id, "source": source})
	unlocked.emit("map", id)


func give_cosmetic(id: String, source: String) -> void:
	if id in Save.data.owned_cosmetics:
		return
	Save.data.owned_cosmetics.append(id)
	Save.mark()
	Analytics.event("unlock", {"kind": "cosmetic", "id": id, "source": source})
	unlocked.emit("cosmetic", id)


func give_item(id: String, count: int, source: String) -> void:
	Save.data.inventory[id] = Save.item_count(id) + count
	Save.mark()
	Analytics.event("item", {"id": id, "count": count, "source": source})
	currency_changed.emit()


func use_item(id: String) -> bool:
	if Save.item_count(id) <= 0:
		return false
	Save.data.inventory[id] = Save.item_count(id) - 1
	Save.mark()
	Analytics.event("item_used", {"id": id})
	currency_changed.emit()
	return true


## Apply one reward dict ({"gold": n} / {"diamonds": n} / {"berries": n} /
## {"amber": n} / {"item": id, "count": n} / {"animal": id} / {"cosmetic": id}).
func give_reward(r: Dictionary, source: String) -> void:
	for cur in CURRENCIES:
		if r.has(cur):
			add(cur, int(r[cur]), source)
	if r.has("item"):
		give_item(String(r.item), int(r.get("count", 1)), source)
	if r.has("animal"):
		give_animal(String(r.animal), source)
	if r.has("cosmetic"):
		give_cosmetic(String(r.cosmetic), source)


# ------------------------------------------------------------------ shop items

func buy_consumable(id: String, currency: String) -> bool:
	var c := Content.consumable(id)
	if c.is_empty():
		return false
	var price := price_in(Store.consumable_price(id), currency)
	if price.is_empty() or not spend(price, "buy_" + id):
		return false
	if id == "gold_doubler":
		var now := int(Time.get_unix_time_from_system())
		Save.data.gold_doubler_until = maxi(now, int(Save.data.get("gold_doubler_until", 0))) + int(c.get("duration_h", 24)) * 3600
		Save.mark()
	else:
		give_item(id, 1, "shop")
	return true


## Buy a look with Gold or Diamonds. Never twice.
func buy_cosmetic(id: String, currency := "") -> bool:
	var c := Content.cosmetic(id)
	if c.is_empty() or id in Save.data.owned_cosmetics:
		return false
	var price := Store.cosmetic_price(id)
	if currency != "":
		price = price_in(price, currency)
	elif price.size() > 1:
		price = price_in(price, "gold") if can_afford(price_in(price, "gold")) else price_in(price, "diamonds")
	if not spend(price, "cosmetic_" + id):
		return false
	give_cosmetic(id, "shop")
	return true


## The look an animal wears: its equipped skin only if this player owns it
## ("" = the default look), so a skin is never shown without being bought.
func worn_skin(animal_id: String) -> String:
	var sid := String(Save.data.get("equipped_skin", {}).get(animal_id, ""))
	if sid == "":
		return ""
	for c in Content.catalog.get("cosmetics", []):
		if c.get("type") == "skin" and String(c.get("animal", "")) == animal_id and String(c.get("skin", "")) == sid:
			return sid if String(c.id) in Save.data.get("owned_cosmetics", []) else ""
	return ""


# ------------------------------------------------------------------ trading

## Trading Post: trail pickups for Gold, one lot of content "trading".
func trade(index: int) -> bool:
	var lots: Array = Content.catalog.get("trading", [])
	if index < 0 or index >= lots.size():
		return false
	var lot: Dictionary = lots[index]
	var give := {}
	for k in lot:
		if k != "gold":
			give[k] = int(lot[k])
	if not spend(give, "trade"):
		return false
	add("gold", int(lot.gold), "trade")
	return true


## What trading every full lot would pay: {"gold", "berries", "amber"} used.
## Bigger lots first (they pay a bonus); fewer Berries than the smallest lot
## stay in the jar.
func trade_value(b := -1, a := -1) -> Dictionary:
	var have := {"berries": berries() if b < 0 else b, "amber": amber() if a < 0 else a}
	var out := {"gold": 0, "berries": 0, "amber": 0}
	for cur in ["berries", "amber"]:
		var lots: Array = []
		for lot in Content.catalog.get("trading", []):
			if lot.has(cur):
				lots.append(lot)
		lots.sort_custom(func(x, y): return int(x[cur]) > int(y[cur]))
		var left := int(have[cur])
		for lot in lots:
			var n := left / int(lot[cur])
			if n > 0:
				out.gold += n * int(lot.gold)
				out[cur] += n * int(lot[cur])
				left -= n * int(lot[cur])
	return out


func trade_all() -> int:
	var v := trade_value()
	if int(v.gold) <= 0:
		return 0
	if not spend(_nonzero({"berries": int(v.berries), "amber": int(v.amber)}), "trade_all"):
		return 0
	add("gold", int(v.gold), "trade_all")
	return int(v.gold)


func _nonzero(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		if int(d[k]) > 0:
			out[k] = d[k]
	return out


## The jar on Home and the results card: Berries toward the next lot.
func jar() -> Dictionary:
	var lots: Array = Content.catalog.get("trading", [])
	var need := 0
	var pays := 0
	for lot in lots:
		if lot.has("berries") and (need == 0 or int(lot.berries) < need):
			need = int(lot.berries)
			pays = int(lot.gold)
	need = maxi(1, need)
	return {"have": berries() % need, "need": need, "pays": pays, "ready": int(trade_value().gold)}


## Diamonds for Gold, one pack of content "exchange".
func exchange(index: int) -> bool:
	var ex: Array = Content.catalog.get("exchange", [])
	if index < 0 or index >= ex.size():
		return false
	var e: Dictionary = ex[index]
	if not spend({"diamonds": int(e.diamonds)}, "exchange"):
		return false
	add("gold", int(e.gold), "exchange")
	return true


# ------------------------------------------------------------------ early unlocks

func unlock_price(kind: String) -> Dictionary:
	return Content.catalog.get("early_unlock", {}).get(kind, {}).duplicate()


## The one level that can be opened early in a jungle: the first locked one
## (levels still open in order). -1 when every level is open.
func next_buyable_level(map_id: String) -> int:
	if not Save.owns_map(map_id) or not RemoteConfig.enabled("early_unlocks"):
		return -1
	var n: int = Content.map(map_id).get("stages", []).size()
	for i in n:
		if not Progress.stage_unlocked(map_id, i):
			return i
	return -1


func buy_level(map_id: String, index: int, currency: String) -> bool:
	if index < 0 or index != next_buyable_level(map_id):
		return false
	if not spend(price_in(unlock_price("level"), currency), "level_%s_%d" % [map_id, index]):
		return false
	var mp := Save.map_progress(map_id)
	mp["bought"] = maxi(int(mp.get("bought", 0)), index)
	Save.mark()
	Analytics.event("unlock", {"kind": "level", "id": "%s:%d" % [map_id, index], "source": currency})
	unlocked.emit("level", "%s:%d" % [map_id, index])
	return true


func can_buy_jungle(map_id: String) -> bool:
	var m := Content.map(map_id)
	return not m.is_empty() and not Save.owns_map(map_id) and m.get("status", "available") == "available" \
		and RemoteConfig.enabled("early_unlocks")


func buy_jungle(map_id: String, currency: String) -> bool:
	if not can_buy_jungle(map_id):
		return false
	if not spend(price_in(unlock_price("jungle"), currency), "jungle_" + map_id):
		return false
	give_map(map_id, "early_" + currency)
	return true


# ------------------------------------------------------------------ runs

func gold_multiplier() -> float:
	var m := 1.0
	if Store.is_weekend():
		m *= float(Content.live_ops.get("weekend", {}).get("gold_multiplier", 2.0))
	if int(Save.data.get("gold_doubler_until", 0)) > int(Time.get_unix_time_from_system()):
		m *= 2.0
	return m


## Gold for a finished run (not yet added). A level's first clear pays in
## full; replays, endless and daily runs share a daily allowance, past which
## they pay a quarter, so one easy level can't be farmed.
##   {"clear", "distance", "mult", "first", "paid", "reduced", "allowance", "used"}
func run_gold(rows: int, won: bool, first_clear: bool, mode: String) -> Dictionary:
	var cfg: Dictionary = Content.catalog.get("run_gold", {})
	var out := {"clear": 0, "distance": 0, "mult": 1.0, "first": first_clear, "paid": 0, "reduced": 0,
		"allowance": int(cfg.get("replay_allowance", 250)), "used": 0}
	if mode == "tutorial":
		return out
	if won and mode == "journey":
		out.clear = int(cfg.get("first_clear", 20)) if first_clear else int(cfg.get("replay_clear", 5))
	out.distance = maxi(0, rows) / maxi(1, int(cfg.get("rows_per_gold", 10)))
	out.mult = gold_multiplier()
	var full := 0
	var shared := 0
	if first_clear:
		full = int(roundf((out.clear + out.distance) * out.mult))
	else:
		shared = int(roundf((out.clear + out.distance) * out.mult))
	var gd: Dictionary = Save.data.get("gold_day", {})
	if int(gd.get("day", -1)) != Progress.today():
		gd = {"day": Progress.today(), "replay": 0}
	var left := maxi(0, out.allowance - int(gd.replay))
	var pay := mini(shared, left) + int(roundf(maxi(0, shared - left) * float(cfg.get("over_allowance", 0.25))))
	out.reduced = shared - pay
	out.paid = full + pay
	gd.replay = int(gd.replay) + shared
	out.used = mini(int(gd.replay), out.allowance)
	Save.data.gold_day = gd
	return out


## Today's replay Gold so far, for the "Today: 120 / 250" line.
func allowance_today() -> Dictionary:
	var gd: Dictionary = Save.data.get("gold_day", {})
	var cap := int(Content.catalog.get("run_gold", {}).get("replay_allowance", 250))
	var used := int(gd.get("replay", 0)) if int(gd.get("day", -1)) == Progress.today() else 0
	return {"used": mini(used, cap), "cap": cap}
