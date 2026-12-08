class_name DashScreen
extends Control
## Everything shown on the cockpit's screens, drawn into one atlas (a 2:1
## SubViewport owned by CockpitDash); each 3D screen shows one region of it.
## Laid out in design units (1024 x 512), scaled to the atlas resolution.
##   MAIN   speedometer (needle + digits, thrust ring), artificial horizon,
##          shield/hull bars, energy cells, drift meter (angle, combo
##          multiplier, score chain), the craft's own instrument, warnings
##   TOP    lap, race time, position, best lap
##   MAP    radar mini map: player arrow, rivals, next checkpoint, drift
##          zones, boost pads, hazards; heading-up or north-up; zooms out
##          with speed
##   COMMS  radio messages ("Checkpoint cleared", "Rival closing")

const DESIGN := Vector2(1024, 512)
const R_MAIN := Rect2(0, 0, 640, 320)
const R_MAP := Rect2(640, 0, 384, 384)
const R_TOP := Rect2(0, 320, 640, 128)
const R_COMMS := Rect2(640, 384, 384, 128)

var dash: CockpitDash
var _font: Font
# Track data for the radar, in world XZ.
var _track := PackedVector2Array()
var _drift_zone := PackedByteArray()
var _boosts := PackedVector2Array()
var _hazards := PackedVector2Array()


func setup(p_dash: CockpitDash) -> void:
	dash = p_dash
	_font = UiKit.bold()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var td: TrackData = dash.race.td
	var path: TrackPath = td.main
	for i in range(0, path.n, 2):
		_track.append(Vector2(path.pts[i].x, path.pts[i].z))
		# Drift zones: corners tighter than ~55 m radius.
		_drift_zone.append(1 if absf(path.curv[i]) > 0.018 else 0)
	for f: Dictionary in td.feats:
		var t := String(f.get("t", ""))
		if t in ["pod", "crate"]:
			continue
		var p := path.point_at(float(f.s), float(f.get("lane", 0.0)))
		if t == "boost":
			_boosts.append(Vector2(p.x, p.z))
		else:
			_hazards.append(Vector2(p.x, p.z))


func _draw() -> void:
	if dash == null or dash.racer == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / DESIGN)
	draw_rect(Rect2(Vector2.ZERO, DESIGN), Color(0, 0, 0, 0))
	_main(R_MAIN)
	_top(R_TOP)
	_map(R_MAP)
	_comms(R_COMMS)


# ---------------------------------------------------------------- helpers
func _bg(r: Rect2) -> void:
	var c := dash.screen_c
	draw_rect(r, Color(c.r * 0.06, c.g * 0.06, c.b * 0.08, 1.0))
	var step := 32.0
	var x := r.position.x + step
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(c.r, c.g, c.b, 0.05), 1.0)
		x += step
	var y := r.position.y + step
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(c.r, c.g, c.b, 0.05), 1.0)
		y += step
	draw_rect(r.grow(-3.0), Color(c.r, c.g, c.b, 0.35), false, 2.0)


func _text(p: Vector2, s: String, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, w := -1.0) -> void:
	var at := p
	if align == HORIZONTAL_ALIGNMENT_CENTER and w < 0.0:
		w = 400.0
		at.x -= w * 0.5
	draw_string(_font, at, s, align, w, sz, col)


func _bar(r: Rect2, frac: float, col: Color, label: String) -> void:
	draw_rect(r, Color(1, 1, 1, 0.08))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
	draw_rect(r, Color(col.r, col.g, col.b, 0.6), false, 1.5)
	_text(r.position + Vector2(0, -6), label, 15, dash.dim_c, HORIZONTAL_ALIGNMENT_LEFT, r.size.x)


