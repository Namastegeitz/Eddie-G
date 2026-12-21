class_name TechParts
extends Node3D
## Upgrades and add-ons as hardware on the craft (Eddie, 21 Dec 2026: "finish
## the builds within the upgrades and purchasable addons with updates to the
## tech itself with visual usage"). Built onto the player's SaucerModel from
## Upgrades.tech_for() and seen in the Hangar and in every race:
##   Top Speed     booster pods with their own flames, exhaust and afterburner rings
##   Acceleration  intakes with turbo fans that spin with the throttle
##   Handling      tail fins, canards, tip lights, glowing edges
##   Efficiency    power cells on a deck behind the cockpit; they glow with the core
##   Overclock     radiator plates on the same deck, hotter at each level
##   Core mod      a reactor orb in front of the cockpit (mod set colour)
##   Field mod     an emitter ring round the hull
##   Drive mod     rings round every engine flame
##   Full set      a halo over the cockpit
##   Wonder tier   orbs orbiting the craft (one per tier, twin orbs at Transcendent)
## Each part lights up when what it stands for works in a race (flash()).
## Settings > "Upgrade parts on craft" (tech_parts) turns them off.

const SPEED_TEXT := ["Stock engines", "Booster pod", "Booster pod + exhaust ring", "Twin side boosters", "Long-range side boosters", "Afterburner rings"]
const ACCEL_TEXT := ["Stock intakes", "Intake scoops", "Bigger intakes", "Turbo fans", "Bigger turbo fans", "Glowing turbo rings"]
const HANDLING_TEXT := ["Stock fins", "Tail fins", "Tail fins + canards", "Tall fins with tip lights", "Second pair of fins", "Glowing fin edges"]
const EFFICIENCY_TEXT := ["Stock core", "1 power cell", "2 power cells", "3 power cells", "4 power cells", "5 power cells"]

## What each Hangar upgrade level adds, for the menus.
static func part_text(stat: String, lvl: int) -> String:
	var t: Array = {"speed": SPEED_TEXT, "accel": ACCEL_TEXT, "handling": HANDLING_TEXT, "efficiency": EFFICIENCY_TEXT}.get(stat, [])
	return String(t[clampi(lvl, 0, t.size() - 1)]) if not t.is_empty() else ""


## Set by the racer every frame (0..1): the Dark Matter core.
var energy := 1.0
var tech := {}

var _model: SaucerModel
var _u := 1.0
var _t := 0.0
var _fans: Array[Node3D] = []
var _spin: Array[Node3D] = []        # field ring, halo, motes: slow turns
var _spin_rate: Array[float] = []
var _spin_part: Array[String] = []
var _mats := {}                      # part -> [material, base colour, base energy]
var _flash := {}                     # part -> 0..1, fades
var _boost := 0.0
var _heat_lvl := 0


## Builds the parts for `tech` onto the model. geo: {"box": AABB of the hull in
## pivot space, "dome_at": Vector3, "dome_r": float}.
static func attach(model: SaucerModel, t: Dictionary, geo: Dictionary) -> TechParts:
	var tp := TechParts.new()
	tp.name = "TechParts"
	tp.tech = t
	tp._model = model
	model.pivot.add_child(tp)
	tp._build(geo)
	return tp


## The parts this tech dictionary adds, by name, for tests and the Hangar.
static func count_levels(t: Dictionary) -> int:
	var n := 0
	for k: String in ["speed", "accel", "handling", "efficiency", "overclock", "tier"]:
		n += int(t.get(k, 0))
	for k: String in ["core", "field", "drive", "set"]:
		if String(t.get(k, "")) != "":
			n += 1
	return n


func _mat(part: String, c: Color, energy_k := 2.0) -> StandardMaterial3D:
	if _mats.has(part):
		return _mats[part][0]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy_k
	m.disable_receive_shadows = true
	_mats[part] = [m, c, energy_k]
	return m


