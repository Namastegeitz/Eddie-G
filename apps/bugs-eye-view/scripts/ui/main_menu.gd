extends Node3D
## Title screen: a bug-scale kitchen diorama (HomeDiorama) with the last
## bug you played alive on a giant crumb, the menu over a soft scrim, and a
## trophy shelf showing off the rarest treasures you've found.

const SHELF_SLOTS := 7
const WORDMARK := "res://assets/ui/wordmark.png"

## The set (kept for tests and the trophy shelf; it no longer spins).
var _pivot: Node3D
var _ui: Control
var diorama: HomeDiorama
var _scrim: TextureRect
var _scrim_top: TextureRect
var _title_box: VBoxContainer
var _wordmark: TextureRect
var _menu_scroll: ScrollContainer
var _menu: VBoxContainer
var _tagline: Label
## The treasures on the trophy shelf (they turn slowly).
var shelf_items: Array[Node3D] = []


func _ready() -> void:
	_build_backdrop()
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	UIKit.setup_root(_ui)
	layer.add_child(_ui)
	# A gradient behind the menu only (the set stays bright around it).
	_scrim = TextureRect.new()
	_scrim.name = "Scrim"
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ui.add_child(_scrim)
	_scrim_top = TextureRect.new()
	_scrim_top.name = "ScrimTop"
	_scrim_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim_top.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim_top.texture = _gradient(true, true)
	_ui.add_child(_scrim_top)
	_title_box = UIKit.vbox(6)
	_title_box.name = "TitleBox"
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_title_box)
	if ResourceLoader.exists(WORDMARK):
		_wordmark = TextureRect.new()
		_wordmark.name = "Wordmark"
		_wordmark.texture = load(WORDMARK)
		_wordmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_wordmark.tooltip_text = "Bug's-Eye View"
		if "accessibility_name" in _wordmark:
			_wordmark.set("accessibility_name", "Bug's-Eye View")
		_title_box.add_child(_wordmark)
	else:
		_title_box.add_child(UIKit.title("BUG'S-EYE VIEW", 58))
	_tagline = UIKit.label("Sneak. Scavenge. Survive the house.", 22, UIKit.TEXT)
	_tagline.add_theme_constant_override("outline_size", 6)
	_tagline.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.85))
	_title_box.add_child(_tagline)
	_menu_scroll = ScrollContainer.new()
	_menu_scroll.name = "MenuScroll"
	_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ui.add_child(_menu_scroll)
	_menu = UIKit.vbox(12)
	_menu.name = "Menu"
	_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_scroll.add_child(_menu)
	var col := _menu
	var play := UIKit.button("Play", func() -> void: GameManager.goto("level_select"), 76)
	col.add_child(play)
	col.add_child(UIKit.button("Armory  (%d credits)" % SaveSystem.credits(), func() -> void: GameManager.goto("armory")))
	col.add_child(UIKit.button("Showcase", func() -> void: GameManager.goto("showcase")))
	col.add_child(UIKit.button("Colony", func() -> void: GameManager.goto("colony")))
	col.add_child(UIKit.button("Settings", func() -> void: GameManager.goto("settings")))
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		col.add_child(UIKit.button("Quit", func() -> void: GameManager.quit_game()))
	var c := SaveSystem.colony()
	col.add_child(UIKit.label("Colony size %d  -  %d crumbs banked" % [SaveSystem.colony_size(), int(c["banked"])], 18, UIKit.DIM))
	col.add_child(UIKit.label(Collection.summary(), 18, ItemDef.RARITY_COLORS[3] if Collection.by_rarity()[3][0] > 0 else UIKit.DIM))
	play.grab_focus.call_deferred()
	AudioManager.play_music(&"music_ambient")
	get_viewport().size_changed.connect(_layout)
	_layout()
	if CrashReporter.should_ask():
		_ask_crash_reports()


func is_portrait() -> bool:
	var vp := _ui.get_viewport_rect().size if _ui else get_viewport().get_visible_rect().size
	return vp.y > vp.x * 1.05


## Portrait: logo in the top third, the hero in the middle, buttons in the
## bottom third. Landscape: hero on the left, logo and menu on the right.
func _layout() -> void:
	if _ui == null or not is_inside_tree():
		return
	var vp := _ui.get_viewport_rect().size
	var portrait := is_portrait()
	diorama.set_layout(portrait, vp.x / maxf(vp.y, 1.0))
	var pad := 16.0
	if portrait:
		var w := minf(vp.x - pad * 2.0, 560.0)
		var x := (vp.x - w) * 0.5
		var title_h := _fit_title(w, vp.y * 0.26)
		_set_rect(_title_box, Rect2(x, vp.y * 0.03, w, title_h))
		var top := maxf(vp.y * 0.6, vp.y * 0.03 + title_h + 12.0)
		_set_rect(_menu_scroll, Rect2(x, top, w, vp.y - top - pad))
		_scrim.texture = _gradient(true)
		_set_rect(_scrim, Rect2(0, vp.y * 0.46, vp.x, vp.y * 0.54))
		_scrim_top.visible = true
		_set_rect(_scrim_top, Rect2(0, 0, vp.x, vp.y * 0.03 + title_h + 40.0))
	else:
		var w := minf(vp.x * 0.44, 520.0)
		var x := vp.x - w - maxf(vp.x * 0.04, pad)
		var title_h := _fit_title(w, vp.y * 0.3)
		_set_rect(_title_box, Rect2(x, vp.y * 0.04, w, title_h))
		var top := vp.y * 0.04 + title_h + 14.0
		_set_rect(_menu_scroll, Rect2(x, top, w, vp.y - top - pad))
		_scrim.texture = _gradient(false)
		_set_rect(_scrim, Rect2(vp.x * 0.42, 0, vp.x * 0.58, vp.y))
		_scrim_top.visible = false


