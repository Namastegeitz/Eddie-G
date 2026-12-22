class_name ArcadeCabinet
extends Node3D
## One cabinet in the walk-in arcade: an upright cabinet (or a pinball table
## for kind "table") in the game's colours, a marquee with its name, and a
## live screen. The screen is a SubViewport running the game's own attract
## loop (the bot plays, silently) with the game's name and your best score
## over it. The hall makes only the nearest few screens live (live = true);
## the rest keep their last picture and cost nothing.
##
## A paused game is parked here (hold) and shown frozen until you resume.

const SCREEN_HZ := 20.0
const TITLE_SECS := 3.0
const LOOP_SECS := 26.0

var def: Dictionary = {}
var id := ""
var live := false
var focused := false
var held: ArcadeGame = null          # a paused game, frozen on the screen
var front := Vector3.ZERO            # where the player stands to play (world)
var face_dir := Vector3.FORWARD      # the way the player faces to play (world)
var screen_mi: MeshInstance3D
var _vp: SubViewport
var _root: Node2D                    # scales the game to the viewport
var _attract: ArcadeGame
var _overlay: Node2D
var _t := 0.0
var _loop_t := 0.0
var _draw_acc := 0.0
var _over_wait := 0.0
var _seed := 1
var _view := Vector2(320, 240)
var _vp_scale := 1.25
var _title_k := 1.0
var _mat: ShaderMaterial
var body_shape: CollisionShape3D


## Build the cabinet for catalog entry d. Its body goes into kit (the hall's
## shared mesh, in the hall's space: place the cabinet first) or, with no kit,
## into its own small mesh.
func build(d: Dictionary, kit: ArcadeMesh = null) -> void:
	def = d
	id = String(d.id)
	name = "Cabinet_" + id
	_seed = hash(id) & 0xFFFF
	var kind := String(d.get("kind", "upright"))
	_attract = ArcadeCatalog.make(id)
	_view = _attract.view_size()
	_make_viewport()
	var own := kit == null
	_kit = ArcadeMesh.new() if own else kit
	_base = Transform3D.IDENTITY if own else transform
	if kind == "table":
		_table_body()
	else:
		_upright_body()
	if own:
		_kit.bake(self)
	_kit = null
	_restart_attract()


func _make_viewport() -> void:
	_vp = SubViewport.new()
	_vp.name = "Screen"
	_vp.size = Vector2i(roundi(_view.x * _vp_scale), roundi(_view.y * _vp_scale))
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(_vp)
	_root = Node2D.new()
	_root.scale = Vector2.ONE * _vp_scale
	_vp.add_child(_root)
	_root.add_child(_attract)
	_overlay = Node2D.new()
	_overlay.z_index = 10
	_overlay.draw.connect(_draw_overlay)
	_root.add_child(_overlay)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/arcade_crt.gdshader")
	_mat.set_shader_parameter("screen_tex", _vp.get_texture())
	_mat.set_shader_parameter("lines", _view.y)


# ---------------------------------------------------------------- the attract loop
func _restart_attract() -> void:
	_seed += 1
	_attract.setup(_seed, true)
	_attract.visible = held == null
	_loop_t = 0.0
	_over_wait = 0.0


## Called by the hall every frame. live: step the attract game and redraw the
## screen at SCREEN_HZ. Not live: the screen keeps its last picture.
func tick(dt: float) -> void:
	_t += dt
	if not live:
		return
	if held == null:
		_loop_t += dt
		# Step the attract game at 60 Hz (bounded; it's cheap logic).
		var n := mini(int(round(dt / ArcadeGame.STEP)), 3)
		var inp := ArcadeInput.new()
		for k in maxi(n, 1):
			_attract.step(inp)
		if _attract.over:
			_over_wait += dt
			if _over_wait > 2.0:
				_restart_attract()
		elif _loop_t > LOOP_SECS:
			_restart_attract()
	_draw_acc += dt
	if _draw_acc >= 1.0 / SCREEN_HZ:
		_draw_acc = 0.0
		redraw()


