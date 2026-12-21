class_name PerkFeed
extends VBoxContainer
## The player's perks, mods and upgrades at work in every race (Eddie,
## 21 Dec 2026: "rendering every aspect of its capabilities inside each new
## match and game"):
## - loadout(): the "Your kit" card shown during the countdown;
## - a callout chip each time one of them does something (Racer.perk_used
##   sends event "perk"), and the matching part on the craft lights up
##   (TechParts.flash);
## - lines(): what each one did this race, for the results screen.
## Settings > "Perk callouts in races" (perk_feed) hides the chips and card;
## the results list stays.

## Which part on the craft lights up for each effect.
const PART := {
	"pod_pct": "cells", "pod_magnet_pct": "cells", "regen": "cells", "boost_energy": "cells",
	"drain_pct": "cells", "up_eff": "cells", "near_energy_pct": "cells", "trick_pct": "fins",
	"drift_boost_pct": "boosters", "boost_time_pct": "boosters", "drift_charge_pct": "boosters",
	"slip_charge_pct": "intakes", "slip_range_pct": "intakes", "spin_time_pct": "fins",
	"wall_keep_pct": "fins", "shield_time_pct": "fins", "bump_pct": "fins", "crate_luck": "motes",
	"low_grip_pct": "fins", "rough_pct": "fins", "glide_sink_pct": "fins", "stardust_pct": "motes",
	"start_item": "cells", "up_speed": "boosters",
}
## Callout text: %d is the effect's value (percent or amount).
const SAY := {
	"pod_pct": "Energy Pod +%d%%", "pod_magnet_pct": "pod pulled in from %d%% further",
	"regen": "core refilling itself", "boost_energy": "boosting refills the core",
	"drain_pct": "core draining %d%% slower", "up_eff": "core draining slower",
	"near_energy_pct": "near miss +%d%% energy", "trick_pct": "trick rewards +%d%%",
	"drift_boost_pct": "drift boost %d%% longer", "boost_time_pct": "boost %d%% longer",
	"drift_charge_pct": "drift charging %d%% faster", "slip_charge_pct": "slipstream charged %d%% faster",
	"slip_range_pct": "slipstream from %d%% further back", "spin_time_pct": "spin-out %d%% shorter",
	"wall_keep_pct": "wall hit %d%% softer", "shield_time_pct": "Ion Shield %d%% longer",
	"crate_luck": "luckier crate roll", "bump_pct": "bump %d%% harder",
	"low_grip_pct": "grip on ice and dust +%d%%", "rough_pct": "rough ground slows you %d%% less",
	"glide_sink_pct": "glide sinks %d%% slower", "stardust_pct": "+%d%% Stardust",
	"start_item": "started the race holding an item", "up_speed": "flying past stock top speed",
}
## Results: [text, fields] where fields are "amt" (amount) or "n" (times).
const DID := {
	"pod_pct": ["+%d Dark Matter from %d pods", ["amt", "n"]],
	"pod_magnet_pct": ["%d pods pulled in from further", ["n"]],
	"regen": ["+%d Dark Matter regenerated", ["amt"]],
	"boost_energy": ["+%d Dark Matter while boosting", ["amt"]],
	"drain_pct": ["%d Dark Matter saved", ["amt"]],
	"up_eff": ["%d Dark Matter saved", ["amt"]],
	"near_energy_pct": ["+%d Dark Matter from %d near misses", ["amt", "n"]],
	"trick_pct": ["+%d Dark Matter from %d trick landings", ["amt", "n"]],
	"drift_boost_pct": ["+%.1f s of drift boost", ["amt"]],
	"boost_time_pct": ["+%.1f s of boost", ["amt"]],
	"drift_charge_pct": ["%d drifts charged faster", ["n"]],
	"slip_charge_pct": ["%d slipstreams charged faster", ["n"]],
	"slip_range_pct": ["%d slipstreams caught from further back", ["n"]],
	"spin_time_pct": ["%.1f s less spinning out", ["amt"]],
	"wall_keep_pct": ["%d wall hits softened", ["n"]],
	"shield_time_pct": ["+%.1f s of Ion Shield", ["amt"]],
	"crate_luck": ["%d luckier crate rolls", ["n"]],
	"bump_pct": ["%d harder bumps", ["n"]],
	"low_grip_pct": ["%d s of extra grip on ice and dust", ["amt"]],
	"rough_pct": ["%d s faster over dust, moss and lava", ["amt"]],
	"glide_sink_pct": ["%d s of lighter gliding", ["amt"]],
	"stardust_pct": ["+%d Stardust", ["amt"]],
	"start_item": ["started holding an item", []],
	"up_speed": ["%d s faster than a stock craft can fly", ["amt"]],
}
const STAT_NAMES := {"speed": "Top Speed", "accel": "Acceleration", "handling": "Handling", "efficiency": "Efficiency"}

