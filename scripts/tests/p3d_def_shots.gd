extends Node
## v22.6 (Fase 04): a defesa em 3D.
## Parte 1 (galeria): a cena de defesa sozinha mostra cada resultado (desarme, carrinho,
## interceptação, bloqueio, disputa, pressão, marcação, afastar, falta, cobertura, cada defesa do
## goleiro com a reposição, gol sofrido e contra-ataque), lê os gestos e confere que o goleiro anda
## (sem teleporte).
## Parte 2 (partida de verdade): abre o jogo pela cena principal, cria uma carreira de teste, vai até
## uma partida e escolhe lances de DEFESA: a cena abre ANTES do resultado, o gesto (ou botão, ou
## nada) vira intenção, o MatchEngine decide, a cena mostra, o desarme/erro conta uma vez, a falta e
## o cartão são os do motor, a bola recuperada vira contra-ataque (Fases 03/02) e a partida continua.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/p3d_def_shots.tscn

const OUT := "user://shots_fase04"
const DEF_DEC := ["O atacante adversário arranca em velocidade na direção da sua área.",
	[["Dar o bote", "def", "mar", 0.5], ["Dar o carrinho", "def", "mar", 0.45], ["Antecipar o passe", "def", "dec", 0.5], ["Segurar a posição", "hold", "dec", 0.7]]]
