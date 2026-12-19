extends Control
## v26.5: a narração no ritmo de leitura. Cada frase fica na tela o tempo de ser lida (pelo tamanho
## do texto; gols, cartões e os seus lances um pouco mais). Tocar na narração adianta a frase.
## Roda numa carreira de teste no slot 3; o save do slot vai para arquivo antes e volta no fim.
var ok := 0
var fail := 0
const MS := preload("res://scripts/ui/screens/match_screen.gd")
const BK := "user://narration_pace_slot3"
const SUFS := ["", ".bak", ".tmp"]

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _restore_slot3() -> void:
	if not FileAccess.file_exists(BK + ".mark"): return
	SaveManager.delete_slot(3)
	for suf in SUFS:
		var b: String = BK + String(suf) + ".keep"
		if FileAccess.file_exists(b):
			DirAccess.copy_absolute(b, SaveManager.path(3) + String(suf))
			DirAccess.remove_absolute(b)
	DirAccess.remove_absolute(BK + ".mark")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(300.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		_restore_slot3()
		get_tree().quit(2))
	print("== RITMO DA NARRAÇÃO (v26.5) ==")
	await get_tree().process_frame
	var keep_set: Dictionary = SaveManager.settings.duplicate(true)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.erase("match_pitch2d")
	SaveManager.settings.match_choices = true   # o lance espera o toque: a partida fica parada para medir a fila
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	_restore_slot3()
	for suf in SUFS:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): DirAccess.copy_absolute(p, BK + String(suf) + ".keep")
	var mk := FileAccess.open(BK + ".mark", FileAccess.WRITE)
	if mk: mk.store_string("1"); mk.close()
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 265, "nome": "Teste Ritmo", "apelido": "Ritmo"})
	_test_read_time()
	await _test_match_pace()
	GameManager.match_session = null
	GameManager.s = {}
	_restore_slot3()
	SaveManager.settings = keep_set
	if ok + fail < 10: fail += 1   # o teste não rodou de verdade (erro de script)
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

func _test_read_time() -> void:
	var short_t: float = MS.read_time({"t": "Começa o jogo!"})
	var mid_t: float = MS.read_time({"t": "O Lobos troca passes com paciência e encontra espaço pelo meio."})
	var long_t: float = MS.read_time({"t": "Susto! O atacante adversário recebe nas costas da zaga, avança sozinho, tira do goleiro e chuta, mas a bola raspa a trave e sai."})
	_check(short_t >= 1.2, "frase curta fica pelo menos 1,2 s", "%.2f" % short_t)
	_check(mid_t > short_t and long_t > mid_t, "frase maior fica mais tempo", "%.2f < %.2f < %.2f" % [short_t, mid_t, long_t])
	_check(long_t <= 4.5, "frase longa não trava a partida (até 4,5 s)", "%.2f" % long_t)
	var goal_t: float = MS.read_time({"t": "O Lobos troca passes com paciência e encontra espaço pelo meio.", "goal": 0})
	_check(goal_t > mid_t, "gol fica mais tempo na tela que uma frase comum do mesmo tamanho", "%.2f > %.2f" % [goal_t, mid_t])

