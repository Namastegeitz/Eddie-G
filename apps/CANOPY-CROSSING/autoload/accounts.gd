extends Node
## Player accounts on this device: several people can play Canopy Crossing on
## one phone or browser, each with their own saved game (levels, Gold,
## Diamonds, Berries, Amber, animals, looks, power-ups, settings). Local
## accounts today; the storage sits behind AccountBackend so a server
## (sign-in, cloud saves) can be added later without touching the rest.
##
## The list lives in user://players.json:
##   {"version": 1, "active": "p1", "next": 2, "ask_on_start": true,
##    "players": [{"id", "name", "created", "last_played", "summary": {...}}],
##    "device_products": [ids]}
## Player p1 keeps user://canopy_save.json, so the save that existed before
## accounts becomes the first player's game untouched. Real-money purchases
## that unlock things (jungle and animal packs, bundles, the season pass)
## belong to the device, as on Google Play, and every player gets them;
## Diamonds bought with money go only to the player who bought them.

signal switched(id: String)
signal list_changed

const MAX_PLAYERS := 6
const NAME_MAX := 16
## Settings that belong to the device, not the player: they follow the device
## when players switch (graphics, sound volume, crash-report consent).
const DEVICE_SETTINGS := ["graphics", "fps_cap", "res_3d", "show_fps", "crash_reports", "ads_personalised", "music", "sfx", "auto_pause"]

var backend: AccountBackend
var index: Dictionary = {}
var active_id := "p1"


func _ready() -> void:
	backend = AccountBackend.new()
	load_index()


## Read players.json, or make it: the first time accounts run, the existing
## save (if any) becomes player 1's game.
func load_index() -> void:
	index = backend.read_index()
	if index.is_empty() or typeof(index.get("players")) != TYPE_ARRAY or index.players.is_empty():
		index = _recover()
		backend.write_index(index)
	active_id = String(index.get("active", "p1"))
	if find(active_id).is_empty():
		active_id = String(index.players[0].id)
		index.active = active_id


## A fresh list: one player per save file found (normally just the old save,
## which becomes "Player 1"), or one new player on a new install.
func _recover() -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	var ids := backend.found_ids()
	if ids.is_empty():
		ids = ["p1"]
	var players := []
	var top := 1
	var device_products := []
	for id in ids:
		var n := int(id.substr(1))
		top = maxi(top, n)
		players.append({"id": id, "name": "Player %d" % n, "created": now, "last_played": now, "summary": {}})
		# purchases already made on this device stay with the device
		var f := backend.save_path(id)
		if FileAccess.file_exists(f):
			var json := JSON.new()
			if json.parse(FileAccess.get_file_as_string(f)) == OK and typeof(json.data) == TYPE_DICTIONARY:
				for pid in json.data.get("owned_products", []):
					if not pid in device_products:
						device_products.append(pid)
	return {"version": 1, "active": String(ids[0]), "next": top + 1, "ask_on_start": true,
		"players": players, "device_products": device_products, "backend": backend.kind()}


func save_index() -> void:
	backend.write_index(index)


# ------------------------------------------------------------------ queries

func players() -> Array:
	return index.get("players", [])


func count() -> int:
	return players().size()


func find(id: String) -> Dictionary:
	for p in players():
		if String(p.id) == id:
			return p
	return {}


func active() -> Dictionary:
	return find(active_id)


func active_name() -> String:
	return String(active().get("name", "Player 1"))


func save_path(id := "") -> String:
	return backend.save_path(active_id if id == "" else id)


func can_add() -> bool:
	return count() < MAX_PLAYERS


## Show "Who's playing?" when the game opens (only with two or more players).
func ask_on_start() -> bool:
	return count() > 1 and bool(index.get("ask_on_start", true)) and RemoteConfig.enabled("player_accounts")


func set_ask_on_start(on: bool) -> void:
	index.ask_on_start = on
	save_index()


# ------------------------------------------------------------------ names

## Tidy a typed name: trim it, squash spaces, drop control characters, cap
## the length. Empty becomes "Player N"; a name already taken (any case)
## gets a number: "Maya" -> "Maya 2", "Player 1" -> "Player 2".
## Returns {"name", "note"}.
func clean_name(typed: String, exclude_id := "") -> Dictionary:
	var s := ""
	for i in typed.length():
		var ch := typed.unicode_at(i)
		if ch >= 32 and ch != 127:
			s += String.chr(ch)
	s = " ".join(s.strip_edges().split(" ", false))
	if s.length() > NAME_MAX:
		s = s.substr(0, NAME_MAX).strip_edges()
	var note := ""
	if s == "":
		var n := 1
		while _taken("Player %d" % n, exclude_id):
			n += 1
		s = "Player %d" % n
		note = "No name typed, so this player is %s. You can rename them in Settings." % s
	elif _taken(s, exclude_id):
		# "Maya" -> "Maya 2"; a name already ending in a number counts on:
		# "Player 1" -> "Player 2", "Maya 2" -> "Maya 3"
		var base := s
		var k := 2
		var parts := s.rsplit(" ", true, 1)
		if parts.size() == 2 and parts[1].is_valid_int() and parts[0].strip_edges() != "":
			base = parts[0]
			k = int(parts[1]) + 1
		base = base.substr(0, NAME_MAX - 3).strip_edges()
		while _taken("%s %d" % [base, k], exclude_id):
			k += 1
		note = "There's already a %s, so this one is %s %d." % [s, base, k]
		s = "%s %d" % [base, k]
	return {"name": s, "note": note}


