extends Node
## v21.4: capturas do gol: no campo ao vivo (câmera lenta no chute, zoom na rede, a câmera
## acompanhando o artilheiro até a bandeirinha, a volta ao normal) e as comemorações da cena de
## gol em tela cheia (uma captura no meio de cada estilo).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/celebration_shots.tscn

const OUT := "user://shots_comemoracao"
var n := 0
var host: Control

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	host = Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var bg := ColorRect.new()
	bg.color = Color("#0d1117")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(bg)
	await get_tree().process_frame
	# 1) gol no campo ao vivo
	var pv := PitchView.new()
	pv.position = Vector2(10, 140)
	pv.size = Vector2(700, 900)
	host.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55, "4-3-3")
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(1.0).timeout
	pv.goal_anim(0)
	var t0 := Time.get_ticks_msec()
	for st in [["g1_conducao", 0.8], ["g2_chute_lento", 1.5], ["g3_rede", 1.92], ["g4_festa", 2.7], ["g5_bandeirinha", 3.5], ["g6_volta", 4.8]]:
		while Time.get_ticks_msec() - t0 < int(float(st[1]) * 1000.0): await get_tree().process_frame
		print("CEL %s zoom %.2f foco %.2f" % [st[0], pv.zoom, pv._focus_k])
		await _shot(String(st[0]))
	pv.queue_free()
	await get_tree().process_frame
	# 2) comemorações da cena de gol em tela cheia, um estilo de cada vez
	var vp := get_viewport().get_visible_rect().size
	for st in GoalScene.CEL_STYLES:
		GoalScene._force_style = String(st)
		var gs := GoalScene.new()
		gs.set_anchors_preset(Control.PRESET_FULL_RECT)
		host.add_child(gs)
		var bars: Control = gs._letterbox(vp)
		get_tree().create_timer(0.01).timeout.connect(func():
			await gs._stage("M01", 23, "GOOOL!", "RAFA", Color("#c4182c"), Color("#0b0709"), vp, bars, "comemorando"))
		await get_tree().create_timer(0.75).timeout
		await _shot("c_%s_1" % st)
		await get_tree().create_timer(0.95).timeout
		await _shot("c_%s_2" % st)
		await get_tree().create_timer(1.6).timeout
		gs.queue_free()
		await get_tree().process_frame
	GoalScene._force_style = ""
	print("CEL ok %d" % n)
	get_tree().quit()

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
	n += 1
