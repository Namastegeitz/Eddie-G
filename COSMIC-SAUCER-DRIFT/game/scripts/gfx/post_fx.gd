class_name PostFx
extends ColorRect
## Menu post effects over the 3D backdrop: vignette + light film grain
## (shaders/post_fx.gdshader). Per graphics tier (Gfx.Q "post"): Low none,
## Medium vignette, High/Ultra vignette + grain. Bloom/HDR glow comes from
## the stage's environment glow.

func _init() -> void:
	name = "PostFx"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/post_fx.gdshader")
	material = m
	apply(int(Gfx.q().get("post", 1)))
	resized.connect(func() -> void: m.set_shader_parameter("size", size))


func apply(level: int) -> void:
	var m := material as ShaderMaterial
	visible = level > 0
	m.set_shader_parameter("vignette", 0.42)
	m.set_shader_parameter("grain", 0.03 if level >= 2 else 0.0)