var fails := 0
var main: Node
var ms: MatchEngine
var fps_lab := 0.0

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
	await _gallery()
	await _career()
	_check(int(SaveManager.SAVE_VERSION) == save_ver, "SAVE_VERSION igual (nada da cena 3D é gravado)")
	SaveManager.settings = keep
	SaveManager.save_settings()
	print("FASE04: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

# ------------------------------------------------------------------ parte 1: galeria

func _gallery() -> void:
	var lab: Control = (load("res://scenes/labs/pixel3d_defense_lab.tscn") as PackedScene).instantiate()
	lab.seed_value = 7
	add_child(lab)
	await get_tree().create_timer(0.5).timeout
	# gestos: o tipo sai do gesto (sem decidir nada)
	lab.play_match({"base": "bote", "block": "medio", "pos": "Zagueiro", "outcome": "DESARME"})
	await _wait_stage(lab, "C", 6.0)
	var t0 := Time.get_ticks_msec()
	while not bool(lab.in_window) and Time.get_ticks_msec() - t0 < 4000: await get_tree().process_frame
	_check(bool(lab.in_window), "anel do tempo do bote fica verde na distância certa", "%.2f m" % float(lab.carrier_dist()))
	await _shot("01_defesa_esperando_o_bote")
	var hs: Vector2 = lab.screen_of((lab.hero as Node3D).position)
	var cs: Vector2 = lab.screen_of((lab.foes[0] as Node3D).position)
	var ls: Vector2 = lab.screen_of(lab.lane_point())
	var g1: Dictionary = lab.read_gesture(PackedVector2Array([hs, hs.lerp(cs, 0.5), cs]), 0.25)
	_check(bool(g1.valid) and String(g1.type) == "bote", "deslizar até o atacante = BOTE", String(g1.get("type", g1.get("reason", ""))))
	var far := hs + (cs - hs).normalized() * 340.0
	var g2: Dictionary = lab.read_gesture(PackedVector2Array([hs, far]), 0.3)
	_check(bool(g2.valid) and String(g2.type) == "carrinho", "deslize longo = CARRINHO", String(g2.get("type", g2.get("reason", ""))))
	var g3: Dictionary = lab.read_gesture(PackedVector2Array([hs, ls]), 0.3)
	_check(bool(g3.valid) and String(g3.type) == "antecipar", "deslizar até a linha do passe = INTERCEPTAR", String(g3.get("type", g3.get("reason", ""))))
	var g4: Dictionary = lab.read_gesture(PackedVector2Array([hs]), 0.7)
	_check(bool(g4.valid) and String(g4.type) == "corpo", "segurar o dedo = NO CORPO", String(g4.get("type", g4.get("reason", ""))))
	var g5: Dictionary = lab.read_gesture(PackedVector2Array([hs]), 0.15)
	_check(not bool(g5.valid), "toque rápido não vale (anti-toque acidental)")
	var gp: Vector2 = lab.screen_of(Vector3((lab.hero as Node3D).position.x, 0, 3.0))
	var g6: Dictionary = lab.read_gesture(PackedVector2Array([hs, gp]), 0.3)
	_check(bool(g6.valid) and String(g6.type) == "bote", "zagueiro: ACOMPANHAR não está nos botões dele, o gesto vira o lance oferecido", String(g6.get("type", g6.get("reason", ""))))
	(lab.types as Array).append("acompanhar")
	var g7: Dictionary = lab.read_gesture(PackedVector2Array([hs, gp]), 0.3)
	(lab.types as Array).erase("acompanhar")
	_check(bool(g7.valid) and String(g7.type) == "acompanhar", "puxar para o próprio gol = ACOMPANHAR", String(g7.get("type", g7.get("reason", ""))))
	_check(float(g1.precision) >= float(P3DDefenseBridge.timing_precision(4.5)), "bote na distância certa é mais preciso que de longe")
	lab.skip()
	await _wait_stage(lab, "FIM", 6.0)
	# cada resultado (o motor decidiu: aqui o resultado vem pronto)
	var cases := [
		["DESARME", "bote", "", "", false, ["anim:bote", "anim:desequilibrio"]],
		["CARRINHO", "carrinho", "", "", false, ["anim:carrinho", "anim:queda", "anim:levanta"]],
		["INTERCEPTACAO", "antecipar", "", "", true, ["anim:intercepta"]],
		["BLOQUEIO", "bloqueio", "", "", false, ["anim:bloqueio"]],
		["DISPUTA", "corpo", "", "", false, ["anim:ombro", "anim:desequilibrio"]],
		["PRESSAO", "pressao", "", "", false, ["anim:desequilibrio"]],
		["MARCACAO", "acompanhar", "", "", false, ["anim:acompanha"]],
		["AFASTADO", "afastar", "", "", false, ["anim:afasta"]],
		["FALTA", "carrinho", "", "", false, ["anim:carrinho", "anim:queda"]],
		["COBERTURA", "bote", "", "", false, ["anim:cobertura"]],
		["GOLEIRO", "bote", "saida", "mao", false, ["goleiro:saida", "reposicao:mao"]],
		["GOLEIRO", "bote", "alta", "pe", false, ["goleiro:alta", "reposicao:pe"]],
		["GOLEIRO", "bote", "rasteira", "mao", false, ["goleiro:rasteira"]],
		["GOLEIRO", "bote", "mergulho", "pe", false, ["goleiro:mergulho"]],
		["GOLEIRO", "bote", "pes", "", false, ["goleiro:pes"]],
		["GOLEIRO", "bote", "espalmada", "", false, ["goleiro:espalmada"]],
		["GOL_SOFRIDO", "bote", "mergulho", "", false, ["goleiro:mergulho"]],
	]
	var n := 2
	for c in cases:
		var outc := String(c[0])
		var tp := String(c[1])
		lab.play_match({"base": tp, "block": ["alto", "medio", "baixo"][n % 3], "pos": "Zagueiro", "outcome": outc, "keeper": String(c[2]),
			"dist": String(c[3]), "chain": bool(c[4])})
		await _wait_stage(lab, "C", 6.0)
		var types: Array = lab.types
		lab.press_action(tp if tp in types else String(types[0]))
		var kmax := 0.0
		var kp: Vector3 = (lab.keeper as Node3D).position
		var mid_shot := false
		var t1 := Time.get_ticks_msec()
		var frames := 0
		while String(lab.stage) == "D" and Time.get_ticks_msec() - t1 < 12000:
			await get_tree().process_frame
			frames += 1
			var k: Vector3 = (lab.keeper as Node3D).position
			kmax = maxf(kmax, k.distance_to(kp))
			kp = k
			if not mid_shot and Time.get_ticks_msec() - t1 > (900 if outc in ["GOLEIRO", "GOL_SOFRIDO", "COBERTURA"] else 420):
				mid_shot = true
				await _shot("%02d_%s%s_lance" % [n, outc.to_lower(), ("_" + String(c[2])) if String(c[2]) != "" else ""])
				kp = (lab.keeper as Node3D).position     # a captura demora: não conta como passo do goleiro
		var dt := (Time.get_ticks_msec() - t1) / 1000.0
		if outc == "DESARME" and dt > 0.2: fps_lab = frames / dt
		await _wait_stage(lab, "E", 6.0)
		await _shot("%02d_%s%s_resultado" % [n, outc.to_lower(), ("_" + String(c[2])) if String(c[2]) != "" else ""])
		_check(String(lab.result) == outc, "%s: a cena mostra o resultado pedido" % outc, String(lab.result))
		var evs: Array = lab.events
		for want in c[5]:
			_check(String(want) in evs, "%s: animação %s" % [outc, String(want)])
		if outc in ["GOLEIRO", "GOL_SOFRIDO"]:
			_check(kmax < 0.45, "%s %s: o goleiro se move andando/correndo (sem teleporte)" % [outc, String(c[2])], "%.2f m/quadro" % kmax)
		if bool(c[4]): _check("contra-ataque" in evs and "CONTRA-ATAQUE" in String(lab._banner_sub.text), "bola recuperada: CONTRA-ATAQUE na tela")
		await _wait_stage(lab, "FIM", 6.0)
		n += 1
	print("  desempenho (xvfb, software): %.1f quadros/s na defesa 3D" % fps_lab)
	# animações reduzidas: tudo mais curto, mesmo resultado
	lab.play_match({"base": "bote", "outcome": "DESARME", "cine": false})
	var t2 := Time.get_ticks_msec()
	await _wait_stage(lab, "C", 6.0)
	lab.press_action("bote")
	await _wait_stage(lab, "FIM", 8.0)
	_check(String(lab.result) == "DESARME" and Time.get_ticks_msec() - t2 < 4500, "câmera simples / reduzido: lance curto", "%d ms" % (Time.get_ticks_msec() - t2))
	# PULAR
	lab.play_match({"base": "bote", "outcome": "GOLEIRO", "keeper": "mergulho", "dist": "mao"})
	await _wait_stage(lab, "C", 6.0)
	lab.press_action("bote")
	await get_tree().create_timer(0.2).timeout
	lab.skip()
	var t3 := Time.get_ticks_msec()
	await _wait_stage(lab, "FIM", 6.0)
	_check(String(lab.stage) == "FIM" and Time.get_ticks_msec() - t3 < 1500, "PULAR termina a defesa na hora", "%d ms" % (Time.get_ticks_msec() - t3))
	lab.queue_free()
	await get_tree().process_frame

# ------------------------------------------------------------------ parte 2: partida

func _career() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2260})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	GameManager.s.pos = "Volante"
	var keys0: Array = GameManager.s.keys()
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	GameManager.start_match()
	ms = GameManager.match_session
	ms.ev = ms.ev.filter(func(e): return not e.has("goal") and not e.get("opp_red", false))
	var nd := 0
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			e.dec = DEF_DEC
			e.erase("sp")
			e.erase("last")
			nd += 1
	main.go("match")
	await _wait_decision(40.0)
	if main.modal_open: main.close_modal()
	# 1) DEFESA por gesto: a cena abre antes do resultado; o gesto até o atacante vira intenção
	var tk0 := int(ms.st.tk)
	var er0 := int(ms.st.er)
	var lab: Control = await _open("def")
	_check(lab != null, "escolher um lance de DEFESA abre a defesa em 3D")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		_check(not bool(lab.resolved) and ms.cur.has("dec"), "a cena está esperando a ação: o MatchEngine ainda NÃO resolveu")
		var row := lab.get_node_or_null("Acoes")
		_check(row != null and row.get_child_count() >= 3, "botões de defesa da posição na tela (DESARME, CARRINHO, INTERCEPTAR...)", str(row.get_child_count() if row else 0))
		_check(lab.get_node_or_null("Acoes/btn_acao_bloqueio") == null, "volante não ganha botão de zagueiro (BLOQUEAR)")
		var t0 := Time.get_ticks_msec()
		while not bool(lab.in_window) and Time.get_ticks_msec() - t0 < 4000: await get_tree().process_frame
		await _shot("20_partida_defesa_esperando")
		await _gesture(lab.screen_of((lab.hero as Node3D).position), lab.screen_of((lab.foes[0] as Node3D).position), 0.2)
		await get_tree().create_timer(0.1).timeout
		_check(bool(lab.resolved) and String(lab.intent_sent.get("kind", "")) == "def", "o gesto virou intenção de defesa e foi para o motor", String(lab.intent_sent.get("type", "")))
		await get_tree().create_timer(0.45).timeout
		await _shot("21_partida_defesa_em_andamento")
		await _wait_stage(lab, "E", 12.0)
		await _shot("22_partida_defesa_" + String(lab.result).to_lower())
		_check(String(lab.result) == P3DDefenseBridge.outcome_of(lab.res_out), "a cena mostra o que o motor decidiu (%s)" % P3DDefenseBridge.outcome_of(lab.res_out), String(lab.result))
		var ok := bool(lab.res_out.get("ok", false))
		_check(int(ms.st.tk) - tk0 == (1 if ok else 0) and int(ms.st.er) - er0 == (0 if ok else 1), "desarme/erro contado uma vez na estatística que já existe (st.tk/st.er)")
		_check((lab.res_out.get("intent", {}) as Dictionary).get("mode", "") == "deslizar", "o motor recebeu a intenção do gesto (ajuste pequeno)", str(lab.res_out.get("intent", {})))
		await _after(lab)
	# 2) botão (modo simplificado)
	lab = await _open("def")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		var b: Button = lab.get_node_or_null("Acoes/btn_acao_antecipar")
		_check(b != null, "botão INTERCEPTAR na tela")
		if b: b.pressed.emit()
		await get_tree().create_timer(0.1).timeout
		_check(String(lab.intent_sent.get("type", "")) == "antecipar" and String(lab.intent_sent.get("mode", "")) == "toque", "o botão virou intenção simplificada (antecipar)")
		await _wait_stage(lab, "E", 12.0)
		await _shot("23_partida_interceptar_" + String(lab.result).to_lower())
		_check(String(lab.result) == P3DDefenseBridge.outcome_of(lab.res_out), "a cena mostra o que o motor decidiu (%s)" % String(lab.result))
		await _after(lab)
	# 3) sem ação: intenção neutra (a chance de sempre, nenhum ajuste)
	lab = await _open("def")
	if lab:
		await _wait_stage(lab, "E", 16.0)
		_check(bool(lab.intent_sent.get("neutral", false)) and not (lab.res_out as Dictionary).has("intent"), "sem ação o herói defende sozinho (intenção neutra, sem ajuste na chance)")
		_check(String(lab.result) == P3DDefenseBridge.outcome_of(lab.res_out), "a cena mostra o que o motor decidiu sem ação (%s)" % String(lab.result))
		await _after(lab)
	# 4) contra-ataque: bola recuperada vira o próximo lance (jogada/finalização das Fases 03 e 02)
	ms.tb = 2.0
	ms.chain_used = 0          # contra-ataques das defesas anteriores já gastaram o limite: zera para testar
	_refill(6)
	var tries := 0
	var counter_ok := false
	while tries < 10 and ms.chain_used < P3DPlayBridge.CHAIN_MAX and not counter_ok:
		tries += 1
		lab = await _open("def")
		if lab == null: break
		await _wait_stage(lab, "C", 8.0)
		var bb: Button = lab.get_node_or_null("Acoes/btn_acao_bote")
		if bb: bb.pressed.emit()
		await _wait_stage(lab, "E", 12.0)
		var df: Dictionary = (lab.res_out as Dictionary).get("defense", {})
		if bool(df.get("chain", false)):
			await get_tree().create_timer(0.3).timeout
			await _shot("24_contra_ataque")
			_check("CONTRA-ATAQUE" in String(lab._banner_sub.text), "contra-ataque anunciado na cena")
			await _after(lab)
			await _wait_decision(30.0)
			var pend: Dictionary = ms.pending if ms.pending is Dictionary else {}
			var texts: Array = []
			for e in (Data.match_events.special.counter as Array): texts.append(String(e[0]))
			_check(ms.cur.has("dec") and String(ms.cur.dec[0]) in texts and bool(ms.cur.get("chain", false)), "o próximo lance é o contra-ataque", String(pend.get("t", "")))
			var si := -1
			var opts: Array = pend.get("opts", [])
			for k in opts.size():
				if String(opts[k].kind) == "shot": si = k
			if si >= 0:
				_press(si)
				var l3: Control = await _wait_node("Lance3D", 10.0)
				_check(l3 != null, "o contra-ataque termina na finalização 3D (Fase 02)")
				if l3:
					await _wait_stage(l3, "C", 8.0)
					await _shot("25_contra_ataque_finalizacao")
					l3.skip()
				await _wait_result(16.0)
				_press_text("CONTINUAR")
				await get_tree().create_timer(0.6).timeout
			counter_ok = true
		else:
			await _after(lab)
	_check(counter_ok, "uma bola recuperada na cena virou contra-ataque", "%d tentativas" % tries)
	# 5) falta e cartão: o sistema disciplinar do motor (um amarelo conta uma vez)
	ms.tb = -2.0
	_refill(10)
	GameManager.s.traits = ["Temperamental"]
	GameManager.s.mor = 30.0
	var yc0 := int(ms.st.yc)
	var foul_seen := false
	tries = 0
	while tries < 12 and not foul_seen and not ms.out:
		tries += 1
		lab = await _open("def")
		if lab == null: break
		await _wait_stage(lab, "C", 8.0)
		var bc: Button = lab.get_node_or_null("Acoes/btn_acao_carrinho")
		if bc: bc.pressed.emit()
		await _wait_stage(lab, "E", 12.0)
		var fx := String((lab.res_out as Dictionary).get("fx", ""))
		if fx in ["amarelo", "vermelho"]:
			foul_seen = true
			await get_tree().create_timer(0.3).timeout
			await _shot("26_falta_" + fx)
			_check(String(lab.result) == "FALTA" and ("CARTÃO" in String(lab._banner_sub.text)), "falta com cartão do motor na cena", String(lab._banner_sub.text))
			_check(int(ms.st.yc) - yc0 == 1 or fx == "vermelho", "cartão contado uma vez (st.yc)", str(int(ms.st.yc) - yc0))
		elif String(lab.result) == "GOL_SOFRIDO":
			await _shot("27_gol_sofrido")
		await _after(lab)
	_check(foul_seen, "carrinho atrasado com risco: falta e cartão aparecem na cena", "%d tentativas" % tries)
	ms.tb = 0.0
	# 6) NENHUM: a defesa fica no minicampo
	if not ms.out:
		SaveManager.settings.lance3d_play = "nunca"
		_refill(3)
		if main.modal_open: main.close_modal()
		var pi := await _pick("def")
		_check(pi >= 0, "há um lance de defesa para testar o modo NENHUM")
		if pi >= 0:
			_press(pi)
			await get_tree().create_timer(1.0).timeout
			_check(main.overlay.get_node_or_null("Defesa3D") == null, "jogadas 3D desligadas: a defesa fica no minicampo")
			await _wait_result(16.0)
			_press_text("CONTINUAR")
			await get_tree().create_timer(0.8).timeout
		SaveManager.settings.lance3d_play = "sempre"
	_check(main.current_name == "match", "a partida continua depois das defesas")
	if ms.out:
		# expulso: a própria tela encerra a partida (o teste só espera)
		var tq := Time.get_ticks_msec()
		while GameManager.match_session != null and Time.get_ticks_msec() - tq < 30000:
			await get_tree().create_timer(0.3).timeout
			_press_text("CONTINUAR")
	if GameManager.match_session != null:
		GameManager.match_session.simulate_rest()
		main.current._finish()
	await get_tree().create_timer(1.0).timeout
	_check(GameManager.today().done, "fim de jogo registrado na carreira", String(GameManager.today().get("res", "")))
	var added: Array = []
	for k in GameManager.s.keys():
		if not k in keys0 and String(k) in ["defense", "def3d", "defesa3d"]: added.append(k)
	_check(added.is_empty(), "nenhum campo novo de defesa no save", str(added))
	var tv := Time.get_ticks_msec()
	while main.overlay.get_child_count() > 0 and Time.get_ticks_msec() - tv < 10000: await get_tree().process_frame
	for c in main.overlay.get_children(): c.queue_free()
	if main.modal_open: main.close_modal()

