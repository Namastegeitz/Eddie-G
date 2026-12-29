class_name ArcadeMesh
extends RefCounted
## Collects plain boxes (with a colour each) into two meshes: a lit one and an
## unlit glowing "neon" one. The hall puts every cabinet body, wall panel and
## light strip in here, so the whole arcade draws in a handful of calls (a
## mid-range phone can't afford hundreds of separate little meshes).

var _solid := SurfaceTool.new()
var _neon := SurfaceTool.new()
var _n_solid := 0
var _n_neon := 0

const _FACES := [
	[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
	[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
	[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
]


func _init() -> void:
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_neon.begin(Mesh.PRIMITIVE_TRIANGLES)


## A box of size sz placed by xf (its centre at xf.origin).
func box(xf: Transform3D, sz: Vector3, c: Color, glow := false) -> void:
	var st := _neon if glow else _solid
	var h := sz * 0.5
	for f: Array in _FACES:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var centre := n * h
		var uu := u * h
		var vv := v * h
		var corners := [centre - uu - vv, centre + uu - vv, centre + uu + vv, centre - uu + vv]
		var wn := (xf.basis * n).normalized()
		var p: Array[Vector3] = []
		for k in 4:
			p.append(xf * (corners[k] as Vector3))
		for idx: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(c)
			st.set_normal(wn)
			st.add_vertex(p[idx])
	if glow:
		_n_neon += 1
	else:
		_n_solid += 1


## A flat quad (one-sided, facing +Z of xf) — floor marks, posters.
func quad(xf: Transform3D, sz: Vector2, c: Color, glow := false) -> void:
	var st := _neon if glow else _solid
	var h := sz * 0.5
	var p := [xf * Vector3(-h.x, -h.y, 0), xf * Vector3(h.x, -h.y, 0), xf * Vector3(h.x, h.y, 0), xf * Vector3(-h.x, h.y, 0)]
	var wn := (xf.basis * Vector3(0, 0, 1)).normalized()
	for idx: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(c)
		st.set_normal(wn)
		st.add_vertex(p[idx])
	if glow:
		_n_neon += 1
	else:
		_n_solid += 1


func count() -> int:
	return _n_solid + _n_neon


## Make the meshes as children of parent (call once, after the last box).
func bake(parent: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if _n_solid > 0:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.5
		m.metallic = 0.25
		out.append(_make(parent, _solid, m, "Solid"))
	if _n_neon > 0:
		var nm := ShaderMaterial.new()
		nm.shader = preload("res://shaders/arcade_neon.gdshader")
		out.append(_make(parent, _neon, nm, "Neon"))
	return out


func _make(parent: Node3D, st: SurfaceTool, mat: Material, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	st.set_material(mat)
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