func _taken(name: String, exclude_id: String) -> bool:
	for p in players():
		if String(p.id) != exclude_id and String(p.name).to_lower() == name.to_lower():
			return true
	return false


# ------------------------------------------------------------------ changes

## Add a player with a fresh game. Returns {"ok", "id", "name", "note"}; the
## new player is not switched to (switch_to does that).
func create(typed: String) -> Dictionary:
	if not can_add():
		return {"ok": false, "note": "This device already has %d players, the most it holds." % MAX_PLAYERS}
	var nm := clean_name(typed)
	var id := "p%d" % int(index.get("next", count() + 1))
	while not find(id).is_empty() or FileAccess.file_exists(backend.save_path(id)):
		index.next = int(index.get("next", 2)) + 1
		id = "p%d" % int(index.next)
	index.next = int(id.substr(1)) + 1
	var now := int(Time.get_unix_time_from_system())
	index.players.append({"id": id, "name": nm.name, "created": now, "last_played": 0, "summary": {}})
	save_index()
	Analytics.event("player_added", {"players": count()})   # never the name
	list_changed.emit()
	return {"ok": true, "id": id, "name": nm.name, "note": nm.note}


func rename(id: String, typed: String) -> Dictionary:
	var p := find(id)
	if p.is_empty():
		return {"ok": false, "note": "No such player."}
	var nm := clean_name(typed, id)
	p.name = nm.name
	save_index()
	list_changed.emit()
	return {"ok": true, "name": nm.name, "note": nm.note}


## Remove a player who is not playing now. Their file is kept aside, not
## deleted (AccountBackend.remove). The last player can't be removed.
func remove(id: String) -> Dictionary:
	if count() <= 1:
		return {"ok": false, "note": "The only player can't be removed."}
	if id == active_id:
		return {"ok": false, "note": "Switch to another player first."}
	var p := find(id)
	if p.is_empty():
		return {"ok": false, "note": "No such player."}
	backend.remove(id)
	index.players.erase(p)
	save_index()
	Analytics.event("player_removed", {"players": count()})
	list_changed.emit()
	return {"ok": true}


## Save the current player's game, then load another player's. Device
## settings (graphics, sound) carry over; everything else is theirs.
func switch_to(id: String) -> bool:
	if find(id).is_empty():
		return false
	var device := {}
	if not Save.data.is_empty():
		for k in DEVICE_SETTINGS:
			if Save.data.get("settings", {}).has(k):
				device[k] = Save.data.settings[k]
	Save.flush()
	active_id = id
	index.active = id
	backend.pull(id)
	Save.path = backend.save_path(id)
	Save.load_game()
	var changed := false
	for k in device:
		if Save.data.settings.get(k) != device[k]:
			Save.data.settings[k] = device[k]
			changed = true
	var p := find(id)
	p.last_played = int(Time.get_unix_time_from_system())
	note_save(Save.data)
	Store.share_device_products()
	if changed or not FileAccess.file_exists(Save.path):
		Save.flush()
	save_index()
	Analytics.event("player_switched", {"players": count()})
	switched.emit(id)
	return true


# ------------------------------------------------------------------ hooks

## Called by Save after each write of the active player's game: keeps the
## player list's summary (shown on "Who's playing?") up to date.
func note_save(d: Dictionary) -> void:
	var p := active()
	if p.is_empty() or d.is_empty():
		return
	var levels := 0
	for m in d.get("progress", {}):
		levels += int(d.progress[m].get("cleared", 0))
	var s := {"animal": String(d.get("equipped_animal", "")), "gold": int(d.get("gold", 0)),
		"diamonds": int(d.get("diamonds", 0)), "levels": levels, "animals": d.get("owned_animals", []).size()}
	if p.get("summary", {}) != s:
		p.summary = s
		save_index()


func device_products() -> Array:
	return index.get("device_products", [])


func add_device_product(id: String) -> void:
	if not id in index.get("device_products", []):
		if not index.has("device_products"):
			index.device_products = []
		index.device_products.append(id)
		save_index()
		save_index()
