class_name AccountBackend
extends RefCounted
## Where player accounts live. This class is the local backend used today:
## the list of players is one small file (user://players.json) and each
## player's game is its own save file, so players on one device never share
## progress, Gold, Diamonds or settings.
##
## A server backend (sign-in plus cloud saves) would extend this class and
## override the same methods: read_index/write_index to fetch and store the
## player list, and pull()/push() to bring a player's save down before it is
## loaded and send it up after each write. Save and Accounts call only these
## methods, so nothing else changes. See docs/ACCOUNTS.md.

## The first player keeps the file the game always used, so an existing
## save never moves (an older build still finds it).
const FIRST_SAVE := "user://canopy_save.json"

var first_save := FIRST_SAVE
var index_path := "user://players.json"
## Folder-free file names, so the web build (IndexedDB) needs no directories.
var save_pattern := "user://canopy_save_%s.json"


func kind() -> String:
	return "local"


func read_index() -> Dictionary:
	if not FileAccess.file_exists(index_path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(index_path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		# a damaged index is rebuilt from the save files (Accounts._recover)
		return {}
	return json.data


func write_index(d: Dictionary) -> void:
	var tmp := index_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("accounts: cannot write " + tmp)
		return
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	DirAccess.rename_absolute(tmp, index_path)


func save_path(id: String) -> String:
	return first_save if id == "p1" else save_pattern % id


## Every save file this backend knows about, for rebuilding a lost index.
func found_ids() -> Array[String]:
	var out: Array[String] = []
	if FileAccess.file_exists(first_save):
		out.append("p1")
	var dir := DirAccess.open("user://")
	if dir == null:
		return out
	var prefix := save_pattern.get_file().split("%s")[0]
	for f in dir.get_files():
		if f.begins_with(prefix) and f.ends_with(".json") and not f.ends_with(".bak.json") and not ".removed" in f and not ".v1" in f:
			var id := f.trim_prefix(prefix).trim_suffix(".json")
			if id.begins_with("p") and id.substr(1).is_valid_int() and not id in out:
				out.append(id)
	return out


## Removing a player keeps their file under a ".removed" name, so a mistaken
## tap can still be undone by hand; it is never read again by the game.
func remove(id: String) -> void:
	var p := save_path(id)
	for src in [p, p.get_basename() + ".bak.json"]:
		if FileAccess.file_exists(src):
			DirAccess.rename_absolute(src, src.get_basename() + ".removed-%d.json" % int(Time.get_unix_time_from_system()))


## Server backends download the newest copy of a player's save here.
func pull(_id: String) -> void:
	pass


## Server backends upload a player's save here after it is written.
func push(_id: String, _text: String) -> void:
	pass
