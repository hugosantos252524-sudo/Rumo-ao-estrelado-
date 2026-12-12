extends Node
## v21.9: capturas das defesas do goleiro no quase-gol do jogo corrido (encaixe, espalmada,
## rasteira), dos dois lados do campo, e do goleiro vencido de mãos na cintura. Também confere que
## a bola encontra as luvas, que a câmera solta depois e que o jogo corrido volta.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/save_shots.tscn

const OUT := "user://shots_defesas"
var n := 0
var fails := 0
var pv: PitchView

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	var host := Control.new()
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
	for side in [0, 1]:
		for kind in ["encaixe", "espalmada", "rasteira"]:
			await _one(side, kind)
	# gol sofrido pelo goleiro de cima: levanta e fica de mãos na cintura
	pv.goal_anim(0, "forte", "Rafael", "")
	var t1 := Time.get_ticks_msec()
	while pv._gk_sad_t <= 0.0 and Time.get_ticks_msec() - t1 < 6000: await get_tree().process_frame
	await get_tree().create_timer(1.9).timeout
	_check(pv._keeper_arms(true, absf(pv.kd)) == 8, "goleiro vencido de mãos na cintura")
	await _shot("goleiro_vencido")
	print("DEFESAS ok %d capturas, %d falhas" % [n, fails])
	get_tree().quit(0 if fails == 0 else 1)

func _one(side: int, kind: String) -> void:
	var top := side == 0
	pv.kickoff(1 - side)
	pv.free_play = true
	await get_tree().create_timer(0.4).timeout
	var shown0 := pv.saves_shown
	pv.chance_anim(side, kind)
	_check(pv.saves_shown == shown0 + 1 and pv.last_save == kind, "%s/%d: defesa registrada" % [kind, side])
	var t0 := Time.get_ticks_msec()
	var best := 9.0
	var shot_contact := false
	var shot_after := false
	while Time.get_ticks_msec() - t0 < 6000:
		await get_tree().process_frame
		var dv: float = pv.kd if top else pv.kd2
		if absf(dv) > 0.3 or kind == "encaixe":
			best = minf(best, pv.ball.distance_to(pv.glove_point(top)))
		if not shot_contact and pv.ball.distance_to(pv.glove_point(top)) < 0.02 and (absf(dv) > 0.6 or (kind == "encaixe" and pv._gk_hold > 0)):
			shot_contact = true
			_check(pv.zoom > 1.15, "%s/%d: câmera fechada no goleiro (zoom %.2f)" % [kind, side, pv.zoom])
			await _shot("%s_%s_contato" % [kind, "cima" if top else "baixo"])
		if shot_contact and not shot_after:
			if (kind == "encaixe" and pv._gk_hold_t > 0.0 and pv._gk_hold_t < 0.8) or (kind != "encaixe" and pv._gk_joy_t > 0.0 and pv._gk_joy_t < 1.5):
				shot_after = true
				await _shot("%s_%s_depois" % [kind, "cima" if top else "baixo"])
		if pv.free_play and Time.get_ticks_msec() - t0 > 900: break
	_check(best < 0.02, "%s/%d: a bola encontra o goleiro (%.3f)" % [kind, side, best])
	_check(shot_contact and shot_after, "%s/%d: capturas do contato e da reação" % [kind, side])
	_check(pv.free_play, "%s/%d: o jogo corrido volta" % [kind, side])
	await get_tree().create_timer(0.3).timeout
	_check(pv._zoom_cut == 0.0 and pv._gk_hold == 0, "%s/%d: câmera e mãos soltas" % [kind, side])
	await get_tree().create_timer(0.6).timeout

func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  FALHA  ") + what)
	if not ok: fails += 1

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
	n += 1
