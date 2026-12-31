class_name CritterRoster
extends Resource
## Every original animal in the game (written by critter_builder.gd).

@export var defs: Array[CritterDef] = []


func for_level(level_id: StringName) -> Array[CritterDef]:
	var out: Array[CritterDef] = []
	for d: CritterDef in defs:
		if d != null and d.level == level_id:
			out.append(d)
	return out
