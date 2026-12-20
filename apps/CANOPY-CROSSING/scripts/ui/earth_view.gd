class_name EarthView
extends Control
## The real Earth as a widget (assets/shaders/earth.gdshader over NASA's
## Blue Marble map). Set lat / lon (the point under the sphere's centre),
## zoom (1 = the whole globe fits) and centre (a fraction of the rect);
## project() turns a place into screen space for pins drawn on top, with z
## > 0 on the near side. set_detail() fades in a sharper NASA picture of one
## jungle for close-ups (the jump-in dive).

const EARTH := "res://assets/world/earth/earth.jpg"
const CLOSE := "res://assets/world/earth/close/%s.jpg"
const CLOSE_HALF := 8.0        # the close-ups cover 16 x 16 degrees around the pin

static var _shader: Shader
static var _earth: Texture2D

var lat := 0.0
var lon := 0.0
var zoom := 1.0
var centre := Vector2(0.5, 0.5)
var radius_frac := 0.42        # of the shorter side, at zoom 1
var detail_amount := 0.0
var glow := 1.0
var _mat: ShaderMaterial
var _detail_id := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = load("res://assets/shaders/earth.gdshader")
		_earth = load(EARTH)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("earth_tex", _earth)
	rect.material = _mat
	add_child(rect)


func radius() -> float:
	return minf(size.x, size.y) * radius_frac * zoom


func look_at_map(map_id: String) -> void:
	var m := Content.map(map_id)
	lat = float(m.get("lat", 0.0))
	lon = float(m.get("lon", 0.0))


## The close-up picture of one jungle ("" for none).
func set_detail(map_id: String) -> void:
	if map_id == _detail_id:
		return
	_detail_id = ""
	var path := CLOSE % map_id
	if map_id != "" and ResourceLoader.exists(path):
		var m := Content.map(map_id)
		var la := float(m.get("lat", 0.0))
		var lo := float(m.get("lon", 0.0))
		_mat.set_shader_parameter("detail_tex", load(path))
		_mat.set_shader_parameter("detail_box", Vector4(lo - CLOSE_HALF, la - CLOSE_HALF, lo + CLOSE_HALF, la + CLOSE_HALF))
		_detail_id = map_id
	sync()


func has_detail() -> bool:
	return _detail_id != ""


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		sync()


func sync() -> void:
	_mat.set_shader_parameter("lon0", deg_to_rad(lon))
	_mat.set_shader_parameter("tilt", deg_to_rad(lat))
	_mat.set_shader_parameter("rect_size", size)
	_mat.set_shader_parameter("centre", centre)
	_mat.set_shader_parameter("radius_px", radius())
	_mat.set_shader_parameter("glow", glow)
	_mat.set_shader_parameter("detail_amount", detail_amount if _detail_id != "" else 0.0)


## Screen position (x, y) of a place, and z: > 0 on the near side.
func project(la: float, lo: float) -> Vector3:
	var r := radius()
	var phi := deg_to_rad(la)
	var lam := deg_to_rad(lo - lon)
	var x := cos(phi) * sin(lam)
	var y := sin(phi)
	var z := cos(phi) * cos(lam)
	var tl := deg_to_rad(lat)
	var y2 := y * cos(tl) - z * sin(tl)
	var z2 := y * sin(tl) + z * cos(tl)
	var c := size * centre
	return Vector3(c.x + x * r, c.y - y2 * r, z2)


# ------------------------------------------------------------------ great circles

static func vec(la: float, lo: float) -> Vector3:
	var phi := deg_to_rad(la)
	var lam := deg_to_rad(lo)
	return Vector3(cos(phi) * sin(lam), sin(phi), cos(phi) * cos(lam))


## Degrees of arc between two places.
static func arc_deg(la0: float, lo0: float, la1: float, lo1: float) -> float:
	return rad_to_deg(acos(clampf(vec(la0, lo0).dot(vec(la1, lo1)), -1.0, 1.0)))


## Miles between two places along the ground.
static func miles(la0: float, lo0: float, la1: float, lo1: float) -> float:
	return deg_to_rad(arc_deg(la0, lo0, la1, lo1)) * 3959.0


## The point a fraction f of the way from one place to another (great circle).
static func between(la0: float, lo0: float, la1: float, lo1: float, f: float) -> Vector2:
	var a := vec(la0, lo0)
	var b := vec(la1, lo1)
	var w := acos(clampf(a.dot(b), -1.0, 1.0))
	if f >= 1.0 or w < 0.00001:
		return Vector2(la1, lo1)
	var s := sin(w)
	var v := a
	if s < 0.0001:
		# opposite sides of the world: any way round will do
		return Vector2(la0, wrapf(lo0 + 180.0 * f, -180.0, 180.0))
	v = a * (sin((1.0 - f) * w) / s) + b * (sin(f * w) / s)
	v = v.normalized()
	return Vector2(rad_to_deg(asin(clampf(v.y, -1.0, 1.0))), rad_to_deg(atan2(v.x, v.z)))


static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
