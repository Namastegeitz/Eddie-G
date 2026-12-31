class_name Leaderboard
extends RefCounted
## The personal leaderboard: each player's best Endless Challenge runs, kept
## in their own save (Save.data.scores), so every player on the device has
## their own. Ranked by distance (rows), then score, then the earlier run.
##
## Every entry already carries what a worldwide board will need (an id, the
## board, the game version, the seed, which help was used, a "synced" flag),
## so adding one later means a LeaderboardBackend subclass, not a new save
## format. See docs/LEADERBOARD.md.

const FORMAT := 1
const KEEP_PER_JUNGLE := 10     # each jungle's top 10 stays...
const KEEP_OVERALL := 25        # ...and the 25 best overall
const BOARD := "endless"

static var backend: LeaderboardBackend = LeaderboardBackend.new()


## All kept entries, best first.
static func entries() -> Array:
	var sc: Dictionary = Save.data.get("scores", {})
	return sc.get(BOARD, [])


## The best runs, best first: one jungle's ("" = every jungle).
static func top(map_id := "", count := 10) -> Array:
	var out := []
	for e in entries():
		if map_id == "" or String(e.get("map", "")) == map_id:
			out.append(e)
			if out.size() >= count:
				break
	return out


## The best distance, in one jungle or anywhere (0 = no runs yet).
static func best(map_id := "") -> int:
	var t := top(map_id, 1)
	return int(t[0].rows) if not t.is_empty() else 0


## 1-based place a run would take (in a jungle or overall).
static func place(rows: int, score: int, map_id := "") -> int:
	var n := 1
	for e in entries():
		if map_id != "" and String(e.get("map", "")) != map_id:
			continue
		if _before({"rows": rows, "score": score, "at": 1 << 62}, e):
			break
		n += 1
	return n


## Add a finished Endless run. `r` is Progress.record_run's run dict plus
## "animal", "seed", "time", "revives", "items". Returns {"entry", "place"
## (in its jungle), "place_all", "jungle_best", "overall_best", "count"
## (runs on the jungle's board)}; place 0 = not in the kept top.
static func record(r: Dictionary) -> Dictionary:
	var e := {
		"id": "%s-%d-%06d" % [Accounts.active_id, int(Time.get_unix_time_from_system()), randi() % 1000000],
		"board": BOARD,
		"map": String(r.get("map", "")),
		"rows": int(r.get("rows", 0)),
		"score": int(r.get("score", 0)),
		"animal": String(r.get("animal", "")),
		"seed": int(r.get("seed", 0)),
		"time": snappedf(float(r.get("time", 0.0)), 0.1),
		"revives": int(r.get("revives", 0)),
		"items": Array(r.get("items", [])),
		"at": int(Time.get_unix_time_from_system()),
		"version": String(ProjectSettings.get_setting("application/config/version", "")),
		"player": Accounts.active_id,
		"synced": false,
		"format": FORMAT,
	}
	var prev_map := best(e.map)
	var prev_all := best()
	var list: Array = entries().duplicate()
	var i := 0
	while i < list.size() and not _before(e, list[i]):
		i += 1
	list.insert(i, e)
	list = _prune(list)
	if not Save.data.has("scores"):
		Save.data.scores = {}
	Save.data.scores[BOARD] = list
	Save.mark()
	backend.submit(e)
	var pm := 0
	var pa := 0
	var n := 0
	for k in list.size():
		var x: Dictionary = list[k]
		if String(x.get("map", "")) == e.map:
			n += 1
			if x.id == e.id:
				pm = n
		if x.id == e.id:
			pa = k + 1
	return {"entry": e, "place": pm, "place_all": pa, "count": n,
		"jungle_best": e.rows > prev_map, "overall_best": e.rows > prev_all, "previous_best": prev_map}


## Ranking order: farther first, then more points, then the earlier run.
static func _before(a: Dictionary, b: Dictionary) -> bool:
	if int(a.rows) != int(b.rows):
		return int(a.rows) > int(b.rows)
	if int(a.get("score", 0)) != int(b.get("score", 0)):
		return int(a.get("score", 0)) > int(b.get("score", 0))
	return int(a.get("at", 0)) < int(b.get("at", 0))


## Keep each jungle's top KEEP_PER_JUNGLE and the KEEP_OVERALL best.
static func _prune(list: Array) -> Array:
	var per := {}
	var out := []
	for k in list.size():
		var e: Dictionary = list[k]
		var m := String(e.get("map", ""))
		per[m] = int(per.get(m, 0)) + 1
		if k < KEEP_OVERALL or int(per[m]) <= KEEP_PER_JUNGLE:
			out.append(e)
	return out


## Saves from before the leaderboard: each jungle's best Endless distance
## becomes its first entry (marked "earlier": no date, seed or animal).
static func backfill(data: Dictionary) -> bool:
	var sc: Dictionary = data.get("scores", {})
	if not sc.get(BOARD, []).is_empty():
		return false
	var list := []
	for m in data.get("progress", {}):
		var mp: Dictionary = data.progress[m]
		if int(mp.get("best_rows", 0)) > 0:
			list.append({"id": "earlier-%s" % m, "board": BOARD, "map": String(m), "rows": int(mp.best_rows),
				"score": int(mp.get("best_score", 0)), "animal": "", "seed": 0, "time": 0.0, "revives": 0, "items": [],
				"at": 0, "version": "", "player": "", "synced": false, "format": FORMAT, "earlier": true})
	if list.is_empty():
		return false
	list.sort_custom(_before)
	sc[BOARD] = _prune(list)
	data["scores"] = sc
	return true
