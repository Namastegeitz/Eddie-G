extends Node
## Persistent player data: one save file per player account (Accounts;
## the first player keeps user://canopy_save.json). Written atomically (temp
## file, then rename) with one backup, so a crash mid-write can't lose a
## purchase or an unlock.
##
## Version 2 (2026-12-31) brought Gold and Diamonds: the old premium Amber
## balance became Diamonds one for one, old Berries became Gold at 2 Berries
## per Gold, and Berries and Amber are now what you pick up on the trail.
## The version-1 file is kept beside the save (".v1.json") before migrating.

signal changed

const PATH := "user://canopy_save.json"
const BACKUP := "user://canopy_save.bak.json"
## The desktop shortcut's brand-new game (web page "#fresh", launch flag
## --new-game, remote switch fresh_shortcut): a save of its own, begun again
## each time, so every player's saved game on this device stays as it was.
const FRESH := "user://canopy_save_fresh.json"
const VERSION := 2

var data: Dictionary = {}
var path := PATH
var _dirty := false
var _timer := 0.0


func _ready() -> void:
	path = Accounts.save_path()
	load_game()


## The backup sits next to whichever save is in use (per player, or a test's).
func backup_path() -> String:
	return path.get_basename() + ".bak.json"


func _process(delta: float) -> void:
	if _dirty:
		_timer -= delta
		if _timer <= 0.0:
			flush()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		if _dirty:
			flush()


func defaults() -> Dictionary:
	var owned: Array = []
	for id in Content.starters():
		owned.append(id)
	var free_maps: Array = []
	for id in Content.playable_maps():
		if Content.maps[id].get("access", {}).get("type", "") == "free":
			free_maps.append(id)
	return {
		"version": VERSION,
		"created": int(Time.get_unix_time_from_system()),
		"gold": 0,
		"diamonds": 0,
		"berries": 0,
		"amber": 0,
		"gold_day": {"day": -1, "replay": 0},
		"owned_animals": owned,
		"owned_maps": free_maps,
		"owned_products": [],
		"owned_cosmetics": [],
		"flags": {},
		"inventory": {},
		"gold_doubler_until": 0,
		"equipped_animal": owned[0] if not owned.is_empty() else "",
		"equipped_skin": {},
		"scores": {},             # personal leaderboard (Leaderboard): {"endless": [best runs]}
		"equipped_trail": "",
		"equipped_emote": "",
		"equipped_flag": "",
		"loadout": [],
		"selected_map": free_maps[0] if not free_maps.is_empty() else "amazon",
		"progress": {},
		"stats": {"runs": 0, "rows": 0, "deaths": {}, "collected": 0, "best_combo": 0},
		"tutorial_done": false,
		"tutorial_steps": [],
		"seen_intro": [],
		"seen_animals": [],
		"daily": {"last_day": -1, "streak": 0},
		"daily_challenge": {"day": -1, "best": 0, "rewarded": false},
		"pass": {"season": "", "xp": 0, "premium": false, "claimed_free": [], "claimed_premium": []},
		"prompts": {},
		"runs_since_ad": 0,
		"settings": Content.settings_defaults.duplicate(true),
	}


func load_game() -> void:
	var loaded := _read(path)
	if loaded.is_empty() and FileAccess.file_exists(backup_path()):
		loaded = _read(backup_path())
	data = defaults()
	if not loaded.is_empty():
		_merge(data, loaded)
		data["settings"] = Content.settings_defaults.duplicate(true).merged(loaded.get("settings", {}), true)
		if not loaded.has("version"):
			data.version = 1
	if _migrate():
		mark()
	changed.emit()


func _merge(base: Dictionary, over: Dictionary) -> void:
	for k in over:
		if base.has(k) and typeof(base[k]) == TYPE_DICTIONARY and typeof(over[k]) == TYPE_DICTIONARY and k != "progress":
			_merge(base[k], over[k])
		else:
			base[k] = over[k]


