extends Control
## v26.2: ciclo da carreira entre as partidas (negociação, treino tático, desafio do treinador e
## o resultado do treino na tela). Usa uma carreira de teste no slot 3, guardada antes e restaurada
## no fim, como o match_consistency_test.
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

## Pedido absurdo não leva a contraproposta direto ao teto do clube.
func _test_negotiation_absurd_ask_does_not_jump_to_ceiling(base_s: Dictionary) -> void:
	var worst := 0.0
	var countered := 0
	for seed in range(1, 41):
		var s: Dictionary = base_s.duplicate(true)
		s.rep = 0.0; s.agent = false; s.age = 22
		var of := {"club": "Clube Teste", "sal": 1000, "y": 3, "exp": int(s.day) + 10, "seas": s.seas}
		s.offers = [of]
		GameManager.rng.seed = seed
		var mx := TransferSys.max_salary(s, of)
		var r := TransferSys.propose(s, 0, 1600, 3)
		if r.get("counter", false):
			countered += 1
			worst = maxf(worst, float(int(of.sal) - 1000) / float(mx - 1000))
	_check(countered > 0, "negociação: o clube faz contraproposta ao pedido absurdo", str(countered))
	_check(worst < 0.99, "negociação: a 1ª contraproposta a um pedido absurdo não chega ao teto", "%.0f%% do caminho até o teto" % (worst * 100.0))

## Nenhuma opção do dia tático é pior em tudo que outra.
func _test_tactical_no_dominated_option(base_s: Dictionary) -> void:
	var res := {}
	for f in ["adversario", "bola_parada", "poupar"]:
		var s: Dictionary = base_s.duplicate(true)
		s.en = 50; s.tb = 0.0; s.coach = 50.0
		var c0 := int(s.coach)
		TrainingSys.tactical(s, f)
		res[f] = {"tb": float(s.tb), "en": int(s.en) - 50, "coach": int(s.coach) - c0}
	var dom: Array = []
	for a in res:
		for b in res:
			if a == b: continue
			var A: Dictionary = res[a]
			var B: Dictionary = res[b]
			if A.tb >= B.tb and A.en >= B.en and A.coach >= B.coach and (A.tb > B.tb or A.en > B.en or A.coach > B.coach):
				dom.append("%s domina %s" % [a, b])
	_check(dom.is_empty(), "dia tático: nenhuma opção é melhor em tudo que outra", ", ".join(dom) if dom.size() else str(res))

## Pontos de nível não cumprem o desafio do treinador; o treino cumpre.
func _test_coach_challenge_points_do_not_count(base_s: Dictionary) -> void:
	var s: Dictionary = base_s.duplicate(true)
	var k := "fin"
	s.a[k] = 50; s.pot = 70; s.pts = 2
	s.cc = {"st": "on", "k": k, "b": 50, "dl": CoachChallenge.abs_day(s) + 21, "next": 0, "done": 0, "fail": 0}
	var c0 := int(s.coach)
	PlayerLogic.spend_point(s, k)
	PlayerLogic.spend_point(s, k)
	_check(String(s.cc.st) == "on" and int(s.coach) == c0, "desafio: gastar 2 pontos de nível no atributo não cumpre o desafio", "st=%s técnico %+d" % [s.cc.st, int(s.coach) - c0])
	s.a[k] = int(s.a[k]) + 2   # +2 vindos do treino
	_check(CoachChallenge.check(s) == "done", "desafio: +2 de treino cumpre o desafio")
	# pontos gastos enquanto o desafio ainda é só oferta também não contam
	var s2: Dictionary = base_s.duplicate(true)
	s2.a[k] = 50; s2.pot = 70; s2.pts = 2
	s2.cc = {"st": "offer", "k": k, "b": 50, "dl": 0, "next": 0, "done": 0, "fail": 0}
	PlayerLogic.spend_point(s2, k)
	PlayerLogic.spend_point(s2, k)
	CoachChallenge.accept(s2)
	_check(CoachChallenge.check(s2) == "" and String(s2.cc.st) == "on", "desafio: pontos gastos durante a oferta não cumprem o desafio depois de aceitar", "st=%s b=%d" % [s2.cc.st, int(s2.cc.b)])

## O resultado do treino traz o som certo e o "+1 FIN" só quando houve ganho.
func _test_train_result_marking() -> void:
	var g := {"title": "t", "gain": {"fin": 1}}
	DayPanel.mark_train_result(g)
	_check(g.get("sfx") == "level" and String(g.get("pop", "")).begins_with("+1 "), "treino com ganho: som de conquista e +1 subindo", str(g))
	var n := {"title": "t", "gain": {}}
	DayPanel.mark_train_result(n)
	_check(n.get("sfx") == "page" and not n.has("pop"), "treino sem ganho: som neutro e sem +1", str(n))
	var b := {"title": "t", "blocked": true}
	DayPanel.mark_train_result(b)
	_check(not b.has("sfx"), "treino bloqueado: mantém o som de bloqueio")