## Draw the screen once now (also used for the first picture of far cabinets).
func redraw() -> void:
	_overlay.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_overlay() -> void:
	var f := ArcadeGame.font()
	var w := _view.x
	var h := _view.y
	var best := ArcadeScores.best(id)
	var blink := int(_t * 2.0) % 2 == 0
	if held:
		_overlay.draw_rect(Rect2(0, h * 0.36, w, h * 0.3), Color(0, 0, 0, 0.7))
		_ctext(f, "PAUSED", Vector2(w * 0.5, h * 0.46), 26, ArcadeGame.GOLD)
		if blink or not focused:
			_ctext(f, "PRESS TO RESUME", Vector2(w * 0.5, h * 0.58), 12, Color.WHITE)
		return
	# Title card for the first seconds of each loop, then a slim banner.
	var title_on := _loop_t < TITLE_SECS
	if title_on:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(0.0, 0.0, 0.03, 0.72))
		var c: Color = def.get("color", ArcadeGame.CYAN)
		_ctext(f, String(def.name).to_upper(), Vector2(w * 0.5, h * 0.36), 30 if String(def.name).length() < 14 else 22, c)
		_ctext(f, String(def.get("style", "")).to_upper() + " STYLE", Vector2(w * 0.5, h * 0.5), 11, ArcadeGame.VIOLET)
		_ctext(f, "BEST  %s" % UiKit.num(best), Vector2(w * 0.5, h * 0.64), 16, ArcadeGame.GOLD)
	else:
		_overlay.draw_rect(Rect2(0, h - 22, w, 22), Color(0, 0, 0, 0.6))
		_ctext(f, String(def.name).to_upper() + "   ·   BEST %s" % UiKit.num(best), Vector2(w * 0.5, h - 11), 11, ArcadeGame.GOLD)
	if focused and blink:
		_overlay.draw_rect(Rect2(w * 0.2, h * 0.76, w * 0.6, 22), Color(0, 0, 0, 0.6))
		_ctext(f, "PRESS TO PLAY", Vector2(w * 0.5, h * 0.76 + 11), 14, Color.WHITE)