func _test_match_pace() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	var gs: Dictionary = GameManager.s
	var gg := 0
	while GameManager.today().t != "PARTIDA" and gg < 30:
		GameManager.auto_day(); gg += 1
	gs.en = 100; gs.coach = 60.0; gs.inj_days = 0; gs.susp = 0
	main.go("match")
	await get_tree().create_timer(0.6).timeout
	var msc: Node = main.current
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	# cada frase que entra na central da narração: [momento, item]
	var lines: Array = []
	msc._begin()
	var tf := Time.get_ticks_msec()
	while (msc.feed == null or not is_instance_valid(msc.feed)) and Time.get_ticks_msec() - tf < 30000:
		await get_tree().process_frame
	var feed: Node = msc.feed
	_check(feed != null, "a central da narração existe")
	if feed == null:
		main.queue_free()
		return
	feed.child_entered_tree.connect(func(n: Node) -> void: lines.append([Time.get_ticks_msec(), n]))
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 45000:
		await get_tree().create_timer(0.1).timeout
		var ms: MatchEngine = GameManager.match_session
		# o lance está na tela (a narração anterior já terminou de passar)
		if ms != null and ms.pending.get("kind", "") == "decision" and not msc.running and msc.queue.is_empty(): break
	_check(lines.size() >= 3, "a narração mostra frases antes do primeiro lance", str(lines.size()))
	# a fila da narração (o mesmo caminho da partida): com o jogo parado no lance (modo manual),
	# 3 frases entram pela fila; o tempo entre uma e a seguinte é o tempo de leitura da anterior
	var items := [
		{"m": 11, "t": "O Lobos troca passes com paciência e encontra espaço pelo meio."},
		{"m": 11, "t": "Falta dura no meio-campo."},
		{"m": 12, "t": "Susto! O atacante adversário recebe nas costas da zaga, avança sozinho, tira do goleiro e chuta, mas a bola raspa a trave e sai."}]
	lines.clear()
	for it in items: msc.queue.append(it)
	await msc._drain()
	# o momento em que cada uma das 3 frases apareceu (pelo texto do cartão)
	var at := []
	for it in items:
		var found := -1
		for ln in lines:
			if not is_instance_valid(ln[1]): continue
			for l in (ln[1] as Node).find_children("*", "Label", true, false):
				if String((l as Label).text) == String(it.t): found = int(ln[0])
		at.append(found)
	var short := 0
	var worst := ""
	for j in range(1, at.size()):
		var gap: float = (int(at[j]) - int(at[j - 1])) / 1000.0
		var need: float = MS.read_time(items[j - 1]) * 0.9
		if gap < need:
			short += 1
			worst = "%.2f s < %.2f s: %s" % [gap, need, String(items[j - 1].t).left(40)]
	_check(not at.has(-1), "as 3 frases da fila entram na central", str(at))
	_check(short == 0, "cada frase fica na tela o tempo de ser lida", worst)
	# tocar na narração adianta a frase
	var long_it := {"t": "Susto! O atacante adversário recebe nas costas da zaga, avança sozinho, tira do goleiro e chuta, mas a bola raspa a trave e sai."}
	var t1 := Time.get_ticks_msec()
	get_tree().create_timer(0.3).timeout.connect(func() -> void: msc._skip_live = true)
	await msc._read_wait(long_it)
	var took := (Time.get_ticks_msec() - t1) / 1000.0
	_check(took < 0.8, "tocar na narração adianta a frase", "%.2f s" % took)
	# "simular o resto" no meio da narração: as frases que faltavam não continuam passando por
	# cima do fim de jogo (com o tempo de leitura maior, a janela ficou grande)
	var late := [
		{"m": 13, "t": "Bola longa para o ataque, ninguém alcança."},
		{"m": 13, "t": "O goleiro sai jogando com calma pela direita."},
		{"m": 14, "t": "Escanteio cobrado fechado e a zaga afasta de cabeça."}]
	lines.clear()
	for it in late: msc.queue.append(it)
	msc._drain()
	await get_tree().create_timer(0.4).timeout
	msc.sim_rest_and_finish()
	await get_tree().create_timer(4.0).timeout
	# a narração que restava fica na fila (não passa por cima do fim de jogo)
	var left := 0
	for q in msc.queue:
		if String((q as Dictionary).get("t", "")) in [String(late[1].t), String(late[2].t)]: left += 1
	_check(left == 2, "simular o resto para a narração que faltava", "%d de 2 frases ainda na fila" % left)
	var ms_end: MatchEngine = GameManager.match_session
	if ms_end != null:
		ms_end.simulate_rest()
		msc._finish()
		await get_tree().create_timer(0.5).timeout
	main.queue_free()
	await get_tree().process_frame