## Returns true when the save changed shape and should be written.
func _migrate() -> bool:
	var moved := false
	# Starter animals added in later content updates are always owned.
	for id in Content.starters():
		if not id in data.owned_animals:
			data.owned_animals.append(id)
	if not Content.animals.has(String(data.equipped_animal)):
		data.equipped_animal = Content.starters()[0] if not Content.starters().is_empty() else ""
	if int(data.get("version", VERSION)) < 2:
		_to_gold_and_diamonds()
		moved = true
	# Endless bests from before the personal leaderboard become its first rows
	if Leaderboard.backfill(data):
		moved = true
	data.version = VERSION
	return moved


## Version 1 -> 2. Nothing is lost: bought Amber becomes the same number of
## Diamonds, Berries become Gold at the shop's old rate (2 Berries = 1 Gold;
## every old Berry price was halved into Gold), an odd Berry stays a Berry.
func _to_gold_and_diamonds() -> void:
	if FileAccess.file_exists(path) and not FileAccess.file_exists(path.get_basename() + ".v1.json"):
		DirAccess.copy_absolute(path, path.get_basename() + ".v1.json")
	var old_amber := int(data.get("amber", 0))
	var old_berries := int(data.get("berries", 0))
	data.diamonds = int(data.get("diamonds", 0)) + old_amber
	data.gold = int(data.get("gold", 0)) + old_berries / 2
	data.berries = old_berries % 2
	data.amber = 0
	if data.has("berry_doubler_until"):
		data.gold_doubler_until = maxi(int(data.get("gold_doubler_until", 0)), int(data.berry_doubler_until))
		data.erase("berry_doubler_until")
	if int(data.inventory.get("berry_doubler", 0)) > 0:
		data.inventory.erase("berry_doubler")
	# shown once on Home: "Your 600 Berries became 300 Gold ..."
	if old_amber > 0 or old_berries > 1:
		data["economy_news"] = {"berries": old_berries, "gold": old_berries / 2, "amber": old_amber, "diamonds": old_amber}


func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK:
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}


func mark() -> void:
	_dirty = true
	_timer = 0.4
	changed.emit()


func flush() -> void:
	_dirty = false
	var text := JSON.stringify(data, "  ")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot write " + tmp)
		return
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, backup_path())
	DirAccess.rename_absolute(tmp, path)
	if path == Accounts.save_path():
		Accounts.note_save(data)
		Accounts.backend.push(Accounts.active_id, text)


## Play a brand-new game in the fresh save (see FRESH). The device's
## settings (graphics, sound) come along; the players' list and every
## player's save are not touched.
func start_fresh() -> void:
	var keep := {}
	for k in Accounts.DEVICE_SETTINGS:
		if data.get("settings", {}).has(k):
			keep[k] = data.settings[k]
	path = FRESH
	data = defaults()
	_migrate()
	for k in keep:
		data.settings[k] = keep[k]
	flush()
	changed.emit()


func is_fresh() -> bool:
	return path == FRESH


func wipe() -> void:
	for p in [path, backup_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	data = defaults()
	_migrate()
	flush()
	changed.emit()


# ------------------------------------------------------------------ helpers

func setting(key: String, fallback = null):
	return data.settings.get(key, fallback)


func set_setting(key: String, value) -> void:
	data.settings[key] = value
	mark()


func flag(key: String) -> bool:
	return bool(data.flags.get(key, false))


func set_flag(key: String, value := true) -> void:
	data.flags[key] = value
	mark()


func map_progress(map_id: String) -> Dictionary:
	if not data.progress.has(map_id):
		data.progress[map_id] = {"cleared": 0, "best_rows": 0, "best_score": 0, "stage_best": {}}
	return data.progress[map_id]


func owns_animal(id: String) -> bool:
	return id in data.owned_animals


func owns_map(id: String) -> bool:
	return id in data.owned_maps


func item_count(id: String) -> int:
	return int(data.inventory.get(id, 0))
