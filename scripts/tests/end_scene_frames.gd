extends Node
## v25.6: filme quadro a quadro das cenas de fim de jogo (vitória, derrota, empate, título, apresentação),
## para conferir a animação. Saída em user://shots_fim/<cena>_<n>.png.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/end_scene_frames.tscn

const OUT := "user://shots_fim"
const TIMES := [0.25, 0.6, 1.0, 1.6, 2.4, 3.4]

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	await get_tree().process_frame
	var cols: Array = Data.team_colors("Lobos FC")
	var base := {"club": "Lobos FC", "opp": "Tigres", "hero": "M01", "cols": cols}
	for kk in [["vitoria", [3, 1]], ["derrota", [1, 3]], ["empate", [1, 1]], ["titulo", [2, 0]], ["apresentacao", [0, 0]]]:
		var d := base.duplicate()
		d.sc = kk[1]
		d.comp = "Copa Nacional"
		GoalScene.play_end(host, String(kk[0]), d)
		var t0 := Time.get_ticks_msec()
		for n in TIMES.size():
			while (Time.get_ticks_msec() - t0) / 1000.0 < float(TIMES[n]):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [OUT, kk[0], n])
		for c in host.get_children(): c.queue_free()
		await get_tree().create_timer(0.3).timeout
	print("FIM: quadros salvos em ", ProjectSettings.globalize_path(OUT))
	get_tree().quit()
