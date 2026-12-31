class_name Icon
extends Control
## Small line icons for the home bar, free flight and the dive, drawn with
## Draw.* so they stay sharp at any size and need no image files.
## Kinds: left right up down play rocket lock bolt home globe paw bag pass
## gear infinity calendar film jump ticket.

var kind := ""
var color := UI.TEXT
var weight := 0.11          # line width, as a fraction of the icon's size


func _init(k := "", c := UI.TEXT, min_size := Vector2(40, 40)) -> void:
	kind = k
	color = c
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_color(c: Color) -> void:
	color = c
	queue_redraw()


## A button with an icon in the middle (and an optional caption under it).
static func button(k: String, cb: Callable, bg := UI.PANEL_2, side := 92.0, icon_c := UI.TEXT, label_text := "") -> Button:
	var b := UI.button("", cb, bg, 22, int(side))
	b.custom_minimum_size = Vector2(side, side)
	if label_text != "":
		b.tooltip_text = label_text
	var half := side * 0.22
	var ic := Icon.new(k, icon_c, Vector2(half, half) * 2.0)
	# pinned to the button's centre, whatever size the button ends up
	ic.anchor_left = 0.5
	ic.anchor_top = 0.5
	ic.anchor_right = 0.5
	ic.anchor_bottom = 0.5
	ic.offset_left = -half
	ic.offset_top = -half
	ic.offset_right = half
	ic.offset_bottom = half
	b.add_child(ic)
	return b


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	var w := maxf(2.0, s * weight)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"left":
			Draw.polyline(self, PackedVector2Array([P.call(0.65, 0.15), P.call(0.3, 0.5), P.call(0.65, 0.85)]), color, w)
		"right":
			Draw.polyline(self, PackedVector2Array([P.call(0.35, 0.15), P.call(0.7, 0.5), P.call(0.35, 0.85)]), color, w)
		"up":
			Draw.polyline(self, PackedVector2Array([P.call(0.15, 0.65), P.call(0.5, 0.3), P.call(0.85, 0.65)]), color, w)
		"down":
			Draw.polyline(self, PackedVector2Array([P.call(0.15, 0.35), P.call(0.5, 0.7), P.call(0.85, 0.35)]), color, w)
		"jump":
			Draw.line(self, P.call(0.5, 0.1), P.call(0.5, 0.82), color, w)
			Draw.polyline(self, PackedVector2Array([P.call(0.2, 0.55), P.call(0.5, 0.85), P.call(0.8, 0.55)]), color, w)
		"play":
			Draw.poly(self, PackedVector2Array([P.call(0.28, 0.14), P.call(0.86, 0.5), P.call(0.28, 0.86)]), color)
		"rocket":
			Draw.poly(self, PackedVector2Array([P.call(0.88, 0.12), P.call(0.6, 0.62), P.call(0.38, 0.4)]), color)
			Draw.poly(self, PackedVector2Array([P.call(0.38, 0.4), P.call(0.6, 0.62), P.call(0.44, 0.72), P.call(0.28, 0.56)]), color.darkened(0.15))
			Draw.poly(self, PackedVector2Array([P.call(0.33, 0.45), P.call(0.12, 0.48), P.call(0.26, 0.32)]), color)
			Draw.poly(self, PackedVector2Array([P.call(0.55, 0.67), P.call(0.52, 0.88), P.call(0.68, 0.74)]), color)
			Draw.poly(self, PackedVector2Array([P.call(0.3, 0.62), P.call(0.38, 0.7), P.call(0.1, 0.9)]), UI.ACCENT if color != UI.ACCENT else UI.DANGER)
		"lock":
			Draw.arc(self, P.call(0.5, 0.42), s * 0.2, PI, TAU, 12, color, w)
			Draw.line(self, P.call(0.3, 0.42), P.call(0.3, 0.5), color, w)
			Draw.line(self, P.call(0.7, 0.42), P.call(0.7, 0.5), color, w)
			Draw.rrect(self, Rect2(P.call(0.2, 0.48), Vector2(0.6, 0.42) * s), s * 0.08, color)
		"bolt":
			Draw.poly(self, PackedVector2Array([P.call(0.58, 0.05), P.call(0.18, 0.56), P.call(0.46, 0.56), P.call(0.4, 0.95), P.call(0.82, 0.42), P.call(0.54, 0.42)]), color)
		"home":
			Draw.polyline(self, PackedVector2Array([P.call(0.1, 0.48), P.call(0.5, 0.14), P.call(0.9, 0.48)]), color, w)
			Draw.polyline(self, PackedVector2Array([P.call(0.22, 0.42), P.call(0.22, 0.88), P.call(0.78, 0.88), P.call(0.78, 0.42)]), color, w)
			Draw.rect(self, Rect2(P.call(0.42, 0.62), Vector2(0.16, 0.26) * s), color)
		"globe":
			Draw.ellipse_line(self, P.call(0.5, 0.5), s * 0.4, s * 0.4, color, w)
			Draw.ellipse_line(self, P.call(0.5, 0.5), s * 0.16, s * 0.4, color, w * 0.8)
			Draw.line(self, P.call(0.1, 0.5), P.call(0.9, 0.5), color, w * 0.8)
		"person":
			Draw.ellipse(self, P.call(0.5, 0.3), s * 0.18, s * 0.18, color)
			Draw.poly(self, PackedVector2Array([P.call(0.16, 0.92), P.call(0.2, 0.68), P.call(0.34, 0.56), P.call(0.66, 0.56), P.call(0.8, 0.68), P.call(0.84, 0.92)]), color)
		"paw":
			Draw.ellipse(self, P.call(0.5, 0.66), s * 0.2, s * 0.17, color)
			for c in [Vector2(0.2, 0.42), Vector2(0.38, 0.24), Vector2(0.62, 0.24), Vector2(0.8, 0.42)]:
				Draw.ellipse(self, P.call(c.x, c.y), s * 0.09, s * 0.11, color)
		"bag":
			Draw.poly(self, PackedVector2Array([P.call(0.16, 0.34), P.call(0.84, 0.34), P.call(0.78, 0.9), P.call(0.22, 0.9)]), color)
			Draw.arc(self, P.call(0.5, 0.34), s * 0.17, PI, TAU, 10, color, w)
		"pass":
			Draw.rrect(self, Rect2(P.call(0.1, 0.24), Vector2(0.8, 0.52) * s), s * 0.08, color)
			Draw.star(self, P.call(0.5, 0.5), s * 0.17, UI.BG if color.get_luminance() > 0.4 else UI.TEXT)
		"gear":
			for i in 8:
				var a := TAU * i / 8.0
				Draw.line(self, P.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * 0.26, P.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * 0.44, color, w * 1.4)
			Draw.ellipse_line(self, P.call(0.5, 0.5), s * 0.27, s * 0.27, color, w)
			Draw.ellipse(self, P.call(0.5, 0.5), s * 0.09, s * 0.09, color)
		"infinity":
			var pts := PackedVector2Array()
			for i in 41:
				var a := TAU * i / 40.0
				var d := 1.0 + sin(a) * sin(a)
				pts.append(P.call(0.5 + 0.42 * cos(a) / d, 0.5 + 0.42 * sin(a) * cos(a) / d))
			Draw.polyline(self, pts, color, w)
		"calendar":
			Draw.polyline(self, PackedVector2Array([P.call(0.14, 0.22), P.call(0.86, 0.22), P.call(0.86, 0.88), P.call(0.14, 0.88), P.call(0.14, 0.22)]), color, w)
			Draw.rect(self, Rect2(P.call(0.14, 0.22), Vector2(0.72, 0.18) * s), color)
			Draw.line(self, P.call(0.32, 0.08), P.call(0.32, 0.3), color, w)
			Draw.line(self, P.call(0.68, 0.08), P.call(0.68, 0.3), color, w)
		"ticket":
			Draw.polyline(self, PackedVector2Array([P.call(0.08, 0.26), P.call(0.92, 0.26), P.call(0.92, 0.4), P.call(0.84, 0.5), P.call(0.92, 0.6), P.call(0.92, 0.74), P.call(0.08, 0.74), P.call(0.08, 0.6), P.call(0.16, 0.5), P.call(0.08, 0.4), P.call(0.08, 0.26)]), color, w)
			for i in 3:
				var y := 0.33 + 0.13 * i
				Draw.line(self, P.call(0.64, y), P.call(0.64, y + 0.07), color, w * 0.8)
			Draw.star(self, P.call(0.38, 0.5), s * 0.12, color)
		"film":
			Draw.rrect(self, Rect2(P.call(0.08, 0.26), Vector2(0.58, 0.48) * s), s * 0.08, color)
			Draw.poly(self, PackedVector2Array([P.call(0.66, 0.5), P.call(0.92, 0.3), P.call(0.92, 0.7)]), color)
