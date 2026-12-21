class_name Pickups
extends Node3D
## Energy Pods, item crates, boost pads and Star Shards. Everything is
## drawn with MultiMeshes and collected by distance checks (no physics).

const POD_R := 2.4
const CRATE_R := 2.7
const POD_RESPAWN := 8.0
const CRATE_RESPAWN := 2.5
const PAD_LEN := 7.0
const PAD_W := 3.2

var race: Node
var td: TrackData
var pods: Array[Dictionary] = []
var crates: Array[Dictionary] = []
var pads: Array[Dictionary] = []
var shards: Array[Dictionary] = []
## Detailed models (kept for checks).
var pod_mesh: Mesh
var crate_mesh: Mesh
## How pods and crates are drawn: one light MultiMesh for the whole track
## ("far", one draw), plus a detailed MultiMesh per row or line of pickups
## ("groups") shown only while a race camera is within `_lod` metres of it;
## while a group is shown, its pickups are hidden in the far one.
## {far: MultiMesh, groups: [{mmi, centre, members, near}], slot: [[group, index]]}
var _pod_draw := {}
var _crate_draw := {}
var _lod := 66.0
## A group holds at most CHUNK pickups within CHUNK_SPAN metres of track.
const CHUNK := 8
const CHUNK_SPAN := 30.0
var _t := 0.0


func setup(p_race: Node) -> void:
	race = p_race
	td = race.td
	var path := td.main
	for f in td.feats:
		var i := path.index_at(f.s)
		match f.t:
			"pod":
				var h: float = f.get("h", 0.0)
				pods.append({"pos": path.pts[i] + path.rgt[i] * f.lane + path.upv[i] * (1.2 + h), "s": f.s, "lane": f.lane, "active": true, "t": 0.0})
			"crate":
				if race.req.get("mode", "") == "tt":
					continue
				crates.append({"pos": path.pts[i] + path.rgt[i] * f.lane + path.upv[i] * 1.4, "s": f.s, "lane": f.lane, "active": true, "t": 0.0})
			"boost":
				pads.append({"s": f.s, "lane": f.lane, "i": i})
	if race.req.get("mode", "") != "boss":
		for sh in td.shards:
			shards.append({"pos": sh.pos, "slot": sh.slot, "active": true})
	_build_buckets()
	_build_visuals()


## Pickups indexed by track sample so each racer only checks nearby ones.
var _pod_bucket := []
var _crate_bucket := []
const BUCKET := 8   # samples per bucket (16 m)


func _build_buckets() -> void:
	var nb := td.main.n / BUCKET + 1
	_pod_bucket.resize(nb)
	_crate_bucket.resize(nb)
	for b in nb:
		_pod_bucket[b] = PackedInt32Array()
		_crate_bucket[b] = PackedInt32Array()
	for k in pods.size():
		var b: int = td.main.index_at(pods[k].s) / BUCKET
		_pod_bucket[b].append(k)
	for k in crates.size():
		var b: int = td.main.index_at(crates[k].s) / BUCKET
		_crate_bucket[b].append(k)


func _near(buckets: Array, idx: int) -> PackedInt32Array:
	var nb := buckets.size()
	var b := idx / BUCKET
	var out := PackedInt32Array()
	for d in [-1, 0, 1]:
		out.append_array(buckets[posmod(b + d, nb)])
	return out


func _build_visuals() -> void:
	# Detailed models (PickupArt): crates with glass "?" panels and a core,
	# pods as crystals in gyro rings, shards as gold stars in a halo.
	var mats := PickupArt.materials(Themes.for_track(td))
	var lite := String(Game.quality()) == "low"
	_lod = float(Gfx.q().get("lod", 55.0))
	pod_mesh = PickupArt.pod_mesh(mats.pod, lite)
	crate_mesh = PickupArt.crate_mesh(mats.solid, mats.glass, lite)
	_pod_draw = _drawn(pods, pod_mesh, PickupArt.pod_far_mesh(mats.pod), "Pods")
	_crate_draw = _drawn(crates, crate_mesh, PickupArt.crate_far_mesh(mats.solid, mats.glass), "Crates")
	# Boost pads: chevrons on the road.
	var path := td.main
	for p in pads:
		var mi := MeshInstance3D.new()
		mi.mesh = _chevron_mesh()
		var i: int = p.i
		mi.transform = Transform3D(Basis(path.rgt[i], path.upv[i], -path.tan[i]), path.pts[i] + path.rgt[i] * float(p.lane) + path.upv[i] * 0.05)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/boost_pad.gdshader")
		mi.material_override = m
		add_child(mi)
	# Star Shards: gold until collected on an earlier run, then silver.
	var have: Array = Save.shards_for(td.id)
	var gold := PickupArt.shard_mesh(mats.gold)
	var silver := PickupArt.shard_mesh(mats.gold_dim)
	var halo_tex := Gfx.soft_dot()
	for sh in shards:
		var mi := MeshInstance3D.new()
		var collected: bool = have[sh.slot]
		mi.mesh = silver if collected else gold
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = sh.pos
		add_child(mi)
		# A soft glow behind it so it shows from far off, glow or not.
		var glow := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(4.2, 4.2)
		glow.mesh = q
		glow.material_override = Gfx.additive(Color(1.0, 0.8, 0.35) * (0.35 if collected else 0.8), halo_tex, true)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(glow)
		sh["node"] = mi


