class_name DashScreenHD
extends DashScreen
## The realistic cockpit's instruments (RealDeck): the same numbers as
## DashScreen, redrawn for the bigger screens. Every label is large enough to
## read at 1280x720 (at least 9 px tall), lines are smoothed and lit parts
## bloom. New: the gap strip (NAV) with the racers just ahead and behind and
## the item you hold.

const H_MAIN := Rect2(0, 0, 640, 304)
const H_TOP := Rect2(0, 304, 640, 80)
const H_COMMS := Rect2(0, 384, 544, 120)
const H_MAP := Rect2(640, 0, 384, 384)
const H_NAV := Rect2(640, 384, 384, 85)
const H_WRIST := Rect2(544, 384, 96, 128)
const REGION := {"main": H_MAIN, "top": H_TOP, "comms": H_COMMS, "map": H_MAP, "nav": H_NAV, "wrist": H_WRIST}

var _fine: FontVariation
var _icon: ItemIcon
var _thick := 1.0
## Eased copies, so bars and needles glide instead of stepping.
var _kmh := 0.0
var _hull := 100.0
var _core := 1.0
var _shield := 0.0
var _last_t := 0.0
## The driver's heart (beats a minute), and where in the beat it is.
var bpm := 64.0
var _beat := 0.0


func setup(p_dash: CockpitDash) -> void:
	super(p_dash)
	_fine = FontVariation.new()
	_fine.base_font = ThemeDB.fallback_font
	_fine.variation_embolden = 0.35
	_fine.variation_transform = Transform2D(Vector2(0.94, 0), Vector2(0, 1), Vector2.ZERO)
	_fine.fallbacks = UiKit.bold().fallbacks
	_font = _fine
	_icon = ItemIcon.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)


func _draw() -> void:
	if dash == null or dash.racer == null:
		return
	var dt := clampf(dash.t - _last_t, 0.0, 0.2)
	_last_t = dash.t
	var rc := dash.racer
	var e := 1.0 - exp(-12.0 * dt)
	_kmh = lerpf(_kmh, maxf(rc.fwd_speed, 0.0) * 3.6, e)
	_hull = lerpf(_hull, dash.hull, e)
	_core = lerpf(_core, clampf(rc.energy / maxf(float(rc.T.energy_max), 1.0), 0.0, 1.0), e)
	_shield = lerpf(_shield, clampf(rc.shield_time / maxf(dash.shield_max, 0.1), 0.0, 1.0), e)
	draw_set_transform(Vector2.ZERO, 0.0, size / DESIGN)
	draw_rect(Rect2(Vector2.ZERO, DESIGN), Color.BLACK)
	_main(H_MAIN)
	_top(H_TOP)
	_comms(H_COMMS)
	_map(H_MAP)
	_nav(H_NAV)
	_vitals(H_WRIST, dt)


# ---------------------------------------------------------------- helpers
func _a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


func _bg(r: Rect2) -> void:
	var c := dash.screen_c
	var top := Color(c.r * 0.055, c.g * 0.06, c.b * 0.075)
	var low := Color(c.r * 0.015, c.g * 0.018, c.b * 0.026)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, low, low]))


## A lit arc: a wide faint one under a sharp one.
func _glow_arc(c: Vector2, rad: float, a0: float, a1: float, col: Color, w: float) -> void:
	if absf(a1 - a0) < 0.004:
		return
	var n := clampi(int(absf(a1 - a0) * rad * 0.16), 4, 56)
	draw_arc(c, rad, a0, a1, n, _a(col, col.a * 0.16), w * 2.6, true)
	draw_arc(c, rad, a0, a1, n, col, w, true)


func _glow_line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, _a(col, col.a * 0.2), w * 3.0, true)
	draw_line(a, b, col, w, true)


