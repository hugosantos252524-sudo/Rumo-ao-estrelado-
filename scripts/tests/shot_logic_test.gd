extends Node
## v24.4: lógica dos CHUTES da partida (o que a cena 3D mostra): GOL, DEFESA, ERRO, TRAVE, IMPEDIMENTO.
## Sempre escolhe o chute quando ele existe. Nada é gravado (carreira só na memória, espaço 9).
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	GameManager.muted_signals = true
	print("== LÓGICA DOS CHUTES ==")
	var r := {}
	for posf in ["Atacante", "Meia"]:
		for gesture in ["sem_gesto", "bom", "fora"]:
			r[posf + "/" + gesture] = _run(posf, gesture, 160)
	for k in r: print("  %-20s %s" % [k, _fmt(r[k])])
	var a_bom: Dictionary = r["Atacante/bom"]
	var a_sem: Dictionary = r["Atacante/sem_gesto"]
	var a_fora: Dictionary = r["Atacante/fora"]
	_check(_pc(a_bom, "ERRO") + _pc(a_bom, "TRAVE") < 30.0, "mirou no gol: a bola sai em menos de 30% dos chutes", "%.0f%%" % (_pc(a_bom, "ERRO") + _pc(a_bom, "TRAVE")))
	_check(_pc(a_bom, "DEFESA") > _pc(a_bom, "ERRO") * 1.8, "mirou no gol e não marcou: o normal é o goleiro pegar", "%.0f%% x %.0f%%" % [_pc(a_bom, "DEFESA"), _pc(a_bom, "ERRO")])
	_check(_pc(a_fora, "ERRO") + _pc(a_fora, "TRAVE") > _pc(a_bom, "ERRO") + _pc(a_bom, "TRAVE") + 15.0, "mirou fora: erra bem mais", "%.0f%%" % (_pc(a_fora, "ERRO") + _pc(a_fora, "TRAVE")))
	_check(_pc(a_bom, "GOL") >= _pc(a_sem, "GOL") - 2.0 and _pc(a_bom, "GOL") > _pc(a_fora, "GOL"), "o gesto bom não piora o gol e o ruim marca menos", "%.0f / %.0f / %.0f" % [_pc(a_bom, "GOL"), _pc(a_sem, "GOL"), _pc(a_fora, "GOL")])
	_check(_pc(a_sem, "IMPEDIMENTO") < 10.0 and _pc(a_sem, "IMPEDIMENTO") > 2.0, "impedimento no chute do atacante é raro, mas existe", "%.0f%%" % _pc(a_sem, "IMPEDIMENTO"))
	_check(_pc(r["Meia/sem_gesto"], "IMPEDIMENTO") < _pc(a_sem, "IMPEDIMENTO"), "meia fica menos impedido que atacante")
	print("CHUTES: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)

func _pc(c: Dictionary, k: String) -> float:
	return 100.0 * float(c.get(k, 0)) / maxf(float(c.get("_n", 0)), 1.0)

func _fmt(c: Dictionary) -> String:
	var s := "chutes %d:" % int(c.get("_n", 0))
	for k in ["GOL", "DEFESA", "ERRO", "TRAVE", "IMPEDIMENTO"]: s += " %s %.0f%%" % [k, _pc(c, k)]
	return s

func _run(posf: String, gesture: String, n: int) -> Dictionary:
	var hero: String = {"Atacante": "M01", "Meia": "M02"}.get(posf, "M01")
	GameManager.new_career({"hero": hero, "slot": 9, "seed": 77, "diff": "normal"})
	var base: Dictionary = GameManager.s
	base.stage = "pro"
	for a in base.a: base.a[a] = 70
	base.en = 85; base.conf = 60.0; base.mor = 65.0; base.coach = 70.0
	base = base.duplicate(true)
	var cnt := {"_n": 0}
	for k in n:
		var s: Dictionary = base.duplicate(true)
		s.day = k
		s.seas = 1 + k / 100
		GameManager.s = s
		GameManager.rng.seed = 2000 + k
		var m := MatchEngine.new(s, {"t": "PARTIDA", "comp": "liga", "round": k % 7})
		var guard := 0
		while guard < 60:
			guard += 1
			var st := m.advance()
			if st.is_empty() or st.kind == "end": break
			if st.kind == "halftime": m.halftime(0); continue
			if st.kind != "decision": continue
			var pick := -1
			for i in st.opts.size():
				if String(st.opts[i].kind) == "shot" and pick < 0: pick = i
			if pick < 0:
				m.choose(0)
				continue
			var intent := {}
			if gesture == "bom": intent = P3DMatchBridge.intent_simple(1, "colocado")
			elif gesture == "fora": intent = P3DMatchBridge._make("deslizar", "colocado", 6.0, 1.0, 0.7, 0.0)
			var oc := P3DMatchBridge.outcome_of(m.choose(pick, {}, intent))
			cnt[oc] = int(cnt.get(oc, 0)) + 1
			cnt._n += 1
		m.finish()
	return cnt
