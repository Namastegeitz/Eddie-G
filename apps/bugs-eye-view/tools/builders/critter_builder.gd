class_name CritterBuilder
## Run 4 phase 4: the original animals. Writes each animal's CritterDef
## (assets/critters/<id>.tres: its room, home, haunts and bolt holes), its
## scene (scenes/critters/<id>.tscn: a Critter plan script over ONE skinned
## body, see CritterBodies) and the roster Level reads to spawn them.
##
## Places come from the room layouts: the kitchen's back wall above the
## counter, its toe-kick gap, the living room's floor lamp and aquarium, the
## backyard's west flower bed and bird bath. None sits on a crumb, gem, exit
## or route, and none has collision, so nothing is ever blocked.

const DEF_DIR := "res://assets/critters/"
const SCENE_DIR := "res://scenes/critters/"
const PLANS := {
	"lizard": "res://scripts/critters/lizard_critter.gd",
	"wave": "res://scripts/critters/wave_critter.gd",
	"moth": "res://scripts/critters/moth_critter.gd",
	"fish": "res://scripts/critters/fish_critter.gd",
	"toad": "res://scripts/critters/toad_critter.gd",
	"bird": "res://scripts/critters/bird_critter.gd",
}


static func build(force: bool) -> void:
	DirAccess.make_dir_recursive_absolute(DEF_DIR)
	DirAccess.make_dir_recursive_absolute(SCENE_DIR)
	var roster := CritterRoster.new()
	for spec: Dictionary in specs():
		var id := String(spec["id"])
		if not ResourceLoader.exists(String(PLANS[spec["plan"]])):
			continue
		var d := _def(spec)
		var dpath := DEF_DIR + id + ".tres"
		ResourceSaver.save(d, dpath)
		d.take_over_path(dpath)
		if _scene(spec, d, force):
			roster.defs.append(d)
	ResourceSaver.save(roster, DEF_DIR + "roster.tres")


static func _def(spec: Dictionary) -> CritterDef:
	var d := CritterDef.new()
	d.id = StringName(spec["id"])
	d.display_name = spec["name"]
	d.blurb = spec["blurb"]
	d.level = StringName(spec["level"])
	d.scene_path = SCENE_DIR + String(spec["id"]) + ".tscn"
	d.area = spec["area"]
	d.normal = spec.get("normal", Vector3.UP)
	d.home = spec["home"]
	d.spots = PackedVector3Array(spec.get("spots", []))
	d.hides = PackedVector3Array(spec.get("hides", []))
	var av: Array[AABB] = []
	for a: AABB in spec.get("avoid", []):
		av.append(a)
	d.avoid = av
	d.size = spec["size"]
	d.speed = spec["speed"]
	d.bolt_speed = spec["bolt"]
	d.curious_radius = spec["curious"]
	d.shy_radius = spec["shy"]
	d.flee_radius = spec["flee"]
	d.replaces = PackedStringArray(spec.get("replaces", []))
	return d


static func _scene(spec: Dictionary, d: CritterDef, force: bool) -> bool:
	var path := d.scene_path
	if not force and ResourceLoader.exists(path):
		return true
	var root := Node3D.new()
	root.name = String(d.id).to_pascal_case()
	root.set_script(load(String(PLANS[spec["plan"]])))
	root.set("def", d)
	var v := Node3D.new()
	v.name = "Visual"
	root.add_child(v)
	if CritterBodies.build(v, String(d.id)) == null:
		root.free()
		return false
	ActorBuilder.pack(root, path, true)
	return true


