extends Node
## v20.5: capturas da partida em bola parada, acréscimos e prorrogação (v20.6: minigame de falta)
## (precisa de display: xvfb-run godot --path . res://scenes/tests/match_shots.tscn)

const OUT := "user://shots_partida"

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	# v20.9: espera o menu de verdade (a abertura demora mais sem placa de vídeo)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 20000:
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 205})
	main.enter_career()
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	GameManager.start_match()
	var ms: MatchEngine = GameManager.match_session
	var spc: Dictionary = Data.match_events.special
	# 1) o primeiro lance vira escanteio; sem gols no caminho
	ms.ev = ms.ev.filter(func(e): return not e.has("goal") and not e.get("opp_red", false))
	var nd := 0
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			if nd == 0:
				e.dec = spc.corner[0]; e.sp = "escanteio"
			else:
				e.dec = spc.freekick[1]; e.sp = "falta"
				break
			nd += 1
	main.go("match")
	await _wait_decision(main, 40.0)
	await _shot("p1_escanteio")
	# v20.6: o lance seguinte é uma falta; o chute direto abre o minigame
	_press(main, 2)
	await get_tree().create_timer(1.0).timeout
	await _wait_decision(main, 60.0)
	await _shot("p5_falta_decisao")
	_press(main, 0)
	var lay: Node = null
	var t0 := Time.get_ticks_msec()
	while lay == null and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
		lay = main.overlay.get_node_or_null("FreeKick")
	if lay:
		var fv: FreeKick = lay.view
		await _shot_now("p6_falta_mira", 0.8)
		var g := fv._goal_rect()
		fv.tap(g.position + g.size * Vector2(0.1 if float(fv.fk.kx) > 0.5 else 0.9, 0.22))
		await _shot_now("p7_falta_efeito", 1.1)
		fv.tap(Vector2.ZERO)
		await get_tree().create_timer(0.3).timeout
		# força: espera o marcador entrar na zona verde para tocar
		var t1 := Time.get_ticks_msec()
		while is_instance_valid(fv) and fv.bar_state == "play" and Time.get_ticks_msec() - t1 < 5000:
			if fv.mark > fv.z0 + fv.zone * 0.3 and fv.mark < fv.z0 + fv.zone * 0.7:
				break
			await get_tree().process_frame
		await _shot_now("p8_falta_forca", 0.0)
		if is_instance_valid(fv): fv.tap(Vector2.ZERO)
		await _shot_now("p9_falta_voo", 0.78)
		await _shot_now("p10_falta_resultado", 1.4)
	# 2) pula para os acréscimos: só a placa e o último lance aos 90+3
	ms.ht_done = true
	var tail: Array = ms.ev.slice(ms.i).filter(func(e): return int(e.m) >= 90 and not e.has("dec"))
	tail.append({"m": 93, "mt": "90+3", "dec": PlayerLogic.pick(Data.match_events.last_play) if not (Data.match_events.last_play[0] is String) else Data.match_events.last_play, "last": true})
	ms.ev = ms.ev.slice(0, ms.i) + tail
	ms.add2 = 4
	ms.comp = "copa"   # empate no mata-mata: depois do último lance vem a prorrogação
	_press(main, 2)
	await get_tree().create_timer(1.0).timeout
	await _wait_decision(main, 60.0)
	await _shot("p2_acrescimos_ultimo_lance")
	_press(main, 2)
	await _wait_line(main, "PRORROGAÇÃO", 40.0)
	await _shot_now("p3_prorrogacao_faixa", 0.5)
	await _wait_decision(main, 60.0)
	await _shot("p4_prorrogacao_lance")
	get_tree().quit()

func _buttons(main: Node) -> Array:
	var sc = main.current
	if sc == null or not ("action_box" in sc) or not is_instance_valid(sc.action_box): return []
	return sc.action_box.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)

func _press(main: Node, idx: int) -> void:
	var b := _buttons(main)
	if b.size() > 0: b[mini(idx, b.size() - 1)].pressed.emit()

func _wait_decision(main: Node, limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.25).timeout
		var bs := _buttons(main)
		if bs.size() >= 3: break
		if bs.size() == 1 and String(bs[0].text) == "CONTINUAR": bs[0].pressed.emit()
	await get_tree().create_timer(0.8).timeout

func _wait_line(main: Node, txt: String, limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.1).timeout
		var bs := _buttons(main)
		if bs.size() == 1 and String(bs[0].text) == "CONTINUAR": bs[0].pressed.emit()
		var ms: MatchEngine = GameManager.match_session
		if ms and ms.narr.size() > 0 and txt in String(ms.narr[ms.narr.size() - 1].t): return

func _shot_now(n: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

func _shot(n: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