## Text with its size shrunk to fit `w` units.
func _fit(p: Vector2, s: String, sz: int, col: Color, w: float, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var need := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if need > w:
		sz = maxi(12, int(float(sz) * w / need))
	var at := p
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= w
	draw_string(_font, at, s, align, w, sz, col)


## A row: label left, value right, a slim segmented bar under them.
func _row(at: Vector2, w: float, label: String, value: String, frac: float, col: Color, cells := 20) -> void:
	_fit(at + Vector2(0, 0), label, 21, _soft(), w * 0.62, HORIZONTAL_ALIGNMENT_LEFT)
	_fit(at + Vector2(w, 0), value, 22, Color.WHITE, w * 0.42, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := at.y + 6.0
	var gap := 2.0
	var cw := (w - gap * float(cells - 1)) / float(cells)
	var lit := frac * float(cells)
	if frac > 0.01:
		draw_rect(Rect2(at.x - 2.0, y - 3.0, w * frac + 4.0, 14.0), _a(col, 0.13))
	for k in cells:
		var f := clampf(lit - float(k), 0.0, 1.0)
		var cr := Rect2(at.x + float(k) * (cw + gap), y, cw, 8.0)
		draw_rect(cr, Color(1, 1, 1, 0.07))
		if f > 0.0:
			cr.size.x *= f
			draw_rect(cr, col.lerp(Color.WHITE, 0.22 * float(k) / float(cells)))


func _soft() -> Color:
	return dash.dim_c.lerp(Color(0.86, 0.9, 0.96), 0.45)


# ---------------------------------------------------------------- MAIN
func _main(r: Rect2) -> void:
	_bg(r)
	_speed(r.position + Vector2(112, 158), 100.0)
	_attitude(r.position + Vector2(320, 96), 70.0)
	var o := r.position
	var shield_on := dash.racer.shield_time > 0.0
	_row(o + Vector2(222, 202), 196, "SHIELD", "%d%%" % int(_shield * 100.0) if shield_on else "OFF", _shield, Color(0.35, 0.8, 1.0))
	var hull_c := UiKit.GREEN if _hull > 50.0 else (UiKit.GOLD if _hull > 25.0 else UiKit.RED)
	_row(o + Vector2(222, 239), 196, "HULL", "%d%%" % int(round(_hull)), _hull / 100.0, hull_c)
	var ecol := UiKit.RED if dash.racer.emergency or _core < 0.2 else dash.screen_c
	_row(o + Vector2(222, 276), 196, "ENERGY", "%d%%" % int(round(_core * 100.0)), _core, ecol)
	_drift(o + Vector2(532, 108), 84.0)
	_extra(Rect2(o + Vector2(438, 206), Vector2(192, 90)))
	draw_line(o + Vector2(211, 24), o + Vector2(211, 284), _a(dash.screen_c, 0.14), 1.5)
	draw_line(o + Vector2(429, 24), o + Vector2(429, 284), _a(dash.screen_c, 0.14), 1.5)
	# Warnings: a blinking caption over the horizon, one per fault.
	var blink := int(dash.t * 3.0) % 2 == 0
	var wy := o.y + 14.0
	for w: Array in [["energy", "LOW ENERGY"], ["hull", "HULL DAMAGE"], ["heat", "OVERHEAT"]]:
		if dash.warn.get(w[0], false):
			var wr := Rect2(Vector2(o.x + 226, wy), Vector2(188, 34))
			draw_rect(wr.grow(4.0), Color(1, 0.15, 0.1, 0.18 if blink else 0.05))
			draw_rect(wr, Color(0.95, 0.13, 0.09) if blink else Color(0.32, 0.04, 0.03))
			draw_rect(wr, Color(1, 0.5, 0.4), false, 2.0)
			_fit(wr.position + Vector2(94, 25), w[1], 24, Color.WHITE if blink else Color(1, 0.6, 0.55), 176)
			wy += 40.0


func _speed(c: Vector2, rad: float) -> void:
	var rc := dash.racer
	var accent := dash.screen_c
	var a0 := deg_to_rad(140.0)
	var a1 := deg_to_rad(400.0)
	var top := rc.max_speed * 1.35 * 3.6
	# Numbers on round values: every 50, or every 100 on faster craft.
	var step := 50.0 if top < 330.0 else 100.0
	var f := clampf(_kmh / maxf(top, 1.0), 0.0, 1.0)
	var boosting := rc.boost_time > 0.0
	var tcol := UiKit.PINK if boosting else accent
	draw_circle(c, rad + 4.0, Color(0, 0, 0, 0.35), true, -1.0, true)
	draw_arc(c, rad, a0, a1, 56, Color(1, 1, 1, 0.09), 9.0, true)
	draw_arc(c, rad, lerpf(a0, a1, 0.8), a1, 14, Color(1, 0.22, 0.16, 0.5), 9.0, true)
	_glow_arc(c, rad, a0, lerpf(a0, a1, f), tcol, 9.0)
	var ticks := int(top / (step * 0.2))
	for k in ticks + 1:
		var v := float(k) * step * 0.2
		var a := lerpf(a0, a1, v / top)
		var dir := Vector2(cos(a), sin(a))
		var major := k % 5 == 0
		draw_line(c + dir * (rad - (20.0 if major else 13.0)), c + dir * (rad - 8.0), Color(1, 1, 1, 0.9 if major else 0.38), 2.6 if major else 1.4, true)
		if major:
			_text(c + dir * (rad - 37.0) + Vector2(0, 8), str(int(v)), 21, _soft())
	var na := lerpf(a0, a1, f)
	var nd := Vector2(cos(na), sin(na))
	var nt := Vector2(-nd.y, nd.x)
	draw_colored_polygon(PackedVector2Array([c + nd * (rad - 5.0), c + nt * 3.6 - nd * 6.0, c - nt * 3.6 - nd * 6.0]), Color(1.0, 0.36, 0.22))
	draw_circle(c, 9.0, Color(0.13, 0.14, 0.17), true, -1.0, true)
	draw_arc(c, 9.0, 0.0, TAU, 20, Color(0.55, 0.58, 0.64), 1.6, true)
	_text(c + Vector2(0, 72), "%d" % int(round(_kmh)), 60, Color.WHITE)
	_text(c + Vector2(0, 97), "KM/H", 21, _soft())
	# Thrust: throttle, or the boost left, on the outer ring.
	var thrust := clampf(rc.boost_time / 2.5, 0.0, 1.0) if boosting else clampf(rc.in_throttle, 0.0, 1.0) * 0.6
	draw_arc(c, rad + 11.0, a0, a1, 48, Color(1, 1, 1, 0.06), 4.0, true)
	draw_arc(c, rad + 11.0, a0, lerpf(a0, a1, thrust), 40, tcol.lerp(Color.WHITE, 0.4), 4.0, true)
	_text(c + Vector2(0, -124), "BOOST" if boosting else "THRUST", 22, tcol.lerp(Color.WHITE, 0.35))


func _attitude(c: Vector2, rad: float) -> void:
	var ring := PackedVector2Array()
	var cols := PackedColorArray()
	for k in 48:
		var a := TAU * float(k) / 48.0
		ring.append(c + Vector2(cos(a), sin(a)) * rad)
		cols.append(Color(0.05, 0.16, 0.42).lerp(Color(0.32, 0.62, 0.95), 0.5 + 0.5 * sin(a)))
	draw_polygon(ring, cols)
	var roll := dash.roll
	var pitch := clampf(dash.pitch, -0.6, 0.6) * rad * 1.4
	var n := Vector2(sin(roll), cos(roll))
	var t := Vector2(cos(roll), -sin(roll))
	var mid := c + n * pitch
	var ground := PackedVector2Array([mid - t * rad * 3.0, mid + t * rad * 3.0, mid + t * rad * 3.0 + n * rad * 3.0, mid - t * rad * 3.0 + n * rad * 3.0])
	for poly: PackedVector2Array in Geometry2D.intersect_polygons(ring, ground):
		var gc := PackedColorArray()
		for p in poly:
			gc.append(Color(0.56, 0.36, 0.17).lerp(Color(0.13, 0.075, 0.035), clampf((p - mid).dot(n) / rad, 0.0, 1.0)))
		draw_polygon(poly, gc)
	var half := sqrt(maxf(rad * rad - pitch * pitch, 0.0))
	draw_line(mid - t * half, mid + t * half, Color.WHITE, 2.4, true)
	for k in [-3, -2, -1, 1, 2, 3]:
		var p := mid - n * float(k) * rad * 0.24
		var w := rad * (0.34 if absi(k) == 2 else 0.17)
		if p.distance_to(c) < rad * 0.72:
			draw_line(p - t * w, p + t * w, Color(1, 1, 1, 0.75), 1.6, true)
	# Shade towards the rim: a ball, not a disc.
	for k in 4:
		draw_arc(c, rad - 2.0 - float(k) * 5.0, 0.0, TAU, 40, Color(0, 0, 0, 0.26 - float(k) * 0.06), 5.4, true)
	# Bank scale.
	draw_arc(c, rad + 3.0, 0.0, TAU, 56, Color(0.12, 0.13, 0.16), 6.0, true)
	draw_arc(c, rad + 6.0, 0.0, TAU, 56, _a(dash.screen_c, 0.85), 1.8, true)
	for d in [-60, -30, 0, 30, 60]:
		var a := deg_to_rad(-90.0 + float(d))
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * (rad - 8.0), c + dir * (rad + 1.0), Color.WHITE, 2.4 if d == 0 else 1.6, true)
	var up := -n
	draw_colored_polygon(PackedVector2Array([c + up * (rad - 9.0), c + up * (rad - 20.0) + t * 6.0, c + up * (rad - 20.0) - t * 6.0]), UiKit.GOLD)
	# The craft.
	for sx: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([c + Vector2(sx * 44, 0), c + Vector2(sx * 17, 0), c + Vector2(sx * 11, 8)]), Color(0, 0, 0, 0.7), 7.0, true)
		draw_polyline(PackedVector2Array([c + Vector2(sx * 44, 0), c + Vector2(sx * 17, 0), c + Vector2(sx * 11, 8)]), UiKit.GOLD, 4.0, true)
	draw_circle(c, 3.6, UiKit.GOLD, true, -1.0, true)


