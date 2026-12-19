extends Node
## v22.3 (Fase 02): a finalização 3D INTERATIVA dentro de uma partida de verdade.
## Abre o jogo pela cena principal, cria uma carreira de teste, vai até uma partida e escolhe CHUTAR:
## a cena 3D abre ANTES do resultado, o gesto vai para o MatchEngine, o motor decide, a cena mostra,
## as estatísticas contam uma vez e a partida continua. Também: modo simplificado (toque no canto),
## TRAVE, 3D desligado e as novas opções nas Configurações.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/p3d_live_shots.tscn

const OUT := "user://shots_fase02"
var fails := 0
var main: Node
var ms: MatchEngine

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	var keep := SaveManager.settings.duplicate(true)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	SaveManager.settings.lance3d_ctrl = "deslizar"
	SaveManager.settings.lance3d_cine = true
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2230})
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
	var dec := ["Você recebe livre na meia-lua, de frente para o gol.", [["Chutar colocado no canto", "shot", "fin", 0.3], ["Tocar para o lado", "pass", "pas", 0.4], ["Segurar a bola", "hold", "dec", 0.6]]]
	var nd := 0
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			e.dec = dec
			e.erase("sp")
			e.erase("last")
			nd += 1
			if nd >= 8: break
	main.go("match")
	await _wait_decision(40.0)
	if main.modal_open: main.close_modal()
	var goals0 := int(ms.st.g)
	var resolved_goals := 0
	# 1) deslizar: a cena abre antes do resultado; o gesto decide o canto; o motor decide o gol
	ms.tb = 2.0
	var sc0 := int(ms.sc[0])
	_press(0)
	var lab: Control = await _wait_lab()
	_check(lab != null, "escolher CHUTAR abre a finalização 3D interativa")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		_check(ms.cur.has("dec") and int(ms.st.g) == goals0 and int(ms.sc[0]) == sc0, "a cena está esperando o gesto: o MatchEngine ainda NÃO resolveu (nada contado)")
		var tr := lab.get_node_or_null("TiposDeChute")
		_check(tr != null and tr.visible and tr.get_child_count() >= 2, "tipos de chute da situação na tela", str(tr.get_child_count() if tr else 0))
		if tr and tr.get_child_count() >= 2: lab.set_shot_type(String(lab.types[1]))
		await _shot("01_3d_esperando_o_gesto")
		var p0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 30)
		var p1: Vector2 = lab.screen_of(Vector3(-2.9, 1.6, 0.0))
		await _gesture(p0, p1, 0.24, true)
		await get_tree().create_timer(0.1).timeout
		_check(bool(lab.resolved) and String(lab.intent_sent.get("mode", "")) == "deslizar" and float(lab.intent_sent.get("dir", 0.0)) < 0.0, "o gesto virou intenção (canto esquerdo) e foi para o motor", str(lab.intent_sent.get("dir", "")))
		_check(String(lab.forced) == "GOL" and int(ms.st.g) == goals0 + 1 and int(ms.sc[0]) == sc0 + 1, "o MatchEngine decidiu GOL depois do gesto e contou uma vez")
		if String(lab.forced) == "GOL": resolved_goals += 1
		await _wait_stage(lab, "E", 8.0)
		await _shot("02_3d_gol_decidido_pelo_motor")
	await _wait_result(16.0)
	_check(Lance3D.last_result == "GOL" and main.overlay.get_node_or_null("GoalScene") == null, "a cena mostrou o GOL e não repetiu a cena 2D", Lance3D.last_result)
	await _shot("03_partida_resultado")
	_press_text("CONTINUAR")
	await _wait_decision(40.0)
	# 2) sem gol: o motor decide DEFESA / ERRO / TRAVE / IMPEDIMENTO e a cena mostra o mesmo
	ms.tb = -2.0
	if main.modal_open: main.close_modal()
	var g1 := int(ms.st.g)
	_press(0)
	lab = await _wait_lab()
	if lab:
		await _wait_stage(lab, "C", 8.0)
		var q0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 30)
		await _gesture(q0, lab.screen_of(Vector3(2.6, 0.5, 0.0)), 0.2, false)
		await _wait_stage(lab, "E", 10.0)
		var want := P3DMatchBridge.outcome_of(lab.res_out)
		if int(ms.st.g) > g1: resolved_goals += 1
		await _shot("04_3d_" + String(lab.result).to_lower())
		_check(String(lab.result) == want, "a cena mostra o que o motor decidiu (%s)" % want, String(lab.result))
	await _wait_result(16.0)
	_press_text("CONTINUAR")
	await _wait_decision(40.0)
	# 3) modo simplificado: tocar no canto
	SaveManager.settings.lance3d_ctrl = "toque"
	ms.tb = 0.0
	if main.modal_open: main.close_modal()
	var g2 := int(ms.st.g)
	_press(0)
	lab = await _wait_lab()
	if lab:
		await _wait_stage(lab, "C", 8.0)
		var cr := lab.get_node_or_null("Cantos")
		_check(cr != null and cr.visible, "modo simplificado: botões ESQUERDA / MEIO / DIREITA")
		await _shot("05_3d_modo_simplificado")
		var b: Button = cr.get_node("btn_canto_2") if cr else null
		if b: b.pressed.emit()
		await get_tree().create_timer(0.1).timeout
		_check(String(lab.intent_sent.get("mode", "")) == "toque" and float(lab.intent_sent.get("dir", 0.0)) > 0.0, "tocar em DIREITA chuta no canto direito")
		await _wait_stage(lab, "E", 10.0)
		if int(ms.st.g) > g2: resolved_goals += 1
	await _wait_result(16.0)
	_press_text("CONTINUAR")
	await _wait_decision(40.0)
	SaveManager.settings.lance3d_ctrl = "deslizar"
	# 4) TRAVE em 3D (resultado montado à mão só para a captura: o motor não é chamado aqui)
	var fake := {"fx": "chute", "t": "A bola explode na trave!", "post": true, "saved": false, "ok": false, "sp": "", "off": false}
	var job := {"r": {}}
	var run := func() -> void:
		job.r = await Lance3D.play_live(main.overlay, {"kind": "shot", "caption": "TESTE · TRAVE", "types": ["colocado"], "ctrl": "deslizar", "cine": true}, func(_it: Dictionary) -> Dictionary: return fake)
	run.call()
	lab = await _wait_lab()
	if lab:
		await _wait_stage(lab, "C", 8.0)
		lab.swipe(PackedVector2Array([lab.screen_of(lab.ball.position) + Vector2(0, 30), lab.screen_of(Vector3(3.4, 1.2, 0.0))]), 0.22)
		await _wait_stage(lab, "E", 10.0)
		await get_tree().create_timer(0.3).timeout
		await _shot("06_3d_trave")
		_check(String(lab.result) == "TRAVE" and bool(lab._post_hit), "TRAVE: a bola bate no poste e volta", "%s %s" % [lab.result, lab.result_detail])
	var tw := Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw < 15000: await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	# 5) 3D desligado: o lance volta ao minicampo
	SaveManager.settings.lance3d = false
	if main.modal_open: main.close_modal()
	var g3 := int(ms.st.g)
	_press(0)
	await get_tree().create_timer(1.0).timeout
	_check(main.overlay.get_node_or_null("Lance3D") == null, "3D desligado nas Configurações: o chute fica no minicampo")
	await _wait_result(16.0)
	if int(ms.st.g) > g3: resolved_goals += 1
	_press_text("CONTINUAR")
	await get_tree().create_timer(0.8).timeout
	SaveManager.settings.lance3d = true
	_check(int(ms.st.g) == goals0 + resolved_goals, "estatísticas: cada gol contado uma vez", "%d gols" % int(ms.st.g))
	_check(main.current_name == "match", "a partida continua depois dos lances")
	ms.tb = 0.0
	GameManager.match_session.simulate_rest()
	main.current._finish()
	await get_tree().create_timer(1.0).timeout
	_check(GameManager.today().done, "fim de jogo registrado na carreira", String(GameManager.today().get("res", "")))
	# a cena de vitória fica por cima da tela: espera ela sair (ou fecha) antes da captura
	var tv := Time.get_ticks_msec()
	while main.overlay.get_child_count() > 0 and Time.get_ticks_msec() - tv < 10000: await get_tree().process_frame
	for c in main.overlay.get_children(): c.queue_free()
	if main.modal_open: main.close_modal()
	main.go("settings")
	await get_tree().create_timer(0.8).timeout
	var sc: ScrollContainer = main.current.find_child("*", true, false) as ScrollContainer
	for n in main.current.find_children("*", "ScrollContainer", true, false):
		sc = n
		break
	if sc:
		var lbl: Control = null
		for c in main.current.find_children("*", "Button", true, false):
			if "Chute em 3D" in String((c as Button).text):
				lbl = c
				break
		if lbl: sc.scroll_vertical = int(lbl.global_position.y - sc.global_position.y + sc.scroll_vertical - 300)
	await _shot("07_configuracoes_3d")
	var found := 0
	for c in main.current.find_children("*", "Button", true, false):
		var t := String((c as Button).text)
		if "Chute em 3D" in t or "Cinemáticas do lance 3D" in t or "Efeitos do lance 3D" in t or "Qualidade do 3D" in t: found += 1
	_check(found == 4, "Configurações: controle, cinemáticas, efeitos e qualidade do 3D", str(found))
	SaveManager.settings = keep
	SaveManager.save_settings()
	print("FASE02: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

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

## Gesto de verdade (toque e arrasto). mouse=true usa o mouse (o jogo aceita os dois).
func _gesture(a: Vector2, b: Vector2, dur: float, mouse: bool) -> void:
	if mouse:
		var md := InputEventMouseButton.new()
		md.button_index = MOUSE_BUTTON_LEFT
		md.position = a
		md.pressed = true
		Input.parse_input_event(md)
	else:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = a
		ev.pressed = true
		Input.parse_input_event(ev)
	var steps := 8
	for i in steps:
		await get_tree().create_timer(dur / steps).timeout
		var pos := a.lerp(b, float(i + 1) / steps)
		if mouse:
			var mm := InputEventMouseMotion.new()
			mm.position = pos
			mm.button_mask = MOUSE_BUTTON_MASK_LEFT
			Input.parse_input_event(mm)
		else:
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.position = pos
			Input.parse_input_event(d)
	if mouse:
		var mu := InputEventMouseButton.new()
		mu.button_index = MOUSE_BUTTON_LEFT
		mu.position = b
		mu.pressed = false
		Input.parse_input_event(mu)
	else:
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
