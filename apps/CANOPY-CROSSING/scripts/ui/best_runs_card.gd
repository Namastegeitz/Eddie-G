class_name BestRunsCard
extends Control
## The personal leaderboard: this player's best Endless Challenge runs, in
## one jungle or across all of them. Opened from the results card, World's
## Endless page and Home. Data: Leaderboard (in the player's own save).

signal done

var map_id := ""            # "" = all jungles
var highlight := ""         # an entry id to mark (the run just finished)
var _list: VBoxContainer
var _tabs := {}


static func make(m := "", mark := "") -> BestRunsCard:
	var c := BestRunsCard.new()
	c.map_id = m
	c.highlight = mark
	c.name = "BestRunsCard"
	return c


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(UI.PANEL, 30, 26)
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 30, 4, UI.GOLD.darkened(0.1), 26))
	center.add_child(panel)
	var box := UI.vbox(12)
	panel.add_child(box)
	var who := Accounts.active_name() if RemoteConfig.enabled("player_accounts") and Accounts.count() > 1 else ""
	box.add_child(UI.label("%s best runs" % (who + "'s" if who != "" else "Your"), 40, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.label("Endless Challenge: how far can you go?", 22, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	var tabs := UI.hbox(10)
	for t in [[map_id if map_id != "" else _last_map(), String(Content.map(map_id if map_id != "" else _last_map()).get("name", "This jungle"))], ["", "All jungles"]]:
		var key := String(t[0])
		var b := UI.button(String(t[1]), func(): _show(key), UI.PANEL_2, 22, 64)
		b.name = "Tab_" + (key if key != "" else "all")
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs[key] = b
		tabs.add_child(b)
	box.add_child(tabs)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 620)
	_list = UI.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	box.add_child(sc)
	box.add_child(UI.wrap_label("Your runs stay on this device. Runs that used a revive or power-ups say so.", 19, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var close := UI.button("Close", func(): _close(), UI.PANEL_2, 26, 76)
	close.name = "CloseBestRuns"
	box.add_child(close)
	_show(map_id)


func _last_map() -> String:
	var m := String(Save.data.get("selected_map", ""))
	return m if Content.maps.has(m) else String(Content.playable_maps()[0])


func _show(m: String) -> void:
	map_id = m
	for k in _tabs:
		UI.paint(_tabs[k], UI.GOLD if k == m else UI.PANEL_2)
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	var rows := Leaderboard.top(m, 10)
	if rows.is_empty():
		var empty := UI.wrap_label("No Endless runs here yet. Run as far as you can: your best runs show up here for you to beat.", 24, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		empty.name = "NoRuns"
		_list.add_child(empty)
		return
	for i in rows.size():
		_list.add_child(_row(i + 1, rows[i]))


func _row(rank: int, e: Dictionary) -> Control:
	var mine := highlight != "" and String(e.get("id", "")) == highlight
	var p := UI.panel(Color("2a4a1e") if mine else UI.PANEL_2, 18, 12)
	p.name = "Run_%d" % rank
	if mine:
		p.add_theme_stylebox_override("panel", UI.box(Color("2a4a1e"), 18, 3, UI.GOLD, 12))
	var h := UI.hbox(14)
	p.add_child(h)
	var rk := UI.label("#%d" % rank, 34, UI.GOLD if rank == 1 else UI.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	rk.custom_minimum_size = Vector2(70, 0)
	h.add_child(rk)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.label("%d rows  ·  %s pts" % [int(e.rows), _num(int(e.get("score", 0)))], 30, UI.TEXT, true))
	var bits := []
	if map_id == "":
		bits.append(String(Content.map(String(e.get("map", ""))).get("name", e.get("map", ""))))
	var a := Content.animal(String(e.get("animal", "")))
	if not a.is_empty():
		bits.append(String(a.get("name", "")))
	bits.append(_date(int(e.get("at", 0))))
	var helped := []
	if int(e.get("revives", 0)) > 0:
		helped.append("%d revive%s" % [int(e.revives), "" if int(e.revives) == 1 else "s"])
	if not Array(e.get("items", [])).is_empty():
		helped.append("power-ups")
	if not helped.is_empty():
		bits.append("with " + " and ".join(helped))
	var d := UI.label("  ·  ".join(bits), 20, UI.MUTED)
	d.clip_text = true
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(d)
	h.add_child(v)
	if mine:
		var nb := UI.label("This run", 20, UI.GOLD, true)
		nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nb)
	return p


static func _date(at: int) -> String:
	if at <= 0:
		return "earlier"
	var d := Time.get_date_dict_from_unix_time(at)
	return "%d %s %d" % [int(d.day), ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][int(d.month) - 1], int(d.year)]


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func _close() -> void:
	done.emit()
	queue_free()


func _gui_input(_event: InputEvent) -> void:
	accept_event()