func _drift(c: Vector2, rad: float) -> void:
	var rc := dash.racer
	var drifting := rc.drift_dir != 0
	var tier := clampi(rc.drift_tier, 0, 3)
	var tier_c: Color = SaucerModel.SPARK_COLORS[clampi(tier - 1, 0, 2)] if tier > 0 else dash.screen_c
	draw_arc(c, rad, deg_to_rad(205.0), deg_to_rad(335.0), 36, Color(1, 1, 1, 0.1), 8.0, true)
	for d in [-60, -40, -20, 0, 20, 40, 60]:
		var a := deg_to_rad(270.0 + float(d))
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * (rad - 13.0), c + dir * (rad - 5.0), Color(1, 1, 1, 0.75 if d == 0 else 0.4), 1.8, true)
	var ang := clampf(dash.drift_angle, -62.0, 62.0)
	var da := deg_to_rad(270.0 + ang)
	if absf(ang) > 0.5:
		_glow_arc(c, rad, deg_to_rad(270.0), da, tier_c if drifting else Color(1, 1, 1, 0.45), 8.0)
	var dir := Vector2(cos(da), sin(da))
	draw_colored_polygon(PackedVector2Array([c + dir * (rad - 6.0), c + dir * (rad - 26.0) + Vector2(-dir.y, dir.x) * 7.0, c + dir * (rad - 26.0) - Vector2(-dir.y, dir.x) * 7.0]), Color.WHITE)
	_text(c + Vector2(-70, -rad), "DRIFT", 21, _soft())
	_text(c + Vector2(74, -rad), "%d°" % int(absf(ang)), 24, Color.WHITE)
	_text(c + Vector2(0, 14), "x%d" % dash.combo, 58, UiKit.GOLD if dash.combo > 1 else Color(1, 1, 1, 0.42))
	_fit(c + Vector2(0, 42), "CHAIN %s" % UiKit.num(int(dash.chain)), 23, Color.WHITE if dash.chain > 0.0 else _soft(), 190)
	# Charge: three cells, one per boost tier, each in its own colour.
	var ch := clampf(rc.drift_charge, 0.0, 3.0)
	for k in 3:
		var cr := Rect2(c.x - 92.0 + float(k) * 63.0, c.y + 58.0, 58.0, 10.0)
		var col: Color = SaucerModel.SPARK_COLORS[k]
		draw_rect(cr, _a(col, 0.13))
		var f := clampf(ch - float(k), 0.0, 1.0)
		if f > 0.0:
			draw_rect(Rect2(cr.position - Vector2(2, 3), Vector2(cr.size.x * f + 4.0, 16.0)), _a(col, 0.18))
			draw_rect(Rect2(cr.position, Vector2(cr.size.x * f, 10.0)), col)
		draw_rect(cr, _a(col, 0.45), false, 1.2)