# ---------------------------------------------------------------- MAIN
func _main(r: Rect2) -> void:
	_bg(r)
	var rc := dash.racer
	var accent := dash.screen_c
	var o := r.position
	# Speedometer: needle dial with the digits under it, thrust ring outside.
	var dc := o + Vector2(118, 168)
	var dr := 98.0
	var a0 := deg_to_rad(135.0)
	var a1 := deg_to_rad(405.0)
	var top_kmh := rc.max_speed * 1.35 * 3.6
	var kmh := maxf(rc.fwd_speed, 0.0) * 3.6
	var f := clampf(kmh / maxf(top_kmh, 1.0), 0.0, 1.0)
	draw_arc(dc, dr, a0, a1, 48, Color(1, 1, 1, 0.18), 6.0)
	draw_arc(dc, dr, a0, lerpf(a0, a1, f), 48, accent, 6.0)
	for k in 11:
		var a := lerpf(a0, a1, float(k) / 10.0)
		var dir := Vector2(cos(a), sin(a))
		draw_line(dc + dir * (dr - 14.0), dc + dir * (dr - 3.0), Color(1, 1, 1, 0.7), 2.5 if k % 2 == 0 else 1.5)
		if k % 2 == 0:
			_text(dc + dir * (dr - 30.0) + Vector2(0, 6), str(int(top_kmh * float(k) / 10.0 / 10.0) * 10), 14, dash.dim_c)
	# red zone
	draw_arc(dc, dr - 9.0, lerpf(a0, a1, 0.8), a1, 12, Color(1, 0.25, 0.2, 0.7), 4.0)
	var na := lerpf(a0, a1, f)
	var nd := Vector2(cos(na), sin(na))
	draw_line(dc - nd * 12.0, dc + nd * (dr - 8.0), Color(1.0, 0.35, 0.25), 4.0)
	draw_circle(dc, 9.0, Color(0.15, 0.15, 0.18))
	draw_circle(dc, 5.0, Color(1.0, 0.35, 0.25))
	_text(dc + Vector2(0, 62), "%d" % int(kmh), 44, Color.WHITE)
	_text(dc + Vector2(0, 84), "KM/H", 14, dash.dim_c)
	# Thrust ring: boost time when boosting, else the throttle.
	var boosting := rc.boost_time > 0.0
	var thrust := clampf(rc.boost_time / 2.5, 0.0, 1.0) if boosting else clampf(rc.in_throttle, 0.0, 1.0) * 0.6
	var tcol := UiKit.PINK if boosting else accent.lerp(Color.WHITE, 0.3)
	draw_arc(dc, dr + 10.0, a0, lerpf(a0, a1, thrust), 40, tcol, 5.0)
	_text(o + Vector2(118, 30), "BOOST" if boosting else "THRUST", 15, tcol)
	# Artificial horizon.
	var hc := o + Vector2(320, 110)
	_horizon(hc, 70.0)
	# Shield and hull, energy cells.
	var shield := clampf(rc.shield_time / maxf(dash.shield_max, 0.1), 0.0, 1.0)
	_bar(Rect2(o + Vector2(236, 204), Vector2(168, 14)), shield, Color(0.35, 0.8, 1.0), "SHIELD")
	var hull_c := UiKit.GREEN if dash.hull > 50.0 else (UiKit.GOLD if dash.hull > 25.0 else UiKit.RED)
	_bar(Rect2(o + Vector2(236, 242), Vector2(168, 14)), dash.hull / 100.0, hull_c, "HULL %d%%" % int(dash.hull))
	var emax := float(rc.T.energy_max)
	var cells := 10
	var lit := int(ceil(rc.energy / maxf(emax, 1.0) * float(cells) - 0.001))
	var ecol := UiKit.RED if rc.emergency or lit <= 2 else accent
	_text(o + Vector2(236, 276), "ENERGY", 15, dash.dim_c, HORIZONTAL_ALIGNMENT_LEFT, 168)
	for k in cells:
		var cr := Rect2(o + Vector2(236 + k * 17.0, 282), Vector2(14, 22))
		draw_rect(cr, ecol if k < lit else Color(1, 1, 1, 0.08))
	# Drift meter: slide angle, combo multiplier, score chain, charge.
	var mc := o + Vector2(530, 118)
	var mr := 82.0
	draw_arc(mc, mr, deg_to_rad(210.0), deg_to_rad(330.0), 32, Color(1, 1, 1, 0.2), 5.0)
	var ang := clampf(dash.drift_angle, -60.0, 60.0)
	var da := deg_to_rad(270.0 + ang)
	var drifting := rc.drift_dir != 0
	var tier_c: Color = SaucerModel.SPARK_COLORS[clampi(rc.drift_tier - 1, 0, 2)] if rc.drift_tier > 0 else accent
	if absf(ang) > 0.5:
		draw_arc(mc, mr, deg_to_rad(270.0), da, 16, tier_c if drifting else Color(1, 1, 1, 0.4), 7.0)
	draw_line(mc, mc + Vector2(cos(da), sin(da)) * (mr - 4.0), Color.WHITE, 3.0)
	_text(mc + Vector2(0, -mr - 12.0), "DRIFT %d°" % int(absf(ang)), 16, dash.dim_c)
	_text(mc + Vector2(0, 30), "x%d" % dash.combo, 46, UiKit.GOLD if dash.combo > 1 else Color(1, 1, 1, 0.5))
	_text(mc + Vector2(0, 54), "CHAIN %s" % UiKit.num(int(dash.chain)), 16, Color.WHITE if dash.chain > 0.0 else dash.dim_c)
	_bar(Rect2(o + Vector2(450, 196), Vector2(160, 12)), clampf(rc.drift_charge / 3.0, 0.0, 1.0), tier_c, "CHARGE")
	_extra(Rect2(o + Vector2(440, 226), Vector2(184, 84)))
	# Warnings: blinking chips across the top.
	var blink := int(dash.t * 3.0) % 2 == 0
	var wx := o.x + 236.0
	for w in [["energy", "LOW ENERGY"], ["hull", "HULL"], ["heat", "OVERHEAT"]]:
		if dash.warn.get(w[0], false):
			var wr := Rect2(Vector2(wx, o.y + 10), Vector2(54 + String(w[1]).length() * 7.0, 22))
			draw_rect(wr, Color(1, 0.2, 0.15, 0.85 if blink else 0.35))
			_text(wr.position + Vector2(wr.size.x * 0.5, 17), w[1], 14, Color.WHITE)
			wx += wr.size.x + 6.0