## Sets up near/far drawing for `items` (see `_pod_draw`). Groups follow the
## track (sorted by s), so each row or line of pickups is one group.
func _drawn(items: Array, near_mesh: Mesh, far_mesh: Mesh, node_name: String) -> Dictionary:
	var far := _mm(far_mesh, items.size(), Vector3.ZERO, node_name + "Far")
	for k in items.size():
		far.multimesh.set_instance_transform(k, Transform3D(Basis(), items[k].pos))
	var order: Array = range(items.size())
	order.sort_custom(func(a: int, b: int) -> bool: return float(items[a].s) < float(items[b].s))
	var members := []
	for k: int in order:
		if members.is_empty() or members[-1].size() >= CHUNK or float(items[k].s) - float(items[members[-1][0]].s) > CHUNK_SPAN:
			members.append([])
		members[-1].append(k)
	var groups := []
	var slot := []
	slot.resize(items.size())
	for g in members.size():
		var centre := Vector3.ZERO
		for k: int in members[g]:
			centre += items[k].pos
		centre /= float(members[g].size())
		var mmi := _mm(near_mesh, members[g].size(), centre, "%s%d" % [node_name, g])
		mmi.visible = false
		for j in members[g].size():
			var k: int = members[g][j]
			slot[k] = [g, j]
			mmi.multimesh.set_instance_transform(j, Transform3D(Basis(), items[k].pos - centre))
		groups.append({"mmi": mmi, "centre": centre, "members": members[g], "near": false})
	return {"far": far.multimesh, "groups": groups, "slot": slot, "items": items}


## Shows the detailed model for groups a race camera is near (with a little
## slack so a group at the edge doesn't flicker between the two).
func _update_lod() -> void:
	var eyes := PackedVector3Array()
	if race:
		for c in race.cams:
			if is_instance_valid(c) and c.is_inside_tree():
				eyes.append(c.global_position)
	if eyes.is_empty() and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam:
			eyes.append(cam.global_position)
	for draw: Dictionary in [_pod_draw, _crate_draw]:
		if draw.is_empty():
			continue
		for g: Dictionary in draw.groups:
			var lim := _lod + (6.0 if g.near else -6.0)
			var near := false
			for e in eyes:
				if e.distance_squared_to(g.centre) < lim * lim:
					near = true
					break
			if near != g.near:
				g.near = near
				g.mmi.visible = near
				for k: int in g.members:
					_place(draw, k)


func _mm(mesh: Mesh, count: int, at: Vector3, node_name: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.position = at
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


static func _chevron_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := PAD_W * 0.5
	var l := PAD_LEN
	# A flat quad; the shader draws animated chevrons in it.
	var a := Vector3(-w, 0, l * 0.5)
	var b := Vector3(w, 0, l * 0.5)
	var c := Vector3(-w, 0, -l * 0.5)
	var d := Vector3(w, 0, -l * 0.5)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(0, 1)); st.add_vertex(c)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(0, 1)); st.add_vertex(c)
	st.set_uv(Vector2(1, 1)); st.add_vertex(d)
	return st.commit()


