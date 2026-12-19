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
	SaveManager.delete_slot(3)
	for p in keep:
		var f := FileAccess.open(String(p), FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	print("RESULTADO: %d OK, %d FALHAS" % [ok, fail])
	get_tree().quit(0 if fail == 0 else 1)