## Sizes the wordmark to `w`; when the title would take more than `max_h`
## (big text on a small screen) the tagline steps aside so the menu fits.
## Returns the title's height (measured from the font: a wrapping label's
## own minimum size isn't reliable before layout).
func _fit_title(w: float, max_h: float) -> float:
	_size_wordmark(w)
	var mark_h := _wordmark.custom_minimum_size.y if _wordmark else 60.0
	var tag_h := 0.0
	if _tagline:
		var font := _tagline.get_theme_font("font")
		var fs := _tagline.get_theme_font_size("font_size")
		var text_w := font.get_string_size(_tagline.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		tag_h = ceilf(text_w / maxf(w, 1.0)) * (font.get_height(fs) + 2.0) + 6.0
		_tagline.visible = mark_h + tag_h <= max_h
		if not _tagline.visible:
			tag_h = 0.0
	if _wordmark and mark_h + tag_h > max_h:
		_size_wordmark(w * max_h / (mark_h + tag_h))
		mark_h = _wordmark.custom_minimum_size.y
	return mark_h + tag_h


func _size_wordmark(w: float) -> void:
	if _wordmark and _wordmark.texture:
		var t := _wordmark.texture
		_wordmark.custom_minimum_size = Vector2(w, w * float(t.get_height()) / float(t.get_width()))


func _set_rect(c: Control, r: Rect2) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = r.position
	c.size = r.size


func _gradient(vertical: bool, from_top: bool = false) -> GradientTexture2D:
	var g := Gradient.new()
	var dark := Color(0.05, 0.035, 0.02)
	g.set_color(0, Color(dark, 0.0))
	g.set_color(1, Color(dark, 0.78 if not from_top else 0.6))
	g.add_point(0.45, Color(dark, 0.55 if not from_top else 0.35))
	if from_top:
		g.reverse()
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	return t


## Hidden behind HomeDiorama.hero_cycle_enabled (off): tap the scene to
## show the next unlocked bug.
func _unhandled_input(event: InputEvent) -> void:
	if not HomeDiorama.hero_cycle_enabled:
		return
	# (A mouse click copied from a touch is skipped: the touch counts once.)
	var tap := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and event.device != InputEvent.DEVICE_ID_EMULATION) \
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if tap:
		diorama.next_hero()


## Asked once, only in builds that can send crash reports. Nothing is sent
## before "Yes"; Settings > Privacy & about changes it any time.
func _ask_crash_reports() -> void:
	var dim := ColorRect.new()
	dim.name = "CrashReportCard"
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(dim)
	var col := UIKit.column(dim, 520.0, 14)
	col.add_child(UIKit.title("HELP FIX BUGS?", 40))
	col.add_child(UIKit.label(CRASH_REPORT_TEXT, 20, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	var yes := UIKit.button("Yes, send crash reports", func() -> void:
		CrashReporter.set_consent(true)
		dim.queue_free())
	col.add_child(yes)
	col.add_child(UIKit.button("No thanks", func() -> void:
		CrashReporter.set_consent(false)
		dim.queue_free()))
	yes.grab_focus.call_deferred()


const CRASH_REPORT_TEXT := "If the game crashes, it can send an anonymous crash report so the bug gets fixed: the device model, system version, game version and what went wrong. No name, account, location or personal data. You can change this any time in Settings > Privacy & about."


func _build_backdrop() -> void:
	diorama = HomeDiorama.new()
	diorama.name = "Diorama"
	add_child(diorama)
	_pivot = diorama.build()
	_build_shelf()


## A wooden shelf behind the bugs with your rarest finds standing on it,
## each over a ring in its rarity's colour; empty spots wait for more.
func _build_shelf() -> void:
	var shelf := Node3D.new()
	shelf.name = "TrophyShelf"
	_pivot.add_child(shelf)
	shelf.position = diorama.shelf_position
	shelf.scale = Vector3.ONE * diorama.shelf_scale
	var plank := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(SHELF_SLOTS * 1.6 + 0.6, 0.25, 1.6)
	plank.mesh = pm
	plank.position.y = 1.2
	plank.material_override = _mat(Color(0.45, 0.3, 0.17))
	shelf.add_child(plank)
	for x in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.25, 1.2, 1.4)
		leg.mesh = lm
		leg.position = Vector3(x * (SHELF_SLOTS * 0.8 + 0.1), 0.6, 0)
		leg.material_override = plank.material_override
		shelf.add_child(leg)
	var best := Collection.best_found(SHELF_SLOTS)
	for i in SHELF_SLOTS:
		var x := (i - (SHELF_SLOTS - 1) * 0.5) * 1.6
		if i < best.size():
			var item := (load("res://scenes/items/%s.tscn" % best[i]) as PackedScene).instantiate() as Node3D
			item.process_mode = Node.PROCESS_MODE_DISABLED
			item.scale = Vector3.ONE * 0.5
			item.position = Vector3(x, 1.33, 0)
			var beam := item.get_node_or_null("Beam") as Node3D
			if beam:
				beam.visible = false
			shelf.add_child(item)
			shelf_items.append(item)
		else:
			var stand := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.35
			sm.bottom_radius = 0.42
			sm.height = 0.12
			stand.mesh = sm
			stand.position = Vector3(x, 1.38, 0)
			stand.material_override = _mat(Color(0.22, 0.17, 0.12))
			shelf.add_child(stand)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _process(delta: float) -> void:
	if not bool(SaveSystem.get_setting("screen_shake", true)):
		return  # reduced motion: the diorama and shelf hold still
	for it in shelf_items:
		var v := it.get_node_or_null("Visual") as Node3D
		if v:
			v.rotate_y(delta * 0.9)