func _ring_mat(part: String, c: Color, alpha := 0.8) -> StandardMaterial3D:
	if _mats.has(part):
		return _mats[part][0]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.disable_receive_shadows = true
	_mats[part] = [m, Color(c.r, c.g, c.b, alpha), 1.0]
	return m


static func _xf(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl), pos)


static func _torus(big_r: float, small_r: float, n := 8) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in n + 1:
		var a := TAU * float(k) / float(n) + PI * 0.5
		p.append(Vector2(big_r + cos(a) * small_r, sin(a) * small_r))
	return p


func _mi(mesh: Mesh, mat: Material, xf: Transform3D, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


# ---------------------------------------------------------------- hull probes
## Parts sit on the hull itself: these look at a thinned-out copy of the
## hull's vertices (pivot space) so they fit every craft's shape.
var _pv := PackedVector3Array()


func _take_verts(verts: PackedVector3Array) -> void:
	var step := maxi(1, verts.size() / 3000)
	for k in range(0, verts.size(), step):
		_pv.append(verts[k])


## The hull's furthest-back point near x (or fallback).
func _rear_at(x: float, band: float, fallback: float) -> float:
	var best := -INF
	for v in _pv:
		if absf(v.x - x) < band and v.z > best:
			best = v.z
	return best if best > -INF else fallback


## The hull's widest point near z (or fallback).
func _side_at(z: float, band: float, fallback: float) -> float:
	var best := -INF
	for v in _pv:
		if absf(v.z - z) < band and absf(v.x) > best:
			best = absf(v.x)
	return best if best > -INF else fallback


## The hull's top near (x, z) (or fallback).
func _top_at(x: float, z: float, rad: float, fallback: float) -> float:
	var best := -INF
	var r2 := rad * rad
	for v in _pv:
		var dx := v.x - x
		var dz := v.z - z
		if dx * dx + dz * dz < r2 and v.y > best:
			best = v.y
	return best if best > -INF else fallback


func _set_color(id: String) -> Color:
	var sd: Dictionary = Content.set_by_id.get(id, {})
	return Color(sd.get("color", Color(0.8, 0.9, 1.0)))


func _mod_color(slot: String) -> Color:
	var mid := String(tech.get(slot, ""))
	if mid == "":
		return Color.WHITE
	var m: Dictionary = Content.mod_by_id.get(mid, {})
	var set_id := String(m.get("set", ""))
	if set_id != "":
		return _set_color(set_id)
	return {"core": Color(1.0, 0.75, 0.3), "field": Color(0.45, 0.85, 1.0), "drive": Color(0.6, 1.0, 0.55)}.get(slot, Color.WHITE)


func _build(geo: Dictionary) -> void:
	var box: AABB = geo.get("box", AABB(Vector3(-1.9, -0.4, -1.9), Vector3(3.8, 0.8, 3.8)))
	_take_verts(geo.get("verts", PackedVector3Array()))
	var dome_at: Vector3 = geo.get("dome_at", Vector3(0, 0.3, 0))
	var dome_r := float(geo.get("dome_r", 0.8))
	var u := clampf(_model.rim_r / 1.9, 0.65, 1.4)
	_u = u
	var w := minf(box.size.x * 0.5, _model.rim_r * 1.1)
	var rear := box.end.z
	var front := box.position.z
	var bot := box.position.y
	var midy := box.position.y + box.size.y * 0.45
	var seg := 16 if int(_model._qs.get("seg", 40)) >= 32 else 12
	var tc: Color = _model.trail_color
	var mk := MeshKit.Merger.new()
	var chrome := SaucerModel._std(Color(0.78, 0.8, 0.86), 0.9 if _model._qs.get("reflect", false) else 0.4, 0.18)
	var dark := SaucerModel._std(Color(0.1, 0.1, 0.13), 0.7, 0.45)
	var spd := int(tech.get("speed", 0))
	var acc := int(tech.get("accel", 0))
	var hnd := int(tech.get("handling", 0))
	var eff := int(tech.get("efficiency", 0))
	_heat_lvl = int(tech.get("overclock", 0))
	var pod_prof := PackedVector2Array([Vector2(0.78, 0.5), Vector2(1.0, 0.42), Vector2(1.0, -0.2), Vector2(0.72, -0.42), Vector2(0.0, -0.55)])
	var disc := PackedVector2Array([Vector2(0.0, 0.47), Vector2(0.74, 0.47)])
	var engine_glow := _mat("boosters", tc, 2.4)
	# Top Speed: the craft's own engines burn longer, then booster pods with live flames.
	for k in _model._flame_len.size():
		_model._flame_len[k] = _model._flame_len[k] * (1.0 + 0.06 * float(spd))
	if spd >= 1:
		var r := 0.17 * u
		var ln := 0.8 * u
		var cz := _rear_at(0.0, 0.3 * u, rear) - 0.3 * u
		var at := Vector3(0, _top_at(0.0, cz, 0.35 * u, bot + 0.36 * u) - 0.22 * u, cz)
		mk.add(MeshKit.lathe(pod_prof, seg), chrome, _xf(at, Vector3(90, 0, 0), Vector3(r, ln, r)))
		mk.add(MeshKit.lathe(disc, seg), engine_glow, _xf(at, Vector3(90, 0, 0), Vector3(r, ln, r)))
		_model._flame(at + Vector3(0, 0, ln * 0.45), r * 0.8, ln * 1.8)
		if spd >= 2:
			mk.add(MeshKit.lathe(_torus(1.12, 0.1), seg), engine_glow, _xf(at + Vector3(0, 0, ln * 0.42), Vector3(90, 0, 0), Vector3(r, r, r)))
		if spd >= 5:
			var ab := _ring_mat("afterburner", tc.lerp(Color(1.0, 0.6, 0.3), 0.3), 0.85)
			for k in 2:
				_mi(MeshKit.lathe(_torus(1.5 + 0.35 * float(k), 0.12), seg), ab, _xf(at + Vector3(0, 0, ln * (0.75 + 0.35 * float(k))), Vector3(90, 0, 0), Vector3(r, r, r)))
	if spd >= 3:
		var r2 := 0.13 * u
		var ln2 := (1.2 if spd >= 4 else 0.9) * u
		for sx: float in [-1.0, 1.0]:
			var sz := rear * 0.5
			var sxw := minf(_side_at(sz, 0.3 * u, w), w)
			var at2 := Vector3(sx * (sxw * 0.9 + r2 * 0.6), _top_at(sx * sxw * 0.85, sz, 0.4 * u, midy) - 0.04 * u, sz)
			mk.add(MeshKit.lathe(pod_prof, seg), chrome, _xf(at2, Vector3(90, 0, 0), Vector3(r2, ln2, r2)))
			mk.add(MeshKit.lathe(disc, seg), engine_glow, _xf(at2, Vector3(90, 0, 0), Vector3(r2, ln2, r2)))
			# a strut back to the hull
			mk.add(MeshKit.blob(Vector3(0.22 * u, 0.025 * u, 0.12 * u), 0.3, 0.3, 8, 4), dark, _xf(at2 + Vector3(-sx * 0.2 * u, 0, -0.05 * u)))
			if spd >= 4:
				for b in 2:
					mk.add(MeshKit.lathe(_torus(1.04, 0.07), seg), chrome, _xf(at2 + Vector3(0, 0, ln2 * (-0.15 + 0.25 * float(b))), Vector3(90, 0, 0), Vector3(r2, r2, r2)))
			_model._flame(at2 + Vector3(0, 0, ln2 * 0.45), r2 * 0.8, ln2 * 1.6)
	# Acceleration: intakes at the front sides, turbo fans from level 3.
	if acc >= 1:
		var ir := (0.1 + 0.025 * float(acc)) * u
		var il := 0.34 * u
		var tube := PackedVector2Array([Vector2(1.0, 0.5), Vector2(1.18, 0.3), Vector2(1.1, -0.5), Vector2(0.86, -0.5), Vector2(0.86, 0.45)])
		var fan_mat: Material = _mat("intakes", tc.lerp(Color.WHITE, 0.3), 1.8) if acc >= 3 else dark
		for sx: float in [-1.0, 1.0]:
			var iz := front * 0.42
			var ixw := minf(_side_at(iz, 0.3 * u, w * 0.86), w)
			var at3 := Vector3(sx * (ixw + ir * 0.4), _top_at(sx * (ixw - 0.15 * u), iz, 0.35 * u, midy) - 0.06 * u, iz)
			mk.add(MeshKit.lathe(tube, seg), chrome, _xf(at3, Vector3(90, 0, 0), Vector3(ir, il, ir)))
			var fan := Node3D.new()
			fan.position = at3 + Vector3(0, 0, -il * 0.1)
			add_child(fan)
			_mi(MeshKit.star(ir * 0.85, ir * 0.25, 0.02 * u, 6 if acc >= 4 else 5), fan_mat, Transform3D.IDENTITY, fan)
			_fans.append(fan)
			if acc >= 5:
				_mi(MeshKit.lathe(_torus(1.28, 0.08), seg), _ring_mat("turbo", tc, 0.9), _xf(at3 + Vector3(0, 0, -il * 0.5), Vector3(90, 0, 0), Vector3(ir, ir, ir)))
	# Handling: fins.
	if hnd >= 1:
		var tall := 1.3 if hnd >= 3 else 1.0
		var fin := MeshKit.blob(Vector3(0.025, 0.3 * tall, 0.22) * u, 0.25, 0.25, 8, 6, Vector2(0.45, 0.45))
		var fin_pos: Array[Vector3] = []
		for sx: float in [-1.0, 1.0]:
			var fz := rear * 0.55
			var fx := minf(_side_at(fz, 0.3 * u, w), w) * 0.62
			var fp := Vector3(sx * fx, _top_at(sx * fx, fz, 0.3 * u, midy) + 0.24 * u * tall, fz)
			fin_pos.append(fp)
			mk.add(fin, chrome, _xf(fp, Vector3(0, 0, -sx * 14.0)))
			if hnd >= 4:
				var fz2 := rear * 0.15
				var fx2 := minf(_side_at(fz2, 0.3 * u, w), w) * 0.5
				var fp2 := Vector3(sx * fx2, _top_at(sx * fx2, fz2, 0.3 * u, midy) + 0.18 * u, fz2)
				fin_pos.append(fp2)
				mk.add(fin, chrome, _xf(fp2, Vector3(0, 0, -sx * 10.0), Vector3(0.8, 0.75, 0.8)))
			if hnd >= 2:
				mk.add(MeshKit.blob(Vector3(0.24, 0.02, 0.12) * u, 0.3, 0.3, 8, 4, Vector2(0.6, 1.0)), chrome,
					_xf(Vector3(sx * (minf(_side_at(front * 0.62, 0.3 * u, w * 0.78), w) + 0.06 * u), _top_at(sx * minf(_side_at(front * 0.62, 0.3 * u, w * 0.78), w) * 0.9, front * 0.62, 0.35 * u, midy) - 0.05 * u, front * 0.62), Vector3(0, sx * 18.0, sx * 6.0)))
		if hnd >= 3:
			var tip := _mat("fins", tc, 2.6)
			for fp: Vector3 in fin_pos:
				mk.add(MeshKit.blob(Vector3.ONE * 0.045 * u, 1.0, 1.0, 6, 4), tip, _xf(fp + Vector3(0, 0.3 * u * tall, 0.05 * u)))
		if hnd >= 5:
			var edge := _mat("fins", tc, 2.6)
			for fp: Vector3 in fin_pos:
				mk.add(MeshKit.blob(Vector3(0.012, 0.27 * tall, 0.02) * u, 0.3, 0.3, 6, 4), edge, _xf(fp + Vector3(0, 0, -0.2 * u)))
	# Power deck behind the cockpit: cells (efficiency) and radiators (overclock).
	if eff >= 1 or _heat_lvl >= 1:
		var n := eff + _heat_lvl * 2
		var gap := 0.15 * u
		var deck_z := dome_at.z + dome_r * 1.02 + 0.16 * u
		var deck_y := _top_at(0.0, deck_z, 0.3 * u, dome_at.y) + 0.01
		var width := float(n) * gap + 0.08 * u
		mk.add(MeshKit.blob(Vector3(width * 0.5, 0.03 * u, 0.09 * u), 0.3, 0.3, 10, 4), dark, _xf(Vector3(0, deck_y, deck_z)))
		var x0 := -float(n - 1) * gap * 0.5
		var cell_mat := _mat("cells", Color(0.35, 1.0, 0.75), 2.2)
		var heat_c := Color(1.0, 0.55, 0.15).lerp(Color(1.0, 0.15, 0.1), float(_heat_lvl - 1) / 2.0)
		var heat_mat := _mat("heat", heat_c, 1.6 + 0.6 * float(_heat_lvl))
		for k in n:
			var x := x0 + float(k) * gap
			if k < eff:
				mk.add(MeshKit.blob(Vector3(0.05, 0.11, 0.05) * u, 1.0, 1.0, 8, 6), chrome, _xf(Vector3(x, deck_y + 0.03 * u, deck_z)))
				_mi(MeshKit.blob(Vector3(0.038, 0.1, 0.038) * u, 1.0, 1.0, 8, 6), cell_mat, _xf(Vector3(x, deck_y + 0.08 * u, deck_z), Vector3.ZERO, Vector3(1.05, 1.0, 1.05)))
			else:
				mk.add(MeshKit.blob(Vector3(0.012, 0.09, 0.07) * u, 0.2, 0.2, 6, 4), heat_mat, _xf(Vector3(x, deck_y + 0.09 * u, deck_z)))
	# Core mod: reactor orb in a chrome cage in front of the cockpit.
	if String(tech.get("core", "")) != "":
		var cc := _mod_color("core")
		var cz4 := dome_at.z - dome_r * 1.02 - 0.2 * u
		var at4 := Vector3(0, _top_at(0.0, cz4, 0.3 * u, dome_at.y) + 0.1 * u, cz4)
		_mi(MeshKit.blob(Vector3.ONE * 0.12 * u, 1.0, 1.0, 12, 8), _mat("core", cc, 2.6), _xf(at4))
		mk.add(MeshKit.lathe(_torus(0.17 * u, 0.018 * u), seg), chrome, _xf(at4, Vector3(90, 0, 0)))
		mk.add(MeshKit.lathe(_torus(0.17 * u, 0.018 * u), seg), chrome, _xf(at4, Vector3(0, 0, 90)))
	# Field mod: emitter ring round the hull with four nodes.
	if String(tech.get("field", "")) != "":
		var fc := _mod_color("field")
		var ring := Node3D.new()
		ring.position = Vector3(0, midy, 0)
		add_child(ring)
		var rr := maxf(w, box.size.z * 0.5) + 0.32 * u
		_mi(MeshKit.lathe(_torus(rr, 0.022 * u, 6), 48), _ring_mat("field", fc, 0.4), Transform3D.IDENTITY, ring)
		var node_mat := _mat("field_nodes", fc, 2.2)
		for k in 4:
			var a := TAU * float(k) / 4.0 + PI * 0.25
			_mi(MeshKit.blob(Vector3(0.07, 0.05, 0.07) * u, 0.5, 0.5, 8, 4), node_mat, _xf(Vector3(cos(a) * rr, 0, sin(a) * rr)), ring)
		_spin.append(ring)
		_spin_rate.append(0.6)
		_spin_part.append("field")
	# Drive mod: rings round every engine flame.
	if String(tech.get("drive", "")) != "":
		var dm := _ring_mat("drive", _mod_color("drive"), 0.9)
		for th: Node3D in _model.thrusters:
			var fr := float(th.get_meta("r", 0.2))
			_mi(MeshKit.lathe(_torus(fr * 1.35, fr * 0.14, 6), seg), dm, _xf(th.position + Vector3(0, 0, -0.04), Vector3(90, 0, 0)))
	# Full mod set: halo over the cockpit.
	if String(tech.get("set", "")) != "":
		var halo := Node3D.new()
		halo.position = Vector3(dome_at.x, dome_at.y + dome_r * 1.3 + 0.28 * u, dome_at.z)
		add_child(halo)
		var hr := maxf(dome_r * 0.75, 0.35 * u)
		_mi(MeshKit.lathe(_torus(hr, 0.035 * u, 6), 32), _ring_mat("halo", _set_color(String(tech.set)), 0.9), Transform3D.IDENTITY, halo)
		_spin.append(halo)
		_spin_rate.append(1.4)
		_spin_part.append("halo")
	# Technical Wonder: an orb per tier orbiting the craft; a crown at Transcendent.
	var tier := int(tech.get("tier", 0))
	if tier > 0:
		var wc: Color = tech.get("wonder_color", Color(1.0, 0.8, 0.4))
		var orbit := Node3D.new()
		orbit.position = Vector3(0, box.end.y + 0.25 * u, 0)
		add_child(orbit)
		var orr := maxf(w, box.size.z * 0.5) + 0.55 * u
		var om := _mat("motes", wc, 2.6)
		for k in tier:
			var a := TAU * float(k) / float(tier)
			_mi(MeshKit.blob(Vector3.ONE * 0.09 * u, 1.6, 1.6, 8, 6), om, _xf(Vector3(cos(a) * orr, 0, sin(a) * orr)), orbit)
		if tier >= 3:   # Transcendent: a second, smaller orb beside each one
			for k in tier:
				var a := TAU * float(k) / float(tier) + 0.35
				_mi(MeshKit.blob(Vector3.ONE * 0.055 * u, 1.6, 1.6, 8, 6), om, _xf(Vector3(cos(a) * orr, 0.12 * u, sin(a) * orr)), orbit)
		_spin.append(orbit)
		_spin_rate.append(0.9)
		_spin_part.append("motes")
	if not mk.empty():
		var mi := MeshInstance3D.new()
		mi.name = "TechBody"
		mi.mesh = mk.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _model._shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A part lights up when what it stands for works in a race:
## boosters, intakes, fins, cells, heat, core, field, drive, halo, motes.
func flash(part: String) -> void:
	_flash[part] = 1.0
	if part == "field_nodes" or part == "field":
		_flash["field"] = 1.0
		_flash["field_nodes"] = 1.0


func has_part(part: String) -> bool:
	return _mats.has(part)


func tick(dt: float, speed_ratio: float, boost_k: float) -> void:
	_t += dt
	_boost = boost_k
	for f in _fans:
		f.rotate_z(dt * (5.0 + 26.0 * clampf(speed_ratio, 0.0, 1.5) + 16.0 * boost_k))
	for k in _spin.size():
		_spin[k].rotate_y(dt * _spin_rate[k] * (1.0 + 3.0 * float(_flash.get(_spin_part[k], 0.0))))
	for part: String in _mats:
		var e: Array = _mats[part]
		var m: StandardMaterial3D = e[0]
		var c: Color = e[1]
		var base := float(e[2])
		var f := float(_flash.get(part, 0.0))
		var k := 1.0
		match part:
			"cells":
				k = 0.35 + 0.75 * clampf(energy, 0.0, 1.0)
			"heat":
				k = 0.85 + 0.15 * sin(_t * (9.0 + 4.0 * float(_heat_lvl)))
			"core":
				k = 0.85 + 0.2 * sin(_t * 4.0)
			"boosters", "afterburner", "turbo":
				k = 0.8 + 0.6 * boost_k
		k += f * 1.6
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			m.albedo_color = Color(c.r * minf(k, 2.0), c.g * minf(k, 2.0), c.b * minf(k, 2.0), clampf(c.a * (0.6 + 0.5 * k), 0.0, 1.0))
		else:
			m.albedo_color = c * base * k
	for part: String in _flash.keys():
		_flash[part] = maxf(0.0, float(_flash[part]) - dt * 1.6)
		if _flash[part] <= 0.0:
			_flash.erase(part)
