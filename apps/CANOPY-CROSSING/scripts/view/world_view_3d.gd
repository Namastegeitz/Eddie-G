class_name WorldView3D
extends SubViewportContainer
## The 3D views: the same RunSim seen through the animal's eyes (first
## person, mode "fpv") or from behind and above it (mode "chase", with your
## own animal in the scene), as a low-poly 3D scene (1 unit = 1 tile, rows
## run along -Z). Hazards are built from their content files' painter id and
## colours, so new hazard files show up here too. Under dense canopy the
## light drops and leaves close in overhead, but nothing is hidden: these
## are the views that see under them.

const AHEAD := 22
## First-person view profiles (Settings > First-person view). h: side-to-side
## field of view (open sky, under canopy); v: the least top-to-bottom view (so
## wide screens see the canopy and far ahead too); vmax: the most top-to-bottom
## on a tall phone (beyond it the edges stretch, so the sides give way);
## back: how far behind the animal's head the eye sits; up: how far above it
## (a little higher shows more rows ahead); pitch: look-down angle; fog: how
## much of the usual mist.
const VIEWS := {
	"classic": {"h": [86.0, 97.0], "v": [0.0, 0.0], "vmax": 140.0, "back": 0.8, "up": 0.0, "pitch": [-27.0, -19.0], "fog": 1.0},
	"wide": {"h": [96.0, 104.0], "v": [80.0, 88.0], "vmax": 106.0, "back": 1.75, "up": 0.6, "pitch": [-25.0, -19.0], "fog": 0.75},
	"extra": {"h": [108.0, 114.0], "v": [92.0, 98.0], "vmax": 114.0, "back": 2.1, "up": 0.75, "pitch": [-28.0, -21.0], "fog": 0.65},
}
## The view from behind ("chase"): the camera follows your animal from
## behind and above, looking down at it (halfway between bird's-eye and
## first person). Under a canopy it drops below the leaves (low_*). v: the
## top-to-bottom field of view; hmax: the most side to side (wide screens).
const CHASE := {"back": 2.8, "up": 4.5, "pitch": -34.0, "low_back": 1.95, "low_up": 1.7, "low_pitch": -17.0,
	"v": 92.0, "hmax": 100.0, "fog": 0.7}
## The lively view from behind (remote switch lively_chase) sits closer and a
## little steeper, so your animal is about half as big again in the picture,
## with the rows ahead and to the sides still in view.
const CHASE_CLOSE := {"back": 1.9, "up": 3.1, "pitch": -36.0, "v": 84.0}
## The angled trail view (GameScreen view "angled", remote switch
## angled_view): the view from behind, but up and off to the right, looking
## along the trail at a slant, so you see the rows ahead and the animals
## crossing them side-on, legs and all. Under a canopy it drops lower, as the
## view from behind does.
const ANGLED := {"back": 2.6, "up": 4.2, "side": 2.2, "pitch": -38.0, "low_back": 1.9, "low_up": 1.9, "low_side": 1.3,
	"low_pitch": -20.0, "v": 86.0}
## Free look (since 2026-12-31): hold a finger still, then drag (or the mouse
## wheel, a right-drag, the right stick, Page Up/Down) to tilt the camera from
## LOOK_MIN (down at your animal's feet) to LOOK_MAX (up into the canopy and
## sky). Let go and it eases back to the usual view, behind your animal.
## Looks only: RunSim never reads it. Remote switch free_look.
const LOOK_MIN := -85.0
const LOOK_MAX := 85.0
const LOOK_FLOOR := 0.35          # from behind, the camera stays this high above the ground
const BEHIND := 2
const CHASE_BEHIND := 4            # rows built behind you in the view from behind (it sees them)
const POOL_MAX := 12              # spare moving-thing nodes kept per kind and size
const POOL_TOTAL := 64            # ...and in all (lengths vary, so the oldest spares go first)
const MID := 4.5                 # centre of the 9 play columns

var sim: RunSim
var map: Dictionary = {}
var pal: Dictionary = {}
var animal: Dictionary = {}
var vp3: SubViewport
var world3: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var _sky_mat: ProceduralSkyMaterial    # open-sky gradient with a sun (darkens under the canopy)
var _normal: NoiseTexture2D            # fine bumps for soil, grass and mud (not on Low)
var eye_h := 0.55
var look_hold := false            # a finger, button or stick is holding the look
var look_pitch := 0.0             # the pitch it wants (degrees; + is up)
var look_w := 0.0                 # 0 = the usual camera .. 1 = free look
var look_linger := 0.0            # seconds a wheel turn or key keeps the look
var _look_cur := 0.0
var _look_base := -36.0           # the usual camera's pitch this frame
var t := 0.0
var shade := 0.0                 # 0 open sky .. 1 deep under canopy
var _lanes := {}
var _ents := {}
var _ent_pool := {}               # "hazard:length" -> hidden nodes ready to reuse
var _pool_order: Array[Node3D] = []   # every pooled node, oldest first
var _open_trees: Array = []        # tree kinds for the open rows (from this jungle's scenes)
var _open_plants: Array = []
var ents_built := 0               # moving-thing nodes built so far (the rest are reused)
var ents_missed := 0              # ...of which built on the spot, because the pool had none ready
var _preds := {}
var _items := {}
var _swoops := {}
var _mats := {}
var _meshes := {}
var _sky := Color("9ad0e8")
var _walls: Array[Node3D] = []
var _grain: NoiseTexture2D       # shared surface grain for ground, water, walls
var _water_mats: Array[Material] = []
var _style := {}                  # this jungle's floor: wet, moss, dry (Terrain.style)
static var _ground3d: Shader
static var _water3d: Shader
var _fit_key := Vector2.ZERO
var _warm_row := 0                # next row to pre-build scenery for (see warm_step)
var built_this_frame := 0         # rows built by the last update_view
var _land_t := 1.0                # time since the last landing (camera dip)
var _land_k := 1.0                # how hard that landing was
var _ride_y := 0.0                # eye height from what you stand on (log top, stone, water)
var _seg := 10                   # sphere / cylinder smoothness (quality)
var scene := {}                  # the canopy scene we're in or about to enter
var _flock: Node3D                # macaws crossing the open sky now and then
var silly: SillyFaces             # an animal now and then pulls a silly face at you (null when off)
var _sf_key := ""
var _sf_face: Node3D
var _sf_anchor: Node3D
var _sf_pivot: Node3D             # what turns to look at you (the model, a giraffe's head, a critter)
var _sf_base := 0.0
var _sf_size := 0.3
var _sf_limit := 1.5
var _fog0 := Color.WHITE
var _lu := 0.0                    # the level's growth (Terrain.lush), eased: the light warms with it
var _fog_d0 := 0.05
var mode := "fpv"                 # fpv (through its eyes) | chase (from behind and above)
var angled := false            # the angled trail view (mode "chase", camera off to the side)
var look_override: Dictionary = {}    # the equipped skin's look, for your own animal
var player: Player3D              # your animal, seen in the view from behind (built when first needed)
var _chase_at := Vector3.INF      # the following camera's smoothed position
var _chase_low := 0.0             # 0 above the canopy .. 1 dropped below it
var _chase_bob := 0.0             # lively: the camera's rise with a hop
var _chase_roll := 0.0            # lively: its lean into a move to the side (degrees)
var _stand := 0.0                 # height of what your animal stands on


func setup(run: RunSim, animal_def: Dictionary) -> void:
	sim = run
	map = run.world.map
	Terrain.set_growth(run.world.gen)
	Monarch3D.set_map(run.world.map)
	_lu = Terrain.lush(run.row)
	pal = map.get("palette", {})
	animal = animal_def
	stretch = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the open rows grow this jungle's own trees (from its first-person scenes)
	var weights := {}
	for sc in map.get("fpv_scenes", []):
		for kind in sc.get("props", {}):
			weights[kind] = float(weights.get(kind, 0.0)) + float(sc.props[kind])
	for kind in Content.models.get("open_trees", []):
		if weights.has(kind):
			_open_trees.append(kind)
	if _open_trees.is_empty():
		_open_trees = Content.models.get("open_trees", []).slice(0, 2)
	_open_plants = Content.models.get("open_plants", [])
	_seg = 18 if Gfx.level() == "high" else (12 if Gfx.level() == "medium" else 8)
	_style = Terrain.style(map)
	if SillyFaces.enabled(map, sim.mode, "fpv") and Gfx.level() != "low":
		silly = SillyFaces.new()
	if Gfx.level() != "low":
		_grain = NoiseTexture2D.new()
		_grain.width = 256
		_grain.height = 256
		_grain.seamless = true
		_grain.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.035
		fn.fractal_octaves = 4
		_grain.noise = fn
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.78, 0.78, 0.78))
		ramp.set_color(1, Color(1.12, 1.12, 1.12))
		_grain.color_ramp = ramp
	vp3 = SubViewport.new()
	vp3.own_world_3d = true
	vp3.msaa_3d = Gfx.msaa_3d()
	vp3.handle_input_locally = false
	vp3.gui_disable_input = true
	add_child(vp3)
	world3 = Node3D.new()
	vp3.add_child(world3)
	var atm: Dictionary = map.get("atmosphere", {})
	_sky = color("sky", "#1a4a2a").lerp(Color("bfe0d8"), 0.55)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _sky
	if Gfx.level() != "low":
		# a real sky: deep blue-green overhead fading to a hazy, sunlit horizon
		_sky_mat = ProceduralSkyMaterial.new()
		_sky_mat.sky_top_color = _sky.darkened(0.25).lerp(Color("4a86b8"), 0.35)
		_sky_mat.sky_horizon_color = _sky.lightened(0.25)
		_sky_mat.ground_horizon_color = _sky.lightened(0.1)
		_sky_mat.ground_bottom_color = color("canopy_dark", "#0b3a1a")
		_sky_mat.sun_angle_max = 18.0
		var skyr := Sky.new()
		skyr.sky_material = _sky_mat
		env.sky = skyr
		env.background_mode = Environment.BG_SKY
		# film-like light: soft highlights, a touch more contrast and colour
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.9
		env.tonemap_white = 6.0
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.14
		env.adjustment_saturation = 1.12
		env.fog_sun_scatter = 0.18
		if Gfx.ultra():
			# ambient occlusion: soft contact shadows under roots, stones and animals
			env.ssao_enabled = true
			env.ssao_radius = 0.6
			env.ssao_intensity = 1.6
		if Gfx.level() == "high":
			env.glow_enabled = true
			env.glow_intensity = 0.35
			env.glow_bloom = 0.04
			env.glow_hdr_threshold = 1.1
		_normal = NoiseTexture2D.new()
		_normal.width = 256
		_normal.height = 256
		_normal.seamless = true
		_normal.as_normal_map = true
		_normal.bump_strength = 5.0
		_normal.generate_mipmaps = true
		var nn := FastNoiseLite.new()
		nn.frequency = 0.06
		nn.fractal_octaves = 3
		_normal.noise = nn
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.92, 0.82)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(String(atm.get("fog_color", _sky.to_html(false))))
	env.fog_density = 0.045 + float(atm.get("mist", 0.0)) * 0.07
	_fog0 = env.fog_light_color
	_fog_d0 = env.fog_density
	var we := WorldEnvironment.new()
	we.environment = env
	world3.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 28, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = Gfx.shadows()
	sun.shadow_opacity = 0.55
	sun.directional_shadow_max_distance = float(AHEAD) * 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	world3.add_child(sun)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 86.0
	cam.near = 0.05
	cam.far = float(AHEAD) + 6.0
	world3.add_child(cam)
	cam.current = true
	eye_h = 0.62 + 0.3 * float(animal.get("look", {}).get("size", 0.75))
	if Gfx.level() != "low":
		# exotic birds: a few scarlet and blue-and-gold macaws flying over
		_flock = Node3D.new()
		_flock.name = "Flock"
		world3.add_child(_flock)
		for i in 4:
			var bd := Critters3D.bird(0.9) if i % 2 == 0 else Critters3D.bird(0.85, Color("1f6fd0"), Color("2a8ad8"), Color("173a8a"))
			bd.position = Vector3(-i * 0.9 - (i % 2) * 0.4, (i % 3) * 0.35, (i - 2) * 0.8 + (i % 2) * 0.3)
			bd.set_meta("phase", i * 1.3)
			_flock.add_child(bd)
	# two long jungle walls follow the camera and hide where things loop around
	for side in [-1.0, 1.0]:
		var wall := box(Vector3(5.0, 3.2, float(AHEAD + BEHIND + 8)), color("canopy_dark", "#0b3a1a"), Vector3.ZERO, world3)
		wall.material_override = surface(color("canopy_dark", "#0b3a1a"), 0.5)
		wall.set_meta("side", side)
		_walls.append(wall)


func color(key: String, fallback := "#3c9a3a") -> Color:
	return Color(String(pal.get(key, fallback)))


# ------------------------------------------------------------------ frame

## Render the 3D scene at screen resolution (High) or game resolution, and
## draw it scaled to fill the playfield.
func _fit() -> void:
	var par := get_parent_area_size()
	if par.x < 2.0 or par.y < 2.0:
		par = get_viewport_rect().size
	var screen := float(get_tree().root.size.x) / maxf(1.0, get_viewport_rect().size.x)
	var key := Vector2(par.x * 1000.0 + par.y, screen)
	if key == _fit_key or par.x < 2.0:
		return
	_fit_key = key
	var k := Gfx.scale_3d(screen)
	position = Vector2.ZERO
	scale = Vector2.ONE / k
	size = par * k
	vp3.size = Vector2i(maxi(2, int(par.x * k)), maxi(2, int(par.y * k)))


