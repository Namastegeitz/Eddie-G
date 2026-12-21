class_name DebugStoreProvider
extends StoreProvider
## Fake purchases for testing the flow without a billing library: shows a
## "TEST PURCHASE" card, then succeeds. Works in debug builds and in test
## mode (Settings > Test mode), where the grant lands in the practice save.

var host: Node
var owned: Array = []


func provider_name() -> String:
	return "debug"


func ready() -> bool:
	return OS.is_debug_build() or Save.test_mode()


func purchase(product_id: String, done: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.9)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var p: Dictionary = host.call("product", product_id) if host and host.has_method("product") else {}
	var what := product_id
	match String(p.get("type", "")):
		"craft":
			what = String(Catalog.saucer(String(p.grant)).name)
		"bundle":
			what = "Premium Fleet (all 4 premium craft)"
		"credits":
			what = "%s Race Credits" % UiKit.num(int(p.grant))
		"entitlement":
			what = "Remove ads"
	var l := UiKit.label("TEST PURCHASE\n%s  ·  %s\nNo money is charged" % [what, String(p.get("price", ""))], 44, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(l)
	host.get_tree().root.add_child(layer)
	host.get_tree().create_timer(1.2, true, false, true).timeout.connect(func() -> void:
		layer.queue_free()
		owned.append(product_id)
		done.call(true))


func owned_products(done: Callable) -> void:
	done.call(owned.duplicate())