func _extra(r: Rect2) -> void:
	var rc := dash.racer
	var w: Wonder = rc.wonder
	var charge := (w.charge / 100.0) if w else 0.0
	var accent := dash.screen_c
	draw_rect(r, Color(1, 1, 1, 0.035))
	draw_rect(r, _a(accent, 0.22), false, 1.5)
	var p := r.position
	match String(dash.theme.get("extra", "none")):
		"sail_tension":
			_fit(p + Vector2(96, 25), "SAIL TENSION", 22, _soft(), 180)
			var ratio := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.3)
			var tack := w.tack if w else 0.0
			for k in 2:
				var side := -1.0 if k == 0 else 1.0
				var ten := clampf(ratio * (0.62 + side * rc.in_steer * 0.35) + tack * 0.3, 0.0, 1.0)
				var y := p.y + 38.0 + float(k) * 25.0
				_text(Vector2(p.x + 18, y + 17), "L" if k == 0 else "R", 22, Color.WHITE)
				for j in 14:
					var on := float(j) / 14.0 < ten
					var col := UiKit.GOLD if j < 11 else UiKit.RED
					draw_rect(Rect2(p.x + 36.0 + float(j) * 10.6, y, 8.2, 17.0), col if on else _a(col, 0.12))
		"pulse":
			var c := p + Vector2(46, 45)
			var beat := pow(0.5 + 0.5 * sin(dash.t * TAU * 1.1), 3.0)
			draw_arc(c, 32.0, 0.0, TAU, 40, Color(1, 1, 1, 0.09), 7.0, true)
			_glow_arc(c, 32.0, -PI * 0.5, -PI * 0.5 + TAU * charge, accent, 7.0)
			draw_circle(c, 8.0 + beat * 13.0, _a(accent, 0.25), true, -1.0, true)
			draw_circle(c, 6.0 + beat * 5.0, accent.lerp(Color.WHITE, beat), true, -1.0, true)
			_text(p + Vector2(136, 30), "PULSAR", 23, _soft())
			_text(p + Vector2(136, 74), "%d%%" % int(charge * 100.0), 42, Color.WHITE)
		"heat":
			var heat := (w.heat / 100.0) if w else 0.0
			_row(p + Vector2(12, 28), 168, "JET DISK", "%d%%" % int(charge * 100.0), charge, accent, 16)
			_row(p + Vector2(12, 68), 168, "HEAT", "%d%%" % int(heat * 100.0), heat, UiKit.RED if heat > 0.75 else Color(1.0, 0.55, 0.15), 16)
		"collector":
			_fit(p + Vector2(96, 25), "COLLECTORS", 22, _soft(), 180)
			for k in 6:
				var fill := clampf(charge * 6.0 - float(k), 0.0, 1.0)
				var c := p + Vector2(22.0 + float(k) * 29.6, 48)
				_hexagon(c, 14.0, Color(1.0, 0.62, 0.15, 0.13), Color(1.0, 0.7, 0.3, 0.55))
				if fill > 0.02:
					_hexagon(c, 14.0 * sqrt(fill), Color(1.0, 0.62, 0.15).lerp(Color(1.0, 0.93, 0.6), fill), Color(1, 0.9, 0.6))
			var flux := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.5) * 100.0 + (60.0 if rc.boost_time > 0.0 else 0.0)
			_fit(p + Vector2(96, 84), "FLUX %d kW" % int(flux * 12.0), 22, Color.WHITE, 180)
		_:
			# The dark matter core: a slowly turning ring that dims as it empties.
			var c := p + Vector2(46, 45)
			var col := UiKit.RED if _core < 0.2 else accent
			for k in 3:
				var a := dash.t * (0.9 + 0.5 * float(k)) * (1.0 if k % 2 == 0 else -1.0)
				draw_arc(c, 34.0 - float(k) * 9.0, a, a + TAU * 0.62, 28, _a(col, 0.35 + 0.2 * float(k)), 3.6, true)
			draw_circle(c, 9.0, _a(col, 0.25 + 0.6 * _core), true, -1.0, true)
			draw_circle(c, 4.0, Color.WHITE.lerp(col, 0.3), true, -1.0, true)
			_text(p + Vector2(136, 30), "CORE", 23, _soft())
			_text(p + Vector2(136, 74), "%d%%" % int(round(_core * 100.0)), 42, Color.WHITE)