func _horizon(c: Vector2, rad: float) -> void:
	var circle := PackedVector2Array()
	for k in 40:
		var a := TAU * float(k) / 40.0
		circle.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(circle, Color(0.12, 0.35, 0.75))
	var roll := dash.roll
	var pitch := clampf(dash.pitch, -0.6, 0.6) * rad * 1.4
	var n := Vector2(sin(roll), cos(roll))      # "down" of the horizon line
	var t := Vector2(cos(roll), -sin(roll))
	var mid := c + n * pitch
	var ground := PackedVector2Array([mid - t * rad * 3.0, mid + t * rad * 3.0, mid + t * rad * 3.0 + n * rad * 3.0, mid - t * rad * 3.0 + n * rad * 3.0])
	var cut := Geometry2D.intersect_polygons(circle, ground)
	for poly in cut:
		draw_colored_polygon(poly, Color(0.45, 0.28, 0.12))
	draw_line(mid - t * rad, mid + t * rad, Color.WHITE, 2.0)
	for k in [-2, -1, 1, 2]:
		var p := mid - n * float(k) * rad * 0.28
		var w := rad * (0.22 if absi(k) == 1 else 0.36)
		if p.distance_to(c) < rad - 6.0:
			draw_line(p - t * w, p + t * w, Color(1, 1, 1, 0.6), 1.5)
	# fixed craft symbol
	draw_line(c + Vector2(-38, 0), c + Vector2(-12, 0), UiKit.GOLD, 4.0)
	draw_line(c + Vector2(12, 0), c + Vector2(38, 0), UiKit.GOLD, 4.0)
	draw_circle(c, 4.0, UiKit.GOLD)
	draw_arc(c, rad, 0.0, TAU, 40, dash.screen_c, 3.0)