var racer: Racer
var k := 1.0
var _src := {}      # effect key -> Array of sources
var _live := {}     # effect key -> {chip, say, n} while its chip is on screen


func setup(p_racer: Racer, p_k: float) -> void:
	racer = p_racer
	k = p_k
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", int(6 * k))
	_src = sources_by_key(racer)


## effect key -> [{"name", "kind", "color", "slot"?}] for this racer.
static func sources_by_key(r: Racer) -> Dictionary:
	var out := {}
	for src: Dictionary in Upgrades.sources_for(String(r.saucer.id), r.pilot):
		for key: String in src.effects:
			if not out.has(key):
				out[key] = []
			out[key].append(src)
	if r.upgrade_gains.has("speed"):
		out["up_speed"] = [{"name": "Top Speed upgrades", "kind": "upgrade", "color": UiKit.CYAN}]
	if r.upgrade_gains.has("efficiency"):
		out["up_eff"] = [{"name": "Efficiency upgrades", "kind": "upgrade", "color": UiKit.CYAN}]
	return out


static func _names(list: Array) -> String:
	var n := PackedStringArray()
	for s: Dictionary in list:
		n.append(String(s.name))
	return " + ".join(n)


## Racer events: perk callouts, plus the craft's parts answering to boosts,
## the start and the Wonder.
func on_event(kind: String, d: Dictionary) -> void:
	var tp: TechParts = racer.model.tech_parts if racer.model else null
	match kind:
		"perk":
			var key := String(d.get("key", ""))
			if tp:
				tp.flash(String(PART.get(key, "cells")))
				for s: Dictionary in _src.get(key, []):
					match String(s.get("kind", "")):
						"mod":
							tp.flash(String(s.get("slot", "core")))
						"set":
							tp.flash("halo")
						"wonder":
							tp.flash("motes")
			if bool(Save.setting("perk_feed")):
				_chip(key)
		"boost", "start_boost":
			if tp:
				tp.flash("boosters")
				tp.flash("drive")
		"slipstream":
			if tp:
				tp.flash("intakes")
		"wonder":
			if tp:
				tp.flash("motes")
				tp.flash("heat")
		"pod":
			if tp:
				tp.flash("cells")
				tp.flash("core")


func _chip(key: String) -> void:
	var list: Array = _src.get(key, [])
	if list.is_empty():
		return
	var v := absf(float(racer.fx.get(key, 0.0)))
	if key == "pod_magnet_pct":
		v = float(racer.fx.get(key, 0.0))
	var say := String(SAY.get(key, key))
	if key == "start_item":
		say = "started holding: %s" % String(Catalog.ITEMS.get(String(racer.fx.get("start_item", "")), {"name": "an item"}).name)
	elif say.contains("%d"):
		say = say % int(round(v))
	var col: Color = list[0].get("color", UiKit.GOLD)
	# The same perk again while its chip is still up: count it on that chip.
	var live: Dictionary = _live.get(key, {})
	if not live.is_empty() and is_instance_valid(live.chip) and not live.chip.is_queued_for_deletion():
		live.n = int(live.n) + 1
		live.say.text = "%s  ×%d" % [say, int(live.n)]
		_fade(live.chip)
		return
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.add_theme_stylebox_override("panel", UiKit.box(Color(0.04, 0.02, 0.1, 0.72), int(12 * k), col, 2))
	var row := UiKit.hbox(int(8 * k))
	chip.add_child(row)
	row.add_child(UiKit.label("✦ " + _names(list), int(18 * k), col.lightened(0.15)))
	var said := UiKit.label(say, int(17 * k), Color.WHITE)
	row.add_child(said)
	add_child(chip)
	_live[key] = {"chip": chip, "say": said, "n": 1}
	while get_child_count() > 3:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	chip.modulate.a = 0.0
	_fade(chip)


