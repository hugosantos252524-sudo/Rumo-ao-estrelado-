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
	_check(C.goal_context(0, 1, 0, false, 10) == ["abre_us"], "1 x 0 = abre o placar")
	_check(C.goal_context(0, 1, 1, true, 30) == ["empata_us"], "1 x 1 = empate")
	_check(C.goal_context(0, 2, 1, true, 60) == ["vira_us"], "estava atrás e passou à frente = virada")
	_check(C.goal_context(0, 2, 1, false, 60) == ["frente_us"], "desempate sem ter estado atrás não é virada")
	_check(C.goal_context(0, 3, 0, false, 88) == ["goleada_us", "fim"], "3 x 0 no fim = goleada e minutos finais")
	_check(C.goal_context(1, 0, 2, false, 50) == ["amplia_op"], "0 x 2 do adversário = amplia")
	_check(C.goal_context(1, 2, 1, false, 70) == ["desconta_op"], "adversário perdendo e marcando = desconta")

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
