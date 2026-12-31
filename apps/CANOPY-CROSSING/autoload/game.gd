extends Node
## Screen navigation and run setup. Screens are scripts under
## res://scripts/ui/ that build their own Controls; the main scene hosts one
## at a time plus a modal layer for prompt cards and the sandbox sheet.

signal screen_changed(name: String)

const SCREENS := {
	"home": "res://scripts/ui/home_screen.gd",
	"animals": "res://scripts/ui/animal_select.gd",
	"world": "res://scripts/ui/world_map.gd",
	"store": "res://scripts/ui/store_screen.gd",
	"pass": "res://scripts/ui/pass_screen.gd",
	"settings": "res://scripts/ui/settings_screen.gd",
	"game": "res://scripts/ui/game_screen.gd",
	"film": "res://scripts/ui/film_screen.gd",
	"flight": "res://scripts/ui/flight_screen.gd",
	"dive": "res://scripts/ui/dive_screen.gd",
}

var host: Control
var modal_host: Control
var current: Control
var current_name := ""
var history: Array[String] = []
var run_config: Dictionary = {}
var last_result: Dictionary = {}


func register_host(screen_host: Control, modals: Control) -> void:
	host = screen_host
	modal_host = modals


## Where the game opens: Home, always (remote switch "open_home"; a new
## player's first Play runs the one-minute training first). With the switch
## off, a new player starts in the training run as before.
func boot() -> void:
	if not bool(Save.data.get("tutorial_done", false)) and not RemoteConfig.enabled("open_home"):
		start_tutorial()
	else:
		goto("home")


## Two or more players on this device: "Who's playing?" first (main.gd calls
## this once, after boot()).
func ask_players_on_start() -> void:
	if Accounts.ask_on_start() and not has_modal():
		modal(PlayersCard.make("start"))


## A new player's first level starts with the training run, only with the
## remote switch "training_first" (off since 2026-12-30: Eddie wants a new
## player to start right at Home and play straight away; the training stays
## in Settings > Replay the tutorial). With it off, a new player's first run
## gives the training run's welcome gift instead (GameScreen._settle).
func needs_training() -> bool:
	return RemoteConfig.enabled("open_home") and RemoteConfig.enabled("training_first") and not bool(Save.data.get("tutorial_done", false))


## Tests and captures set this to treat the machine as having a graphics chip.
var assume_gpu := false


## A real graphics chip to draw 3D smoothly: not a software renderer, and not
## a run with no screen at all (headless tests).
func has_gpu() -> bool:
	if assume_gpu:
		return true
	return not Gfx.software() and DisplayServer.get_name() != "headless"


## The view every run starts in: from behind (remote switch
## "start_from_behind" and the "Start runs" setting), or "" for the view you
## last played in. Not on a machine without a graphics chip, where the 3D
## views are too slow to start in.
func start_view() -> String:
	if not RemoteConfig.enabled("start_from_behind") or not RemoteConfig.enabled("first_person") or not RemoteConfig.enabled("chase_view"):
		return ""
	if String(Save.setting("start_view", "behind")) != "behind":
		return ""
	if not has_gpu():
		return ""
	return "chase"


func goto(name: String, args: Dictionary = {}, remember := true) -> void:
	if host == null:
		return
	if current:
		if remember and current_name != "" and current_name != "game" and current_name != "dive" and current_name != name:
			history.append(current_name)
		current.queue_free()
	var script: Script = load(SCREENS[name])
	current = script.new()
	current.name = name.capitalize().replace(" ", "")
	current.set_anchors_preset(Control.PRESET_FULL_RECT)
	if current.has_method("setup"):
		current.setup(args)
	host.add_child(current)
	current_name = name
	screen_changed.emit(name)
	Analytics.event("screen", {"name": name})
	if name == "store":
		Analytics.funnel("first_store_view")


func back() -> void:
	var prev: String = history.pop_back() if not history.is_empty() else "home"
	goto(prev, {}, false)


func modal(node: Control) -> void:
	if modal_host:
		modal_host.add_child(node)


func has_modal() -> bool:
	return modal_host != null and modal_host.get_child_count() > 0


# ------------------------------------------------------------------ runs

func equipped_animal() -> String:
	return String(Save.data.equipped_animal)


func start_tutorial() -> void:
	var tut: Dictionary = Content.onboarding.get("tutorial", {})
	start_run({"mode": "tutorial", "map": String(tut.get("map", "amazon")), "stage": 0, "seed": 1,
		"animal": String(tut.get("animal", equipped_animal()))})


func start_journey(map_id: String, stage: int, extra: Dictionary = {}) -> void:
	var c := {"mode": "journey", "map": map_id, "stage": stage, "seed": absi(hash([map_id, stage, "journey"])) % 1000000}
	c.merge(extra, true)
	start_run(c)


## Play a Journey level the new way: through the jump-in dive (the whole
## story the first time in each jungle, a two-second dive after that, a tap
## skips it), landing in first person. Straight in when the dive is off
## (remote switch "jump_in" or the "Jump-in dive" setting). from_lat /
## from_lon in extra: where free flight left the camera.
func play_journey(map_id: String, stage: int, extra: Dictionary = {}) -> void:
	if needs_training():
		start_tutorial()
		return
	# from the live-jungle home you are already looking at the level: straight
	# in, unless this jungle's whole dive story hasn't been seen yet
	var straight := bool(extra.get("straight", false)) and dive_seen(map_id)
	if not dive_enabled() or straight:
		var sv := start_view() if straight else ""
		start_journey(map_id, stage, {"view": sv} if sv != "" else {})
		return
	extra = extra.duplicate()
	extra.erase("straight")
	var a := {"map": map_id, "stage": stage, "full": not dive_seen(map_id)}
	a.merge(extra, true)
	goto("dive", a)


func dive_enabled() -> bool:
	return RemoteConfig.enabled("jump_in") and bool(Save.setting("jump_in", true))


## Seen the whole jump-in story for this jungle (kept in the save's flags).
func dive_seen(map_id: String) -> bool:
	return Save.flag("dive_" + map_id)


## The view a dive lands in: from behind when runs start there, else first
## person when it is switched on.
func dive_view() -> String:
	var sv := start_view()
	if sv != "":
		return sv
	return "fpv" if RemoteConfig.enabled("first_person") else ""


func start_endless(map_id: String) -> void:
	start_run({"mode": "endless", "map": map_id, "stage": 0, "seed": randi() % 1000000})


func start_daily() -> void:
	var dc := Progress.daily_challenge()
	start_run({"mode": "daily", "map": String(dc.map), "stage": 0, "seed": int(dc.seed)})


func start_run(cfg: Dictionary) -> void:
	var c := cfg.duplicate()
	if not c.has("animal"):
		c.animal = equipped_animal()
	Save.data.selected_map = String(c.map) if c.mode != "daily" and c.mode != "tutorial" else Save.data.selected_map
	Save.mark()
	run_config = c
	goto("game", c)


func restart_run() -> void:
	var c := run_config.duplicate()
	if c.get("mode", "") == "endless":
		c.seed = randi() % 1000000
	start_run(c)