func _hexagon(c: Vector2, rad: float, fill: Color, line: Color) -> void:
	var pts := PackedVector2Array()
	for k in 7:
		var a := TAU * float(k) / 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts.slice(0, 6), fill)
	draw_polyline(pts, line, 1.5, true)


# ---------------------------------------------------------------- TOP
func _top(r: Rect2) -> void:
	_bg(r)
	var rc := dash.racer
	var race: Node = dash.race
	var laps: int = race.td.laps
	var x := r.position.x
	var y := r.position.y
	var last := rc.lap == laps and not rc.finished
	var best := UiKit.time_str(float(rc.stats.get("best_lap", 0.0))) if rc.stats.has("best_lap") else "--:--"
	var cells := [
		["LAP", "%d/%d" % [clampi(rc.lap, 1, laps), laps] if not rc.finished else "DONE", UiKit.GOLD if last else Color.WHITE, 116.0],
		["TIME", UiKit.time_str(race.time if not rc.finished else rc.finish_time), Color.WHITE, 196.0],
		["POS", UiKit.ordinal(rc.place), UiKit.GOLD if rc.place == 1 else Color.WHITE, 132.0],
		["BEST", best, Color.WHITE, 196.0],
	]
	for k in cells.size():
		var w: float = cells[k][3]
		_text(Vector2(x + w * 0.5, y + 26), cells[k][0], 25, _soft())
		_fit(Vector2(x + w * 0.5, y + 70), cells[k][1], 47, cells[k][2], w - 14.0)
		x += w
		if k < 3:
			draw_line(Vector2(x, y + 12), Vector2(x, r.end.y - 10), _a(dash.screen_c, 0.25), 1.6)


