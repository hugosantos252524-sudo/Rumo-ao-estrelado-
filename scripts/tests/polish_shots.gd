extends Control
## v21.1: capturas do polimento da partida: gol narrado com artilheiro (condução, preparação,
## contato, rede e comemoração na bandeirinha), gol sofrido com o adversário comemorando, folha
## do chute em três tempos e a cena do intervalo (na frente, empatado e atrás).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/polish_shots.tscn

const OUT := "user://shots_polish"
var _sheet := false

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var n := 0
	# 1) gol do seu time narrado: tira fotos ao longo do lance
	for side in [0, 1]:
		var pv := PitchView.new()
		pv.position = Vector2(20, 140)
		pv.size = Vector2(680, 1000)
		add_child(pv)
		await get_tree().process_frame
		pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
		pv.kickoff(0)
		pv.free_play = true
		await get_tree().create_timer(1.2).timeout
		pv.goal_anim(side)
		var t0 := Time.get_ticks_msec()
		var marks := [0.5, 1.02, 1.3, 1.62, 2.4, 3.1] if side == 0 else [1.02, 1.3, 2.4]
		for m in marks:
			while Time.get_ticks_msec() - t0 < int(float(m) * 1000.0): await get_tree().process_frame
			await _shot("gol%s_%02d" % ["" if side == 0 else "_sofrido", int(float(m) * 10.0)])
			n += 1
		print("POLISH run_team=%d shot=%s cel_team=%d celebrate=%.2f" % [pv._run_team, str(pv._run_shot), pv._cel_team, pv.celebrate])
		pv.queue_free()
		await get_tree().process_frame
	# 2) folha do chute em três tempos
	_sheet = true
	queue_redraw()
	await _shot("chute_folha")
	_sheet = false
	queue_redraw()
	n += 1
	# 3) cena do intervalo nos três placares
	for sc in [[1, 0], [1, 1], [0, 2]]:
		get_tree().create_timer(0.01).timeout.connect(HalftimeScene.run.bind(self, {"sc": sc, "club": "Clube", "opp": "Rival"}))
		await get_tree().create_timer(2.4).timeout
		await _shot("intervalo_%d_%d" % [sc[0], sc[1]])
		n += 1
		var hs := get_node_or_null("HalftimeScene")
		if hs: hs._skip = true
		await get_tree().create_timer(0.8).timeout
	print("POLISH ok %d" % n)
	get_tree().quit()

func _draw() -> void:
	if not _sheet: return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#23733a"))
	var u := 46.0
	var kps := [0.0, 0.3, 0.4, 0.65, 1.0]
	var dirs := [0.0, 1.0, -1.0]
	for r in dirs.size():
		for c in kps.size():
			var at := Vector2(80 + c * 140, 260 + r * 360)
			draw_set_transform(at, 0.0, Vector2(u, u))
			FigArt.fig(self, Color("#c8102e"), Color("#111111"), Color("#141414"), Color("#111111"), Color("#c99066"), Color("#2b1b12"), c + r, float(dirs[r]), false, 0.0, 0.8, 1, 0, false, true, float(kps[c]))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_string(UI.display(), at + Vector2(-40, 50), "%.2f" % kps[c], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