## The craft's own instrument (from content/cockpits.json "extra").
func _extra(r: Rect2) -> void:
	var rc := dash.racer
	var w: Wonder = rc.wonder
	var charge := (w.charge / 100.0) if w else 0.0
	var accent := dash.screen_c
	draw_rect(r, Color(1, 1, 1, 0.04))
	match String(dash.theme.get("extra", "none")):
		"sail_tension":
			_text(r.position + Vector2(r.size.x * 0.5, 16), "SAIL TENSION", 15, dash.dim_c)
			var ratio := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.3)
			var tack := w.tack if w else 0.0
			for k in 2:
				var side := -1.0 if k == 0 else 1.0
				var ten := clampf(ratio * (0.62 + side * rc.in_steer * 0.35) + tack * 0.3, 0.0, 1.0)
				var br := Rect2(r.position + Vector2(24 + k * 92, 26), Vector2(52, 50))
				draw_rect(br, Color(1, 1, 1, 0.08))
				draw_rect(Rect2(br.position + Vector2(0, br.size.y * (1.0 - ten)), Vector2(br.size.x, br.size.y * ten)), UiKit.GOLD.lerp(UiKit.RED, maxf(0.0, ten - 0.8) * 5.0))
				_text(br.position + Vector2(br.size.x * 0.5, br.size.y + 0.0), "L" if k == 0 else "R", 14, Color.WHITE)
		"pulse":
			var c := r.position + Vector2(48, 46)
			var pulse := 0.5 + 0.5 * sin(dash.t * TAU * 1.2)
			draw_arc(c, 28.0, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.25), 4.0)
			draw_arc(c, 28.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 32, accent, 5.0)
			draw_circle(c, 6.0 + pulse * 6.0, Color(accent.r, accent.g, accent.b, 0.4 + pulse * 0.5))
			_text(r.position + Vector2(128, 36), "PULSAR", 15, dash.dim_c)
			_text(r.position + Vector2(128, 66), "%d%%" % int(charge * 100.0), 28, Color.WHITE)
		"heat":
			var heat := (w.heat / 100.0) if w else 0.0
			_bar(Rect2(r.position + Vector2(14, 30), Vector2(r.size.x - 28, 12)), charge, accent, "JET DISK")
			_bar(Rect2(r.position + Vector2(14, 66), Vector2(r.size.x - 28, 12)), heat, UiKit.RED if heat > 0.75 else Color(1.0, 0.55, 0.15), "CORE HEAT")
		"collector":
			_text(r.position + Vector2(r.size.x * 0.5, 16), "SOLAR COLLECTORS", 15, dash.dim_c)
			for k in 6:
				var fill := clampf(charge * 6.0 - float(k), 0.0, 1.0)
				var br := Rect2(r.position + Vector2(14 + k * 28, 26), Vector2(22, 40))
				draw_rect(br, Color(1, 1, 1, 0.08))
				draw_rect(Rect2(br.position + Vector2(0, br.size.y * (1.0 - fill)), Vector2(br.size.x, br.size.y * fill)), Color(1.0, 0.62, 0.15).lerp(Color(1.0, 0.9, 0.5), fill))
			var flux := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.5) * 100.0 + (60.0 if rc.boost_time > 0.0 else 0.0)
			_text(r.position + Vector2(r.size.x * 0.5, 82), "FLUX %d kW" % int(flux * 12.0), 14, Color.WHITE)
		_:
			var emax := float(rc.T.energy_max)
			_text(r.position + Vector2(r.size.x * 0.5, 22), "DARK MATTER CORE", 15, dash.dim_c)
			_text(r.position + Vector2(r.size.x * 0.5, 64), "%d%%" % int(rc.energy / maxf(emax, 1.0) * 100.0), 36, Color.WHITE)


# ---------------------------------------------------------------- TOP
func _top(r: Rect2) -> void:
	_bg(r)
	var rc := dash.racer
	var race: Node = dash.race
	var laps: int = race.td.laps
	var cells := [
		["LAP", "%d/%d" % [clampi(rc.lap, 1, laps), laps] if not rc.finished else "DONE"],
		["TIME", UiKit.time_str(race.time if not rc.finished else rc.finish_time)],
		["POS", "%s/%d" % [UiKit.ordinal(rc.place), race.racers.size()]],
		["BEST", UiKit.time_str(float(rc.stats.get("best_lap", 0.0))) if rc.stats.has("best_lap") else "--:--"],
	]
	var cw := r.size.x / 4.0
	for k in cells.size():
		var x := r.position.x + cw * (float(k) + 0.5)
		_text(Vector2(x, r.position.y + 34), cells[k][0], 18, dash.dim_c)
		var col := Color.WHITE
		if k == 2 and rc.place == 1:
			col = UiKit.GOLD
		if k == 0 and rc.lap == laps and not rc.finished:
			col = UiKit.GOLD
		_text(Vector2(x, r.position.y + 90), cells[k][1], 44, col)
		if k > 0:
			draw_line(Vector2(r.position.x + cw * k, r.position.y + 18), Vector2(r.position.x + cw * k, r.end.y - 18), Color(1, 1, 1, 0.12), 2.0)