func update_view(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_fit()
	t += dt
	for wm in _water_mats:
		if wm is ShaderMaterial:
			(wm as ShaderMaterial).set_shader_parameter("lt", t)
		else:
			(wm as StandardMaterial3D).uv1_offset = Vector3(t * 0.04, t * 0.11, 0.0)
	var dp := sim.display_pos()
	var lift := sim.hop_height()
	var y := eye_h + lift * 0.7 + sin(t * 2.2) * 0.008
	var dead := sim.state in ["respawn", "dead", "restart", "over"] and sim.cause != ""
	if dead and mode == "fpv":
		y = lerpf(cam.position.y, 0.05 if sim.cause in ["drowned", "fell"] else 0.18, minf(1.0, dt * 3.0))
	var vw := view_profile()
	_stand = lerpf(_stand, _stand_y(), minf(1.0, dt * 12.0))
	if not dead:
		y += float(vw.up)
		# ride at the height of what you stand on: up on a log's back or a
		# waterfall stone, low on a lily pad, lower still when swimming
		var want := 0.0
		var cl := sim.cur_lane()
		if sim.hopping:
			want = _ride_y
		elif sim.plat >= 0 and sim.plat < cl.ents.size():
			var ph := String(Content.hazard(cl.ents[sim.plat].hazard).get("art", {}).get("painter", ""))
			want = 0.04 if ph in ["lilypad"] else (0.14 if ph in ["stones", "bridge", "boat"] else 0.2)
		elif sim.swimming:
			want = -0.22
		elif cl.layout == "falls":
			want = 0.1
		_ride_y = lerpf(_ride_y, want, minf(1.0, dt * 9.0))
		y += _ride_y
		# a landing dips the view and recovers with a little spring
		_land_t += dt
		if _land_t < 0.32:
			var kk := _land_t / 0.32
			y -= sin(kk * PI) * exp(-kk * 2.0) * 0.07 * _land_k
	if mode == "chase":
		_chase_cam(dt, dp)
		player.follow(sim, dp, _stand, dt)
	else:
		cam.position = Vector3(dp.x, y, -dp.y + float(vw.back))
		# under the canopy the gaze lifts a little to take in the scene ahead
		cam.rotation_degrees = Vector3(lerpf(float(vw.pitch[0]), float(vw.pitch[1]), shade) + lift * 6.0, 0.0, 0.0)
		_apply_fov(vw)
	_apply_look(dt, dp)
	var here := sim.world.lane(sim.row)
	var next := sim.world.lane(sim.row + 1)
	var covered := here.covered or next.covered
	if covered:
		scene = Scenery3D.scene_def(map, here.scene if here.covered else next.scene)
	shade = move_toward(shade, 1.0 if covered else 0.0, dt * 1.5)
	# each scene has its own light: warm shafts, cool cave light, white mist
	var light := Scenery3D.col(scene, pal, "light", "#fff2c8")
	var fog := Scenery3D.col(scene, pal, "fog", _fog0.to_html(false))
	var dim := 0.3 + float(scene.get("shafts", 0.4)) * 0.16
	env.ambient_light_energy = lerpf(0.42 if _sky_mat else 0.5, dim, shade)
	env.ambient_light_color = Color(0.85, 0.92, 0.82).lerp(light, shade * 0.35)
	# level by level the day moves on: the sun sinks a little and its light
	# warms from morning white towards a golden afternoon
	_lu = move_toward(_lu, Terrain.lush(sim.row), dt * 0.1)
	var warm := Color(1.0, 0.86, 0.68)
	sun.rotation_degrees.x = -58.0 + 8.0 * _lu
	sun.light_energy = lerpf(0.8 + 0.08 * _lu, 0.25 + float(scene.get("shafts", 0.4)) * 0.25, shade)
	sun.light_color = Color.WHITE.lerp(warm, 0.4 * _lu).lerp(light, shade * 0.6)
	env.fog_light_color = _fog0.lerp(warm, 0.1 * _lu).lerp(fog, shade)
	var mist := 1.0 if "mist" in Array(scene.get("particles", [])) else 0.0
	# thicker air under the leaves, but capped so hazards a few rows ahead stay readable
	env.fog_density = lerpf(_fog_d0, minf(0.075, _fog_d0 + 0.015 * mist + 0.008), shade) * float(CHASE.fog if mode == "chase" else vw.fog)
	env.background_color = _sky.lerp(color("canopy_dark", "#0b3a1a"), shade * 0.85).lerp(fog.darkened(0.3), shade * 0.3)
	if _sky_mat:
		# under the leaves the sky closes in: dim green overhead, misty below
		var dark := color("canopy_dark", "#0b3a1a")
		_sky_mat.sky_top_color = _sky.darkened(0.25).lerp(Color("4a86b8"), 0.35).lerp(dark, shade * 0.9)
		_sky_mat.sky_horizon_color = _sky.lightened(0.25).lerp(warm, 0.2 * _lu).lerp(fog.darkened(0.2), shade * 0.8)
		_sky_mat.sky_energy_multiplier = lerpf(1.0, 0.45, shade)
	var lo := sim.row - (CHASE_BEHIND if mode == "chase" else BEHIND)
	var hi := sim.row + AHEAD
	for wall in _walls:
		wall.position = Vector3(MID + float(wall.get_meta("side")) * 8.4, 1.5, -(dp.y + (AHEAD - BEHIND) * 0.5))
	sim.world.ensure(hi + 2)
	Scenery3D.falling_water_material().uv1_offset = Vector3(0.0, -t * 1.6, 0.0)
	for r in _lanes.keys():
		var sn: Node3D = _lanes[r].get_node_or_null("Scenery")
		if sn and r >= lo and r <= hi:
			Scenery3D.animate(sn, t)
		if r >= lo and r <= hi and _lanes[r].has_meta("critters"):
			_animate_critters(_lanes[r].get_meta("critters"), t)
		if r < lo or r > hi:
			_lanes[r].queue_free()
			_lanes.erase(r)
	var seen := {}
	var seen_items := {}
	var built := 0
	# a fresh view (just switched to, or after a restart) builds everything
	# at once; while playing, only a hop's worth of rows a frame
	var fresh := _lanes.size() < (hi - lo + 1) / 2
	if _warm_row < sim.row:
		_warm_row = sim.row
	for r in range(lo, hi + 1):
		var l := sim.world.lane(r)
		if not _lanes.has(r):
			# rows near you are built at once; far rows (in the fog) at most
			# one a frame, so a hop never builds a burst of rows in one frame
			if built >= 1 and r > sim.row + 6 and not fresh:
				continue
			_lanes[r] = _build_lane(l, r)
			built += 1
		_update_lane_fx(l, _lanes[r])
		for i in l.ents.size():
			var key := "%d:%d" % [r, i]
			seen[key] = true
			var n: Node3D = _ents.get(key)
			if n == null:
				n = _take_ent(l, l.ents[i])
				_ents[key] = n
			_place_ent(n, l, l.ents[i])
		for j in l.preds.size():
			var p: Dictionary = l.preds[j]
			if p.kind == "swooper":
				continue
			var pk := "p%d:%d" % [r, j]
			seen[pk] = true
			var pn: Node3D = _preds.get(pk)
			if pn == null:
				pn = _build_pred(l, p)
				world3.add_child(pn)
				_preds[pk] = pn
			_place_pred(pn, l, p)
		for it in l.items:
			var ik := String(it.key)
			if sim.taken.has(ik) or (it.bonus and not sim.forages()):
				continue
			seen_items[ik] = true
			var inode: Node3D = _items.get(ik)
			if inode == null:
				inode = _build_item(String(it.id))
				world3.add_child(inode)
				_items[ik] = inode
			var ix: float = float(it.col) + 0.5
			if int(it.ent) >= 0:
				ix = sim.world.ent_x(l, l.ents[int(it.ent)], sim.vt) + float(it.rel)
			inode.position = Vector3(ix, 0.35 + sin(t * 3.0 + ix) * 0.05, -r)
			inode.rotation.y = t * 2.0
	built_this_frame = built
	for k in _ents.keys():
		if not seen.has(k):
			_give_ent(_ents[k])
			_ents.erase(k)
	_prune(_preds, seen)
	_prune(_items, seen_items)
	_update_swoops(lo, hi)
	_update_flock(dp)
	_update_silly(dt)


## Silly faces: picks an animal a few rows ahead and in view now and then;
## it turns towards you, a cartoon face pops onto its head for a moment,
## then it turns back. Only the picture changes, never where it goes.
func _update_silly(dt: float) -> void:
	if silly == null:
		return
	var cands := []
	var by := {}
	var px := sim.display_pos().x
	for k in _ents:
		var n: Node3D = _ents[k]
		if not n.has_meta("face") or not n.visible:
			continue
		var r := int(String(k).split(":")[0])
		if r < sim.row + 1 or r > sim.row + 6 or absf(n.position.x - px) > 4.5:
			continue
		if not _in_view(n.global_position + Vector3(0, 0.4, 0)):
			continue
		cands.append(k)
		by[k] = n
	for r in range(sim.row, sim.row + 4):
		if _lanes.has(r) and _lanes[r].has_meta("critters"):
			var list: Array = _lanes[r].get_meta("critters")
			for i in list.size():
				var c := list[i] as Node3D
				if c != null and is_instance_valid(c) and c.has_meta("face") and _in_view(c.global_position):
					var ck := "c%d:%d" % [r, i]
					cands.append(ck)
					by[ck] = c
	silly.step(dt, cands)
	if silly.key != _sf_key:
		_silly_end()
		_sf_key = silly.key
		if _sf_key != "" and by.has(_sf_key):
			_silly_begin(by[_sf_key])
	if _sf_face == null or not is_instance_valid(_sf_face) or _sf_pivot == null or not is_instance_valid(_sf_pivot):
		return
	var a := silly.amount(_sf_key)
	var e := a * a * (3.0 - 2.0 * a)
	# turn to look at you (as far as its neck allows)
	var parent := _sf_pivot.get_parent() as Node3D
	var d := parent.global_transform.affine_inverse() * cam.global_position - _sf_pivot.position
	var want := clampf(wrapf(atan2(-d.z, d.x) - _sf_base, -PI, PI), -_sf_limit, _sf_limit)
	_sf_pivot.rotation.y = _sf_base + want * e
	# the face sits just in front of its head, facing you, big enough to
	# read from a few rows away
	var ap := _sf_anchor.global_position
	var to_cam := (cam.global_position - ap).normalized()
	var size := maxf(_sf_size, cam.global_position.distance_to(ap) * 0.075)
	_sf_face.global_position = ap + to_cam * size * 0.3
	if absf(to_cam.dot(Vector3.UP)) < 0.98:
		_sf_face.look_at(cam.global_position, Vector3.UP)
	Critters3D.silly_animate(_sf_face, silly.kind, a, t, size)


func _in_view(p: Vector3) -> bool:
	return not cam.is_position_behind(p) and cam.is_position_in_frustum(p)


func _silly_begin(n: Node3D) -> void:
	var anchor_pos := Vector3.ZERO
	match String(n.get_meta("face")):
		"model":
			_sf_pivot = n.get_node_or_null("Model")
			if _sf_pivot == null:
				return
			var ab := Models3D._bounds(_sf_pivot, Transform3D.IDENTITY)
			var hd: Array = n.get_meta("head", [0.9, 0.78])
			anchor_pos = Vector3(lerpf(ab.position.x, ab.end.x, float(hd[0])), lerpf(ab.position.y, ab.end.y, float(hd[1])), ab.get_center().z)
			_sf_size = clampf(ab.size.y * 0.32, 0.16, 0.5)
			_sf_limit = 1.5
		"giraffe":
			_sf_pivot = n.get_node_or_null("Giraffe/Neck/Head")
			if _sf_pivot == null:
				return
			var gs := float(n.get_meta("gscale", 1.0))
			anchor_pos = Vector3(0.17, 0.03, 0.0) * gs
			_sf_size = 0.24 * gs
			_sf_limit = 1.1
		"critter":
			_sf_pivot = n
			anchor_pos = Vector3(0, float(n.get_meta("face_y", 0.14)), 0)
			_sf_size = 0.13
			_sf_limit = PI
	_sf_base = _sf_pivot.rotation.y
	_sf_anchor = Node3D.new()
	_sf_anchor.name = "FaceAnchor"
	_sf_anchor.position = anchor_pos
	_sf_pivot.add_child(_sf_anchor)
	_sf_face = Critters3D.silly_face(silly.kind)
	_sf_anchor.add_child(_sf_face)
	Critters3D.silly_animate(_sf_face, silly.kind, 0.0, t, _sf_size)


func _silly_end() -> void:
	if _sf_anchor != null and is_instance_valid(_sf_anchor):
		_sf_anchor.queue_free()
	if _sf_pivot != null and is_instance_valid(_sf_pivot):
		_sf_pivot.rotation.y = _sf_base
	_sf_anchor = null
	_sf_face = null
	_sf_pivot = null


## The macaws cross the sky ahead every 16 seconds or so, wings beating,
## in the open (under the canopy you can't see the sky).
func _update_flock(dp: Vector2) -> void:
	if _flock == null:
		return
	var period := 16.0
	var k := fposmod(t, period) / 9.0
	_flock.visible = k < 1.0 and shade < 0.6
	if not _flock.visible:
		return
	var lap := int(t / period)
	var dirx := 1.0 if lap % 2 == 0 else -1.0
	# far enough ahead to cross the sky above the trail, clear of the score at the top
	_flock.position = Vector3(MID + dirx * lerpf(-14.0, 14.0, k), 3.0 + sin(k * PI) * 0.5 + (lap % 3) * 0.3, -(dp.y + 10.0 + (lap % 3) * 1.5))
	_flock.rotation.y = 0.0 if dirx > 0.0 else PI
	for bd in _flock.get_children():
		var ph := float(bd.get_meta("phase"))
		Critters3D.bird_flap(bd, t + ph)
		(bd as Node3D).rotation.z = sin(t * 1.3 + ph) * 0.08


## Pre-builds what the run will need next, at most one real build per call:
## first (in first person) the moving things of the two rows about to come
## into view (hidden, in the reuse pool), then row meshes (canopy scenery and grass rows) up to
## 60 rows ahead. Runs every frame in either view, so by the time you hop
## forward, reach a canopy or switch to first person, nothing stalls.
## Called when you land: the view dips a little (more after a big leap).
func landed(surface: String) -> void:
	_land_t = 0.0
	_land_k = 1.3 if surface == "platform" else (0.8 if surface == "ground" else 1.0)


func view_profile() -> Dictionary:
	return VIEWS.get(String(Save.setting("fpv_view", "wide")), VIEWS.wide)


## First person ("fpv") or the view from behind ("chase"). The animal is
## built the first time it's needed; the camera jumps straight to its new
## place (no swoop across the level).
func set_mode(m: String) -> void:
	mode = "chase" if m in ["chase", "angled"] else "fpv"
	angled = m == "angled"
	if mode == "chase":
		_ensure_player()
	if player:
		player.visible = mode == "chase"
	look_reset()
	# from behind, nothing worth seeing is within half a metre of the lens:
	# clip there, so a drifting mote or leaf never fills the screen
	cam.near = 0.5 if mode == "chase" else 0.05
	_chase_at = Vector3.INF


func _ensure_player() -> void:
	if player == null:
		player = Player3D.new()
		player.setup(animal, look_override)
		world3.add_child(player)


# ------------------------------------------------------------------ free look

## Start holding the look (from where the camera points now, so nothing jumps).
func look_begin() -> void:
	_look_from_here()
	look_hold = true


## A fresh look starts from the usual camera's pitch.
func _look_from_here() -> void:
	if not look_hold and look_w <= 0.001 and look_linger <= 0.0:
		look_pitch = _look_base
		_look_cur = _look_base


## Tilt the look by deg (+ is up), within LOOK_MIN..LOOK_MAX.
func look_by(deg: float) -> void:
	_look_from_here()
	look_pitch = clampf(look_pitch + deg, LOOK_MIN, LOOK_MAX)


## A wheel notch or a key: tilt, and keep the look a moment before easing back.
func look_nudge(deg: float) -> void:
	look_by(deg)
	look_linger = 1.4


## Let go: the camera eases back to the usual view.
func look_end() -> void:
	look_hold = false


## Straight back to the usual view (a new view, a respawn).
func look_reset() -> void:
	look_hold = false
	look_linger = 0.0
	look_w = 0.0


func looking() -> bool:
	return look_w > 0.001


## After the usual camera is placed: tilt it to the look. From behind, the
## whole camera swings around your animal (it stays where it is on screen):
## down, until the camera is over it and you see it on its feet; up, until
## the camera is just above the ground, and from there only the gaze lifts
## into the canopy and sky. In first person, looking down moves the eye
## over your body and shows it, so you see your legs and feet.
func _apply_look(dt: float, dp: Vector2) -> void:
	_look_base = cam.rotation_degrees.x
	var held := look_hold or look_linger > 0.0
	look_linger = maxf(0.0, look_linger - dt)
	if held:
		look_w = move_toward(look_w, 1.0, dt * 8.0)
	elif bool(Save.setting("reduce_motion", false)):
		look_w = 0.0
	else:
		look_w = move_toward(look_w, 0.0, dt * 2.2)
	var body := player != null and mode == "fpv" and player.visible
	if look_w <= 0.0:
		if body:
			player.visible = false
		return
	_look_cur = lerpf(_look_cur, look_pitch, 1.0 - exp(-dt * 16.0))
	var w := look_w * look_w * (3.0 - 2.0 * look_w)
	var p := lerpf(_look_base, _look_cur, w)
	var d := p - _look_base
	if mode == "chase":
		var pivot := Vector3(dp.x, _stand + 0.25, -dp.y)
		var rel := cam.position - pivot
		# the angled view looks along a slant: swing about its own side axis
		var flat := Vector2(rel.x, rel.z).length() if angled else rel.z
		var r := Vector2(flat, rel.y).length()
		var elev := atan2(rel.y, flat)
		# up: the swing stops where the camera would dip under LOOK_FLOOR
		var lowest := asin(clampf((LOOK_FLOOR - 0.25) / maxf(0.01, r), -1.0, 1.0))
		var swing := minf(deg_to_rad(d), maxf(0.0, elev - lowest)) if d > 0.0 else deg_to_rad(d)
		var axis := Vector3.RIGHT
		if angled:
			var yaw := cam.rotation.y
			axis = Vector3(cos(yaw), 0.0, -sin(yaw))
		cam.position = pivot + Basis(axis, swing) * rel
		cam.rotation_degrees.x = p
	else:
		var down := clampf((_look_base - p) / maxf(1.0, _look_base - LOOK_MIN), 0.0, 1.0)
		if down > 0.0:
			var over := Vector3(dp.x, _stand + eye_h * 0.9 + 0.2, -dp.y + 0.3)
			cam.position = cam.position.lerp(over, down * down * (3.0 - 2.0 * down))
		cam.rotation_degrees.x = p
		var show := down > 0.2
		if show:
			_ensure_player()
			player.follow(sim, dp, _stand, dt)
		if player != null:
			player.visible = show


## The camera of the view from behind: up and back from your animal,
## looking down at it, following a moment behind (so a hop glides). It
## drops below the leaves while a canopy is overhead (around you or the
## camera), so the way through is never hidden.
func _chase_cam(dt: float, dp: Vector2) -> void:
	var under := false
	for r in range(maxi(0, sim.row - 3), sim.row + 2):
		if sim.world.lane(r).covered:
			under = true
	_chase_low = move_toward(_chase_low, 1.0 if under else 0.0, dt * 1.1)
	var e := _chase_low * _chase_low * (3.0 - 2.0 * _chase_low)
	var fr := chase_frame()
	var low: Dictionary = ANGLED if angled else CHASE
	var back := lerpf(float(fr.back), float(low.low_back), e)
	var up := lerpf(float(fr.up), float(low.low_up), e)
	var side := lerpf(float(fr.get("side", 0.0)), float(low.get("low_side", 0.0)), e)
	var want := Vector3(lerpf(dp.x, MID, 0.25) + side, up + _stand * 0.5, -dp.y + back)
	if _land_t < 0.32:
		var kk := _land_t / 0.32
		want.y -= sin(kk * PI) * exp(-kk * 2.0) * 0.05 * _land_k
	if _chase_at == Vector3.INF or _chase_at.distance_to(want) > 6.0:
		_chase_at = want
	else:
		var kx := 1.0 - exp(-dt * 4.0)
		var kz := 1.0 - exp(-dt * 7.0)
		_chase_at = Vector3(lerpf(_chase_at.x, want.x, kx), lerpf(_chase_at.y, want.y, kz), lerpf(_chase_at.z, want.z, kz))
	cam.position = _chase_at
	# the angled view turns to face your animal from the side
	var yaw := rad_to_deg(atan2(side, back)) if angled else 0.0
	cam.rotation_degrees = Vector3(lerpf(float(fr.pitch), float(low.low_pitch), e), yaw, 0.0)
	if player != null and player.lively and not bool(Save.setting("reduce_motion", false)):
		# lively: the camera rises a little with each hop (it glides, a
		# moment behind) and leans gently into a move to the side
		_chase_bob = lerpf(_chase_bob, sim.hop_height() * 0.35, 1.0 - exp(-dt * 10.0))
		cam.position.y += _chase_bob
		var bank := clampf((want.x - _chase_at.x) * -2.4, -2.2, 2.2)
		_chase_roll = lerpf(_chase_roll, bank, 1.0 - exp(-dt * 6.0))
		cam.rotation_degrees.z = _chase_roll
	_chase_fov()


## Where the camera sits in the view from behind: closer with the lively
## animal, the classic framing without it.
func chase_frame() -> Dictionary:
	if angled:
		return ANGLED
	return CHASE_CLOSE if player != null and player.lively else CHASE


## The view from behind keeps its top-to-bottom angle on every screen (so
## your animal and the rows ahead sit in the same places); a wide screen
## sees more to the sides, up to hmax.
func _chase_fov(aspect := -1.0) -> void:
	var a := aspect if aspect > 0.0 else size.x / maxf(1.0, size.y)
	var v := float(chase_frame().v)
	var h := rad_to_deg(2.0 * atan(tan(deg_to_rad(v) * 0.5) * a))
	if h > float(CHASE.hmax):
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = float(CHASE.hmax)
	else:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.fov = v


## Height of what your animal stands on: the bank, a log's or a turtle's
## back (the top of its model), a stepping stone, or low in the water when
## swimming. Mid-hop, where it's about to land.
func _stand_y() -> float:
	if sim.swimming and not sim.hopping:
		return -0.3
	var cl := sim.cur_lane()
	if sim.hopping:
		if sim.hop_surface == "water":
			return 0.16
		return 0.1 if sim.hop_surface == "stones" else 0.0
	if sim.plat >= 0 and sim.plat < cl.ents.size():
		var n: Node3D = _ents.get("%d:%d" % [sim.row, sim.plat])
		if n != null:
			if not n.has_meta("top"):
				n.set_meta("top", clampf(Models3D._bounds(n, Transform3D.IDENTITY).end.y, -0.12, 0.42))
			var ph := String(Content.hazard(cl.ents[sim.plat].hazard).get("art", {}).get("painter", ""))
			return n.position.y + (0.1 if ph == "boat" else float(n.get_meta("top")))
		return 0.16
	if cl.layout == "falls":
		return 0.1
	return 0.0


## Where a point in the 3D scene shows on screen, in the parent's
## coordinates (for markers drawn over the view).
func screen_point(p: Vector3) -> Vector2:
	if cam.is_position_behind(p):
		return Vector2(-1, -1)
	return cam.unproject_position(p) * scale + position


## Field of view for this screen's shape: at least the profile's side-to-side
## angle, and at least its top-to-bottom angle (a wide screen gets a taller
## view instead of a letterbox), but never so tall on a phone that the edges
## smear (the sides give way first).
func _apply_fov(vw: Dictionary, aspect := -1.0) -> void:
	var a := aspect if aspect > 0.0 else size.x / maxf(1.0, size.y)
	var h := lerpf(float(vw.h[0]), float(vw.h[1]), shade)
	var v_min := lerpf(float(vw.v[0]), float(vw.v[1]), shade)
	var v_of_h := rad_to_deg(2.0 * atan(tan(deg_to_rad(h) * 0.5) / maxf(0.1, a)))
	if v_of_h < v_min:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.fov = v_min
	else:
		if v_of_h > float(vw.vmax):
			h = rad_to_deg(2.0 * atan(tan(deg_to_rad(float(vw.vmax)) * 0.5) * a))
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = h


## The view's angles on screen now, in degrees: (side to side, top to bottom).
func view_angles(aspect := -1.0) -> Vector2:
	var a := aspect if aspect > 0.0 else size.x / maxf(1.0, size.y)
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		return Vector2(cam.fov, rad_to_deg(2.0 * atan(t / a)))
	return Vector2(rad_to_deg(2.0 * atan(t * a)), cam.fov)


func warm_step() -> void:
	if is_visible_in_tree() and _warm_ents():
		return
	var limit := sim.row + 60
	if sim.world.goal_row >= 0:
		limit = mini(limit, sim.world.goal_row)
	while _warm_row <= limit:
		var r := _warm_row
		_warm_row += 1
		var l := sim.world.lane(r)
		if _lanes.has(r):
			continue
		var zr := Vector2i(r, r)
		if l.zone >= 0 and l.zone < sim.world.gen.cover.size():
			zr = sim.world.gen.cover[l.zone]
		var sc := Scenery3D.scene_def(map, l.scene) if l.covered else {}
		if Scenery3D.warm_row(l, sc, pal, Draw.detail, zr, _open_trees, _open_plants, _banks(l)):
			return


## Moving things are built once per kind and size, then reused: a log that
## drifts out of range is hidden and handed to the next log of that length,
## so hopping forward rarely builds anything.
func _take_ent(l: Lane, e: Ent) -> Node3D:
	var key := "%s:%.2f" % [e.hazard, e.length]
	var pool: Array = _ent_pool.get(key, [])
	if not pool.is_empty():
		var reused: Node3D = pool.pop_back()
		_pool_order.erase(reused)
		reused.visible = true
		return reused
	ents_missed += 1
	return _new_ent(l, e, key)


func _new_ent(l: Lane, e: Ent, key: String) -> Node3D:
	var n := _build_ent(l, e)
	_bake(n, key)
	ents_built += 1
	n.set_meta("pool", key)
	world3.add_child(n)
	return n


func _warm_ents() -> bool:
	if world3 == null:
		return false
	var need := {}
	for r in [sim.row + AHEAD + 1, sim.row + AHEAD + 2]:
		var l := sim.world.lane(r)
		for e in l.ents:
			var key := "%s:%.2f" % [e.hazard, e.length]
			need[key] = int(need.get(key, 0)) + 1
			if (_ent_pool.get(key, []) as Array).size() < mini(int(need[key]), POOL_MAX):
				_give_ent(_new_ent(l, e, key))
				return true
	return false


func _give_ent(n: Node3D) -> void:
	var key := String(n.get_meta("pool", ""))
	var pool: Array = _ent_pool.get(key, [])
	if key == "" or pool.size() >= POOL_MAX:
		n.queue_free()
		return
	n.visible = false
	pool.append(n)
	_ent_pool[key] = pool
	_pool_order.append(n)
	if _pool_order.size() > POOL_TOTAL:
		var old: Node3D = _pool_order.pop_front()
		(_ent_pool[String(old.get_meta("pool"))] as Array).erase(old)
		old.queue_free()


func _prune(d: Dictionary, seen: Dictionary) -> void:
	for k in d.keys():
		if not seen.has(k):
			d[k].queue_free()
			d.erase(k)


# ------------------------------------------------------------------ building blocks

func mat(c: Color, emissive := false) -> StandardMaterial3D:
	var key := c.to_html() + ("e" if emissive else "")
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.8
	_mats[key] = m
	return m


## High-definition ground (not on Low): turf, a rutted road, the litter of the
## forest floor or wet rock, shaded per pixel (assets/shaders/ground3d).
## kind: 0 grass, 1 dirt, 2 forest floor, 3 rock.
func ground_mat(kind: int, a: Color, b: Color, lu := 0.0) -> Material:
	if _grain == null or not RemoteConfig.enabled("hd_terrain"):
		return surface(a, [0.5, 0.35, 0.8, 0.6][kind])
	var key := "g3d%d%s%s%.2f" % [kind, a.to_html(), b.to_html(), lu]
	if _mats.has(key):
		return _mats[key]
	if _ground3d == null:
		_ground3d = load("res://assets/shaders/ground3d.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _ground3d
	m.set_shader_parameter("n_soft", Terrain.soft())
	m.set_shader_parameter("n_fine", Terrain.fine())
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("base", a)
	m.set_shader_parameter("alt", b)
	m.set_shader_parameter("soil", color("ground").darkened(0.15))
	m.set_shader_parameter("accent", color("accent", "#f6d43a"))
	m.set_shader_parameter("leaf", color("canopy", "#1e5a2a"))
	m.set_shader_parameter("wet", float(_style.get("wet", 0.0)))
	m.set_shader_parameter("moss", float(_style.get("moss", 0.0)))
	m.set_shader_parameter("dry", float(_style.get("dry", 0.0)))
	m.set_shader_parameter("hq", 1.0 if Gfx.level() == "high" else 0.0)
	m.set_shader_parameter("lush", lu)
	_mats[key] = m
	return m


## High-definition water for one row (not on Low): swells and chop drifting
## with this row's current, the sky mirrored at low angles, the bed through
## the shallows and foam at the banks (assets/shaders/water3d).
func water_mat(l: Lane) -> Material:
	if _grain == null or not RemoteConfig.enabled("hd_terrain"):
		return surface(color("water"), 0.22, true)
	var up := 1 if sim.world.lane(l.row + 1).type == "water" else 0
	var down := 1 if l.row > 0 and sim.world.lane(l.row - 1).type == "water" else 0
	var flow := snappedf((l.speed if l.speed != 0.0 else 0.4) * (1.6 if l.fast else 1.0) * 0.5, 0.05)
	var key := "w3d%d%d%.2f%s" % [up, down, flow, l.fast]
	if _mats.has(key):
		return _mats[key]
	if _water3d == null:
		_water3d = load("res://assets/shaders/water3d.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _water3d
	m.set_shader_parameter("n_soft", Terrain.soft())
	m.set_shader_parameter("n_fine", Terrain.fine())
	m.set_shader_parameter("base", color("water"))
	m.set_shader_parameter("deep", color("water_deep"))
	m.set_shader_parameter("foam", color("foam"))
	m.set_shader_parameter("bed", color("ground"))
	m.set_shader_parameter("sky", _sky.lightened(0.2))
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("up", up)
	m.set_shader_parameter("down", down)
	m.set_shader_parameter("murk", clampf(float(_style.get("wet", 0.0)) * 0.8, 0.0, 1.0))
	m.set_shader_parameter("rapids", 1.0 if l.fast else 0.0)
	m.set_shader_parameter("hq", 1.0 if Gfx.level() == "high" else 0.0)
	_mats[key] = m
	_water_mats.append(m)
	return m


## A textured surface: the shared grain multiplied into the colour, mapped
## in world space so tiles line up. Water gets a glossy, drifting finish.
func surface(c: Color, uv := 0.35, water := false) -> StandardMaterial3D:
	var key := "surf%s:%.2f:%s" % [c.to_html(), uv, water]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.18 if water else 0.92
	if water:
		m.metallic_specular = 0.8
	if _grain:
		m.albedo_texture = _grain
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * uv
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if _normal:
			# fine bumps that catch the light: soil grit, turf, ripples on water
			m.normal_enabled = true
			m.normal_texture = _normal
			m.normal_scale = 0.35 if water else 0.8
		if water:
			_water_mats.append(m)
	_mats[key] = m
	return m


func _mi(mesh: Mesh, c: Color, pos: Vector3, parent: Node3D, rot := Vector3.ZERO, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c, emissive)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func box(size: Vector3, c: Color, pos: Vector3, parent: Node3D, rot := Vector3.ZERO, emissive := false) -> MeshInstance3D:
	var key := "b%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _mi(_meshes[key], c, pos, parent, rot, emissive)


func sph(r: float, c: Color, pos: Vector3, parent: Node3D, scale := Vector3.ONE) -> MeshInstance3D:
	var key := "s%.2f" % r
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = _seg
		m.rings = maxi(5, _seg / 2)
		_meshes[key] = m
	var mi := _mi(_meshes[key], c, pos, parent)
	mi.scale = scale
	return mi


func cyl(r: float, h: float, c: Color, pos: Vector3, parent: Node3D, rot := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var key := "c%.2f:%.2f:%.2f" % [r, h, top]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = r if top < 0.0 else top
		m.bottom_radius = r
		m.height = h
		m.radial_segments = _seg
		_meshes[key] = m
	return _mi(_meshes[key], c, pos, parent, rot)


func torus(inner: float, outer: float, c: Color, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var key := "t%.2f:%.2f" % [inner, outer]
	if not _meshes.has(key):
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = maxi(12, _seg + 4)
		m.ring_segments = maxi(6, _seg / 2)
		_meshes[key] = m
	return _mi(_meshes[key], c, pos, parent)


static func hc(cl: Dictionary, key: String, fallback := "#888888") -> Color:
	return Color(String(cl.get(key, fallback)))


# ------------------------------------------------------------------ lanes

func _build_lane(l: Lane, r: int) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, 0, -r)
	world3.add_child(n)
	var alt := r % 2 == 0
	var rng := RandomNumberGenerator.new()
	rng.seed = l.deco + r * 13
	match l.type:
		"water":
			box(Vector3(26, 0.3, 1.0), color("water"), Vector3(MID, -0.27, 0), n).material_override = water_mat(l)
		"ground":
			var dc := color("ground_alt" if alt else "ground")
			box(Vector3(26, 0.3, 1.0), dc, Vector3(MID, -0.15, 0), n).material_override = ground_mat(1, dc.darkened(0.08), dc.lightened(0.08))
			_trade_road(n, rng)
		_:
			var g := color("safe_alt" if alt else "safe")
			if l.goal:
				box(Vector3(26, 0.3, 1.0), color("goal", "#9cf06a"), Vector3(MID, -0.15, 0), n, Vector3.ZERO, true)
			elif l.layout == "falls":
				# a rocky lip with dry, mossy stones; the river pours over the rest
				var fh := Content.hazard(String(l.tiles.values()[0].hazard)) if not l.tiles.is_empty() else {}
				var fc: Dictionary = fh.get("art", {}).get("colors", {})
				var rock := hc(fc, "rock", "#6a6e60")
				box(Vector3(26, 0.3, 1.0), rock.darkened(0.3), Vector3(MID, -0.2, 0), n).material_override = ground_mat(3, rock.darkened(0.36), rock.darkened(0.16))
				for cc in Lane.COLS:
					if not l.tiles.has(cc):
						sph(0.47, rock, Vector3(cc + 0.5, -0.12, 0), n, Vector3(1.0, 0.42, 0.95))
						sph(0.3, hc(fc, "moss", "#4f8a3a"), Vector3(cc + 0.42, 0.04, -0.1), n, Vector3(1.0, 0.3, 0.8))
			elif l.covered:
				# forest floor under the canopy: darker, browner, leaf litter
				var floor_c := g.darkened(0.3).lerp(Color("2e4a22"), 0.35)
				var litter_c := floor_c.lerp(Color("4a3a24"), 0.35)
				box(Vector3(26, 0.3, 1.0), floor_c, Vector3(MID, -0.15, 0), n).material_override = ground_mat(2, litter_c.darkened(0.1), litter_c.lerp(Color("5a4428"), 0.5))
			else:
				var turf := g.lerp(Color("5a7a3a"), 0.32).darkened(0.22)
				box(Vector3(26, 0.3, 1.0), g, Vector3(MID, -0.15, 0), n).material_override = ground_mat(0, turf.darkened(0.05), turf.lightened(0.08).lerp(Color(0.62, 0.72, 0.2), 0.08), Terrain.lush(r))
	for col in l.tiles:
		var tile: Dictionary = l.tiles[col]
		var hz := Content.hazard(String(tile.hazard))
		var tc: Dictionary = hz.get("art", {}).get("colors", {})
		var x := float(col) + 0.5
		match String(tile.kind):
			"gap":
				if l.layout == "falls":
					# white water rushing across the ledge towards you and
					# pouring over its near lip, foam boiling where it goes over
					box(Vector3(1.0, 0.1, 1.0), hc(tc, "pool", "#2a6a8a"), Vector3(x, -0.08, 0), n)
					var rush := MeshInstance3D.new()
					var pm := PlaneMesh.new()
					pm.size = Vector2(1.0, 1.0)
					rush.mesh = pm
					rush.material_override = Scenery3D.falling_water_material()
					rush.position = Vector3(x, -0.02, 0)
					n.add_child(rush)
					var lip := MeshInstance3D.new()
					var qm := QuadMesh.new()
					qm.size = Vector2(1.0, 0.5)
					lip.mesh = qm
					lip.material_override = Scenery3D.falling_water_material()
					lip.position = Vector3(x, -0.27, 0.5)
					n.add_child(lip)
					for k in 3:
						sph(0.13, Color(1, 1, 1), Vector3(x - 0.32 + k * 0.32, 0.0, 0.42), n, Vector3(1.5, 0.45, 0.8))
					sph(0.1, Color(0.92, 0.97, 1.0), Vector3(x + 0.1, 0.02, -0.4), n, Vector3(2.6, 0.3, 0.6))
				else:
					box(Vector3(0.98, 0.04, 0.98), hc(tc, "body").darkened(0.5), Vector3(x, 0.01, 0), n)
					box(Vector3(1.0, 0.03, 0.06), hc(tc, "edge"), Vector3(x, 0.02, -0.48), n)
			"brush" when String(hz.get("art", {}).get("painter", "")) == "boulders" and Models3D.has_model(String(Content.models.get("tiles", {}).get("boulders", {}).get("model", ""))) and Draw.detail > 0:
				var bd: Dictionary = Content.models.tiles.boulders
				n.add_child(Scenery3D.model_node({"model": String(bd.model), "pos": Vector3(x, 0.0, rng.randf_range(-0.1, 0.1)), "yaw": rng.randf() * TAU, "height": float(bd.height) * rng.randf_range(0.85, 1.1)}))
			"brush" when String(hz.get("art", {}).get("painter", "")) == "boulders":
				for k in 3:
					var br := 0.3 if k == 1 else 0.24
					sph(br, hc(tc, "body").lightened(0.04 * k), Vector3(x - 0.24 + k * 0.24, br * 0.7, (k % 2) * 0.12 - 0.06), n, Vector3(1.0, 0.85, 1.0))
					sph(br * 0.7, hc(tc, "moss"), Vector3(x - 0.26 + k * 0.24, br * 1.25, (k % 2) * 0.12 - 0.08), n, Vector3(1.0, 0.35, 1.0))
			"brush":
				for k in 3:
					sph(0.3, hc(tc, "body").lightened(0.06 * k), Vector3(x - 0.2 + k * 0.2, 0.25 + (k % 2) * 0.1, rng.randf_range(-0.15, 0.15)), n)
			"quicksand":
				cyl(0.44, 0.02, hc(tc, "body"), Vector3(x, 0.01, 0), n)
				torus(0.15, 0.22, hc(tc, "swirl"), Vector3(x, 0.025, 0), n)
	if l.covered:
		var zr := Vector2i(r, r)
		if l.zone >= 0 and l.zone < sim.world.gen.cover.size():
			zr = sim.world.gen.cover[l.zone]
		n.add_child(Scenery3D.build_lane(l, Scenery3D.scene_def(map, l.scene), pal, Draw.detail, zr))
	else:
		# grass tufts, flowers and the trees along the sides: one mesh a row
		var open := Scenery3D.open_lane(l, pal, Draw.detail, _open_trees, _open_plants, _banks(l))
		if open:
			n.add_child(open)
	if not l.effect.is_empty():
		_build_lane_fx(l, n)
	_critters(l, n)
	_roadside(l, n, rng)
	return n


## Which edges of an open row meet water (1 the far edge, 2 the near one).
func _banks(l: Lane) -> int:
	var b := 0
	if sim.world.lane(l.row + 1).type == "water":
		b |= 1
	if l.row > 0 and sim.world.lane(l.row - 1).type == "water":
		b |= 2
	return b


## A trade road: two worn wheel ruts with a grassy hump between, gravel
## shoulders, the odd pothole and tyre-churned mud, so it reads as a real
## route that carries goods.
func _trade_road(n: Node3D, rng: RandomNumberGenerator) -> void:
	# one mesh: two wheel ruts, the grassy hump between, gravel shoulders, potholes
	var dirt := color("ground")
	var k := Scenery3D.Kit.new()
	for z in [-0.2, 0.2]:
		k.box(Scenery3D.xf(Vector3(MID, 0.004, z)), Vector3(26, 0.012, 0.16), dirt.darkened(0.28))
	k.box(Scenery3D.xf(Vector3(MID, 0.003, 0.0)), Vector3(26, 0.01, 0.12), dirt.lerp(color("safe"), 0.35).darkened(0.1))
	for z2 in [-0.47, 0.47]:
		k.box(Scenery3D.xf(Vector3(MID, 0.005, z2)), Vector3(26, 0.014, 0.06), dirt.lightened(0.18))
	if Draw.detail > 0:
		for i in 3:
			var px := rng.randf_range(-0.5, 9.5)
			k.disc(Scenery3D.xf(Vector3(px, 0.012, [-0.2, 0.2][i % 2])), rng.randf_range(0.08, 0.14), dirt.darkened(0.45), 10)
	var mi := MeshInstance3D.new()
	mi.name = "Ruts"
	mi.mesh = k.mesh()
	mi.material_override = Scenery3D.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


## Goods by a trade road (on the bank beside it, outside the play columns):
## crates, coffee and cacao sacks, barrels and banana bunches; every few rows
## a market stall with an awning, or a signpost to the market or the port.
## All one mesh ("Goods"), plus the sign's text and a bee at the fruit.
func _roadside(l: Lane, n: Node3D, rng: RandomNumberGenerator) -> void:
	if l.type != "safe" or l.goal or l.covered or Draw.detail <= 0:
		return
	var near_road := sim.world.lane(l.row - 1).type == "ground" or sim.world.lane(l.row + 1).type == "ground"
	if not near_road:
		return
	var wood := Color("8a6038")
	var sack := Color("c8b07a")
	var fruit := [Color("f2a83a"), Color("e8442a"), Color("f6d43a"), Color("7ac03a")]
	var k := Scenery3D.Kit.new()
	for side in [-1.0, 1.0]:
		var x0 := -0.9 if side < 0.0 else 9.9
		var kind := (l.deco / (3 if side < 0.0 else 5)) % 4
		match kind:
			0:
				# a stack of crates, one open with fruit
				for c in 3:
					var cp := Vector3(x0 + side * 0.05 * c, (0.26 if c == 2 else 0.0), -0.18 + (c % 2) * 0.34)
					k.box(Scenery3D.xf(cp + Vector3(0, 0.13, 0), deg_to_rad(rng.randf_range(-12, 12))), Vector3(0.32, 0.26, 0.3), wood.darkened(0.08 * c), wood.lightened(0.08))
				for f in 5:
					k.blob(Scenery3D.xf(Vector3(x0 + rng.randf_range(-0.1, 0.1), 0.42, 0.16 + rng.randf_range(-0.08, 0.08))), Vector3.ONE * 0.05, fruit[f % 3], 7)
			1:
				# sacks of coffee and cacao beans
				for c2 in 4:
					k.blob(Scenery3D.xf(Vector3(x0 + side * (c2 / 2) * 0.22, 0.12 + (0.18 if c2 == 3 else 0.0), -0.2 + (c2 % 2) * 0.32)), Vector3(0.15, 0.12, 0.18), sack.darkened(0.06 * (c2 % 2)), 9, 0.15)
			2:
				# barrels and a banana bunch on a pallet
				k.box(Scenery3D.xf(Vector3(x0, 0.025, 0.0)), Vector3(0.6, 0.05, 0.5), wood.lightened(0.1))
				for c3 in 2:
					var bc := Color("5a3a22").lightened(0.1 * c3)
					k.cylinder(Scenery3D.xf(Vector3(x0 - 0.15 + c3 * 0.3, 0.05, -0.05)), 0.14, 0.14, 0.36, bc, bc.lightened(0.1), 12)
					k.disc(Scenery3D.xf(Vector3(x0 - 0.15 + c3 * 0.3, 0.41, -0.05)), 0.14, bc.lightened(0.15), 12)
				for b in 6:
					k.cylinder(Scenery3D.xf(Vector3(x0 + rng.randf_range(-0.15, 0.15), 0.06, 0.2 + rng.randf_range(-0.06, 0.06)), 0.0, deg_to_rad(rng.randf_range(-30, 30)), deg_to_rad(rng.randf_range(50, 80))), 0.025, 0.02, 0.16, Color("f0d040"), Color("d8c030"), 6)
			3:
				if (l.row / 2) % 2 == 0:
					# a market stall: posts, a striped awning, goods on the counter
					var awn := [Color("d8442a"), Color("f2e2b0")]
					for px in [-0.35, 0.35]:
						for pz in [-0.35, 0.35]:
							k.cylinder(Scenery3D.xf(Vector3(x0 + px, 0.0, pz)), 0.025, 0.025, 1.05, wood, wood, 6)
					for st in 4:
						k.box(Scenery3D.xf(Vector3(x0 - 0.3 + st * 0.2, 1.06, 0.0), 0.0, 0.0, deg_to_rad(-side * 8)), Vector3(0.2, 0.03, 0.84), awn[st % 2])
					k.box(Scenery3D.xf(Vector3(x0, 0.5, 0.0)), Vector3(0.78, 0.06, 0.7), wood.lightened(0.15))
					for f2 in 8:
						k.blob(Scenery3D.xf(Vector3(x0 + rng.randf_range(-0.3, 0.3), 0.58, rng.randf_range(-0.25, 0.25))), Vector3.ONE * 0.06, fruit[f2 % 4], 7)
					_bee(n, Vector3(x0, 0.8, 0.0), l.deco + 3)
				else:
					# a signpost to where the goods are going
					k.cylinder(Scenery3D.xf(Vector3(x0, 0.0, 0.0)), 0.03, 0.03, 1.1, wood, wood, 6)
					k.box(Scenery3D.xf(Vector3(x0, 1.05, -0.02)), Vector3(0.62, 0.16, 0.03), wood.lightened(0.05))
					var places := ["MARKET", "PORT", "SAWMILL", "CO-OP", "TRADING POST"]
					var sign := Label3D.new()
					sign.text = "%s %d km" % [places[l.deco % places.size()], 1 + l.deco % 9]
					sign.font_size = 42
					sign.pixel_size = 0.004
					sign.outline_size = 10
					sign.modulate = Color("fff6d8")
					sign.outline_modulate = Color("3a2412")
					sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
					sign.position = Vector3(x0, 1.05, 0.0)
					n.add_child(sign)
	if k.v.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Goods"
	mi.mesh = k.mesh()
	mi.material_override = Scenery3D.material()
	n.add_child(mi)


## A honeybee working the fruit at a market stall (High graphics only).
func _bee(n: Node3D, home: Vector3, salt: int) -> void:
	if Draw.detail < 2:
		return
	var b := Critters3D.bee(0.11, true)
	b.position = home
	b.set_meta("kind", "bee")
	b.set_meta("phase", float(salt % 97) * 0.37)
	b.set_meta("home", home)
	n.add_child(b)
	var list: Array = n.get_meta("critters") if n.has_meta("critters") else []
	list.append(b)
	n.set_meta("critters", list)


## Harmless wildlife on a bank, matching the bird's-eye view: the map's
## "trail_critters" (frogs, crabs, butterflies, birds, lizards, beetles).
func _critters(l: Lane, n: Node3D) -> void:
	if l.type != "safe" or l.goal or l.layout != "" or Draw.detail <= 0:
		return
	var list: Array = sim.world.map.get("trail_critters", [])
	if list.is_empty():
		return
	var made := []
	# later levels: a little more life on the banks
	for k in mini(int(l.deco % 5), 2 + (1 if Terrain.lush(l.row) >= 0.55 else 0)):
		var cr: Dictionary = list[(l.deco / 7 + k * 3) % list.size()]
		var col := int((l.deco / 13 + k * 4) % Lane.COLS)
		if l.tiles.has(col):
			continue
		var kind := String(cr.get("kind", "frog"))
		var cc := Color(String(cr.get("color", "#5aaa3a")))
		var c := Node3D.new()
		c.position = Vector3(col + 0.5, 0.0, (k - 0.5) * 0.3)
		n.add_child(c)
		match kind:
			"frog":
				sph(0.08, cc, Vector3(0, 0.06, 0), c, Vector3(1.0, 0.75, 1.1))
				for s in [-1.0, 1.0]:
					sph(0.025, Color("1a140c"), Vector3(s * 0.04, 0.11, -0.05), c)
			"crab":
				sph(0.08, cc, Vector3(0, 0.05, 0), c, Vector3(1.3, 0.55, 1.0))
				for s in [-1.0, 1.0]:
					sph(0.04, cc.lightened(0.15), Vector3(s * 0.08, 0.07, -0.08), c)
				if cc.r < 0.7:
					sph(0.07, Color("d8c8a0"), Vector3(0, 0.1, 0.02), c)
			"butterfly":
				c.position.y = 0.45
				if Monarch3D.on():
					# a monarch: one mesh, the wings flap in its shader
					var mn := MeshInstance3D.new()
					mn.name = "Monarch"
					mn.mesh = Monarch3D.mesh(0.24 * Monarch3D.GROW)
					mn.material_override = Monarch3D.material()
					mn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mn.set_instance_shader_parameter("flap_seed", float((l.deco + k) % 97) * 0.61)
					# monarchs in the Americas, the jungle's own colour elsewhere
					Monarch3D.paint(mn, cc, cc.darkened(0.75))
					c.add_child(mn)
				else:
					for s in [-1.0, 1.0]:
						var wing := box(Vector3(0.12, 0.01, 0.1), cc, Vector3(s * 0.06, 0, 0), c)
						wing.name = "WingL" if s < 0 else "WingR"
			"bird":
				# a small bird perched upright, wings folded, long tail down
				var pb := Critters3D.bird(0.45, cc, cc.lightened(0.25), cc.darkened(0.35))
				Critters3D.perch(pb)
				pb.position.y = 0.12
				c.add_child(pb)
			"lizard":
				sph(0.06, cc, Vector3(0, 0.03, 0), c, Vector3(1.8, 0.5, 0.7))
				sph(0.035, cc.lightened(0.1), Vector3(0.11, 0.04, 0), c)
			_:
				sph(0.04, cc, Vector3(0, 0.03, 0), c, Vector3(1.2, 0.7, 1.0))
		c.set_meta("kind", kind)
		if kind in ["frog", "crab", "bird", "lizard"]:
			c.set_meta("face", "critter")
			c.set_meta("face_y", 0.32 if kind == "bird" else 0.14)
		c.set_meta("phase", float((l.deco + k) % 97) * 0.37)
		c.set_meta("home", c.position)
		made.append(c)
	if not made.is_empty():
		n.set_meta("critters", made)


func _animate_critters(list: Array, tt: float) -> void:
	for c in list:
		var node := c as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var ph := float(node.get_meta("phase"))
		var home: Vector3 = node.get_meta("home")
		match String(node.get_meta("kind")):
			"frog":
				node.position = home + Vector3(sin(tt * 0.21 + ph) * 0.08, pow(maxf(0.0, sin(tt * 1.3 + ph)), 6) * 0.12, 0)
			"crab":
				node.position = home + Vector3(sin(tt * 0.9 + ph) * 0.18, 0, 0)
			"butterfly":
				node.position = home + Vector3(sin(tt * 0.7 + ph) * 0.3, sin(tt * 1.7 + ph) * 0.06, cos(tt * 0.9 + ph * 1.3) * 0.18)
				if node.has_node("Monarch"):
					# it faces the way it flies; the shader beats the wings
					node.rotation.y = Monarch3D.heading(Vector3(cos(tt * 0.7 + ph) * 0.21, 0.0, -sin(tt * 0.9 + ph * 1.3) * 0.162))
				else:
					var flap := sin(tt * 12.0 + ph) * 1.1
					(node.get_node("WingL") as Node3D).rotation.z = flap
					(node.get_node("WingR") as Node3D).rotation.z = -flap
			"bird":
				node.position = home + Vector3(0, sin(tt * 3.0 + ph) * 0.01, 0)
				node.rotation.y = sin(tt * 0.6 + ph) * 0.8
			"lizard":
				var dart := fposmod(tt * 0.4 + ph, 1.0)
				node.position = home + Vector3((0.2 if dart > 0.5 else -0.2), 0, 0)
			"bee":
				# loops over the fruit, darting, wings a blur
				var a := tt * 1.6 + ph
				node.position = home + Vector3(sin(a) * 0.22, sin(a * 2.3) * 0.06, cos(a * 0.8) * 0.2)
				node.rotation.y = -a + PI * 0.5
				Critters3D.bee_beat(node, tt)


func _build_lane_fx(l: Lane, n: Node3D) -> void:
	var fx := Node3D.new()
	fx.name = "Fx"
	n.add_child(fx)
	var hz := Content.hazard(String(l.effect.hazard))
	var cl: Dictionary = hz.get("art", {}).get("colors", {})
	match String(l.effect.kind):
		"fire":
			for i in 5:
				sph(0.3, Color(0.4, 0.4, 0.4, 0.5), Vector3(i * 2.0 + 0.5, 0.5, 0), fx).set_meta("smoke", true)
			for i in 10:
				cyl(0.18, 0.7, hc(cl, "body"), Vector3(i + 0.5, 0.35, sin(i * 2.1) * 0.2), fx, Vector3.ZERO, 0.0).set_meta("flame", i)
		"tide":
			box(Vector3(14.0, 0.06, 1.0), Color(hc(cl, "body"), 0.85), Vector3(MID, -0.2, 0), fx).set_meta("water", true)
		"mudslide":
			box(Vector3(14.0, 0.05, 1.0), hc(cl, "body"), Vector3(MID, 0.02, 0), fx).set_meta("mud", true)


func _update_lane_fx(l: Lane, n: Node3D) -> void:
	if l.effect.is_empty():
		return
	var fx: Node3D = n.get_node_or_null("Fx")
	if fx == null:
		return
	var st := l.effect_state(sim.vt)
	var k := float(st[1])
	for c in fx.get_children():
		var mi := c as Node3D
		if mi.has_meta("smoke"):
			mi.visible = st[0] == "warn"
			mi.scale = Vector3.ONE * (0.6 + k * 0.6)
			mi.position.y = 0.3 + k * 0.6
		elif mi.has_meta("flame"):
			mi.visible = st[0] == "active"
			mi.scale = Vector3(1.0, 0.7 + 0.35 * sin(t * 14.0 + int(mi.get_meta("flame")) * 1.7), 1.0)
		elif mi.has_meta("water"):
			mi.visible = st[0] in ["warn", "active"]
			mi.position.y = -0.2 + (0.22 * k if st[0] == "warn" else 0.22)
		elif mi.has_meta("mud"):
			mi.visible = st[0] == "active"
			mi.position.z = 0.5 * k - 0.25


# ------------------------------------------------------------------ moving things

func _build_ent(l: Lane, e: Ent) -> Node3D:
	var hz := Content.hazard(e.hazard)
	var cl: Dictionary = hz.get("art", {}).get("colors", {})
	var L := e.length
	var n := Node3D.new()
	var body := hc(cl, "body")
	# a detailed model where there is one (content/models.json)
	var md := Models3D.model_def(e.hazard, String(hz.get("art", {}).get("painter", "")))
	if not md.is_empty() and String(hz.get("art", {}).get("painter", "")) in ["log", "roll_log"]:
		# a detailed log, centred on a spinning axle so rolling logs roll
		var spin := Node3D.new()
		spin.name = "Spin"
		var rad := float(md.get("thick", 0.42)) * 0.5
		spin.position.y = rad - float(md.get("sink", 0.0)) if hz.kind == "platform" else 0.3
		n.add_child(spin)
		var dd: Dictionary = md.duplicate()
		dd["center"] = true
		spin.add_child(Models3D.creature(dd, L))
		if hz.kind != "platform":
			n.set_meta("roll", true)
		n.set_meta("platform", e.platform)
		return n
	if not md.is_empty():
		var mdl := Models3D.creature(md, L * float(md.get("length", 0.95)))
		mdl.position.y = -float(md.get("sink", 0.0))
		n.add_child(mdl)
		if String(hz.get("art", {}).get("painter", "")) == "soldier_ant":
			# the ant's wedge of cheese, held out in front
			var ch := box(Vector3(0.16, 0.1, 0.16), hc(cl, "cheese", "#ffd23a"), Vector3(L * 0.52, 0.14, 0), n, Vector3(0, 45, 0))
			ch.name = "Cheese"
		if SillyFaces.is_animal(String(hz.get("art", {}).get("painter", ""))):
			n.set_meta("face", "model")
			n.set_meta("head", Content.models.get("faces", {}).get(String(md.model), [0.9, 0.78]))
		if md.has("hop"):
			n.set_meta("hop", float(md.hop))
		else:
			n.set_meta("bob", float(md.get("bob", 1.0)))
		# real steps: the legs move in the model's shader (content/walk.json)
		var steps := Walk3D.setup(mdl, md, e.hazard, String(hz.get("art", {}).get("painter", "")), L * float(md.get("length", 0.95)))
		if not steps.is_empty():
			n.set_meta("steps", steps)
		n.set_meta("hazard", e.hazard)
		n.set_meta("model_y", mdl.position.y)
		n.set_meta("platform", e.platform)
		return n
	match String(hz.get("art", {}).get("painter", "")):
		"giraffe":
			# built in the game, with a neck that swings and legs that step
			var gir := Critters3D.giraffe(L * 2.3)
			gir.name = "Giraffe"
			n.add_child(gir)
			n.set_meta("giraffe", true)
			n.set_meta("face", "giraffe")
			n.set_meta("gscale", L * 2.3 / 3.0)
		"kangaroo":
			# the simple kangaroo (Low graphics): body, head, ears, big feet, tail
			var kh := Node3D.new()
			kh.name = "Model"
			n.add_child(kh)
			sph(0.2, body, Vector3(0, 0.42, 0), kh, Vector3(0.9, 1.3, 0.8))
			sph(0.11, body.darkened(0.05), Vector3(L * 0.2, 0.72, 0), kh, Vector3(1.4, 0.9, 0.9))
			for ez in [-0.05, 0.05]:
				sph(0.05, body.darkened(0.15), Vector3(L * 0.12, 0.86, ez), kh, Vector3(0.6, 1.6, 0.5))
				box(Vector3(0.3, 0.05, 0.07), hc(cl, "dark"), Vector3(0.0, 0.04, ez * 2.4), kh)
			cyl(0.06, L * 0.6, body.darkened(0.1), Vector3(-L * 0.38, 0.22, 0), kh, Vector3(0, 0, 70))
			n.set_meta("hop", 0.5)
			n.set_meta("model_y", 0.0)
		"truck":
			box(Vector3(L * 0.68, 0.5, 0.62), body, Vector3(-L * 0.15, 0.36, 0), n)
			box(Vector3(L * 0.26, 0.68, 0.6), hc(cl, "cab"), Vector3(L * 0.36, 0.45, 0), n)
			box(Vector3(0.04, 0.25, 0.46), Color("9fd0e8"), Vector3(L * 0.49, 0.6, 0), n)
			_lights(n, L * 0.5, 0.3, 0.2)
			for k in 2:
				cyl(0.13, L * 0.62, hc(cl, "cargo").lightened(0.08 * k), Vector3(-L * 0.15, 0.7, -0.13 + k * 0.26), n, Vector3(0, 0, 90))
		"jeep":
			box(Vector3(L, 0.42, 0.62), body, Vector3(0, 0.3, 0), n)
			box(Vector3(L * 0.5, 0.26, 0.56), hc(cl, "roof"), Vector3(-L * 0.08, 0.62, 0), n)
			box(Vector3(0.04, 0.22, 0.5), Color("9fd0e8"), Vector3(L * 0.18, 0.6, 0), n)
			_lights(n, L * 0.5, 0.3, 0.22)
		"tractor":
			box(Vector3(L * 0.55, 0.4, 0.62), hc(cl, "cargo").darkened(0.35), Vector3(-L * 0.2, 0.3, 0), n)
			for k2 in 6:
				sph(0.1, hc(cl, "cargo"), Vector3(-L * 0.4 + k2 * L * 0.08, 0.55, sin(k2) * 0.15), n)
			box(Vector3(L * 0.32, 0.6, 0.5), body, Vector3(L * 0.3, 0.42, 0), n)
			cyl(0.3, 0.14, Color("1a1a1a"), Vector3(L * 0.22, 0.3, -0.33), n, Vector3(90, 0, 0))
			cyl(0.3, 0.14, Color("1a1a1a"), Vector3(L * 0.22, 0.3, 0.33), n, Vector3(90, 0, 0))
		"cart":
			box(Vector3(L * 0.5, 0.4, 0.6), body, Vector3(-L * 0.2, 0.35, 0), n)
			sph(0.22, hc(cl, "animal"), Vector3(L * 0.3, 0.45, 0), n, Vector3(1.6, 1.0, 1.0))
			sph(0.12, hc(cl, "animal").darkened(0.1), Vector3(L * 0.48, 0.55, 0), n)
			# the zebu leans into the yoke on short, even steps
			var legs_c := _simple_legs(n, e, hz, 0.2, 0.36, 0.11, 0.05, hc(cl, "animal").darkened(0.15), L * 0.3)
			if not legs_c:
				box(Vector3(0.4, 0.25, 0.25), hc(cl, "animal").darkened(0.3), Vector3(L * 0.3, 0.12, 0), n)
		"scooter":
			box(Vector3(L * 0.9, 0.25, 0.22), body, Vector3(0, 0.3, 0), n)
			_lights(n, L * 0.45, 0.35, 0.0)
			sph(0.15, hc(cl, "rider"), Vector3(0, 0.62, 0), n)
		"herd", "runner", "lizard", "elephant":
			var big := 1.0
			if hz.art.painter == "elephant":
				big = 1.8
			var bc := body
			var hcol := body.darkened(0.08)
			if hz.art.painter == "runner":
				hcol = hc(cl, "neck")
			sph(0.24 * big, bc, Vector3(0, 0.3 * big, 0), n, Vector3(L * 0.9 / (0.48 * big), 0.9, 1.0))
			var hy := (0.4 if hz.art.painter != "runner" else 0.65) * big
			sph(0.13 * big, hcol, Vector3(L * 0.45, hy, 0), n)
			for ez3 in [-1.0, 1.0]:
				sph(0.028 * big, Color("140d08"), Vector3(L * 0.45 + 0.09 * big, hy + 0.04 * big, ez3 * 0.07 * big), n)
			if hz.art.painter == "elephant":
				for ez in [-0.3, 0.3]:
					sph(0.2, hc(cl, "ear"), Vector3(L * 0.38, 0.6, ez), n, Vector3(0.3, 1.0, 1.0))
				cyl(0.06, 0.5, body, Vector3(L * 0.55, 0.3, 0), n)
			if not _simple_legs(n, e, hz, L * 0.28, 0.24 * big, 0.12 * big, 0.045 * big, bc.darkened(0.2)):
				box(Vector3(L * 0.6, 0.2 * big, 0.3 * big), bc.darkened(0.3), Vector3(0, 0.1 * big, 0), n)
		"ants":
			sph(0.08, body, Vector3(0, 0.08, 0), n, Vector3(2.0, 1.0, 1.0))
			box(Vector3(0.18, 0.02, 0.12), hc(cl, "leaf"), Vector3(0.05, 0.22, 0), n, Vector3(0, 0, 25))
		"soldier_ant":
			Models3D.soldier_ant(n, L, cl)
		"crab":
			# a land crab: wide shell, raised claws, legs splayed to the sides
			sph(L * 0.36, body, Vector3(0, 0.16, 0), n, Vector3(1.0, 0.45, 0.8))
			sph(L * 0.2, body.lightened(0.18), Vector3(-L * 0.05, 0.24, 0), n, Vector3(1.0, 0.3, 0.7))
			for s in [-1.0, 1.0]:
				for k in 4:
					box(Vector3(0.04, 0.04, 0.26), hc(cl, "legs", "#8a2a1a"), Vector3((k - 1.5) * L * 0.16, 0.1, s * 0.22), n, Vector3(s * 25.0, 0, 0))
				sph(0.08, hc(cl, "claw", "#e86a3a"), Vector3(L * 0.42, 0.24, s * 0.13), n, Vector3(1.3, 0.8, 0.9))
				sph(0.03, Color("140d08"), Vector3(L * 0.3, 0.3, s * 0.06), n)
		"roll_log", "log":
			# bark, knots, branch stubs, moss, ringed ends; rolling logs turn
			var spin := Node3D.new()
			spin.name = "Spin"
			spin.position.y = 0.12 if hz.kind == "platform" else 0.3
			n.add_child(spin)
			Models3D._mi(Models3D.log_mesh(e.hazard, L, cl, hz.kind == "platform"), Models3D.matte(), spin)
			if hz.kind != "platform":
				n.set_meta("roll", true)
		"boulder":
			sph(minf(L, 1.0) * 0.45, body, Vector3(0, 0.42, 0), n)
		"vine":
			cyl(0.03, 2.4, Color("3a6a2a"), Vector3(0, 1.7, 0), n)
			sph(0.3, hc(cl, "leaf"), Vector3(0, 0.5, 0), n, Vector3(1.0, 1.3, 1.0))
		"lilypad":
			cyl(0.46, 0.04, body, Vector3(0, 0.0, 0), n)
		"caiman_back":
			Models3D._mi(Models3D.caiman_back(e.hazard, L, cl), Models3D.gloss(), n)
		"branch":
			cyl(0.1, L, body, Vector3(0, 0.05, 0), n, Vector3(0, 0, 90))
			for k3 in 3:
				sph(0.18, hc(cl, "leaf"), Vector3(-L * 0.3 + k3 * L * 0.3, 0.15, (k3 % 2 - 0.5) * 0.4), n, Vector3(1.4, 0.5, 1.0))
		"boat":
			box(Vector3(L, 0.28, 0.7), body, Vector3(0, 0.02, 0), n)
			for tz in [-0.36, 0.36]:
				box(Vector3(L * 0.98, 0.1, 0.06), hc(cl, "trim"), Vector3(0, 0.2, tz), n)
			for k5 in 2:
				cyl(0.03, 0.45, Color("5a3a22"), Vector3(-L * 0.15 + k5 * L * 0.3, 0.38, 0), n)
			box(Vector3(L * 0.35, 0.05, 0.6), hc(cl, "canopy"), Vector3(0, 0.6, 0), n)
		"bridge":
			var nplank := maxi(1, int(L / 0.25))
			for k4 in nplank:
				box(Vector3(0.2, 0.06, 0.64), hc(cl, "plank").lightened(0.05 * (k4 % 3)), Vector3(-L * 0.5 + (k4 + 0.5) * L / nplank, 0.0, 0), n)
			for rz in [-0.34, 0.34]:
				cyl(0.025, L, hc(cl, "rope"), Vector3(0, 0.45, rz), n, Vector3(0, 0, 90))
		"stones":
			sph(0.42, body, Vector3(0, -0.06, 0), n, Vector3(1.0, 0.45, 0.9))
			sph(0.2, hc(cl, "moss"), Vector3(0.1, 0.08, 0), n, Vector3(1.2, 0.4, 1.0))
		_:
			box(Vector3(L, 0.5, 0.6), body, Vector3(0, 0.3, 0), n)
	n.set_meta("platform", e.platform)
	return n


func _place_ent(n: Node3D, l: Lane, e: Ent) -> void:
	var x := sim.world.ent_x(l, e, sim.vt)
	var dir := 1.0 if l.speed >= 0.0 else -1.0
	if e.motion == "pendulum":
		dir = 1.0 if e.velocity(0.0, sim.vt) >= 0.0 else -1.0
	n.position = Vector3(x + e.length * 0.5, 0.0, -l.row)
	n.rotation_degrees.y = 0.0 if dir > 0 else 180.0
	var lt := sim.world.lane_time(l, sim.vt)
	if n.has_meta("bob"):
		# a stride: a small bounce and sway, faster for small quick animals
		var bob := float(n.get_meta("bob"))
		var mdl: Node3D = n.get_node("Model")
		if n.has_meta("steps"):
			# the legs step (in the shader) and the body dips as each foot lands
			var steps: Dictionary = n.get_meta("steps")
			var cyc := Walk3D.pose(steps, e.walked(l.speed, lt), e.peak_speed(l.speed))
			var bobs := float(steps.bobs)
			mdl.position.y = float(n.get_meta("model_y")) + absf(sin(PI * bobs * cyc)) * 0.022 * bob
			mdl.rotation.z = sin(TAU * cyc) * 0.02 * bob if bobs > 0.0 else 0.0
		else:
			var ph2 := t * (7.0 + 5.0 / maxf(0.5, e.length)) + x * 2.0
			mdl.position.y = float(n.get_meta("model_y")) + absf(sin(ph2)) * 0.022 * bob
			mdl.rotation.z = sin(ph2) * 0.025 * bob
	elif n.has_meta("hop"):
		# a kangaroo's bound: up off both feet, nose up on the rise and down
		# on the fall, a little squash as it lands
		var hop := float(n.get_meta("hop"))
		var mk: Node3D = n.get_node("Model")
		var ph3 := fposmod(t * 1.9 + x * 0.21 + e.length * 3.1, 1.0)
		var ground := 0.2
		if n.has_meta("steps"):
			# hops follow distance too: feet push for the first part of the
			# cycle, then it flies with its legs swinging forward to land
			var hs: Dictionary = n.get_meta("steps")
			ground = float(hs.duty)
			ph3 = fposmod(Walk3D.pose(hs, e.walked(l.speed, lt), e.peak_speed(l.speed)) - ground, 1.0)
		var flight := 1.0 - ground
		var air := clampf(ph3 / flight, 0.0, 1.0)
		var lift := 4.0 * air * (1.0 - air) * hop if ph3 < flight else 0.0
		mk.position.y = float(n.get_meta("model_y")) + lift
		mk.rotation.z = (0.5 - air) * 0.45 if ph3 < flight else 0.0
		var sq := 1.0 - (0.12 * sin((ph3 - flight) / ground * PI) if ph3 >= flight else 0.0)
		mk.scale = Vector3(1.0 / sqrt(sq), sq, 1.0)
	elif n.has_meta("giraffe"):
		# an amble, with the long neck swinging now and then
		var gn: Node3D = n.get_node("Giraffe")
		var gc := Walk3D.cycles(e.hazard, "giraffe", e.walked(l.speed, lt), e.peak_speed(l.speed), e.length)
		Critters3D.giraffe_walk(gn, gc * TAU / 3.2 if gc >= 0.0 else t + x * 0.3, 1.0)
		Critters3D.giraffe_swing(gn, sin(t * 0.9 + x * 0.4) * 0.35 + maxf(0.0, sin(t * 0.45 + e.length * 5.0)) * 0.5, t)
	elif n.has_meta("legs"):
		# simple legs: each hoof planted, then swung ahead (Critters3D.step_legs)
		var lgg: Dictionary = n.get_meta("legs")
		var lc := Walk3D.cycles(e.hazard, String(Content.hazard(e.hazard).get("art", {}).get("painter", "")), e.walked(l.speed, lt), e.peak_speed(l.speed), e.length)
		if lc >= 0.0:
			var sweep := float(lgg.gait.get("duty", 0.6)) * Walk3D.stride_of(lgg, e.peak_speed(l.speed), e.length) * e.length * 0.5
			Critters3D.step_legs(n.get_node("Legs"), lgg.gait, lc, minf(sweep, 0.35))
	elif n.has_meta("walk"):
		# tripod gait: one set of three legs swings forward while the other pushes
		var ac := Walk3D.cycles(e.hazard, "soldier_ant", e.walked(l.speed, lt), e.peak_speed(l.speed), e.length)
		var ph: float = ac * TAU if ac >= 0.0 else t * 11.0 + x * 3.0
		(n.get_node("LegsA") as Node3D).rotation.y = sin(ph) * 0.32
		(n.get_node("LegsB") as Node3D).rotation.y = -sin(ph) * 0.32
		(n.get_node("Body") as Node3D).position.y = absf(sin(ph)) * 0.018
	elif n.has_meta("roll"):
		(n.get_node("Spin") as Node3D).rotation.x = -x / 0.3 * dir
	n.visible = e.active(sim.vt) and x > -4.0 and x < 13.0
	if e.platform and e.dive_period > 0.0 and Swim.on():
		_dive_3d(n, e, lt, x)
	elif e.platform and e.dive_period > 0.0:
		match sim.world.ent_dive(l, e, sim.vt):
			"warn":
				n.position.y = sin(t * 30.0) * 0.02 - 0.03
			"under":
				n.position.y = -0.45
	elif e.platform:
		n.position.y = sin(t * 2.0 + x) * 0.015


## Four stepping legs for an animal with no detailed model (a mule, a pygmy
## hippo, the zebu at a cart), when animal steps are on. `fx` how far the
## front and hind hips sit from `cx`, `hy` their height (the ground is 0),
## `hz2` how far out to each side, `th` leg thickness. False when it doesn't step.
func _simple_legs(n: Node3D, e: Ent, hz: Dictionary, fx: float, hy: float, hz2: float, th: float, col: Color, cx := 0.0) -> bool:
	if Draw.detail <= 0 or not Walk3D.on() or not Walk3D.legs_on():
		return false
	var g := Walk3D.gait_for(e.hazard, String(hz.get("art", {}).get("painter", "")))
	if g.is_empty():
		return false
	Critters3D.simple_legs(n, {"LF": Vector3(cx + fx, hy, hz2), "RF": Vector3(cx + fx, hy, -hz2), "LH": Vector3(cx - fx, hy, hz2), "RH": Vector3(cx - fx, hy, -hz2)}, hy, th, col)
	n.set_meta("legs", g)
	return true


## A diving caiman (Swim): it settles lower through the warning until only
## its eyes and nostrils show (you ride it down), slides under with its eyes
## last, comes back up eyes and nostrils first, and lifts its back out just
## after it carries you again. Rings spread while it sinks or rises.
func _dive_3d(n: Node3D, e: Ent, lt: float, x: float) -> void:
	var depth := Swim.back_depth(e, lt)
	var change := Swim.back_change(e, lt)
	n.position.y = Swim.back_y(depth, e.length) + sin(t * 1.7 + x) * 0.012 * (1.0 - depth)
	# nose a touch down as it sinks, nostrils first as it rises
	n.rotation_degrees.z = clampf(-change, -1.0, 1.0) * 7.0
	var ring: MeshInstance3D = n.get_node_or_null("DiveRing")
	if ring == null:
		ring = torus(0.34, 0.42, Color(1, 1, 1, 0.55), Vector3.ZERO, n)
		ring.name = "DiveRing"
	var moving := absf(change) > 0.05 and depth > 0.05 and depth < 0.99
	ring.visible = moving
	if moving:
		var rk := fposmod(t * 1.3 + x * 0.1, 1.0)
		ring.position = Vector3(e.length * 0.32, -0.11 - n.position.y, 0)
		ring.scale = Vector3.ONE * lerpf(0.7, 2.2, rk) * clampf(e.length * 0.5, 0.6, 1.2)
		ring.transparency = rk


## Merges a moving thing's opaque parts into one vertex-coloured mesh (one
## draw call instead of several), cached so identical ones share it. Glowing
## or see-through parts stay separate.
var _baked := {}
static var _ent_mat: StandardMaterial3D


func _bake(n: Node3D, key: String) -> void:
	var parts: Array[MeshInstance3D] = []
	for ch in n.get_children():
		var mi := ch as MeshInstance3D
		if mi == null or mi.get_child_count() > 0:
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled or m.vertex_color_use_as_albedo:
			continue
		parts.append(mi)
	if parts.size() < 2:
		return
	if not _baked.has(key):
		var k := Scenery3D.Kit.new()
		for mi in parts:
			var arr := mi.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var c := (mi.material_override as StandardMaterial3D).albedo_color
			var base := k.v.size()
			var xf3 := mi.transform
			for vi in verts.size():
				k.v.append(xf3 * verts[vi])
				k.n.append((xf3.basis * norms[vi]).normalized())
				k.c.append(c)
			if ids.is_empty():
				for vi in verts.size():
					k.idx.append(base + vi)
			else:
				for id in ids:
					k.idx.append(base + id)
		_baked[key] = k.mesh()
	if _ent_mat == null:
		_ent_mat = StandardMaterial3D.new()
		_ent_mat.vertex_color_use_as_albedo = true
		_ent_mat.vertex_color_is_srgb = true
		_ent_mat.roughness = 0.9
	for mi in parts:
		n.remove_child(mi)
		mi.free()
	var one := MeshInstance3D.new()
	one.mesh = _baked[key]
	one.material_override = _ent_mat
	n.add_child(one)


func _lights(n: Node3D, x: float, y: float, z: float) -> void:
	for sz in ([-1.0, 1.0] if z > 0.0 else [0.0]):
		box(Vector3(0.04, 0.08, 0.1), Color("fff3b0"), Vector3(x, y, sz * z), n, Vector3.ZERO, true)


# ------------------------------------------------------------------ predators

func _build_pred(_l: Lane, p: Dictionary) -> Node3D:
	var hz := Content.hazard(String(p.hazard))
	var cl: Dictionary = hz.get("art", {}).get("colors", {})
	var n := Node3D.new()
	var md := Models3D.model_def(String(p.hazard), String(hz.get("art", {}).get("painter", "")))
	match String(p.kind):
		"surfacer" when not md.is_empty():
			# the detailed crocodile lunges up out of the water, nose first
			var head := Node3D.new()
			head.name = "Head"
			n.add_child(head)
			var upper := Node3D.new()
			upper.name = "Upper"
			head.add_child(upper)
			var size := float(p.get("span", 1.2)) * 1.9
			var croc := Models3D.creature(md, size)
			if Swim.on():
				# pivoting about its eyes: they come up first, and its nose
				# tips up about them as it lunges; its tail sways and its jaws open
				croc.position = Vector3(-0.32 * size, -0.19 * size, 0)
				var steps := Walk3D.setup(croc, md, String(p.hazard), "croc", size)
				if not steps.is_empty():
					n.set_meta("steps", steps)
				n.set_meta("swim", size)
			else:
				croc.rotation_degrees.z = 28.0
				croc.position = Vector3(-0.35, -0.2, 0)
			head.add_child(croc)
			var ring0 := torus(0.3, 0.38, Color(1, 1, 1, 0.6), Vector3.ZERO, n)
			ring0.name = "Ring"
		"striker" when not md.is_empty():
			# a detailed snake (or tiger) waiting at its spot; it lunges along the lane
			var tiger0 := String(hz.get("art", {}).get("painter", "")) == "tiger"
			var beast := Models3D.creature(md, 1.3 if tiger0 else 0.7)
			beast.name = "Head"
			n.add_child(beast)
			if tiger0 and Walk3D.legs_on():
				# the tiger's legs gallop as it charges (content/walk.json "tiger")
				var tsteps := Walk3D.setup(beast, md, String(p.hazard), "tiger", 1.3)
				if not tsteps.is_empty():
					n.set_meta("steps", tsteps)
			n.set_meta("tiger", tiger0)
			var strike0 := Node3D.new()
			strike0.name = "Strike"
			n.add_child(strike0)
			n.set_meta("lunge", true)
		"surfacer":
			var head := Node3D.new()
			head.name = "Head"
			n.add_child(head)
			var span := float(p.get("span", 1.2))
			var upper := Node3D.new()
			upper.name = "Upper"
			upper.position = Vector3(-span * 0.5, 0.08, 0)
			head.add_child(upper)
			Models3D.croc_head(head, span, cl)
			var ring := torus(0.3, 0.38, Color(1, 1, 1, 0.6), Vector3.ZERO, n)
			ring.name = "Ring"
		"striker":
			var tiger := String(hz.get("art", {}).get("painter", "")) == "tiger"
			if tiger:
				for k in 5:
					cyl(0.06, 0.7, Color("8a9a4a").darkened(0.1 * (k % 3)), Vector3(-0.3 + k * 0.15, 0.35, sin(k * 1.7) * 0.2), n, Vector3.ZERO, 0.0)
			else:
				torus(0.12, 0.26, hc(cl, "body"), Vector3(0, 0.08, 0), n)
			var strike := Node3D.new()
			strike.name = "Strike"
			n.add_child(strike)
			if tiger:
				sph(0.3, hc(cl, "body"), Vector3(0, 0.35, 0), strike, Vector3(2.0, 1.0, 1.0))
			else:
				sph(0.12, hc(cl, "body"), Vector3(0, 0.15, 0), strike, Vector3(4.0, 1.0, 1.0))
			var head2 := sph(0.13, hc(cl, "body").darkened(0.1), Vector3(0, 0.28, 0), n)
			head2.name = "Head"
		"faller":
			var sh := cyl(0.4, 0.01, Color(0, 0, 0, 0.35), Vector3(0, 0.01, 0), n)
			sh.name = "Shadow"
			var drop := Node3D.new()
			drop.name = "Drop"
			n.add_child(drop)
			if String(hz.get("art", {}).get("painter", "")) == "fruit_fall":
				sph(0.22, hc(cl, "body"), Vector3.ZERO, drop)
			else:
				cyl(0.08, 0.9, hc(cl, "body"), Vector3.ZERO, drop, Vector3(0, 0, 90))
				sph(0.2, hc(cl, "leaf", "#4a9a3a"), Vector3(0.35, 0.05, 0), drop, Vector3(1.3, 0.6, 1.0))
	return n


func _place_pred(n: Node3D, l: Lane, p: Dictionary) -> void:
	var st := l.pred_state(p, sim.vt)
	var k := float(st[1])
	match String(p.kind):
		"surfacer":
			n.position = Vector3(float(p.x), 0.0, -l.row)
			var head: Node3D = n.get_node("Head")
			var ring: Node3D = n.get_node("Ring")
			if Swim.on():
				_lurk_3d(n, head, ring, p, st)
				return
			ring.visible = st[0] == "warn"
			ring.scale = Vector3.ONE * (0.6 + k * 1.5)
			head.visible = st[0] == "active"
			if st[0] == "active":
				var rise := sin(minf(1.0, k * 3.0) * PI * 0.5)
				head.position.y = -0.3 + rise * 0.32
				(head.get_node("Upper") as Node3D).rotation_degrees.z = -sin(minf(1.0, k) * PI) * 35.0
		"striker" when n.has_meta("lunge"):
			n.position = Vector3(int(p.col) + 0.5, 0.0, -l.row)
			var beast: Node3D = n.get_node("Head")
			var hidden2 := bool(p.get("hidden", false))
			beast.visible = not hidden2 or st[0] in ["warn", "active"]
			beast.rotation_degrees.y = 0.0 if int(p.dir) > 0 else 180.0
			beast.position = Vector3.ZERO
			beast.scale = Vector3.ONE
			beast.rotation_degrees.z = 0.0
			if Walk3D.legs_on():
				_strike_3d(n, beast, p, st, k)
			elif st[0] == "warn":
				# rears up, quivering
				beast.position.y = sin(t * 40.0) * 0.01 + k * 0.05
				beast.scale = Vector3(1.0, 1.0 + k * 0.25, 1.0)
			elif st[0] == "active":
				var ext2 := sin(minf(1.0, k) * PI) * float(p.span)
				beast.position.x = int(p.dir) * ext2 * 0.6
		"striker":
			var col := int(p.col)
			n.position = Vector3(col + 0.5, 0.0, -l.row)
			var hidden := bool(p.get("hidden", false))
			var strike: Node3D = n.get_node("Strike")
			var head2: Node3D = n.get_node("Head")
			head2.visible = not hidden or st[0] == "warn"
			head2.position.y = 0.28 + (sin(t * 40.0) * 0.03 + k * 0.12 if st[0] == "warn" else 0.0)
			strike.visible = st[0] == "active"
			if st[0] == "active":
				var ext := sin(minf(1.0, k) * PI) * float(p.span)
				strike.position.x = int(p.dir) * ext * 0.5
				strike.scale = Vector3(maxf(0.2, ext), 1.0, 1.0)
		"faller":
			n.position = Vector3(int(p.col) + 0.5, 0.0, -l.row)
			var sh: Node3D = n.get_node("Shadow")
			var drop: Node3D = n.get_node("Drop")
			sh.visible = st[0] in ["warn", "active"]
			sh.scale = Vector3.ONE * (0.4 + (k if st[0] == "warn" else 1.0) * 0.8)
			drop.visible = st[0] == "active" or st[0] == "warn"
			if st[0] == "warn":
				drop.position = Vector3(sin(t * 30.0) * 0.03, 2.6, 0)
			else:
				drop.position = Vector3(0, lerpf(2.6, 0.12, minf(1.0, k * 3.0)), 0)


## A detailed snake or tiger at its spot (switch animal_legs). It reaches
## out fast, stays out for the whole time its strike can hit (the game
## counts the full reach then), and snaps back at the end. The snake's
## neck straightens and coils again; the tiger crouches low before it
## charges, then gallops out and pins.
func _strike_3d(n: Node3D, beast: Node3D, p: Dictionary, st: Array, k: float) -> void:
	var tiger := bool(n.get_meta("tiger", false))
	var span := float(p.span)
	var dir := int(p.dir)
	if st[0] == "warn":
		if tiger:
			# a crouched stalk: belly low, ready to spring
			beast.scale = Vector3(1.0 + 0.05 * k, 1.0 - 0.14 * k, 1.0)
			beast.position.y = sin(t * 9.0) * 0.004 * k
		else:
			# rears up into its S, quivering a little
			beast.position.y = k * 0.05
			beast.scale = Vector3(1.0, 1.0 + k * 0.25, 1.0)
			beast.rotation_degrees.z = sin(t * 18.0) * 2.0 * k
		if n.has_meta("steps"):
			Walk3D.pose(n.get_meta("steps"), 0.0, 0.0, 0.0)
	elif st[0] == "active":
		var r := HazardPainter.strike_reach(k)
		beast.position.x = dir * r * span * 0.6
		if tiger:
			if n.has_meta("steps"):
				var dash := maxf(0.05, 0.12 * float(p.get("active", 1.0)))
				var moving := k < 0.15 or k > 0.8
				Walk3D.pose(n.get_meta("steps"), r * span * 0.6, span * 0.6 / dash, 1.0 if moving else 0.3)
			# the spine stretches in the bound and gathers on landing
			beast.scale = Vector3(1.0 + 0.1 * sin(r * PI), 1.0 - 0.06 * sin(r * PI), 1.0)
		else:
			# the S straightens as it shoots out, nose leading, then coils back
			beast.scale = Vector3(1.0 + 0.3 * r, 1.0 - 0.15 * r, 1.0)
			beast.rotation_degrees.z = -10.0 * r
	elif not tiger:
		# waiting: the head sways slowly, tasting the air
		beast.rotation_degrees.y += sin(t * 0.7 + float(p.col)) * 8.0


## A lurking crocodile (Swim): ripples, then its eyes and nostrils slide
## up, it bursts out nose high with its jaws wide, snaps them shut and sinks
## slowly back, eyes last. The bite is still exactly the sim's window.
func _lurk_3d(n: Node3D, head: Node3D, ring: Node3D, p: Dictionary, st: Array) -> void:
	var pose := Swim.lurker(p, sim.vt)
	var depth := float(pose.depth)
	head.visible = bool(pose.show)
	ring.visible = st[0] == "warn" or (bool(pose.show) and depth > 0.1)
	if ring.visible:
		var rk := float(st[1]) if st[0] == "warn" else fposmod(t * 0.9 + float(p.x), 1.0)
		ring.scale = Vector3.ONE * (0.6 + rk * 1.5)
	if not head.visible:
		return
	var upper: Node3D = head.get_node("Upper")
	if n.has_meta("swim"):
		# its eyes sit at the head's pivot: just out of the water when it lurks
		head.position = Vector3(0, Swim.lurk_head_y(depth), 0)
		head.rotation_degrees.z = Swim.lurk_pitch(pose)
		if n.has_meta("steps"):
			# lurking it holds still on spread legs; lunging, legs and tail drive back together
			Walk3D.set_cycles(n.get_meta("steps"), Swim.idle_cycles(t, float(p.x)), 1.0 + 0.6 * float(pose.pitch), float(pose.jaw), float(pose.pitch))
	else:
		head.position.y = -0.3 + (1.0 - clampf(depth, -0.25, 1.0)) * 0.3
		upper.rotation_degrees.z = -float(pose.jaw) * 35.0


func _update_swoops(lo: int, hi: int) -> void:
	var w := sim.world
	var seen := {}
	for i in w.swoopers.size():
		var s: Dictionary = w.swoopers[i]
		if int(s.hi) < lo or int(s.lo) > hi:
			continue
		seen[i] = true
		var n: Node3D = _swoops.get(i)
		if n == null:
			n = Node3D.new()
			world3.add_child(n)
			var hz := Content.hazard(String(s.hazard))
			var cl: Dictionary = hz.get("art", {}).get("colors", {})
			var bird := Node3D.new()
			bird.name = "Bird"
			n.add_child(bird)
			var bmd := Models3D.model_def(String(s.hazard), String(hz.get("art", {}).get("painter", "")))
			if not bmd.is_empty():
				# a detailed eagle gliding in, wings spread
				bird.add_child(Models3D.creature(bmd, 1.9))
			else:
				box(Vector3(1.6, 0.04, 0.4), hc(cl, "wing", "#2a2a30"), Vector3.ZERO, bird)
				sph(0.16, hc(cl, "body", "#55565e"), Vector3(0, 0.02, 0), bird, Vector3(1.0, 0.8, 2.0))
			var sh := cyl(0.5, 0.01, Color(0, 0, 0, 0.35), Vector3.ZERO, n)
			sh.name = "Shadow"
			_swoops[i] = n
		var st := w.pred_state(s, sim.vt)
		var col := w.swoop_col(s, sim.vt)
		var bird2: Node3D = n.get_node("Bird")
		var sh2: Node3D = n.get_node("Shadow")
		n.position = Vector3(col + 0.5, 0, 0)
		bird2.visible = st[0] == "active"
		sh2.visible = st[0] in ["warn", "active"]
		var k := float(st[1])
		if st[0] == "warn":
			sh2.position = Vector3(0, 0.02, -float(s.hi))
			sh2.scale = Vector3.ONE * (0.5 + k)
		elif st[0] == "active":
			var z := -lerpf(float(s.hi), float(s.lo), k)
			bird2.position = Vector3(0, lerpf(2.4, 0.5, minf(1.0, k * 2.0)), z)
			sh2.position = Vector3(0, 0.02, z)
	for k2 in _swoops.keys():
		if not seen.has(k2):
			_swoops[k2].queue_free()
			_swoops.erase(k2)


# ------------------------------------------------------------------ items

func _build_item(id: String) -> Node3D:
	var def := Content.collectible(id)
	var cl: Dictionary = def.get("art", {}).get("colors", {})
	var n := Node3D.new()
	match String(def.get("art", {}).get("painter", "")):
		"berry":
			for k in 3:
				sph(0.08, Color("e8343a").darkened(0.1 * k), Vector3(-0.06 + k * 0.06, (k % 2) * 0.06, 0), n)
		"beetle":
			sph(0.1, hc(cl, "body"), Vector3.ZERO, n, Vector3(1.0, 0.7, 1.4))
		"fruit":
			# figs, mangoes, passion fruit and cacao pods stretch the sphere
			var sz: Array = def.get("art", {}).get("size", [0.2, 0.2])
			sph(0.13, hc(cl, "body"), Vector3.ZERO, n, Vector3(float(sz[0]), float(sz[1]), float(sz[0])) / 0.2)
		"amber":
			box(Vector3(0.18, 0.18, 0.18), hc(cl, "body"), Vector3.ZERO, n, Vector3(45, 0, 45), true)
		_:
			sph(0.11, hc(cl, "body", "#6a4a32"), Vector3.ZERO, n)
	return n
