extends Control
## v25.5: coerência entre placar e lances guardados. Simula várias partidas numa carreira de teste
## (slot 3, restaurado no fim) e confere: gols "nossos" nos melhores momentos <= gols marcados,
## gols sofridos nos melhores momentos <= gols sofridos, e narração de gol bate com o placar.
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	if not c or OS.get_cmdline_user_args().has("verbose"):
		print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

## v25.6: retrato aos 75' e intervalo com o placar certo; gols com contexto; sem frase repetida.
func _scan_narration(m: MatchEngine, st: Dictionary) -> void:
	var a := 0
	var b := 0
	var seen := {}
	var last_m := 0
	var side_goals := [0, 0]
	var saves: Array = []
	for it in m.narr:
		if String(it.get("fx", "")) == "prorrogacao": last_m = 90   # prorrogação: o relógio volta ao 91' (depois do 90+X')
		if int(it.get("m", 0)) < last_m:
			st.order += 1
			print("    fora de ordem: %s' depois do %d': %s" % [MatchEngine.mlabel(it), last_m, String(it.t).left(90)])
		last_m = maxi(last_m, int(it.get("m", 0)))
		var t := String(it.t)
		if it.has("goal"):
			if int(it.goal) == 0: a += 1
			else: b += 1
			st.goals += 1
			if _has_ctx(m, t): st.ctx += 1
			var body := t.get_slice(". Placar", 0)
			side_goals[int(it.goal)] += 1
			# sem repetir enquanto houver frase nova (a lista mais curta tem 4; depois disso pode recomeçar)
			if seen.has(body) and side_goals[int(it.goal)] <= 4:
				st.rep += 1
				print("    repetida: %s" % body.left(100))
			seen[body] = true
		if bool(it.get("player", false)):   # lances do atleta: gol/assistência nossos ou gol sofrido
			var pg := String(it.get("fx", "")) in ["gol", "assist"] or "adversário marca" in t
			if String(it.get("fx", "")) in ["gol", "assist"]: a += 1
			elif "adversário marca" in t: b += 1
			if pg:   # v25.7: gol de lance do atleta também diz o que significa
				st.pgoals = int(st.get("pgoals", 0)) + 1
				if _has_ctx(m, t): st.pctx = int(st.get("pctx", 0)) + 1
				else: print("    gol do lance sem contexto: %s" % t.left(100))
		if bool(it.get("status", false)):
			st.status_n += 1
			if ("%d x %d" % [a, b]) in t: st.status_ok += 1
		if t.begins_with("Fim do primeiro tempo"):
			st.ht_n += 1
			if ("%d x %d" % [a, b]) in t: st.ht_ok += 1
		# v25.9: apito final diz o resultado certo; falas não contradizem clima nem minuto
		if t.begins_with("Fim de jogo.") or t.begins_with("Fim da prorrogação."):
			st.fin_n = int(st.get("fin_n", 0)) + 1
			var k := MatchEngine.final_key(int(m.sc[0]), int(m.sc[1]), bool(m._trailed[0]), bool(m._trailed[1]), m.et and m.comp in MatchEngine.KNOCKOUT)
			var good := false
			for f in MatchEngine.FINAL_TXT[k]:
				if t.ends_with(String(f).format({"t": m._us(), "o": m.opp})): good = true
			if good: st.fin_ok = int(st.get("fin_ok", 0)) + 1
			else: print("    apito final errado (%s): %s" % [k, t.left(120)])
		if ("Chuva começa" in t and not (m.weather in ["chuva", "nublado"])) or ("gramado está pesado" in t and m.weather != "chuva") \
				or ("falta de tempo" in t and int(it.get("m", 0)) < 75) or ("Mosaico gigante" in t and int(it.get("m", 0)) > 15) \
				or ("último minuto" in t and int(it.get("m", 0)) < 85):
			st.wx_bad = int(st.get("wx_bad", 0)) + 1
			print("    fala fora de hora/clima (%s, %s'): %s" % [m.weather, MatchEngine.mlabel(it), t.left(90)])
		if bool(it.get("player", false)):
			for f in KeeperSys.save_lines(m.gk):
				if String(f) in t:
					saves.append(String(f))
	# v25.9: defesas do goleiro não repetem a frase enquanto houver outra
	var sl := KeeperSys.save_lines(m.gk).size()
	for k in mini(saves.size(), sl):
		if saves.slice(0, k).has(saves[k]):
			st.save_rep = int(st.get("save_rep", 0)) + 1
			print("    defesa repetida: %s" % saves[k])
	st.saves = int(st.get("saves", 0)) + saves.size()
	# e direto no motor: 4 defesas seguidas = 4 frases diferentes (não depende de haver defesa no jogo)
	m._txt_used.erase("save")
	var four := {}
	for _k in sl: four[m._save_txt()] = true
	if four.size() != sl: st.save_rep = int(st.get("save_rep", 0)) + 1
	st.save_unit = int(st.get("save_unit", 0)) + 1