# ---------------------------------------------------------------- MAP
func _map(r: Rect2) -> void:
	_bg(r)
	var rc := dash.racer
	var c := r.get_center()
	var rad := r.size.x * 0.46
	var accent := dash.screen_c
	draw_circle(c, rad, Color(0, 0, 0, 0.35))
	for k in 3:
		draw_arc(c, rad * float(k + 1) / 3.0, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.15), 1.5)
	draw_line(c - Vector2(rad, 0), c + Vector2(rad, 0), Color(accent.r, accent.g, accent.b, 0.1), 1.0)
	draw_line(c - Vector2(0, rad), c + Vector2(0, rad), Color(accent.r, accent.g, accent.b, 0.1), 1.0)
	var me := Vector2(rc.global_position.x, rc.global_position.z)
	var hd := Vector2(rc.heading.x, rc.heading.z)
	if hd.length() < 0.01:
		hd = Vector2(0, -1)
	hd = hd.normalized()
	var north := dash.north_up
	# Zoom out at speed: about 110 m across standing, 260 m flat out.
	var ratio := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.3)
	var span := lerpf(110.0, 260.0, clampf(ratio, 0.0, 1.0))
	dash.map_span = span
	var k := rad / span
	var rgt := Vector2(-hd.y, hd.x)
	var to_map := func(p: Vector2) -> Vector2:
		var d := p - me
		if north:
			return c + d * k
		return c + Vector2(d.dot(rgt), -d.dot(hd)) * k
	# Track: road, drift zones in orange.
	var run := PackedVector2Array()
	var zone := PackedVector2Array()
	var lim := rad * 1.02
	for i in _track.size() + 1:
		var j := i % _track.size()
		var q: Vector2 = to_map.call(_track[j])
		var inside := q.distance_to(c) < lim
		if inside:
			run.append(q)
		if (not inside or i == _track.size()) and run.size() > 1:
			draw_polyline(run, Color(0.85, 0.9, 1.0, 0.85), 6.0)
		if not inside:
			run.clear()
		if inside and _drift_zone[j] == 1:
			zone.append(q)
		elif zone.size() > 1:
			draw_polyline(zone, Color(1.0, 0.55, 0.15, 0.95), 7.0)
			zone.clear()
		else:
			zone.clear()
	if zone.size() > 1:
		draw_polyline(zone, Color(1.0, 0.55, 0.15, 0.95), 7.0)
	# Boost pads, hazards.
	for b in _boosts:
		var q: Vector2 = to_map.call(b)
		if q.distance_to(c) < rad:
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(7, 5), q + Vector2(-7, 5)]), Color(1.0, 0.35, 0.85))
	var blink := 0.6 + 0.4 * sin(dash.t * 8.0)
	for h in _hazards:
		var q: Vector2 = to_map.call(h)
		if q.distance_to(c) < rad:
			draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.2, 0.15, blink))
	# Next checkpoint: a diamond (an arrow on the rim when it's out of range).
	var cp: Vector2 = to_map.call(dash.next_cp_pos)
	var cpd := cp - c
	var cp_col := Color(0.4, 1.0, 0.5)
	if cpd.length() > rad - 10.0:
		cp = c + cpd.normalized() * (rad - 10.0)
	draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -9), cp + Vector2(9, 0), cp + Vector2(0, 9), cp + Vector2(-9, 0)]), cp_col)
	# Rivals.
	for o: Racer in dash.race.racers:
		if o == rc:
			continue
		var q: Vector2 = to_map.call(Vector2(o.global_position.x, o.global_position.z))
		if q.distance_to(c) > rad:
			continue
		var col: Color = o.pilot.color if not o.is_ghost else Color(1, 1, 1, 0.4)
		draw_circle(q, 7.0, Color(0, 0, 0, 0.6))
		draw_circle(q, 5.5, col)
	# Player arrow: points up (heading-up) or along the heading (north-up).
	var fwd := Vector2(0, -1) if not north else hd
	var side := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(PackedVector2Array([c + fwd * 15.0, c - fwd * 9.0 + side * 9.0, c - fwd * 4.0, c - fwd * 9.0 - side * 9.0]), Color.WHITE)
	draw_arc(c, rad, 0.0, TAU, 48, accent, 3.0)
	_text(r.position + Vector2(r.size.x * 0.5, 26), "N-UP" if north else "HDG-UP", 15, dash.dim_c)
	_text(r.position + Vector2(r.size.x * 0.5, r.size.y - 12), "%d m" % int(span), 15, dash.dim_c)
	if not north:
		# north (world -Z) marker on the rim
		var nw := Vector2(0, -1)
		var nq := c + Vector2(nw.dot(rgt), -nw.dot(hd)).normalized() * (rad - 14.0)
		_text(nq + Vector2(0, 6), "N", 16, UiKit.GOLD)


# ---------------------------------------------------------------- COMMS
func _comms(r: Rect2) -> void:
	_bg(r)
	var live := dash.comms_t > 0.0
	_text(r.position + Vector2(18, 28), "COMMS · CH 1", 15, dash.dim_c, HORIZONTAL_ALIGNMENT_LEFT, 300)
	draw_circle(r.position + Vector2(r.size.x - 22, 22), 6.0, UiKit.GREEN if live and int(dash.t * 4.0) % 2 == 0 else Color(1, 1, 1, 0.15))
	if live:
		var shown := dash.comms.substr(0, int(dash.comms_age * 40.0))
		draw_multiline_string(_font, r.position + Vector2(18, 62), shown, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 25, 2, dash.comms_color)
	else:
		_text(r.position + Vector2(18, 84), "· · ·", 30, Color(1, 1, 1, 0.25), HORIZONTAL_ALIGNMENT_LEFT, 200)