# ---------------------------------------------------------------- NAV: gaps and item
func _nav(r: Rect2) -> void:
	_bg(r)
	var rc := dash.racer
	var ahead: Racer = null
	var behind: Racer = null
	for o: Racer in dash.race.racers:
		if o.is_ghost or o == rc:
			continue
		if o.place == rc.place - 1:
			ahead = o
		elif o.place == rc.place + 1:
			behind = o
	var spd := maxf(rc.fwd_speed, 12.0)
	var rows := [[ahead, "LEADING", UiKit.GREEN, -1.0], [behind, "LAST", UiKit.PINK, 1.0]]
	for k in 2:
		var o: Racer = rows[k][0]
		var x := r.position.x + 12.0 + float(k) * 146.0
		var y := r.position.y
		var col: Color = rows[k][2]
		var up := k == 0
		var tip := Vector2(x + 9, y + (12.0 if up else 28.0))
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(9, 16 if up else -16), tip + Vector2(-9, 16 if up else -16)]), col if o else _a(col, 0.35))
		_fit(Vector2(x + 24, y + 29), "AHEAD" if up else "BEHIND", 25, _soft(), 110, HORIZONTAL_ALIGNMENT_LEFT)
		if o:
			var gap := absf(o.race_dist - rc.race_dist) / spd
			_fit(Vector2(x, y + 74), ("%.1f s" % gap) if gap < 99.0 else "99+ s", 42, Color.WHITE, 136, HORIZONTAL_ALIGNMENT_LEFT)
		else:
			_fit(Vector2(x, y + 72), rows[k][1], 32, UiKit.GOLD if up else _soft(), 134, HORIZONTAL_ALIGNMENT_LEFT)
	var box := Rect2(r.position + Vector2(306, 7), Vector2(71, 71))
	draw_rect(box, Color(0, 0, 0, 0.4))
	draw_rect(box, _a(dash.screen_c, 0.9 if rc.item != "" else 0.3), false, 2.0)
	var k2 := size / DESIGN
	_icon.position = box.position * k2
	_icon.size = box.size * k2
	_icon.item = rc.item if rc.item_roll <= 0.0 else ""
	_icon.power = rc.item_power