func _ctext(f: Font, s: String, at: Vector2, sz: int, c: Color) -> void:
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_overlay.draw_string(f, Vector2(at.x - tw * 0.5 + 1, at.y + sz * 0.35 + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.8))
	_overlay.draw_string(f, Vector2(at.x - tw * 0.5, at.y + sz * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


# ---------------------------------------------------------------- a paused game
func hold(g: ArcadeGame) -> void:
	held = g
	if g.get_parent():
		g.get_parent().remove_child(g)
	_root.add_child(g)
	_root.move_child(g, 0)
	_attract.visible = false
	g.queue_redraw()
	redraw()


func release() -> ArcadeGame:
	var g := held
	held = null
	if g and g.get_parent() == _root:
		_root.remove_child(g)
	_attract.visible = true
	_restart_attract()
	redraw()
	return g


func set_focused(on: bool) -> void:
	if focused != on:
		focused = on
		redraw()


# ---------------------------------------------------------------- the cabinet itself
var _kit: ArcadeMesh = null
var _base := Transform3D.IDENTITY     # cabinet space -> the kit's space


func _box(sz: Vector3, at: Vector3, c: Color, rot := Vector3.ZERO, glow := false) -> void:
	var xf := Transform3D(Basis.from_euler(rot * (PI / 180.0)), at)
	_kit.box(_base * xf, sz, c, glow)


## Upright cabinet, 0.78 wide, facing +Z (the player stands in front, at +Z).
func _upright_body() -> void:
	var c: Color = def.get("color", ArcadeGame.CYAN)
	var c2: Color = def.get("art", ArcadeGame.PINK)
	var shell := Color(0.07, 0.06, 0.12)
	var side := c.darkened(0.62)
	var W := 0.78
	# sides (the classic angled profile), back, kick panel
	for sx: float in [-1.0, 1.0]:
		var x := sx * (W * 0.5 - 0.02)
		_box(Vector3(0.04, 1.02, 0.72), Vector3(x, 0.51, -0.02), side)
		_box(Vector3(0.04, 0.82, 0.5), Vector3(x, 1.4, -0.13), side)
		_box(Vector3(0.04, 0.3, 0.62), Vector3(x, 1.94, -0.07), side)
		_box(Vector3(0.012, 0.5, 0.5), Vector3(x + sx * 0.022, 0.6, -0.02), c2.darkened(0.25))
		_box(Vector3(0.045, 1.9, 0.02), Vector3(x, 1.0, 0.33), c2, Vector3.ZERO, true)
	_box(Vector3(W - 0.06, 2.06, 0.04), Vector3(0, 1.03, -0.37), shell)
	_box(Vector3(W - 0.06, 0.9, 0.04), Vector3(0, 0.45, 0.33), shell)
	_box(Vector3(W - 0.06, 0.04, 0.7), Vector3(0, 2.07, -0.02), shell)
	# coin door with two lit coin slots
	_box(Vector3(0.3, 0.26, 0.02), Vector3(0, 0.55, 0.35), Color(0.3, 0.3, 0.36))
	_box(Vector3(0.05, 0.07, 0.025), Vector3(-0.06, 0.6, 0.36), Color(1.0, 0.3, 0.2), Vector3.ZERO, true)
	_box(Vector3(0.05, 0.07, 0.025), Vector3(0.06, 0.6, 0.36), Color(1.0, 0.3, 0.2), Vector3.ZERO, true)
	# control panel (sloped) with a stick and three buttons
	_box(Vector3(W - 0.04, 0.06, 0.34), Vector3(0, 0.98, 0.26), Color(0.1, 0.09, 0.16), Vector3(14, 0, 0))
	_box(Vector3(W - 0.05, 0.004, 0.3), Vector3(0, 1.012, 0.26), c.darkened(0.35), Vector3(14, 0, 0))
	_box(Vector3(0.02, 0.09, 0.02), Vector3(-0.17, 1.05, 0.27), Color(0.8, 0.8, 0.85))
	_box(Vector3(0.05, 0.05, 0.05), Vector3(-0.17, 1.1, 0.27), Color(1.0, 0.2, 0.25))
	for k in 3:
		_box(Vector3(0.045, 0.02, 0.045), Vector3(0.04 + 0.075 * k, 1.025 - 0.006 * k, 0.25 + 0.01 * k), [c, c2, ArcadeGame.GOLD][k], Vector3(14, 0, 0), true)
	# screen bezel and the screen, tilted back
	var tall := _view.y > _view.x
	var sw := 0.44 if tall else 0.6
	var sh := 0.59 if tall else 0.45
	var tilt := -14.0
	var scr_at := Vector3(0, 1.42, -0.06)
	_box(Vector3(W - 0.08, 0.72, 0.05), scr_at + Vector3(0, 0.01, -0.035), Color(0.02, 0.02, 0.03), Vector3(tilt, 0, 0))
	screen_mi = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(sw, sh)
	screen_mi.mesh = q
	screen_mi.material_override = _mat
	screen_mi.position = scr_at
	screen_mi.rotation_degrees = Vector3(tilt, 0, 0)
	screen_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen_mi)
	# marquee: a lit sign with the name
	_box(Vector3(W - 0.06, 0.26, 0.2), Vector3(0, 1.94, 0.05), Color(0.03, 0.02, 0.06))
	_box(Vector3(W - 0.1, 0.2, 0.01), Vector3(0, 1.94, 0.152), c.darkened(0.72), Vector3.ZERO, true)
	_box(Vector3(W - 0.1, 0.012, 0.012), Vector3(0, 1.8, 0.14), c2, Vector3.ZERO, true)
	_marquee(Vector3(0, 1.94, 0.162), 0.0024, 0.64)
	_collider(Vector3(W, 2.1, 0.8), Vector3(0, 1.05, 0.0))


## A pinball table on legs with a backbox; the playfield (its screen) faces up.
func _table_body() -> void:
	var c: Color = def.get("color", ArcadeGame.CYAN)
	var c2: Color = def.get("art", ArcadeGame.PINK)
	var shell := Color(0.08, 0.06, 0.14)
	var chrome := Color(0.75, 0.75, 0.8)
	var L := 1.35
	var W := 0.72
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.05, 0.85, 0.05), Vector3(sx * (W * 0.5 - 0.05), 0.42, sz * (L * 0.5 - 0.08)), chrome)
	var tilt := -6.5
	var body_xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt), 0, 0)), Vector3(0, 0.95, 0))
	_kit.box(_base * body_xf, Vector3(W, 0.2, L), shell)
	for sx: float in [-1.0, 1.0]:
		_kit.box(_base * body_xf * Transform3D(Basis(), Vector3(sx * W * 0.5, 0.02, 0)), Vector3(0.02, 0.03, L), c2, true)
	_kit.box(_base * body_xf * Transform3D(Basis(), Vector3(0, -0.06, L * 0.5 + 0.005)), Vector3(W - 0.1, 0.06, 0.01), c, true)
	screen_mi = MeshInstance3D.new()
	var q := QuadMesh.new()
	var tall := _view.y > _view.x
	# Fit the playfield to the game's shape (a tall table keeps its proportions).
	var long_side := L - 0.1
	var short_side := W - 0.08
	var ratio := minf(_view.x, _view.y) / maxf(_view.x, _view.y)
	if short_side / long_side < ratio:
		long_side = short_side / ratio
	else:
		short_side = long_side * ratio
	q.size = Vector2(short_side, long_side) if tall else Vector2(long_side, short_side)
	screen_mi.mesh = q
	screen_mi.material_override = _mat
	screen_mi.transform = body_xf * Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0 if tall else PI * 0.5)), Vector3(0, 0.102, 0))
	screen_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen_mi)
	# backbox with the name
	_box(Vector3(W, 0.62, 0.14), Vector3(0, 1.45, -L * 0.5 - 0.02), shell)
	_box(Vector3(W - 0.08, 0.5, 0.01), Vector3(0, 1.45, -L * 0.5 + 0.055), c.darkened(0.7), Vector3.ZERO, true)
	_box(Vector3(0.05, 0.5, 0.05), Vector3(0, 1.05, -L * 0.5 - 0.02), chrome)
	_marquee(Vector3(0, 1.5, -L * 0.5 + 0.066), 0.0024, 0.62)
	_collider(Vector3(W + 0.05, 1.2, L + 0.2), Vector3(0, 0.6, -0.05))


