extends CanvasLayer
## Smooth fades (autoload "Fade"): the screen starts black and fades in after
## a scene change (into a race or back to the menus). Never blocks: the scene
## changes at once and the fade just uncovers it.

var _rect: ColorRect
var _tw: Tween


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0.0, 0.0, 0.02, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false   # only drawn while fading (a clear full-screen quad still costs fill rate)
	add_child(_rect)


## Cover the screen, then fade it in over `dur` seconds.
func reveal(dur := 0.45) -> void:
	if _tw:
		_tw.kill()
	_rect.color.a = 1.0
	_rect.visible = true
	_tw = create_tween()
	_tw.tween_interval(0.05)
	_tw.tween_property(_rect, "color:a", 0.0, dur).set_trans(Tween.TRANS_SINE)
	_tw.tween_callback(func() -> void: _rect.visible = false)


func alpha() -> float:
	return _rect.color.a