# ---------------------------------------------------------------- MAP
func _map(r: Rect2) -> void:
	_bg(r)
	var rc := dash.racer
	var c := r.get_center() + Vector2(0, 2)
	var rad := r.size.x * 0.465
	var accent := dash.screen_c
	draw_circle(c, rad, Color(0, 0, 0, 0.45), true, -1.0, true)
	for k in 3:
		draw_arc(c, rad * float(k + 1) / 3.0, 0.0, TAU, 48, _a(accent, 0.17), 1.6, true)
	draw_line(c - Vector2(rad, 0), c + Vector2(rad, 0), _a(accent, 0.11), 1.4)
	draw_line(c - Vector2(0, rad), c + Vector2(0, rad), _a(accent, 0.11), 1.4)
	# The sweep: a fading fan that goes round.
	var sweep := fmod(dash.t * 1.5, TAU)
	var fan := PackedVector2Array([c])
	var fc := PackedColorArray([_a(accent, 0.0)])
	for k in 9:
		var a := sweep - float(k) * 0.09
		fan.append(c + Vector2(cos(a), sin(a)) * rad)
		fc.append(_a(accent, 0.2 * (1.0 - float(k) / 8.0)))
	draw_polygon(fan, fc)
	var me := Vector2(rc.global_position.x, rc.global_position.z)
	var hd := Vector2(rc.heading.x, rc.heading.z)
	hd = hd.normalized() if hd.length() > 0.01 else Vector2(0, -1)
	var north := dash.north_up
	var ratio := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.0)
	var span := lerpf(110.0, 260.0, ratio)
	dash.map_span = span
	var k := rad / span
	var rgt := Vector2(-hd.y, hd.x)
	var xf := Transform2D(Vector2(k, 0), Vector2(0, k), c - me * k)
	if not north:
		# rows: right of us -> x, ahead -> up
		xf = Transform2D(Vector2(rgt.x, -hd.x) * k, Vector2(rgt.y, -hd.y) * k, Vector2.ZERO)
		xf.origin = c - xf.basis_xform(me)
	# Road: a dark bed with bright edges, drift corners in amber.
	var pts: PackedVector2Array = xf * _track
	var lim := rad - 6.0
	var run := PackedVector2Array()
	var zone := PackedVector2Array()
	for i in pts.size() + 1:
		var j := i % pts.size()
		var q := pts[j]
		var inside := q.distance_to(c) < lim
		if inside:
			run.append(q)
		if (not inside or i == pts.size()) and run.size() > 1:
			draw_polyline(run, _a(accent, 0.16), 20.0)
			draw_polyline(run, Color(0.88, 0.94, 1.0), 10.5, true)
			draw_polyline(run, Color(0.09, 0.12, 0.17), 6.0, true)
		if not inside:
			run.clear()
		if inside and _drift_zone[j] == 1 and i < pts.size():
			zone.append(q)
		else:
			if zone.size() > 1:
				draw_polyline(zone, Color(1.0, 0.6, 0.16), 6.5, true)
			zone.clear()
	for b in _boosts:
		var q := xf * b
		if q.distance_to(c) < lim:
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -11), q + Vector2(9, 7), q + Vector2(-9, 7)]), Color(1.0, 0.35, 0.85))
	var blink := 0.6 + 0.4 * sin(dash.t * 8.0)
	for h in _hazards:
		var q := xf * h
		if q.distance_to(c) < lim:
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(8, 0), q + Vector2(0, 8), q + Vector2(-8, 0)]), Color(1.0, 0.2, 0.15, blink))
	# Next checkpoint: a ring on the road, an arrow on the rim when it's far.
	var cp := xf * dash.next_cp_pos
	var cpd := cp - c
	var cp_col := Color(0.4, 1.0, 0.5)
	if cpd.length() > rad - 14.0:
		var dir := cpd.normalized()
		var tn := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([c + dir * (rad - 3.0), c + dir * (rad - 25.0) + tn * 12.0, c + dir * (rad - 25.0) - tn * 12.0]), cp_col)
	else:
		draw_arc(cp, 10.0 + 4.0 * blink, 0.0, TAU, 20, cp_col, 3.5, true)
	for o: Racer in dash.race.racers:
		if o == rc:
			continue
		var q := xf * Vector2(o.global_position.x, o.global_position.z)
		if q.distance_to(c) > rad - 8.0:
			continue
		var col: Color = o.pilot.color if not o.is_ghost else Color(1, 1, 1, 0.4)
		draw_circle(q, 10.5, _a(col, 0.25), true, -1.0, true)
		draw_circle(q, 8.0, Color(0, 0, 0, 0.8), true, -1.0, true)
		draw_circle(q, 6.2, col.lightened(0.15), true, -1.0, true)
	var fwd := Vector2(0, -1) if not north else hd
	var side := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(PackedVector2Array([c + fwd * 21.0, c - fwd * 13.0 + side * 13.0, c - fwd * 6.0, c - fwd * 13.0 - side * 13.0]), Color(0, 0, 0, 0.75))
	draw_colored_polygon(PackedVector2Array([c + fwd * 17.0, c - fwd * 10.0 + side * 10.0, c - fwd * 5.0, c - fwd * 10.0 - side * 10.0]), Color.WHITE)
	# Compass rim.
	_glow_arc(c, rad, 0.0, TAU, accent, 2.6)
	var north_dir := Vector2(0, -1) if north else Vector2(-rgt.y, hd.y).normalized()
	for d in 24:
		var dir := north_dir.rotated(TAU * float(d) / 24.0)
		draw_line(c + dir * (rad - (12.0 if d % 6 == 0 else 6.0)), c + dir * rad, Color(1, 1, 1, 0.8 if d % 6 == 0 else 0.35), 2.0, true)
	_text(c + north_dir * (rad - 28.0) + Vector2(0, 10), "N", 28, UiKit.GOLD)
	_fit(r.position + Vector2(9, r.size.y - 11), "%d m" % int(span), 27, _soft(), 100, HORIZONTAL_ALIGNMENT_LEFT)
	_fit(r.position + Vector2(r.size.x - 9, r.size.y - 11), "N UP" if north else "HDG", 27, _soft(), 90, HORIZONTAL_ALIGNMENT_RIGHT)


