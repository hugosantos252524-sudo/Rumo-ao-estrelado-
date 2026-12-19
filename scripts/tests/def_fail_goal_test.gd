extends Control
## v27.0: gol sofrido quando a sua defesa falha. Antes era sempre 48% de chance de um gol EXTRA no
## minuto do lance, sem olhar os gols ao redor: podia cair 1-2 minutos depois de outro gol, e somava
## com o gol simulado do adversário que vinha logo em seguida (dois gols colados).
## Agora: se um gol do adversário já ia sair logo adiante, o gol do lance É esse gol (sai da fila);
## se houve gol há pouco (qualquer lado) ou o seu time vai marcar logo, o time se recupera.
## Carreira de teste no slot 3, restaurada no fim.
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	print("== GOL SOFRIDO NA DEFESA (v27.0) ==")
	var keep: Dictionary = {}
	for suf in ["", ".bak", ".tmp"]:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): keep[p] = FileAccess.get_file_as_bytes(p)
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 270, "nome": "Teste Defesa", "apelido": "Defesa"})
	var guard := 0
	while GameManager.today().t != "PARTIDA" and guard < 40:
		GameManager.auto_day(); guard += 1
	var s: Dictionary = GameManager.s
	s.en = 100; s.inj_days = 0; s.susp = 0
	var m: MatchEngine = GameManager.start_match()
	_check(m != null, "partida de teste criada")
	if m:
		_unit(m)
	_board()
	GameManager.match_session = null
	SaveManager.delete_slot(3)
	for p in keep:
		var f := FileAccess.open(String(p), FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	if ok + fail < 13: fail += 1   # um erro de script no meio não pode passar como aprovado
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

## Monta a situação no motor (minuto 40, fila depois do lance) e pergunta se a falha vira gol.
func _setup(m: MatchEngine, upcoming: Array, past: Array) -> void:
	m.minute = 40
	m.i = 0
	m.ev = upcoming.duplicate(true)
	m.highlights = past.duplicate(true)

func _unit(m: MatchEngine) -> void:
	# 1) gol do adversário já marcado para daqui a 3 minutos: o gol do lance é ele (não dois gols)
	_setup(m, [{"m": 43, "goal": 1}, {"m": 60, "t": "lance"}], [])
	var g1 := m._def_fail_goal()
	var left := m.ev.filter(func(e): return e.has("goal")).size()
	_check(g1, "gol do adversário logo adiante: a falha vira esse gol")
	_check(left == 0, "e o gol simulado sai da fila (não sai um segundo gol aos 43')", str(left))
	_check(m.ev.size() == 1, "o resto da partida continua na fila", str(m.ev.size()))
	# 2) gol (de qualquer lado) há 3 minutos: o time se recupera
	_setup(m, [], [{"m": 37, "conceded": true, "scored": false}])
	_check(not m._def_fail_goal(), "gol sofrido há 3 minutos: sem outro gol colado")
	_setup(m, [], [{"m": 38, "conceded": false, "scored": true}])
	_check(not m._def_fail_goal(), "gol nosso há 2 minutos: sem gol colado do outro lado")
	# 3) o seu time vai marcar em 2 minutos: o time se recupera (e o gol nosso continua na fila)
	_setup(m, [{"m": 42, "goal": 0}], [])
	_check(not m._def_fail_goal() and m.ev.size() == 1, "gol nosso logo adiante continua e não há gol colado")
	# 4) gol distante (12 minutos) não conta como "colado"
	var hits := 0
	var n := 400
	for k in n:
		_setup(m, [{"m": 52, "goal": 1}], [{"m": 20, "conceded": true, "scored": false}])
		if m._def_fail_goal(): hits += 1
	var rate := float(hits) / n
	_check(rate > 0.38 and rate < 0.58, "sem gols por perto a chance continua ~48%", "%.2f" % rate)
	_setup(m, [{"m": 52, "goal": 1}], [])
	m._def_fail_goal()
	_check(m.ev.size() == 1, "gol distante continua na fila", str(m.ev.size()))

## P2: a tela da partida remontada com gols ainda na fila da narração mostrava o gol duas vezes
## (o placar já vinha do motor e o gol somava de novo ao ser narrado). O placar mostrado ao montar
## é o do motor menos os gols que ainda vão ser narrados (na fila ou esperando a pausa dramática).
func _board() -> void:
	var MS: Script = load("res://scripts/ui/screens/match_screen.gd")
	var q := [{"t": "a"}, {"t": "gol", "goal": 1}, {"t": "b"}, {"t": "gol", "goal": 0}]
	var r = MS.call("shown_score", [2, 1], q, -1)
	_check(r == [1, 0], "remontar com 2 gols na fila: placar mostrado sem eles", str(r))
	r = MS.call("shown_score", [2, 1], [], 1)
	_check(r == [2, 0], "gol esperando a pausa dramática também não conta ainda", str(r))
	r = MS.call("shown_score", [1, 1], [], -1)
	_check(r == [1, 1], "fila vazia: placar do motor", str(r))
	r = MS.call("shown_score", [0, 0], [{"goal": 0}], -1)
	_check(r == [0, 0], "nunca negativo", str(r))
