extends Node
## v22.4 (Fase 03): a construção de jogadas em 3D dentro de uma partida de verdade.
## Abre o jogo pela cena principal, cria uma carreira de teste, vai até uma partida e escolhe PASSE
## e DRIBLE: a cena 3D abre ANTES do resultado, o gesto (ou o botão de contexto) vira intenção, o
## MatchEngine decide, a cena mostra, a assistência conta uma vez e a partida continua. A jogada
## armada leva para a finalização da Fase 02 (FINALIZAR). Também: modo NENHUM e Configurações.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/p3d_play_shots.tscn

const OUT := "user://shots_fase03"
var fails := 0
var main: Node
var ms: MatchEngine
var chances := 0
var finished_3d := false

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	var keep := SaveManager.settings.duplicate(true)
	var save_ver := int(SaveManager.SAVE_VERSION)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	SaveManager.settings.lance3d_ctrl = "deslizar"
	SaveManager.settings.lance3d_cine = true
	SaveManager.settings.lance3d_play = "sempre"
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2240})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	GameManager.start_match()
	ms = GameManager.match_session
	ms.ev = ms.ev.filter(func(e): return not e.has("goal") and not e.get("opp_red", false))
	var dec := ["Você domina no meio-campo com espaço para armar a jogada.", [["Tocar para o companheiro", "pass", "pas", 0.45], ["Partir para cima no drible", "dribble", "dri", 0.4], ["Segurar a bola", "hold", "dec", 0.6]]]
	var nd := 0
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			e.dec = dec
			e.erase("sp")
			e.erase("last")
			nd += 1
			if nd >= 20: break
	main.go("match")
	await _wait_decision(40.0)
	if main.modal_open: main.close_modal()
	var a0 := int(ms.st.a)
	var assists := 0
	# 1) PASSE por gesto: a cena abre antes do resultado; o gesto até o companheiro vira intenção
	var lab: Control = await _open("pass")
	_check(lab != null, "escolher PASSE abre a construção de jogada em 3D")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		_check(not bool(lab.resolved) and ms.cur.has("dec"), "a cena está esperando a ação: o MatchEngine ainda NÃO resolveu")
		var row := lab.get_node_or_null("Acoes")
		_check(row != null and row.get_child_count() >= 3, "botões de contexto na tela (PASSE, PASSE LONGO, EM PROFUNDIDADE...)", str(row.get_child_count() if row else 0))
		await get_tree().create_timer(0.6).timeout
		await _shot("01_jogada_esperando_a_acao")
		var p0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 20)
		var p1: Vector2 = lab.screen_of((lab.mates[0] as Node3D).position)
		await _gesture(p0, p1, 0.3)
		await get_tree().create_timer(0.1).timeout
		_check(bool(lab.resolved) and String(lab.intent_sent.get("kind", "")) == "pass", "o gesto virou intenção de passe e foi para o motor", str(lab.intent_sent.get("type", "")))
		await get_tree().create_timer(0.5).timeout
		await _shot("02_passe_em_andamento")
		await _wait_stage(lab, "E", 10.0)
		await _shot("03_passe_" + String(lab.result).to_lower())
		_check(String(lab.result) == P3DPlayBridge.outcome_of(lab.res_out), "a cena mostra o que o motor decidiu (%s)" % P3DPlayBridge.outcome_of(lab.res_out), String(lab.result))
		if String(lab.result) == "ASSISTENCIA": assists += 1
		if String(lab.result) == "CHANCE" and not finished_3d: await _finalize(lab)
		else: await _after(lab)
	# 2) DRIBLE por botão (modo simplificado): PROTEGER BOLA / CORTE / FINTA
	lab = await _open("dribble")
	_check(lab != null, "escolher DRIBLE abre a construção de jogada em 3D")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		await get_tree().create_timer(0.4).timeout
		await _shot("04_drible_botoes")
		var tp := "proteger" if "proteger" in (lab.types as Array) else String((lab.types as Array)[0])
		var b: Button = lab.get_node_or_null("Acoes/btn_acao_" + tp)
		_check(b != null, "botão de drible na tela", tp)
		if b: b.pressed.emit()
		await get_tree().create_timer(0.1).timeout
		_check(String(lab.intent_sent.get("type", "")) == tp, "o botão virou intenção simplificada (%s)" % tp)
		await _wait_stage(lab, "E", 10.0)
		await _shot("05_drible_" + String(lab.result).to_lower())
		_check(String(lab.result) == P3DPlayBridge.outcome_of(lab.res_out), "a cena mostra o que o motor decidiu (%s)" % P3DPlayBridge.outcome_of(lab.res_out), String(lab.result))
		if String(lab.result) == "ASSISTENCIA": assists += 1
		if String(lab.result) == "CHANCE" and not finished_3d: await _finalize(lab)
		else: await _after(lab)
	# 3) jogada armada: passes até o motor armar a chance; FINALIZAR abre a finalização da Fase 02
	ms.tb = 2.0
	var tries := 0
	while not finished_3d and tries < 9 and ms.chain_used < P3DPlayBridge.CHAIN_MAX:
		tries += 1
		lab = await _open("pass")
		if lab == null: break
		await _wait_stage(lab, "C", 8.0)
		var bb: Button = lab.get_node_or_null("Acoes/btn_acao_curto")
		if bb: bb.pressed.emit()
		await _wait_stage(lab, "E", 10.0)
		if String(lab.result) == "ASSISTENCIA": assists += 1
		if String(lab.result) == "CHANCE": await _finalize(lab)
		else:
			await _after(lab)
	_check(finished_3d, "o motor armou uma chance e a jogada terminou na finalização 3D", "%d tentativas" % tries)
	ms.tb = 0.0
	_check(int(ms.st.a) == a0 + assists, "assistências na estatística que já existe (st.a), uma vez cada", "%d" % (int(ms.st.a) - a0))
	# 4) NENHUM: passe e drible ficam no minicampo
	SaveManager.settings.lance3d_play = "nunca"
	if main.modal_open: main.close_modal()
	var pi := await _pick("pass")
	_check(pi >= 0, "há um lance de passe para testar o modo NENHUM")
	if pi >= 0:
		_press(pi)
		await get_tree().create_timer(1.0).timeout
		_check(main.overlay.get_node_or_null("Jogada3D") == null, "passes e dribles em 3D desligados: o lance fica no minicampo")
		await _wait_result(16.0)
		_press_text("CONTINUAR")
		await get_tree().create_timer(0.8).timeout
	SaveManager.settings.lance3d_play = "sempre"
	_check(main.current_name == "match", "a partida continua depois das jogadas")
	GameManager.match_session.simulate_rest()
	main.current._finish()
	await get_tree().create_timer(1.0).timeout
	_check(GameManager.today().done, "fim de jogo registrado na carreira", String(GameManager.today().get("res", "")))
	var tv := Time.get_ticks_msec()
	while main.overlay.get_child_count() > 0 and Time.get_ticks_msec() - tv < 10000: await get_tree().process_frame
	for c in main.overlay.get_children(): c.queue_free()
	if main.modal_open: main.close_modal()
	main.go("settings")
	await get_tree().create_timer(0.8).timeout
	var sc: ScrollContainer = null
	for n in main.current.find_children("*", "ScrollContainer", true, false):
		sc = n
		break
	var chip: Button = null
	for c in main.current.find_children("*", "Button", true, false):
		if "Passes e dribles em 3D" in String((c as Button).text):
			chip = c
			break
	if sc and chip: sc.scroll_vertical = int(chip.global_position.y - sc.global_position.y + sc.scroll_vertical - 300)
	await _shot("09_configuracoes_jogadas_3d")
	_check(chip != null, "Configurações: passes e dribles em 3D (só os importantes / todos / nenhum)", String(chip.text) if chip else "")
	_check(int(SaveManager.SAVE_VERSION) == save_ver, "SAVE_VERSION igual (nada da cena 3D é gravado)")
	SaveManager.settings = keep
	SaveManager.save_settings()
	print("FASE03: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func _open(kind: String) -> Control:
	var idx := await _pick(kind)
	if idx < 0: return null
	_press(idx)
	return await _wait_node("Jogada3D", 8.0)

## Vai até um lance com a opção do tipo pedido (os outros lances seguem com "segurar").
func _pick(kind: String) -> int:
	for round in 8:
		if main.modal_open: main.close_modal()
		await _wait_decision(20.0)
		var pend: Dictionary = ms.pending if ms.pending is Dictionary else {}
		if String(pend.get("kind", "")) != "decision":
			print("  (lance sem decisão: %s, minuto %s)" % [String(pend.get("kind", "")), str(ms.minute)])
			if String(pend.get("kind", "")) == "" or ms.minute >= 90: return -1
			_press(0)
			await get_tree().create_timer(1.0).timeout
			_press_text("CONTINUAR")
			continue
		var opts: Array = pend.get("opts", [])
		var other := -1
		for k in opts.size():
			if String(opts[k].kind) == kind and not opts[k].get("special", false): return k
			if String(opts[k].kind) == "hold": other = k
		_press(other if other >= 0 else opts.size() - 1)
		await get_tree().create_timer(0.5).timeout
		for n in ["Lance3D", "Jogada3D"]:
			var x: Node = main.overlay.get_node_or_null(n)
			if x: x.skip()
		await _wait_result(16.0)
		_press_text("CONTINUAR")
		await get_tree().create_timer(0.6).timeout
	return -1

## Depois da jogada: espera a cena sair e segue a partida.
func _after(lab: Control) -> void:
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and String(lab.stage) != "FIM" and Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	await _wait_result(16.0)
	_press_text("CONTINUAR")
	await get_tree().create_timer(0.6).timeout

func _wait_node(n: String, limit: float) -> Control:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		var x: Node = main.overlay.get_node_or_null(n)
		if x and (x as CanvasItem).visible: return x
		await get_tree().process_frame
	return null

func _wait_stage(lab: Control, st: String, limit: float) -> void:
	var order := ["A", "B", "C", "D", "E", "F", "FIM"]
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and order.find(String(lab.stage)) < order.find(st) and (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().process_frame

func _finalize(lab: Control) -> void:
	chances += 1
	var fb: Button = lab.get_node_or_null("btn_finalizar")
	_check(fb != null and fb.visible, "jogada armada: o botão FINALIZAR aparece")
	await _shot("06_jogada_armada_finalizar")
	if fb: fb.pressed.emit()
	var l3: Control = await _wait_node("Lance3D", 12.0)
	_check(l3 != null, "FINALIZAR leva direto para a finalização 3D (Fase 02)")
	if l3:
		await _wait_stage(l3, "C", 8.0)
		await _shot("07_finalizacao_fase02")
		var g0 := int(ms.st.g)
		await _gesture(l3.screen_of(l3.ball.position) + Vector2(0, 30), l3.screen_of(Vector3(-2.9, 1.4, 0.0)), 0.24)
		await _wait_stage(l3, "E", 10.0)
		await _shot("08_finalizacao_" + String(l3.result).to_lower())
		_check(String(l3.result) == P3DMatchBridge.outcome_of(l3.res_out), "a finalização mostra o que o motor decidiu (%s)" % String(l3.result))
		_check(int(ms.st.g) - g0 == (1 if String(l3.result) == "GOL" else 0), "o gol da jogada armada conta uma vez")
		finished_3d = true
	await _wait_result(16.0)
	_press_text("CONTINUAR")
	await _wait_decision(40.0)

## Gesto de verdade (toque e arrasto na tela).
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
		if main.overlay.get_node_or_null("Lance3D") == null and main.overlay.get_node_or_null("Jogada3D") == null and _buttons().any(func(b): return String(b.text) == "CONTINUAR"): break
	await get_tree().create_timer(0.4).timeout

func _shot(n: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
	print("  captura " + n)

func _check(ok: bool, what: String, extra: String = "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (" + extra + ")" if extra != "" else ""))
