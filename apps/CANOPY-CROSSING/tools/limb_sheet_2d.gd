extends Node2D
## Your animals' limbs in the bird's-eye view through one hop
## (AnimalPainter with anim "limbs" from PlayerLimbs): rows are animals,
## columns moments of the hop.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/limb_sheet_2d.tscn -- --no-boot --out=/tmp/l2d.png [--only=a,b]

var rows: Array = []
var frames := 6
var CELL := Vector2(120, 130)
var fig := 76.0


func _ready() -> void:
	var out := "user://limbs2d.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--size="):
			fig = float(a.substr(7))
			CELL = Vector2(fig * 1.6, fig * 1.7)
		elif a.begins_with("--only="):
			rows = Array(a.substr(7).split(","))
	if rows.is_empty():
		rows = Array(Content.animal_order)
	get_window().size = Vector2i(int(CELL.x * (frames + 1)), int(CELL.y * rows.size()))
	RenderingServer.set_default_clear_color(Color("cfe0c4"))
	queue_redraw()
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()


func _draw() -> void:
	for r in rows.size():
		var a := Content.animal(String(rows[r]))
		var st := PlayerLimbs.style_for(String(rows[r]), a.get("look", {}))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_string(ThemeDB.fallback_font, Vector2(4, r * CELL.y + 14), "%s %s" % [rows[r], st], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.BLACK)
		for c in frames + 1:
			var k := (float(c) + 0.5) / float(frames) if c < frames else -1.0
			var anim := {"t": 1.0, "limbs": PlayerLimbs.pose(st, k, 0, 0.0, 1.0)}
			var pre := Transform2D(0.0, Vector2((c + 0.5) * CELL.x, (r + 0.92) * CELL.y))
			AnimalPainter.draw(self, a, fig, anim, {}, pre)