## A rim point of the bird bath (centre 55, 72; standing ring r 7.6).
static func _rim(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(55.0 + 7.6 * cos(a), 23.02, 72.0 + 7.6 * sin(a))


static func specs() -> Array[Dictionary]:
	return [
		{"id": "kettle_gecko", "name": "KETTLE GECKO", "plan": "lizard", "level": "kitchen",
			"blurb": "Glazed-tile scales and a tail that curls like steam. Hunts gnats on the wall.",
			# The back wall above the counter and stove (its face is z = -45).
			"area": AABB(Vector3(-58, 41, -45.3), Vector3(86, 33, 0.6)), "normal": Vector3(0, 0, 1),
			"home": Vector3(-12, 52, -44.98),
			"spots": [Vector3(-20, 47, -44.98), Vector3(4, 49, -44.98), Vector3(20, 63, -44.98),
				Vector3(-6, 66, -44.98), Vector3(-30, 57, -44.98), Vector3(-44, 48, -44.98)],
			# Into the air vent; behind the fridge.
			"hides": [Vector3(-50, 57.4, -44.98), Vector3(-50, 61, -46.8), Vector3(27.4, 50, -44.98), Vector3(31.5, 50, -44.98)],
			# The pan handle and the vent grille stand out from the wall.
			"avoid": [AABB(Vector3(11.2, 56.4, -46), Vector3(3.6, 3.2, 2)), AABB(Vector3(-55, 58, -46), Vector3(10, 8, 2))],
			"size": 5.0, "speed": 3.2, "bolt": 16.0, "curious": 24.0, "shy": 6.0, "flee": 26.0},
		{"id": "crumbwhip", "name": "CRUMBWHIP", "plan": "wave", "level": "kitchen",
			"blurb": "A foil-scaled silverfish with three whip tails. Pours along the toe-kick.",
			# The toe-kick gap under the counter run (x -60..0, z -24..-21).
			"area": AABB(Vector3(-58.6, 0, -23.9), Vector3(57.2, 0.2, 2.7)), "home": Vector3(-30, 0.02, -23.0),
			"spots": [Vector3(-55, 0.02, -23.2), Vector3(-38, 0.02, -23.4), Vector3(-24, 0.02, -23.0), Vector3(-8, 0.02, -23.3)],
			"hides": [Vector3(-57.4, 0.02, -23.6), Vector3(-58.4, 0.02, -23.8), Vector3(-2.2, 0.02, -23.6), Vector3(-1.4, 0.02, -23.8)],
			"size": 2.2, "speed": 9.0, "bolt": 18.0, "curious": 14.0, "shy": 3.0, "flee": 20.0},
		{"id": "lampmoth", "name": "LAMPMOTH", "plan": "moth", "level": "living_room",
			"blurb": "Wings pleated like a lampshade. Circles the floor lamp all evening.",
			# Round the floor lamp's shade (82, 47.5..56.5, -44), clear of the back wall.
			"area": AABB(Vector3(66, 28, -48.5), Vector3(32, 36, 22)), "home": Vector3(82, 52.0, -38.45),
			# On the shade, just outside its slanted side (radius 7 at y 47.5 to 4 at y 56.5).
			"spots": [Vector3(82, 52.0, -38.45), Vector3(87.7, 51.5, -44.0), Vector3(76.35, 50.5, -41.9)],
			# Up into the shade.
			"hides": [Vector3(82, 44.5, -44), Vector3(82, 53.5, -44)],
			"size": 3.6, "speed": 5.0, "bolt": 16.0, "curious": 26.0, "shy": 4.0, "flee": 26.0},
		{"id": "tasselfish", "name": "TASSELFISH", "plan": "fish", "level": "living_room",
			"blurb": "Three fish with curtain-tassel fins. They have the aquarium to themselves.",
			# Inside the tank's water (65, 29, 43; 26.5 x 13 x 8.5), clear of the glass.
			"area": AABB(Vector3(53.4, 23.6, 39.9), Vector3(23.2, 10.6, 6.2)), "home": Vector3(65, 29, 43),
			"hides": [Vector3(55.2, 24.3, 45.6), Vector3(55.2, 24.3, 45.6), Vector3(74.8, 24.3, 45.6), Vector3(74.8, 24.3, 45.6)],
			"replaces": ["Decor/Fish", "Decor/Fish2", "Decor/Fish3"],
			"size": 2.6, "speed": 3.0, "bolt": 12.0, "curious": 22.0, "shy": 3.0, "flee": 20.0},
		{"id": "mossback_toad", "name": "MOSSBACK TOAD", "plan": "toad", "level": "backyard",
			"blurb": "A tiny garden grows on its back. Throat pulsing, tongue ready.",
			# The west flower bed (-58, -22; 30 x 14).
			"area": AABB(Vector3(-71, 0, -27.5), Vector3(26, 1.8, 11)), "home": Vector3(-63, 0.05, -20),
			"spots": [Vector3(-66, 0.05, -19), Vector3(-52, 0.05, -24), Vector3(-48, 0.05, -18.5), Vector3(-62, 0.05, -25)],
			"hides": [Vector3(-69.5, 0.05, -26.3), Vector3(-69.5, 0.05, -26.3), Vector3(-46.5, 0.05, -17.5), Vector3(-46.5, 0.05, -17.5)],
			"size": 3.2, "speed": 2.5, "bolt": 9.0, "curious": 18.0, "shy": 4.0, "flee": 22.0},
		{"id": "teacup_wren", "name": "TEACUP WREN", "plan": "bird", "level": "backyard",
			"blurb": "Blue-and-white crackle-glaze feathers. Bathes in the bird bath.",
			# The bird bath (55, 72; bowl r 8, top 23) and the fence top behind it.
			"area": AABB(Vector3(40, 20, 57), Vector3(30, 16, 50)), "home": _rim(-90.0),
			"spots": [_rim(-90.0), _rim(-45.0), _rim(0.0), _rim(180.0), _rim(-135.0), _rim(30.0), _rim(150.0)],
			# Off to the fence top (y 30, z 103).
			"hides": [Vector3(50, 30.05, 103), Vector3(50, 30.05, 103), Vector3(62, 30.05, 103), Vector3(62, 30.05, 103)],
			"size": 4.0, "speed": 2.0, "bolt": 14.0, "curious": 20.0, "shy": 5.0, "flee": 24.0},
	]
