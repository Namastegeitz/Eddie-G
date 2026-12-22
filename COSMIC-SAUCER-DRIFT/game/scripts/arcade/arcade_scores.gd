class_name ArcadeScores
## High scores and small per-game flags for the walk-in arcade, kept in the
## save under "arcade" (a new key with an empty default: not a save-format
## change). Nothing here touches credits or rewards (Eddie: ask first).

static func _all() -> Dictionary:
	if not Save.data.has("arcade") or not (Save.data["arcade"] is Dictionary):
		Save.data["arcade"] = {}
	return Save.data["arcade"]


static func _entry(id: String) -> Dictionary:
	var all := _all()
	if not all.has(id) or not (all[id] is Dictionary):
		all[id] = {"best": 0, "plays": 0}
	return all[id]


static func best(id: String) -> int:
	return int(_entry(id).get("best", 0))


static func plays(id: String) -> int:
	return int(_entry(id).get("plays", 0))


## Count a finished game and keep the score if it beats the best. True for a new best.
static func record(id: String, score: int) -> bool:
	var e := _entry(id)
	e["plays"] = int(e.get("plays", 0)) + 1
	var newer := score > int(e.get("best", 0))
	if newer:
		e["best"] = score
	Save.mark()
	return newer


static func flag(id: String, key: String) -> bool:
	return bool(_entry(id).get(key, false))


static func set_flag(id: String, key: String, on := true) -> void:
	_entry(id)[key] = on
	Save.mark()


static func value(id: String, key: String, fallback: Variant = 0) -> Variant:
	return _entry(id).get(key, fallback)


static func set_value(id: String, key: String, v: Variant) -> void:
	_entry(id)[key] = v
	Save.mark()