## Põe mais lances de defesa na fila da partida (o teste gasta muitos lances).
func _refill(n: int) -> void:
	for k in n: ms.ev.insert(mini(ms.i, ms.ev.size()), {"m": mini(int(ms.minute), 80), "dec": DEF_DEC})

func _open(kind: String) -> Control:
	var idx := await _pick(kind)
	if idx < 0: return null
	_press(idx)
	return await _wait_node("Defesa3D", 8.0)

## Vai até um lance com a opção do tipo pedido (os outros lances seguem com "segurar").
func _pick(kind: String) -> int:
	for round in 8:
		if main.modal_open: main.close_modal()
		await _wait_decision(20.0)
		var pend: Dictionary = ms.pending if ms.pending is Dictionary else {}
		if String(pend.get("kind", "")) != "decision":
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
		for n in ["Lance3D", "Jogada3D", "Defesa3D"]:
			var x: Node = main.overlay.get_node_or_null(n)
			if x: x.skip()
		await _wait_result(16.0)
		_press_text("CONTINUAR")
		await get_tree().create_timer(0.6).timeout
	return -1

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
	if main == null or not is_instance_valid(main.current) or main.current.get("action_box") == null or not is_instance_valid(main.current.action_box): return []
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
		var busy := false
		for n in ["Lance3D", "Jogada3D", "Defesa3D"]:
			if main.overlay.get_node_or_null(n) != null: busy = true
		if not busy and _buttons().any(func(b): return String(b.text) == "CONTINUAR"): break
	await get_tree().create_timer(0.4).timeout

func _shot(n: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
	print("  captura " + n)

func _check(ok: bool, what: String, extra: String = "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (" + extra + ")" if extra != "" else ""))