## v25.7: o texto traz alguma frase de contexto de gol (abre, empata, vira...)?
func _has_ctx(m: MatchEngine, t: String) -> bool:
	for k in MatchEngine.GOAL_CTX:
		for f in MatchEngine.GOAL_CTX[k]:
			if String(f).format({"t": m._us(), "o": m.opp}) in t: return true
	return false

func _narration_checks(st: Dictionary) -> void:
	_check(int(st.get("pgoals", 0)) > 0 and int(st.get("pctx", 0)) == int(st.get("pgoals", 0)), "todo gol de lance do atleta (feito ou sofrido) vem com o momento do jogo", "%d gols, %d com contexto" % [int(st.get("pgoals", 0)), int(st.get("pctx", 0))])
	_check(st.status_n > 0 and st.status_ok == st.status_n, "retrato dos 75 minutos mostra o placar daquele momento", "%d/%d" % [st.status_ok, st.status_n])
	_check(st.ht_n > 0 and st.ht_ok == st.ht_n, "fim do primeiro tempo mostra o placar", "%d/%d" % [st.ht_ok, st.ht_n])
	_check(st.goals > 0 and st.ctx >= st.goals, "todo gol simulado vem com o momento do jogo", "%d gols, %d frases de contexto" % [st.goals, st.ctx])
	_check(st.order == 0, "narração em ordem cronológica (nenhuma linha volta no tempo)", str(st.order))
	_check(st.rep == 0, "nenhuma narração de gol se repete dentro da mesma partida", str(st.rep))
	# v25.6/25.7: frases do fim de jogo escolhidas pelo placar
	_check(GoalScene.victory_quote(4, 0) != GoalScene.victory_quote(2, 1) and GoalScene.victory_quote(1, 0) != GoalScene.victory_quote(3, 2), "frase da vitória muda com o placar")
	_check(GoalScene.defeat_quote(0, 4) != GoalScene.defeat_quote(1, 2) and GoalScene.defeat_quote(0, 1) != GoalScene.defeat_quote(1, 2), "frase da derrota muda com o placar")
	_check(GoalScene.draw_quote(0, 0) != GoalScene.draw_quote(1, 1), "frase do empate muda com o placar")
	_check(not ("pontos" in GoalScene.victory_quote(2, 1, false) or "pontos" in GoalScene.victory_quote(1, 1, false, true) or "pontos" in GoalScene.victory_quote(3, 2, false)), "mata-mata e pênaltis: a vitória não fala em pontos")
	_check("pênaltis" in GoalScene.defeat_quote(1, 1, true), "derrota nos pênaltis tem frase própria")
	_check(MatchEngine.goal_context(0, 2, 1, false, 100, true) == ["frente_us"] and MatchEngine.goal_context(0, 2, 1, false, 117, true) == ["frente_us", "fim"] and MatchEngine.goal_context(0, 2, 1, false, 93) == ["frente_us", "fim"], "prorrogação: \"minutos finais\" só no fim dela; acréscimo do 2º tempo conta como fim")
	var C := MatchEngine
	_check(int(st.get("fin_n", 0)) > 0 and st.get("fin_ok", 0) == st.get("fin_n", 0), "apito final diz o resultado certo (vitória, empate, derrota, virada, goleada)", "%d/%d" % [int(st.get("fin_ok", 0)), int(st.get("fin_n", 0))])
	_check(int(st.get("wx_bad", 0)) == 0, "nenhuma fala contradiz o clima ou o minuto do jogo (nem \"último minuto\" no meio do jogo)", str(st.get("wx_bad", 0)))
	_check(int(st.get("save_unit", 0)) > 0 and int(st.get("save_rep", 0)) == 0, "defesas do goleiro variam a frase dentro da partida", "%d defesas, %d repetidas" % [int(st.get("saves", 0)), int(st.get("save_rep", 0))])
	_check(C.final_key(2, 0, false, false) == "vitoria" and C.final_key(2, 1, true, false) == "virada" and C.final_key(4, 1, true, false) == "goleada", "resultado do apito: vitória, virada, goleada")
	_check(C.final_key(0, 1, false, false) == "derrota" and C.final_key(1, 2, false, true) == "virada_contra" and C.final_key(0, 3, false, false) == "goleada_contra", "resultado do apito: derrota, virada sofrida, goleada sofrida")
	_check(C.final_key(1, 1, true, true) == "empate" and C.final_key(1, 1, false, false, true) == "penaltis", "empate na liga; empate no mata-mata após prorrogação = pênaltis")
	var catch_bad := 0
	for k in KeeperSys.SAVE_TXT:
		for f in KeeperSys.SAVE_TXT[k]:
			if String(f).contains("fica com a bola") or String(f).contains("encaixa") or String(f).contains("escanteio"): catch_bad += 1
	_check(catch_bad == 0, "frase de defesa não diz que o goleiro ficou com a bola (pode haver rebote)", str(catch_bad))
	_check(KeeperSys.save_text({"ref": 80, "pos": 50, "mer": 50, "sai": 50}) == "O goleiro reage rápido e espalma!" and KeeperSys.save_lines({}).size() >= 4, "frase clássica de defesa mantida; goleiro sem dados tem frases")
	var fr: Array = Data.match_events.get("flavor_rules", [])
	_check(not C.flavor_fits("Chuva começa a cair no gramado.", fr, "sol", true) and C.flavor_fits("Chuva começa a cair no gramado.", fr, "chuva", true), "chuva começando só em dia de chuva ou nublado")
	_check(not C.flavor_fits("O narrador lembra que você era gandula neste estádio quando criança.", fr, "sol", false), "lembrança de gandula só no estádio de casa")
	var M := {"t": "x", "me": true}
	_check(not C.line_fits(M, true, false, false, 30, [0, 0]) and C.line_fits({"t": "x"}, true, false, false, 30, [0, 0]), "expulso: some a fala sobre o atleta, o resto continua")
	_check(not C.line_fits(M, false, true, false, 20, [0, 0]) and C.line_fits(M, false, true, false, 60, [0, 0]), "no banco: fala sobre o atleta só depois que ele entra")
	_check(not C.line_fits(M, false, false, true, 80, [0, 0]) and C.line_fits(M, false, false, true, 60, [0, 0]), "substituído: nada de fala sobre o atleta depois da saída")
	_check(not C.line_fits({"t": "olé", "lead": true}, false, false, false, 60, [0, 1]) and C.line_fits({"t": "olé", "lead": true}, false, false, false, 60, [2, 1]), "\"olé\" da torcida só com o time vencendo")
	_check(C.goal_context(0, 1, 0, false, 10) == ["abre_us"], "1 x 0 = abre o placar")
	_check(C.goal_context(0, 1, 1, true, 30) == ["empata_us"], "1 x 1 = empate")
	_check(C.goal_context(0, 2, 1, true, 60) == ["vira_us"], "estava atrás e passou à frente = virada")
	_check(C.goal_context(0, 2, 1, false, 60) == ["frente_us"], "desempate sem ter estado atrás não é virada")
	_check(C.goal_context(0, 3, 0, false, 88) == ["goleada_us", "fim"], "3 x 0 no fim = goleada e minutos finais")
	_check(C.goal_context(1, 0, 2, false, 50) == ["amplia_op"], "0 x 2 do adversário = amplia")
	_check(C.goal_context(1, 2, 1, false, 70) == ["desconta_op"], "adversário perdendo e marcando = desconta")

