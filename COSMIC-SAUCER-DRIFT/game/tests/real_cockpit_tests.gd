extends RefCounted
## Smoke group "realcockpit": the realistic cockpit (setting "Cockpit detail"),
## its driver and the sculpted pilots.
## Run alone: CSD_SMOKE=realcockpit godot --headless --path . res://tests/smoke.tscn --fixed-fps 60

var t: Node   # the smoke test (check(), get_tree(), _cockpit_race())


func _init(smoke: Node) -> void:
	t = smoke


func check(what: String, ok: bool, detail := "") -> void:
	t.check(what, ok, detail)


func run() -> void:
	Save.data = Save.defaults()
	Save.data.tutorial_done = true
	check("cockpit detail: realistic by default", String(Save.setting("cockpit_detail")) == "real" and CockpitShell.available())
	Save.data.settings.cockpit_detail = "classic"
	check("cockpit detail: Classic is one setting away", not CockpitShell.available())
	Save.data.settings.cockpit_detail = "real"
	Save.data.settings.dash3d = false
	check("Classic instruments still win over the realistic deck", not CockpitShell.available())
	Save.data.settings.dash3d = true
	_heads()
	_lite_models()
	await _deck()


## Every pilot has a sculpted head that fits them, and every mood moves it.
func _heads() -> void:
	var missing := []
	var eyes := []
	var heavy := []
	var still := []
	for p: Dictionary in Catalog.PILOTS:
		var id := String(p.id)
		if not AlienHead.has(id) or AlienHead.info(id).is_empty() or not AlienHead.SECOND.has(id):
			missing.append(id)
			continue
		if (AlienHead.info(id).eyes as Array).size() != int(p.eyes):
			eyes.append(id)
		var h := AlienHead.new()
		t.add_child(h)
		h.build(p)
		var tris := 0
		for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh is ArrayMesh:
				tris += mi.mesh.surface_get_array_index_len(0) / 3
		if tris > 26000:
			heavy.append("%s %d" % [id, tris])
		var seen := {}
		for mood: int in PilotModel.Mood.values():
			for k in 40:
				h.animate(0.05, mood, 0.5, 1.0)
			seen["%.2f %.2f %.2f" % [h.face.get_shader_parameter("jaw"), h.face.get_shader_parameter("smile"), h.face.get_shader_parameter("knit")]] = true
		if seen.size() < 7:
			still.append(id)
		h.free()
	check("all %d pilots have a sculpted head" % Catalog.PILOTS.size(), missing.is_empty(), str(missing))
	check("each has as many eyes as the pilot", eyes.is_empty(), str(eyes))
	check("heads are light enough (under 26,000 triangles with suit and seat)", heavy.is_empty(), str(heavy))
	check("every mood changes every face", still.is_empty(), str(still))
	var h := AlienHead.new()
	t.add_child(h)
	h.build(Catalog.pilot("nova"))
	var open := 0
	h._next_blink = 0.0
	var low := 9.0
	for k in 20:
		h.animate(0.016, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
		low = minf(low, float(h._lids[0].get_shader_parameter("top")))
		open += 1
	check("eyelids close on a blink", low < 0.1, "%.2f" % low)
	h.talk = 1.0
	var jaw := 0.0
	for k in 40:
		h.animate(0.03, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
		jaw = maxf(jaw, float(h.face.get_shader_parameter("jaw")))
	check("the mouth moves while talking", jaw > 0.15, "%.2f" % jaw)
	h.free()


## The coarser models for Low and Medium must have every part of the full ones.
func _lite_models() -> void:
	for pair: Array in [[CockpitShell.SCENE, CockpitShell.SCENE_LITE], [CockpitDriver.SCENE, CockpitDriver.SCENE_LITE]]:
		var full: Node = (load(pair[0]) as PackedScene).instantiate()
		var lite: Node = (load(pair[1]) as PackedScene).instantiate()
		var bad := []
		var tf := 0
		var tl := 0
		for c in full.get_children():
			var o := lite.get_node_or_null(NodePath(c.name)) as MeshInstance3D
			if not c is MeshInstance3D:
				continue
			if o == null or o.mesh.get_surface_count() != c.mesh.get_surface_count() or not o.transform.is_equal_approx(c.transform) \
					or not o.mesh.get_aabb().size.is_equal_approx(c.mesh.get_aabb().size) and (o.mesh.get_aabb().size - c.mesh.get_aabb().size).length() > 0.02:
				bad.append(c.name)
				continue
			for i in c.mesh.get_surface_count():
				tf += c.mesh.surface_get_array_index_len(i) / 3
				tl += o.mesh.surface_get_array_index_len(i) / 3
		check("%s matches the full model (run tools/make_lite_meshes.gd after a change)" % String(pair[1]).get_file(), bad.is_empty(), str(bad))
		check("%s is lighter" % String(pair[1]).get_file(), tl < tf * 0.6, "%d of %d triangles" % [tl, tf])
		full.free()
		lite.free()


func _deck() -> void:
	var race: Race = await t._cockpit_race("dragon")
	var me: Racer = race.cams[0].target
	var d := me.model.dash as RealDeck
	check("the realistic deck is in the craft", d != null)
	if d == null:
		race.queue_free()
		await t.get_tree().process_frame
		return
	race.set_physics_process(false)
	var info := d.info()
	var mask: int = race.cams[0].cockpit_mask
	check("it keeps the craft's own theme", info.theme == "Quasar Dragon", str(info.theme))
	check("six screens (main, top, map, portrait, comms, gap)", info.screens == 6)
	check("few draw calls: the deck is a handful of meshes", d.shell.meshes.size() < 60, str(d.shell.meshes.size()))
	check("deck and driver are on the player's cockpit layer", d.shell.meshes.all(func(m: GeometryInstance3D) -> bool: return m.layers == mask))
	check("an alien driver: two hands, two arms", d.driver != null and d.driver.hands.size() == 2 and d.driver.sleeves.size() == 2)
	check("the sculpted pilot is on the camera", d._portrait is AlienPortrait and (d._portrait as AlienPortrait).alien != null)
	# Steering turns the yoke, the hands go with it, the arms still point back
	# to elbows that stay put.
	var cuff := func(k: int, p: Vector3) -> Vector3:
		return d._yoke.transform * (d.driver.transform * (d.driver.hands[k].transform * (d.driver.sleeves[k].transform * p)))
	me.in_steer = 0.0
	for k in 30:
		d._animate(0.05)
	var h0: Vector3 = cuff.call(0, Vector3.ZERO)
	var home: Vector3 = d.driver._elbow[0]
	me.in_steer = 1.0
	for k in 30:
		d._animate(0.05)
	var h1: Vector3 = cuff.call(0, Vector3.ZERO)
	var arm: Vector3 = cuff.call(0, CockpitDriver.ELBOW - CockpitDriver.CUFF) - h1
	check("yoke turns with the steering", float(d.info().yoke_roll) < -0.3, str(d.info().yoke_roll))
	check("the hands go with the yoke", h1.distance_to(h0) > 0.08, "%.3f" % h1.distance_to(h0))
	check("the arm still points to its elbow", arm.angle_to(home - h1) < 0.06, "%.3f" % arm.angle_to(home - h1))
	# Fingers.
	me.in_throttle = 1.0
	me.boost_time = 0.0
	me.item = "rocket"
	for k in 10:
		d._animate(0.05)
	check("throttle: the trigger finger pulls", d.driver._press[0].y > 0.1, str(d.driver._press[0]))
	check("left thumb rests while you keep the item", d.driver._press[1].x < 0.02, str(d.driver._press[1]))
	me.item = ""
	d._animate(0.05)
	check("using an item: the thumb presses", d.driver._press[1].x > 0.08, str(d.driver._press[1]))
	me.boost_time = 1.0
	d._animate(0.1)
	check("boost: the other thumb presses", d.driver._press[0].x > 0.08, str(d.driver._press[0]))
	# Screens wake up, then stay on.
	for k in 40:
		d._animate(0.05)
	check("all screens are switched on", d._booted and d._screen_mats.all(func(m: ShaderMaterial) -> bool: return is_equal_approx(float(m.get_shader_parameter("power")), 1.0)))
	# Hits and warnings.
	me.event.emit("hit", {"kind": "rocket", "by": null})
	var most := 0.0
	for k in 6:
		d._animate(0.016)
		most = maxf(most, d.shell.position.length())
	check("a hit shakes the cabin a little", most > 0.001 and most < 0.04, "%.4f" % most)
	Save.data.settings.reduce_motion = true
	d._animate(0.016)
	check("Reduce motion: no shaking", d.shell.position == Vector3.ZERO)
	Save.data.settings.reduce_motion = false
	me.energy = 1.0
	d._state(0.016)
	for k in 20:
		d._animate(0.05)
	check("a warning turns the light strips red", d.shell._alarm > 0.2, "%.2f" % d.shell._alarm)
	# The sun is worked out where the craft is now, not where it was.
	me.global_position += Vector3(3, 0, 5)
	d.shell._track_sun()
	var inv: Transform3D = d.shell.get_global_transform_interpolated().affine_inverse()
	check("the cabin's sun follows the craft without a delay", (d.shell.solid.get_shader_parameter("to_cabin") as Transform3D).is_equal_approx(inv))
	# A race that lowers its graphics swaps to the light surfaces, and back.
	var quality_was: String = String(Save.setting("quality"))
	Save.data.settings.quality = "high"
	d.shell._track_sun()
	var full := d.shell.solid.shader
	Save.data.settings.quality = "low"
	d.shell._track_sun()
	check("Low graphics: light surfaces, swapped live", CockpitShell.lite() and d.shell.solid.shader != full
		and d.shell.sunlit.all(func(m: ShaderMaterial) -> bool: return m.shader.resource_path.contains("_lite")))
	check("Low graphics: told how strong the light is", (d.shell.solid.get_shader_parameter("sun_rgb") as Vector3).length() > 0.1
		and (d.shell.solid.get_shader_parameter("dome_rgb") as Vector3).length() > 0.1)
	Save.data.settings.quality = "high"
	d.shell._track_sun()
	check("and back again", d.shell.solid.shader == full)
	Save.data.settings.quality = quality_was
	# Your own boost ring stays outside the cabin; the others see it.
	var own := race._own_fx_layer(me)
	check("own boost ring hidden from the driver", own != 1 and (race.cams[0].cull_mask & own) == 0, str(own))
	check("rivals' rings are visible to all", race._own_fx_layer(race.racers[1] if race.racers[1] != me else race.racers[0]) == 1)
	race._set_cockpit(me, false)
	check("own ring visible again from behind", race._own_fx_layer(me) == 1)
	# The heart races with the craft.
	var s := d._screen as DashScreenHD
	check("instruments are the fine ones", s != null)
	race.queue_free()
	await t.get_tree().process_frame
	Save.data = Save.defaults()
	Save.data.tutorial_done = true
