extends Node
## v22.1: o lance 3D DENTRO do jogo. Abre o RUMO AO ESTRELATO pela cena principal, cria uma
## carreira de teste, vai até uma partida e escolhe CHUTAR: a finalização aparece em 3D com o
## resultado que o MatchEngine decidiu, as estatísticas contam e a partida continua.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/lance3d_shots.tscn

const OUT := "user://shots_lance3d"
var fails := 0
var main: Node

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	var had3 := SaveManager.settings.has("lance3d")
	SaveManager.settings.lance3d = true
	# v22.3: esta bateria testa o modo "só assistir" (o da v22.1: o motor decide antes e a cena mostra).
	# O modo interativo da Fase 02 (deslizar/tocar) tem a bateria própria: p3d_live_shots.
	var ctrl0: Variant = SaveManager.settings.get("lance3d_ctrl", null)
	SaveManager.settings.lance3d_ctrl = "assistir"
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_check(main.current_name == "menu", "o jogo original abre pela cena principal (menu)")
	await _shot("01_menu_principal")
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 221})
	main.enter_career()
	await get_tree().create_timer(1.5).timeout
	await _shot("02_inicio_da_carreira")
	main.go("calendar")
	await get_tree().create_timer(1.0).timeout
	await _shot("03_calendario")
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	GameManager.start_match()
	var ms: MatchEngine = GameManager.match_session
	# lances sem gol pronto no caminho; as duas primeiras decisões viram chances de chute
	ms.ev = ms.ev.filter(func(e): return not e.has("goal") and not e.get("opp_red", false))
	var shot_dec: Array = _shot_decision()
	_check(not shot_dec.is_empty(), "há uma decisão de chute no banco de lances")
	var nd := 0
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			e.dec = shot_dec
			e.erase("sp")
			nd += 1
			if nd >= 6: break
	main.go("match")
	await _wait_decision(40.0)
	if main.modal_open: main.close_modal()
	await _shot("04_partida_decisao")
	# 1) gol: o MatchEngine resolve com chance alta (só o teste mexe na chance)
	var g0 := int(ms.st.g)
	var sc0 := int(ms.sc[0])
	ms.tb = 2.0
	_press(_shot_idx(ms))
	var lab: Control = await _wait_lab()
	_check(lab != null, "escolher CHUTAR abre a finalização 3D por cima da partida")
	if lab:
		_check(String(lab.forced) == "GOL" and int(ms.st.g) == g0 + 1 and int(ms.sc[0]) == sc0 + 1, "o MatchEngine decidiu antes (gol já contado nas estatísticas e no placar)")
		await _wait_stage(lab, "B", 6.0)
		await _shot("05_3d_preparacao")
		await _wait_stage(lab, "C", 6.0)
		await _shot("06_3d_deslize_para_chutar")
		var p0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 30)
		var p1: Vector2 = lab.screen_of(Vector3(2.9, 1.7, 0.0))
		await _gesture(p0, p1, 0.24)
		await get_tree().create_timer(0.1).timeout
		_check(String(lab.stage) in ["D", "E", "F", "FIM"] and float(lab.shot.get("target", Vector3.ZERO).x) > 2.0, "o swipe com o dedo chuta no canto escolhido", str(lab.shot.get("target", "")))
		await _wait_stage(lab, "E", 6.0)
		await _shot("07_3d_gol")
		await _wait_stage(lab, "F", 6.0)
		await get_tree().create_timer(0.6).timeout
		await _shot("08_3d_comemoracao")
	await _wait_result(14.0)
	_check(main.overlay.get_node_or_null("Lance3D") == null and main.overlay.get_node_or_null("GoalScene") == null, "depois do lance 3D a partida volta (sem cena 2D repetida)")
	_check(Lance3D.last_result == "GOL", "a cena mostrou o gol decidido", Lance3D.last_result)
	await _shot("09_partida_resultado_do_lance")
	_press_text("CONTINUAR")
	await _wait_decision(40.0)
	# 2) sem gol: o goleiro defende ou a bola sai (decidido pelo MatchEngine)
	var g1 := int(ms.st.g)
	ms.tb = -2.0
	lab = null
	for attempt in 4:
		if main.modal_open: main.close_modal()
		g1 = int(ms.st.g)
		_press(_shot_idx(ms))
		lab = await _wait_lab()
		if lab: break
		# sorteou impedimento: o lance fica no minicampo (correto); tenta no próximo lance
		_check(main.overlay.get_node_or_null("Lance3D") == null, "lance sem cena 3D (impedimento) segue no minicampo")
		await _wait_result(14.0)
		_press_text("CONTINUAR")
		await _wait_decision(40.0)
	if lab:
		var want := String(lab.forced)
		# v22.3 (Fase 02): o motor também decide TRAVE (bola no poste, sem gol)
		_check(want in ["DEFESA", "ERRO", "TRAVE"] and int(ms.st.g) == g1, "chute sem gol: a cena recebe %s e o placar não muda" % want)
		await _wait_stage(lab, "E", 14.0)
		await _shot("10_3d_" + want.to_lower())
		lab.skip()
	await _wait_result(14.0)
	_check(Lance3D.last_result in ["DEFESA", "ERRO", "TRAVE"], "a cena terminou com o resultado decidido", Lance3D.last_result)
	await _shot("11_partida_continua")
	_check(_buttons().size() >= 1 and main.current_name == "match", "a partida continua depois do lance")
	# 3) desligado nas Configurações: volta o minicampo de antes
	SaveManager.settings.lance3d = false
	_check(not Lance3D.enabled(), "com a opção desligada o jogo usa o minicampo original")
	ms.tb = 0.0
	GameManager.match_session.simulate_rest()
	main.current._finish()
	await get_tree().create_timer(1.0).timeout
	_check(GameManager.today().done, "fim de jogo registrado na carreira", String(GameManager.today().get("res", "")))
	await _shot("12_fim_de_jogo")
	main.go("settings")
	await get_tree().create_timer(0.8).timeout
	await _shot("13_configuracoes")
	if had3: SaveManager.settings.lance3d = true
	else: SaveManager.settings.erase("lance3d")
	if ctrl0 == null: SaveManager.settings.erase("lance3d_ctrl")
	else: SaveManager.settings.lance3d_ctrl = ctrl0
	print("LANCE3D: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func _shot_decision() -> Array:
	var lp: Variant = Data.match_events.get("last_play", [])
	if lp is Array and lp.size() > 1 and lp[0] is String: return lp
	if lp is Array and lp.size() > 0 and lp[0] is Array: return lp[0]
	return []

func _shot_idx(ms: MatchEngine) -> int:
	var opts: Array = ms.cur.dec[1] if ms.cur.has("dec") else []
	for i in opts.size():
		if String(opts[i][1]) == "shot": return i
	return 0

func _wait_lab() -> Control:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		var n: Node = main.overlay.get_node_or_null("Lance3D")
		if n: return n
		await get_tree().process_frame
	return null

func _wait_stage(lab: Control, st: String, limit: float) -> void:
	var order := ["A", "B", "C", "D", "E", "F", "FIM"]
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and order.find(String(lab.stage)) < order.find(st) and (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().process_frame

func _gesture(a: Vector2, b: Vector2, dur: float) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = a
	ev.pressed = true
	Input.parse_input_event(ev)
	var steps := 8
	for i in steps:
		await get_tree().create_timer(dur / steps).timeout
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = a.lerp(b, float(i + 1) / steps)
		Input.parse_input_event(d)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = b
	up.pressed = false
	Input.parse_input_event(up)

func _buttons() -> Array:
	if not is_instance_valid(main.current) or main.current.get("action_box") == null or not is_instance_valid(main.current.action_box): return []
	return main.current.action_box.find_children("*", "Button", true, false)

func _press(idx: int) -> void:
	var b := _buttons()
	if b.size() > 0: b[mini(idx, b.size() - 1)].pressed.emit()

func _press_text(t: String) -> void:
	for b in _buttons():
		if String(b.text) == t:
			b.pressed.emit()
			return

func _wait_decision(limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.25).timeout
		var bs := _buttons()
		if bs.size() >= 3: break
		if bs.size() == 1 and String(bs[0].text) == "CONTINUAR": bs[0].pressed.emit()
	await get_tree().create_timer(0.8).timeout

func _wait_result(limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.2).timeout
		if main.overlay.get_node_or_null("Lance3D") == null and _buttons().any(func(b): return String(b.text) == "CONTINUAR"): break
	await get_tree().create_timer(0.4).timeout

func _shot(n: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
	print("  captura " + n)

func _check(ok: bool, what: String, extra: String = "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (" + extra + ")" if extra != "" else ""))