func _test_coach_accept_message(base_s: Dictionary) -> void:
	var s: Dictionary = base_s.duplicate(true)
	s.cc = {"st": "offer", "k": "fin", "b": 61, "dl": 0, "next": 0, "done": 0, "fail": 0}
	var t := CoachChallenge.accept_msg(s)
	_check("61 → 63" in t and "21 dias" in t and "Técnico +1" in t, "desafio aceito: aviso com meta, prazo e técnico +1", t)

## Propostas da diretoria no fim da temporada passam a contar o prazo na temporada nova e expiram.
func _test_offers_rebased_and_expire(base_s: Dictionary) -> void:
	var s: Dictionary = base_s.duplicate(true)
	s.day = 105
	s.offers = [{"club": "Clube Lista", "sal": 500, "y": 2, "exp": 119, "seas": int(s.seas)},
		{"club": "Clube Antigo", "sal": 500, "y": 2, "exp": 200, "seas": int(s.seas) - 2}]
	TransferSys.rebase_offers(s, 105)
	s.day = 20
	TransferSys.expire(s)
	_check(s.offers.is_empty(), "propostas: a da diretoria (fim da temporada) e a de temporada passada expiram", str(s.offers.map(func(x): return "%s exp %s" % [x.club, x.exp])))

## Folga com custo não deixa o saldo negativo e mostra o débito.
func _test_paid_folga_checks_money(base_s: Dictionary) -> void:
	for id in ["amigos", "conhecer"]:
		var s: Dictionary = base_s.duplicate(true)
		LifeSys.ensure(s)
		s.money = 30.0
		var r := LifeSys.folga(s, id)
		_check(r.get("blocked", false) and float(s.money) == 30.0, "folga '%s' sem dinheiro: bloqueia e não cobra" % id, "saldo %.0f" % float(s.money))
	var s2: Dictionary = base_s.duplicate(true)
	LifeSys.ensure(s2)
	s2.money = 1000.0
	var r2 := LifeSys.folga(s2, "amigos")
	_check(int((r2.get("fx", {}) as Dictionary).get("money", 0)) == -120, "folga com os companheiros: o cartão mostra −€ 120", str(r2.get("fx", {})))

## Fisioterapia com lesão mostra o custo no resultado.
func _test_fisio_injured_shows_cost(base_s: Dictionary) -> void:
	var s: Dictionary = base_s.duplicate(true)
	s.money = 1000.0; s.inj_days = 6
	var r := TrainingSys.recover(s, "fisio")
	_check(int((r.get("fx", {}) as Dictionary).get("money", 0)) == -300, "fisioterapia lesionado: o cartão mostra −€ 300", str(r.get("fx", {})))

## Anos de contrato não ficam negativos.
func _test_contract_years_not_negative() -> void:
	_check(SeasonSys.next_contract_years(0) == 0 and SeasonSys.next_contract_years(2) == 1, "contrato: anos restantes não ficam negativos")

const BK := "user://career_loop_slot3"   # backup do slot 3 em arquivo: <BK><sufixo>.keep
const SUFS := ["", ".bak", ".tmp"]

## Restaura o slot 3 a partir do backup em arquivo (se houver) e apaga o backup.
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
	print("== CICLO DA CARREIRA (v26.2) ==")
	await get_tree().process_frame
	# o slot 3 vai para arquivo antes de ser usado; se uma rodada anterior parou no meio,
	# o backup que ficou é restaurado primeiro (a carreira do slot 3 nunca se perde)
	_restore_slot3()
	for suf in SUFS:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): DirAccess.copy_absolute(p, BK + String(suf) + ".keep")
	var mk := FileAccess.open(BK + ".mark", FileAccess.WRITE)
	if mk: mk.store_string("1"); mk.close()
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 26, "nome": "Teste Ciclo", "apelido": "Ciclo"})
	var base_s: Dictionary = GameManager.s.duplicate(true)
	_test_negotiation_absurd_ask_does_not_jump_to_ceiling(base_s)
	_test_tactical_no_dominated_option(base_s)
	_test_coach_challenge_points_do_not_count(base_s)
	_test_train_result_marking()
	_test_coach_accept_message(base_s)
	_test_offers_rebased_and_expire(base_s)
	_test_paid_folga_checks_money(base_s)
	_test_fisio_injured_shows_cost(base_s)
	_test_contract_years_not_negative()
	_restore_slot3()
	print("RESULTADO: %d OK, %d FALHAS" % [ok, fail])
	get_tree().quit(0 if fail == 0 else 1)