## Show a chip, hold it, then fade it out (restarted when the perk fires again).
func _fade(chip: Control) -> void:
	var tw: Tween = chip.get_meta("tw") if chip.has_meta("tw") else null
	if tw and tw.is_valid():
		tw.kill()
	tw = chip.create_tween()
	chip.set_meta("tw", tw)
	tw.tween_property(chip, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(chip, "modulate:a", 0.0, 0.4)
	tw.tween_callback(chip.queue_free)


## The "Your kit" card for the countdown: craft, pilot, upgrades, mods, set,
## Wonder and perks, each with what it does.
static func loadout(r: Racer, kk: float) -> Control:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.box(Color(0.05, 0.02, 0.14, 0.82), int(16 * kk), UiKit.GOLD.darkened(0.2), 2))
	var v := UiKit.vbox(int(3 * kk))
	card.add_child(v)
	var title := "YOUR KIT" + ("  ·  TEST MODE" if Save.test_mode() else "")
	v.add_child(UiKit.label(title, int(22 * kk), Color(1.0, 0.55, 0.25) if Save.test_mode() else UiKit.GOLD))
	var sd: Dictionary = r.saucer
	v.add_child(_line(("★ " if sd.get("premium", false) else "") + String(sd.name), String(sd.get("perk_text", "")), UiKit.GOLD if sd.get("premium", false) else UiKit.CYAN, kk))
	v.add_child(_line(String(r.pilot.name), "%s: %s" % [r.pilot.get("passive_name", ""), r.pilot.get("passive_text", "")], Color(r.pilot.get("color", Color.WHITE)), kk))
	if r.upgrade_gains.is_empty():
		v.add_child(_line("Upgrades", "none yet: the Hangar has them", UiKit.DIM, kk))
	else:
		for stat: String in Catalog.STAT_KEYS:
			if r.upgrade_gains.has(stat):
				var g: Dictionary = r.upgrade_gains[stat]
				v.add_child(_line("%s %d/5" % [STAT_NAMES[stat], int(g.lvl)], String(g.text), UiKit.CYAN, kk))
	for s: Dictionary in Upgrades.sources_for(String(sd.id), r.pilot):
		if String(s.kind) in ["pilot", "craft"]:
			continue
		v.add_child(_line(String(s.name), ", ".join(Effects.describe(s.effects)), s.color, kk))
	if r.wonder:
		v.add_child(_line(String(r.wonder.def.name), "Technical Wonder: fill the meter, then use it", r.wonder.color, kk))
	return card


static func _line(name: String, text: String, col: Color, kk: float) -> Control:
	var l := UiKit.label("", int(16 * kk), Color.WHITE)
	l.text = name + ("  ·  " + text if text != "" else "")
	l.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.25))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420 * kk, 0)
	return l


## What each upgrade, perk and mod did this race: [[text, colour]].
static func lines(r: Racer) -> Array:
	var out: Array = []
	for stat: String in Catalog.STAT_KEYS:
		if r.upgrade_gains.has(stat):
			var g: Dictionary = r.upgrade_gains[stat]
			out.append(["%s %d/5: %s" % [STAT_NAMES[stat], int(g.lvl), g.text], UiKit.CYAN])
	var src := sources_by_key(r)
	var keys: Array = src.keys()
	keys.sort()
	for key: String in keys:
		var list: Array = src[key]
		var e: Dictionary = r.perk_totals.get(key, {})
		var did: Array = DID.get(key, [])
		var name := _names(list)
		var col: Color = list[0].get("color", UiKit.GOLD)
		if did.is_empty():   # always on: top speed, handling, weight, Wonder charge...
			var txt := Effects.describe({key: r.fx.get(key, 0.0)})
			if not txt.is_empty():
				out.append(["%s: %s (always on)" % [name, txt[0]], col])
			continue
		if e.is_empty() or (float(e.get("amt", 0.0)) < 0.5 and int(e.get("n", 0)) == 0):
			out.append(["%s: not used this race" % name, UiKit.DIM])
			continue
		var args: Array = []
		for f: String in did[1]:
			args.append(int(e.get("n", 0)) if f == "n" else (float(e.get("amt", 0.0)) if String(did[0]).contains("%.1f") else int(round(float(e.get("amt", 0.0))))))
		var text := String(did[0]) % args if not args.is_empty() else String(did[0])
		out.append(["%s: %s" % [name, text], col])
	if r.wonder:
		var n := int(r.stats.get("wonders", 0))
		out.append(["%s: %s" % [r.wonder.def.name, "used %d time%s" % [n, "" if n == 1 else "s"] if n > 0 else "not used this race"], r.wonder.color if n > 0 else UiKit.DIM])
	return out
