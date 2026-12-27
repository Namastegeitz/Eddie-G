class_name AssistLamps
extends Control
## Four small lamps on the HUD, one per driving assist (DriveAssist): each
## lights up while that assist is helping. Hidden with the assists off.

const TEXT := {"line": "LINE", "edge": "EDGE", "drift": "DRIFT", "corner": "GAS"}
const COLORS := {"line": Color(0.3, 0.92, 1.0), "edge": Color(1.0, 0.35, 0.8), "drift": Color(1.0, 0.84, 0.3), "corner": Color(0.45, 1.0, 0.45)}

var racer: Racer
var k := 1.0
var _shown := {}          # what was drawn last (redraw only on a change)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func names_for(level: String) -> Array:
	if not DriveAssist.LEVELS.has(level):
		return []
	return ["line", "edge", "drift", "corner"] if level == "full" else ["line", "edge", "drift"]


func _process(_dt: float) -> void:
	var a: DriveAssist = racer.assist if racer else null
	visible = a != null and DriveAssist.LEVELS.has(a.level) and not racer.finished
	if not visible:
		return
	var now := {"level": a.level}
	for n: String in DriveAssist.NAMES:
		now[n] = snappedf(float(a.lamps[n]), 0.1)
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	if racer == null or racer.assist == null:
		return
	var names := names_for(racer.assist.level)
	var font := UiKit.bold()
	var fs := int(13 * k)
	var w := 62.0 * k
	var h := 20.0 * k
	var gap := 6.0 * k
	var x := (size.x - (w + gap) * names.size() + gap) * 0.5
	for n: String in names:
		var on: float = _shown.get(n, 0.0)
		var c: Color = COLORS[n]
		var box := UiKit.box(Color(0.04, 0.02, 0.1, 0.45).lerp(Color(c, 0.85), on), int(h * 0.5), Color(c, 0.35 + 0.65 * on), 1)
		draw_style_box(box, Rect2(x, 0, w, h))
		var tw := font.get_string_size(TEXT[n], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(x + (w - tw) * 0.5, h * 0.5 + fs * 0.36), TEXT[n], HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(c, 0.55).lerp(Color(0.03, 0.0, 0.08), on))
		x += w + gap