func _marquee(at: Vector3, px: float, width := 0.62) -> void:
	var c: Color = def.get("color", ArcadeGame.CYAN)
	var lab := Label3D.new()
	lab.name = "Marquee"
	lab.text = String(def.name).to_upper()
	lab.font = ArcadeGame.font()
	lab.font_size = 64
	# Fit the name across the marquee.
	var tw := ArcadeGame.font().get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x + 20.0
	lab.pixel_size = minf(px, width / maxf(tw, 1.0))
	lab.modulate = c.lightened(0.35)
	lab.outline_size = 10
	lab.outline_modulate = Color(c.darkened(0.7), 1.0)
	lab.shaded = false
	lab.double_sided = false
	lab.position = at
	add_child(lab)


## A cabinet still under its dust cover (a game not built yet): a draped
## shape with a little lit sign, all in the hall's shared mesh.
static func covered(kit: ArcadeMesh, xf: Transform3D, seed_v: int, table := false) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var tarp := Color(0.16, 0.12, 0.24).lerp(Color(0.12, 0.16, 0.22), r.randf())
	if table:
		kit.box(xf * Transform3D(Basis(), Vector3(0, 0.55, 0)), Vector3(0.78, 1.1, 1.45), tarp)
		kit.box(xf * Transform3D(Basis(), Vector3(0, 1.45, -0.62)), Vector3(0.76, 0.66, 0.2), tarp.darkened(0.1))
	else:
		kit.box(xf * Transform3D(Basis(), Vector3(0, 0.98, -0.02)), Vector3(0.82, 1.96, 0.82), tarp)
		kit.box(xf * Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 1.2, 0.33)), Vector3(0.8, 0.5, 0.12), tarp.lightened(0.05))
		kit.box(xf * Transform3D(Basis(), Vector3(0, 2.02, 0.0)), Vector3(0.84, 0.12, 0.86), tarp.darkened(0.15))
	# a strip of tape across the front with a faint glow
	var tape_at := Vector3(0, 0.75, 0.43) if not table else Vector3(0, 0.75, 0.74)
	kit.box(xf * Transform3D(Basis(), tape_at), Vector3(0.7, 0.07, 0.01), Color(0.9, 0.75, 0.2), true)


func _collider(sz: Vector3, at: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	body_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	body_shape.shape = bs
	body_shape.position = at
	sb.add_child(body_shape)
	add_child(sb)


## Where to stand and which way to face to play (world space, after placing).
func stand_point() -> Vector3:
	var d := 0.95 if String(def.get("kind", "upright")) != "table" else 1.05
	return to_global(Vector3(0, 0, d))


func screen_center() -> Vector3:
	return screen_mi.global_position if screen_mi else global_position + Vector3(0, 1.4, 0)