func tick(dt: float) -> void:
	_t += dt
	var path := td.main
	for p in pods:
		if not p.active:
			p.t -= dt
			if p.t <= 0.0:
				p.active = true
	for c in crates:
		if not c.active:
			c.t -= dt
			if c.t <= 0.0:
				c.active = true
	for r: Racer in race.racers:
		if r.rescue_time > 0.0 or r.is_ghost or r.finished:
			continue
		var rp := r.global_position
		var pod_r := POD_R * r.pod_magnet_mult
		var near_crates := _near(_crate_bucket, r.track_idx)
		for pk in _near(_pod_bucket, r.track_idx):
			var p: Dictionary = pods[pk]
			if p.active and rp.distance_squared_to(p.pos) < pod_r * pod_r:
				p.active = false
				p.t = POD_RESPAWN
				r.add_energy(race.tuning.pod_energy * race.mod_pod * r.pod_mult)
				r.stats.pods += 1
				if r.pod_mult > 1.0:
					r.perk_used("pod_pct", race.tuning.pod_energy * race.mod_pod * (r.pod_mult - 1.0))
				if r.pod_magnet_mult > 1.0 and rp.distance_squared_to(p.pos) > POD_R * POD_R:
					r.perk_used("pod_magnet_pct")
				r.emit_signal("event", "pod", {})
		if r.item == "" and r.item_roll <= 0.0:
			for ck in near_crates:
				var c: Dictionary = crates[ck]
				if c.active and rp.distance_squared_to(c.pos) < CRATE_R * CRATE_R:
					c.active = false
					c.t = CRATE_RESPAWN
					r.item = race.items.roll(r)
					r.item_roll = 0.9
					r.emit_signal("event", "item_roll", {})
					break
		else:
			for ck in near_crates:
				var c: Dictionary = crates[ck]
				if c.active and rp.distance_squared_to(c.pos) < CRATE_R * CRATE_R:
					c.active = false
					c.t = CRATE_RESPAWN
					r.emit_signal("event", "crate_smash", {})
		if r.grounded:
			for p in pads:
				var ds := path.delta(p.s, float(r.track_idx) * path.step)
				if ds > -PAD_LEN * 0.5 - 1.0 and ds < PAD_LEN * 0.5 + 1.0 and absf(r.lateral - float(p.lane)) < PAD_W * 0.5 + 1.0:
					if r.boost_time < 0.3:
						r.give_boost(race.tuning.pad_boost_time, "pad")
		if r.is_human:
			for sh in shards:
				if sh.active and rp.distance_squared_to(sh.pos) < 3.2 * 3.2:
					sh.active = false
					sh.node.visible = false
					r.stats.shards += 1
					var new_one: bool = race.on_shard(r, sh.slot)
					r.emit_signal("event", "shard", {"new": new_one})
	_update_visuals()


func _update_visuals() -> void:
	# Spin and bob happen in the shader; only collected/respawned state changes here.
	for k in pods.size():
		var p: Dictionary = pods[k]
		var shown: bool = p.active
		if p.get("shown", null) != shown:
			p["shown"] = shown
			p["sc"] = 1.0 if shown else 0.001
			_place(_pod_draw, k)
	for k in crates.size():
		var c: Dictionary = crates[k]
		var s := 1.0
		if not c.active:
			s = clampf(1.0 - c.t / 0.4, 0.001, 1.0) if c.t < 0.4 else 0.001
		if c.get("shown", -1.0) != s:
			c["shown"] = s
			c["sc"] = s
			_place(_crate_draw, k)
	_update_lod()
	for sh in shards:
		if sh.active:
			sh.node.rotation.y = _t * 2.0


## Writes pickup `k`'s size (shown, shrinking or gone) into its group and
## into the far MultiMesh (where it is hidden while its group is near).
func _place(draw: Dictionary, k: int) -> void:
	var item: Dictionary = draw.items[k]
	var sc: float = item.get("sc", 1.0)
	var at: Array = draw.slot[k]
	var g: Dictionary = draw.groups[at[0]]
	g.mmi.multimesh.set_instance_transform(at[1], Transform3D(Basis().scaled(Vector3.ONE * sc), item.pos - g.centre))
	var far_sc := 0.001 if g.near else sc
	draw.far.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * far_sc), item.pos))


## AI helper: the best active pickup of `kind` between s0 and s1 near `lat`.
func next_target(kind: String, s0: float, s1: float, lat: float) -> Dictionary:
	var list := pods if kind == "pod" else crates
	var best := {}
	var best_score := INF
	var path := td.main
	for p in list:
		if not p.active:
			continue
		var ds := path.delta(s0, p.s)
		if ds < 0.0 or ds > s1 - s0:
			continue
		var score := absf(float(p.lane) - lat) + ds * 0.04
		if score < best_score:
			best_score = score
			best = p
	return best
