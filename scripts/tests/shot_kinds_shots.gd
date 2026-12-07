extends Node
## v21.7: capturas do gol narrado no campo ao vivo com cada tipo de chute (no meio do voo da bola e
## na festa, com a placa do autor e do passe), do quase-gol (mãos na cabeça, goleiro vibrando) e do
## gol sofrido (seu time de mãos na cintura).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/shot_kinds_shots.tscn

const OUT := "user://shots_chutes"
var n := 0
var host: Control
var pv: PitchView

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
	pv = PitchView.new()
	pv.position = Vector2(10, 140)
	pv.size = Vector2(700, 900)
	host.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55, "4-3-3")
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(1.0).timeout
	for kind in PitchView.SHOT_KINDS:
		pv.goal_anim(0, kind, "Rafael", "Diego" if kind != "rasteiro" else "")
		var t0 := Time.get_ticks_msec()
		var shot_seen := false
		while Time.get_ticks_msec() - t0 < 6000:
			await get_tree().process_frame
			# meio do voo: logo depois do contato
			if pv._run_shot and not shot_seen and pv.net <= 0.0:
				shot_seen = true
				await get_tree().create_timer(0.16).timeout
				await _shot("%s_1_voo" % kind)
			if shot_seen and pv._tag_t > 0.0 and pv._tag_t < 1.7:
				await _shot("%s_2_festa" % kind)
				break
			if shot_seen and pv._tag_t <= 0.0 and pv.celebrate > 0.0 and pv.goal_tag == "":
				break
		while not (pv.free_play and pv.celebrate <= 0.0) and Time.get_ticks_msec() - t0 < 8000: await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout
	# cabeceio: o cruzamento no alto
	pv.goal_anim(0, "cabeceio", "Rafael", "Diego")
	await get_tree().create_timer(0.95).timeout
	await _shot("cabeceio_0_cruzamento")
	await get_tree().create_timer(4.0).timeout
	# gol sofrido: o seu time fica de mãos na cintura
	pv.goal_anim(1, "forte", "Bruno", "Caio")
	var t1 := Time.get_ticks_msec()
	while pv._sad_t <= 0.0 and Time.get_ticks_msec() - t1 < 5000: await get_tree().process_frame
	await get_tree().create_timer(0.9).timeout
	await _shot("sofrido_cabisbaixo")
	await get_tree().create_timer(3.5).timeout
	# quase-gol com defesa: mãos na cabeça e goleiro vibrando
	for k in 8:
		pv.kickoff(0)
		pv.free_play = true
		await get_tree().create_timer(0.3).timeout
		pv.chance_anim(0)
		var t2 := Time.get_ticks_msec()
		var got := false
		while Time.get_ticks_msec() - t2 < 2500:
			await get_tree().process_frame
			if pv._gk_joy_t > 0.0 and pv._lament_t > 0.0 and pv._lament_t < 1.5:
				await _shot("quase_gol_reacao")
				got = true
				break
		if got: break
	print("CHUTES ok %d" % n)
	get_tree().quit(0)

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
	n += 1