# ---------------------------------------------------------------- COMMS
func _comms(r: Rect2) -> void:
	_bg(r)
	var live := dash.comms_t > 0.0
	var talking := live and dash.comms_age * 40.0 < float(dash.comms.length())
	# Voice level on the left.
	var col := dash.comms_color if live else _a(dash.screen_c, 0.4)
	for k in 5:
		var h := 8.0 + (absf(sin(dash.t * (9.0 + float(k) * 2.3) + float(k))) * 56.0 if talking else (8.0 if live else 0.0))
		draw_rect(Rect2(r.position.x + 16.0 + float(k) * 12.0, r.position.y + 60.0 - h * 0.5, 7.0, h), col)
	var x := r.position.x + 90.0
	if live:
		var shown := dash.comms.substr(0, int(dash.comms_age * 40.0))
		var full := _font.get_string_size(dash.comms, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var sz := 40 if full < 780.0 else 34
		draw_multiline_string(_font, Vector2(x, r.position.y + 48), shown, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 104, sz, 2, dash.comms_color.lerp(Color.WHITE, 0.25))
	else:
		_text(Vector2(x, r.position.y + 74), "COMMS  CH 1", 36, _soft(), HORIZONTAL_ALIGNMENT_LEFT, 420)


## The wrist computer: the driver's heartbeat, quicker with speed, danger and
## a big drift.
func _vitals(r: Rect2, dt: float) -> void:
	_bg(r)
	var rc := dash.racer
	var ratio := clampf(rc.fwd_speed / maxf(rc.max_speed, 1.0), 0.0, 1.3)
	var want := 62.0 + ratio * 46.0 + (22.0 if rc.drift_dir != 0 else 0.0) + (34.0 if rc.spin_time > 0.0 or dash.flicker > 0.2 else 0.0)
	bpm = lerpf(bpm, want, 1.0 - exp(-0.8 * dt))
	_beat = fmod(_beat + dt * bpm / 60.0, 1.0)
	var hot := clampf((bpm - 90.0) / 50.0, 0.0, 1.0)
	var col := UiKit.GREEN.lerp(UiKit.RED, hot)
	var pts := PackedVector2Array()
	for k in 31:
		var u := float(k) / 30.0
		var ph := fposmod(_beat - (1.0 - u) * 1.6, 1.0)
		var y := 0.0
		if ph < 0.10:
			y = 0.16 * sin(ph / 0.10 * PI)
		elif ph > 0.16 and ph < 0.30:
			y = [-0.18, 1.0, -0.42, 0.0][mini(int((ph - 0.16) / 0.035), 3)]
		elif ph > 0.42 and ph < 0.60:
			y = 0.26 * sin((ph - 0.42) / 0.18 * PI)
		pts.append(Vector2(r.position.x + 5.0 + u * (r.size.x - 10.0), r.position.y + 46.0 - y * 30.0))
	draw_polyline(pts, _a(col, 0.25), 6.0)
	draw_polyline(pts, col, 2.4, true)
	_text(Vector2(r.position.x + 48.0, r.position.y + 100.0), "%d" % int(bpm), 48, col.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 90)
	_text(Vector2(r.position.x + 48.0, r.position.y + 121.0), "BPM", 18, _soft(), HORIZONTAL_ALIGNMENT_CENTER, 90)
