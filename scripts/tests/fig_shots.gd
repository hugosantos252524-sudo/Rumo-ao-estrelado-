extends Control
## v21.0: folha de poses do boneco do campo (FigArt) para conferir a corrida de lado com
## inclinação e balanço de braços, a corrida de frente/costas e as comemorações (1, 5, 6).
## xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/fig_shots.tscn

const OUT := "user://shots_fig"
var ph0 := 0.0

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		ph0 = float(i) * 0.9
		queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/fig_%d.png" % [OUT, i])
	get_tree().quit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), Color("#23733a"))
	var u := 34.0
	var rows := [
		[1.0, false, 1.1, 0, "lado, rápido"],
		[-1.0, false, 0.6, 0, "lado, trote"],
		[0.0, false, 1.0, 0, "frente"],
		[0.0, true, 1.0, 0, "costas"],
		[0.0, false, 0.25, 1, "comemora 1"],
		[0.0, false, 0.25, 5, "comemora 5"],
		[0.0, false, 0.25, 6, "comemora 6"],
	]
	for r in rows.size():
		var row: Array = rows[r]
		draw_string(ThemeDB.fallback_font, Vector2(10, 40 + r * 175), String(row[4]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		for c in 6:
			var p := Vector2(70 + c * 115, 150 + r * 175)
			draw_set_transform(p, 0.0, Vector2(u, u))
			FigArt.fig(self, Color("#c8102e"), Color("#111111"), Color("#141414"), Color("#111111"), Color("#c99066"), Color("#2b1b12"), c, float(row[0]), bool(row[1]), ph0 + float(c) * 1.05, float(row[2]), 1 + c % 3, int(row[3]))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