## v26.0: intervalo "Poupar energia" vale no jogo, etiqueta com o bônus tático, ritmo do "segurar",
## frases variadas do resultado do lance (sem contradizer a cena 3D, que lê "goleiro" no texto).
func _v26_engine_checks(m: MatchEngine) -> void:
	var f0 := m.fol
	var tb0 := m.tb
	m.fol = 40.0
	m.halftime(1)
	var f_tat := m.fol
	m.halftime(2)
	_check(is_equal_approx(f_tat, 40.0) and is_equal_approx(m.fol, 40.0 + MatchEngine.HT_REST_FOL), "intervalo: \"Poupar energia\" recupera fôlego para o 2º tempo; as outras opções não", "%.0f -> %.0f" % [f_tat, m.fol])
	m.fol = f0
	m.tb = 0.1
	_check(is_equal_approx(m.shown_prob(0.5), 0.6) and is_equal_approx(m.shown_prob(0.95), 0.97) and is_equal_approx(m.shown_prob(-1.0), 0.03), "chance mostrada inclui o bônus tático, com os mesmos limites do sorteio")
	m.tb = tb0
	m.ht_done = false
	var C := MatchEngine
	_check(C.next_rhythm(1, true, "hold") == 1 and C.next_rhythm(1, true, "pass") == 2 and C.next_rhythm(3, true, "shot") == 3, "segurar a bola não esquenta o ritmo; acerto arriscado esquenta (até 3)")
	_check(C.next_rhythm(2, false, "hold") == -1 and C.next_rhythm(-2, false, "shot") == -2, "erro esfria o ritmo (até -2), inclusive no segurar")
	var rt: Dictionary = Data.match_events.get("result_txt", {})
	var legacy := {"shot_wide": "A bola sai, por pouco.", "shot_post": "A bola explode na trave!", "header_over": "A cabeçada sai por cima do gol.",
		"dribble_lost": "Você perde a bola no drible.", "dribble_ok": "Você passa pelo marcador e cria perigo.", "pass_bad": "O passe sai errado e o adversário recupera.",
		"pass_ok": "Bom passe, o time mantém a pressão.", "def_ok": "Você corta a jogada com precisão.", "def_fail_saved": "Você falha, mas o time se recupera a tempo.",
		"hold_ok": "Decisão segura, o time respira.", "hold_lost": "A posse é perdida, mas sem perigo.", "offside_shot": "Você sai na cara do gol, mas a bandeira sobe: impedimento."}
	var bad := 0
	for k in legacy:
		var pool: Array = rt.get(k, [])
		if pool.size() < 4 or String(pool[0]) != String(legacy[k]): bad += 1
	_check(bad == 0, "frases do resultado do lance: 4+ variações por tipo, a primeira é a antiga", str(bad))
	var gk_bad := 0
	for k in ["shot_wide", "shot_post", "header_over", "offside_shot"]:
		for f in rt.get(k, []):
			if "goleiro" in String(f).to_lower(): gk_bad += 1
	for k in KeeperSys.SAVE_TXT:
		for f in KeeperSys.SAVE_TXT[k]:
			if not ("goleiro" in String(f).to_lower()): gk_bad += 1
	_check(gk_bad == 0, "chute para fora nunca cita o goleiro e toda defesa cita (a cena 3D lê isso)", str(gk_bad))
	var seen := {}
	for _k in 4: seen[m._res_txt("shot_wide", "x")] = true
	_check(seen.size() == 4 and m._res_txt("nao_existe", "reserva") == "reserva", "4 chutes para fora seguidos = 4 frases; tipo sem lista usa o texto antigo")

func _ready() -> void:
	print("== COERÊNCIA PLACAR x LANCES (v25.5) ==")
	await get_tree().process_frame
	var keep: Dictionary = {}
	for suf in ["", ".bak", ".tmp"]:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): keep[p] = FileAccess.get_file_as_bytes(p)
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 91, "nome": "Teste Placar", "apelido": "Placar"})
	var played := 0
	var narr_stats := {"status_ok": 0, "status_n": 0, "ht_ok": 0, "ht_n": 0, "ctx": 0, "goals": 0, "rep": 0, "order": 0}
	var guard := 0
	while played < 60 and guard < 2000:
		guard += 1
		var s: Dictionary = GameManager.s
		s.en = 100; s.inj_days = 0; s.susp = 0
		if GameManager.today().t == "PARTIDA" and not GameManager.today().done:
			var m: MatchEngine = GameManager.start_match()
			if m == null:
				GameManager.auto_day(); continue
			if played == 0: _v26_engine_checks(m)
			m.simulate_rest()
			var goal_lines := [0, 0]
			for it in m.narr:
				if it.has("goal"): goal_lines[int(it.goal)] += 1
			_scan_narration(m, narr_stats)
			if OS.get_cmdline_user_args().has("dump") and played < 3:   # leitura da narração completa
				for it in m.narr: print("    %s' %s" % [MatchEngine.mlabel(it), it.t])
			var sm := GameManager.finish_match()
			var hs := 0
			var hc := 0
			for h in sm.highlights:
				if bool(h.get("conceded", false)): hc += 1
				elif bool(h.get("scored", false)): hs += 1
			var tag := "jogo %d: %d x %d, lances gol %d / sofrido %d" % [played + 1, sm.sc[0], sm.sc[1], hs, hc]
			_check(hs <= int(sm.sc[0]), "melhores momentos não mostram mais gols nossos que o placar", tag)
			_check(hc <= int(sm.sc[1]), "melhores momentos não mostram mais gols sofridos que o placar", tag)
			_check(goal_lines[0] <= int(sm.sc[0]) and goal_lines[1] <= int(sm.sc[1]), "narração de gol não passa do placar", tag + " narr %s" % str(goal_lines))
			played += 1
		GameManager.auto_day()
	_check(played >= 20, "partidas simuladas", str(played))
	_narration_checks(narr_stats)
	SaveManager.delete_slot(3)
	for p in keep:
		var f := FileAccess.open(String(p), FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	print("RESULTADO: %d OK, %d FALHAS" % [ok, fail])
	get_tree().quit(0 if fail == 0 else 1)
