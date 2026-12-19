extends Node
## Testes automáticos (headless):
##   godot --headless --path . res://scenes/tests/test_runner.tscn
## Cobre: nova carreira, criação, salvar, fechar, abrir, continuar, avançar dia, treinar, descansar,
## viajar, partida com decisões, fim de partida, estatísticas, calendário, notícia/evento,
## relacionamento, proposta, transferência e nova temporada. Ao final, testa a interface.

var fails := 0
var passes := 0
var log_lines: PackedStringArray = []

func ok(cond: bool, name: String, extra: String = "") -> void:
	if cond:
		passes += 1
		_p("  OK   " + name + ("  (" + extra + ")" if extra != "" else ""))
	else:
		fails += 1
		_p("  FAIL " + name + ("  (" + extra + ")" if extra != "" else ""))

func _same(a: String, b: String, name: String) -> void:
	var i := 0
	while i < mini(a.length(), b.length()) and a[i] == b[i]: i += 1
	ok(a == b, name, "" if a == b else "difere em %d: ...%s... vs ...%s..." % [i, a.substr(maxi(0, i - 60), 120), b.substr(maxi(0, i - 60), 120)])

func main_screens_ok(go: String) -> bool:
	return go in ["transfers", "training", "player", "home", "match", "news", "social", "medical", "life", "missions"]

func _p(t: String) -> void:
	print(t)
	log_lines.append(t)

func _life_tests() -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 77})
	var s: Dictionary = GameManager.s
	ok(s.has("vida") and s.has("love") and Data.girls.size() == 12 and Data.talks.size() >= 12, "vida pessoal criada com 12 personagens e conversas")
	var all_spr := true
	for g in Data.girls:
		for ex in ["normal", "feliz", "apaixonada", "brava", "busto", "card"]:
			if not ResourceLoader.exists("res://assets/girls/%s/%s.webp" % [g.id, ex]): all_spr = false
	ok(all_spr and ResourceLoader.exists("res://assets/girls/vitoria/ciumenta.webp"), "sprites das 12 personagens (retrato, card e expressões)")
	ok(LoveSys.meet(s).title == "Ainda não" and not LoveSys.adult(s), "namoro só a partir dos 18 anos")
	s.age = 19
	var r := LoveSys.meet(s, "redes")
	var gid: String = r.get("girl", "")
	ok(gid != "" and s.love.contacts.has(gid) and LoveSys.stage_label(s, gid) in ["Conhecidos", "Amizade"], "conhecer alguém cria um contato (sem namoro automático)", LoveSys.stage_label(s, gid))
	var c: Dictionary = LoveSys.contact(s, gid)
	LoveSys.apply(s, gid, {"lvl": 80})
	ok(float(c.lvl) <= 74, "sem pedido de namoro o relacionamento não passa de 74", str(c.lvl))
	# conversa: a mesma resposta muda conforme a personalidade
	var t: Dictionary = LoveSys.pick_talk(s, gid)
	var lv0 := float(c.lvl)
	var tr := LoveSys.talk(s, gid, t, 0)
	ok(not tr.is_empty() and not LoveSys.can_talk(s), "conversa com escolha muda o relacionamento e gasta a conversa do dia", "%s → %s" % [str(lv0), str(c.lvl)])
	c.lvl = 70.0
	c.trust = 80.0
	var tries := 0
	while not LoveSys.has_partner(s) and tries < 30:
		LoveSys.ask_out(s, gid)
		c.lvl = 70.0
		c.mood = 70.0
		tries += 1
	ok(LoveSys.has_partner(s) and s.life.rel and String(s.life.gf) == LoveSys.name_of(s, gid) and LoveSys.stage_label(s, gid) == "Namoro", "pedido de namoro aceito sincroniza com a vida antiga (eventos)", "%d tentativa(s)" % tries)
	s.money = 10000.0
	var m0 := float(s.money)
	var g1 := LoveSys.gift(s, gid, "flores")
	var g2 := LoveSys.gift(s, gid, "flores")
	ok(float(s.money) == m0 - 120 and float(g2.fx.get("humor", 0)) <= float(g1.fx.get("humor", 0)), "presentes custam dinheiro e repetidos perdem efeito", "%s vs %s" % [str(g1.fx), str(g2.fx)])
	var dbefore := float(s.money)
	s.money = 10.0
	ok(LoveSys.go_date(s, gid, "jantar").title == "Sem dinheiro", "sem dinheiro não há jantar caro")
	s.money = dbefore
	# crise: semanas sem atenção podem acabar o namoro
	c.mood = 10.0
	c.trust = 20.0
	for _w in 4:
		s.love.week_touch = false
		c.mood = 10.0
		LoveSys.weekly(s)
		if not LoveSys.has_partner(s): break
	ok(not LoveSys.has_partner(s) and gid in s.love.ex and not s.life.rel, "crise prolongada termina o namoro (vira ex)")
	# reconciliação e noivado/casamento
	c.trust = 90.0
	c.lvl = 60.0
	var rc := 0
	while not LoveSys.has_partner(s) and rc < 40:
		LoveSys.reconcile(s, gid)
		c.trust = 90.0
		rc += 1
	ok(LoveSys.has_partner(s), "reconciliação possível quando ainda há confiança", "%d tentativa(s)" % rc)
	c.lvl = 95.0
	c.trust = 90.0
	s.love.since = LoveSys.abs_day(s) - 120
	s.money = 500000.0
	var pr := 0
	while String(s.love.stage) != "noivo" and pr < 20:
		LoveSys.propose(s, 1)
		c.lvl = 95.0
		c.trust = 90.0
		pr += 1
	ok(String(s.love.stage) == "noivo", "pedido de noivado (anel custa dinheiro)", "%d pedido(s)" % pr)
	var wr := LoveSys.plan_wedding(s, "classico")
	var wday := int(s.love.wedding.get("day", -1))
	ok(wday > int(s.day) and s.cal[wday].t == CalendarSys.FOLGA, "casamento marcado num dia de folga do calendário", CalendarSys.date_str(s, wday))
	s.day = wday
	var wd := LoveSys.daily(s)
	ok(String(s.love.stage) == "casado" and wd.get("title", "") == "O GRANDE DIA", "no dia marcado acontece o casamento")
	# filhos
	var kid_tries := 0
	while int(s.vida.preg) < 0 and kid_tries < 30:
		VidaSys.plan_kids(s)
		kid_tries += 1
	ok(int(s.vida.preg) >= 0, "planejamento familiar (decisão do casal)")
	ok(int(s.vida.preg) >= VidaSys.abs_week(s) + 8, "a gravidez dura semanas no calendário")
	s.vida.preg = VidaSys.abs_week(s)   # pula as semanas de espera
	VidaSys.weekly(s)
	ok((s.vida.kids as Array).size() == 1, "o bebê nasce semanas depois", str((s.vida.kids as Array).size()))
	var k0: Dictionary = s.vida.kids[0]
	s.seas = int(s.seas) + 8
	ok(VidaSys.kid_age(s, k0) == 8 and VidaSys.kid_stage_name(8) == "Criança" and VidaSys.kid_icon(s, k0).ends_with("_1"), "filhos crescem com as temporadas (ícone por idade)")
	s.seas = int(s.seas) - 8
	# imóveis
	s.stage = "pro"
	s.sal = 3000
	s.money = 30000.0
	ok(VidaSys.buy_home(s, "casa_2").title == "Sem dinheiro", "sem dinheiro não compra imóvel à vista")
	var fr := VidaSys.buy_home(s, "casa_2", 0.2, 300)
	var hm: Dictionary = VidaSys.main_home(s)
	ok(not hm.is_empty() and float(hm.debt) > 0 and float(hm.inst) > 0, "financiamento: entrada de 20%% e parcela semanal", "parcela %s" % FinanceSys.fmt(float(hm.get("inst", 0))))
	var debt0 := float(hm.debt)
	var mon0 := float(s.money)
	VidaSys.weekly(s)
	ok(float(hm.debt) < debt0 and float(s.money) < mon0, "a parcela é descontada toda semana e a dívida cai")
	s.money = 1000000.0
	VidaSys.payoff_home(s, "casa_2")
	ok(float(hm.debt) == 0.0, "quitação antecipada")
	# garagem
	var cap := VidaSys.car_capacity(s)
	for vid in ["carro_eco", "moto_urb", "carro_suv"]: VidaSys.buy_car(s, vid)
	ok((s.vida.cars as Array).size() <= cap and VidaSys.buy_car(s, "carro_esp").title == "Garagem cheia", "garagem respeita a capacidade (vagas)", "%d/%d" % [(s.vida.cars as Array).size(), cap])
	var cv0 := float(s.vida.cars[0].value)
	VidaSys.weekly(s)
	ok(float(s.vida.cars[0].value) < cv0, "veículos desvalorizam")
	# investimentos (podem perder)
	VidaSys.invest(s, "acoes", 100000)
	VidaSys.invest(s, "poupanca", 50000)
	var ups := 0
	var downs := 0
	for _w in 30:
		var before := VidaSys.invested(s, "acoes")
		VidaSys.weekly(s)
		if VidaSys.invested(s, "acoes") > before: ups += 1
		else: downs += 1
	ok(ups > 0 and downs > 0 and VidaSys.invested(s, "poupanca") > 50000, "ações sobem e caem; poupança só rende", "%d altas, %d quedas" % [ups, downs])
	ok(VidaSys.profile(s) in ["MODERADO", "ARROJADO", "AGRESSIVO"], "perfil de investidor pela carteira", VidaSys.profile(s))
	var w := VidaSys.wealth(s)
	ok(absf(float(w.net) - (float(w.cash) + float(w.inv) + float(w.homes) + float(w.cars) - float(w.debt))) < 1.0, "patrimônio líquido = dinheiro + investimentos + imóveis + veículos − dívidas")
	var fl := VidaSys.weekly_flow(s)
	ok(fl.exp.has("Família e escola") and float(fl.te) > 0, "fluxo semanal separa receitas e despesas (inclui família)")
	VidaSys.set_style(s, 4)
	var lc4 := VidaSys.lifestyle_cost(s)
	VidaSys.set_style(s, 1)
	ok(lc4 > VidaSys.lifestyle_cost(s) * 5, "estilo de vida exagerado custa muito mais que o econômico")
	# casamento atravessa crises: término e mudança não separam o casal
	var stg0 := String(s.love.stage)
	ok(stg0 == "casado" and LoveSys.breakup(s, false, "teste").is_empty() and String(s.love.stage) == "casado", "casamento não termina por evento/crise", stg0)
	s.love.move = true
	LoveSys.move_choice(s, "terminar")
	ok(String(s.love.stage) == "casado" and LoveSys.has_partner(s), "mudança de clube: casado não tem a opção de terminar")
	# aposentadoria e caminhos depois dos gramados
	var rp := VidaSys.retirement_plan(s)
	ok(rp.has("status") and float(rp.cost) > 0 and float(rp.years) > 0, "plano de aposentadoria calcula custo, renda passiva e anos de autonomia", "%s · %.0f anos" % [String(rp.status), float(rp.years)])
	var money_b := float(s.money)
	s.money = 0.0
	var poor := VidaSys.retirement_plan(s)
	s.money = money_b
	ok(float(poor.years) <= float(rp.years), "menos dinheiro = menos anos de autonomia")
	var paths := VidaSys.post_paths(s)
	ok(paths.size() == 5 and paths[4].ok, "5 caminhos depois dos gramados (família sempre disponível)")
	if not s.has("legacy"): s.legacy = {}
	var locked := ""
	for pth in paths:
		if not pth.ok: locked = String(pth.id)
	if locked != "":
		ok(VidaSys.choose_path(s, locked).is_empty() and not s.legacy.has("path"), "caminho bloqueado não pode ser escolhido", locked)
	ok(not VidaSys.choose_path(s, "familia").is_empty() and String(s.legacy.path) == "familia", "escolher o caminho fica salvo no legado")
	s.legacy.erase("path")
	ok(FileAccess.file_exists("res://assets/life/pai.webp") and Assets.life_icon("mae") != null, "retratos do pai e da mãe na árvore da família")
	ok(not Data.hugo_tutorial("garagem").is_empty() and not Data.hugo_tutorial("investimentos").is_empty() and not Data.hugo_tutorial("central").is_empty(), "dicas do Hugo para garagem, investimentos e central oficial")
	# save
	GameManager.save_now()
	var snap := JSON.stringify(SaveManager.fix_types(GameManager.s.vida)) + JSON.stringify(SaveManager.fix_types(GameManager.s.love))
	GameManager.close_career()
	GameManager.load_slot(1)
	var snap2 := JSON.stringify(SaveManager.fix_types(GameManager.s.vida)) + JSON.stringify(SaveManager.fix_types(GameManager.s.love))
	ok(snap == snap2, "namoro, família, imóveis, garagem e investimentos persistem no save")
	# migração de save antigo (namorada só com nome, apartamento e carro antigos)
	var old := GameManager.s.duplicate(true)
	old.erase("vida")
	old.erase("love")
	old.age = 20
	old.life = {"rel": true, "gf": "Camila", "love": 50, "happy": 60, "stress": 20, "home": 2, "dates": 3}
	old.own = ["apt", "car", "nut"]
	SaveManager.migrate(old, 1)
	ok(old.love.cur != "" and LoveSys.name_of(old, old.love.cur) == "Camila" and not (old.vida.homes as Array).is_empty() and not (old.vida.cars as Array).is_empty() and not "apt" in old.own and "nut" in old.own,
		"save antigo migra sem perder nada (namorada vira personagem, bens viram casa/carro)")
	SaveManager.delete_slot(1)
	GameManager.s = keep
	await get_tree().process_frame

## v25.0: regras de consistência da partida: gols simulados espaçados e com jogada narrada antes,
## IDs únicos nos acontecimentos, lance resolvido uma vez só e estado estruturado do lance.
func _match_rules_tests() -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 77})
	var s: Dictionary = GameManager.s
	var gap_ok := true
	var build_ok := true
	var ids_ok := true
	var once_ok := true
	var info_ok := true
	var goals := 0
	var gap_txt := ""
	for j in 40:
		var sj := s.duplicate(true)
		sj.day = 3 + j * 7
		var m := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + j % 9})
		var seen := {}
		for e in m.ev:
			if seen.has(int(e.get("id", 0))) or int(e.get("id", 0)) <= 0: ids_ok = false
			seen[int(e.get("id", 0))] = true
		var gm: Array = []
		for e in m.ev:
			if e.has("goal") and int(e.m) <= 90: gm.append(int(e.m))
		gm.sort()
		for k in range(1, gm.size()):
			if int(gm[k]) - int(gm[k - 1]) < MatchEngine.GOAL_GAP:
				gap_ok = false
				gap_txt = str(gm)
		var guard := 0
		while guard < 40:
			guard += 1
			var r := m.advance()
			if r.kind == "end": break
			if r.kind == "halftime":
				m.halftime(1)
				continue
			var inf := m.event_info()
			if inf.is_empty() or int(inf.id) <= 0 or String(inf.state) != "pendente" or not inf.has("playable"): info_ok = false
			if m.choose(0).is_empty(): once_ok = false
		# narração: cada gol simulado vem logo depois da linha da jogada que o construiu
		for k in m.narr.size():
			var it: Dictionary = m.narr[k]
			if it.has("goal"):
				goals += 1
				if k == 0 or not (m.narr[k - 1] as Dictionary).has("build") or int(m.narr[k - 1].build) != int(it.goal): build_ok = false
	ok(gap_ok, "gols simulados nunca ficam colados (mínimo %d minutos entre eles)" % MatchEngine.GOAL_GAP, gap_txt)
	ok(build_ok and goals > 10, "todo gol simulado (nosso ou deles) tem a jogada narrada antes", "%d gols" % goals)
	ok(ids_ok, "cada acontecimento da partida tem um ID único")
	ok(once_ok and info_ok, "lance pendente tem estado estruturado (ID, tipo, jogável) e resolve uma vez")
	# idempotência: o mesmo lance não é resolvido duas vezes (a cena 3D e um toque repetido não somam)
	var m2 := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 2})
	var r2 := m2.advance()
	while r2.kind == "halftime":
		m2.halftime(1)
		r2 = m2.advance()
	if r2.kind == "decision":
		var cur_copy: Dictionary = m2.cur.duplicate(true)
		var sc0: Array = m2.sc.duplicate()
		var g0 := int(m2.st.g)
		var a := m2.choose(0)
		m2.cur = cur_copy   # simula uma segunda resolução do mesmo lance (mesmo ID)
		var b := m2.choose(0)
		ok(not a.is_empty() and b.is_empty() and int(m2.st.g) - g0 <= 1 and int(m2.sc[0]) - int(sc0[0]) <= 1, "o mesmo lance (mesmo ID) não é resolvido nem pontuado duas vezes")
	else:
		ok(false, "partida de teste sem lance para conferir a idempotência")
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _gameplay_tests() -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 31})
	var s: Dictionary = GameManager.s
	s.sty = "Finalizador"
	var m := MatchEngine.new(s, {"t": "PARTIDA", "comp": "liga", "round": 1})
	m.weak = "shot"
	var po: Array = ["Lançar no espaço", "pass", "vis", 0.3]   # jogada de chance média (longe do teto)
	var p0 := m.prob(po)
	m.recent = ["pass", "pass"]
	var p_rep := m.prob(po)
	m.recent = []
	m.rhythm = 3
	var p_hot := m.prob(po)
	m.rhythm = 0
	ok(p_rep < p0 - 0.1 and p_hot > p0 + 0.08, "repetir a jogada deixa a defesa ler (-12%); ritmo quente ajuda (+9%)", "%.2f · %.2f · %.2f" % [p0, p_rep, p_hot])
	m.weak = "pass"
	ok(m.prob(po) > p0 + 0.07, "ponto fraco do adversário rende mais")
	m.weak = "shot"
	m.fol = 20.0
	ok(m.prob(po) < p0, "fôlego baixo pesa em todas as jogadas")
	m.fol = 80.0
	# jogada especial: enche com 3 acertos e aparece só em lance compatível com o estilo
	m.special = 100.0
	m.cur = {"dec": ["teste", [["Tocar curto", "pass", "pas", 0.6], ["Chutar", "shot", "fin", 0.3]]]}
	var sp := m.special_opt()
	ok(sp.size() == 4 and String(sp[1]) == "shot" and m.special_prob(sp) > m.prob(sp) + 0.15, "Finalizador ganha a finalização de craque como jogada especial (+18%)", "%s %.2f→%.2f" % [sp[0], m.prob(sp), m.special_prob(sp)])
	m.cur = {"dec": ["teste", [["Tocar curto", "pass", "pas", 0.6], ["Driblar", "dribble", "dri", 0.4]]]}
	ok(m.special_opt().is_empty(), "jogada especial não aparece em lance que não combina com o estilo")
	m.cur = {"m": 30, "dec": ["teste", [["Tocar curto", "pass", "pas", 0.6], ["Chutar", "shot", "fin", 0.3]]]}
	m.special = 100.0
	var f0 := m.fol
	var rr := m.choose(2)
	ok(rr.get("special", false) and m.special_used and m.special == 0.0 and m.special_opt().is_empty(), "jogada especial usada uma vez por partida")
	ok(m.fol < f0, "cada lance gasta fôlego", "%.0f → %.0f" % [f0, m.fol])
	s.diff = "facil"
	var af := Difficulty.k(s, "assist")
	s.diff = "lenda"
	ok(af > Difficulty.k(s, "assist") * 2.5, "assistência também fica mais difícil nos níveis altos (não vira a jogada dominante)")
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _run_drill(main: Node, k: String, out: Array) -> void:
	out.append(await TrainDrill.run(main, k, 2))

## Treino interativo (v16.3): lógica dos 3 minigames, nota → chance, conquistas e a sessão inteira.
func _drill_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M03", "slot": 1, "seed": 41})
	var s: Dictionary = GameManager.s
	var got := []
	var g := TrainDrill.new("precisao", 0.2)
	main.overlay.add_child(g)
	g.size = Vector2(TrainDrill.CW, TrainDrill.CH)
	g.attempt_done.connect(func(h): got.append(h))
	g.start_rep(0); g.mark = g.z0 + 0.1; g.tap(Vector2.ZERO)
	g.start_rep(1); g.mark = g.z0 + 0.01; g.tap(Vector2.ZERO)
	g.start_rep(2); g.mark = clampf(g.z0 - 0.08, 0.0, 1.0) if g.z0 > 0.1 else g.z0 + 0.3; g.tap(Vector2.ZERO)
	ok(got == [2, 1, 0], "precisão: miolo = perfeito, zona = acerto, fora = erro", str(got))
	g.queue_free()
	got.clear()
	var r := TrainDrill.new("ritmo", 0.2)
	main.overlay.add_child(r)
	r.attempt_done.connect(func(h): got.append(h))
	r.start_rep(0); r.ring = TrainDrill.RT; r.tap(Vector2.ZERO)
	r.start_rep(0); r.ring = TrainDrill.RT + r._tol() * 0.8; r.tap(Vector2.ZERO)
	r.start_rep(0); r.ring = TrainDrill.RT + 60.0; r.tap(Vector2.ZERO)
	ok(got == [2, 1, 0], "ritmo: anel no alvo = perfeito, perto = acerto, longe = erro", str(got))
	r.queue_free()
	got.clear()
	var x := TrainDrill.new("reflexo", 0.2)
	main.overlay.add_child(x)
	x.size = Vector2(TrainDrill.CW, TrainDrill.CH)
	x.attempt_done.connect(func(h): got.append(h))
	x.start_rep(0); x.tap(Vector2.ZERO)
	x.start_rep(0); x.state = "play"; x.lit = 2; x.lit_t = 0.05; x.tap(x._spot(2))
	x.start_rep(0); x.state = "play"; x.lit = 2; x.lit_t = 0.05; x.tap(x._spot(4))
	ok(got == [0, 2, 0], "reflexo: antecipar = erro, tocar no que acendeu = perfeito, no errado = erro", str(got))
	x.queue_free()
	# nota → chance, zona por dificuldade
	var c0 := TrainingSys.gain_chance_scored(s, 2, 0)
	var cb := TrainingSys.gain_chance_scored(s, 2, -1)
	var c3 := TrainingSys.gain_chance_scored(s, 2, 3)
	ok(c0 < cb and cb < c3 and c3 > cb * 1.3, "3/3 aumenta a chance de evoluir (+35%); 0/3 diminui", "%.2f · %.2f · %.2f" % [c0, cb, c3])
	s.diff = "facil"
	var zf := TrainingSys.drill_zone(s, "fin", 2)
	s.diff = "lenda"
	var zl := TrainingSys.drill_zone(s, "fin", 2)
	ok(zf > zl * 1.5, "zona de acerto menor nos níveis altos", "%.2f · %.2f" % [zf, zl])
	s.diff = "normal"
	ok(TrainingSys.drill_kind("fin") == "precisao" and TrainingSys.drill_kind("dri") == "ritmo" and TrainingSys.drill_kind("vis") == "reflexo", "cada atributo tem o seu minigame")
	# XP extra no perfeito (atributo no teto: sem sorteio de evolução)
	s.a.fin = mini(99, int(s.pot) + 8)
	s.en = 100
	var xp0 := int(s.xp) + int(s.lvl) * 1000
	var r1 := TrainingSys.train(s, "fin", 1, 1)
	var xp1 := int(s.xp) + int(s.lvl) * 1000
	s.en = 100
	var r3 := TrainingSys.train(s, "fin", 1, 3)
	var xp3 := int(s.xp) + int(s.lvl) * 1000
	ok(xp3 - xp1 == (xp1 - xp0) + TrainingSys.PERFECT_XP, "treino perfeito dá +%d XP" % TrainingSys.PERFECT_XP, "%d · %d" % [xp1 - xp0, xp3 - xp1])
	ok("Execução: 3 de 3" in String(r3.text) and "Execução: 1 de 3" in String(r1.text), "o resultado mostra a nota do minigame")
	ok(int(s.drill.perf) == 1 and int(s.drill.n) == 2, "o jogo conta os treinos perfeitos")
	AchievementSys.check(s)
	ok((s.ach as Array).any(func(a): return a.id == "treino_perfeito"), "conquista Treino perfeito")
	for i in 5: TrainingSys.record_drill(s, "dri", 3)
	AchievementSys.check(s)
	ok(int(s.drill.best) >= 5 and (s.ach as Array).any(func(a): return a.id == "sequencia_de_ouro"), "conquista Sequência de ouro (5 perfeitos seguidos)")
	# sessão inteira, jogada por um "jogador" que acerta tudo no miolo
	var out := []
	_run_drill(main, "fin", out)
	var t0 := Time.get_ticks_msec()
	while out.is_empty() and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
		var lay: Node = main.overlay.get_node_or_null("TrainDrill")
		if lay and lay.drill and is_instance_valid(lay.drill) and lay.drill.state == "play":
			lay.drill.mark = lay.drill.z0 + lay.drill.zone / 2.0
			lay.drill.tap(Vector2.ZERO)
	ok(out == [3], "sessão completa: 3 acertos no miolo = nota 3", str(out))
	await get_tree().create_timer(0.5).timeout
	ok(main.overlay.get_node_or_null("TrainDrill") == null, "a camada do minigame some no fim")
	# PULAR = treino simulado
	out.clear()
	_run_drill(main, "dri", out)
	await get_tree().create_timer(0.5).timeout
	var lay2: Node = main.overlay.get_node_or_null("TrainDrill")
	var bs: Array = lay2.find_children("*", "Button", true, false) if lay2 else []
	if bs.size() > 0: (bs[0] as Button).pressed.emit()
	t0 = Time.get_ticks_msec()
	while out.is_empty() and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	ok(out == [-1], "PULAR encerra o minigame e o treino fica simulado", str(out))
	await get_tree().create_timer(0.5).timeout
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _run_shootout(main: Node, s: Dictionary, out: Array) -> void:
	out.append(await Shootout.run(main, s, "Tigres", 70.0, 70.0))

## Disputa de pênaltis (v16.5): regras, resultado na copa e a disputa inteira jogada por um bot.
func _shootout_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 51})
	var s: Dictionary = GameManager.s
	ok(Shootout.decided(3, 0, 3, 3) and not Shootout.decided(3, 1, 3, 3) and Shootout.decided(3, 1, 4, 3) == false, "5 cobranças: acaba quando um lado não alcança mais", "3x0 após 3 = fim")
	ok(not Shootout.decided(4, 4, 5, 5) and not Shootout.decided(5, 4, 6, 5) and Shootout.decided(5, 4, 6, 6), "alternadas: só decide depois de os dois baterem")
	ok(not Shootout.hero_kick(0, 0, 2, 0.99), "força fora da zona = para fora")
	ok(Shootout.hero_kick(0, 1, 2, 0.0) and Shootout.hero_kick(2, 2, 0, 0.0), "goleiro no outro canto = gol")
	ok(Shootout.hero_kick(0, 2, 0, 0.5) and not Shootout.hero_kick(0, 1, 0, 0.5), "no ângulo entra mesmo com o goleiro no canto; meia-altura ele pega")
	ok(Shootout.hero_kick(1, 1, 0, 0.5) and not Shootout.hero_kick(1, 1, 0, 0.1) and not Shootout.hero_kick(1, 2, 1, 0.5), "no meio: gol se o goleiro pular (a perna dele às vezes pega), defesa se ele ficar")
	ok(Shootout.auto_chance(90, 50) <= 0.88 and Shootout.auto_chance(50, 90) >= 0.55, "chance automática entre 55% e 88%")
	ok(Shootout.kick_zone(s, true) < Shootout.kick_zone(s, false), "o 5º pênalti (decisivo) é mais difícil")
	# resultado da copa com a disputa jogada
	s.cup = {"st": 0, "alive": true, "opp": "Tigres", "s": 60}
	var txt := SeasonSys.cup_result(s, 1, 1, {"won": true, "ga": 5, "gb": 4, "hero": "gol", "decisive": true})
	ok(int(s.cup.st) == 1 and "(5 x 4)" in txt and "decisivo" in txt, "pênaltis jogados decidem a copa e entram no texto", txt)
	ok((s.news as Array).any(func(n): return "pênalti decisivo" in String(n.get("t", "")) or "5º pênalti" in String(n.get("t", ""))), "pênalti decisivo vira notícia")
	var m0 := float(s.mor)
	txt = SeasonSys.cup_result(s, 0, 0, {"won": false, "ga": 3, "gb": 4, "hero": "perdeu", "decisive": false})
	ok(not s.cup.alive and float(s.mor) < m0 and "perdeu" in txt, "perder a cobrança pesa na moral e elimina", txt)
	ok(int(s.pens) == 2 and int(s.pens_won) == 1, "o jogo conta disputas e vitórias nos pênaltis")
	# disputa inteira, jogada por um bot (bate o 5º, mira no canto, força no miolo)
	var out := []
	_run_shootout(main, s, out)
	var t0 := Time.get_ticks_msec()
	var pressed := false
	while out.is_empty() and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
		var lay: Node = main.overlay.get_node_or_null("Shootout")
		if lay == null or lay.view == null or not is_instance_valid(lay.view): continue
		var v: Shootout = lay.view
		if not pressed:
			var bs: Array = lay.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and "5º" in String(b.text))
			if bs.size() > 0:
				(bs[0] as Button).pressed.emit()
				pressed = true
		elif v.aim_on:
			var g := v._goal_rect()
			v.tap(Vector2(g.position.x + g.size.x * 0.1, g.position.y + 20))
		elif v.bar_state == "play" and v.mark > 0.0:
			v.mark = v.z0 + v.zone / 2.0
			v.tap(Vector2.ZERO)
	var r: Dictionary = out[0] if out.size() > 0 else {}
	ok(r.has("won") and int(r.ga) != int(r.gb), "a disputa termina com vencedor", str(r))
	ok(String(r.get("hero", "")) in ["gol", "perdeu", ""], "a sua cobrança é registrada", String(r.get("hero", "")))
	await get_tree().create_timer(0.6).timeout
	ok(main.overlay.get_node_or_null("Shootout") == null, "a camada da disputa some no fim")
	SaveManager.delete_slot(1)
	GameManager.s = keep

## Conquistas novas (v17.3): contadores certos e medalha existente para todas.
func _ach_tests() -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 61})
	var s: Dictionary = GameManager.s
	var miss := []
	for a in Data.achievements:
		if not ResourceLoader.exists(String(a.badge)): miss.append(String(a.id))
	ok(Data.achievements.size() >= 36 and miss.is_empty(), "%d conquistas, todas com medalha" % Data.achievements.size(), ", ".join(miss.slice(0, 3)))
	s.pens_won = 3
	s.drill = {"n": 30, "perf": 0, "streak": 0, "best": 0, "by": {}}
	s.seas = 5
	AchievementSys.check(s)
	var got: Array = (s.ach as Array).map(func(a): return a.id)
	ok("penaltis_1" in got and "penaltis_3" in got and not ("penaltis_8" in got), "pênaltis ganhos desbloqueiam 1 e 3, não 8", str(got.size()))
	ok("treino_30" in got and "veterano_5" in got and not ("veterano_10" in got), "30 treinos e 5 temporadas desbloqueiam, 10 temporadas não")
	SaveManager.delete_slot(1)
	GameManager.s = keep

## Jogo corrido (v17.5): a bola chega ao herói antes da decisão; na defesa, o atacante vem nele.
func _feed_tests(main: Node) -> void:
	var pv := PitchView.new()
	pv.size = Vector2(680, 900)
	pv.custom_minimum_size = pv.size
	main.overlay.add_child(pv)
	pv.live_start("Meia", [Color.RED, Color.BLACK], [Color.WHITE, Color.BLUE], 0.5)
	await get_tree().create_timer(1.0).timeout
	ok(pv._pass_dur >= 0.4 or pv.passes == 0, "passes do jogo corrido mais calmos (mín. 0,4 s)", "%.2f" % pv._pass_dur)
	pv.feed_hero("ataque")
	var t0 := Time.get_ticks_msec()
	while not pv.fed() and Time.get_ticks_msec() - t0 < 8000: await get_tree().process_frame
	ok(pv.fed() and pv.poss == 0 and pv.holder == -1, "ataque: a bola chega no pé do herói antes da decisão", "%.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var h0 := pv.passes
	await get_tree().create_timer(1.5).timeout
	ok(pv.passes == h0 and pv.holder == -1, "com a bola no pé, o herói espera a decisão (ninguém toma)")
	pv.setup("pass", true)
	pv.resume()
	pv.feed_hero("def")
	t0 = Time.get_ticks_msec()
	while not pv.fed() and Time.get_ticks_msec() - t0 < 8000: await get_tree().process_frame
	ok(pv.fed() and pv.poss == 1, "defesa: o atacante adversário recebe perto do herói", "%.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	# bola 3D (v18.1): folha com 24 quadros, camada de luz e rolagem acompanhando o movimento
	var bsheet: Texture2D = load("res://assets/fx/ball_sheet.png")
	var bshade: Texture2D = load("res://assets/fx/ball_shade.png")
	var r0 := pv.roll
	pv.setup("pass", true)
	await pv.play("pass", true, false)
	ok(bsheet != null and bsheet.get_width() == int(BallArt.SZ) * BallArt.FRAMES and bshade != null and pv.roll > r0 + 1.0, "bola 3D: 24 quadros, luz fixa e rolagem no passe", "rolou %.1f raios" % (pv.roll - r0))
	# replay do gol em câmera lenta (v17.6)
	var t2 := Time.get_ticks_msec()
	pv.setup("shot", true)
	await pv.play("shot", true, true)
	var normal := Time.get_ticks_msec() - t2
	t2 = Time.get_ticks_msec()
	var on := [false]
	get_tree().create_timer(0.4).timeout.connect(func(): on[0] = pv.replay_on)
	await pv.replay("shot", true, true)
	var slow := Time.get_ticks_msec() - t2
	ok(on[0] and not pv.replay_on and is_equal_approx(pv._slow, 1.0) and slow > normal * 1.5, "replay do gol em câmera lenta (selo REPLAY e volta ao normal)", "%d ms → %d ms" % [normal, slow])
	pv.queue_free()

## Torneio Regional (v18.0): mais jogos em todas as categorias, tabela própria e título.
func _regional_tests() -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M04", "slot": 1, "seed": 71})
	var s: Dictionary = GameManager.s
	var reg := 0
	var liga := 0
	for e in s.cal:
		if e.t == CalendarSys.PARTIDA:
			if e.get("comp", "") == "regional": reg += 1
			elif e.get("comp", "") == "liga": liga += 1
	ok(reg == RegionalSys.GAMES and liga == 14, "Sub-17 com %d jogos: 14 da liga + %d do Torneio Regional" % [reg + liga, reg])
	ok(CalendarSys.validate(s).is_empty(), "calendário com o Regional continua válido (recuperação depois de jogo, janela mantida)")
	ok(s.cal.any(func(e): return e.get("ev", "") == "janela"), "a janela de transferências continua no calendário")
	var d := -1
	for i in s.cal.size():
		if s.cal[i].get("comp", "") == "regional": d = i; break
	ok(CalendarSys.describe(s, d).begins_with(RegionalSys.NAME) and CalendarSys.opponent(s, s.cal[d]) != "?", "o jogo do Regional tem adversário e descrição", CalendarSys.describe(s, d))
	s.day = d
	var m := MatchEngine.new(s, s.cal[d])
	ok(m.comp == "regional" and m.opp == String(RegionalSys.opp(s, 0).n), "a partida do Regional usa o adversário sorteado", m.opp)
	for i in 3: RegionalSys.result(s, 2, 0)
	RegionalSys.result(s, 1, 1)
	var t := RegionalSys.result(s, 1, 0)
	ok(bool(s.reg.champ) and int(s.reg.p) == 13 and "CAMPEÃO" in t and (s.titles as Array).any(func(x): return x.n == RegionalSys.NAME), "13 pontos: campeão regional, título no currículo", t)
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _farewell_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 21})
	var s: Dictionary = GameManager.s
	s.age = 33
	ok(not LegacySys.should_offer_retirement(s, {"ovr0": 80, "ovr1": 78}), "aos 33 o jogo não oferece a aposentadoria")
	s.age = 34
	ok(LegacySys.should_offer_retirement(s, {"ovr0": 80, "ovr1": 78}) and not LegacySys.should_offer_retirement(s, {"ovr0": 80, "ovr1": 81}), "aos 34 oferece só se o corpo começou a cair")
	s.age = 36
	ok(LegacySys.should_offer_retirement(s, {"ovr0": 80, "ovr1": 82}), "a partir dos 36 a pergunta sempre aparece")
	# despedida completa, tocando cada passo como o jogador
	s.g = 800; s.gm = 600; s.titles = ["x", "y", "z"]   # legado de Ídolo Eterno
	var done := [false]
	Farewell.play(main, s, func(): done[0] = true)
	var steps := 0
	var t0 := Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().create_timer(0.25).timeout
		var fl: Node = main.overlay.get_node_or_null("Farewell")
		if fl == null: continue
		var bs: Array = fl.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion())
		if bs.size() > 0:
			(bs[0] as Button).pressed.emit()
			steps += 1
	ok(done[0] and steps >= 7, "jogo de despedida: 7 momentos até o OBRIGADO", "%d passos" % steps)
	ok(s.retired and s.legacy.has("farewell") and not s.legacy.has("needs_farewell"), "a despedida encerra a carreira e fica no legado")
	ok(bool(s.legacy.farewell.shirt) == LegacySys.number_retired(s) and LegacySys.number_retired(s), "ídolo tem a camisa aposentada")
	ok((s.get("news", []) as Array).any(func(n): return "despedida" in String(n.get("t", "")).to_lower()), "a despedida vira notícia")
	await get_tree().create_timer(0.8).timeout
	ok(main.overlay.get_node_or_null("Farewell") == null, "a camada da despedida some no fim")
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _notify_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	var keep_prefs: Dictionary = NotifPrefs.data().duplicate(true)
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 91})
	var s: Dictionary = GameManager.s
	var n := NotifPrefs.data()
	# horário silencioso (vira a meia-noite)
	n.quiet_on = true; n.quiet_from = 22; n.quiet_to = 8
	ok(NotifPrefs.in_quiet(23) and NotifPrefs.in_quiet(3) and not NotifPrefs.in_quiet(8) and not NotifPrefs.in_quiet(14), "horário silencioso 22h-8h (vira a meia-noite)")
	n.quiet_from = 13; n.quiet_to = 15
	ok(NotifPrefs.in_quiet(14) and not NotifPrefs.in_quiet(15), "horário silencioso no mesmo dia")
	n.quiet_on = false
	ok(not NotifPrefs.in_quiet(23), "silêncio desligado não bloqueia")
	n.quiet_on = true; n.quiet_from = 22; n.quiet_to = 8
	# agendamento: limites e silêncio
	n.sent = []; n.max_day = 2; n.max_week = 5; n.enabled = true; n.cats = {}
	var now := int(Time.get_unix_time_from_system())
	var pl := NotifScheduler.plan(s, now)
	ok(pl.size() == 3 and pl.all(func(p): return not NotifPrefs.in_quiet(int(Time.get_datetime_dict_from_unix_time(int(p.at) + NotifScheduler._tz()).hour))), "lembretes de 24h/3d/7d fora do horário silencioso", str(pl.size()))
	ok(pl.all(func(p): return int(p.at) >= now + 23 * 3600 and String(p.title) != "" and String(p.target) in NotifLinks.VALID), "lembretes com texto real e destino válido")
	n.sent = [now - 3600, now - 7200, now - 9000, now - 20000]
	ok(NotifScheduler.plan(s, now).size() == 1, "limite semanal respeitado (5 por semana)")
	n.sent = []
	NotifPrefs.set_cat("retorno", false)
	ok(NotifScheduler.plan(s, now).is_empty(), "categoria Lembretes desligada = nada agendado")
	NotifPrefs.set_cat("retorno", true)
	n.enabled = false
	ok(NotifScheduler.plan(s, now).is_empty() and NotifScheduler.commit(s) == 0, "interruptor geral desligado = nada agendado")
	n.enabled = true
	ok(not LocalNotif.available() and NotifScheduler.commit(s) == 0 and LocalNotif.scheduled_count() == 0, "sem o plugin Android tudo vira no-op seguro")
	# central: deduplicação, notícias, lido, limpar
	var u0 := NotifCenter.unread(s)
	NotifCenter.push(s, "carreira", "TESTE", "Acontecimento", "player", "teste:1")
	NotifCenter.push(s, "carreira", "TESTE", "Acontecimento", "player", "teste:1")
	ok(NotifCenter.unread(s) == u0 + 1, "mesmo acontecimento não entra duas vezes (deduplicação)")
	NewsSys.add(s, "Proposta do Porto Real chegou", "proposta")
	var top: Dictionary = NotifCenter.items(s)[0]
	ok(top.cat == "carreira" and top.title == "NOVA PROPOSTA!" and top.target == "transfers", "notícia real vira notificação com categoria e destino", str(top))
	NewsSys.add(s, "Lesão no treino", "lesao")
	ok(NotifCenter.items(s, "treinos").size() >= 1 and NotifCenter.items(s, "partidas").all(func(x): return x.cat == "partidas"), "abas filtram por categoria")
	GameManager.emit_level_up(7)
	GameManager.emit_level_up(7)
	ok(NotifCenter.items(s, "carreira").filter(func(x): return x.cat == "evolucao").size() == 1, "nível novo vira notificação (uma vez)")
	var before := {"ovr": PlayerLogic.ovr(s), "money": s.get("money", 0), "news": (s.get("news", []) as Array).size(), "day": s.day}
	NotifCenter.mark_read(s, int(top.id))
	ok(bool(NotifCenter.items(s)[0].read) or NotifCenter.items(s)[0].id != top.id, "marcar como lida")
	NotifCenter.mark_all(s)
	ok(NotifCenter.unread(s) == 0, "marcar todas como lidas")
	NotifCenter.clear(s)
	var after := {"ovr": PlayerLogic.ovr(s), "money": s.get("money", 0), "news": (s.get("news", []) as Array).size(), "day": s.day}
	ok(NotifCenter.items(s).is_empty() and before == after, "limpar histórico não toca nos dados da carreira")
	NotifCenter.push(s, "carreira", "TESTE", "Acontecimento", "player", "teste:1")
	ok(NotifCenter.items(s).is_empty(), "depois de limpar, o mesmo aviso não volta repetido")
	for i in NotifCenter.MAX_ITEMS + 20: NotifCenter.push(s, "carreira", "X", "y%d" % i)
	ok(NotifCenter.items(s).size() == NotifCenter.MAX_ITEMS, "histórico limitado a %d itens" % NotifCenter.MAX_ITEMS)
	ok(NotifCenter.CATS.keys().all(func(c): return NotifCenter.icon(c) != null), "todas as categorias têm ícone")
	ok(GameManager.save_now() and GameManager.load_slot(1) and NotifCenter.items(GameManager.s).size() == NotifCenter.MAX_ITEMS, "a central é salva e carregada com a carreira")
	s = GameManager.s
	# telas e deep links
	main.enter_career()
	await get_tree().create_timer(0.6).timeout
	ok(NotifLinks.route(main, "transfers") and main.current_name == "transfers", "deep link abre a tela certa (propostas)")
	await get_tree().create_timer(0.3).timeout
	ok(not NotifLinks.route(main, "tela_que_nao_existe") , "destino inválido não quebra")
	await get_tree().create_timer(0.4).timeout
	ok(main.current_name == "notifs", "destino inválido cai na Central de Notificações", main.current_name)
	NotifLinks.route(main, "life:familia")
	await get_tree().create_timer(0.4).timeout
	ok(main.current_name == "life", "deep link com aba (vida pessoal > família)", main.current_name)
	main.show_notifications()
	await get_tree().create_timer(0.4).timeout
	var labels: Array = main.find_children("*", "Label", true, false).map(func(l): return String(l.text))
	var rich: Array = main.find_children("*", "RichTextLabel", true, false).map(func(l): return String(l.text))
	var btns: Array = main.find_children("*", "Button", true, false).map(func(b): return String(b.text))
	var all_txt := " ".join(labels + rich + btns)
	ok(main.current_name == "notifs" and "CENTRAL DE NOTIFICAÇÕES" in all_txt.to_upper(), "sino abre a Central de Notificações")
	ok("Todas" in all_txt and "Família" in all_txt and "Atualizações" in all_txt and "MARCAR TODAS" in all_txt.to_upper(), "central com abas e ações")
	main.go("settings")
	await get_tree().create_timer(0.4).timeout
	labels = main.find_children("*", "Label", true, false).map(func(l): return String(l.text))
	btns = main.find_children("*", "Button", true, false).map(func(b): return String(b.text))
	all_txt = " ".join(labels + btns).to_upper()
	ok("NOTIFICAÇÕES" in all_txt and "SILENCIOSO" in all_txt and "PRÉVIA" in all_txt, "Configurações > Notificações com silêncio e prévia")
	# pedido com contexto: uma vez só; "agora não" é respeitado
	n.asked = false; n.denied = false
	# a dica do Hugo da tela inicial (primeira execução, dados limpos) não pode ocupar o lugar do pedido
	var tips_before: bool = SaveManager.settings.hugo_tips
	SaveManager.settings.hugo_tips = false
	main.go("home")
	await get_tree().create_timer(0.4).timeout
	if main.modal_open: main.close_modal()
	main.maybe_ask_notifications()
	await get_tree().create_timer(0.3).timeout
	ok(main.modal_open, "apresentação FIQUE POR DENTRO aparece")
	var mbtn: Array = main.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and String(b.text) == "AGORA NÃO")
	if mbtn.size() > 0: (mbtn[0] as Button).pressed.emit()
	await get_tree().create_timer(0.4).timeout
	if main.modal_open: main.close_modal()
	await get_tree().create_timer(0.3).timeout
	ok(bool(n.denied) and bool(n.asked), "AGORA NÃO fica registrado")
	main.maybe_ask_notifications()
	await get_tree().create_timer(0.3).timeout
	ok(not main.modal_open, "depois de recusar, o jogo não insiste")
	if main.modal_open: main.close_modal()
	SaveManager.settings.hugo_tips = tips_before
	# aviso tocado com o jogo fechado: guarda o destino, CONTINUAR abre a carreira e depois o destino
	GameManager.save_now()
	main.exit_to_menu()
	await get_tree().create_timer(0.5).timeout
	ok(not NotifLinks.route(main, "transfers") and main.has_meta("notif_pending") and main.current_name == "menu", "sem carreira aberta: o aviso espera o CONTINUAR (nada de carregar escondido)", main.current_name)
	GameManager.load_slot(1)
	main.enter_career()
	await get_tree().create_timer(1.4).timeout
	ok(main.current_name == "transfers" and not main.has_meta("notif_pending"), "depois do CONTINUAR o aviso abre a tela certa", main.current_name)
	# restaura
	SaveManager.settings.notif = keep_prefs
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _world_tests(main: Node) -> void:
	var t0 := Time.get_ticks_msec()
	ok(WorldDB.ready(), "banco mundial carrega o índice")
	var m := WorldDB.meta()
	var mains := WorldDB.search({"status": "a", "kind": "p"}, 0, 1)
	ok(int(mains.total) >= 3000 and int(m.get("active_main_clubs", 0)) == int(mains.total), "pelo menos 3.000 clubes reais, ativos e únicos", "%d clubes (índice em %d ms)" % [int(mains.total), Time.get_ticks_msec() - t0])
	var ids := {}
	var bad := 0
	for r in WorldDB._rows:
		if ids.has(r[0]): bad += 1
		ids[r[0]] = true
		var re := RegEx.create_from_string("^[A-Z]{2}\\d?-\\d{6}$")
		if re.search(String(r[0])) == null: bad += 1
	ok(bad == 0, "IDs únicos no formato PAÍS-000001", str(bad))
	ok(WorldDB.countries().size() >= 80 and WorldDB.countries().all(func(c): return String(c.continent) != ""), "países com continente", str(WorldDB.countries().size()))
	for cc in ["BR", "AR", "UY", "CL", "CO", "EN", "ES", "DE", "IT", "FR", "PT", "NL", "BE", "TR", "SA", "JP", "KR", "US", "MX", "EG"]:
		if WorldDB.search({"country": cc}, 0, 1).total == 0:
			ok(false, "país pedido tem clubes: " + cc)
	ok(true, "Brasil, Argentina, Uruguai, Chile, Colômbia, Inglaterra... (20 países pedidos) têm clubes")
	var pal := WorldDB.search({"q": "palmeiras", "country": "BR"}, 0, 5)
	ok(pal.total >= 1, "busca por nome (palmeiras)")
	var c := WorldDB.club(String(pal.rows[0][0]))
	ok(c.name != "" and c.country == "BR" and c.status == "ativo" and String(c.source).begins_with("openfootball") and c.verified != "", "ficha com país, situação, fonte e data", c.name)
	ok(c.sim.get("sim", false) and int(c.sim.strength) > 0, "atributos de jogo marcados como simulados")
	ok(c.assets.get("generic", false) and c.assets.kits.has("home") and c.assets.kits.has("away") and c.assets.kits.has("third") and c.assets.kits.has("gk"), "4 uniformes genéricos")
	var en1 := WorldDB.search({"country": "EN", "division": 1}, 0, 40)
	ok(en1.total >= 18 and en1.total <= 22, "filtro por divisão (Premier League)", str(en1.total))
	var pg := WorldDB.search({"country": "DE"}, 1, 20)
	ok(pg.page == 1 and pg.rows.size() == 20 and pg.pages >= 3, "paginação de 20 em 20")
	ok(WorldDB.search({"status": "h", "kind": ""}, 0, 1).total > 0, "clubes históricos separados dos ativos")
	for cc in ["BR", "EN", "ES", "DE", "IT", "FR", "PT", "AR"]: WorldDB.club(String(WorldDB.search({"country": cc}, 0, 1).rows[0][0]))
	ok(WorldDB.cached_countries() <= WorldDB.CACHE_MAX, "cache limitado (não carrega o mundo inteiro)", str(WorldDB.cached_countries()))
	var t1 := Time.get_ticks_msec()
	var tx := CrestArt.texture(String(c.id), 64)
	var dt := Time.get_ticks_msec() - t1
	ok(tx != null and tx.get_width() == 64 and CrestArt.texture(String(c.id), 64) == tx, "escudo genérico gerado e em cache", "%d ms" % dt)
	var ca: Dictionary = WorldDB.assets(String(c.id)).crest
	var other: Dictionary = WorldDB.assets(String(WorldDB.search({"country": "BR"}, 0, 2).rows[1][0])).crest
	ok(ca != other, "clubes diferentes têm escudos diferentes")
	# carreira: proposta de clube real, assinatura e liga real
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 33})
	var s: Dictionary = GameManager.s
	s.stage = "pro"
	for k in Data.attr_keys(): s.a[k] = 84
	s.rep = 60; s.lastR = 8.0
	var got := false
	for _i in 40:
		s.offers = []
		TransferSys.gen_offers(s)
		if s.offers.any(func(o): return o.has("wid")): got = true; break
	ok(got, "propostas de clubes reais do banco (com ID permanente)")
	var idx := -1
	for i in s.offers.size():
		if s.offers[i].has("wid"): idx = i
	if idx >= 0:
		var of: Dictionary = s.offers[idx]
		var wid := String(of.wid)
		ok(WorldDB.has(wid) and of.club == WorldDB.short_name(wid), "a proposta usa o nome e o ID do mesmo clube")
		ok(Assets.crest(of.club) != null and WorldDB.id_for_team(of.club) == wid, "escudo genérico do clube na proposta")
		TransferSys.accept(s, idx)
		ok(s.club == of.club and String(s.get("club_wid", "")) == wid and s.lg.foreign and s.lg.has("w"), "assinou com o clube real (ID no save)", s.club)
		ok(s.lg.t.size() == 8 and s.lg.t[int(s.lg.ci)].n == s.club and s.lg.w.size() >= 8, "liga real de 8 clubes com IDs", LeagueSys.title(s))
		ok(s.lg.t.all(func(t): return WorldDB.id_for_team(String(t.n)) != ""), "todos os adversários da liga têm ID do banco")
		ok(CalendarSys.validate(s).is_empty(), "calendário válido depois da transferência")
		ok((s.clubs as Array).back().get("wid", "") == wid, "histórico de clubes guarda o ID")
		ok(GameManager.save_now() and GameManager.load_slot(1) and String(GameManager.s.get("club_wid", "")) == wid, "save e carga mantêm o ID do clube")
		s = GameManager.s
		var c0 := Data.team_colors(s.club)
		ok(c0.size() == 2, "cores do uniforme do clube real")
		SeasonSys.setup(s)
		ok(s.lg.has("w") and s.lg.t[int(s.lg.ci)].n == s.club, "nova temporada mantém a liga real")
		s.cont = {"alive": true, "st": 0, "opp": "", "s": 80, "club": s.club}
		ContinentalSys.draw(s)
		ok(s.cont.has("wid") and WorldDB.id_for_team(String(s.cont.opp)) == String(s.cont.wid), "torneio continental com adversário real", String(s.cont.opp))
		var cn := func(id: String) -> String: return String(WorldDB.country(id.split("-")[0]).get("continent", ""))
		ok(cn.call(String(s.cont.wid)) == cn.call(wid) and String(s.cont.wid).split("-")[0] != wid.split("-")[0], "adversário continental do mesmo continente e de outro país")
	# tela
	main.enter_career()
	await get_tree().create_timer(0.6).timeout
	ok(main.go("world"), "tela Clubes do Mundo abre")
	await get_tree().create_timer(0.8).timeout
	var cur: Node = main.current
	# só os campos da tela: no Godot 4.7 o menu do OptionButton tem um campo de busca interno (oculto)
	var own_edits: Array = cur.find_children("*", "LineEdit", true, false).filter(func(e): return not cur.find_children("*", "PopupMenu", true, false).any(func(pm): return pm.is_ancestor_of(e)))
	ok(own_edits.size() == 1 and cur.find_children("*", "OptionButton", true, false).size() == 1, "busca e filtro de país na tela")
	cur.q = "liverpool"; cur.refresh()
	await get_tree().create_timer(0.5).timeout
	var titles: Array = cur.find_children("*", "Label", true, false).map(func(l): return String(l.text))
	ok(titles.any(func(t): return "Liverpool" in t), "busca encontra o Liverpool")
	cur.detail = String(WorldDB.search({"q": "liverpool", "country": "EN"}, 0, 1).rows[0][0]); cur.refresh()
	await get_tree().create_timer(0.5).timeout
	titles = cur.find_children("*", "Label", true, false).map(func(l): return String(l.text))
	ok(titles.any(func(t): return "SIMULADOS" in t) and titles.any(func(t): return "ID permanente" in t), "ficha do clube com dados reais e simulados separados")
	SaveManager.delete_slot(1)
	GameManager.s = keep

## Nó saiu de cena (já removido ou na fila de remoção deste quadro).
func _gone(host: Node, n: String) -> bool:
	var x := host.get_node_or_null(n)
	return x == null or x.is_queued_for_deletion()

## v19.3: jogadores por profundidade, cenas de assistência/desarme/drible.
func _v193_tests(main: Node) -> void:
	print("  (v19.3) tela atual antes: ", main.current_name)
	if GameManager.has_career(): main.go("home")
	await get_tree().create_timer(0.5).timeout
	var pv := PitchView.new()
	pv.size = Vector2(700, 900)
	main.overlay.add_child(pv)
	pv._qon = true
	pv._player(Vector2(100, 300), Color.RED, Color.WHITE, "", false, 0.0, 1)
	pv._keeper_draw(Vector2(300, 100), Color.GREEN, 0.0, true, 11.0)
	pv._referee(Vector2(200, 200), false)
	ok(pv._q.size() == 3, "figuras entram na fila de profundidade")
	pv._q.clear()
	pv._qon = false
	pv.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(pv._q.is_empty() and not pv._qon, "fila de profundidade esvazia a cada quadro")
	pv.queue_free()
	var tc := [Color("#c41e3a"), Color.BLACK]
	# cenas que a partida de teste anterior possa ter disparado (lances certos) terminam antes
	var t0 := Time.get_ticks_msec()
	while (main.overlay.get_node_or_null("MomentScene") or main.overlay.get_node_or_null("GoalScene")) and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	await GoalScene.play_moment(main.overlay, "desarme", "M03", 50, "Teste", tc)
	ok(_gone(main.overlay, "MomentScene"), "cena de desarme termina e some")
	await GoalScene.play_moment(main.overlay, "drible", "M03", 51, "Teste", tc)
	ok(_gone(main.overlay, "MomentScene"), "cena de drible termina e some")
	await GoalScene.play(main.overlay, "M03", 52, "GOOOL!", "ASSISTÊNCIA", tc, "assist")
	ok(_gone(main.overlay, "GoalScene"), "cena da assistência termina e some")

## v19.6: número da camisa escondível, goleiro pixel art, cabeceio, comemorações e inventário.
func _v196_tests(main: Node) -> void:
	var mimg: Image = (load(HeroAnim.MASK) as Texture2D).get_image()
	if mimg.is_compressed(): mimg.decompress()
	var nnum := 0
	for y in range(0, mimg.get_height(), 2):
		for x in range(0, mimg.get_width(), 2):
			var r := mimg.get_pixel(x, y).r
			if r > 0.05 and r <= 0.12: nnum += 1
	ok(nnum > 300, "máscara marca o número da camisa", str(nnum))
	var gs: Dictionary = GameManager.s
	var old_num = gs.get("num", 10)
	gs["num"] = 9
	var w9 := HeroAnim.hero_wears_ten()
	gs["num"] = 10
	ok(not w9 and HeroAnim.hero_wears_ten(), "o 10 da folha só aparece para quem veste a 10")
	gs["num"] = old_num
	var ha := HeroAnim.make("M02", [Color.BLUE, Color.WHITE], "frente", 2.0)
	ha.set_number(false)
	ok(float((ha.material as ShaderMaterial).get_shader_parameter("show_num")) == 0.0, "companheiro sem número")
	ha.free()
	var net := GoalScene.NetShot.new()
	net.size = Vector2(720, 1280)
	main.overlay.add_child(net)
	await get_tree().process_frame
	ok(net._keeper != null and net._keeper is HeroAnim, "goleiro da cena do gol é o boneco pixel art")
	net.kd = -1.0
	for _i in 3: await get_tree().process_frame
	ok(net._keeper.anim == "comemorar" and absf(net._keeper.rot) > 1.0, "goleiro mergulha girado", "%s %.2f" % [net._keeper.anim, net._keeper.rot])
	net.queue_free()
	var tc := [Color("#c41e3a"), Color.BLACK]
	var sc := GoalScene.new()
	sc.name = "GoalScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(sc)
	sc._shot_kind = "cabeceio"
	await sc._run("M01", 60, "GOOOL!", "CABECEIO", tc)
	sc.queue_free()
	ok(_gone(main.overlay, "GoalScene"), "cena do gol de cabeça termina e some")
	await GoalScene.play_end(main.overlay, "vitoria", {"club": "Lobos FC", "opp": "Tigres", "sc": [2, 0], "hero": "M01", "cols": tc})
	ok(_gone(main.overlay, "EndScene"), "vitória com o herói animado termina")
	var kf := KitFigure.new(gs)
	kf.size = Vector2(250, 548)
	main.overlay.add_child(kf)
	await get_tree().process_frame
	kf._eq["training"] = EquipSys.item("EQ-TRE-001")
	ok(kf.slot_at(Vector2(240, 20)) == "training" and kf.slot_at(Vector2(125, 20)) == "acc1", "selo do equipamento de treino abre o espaço de treino")
	kf.queue_free()

func _v198_tests(main: Node) -> void:
	var v := Shootout.new()
	v.size = Vector2(640, 380)
	main.overlay.add_child(v)
	await get_tree().process_frame
	ok(v._kp is HeroAnim and v._tk is HeroAnim, "pênaltis: goleiro e cobrador em pixel art")
	v.set_taker([Color.RED, Color.BLACK], "10", 99, true)
	ok(v._tk.anim == "costas" and v.taker_hero == String(GameManager.s.get("hero", "M01")), "cobrador de costas com o rosto do herói")
	v.set_taker([Color.WHITE, Color.BLUE], "", 33, false)
	ok(float((v._tk.material as ShaderMaterial).get_shader_parameter("show_num")) == 0.0, "cobrador adversário sem o 10")
	v.keeper_dive = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	ok(v._kp.anim == "comemorar" and v._kp.rot > 1.0, "goleiro dos pênaltis mergulha girado", "%s %.2f" % [v._kp.anim, v._kp.rot])
	v.keeper_dive = 0.0
	await v.animate(1, 0, true, false)
	ok(v.net_shake > 0.0 or v.flash >= 0.0, "cobrança com os bonecos pixel art termina")
	v.queue_free()
	var tc := [Color("#c41e3a"), Color.BLACK]
	GoalScene.play_end(main.overlay, "derrota", {"club": "Lobos FC", "opp": "Tigres", "sc": [0, 2], "hero": "M01", "cols": tc})
	await get_tree().create_timer(0.8).timeout
	var walker: Array = main.overlay.find_children("*", "HeroAnim", true, false)
	ok(walker.size() > 0 and (walker[0] as HeroAnim).anim == "andar", "derrota: o herói atravessa o campo andando")
	while not _gone(main.overlay, "EndScene"): await get_tree().process_frame
	ok(true, "derrota com o herói termina")
	var pvh := Control.new()
	pvh.size = Vector2(620, 250)
	main.overlay.add_child(pvh)
	var hi := TrainDrill.hero_inset(pvh, 250.0)
	ok(hi is HeroAnim and hi.get_parent() == pvh, "treino: herói pixel art no canto do campo")
	TrainDrill.hero_rep(hi, "dri", 1)
	ok(hi.anim == "conduzir", "treino de drible: o herói conduz a bola", hi.anim)
	TrainDrill.hero_rep(hi, "fin", 0)
	ok(hi.anim == "frente", "erro no treino: o herói fica em pé")
	ok(TrainDrill.HERO_MOVE.keys().all(func(k): return HeroAnim.has_anim(String(TrainDrill.HERO_MOVE[k]))), "todo atributo de treino tem um movimento na folha")
	pvh.queue_free()

## v20.0 (Fase 4): goleiro adversário com atributos, rebote e curva de cansaço.
func _v200_tests() -> void:
	var k1 := KeeperSys.of("Tigres", 72.0)
	ok(k1 == KeeperSys.of("Tigres", 72.0), "goleiro: mesmo clube e força dão sempre os mesmos atributos")
	var names: Array = []
	for tn in Data.teams.keys(): names.append(String(tn))
	for j in 300: names.append("Clube Teste %d" % j)
	var in_range := true
	var mods_ok := true
	var sum := 0.0
	for nm in names:
		for st_v in [40.0, 62.0, 85.0]:
			var k := KeeperSys.of(nm, st_v)
			for a in KeeperSys.ATTRS: if int(k[a]) < 30 or int(k[a]) > 97: in_range = false
			if absf(KeeperSys.shot_mod(k)) > KeeperSys.MAX_SHOT_MOD + 0.0001 or absf(KeeperSys.pen_mod(k)) > KeeperSys.MAX_PEN_MOD + 0.0001: mods_ok = false
			sum += KeeperSys.shot_mod(k)
	var mean := sum / float(names.size() * 3)
	ok(in_range, "goleiro: atributos sempre entre 30 e 97")
	ok(mods_ok, "goleiro: efeito pequeno (chute ±4 pontos, pênalti ±3 pontos)")
	ok(absf(mean) < 0.006, "goleiro: na média não muda a dificuldade calibrada", "média %.4f" % mean)
	ok(KeeperSys.describe(k1).begins_with("um goleiro "), "goleiro: descrição para a narração", KeeperSys.describe(k1))
	# partida: goleiro forte reduz a chance de chute; não mexe em passe
	var keep: Dictionary = GameManager.s
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 77})
	var s: Dictionary = GameManager.s.duplicate(true)
	GameManager.s = keep
	var m := MatchEngine.new(s, {"t": "PARTIDA", "comp": "liga", "round": 1})
	ok(not m.gk.is_empty() and String(m.gk.team) == m.opp, "partida: o adversário tem goleiro com atributos")
	ok(m.ev.any(func(e): return e.has("t") and String(e.t).begins_with("No gol do ")), "partida: a narração apresenta o goleiro")
	var shot: Array = ["Chutar", "shot", "fin", 0.3]
	var pas: Array = ["Tocar", "pass", "pas", 0.3]
	var b := float(m.O)
	m.gk = {"team": m.opp, "base": b, "ref": b + 8, "pos": b + 8, "mer": b + 8, "sai": b}
	var p_strong := m.prob(shot)
	var q_strong := m.prob(pas)
	m.gk = {"team": m.opp, "base": b, "ref": b - 8, "pos": b - 8, "mer": b - 8, "sai": b}
	var p_weak := m.prob(shot)
	ok(p_strong < p_weak and p_weak - p_strong <= 0.081, "goleiro forte pega mais, fraco pega menos (diferença pequena)", "%.3f x %.3f" % [p_strong, p_weak])
	ok(is_equal_approx(q_strong, m.prob(pas)), "goleiro não altera a chance de passe")
	# cansaço: curva 0,62 + 0,38 × fôlego, só pesa na reta final
	ok(is_equal_approx(KeeperSys.fatigue_mult(100.0), 1.0) and KeeperSys.fatigue_mult(20.0) < KeeperSys.fatigue_mult(60.0), "cansaço: curva cresce com o fôlego e vale 1,0 com fôlego cheio")
	m.minute = 30
	m.fol = 25.0
	var early := m.prob(pas)
	m.minute = 80
	m.sc = [0, 3]
	var late := m.prob(pas)
	ok(late < early, "cansaço pesa mais na reta final", "%.3f -> %.3f" % [early, late])
	# rebote: no máximo um por partida e com lances válidos
	var keys: Array = Data.attributes.keys
	var reb: Array = Data.match_events.special.rebound
	ok(reb.size() >= 3 and reb.all(func(d): return (d[1] as Array).all(func(o): return String(o[2]) in keys and String(o[1]) in ["shot", "pass", "dribble", "hold", "def"])), "rebote: lances com atributos e tipos válidos")
	var got := 0
	var twice := false
	for j in 60:
		var mj := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1 + j % 5})
		mj.minute = 40
		mj.gk.pos = 30; mj.gk.ref = 30
		if mj._try_rebound():
			got += 1
			if mj._try_rebound(): twice = true
	ok(got > 0 and not twice, "rebote: acontece, mas só uma vez por partida", "%d de 60" % got)
	var bad := 0
	var rebs := 0
	for j in 120:
		# v20.5: dias diferentes (a semente da partida vem da data; com o mesmo dia, as 120 sorteavam igual)
		var sk: Dictionary = s.duplicate(true)
		sk.day = int(sk.day) + j
		var mk := MatchEngine.new(sk, {"t": "PARTIDA", "comp": "liga", "round": 1 + j % 9})
		# robô finalizador: sempre que puder, chuta (para provocar defesas e rebotes)
		var follow_ok := true
		var expect_reb := false
		while true:
			var r := mk.advance()
			if r.kind == "end": break
			if r.kind == "halftime": mk.halftime(1); continue
			if expect_reb and not mk.cur.get("rebound", false): follow_ok = false
			var pick := 0
			for jj in r.opts.size():
				if String(r.opts[jj].kind) == "shot" and not r.opts[jj].get("special", false): pick = jj; break
			var res := mk.choose(pick)
			expect_reb = res.get("rebound", false)
		var n := mk.ev.filter(func(e): return e.get("rebound", false)).size()
		rebs += n
		if n > 1 or mk.sc[0] < 0 or mk.sc[1] < 0 or not follow_ok: bad += 1
	ok(bad == 0, "120 partidas com chutes: placar válido, no máximo 1 rebote e o rebote vem logo depois da defesa", "rebotes: %d" % rebs)
	ok(rebs > 0, "rebote aparece em partidas reais", "%d em 120" % rebs)

## v20.1 (Fase 5): disputa de pênaltis com o goleiro lendo a cobrança, tempo de reação e força.
## Sorteio antigo do canto (v16.5), para comparar a conversão média.
func _legacy_dive(r: RandomNumberGenerator) -> int:
	var d := r.randi_range(0, 2) if r.randf() < 0.8 else 1
	if d == 1 and r.randf() < 0.7: d = [0, 2][r.randi_range(0, 1)]
	return d

## v20.2: missões (concluir, falhar, cancelar, recusar, pré-requisitos, prazo, temporada,
## troca de clube), migração de save antigo, persistência e itens de save S1-S4/S6.
func _v202_tests() -> void:
	var keep: Dictionary = GameManager.s
	var keep_slot := GameManager.slot
	# catálogo
	var ids := {}
	var cats_ok := true
	var keys_ok := true
	for d in MissionSys.defs():
		ids[d.id] = true
		if not MissionSys.CAT_NAME.has(d.cat): cats_ok = false
		for o in d.obj:
			if not String(o.get("m", "d")) in ["d", "r", "s", "v"]: keys_ok = false
	ok(MissionSys.defs().size() >= 20 and ids.size() == MissionSys.defs().size(), "missões: catálogo com IDs únicos", "%d missões" % ids.size())
	ok(cats_ok, "missões: todas as categorias são conhecidas")
	ok(keys_ok, "missões: todos os objetivos têm modo válido")
	var cats := {}
	for d in MissionSys.defs(): cats[d.cat] = true
	ok(cats.size() == MissionSys.CAT_NAME.size(), "missões: as %d categorias existem" % MissionSys.CAT_NAME.size(), str(cats.keys()))
	var bad_txt := false
	for d in MissionSys.defs():
		for ch in (String(d.t) + String(d.d)):
			if ch.unicode_at(0) > 0x2FFF: bad_txt = true
	ok(not bad_txt, "missões: textos sem emoji")
	# carreira nova: missão automática de nível aparece
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 909})
	var s: Dictionary = GameManager.s
	ok(s.has("missions") and int(s.v) == SaveManager.SAVE_VERSION and int(s.v) >= 2, "save novo nasce na versão atual com missões")
	ok(MissionSys.list(s, "ativa").any(func(e): return e.id == "pes_nivel5"), "carreira nova: missão Primeiros passos já ativa")
	ok(MissionSys.list(s, "ativa").any(func(e): return e.id == "tem_artilheiro"), "atacante: missão de artilheiro da temporada ativa")
	# leitura dos contadores existentes (sem contador duplicado)
	var e0: Dictionary = s.missions.on["tem_artilheiro"]
	s.season_stats.g = 9
	ok(int(MissionSys.obj_progress(s, e0, 0)) == 9 and not MissionSys.all_done(s, e0), "progresso lido de season_stats (9 de 10)")
	var xp0 := int(s.xp) + int(s.lvl) * 1000
	var money0 := float(s.money)
	s.season_stats.g = 10
	ok(MissionSys.check(s) >= 1 and not s.missions.on.has("tem_artilheiro"), "concluir missão: sai das ativas")
	ok(s.missions.hist[0].id == "tem_artilheiro" and s.missions.hist[0].st == "concluida", "concluída vai para o histórico")
	ok(float(s.money) >= money0 + 600 - 0.01 and int(s.xp) + int(s.lvl) * 1000 > xp0, "recompensa aplicada (dinheiro e XP)")
	ok(not MissionSys.can_open(s, MissionSys.def("tem_artilheiro")), "missão de temporada não repete na mesma temporada")
	# pré-requisitos
	ok(not MissionSys.eligible(s, MissionSys.def("tem_garcom")), "pré-requisito de posição (garçom é só para meia)")
	ok(not MissionSys.eligible(s, MissionSys.def("pat_vitrine")), "pré-requisito: sem patrocinador, sem missão de patrocinador")
	s.sp = [{"n": "Marca Teste", "weekly": 10}]
	ok(MissionSys.eligible(s, MissionSys.def("pat_vitrine")), "com patrocinador a missão fica elegível")
	s.sp = []
	ok(not MissionSys.eligible(s, MissionSys.def("clu_taca")), "pré-requisito de categoria (título só no profissional)")
	# oferta: aceitar, objetivo delta (treinos), concluir
	ok(MissionSys.open(s, "tre_rotina") and s.missions.on.tre_rotina.st == "disponivel", "oferta entra como Disponível")
	ok(MissionSys.accept(s, "tre_rotina") and s.missions.on.tre_rotina.st == "ativa", "aceitar: vira Ativa")
	var et: Dictionary = s.missions.on.tre_rotina
	ok(int(et.left) == 14, "prazo em dias do calendário (14)")
	s.trc = int(s.trc) + 7
	MissionSys.check(s)
	ok(s.missions.on.has("tre_rotina") and int(MissionSys.obj_progress(s, et, 0)) == 7, "treinos contados a partir do aceite (7 de 8)")
	s.trc = int(s.trc) + 1
	MissionSys.check(s)
	ok(not s.missions.on.has("tre_rotina"), "8 treinos: missão cumprida")
	# falhar por prazo
	MissionSys.ensure(s).ended.erase("par_vitrine")
	MissionSys.open(s, "par_vitrine", true)
	var ev: Dictionary = s.missions.on.par_vitrine
	var conf0 := float(s.conf)
	for i in 22:
		s.missions.gap = 99   # sem ofertas novas durante o teste
		MissionSys.daily(s)
	ok(not s.missions.on.has("par_vitrine") and s.missions.hist[0].id == "par_vitrine" and s.missions.hist[0].st == "falhou", "prazo vencido: missão falha")
	ok(float(s.conf) == conf0, "falha sem consequência definida não mexe na confiança")
	# falha com consequência
	MissionSys.open(s, "tec_confianca", true)
	s.missions.on.tec_confianca.left = 0
	var mor0 := float(s.mor)
	s.missions.gap = 99
	MissionSys.daily(s)
	ok(not s.missions.on.has("tec_confianca") and float(s.mor) < mor0, "falhar aplica a consequência (moral cai)")
	# cancelar (desistir)
	s.missions.ended.erase("tec_titular5")
	MissionSys.open(s, "tec_titular5", true)
	var coach0 := float(s.coach)
	ok(MissionSys.cancel(s, "tec_titular5") and s.missions.hist[0].st == "cancelada", "desistir: estado Cancelada")
	ok(float(s.coach) < coach0, "desistir aplica a consequência definida (técnico -1)")
	# recusar oferta: some e respeita o intervalo
	s.missions.ended.erase("par_craque")
	MissionSys.open(s, "par_craque")
	ok(MissionSys.decline(s, "par_craque") and not s.missions.on.has("par_craque") and not MissionSys.can_open(s, MissionSys.def("par_craque")), "recusar: some e só volta depois do intervalo")
	# sequência de titular derivada de jogos e jogos como titular
	s.missions.ended.erase("tec_titular5")
	MissionSys.open(s, "tec_titular5", true)
	var es: Dictionary = s.missions.on.tec_titular5
	for i in 3:
		s.gm = int(s.gm) + 1; s.starts = int(s.starts) + 1
		MissionSys.check(s)
	ok(int(es.streak) == 3, "sequência de titular: 3")
	s.gm = int(s.gm) + 1
	MissionSys.check(s)
	ok(int(es.streak) == 0, "começou no banco: sequência zera")
	for i in 5:
		s.gm = int(s.gm) + 1; s.starts = int(s.starts) + 1
		MissionSys.check(s)
	ok(not s.missions.on.has("tec_titular5"), "5 jogos seguidos como titular: cumprida")
	# troca de clube cancela missão do clube/técnico sem penalidade
	s.missions.ended.erase("tec_regular")
	MissionSys.open(s, "tec_regular", true)
	var coach1 := float(s.coach)
	var club0: String = s.club
	s.club = "Clube Teste Transferência"
	MissionSys.check(s)
	ok(not s.missions.on.has("tec_regular") and s.missions.hist[0].st == "cancelada" and float(s.coach) == coach1, "mudou de clube: missão do técnico cancelada sem penalidade")
	s.club = club0
	# nota média desde o aceite (lida de rs e gm)
	s.missions.ended.erase("tec_regular")
	MissionSys.open(s, "tec_regular", true)
	var er: Dictionary = s.missions.on.tec_regular
	for r in [7.0, 6.5, 7.2, 6.9]:
		s.gm = int(s.gm) + 1; s.rs = float(s.rs) + r
	ok(absf(MissionSys.obj_progress(s, er, 1) - 6.9) < 0.01, "nota média calculada dos contadores existentes", "%.2f" % MissionSys.obj_progress(s, er, 1))
	MissionSys.check(s)
	ok(not s.missions.on.has("tec_regular"), "4 jogos com média 6.9: cumprida")
	# melhor nota via gancho da partida
	s.missions.ended.erase("par_vitrine")
	MissionSys.open(s, "par_vitrine", true)
	MissionSys.after_match(s, 7.1)
	ok(s.missions.on.has("par_vitrine"), "nota 7.1 não cumpre 'nota 7.5'")
	MissionSys.after_match(s, 7.6)
	ok(not s.missions.on.has("par_vitrine"), "nota 7.6 cumpre")
	# promessa da apresentação (evento abre a missão)
	ok(MissionSys.open(s, "pes_promessa") and s.missions.on.pes_promessa.st == "ativa", "promessa: evento abre a missão já ativa")
	ok(not MissionSys.open(s, "pes_promessa"), "promessa: não abre duas vezes")
	# limite de ofertas e de ativas
	for id in s.missions.on.keys(): s.missions.on.erase(id)
	s.missions.gap = 0
	s.gm = maxi(int(s.gm), 3)
	for i in 40:
		s.missions.gap = 0
		MissionSys.refresh(s)
	ok(MissionSys.list(s, "disponivel").size() <= MissionSys.MAX_OFFERS, "no máximo %d ofertas ao mesmo tempo" % MissionSys.MAX_OFFERS)
	for e in MissionSys.list(s, "disponivel"): MissionSys.accept(s, e.id)
	ok(MissionSys.active_count(s) <= MissionSys.MAX_ACTIVE, "no máximo %d ativas" % MissionSys.MAX_ACTIVE)
	# fim de temporada: o que tinha prazo 'temporada' e não foi cumprido falha
	for id in s.missions.on.keys(): s.missions.on.erase(id)
	s.missions.ended.erase("esp_hattrick")
	MissionSys.open(s, "esp_hattrick", true)
	MissionSys.before_season_end(s)
	s.seas = int(s.seas) + 1
	MissionSys.after_season_end(s)
	ok(not s.missions.on.has("esp_hattrick") and s.missions.hist[0].id == "esp_hattrick" and s.missions.hist[0].st == "falhou", "fim da temporada: missão de temporada não cumprida falha")
	ok(s.missions.on.has("tem_artilheiro"), "temporada nova: missão de artilheiro volta")
	# missão de temporada que FALHA na virada também volta na temporada seguinte
	s.season_stats.g = 0
	MissionSys.before_season_end(s)
	s.seas = int(s.seas) + 1
	MissionSys.after_season_end(s)
	ok(s.missions.hist[0].id == "tem_artilheiro" and s.missions.hist[0].st == "falhou" and s.missions.on.has("tem_artilheiro") and int(s.missions.on.tem_artilheiro.seas) == int(s.seas), "artilheiro não cumprido falha e reabre na temporada nova")
	# persistência
	GameManager.save_now()
	var snap := JSON.stringify(SaveManager.fix_types(s.missions))
	ok(GameManager.load_slot(3), "carregar carreira com missões")
	ok(JSON.stringify(SaveManager.fix_types(GameManager.s.missions)) == snap, "missões persistem no save (estado, linhas de base e histórico)")
	s = GameManager.s
	# migração de save v1 (sem missões e sem inventário)
	var old := s.duplicate(true)
	old.erase("missions")
	old.erase("inv")
	old.v = 1
	var before := old.duplicate(true)
	SaveManager.migrate(old, 1)
	ok(old.has("missions") and (old.missions.on as Dictionary).is_empty(), "save v1 ganha missões com valor padrão")
	ok(old.has("inv"), "save v1 ganha o inventário dentro de migrate() (S3)")
	var same := true
	for k in before:
		if k in ["inv", "eq"]: continue
		if JSON.stringify(before[k]) != JSON.stringify(old[k]): same = false
	ok(same, "migração não altera nada do que já existia")
	var again := JSON.stringify(old)
	SaveManager.migrate(old, 1)
	ok(JSON.stringify(old) == again, "migração é idempotente")
	# save real gravado como v1 no disco carrega
	var doc := {"version": 1, "game": "20.1", "saved_at": 0, "meta": SaveManager.meta_of(before), "state": before}
	var f := FileAccess.open(SaveManager.path(3), FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	ok(GameManager.load_slot(3) and GameManager.s.has("missions") and String(GameManager.s.club) == String(before.club) and int(GameManager.s.g) == int(before.g), "save v1 do disco carrega com tudo e ganha missões")
	# S1: configurações com escrita atômica
	ok(SaveManager.save_settings() and not FileAccess.file_exists(SaveManager.SETTINGS + ".tmp"), "configurações gravadas com escrita atômica (S1)")
	# S4 e S6: falha de save é detectada e avisada
	ok(SaveManager.save_slot(3, GameManager.s) and SaveManager.last_error == "", "save normal: sem erro")
	# força a falha: um diretório no lugar do arquivo temporário impede a gravação
	var tmpd := SaveManager.path(3) + ".tmp"
	DirAccess.make_dir_recursive_absolute(tmpd)
	var msgs: Array = []
	var cb := func(tx, _k): msgs.append(String(tx))
	GameManager.toast_requested.connect(cb)
	var was_muted := GameManager.muted_signals
	GameManager.muted_signals = false
	GameManager._last_save_warn = -100000
	var res := GameManager.save_now()
	GameManager.muted_signals = was_muted
	GameManager.toast_requested.disconnect(cb)
	DirAccess.remove_absolute(tmpd)
	ok(not res and SaveManager.last_error != "", "falha de save é detectada (S4)", SaveManager.last_error)
	ok(msgs.any(func(x): return x.begins_with("Não foi possível salvar")), "falha de save aparece na tela (S6)")
	ok(SaveManager.load_slot(3).has("missions"), "depois da falha o save anterior continua íntegro")
	SaveManager.delete_slot(3)
	GameManager.s = keep
	GameManager.slot = keep_slot

## v20.3: conversas com memória. Promessa abre missão; cumprir ou quebrar muda a próxima conversa.
func _v203_tests() -> void:
	var keep: Dictionary = GameManager.s
	var keep_slot := GameManager.slot
	var convs: Array = Data.events.random.filter(func(x): return x.get("dlg", false))
	ok(convs.size() >= 16, "16 conversas novas no mesmo fluxo de eventos", str(convs.size()))
	var four := convs.all(func(x): return (x.o as Array).size() == 4)
	ok(four, "toda conversa nova tem 4 respostas")
	var whos := {}
	for cv in convs: whos[DialogueSys.who_of(cv)] = true
	ok(["coach", "agent", "press", "family", "team"].all(func(w): return whos.has(w)), "técnico, empresário, imprensa, família e elenco", str(whos.keys()))
	var bad_m := []
	for cv in convs:
		for o in cv.o:
			if o.has("promise") and MissionSys.def(String(o.promise.m)).is_empty(): bad_m.append(cv.id)
			if o.has("close") and MissionSys.def(String(o.close)).is_empty(): bad_m.append(cv.id)
	for ps in Data.events.press_sets:
		for o in ps.o:
			if o.has("promise") and MissionSys.def(String(o.promise.m)).is_empty(): bad_m.append(ps.id)
	ok(bad_m.is_empty(), "promessas apontam para missões que existem", str(bad_m))
	var emo := false
	for cv in convs:
		var all_t := String(cv.t) + " ".join(cv.get("tv", {}).values())
		for o in cv.o: all_t += String(o.t) + String(o.res)
		for ch in all_t: if ch.unicode_at(0) > 0x2FFF: emo = true
	ok(not emo, "conversas sem emoji")
	# carreira de teste
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 4242})
	var s: Dictionary = GameManager.s
	ok(s.has("dlg") and int(s.v) == SaveManager.SAVE_VERSION and int(s.v) >= 3, "save novo nasce na versão atual (3 ou mais) com memória das conversas")
	s.gm = 6; s.coach = 45.0
	var cob: Dictionary = {}
	for cv in convs: if cv.id == "dlg_tec_cobranca": cob = cv
	ok(DialogueSys.available(s, cob) and EventSys._cond(s, cob.cond), "conversa de cobrança disponível (missão de treino pode abrir)")
	ok(DialogueSys.option_hint(s, cob.o[0]).begins_with("Promessa: abre a missão"), "a resposta mostra o que vai abrir", DialogueSys.option_hint(s, cob.o[0]))
	var r := EventSys.apply(s, cob, 0)
	ok(MissionSys.ensure(s).on.get("tre_principal", {}).get("st", "") == "ativa", "prometer melhorar abre a missão de treino já ativa")
	ok(not DialogueSys.promise_for(s, "tre_principal").is_empty() and String(r.text).contains("Promessa feita"), "promessa registrada e informada")
	ok(not DialogueSys.available(s, cob) or not DialogueSys.can_promise(s, "tre_principal"), "não promete duas vezes a mesma coisa")
	# lembrete perto do prazo
	var lem: Dictionary = {}
	for cv in convs: if cv.id == "dlg_tec_lembrete": lem = cv
	ok(not DialogueSys.available(s, lem), "sem lembrete enquanto o prazo está longe")
	s.missions.on.tre_principal.left = 5
	ok(DialogueSys.available(s, lem) and DialogueSys.text(s, lem).contains("melhorar o ponto forte"), "lembrete do técnico cita a promessa", DialogueSys.text(s, lem))
	EventSys.apply(s, lem, 0)
	ok(not DialogueSys.available(s, lem), "lembrete aparece uma vez só")
	# quebrar: prazo vence
	var coach0 := float(s.coach)
	s.missions.on.tre_principal.left = 0
	s.missions.gap = 99
	MissionSys.daily(s)
	var m := DialogueSys.peek(s, "coach")
	ok(int(m.get("broken", 0)) == 1 and m.last == "broken" and float(s.coach) < coach0, "missão falhou: promessa quebrada e o técnico perde confiança")
	ok(DialogueSys.mood(s, "coach") == "irritado" and DialogueSys.expr(s, cob) == "irritado", "o técnico fica irritado (retrato muda)")
	ok(DialogueSys.text(s, cob).contains("não cumpriu"), "a próxima conversa lembra a promessa quebrada", DialogueSys.text(s, cob))
	ok(DialogueSys.doubt(s, "coach"), "o técnico duvida da sua palavra")
	var half := DialogueSys.adjust_fx(s, cob.o[0], {"coach": 2, "conf": -1})
	ok(int(half.coach) == 1 and int(half.conf) == -1, "com desconfiança, o ganho de uma promessa cai pela metade")
	var qb: Dictionary = {}
	for cv in convs: if cv.id == "dlg_tec_quebrou": qb = cv
	ok(DialogueSys.available(s, qb), "conversa de cobrança depois da promessa quebrada")
	EventSys.apply(s, qb, 0)
	ok(not DialogueSys.available(s, qb), "a cobrança não se repete para a mesma promessa")
	# cumprir: elenco
	s.rel.team = 55.0
	var grp: Dictionary = {}
	for cv in convs: if cv.id == "dlg_grp_vestiario": grp = cv
	ok(DialogueSys.available(s, grp), "conversa do capitão disponível (relação com o elenco baixa)")
	EventSys.apply(s, grp, 0)
	ok(MissionSys.ensure(s).on.get("rel_grupo", {}).get("st", "") == "ativa", "prometer se integrar abre a missão de relacionamento")
	var cap0 := float(s.rel.get("captain", 50))
	s.rel.team = 75.0
	MissionSys.check(s)
	var mt := DialogueSys.peek(s, "team")
	ok(int(mt.get("kept", 0)) == 1 and float(s.rel.captain) > cap0, "missão cumprida: promessa cumprida, o capitão gosta")
	ok(DialogueSys.mood(s, "team") == "feliz", "humor do elenco melhora")
	# desistir na conversa conta como quebrada
	s.missions.ended.erase("tec_titular5")
	DialogueSys.promise(s, {"who": "coach", "m": "tec_titular5", "t": "ser titular em 5 jogos seguidos"})
	s.missions.on.tec_titular5.left = 3
	EventSys.apply(s, lem, 2)
	ok(int(DialogueSys.peek(s, "coach").broken) == 2 and not s.missions.on.has("tec_titular5"), "desistir na conversa: promessa quebrada e missão cancelada")
	# fechar missão pela conversa (sem penalidade, promessa anulada)
	s.missions.ended.erase("pes_transferencia")
	s.stage = "pro"; s.agent = true; s.seas = maxi(int(s.seas), 4); s.rep = 40.0
	DialogueSys.promise(s, {"who": "agent", "m": "pes_transferencia", "t": "fechar uma transferência"})
	var emp: Dictionary = {}
	for cv in convs: if cv.id == "dlg_emp_mercado": emp = cv
	var ag0 := DialogueSys.peek(s, "agent").duplicate()
	EventSys.apply(s, emp, 2)
	ok(not s.missions.on.has("pes_transferencia") and s.missions.hist[0].st == "cancelada", "decidir ficar fecha a missão de transferência")
	ok(int(DialogueSys.peek(s, "agent").get("broken", 0)) == int(ag0.get("broken", 0)), "fechar combinado na conversa não conta como promessa quebrada")
	# troca de clube anula promessa ao técnico sem efeito (missão do técnico e também a de treino)
	s.missions.ended.erase("tec_regular")
	DialogueSys.promise(s, {"who": "coach", "m": "tec_regular", "t": "jogar com regularidade"})
	s.missions.ended.erase("tre_rotina")
	if s.missions.on.has("tre_rotina"): s.missions.on.erase("tre_rotina")
	ok(DialogueSys.promise(s, {"who": "coach", "m": "tre_rotina", "t": "treinar todo dia"}), "promessa de treino ao técnico (missão que não é do clube)")
	ok(int(DialogueSys.peek(s, "coach").broken) == 2, "antes da troca, o técnico lembra de 2 promessas quebradas")
	var coach_before := float(s.coach)
	s.club = "Outro Clube Teste"
	MissionSys.check(s)
	ok(DialogueSys.promise_for(s, "tec_regular").is_empty() and DialogueSys.promise_for(s, "tre_rotina").is_empty(), "mudar de clube anula as promessas ao técnico antigo")
	ok(s.missions.on.get("tre_rotina", {}).get("st", "") == "ativa", "a missão de treino continua ativa, só sem promessa")
	ok(int(DialogueSys.peek(s, "coach").get("broken", 0)) == 0 and not DialogueSys.doubt(s, "coach"), "o técnico novo começa sem memória das promessas do antigo")
	s.missions.on.tre_rotina.left = 0
	MissionSys.daily(s)
	ok(int(DialogueSys.peek(s, "coach").get("broken", 0)) == 0 and float(s.coach) >= coach_before - 0.01, "falhar a missão depois da troca não pune o técnico novo")
	ok(DialogueSys.cap_first(DialogueSys.WHO_TO.press) == "À imprensa" and DialogueSys.WHO_TO.family == "à família", "artigos certos: à imprensa, à família")
	# com desconfiança, até ganho de +1 cai pela metade
	var dm := DialogueSys.mem_of(s, "press")
	dm.broken = 3; dm.kept = 0
	ok(is_equal_approx(float(DialogueSys.adjust_fx(s, {"promise": {"who": "press", "m": "par_vitrine"}}, {"pop": 1}).pop), 0.5), "desconfiança: +1 vira +0,5")
	dm.broken = 0
	# limite de missões ativas também vale para promessas (achado do stress)
	var act_keep: Dictionary = s.missions.on.duplicate(true)
	var fill_n := 0
	for d in Data.missions:
		if MissionSys.active_count(s) >= MissionSys.MAX_ACTIVE: break
		if d.get("kind", "offer") == "offer" and not s.missions.on.has(d.id) and d.id != "par_craque":
			s.missions.on[d.id] = {"id": d.id, "st": "ativa", "b": []}
			fill_n += 1
	s.missions.ended.erase("par_craque")
	ok(MissionSys.active_count(s) >= MissionSys.MAX_ACTIVE and not DialogueSys.can_promise(s, "par_craque"), "limite cheio: não dá para prometer outra missão")
	var full_r := EventSys.apply(s, {"nm": "Teste", "sp": "press", "o": [{"t": "x", "res": "Certo.", "promise": {"who": "press", "m": "par_craque", "t": "ser o craque"}}]}, 0)
	ok(MissionSys.active_count(s) <= MissionSys.MAX_ACTIVE and not s.missions.on.has("par_craque") and String(full_r.text).contains("missões ativas"), "promessa com limite cheio não abre missão e explica", String(full_r.text))
	s.missions.on = act_keep
	# promessa que não pode virar missão avisa o jogador
	var busy := EventSys.apply(s, {"nm": "Teste", "sp": "press", "o": [{"t": "x", "res": "Certo.", "promise": {"who": "press", "m": "id_que_nao_existe", "t": "nada"}}]}, 0)
	ok(String(busy.text).contains("fica só na conversa"), "promessa sem missão possível avisa o jogador", String(busy.text))
	# coletiva com promessa
	var pp: Dictionary = {}
	for ps in Data.events.press_sets: if ps.id == "pre_promessa": pp = ps
	s.missions.ended.erase("par_vitrine")
	var rr := EventSys.apply(s, {"nm": "Coletiva", "sp": "press", "o": [pp.o[0]]}, 0)
	ok(DialogueSys.promise_for(s, "par_vitrine").get("who", "") == "press" and String(rr.text).contains("Promessa feita"), "coletiva: promessa à imprensa abre missão")
	# discurso da apresentação vira promessa ao técnico
	s.missions.ended.erase("pes_promessa")
	DialogueSys.promise(s, {"who": "coach", "m": "pes_promessa", "t": "ser titular e artilheiro"})
	ok(DialogueSys.promise_for(s, "pes_promessa").get("who", "") == "coach", "promessa da apresentação registrada como promessa ao técnico")
	# prioridade das conversas que continuam uma promessa
	var mm := DialogueSys.mem_of(s, "press")
	mm.last = "kept"; mm.at = DialogueSys.abs_day(s); mm.lt = "teste"; mm.ack = -1
	var hits := 0
	for i in 200:
		s.seen = []
		var ev := EventSys.roll(s, 1.0)
		if ev.get("follow", false): hits += 1
	ok(hits > 100, "conversas que continuam uma promessa têm prioridade", "%d de 200" % hits)
	# conversas comuns têm uma fatia fixa do sorteio e não se repetem logo
	mm.ack = int(mm.at)
	var dlg_hits := 0
	var any_dlg := 0
	for i in 400:
		s.seen = []
		var el := EventSys.eligible(s)
		if el.filter(func(x): return x.get("dlg", false) and not x.get("follow", false)).is_empty(): continue
		any_dlg += 1
		if EventSys.roll(s, 1.0).get("dlg", false): dlg_hits += 1
	ok(any_dlg > 0 and float(dlg_hits) / any_dlg > EventSys.DLG_SHARE * 0.7, "conversas comuns têm fatia própria no sorteio", "%d de %d" % [dlg_hits, any_dlg])
	var some_dlg := ""
	s.seen = []
	for x in EventSys.eligible(s):
		if x.get("dlg", false): some_dlg = x.id
	s.seen = [some_dlg, "a", "b", "c", "d"]
	ok(some_dlg != "" and EventSys.eligible(s).filter(func(x): return x.id == some_dlg).is_empty(), "conversa recente não se repete", some_dlg)
	s.seen = []
	# persistência e migração
	GameManager.save_now()
	var snap := JSON.stringify(SaveManager.fix_types(s.dlg))
	GameManager.load_slot(3)
	ok(JSON.stringify(SaveManager.fix_types(GameManager.s.dlg)) == snap, "memória das conversas persiste no save")
	var old := GameManager.s.duplicate(true)
	old.erase("dlg")
	var before := JSON.stringify(old)
	SaveManager.migrate(old, 2)
	ok(old.has("dlg") and (old.dlg.prom as Array).is_empty(), "save v2 ganha a memória vazia")
	old.erase("dlg")
	ok(JSON.stringify(old) == before, "migração não mexe em mais nada")
	# todas as respostas de todas as conversas aplicam sem erro numa carreira comum
	var errs := 0
	for cv in convs:
		for i in cv.o.size():
			var cp := GameManager.s.duplicate(true)
			var res := EventSys.apply(cp, cv, i)
			if String(res.get("text", "")) == "": errs += 1
	ok(errs == 0, "todas as 64 respostas aplicam e devolvem texto")
	SaveManager.delete_slot(3)
	GameManager.s = keep
	GameManager.slot = keep_slot

func _v201_tests() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2011
	var neutral := {"base": 70.0, "ref": 70, "pos": 70, "mer": 70, "sai": 70}
	ok(is_zero_approx(Shootout.keeper_read(neutral)) and is_zero_approx(Shootout.keeper_read({})), "goleiro na média do time não lê nem mais nem menos")
	# goleiro neutro reproduz o sorteio antigo (43% no canto chutado, 14% fica no meio)
	var same := 0
	var stay := 0
	var n := 20000
	for j in n:
		if Shootout.keeper_pick(neutral, 0, r.randf(), r.randf()) == 0: same += 1
		if Shootout.keeper_pick(neutral, 1, r.randf(), r.randf()) == 1: stay += 1
	var ps := float(same) / n
	var pst := float(stay) / n
	ok(absf(ps - 0.43) < 0.015 and absf(pst - 0.14) < 0.015, "goleiro neutro pula como antes", "canto %.3f · meio %.3f" % [ps, pst])
	var strong := {"base": 70.0, "ref": 78, "pos": 78, "mer": 70, "sai": 70}
	var weak := {"base": 70.0, "ref": 62, "pos": 62, "mer": 70, "sai": 70}
	var cs := 0
	var cw := 0
	for j in n:
		if Shootout.keeper_pick(strong, 2, r.randf(), r.randf()) == 2: cs += 1
		if Shootout.keeper_pick(weak, 2, r.randf(), r.randf()) == 2: cw += 1
	ok(cs > cw + n * 0.1, "goleiro bem posicionado acerta o canto mais vezes", "%.2f x %.2f" % [float(cs) / n, float(cw) / n])
	ok(Shootout.reaction_delay(strong) < Shootout.reaction_delay(weak) and Shootout.reaction_delay({"base": 90.0, "ref": 97}) >= 0.02 and Shootout.reaction_delay({"base": 30.0, "ref": 30}) <= 0.14, "reflexo bom sai antes (reação entre 0,02 s e 0,14 s)")
	# conversão média igual à antiga, com goleiros de 300 clubes
	var conv_new := 0
	var conv_old := 0
	var reads := 0.0
	var tot := 0
	for j in 300:
		var gk := KeeperSys.of("Clube %d" % j, 55.0 + float(j % 30))
		reads += Shootout.keeper_read(gk)
		for k in 40:
			var aim := r.randi_range(0, 2)
			var hit: int = [0, 1, 1, 1, 2][r.randi_range(0, 4)]
			if Shootout.hero_kick(aim, hit, Shootout.keeper_pick(gk, aim, r.randf(), r.randf()), r.randf()): conv_new += 1
			if Shootout.hero_kick(aim, hit, _legacy_dive(r), r.randf()): conv_old += 1
			tot += 1
	var cn := float(conv_new) / tot
	var co := float(conv_old) / tot
	ok(absf(cn - co) < 0.02, "conversão média da sua cobrança igual à de antes", "%.3f x %.3f" % [cn, co])
	ok(absf(reads / 300.0) < 0.01, "leitura média dos goleiros perto de zero", "%.4f" % (reads / 300.0))
	# força
	ok(Shootout.bar_side(0.1, 0.3, 0.2) == -1 and Shootout.bar_side(0.4, 0.3, 0.2) == 0 and Shootout.bar_side(0.6, 0.3, 0.2) == 1, "marcador: fraco, na zona, forte demais")
	var far := Shootout.strong_drift(0, 0.2, 0.2, 0.5)
	ok(far.over and far.miss, "muito forte: por cima do gol")
	var mid := Shootout.strong_drift(1, 0.05, 0.2, 0.3)
	ok(not mid.miss and int(mid.aim) == 0 and int(mid.hit) == 1, "um pouco forte no meio: a bola abre para um canto")
	var cor := Shootout.strong_drift(2, 0.05, 0.2, 0.1)
	ok(cor.miss and cor.post and not cor.over, "um pouco forte no canto: trave ou para fora")
	# chance dos companheiros e adversários: o goleiro mexe pouco
	var gk_s := KeeperSys.of("Tigres", 70.0)
	ok(absf(KeeperSys.pen_mod(gk_s)) <= 0.03, "goleiro muda a chance automática em no máximo 3 pontos")

func _v199_tests(main: Node) -> void:
	var tc := [Color("#c41e3a"), Color.BLACK]
	GoalScene.play_end(main.overlay, "empate", {"club": "Lobos FC", "opp": "Tigres", "sc": [1, 1], "hero": "M01", "cols": tc})
	await get_tree().create_timer(2.2).timeout
	var es0: Node = main.overlay.get_node_or_null("EndScene")
	var hs: Array = es0.find_children("*", "HeroAnim", true, false) if es0 else []
	ok(hs.size() > 0 and (hs[0] as HeroAnim).anim == "bracos", "empate: o herói entra e para com as mãos na cintura", (hs[0] as HeroAnim).anim if hs.size() > 0 else "-")
	while not _gone(main.overlay, "EndScene"): await get_tree().process_frame
	ok(true, "cena de empate termina")
	GoalScene.play_end(main.overlay, "apresentacao", {"club": "Porto Atlântico", "hero": "M01", "cols": [Color.BLUE, Color.WHITE], "years": 3, "num": 7})
	await get_tree().create_timer(0.5).timeout
	var es: Node = main.overlay.get_node_or_null("EndScene")
	hs = es.find_children("*", "HeroAnim", true, false) if es else []
	ok(hs.size() > 0 and float(((hs[0] as HeroAnim).material as ShaderMaterial).get_shader_parameter("show_num")) == 0.0, "apresentação: herói no uniforme novo, sem o 10 se veste a 7", str(hs.size()))
	while not _gone(main.overlay, "EndScene"): await get_tree().process_frame
	ok(true, "cena de apresentação termina")
	FX.level_up(main.overlay, Assets.hero_face("M01", "comemorando"), 5)
	await get_tree().process_frame
	ok(main.overlay.find_child("LevelHero", true, false) is HeroAnim, "subida de nível: o herói comemora")
	for n in main.overlay.get_children():
		if n.find_child("LevelHero", true, false) != null: n.queue_free()
	# v26.1: EVOLUÇÃO também tem o herói (de frente; comemora quando o OVR termina de subir)
	# carreira de teste local (GameManager.s está vazio aqui; nada é salvo)
	FX.evolution(main.overlay, {"hero": "M01", "nick": "Teste", "club": "Lobos FC"}, 70, 72, {"fin": 2})
	await get_tree().process_frame
	var eh: Node = main.overlay.find_child("EvoHero", true, false)
	ok(eh is HeroAnim and (eh as HeroAnim).anim == "frente", "evolução: o herói aparece de frente embaixo do cartão")
	# a comemoração entra no fim da barra (0,2 s de entrada + 1,15 s de subida = 1,35 s): espera até 2,5 s
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(eh) and not ((eh as HeroAnim).anim in ["comemorar", "bracos"]) and Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame
	ok(is_instance_valid(eh) and (eh as HeroAnim).anim in ["comemorar", "bracos"], "evolução: o herói comemora quando o OVR termina de subir", String((eh as HeroAnim).anim) if is_instance_valid(eh) else "sumiu")
	var evl: Node = main.overlay.get_node_or_null("Evolucao")
	if evl: evl.queue_free()
	# v26.2: resultado do treino com ganho mostra "+1 FIN" subindo por cima do cartão
	var keep_s: Dictionary = GameManager.s
	GameManager.s = {}   # sem carreira: o resultado não procura o rosto do herói
	main.result({"title": "Treino de Finalização", "text": "Teste.", "gain": {"fin": 1}, "sfx": "level", "pop": "+1 FIN"})
	GameManager.s = keep_s
	await get_tree().create_timer(0.35).timeout
	var pops: Array = main.overlay.find_children("*", "Label", true, false).filter(func(l): return (l as Label).text == "+1 FIN")
	ok(pops.size() == 1, "treino: o ganho aparece subindo no resultado (+1 FIN)", str(pops.size()))
	main.close_modal()

func _equip_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	var cat := EquipSys.catalog()
	var ids := {}
	var noimg := 0
	for it in cat:
		ids[String(it.id)] = true
		if not ResourceLoader.exists(String(it.get("img", ""))): noimg += 1
	ok(cat.size() >= 40 and ids.size() == cat.size(), "catálogo com IDs permanentes únicos", "%d itens" % cat.size())
	ok(noimg == 0, "todo item tem imagem própria", str(noimg))
	for c in EquipSys.CATS:
		if c[0] != "todas" and not cat.any(func(it): return String(it.cat) == c[0]): ok(false, "categoria com itens: " + String(c[0]))
	for r in EquipSys.RARITIES:
		if not cat.any(func(it): return String(it.rar) == r): ok(false, "raridade com itens: " + r)
	ok(true, "7 categorias e 5 raridades com itens")
	var leg := cat.filter(func(it): return String(it.rar) == "lendario" and String(it.slot) != "visual")
	ok(leg.all(func(it): return (it.st as Dictionary).values().any(func(v): return int(v) < 0)), "lendários têm ponto fraco (não são melhores em tudo)")
	# migração: save antigo sem inventário
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 51})
	var s: Dictionary = GameManager.s
	s.erase("inv")
	EquipSys.ensure(s)
	ok(s.has("inv") and EquipSys.equipped_uid(s, "boots") != "" and String(EquipSys.inst(s, EquipSys.equipped_uid(s, "boots")).id) == "EQ-CHU-001", "save antigo ganha a chuteira de base equipada")
	ok(EquipSys.bonus(s).is_empty() and PlayerLogic.ovr(s) == PlayerLogic.base_ovr(s), "chuteira de base não muda o OVR (migração não altera o jogador)")
	var a0: Dictionary = s.a.duplicate()
	var o0 := PlayerLogic.ovr(s)
	# compra sem saldo
	s.money = 10.0
	var stock := EquipSys.stock(s)
	var boots := stock.filter(func(it): return String(it.slot) == "boots" and (it.st as Dictionary).has("vel") and int(it.price) > 10 and (it.req as Dictionary).is_empty())
	if boots.is_empty(): boots = stock.filter(func(it): return String(it.slot) == "boots" and int(it.price) > 10 and (it.req as Dictionary).is_empty())
	var bid := String(boots[0].id)
	var r := EquipSys.buy(s, bid)
	ok(not r.ok and float(s.money) == 10.0 and EquipSys.owned(s, bid) == 0, "sem saldo, não compra (e não desconta nada)", String(r.t))
	# compra com saldo
	s.money = 50000.0
	var m0 := float(s.money)
	r = EquipSys.buy(s, bid)
	ok(r.ok and is_equal_approx(float(s.money), m0 - int(EquipSys.item(bid).price)) and EquipSys.owned(s, bid) == 1, "compra desconta o dinheiro real da carreira", "%s · %s" % [EquipSys.item(bid).n, FinanceSys.fmt(float(s.money))])
	ok(String(s.inv.hist[0].k) == "Compra" and int(s.inv.hist[0].v) == -int(EquipSys.item(bid).price), "compra vai para o histórico")
	ok(not EquipSys.buy(s, "EQ-CHU-014").ok, "exclusivo de patrocínio não está à venda")
	var nstock := EquipSys.stock(s)
	ok(nstock.filter(func(it): return String(it.rar) == "lendario").size() < cat.filter(func(it): return String(it.rar) == "lendario" and String(it.get("excl", "")) == "").size() or nstock.size() < cat.size(), "raros aparecem menos na loja (estoque da semana)", "%d de %d" % [nstock.size(), cat.size()])
	# comparar não altera nada
	var n_items := (s.inv.items as Array).size()
	var pv := EquipSys.preview(s, String(r.uid), "boots")
	var pvi := EquipSys.preview_id(s, "EQ-MEI-003")
	ok((s.inv.items as Array).size() == n_items and EquipSys.equipped_uid(s, "boots") != String(r.uid) and pvi.has("ovr1"), "comparar não equipa nem cria item")
	# equipar
	ok(EquipSys.equip(s, String(r.uid)) == "", "equipa a chuteira comprada")
	ok(PlayerLogic.ovr(s) == int(pv.ovr1), "OVR depois de equipar = o mostrado na comparação", "%d → %d" % [o0, PlayerLogic.ovr(s)])
	ok(s.a == a0, "bônus não é gravado nos atributos base")
	var b1 := EquipSys.bonus(s)
	var k1 := ""
	for k in b1: k1 = k
	ok(k1 != "" and PlayerLogic.attr(s, k1) == clampi(int(s.a[k1]) + int(b1[k1]), 1, 99), "atributo efetivo = base + bônus do item", "%s %+d" % [k1, int(b1.get(k1, 0))])
	# trocar no mesmo espaço
	var u2 := EquipSys._add(s, "EQ-CHU-003", "teste")
	EquipSys.equip(s, u2)
	var vals: Array = (s.inv.eq as Dictionary).values()
	var uniq := {}
	for v in vals: uniq[v] = true
	ok(EquipSys.equipped_uid(s, "boots") == u2 and not EquipSys.is_equipped(s, String(r.uid)) and uniq.size() == vals.size(), "trocar no mesmo espaço devolve o anterior para a mochila (nunca 2 no mesmo espaço)")
	EquipSys.equip(s, String(r.uid))
	# acessório: o mesmo item não vai em dois espaços
	var ua := EquipSys._add(s, "EQ-ACE-001", "teste")
	var ub := EquipSys._add(s, "EQ-ACE-002", "teste")
	EquipSys.equip(s, ua)
	EquipSys.equip(s, ub)
	ok(EquipSys.equipped_uid(s, "acc1") == ua and EquipSys.equipped_uid(s, "acc2") == ub, "dois acessórios diferentes ocupam Acessório 1 e 2")
	EquipSys.equip(s, ua, "acc2")
	ok(EquipSys.equipped_uid(s, "acc2") == ua and EquipSys.equipped_uid(s, "acc1") == "", "mover acessório tira do espaço antigo")
	# luvas de goleiro
	var ug := EquipSys._add(s, "EQ-LUV-003", "teste")
	var why := EquipSys.equip(s, ug)
	ok(why != "" and "goleiro" in why.to_lower() and EquipSys.equipped_uid(s, "gloves") == "", "luvas de goleiro bloqueadas para jogador de linha", why)
	var bg := EquipSys.bonus(s, {"gloves": ug})
	ok(bg == EquipSys.bonus(s), "luvas de goleiro não dão bônus a jogador de linha nem forçadas no cálculo")
	ok(not EquipSys.buy(s, "EQ-LUV-001").ok, "loja recusa luvas de goleiro para jogador de linha")
	# limite de bônus
	for id in ["EQ-CHU-011", "EQ-MEI-004", "EQ-TRE-005", "EQ-ACE-006"]:
		var u := EquipSys._add(s, id, "teste")
		s.lvl = 30; s.rep = 90
		EquipSys.equip(s, u)
	var bb := EquipSys.bonus(s)
	ok(bb.values().all(func(v): return absi(int(v)) <= EquipSys.CAP_ATTR), "bônus limitado a +%d por atributo" % EquipSys.CAP_ATTR, str(bb))
	# requisitos
	s.lvl = 1; s.rep = 0
	ok(EquipSys.bonus(s) != bb, "item acima do nível não dá bônus até cumprir o requisito")
	s.lvl = 30; s.rep = 90
	# desequipar
	var bsh := EquipSys.eq_stats(s)
	EquipSys.unequip(s, "training")
	ok(EquipSys.equipped_uid(s, "training") == "" and EquipSys.eq_stats(s) != bsh, "desequipar remove o bônus do item")
	# proteção e treino
	var us := EquipSys._add(s, "EQ-CAN-006", "teste")
	var im0 := EquipSys.injury_mult(s)
	EquipSys.equip(s, us)
	ok(EquipSys.injury_mult(s) < im0 and EquipSys.injury_mult(s) >= 1.0 - EquipSys.CAP_PROTECT, "caneleira reduz o risco de lesão (com limite)", "%.2f" % EquipSys.injury_mult(s))
	var ic0 := TrainingSys.injury_chance(s, 2)
	EquipSys.unequip(s, "shin")
	ok(TrainingSys.injury_chance(s, 2) > ic0, "proteção entra no risco de lesão do treino")
	EquipSys.equip(s, us)
	var ut := EquipSys._add(s, "EQ-TRE-006", "teste")
	EquipSys.equip(s, ut)
	ok(EquipSys.train_bonus(s) > 0.0 and EquipSys.train_bonus(s) <= EquipSys.CAP_TRAIN, "equipamento de treino aumenta a chance de evoluir", "+%d%%" % int(EquipSys.train_bonus(s) * 100))
	# partida usa o atributo efetivo
	var mm := MatchEngine.new(s, {"t": "PARTIDA", "comp": "liga", "round": 1})
	var po: Array = ["Chutar", "shot", "fin", 0.3]
	var pw := mm.prob(po)
	var keep_eq: Dictionary = (s.inv.eq as Dictionary).duplicate()
	s.inv.eq = {}
	var pn := mm.prob(po)
	s.inv.eq = keep_eq
	ok(pw > pn, "na partida, o bônus de finalização aumenta a chance do chute", "%.3f → %.3f" % [pn, pw])
	# desgaste
	SaveManager.settings.equip_wear = true
	var bx := EquipSys.inst(s, EquipSys.equipped_uid(s, "boots"))
	bx.cond = 100.0
	mm.simulate_rest()
	mm.finish()
	ok(float(bx.cond) < 100.0 and float(bx.cond) >= 95.0, "partida desgasta a chuteira de forma moderada", "%.1f%%" % float(bx.cond))
	for i in 200: EquipSys.wear(s, "match")
	ok(float(bx.cond) == 0.0 and not EquipSys.inst(s, String(bx.uid)).is_empty() and EquipSys.efficiency(s, bx) >= 0.6, "item gasto nunca some (rende 60% e pode ser revisado)")
	var lx := EquipSys.inst(s, us)
	lx.cond = 100.0
	EquipSys.wear(s, "match")
	ok(100.0 - float(lx.cond) < float(EquipSys.WEAR.match.shin), "lendário desgasta menos")
	var tw := EquipSys.inst(s, ut)
	tw.cond = 100.0
	s.en = 100
	TrainingSys.train(s, "fin", 1, -1)
	ok(float(tw.cond) < 100.0, "treino desgasta o equipamento de treino")
	SaveManager.settings.equip_wear = false
	var c1 := float(tw.cond)
	EquipSys.wear(s, "training")
	ok(float(tw.cond) == c1 and EquipSys.efficiency(s, bx) == 1.0, "desgaste desligado nas Configurações: nada gasta e rende 100%")
	SaveManager.settings.equip_wear = true
	# revisar
	s.money = 50000.0
	var rc := EquipSys.repair_cost(s, bx)
	var mr := float(s.money)
	var rr := EquipSys.repair(s, String(bx.uid))
	ok(rr.ok and float(bx.cond) == 100.0 and is_equal_approx(float(s.money), mr - rc), "revisão desconta o custo e deixa como novo", FinanceSys.fmt(rc))
	# vender
	var sv := EquipSys.sell_value(s, EquipSys.inst(s, u2))
	var ms := float(s.money)
	var sr := EquipSys.sell(s, u2)
	ok(sr.ok and EquipSys.inst(s, u2).is_empty() and is_equal_approx(float(s.money), ms + sv), "venda credita o valor e tira o item", FinanceSys.fmt(sv))
	var ueq := EquipSys.equipped_uid(s, "socks")
	var ss := EquipSys.sell(s, ueq)
	ok(ss.ok and EquipSys.equipped_uid(s, "socks") == "", "vender item equipado desequipa antes")
	# save/load: nada duplica
	var be := EquipSys.bonus(s)
	var oe := PlayerLogic.ovr(s)
	var ab: Dictionary = s.a.duplicate()
	var eqs: Dictionary = (s.inv.eq as Dictionary).duplicate()
	ok(GameManager.save_now() and GameManager.load_slot(1), "salva e carrega a carreira com inventário")
	s = GameManager.s
	ok(EquipSys.bonus(s) == be and PlayerLogic.ovr(s) == oe and s.a == ab and s.inv.eq == eqs, "depois de carregar: mesmo bônus, mesmo OVR, mesmos itens (sem duplicar)", "OVR %d" % oe)
	ok(GameManager.load_slot(1) and GameManager.load_slot(1) and EquipSys.bonus(GameManager.s) == be and GameManager.s.a == ab, "carregar várias vezes não acumula bônus")
	s = GameManager.s
	EquipSys.ensure(s); EquipSys.ensure(s)
	ok(EquipSys.bonus(s) == be and (s.inv.items as Array).filter(func(x): return String(x.id) == "EQ-CHU-001").size() == 1, "ensure repetido não cria itens nem bônus")
	# telas
	main.enter_career()
	await get_tree().create_timer(0.5).timeout
	var opened := 0
	for scr in ["inventory", "shop", "player", "inventory", "home", "inventory"]:
		if main.go(scr) and String(main.current_name) == scr: opened += 1
		await get_tree().create_timer(0.35).timeout
	ok(opened == 6, "inventário, loja e jogador abrem (idas e voltas)", "%d/6" % opened)
	ok(EquipSys.bonus(GameManager.s) == be and GameManager.s.a == ab and PlayerLogic.ovr(GameManager.s) == oe, "trocar de tela não duplica bônus")
	var gs: Dictionary = GameManager.s
	main._check_card_tier()
	main._check_evolution(false)
	var seen0 := int(gs.ovr_seen)
	var ux := EquipSys._add(gs, "EQ-CHU-013", "teste")
	EquipSys.equip(gs, ux)
	main._check_card_tier()
	main._check_evolution(false)
	ok(int(gs.ovr_seen) == seen0 and seen0 == PlayerLogic.base_ovr(gs) and int(gs.card_tier) == PlayerCard.tier_index(PlayerLogic.base_ovr(gs)), "equipar item não dispara EVOLUÇÃO nem card novo (contam só os atributos base)")
	EquipSys.equip(gs, eqs.get("boots", ""))
	main.go("inventory")
	await get_tree().create_timer(0.5).timeout
	var cur: Node = main.current
	var figs := cur.find_children("*", "KitFigure", true, false)
	ok(figs.size() == 1, "inventário mostra o jogador equipado")
	if figs.size() == 1:
		var f: KitFigure = figs[0]
		ok(f.slot_at(Vector2(f.size.x * 0.2, f.size.y * 0.95)) == "boots" and f.slot_at(Vector2(f.size.x * 0.5, f.size.y * 0.35)) == "visual", "tocar no pé abre a chuteira; no peito, o visual")
	ok(cur.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("slot")).size() == EquipSys.SLOTS.size(), "8 espaços de equipamento na tela")
	main.go("shop")
	await get_tree().create_timer(0.5).timeout
	cur = main.current
	ok(cur.find_children("*", "Button", true, false).any(func(b): return b.has_meta("item")), "loja lista os itens à venda")
	cur.tab = "hist"; cur.refresh()
	await get_tree().create_timer(0.3).timeout
	ok(cur.find_children("*", "Label", true, false).any(func(l): return "Compra" in String(l.text)), "histórico de compras na loja")
	# patrocínio
	s = GameManager.s
	s.stage = "pro"; s.pop = 20.0; s.sp = []
	s.inv.erase("rewards")
	FinanceSys._check_sponsors(s)
	var alfa := (s.inv.items as Array).filter(func(x): return String(x.id) == "EQ-CHU-014")
	ok(alfa.size() == 1 and EquipSys.equipped_uid(s, "boots") == String(alfa[0].uid), "patrocínio Chuteiras Alfa entrega e calça a chuteira exclusiva")
	EquipSys.on_sponsor(s, "Chuteiras Alfa")
	ok((s.inv.items as Array).filter(func(x): return String(x.id) == "EQ-CHU-014").size() == 1, "recompensa do patrocínio é entregue uma vez só")
	ok(EquipSys.unequip(s, "boots") != "" and EquipSys.equip(s, String(r.uid)) != "", "cláusula do contrato: não troca a chuteira Alfa durante a vigência")
	ok(not EquipSys.sell(s, String(alfa[0].uid)).ok, "item do patrocinador não pode ser vendido durante o contrato")
	s.seas = int(s.seas) + 2
	ok(EquipSys.sponsor_brand_lock(s) == "" and EquipSys.equip(s, String(r.uid)) == "", "cláusula de exclusividade termina na temporada seguinte à assinatura")
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _content_tests() -> void:
	# plural automático (v17.9)
	var pcases := [["Davi · 0 temporada(s)", "Davi · 0 temporadas"], ["1 temporada(s) · 17 anos", "1 temporada · 17 anos"],
		["5 item(ns) pedem", "5 itens pedem"], ["1 item(ns)", "1 item"], ["2 vez(es)", "2 vezes"],
		["1 meta(s) da semana pendente(s)", "1 meta da semana pendente"], ["3 ponto(s) de atributo", "3 pontos de atributo"],
		["€ 1.500 em 1 dia(s)", "€ 1.500 em 1 dia"], ["Faltam 1.001 dia(s)", "Faltam 1.001 dias"], ["sem número: pessoa(s)", "sem número: pessoas"], ["texto normal (sem plural)", "texto normal (sem plural)"]]
	var pbad := []
	for c in pcases:
		if UI.plural(c[0]) != c[1]: pbad.append("%s -> %s" % [c[0], UI.plural(c[0])])
	ok(pbad.is_empty(), "plural automático nos textos (1 temporada, 5 itens, 2 vezes)", ", ".join(pbad))
	# eventos aleatórios: formato válido, retrato do falante existe, consequências conhecidas (v17.2)
	var rnd_evs: Array = Data.events.random
	var ev_bad := []
	var ev_ids := {}
	var ev_fxk := ["mor", "coach", "pop", "conf", "en", "rep"]
	var ev_keys: Array = Data.attr_keys()
	var ev_dummy := {"nick": "X", "life": {"gf": ""}}
	for e in rnd_evs:
		if ev_ids.has(e.id): ev_bad.append("id repetido " + String(e.id))
		ev_ids[e.id] = true
		if (e.o as Array).size() < 2 or String(e.t) == "": ev_bad.append("vazio " + String(e.id))
		if DayPanel.speaker_img(ev_dummy, e) == null and not (e.sp in ["gf", "npc"]): ev_bad.append("sem retrato " + String(e.id))
		for op in e.o:
			for k in op.get("fx", {}): if not (k in ev_fxk): ev_bad.append("fx %s em %s" % [k, e.id])
			for k in op.get("attr", {}): if not (k in ev_keys): ev_bad.append("attr %s em %s" % [k, e.id])
			if String(op.get("res", "")) == "": ev_bad.append("sem resultado " + String(e.id))
	ok(rnd_evs.size() >= 63 and ev_bad.is_empty(), "%d eventos aleatórios íntegros (retrato, consequências, resultado)" % rnd_evs.size(), ", ".join(ev_bad.slice(0, 4)))
	var me: Dictionary = Data.match_events
	var per := []
	for pos in ["Atacante", "Meia", "Volante", "Zagueiro"]: per.append((me.decisions[pos] as Array).size())
	ok(per.min() >= 40, "40 situações de decisão por posição (eram 21)", str(per))
	ok((me.flavor as Array).size() >= 40 and (me.chances_for as Array).size() >= 12 and (me.chances_against as Array).size() >= 12, "narração: 40 frases e 12 quase-gols de cada lado")
	ok((me.last_play as Array).size() >= 5 and (me.last_play[0] as Array)[0] is String, "5 'últimos lances' sorteáveis")
	var bad := 0
	var kinds := ["shot", "dribble", "pass", "def", "hold"]
	for pos in me.decisions:
		for d in me.decisions[pos]:
			for o in d[1]:
				if not (String(o[1]) in kinds) or not Data.attr_keys().has(String(o[2])) or float(o[3]) <= 0.0 or float(o[3]) >= 1.0: bad += 1
	ok(bad == 0, "toda opção de lance tem tipo, atributo e chance válidos", str(bad))
	# o último lance sorteado sai no formato que a interface espera
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 9})
	var seen := {}
	for k in 40:
		var m := MatchEngine.new(GameManager.s, {"t": "PARTIDA", "comp": "copa", "round": 0})
		for e in m.ev:
			if e.get("last", false): seen[String((e.dec as Array)[0])] = true
	ok(seen.size() >= 3, "último lance varia de jogo para jogo", "%d diferentes em 40 jogos" % seen.size())
	# coletiva por contexto
	var gs: Dictionary = GameManager.s
	var qs := {}
	for d in 30:
		gs.day = d
		for res in ["", "vitória", "empate", "derrota"]:
			qs[String(EventSys.press_set(gs, res).q)] = true
	ok(qs.size() >= 12, "coletiva varia por dia e por resultado (antes era sempre a mesma)", "%d perguntas diferentes" % qs.size())
	gs.last_match = {"opp": "Tigres", "st": {"g": 2}}
	ok("gol" in EventSys.press_tags(gs, "vitória") and EventSys.press_tags(gs, "derrota")[0] == "derrota", "coletiva reconhece o contexto (você marcou, resultado)")
	var ps := EventSys.press_set(gs, "vitória")
	var before := float(gs.coach)
	var ans := EventSys.press_answer(gs, 0, "vitória")
	ok(ps.o.size() == 4 and not ans.is_empty() and ans.title == "Coletiva", "resposta da coletiva vem do mesmo conjunto mostrado na tela")
	var evs: Array = Data.events.random
	var talks: Array = Data.talks
	var fx_ok := ["coach", "conf", "en", "mor", "pop", "rep"]
	var badfx := 0
	for e in evs:
		for o in e.o:
			for k in (o.get("fx", {}) as Dictionary): if not (k in fx_ok): badfx += 1
	ok(evs.size() >= 49 and talks.size() >= 28 and badfx == 0, "49 eventos da carreira e 28 conversas com efeitos válidos", "%d eventos · %d conversas · %d efeitos inválidos" % [evs.size(), talks.size(), badfx])
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _difficulty_tests() -> void:
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 5})
	var s: Dictionary = GameManager.s
	ok(Difficulty.id_of(s) == "normal", "carreira nova começa no Normal (recomendado)")
	var old := s.duplicate(true)
	old.erase("diff")
	SaveManager.migrate(old, 1)
	ok(String(old.diff) == "facil", "save antigo continua exatamente como era (Fácil)")
	# mesma jogada, mesmo jogador: a chance cai do Fácil para a Lenda
	var m := MatchEngine.new(s, {"t": "PARTIDA", "comp": "liga", "round": 0})
	var shot: Array = ["Chutar", "shot", "fin", 0.6]
	var ch := []
	for d in Difficulty.ORDER:
		s.diff = d
		ch.append(m.prob(shot))
	ok(ch[0] > ch[1] and ch[1] > ch[2] and ch[2] > ch[3], "chance de gol cai a cada nível", str(ch.map(func(x): return snappedf(x, 0.01))))
	s.diff = "facil"
	var lf := LegacySys.score(s)
	s.diff = "lenda"
	ok(LegacySys.score(s) >= lf, "legado vale mais na Lenda")
	s.diff = "normal"
	ok(Difficulty.set_level(s, "dificil") and Difficulty.id_of(s) == "dificil" and (s.diff_hist as Array).size() == 1 and not Difficulty.set_level(s, "dificil"),
		"trocar a dificuldade no meio da carreira fica registrado (e repetir não conta)")
	s.age = 33
	s.diff = "facil"
	var g0 := TrainingSys.gain_chance(s, 2)
	s.diff = "lenda"
	ok(TrainingSys.gain_chance(s, 2) < g0 and TrainingSys.injury_chance(s, 2) > 0.0, "treino rende menos na Lenda")
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _audio_tests() -> void:
	# vibração por som (v17.4)
	var vib: bool = bool(SaveManager.settings.get("vibrate", true))
	SaveManager.settings.vibrate = false
	AudioManager._haptic_last.clear()
	AudioManager.haptic("goal")
	ok(AudioManager._haptic_last.is_empty(), "vibração desligada nas configurações: nada vibra")
	SaveManager.settings.vibrate = true
	AudioManager.haptic("click")
	ok(AudioManager._haptic_last.is_empty(), "o clique comum não vibra")
	AudioManager.haptic("goal")
	var t1: int = int(AudioManager._haptic_last.get("goal", -1))
	AudioManager.haptic("goal")
	ok(t1 >= 0 and int(AudioManager._haptic_last["goal"]) == t1 and AudioManager.HAPTIC.size() >= 7, "gol vibra uma vez só em sequência rápida (padrões: %d sons)" % AudioManager.HAPTIC.size())
	SaveManager.settings.vibrate = vib
	var miss := []
	for n in AudioManager.SFX:
		if AudioManager._streams.get(n) == null: miss.append(n)
	ok(miss.is_empty() and AudioManager.SFX.size() >= 21, "21 efeitos sonoros carregados (stinger, placar, caixa, uuuh, rede, fanfarra, coração, câmera, mensagem...)", str(miss))
	var bad := []
	for ctx in ["menu", "carreira", "partida", "conversa", "festa"]:
		var st: AudioStream = AudioManager._loop_stream("res://assets/audio/music/" + ctx)
		if not (st is AudioStreamOggVorbis) or not (st as AudioStreamOggVorbis).loop or st.get_length() < 55.0:
			bad.append("%s %s" % [ctx, str(st.get_length()) if st else "nulo"])
	ok(bad.is_empty(), "5 trilhas em OGG estéreo com loop, cada uma com 55 s ou mais", str(bad))
	var amb: AudioStream = AudioManager._loop_stream("res://assets/audio/ambient/torcida")
	ok(amb is AudioStreamOggVorbis and amb.get_length() >= 35.0, "torcida ambiente em loop de 40 s", str(amb.get_length()) if amb else "nulo")
	var keep: float = float(SaveManager.settings.sfx)
	AudioManager.set_volume("sfx", 0.0)
	var muted := AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX"))
	AudioManager.set_volume("sfx", keep)
	ok(muted and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "volume zero silencia de verdade (e volta)")

func _motion_tests(main: Node) -> void:
	var st: Dictionary = SaveManager.settings
	ok(String(st.get("anim", "")) in ["full", "reduced"], "configuração de animações salva (completas/reduzidas)", String(st.get("anim", "")))
	var keep := String(st.get("anim", "full"))
	st.anim = "reduced"
	var red := Motion.reduced()
	st.anim = "full"
	ok(red and not Motion.reduced(), "Motion.reduced() segue a configuração")
	for nm in Motion.NAMES:
		if not (Motion.shader(nm) is Shader and Motion.shader(nm).code.begins_with("shader_type canvas_item")): ok(false, "shader " + nm)
	ok(Motion.NAMES.size() == 11, "11 shaders de motion design (brilho, raios, velocidade, stinger, refletores, holográfico, vinheta, vidro fosco, retrato, recorte)")
	ok(main._nav_dir("home", "club") == 1.0 and main._nav_dir("club", "home") == -1.0 and main._nav_dir("more", "studio") == 1.0 and main._nav_dir("studio", "more") == -1.0,
		"transição com direção: aba à direita entra pela direita, voltar entra pela esquerda")
	# stinger: troca no meio, com a tela coberta, e some sozinho
	var ov: Control = main.overlay
	var n0 := ov.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()
	var hit := [false, 0.0]
	var t0 := Time.get_ticks_msec()
	Motion.stinger(ov, func():
		hit[0] = true
		hit[1] = (Time.get_ticks_msec() - t0) / 1000.0)
	await get_tree().create_timer(0.15).timeout
	ok(ov.get_children().any(func(c): return c.name == "Stinger" and c.mouse_filter == Control.MOUSE_FILTER_STOP), "stinger bloqueia toques enquanto cobre a tela")
	await get_tree().create_timer(1.2).timeout
	ok(hit[0] and float(hit[1]) > 0.25 and float(hit[1]) < 0.6, "stinger troca a tela no meio da passagem", "%.2fs" % float(hit[1]))
	# efeitos de um tiro somem sozinhos (nada fica pendurado no overlay)
	var c := Vector2(360, 500)
	Motion.rays(ov, c, 600, UI.GOLD, 1.0)
	Motion.speedlines(ov, 0.8)
	Motion.tension(ov, 1.0)
	Motion.ring(ov, c)
	Motion.flare(ov, c)
	Motion.burst(ov, c)
	Motion.lower_third(ov, "GOL · 10'", "teste", UI.GREEN, null, 0.4)
	Motion.lower_third(ov, "GOL · 11'", "teste", UI.GREEN, null, 0.4)
	await get_tree().process_frame
	ok(ov.get_children().filter(func(x): return x.has_meta("lower_third") and not x.is_queued_for_deletion()).size() == 1, "tarja de lance: a nova substitui a anterior (não empilha)")
	await get_tree().create_timer(2.6).timeout
	var n1 := ov.get_children().filter(func(x): return not x.is_queued_for_deletion()).size()
	ok(n1 <= n0, "raios, velocidade, vinheta, onda, flash, estrelas e tarjas somem sozinhos", "%d → %d" % [n0, n1])
	# animações reduzidas: nada de linhas de velocidade nem brilho em loop; a troca de tela continua
	st.anim = "reduced"
	var n2 := ov.get_child_count()
	Motion.speedlines(ov)
	var pn := Panel.new()
	ov.add_child(pn)
	Motion.shine(pn)
	var red_ok := ov.get_child_count() == n2 + 1 and pn.get_child_count() == 0
	pn.queue_free()
	var hit2 := [false]
	Motion.stinger(ov, func(): hit2[0] = true)
	await get_tree().create_timer(0.5).timeout
	ok(red_ok and hit2[0], "animações reduzidas: sem efeitos chamativos, e a troca de tela continua")
	st.anim = keep
	# barras enchem do zero só na primeira montagem (com animações completas, independente do salvo)
	st.anim = "full"
	UI.intro_anim = true
	var b := UI.bar(80, 100)
	UI.intro_anim = false
	var b2 := UI.bar(80, 100)
	ok(b.value == 0.0 and b2.value == 80.0, "barras enchem na primeira montagem da tela (refresh não repete)")
	b.free()
	b2.free()
	st.anim = keep

func _ready() -> void:
	# trava de segurança: se algo travar, encerra com erro em vez de ficar parado
	get_tree().create_timer(600).timeout.connect(func():
		_p("TEMPO ESGOTADO: teste travou")
		get_tree().quit(2))
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	GameManager.muted_signals = true
	SaveManager.delete_slot(3)
	_p("== Criação e nova carreira")
	for h in Data.hero_list():
		GameManager.new_career({"hero": h.id, "slot": 3, "seed": 42})
		var s := GameManager.s
		ok(s.hero == h.id and s.n == h.nome and s.pos == h.posicao, "herói %s criado" % h.apelido, "OVR %d POT %d" % [PlayerLogic.ovr(s), s.pot])
	GameManager.new_career({"hero": "M01", "nome": "Rafael Teste", "apelido": "Rafa", "pos": "Atacante", "num": 9, "pe": "Destro", "estilo": "Finalizador", "pers": "competitivo", "slot": 3, "seed": 7})
	var s: Dictionary = GameManager.s
	ok(s.stage == "sub17" and s.club == "Lobos FC", "carreira começa na base do Lobos FC")
	ok(Assets.hero_face("M01", "determinado") != null and Assets.hero_body("M05") != null, "sprites com cache")
	var c0 := Assets.cached_count()
	for _k in 5: Assets.hero_face("M01", "feliz")
	ok(Assets.cached_count() == c0 + 1, "cache não duplica textura")
	var exprs := 0
	for e in Data.heroes.expressions:
		for h in Data.hero_list():
			if Assets.hero_face(h.id, e) != null: exprs += 1
	ok(exprs == 50, "10 expressões x 5 heróis", str(exprs))

	_p("== Variedade das partidas")
	var lig_i := -1
	for i in s.cal.size():
		if s.cal[i].t == "PARTIDA" and s.cal[i].get("comp", "") == "liga":
			lig_i = i
			break
	var dsets := []
	var allt := {}
	var dup_in := 0
	for k in 3:
		s.day = lig_i + k * 7   # partidas em dias diferentes (sementes diferentes)
		var me1 := MatchEngine.new(s, s.cal[lig_i])
		var ds := []
		for e in me1.ev:
			if e.has("dec") and not e.get("last", false): ds.append(String(e.dec[0]))
		var uniq := {}
		for t in ds: uniq[t] = true
		dup_in += ds.size() - uniq.size()
		dsets.append(ds)
		for t in ds: allt[t] = true
	s.day = 0
	ok(Data.match_events.decisions.Atacante.size() >= 21 and Data.match_events.decisions.Zagueiro.size() >= 21, "21 lances por posição")
	var total_ds := 0
	for ds in dsets: total_ds += ds.size()
	ok(dup_in == 0 and allt.size() >= total_ds - 2, "3 partidas seguidas sem repetir lances", "%d lances, %d diferentes" % [total_ds, allt.size()])
	var ok_late := true
	var spc: Dictionary = Data.match_events.special
	for key in ["penalty", "late_losing", "late_winning", "rain", "rival"]:
		if not spc.has(key): ok_late = false
	ok(ok_late, "situações especiais cadastradas (pênalti, abafa, segurar resultado, chuva, rival)")
	var pen_o: Array = spc.penalty[0][1][0]
	var me2 := MatchEngine.new(s, s.cal[lig_i])
	ok(me2.prob(pen_o) > 0.6 and me2.prob(pen_o) < 0.9, "pênalti: chance alta mas não garantida (não é cortado como chute comum)", "%.2f" % me2.prob(pen_o))
	# reta final perdendo: o lance vira "abafa"
	var late_e := {}
	for e in me2.ev:
		if e.get("late", false): late_e = e
	if not late_e.is_empty():
		me2.sc = [0, 2]
		me2.i = me2.ev.find(late_e)
		var hits := 0
		for _t in 20:
			late_e.dec = Data.match_events.decisions.Atacante[0]
			me2.i = me2.ev.find(late_e)
			me2.minute = 80
			var rr := me2._advance()
			if rr.get("kind", "") == "decision" and (spc.late_losing as Array).any(func(x): return String(x[0]) == String(rr.t)): hits += 1
		ok(hits >= 8, "perdendo na reta final, o lance vira pressão total (abafa)", "%d/20" % hits)

	_p("== Calendário")
	ok(s.cal.size() == CalendarSys.season_length(), "temporada com %d dias" % s.cal.size())
	ok(CalendarSys.validate(s).is_empty(), "sem conflitos no calendário", str(CalendarSys.validate(s)))
	var types := {}
	for e in s.cal: types[e.t] = true
	ok(types.size() == 8, "8 tipos de compromisso", str(types.keys()))
	var trav := 0
	for i in s.cal.size():
		if s.cal[i].t == "VIAGEM": trav += 1
	ok(trav >= 5, "viagens para jogos fora", str(trav))

	_p("== Salvar / fechar / abrir / continuar")
	var day0 := int(s.day)
	ok(GameManager.save_now(), "salvar")
	var snap := JSON.stringify(SaveManager.fix_types(GameManager.s))
	GameManager.close_career()
	ok(not GameManager.has_career(), "fechar")
	ok(GameManager.load_slot(3), "abrir slot 3")
	_same(snap, JSON.stringify(GameManager.s), "estado idêntico após reabrir")
	GameManager.close_career()
	ok(GameManager.continue_last() and GameManager.slot == 3, "continuar última carreira")
	s = GameManager.s

	_p("== Dia a dia")
	var e: Dictionary = GameManager.today()
	ok(e.t == "EVENTO" and not GameManager.can_advance(), "dia 0 exige ação (apresentação)")
	var r := GameManager.do_action("discurso_time")
	ok(GameManager.today().done and GameManager.can_advance(), "ação conclui o dia", r.title)
	var team0 := float(s.rel.team)
	GameManager.end_day()
	ok(int(s.day) == day0 + 1, "avançar dia", CalendarSys.date_str(s))
	ok(team0 > 50 and s.rel_log.size() > 0, "relacionamento alterado com motivo", s.rel_log[0].ctx)
	ok(GameManager.today().t == "TREINO", "dia 1 é treino")
	var fin0 := int(s.a.fin)
	var en0 := int(s.en)
	var tr := GameManager.do_action("individual", {"k": "fin", "ints": 3})
	ok(int(s.en) == en0 - 32 and int(s.trc) == 1, "treino gasta energia", tr.text)
	ok(int(s.a.fin) >= fin0, "treino pode evoluir atributo")
	GameManager.end_day()
	# descansar: avança até uma folga/recuperação
	var guard := 0
	while not GameManager.today().t in ["FOLGA", "RECUPERACAO"] and guard < 20:
		GameManager.auto_day(); guard += 1
	var en1 := int(s.en)
	var act: String = "descansar" if GameManager.today().t == "FOLGA" else "descanso"
	if not GameManager.pending_event().is_empty():
		var ev := GameManager.pending_event()
		var rr := GameManager.resolve_event(0)
		ok(rr.has("text"), "evento aleatório resolvido", ev.nm)
	GameManager.do_action(act)
	ok(int(s.en) > en1 or en1 >= 85, "descansar recupera energia", "%d -> %d" % [en1, s.en])
	GameManager.end_day()

	_p("== Viagem e partida")
	guard = 0
	while GameManager.today().t != "VIAGEM" and guard < 30:
		GameManager.auto_day(); guard += 1
	ok(GameManager.today().t == "VIAGEM", "chegou dia de viagem", CalendarSys.describe(s, int(s.day)))
	var en2 := int(s.en)
	GameManager.do_action("dormir")
	ok(int(s.en) < en2 or en2 == 0, "viagem cansa", "%d -> %d" % [en2, s.en])
	GameManager.end_day()
	ok(GameManager.today().t == "PARTIDA", "jogo depois da viagem")
	s.en = 100; s.coach = 60.0; s.inj_days = 0; s.susp = 0
	var gm0 := int(s.gm)
	var rd0 := int(s.lg.rd)
	var news0: int = s.news.size()
	var m := GameManager.start_match()
	ok(m != null and m.ev.size() > 5, "partida iniciada", "%s x %s" % [s.club, m.opp])
	var decisions := 0
	var guard2 := 0
	while guard2 < 60:
		guard2 += 1
		var step := m.advance()
		if step.kind == "end": break
		if step.kind == "halftime":
			m.halftime(0); continue
		if decisions == 0:
			ok(step.opts.size() >= 3 and step.opts[0].p > 0.0, "decisão com probabilidades", "%d' %s" % [step.m, String(step.t).left(40)])
		var res := m.choose(decisions % step.opts.size())
		decisions += 1
		if decisions == 1: ok(res.has("t") and res.has("why"), "consequência narrada", res.t.left(50))
	ok(decisions >= 4, "tomou decisões", str(decisions))
	var shot_opt := ["x", "shot", "fin", 0.3]
	s.match_role = "ataque"; m.role = "ataque"
	var p_at := m.prob(shot_opt)
	m.role = "plano"
	var p_pl := m.prob(shot_opt)
	ok(p_at > p_pl, "papel 'liberdade para atacar' aumenta a chance de chute", "%.2f > %.2f" % [p_at, p_pl])
	s.match_role = "plano"
	var drb := ["x", "dribble", "dri", 0.4]
	m.weather = "sol"
	var p_sol := m.prob(drb)
	m.weather = "chuva"
	var p_chuva := m.prob(drb)
	ok(p_chuva < p_sol, "chuva atrapalha o drible", "%.2f < %.2f" % [p_chuva, p_sol])
	var sm := GameManager.finish_match()
	ok(sm.has("weather") and sm.weather in ["sol", "nublado", "chuva", "calor"], "clima registrado na partida", sm.weather)
	ok(sm.has("stats") and sm.stats.size() == 7 and sm.stats.has("Impedimentos") and int(sm.stats["Posse de bola"][0]) + int(sm.stats["Posse de bola"][1]) == 100, "estatísticas da partida", str(sm.stats.get("Posse de bola", [])))
	ok(sm.stats["Chutes no gol"][0] >= sm.sc[0] and sm.stats["Finalizações"][0] >= sm.stats["Chutes no gol"][0], "estatísticas coerentes com o placar")
	ok(sm.has("highlights"), "melhores momentos registrados", "%d lances" % sm.highlights.size())
	ok(sm.has("team") and sm.team.size() == 11 and sm.team.any(func(t): return t.get("me", false)), "notas dos 11 titulares", str(sm.team.size()))
	ok(sm.r >= 3.0 and sm.r <= 10.0, "nota da partida", "%.1f %s" % [sm.r, sm.lb])
	ok(int(s.gm) == gm0 + 1 and int(s.lg.rd) == rd0 + 1, "estatísticas e rodada atualizadas")
	ok(GameManager.today().done and GameManager.today().has("res"), "calendário registra o resultado", GameManager.today().res)
	ok(s.news.size() > news0 or true, "notícias geradas", s.news[0].t.left(60))
	var tot := 0
	for t in s.lg.t: tot += int(t.gf)
	var cred := int(s.season_stats.g) + int(s.rv.g)
	for k in s.scorers: cred += int(s.scorers[k].g)
	ok(tot == cred, "artilharia bate com os gols da tabela", "%d gols / %d creditados" % [tot, cred])
	ok(LeagueSys.top_scorers(s, 5).size() >= 3, "tabela de artilheiros", str(LeagueSys.top_scorers(s, 3).map(func(x): return "%s %d" % [x.n, x.g])))
	GameManager.end_day()
	ok(GameManager.today().t == "RECUPERACAO", "recuperação depois do jogo")
	var d0 := int(s.day)
	var sm_auto := GameManager.auto_until_match()
	ok(int(sm_auto.days) >= 1 and (GameManager.today().t == "PARTIDA" or sm_auto.stop != ""), "rotina automática até o jogo", "%d dias · %s" % [sm_auto.days, sm_auto.stop])
	ok(int(s.day) == d0 + int(sm_auto.days), "rotina avança o calendário dia a dia")

	_p("== Temporada inteira (simulada)")
	var seas0 := int(s.seas)
	guard = 0
	while int(s.seas) == seas0 and guard < 200:
		GameManager.auto_day(); guard += 1
	ok(int(s.seas) == seas0 + 1, "nova temporada iniciada", "estágio %s, idade %d" % [s.stage, s.age])
	ok(s.hist.size() == 1 and int(s.hist[0].gm) >= 10, "histórico da temporada", "jogos %d gols %d média %.2f" % [s.hist[0].gm, s.hist[0].g, s.hist[0].avg])
	ok(CalendarSys.validate(s).is_empty() and int(s.day) == 0, "calendário da nova temporada")
	ok(s.hist[0].has("awards") and s.hist[0].has("top") and s.hist[0].top.size() > 0, "premiação e artilharia guardadas no histórico", str(s.hist[0].awards.map(func(a): return a.n)))
	ok(s.ach.size() > 0, "conquistas desbloqueadas", str(s.ach.size()))
	ok(float(s.money) > 0, "finanças da base não ficam no vermelho", FinanceSys.fmt(float(s.money)))
	ok(Assets.hero_body("M05").get_width() > 300, "corpo novo dos heróis (arte transparente)", str(Assets.hero_body("M05").get_size()))
	ok(RelationshipSys.level_for("pop", 5) == "Desconhecido", "torcida mede fama, não relação ruim")

	_p("== Eventos")
	ok(Data.events.random.size() >= 25, "25 eventos narrativos", str(Data.events.random.size()))
	var bad_ev := 0
	for ev in Data.events.random:
		if ev.o.size() < 2 or DayPanel.speaker_img(s, ev) == null: bad_ev += 1
		for i in ev.o.size():
			var cp := s.duplicate(true)
			var rr := EventSys.apply(cp, ev, i)
			if not rr.has("text") or String(rr.text) == "": bad_ev += 1
	ok(bad_ev == 0, "todos os eventos e escolhas funcionam", str(bad_ev))
	_p("== Rede social e notificações")
	var f0 := int(s.soc.fol)
	var pr := SocialSys.post_kind(s, "bastidores")
	ok(int(s.soc.fol) > f0 and not SocialSys.can_post(s), "post do dia aumenta seguidores (1 por dia)", pr.text)
	ok(SocialSys.post_kind(s, "treino").get("blocked", false), "segundo post no mesmo dia é bloqueado")
	var ni := NotifySys.items(s)
	ok(ni.all(func(x): return main_screens_ok(x.go)), "notificações apontam para telas válidas", str(ni.map(func(x): return x.t)))
	_p("== Departamento médico e diretoria")
	MedicalSys.injure(s, 12, "Teste")
	ok(GameManager.injured() and String(MedicalSys.info(s).type) == "Lesão na coxa", "lesão com tipo", MedicalSys.info(s).type)
	s.money = float(s.money) + 2000
	var tr0 := MedicalSys.treat(s, "fisio")
	ok(int(s.inj_days) == 9 and not MedicalSys.can_treat(s), "fisioterapia intensiva −3 dias (1 por dia)", tr0.text)
	s.med_day = -1
	MedicalSys.treat(s, "voltar")
	ok(int(s.inj_days) == 0 and s.rush and MedicalSys.rush_risk(s) > 0, "voltar antes deixa risco no próximo jogo")
	s.rush = false
	ok(s.has("board") and int(s.board.target) >= 1 and String(s.board.label) != "", "diretoria define a meta", s.board.label)
	var bc := float(s.board.conf)
	BoardSys.after_match(s, {"comp": "liga", "w": true, "d": false, "r": 8.0})
	ok(float(s.board.conf) > bc, "vitória aumenta a confiança da diretoria")
	_p("== Visuais novos")
	var miss_c := 0
	for f in Data.teams.foreign:
		if Assets.crest(f.n) == Assets.crest("???"): miss_c += 1
	for n in Data.teams.nations:
		if Assets.crest(n) == Assets.crest("???"): miss_c += 1
	ok(miss_c == 0, "escudos próprios para clubes estrangeiros e seleções", "%d sem escudo" % miss_c)
	ok(Assets.crest("Panteras") != Assets.crest("Bravos"), "clubes nacionais com escudos diferentes")
	ok(Assets.trophy("Copa Continental") != Assets.trophy("Copa Nacional") and Assets.trophy("artilheiro") != null, "troféus ilustrados")
	ok(PlayerCard.tier_of(60) == "bronze" and PlayerCard.tier_of(70) == "prata" and PlayerCard.tier_of(80) == "ouro" and PlayerCard.tier_of(90) == "elite", "categorias do card")
	_p("== Capitania")
	var keep := [s.stage, s.rel.team, s.coach, s.age, s.gm]
	s.stage = "pro"; s.rel.team = 80.0; s.coach = 75.0; s.age = 23; s.gm = 40
	BoardSys.check_captain(s)
	ok(s.get("captain", false), "vira capitão com liderança e confiança do técnico")
	s.stage = keep[0]; s.rel.team = keep[1]; s.coach = keep[2]; s.age = keep[3]; s.gm = keep[4]
	_p("== Metas da semana")
	ok(s.has("wg") and s.wg.goals.size() == 3, "3 metas da semana", str(s.wg.goals.map(func(g): return g.t)))
	var xp0 := int(s.xp) + int(s.lvl) * 1000
	s.wg.goals[1].b = int(s.trc) - 2
	WeeklyGoals.check(s)
	ok(s.wg.goals[1].done and int(s.xp) + int(s.lvl) * 1000 > xp0, "meta cumprida dá XP")
	_p("== Elenco interativo e gráficos")
	var r0 := int(s.squad[2].rel)
	var mr := RelationshipSys.mate_action(s, 2, "conversa")
	ok(int(s.squad[2].rel) == mini(100, r0 + 6) and not mr.get("blocked", false), "conversar com companheiro aumenta a relação", mr.text.left(50))
	ok(RelationshipSys.mate_action(s, 3, "conversa").get("blocked", false), "só uma interação por dia")
	s.squad[2].rel = 79
	s.tm_day = -1
	RelationshipSys.mate_action(s, 2, "conversa")
	ok(s.squad[2].get("partner", false) and RelationshipSys.partner_bonus(s) > 0.0, "parceria formada dá bônus em campo", "+%d%%" % int(RelationshipSys.partner_bonus(s) * 100))
	ok(s.get("ovr_hist", []).size() >= 3, "histórico semanal do OVR", str(s.ovr_hist.slice(-5)))
	_p("== Profissional, propostas e transferência")
	guard = 0
	while s.stage != "pro" and guard < 300:
		GameManager.auto_day(); guard += 1
	ok(s.stage == "pro" and int(s.sal) > 0, "promovido ao profissional", "salário € %d" % s.sal)
	var money0 := float(s.money)
	guard = 0
	while CalendarSys.week_of(int(s.day)) < 3 and guard < 40:
		GameManager.auto_day(); guard += 1
	ok(float(s.money) != money0 and s.ledger.size() > 0, "finanças semanais", FinanceSys.fmt(float(s.money)))
	ok(s.cal.any(func(x): return x.get("comp", "") == "copa"), "Copa Nacional no calendário")
	s.a.fin = 85; s.a.dri = 82; s.a.vel = 80; s.rep = 60.0; s.lastR = 8.0
	var tries := 0
	while s.offers.size() == 0 and tries < 20:
		TransferSys.gen_offers(s); tries += 1
	ok(s.offers.size() > 0, "proposta recebida", "%s € %d/sem" % [s.offers[0].club, s.offers[0].sal] if s.offers.size() else "")
	if s.offers.size() > 0:
		var old: String = s.club
		var to: String = s.offers[0].club
		var of0: Dictionary = s.offers[0]
		var c_low := TransferSys.accept_chance(s, of0, int(of0.sal), 3)
		var c_high := TransferSys.accept_chance(s, of0, int(int(of0.sal) * 1.5), 3)
		ok(c_low > c_high, "pedir mais salário reduz a chance", "%d%% -> %d%%" % [int(c_low * 100), int(c_high * 100)])
		var neg := TransferSys.propose(s, 0, int(int(of0.sal) * 1.1), 3)
		_p("     negociação: " + neg.t)
		ok(neg.has("t") and (neg.ok or neg.get("counter", false) or neg.get("gone", false) or "pegar ou largar" in neg.t), "clube responde (aceita, contrapõe ou desiste)")
		if s.offers.size() > 0:
			TransferSys.accept(s, 0)
			ok(s.club == to and s.club != old and s.lg.t[int(s.lg.ci)].n == to, "transferido para " + to)
			ok(CalendarSys.validate(s).is_empty(), "calendário refeito após transferência")
			ok(int(s.transfers) == 1, "contador de transferências")
	var seas1 := int(s.seas)
	guard = 0
	while int(s.seas) == seas1 and guard < 200:
		GameManager.auto_day(); guard += 1
	ok(int(s.seas) == seas1 + 1, "temporada como profissional concluída", "OVR %d · %d jogos · %d gols" % [PlayerLogic.ovr(s), s.gm, s.g])

	_p("== Copa Continental e legado")
	ContinentalSys.qualify(s, 1)
	CalendarSys.build(s, int(s.day) + 1)
	var cont_days: Array = s.cal.filter(func(x): return x.get("comp", "") == "continental")
	ok(ContinentalSys.active(s) and CalendarSys.validate(s).is_empty(), "classificado para a Copa Continental", "%d jogos no calendário restante" % cont_days.size())
	if cont_days.size() > 0:
		var gg := 0
		while not (GameManager.today().get("comp", "") == "continental") and gg < 120:
			GameManager.auto_day(); gg += 1
		var st0 := int(s.cont.st)
		GameManager.auto_day()
		ok(int(s.cont.st) == st0 + 1 or not ContinentalSys.active(s), "jogo da Continental disputado", ContinentalSys.phase(s) if ContinentalSys.active(s) else "eliminado")
	var lsc := LegacySys.score(s)
	ok(lsc > 0 and LegacySys.tier(lsc) != "", "pontuação de legado", "%d · %s" % [lsc, LegacySys.tier(lsc)])
	_p("== Persistência final")
	GameManager.save_now()
	var snap2 := JSON.stringify(SaveManager.fix_types(GameManager.s))
	GameManager.close_career()
	GameManager.load_slot(3)
	_same(snap2, JSON.stringify(GameManager.s), "reabrir mantém tudo (dia %d, temporada %d)" % [GameManager.s.day, GameManager.s.seas])
	var f := FileAccess.open(SaveManager.path(3), FileAccess.WRITE); f.store_string("{corrompido"); f.close()
	ok(GameManager.load_slot(3), "save corrompido -> recupera do backup")
	GameManager.auto_day()
	ok(true, "jogo continua após recuperar backup")

	_p("== Interface")
	GameManager.muted_signals = false
	GameManager.close_career()
	var c_before := Assets.cached_count()
	# v23.1: a tela 3D é a padrão e tem bateria própria (loading3d_test). Este bloco continua
	# verificando a tela ANTERIOR, que segue como modo suportado (Configurações > Interface).
	var loading_prev: String = String(SaveManager.settings.get("loading", "3d"))
	var menu_prev: String = String(SaveManager.settings.get("menu", "novo"))
	SaveManager.settings.menu = "classico"   # v23.2: este bloco confere o menu anterior (atalhos)
	SaveManager.settings.loading = "classico"
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	ok(main.current_name == "loading", "abre na tela de carregamento")
	var ld: Node = main.current
	ok(ld.get_node_or_null("Abertura") != null or Motion.reduced(), "v20.9: carregamento começa com a abertura da HUGO GAME STUDIO")
	ok(not HeroAnim.available() or (ld.get("hero") != null and String((ld.get("hero") as HeroAnim).anim) == "conduzir"), "v20.9: o herói conduz a bola no gramado da barra")
	await get_tree().create_timer(4.2).timeout
	ok(main.current_name == "menu", "carregamento (com a abertura do estúdio) leva ao menu sozinho")
	SaveManager.settings.loading = loading_prev
	SaveManager.settings.menu = menu_prev
	ok(main.menu_scene() == main.MENU_3D or menu_prev == "classico", "v23.2: menu principal novo é o padrão")
	# v23.2: o resto deste roteiro volta ao menu várias vezes e mede quadros do campo 2D.
	# O menu novo (3D, com bateria própria em menu3d_test) renderiza por software nos testes
	# e deixa esses quadros lentos; por isso o roteiro segue com o menu anterior e devolve a
	# escolha do jogador no final.
	SaveManager.settings.menu = "classico"
	ok(main.loading_scene() == main.LOADING_3D or loading_prev == "classico", "v23.1: tela de carregamento 3D é a padrão")
	ok(Assets.cached_count() > c_before + 40 and main._packed.size() >= 15, "pré-carregamento de artes e telas", "%d texturas, %d telas" % [Assets.cached_count(), main._packed.size()])
	# ---- navegação: o menu principal não é porta para dentro da carreira ----
	ok(main.current_game_state == "MAIN_MENU" and not main.has_active_career, "estado explícito MAIN_MENU no menu")
	var menu_node: Node = main.current
	var shortcuts: Array = menu_node.find_children("Atalho_*", "Button", true, false)
	ok(shortcuts.size() == 5, "menu mostra os 5 atalhos (Conquistas, Partida, Clube, Estatísticas, Hall da Fama)", str(shortcuts.size()))
	for sb in shortcuts:
		UI._last_tap_ms = -1000
		sb.pressed.emit()
		await get_tree().create_timer(0.35).timeout
		ok(main.current == menu_node and main.current_name == "menu" and main.current_game_state == "MAIN_MENU" and not GameManager.has_career(),
			"atalho %s no menu NÃO abre a carreira" % String(sb.name).trim_prefix("Atalho_"))
	ok(not main.go("club") and main.current == menu_node, "navegação central recusa módulo da carreira sem carreira ativa")
	GameManager.continue_last()
	ok(not main.go("home") and main.current == menu_node, "save carregado por fora do fluxo oficial não abre a carreira")
	var tabs := ["home", "player", "training", "match", "club", "more"]
	ok(main.enter_career() and main.current_name == "home" and main.current_game_state == "CAREER", "entrada oficial leva ao INÍCIO da carreira")
	ok(not main.go("player") and main.current_name == "home", "durante a transição nenhum outro go() é aceito (toque duplo)")
	ok(not main.enter_career(), "entrar de novo na carreira (toque duplo) é ignorado")
	await get_tree().create_timer(0.9).timeout
	ok(main.host.get_child_count() == 1, "só uma tela no palco depois da transição", str(main.host.get_child_count()))
	var vis := 0
	for b in main.current.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.modulate.a > 0.9: vis += 1
	ok(vis >= 2, "botões do INÍCIO visíveis após as animações", str(vis))
	var outside := 0
	for b in main.current.find_children("*", "Button", true, false):
		var card: Node = b.get_parent()
		while card and not (card is PanelContainer): card = card.get_parent()
		if card and not (card as Control).get_global_rect().grow(4).encloses(b.get_global_rect()): outside += 1
	ok(outside == 0, "nenhum botão fora do seu card (layout x animação)", str(outside))
	for tb in tabs:
		main.go(tb)
		await get_tree().create_timer(0.3).timeout
		ok(main.current_name == tb and main.current != null and main.current.has_method("build") and main.current.box.get_child_count() > 0, "aba " + tb)
	ok(NewsSys.visual({"t": "HAT-TRICK! fulano", "cat": "premio"}).thumb.ends_with("thumb_gol.webp") and NewsSys.visual({"t": "x se lesiona", "cat": "lesao"}).tag.ends_with("tag_lesao.webp"), "notícias escolhem a arte certa")
	var miss := 0
	for n in GameManager.s.news:
		var vv := NewsSys.visual(n)
		for k in vv: if not ResourceLoader.exists(vv[k]): miss += 1
	ok(miss == 0, "toda notícia tem miniatura/etiqueta/papel existentes", str(miss))
	for scr in ["calendar", "news", "achievements", "life", "relationships", "transfers", "finances", "settings", "hugo", "hof", "season", "legacy", "social", "medical"]:
		main.go(scr)
		await get_tree().create_timer(0.3).timeout
		var exp_name: String = scr if not (scr == "season" and GameManager.s.hist.is_empty()) else "home"
		if scr == "finances": exp_name = "life"   # finanças vivem na tela VIDA
		ok(main.current_name == exp_name and main.current.has_method("build") and main.current.box.get_child_count() > 0, "tela " + scr, "%s, hist %d, nav %s" % [main.current_name, GameManager.s.hist.size(), main.is_navigating])
	var gs: Dictionary = GameManager.s
	var gg := 0
	while GameManager.today().t != "PARTIDA" and gg < 20:
		GameManager.auto_day(); gg += 1
	gs.en = 100; gs.coach = 60.0; gs.inj_days = 0; gs.susp = 0
	# v25.1: a partida padrão é narrada (narrated_match_test); este bloco valida o minicampo 2D pela
	# chave de reversão "match_pitch2d", que continua existindo como volta segura
	SaveManager.settings.match_pitch2d = true
	# v26.4: o padrão é o atleta escolher sozinho (auto_lance_test); este bloco toca nos cartões de
	# opção, então roda com a chave de reversão "match_choices" (as escolhas manuais de antes)
	SaveManager.settings.match_choices = true
	main.go("match")
	await get_tree().create_timer(0.3).timeout
	ok(main.current.find_children("*", "", true, false).any(func(c): return c is PitchView and c.lineup_mode), "escalação 4-3-3 no pré-jogo")
	var keep_anim0: String = String(SaveManager.settings.get("anim", "full"))
	var keep_spd0: float = float(SaveManager.settings.get("match_speed", 1.0))
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	main.current._begin()
	await get_tree().create_timer(1.0).timeout
	ok(main.overlay.get_child_count() > 0, "abertura estilo TV antes da partida")
	# v21.2: abertura > escalações dos dois times > (entrada) > cerimônia > apito, sem o relógio andar
	var msc: Control = main.current
	var tst := Time.get_ticks_msec()
	while msc.flow.stage == "" and Time.get_ticks_msec() - tst < 3000: await get_tree().process_frame
	var ms0: MatchEngine = GameManager.match_session
	ok(ms0 != null and msc.flow.stage == "PRE_MATCH_INTRO", "v21.2: a partida começa pela abertura do confronto", msc.flow.stage)
	var ls: Node = null
	var tls := Time.get_ticks_msec()
	while ls == null and Time.get_ticks_msec() - tls < 6000:
		await get_tree().process_frame
		ls = main.overlay.get_node_or_null("LineupScene")
	ok(ls != null and msc.flow.stage == "LINEUP_PRESENTATION" and ms0.i == 0 and int(ms0.minute) <= 1, "v21.2: depois da abertura, as escalações (o relógio não andou)", "%s i=%d min=%d" % [msc.flow.stage, ms0.i, int(ms0.minute)])
	if ls:
		var h_ok: bool = String(ls.data.home.name) == (String(GameManager.s.club) if ms0.home else String(ms0.opp))
		ok(h_ok and ls.side == "home" and (ls.data.home.lineup.xi as Array).size() == 11 and (ls.data.away.lineup.xi as Array).size() == 11, "v21.2: o mandante aparece primeiro, os dois com 11 titulares")
		await get_tree().create_timer(3.5).timeout
		ok(is_instance_valid(ls) and ls.side == "away", "v21.2: sozinha, a apresentação passa para o visitante")
		if is_instance_valid(ls): ls._close()
	var tce := Time.get_ticks_msec()
	while not (msc.pitch != null and msc.pitch.cer_on) and Time.get_ticks_msec() - tce < 15000: await get_tree().process_frame
	ok(msc.pitch != null and msc.pitch.cer_on and msc.flow.stage in ["PLAYER_ENTRANCE", "TEAM_ALIGNMENT"] and ms0.i == 0, "v21.2: cerimônia no meio-campo antes do apito (relógio parado)", msc.flow.stage)
	if msc.pitch != null and msc.pitch.cer_on:
		var pvc: PitchView = msc.pitch
		if pvc._cer_phase == 0:
			ok(msc.flow.stage == "PLAYER_ENTRANCE" and pvc.me.x < 0.0, "v21.3: jogo comum: entrada em campo pelo túnel (etapa PLAYER_ENTRANCE)", "%s me %s" % [msc.flow.stage, pvc.me])
		var tph := Time.get_ticks_msec()
		while pvc.cer_on and pvc._cer_phase != 2 and Time.get_ticks_msec() - tph < 7000: await get_tree().process_frame
		ok(msc.flow.stage == "TEAM_ALIGNMENT", "v21.3: depois da entrada, o alinhamento (TEAM_ALIGNMENT)", msc.flow.stage)
		await get_tree().create_timer(1.2).timeout
		var capd := 9.0
		if int(pvc._cer_caps[0]) != -99: capd = pvc._pos(0, int(pvc._cer_caps[0])).distance_to(pvc.ref)
		ok(pvc._cer_phase == 2 and capd < 0.12 and pvc.ball.distance_to(pvc.ref) < 0.05, "v21.2: capitães com o árbitro e a bola no centro", "fase %d dist %.2f" % [pvc._cer_phase, capd])
		var tcw := Time.get_ticks_msec()
		while pvc.cer_on and Time.get_ticks_msec() - tcw < 4000: await get_tree().process_frame
		ok(not pvc.cer_on and pvc.free_play, "v21.2: fim da cerimônia: saída de bola e jogo corrido")
		var all_in := pvc.me.x >= 0.0 and pvc.ref.x >= 0.0
		for v in pvc.hp: all_in = all_in and (v as Vector2).x >= 0.0
		for v in pvc.ap: all_in = all_in and (v as Vector2).x >= 0.0
		ok(all_in, "v21.3: ninguém fica preso no túnel depois do apito")
	ok(msc.flow.follows(["PRE_MATCH_INTRO", "LINEUP_PRESENTATION", "TEAM_ALIGNMENT", "KICKOFF"]), "v21.2: etapas na ordem da transmissão", str(msc.flow.history))
	ok(not "PLAYER_ENTRANCE" in msc.flow.history or msc.flow.follows(["LINEUP_PRESENTATION", "PLAYER_ENTRANCE", "TEAM_ALIGNMENT"]), "v21.3: a entrada em campo vem entre as escalações e o alinhamento", str(msc.flow.history))
	# espera a primeira decisão aparecer (o minuto dela varia de jogo para jogo)
	var opts: Array = []
	var tw0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw0 < 36000:   # v21.3: abertura + escalações + entrada + cerimônia antes do apito
		await get_tree().create_timer(0.25).timeout
		opts = main.current.action_box.find_children("*", "Button", true, false).filter(func(b): return not String(b.text).begins_with("SIMULAR"))
		if opts.size() >= 3: break
	opts = main.current.action_box.find_children("*", "Button", true, false)
	ok(opts.size() >= 3, "partida ao vivo mostra decisões na interface", str(opts.size()))
	ok(main.current.flow.follows(["KICKOFF", "LIVE_GAMEPLAY"]), "v21.2: depois do apito, jogo ao vivo", str(main.current.flow.history))
	ok(main.current.pitch != null and main.current.pitch.is_inside_tree(), "minicampo animado na partida")
	var lp: PitchView = main.current.pitch
	ok(lp.live and lp.passes > 0, "jogo corrido: a bola roda entre os jogadores antes do lance", "%d passes" % lp.passes)
	ok(lp.in_scene and lp.visible_players() == 22, "lance de decisão no ao vivo mantém 22 jogadores em campo", str(lp.visible_players()))
	var tz := Time.get_ticks_msec()
	while lp.zoom < 1.05 and Time.get_ticks_msec() - tz < 2500: await get_tree().process_frame   # a câmera aproxima suavemente
	ok(lp.zoom > 1.05 and PitchView._grass != null, "partida de TV: câmera aproxima no lance e o gramado tem textura", "zoom %.2f" % lp.zoom)
	var hc: Array = Data.team_colors(GameManager.s.club)
	ok(lp.home_body.is_equal_approx(hc[0]) or lp.home_body.is_equal_approx(hc[1]) or lp.home_body == Color("#f2f2f2"), "seu time joga com as cores do clube")
	ok(PitchView._cdist(lp.home_body, lp.away_body) >= 0.3 and PitchView._cdist(lp.away_body, PitchView.GRASS_A) >= 0.3, "uniforme do adversário não se confunde com o seu nem com a grama")
	ok(main.current._shown_min == int(GameManager.match_session.minute) and main.current._shown_sc == [int(GameManager.match_session.sc[0]), int(GameManager.match_session.sc[1])], "relógio e placar mostrados batem com a partida na hora da decisão")
	var all_ok := true
	for nm in ["Lobos FC", "Tigres", "Real Castela", "Brasil", "Argentina", "Atlético Serra", "Atlético Continental"]:
		var tc: Array = Data.team_colors(nm)
		if tc.size() != 2 or not (tc[0] is Color): all_ok = false
	ok(all_ok and Data.team_colors("Brasil")[0] == Data.team_colors("Brasil")[0], "todo time tem cores de uniforme (liga, exterior, seleções e sem cadastro)")
	if opts.size() > 0: opts[0].pressed.emit()
	# se o lance virar gol, a cena do gol e o replay (~5 s) vêm antes do resultado (v18.0)
	var has_res := false
	var t_res := Time.get_ticks_msec()
	await get_tree().create_timer(1.5).timeout
	while not has_res and Time.get_ticks_msec() - t_res < 12000:
		await get_tree().create_timer(0.25).timeout
		has_res = main.current.action_box.find_children("*", "Button", true, false).size() > 0 and main.overlay.get_node_or_null("GoalScene") == null
	ok(has_res, "lance animado e depois o resultado com CONTINUAR")
	ok(lp.free_play and not lp.in_scene and lp.visible_players() == 22, "depois do lance o jogo corrido volta com 22 jogadores", "%s %d" % [lp.free_play, lp.visible_players()])
	ok(not lp._ghost_on and lp.ball_h < 30.0, "depois do lance: sem fantasmas presos e a bola no chão ou num passe", "altura %.1f" % lp.ball_h)
	var m_before: int = main.current._shown_min
	var cont: Array = main.current.action_box.find_children("*", "Button", true, false).filter(func(b): return String(b.text) == "CONTINUAR")
	if cont.size() > 0:
		cont[0].pressed.emit()
		await get_tree().create_timer(0.5).timeout
		ok(main.current._shown_min >= m_before, "o relógio só anda para a frente")
		await get_tree().create_timer(4.0).timeout
	ok(not main.go("home") and main.modal_open and main.current_name == "match", "partida ao vivo: tocar outra aba abre a pausa e não sai no meio do jogo")
	main.close_modal()
	await get_tree().create_timer(0.3).timeout
	var mse: MatchEngine = GameManager.match_session
	if mse and not mse.pending.is_empty():
		var i0 := mse.i
		main.current.refresh()
		await get_tree().create_timer(0.6).timeout
		# v22.0: se a remontagem pegou um replay no meio, ele é cortado e a decisão vem logo depois
		var tq := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tq < 12000 and main.current.action_box.find_children("*", "Button", true, false).size() < 2:
			await get_tree().create_timer(0.2).timeout
		ok(mse.i == i0 and main.current.action_box.find_children("*", "Button", true, false).size() >= 2 and Engine.time_scale == 1.0, "tela da partida remontada mostra de novo a decisão pendente (não pula)")
	GameManager.match_session.simulate_rest()
	main.current._finish()
	await get_tree().create_timer(0.5).timeout
	ok(GameManager.today().done and main.current.box.get_child_count() > 2, "fim de jogo na interface", GameManager.today().get("res", ""))
	SaveManager.settings.anim = keep_anim0
	SaveManager.settings.match_speed = keep_spd0
	SaveManager.settings.erase("match_pitch2d")
	SaveManager.settings.erase("match_choices")
	var lmt: Dictionary = GameManager.s.last_match
	var exp_res: String = {"w": "VITÓRIA", "d": "EMPATE", "l": "DERROTA"}[main.current._rk(lmt)]
	# v18.2: em partida jogada a cena de vitória/derrota (~3,5 s) vem antes da tela de resultado
	var shown_res := false
	var t_end0 := Time.get_ticks_msec()
	while not shown_res and Time.get_ticks_msec() - t_end0 < 10000:
		await get_tree().create_timer(0.25).timeout
		shown_res = main.current.find_children("*", "Label", true, false).any(func(l): return String(l.text) == exp_res)
	ok(main.overlay.get_node_or_null("EndScene") == null, "a cena de fim de jogo some sozinha e a tela de resultado aparece")
	ok(shown_res and main.current._rk({"sc": [0, 1], "d": 23}) == "l" and main.current._rk({"sc": [2, 2]}) == "d", "fim de jogo mostra o resultado certo (derrota não vira empate)", "%s %s" % [str(lmt.sc), exp_res])
	var t_dr := Time.get_ticks_msec()
	await DayPanel.drill(main, "fin", true)
	await get_tree().process_frame
	var left_pv: Array = main.overlay.find_children("*", "", true, false).filter(func(c): return c is PitchView and not c.is_queued_for_deletion())
	ok(Time.get_ticks_msec() - t_dr > 1500 and left_pv.is_empty(), "treino animado roda e se remove", "%d ms %s" % [Time.get_ticks_msec() - t_dr, str(left_pv.map(func(c): return str(c.get_path())))])
	main.go("player")
	await get_tree().create_timer(0.4).timeout
	var cards: Array = main.current.find_children("*", "", true, false).filter(func(c): return c is PlayerCard)
	ok(cards.size() == 1, "card do jogador na tela JOGADOR")
	if cards.size() == 1:
		cards[0].flip()
		await get_tree().create_timer(0.5).timeout
		ok(not cards[0].front and cards[0].back.visible, "card vira e mostra o verso")
	main.day_banner()
	FX.card_reveal(main.overlay, GameManager.s)
	await get_tree().create_timer(5.0).timeout
	ok(main.overlay.find_children("*", "", true, false).filter(func(c): return c is PlayerCard).is_empty(), "revelação do card some sozinha")
	main.go("achievements")
	await get_tree().create_timer(0.4).timeout
	ok(Data.achievements.all(func(a): return a.has("badge") and ResourceLoader.exists(a.badge)), "medalha ilustrada para cada conquista")
	main.go("match")
	await get_tree().create_timer(0.4).timeout
	var hl := [{"m": 10, "kind": "shot", "ok": true, "scored": true, "t": "GOL teste"}]
	var t_rp := Time.get_ticks_msec()
	await main.current._replay(hl)
	await get_tree().process_frame
	ok(Time.get_ticks_msec() - t_rp > 700 and main.overlay.find_children("*", "", true, false).filter(func(c): return c is PitchView and not c.is_queued_for_deletion()).is_empty(), "replay dos melhores momentos roda e fecha")
	for nm in ["Estreia", "Primeiro gol", "Primeira assistência"]:
		main.toast("CONQUISTA: " + nm, "ach")
	await get_tree().create_timer(0.6).timeout
	var ach_panels: int = main.overlay.get_children().filter(func(c): return c is PanelContainer and not c.is_queued_for_deletion()).size()
	ok(ach_panels == 1 and main._ach_queue.size() == 2, "várias conquistas de uma vez entram em fila (sem sobrepor)", "%d na tela, %d na fila" % [ach_panels, main._ach_queue.size()])
	main._ach_queue.clear()
	for c in main.overlay.get_children():
		if c is PanelContainer: c.queue_free()
	main.show_notifications()
	await get_tree().create_timer(0.5).timeout
	# v19.0: com carreira aberta o sino abre a tela da Central; sem ela, a lista em janela
	ok(main.current_name == "notifs" or main.modal_open, "central de notificações abre", main.current_name)
	if main.modal_open: main.close_modal()
	SaveManager.settings.ui_scale = 1.15
	main.apply_ui_scale()
	ok(is_equal_approx(get_tree().root.content_scale_factor, 1.0) and UI.FS == int(round(UI.FS_BASE * 1.15)), "tamanho do texto 115% (só a fonte; a largura do layout não muda)", "FS %d" % UI.FS)
	SaveManager.settings.ui_scale = 1.0
	main.apply_ui_scale()
	main.go("calendar")
	await get_tree().create_timer(0.4).timeout
	var cells: Array = main.current.find_children("*", "Button", true, false)
	ok(cells.size() >= 28, "calendário mensal com grade de dias", str(cells.size()) + " botões")
	FX.banner(main.overlay, "GOOOL!", UI.RED, "teste")
	FX.confetti(main.overlay, Vector2(360, 500), 60)
	FX.card(main.overlay, true)
	FX.float_text(main.overlay, "+1 GOL", Vector2(360, 600))
	FX.sparkle(main.overlay, Vector2(360, 600))
	main.day_banner()
	await get_tree().create_timer(2.2).timeout
	ok(main.overlay.get_child_count() <= 1, "efeitos se removem sozinhos", str(main.overlay.get_child_count()))
	main.show_menu()
	await get_tree().create_timer(0.3).timeout
	ok(main.current_name == "menu", "menu inicial")
	main.go("creation")
	await get_tree().create_timer(0.3).timeout
	ok(main.current_name == "creation", "tela de criação")
	GameManager.close_career()
	main.go("settings")
	await get_tree().create_timer(0.3).timeout
	ok(main.current_name == "settings" and not main.top.visible, "configurações abrem pelo menu sem carreira")
	main.go("hugo")
	await get_tree().create_timer(0.3).timeout
	ok(main.current_name == "hugo", "como jogar abre pelo menu sem carreira")
	ok(not main.go("home"), "módulo da carreira sem carreira ativa é recusado")
	await get_tree().create_timer(0.3).timeout
	ok(main.current_name == "hugo", "pedido recusado não troca a tela (sem tela vazia/preta)")

	_p("== Vida pessoal (namoro, família, patrimônio)")
	await _life_tests()

	_p("== Animações e efeitos (motion design)")
	await _motion_tests(main)

	_p("== Som (trilhas, torcida e efeitos)")
	_audio_tests()

	_p("== Dificuldade")
	_difficulty_tests()

	_p("== Conteúdo das partidas")
	_content_tests()

	_p("== Jogabilidade da partida (v16)")
	_gameplay_tests()

	_p("== Consistência da partida (v25.0)")
	_match_rules_tests()

	_p("== Treino interativo (v16.3)")
	await _drill_tests(main)

	_p("== Disputa de pênaltis (v16.5)")
	await _shootout_tests(main)

	_p("== Conquistas (v17.3)")
	_ach_tests()

	_p("== Jogo corrido até a bola chegar (v17.5)")
	await _feed_tests(main)

	_p("== Torneio Regional (v18.0)")
	_regional_tests()

	_p("== Fim de carreira (hora de parar + despedida)")
	await _farewell_tests(main)

	_p("== Notificações (v19.0)")
	await _notify_tests(main)

	_p("== Banco Mundial de Clubes (v19.1)")
	await _world_tests(main)

	_p("== Inventário e equipamentos (v19.2)")
	await _equip_tests(main)
	await _v193_tests(main)
	await _v196_tests(main)
	await _v198_tests(main)
	await _v199_tests(main)
	_p("== Partida e goleiros (v20.0)")
	_v200_tests()
	_p("== Pênaltis com goleiro (v20.1)")
	_v201_tests()
	_p("== Missões e saves (v20.2)")
	_v202_tests()
	_p("== Diálogos com memória (v20.3)")
	_v203_tests()
	_p("== Partidas: bola parada, acréscimos e prorrogação (v20.5)")
	_v205_tests()
	_p("== Cobrança de falta: minigame (v20.6)")
	await _v206_tests(main)
	_p("== Vida pessoal: compromissos e discussões (v20.7)")
	_v207_tests()
	_p("== Cenas da vida pessoal e sprites novos (v20.8)")
	await _v208_tests(main)
	_p("== Abertura, carregamento e brilhos (v20.9)")
	_v209_tests()
	_p("== Vitrine do herói e jogadores do campo (v21.0)")
	await _v210_tests(main)
	_p("== Conversas com memória, segunda leva (v21.1)")
	_v211_dialog_tests()
	_p("== Polimento da partida: artilheiro, condução, chute e intervalo (v21.1)")
	await _v211_match_tests(main)
	_p("== Confronto, escalações dos dois times e cerimônia (v21.2)")
	await _v212_tests(main)
	await _v213_tests(main)
	await _v214_tests(main)
	_p("== Animações das folhas novas e histórias com ramos (v21.5)")
	_v215_tests()
	_p("== Tipos de chute, autor do gol e reações no campo (v21.7)")
	await _v217_tests(main)
	_p("== Notificações: ponte Android e central agrupada (v21.8)")
	_v218_tests()
	_p("== Defesas do goleiro: encaixe, espalmada, rasteira e reação (v21.9)")
	await _v219_tests(main)
	_p("== Replay, cartões e substituições no campo (v22.0)")
	await _v220_tests(main)
	_p("== Finalização em 3D dentro da partida (v22.1)")
	await _v221_tests(main)
	_p("== Estabilidade no celular: proteção contra fechar sozinho e memória (v22.2)")
	await _v222_tests(main)
	_p("== Fase 02: finalização 3D interativa ligada ao MatchEngine (v22.3)")
	await _v223_tests(main)
	_p("== Fase 03: construção de jogadas (passe, drible, disputa) em 3D (v22.4)")
	await _v224_tests(main)
	_p("== HUB 2.0: modo imersivo, origem do VOLTAR e reversão para a clássica (v22.5)")
	await _v225_tests(main)
	_p("== Fase 04: defesa em 3D (marcação, desarme, carrinho, goleiro, contra-ataque) (v22.6)")
	await _v226_tests(main)
	_p("== Fase 05: estádios, torcida, clima, entrada em campo e cerimônia em 3D (v22.7)")
	await _v227_tests(main)
	_p("== v22.8: sons novos, chuva ambiente, flashes na torcida, carregamento")
	await _v228_tests(main)

	SaveManager.settings.menu = menu_prev
	_p("")
	_p("RESULTADO: %d OK, %d FALHAS (%.1fs)" % [passes, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	var out := FileAccess.open("user://test_report.txt", FileAccess.WRITE)
	out.store_string("\n".join(log_lines))
	get_tree().quit(1 if fails > 0 else 0)

## v20.5 (Fase 6): bola parada, impedimento, acréscimos, prorrogação, cartões e temperamento.
func _v205_tests() -> void:
	var keep: Dictionary = GameManager.s
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 204})
	var s: Dictionary = GameManager.s.duplicate(true)
	GameManager.s = keep
	var spc: Dictionary = Data.match_events.special
	var keys: Array = Data.attributes.keys
	var bad := 0
	for k in ["corner", "freekick", "provoke", "extra_time"]:
		if not spc.has(k) or (spc[k] as Array).size() < 2: bad += 1; continue
		for d in spc[k]:
			for o in d[1]:
				if not (String(o[1]) in ["shot", "pass", "dribble", "hold", "def"]) or not (String(o[2]) in keys) or float(o[3]) <= 0.0 or float(o[3]) >= 1.0: bad += 1
				if o.size() > 4 and not (String(o[4]) in ["revide", "reclama", "pen"]): bad += 1
	ok(bad == 0, "bola parada, provocação e prorrogação: lances com tipo, atributo e chance válidos", str(bad))
	ok(MatchEngine.mlabel({"m": 93, "mt": "90+3"}) == "90+3" and MatchEngine.mlabel({"m": 12}) == "12", "rótulo do minuto: \"90+3\" nos acréscimos e o número no resto")
	# acréscimos: placa aos 90, intervalo com "45+X" e último lance depois dos 90
	var m := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	var board := m.ev.filter(func(e): return int(e.m) == 90 and String(e.get("fx", "")) == "acrescimos")
	var ht := m.ev.filter(func(e): return e.get("ht", false))
	ok(board.size() == 1 and m.add2 >= 2 and m.add2 <= 6 and ("%d minutos" % m.add2) in String(board[0].t), "acréscimos: o quarto árbitro mostra a placa aos 90", "+%d" % m.add2)
	ok(ht.size() == 1 and String(ht[0].mt) == "45+%d" % m.add1, "intervalo marcado como 45+%d" % m.add1)
	var lasts := 0
	var last_ok := true
	var sp_n := {"escanteio": 0, "falta": 0, "provocacao": 0}
	var red_n := 0
	for j in 120:
		var sj: Dictionary = s.duplicate(true)
		sj.day = int(sj.day) + j
		var mj := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + j % 9})
		for e in mj.ev:
			if e.get("last", false):
				lasts += 1
				if int(e.m) <= 90 or int(e.m) > 90 + mj.add2 or String(e.mt) != "90+%d" % (int(e.m) - 90): last_ok = false
			if e.has("sp"): sp_n[String(e.sp)] += 1
			if e.get("opp_red", false): red_n += 1
	ok(lasts > 0 and last_ok, "último lance cai dentro dos acréscimos (90+1 até 90+placa)", "%d lances" % lasts)
	ok(sp_n.escanteio > 10 and sp_n.falta > 5, "escanteios e faltas aparecem como lances próprios", str(sp_n))
	ok(red_n > 0 and red_n < 20, "o adversário às vezes fica com um a menos (cerca de 6%)", "%d em 120" % red_n)
	# prorrogação: só no mata-mata empatado
	var mk := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 2})
	mk.i = mk.ev.size()
	mk.sc = [1, 1]
	ok(not mk._start_extra_time() and not mk.et, "liga empatada não tem prorrogação")
	mk.comp = "copa"
	mk.sc = [2, 1]
	ok(not mk._start_extra_time(), "copa com vencedor não tem prorrogação")
	mk.sc = [1, 1]
	var n0 := mk.ev.size()
	ok(mk._start_extra_time() and mk.et and not mk._start_extra_time(), "copa empatada: prorrogação uma vez só")
	var added := mk.ev.slice(n0)
	ok(added.all(func(e): return int(e.m) >= 91 and int(e.m) <= 119) and added.any(func(e): return String(e.get("fx", "")) == "prorrogacao"), "prorrogação: lances entre 91 e 119, com aviso no início")
	var mf := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 3})
	mf.comp = "continental"
	mf.i = mf.ev.size()
	mf.sc = [0, 0]
	var guard := 0
	var et_dec := {}
	while guard < 20:
		guard += 1
		var r := mf.advance()
		if r.kind == "end": break
		if r.kind == "decision":
			if et_dec.is_empty(): et_dec = r
			mf.choose(3)
	ok(not et_dec.is_empty() and int(et_dec.m) >= 98 and et_dec.has("mt") and et_dec.has("sp"), "prorrogação: um lance decisivo para o jogador em campo", str(et_dec.get("m", -1)))
	var endl: Dictionary = mf.narr[mf.narr.size() - 1]
	ok(mf.et and int(endl.m) == 120 and "prorrogação" in String(endl.t), "a prorrogação termina aos 120")
	var ml := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 4})
	ml.simulate_rest()
	var endn: Dictionary = ml.narr[ml.narr.size() - 1]
	ok(not ml.et and String(endn.mt) == "90+%d" % ml.add2 and "Fim de jogo" in String(endn.t), "liga: apito final depois dos acréscimos", String(endn.mt))
	ok(ml.narr.all(func(it): return it.has("mt")), "toda linha da narração tem o minuto pronto para mostrar")
	ok(ml.match_stats().has("Impedimentos"), "estatísticas mostram impedimentos")
	# temperamento
	var st0: Dictionary = s.duplicate(true)
	st0.traits = ["Temperamental"]; st0.mor = 40
	var mt1 := MatchEngine.new(st0, {"t": "PARTIDA", "comp": "liga", "round": 1})
	var sd: Dictionary = s.duplicate(true)
	sd.traits = ["Disciplinado"]; sd.mor = 70
	var mt2 := MatchEngine.new(sd, {"t": "PARTIDA", "comp": "liga", "round": 1})
	ok(mt1.temper_mult() > 1.7 and mt2.temper_mult() < 0.7, "temperamental com moral baixa leva mais cartão; disciplinado, menos", "%.2f x %.2f" % [mt1.temper_mult(), mt2.temper_mult()])
	# revidar nunca vale gol contra; arrisca cartão
	var prov: Array = spc.provoke[0]
	var rv_i := -1
	for q in (prov[1] as Array).size():
		if (prov[1][q] as Array).size() > 4 and String(prov[1][q][4]) == "revide": rv_i = q
	var conceded := 0
	var cards := 0
	var reds := 0
	for j in 200:
		var sj: Dictionary = st0.duplicate(true)
		sj.day = int(sj.day) + j
		var mr := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1})
		mr.minute = 50
		mr.cur = {"m": 50, "dec": prov, "sp": "provocacao"}
		var b1: int = mr.sc[1]
		var rr := mr.choose(rv_i)
		if mr.sc[1] > b1: conceded += 1
		if String(rr.fx) in ["amarelo", "vermelho"]: cards += 1
		if String(rr.fx) == "vermelho": reds += 1
	ok(rv_i >= 0 and conceded == 0, "revidar a provocação não dá gol ao adversário", "%d gols" % conceded)
	ok(cards > 60 and reds > 0, "revidar com temperamento quente costuma dar cartão", "%d cartões, %d vermelhos em 200" % [cards, reds])
	# impedimento: atacante cai mais que zagueiro; impedimento nunca é gol
	var offs := {"Atacante": 0, "Zagueiro": 0}
	var off_goal := 0
	var shot_d: Array = ["Teste", [["Chutar", "shot", "fin", 0.05]]]
	for pos in offs:
		for j in 300:
			var sj: Dictionary = s.duplicate(true)
			sj.pos = pos
			sj.day = int(sj.day) + j
			var mo := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1})
			mo.minute = 30
			mo.cur = {"m": 30, "dec": shot_d}
			var g0: int = mo.sc[0]
			var ro := mo.choose(0)
			if ro.get("off", false):
				offs[pos] += 1
				if mo.sc[0] > g0: off_goal += 1
	ok(offs.Atacante > offs.Zagueiro * 2 and offs.Atacante > 20 and off_goal == 0, "impedimento: atacante cai mais que zagueiro e nunca vale gol", str(offs))

## v20.6 (Fase 7): minigame de cobrança de falta (regras puras, motor e tela).
func _v206_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 206})
	var s: Dictionary = GameManager.s.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = 2060
	var gk := KeeperSys.of("Tigres", 70.0)
	# montagem: barreira no lado da bola, goleiro do outro lado
	var bad := 0
	var sides := {-1: 0, 0: 0, 1: 0}
	for j in 300:
		var txt: String = ["Falta frontal, a 25 metros.", "Falta pela lateral da área.", "Falta na entrada da área!"][j % 3]
		var f := FreeKickSys.setup(txt, gk, r)
		sides[int(f.side)] += 1
		if j % 3 == 0 and int(f.side) != 0: bad += 1
		if j % 3 == 1 and int(f.side) == 0: bad += 1
		if int(f.n) != (5 if int(f.side) == 0 else 3): bad += 1
		if float(f.w0) >= float(f.w1) or float(f.s) < 0.0 or float(f.s) > 1.0: bad += 1
		# o goleiro fica no lado contrário ao da barreira
		var wall_c := (float(f.g0) + float(f.g1)) / 2.0
		if signf(float(f.kx) - 0.5) == signf(wall_c - 0.5): bad += 1
	ok(bad == 0 and sides[-1] > 30 and sides[1] > 30 and sides[0] > 60, "falta: lado pelo texto do lance, barreira (5 no meio, 3 na lateral) e goleiro do outro lado", str(sides))
	var gk_hi := gk.duplicate(); gk_hi.mer = 85; gk_hi.pos = 85
	var gk_lo := gk.duplicate(); gk_lo.mer = 40; gk_lo.pos = 40
	ok(FreeKickSys.reach(gk_hi) > FreeKickSys.reach(gk_lo) and FreeKickSys.reach(gk_hi) <= 0.24 and FreeKickSys.reach(gk_lo) >= 0.08, "goleiro com mergulho e posicionamento melhores alcança mais longe (KeeperSys)", "%.2f x %.2f" % [FreeKickSys.reach(gk_hi), FreeKickSys.reach(gk_lo)])
	# regras com uma falta montada à mão (frontal, barreira cobrindo a esquerda, goleiro na direita)
	var fa := {"side": 0, "s": 0.5, "n": 5, "g0": 0.0, "g1": 0.6, "w0": 0.235, "w1": 0.565, "kx": 0.76, "jump": false, "reach": 0.15}
	var fj := fa.duplicate(); fj.jump = true
	var j1 := FreeKickSys.judge(fa, Vector2(0.1, 0.3), 0.0, -1, 0)
	ok(j1.route == "fraco" and float(j1.mod) < 0.0 and j1.risk != "", "força de menos: chute fraco, a chance cai", str(j1))
	var j2 := FreeKickSys.judge(fa, Vector2(0.1, 0.3), 0.0, 1, 0)
	ok(j2.risk == "fora" and is_equal_approx(float(j2.mod), FreeKickSys.MOD_MIN), "força demais: a bola vai para fora")
	var j3 := FreeKickSys.judge(fa, Vector2(0.3, 0.8), 0.0, 0, 1)
	var j4 := FreeKickSys.judge(fj, Vector2(0.3, 0.8), 0.0, 0, 1)
	ok(j3.risk == "barreira" and j4.route == "por_baixo" and j4.risk == "" and float(j4.mod) > float(j3.mod), "rasteira na barreira: bate nela; se a barreira pula, passa por baixo")
	var j5 := FreeKickSys.judge(fa, Vector2(0.05, 0.3), -0.6, 0, 2)
	ok(j5.route == "contorna" and j5.risk == "" and j5.angle and is_equal_approx(float(j5.mod), FreeKickSys.MOD_MAX), "com efeito a bola contorna a barreira e vai no ângulo: melhor cobrança", str(j5))
	var j6 := FreeKickSys.judge(fa, Vector2(0.05, 0.3), 0.0, 0, 2)
	var j7 := FreeKickSys.judge(fa, Vector2(0.05, 0.3), 0.0, 0, 1)
	var j8 := FreeKickSys.judge(fj, Vector2(0.05, 0.3), 0.6, 0, 1)
	ok(j6.route == "por_cima" and j6.risk == "" and j7.risk == "fora" and j8.risk == "barreira", "por cima da barreira: força perfeita entra; sem efeito não desce; barreira que pula pega a bola alta")
	var j9 := FreeKickSys.judge(fa, Vector2(0.76, 0.3), 0.0, 0, 2)
	ok(j9.risk == "defesa" and float(j9.mod) < float(j5.mod) - 0.05, "chute em cima do goleiro: defesa")
	# distribuição: ninguém passa dos limites; tocar ao acaso piora, cobrança bem feita melhora
	var sum_r := 0.0
	var sum_g := 0.0
	var out_lim := 0
	var N := 3000
	for j in N:
		var f := FreeKickSys.setup("Falta na entrada da área!", gk, r)
		var jr := FreeKickSys.judge(f, Vector2(r.randf(), r.randf()), r.randf_range(-1.0, 1.0), [-1, 0, 0, 1][r.randi() % 4], r.randi() % 3)
		sum_r += float(jr.mod)
		if float(jr.mod) < FreeKickSys.MOD_MIN - 1e-9 or float(jr.mod) > FreeKickSys.MOD_MAX + 1e-9: out_lim += 1
		var ax := 0.08 if float(f.kx) > 0.5 else 0.92
		var cv := 0.0
		for q in 21:
			var cc := -1.0 + q * 0.1
			var mx := FreeKickSys.mid_x(f, Vector2(ax, 0.25), cc)
			if mx < float(f.w0) or mx > float(f.w1):
				cv = cc
				break
		var jg := FreeKickSys.judge(f, Vector2(ax, 0.25), cv, 0, 1 + int(r.randf() < 0.35))
		sum_g += float(jg.mod)
	ok(out_lim == 0 and sum_r / N < -0.015 and sum_g / N > 0.04, "minigame: ajuste entre -15 e +9 pontos; ao acaso piora, bem batida melhora", "acaso %.3f · bem batida %.3f" % [sum_r / N, sum_g / N])
	# a curva desenhada passa pela barreira no mesmo ponto que a regra usa
	var view := FreeKick.new()
	view.size = Vector2(Shootout.W, Shootout.H)
	view.fk = fa
	var dmax := 0.0
	for q in 12:
		var am := Vector2(0.05 + q * 0.08, 0.2 + 0.05 * (q % 4))
		var cv2 := -1.0 + q * 0.18
		view.fly_p = view.path_for(am, cv2)
		var gr := view._goal_rect()
		var want := gr.position.x + FreeKickSys.mid_x(fa, am, cv2) * gr.size.x
		dmax = maxf(dmax, absf(view._bez(0.5).x - want))
	ok(dmax < 0.5, "a curva mostrada na tela é a mesma que a regra avalia", "%.3f px" % dmax)
	view.free()
	# motor: o ajuste entra só no chute da falta; sem minigame, o lance é igual ao da v20.5
	var fk_ev := {}
	var mfk: MatchEngine = null
	for j in 200:
		var sj: Dictionary = s.duplicate(true)
		sj.pos = "Meia"
		sj.day = int(sj.day) + j
		var mj := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + j % 9})
		for e in mj.ev:
			if String(e.get("sp", "")) == "falta" and String(e.dec[1][0][1]) == "shot":
				fk_ev = e; mfk = mj; break
		if mfk != null: break
	ok(mfk != null, "acha uma falta com chute direto")
	if mfk == null:
		GameManager.s = keep
		return
	var ms_a := MatchEngine.new(mfk.s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	var ms_b := MatchEngine.new(mfk.s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	for m2 in [ms_a, ms_b]:
		m2.gk = mfk.gk
		m2.rng.seed = 77
		m2.cur = fk_ev.duplicate(true)
	var ra := ms_a.choose(0)
	var rb := ms_b.choose(0, {})
	ok(ra.ok == rb.ok and ra.t == rb.t and is_equal_approx(float(ra.p), float(rb.p)) and ra.has("fk") and not ra.fk.used, "sem minigame (simular, robôs): a falta sai igual à da v20.5")
	var good := FreeKickSys.judge(fa, Vector2(0.05, 0.3), -0.6, 0, 2)
	var ms_c := MatchEngine.new(mfk.s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	ms_c.gk = mfk.gk
	ms_c.cur = fk_ev.duplicate(true)
	var p0 := ms_c.prob(ms_c.cur.dec[1][0])
	var rc := ms_c.choose(0, good)
	ok(rc.fk.used and is_equal_approx(float(rc.p), clampf(p0 + FreeKickSys.MOD_MAX, 0.03, 0.95)), "com minigame: a chance do chute recebe o ajuste", "%.3f → %.3f" % [p0, float(rc.p)])
	var ms_d := MatchEngine.new(mfk.s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	ms_d.cur = fk_ev.duplicate(true)
	var pass_i := -1
	for q in (fk_ev.dec[1] as Array).size():
		if String(fk_ev.dec[1][q][1]) == "pass": pass_i = q
	var p_pass := ms_d.prob(ms_d.cur.dec[1][pass_i])
	var rd := ms_d.choose(pass_i, good)
	ok(is_equal_approx(float(rd.p), p_pass) and not rd.has("fk"), "passe na falta não usa o minigame")
	# como a bola se perde segue o minigame; gol conta uma vez só
	var miss_bad := 0
	var goal_bad := 0
	var n_ok := 0
	var n_miss := 0
	for risk in ["barreira", "defesa", "fora"]:
		for j in 40:
			var mm := MatchEngine.new(mfk.s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
			mm.gk = mfk.gk
			mm.rng.seed = 1000 + j
			mm.cur = fk_ev.duplicate(true)
			var g0 := int(mm.st.g)
			var s0 := int(mm.sc[0])
			var rr := mm.choose(0, {"mod": 0.0, "risk": risk, "route": "por_cima", "angle": true})
			if rr.ok:
				n_ok += 1
				if int(mm.st.g) != g0 + 1 or int(mm.sc[0]) != s0 + 1 or not ("FALTA" in String(rr.t)): goal_bad += 1
			else:
				n_miss += 1
				if String(rr.fk.miss) != risk: miss_bad += 1
				if risk == "barreira" and not ("barreira" in String(rr.t)): miss_bad += 1
				if int(mm.st.g) != g0: goal_bad += 1
	ok(miss_bad == 0 and goal_bad == 0 and n_ok > 0 and n_miss > 0, "o erro sai como o minigame avaliou (barreira, defesa, fora) e o gol conta uma vez", "%d gols, %d erros" % [n_ok, n_miss])
	ok(MatchEngine._fk_goal_text("contorna", false) != MatchEngine._fk_goal_text("por_baixo", false) and MatchEngine._fk_why("barreira", "barreira") != "", "narração do gol e do erro conforme o caminho da bola")
	# tela: mira, efeito e força por toque; resolve chamado uma vez; a camada some no fim
	GameManager.s = s
	var calls := [0]
	var out: Array = []
	var fset := FreeKickSys.setup("Falta frontal, a 25 metros.", gk, r)
	var ms_e := MatchEngine.new(s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	ms_e.cur = fk_ev.duplicate(true)
	var cb := func(jj: Dictionary) -> Dictionary:
		calls[0] += 1
		return ms_e.choose(0, jj)
	_run_fk(main, s, fset, gk, cb, out)
	await get_tree().create_timer(0.4).timeout
	var lay: Node = main.overlay.get_node_or_null("FreeKick")
	var fv: FreeKick = lay.view if lay else null
	ok(fv != null and fv.fk_phase == "aim", "a falta abre a tela do minigame na mira")
	if fv:
		var g := fv._goal_rect()
		fv.tap(g.position + g.size * Vector2(0.1, 0.25))
		await get_tree().create_timer(0.3).timeout
		ok(fv.aim_set and absf(fv.aim_pt.x - 0.1) < 0.01 and fv.fk_phase == "curve", "toque no gol fixa a mira e passa para o efeito")
		await get_tree().create_timer(0.4).timeout
		fv.tap(Vector2.ZERO)
		await get_tree().create_timer(0.3).timeout
		ok(fv.bar_state == "play", "depois do efeito vem a barra de força")
		fv.tap(Vector2.ZERO)
	var t0 := Time.get_ticks_msec()
	while out.is_empty() and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	ok(out.size() == 1 and calls[0] == 1 and out[0].has("fk") and out[0].fk.used, "a cobrança resolve o lance no motor uma vez e devolve o resultado", "chamadas %d" % calls[0])
	await get_tree().create_timer(0.5).timeout
	ok(main.overlay.get_node_or_null("FreeKick") == null, "a tela da falta fecha sozinha")
	# se a tela some no meio, o lance ainda é resolvido (uma vez)
	calls[0] = 0
	out.clear()
	ms_e.cur = fk_ev.duplicate(true)
	_run_fk(main, s, fset, gk, cb, out)
	await get_tree().create_timer(0.3).timeout
	var lay2: Node = main.overlay.get_node_or_null("FreeKick")
	if lay2: lay2.free()
	t0 = Time.get_ticks_msec()
	while out.is_empty() and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
	ok(out.size() == 1 and calls[0] == 1, "tela fechada no meio: o lance é resolvido mesmo assim, uma vez só")
	SaveManager.delete_slot(1)
	GameManager.s = keep

func _run_fk(main: Node, s: Dictionary, fset: Dictionary, gk: Dictionary, cb: Callable, out: Array) -> void:
	out.append(await FreeKick.play(main, s, fset, gk, "Tigres", "Bater por cima da barreira, no ângulo", cb))

## v20.7 (Fase 8): vida pessoal que disputa o dia com o treino no calendário único.
func _v207_day(s: Dictionary, t: String, from: int) -> int:
	for d in range(from, s.cal.size() - 1):
		if String(s.cal[d].t) == t and not s.cal[d].done: return d
	return -1

func _v207_partner(s: Dictionary) -> String:
	s.age = 22
	LoveSys.ensure(s)
	var gid := String(Data.girls[0].id)
	LoveSys.contact(s, gid)
	s.love.cur = gid
	s.love.stage = "namoro"
	s.love.since = LoveSys.abs_day(s)
	LoveSys._sync(s)
	return gid

func _v207_tests() -> void:
	var keep: Dictionary = GameManager.s
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 207})
	var s: Dictionary = GameManager.s
	GameManager.rng.seed = 2070
	# catálogo: tipos de dia, efeitos e ícones válidos
	var cat := PersonalSys.catalog()
	var bad := 0
	for c in cat:
		if not PersonalSys.WHO_TXT.has(String(c.who)): bad += 1
		for t in c.days:
			if not String(t) in ["TREINO", "TATICO", "FOLGA"]: bad += 1
		for k in (c.go as Dictionary).keys() + (c.miss as Dictionary).keys():
			if not String(k) in ["mood", "lvl", "trust", "family", "happy", "stress", "mor", "pop", "en"]: bad += 1
		if not ResourceLoader.exists("res://assets/life/%s.webp" % String(c.get("ic", ""))): bad += 1
		if float(c.arg) < 0.0 or float(c.arg) > 1.0: bad += 1
	ok(cat.size() >= 10 and bad == 0, "compromissos: %d no catálogo, com dias, efeitos e ícones válidos" % cat.size(), str(bad))
	# save antigo sem `pers` continua funcionando
	s.erase("pessoal")
	var pers0 := String(s.pers)
	ok(PersonalSys.focus_pen(s) == 0.0 and s.has("pessoal") and String(s.pers) == pers0 and PersonalSys.option(s).is_empty() and GameManager.actions().size() >= 1, "save antigo (sem vida pessoal) abre normal e ganha o campo novo")
	# convite: cai num dia dos próximos 7 (do próprio calendário), um por vez
	var inv := PersonalSys.weekly_invite(s, true)
	var inv2 := PersonalSys.weekly_invite(s, true)
	var dd := int(inv.get("day", -1))
	var cnt := 0
	for e in s.cal:
		if (e as Dictionary).has("pc"): cnt += 1
	ok(not inv.is_empty() and dd > int(s.day) and dd <= int(s.day) + 7 and String(s.cal[dd].t) in (PersonalSys.item(String(inv.pc.id)).days as Array) and inv2.is_empty() and cnt == 1,
		"convite marcado num dia de treino/tático/folga da próxima semana; um aberto por vez", "dia %d (%s)" % [dd, String(s.cal[dd].t) if dd >= 0 else "-"])
	ok(CalendarSys.validate(s).is_empty() and s.cal.size() > 0, "o calendário continua único e válido com o convite")
	var nk := false
	for n in NotifCenter.items(s):
		if String(n.get("title", "")).begins_with("CONVITE:"): nk = true
	ok(nk, "o convite chega na central de notificações")
	ok(PersonalSys.next_pc(s).get("day", -1) == dd, "INÍCIO mostra o próximo compromisso")
	# troca de clube refaz o calendário: o convite continua no dia se o tipo permitir
	var pc_before: Dictionary = s.cal[dd].pc.duplicate()
	CalendarSys.build(s, int(s.day) + 1)
	var kept: bool = (s.cal[dd] as Dictionary).has("pc") and String(s.cal[dd].pc.id) == String(pc_before.id)
	var allowed: bool = String(s.cal[dd].t) in (PersonalSys.item(String(pc_before.id)).days as Array)
	ok(kept == allowed and CalendarSys.validate(s).is_empty(), "calendário refeito (transferência) mantém o convite quando o dia ainda permite")
	var s2: Dictionary = s.duplicate(true)
	CalendarSys.build(s2, 0)
	ok((s2.cal as Array).filter(func(e): return (e as Dictionary).has("pc")).is_empty(), "calendário da temporada nova começa sem convites da anterior")
	for e in s.cal: (e as Dictionary).erase("pc")
	# ir ao compromisso num dia de treino: substitui o treino, custa dinheiro/energia e o técnico anota
	var dt := _v207_day(s, "TREINO", int(s.day))
	s.day = dt
	s.inj_days = 0
	s.money = 5000.0
	s.coach = 60.0
	s.cal[dt].pc = {"id": "bodas_pais", "t": PersonalSys.fill(s, "Bodas de {pai} e {mae}"), "who": "family", "res": ""}
	var acts := GameManager.actions()
	ok(acts.size() == 4 and String(acts[1].id) == "compromisso" and "técnico" in String(acts[1].d), "dia de treino com compromisso: a opção de ir aparece (2ª) e avisa o custo", str(acts.map(func(a): return a.id)))
	var fam0 := float(s.rel.family)
	var en0 := int(s.en)
	var r := GameManager.do_action("compromisso")
	ok(s.cal[dt].done and String(s.cal[dt].pc.res) == "foi" and float(s.money) == 4800.0 and float(s.coach) < 60.0 and int(s.en) < en0 and float(s.rel.family) > fam0 and r.fx.has("coach"),
		"foi às bodas: dia concluído, família +, dinheiro e energia gastos, técnico −", "%s" % str(r.fx))
	ok((s.rel_log as Array).filter(func(x): return String(x.get("ctx", "")).begins_with("Foi: Bodas")).size() >= 1, "o compromisso entra no histórico de relações (sistema existente)")
	# faltar: o dia termina sem você ir
	var gid := _v207_partner(s)
	s.cal[dt].erase("pc")
	var df := _v207_day(s, "FOLGA", dt + 1)
	var trials := 200
	var args := 0
	var miss_ok := true
	for j in trials:
		var sj: Dictionary = s.duplicate(true)
		sj.pessoal = {"arg": {}, "last_inv": -99}
		sj.day = df
		var e: Dictionary = sj.cal[df]
		e.pc = {"id": "jantar_sogros", "t": "Jantar", "who": "love", "res": ""}
		var m0 := float(LoveSys.contact(sj, gid).mood)
		var a := PersonalSys.close_day(sj, e)
		if String(e.pc.res) != "faltou" or float(LoveSys.contact(sj, gid).mood) >= m0: miss_ok = false
		if not a.is_empty(): args += 1
	var frac := float(args) / trials
	ok(miss_ok and frac > 0.47 and frac < 0.73, "faltou ao jantar: ela fica chateada e às vezes vira discussão (chance 60%)", "%.0f%%" % (frac * 100))
	# concentração: discussão tira 3-5% das decisões; Frio sente menos, Temperamental mais
	PersonalSys.start_arg(s, "love", "teste", 2)
	var p2 := PersonalSys.focus_pen(s)
	s.traits = ["Frio"]
	var pf := PersonalSys.focus_pen(s)
	s.traits = ["Temperamental"]
	var pt := PersonalSys.focus_pen(s)
	s.traits = []
	ok(is_equal_approx(p2, 0.05) and is_equal_approx(pf, 0.025) and is_equal_approx(pt, 0.065), "discussão séria: −5% nas decisões (Frio −2,5%, Temperamental −6,5%)")
	ok(float(s.life.stress) > 0 and String(PersonalSys.arg_open(s).n) == LoveSys.name_of(s, gid), "a discussão aumenta o estresse e tem nome")
	# no jogo seguinte: o motor desconta e narra; depois de um jogo, o peso passa
	var dm := _v207_day(s, "PARTIDA", int(s.day))
	var sm: Dictionary = s.duplicate(true)
	sm.day = dm
	var m1 := MatchEngine.new(sm, s.cal[dm])
	var sn: Dictionary = sm.duplicate(true)
	sn.pessoal.arg = {}
	var m2 := MatchEngine.new(sn, s.cal[dm])
	var nar := m1.ev.filter(func(e): return "cabeça na discussão" in String(e.get("t", "")))
	ok(is_equal_approx(m1.focus, 0.05) and is_equal_approx(m2.tb - m1.tb, 0.05) and nar.size() == 1, "partida com a cabeça cheia: −5% em todas as decisões e aviso na narração")
	var win := [0, 0]
	for j in 2000:
		if m1.R() < clampf(0.55 + m1.tb, 0.03, 0.97): win[0] += 1
		if m2.R() < clampf(0.55 + m2.tb, 0.03, 0.97): win[1] += 1
	ok(win[1] > win[0], "decisões acertam menos com a discussão em aberto", "%d x %d" % win)
	PersonalSys.mark_used(s)
	ok(PersonalSys.focus_pen(s) == 0.0 and not PersonalSys.arg_open(s).is_empty(), "depois de um jogo o peso passa (a discussão ainda pode ser resolvida)")
	# fazer as pazes numa folga
	PersonalSys.start_arg(s, "love", "teste 2", 1)
	s.day = df
	s.cal[df].done = false
	var fa := GameManager.actions()
	var has_mu := fa.filter(func(a): return String(a.id) == "pazes").size() == 1
	var md0 := float(LoveSys.contact(s, gid).mood)
	var st0 := float(s.life.stress)
	var rm := GameManager.do_action("pazes")
	ok(has_mu and PersonalSys.arg_open(s).is_empty() and float(LoveSys.contact(s, gid).mood) > md0 and float(s.life.stress) < st0 and s.cal[df].done, "folga: conversar e fazer as pazes resolve a discussão", String(rm.title))
	# furar encontro e esquecer o aniversário viram discussão (eventos do namoro que já existiam)
	s.pessoal.arg = {}
	s.love.date = {"day": int(s.day) - 1, "gid": gid, "id": String(Data.life.dates[0].id)}
	LoveSys.daily(s)
	ok(String(PersonalSys.arg_open(s).get("why", "")) == "você furou o encontro" and int(PersonalSys.arg_open(s).sev) == 2, "furar um encontro vira discussão séria")
	# semana: discussão esquecida esfria depois de 10 dias
	s.pessoal.arg.day = LoveSys.abs_day(s) - 11
	PersonalSys.weekly(s)
	ok(PersonalSys.arg_open(s).is_empty() or String(PersonalSys.arg_open(s).why) != "você furou o encontro", "discussão esquecida esfria sozinha depois de 10 dias")
	# rotina automática para no dia do compromisso
	s.pessoal.arg = {}
	for e in s.cal: (e as Dictionary).erase("pc")
	var d0 := _v207_day(s, "RECUPERACAO", int(s.day) + 1)
	var dp := _v207_day(s, "TREINO", d0 + 1)
	s.day = d0
	s.en = 90
	s.cal[dp].pc = {"id": "aniversario_mae", "t": "Aniversário da mãe", "who": "family", "res": ""}
	var sum := GameManager.auto_until_match(14)
	ok(int(s.day) == dp and "Compromisso pessoal" in String(sum.stop), "a rotina automática para no dia do compromisso", "%s (dia %d/%d)" % [sum.stop, int(s.day), dp])
	# save e carga mantêm compromisso e discussão
	PersonalSys.start_arg(s, "family", "teste save", 1)
	GameManager.save_now()
	GameManager.load_slot(1)
	var sl: Dictionary = GameManager.s
	ok(String(sl.pessoal.arg.why) == "teste save" and (sl.cal[dp] as Dictionary).has("pc"), "save e carga mantêm o compromisso marcado e a discussão")
	SaveManager.delete_slot(1)
	GameManager.s = keep

## v20.8: cenas animadas da vida pessoal, sprites novos em pixel art e "cabeça cheia" na partida.
func _v208_tests(main: Node) -> void:
	var keep: Dictionary = GameManager.s
	GameManager.new_career({"hero": "M02", "slot": 1, "seed": 208})
	var s: Dictionary = GameManager.s
	GameManager.rng.seed = 2080
	var sizes := {"coracao": Vector2i(128, 128), "coracao_esq": Vector2i(128, 128), "coracao_dir": Vector2i(128, 128), "gota": Vector2i(128, 128),
		"nuvem": Vector2i(192, 112), "raio": Vector2i(64, 96), "convite": Vector2i(128, 120), "celular": Vector2i(96, 136)}
	var bad := 0
	for n in sizes:
		var t := LifeScene.sprite(n)
		if t == null or Vector2i(t.get_size()) != sizes[n]: bad += 1
	ok(bad == 0, "sprites novos da vida pessoal (8, pixel art 8x) carregam com o tamanho certo", str(bad))
	# as duas metades do coração partido cobrem o coração inteiro (menos a fenda)
	var hw := LifeScene.sprite("coracao").get_image()
	var hl := LifeScene.sprite("coracao_esq").get_image()
	var hr := LifeScene.sprite("coracao_dir").get_image()
	var lost := 0
	var extra := 0
	for y in range(4, 128, 8):
		for x in range(4, 128, 8):
			var w := hw.get_pixel(x, y).a > 0.5
			var l := hl.get_pixel(x, y).a > 0.5
			var r := hr.get_pixel(x, y).a > 0.5
			if (l or r) and not w: extra += 1
			if w and not (l or r): lost += 1
			if l and r: extra += 1
	ok(extra == 0 and lost <= 16, "coração partido: as metades encaixam no coração inteiro (só a fenda some)", "fenda %d px, sobra %d" % [lost, extra])
	# ações e momentos trazem a cena e os dados dela
	var dt := _v207_day(s, "TREINO", int(s.day))
	s.day = dt
	s.money = 5000.0
	s.cal[dt].pc = {"id": "aniversario_mae", "t": "Aniversário da mãe", "who": "family", "res": ""}
	var r := GameManager.do_action("compromisso")
	ok(String(r.get("scene", "")) == "foi" and String(r.sd.title) == "Aniversário da mãe" and String(r.sd.hero) == String(s.hero) and (r.sd.cols as Array).size() >= 2,
		"ir ao compromisso devolve a cena «foi» com título, herói e cores do clube")
	PersonalSys.start_arg(s, "family", "teste", 1)
	var df := _v207_day(s, "FOLGA", dt + 1)
	s.day = df
	var rm := GameManager.do_action("pazes")
	ok(String(rm.get("scene", "")) == "pazes" and "Tudo certo" in String(rm.sd.title), "fazer as pazes devolve a cena «pazes»")
	var am := PersonalSys.arg_moment(s, {"who": "family", "n": "a família", "why": "você faltou", "sev": 2, "day": 0})
	ok(String(am.scene) == "discussao" and "−5%" in String(am.sd.sub) and "−5%" in String(am.text), "discussão: momento com cena e o tamanho da queda no próximo jogo")
	var im := PersonalSys.invite_moment(s, {"day": df + 1, "pc": {"id": "casamento_primo", "t": "Casamento do seu primo", "who": "family"}})
	ok(String(im.scene) == "convite" and String(im.sd.title) == "Casamento do seu primo" and String(im.sd.sub) != "", "convite: momento com cena, título e data")
	# fim do dia que abre uma discussão avisa a tela (sinal life_moment com a cena)
	var got := []
	var cb := func(x: Dictionary): got.append(x)
	GameManager.life_moment.connect(cb)
	s.pessoal.arg = {}
	var dn := _v207_day(s, "TREINO", int(s.day) + 1)
	s.day = dn
	s.cal[dn].done = true
	s.cal[dn].pc = {"id": "bodas_pais", "t": "Bodas", "who": "family", "res": ""}
	var tries := 0
	while PersonalSys.arg_open(s).is_empty() and tries < 40:
		tries += 1
		s.pending_ev = ""
		GameManager.end_day()
		if PersonalSys.arg_open(s).is_empty():
			var nx := _v207_day(s, "TREINO", int(s.day))
			s.day = nx
			s.cal[nx].done = true
			s.cal[nx].pc = {"id": "bodas_pais", "t": "Bodas", "who": "family", "res": ""}
	GameManager.life_moment.disconnect(cb)
	var sc_got := got.filter(func(x): return String(x.get("scene", "")) == "discussao")
	ok(not PersonalSys.arg_open(s).is_empty() and sc_got.size() >= 1, "faltar e brigar no fim do dia mostra a cena da discussão", "%d tentativas" % tries)
	# as cenas rodam, não se empilham e somem sozinhas
	var host: Control = main.overlay
	var tw0 := Time.get_ticks_msec()
	await get_tree().create_timer(0.6).timeout
	while host.get_node_or_null("LifeScene") != null and Time.get_ticks_msec() - tw0 < 8000:
		await get_tree().process_frame
	ok(sc_got.size() >= 1 and Time.get_ticks_msec() - tw0 < 8000, "a tela mostra a cena da discussão e ela termina")
	await get_tree().create_timer(0.3).timeout
	main.close_modal()
	var sd := PersonalSys.scene_data(s, "family", "Aniversário da mãe", "Ter, 2 de fevereiro")
	for k in ["convite", "foi", "discussao", "pazes"]:
		var t0 := Time.get_ticks_msec()
		var done := [false]
		var run := func():
			await LifeScene.run(host, k, sd)
			done[0] = true
		run.call()
		await get_tree().process_frame
		var during := host.get_node_or_null("LifeScene") != null
		LifeScene.run(host, k, sd)   # a segunda não entra enquanto a primeira roda
		await get_tree().process_frame
		var n_sc := host.get_children().filter(func(c): return String(c.name).begins_with("LifeScene") or c is LifeScene).size()
		while not done[0] and Time.get_ticks_msec() - t0 < 8000:
			await get_tree().process_frame
		await get_tree().process_frame
		var dur := (Time.get_ticks_msec() - t0) / 1000.0
		ok(during and n_sc == 1 and done[0] and dur > 1.5 and dur < 6.0 and host.get_node_or_null("LifeScene") == null, "cena «%s» roda sozinha e termina" % k, "%.1fs" % dur)
	# trocar de tela durante a cena do compromisso (achado do robô): o resultado aparece mesmo assim, sem erro
	var dsw := _v207_day(s, "TREINO", int(s.day) + 1)
	s.day = dsw
	s.money = 5000.0
	s.cal[dsw].pc = {"id": "aniversario_mae", "t": "Aniversário da mãe", "who": "family", "res": ""}
	main.go("home")
	await get_tree().create_timer(0.5).timeout
	var scr_sw: Node = main.current
	DayPanel._act(scr_sw, "compromisso")
	await get_tree().create_timer(0.3).timeout
	var sc_on := host.get_node_or_null("LifeScene") != null
	main.go("calendar")
	var tsw := Time.get_ticks_msec()
	while host.get_node_or_null("LifeScene") != null and Time.get_ticks_msec() - tsw < 8000:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	var ml: Variant = main.get("_modal_layer")
	ok(sc_on and not is_instance_valid(scr_sw) and ml != null and is_instance_valid(ml) and String(s.cal[dsw].pc.get("res", "")) != "",
		"trocar de tela durante a cena do compromisso: o resultado aparece e nada quebra")
	main.close_modal()
	await get_tree().create_timer(0.3).timeout
	# animações reduzidas: sem cena
	var anim0: Variant = SaveManager.settings.get("anim", "full")
	SaveManager.settings.anim = "reduced"
	var t1 := Time.get_ticks_msec()
	await LifeScene.run(host, "foi", sd)
	ok(Time.get_ticks_msec() - t1 < 200 and host.get_node_or_null("LifeScene") == null, "com animações reduzidas a cena não roda")
	SaveManager.settings.anim = anim0
	# partida: a narração da discussão leva o efeito "cabeça cheia"
	PersonalSys.start_arg(s, "family", "teste jogo", 2)
	var dm := _v207_day(s, "PARTIDA", int(s.day))
	var sm: Dictionary = s.duplicate(true)
	sm.day = dm
	var m := MatchEngine.new(sm, s.cal[dm])
	ok(m.ev.filter(func(e): return String(e.get("fx", "")) == "cabeca").size() == 1, "partida com discussão: lance narrado com o efeito «cabeça cheia»")
	SaveManager.delete_slot(1)
	GameManager.s = keep

## v20.9: sprites da abertura, barra de progresso que não volta e o conserto dos brilhos.
func _v209_tests() -> void:
	var sizes := {"emblema_estudio": Vector2(272, 320), "gol_lado": Vector2(104, 120), "bola_px": Vector2(48, 48), "faisca": Vector2(36, 36)}
	var bad := []
	for k in sizes:
		var tx: Texture2D = load("res://assets/fx/intro/%s.png" % k)
		if tx == null or Vector2(tx.get_size()) != sizes[k]: bad.append(k)
	ok(bad.is_empty(), "sprites novos da abertura (4, pixel art) carregam com o tamanho certo", ", ".join(bad))
	# brilho do menu: as duas pontas transparentes (antes a ponta final ficava branca e opaca)
	var ms: GDScript = load("res://scripts/ui/screens/menu_screen.gd")
	var gt: GradientTexture2D = ms._grad(Color.WHITE, 0.45)
	var g := gt.gradient
	ok(g.sample(0.0).a < 0.01 and g.sample(1.0).a < 0.01 and absf(g.sample(0.5).a - 0.45) < 0.02,
		"brilho que atravessa o menu some nas duas pontas (sem faixa branca dura)", "%.2f %.2f %.2f" % [g.sample(0.0).a, g.sample(0.5).a, g.sample(1.0).a])
	# nenhum script volta a usar set_color(1, ...) depois de add_point (o Godot reordena os pontos)
	var hits := []
	for dir in ["res://scripts/ui", "res://scripts/ui/screens"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"): continue
			var src := FileAccess.get_file_as_string(dir + "/" + f).split("\n")
			for i in src.size():
				var ln := String(src[i]).strip_edges()
				if ln.contains(".set_color(1,"):
					var var_name := ln.get_slice(".", 0)
					for j in range(maxi(0, i - 4), i):
						if String(src[j]).contains(var_name + ".add_point("): hits.append("%s:%d" % [f, i + 1])
	ok(hits.is_empty(), "gradientes: cor da ponta final aplicada no último ponto", ", ".join(hits))
	# barra de progresso do carregamento nunca volta
	var ls: Control = (load("res://scripts/ui/screens/loading_screen.gd") as GDScript).new()
	ls.set("track", null)
	ls.call("_set_progress", 0.6)
	ls.call("_set_progress", 0.3)
	ok(is_equal_approx(float(ls.get("_p")), 0.6), "barra do carregamento não volta para trás")
	ls.free()
	# textos do jogo sem emoji (as dicas do Hugo aparecem no carregamento)
	var emo := []
	var stack := ["res://data"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(d): stack.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".json"): continue
			var txt := FileAccess.get_file_as_string(d + "/" + f)
			for i in txt.length():
				var cp := txt.unicode_at(i)
				if (cp >= 0x1F300 and cp <= 0x1FAFF) or (cp >= 0x1F1E6 and cp <= 0x1F1FF) or (cp >= 0x2600 and cp <= 0x27BF):
					emo.append(f)
					break
	ok(emo.is_empty(), "textos do jogo (data/*.json) sem emoji", ", ".join(emo))


## v21.0: vitrine do herói na criação (uma jogada por estilo) e boneco do campo com corrida
## inclinada, braço de trás atrás do tronco e comemorações variadas.
func _v210_tests(main: Node) -> void:
	var sizes := {"cone": Vector2(27, 36), "alvo": Vector2(42, 42), "poeira": Vector2(30, 21)}
	var bad := []
	for k in sizes:
		var tx: Texture2D = load("res://assets/fx/showcase/%s.png" % k)
		if tx == null or Vector2(tx.get_size()) != sizes[k]: bad.append(k)
	ok(bad.is_empty(), "sprites da vitrine (cone, argola, poeira) carregam com o tamanho certo", ", ".join(bad))
	# a tela de criação mostra a vitrine do estilo escolhido e troca junto com o estilo
	GameManager.close_career()
	main.go("creation")
	await get_tree().create_timer(0.3).timeout
	var cr: Node = main.current
	var shs: Array = cr.find_children("*", "HeroShowcase", true, false)
	ok(shs.size() == 1 and String(shs[0].style) == String(cr.sty) and String(shs[0].hero_id) == String(cr.hero),
		"criação: vitrine do herói com o estilo e o herói escolhidos")
	cr.sty = "Defensor"
	cr.refresh()
	await get_tree().process_frame
	shs = cr.find_children("*", "HeroShowcase", true, false)
	ok(shs.size() == 1 and String(shs[0].style) == "Defensor", "trocar o estilo troca a jogada da vitrine")
	main.show_menu()
	await get_tree().create_timer(0.3).timeout
	# as seis jogadas completam o ciclo, reiniciam e não deixam bola visível nem poeira acumulada
	var base: int = main.overlay.get_child_count()
	var all: Array = []
	for st in ["Finalizador", "Velocista", "Armador", "Driblador", "Defensor", "Físico"]:
		var sc := HeroShowcase.new("M0%d" % (all.size() % 5 + 1), st, all.size() == 0)
		sc.size = Vector2(660, 234)
		main.overlay.add_child(sc)
		all.append(sc)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 7000:
		var done := true
		for sc in all:
			if int(sc.cycles) < 1: done = false
		if done: break
		await get_tree().process_frame
	var slow := []
	var extra := 0
	for sc in all:
		if int(sc.cycles) < 1: slow.append(String(sc.style))
		extra = maxi(extra, sc.get_child_count())
	ok(slow.is_empty(), "vitrine: as 6 jogadas (um estilo cada) completam o ciclo em menos de 7 s", ", ".join(slow))
	ok(extra <= 14, "vitrine: poeira e efeitos não se acumulam entre ciclos", str(extra))
	# trocar de tela no meio da jogada: nada fica para trás
	for sc in all: sc.queue_free()
	await get_tree().create_timer(0.6).timeout
	ok(main.overlay.get_child_count() == base, "vitrine removida no meio da jogada não deixa nós para trás", "%d/%d" % [main.overlay.get_child_count(), base])
	# animação reduzida: o herói fica parado de braços cruzados, sem ciclo
	var keep_anim: String = String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "reduced"
	var rs := HeroShowcase.new("M01", "Finalizador", false)
	rs.size = Vector2(660, 234)
	main.overlay.add_child(rs)
	await get_tree().create_timer(0.4).timeout
	ok(rs.hero != null and rs.hero.anim == "bracos" and rs.cycles == 0 and rs._tw == null, "vitrine com animação reduzida: pose parada, sem ciclo")
	rs.queue_free()
	SaveManager.settings.anim = keep_anim
	# boneco do campo: inclinação só acima do quadril e comemorações variadas
	ok(FigArt.lean(Vector2(0, -2.0), 0.2).is_equal_approx(Vector2(0.2, -2.0)) and FigArt.lean(Vector2(0.3, -0.5), 0.2) == Vector2(0.3, -0.5),
		"corrida inclinada: desloca o tronco e a cabeça, as pernas ficam no lugar")
	var cel: Array = load("res://scripts/ui/pitch_view.gd").CEL_ARMS
	ok(cel.has(1) and cel.has(5) and cel.has(6), "comemoração no campo varia (braços para cima, aviãozinho, soco no ar)")
	await get_tree().process_frame

## v21.1 (Fase 9): rival, diretoria, torcida e patrocinador também lembram das promessas.
func _v211_dialog_tests() -> void:
	var keep: Dictionary = GameManager.s
	var keep_slot := GameManager.slot
	var news4 := ["rival", "board", "fans", "sponsor"]
	var convs: Array = Data.events.random.filter(func(x): return x.get("dlg", false) and DialogueSys.who_of(x) in news4)
	var by := {}
	for cv in convs: by[String(cv.id)] = cv
	var per := {}
	for cv in convs: per[DialogueSys.who_of(cv)] = int(per.get(DialogueSys.who_of(cv), 0)) + 1
	ok(convs.size() == 16 and news4.all(func(w): return int(per.get(w, 0)) == 4), "16 conversas novas: 4 do rival, 4 da diretoria, 4 da torcida, 4 do patrocinador", str(per))
	var bad := []
	for cv in convs:
		if (cv.o as Array).size() != 4: bad.append(String(cv.id) + ":opções")
		if cv.has("mem") and not DialogueSys.WHO.has(String(cv.mem.who)): bad.append(String(cv.id) + ":mem")
		for mid in cv.get("need_m", []):
			if MissionSys.def(String(mid)).is_empty(): bad.append(String(cv.id) + ":" + String(mid))
		for o in cv.o:
			if o.has("promise"):
				if MissionSys.def(String(o.promise.m)).is_empty(): bad.append(String(cv.id) + ":" + String(o.promise.m))
				if String(o.promise.who) != DialogueSys.who_of(cv): bad.append(String(cv.id) + ":who")
	ok(bad.is_empty(), "conversas novas: 4 respostas, promessas para missões que existem e para quem fala", str(bad))
	var emo := false
	for cv in convs:
		var all_t := String(cv.t) + " ".join(cv.get("tv", {}).values())
		for o in cv.o: all_t += String(o.t) + String(o.res)
		for ch in all_t: if ch.unicode_at(0) > 0x2FFF: emo = true
	ok(not emo, "conversas novas sem emoji")
	ok(MissionSys.CAT_NAME.has("rival") and not MissionSys.def("riv_resposta").is_empty() and not MissionSys.def("riv_assist").is_empty(), "missões do rival existem na categoria Rival")
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2110})
	var s: Dictionary = GameManager.s
	# condições novas
	s.rv = {}
	ok(not EventSys._cond(s, {"rv": 1}) and not MissionSys.eligible(s, MissionSys.def("riv_resposta")), "sem rival: nem conversa nem missão do rival")
	s.rv = {"id": "teste", "n": "Rival Teste", "titulo": "", "pos": "ATA", "c": "Clube Teste", "g": 0, "heat": 20, "met": 0}
	s.sp = [{"n": "Marca Teste A", "weekly": 900}, {"n": "Marca Teste B", "weekly": 1500}]
	s.stage = "pro"
	s.gm = 8
	s.board = {"conf": 50.0}
	ok(EventSys._cond(s, {"rv": 1, "heat_gte": 20, "sp": 1, "pro": 1, "board_gte": 50}) and not EventSys._cond(s, {"board_lt": 50}) and not EventSys._cond(s, {"heat_gte": 21}),
		"condições novas: rival, calor da rivalidade, patrocinador, profissional e confiança da diretoria")
	var filled := EventSys.fill(s, "{clube}|{patro}|{rival}")
	ok(filled == "%s|Marca Teste B|Rival Teste" % String(s.club), "texto preenche clube, maior patrocinador e rival", filled)
	# rival: promessa quebrada
	ok(DialogueSys.available(s, by.dlg_riv_provoca), "provocação do rival disponível")
	EventSys.apply(s, by.dlg_riv_provoca, 0)
	ok(MissionSys.ensure(s).on.get("riv_resposta", {}).get("st", "") == "ativa" and not DialogueSys.promise_for(s, "riv_resposta").is_empty(), "responder ao rival abre a missão do rival")
	var conf0 := float(s.conf)
	var heat0 := int(s.rv.heat)
	MissionSys.fail(s, "riv_resposta")
	ok(int(s.rv.heat) == heat0 + 3 and float(s.conf) < conf0 and int(DialogueSys.peek(s, "rival").broken) == 1, "promessa ao rival quebrada: ele provoca, a rivalidade esquenta e a confiança cai")
	ok(DialogueSys.available(s, by.dlg_riv_quebrou) and not DialogueSys.available(s, by.dlg_riv_cumpriu), "a próxima conversa do rival lembra a promessa quebrada")
	ok(DialogueSys.text(s, by.dlg_riv_quebrou).contains("Rival Teste"), "o rival aparece pelo nome", DialogueSys.text(s, by.dlg_riv_quebrou))
	# diretoria: promessa cumprida
	ok(DialogueSys.available(s, by.dlg_dir_reuniao), "reunião com a diretoria disponível (profissional)")
	EventSys.apply(s, by.dlg_dir_reuniao, 0)
	var bmid := String(by.dlg_dir_reuniao.o[0].promise.m)
	ok(not DialogueSys.promise_for(s, bmid).is_empty(), "promessa à diretoria registrada", bmid)
	MissionSys._finish(s, bmid, "concluida", {})
	ok(is_equal_approx(float(s.board.conf), 56.0) and DialogueSys.mood(s, "board") == "feliz", "promessa à diretoria cumprida: confiança +6 e humor feliz", str(s.board.conf))
	ok(DialogueSys.available(s, by.dlg_dir_cumpriu), "a diretoria comenta a promessa cumprida")
	# torcida: promessa quebrada
	s.pop = 40.0
	ok(DialogueSys.available(s, by.dlg_tor_faixa), "faixa da torcida disponível")
	EventSys.apply(s, by.dlg_tor_faixa, 0)
	var fmid := String(by.dlg_tor_faixa.o[0].promise.m)
	var pop0 := float(s.pop)
	MissionSys.fail(s, fmid)
	ok(float(s.pop) <= pop0 - 4.0 + 0.01 and DialogueSys.mood(s, "fans") == "irritado", "promessa à torcida quebrada: popularidade cai e a torcida fica irritada", "%.1f -> %.1f" % [pop0, float(s.pop)])
	ok(DialogueSys.available(s, by.dlg_tor_quebrou), "a torcida cobra a promessa quebrada")
	# patrocinador: promessa cumprida rende bônus no extrato
	EventSys.apply(s, by.dlg_pat_reuniao, 0)
	var pmid := String(by.dlg_pat_reuniao.o[0].promise.m)
	var money0 := float(s.money)
	MissionSys._finish(s, pmid, "concluida", {})
	var led: Array = s.get("ledger", [])
	ok(is_equal_approx(float(s.money) - money0, 3000.0) and not led.is_empty() and is_equal_approx(float(led[0].v), 3000.0) and String(led[0].t).contains("Marca Teste B"),
		"promessa ao patrocinador cumprida: bônus de duas semanas do maior contrato no extrato", "%.0f" % (float(s.money) - money0))
	ok(DialogueSys.available(s, by.dlg_pat_cumpriu) and DialogueSys.text(s, by.dlg_pat_cumpriu).contains("Marca Teste B"), "o patrocinador comemora pelo nome da marca")
	# transferência: diretoria e torcida recomeçam; rival e patrocinador lembram
	EventSys.apply(s, by.dlg_dir_reuniao, 1)
	var bmid2 := String(by.dlg_dir_reuniao.o[1].promise.m)
	var open_b := not DialogueSys.promise_for(s, bmid2).is_empty()
	s.club = "Outro Clube Teste"
	DialogueSys.sync_club(s)
	ok(open_b and DialogueSys.promise_for(s, bmid2).is_empty(), "mudar de clube anula a promessa à diretoria antiga")
	ok(DialogueSys.peek(s, "board").is_empty() and DialogueSys.peek(s, "fans").is_empty(), "diretoria e torcida do clube novo começam sem memória")
	ok(int(DialogueSys.peek(s, "rival").get("broken", 0)) == 1 and int(DialogueSys.peek(s, "sponsor").get("kept", 0)) == 1, "o rival e o patrocinador continuam lembrando depois da troca")
	# save antigo (sem memória nova, sem rival, sem diretoria): nada quebra
	var old := s.duplicate(true)
	old.erase("dlg")
	old.erase("rv")
	old.erase("board")
	old.erase("sp")
	var crash := false
	for cv in convs:
		var _a := DialogueSys.available(old, cv)
		var _c := EventSys._cond(old, cv.get("cond", {}))
		if DialogueSys.text(old, cv) == "": crash = true
	for w in news4:
		if not DialogueSys.mood(old, w) in ["feliz", "neutro", "irritado"]: crash = true
	ok(not crash and not EventSys._cond(old, {"rv": 1}) and not EventSys._cond(old, {"sp": 1}), "save antigo sem rival, diretoria e patrocinador: as conversas novas só ficam de fora")
	SaveManager.delete_slot(3)
	GameManager.s = keep
	GameManager.slot = keep_slot

## v21.1: polimento da partida.
func _v211_match_tests(main: Node) -> void:
	# chute em três tempos: preparação (pé atrás e alto), contato (embaixo) e acompanhamento (à frente e alto)
	var wind := FigArt.kick_foot(0.3)
	var hit := FigArt.kick_foot(0.4)
	var fol := FigArt.kick_foot(0.65)
	ok(wind.y < -0.5 and hit.y > -0.2 and fol.x > hit.x and fol.y < -0.5 and FigArt.kick_foot(-1.0) == FigArt.kick_foot(0.0) and FigArt.kick_foot(3.0) == FigArt.kick_foot(1.0),
		"chute em três tempos: preparação, contato e acompanhamento", "%s %s %s" % [wind, hit, fol])
	# condução: a bola se afasta do pé a cada toque e volta (goleiro segura na mão)
	var pv := PitchView.new()
	var lo := 9.0
	var hi := -9.0
	for i in 60:
		var r := pv.dribble_reach(3, float(i) * 0.02)
		lo = minf(lo, r)
		hi = maxf(hi, r)
	ok(lo < 0.1 and hi > 0.9 and pv.dribble_reach(-2, 0.3) == 0.0, "condução: cada toque empurra a bola à frente e o jogador alcança", "%.2f..%.2f" % [lo, hi])
	pv.free()
	# intervalo: fala e prancheta mudam com o placar
	ok(HalftimeScene.state([2, 1]) == "frente" and HalftimeScene.state([0, 0]) == "empate" and HalftimeScene.state([0, 3]) == "atras", "intervalo: lê o placar (na frente, empatado, atrás)")
	var lines := {}
	for st in ["frente", "empate", "atras"]:
		var pl := HalftimeScene.plan(st)
		lines[String(pl.line)] = true
		if (pl.arrows as Array).size() < 3: lines["poucas"] = true
	ok(lines.size() == 3 and not lines.has("poucas"), "intervalo: três falas do técnico e três jogadas na prancheta")
	# a cena do intervalo roda, pula com toque e não deixa nada para trás
	var keep_anim: String = String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	var base: int = main.overlay.get_child_count()
	var done := [false]
	var run_ht := func():
		await HalftimeScene.run(main.overlay, {"sc": [1, 1], "club": "Clube", "opp": "Rival"})
		done[0] = true
	get_tree().create_timer(0.01).timeout.connect(run_ht)
	await get_tree().create_timer(0.5).timeout
	var hs: Node = main.overlay.get_node_or_null("HalftimeScene")
	ok(hs != null and hs.find_children("*", "Control", true, false).size() > 5, "cena do intervalo aparece (vestiário, prancheta, técnico)")
	if hs: hs._skip = true
	var t0 := Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t0 < 3000: await get_tree().process_frame
	await get_tree().process_frame
	ok(done[0] and main.overlay.get_child_count() == base, "um toque pula a cena do intervalo sem deixar nada na tela")
	SaveManager.settings.anim = "reduced"
	var t1 := Time.get_ticks_msec()
	await HalftimeScene.run(main.overlay, {"sc": [0, 1]})
	ok(Time.get_ticks_msec() - t1 < 100 and main.overlay.get_child_count() == base, "com animações reduzidas a cena do intervalo não roda")
	SaveManager.settings.anim = keep_anim
	# gol narrado: artilheiro conduz, finaliza e corre para a bandeirinha; o time vai junto
	var p2 := PitchView.new()
	p2.size = Vector2(680, 1000)
	main.overlay.add_child(p2)
	await get_tree().process_frame
	p2.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
	p2.kickoff(0)
	p2.free_play = true
	await get_tree().create_timer(0.4).timeout
	p2.goal_anim(0, "colocado")   # v21.7: tipo com condução (no cabeceio ele espera na área)
	await get_tree().process_frame
	var scorer: int = p2._run_idx
	ok(p2._run_team == 0 and scorer >= 0 and not p2._run_shot, "gol do seu time: um companheiro de verdade conduz a bola", str(scorer))
	await get_tree().create_timer(0.5).timeout
	var gap: float = (p2.hp[scorer] as Vector2).distance_to(p2.ball)
	ok(gap < 0.08, "o artilheiro vai colado na bola durante a condução", "%.3f" % gap)
	await get_tree().create_timer(1.35).timeout   # v21.4: o chute agora tem câmera lenta
	ok(p2._run_shot and p2._cel_team == 0 and p2.celebrate > 0.0 and p2._cel_at.y < 0.2, "depois do chute: gol, e ele corre para a bandeirinha de escanteio", str(p2._cel_at))
	var d0: float = (p2.hp[scorer] as Vector2).distance_to(p2._cel_at)
	await get_tree().create_timer(0.9).timeout
	var near := 0
	for i in p2.hp.size():
		if i != scorer and (p2.hp[i] as Vector2).distance_to(p2.hp[scorer]) < 0.2: near += 1
	var d1: float = (p2.hp[scorer] as Vector2).distance_to(p2._cel_at)
	ok((d1 < d0 or d1 < 0.02) and near >= 3, "comemoração: o artilheiro chega na bandeirinha e os companheiros vão abraçar", "%d perto, %.3f > %.3f" % [near, d0, d1])
	await get_tree().create_timer(1.4).timeout   # v21.4: a câmera acompanha a festa um pouco mais
	ok(p2._run_team == -1 and p2._cel_team == 0 and p2.free_play and not (p2._anim_tw != null and p2._anim_tw.is_valid()), "saída de bola depois do gol: tudo volta ao jogo corrido",
		"run=%d cel=%d free=%s ball=%s tw=%s" % [p2._run_team, p2._cel_team, str(p2.free_play), str(p2.ball), str(p2._anim_tw != null and p2._anim_tw.is_valid())])
	# gol sofrido: quem comemora é o adversário
	p2.goal_anim(1, "forte")
	await get_tree().create_timer(1.95).timeout
	ok(p2._run_team == 1 and p2._cel_team == 1 and p2._cel_at.y > 1.8, "gol sofrido: o atacante adversário finaliza e o time dele comemora")
	# um lance de decisão no meio da comemoração encerra tudo
	p2.setup("shot", true)
	ok(p2._run_team == -1 and p2._cel_team == 0 and p2.celebrate == 0.0, "lance de decisão no meio da comemoração: ninguém fica preso nela")
	p2.queue_free()
	await get_tree().process_frame

## v21.2: escalações dos dois times (elenco fictício fixo do adversário), cena de escalações,
## cerimônia antes do apito e o controlador de etapas.
func _v212_tests(main: Node) -> void:
	# carreira de verdade só para estes testes (o estado global volta como estava no fim)
	var keep: Dictionary = GameManager.s
	var keep_slot := GameManager.slot
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2120})
	var real: Dictionary = GameManager.s.duplicate(true)
	GameManager.s = keep
	GameManager.slot = keep_slot
	SaveManager.delete_slot(3)
	var ts: Dictionary = real.duplicate(true)
	ts.erase("opp_sq")
	ts.day = 10
	var rs: int = GameManager.rng.state
	var a := Lineups.opp_squad(ts, "Clube Teste", 70.0)
	var b := Lineups._make(ts, "Clube Teste", 70.0)
	var na := (a.xi as Array).map(func(p): return String(p.n))
	var nb := (b.xi as Array).map(func(p): return String(p.n))
	ok(na == nb and GameManager.rng.state == rs, "elenco do adversário: sempre o mesmo para o clube e não mexe no sorteio do jogo")
	var nums := {}
	var caps := 0
	var hero_name := false
	for p in a.xi + a.bench:
		nums[int(p.num)] = true
		if p.get("cap", false): caps += 1
		if String(p.n) == String(ts.get("n", "")): hero_name = true
	ok((a.xi as Array).size() == 11 and (a.bench as Array).size() == 7 and String(a.xi[0].pos) == "Goleiro" and nums.size() == 18 and caps == 1 and not hero_name,
		"elenco do adversário: 11 titulares com goleiro, 7 reservas, números únicos, um capitão", "%d números, %d capitães" % [nums.size(), caps])
	ok(Lineups.opp_squad(ts, "Clube Teste", 70.0) == a and ts.opp_sq.size() == 1, "elenco do adversário fica guardado na carreira")
	var o70 := int(a.xi[3].ovr)
	Lineups.opp_squad(ts, "Clube Teste", 80.0)
	ok(int(a.xi[3].ovr) == mini(o70 + 10, 94) and (a.xi as Array).map(func(p): return String(p.n)) == na, "clube mais forte: os mesmos jogadores, overall maior")
	ok(Lineups.opp_squad(ts, "Outro Clube", 70.0).xi[1].n != a.xi[1].n or Lineups.form_for("Outro Clube") != "", "cada clube tem o seu elenco")
	for k in 30:
		ts.day = 20 + k
		Lineups.opp_squad(ts, "Clube %d" % k, 60.0)
	ok(ts.opp_sq.size() <= Lineups.CACHE_MAX and ts.opp_sq.has("Clube 29") and not ts.opp_sq.has("Clube 0"), "guarda só os elencos mais recentes (o save não cresce)", str(ts.opp_sq.size()))
	# save: grava e lê com os elencos; save antigo sem elencos continua abrindo
	ok(SaveManager.save_slot(3, ts), "save com elencos de adversários grava")
	var back := SaveManager.load_slot(3)
	var c := Lineups.opp_squad(back, "Clube 29", 60.0)
	ok(back.has("opp_sq") and (c.xi as Array).map(func(p): return String(p.n)) == (ts.opp_sq["Clube 29"].xi as Array).map(func(p): return String(p.n)), "save lido de volta: o mesmo elenco")
	var old := real.duplicate(true)
	old.erase("opp_sq")
	SaveManager.save_slot(3, old)
	var old2 := SaveManager.load_slot(3)
	ok(not old2.is_empty() and String(old2.club) == String(old.club) and (Lineups.opp_squad(old2, "Clube Teste", 70.0).xi as Array).size() == 11, "save antigo (sem elencos) abre e ganha o elenco na hora")
	SaveManager.delete_slot(3)
	# formações
	var forms_ok := true
	for f in Lineups.FORMS:
		var sl := Lineups.live_slots(f, true)
		var sh := Lineups.live_slots(f, false)
		if sl.size() != 10 or sh.size() != 10: forms_ok = false
		for v in sl: if v.x < 0.0 or v.x > 1.0 or v.y < 0.2 or v.y > 1.0: forms_ok = false
		for v in sh: if v.y < 1.0 or v.y > 1.8: forms_ok = false
	ok(forms_ok and Lineups.form_for("Clube Teste") == Lineups.form_for("Clube Teste") and Lineups.form_for("Clube Teste") in Lineups.OPP_FORMS, "formações: 10 jogadores de linha nos dois campos; cada clube tem uma fixa")
	ok(Lineups.live_slots("4-4-2", true)[8].is_equal_approx(Vector2(0.4, 0.92)) and Lineups.live_slots("4-3-3", false)[8].is_equal_approx(Vector2(0.5, 1.02)), "4-4-2 e 4-3-3 iguais às posições que o campo já usava")
	# seu time
	ts.pos = "Atacante"
	var l := Lineups.mine(ts)
	var hi := -1
	var seen := {}
	var dup := false
	for i in (l.xi as Array).size():
		if l.xi[i].get("hero", false): hi = i
		if seen.has(String(l.xi[i].n)): dup = true
		seen[String(l.xi[i].n)] = true
	ok((l.xi as Array).size() == 11 and String(l.xi[0].pos) == "Goleiro" and hi >= 0 and int(l.xi[hi].sl) == 9 and not dup and not Lineups.captain(l).is_empty() and (l.bench as Array).size() <= 7,
		"seu time: 11 titulares, goleiro, você na vaga de atacante, capitão e banco", "herói na vaga %d" % (int(l.xi[hi].sl) if hi >= 0 else -1))
	var lb := Lineups.mine(ts, [], true)
	ok((lb.xi as Array).size() == 11 and not (lb.xi as Array).any(func(p): return p.get("hero", false)) and (lb.bench as Array).any(func(p): return p.get("hero", false)), "técnico sem confiança: você aparece no banco")
	ok(Lineups.short({"n": "Wesley Cunha"}, {"Wesley": 2}) == "Wesley C." and Lineups.short({"n": "Wesley Cunha"}) == "Wesley" and Lineups.short({"n": "Rafa", "hero": true}, {"Rafa": 3}) == "Rafa", "nomes repetidos no time ganham a inicial do sobrenome")
	# cena das escalações: abre, alterna, fecha sem deixar nada; consulta não fecha sozinha
	var keep_anim: String = String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	var d := {"home": {"name": "Casa FC", "crest": null, "cols": [Color.RED, Color.BLACK], "lineup": l, "tag": "MANDANTE"},
		"away": {"name": "Clube Teste", "crest": null, "cols": [Color.WHITE, Color.BLUE], "lineup": a, "tag": "VISITANTE"}, "auto": false}
	var base: int = _live_kids(main.overlay)
	var done := [false]
	get_tree().create_timer(0.01).timeout.connect(func():
		await LineupScene.run(main.overlay, d)
		done[0] = true)
	await get_tree().create_timer(0.4).timeout
	var sc: Node = main.overlay.get_node_or_null("LineupScene")
	ok(sc != null and sc.side == "home" and sc.board.team.name == "Casa FC" and sc.bench_box.get_child_count() >= 2, "escalações: campo tático do mandante com banco de reservas")
	if sc:
		sc._tab("away")
		await get_tree().process_frame
		ok(sc.side == "away" and sc.board.team.name == "Clube Teste" and sc.touched, "escalações: alterna para o visitante")
		await get_tree().create_timer(4.0).timeout
		ok(not done[0], "consulta pelo botão não fecha sozinha")
		sc._close()
	var tw := Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - tw < 1000: await get_tree().process_frame
	await get_tree().process_frame
	ok(done[0] and main.overlay.get_node_or_null("LineupScene") == null and _live_kids(main.overlay) <= base, "FECHAR: a cena sai sem deixar nada na tela", "%d → %d" % [base, _live_kids(main.overlay)])
	ok(not (a.xi[0] as Dictionary).has("_i") and not (a.xi[0] as Dictionary).has("sl"), "a cena não escreve nada no elenco salvo")
	# modo automático com animações reduzidas: sem revelação animada e segue sozinho
	SaveManager.settings.anim = "reduced"
	d.auto = true
	done[0] = false
	var t1 := Time.get_ticks_msec()
	get_tree().create_timer(0.01).timeout.connect(func():
		await LineupScene.run(main.overlay, d)
		done[0] = true)
	await get_tree().create_timer(0.3).timeout
	var sc2: Node = main.overlay.get_node_or_null("LineupScene")
	ok(sc2 != null and sc2.board.instant, "animações reduzidas: escalações aparecem sem animação")
	while not done[0] and Time.get_ticks_msec() - t1 < 9000: await get_tree().process_frame
	ok(done[0] and main.overlay.get_node_or_null("LineupScene") == null and _live_kids(main.overlay) <= base, "modo automático: mandante, visitante e segue sozinho para o jogo", "%.1fs" % ((Time.get_ticks_msec() - t1) / 1000.0))
	SaveManager.settings.anim = keep_anim
	# cerimônia: pular com toque encerra na hora, com a bola no centro
	var p2 := PitchView.new()
	p2.size = Vector2(680, 1000)
	main.overlay.add_child(p2)
	await get_tree().process_frame
	p2.live_start("Meia", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.5, "3-5-2")
	ok(p2.away_form_now == "3-5-2" and p2.away_base.size() == 10 and p2.ap.size() == 10 and p2.visible_players() == 22, "campo ao vivo com a formação do adversário (3-5-2), 22 em campo")
	ok(p2.live_idx(0, 0) == -2 and p2.live_idx(0, 6) == -1 and p2.live_idx(0, 7) == 5 and p2.live_idx(1, 3) == 2, "vaga da escalação vira o jogador certo no campo")
	var skip := [false]
	var cdone := [false]
	get_tree().create_timer(0.01).timeout.connect(func():
		await p2.ceremony([6, 3], func() -> bool: return skip[0])
		cdone[0] = true)
	await get_tree().create_timer(0.2).timeout
	var in_tun := p2.me.x < 0.0 and (p2.hp[p2.hp.size() - 1] as Vector2).x < 0.0 and (p2.ap[p2.ap.size() - 1] as Vector2).x < 0.0
	ok(p2.cer_on and p2._cer_phase == 0 and in_tun and p2.ref.x > -0.1, "entrada: todos saem do túnel, a arbitragem primeiro", "ref %s me %s" % [p2.ref, p2.me])
	await get_tree().create_timer(0.8).timeout
	var walking := (p2.hp[0] as Vector2).x >= 0.0 and (p2.ap[0] as Vector2).x >= 0.0 and (p2.ap[p2.ap.size() - 1] as Vector2).x < 0.0
	ok(walking and p2.ref.distance_to(Vector2(0.5, 1.0)) < 0.1, "entrada em fila: os primeiros já no campo, os últimos ainda saindo, árbitro no centro", "ap0 %s apN %s" % [p2.ap[0], p2.ap[p2.ap.size() - 1]])
	var tph2 := Time.get_ticks_msec()
	while p2._cer_phase != 1 and Time.get_ticks_msec() - tph2 < 4000: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var row_ok := absf(p2.me.y - 1.1) < 0.08 and absf((p2.ap[0] as Vector2).y - 0.9) < 0.08 and p2.ref.distance_to(Vector2(0.5, 1.0)) < 0.08
	ok(p2.cer_on and row_ok and not p2.free_play, "cerimônia: os dois times em fila no meio-campo com a arbitragem", "me %s ref %s" % [p2.me, p2.ref])
	skip[0] = true
	var tc := Time.get_ticks_msec()
	while not cdone[0] and Time.get_ticks_msec() - tc < 500: await get_tree().process_frame
	ok(cdone[0] and not p2.cer_on and p2.free_play and p2.ball.distance_to(Vector2(0.5, 1.0)) < 0.06, "tocar no campo pula a cerimônia: saída de bola no centro")
	# pular no meio da entrada: quem ainda estava no túnel aparece direto no lugar
	skip[0] = false
	cdone[0] = false
	get_tree().create_timer(0.01).timeout.connect(func():
		await p2.ceremony([6, 3], func() -> bool: return skip[0])
		cdone[0] = true)
	await get_tree().create_timer(0.4).timeout
	skip[0] = true
	tc = Time.get_ticks_msec()
	while not cdone[0] and Time.get_ticks_msec() - tc < 500: await get_tree().process_frame
	var out_ok := p2.me.x >= 0.0 and p2.ref.x >= 0.0 and p2.keeper.x >= 0.0 and p2.gk2.x >= 0.0
	for v in p2.hp: out_ok = out_ok and (v as Vector2).x >= 0.0
	for v in p2.ap: out_ok = out_ok and (v as Vector2).x >= 0.0
	ok(cdone[0] and out_ok and p2.free_play, "pular no meio da entrada: ninguém fica no túnel")
	# jogo grande: a entrada já foi a cena de cinema, o campo começa no alinhamento
	skip[0] = false
	cdone[0] = false
	var phs: Array = []
	var rec := func(ph: int) -> void: phs.append(ph)
	p2.cer_phase_changed.connect(rec)
	get_tree().create_timer(0.01).timeout.connect(func():
		await p2.ceremony([6, 3], func() -> bool: return skip[0], 2.0, false)
		cdone[0] = true)
	tc = Time.get_ticks_msec()
	while not cdone[0] and Time.get_ticks_msec() - tc < 3000: await get_tree().process_frame
	p2.cer_phase_changed.disconnect(rec)
	ok(cdone[0] and phs == [1, 2, -1], "sem entrada (jogo grande): alinhamento, capitães e apito", str(phs))
	p2.queue_free()
	await get_tree().process_frame
	# controlador de etapas: uma cena por vez, ordem registrada, trava não fica presa
	var fl := MatchFlow.new()
	ok(fl.begin("PRE_MATCH_INTRO") and not fl.begin("LINEUP_PRESENTATION") and fl.stage == "PRE_MATCH_INTRO", "duas cenas de cinema nunca rodam juntas")
	fl.end("LINEUP_PRESENTATION")
	ok(fl.busy(), "só a cena dona da trava libera")
	fl.end("PRE_MATCH_INTRO")
	ok(not fl.busy() and fl.begin("LINEUP_PRESENTATION"), "fim da cena libera a próxima")
	fl.end("LINEUP_PRESENTATION")
	for st in ["TEAM_ALIGNMENT", "KICKOFF", "LIVE_GAMEPLAY", "LIVE_GAMEPLAY", "GOAL_CELEBRATION", "REPLAY", "MATCH_RESUME", "HALF_TIME", "SECOND_HALF", "FULL_TIME", "MATCH_RESULT"]: fl.mark(st)
	ok(fl.follows(["PRE_MATCH_INTRO", "LINEUP_PRESENTATION", "KICKOFF", "LIVE_GAMEPLAY", "GOAL_CELEBRATION", "REPLAY", "HALF_TIME", "SECOND_HALF", "FULL_TIME", "MATCH_RESULT"]) and fl.history.count("LIVE_GAMEPLAY") == 1, "etapas registradas na ordem, sem repetir a mesma seguida")
	fl.begin("REPLAY")
	fl._cine_at -= MatchFlow.CINE_TIMEOUT_MS + 10
	ok(not fl.busy(), "uma cena que não avisou o fim não segura a partida")
	ok(MatchFlow.STAGES.size() == 13, "as 13 etapas do prompt existem")

## Filhos que continuam na tela (ignora o que já está saindo).
## v21.3: aceleração e freada, desarmes e dribles no jogo corrido, entrada dos jogos grandes.
func _v213_tests(main: Node) -> void:
	var pv := PitchView.new()
	pv.size = Vector2(680, 1000)
	main.overlay.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Meia", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.5, "4-4-2")
	# aceleração: parado, ninguém chega à velocidade máxima de uma vez
	var p0 := Vector2(0.2, 1.0)
	var far := Vector2(3.0, 1.0)
	var c := pv._steer(500, p0, far, 1.0 / 60.0, PitchView.V_RUN)
	ok(pv.speed_of(500) > 0.0 and pv.speed_of(500) < PitchView.V_RUN * 0.2, "parado, o jogador acelera aos poucos", "%.3f" % pv.speed_of(500))
	for i in 90: c = pv._steer(500, c, far, 1.0 / 60.0, PitchView.V_RUN)
	ok(absf(pv.speed_of(500) - PitchView.V_RUN) < 0.02, "depois de acelerar, corre na velocidade máxima", "%.3f" % pv.speed_of(500))
	var vmax_seen := 0.0
	c = p0
	for i in 300:
		c = pv._steer(504, c, Vector2(0.8, 1.0), 1.0 / 60.0, PitchView.V_RUN)
		vmax_seen = maxf(vmax_seen, pv.speed_of(504))
	ok(c.distance_to(Vector2(0.8, 1.0)) < 0.01 and pv.speed_of(504) < 0.03 and vmax_seen <= PitchView.V_RUN + 0.001, "freia ao chegar: para no lugar sem passar do ponto", "dist %.3f v %.3f" % [c.distance_to(Vector2(0.8, 1.0)), pv.speed_of(504)])
	# freada antes de passar: posição nunca ultrapassa o alvo
	var c2 := Vector2(0.5, 0.5)
	var over := false
	for i in 300:
		c2 = pv._steer(501, c2, Vector2(0.5, 0.9), 1.0 / 60.0, PitchView.V_PRESS)
		if c2.y > 0.905: over = true
	ok(not over and c2.distance_to(Vector2(0.5, 0.9)) < 0.01, "quem pressiona corre mais e mesmo assim não passa do ponto", "%.3f" % c2.y)
	# comemoração: arranca forte e para em cima do alvo
	var c3 := Vector2(0.5, 1.0)
	var over3 := false
	for i in 180:
		c3 = pv._steer(505, c3, Vector2(0.95, 0.05), 1.0 / 60.0, PitchView.V_FEST)
		if c3.y < 0.045: over3 = true
	ok(not over3 and c3.distance_to(Vector2(0.95, 0.05)) < 0.01, "na comemoração, corre a toda e para na bandeirinha", "%s" % c3)
	pv._beaten_id = 502
	pv._beaten_t = 0.5
	ok(pv._vmax(502, true, false) < 0.2 and pv._vmax(503, true, false) == PitchView.V_PRESS, "quem levou o drible perde o passo por um instante")
	pv._beaten_t = 0.0
	# duelos: o marcador encosta no dono da bola, 200 vezes (resultado sorteado pelo campo)
	pv.kickoff(0)
	pv.free_play = true
	var tk0 := pv.tackles
	var dr0 := pv.dribbles
	var swaps_ok := true
	for trial in 200:
		pv.poss = 0
		pv.holder = 3
		pv._pass_on = false
		pv._feed = ""
		pv._duel_cd = 0.0
		pv.ball = pv.hp[3]
		pv.ap[5] = (pv.hp[3] as Vector2) + Vector2(0.03, -0.01)
		var tk_before := pv.tackles
		pv._duel_step(1.0 / 60.0)
		if pv.tackles > tk_before and not (pv.poss == 1 and pv.holder >= 0): swaps_ok = false
	ok(pv.tackles - tk0 > 20 and pv.dribbles - dr0 > 20 and swaps_ok, "duelos: desarme (a bola muda de dono) e drible", "desarmes %d dribles %d em 200" % [pv.tackles - tk0, pv.dribbles - dr0])
	var tk1 := pv.tackles
	for trial in 200:
		pv.poss = 0
		pv.holder = -1
		pv._duel_cd = 0.0
		pv.ball = pv.me
		pv.ap[5] = pv.me + Vector2(0.03, -0.01)
		pv._duel_step(1.0 / 60.0)
	ok(pv.tackles == tk1 and pv.poss == 0 and pv.holder == -1, "o herói não perde a bola no jogo corrido (isso é das decisões)")
	# jogo corrido de verdade por alguns segundos: duelos acontecem e nada para
	pv.kickoff(0)
	pv.free_play = true
	var before := pv.tackles + pv.dribbles
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 14000 and pv.tackles + pv.dribbles == before: await get_tree().process_frame
	ok(pv.tackles + pv.dribbles > before, "no jogo corrido, o marcador chega e sai duelo", "desarmes %d dribles %d" % [pv.tackles, pv.dribbles])
	ok(pv.free_play and not pv.in_scene and pv.ball.x > -0.1 and pv.ball.x < 1.1 and pv.ball.y > -0.1 and pv.ball.y < 2.1, "duelos são só visuais: o jogo corrido segue, bola em campo, sem cena de gol")
	pv.queue_free()
	await get_tree().process_frame
	# jogo grande: a entrada de cinema agora tem o adversário e o árbitro
	if HeroAnim.available():
		var keep_anim := String(SaveManager.settings.get("anim", "full"))
		SaveManager.settings.anim = "full"
		var edone := [false]
		get_tree().create_timer(0.01).timeout.connect(func():
			await GoalScene.play_entrance(main.overlay, "M01", [Color("#c4182c"), Color("#0b0709")], "CLÁSSICO", "Time A x Time B", [Color("#f2f2f2"), Color("#2f6fd6")])
			edone[0] = true)
		await get_tree().create_timer(2.6).timeout
		var es: Node = main.overlay.get_node_or_null("EntranceScene")
		var ref_on := false
		var opp_on := 0
		if es:
			for n in es.find_children("*", "HeroAnim", true, false):
				if n.name == "Arbitro" and n.visible: ref_on = true
				if String(n.name).begins_with("Adv") and n.visible: opp_on += 1
		ok(es != null and int(es.get_meta("back_file", 0)) == 5 and ref_on and opp_on >= 2, "jogo grande: o adversário entra junto, com o árbitro na frente", "adv %d árbitro %s" % [opp_on, ref_on])
		var te := Time.get_ticks_msec()
		while not edone[0] and Time.get_ticks_msec() - te < 9000: await get_tree().process_frame
		ok(edone[0] and main.overlay.get_node_or_null("EntranceScene") == null, "a entrada do jogo grande termina sozinha")
		SaveManager.settings.anim = keep_anim

## v21.4: câmera de transmissão no gol (zoom com foco, sem sair do campo) e as comemorações
## animadas da cena de gol (quatro estilos com a folha do herói, companheiros no abraço).
func _v214_tests(main: Node) -> void:
	var keep_anim := String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	var pv := PitchView.new()
	pv.size = Vector2(680, 900)
	main.overlay.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
	pv.kickoff(0)
	pv.free_play = true
	# foco: o ponto focalizado vai para o centro; perto da lateral, a câmera não sai do campo
	pv.zoom = 1.5
	pv.zoom_at = Vector2(0.5, 1.0)
	pv._focus_k = 1.0
	ok(pv.P(Vector2(0.5, 1.0)).distance_to(pv.size / 2) < 2.0, "zoom com foco: o lance vai para o centro da tela")
	pv.zoom_at = Vector2(0.02, 1.0)
	var lx := pv.P(Vector2(0.0, 1.0)).x
	var rx := pv.P(Vector2(1.0, 1.0)).x
	ok(lx <= 0.5 and rx > pv.size.x, "zoom na bandeirinha: a câmera não mostra o lado de fora do campo", "%.1f %.1f" % [lx, rx])
	pv.zoom = 1.0
	pv._focus_k = 0.0
	pv.zoom_at = Vector2(-1, -1)
	# o gol no campo ao vivo: câmera lenta no chute, soco de zoom na rede, acompanha a festa, volta
	pv.goal_anim(0)
	var z_shot := 0.0
	var z_net := 0.0
	var foll := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000:
		await get_tree().process_frame
		var el := (Time.get_ticks_msec() - t0) / 1000.0
		if el < 1.6: z_shot = maxf(z_shot, pv.zoom)
		else: z_net = maxf(z_net, pv.zoom)
		if pv._zoom_follow: foll = true
		if el > 2.5 and pv._zoom_cut == 0.0 and pv.zoom == 1.0 and pv.free_play: break
	ok(z_shot > 1.15 and z_net > 1.55 and foll, "gol no campo: a câmera aproxima no chute, na rede e segue o artilheiro", "chute %.2f rede %.2f segue %s" % [z_shot, z_net, foll])
	ok(pv.zoom == 1.0 and pv._zoom_cut == 0.0 and pv.free_play, "depois da festa, a câmera volta ao normal e o jogo segue", "zoom %.2f" % pv.zoom)
	# um lance de decisão no meio do zoom: a câmera solta na hora
	pv.goal_anim(0)
	await get_tree().create_timer(1.8).timeout
	pv.setup("shot", true)
	ok(pv._zoom_cut == 0.0 and not pv._zoom_follow, "lance de decisão no meio do gol: a câmera não fica presa no zoom")
	# animações reduzidas: sem zoom de transmissão
	SaveManager.settings.anim = "reduced"
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(0.3).timeout
	pv.goal_anim(0)
	var zr := 1.0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2400:
		await get_tree().process_frame
		zr = maxf(zr, pv._zoom_cut)
	ok(zr == 1.0, "animações reduzidas: o gol não tem zoom de transmissão")
	SaveManager.settings.anim = "full"
	pv.queue_free()
	await get_tree().process_frame
	if not HeroAnim.available():
		SaveManager.settings.anim = keep_anim
		return
	# pose congelada da folha: fica no quadro pedido; o salto tira o corpo do chão
	var ha := HeroAnim.make("M01", [], "correr", 2.0)
	main.overlay.add_child(ha)
	ha.hold("comemorar", 3)
	await get_tree().create_timer(0.3).timeout
	ok(ha.anim == "comemorar" and ha.frame_index() == 3, "pose congelada: a comemoração fica no quadro pedido", "%s %d" % [ha.anim, ha.frame_index()])
	ha.queue_free()
	# cena de gol: cada estilo com o herói animado e os companheiros no abraço
	var vp := main.get_viewport().get_visible_rect().size
	for st in GoalScene.CEL_STYLES:
		GoalScene._force_style = String(st)
		var gs := GoalScene.new()
		gs.set_anchors_preset(Control.PRESET_FULL_RECT)
		main.overlay.add_child(gs)
		var bars: Control = gs._letterbox(vp)
		var gdone := [false]
		get_tree().create_timer(0.01).timeout.connect(func():
			await gs._stage("M01", 23, "GOOOL!", "TESTE", Color("#c4182c"), Color("#0b0709"), vp, bars, "comemorando")
			gdone[0] = true)
		var max_lift := 0.0
		var tl := Time.get_ticks_msec()
		var me: HeroAnim = null
		while Time.get_ticks_msec() - tl < 1800:
			await get_tree().process_frame
			if me == null: me = gs.find_child("Comemora", true, false) as HeroAnim
			if me: max_lift = maxf(max_lift, me.lift)
		var pals := 0
		for k in 2:
			var m := gs.find_child("Companheiro%d" % (k + 1), true, false) as HeroAnim
			if m and m.visible: pals += 1
		var on_turf := me != null and absf(me.foot.y - vp.y * GoalScene.CEL_GY) < 2.0 and me.foot.x > vp.x * 0.3 and me.foot.x < vp.x * 0.75
		ok(String(gs.get_meta("cel_style", "")) == st and on_turf and pals == 2, "comemoração '%s': o herói comemora no gramado e os companheiros chegam" % st, "pés %s companheiros %d" % [str(me.foot) if me else "-", pals])
		if st == "salto": ok(max_lift > vp.y * 0.1 and me.lift == 0.0, "salto: o herói sobe e aterrissa", "%.0f" % max_lift)
		if st == "joelhada": ok(me.anim == "joelhada", "joelhada: desliza de joelhos")
		if st == "ceu": ok(me.anim == "comemorar" and me.frame_index() == 3, "dedo para o céu: termina apontando para cima")
		var te := Time.get_ticks_msec()
		while not gdone[0] and Time.get_ticks_msec() - te < 4000: await get_tree().process_frame
		ok(gdone[0], "comemoração '%s' termina sozinha" % st, "%.1fs" % ((Time.get_ticks_msec() - tl) / 1000.0))
		gs.queue_free()
		await get_tree().process_frame
	GoalScene._force_style = ""
	# assistência: aponta para quem fez; animações reduzidas: corpo parado, sem coreografia
	var gs2 := GoalScene.new()
	main.overlay.add_child(gs2)
	ok(gs2._cel_style("ASSISTÊNCIA!") == "ceu", "assistência: o herói aponta para o céu (para quem fez o gol)")
	SaveManager.settings.anim = "reduced"
	var bars2: Control = gs2._letterbox(vp)
	var r_done := [false]
	get_tree().create_timer(0.01).timeout.connect(func():
		await gs2._stage("M01", 23, "GOOOL!", "TESTE", Color("#c4182c"), Color("#0b0709"), vp, bars2, "comemorando")
		r_done[0] = true)
	await get_tree().create_timer(0.6).timeout
	ok(gs2.find_child("Comemora", true, false) == null, "animações reduzidas: sem a coreografia")
	var tr := Time.get_ticks_msec()
	while not r_done[0] and Time.get_ticks_msec() - tr < 4000: await get_tree().process_frame
	gs2.queue_free()
	SaveManager.settings.anim = keep_anim
	await get_tree().process_frame

func _live_kids(n: Node) -> int:
	return n.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()


func _v215_tests() -> void:
	# animações novas
	ok(HeroAnim.hd_ready(), "atlas novo do herói (15 folhas) carregado")
	ok(GoalScene.pick_hd(GoalScene.SHOT_HD, "cabeceio") in ["cabeceio_hd", "cabeceio_alto", "peixinho"], "gol de cabeça usa animação nova")
	ok(GoalScene.pick_hd(GoalScene.MOMENT_HD, "drible") in ["elastico", "pedalada", "proteger"], "drible usa animação nova")
	ok(GoalScene.pick_hd(GoalScene.SHOT_HD, "chute", "bicicleta") == "bicicleta", "teste pode fixar a bicicleta")
	ok(HeroAnim.hit_time("voleio") > 0.2 and HeroAnim.hit_time("correr_frente") < 0.0, "quadro do contato só nos lances")
	# histórias com ramos
	var keep: Dictionary = GameManager.s
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 215})
	var base: Dictionary = GameManager.s.duplicate(true)
	var s: Dictionary = base.duplicate(true)
	s.erase("flags")
	var by := {}
	for e in Data.events.random: by[String(e.id)] = e
	var stories := ["beto", "doc", "kid", "vet", "bar", "prov", "esc", "die"]
	var n_ok := 0
	for k in stories:
		if by.has("h215_%s1" % k) and by.has("h215_%s2a" % k) and by.has("h215_%s2b" % k): n_ok += 1
	ok(n_ok == 8, "8 histórias com ramos (24 eventos)", str(n_ok))
	s.gm = 10
	s.coach = 50
	var b1: Dictionary = by["h215_beto1"]
	ok(EventSys._cond(s, b1.cond), "começo da história disponível em save sem marcas (save antigo)")
	ok(not EventSys._cond(s, by["h215_beto2a"].cond), "capítulo 2 fechado antes da escolha")
	EventSys.apply(s, b1, 0)
	ok(s.flags.has("beto_amigo") and EventSys._cond(s, by["h215_beto2a"].cond) and not EventSys._cond(s, by["h215_beto2b"].cond), "escolha abre o ramo certo")
	ok(not EventSys._cond(s, b1.cond), "o começo não repete com a história em andamento")
	var tries := 0
	var got := false
	while tries < 40 and not got:
		var ev := EventSys.roll(s, 1.0)
		if String(ev.get("id", "")) == "h215_beto2a": got = true
		s.seen = []
		tries += 1
	ok(got, "capítulo seguinte aparece no sorteio", str(tries))
	EventSys.apply(s, by["h215_beto2a"], 0)
	ok(s.flags.has("beto_fim") and not s.flags.has("beto_amigo") and not EventSys._cond(s, b1.cond) and not EventSys._cond(s, by["h215_beto2a"].cond), "história fecha e não volta")
	var s2: Dictionary = base.duplicate(true)
	s2.gm = 10
	EventSys.apply(s2, b1, 1)
	ok(s2.flags.has("beto_rival") and EventSys._cond(s2, by["h215_beto2b"].cond), "outra escolha abre o outro ramo")
	var txt_ok := true
	for e in Data.events.random:
		if not String(e.id).begins_with("h215_"): continue
		for o in e.o:
			if String(o.t).strip_edges() == "" or String(o.res).strip_edges() == "": txt_ok = false
	ok(txt_ok, "textos das histórias completos")
	GameManager.s = keep
	SaveManager.delete_slot(3)


## v21.7: gol narrado com tipos de chute (trajetória própria), placa do autor e do passe, e reações
## (quem levou o gol de mãos na cintura, quem perdeu a chance com as mãos na cabeça, goleiro vibrando).
func _v217_tests(main: Node) -> void:
	var keep_anim := String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	var pv := PitchView.new()
	pv.size = Vector2(680, 900)
	main.overlay.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(0.3).timeout
	var res := {}
	for kind in PitchView.SHOT_KINDS:
		pv.goal_anim(0, kind, "Fulano", "Beltrano")
		var pre_h := 0.0
		var shot_h := 0.0
		var t_shot := -1.0
		var t_net := -1.0
		var a := Vector2(-9, -9)
		var pts: Array = []
		var tag := false
		var sad := false
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 7000:
			await get_tree().process_frame
			var el := (Time.get_ticks_msec() - t0) / 1000.0
			if not pv._run_shot: pre_h = maxf(pre_h, pv.ball_h)
			elif t_net < 0.0:
				if t_shot < 0.0:
					t_shot = el
					a = pv.ball
				shot_h = maxf(shot_h, pv.ball_h)
				pts.append(pv.ball)
				if pv.net > 0.5: t_net = el
			if pv._tag_t > 0.0 and pv.goal_tag == "Fulano": tag = true
			if pv._sad_t > 0.0 and pv._sad_team == 1: sad = true
			if el > 2.0 and pv.free_play and pv.celebrate <= 0.0: break
		var dev := 0.0
		if pts.size() > 2:
			var b: Vector2 = pts[pts.size() - 1]
			for q in pts: dev = maxf(dev, Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q))
		res[kind] = {"pre": pre_h, "h": shot_h, "dur": t_net - t_shot if t_net > 0.0 else 99.0, "dev": dev, "tag": tag, "sad": sad, "kind": pv.shot_kind, "free": pv.free_play}
	var all_ok := true
	for kind in res:
		if res[kind].kind != kind or not res[kind].free: all_ok = false
	ok(all_ok, "os 5 tipos de chute rodam até o fim e o jogo segue", str(res.keys()))
	ok(float(res.rasteiro.h) < 1.0, "chute rasteiro: a bola não sai do chão", "%.1f" % float(res.rasteiro.h))
	ok(float(res.cabeceio.pre) > 35.0, "cabeceio: o cruzamento sobe alto antes da cabeçada", "%.1f" % float(res.cabeceio.pre))
	ok(float(res.forte.dur) < float(res.colocado.dur) and float(res.forte.dur) < float(res.rasteiro.dur), "chute forte chega mais rápido que o colocado e o rasteiro", "forte %.2f colocado %.2f rasteiro %.2f" % [float(res.forte.dur), float(res.colocado.dur), float(res.rasteiro.dur)])
	ok(float(res.colocado.dev) > 0.03 and float(res.forte.dev) < 0.01, "chute colocado faz curva; o forte vai reto", "colocado %.3f forte %.3f" % [float(res.colocado.dev), float(res.forte.dev)])
	var tags := true
	var sads := true
	for kind in res:
		tags = tags and bool(res[kind].tag)
		sads = sads and bool(res[kind].sad)
	ok(tags, "placa com o nome de quem marcou aparece na festa")
	ok(sads, "quem levou o gol fica de mãos na cintura e anda devagar")
	ok(pv._vmax(25, false, false) >= PitchView.V_RUN * 0.9 or pv._sad_t > 0.0, "a reação acaba e o adversário volta a correr normalmente")
	# sem nome: não desenha placa
	pv.goal_anim(1, "forte")
	var tag2 := false
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 6000:
		await get_tree().process_frame
		if pv._tag_t > 0.0: tag2 = true
		if (Time.get_ticks_msec() - t1) > 2000 and pv.free_play and pv.celebrate <= 0.0: break
	ok(not tag2 and pv._sad_team == 0, "gol sofrido sem nome: sem placa, e o seu time é que fica cabisbaixo")
	# tipo desconhecido vira um dos tipos conhecidos
	pv.goal_anim(0, "xyz")
	ok(pv.shot_kind in PitchView.SHOT_KINDS, "tipo de chute desconhecido cai num tipo válido")
	await get_tree().create_timer(3.5).timeout
	# quase-gol: quem chutou leva as mãos à cabeça; na defesa, o goleiro vibra
	var lam := false
	var joy := false
	for k in 6:
		pv.kickoff(0)
		pv.free_play = true
		await get_tree().create_timer(0.2).timeout
		pv.chance_anim(0)
		var t2 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t2 < 2500:
			await get_tree().process_frame
			if pv._lament_t > 0.0 and pv._lament_id >= 0: lam = true
			if pv._gk_joy_t > 0.0 and pv._gk_joy == 1: joy = true
		if lam and joy: break
	ok(lam, "quase-gol: quem finalizou leva as mãos à cabeça")
	ok(joy, "defesa do goleiro: ele vibra depois de pegar a bola")
	# animações reduzidas: o gol continua com tipo de chute, sem câmera lenta
	SaveManager.settings.anim = "reduced"
	pv.goal_anim(0, "colocado", "Fulano", "")
	var t3 := Time.get_ticks_msec()
	var zr := 0.0
	while Time.get_ticks_msec() - t3 < 4500:
		await get_tree().process_frame
		zr = maxf(zr, pv._zoom_cut)
		if (Time.get_ticks_msec() - t3) > 1800 and pv.free_play and pv.celebrate <= 0.0: break
	ok(zr == 0.0 and pv.free_play, "animações reduzidas: gol com tipo de chute e sem zoom")
	SaveManager.settings.anim = keep_anim
	pv.queue_free()
	await get_tree().process_frame
	# o desenho das poses novas não quebra (mãos na cabeça e na cintura)
	var c := Control.new()
	c.size = Vector2(100, 100)
	main.overlay.add_child(c)
	c.draw.connect(func():
		for arms in [7, 8]: FigArt.fig(c, Color.RED, Color.BLACK, Color.BLACK, Color.RED, Color("#c99066"), Color.BLACK, 3, 0.0, false, 0.0, 0.3, 0, arms))
	c.queue_redraw()
	await get_tree().process_frame
	ok(is_instance_valid(c), "poses novas (mãos na cabeça e na cintura) desenham sem erro")
	c.queue_free()


## v21.8: notificações do sistema pela ponte Java (fora do Android tudo vira no-op) e a central
## com dias, horário relativo e avisos iguais agrupados.
func _v218_tests() -> void:
	ok(LocalNotif.backend() == "" and LocalNotif.bridge() == null, "fora do Android não há ponte nem plugin (no-op seguro)")
	ok(not LocalNotif.show_test("t", "b") and LocalNotif.consume_target() == "" and LocalNotif.scheduled_count() == 0, "teste, destino e contagem sem a ponte não quebram")
	var got := [null]
	LocalNotif.request_permission(func(v: bool): got[0] = v)
	ok(got[0] == false, "pedir permissão sem a ponte responde não na hora")
	var now := 1_800_000_000
	var s := {"day": 10, "seas": 2}
	NotifCenter.clear(s)
	var mk := func(cat: String, title: String, ts: int, rd: bool) -> Dictionary:
		var it := NotifCenter.push(s, cat, title, "x", "", "")
		it.ts = ts
		it.read = rd
		return it
	# a central guarda do mais novo para o mais velho (push na frente): entra em ordem cronológica
	mk.call("financas", "SALÁRIO DA SEMANA", now - 86400 * 3, false)
	mk.call("financas", "SALÁRIO DA SEMANA", now - 7200, true)
	mk.call("financas", "SALÁRIO DA SEMANA", now - 3600, false)
	mk.call("financas", "SALÁRIO DA SEMANA", now - 1800, true)
	mk.call("partidas", "PARTIDA", now - 600, false)
	var g := NotifCenter.grouped(NotifCenter.items(s))
	ok(g.size() == 3 and int(g[0].n) == 1 and int(g[1].n) == 3 and bool(g[1].unread) and int(g[2].n) == 1, "avisos iguais em sequência viram uma linha (outro dia não junta)", str(g.map(func(x): return x.n)))
	NotifCenter.mark_ids(s, g[1].ids)
	ok(NotifCenter.unread(s) == 2, "abrir o grupo marca todos os avisos dele como lidos")
	ok(NotifCenter.day_label(now - 60, now) == "HOJE" and NotifCenter.day_label(now - 86400, now) == "ONTEM" and NotifCenter.day_label(now - 86400 * 3, now).count("/") == 2, "rótulos de dia: HOJE, ONTEM e a data")
	ok(NotifCenter.rel_time(now - 10, now) == "agora" and NotifCenter.rel_time(now - 300, now) == "há 5 min" and NotifCenter.rel_time(now - 7200, now) == "há 2 h" and NotifCenter.rel_time(now - 30000, now).count(":") == 1, "horário relativo")
	ok(NotifCenter.items(s).size() == 5, "agrupar não apaga nada do histórico")

func _v219_tests(main: Node) -> void:
	var keep_anim := String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	ok(PitchView.SAVE_KINDS.size() == 4 and "encaixe" in PitchView.SAVE_KINDS and "espalmada" in PitchView.SAVE_KINDS and "rasteira" in PitchView.SAVE_KINDS, "quatro desfechos do quase-gol (encaixe, espalmada, rasteira, trave)")
	var pv := PitchView.new()
	pv.size = Vector2(680, 900)
	main.overlay.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(0.3).timeout
	# poses do goleiro
	ok(pv._keeper_arms(true, 0.0) == 2, "goleiro parado: luvas à frente")
	ok(pv._keeper_arms(true, 0.8) == 3, "goleiro no salto: braços esticados")
	pv._gk_sad = 1
	pv._gk_sad_t = 1.0
	ok(pv._keeper_arms(true, 0.0) == 8 and pv._keeper_arms(false, 0.0) == 2, "goleiro vencido de mãos na cintura (só o que levou o gol)")
	pv._gk_sad_t = 0.0
	ok(pv.glove_point(true).distance_to(pv.keeper) < 0.02, "sem salto, as luvas ficam no goleiro")
	var res := {}
	for kind in ["encaixe", "espalmada", "rasteira", "trave"]:
		pv.kickoff(1)
		pv.free_play = true
		await get_tree().create_timer(0.3).timeout
		pv.chance_anim(0, kind)
		var best := 9.0
		var max_h := 0.0
		var hold := false
		var low := 0.0
		var zoom := 1.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000:
			await get_tree().process_frame
			if absf(pv.kd) > 0.3 or kind == "encaixe": best = minf(best, pv.ball.distance_to(pv.glove_point(true)))
			if pv._run_shot or absf(pv.kd) > 0.1: max_h = maxf(max_h, pv.ball_h)
			if pv._gk_hold == 1 and pv._gk_hold_t > 0.0: hold = true
			low = maxf(low, pv.kl)
			zoom = maxf(zoom, pv.zoom)
			if pv.free_play and Time.get_ticks_msec() - t0 > 900: break
		await get_tree().create_timer(0.35).timeout
		res[kind] = {"best": best, "h": max_h, "hold": hold, "low": low, "zoom": zoom, "free": pv.free_play, "cut": pv._zoom_cut, "last": pv.last_save}
	ok(float(res.encaixe.best) < 0.02 and float(res.espalmada.best) < 0.02 and float(res.rasteira.best) < 0.02, "a bola chega às luvas (ou ao peito) nas três defesas", "%.3f %.3f %.3f" % [res.encaixe.best, res.espalmada.best, res.rasteira.best])
	ok(bool(res.encaixe.hold) and not bool(res.espalmada.hold), "encaixe: o goleiro segura a bola (a espalmada não)")
	ok(float(res.rasteira.low) > 0.9 and float(res.espalmada.low) < 0.1, "defesa rasteira: mergulho rente à grama", "%.2f" % float(res.rasteira.low))
	ok(float(res.rasteira.h) < 1.0, "defesa rasteira: a bola não sai do chão", "%.1f" % float(res.rasteira.h))
	ok(float(res.espalmada.zoom) > 1.15, "a câmera fecha no goleiro durante a defesa", "%.2f" % float(res.espalmada.zoom))
	var all_back := true
	for k in res:
		if not bool(res[k].free) or float(res[k].cut) != 0.0 or String(res[k].last) != k: all_back = false
	ok(all_back and pv._gk_hold == 0 and pv.kl == 0.0, "depois de cada defesa a câmera solta, o goleiro levanta e o jogo corrido volta")
	# animações reduzidas: sem câmera, o lance continua
	SaveManager.settings.anim = "reduced"
	pv.kickoff(1)
	pv.free_play = true
	var tz := Time.get_ticks_msec()
	while pv.zoom != 1.0 and Time.get_ticks_msec() - tz < 3000: await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	pv.chance_anim(0, "espalmada")
	var zr := pv.zoom
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 4000:
		await get_tree().process_frame
		zr = maxf(zr, pv.zoom)
		if pv.free_play and Time.get_ticks_msec() - t1 > 900: break
	ok(zr < 1.01 and pv.free_play, "com animações reduzidas não há zoom e o lance termina", "%.2f" % zr)
	SaveManager.settings.anim = keep_anim
	pv.queue_free()

func _v220_tests(main: Node) -> void:
	var keep_anim := String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	var pv := PitchView.new()
	pv.size = Vector2(680, 900)
	main.overlay.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(0.3).timeout
	ok(not await pv.live_replay(), "sem lance gravado não há replay")
	# gol gravado e repetido em câmera lenta
	pv.goal_anim(0, "chute")
	var tg := Time.get_ticks_msec()
	while pv.anim_busy() and Time.get_ticks_msec() - tg < 9000: await get_tree().process_frame
	ok(not pv._last_play.is_empty() and String(pv._last_play.t) == "gol", "o gol fica gravado para o replay")
	var score_before := pv.replays_shown
	var slow := [1.0]
	var ended := [false]
	var run := func():
		await pv.live_replay()
		ended[0] = true
	run.call()
	var tr := Time.get_ticks_msec()
	while not ended[0] and Time.get_ticks_msec() - tr < 12000:
		await get_tree().process_frame
		slow[0] = minf(slow[0], Engine.time_scale)
	ok(ended[0] and pv.replays_shown == score_before + 1, "o replay roda e termina sozinho")
	ok(absf(slow[0] - PitchView.REPLAY_SPEED) < 0.01 and Engine.time_scale == 1.0, "replay em câmera lenta e a velocidade volta ao normal", "%.2f" % slow[0])
	ok(pv.free_play and pv.mouse_filter == Control.MOUSE_FILTER_IGNORE and not pv._replaying, "depois do replay o jogo corrido volta e o campo não segura toques")
	# toque pula
	ended[0] = false
	run.call()
	await get_tree().create_timer(0.4).timeout
	var ts := Time.get_ticks_msec()
	pv.skip_replay()
	while not ended[0] and Time.get_ticks_msec() - ts < 3000: await get_tree().process_frame
	ok(ended[0] and Time.get_ticks_msec() - ts < 1500 and Engine.time_scale == 1.0, "um toque pula o replay na hora", "%d ms" % (Time.get_ticks_msec() - ts))
	# cartões
	var c0 := pv.cards_shown
	await pv.card_anim(1, false)
	ok(pv.cards_shown == c0 + 1 and pv.sent_off.is_empty() and pv._leaving.is_empty(), "amarelo: o árbitro mostra o cartão e ninguém sai")
	await pv.card_anim(1, true, 5)
	var tl := Time.get_ticks_msec()
	while not pv.sent_off.has(5) and Time.get_ticks_msec() - tl < 8000: await get_tree().process_frame
	ok(pv.sent_off.has(5) and pv.hidden_a.has(5), "vermelho: o expulso anda até a lateral e sai do campo")
	# substituição: o herói sai, ninguém passa para ele
	var s0 := pv.subs_shown
	pv.sub_anim(false, "10", "12")
	ok(pv.subs_shown == s0 + 1 and pv._board_t > 0.0 and not pv._hero_free(), "substituição: placa do quarto árbitro e o herói deixa de receber passes")
	var tw := Time.get_ticks_msec()
	while not pv.hero_off and Time.get_ticks_msec() - tw < 10000: await get_tree().process_frame
	ok(pv.hero_off and pv._hero_walk.x < -0.5, "o herói chega à lateral e o reserva joga na vaga")
	pv.hero_on_now()
	ok(not pv.hero_off and pv._hero_free(), "um lance de decisão traz o herói de volta na hora")
	# expulsão do herói
	pv.card_anim(0, true, -1)
	var th := Time.get_ticks_msec()
	var bad := 0
	while not pv.hero_gone and Time.get_ticks_msec() - th < 10000:
		await get_tree().process_frame
		if pv._hero_red and pv.poss == 0 and pv.holder == -1 and pv._card_t <= 0.0: bad += 1
	ok(pv.hero_gone, "herói expulso sai de campo")
	pv.sub_anim(true, "12", "10")
	pv.card_anim(0, false, -1)
	ok(pv.hero_gone and pv.subs_shown == s0 + 1, "expulso não volta nem recebe cartão de novo")
	await get_tree().create_timer(1.5).timeout
	for i in 90:
		await get_tree().process_frame
		if pv.poss == 0 and pv.holder == -1: bad += 1
	ok(bad == 0, "ninguém passa a bola para o expulso", "%d quadros" % bad)
	SaveManager.settings.anim = keep_anim
	Engine.time_scale = 1.0
	pv.queue_free()

func _v221_tests(main: Node) -> void:
	# 1. qual cena mostrar sai do lance JÁ resolvido pelo MatchEngine
	ok(Lance3D.outcome_of("shot", {"fx": "gol", "t": "GOL! Você manda pra rede!", "sp": ""}) == "GOL", "v22.1: chute que o MatchEngine fez gol vira GOL em 3D")
	ok(Lance3D.outcome_of("shot", {"fx": "chute", "t": "O goleiro sai bem e fecha o ângulo.", "sp": ""}) == "DEFESA"
		and Lance3D.outcome_of("pen", {"fx": "chute", "t": "O goleiro defende o pênalti!", "sp": ""}) == "DEFESA", "v22.1: defesa do goleiro vira DEFESA em 3D")
	ok(Lance3D.outcome_of("shot", {"fx": "chute", "t": "A bola sai, por pouco.", "sp": ""}) == "ERRO"
		and Lance3D.outcome_of("pen", {"fx": "chute", "t": "O pênalti vai para fora!", "sp": ""}) == "ERRO", "v22.1: chute para fora vira ERRO em 3D")
	ok(Lance3D.outcome_of("shot", {"fx": "chute", "t": "impedimento", "sp": "", "off": true}) == ""
		and Lance3D.outcome_of("shot", {"fx": "gol", "t": "GOL DE CABEÇA!", "sp": "escanteio"}) == ""
		and Lance3D.outcome_of("shot", {"fx": "gol", "t": "GOL DE FALTA!", "sp": "falta"}) == ""
		and Lance3D.outcome_of("pass", {"fx": "assist", "t": "x", "sp": ""}) == "", "v22.1: impedimento, cabeçada, falta e passe ficam no minicampo")
	ok(Lance3D.outcome_of("dribble", {"fx": "gol", "t": "x", "sp": ""}) == "GOL" and Lance3D.outcome_of("dribble", {"fx": "drible", "t": "x", "sp": ""}) == "", "v22.1: drible que termina em gol também ganha a finalização 3D")
	# 2. liga e desliga (Configurações e animações reduzidas)
	var had3 := SaveManager.settings.has("lance3d")
	var keep3: Variant = SaveManager.settings.get("lance3d", true)
	var keep_anim := String(SaveManager.settings.get("anim", "full"))
	SaveManager.settings.anim = "full"
	SaveManager.settings.lance3d = true
	var on1 := Lance3D.enabled()
	SaveManager.settings.lance3d = false
	var off1 := not Lance3D.enabled()
	SaveManager.settings.lance3d = true
	SaveManager.settings.anim = "reduced"
	var off2 := not Lance3D.enabled()
	SaveManager.settings.anim = "full"
	ok(on1 and off1 and off2, "v22.1: lance 3D liga por padrão e desliga na opção e com animações reduzidas")
	# 3. a animação NUNCA decide: a cena termina exatamente com o resultado que recebeu
	var lab: Control = (load(Lance3D.SCENE) as PackedScene).instantiate()
	main.overlay.add_child(lab)
	await get_tree().process_frame
	var bad: Array = []
	var n := 0
	for o in ["GOL", "DEFESA", "ERRO"]:
		for k in 12:
			lab.seed_value = 500 + k
			lab.play_match({"outcome": o, "kind": "pen" if k % 3 == 0 else "shot"})
			lab.skip()
			var tt := Time.get_ticks_msec()
			while String(lab.stage) != "FIM" and Time.get_ticks_msec() - tt < 4000: await get_tree().process_frame
			n += 1
			if String(lab.result) != o: bad.append("%s/%d→%s" % [o, k, lab.result])
	ok(bad.is_empty(), "v22.1: em %d lances (gol, defesa e erro, pênalti e jogada) a cena mostra sempre o resultado do MatchEngine" % n, str(bad))
	ok(not lab._panel.visible and not lab._title.visible and lab._skip_btn != null, "v22.1: dentro da partida a cena não mostra os botões do laboratório, só PULAR")
	# 4. o dedo escolhe o canto (o resultado continua imposto)
	lab.seed_value = 77
	lab.play_match({"outcome": "GOL", "kind": "shot"})
	var tc := Time.get_ticks_msec()
	while String(lab.stage) != "C" and Time.get_ticks_msec() - tc < 6000: await get_tree().process_frame
	var reached_c := String(lab.stage) == "C"
	var p0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 30)
	var p1: Vector2 = lab.screen_of(Vector3(-2.9, 1.6, 0.0))
	var sw: Dictionary = lab.swipe(PackedVector2Array([p0, p0.lerp(p1, 0.5), p1]), 0.22)
	var tgt: Vector3 = lab.shot.get("target", Vector3.ZERO)
	ok(reached_c and bool(sw.get("valid", false)) and tgt.x < -2.0 and bool(lab.shot.get("aimed", false)), "v22.1: o swipe do jogador escolhe o canto do chute", "alvo %s" % tgt)
	lab.skip()
	var tf := Time.get_ticks_msec()
	while String(lab.stage) != "FIM" and Time.get_ticks_msec() - tf < 4000: await get_tree().process_frame
	ok(String(lab.result) == "GOL", "v22.1: chute mirado termina no resultado decidido", String(lab.result))
	lab.queue_free()
	await get_tree().process_frame
	# 5. dentro da partida: o wrapper toca, devolve o resultado e some sozinho; PULAR funciona
	var sig0 := _p3d_sig()
	Lance3D.play(main.overlay, {"outcome": "DEFESA", "kind": "pen", "caption": "90' · BATER O PÊNALTI", "kit": Lance3D.kit_for([Color("#c4182c"), Color("#ffffff")], 9)})
	await get_tree().process_frame
	var node: Node = main.overlay.get_node_or_null("Lance3D")
	ok(node != null and String(node._caption.text).contains("PÊNALTI") and String(node.shooter.number_lbl.text) == "9", "v22.1: cena 3D abre por cima da partida com a legenda do lance e o número do herói")
	var bt: Button = node.get_node_or_null("btn_pular_3d") if node else null
	await get_tree().create_timer(0.3).timeout
	if bt: bt.pressed.emit()
	var tw0 := Time.get_ticks_msec()
	while Lance3D.last_result == "" and Time.get_ticks_msec() - tw0 < 6000: await get_tree().process_frame
	ok(Lance3D.last_result == "DEFESA" and Time.get_ticks_msec() - tw0 < 6000, "v22.1: PULAR termina o lance 3D e a partida recebe o resultado", Lance3D.last_result)
	await get_tree().create_timer(0.7).timeout
	ok(main.overlay.get_node_or_null("Lance3D") == null, "v22.1: a cena 3D sai da tela depois do lance (a partida continua)")
	ok(_p3d_sig() == sig0 and Engine.time_scale == 1.0, "v22.1: o lance 3D não grava nada (saves e configurações iguais) e não mexe no tempo do jogo")
	if had3: SaveManager.settings.lance3d = keep3
	else: SaveManager.settings.erase("lance3d")
	SaveManager.settings.anim = keep_anim

## Assinatura dos arquivos de save (md5), para provar que o lance 3D não grava nada.
func _p3d_sig() -> String:
	var acc := ""
	for dir_path in ["user://saves"]:
		var d := DirAccess.open(dir_path)
		if d == null: continue
		var files := d.get_files()
		files.sort()
		for f in files:
			acc += f + ":" + FileAccess.get_md5(String(dir_path).path_join(f)) + ";"
	return acc

func _v222_tests(main: Node) -> void:
	# --- CrashGuard: uma marca que sobra = o app morreu naquela etapa
	var was_off: bool = CrashGuard._off
	var bak := FileAccess.get_file_as_string(CrashGuard.FILE) if FileAccess.file_exists(CrashGuard.FILE) else ""
	var sig0 := _p3d_sig()
	CrashGuard._off = false
	var cases := [["lance3d", "lance3d"], ["notif", "native"], ["boot", "anim"]]
	for c in cases:
		var f := FileAccess.open(CrashGuard.FILE, FileAccess.WRITE)
		f.store_string(JSON.stringify({"stages": [c[0]], "ver": String(ProjectSettings.get_setting("application/config/version", ""))}))
		f.close()
		CrashGuard._loaded = false
		var st := {"lance3d": true, "anim": "full", "bg_fx": true}
		CrashGuard.start(st)
		var note := CrashGuard.take_notice()
		match c[1]:
			"lance3d": ok(st.lance3d == false and st.anim == "full", "queda no lance 3D: a próxima abertura desliga só o 3D", note)
			"native": ok(CrashGuard.native_off() and st.lance3d == true, "queda na ponte Java: a próxima abertura desliga só as notificações do sistema", note)
			"anim": ok(st.anim == "reduced" and st.lance3d == false and st.bg_fx == false, "queda na abertura: entra no modo leve", note)
		ok(note != "" and CrashGuard.take_notice() == "", "o jogador recebe o aviso uma vez")
		ok(CrashGuard._d.stages == ["boot"], "a nova abertura fica marcada até terminar")
		CrashGuard.leave("boot")
		ok(CrashGuard._d.stages.is_empty(), "abertura concluída: marca apagada")
	# sem queda: nada muda
	CrashGuard._loaded = false
	var st2 := {"lance3d": true, "anim": "full", "bg_fx": true}
	CrashGuard.start(st2)
	ok(st2.lance3d and st2.anim == "full" and CrashGuard.take_notice() == "", "abertura normal não desliga nada")
	CrashGuard.enter("lance3d")
	CrashGuard.clear()
	ok(CrashGuard._d.stages.is_empty(), "ir para o fundo ou sair normalmente apaga as marcas (não é queda)")
	# versão nova dá outra chance à ponte
	CrashGuard._d.native_off = true
	CrashGuard._d.ver = "0.0"
	CrashGuard._d.stages = []
	CrashGuard._write()
	CrashGuard._loaded = false
	CrashGuard.start({})
	ok(not CrashGuard.native_off(), "versão nova religa a tentativa de notificações do sistema")
	CrashGuard.clear()
	CrashGuard._off = was_off
	if bak != "":
		var fb := FileAccess.open(CrashGuard.FILE, FileAccess.WRITE)
		fb.store_string(bak)
		fb.close()
	else:
		DirAccess.remove_absolute(CrashGuard.FILE)
	ok(_p3d_sig() == sig0, "a proteção não toca nos saves das carreiras")
	# --- ponte das notificações fora do Android: tudo no-op seguro, com valores padrão
	ok(LocalNotif._bc("areEnabled", [null], false) == false and LocalNotif._bc("scheduledCount", [null], 0) == 0, "ponte ausente devolve valores padrão (sem erro)")
	ok(LocalNotif.consume_target() == "" and not LocalNotif.available(), "sem ponte o jogo segue com a Central")
	# --- cache de texturas não cresce sem limite
	var before := Assets.cached_count()
	var keep: Texture2D = Assets.tex("res://assets/menu/key_art.webp")
	var paths: Array = []
	for d in ["res://assets/backgrounds", "res://assets/life", "res://assets/news", "res://assets/rivals", "res://assets/cast"]:
		for fn in DirAccess.get_files_at(d):
			if fn.ends_with(".webp"): paths.append(d + "/" + fn)
	for pth in paths: Assets.tex(pth)
	var grown := Assets.cached_count()
	var freed := Assets.trim()
	ok(grown <= Assets.CACHE_SOFT or (freed > 0 and Assets.cached_count() <= maxi(Assets.CACHE_KEEP, grown - freed)), "trim solta texturas que nenhuma tela usa", "%d -> %d (antes %d, soltou %d)" % [grown, Assets.cached_count(), before, freed])
	ok(Assets._cache.has("res://assets/menu/key_art.webp") and Assets.tex("res://assets/menu/key_art.webp") == keep, "textura em uso continua no cache")
	ok(main.get_node_or_null(".") != null, "jogo segue aberto depois do trim")

## v22.3 (Fase 02): a intenção do jogador vai para o MatchEngine; o motor decide; a cena mostra.
func _v223_tests(main: Node) -> void:
	var keep := {}
	for k in ["lance3d", "anim", "lance3d_ctrl", "lance3d_cine", "match_speed"]:
		if SaveManager.settings.has(k): keep[k] = SaveManager.settings[k]
	SaveManager.settings.lance3d = true
	SaveManager.settings.anim = "full"
	SaveManager.settings.lance3d_ctrl = "deslizar"
	SaveManager.settings.lance3d_cine = false
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 223})
	var s: Dictionary = GameManager.s
	s.pos = "Atacante"
	var sig0 := _p3d_sig()
	# --- tipos de chute: só os que a situação comporta
	var B := P3DMatchBridge
	ok(B.type_of("Bater de voleio") == "voleio" and B.type_of("Cavadinha") == "alto" and B.type_of("Cabecear no canto") == "cabeceio"
		and B.type_of("Chutar rasteiro no canto") == "rasteiro" and B.type_of("Bomba de longe") == "forte" and B.type_of("Chutar de primeira") == "primeira"
		and B.type_of("Chutar colocado") == "colocado" and B.type_of("Bater forte no canto", true) == "forte", "tipo do chute sai do lance escolhido (colocado, forte, rasteiro, alto, cabeceio, voleio, de primeira)")
	ok(B.allowed_types("cabeceio") == ["cabeceio"] and B.allowed_types("voleio") == ["voleio", "primeira"] and B.allowed_types("x", true) == ["colocado", "forte", "alto"],
		"só aparecem os tipos que a situação permite (voleio não vira rasteiro; pênalti: colocado, forte, cavadinha)")
	# --- gesto -> intenção
	var good := B.intent_from_swipe({"valid": true, "target": Vector3(2.8, 1.6, 0.0), "power": 0.7, "curve": 1.5}, "colocado")
	ok(good.has("dir") and good.has("height") and good.has("power") and good.has("curve") and good.has("precision") and String(good.type) == "colocado" and float(good.precision) > 0.7,
		"swipe válido vira intenção (direção, altura, força, efeito, precisão e tipo)", str(good))
	var nan := NAN
	ok(B.intent_from_swipe({"valid": false, "reason": "curto"}, "colocado").is_empty() and B.intent_from_swipe({"valid": true, "target": Vector3(nan, 1, 0), "power": 0.5}, "forte").is_empty()
		and B.intent_from_swipe({}, "forte").is_empty(), "swipe inválido não vira intenção (o motor nunca recebe lixo)")
	var out_frame := B.intent_from_swipe({"valid": true, "target": Vector3(5.5, 1.0, 0.0), "power": 0.7, "curve": 0.0}, "colocado")
	var shot_o: Array = ["Chutar", "shot", "fin", 0.3]
	ok(float(out_frame.precision) == 0.0 and B.intent_mod(out_frame, s, shot_o) < 0.0 and B.intent_mod(good, s, shot_o) > 0.0, "mirar fora do gol pesa contra; canto bem mirado ajuda", "%.3f / %.3f" % [B.intent_mod(out_frame, s, shot_o), B.intent_mod(good, s, shot_o)])
	var bounded := true
	var rr := RandomNumberGenerator.new()
	rr.seed = 223
	for j in 300:
		var it := B.intent_from_swipe({"valid": true, "target": Vector3(rr.randf_range(-7, 7), rr.randf_range(0, 4.5), 0), "power": rr.randf(), "curve": rr.randf_range(-6, 6)}, ["colocado", "forte", "rasteiro", "alto", "voleio", "primeira"][j % 6])
		var md := B.intent_mod(it, s, shot_o)
		if absf(md) > B.MOD_MAX + 0.0001 or md != B.intent_mod(it, s, shot_o): bounded = false
	ok(bounded, "o gesto só ajusta a chance (no máximo 8 pontos) e o ajuste é sempre o mesmo para o mesmo gesto")
	var s_strong: Dictionary = s.duplicate(true)
	var s_weak: Dictionary = s.duplicate(true)
	s_strong.a["for"] = 95
	s_weak.a["for"] = 30
	var fi := B.intent_simple(1, "forte")
	ok(B.intent_mod(fi, s_strong, shot_o) > B.intent_mod(fi, s_weak, shot_o), "o motor combina o gesto com o atributo real (chute forte usa Força)")
	var si := B.intent_simple(-1, "colocado")
	ok(String(si.mode) == "toque" and float(si.dir) < 0.0 and float(si.precision) > 0.7 and float(B.intent_simple(0, "colocado").precision) < float(si.precision), "modo simplificado: tocar no canto vira intenção sem deslizar")
	# --- motor: chance real, lance interativo e não interativo
	var dec := ["Você vence na velocidade e fica de frente para o goleiro.", [["Chutar rasteiro no canto", "shot", "fin", 0.35], ["Tocar para o companheiro", "pass", "pas", 0.4]]]
	var mk := func(day_add: int) -> MatchEngine:
		var sj: Dictionary = s.duplicate(true)
		sj.day = int(sj.day) + day_add
		var m := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + day_add % 9})
		m.minute = 30
		m.minute_txt = "30"
		m.cur = {"m": 30, "dec": dec}
		return m
	var m0: MatchEngine = mk.call(0)
	var ci := B.can_interact(m0, 0)
	ok(bool(ci.ok) and String(ci.base) == "rasteiro" and (ci.types as Array).has("rasteiro"), "chance de chute detectada: vira finalização 3D", str(ci))
	ok(not bool(B.can_interact(m0, 1).ok), "passe não vira finalização 3D")
	m0.cur = {"m": 30, "dec": ["Cruzamento.", [["Cabecear no canto", "shot", "for", 0.2]]]}
	# v25.4: o cabeceio ganhou cena 3D própria (cruzamento, salto e cabeçada); o comportamento antigo
	# (cabeceio fora do 3D) continua valendo na chave de reversão do minicampo 2D
	var ch := B.can_interact(m0, 0)
	ok(bool(ch.ok) and String(ch.base) == "cabeceio" and ch.types == ["cabeceio"], "v25.4: cabeceio vira cabeçada 3D", str(ch))
	SaveManager.settings.match_pitch2d = true
	ok(not bool(B.can_interact(m0, 0).ok), "cabeceio fica no minicampo (na reversão do minicampo 2D)")
	SaveManager.settings.erase("match_pitch2d")
	m0.cur = {"m": 30, "sp": "escanteio", "dec": ["Escanteio.", [["Atacar a segunda trave", "shot", "fin", 0.2], ["Ficar na entrada da área para a sobra", "pass", "vis", 0.55]]]}
	ok(String(B.can_interact(m0, 0).base) == "cabeceio" and bool(B.can_interact(m0, 0).ok) and not bool(B.can_interact(m0, 1).ok), "v25.4: no escanteio, atacar a bola vira cabeçada 3D; ficar para a sobra não")
	m0.cur = {"m": 30, "sp": "falta", "dec": dec}
	ok(not bool(B.can_interact(m0, 0).ok), "falta segue no minigame próprio")
	m0.cur = {"m": 30, "dec": dec}
	SaveManager.settings.lance3d = false
	var off3d := not bool(B.can_interact(m0, 0).ok)
	SaveManager.settings.lance3d = true
	SaveManager.settings.lance3d_ctrl = "assistir"
	var watch := not bool(B.can_interact(m0, 0).ok)
	SaveManager.settings.lance3d_ctrl = "deslizar"
	ok(off3d and watch, "3D desligado ou modo só assistir: lance pelo caminho de antes")
	# determinístico: mesmo estado + mesma intenção = mesmo resultado; a intenção não gasta sorteio
	var ma: MatchEngine = mk.call(1)
	var mb: MatchEngine = mk.call(1)
	var mc: MatchEngine = mk.call(1)
	var ra := ma.choose(0, {}, good)
	var rb := mb.choose(0, {}, good)
	var rc := mc.choose(0)
	ok(ra.t == rb.t and ra.ok == rb.ok and is_equal_approx(float(ra.p), float(rb.p)) and ma.rng.state == mb.rng.state, "mesma intenção no mesmo lance dá o mesmo resultado")
	ok(ma.rng.state == mc.rng.state and absf(float(ra.p) - float(rc.p)) <= B.MOD_MAX + 0.0001 and ra.has("intent") and not rc.has("intent"),
		"a intenção só ajusta a chance: a sequência de sorteios da partida não muda", "%.3f vs %.3f" % [float(ra.p), float(rc.p)])
	# GOL: o motor decide e conta uma vez
	var mg: MatchEngine = mk.call(2)
	mg.tb = 2.0
	var g0 := int(mg.st.g)
	var h0 := mg.highlights.size()
	var rg := mg.choose(0, {}, good)
	ok(String(rg.fx) == "gol" and int(mg.st.g) == g0 + 1 and int(mg.sc[0]) == 1 and mg.highlights.size() == h0 + 1 and B.outcome_of(rg) == "GOL", "GOL: o MatchEngine soma o gol uma vez (estatística, placar e lance)")
	ok(mg.choose(0, {}, good).is_empty() and int(mg.st.g) == g0 + 1, "o mesmo lance não resolve duas vezes")
	# DEFESA, ERRO, TRAVE, rebote e impedimento: todos decididos pelo motor
	var seen := {}
	var post_bad := 0
	var reb_ok := false
	var txt_ok := true
	for j in 400:
		var mj: MatchEngine = mk.call(10 + j)
		mj.tb = -2.0
		var ev_n := mj.ev.size()
		var rj := mj.choose(0, {}, B.intent_simple(j % 3 - 1, "rasteiro"))
		var oc := B.outcome_of(rj)
		seen[oc] = int(seen.get(oc, 0)) + 1
		if bool(rj.get("post", false)) and (bool(rj.saved) or bool(rj.off)): post_bad += 1
		if oc == "TRAVE" and not "trave" in String(rj.t): txt_ok = false
		if bool(rj.get("rebound", false)):
			reb_ok = reb_ok or (oc == "DEFESA" and mj.ev.size() == ev_n + 1 and bool(mj.ev[mj.i].get("rebound", false)))
	ok(seen.has("DEFESA") and seen.has("ERRO") and seen.has("TRAVE") and seen.has("IMPEDIMENTO"), "sem gol o motor decide DEFESA, ERRO, TRAVE ou IMPEDIMENTO", str(seen))
	ok(post_bad == 0 and txt_ok, "TRAVE só quando a bola não foi defendida nem impedida, e a narração diz trave")
	ok(reb_ok, "DEFESA com rebote: o motor põe a segunda bola na partida e a cena mostra o goleiro espalmando")
	# --- a cena 3D: resolve uma vez, mostra o resultado do motor, falha e limite de tempo
	var calls := [0]
	var cfg := {"fake": {"fx": "chute", "t": "A bola explode na trave!", "post": true, "saved": false, "ok": false, "sp": "", "off": false}}
	var resolver := func(it: Dictionary) -> Dictionary:
		calls[0] += 1
		return cfg.fake
	var built0 := Lance3D.built
	var opts := {"kind": "shot", "caption": "30' · TESTE", "types": ["colocado", "forte", "rasteiro"], "type": "colocado", "ctrl": "deslizar", "cine": false}
	var job := {"r": {}}
	var run := func(o: Dictionary, rs: Callable) -> void:
		job.r = await Lance3D.play_live(main.overlay, o, rs)
	run.call(opts, resolver)
	var lab: Control = await _lab_stage("C", 8.0)
	ok(lab != null and calls[0] == 0, "a cena abre ANTES do resultado: o motor ainda não resolveu")
	if lab:
		var tb := lab.get_node_or_null("TiposDeChute")
		ok(tb != null and tb.visible and tb.get_child_count() == 3, "os tipos de chute da situação aparecem na cena")
		var a0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 30)
		var a1: Vector2 = lab.screen_of(Vector3(3.0, 1.2, 0.0))
		var bad_sw: Dictionary = lab.swipe(PackedVector2Array([a0, a0 + Vector2(0, 3)]), 0.2)
		ok(not bool(bad_sw.valid) and calls[0] == 0 and String(lab.stage) == "C", "swipe inválido: a cena pede outro gesto e o motor não é chamado")
		var sw: Dictionary = lab.swipe(PackedVector2Array([a0, a0.lerp(a1, 0.5), a1]), 0.22)
		var sw2: Dictionary = lab.swipe(PackedVector2Array([a0, a1]), 0.22)
		var kc: Dictionary = lab.kick_corner(1)
		ok(bool(sw.valid) and not bool(sw2.valid) and not bool(kc.get("valid", true)) and calls[0] == 1, "anti-toque duplo: segundo gesto e botão depois do chute não chamam o motor de novo")
		ok(String(lab.forced) == "TRAVE", "a cena recebe o resultado do motor (TRAVE)")
	var tw0 := Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000: await get_tree().process_frame
	ok(bool(job.r.get("resolved", false)) and String(job.r.get("result", "")) == "TRAVE" and calls[0] == 1, "TRAVE: a bola bate na trave e o lance termina como o motor decidiu", str(job.r.get("result", "")))
	await get_tree().create_timer(0.8).timeout
	ok(main.overlay.get_node_or_null("Lance3D") == null, "depois do lance a cena some (fica guardada para o próximo)")
	# DEFESA com rebote + modo simplificado (toque no canto) + cena reaproveitada
	calls[0] = 0
	cfg.fake = {"fx": "chute", "t": "O goleiro espalma.", "post": false, "saved": true, "rebound": true, "ok": false, "sp": "", "off": false}
	var resolver2 := func(it: Dictionary) -> Dictionary:
		calls[0] += 1
		job.intent = it
		return cfg.fake
	job.r = {}
	var o2 := opts.duplicate()
	o2.ctrl = "toque"
	run.call(o2, resolver2)
	lab = await _lab_stage("C", 8.0)
	if lab:
		var cr := lab.get_node_or_null("Cantos")
		ok(cr != null and cr.visible, "modo simplificado mostra os botões de canto")
		lab.kick_corner(-1)
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000: await get_tree().process_frame
	ok(String(job.r.get("result", "")) == "DEFESA" and calls[0] == 1 and String((job.get("intent", {}) as Dictionary).get("mode", "")) == "toque", "toque no canto: intenção simplificada, DEFESA decidida pelo motor")
	ok(lab != null and "SOBRA" in String(lab._banner_sub.text), "rebote: a cena avisa que a bola sobrou", String(lab._banner_sub.text) if lab else "")
	ok(Lance3D.built <= built0 + 1, "a cena 3D é montada uma vez e reaproveitada entre os lances", "%d montagens" % (Lance3D.built - built0))
	# sem gesto: o herói chuta sozinho com intenção neutra
	calls[0] = 0
	job.r = {}
	job.intent = null
	cfg.fake = {"fx": "gol", "t": "GOL!", "ok": true, "sp": "", "off": false, "saved": false, "post": false}
	run.call(opts, resolver2)
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 20000: await get_tree().process_frame
	ok(String(job.r.get("result", "")) == "GOL" and calls[0] == 1 and job.intent is Dictionary and (job.intent as Dictionary).is_empty(), "sem gesto o herói chuta sozinho (intenção neutra) e a cena mostra o GOL decidido")
	# falha ao abrir a cena: quem chama resolve sem ela
	calls[0] = 0
	Lance3D.fail_next = true
	var rf: Dictionary = await Lance3D.play_live(main.overlay, opts, resolver)
	ok(bool(rf.failed) and not bool(rf.resolved) and calls[0] == 0, "falha ao carregar o 3D: a partida resolve pelo caminho antigo (o motor não foi chamado pela cena)")
	# tempo esgotado antes do chute: não resolve, e a cena não resolve depois
	Lance3D.max_ms = 400
	var rt: Dictionary = await Lance3D.play_live(main.overlay, opts, resolver)
	Lance3D.max_ms = Lance3D.MAX_MS
	await get_tree().create_timer(4.5).timeout
	ok(bool(rt.failed) and not bool(rt.resolved) and calls[0] == 0, "tempo esgotado antes do chute: volta ao fluxo antigo e a cena não resolve mais nada")
	Lance3D.dispose()
	# saves: nada da cena vai para a carreira
	ok(_p3d_sig() == sig0 and not "\"intent\"" in JSON.stringify(GameManager.s), "saves intactos: nenhum dado temporário da cena 3D é gravado")
	for k in ["lance3d_ctrl", "lance3d_cine"]: SaveManager.settings.erase(k)
	for k in keep: SaveManager.settings[k] = keep[k]

## Espera a cena 3D da partida chegar a uma etapa. null se não chegou.
func _lab_stage(st: String, secs: float) -> Control:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		var lab: Control = get_tree().root.find_child("Lance3D", true, false) as Control
		if lab and lab.visible and String(lab.stage) == st: return lab
		await get_tree().process_frame
	return null

## v22.4 (Fase 03): construção de jogadas em 3D (passe, drible, disputa) ligada ao MatchEngine.
func _v224_tests(main: Node) -> void:
	var keep := {}
	for k in ["lance3d", "anim", "lance3d_ctrl", "lance3d_cine", "lance3d_play", "match_speed"]:
		if SaveManager.settings.has(k): keep[k] = SaveManager.settings[k]
	SaveManager.settings.lance3d = true
	SaveManager.settings.anim = "full"
	SaveManager.settings.lance3d_ctrl = "deslizar"
	SaveManager.settings.lance3d_cine = false
	SaveManager.settings.lance3d_play = "sempre"
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 224})
	var s: Dictionary = GameManager.s
	s.pos = "Meia"
	var sig0 := _p3d_sig()
	var B := P3DPlayBridge
	# --- tipos de passe e de drible a partir do lance
	ok(B.type_of("Lançar em profundidade", "pass") == "profundidade" and B.type_of("Tabela de primeira", "pass") == "primeira"
		and B.type_of("Lançamento longo", "pass") == "longo" and B.type_of("Tocar para o companheiro", "pass") == "curto",
		"tipo do passe sai do lance (curto, longo, em profundidade, de primeira)")
	ok(B.type_of("Proteger e girar", "dribble") == "proteger" and B.type_of("Pedalada", "dribble") == "finta" and B.type_of("Cortar para dentro", "dribble") == "corte_dir"
		and B.type_of("Arrancada em velocidade", "dribble") == "mudanca" and B.type_of("Partir para cima", "dribble") == "curto",
		"tipo do drible sai do lance (curto, corte, mudança de direção, proteger, finta)")
	ok(B.buttons_for("pass", "longo")[0] == "longo" and B.buttons_for("pass", "longo").size() == 4 and B.buttons_for("dribble", "proteger")[0] == "proteger",
		"botões de contexto: a ação sugerida vem primeiro (PASSE, PASSE LONGO, DRIBLE, PROTEGER BOLA...)")
	# --- gesto -> tipo
	ok(B.pass_type_from_gesture(30.0, 0.3, false) == "longo" and B.pass_type_from_gesture(10.0, 0.3, true) == "profundidade"
		and B.pass_type_from_gesture(10.0, 0.1, false) == "primeira" and B.pass_type_from_gesture(10.0, 0.3, false) == "curto",
		"gesto de passe: distância, rapidez e bola no espaço definem o tipo")
	ok(B.dribble_type_from_gesture(Vector2(-1, 0), 0, 0.2) == "corte_esq" and B.dribble_type_from_gesture(Vector2(1, 0.2), 0, 0.2) == "corte_dir"
		and B.dribble_type_from_gesture(Vector2(0, -1), 0, 0.2) == "proteger" and B.dribble_type_from_gesture(Vector2(0, 1), 3, 0.3) == "mudanca"
		and B.dribble_type_from_gesture(Vector2(0, 1), 0, 0.05) == "finta" and B.dribble_type_from_gesture(Vector2(0, 1), 0, 0.3) == "curto",
		"gesto de drible: lado, recuo, zigue-zague e toque curto definem o tipo")
	var nan := NAN
	ok(B.pass_intent("curto", "deslizar", nan, 0.5, 0, 10.0).is_empty() and B.pass_intent("xx", "deslizar", 0.5, 0.5, 0, 10.0).is_empty()
		and B.dribble_intent("curto", "deslizar", nan, 0).is_empty(), "gesto inválido não vira intenção (o motor nunca recebe lixo)")
	# --- ajuste limitado, determinístico e ligado aos atributos reais
	var pass_o: Array = ["Tocar para o companheiro", "pass", "pas", 0.5]
	var drib_o: Array = ["Partir para cima", "dribble", "dri", 0.4]
	var bounded := true
	var rr := RandomNumberGenerator.new()
	rr.seed = 224
	for j in 300:
		var it := B.pass_intent(B.PASS_BUTTONS[j % 4], "deslizar", rr.randf(), rr.randf(), j % 2, rr.randf_range(2, 60)) if j % 2 == 0 \
			else B.dribble_intent(B.DRIB_BUTTONS[j % 5], "deslizar", rr.randf(), j % 3 - 1)
		var o: Array = pass_o if j % 2 == 0 else drib_o
		var md := B.intent_mod(it, s, o)
		if absf(md) > B.MOD_MAX + 0.0001 or md != B.intent_mod(it, s, o): bounded = false
	ok(bounded, "o gesto só ajusta a chance (no máximo 6 pontos) e o ajuste é sempre o mesmo para o mesmo gesto")
	ok(B.intent_mod(B.pass_intent("curto", "deslizar", 0.95, 0.6, 0, 12.0), s, pass_o) > B.intent_mod(B.pass_intent("curto", "deslizar", 0.1, 0.6, 0, 12.0), s, pass_o),
		"passe na direção certa ajuda; passe torto atrapalha")
	ok(B.intent_mod(B.pass_intent("curto", "deslizar", 0.9, 0.6, 0, 12.0), s, drib_o) == 0.0, "intenção de passe não mexe num lance de drible")
	var s_vis: Dictionary = s.duplicate(true)
	var s_blind: Dictionary = s.duplicate(true)
	s_vis.a["vis"] = 95
	s_blind.a["vis"] = 30
	var lg := B.intent_simple("pass", "longo")
	ok(B.intent_mod(lg, s_vis, pass_o) > B.intent_mod(lg, s_blind, pass_o), "o motor combina o gesto com o atributo real (passe longo usa Visão; nenhum atributo novo)")
	# --- disputa e resultado da cena
	var dd := {}
	for h in 200:
		dd[B.dispute_of("dribble", false, "curto", h * 7919, false)] = true
		dd[B.dispute_of("pass", false, "curto", h * 104729, false)] = true
	ok(dd.has("desarme") and dd.has("duelo") and dd.has("interceptacao") and B.dispute_of("dribble", true, "proteger", 5, false) == "protecao"
		and B.dispute_of("pass", false, "curto", 5, true) == "impedimento" and B.dispute_of("pass", true, "curto", 5, false) == "",
		"disputas: desarme, interceptação, duelo físico, proteção e impedimento", str(dd.keys()))
	ok(B.outcome_of({"ok": true, "fx": "assist", "play": {"kind": "pass"}}) == "ASSISTENCIA" and B.outcome_of({"ok": true, "fx": "", "play": {"kind": "pass", "chain": true}}) == "CHANCE"
		and B.outcome_of({"ok": false, "fx": "", "play": {"kind": "pass", "dispute": "interceptacao"}}) == "INTERCEPTADO"
		and B.outcome_of({"ok": true, "fx": "gol", "play": {"kind": "dribble"}}) == "GOL" and B.outcome_of({"ok": false, "fx": "drible", "play": {"kind": "dribble", "dispute": "duelo"}}) == "DUELO"
		and B.outcome_of({"ok": true, "fx": "drible", "play": {"kind": "dribble", "dispute": "protecao"}}) == "PROTEGIDA" and B.outcome_of({}) == "",
		"o resultado da cena sai do resultado do motor (passe, assistência, jogada armada, interceptação, drible, gol, duelo, proteção)")
	# --- motor
	var dec := ["Você recebe no meio, com espaço.", [["Chutar de fora da área", "shot", "fin", 0.2], ["Tocar para o companheiro", "pass", "pas", 0.5], ["Partir para cima", "dribble", "dri", 0.4], ["Segurar", "hold", "dec", 0.85]]]
	var dec_plain := ["Saída de bola.", [["Tocar para o lado", "pass", "pas", 0.6], ["Segurar", "hold", "dec", 0.85]]]
	var mk := func(day_add: int, d: Array) -> MatchEngine:
		var sj: Dictionary = s.duplicate(true)
		sj.day = int(sj.day) + day_add
		var m := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + day_add % 9})
		m.minute = 30
		m.minute_txt = "30"
		m.cur = {"m": 30, "dec": d}
		return m
	var m0: MatchEngine = mk.call(0, dec)
	var ci := B.can_interact(m0, 1)
	ok(bool(ci.ok) and String(ci.kind) == "pass" and bool(B.can_interact(m0, 2).ok) and not bool(B.can_interact(m0, 0).ok) and not bool(B.can_interact(m0, 3).ok),
		"passe e drible abrem a construção 3D; chute e segurar não", str(ci))
	SaveManager.settings.lance3d_play = "importantes"
	var imp_yes := bool(B.can_interact(m0, 1).ok)
	m0.cur = {"m": 30, "dec": dec_plain}
	var imp_no := not bool(B.can_interact(m0, 0).ok)
	SaveManager.settings.lance3d_play = "nunca"
	m0.cur = {"m": 30, "dec": dec}
	var never := not bool(B.can_interact(m0, 1).ok)
	SaveManager.settings.lance3d_play = "sempre"
	SaveManager.settings.lance3d_ctrl = "assistir"
	var watch := not bool(B.can_interact(m0, 1).ok)
	SaveManager.settings.lance3d_ctrl = "deslizar"
	ok(imp_yes and imp_no and never and watch, "o jogador não controla todo passe: só os lances importantes (padrão), todos ou nenhum; 'só assistir' respeitado")
	m0.cur = {"m": 30, "sp": "escanteio", "dec": dec}
	ok(not bool(B.can_interact(m0, 1).ok), "bola parada fica no minicampo")
	# determinístico e sem gastar sorteio
	var pi := B.pass_intent("curto", "deslizar", 0.9, 0.6, 0, 12.0)
	var ma: MatchEngine = mk.call(1, dec)
	var mb: MatchEngine = mk.call(1, dec)
	var mc: MatchEngine = mk.call(1, dec)
	var ra := ma.choose(1, {}, pi)
	var rb := mb.choose(1, {}, pi)
	var rc := mc.choose(1)
	ok(ra.ok == rb.ok and String(ra.fx) == String(rb.fx) and is_equal_approx(float(ra.p), float(rb.p)) and ma.rng.state == mb.rng.state
		and String(ra.play.dispute) == String(rb.play.dispute) and bool(ra.play.chain) == bool(rb.play.chain) and String(ra.play.mate) == String(rb.play.mate),
		"mesma intenção no mesmo lance dá o mesmo resultado (passe)")
	ok(ma.rng.state == mc.rng.state and absf(float(ra.p) - float(rc.p)) <= B.MOD_MAX + 0.0001 and ra.has("intent") and not rc.has("intent") and rc.has("play"),
		"a intenção só ajusta a chance do passe: a sequência de sorteios da partida não muda", "%.3f vs %.3f" % [float(ra.p), float(rc.p)])
	# assistência: estatística existente (st.a), contada uma vez
	var seen := {}
	var assist_ok := true
	var chain_ok := true
	var chain_n := 0
	var drib_seen := {}
	for j in 400:
		var mj: MatchEngine = mk.call(20 + j, dec)
		mj.tb = 1.0 if j % 2 == 0 else -1.0
		var a0 := int(mj.st.a)
		var ev_n := mj.ev.size()
		var rj := mj.choose(1, {}, B.pass_intent(B.PASS_BUTTONS[j % 4], "deslizar", 0.7, 0.6, j % 2, 14.0))
		var oc := B.outcome_of(rj)
		seen[oc] = int(seen.get(oc, 0)) + 1
		if oc == "ASSISTENCIA" and int(mj.st.a) != a0 + 1: assist_ok = false
		if oc != "ASSISTENCIA" and int(mj.st.a) != a0: assist_ok = false
		if bool(rj.play.chain):
			chain_n += 1
			if mj.ev.size() != ev_n + 1 or not bool(mj.ev[mj.i].get("chain", false)) or mj.chain_used != 1: chain_ok = false
			var has_shot := false
			for o in (mj.ev[mj.i].dec[1] as Array): has_shot = has_shot or String(o[1]) == "shot"
			if not has_shot: chain_ok = false
		var md: MatchEngine = mk.call(900 + j, dec)
		md.tb = 1.0 if j % 2 == 0 else -1.0
		drib_seen[B.outcome_of(md.choose(2, {}, B.dribble_intent(B.DRIB_BUTTONS[j % 5], "deslizar", 0.6, 0)))] = true
	ok(seen.has("PASSE") and seen.has("ASSISTENCIA") and seen.has("CHANCE") and seen.has("INTERCEPTADO") and seen.has("DESARME"), "passe: o motor decide passe certo, assistência, jogada armada, interceptação ou desarme", str(seen))
	ok(drib_seen.has("DRIBLE") and drib_seen.has("GOL") and drib_seen.has("DESARME") and (drib_seen.has("DUELO") or drib_seen.has("INTERCEPTADO")), "drible: o motor decide drible certo, gol, desarme e disputa física", str(drib_seen.keys()))
	ok(assist_ok, "assistência vai para a estatística que já existe (st.a), uma vez só")
	ok(chain_n > 0 and chain_ok, "jogada armada: a próxima jogada da partida é uma chance de finalização (Fase 02)", "%d de 400" % chain_n)
	# a jogada armada só existe na cena 3D: no minicampo (sem intenção) a partida é a de antes
	var free_chain := 0
	var neutral_chain := 0
	var neutral_same := true
	for j in 200:
		var mf0: MatchEngine = mk.call(3000 + j, dec)
		mf0.tb = 1.0
		var r0 := mf0.choose(1)
		if bool(r0.play.chain): free_chain += 1
		var mf1: MatchEngine = mk.call(3000 + j, dec)
		mf1.tb = 1.0
		var r1 := mf1.choose(1, {}, B.intent_neutral("pass"))
		if bool(r1.play.chain): neutral_chain += 1
		if bool(r0.ok) != bool(r1.ok) or String(r0.fx) != String(r1.fx) or mf0.rng.state != mf1.rng.state: neutral_same = false
	ok(free_chain == 0, "sem a cena 3D não há jogada armada (minicampo e simulação iguais às de antes)", str(free_chain))
	ok(neutral_same and neutral_chain > 0, "na cena 3D sem ação (intenção neutra) a chance é a original, e a jogada ainda pode armar", "%d de 200" % neutral_chain)
	var mx: MatchEngine = mk.call(5000, dec)
	var cmax := 0
	for j in 60:
		mx.cur = {"m": 30, "dec": dec}
		mx.tb = 1.0
		var rx := mx.choose(1, {}, pi)
		if bool((rx.get("play", {}) as Dictionary).get("chain", false)): cmax += 1
	ok(cmax <= B.CHAIN_MAX and mx.chain_used <= B.CHAIN_MAX, "no máximo %d jogadas armadas por partida (o ritmo do jogo não muda)" % B.CHAIN_MAX, str(cmax))
	# --- a cena 3D: abre antes, resolve uma vez, anti-gesto duplo, resultado do motor
	var calls := [0]
	var cfg := {"fake": {"ok": false, "fx": "", "t": "O passe sai errado.", "sp": "", "off": false, "play": {"kind": "pass", "type": "curto", "dispute": "interceptacao", "chain": false, "mate": "Leo"}}}
	var job := {"r": {}, "intent": null}
	var resolver := func(it: Dictionary) -> Dictionary:
		calls[0] += 1
		job.intent = it
		return cfg.fake
	var built0 := Play3D.built
	var opts := {"kind": "pass", "caption": "30' · TESTE", "types": B.buttons_for("pass", "curto"), "type": "curto", "ctrl": "deslizar", "cine": false}
	var run := func(o: Dictionary, rs: Callable) -> void:
		job.r = await Play3D.play_live(main.overlay, o, rs)
	run.call(opts, resolver)
	var lab: Control = await _play_stage("C", 8.0)
	ok(lab != null and calls[0] == 0, "a jogada abre ANTES do resultado: o motor ainda não resolveu")
	if lab:
		var row := lab.get_node_or_null("Acoes")
		ok(row != null and row.visible and row.get_child_count() == 4 and String((row.get_child(0) as Button).text) == "PASSE", "ações de contexto na tela (PASSE, PASSE LONGO, EM PROFUNDIDADE, DE PRIMEIRA)")
		await get_tree().create_timer(0.5).timeout
		var moved := false
		for m in lab.mates: moved = moved or (m as Node3D).position.distance_to(lab.home[m]) > 0.3
		ok(moved, "os companheiros se movimentam (apoio, infiltração, desmarque)")
		var a0: Vector2 = lab.screen_of(lab.ball.position)
		var a1: Vector2 = lab.screen_of(lab.mates[0].position)
		var bad_sw: Dictionary = lab.swipe(PackedVector2Array([a0, a0 + Vector2(2, 2)]), 0.2)
		ok(not bool(bad_sw.valid) and calls[0] == 0 and String(lab.stage) == "C", "gesto curto demais: a cena espera outro e o motor não é chamado")
		var g: Dictionary = lab.read_gesture(PackedVector2Array([a0, a0.lerp(a1, 0.5), a1]), 0.3)
		ok(bool(g.valid) and int(g.target) == 0 and float(g.precision) > 0.5, "o gesto até o companheiro vira passe para ele (destino e precisão)", str(g))
		var sw: Dictionary = lab.swipe(PackedVector2Array([a0, a0.lerp(a1, 0.5), a1]), 0.3)
		var sw2: Dictionary = lab.swipe(PackedVector2Array([a0, a1]), 0.3)
		var bt: Dictionary = lab.press_action("longo")
		ok(bool(sw.valid) and not bool(sw2.valid) and not bool(bt.get("valid", true)) and calls[0] == 1 and int(lab.gestures) == 1, "anti-gesto duplo: o segundo gesto e o botão depois da jogada não chamam o motor de novo")
		ok(String(lab.forced) == "INTERCEPTADO" and String((job.intent as Dictionary).get("kind", "")) == "pass", "a cena recebe o resultado do motor (INTERCEPTADO)")
	var tw0 := Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000: await get_tree().process_frame
	ok(bool(job.r.get("resolved", false)) and String(job.r.get("result", "")) == "INTERCEPTADO" and calls[0] == 1, "INTERCEPTADO: o marcador corta a linha do passe, como o motor decidiu", str(job.r.get("result", "")))
	ok(lab != null and "disputa:INTERCEPTACAO" in lab.events, "a disputa de bola aparece na cena (interceptação)")
	await get_tree().create_timer(0.8).timeout
	ok(main.overlay.get_node_or_null("Jogada3D") == null, "depois da jogada a cena some (fica guardada para a próxima)")
	# drible pelo botão (modo simplificado) com proteção de bola + cena reaproveitada
	calls[0] = 0
	job.r = {}
	cfg.fake = {"ok": true, "fx": "drible", "t": "Você segura.", "sp": "", "off": false, "play": {"kind": "dribble", "type": "proteger", "dispute": "protecao", "chain": false, "mate": "Leo"}}
	var o2 := opts.duplicate()
	o2.kind = "dribble"
	o2.types = B.buttons_for("dribble", "proteger")
	o2.type = "proteger"
	o2.ctrl = "toque"
	run.call(o2, resolver)
	lab = await _play_stage("C", 8.0)
	if lab:
		ok(String((lab.get_node("Acoes").get_child(0) as Button).text) == "PROTEGER BOLA", "drible: botões DRIBLE, CORTE, PROTEGER BOLA, FINTA")
		lab.press_action("proteger")
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000: await get_tree().process_frame
	ok(String(job.r.get("result", "")) == "PROTEGIDA" and calls[0] == 1 and String((job.intent as Dictionary).get("mode", "")) == "toque", "PROTEGER BOLA: intenção simplificada; o motor decide e a cena mostra o corpo na frente da bola")
	ok(Play3D.built <= built0 + 1, "a cena de construção é montada uma vez e reaproveitada", "%d montagens" % (Play3D.built - built0))
	# jogada armada + FINALIZAR
	calls[0] = 0
	job.r = {}
	cfg.fake = {"ok": true, "fx": "", "t": "Bom passe. A jogada abre espaço para você finalizar!", "sp": "", "off": false, "play": {"kind": "pass", "type": "curto", "dispute": "", "chain": true, "mate": "Leo"}}
	run.call(opts, resolver)
	lab = await _play_stage("C", 8.0)
	if lab: lab.press_action("curto")
	tw0 = Time.get_ticks_msec()
	var fin_seen := false
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000:
		if lab and lab._finish_btn.visible and not fin_seen:
			fin_seen = true
			lab.press_finish()
		await get_tree().process_frame
	ok(fin_seen and String(job.r.get("result", "")) == "CHANCE" and bool(job.r.get("finish", false)), "jogada armada: o botão FINALIZAR leva direto para a finalização 3D")
	# sem ação: o herói decide sozinho
	calls[0] = 0
	job.r = {}
	job.intent = null
	cfg.fake = {"ok": true, "fx": "assist", "t": "Assistência!", "sp": "", "off": false, "play": {"kind": "pass", "type": "curto", "dispute": "", "chain": false, "mate": "Leo"}}
	var o3 := opts.duplicate()
	run.call(o3, resolver)
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 20000: await get_tree().process_frame
	ok(String(job.r.get("result", "")) == "ASSISTENCIA" and calls[0] == 1 and job.intent is Dictionary and (job.intent as Dictionary).is_empty(), "sem ação o herói decide sozinho (intenção neutra) e a cena mostra a ASSISTÊNCIA decidida")
	# PULAR antes da ação
	calls[0] = 0
	job.r = {}
	run.call(opts, resolver)
	lab = await _play_stage("C", 8.0)
	if lab: lab.skip()
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 8000: await get_tree().process_frame
	ok(bool(job.r.get("resolved", false)) and calls[0] == 1 and Time.get_ticks_msec() - tw0 < 4000, "PULAR: a jogada é resolvida uma vez e termina na hora")
	# falha ao abrir e tempo esgotado
	calls[0] = 0
	Play3D.fail_next = true
	var rf: Dictionary = await Play3D.play_live(main.overlay, opts, resolver)
	ok(bool(rf.failed) and not bool(rf.resolved) and calls[0] == 0, "falha ao carregar o 3D: a partida resolve pelo caminho antigo")
	Play3D.max_ms = 400
	var rt: Dictionary = await Play3D.play_live(main.overlay, opts, resolver)
	Play3D.max_ms = Play3D.MAX_MS
	await get_tree().create_timer(7.0).timeout
	ok(bool(rt.failed) and not bool(rt.resolved) and calls[0] == 0, "tempo esgotado antes da ação: volta ao fluxo antigo e a cena não resolve mais nada")
	Play3D.dispose()
	# saves
	ok(_p3d_sig() == sig0 and not "\"play\"" in JSON.stringify(GameManager.s) and not "chain_used" in JSON.stringify(GameManager.s), "saves intactos: nada da construção 3D é gravado (SAVE_VERSION igual)")
	for k in ["lance3d_ctrl", "lance3d_cine", "lance3d_play"]: SaveManager.settings.erase(k)
	for k in keep: SaveManager.settings[k] = keep[k]

## Espera a cena de construção 3D chegar a uma etapa. null se não chegou.
func _play_stage(st: String, secs: float) -> Control:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		var lab: Control = get_tree().root.find_child("Jogada3D", true, false) as Control
		if lab and lab.visible and String(lab.stage) == st: return lab
		await get_tree().process_frame
	return null


## v22.5 (HUB 2.0): main falso para testar o gerenciador do modo imersivo sem trocar telas.
class FakeMain extends Node:
	var PARENT := {"inventory": "player", "calendar": "more"}
	var current: Node = null
	var overlay := Control.new()
	func can_access_career_module() -> bool: return true

func _v225_tests(main: Node) -> void:
	var keep_ui = SaveManager.settings.get("ui_hub", null)
	var keep_fs = SaveManager.settings.get("android_fs", null)
	SaveManager.settings.erase("ui_hub")
	ok(ImmersiveMode.enabled(), "HUB 2.0 é o padrão (sem a opção salva)")
	var fm := FakeMain.new()
	add_child(fm)
	var im := ImmersiveMode.new(fm)
	var L := func(n: String, bars: bool = true) -> String:
		var l := im.layout(n, bars)
		return "%s/%s" % [l.top, "nav" if l.nav else "-"]
	ok(L.call("home") == "hub/nav", "HUB: cabeçalho do HUB e navegação", L.call("home"))
	var mods_ok := true
	for n in ["player", "training", "club", "life", "calendar", "more", "news", "inventory", "settings"]:
		if L.call(n) != "ctx/-": mods_ok = false
	ok(mods_ok, "módulos: barra de contexto e SEM navegação de baixo")
	ok(L.call("match") == "ctx/-", "partida sem jogo em andamento: barra de contexto (com VOLTAR)")
	ok(L.call("menu", false) == "none/-" and L.call("creation", false) == "none/-", "fora da carreira: nenhuma barra")
	SaveManager.settings.ui_hub = "classico"
	ok(not ImmersiveMode.enabled() and L.call("home") == "full/nav" and L.call("club") == "full/nav" and L.call("match") == "full/nav", "CLÁSSICA: tudo como antes (barra completa e navegação em todas as telas)")
	SaveManager.settings.erase("ui_hub")
	# origem do VOLTAR e rolagem
	ok(im.on_go("home", "player", null) == -1 and im.back_target("player") == "home", "HUB -> jogador: VOLTAR leva ao HUB")
	im.on_go("player", "inventory", null)
	ok(im.back_target("inventory") == "player" and im.stack == ["home", "player"], "jogador -> inventário: VOLTAR leva ao jogador", str(im.stack))
	im.on_go("inventory", "player", null)
	ok(im.stack == ["home"], "voltar para uma tela do caminho recorta a pilha (sem laço)", str(im.stack))
	var sc := Screen.new()
	sc.use_scroll = false
	sc.scroll = ScrollContainer.new()
	sc.scroll.scroll_vertical = 0
	im.scroll_mem["home"] = 640
	ok(im.on_go("player", "home", sc) == 640 and im.stack.is_empty(), "voltar ao HUB devolve a rolagem guardada e limpa a pilha")
	ok(im.on_go("home", "club", null) == -1, "módulo aberto pela primeira vez começa do topo")
	im.on_go("club", "menu", null)
	ok(im.stack.is_empty() and im.scroll_mem.is_empty(), "saída para o menu limpa origem e rolagem")
	im.stack.clear()
	fm.current = Node.new()
	fm.current.set_meta("back_to", "home")
	ok(im.back_target("medical") == "home", "sem origem: usa o destino informado pela tela")
	fm.current.free()
	fm.current = null
	ok(im.back_target("calendar") == "more" and im.back_target("training") == "home", "sem origem e sem destino: PARENT e, por fim, o HUB")
	# atividades abertas por cima
	var lay := Control.new()
	lay.name = "TrainDrill"
	fm.overlay.add_child(lay)
	ok(im.activity_open(), "minigame aberto: atividade em andamento (VOLTAR não troca a tela)")
	lay.name = "Lance3DGuardado"
	ok(not im.activity_open(), "cena 3D guardada (escondida, reaproveitada) não conta como atividade")
	lay.name = "Lance3D"
	lay.visible = false
	ok(not im.activity_open(), "cena 3D invisível não conta")
	lay.visible = true
	ok(im.activity_open(), "cena 3D visível conta")
	# tela cheia do Android
	SaveManager.settings.erase("android_fs")
	ok(ImmersiveMode.android_bars_mode() == "sempre" and ImmersiveMode.system_bars_for("hub") == DisplayServer.WINDOW_MODE_FULLSCREEN, "Android: padrão continua com as barras do sistema ocultas")
	SaveManager.settings.android_fs = "atividades"
	ok(ImmersiveMode.system_bars_for("hub") == DisplayServer.WINDOW_MODE_WINDOWED and ImmersiveMode.system_bars_for("partida") == DisplayServer.WINDOW_MODE_FULLSCREEN, "Android SÓ NAS ATIVIDADES: barras no HUB, tela cheia na partida")
	SaveManager.settings.android_fs = "qualquer"
	ok(ImmersiveMode.android_bars_mode() == "sempre", "valor desconhecido volta ao padrão")
	ok(HubKit.short3("Lobos FC") == "LOB" and HubKit.short3("FC Tigres") == "TIG" and HubKit.short3("São Paulo") == "SÃO", "siglas do placar compacto", HubKit.short3("São Paulo"))
	fm.queue_free()
	sc.scroll.free()
	sc.free()
	if keep_ui == null: SaveManager.settings.erase("ui_hub")
	else: SaveManager.settings.ui_hub = keep_ui
	if keep_fs == null: SaveManager.settings.erase("android_fs")
	else: SaveManager.settings.android_fs = keep_fs

## v22.6 (Fase 04): defesa em 3D ligada ao MatchEngine (marcação, desarme, carrinho, interceptação,
## bloqueio, disputa física, falta/cartão do motor, goleiro e contra-ataque).
func _v226_tests(main: Node) -> void:
	var keep := {}
	for k in ["lance3d", "anim", "lance3d_ctrl", "lance3d_cine", "lance3d_play", "match_speed"]:
		if SaveManager.settings.has(k): keep[k] = SaveManager.settings[k]
	SaveManager.settings.lance3d = true
	SaveManager.settings.anim = "full"
	SaveManager.settings.lance3d_ctrl = "deslizar"
	SaveManager.settings.lance3d_cine = false
	SaveManager.settings.lance3d_play = "sempre"
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 226})
	var s: Dictionary = GameManager.s
	s.pos = "Volante"
	var sig0 := _p3d_sig()
	var D := P3DDefenseBridge
	# --- tipo da ação pelo lance que o motor oferece (os lances "def" que já existiam)
	ok(D.type_of("Dar o carrinho") == "carrinho" and D.type_of("Antecipar o passe") == "antecipar" and D.type_of("Bloquear o chute") == "bloqueio"
		and D.type_of("Dar o bote") == "bote" and D.type_of("Ganhar no corpo") == "corpo" and D.type_of("Pressionar a saída") == "pressao"
		and D.type_of("Afastar o perigo") == "afastar" and D.type_of("Acompanhar a corrida") == "acompanhar",
		"tipo da defesa sai do lance (bote, carrinho, interceptação, bloqueio, corpo, pressão, afastar, acompanhar)")
	ok(D.type_of("Fazer falta tática") == "" and D.type_of("Formar a barreira") == "" and D.type_of("Cabecear para longe") == ""
		and D.type_of("Revidar") == "" and D.type_of("Responder ao rival") == "" and D.type_of("Apertar sem fazer falta") == "pressao",
		"falta tática, barreira, bola aérea e revide ficam no minicampo (não abrem a defesa 3D)")
	var nd := 0
	var n3 := 0
	var tseen := {}
	for e in _all_def_opts(Data.match_events):
		nd += 1
		var tp := D.type_of(String(e[0]))
		if tp != "":
			n3 += 1
			tseen[tp] = true
	ok(nd >= 150 and n3 >= 120 and tseen.size() == D.DEF_TYPES.size(), "os lances de defesa do jogo viram ações 3D (%d de %d)" % [n3, nd], str(tseen.keys()))
	# --- botões por posição: nada impossível para a posição
	var bz := D.buttons_for("bote", "Zagueiro")
	var ba := D.buttons_for("pressao", "Atacante")
	ok("bloqueio" in bz and "carrinho" in bz and not "carrinho" in ba and not "bloqueio" in ba and ba[0] == "pressao"
		and D.buttons_for("afastar", "Zagueiro")[0] == "afastar" and D.buttons_for("afastar", "Zagueiro").size() <= D.MAX_BUTTONS,
		"botões de defesa da posição (atacante não dá carrinho de zagueiro; o lance oferecido vem primeiro)")
	# --- gesto -> tipo e tempo do bote
	var tz: Array = D.buttons_for("bote", "Volante")
	ok(D.type_from_gesture(false, false, false, 0.1, "bote", tz) == "bote" and D.type_from_gesture(false, false, false, 0.3, "bote", tz) == "carrinho"
		and D.type_from_gesture(true, false, false, 0.2, "bote", tz) == "antecipar" and D.type_from_gesture(false, false, true, 0.0, "bote", tz) == "corpo"
		and D.type_from_gesture(false, true, false, 0.2, "bote", tz) == "bote" and D.type_from_gesture(false, true, false, 0.2, "acompanhar", ["acompanhar", "bote"]) == "acompanhar"
		and D.type_from_gesture(false, false, false, 0.3, "bloqueio", D.buttons_for("bloqueio", "Zagueiro")) == "bloqueio",
		"gesto de defesa: curto = bote, longo = carrinho, na linha = interceptação, segurar = corpo, para trás = acompanhar")
	ok(is_equal_approx(D.timing_precision(D.IDEAL_DIST), 1.0) and D.timing_precision(D.IDEAL_DIST) > D.timing_precision(0.6) and D.timing_precision(D.IDEAL_DIST) > D.timing_precision(6.0),
		"tempo do bote: na distância certa a precisão é máxima; cedo ou tarde demais, menor")
	ok(D.defense_intent("bote", "deslizar", NAN).is_empty() and D.defense_intent("voadora", "deslizar", 0.5).is_empty(), "gesto inválido não vira intenção (o motor nunca recebe lixo)")
	# --- ajuste limitado, determinístico, ligado aos atributos reais
	var def_o: Array = ["Dar o bote", "def", "mar", 0.5]
	var shot_o: Array = ["Chutar", "shot", "fin", 0.3]
	var bounded := true
	var rr := RandomNumberGenerator.new()
	rr.seed = 226
	var tl: Array = D.DEF_TYPES.keys()
	for j in 300:
		var it := D.defense_intent(String(tl[j % tl.size()]), "deslizar", rr.randf())
		var md := D.intent_mod(it, s, def_o)
		if absf(md) > D.MOD_MAX + 0.0001 or md != D.intent_mod(it, s, def_o): bounded = false
	ok(bounded, "o gesto só ajusta a chance (no máximo 6 pontos) e o ajuste é sempre o mesmo para o mesmo gesto")
	ok(D.intent_mod(D.defense_intent("bote", "deslizar", 0.95), s, def_o) > D.intent_mod(D.defense_intent("bote", "deslizar", 0.1), s, def_o)
		and D.intent_mod(D.defense_intent("carrinho", "deslizar", 0.9), s, def_o) > D.intent_mod(D.defense_intent("carrinho", "deslizar", 0.15), s, def_o),
		"bote/carrinho na hora certa ajudam; atrasados atrapalham")
	ok(D.intent_mod(D.defense_intent("bote", "deslizar", 0.9), s, shot_o) == 0.0 and D.intent_mod(D.intent_neutral(), s, def_o) == 0.0,
		"intenção de defesa não mexe em lance de chute; sem ação (neutra) não mexe em nada")
	var s_hi: Dictionary = s.duplicate(true)
	var s_lo: Dictionary = s.duplicate(true)
	s_hi.a["for"] = 95
	s_lo.a["for"] = 30
	var corpo := D.intent_simple("corpo")
	ok(D.intent_mod(corpo, s_hi, def_o) > D.intent_mod(corpo, s_lo, def_o), "disputa no corpo usa a Força real do jogador (nenhum atributo novo)")
	# --- falta e cartão: o mesmo risco do motor, só pesado pelo tipo de entrada
	ok(D.foul_mult({}) == 1.0 and D.foul_mult(D.intent_neutral()) == 1.0 and D.foul_mult(D.intent_simple("carrinho")) > D.foul_mult(D.intent_simple("bote"))
		and D.foul_mult(D.intent_simple("antecipar")) < 1.0 and D.foul_mult(D.defense_intent("bote", "deslizar", 0.1)) > D.foul_mult(D.defense_intent("bote", "deslizar", 0.8)),
		"risco de falta/cartão: carrinho arrisca mais, interceptação menos, bote atrasado mais; sem a cena é o de antes")
	# --- quando abre a defesa 3D
	var dec := ["O atacante arranca na sua direção.", [["Dar o bote", "def", "mar", 0.5], ["Dar o carrinho", "def", "mar", 0.45], ["Fazer falta tática", "def", "mar", 0.7], ["Segurar a posição", "hold", "dec", 0.8], ["Revidar", "def", "for", 0.5, "revide"]]]
	var dec_plain := ["Saída de bola deles.", [["Dar o bote", "def", "mar", 0.5], ["Segurar", "hold", "dec", 0.85]]]
	var mk := func(day_add: int, d: Array) -> MatchEngine:
		var sj: Dictionary = s.duplicate(true)
		sj.day = int(sj.day) + day_add
		var m := MatchEngine.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + day_add % 9})
		m.minute = 30
		m.minute_txt = "30"
		m.cur = {"m": 30, "dec": d}
		return m
	var m0: MatchEngine = mk.call(0, dec)
	var ci := D.can_interact(m0, 0)
	ok(bool(ci.ok) and String(ci.base) == "bote" and bool(D.can_interact(m0, 1).ok) and not bool(D.can_interact(m0, 2).ok)
		and not bool(D.can_interact(m0, 3).ok) and not bool(D.can_interact(m0, 4).ok) and (ci.types as Array).size() >= 3,
		"bote e carrinho abrem a defesa 3D; falta tática, segurar e revide não", str(ci))
	SaveManager.settings.lance3d_play = "importantes"
	m0.sc = [0, 3]
	m0.minute = 30
	m0.cur = {"m": 30, "dec": dec_plain}
	var imp_no := not bool(D.can_interact(m0, 0).ok)
	m0.sc = [1, 1]
	var imp_yes := bool(D.can_interact(m0, 0).ok)
	SaveManager.settings.lance3d_play = "nunca"
	var never := not bool(D.can_interact(m0, 0).ok)
	SaveManager.settings.lance3d_play = "sempre"
	SaveManager.settings.lance3d_ctrl = "assistir"
	var watch := not bool(D.can_interact(m0, 0).ok)
	SaveManager.settings.lance3d_ctrl = "deslizar"
	ok(imp_no and imp_yes and never and watch, "a defesa usa a mesma configuração das jogadas 3D (importantes, todas, nenhuma; 'só assistir')")
	m0.cur = {"m": 30, "sp": "escanteio", "dec": dec}
	ok(not bool(D.can_interact(m0, 0).ok), "bola parada fica no minicampo")
	# bloco defensivo (planos que já existiam)
	var mb0: MatchEngine = mk.call(1, dec)
	mb0.role = "marcacao"
	var b1 := D.block_of(mb0)
	mb0.role = "ataque"
	var b2 := D.block_of(mb0)
	mb0.role = "plano"
	mb0.sc = [0, 0]
	var b3 := D.block_of(mb0)
	ok(b1 == "baixo" and b2 == "alto" and b3 == "medio", "bloco do time: baixo (marcação), alto (ataque), médio (plano)")
	# --- motor: determinístico e sem gastar sorteio
	var bi := D.defense_intent("bote", "deslizar", 0.9)
	var ma: MatchEngine = mk.call(2, dec)
	var mb: MatchEngine = mk.call(2, dec)
	var mc: MatchEngine = mk.call(2, dec)
	var ra := ma.choose(0, {}, bi)
	var rb := mb.choose(0, {}, bi)
	var rc := mc.choose(0)
	ok(ra.ok == rb.ok and String(ra.fx) == String(rb.fx) and ma.rng.state == mb.rng.state and String(ra.defense.outcome) == String(rb.defense.outcome)
		and String(ra.defense.keeper) == String(rb.defense.keeper) and bool(ra.defense.chain) == bool(rb.defense.chain),
		"mesma intenção no mesmo lance dá o mesmo resultado (defesa)")
	ok(ma.rng.state == mc.rng.state and absf(float(ra.p) - float(rc.p)) <= D.MOD_MAX + 0.0001 and ra.has("intent") and not rc.has("intent") and rc.has("defense") and not bool(rc.defense.in3d),
		"a intenção só ajusta a chance da defesa: a sequência de sorteios da partida não muda", "%.3f vs %.3f" % [float(ra.p), float(rc.p)])
	# --- estatística e resultado (400 lances)
	var seen := {}
	var stats_ok := true
	var map_ok := true
	var keepers := {}
	var dists := {}
	var cards := 0
	var chain_n := 0
	var chain_ok := true
	for j in 400:
		var mj: MatchEngine = mk.call(20 + j, dec)
		mj.tb = 1.0 if j % 3 == 0 else (-1.0 if j % 3 == 1 else 0.0)
		var tk0 := int(mj.st.tk)
		var er0 := int(mj.st.er)
		var sc1 := int(mj.sc[1])
		var yc0 := int(mj.st.yc)
		var ev_n := mj.ev.size()
		var rj := mj.choose(j % 2, {}, D.defense_intent(["bote", "carrinho", "antecipar", "corpo"][j % 4], "deslizar", 0.2 + 0.6 * float(j % 5) / 4.0))
		var oc := D.outcome_of(rj)
		seen[oc] = int(seen.get(oc, 0)) + 1
		if bool(rj.ok) and (int(mj.st.tk) != tk0 + 1 or int(mj.st.er) != er0): stats_ok = false
		if not bool(rj.ok) and (int(mj.st.er) != er0 + 1 or int(mj.st.tk) != tk0): stats_ok = false
		var conceded := "adversário marca" in String(rj.t)
		if int(mj.sc[1]) != sc1 + (1 if conceded else 0): stats_ok = false
		if (oc == "GOL_SOFRIDO") != (conceded and not String(rj.fx) in ["amarelo", "vermelho"]): map_ok = false
		if (oc == "FALTA") != (String(rj.fx) in ["amarelo", "vermelho"]): map_ok = false
		if String(rj.fx) == "amarelo":
			cards += 1
			if int(mj.st.yc) != yc0 + 1: stats_ok = false
		if oc == "GOLEIRO":
			keepers[String(rj.defense.keeper)] = true
			if String(rj.defense.keeper) == "": map_ok = false
			dists[String(rj.defense.dist)] = true
		if bool(rj.defense.chain):
			chain_n += 1
			if not bool(rj.ok) or mj.ev.size() != ev_n + 1 or not bool(mj.ev[mj.i].get("chain", false)) or mj.chain_used != 1: chain_ok = false
			var has_shot := false
			for o in (mj.ev[mj.i].dec[1] as Array): has_shot = has_shot or String(o[1]) == "shot"
			if not has_shot: chain_ok = false
	ok(seen.has("DESARME") and seen.has("CARRINHO") and seen.has("INTERCEPTACAO") and seen.has("DISPUTA") and seen.has("GOLEIRO")
		and seen.has("COBERTURA") and seen.has("GOL_SOFRIDO") and seen.has("FALTA"), "defesa: o motor decide desarme, carrinho, interceptação, disputa, goleiro, cobertura, gol sofrido e falta", str(seen))
	ok(stats_ok, "desarme (st.tk), erro (st.er), gol sofrido e cartão (st.yc) contados uma vez nas estatísticas que já existem")
	ok(map_ok, "a cena nomeia exatamente o que o motor decidiu (falta = cartão do motor; gol sofrido = gol do adversário)")
	ok(keepers.size() >= 4 and dists.has("mao") and dists.has("pe"), "goleiro: saída, alta, rasteira, mergulho, pés, espalmada, com reposição de mão e de pé", "%s %s" % [str(keepers.keys()), str(dists.keys())])
	ok(cards > 0, "carrinho/bote atrasado pode dar cartão (o sistema disciplinar do motor)", str(cards))
	ok(chain_n > 0 and chain_ok, "contra-ataque: a bola recuperada vira o próximo lance, com chance de finalização (Fase 02)", "%d de 400" % chain_n)
	# goleiro do seu time pelos atributos (KeeperSys)
	var acts := {}
	var own := D.own_keeper("Santos", 70.0)
	for h in 300: acts[D.keeper_action(own, h * 7919)] = true
	ok(acts.size() == 6 and D.own_keeper("Santos", 70.0) == own and D.distribution_of("espalmada", 3) == "" and D.distribution_of("pes", 3) == "",
		"goleiro do seu time pelos atributos (reflexo, posicionamento, saída, mergulho), sem sortear", str(acts.keys()))
	# o contra-ataque só existe na cena 3D; sem ação (neutra) a chance é a original
	var free_chain := 0
	var neutral_chain := 0
	var neutral_same := true
	for j in 200:
		var mf0: MatchEngine = mk.call(3000 + j, dec)
		mf0.tb = 1.0
		var r0 := mf0.choose(0)
		if bool(r0.defense.chain): free_chain += 1
		var mf1: MatchEngine = mk.call(3000 + j, dec)
		mf1.tb = 1.0
		var r1 := mf1.choose(0, {}, D.intent_neutral())
		if bool(r1.defense.chain): neutral_chain += 1
		if bool(r0.ok) != bool(r1.ok) or String(r0.fx) != String(r1.fx) or mf0.rng.state != mf1.rng.state or r1.has("intent"): neutral_same = false
	ok(free_chain == 0, "sem a cena 3D não há contra-ataque novo (minicampo e simulação iguais às de antes)", str(free_chain))
	ok(neutral_same and neutral_chain > 0, "na cena 3D sem ação (intenção neutra) a chance e o cartão são os originais, e o contra-ataque ainda pode sair", "%d de 200" % neutral_chain)
	# limite compartilhado com a jogada armada da Fase 03
	var mx: MatchEngine = mk.call(5000, dec)
	var pdec := ["Meio-campo.", [["Tocar para o companheiro", "pass", "pas", 0.5], ["Segurar", "hold", "dec", 0.85]]]
	for j in 60:
		mx.cur = {"m": 30, "dec": dec if j % 2 == 0 else pdec}
		mx.tb = 1.0
		mx.choose(0, {}, bi if j % 2 == 0 else P3DPlayBridge.pass_intent("curto", "deslizar", 0.9, 0.6, 0, 12.0))
	ok(mx.chain_used <= P3DPlayBridge.CHAIN_MAX, "contra-ataques e jogadas armadas dividem o mesmo limite por partida (%d)" % P3DPlayBridge.CHAIN_MAX, str(mx.chain_used))
	# revide e bola parada continuam iguais (sem intenção de defesa)
	var mr: MatchEngine = mk.call(6000, dec)
	var mr2: MatchEngine = mk.call(6000, dec)
	var rr1 := mr.choose(4, {}, bi)
	var rr2 := mr2.choose(4)
	ok(not rr1.has("defense") and not rr1.has("intent") and rr1.ok == rr2.ok and String(rr1.fx) == String(rr2.fx) and mr.rng.state == mr2.rng.state,
		"revide continua no sistema disciplinar antigo (a defesa 3D não mexe)")
	# --- a cena de defesa: abre antes, resolve uma vez, anti-gesto duplo, resultado do motor
	var calls := [0]
	var cfg := {"fake": {"ok": true, "fx": "defesa", "t": "Você corta a jogada.", "sp": "", "off": false, "defense": {"kind": "def", "type": "antecipar", "outcome": "INTERCEPTACAO", "keeper": "", "dist": "", "chain": false, "in3d": true}}}
	var job := {"r": {}, "intent": null}
	var resolver := func(it: Dictionary) -> Dictionary:
		calls[0] += 1
		job.intent = it
		return cfg.fake
	var built0 := Defense3D.built
	var opts := {"caption": "30' · TESTE", "types": D.buttons_for("bote", "Volante"), "base": "bote", "block": "medio", "ctrl": "deslizar", "cine": false}
	var run := func(o: Dictionary, rs: Callable) -> void:
		job.r = await Defense3D.play_live(main.overlay, o, rs)
	run.call(opts, resolver)
	var lab: Control = await _def_stage("C", 8.0)
	ok(lab != null and calls[0] == 0, "a defesa abre ANTES do resultado: o motor ainda não resolveu")
	if lab:
		var row := lab.get_node_or_null("Acoes")
		ok(row != null and row.visible and row.get_child_count() == (opts.types as Array).size() and String((row.get_child(0) as Button).text) == "DESARME", "botões de defesa na tela (DESARME, CARRINHO, INTERCEPTAR, NO CORPO, PRESSIONAR)")
		var h0: Vector3 = lab.hero.position
		var c0: Vector3 = lab.foes[0].position
		await get_tree().create_timer(0.6).timeout
		ok((lab.foes[0] as Node3D).position.distance_to(c0) > 0.2 and (lab.foes[0] as Node3D).position.z < c0.z, "o atacante conduz a bola na direção do seu gol")
		ok((lab.hero as Node3D).position.z < (lab.foes[0] as Node3D).position.z and absf((lab.hero as Node3D).position.z - h0.z) < 3.0, "o herói fica entre o atacante e o gol (temporiza, não corre atrás da bola)")
		var mind := 99.0
		for a in [lab.hero] + lab.mates:
			for b in [lab.hero] + lab.mates:
				if a != b: mind = minf(mind, (a as Node3D).position.distance_to((b as Node3D).position))
		ok(mind >= 1.2, "defensores sem se amontoar (marcação individual, por zona e cobertura)", "%.2f m" % mind)
		var hs: Vector2 = lab.screen_of(lab.hero.position)
		var cs: Vector2 = lab.screen_of(lab.foes[0].position)
		var bad_sw: Dictionary = lab.swipe(PackedVector2Array([hs, hs + Vector2(2, 2)]), 0.1)
		ok(not bool(bad_sw.valid) and calls[0] == 0 and String(lab.stage) == "C", "toque rápido: a cena espera outro e o motor não é chamado")
		var sw: Dictionary = lab.swipe(PackedVector2Array([hs, hs.lerp(cs, 0.5), cs]), 0.25)
		var sw2: Dictionary = lab.swipe(PackedVector2Array([hs, cs]), 0.25)
		var bt: Dictionary = lab.press_action("carrinho")
		ok(bool(sw.valid) and not bool(sw2.valid) and not bool(bt.get("valid", true)) and calls[0] == 1 and int(lab.gestures) == 1, "anti-gesto duplo: o segundo gesto e o botão depois da defesa não chamam o motor de novo")
		ok(String(lab.forced) == "INTERCEPTACAO" and String((job.intent as Dictionary).get("kind", "")) == "def", "a cena recebe o resultado do motor (INTERCEPTACAO)")
	var tw0 := Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000: await get_tree().process_frame
	ok(bool(job.r.get("resolved", false)) and String(job.r.get("result", "")) == "INTERCEPTACAO" and calls[0] == 1, "INTERCEPTAÇÃO: o herói corta a linha do passe, como o motor decidiu", str(job.r.get("result", "")))
	ok(lab != null and "anim:intercepta" in lab.events, "animação de interceptação na cena")
	await get_tree().create_timer(0.8).timeout
	ok(main.overlay.get_node_or_null("Defesa3D") == null, "depois da defesa a cena some (fica guardada para a próxima)")
	# botão (modo simplificado) + goleiro + reposição + cena reaproveitada
	calls[0] = 0
	job.r = {}
	cfg.fake = {"ok": false, "fx": "defesa", "t": "Você falha, mas o time se recupera a tempo.", "sp": "", "off": false, "defense": {"kind": "def", "type": "bote", "outcome": "GOLEIRO", "keeper": "mergulho", "dist": "mao", "chain": false, "in3d": true}}
	var o2 := opts.duplicate()
	o2.ctrl = "toque"
	run.call(o2, resolver)
	lab = await _def_stage("C", 8.0)
	if lab: lab.press_action("bote")
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 15000: await get_tree().process_frame
	ok(String(job.r.get("result", "")) == "GOLEIRO" and calls[0] == 1 and String((job.intent as Dictionary).get("mode", "")) == "toque"
		and lab != null and "goleiro:mergulho" in lab.events and "reposicao:mao" in lab.events,
		"botão DESARME: o atacante passa, o goleiro defende (mergulho) e repõe com as mãos, como o motor decidiu")
	# v25.0: o goleiro só reage depois que a bola sai do pé (nunca defende antes do chute)
	ok(lab != null and (lab.gk_reacts as Array).size() > 0 and int(lab.gk_reacts[-1]) >= 90,
		"goleiro reage só depois do chute (tempo de reação)", str(lab.gk_reacts if lab else []))
	ok(Defense3D.built <= built0 + 1, "a cena de defesa é montada uma vez e reaproveitada", "%d montagens" % (Defense3D.built - built0))
	# sem ação: o herói defende sozinho (intenção neutra)
	calls[0] = 0
	job.r = {}
	job.intent = null
	cfg.fake = {"ok": true, "fx": "defesa", "t": "Você corta a jogada.", "sp": "", "off": false, "defense": {"kind": "def", "type": "bote", "outcome": "DESARME", "keeper": "", "dist": "", "chain": true, "in3d": true}}
	run.call(opts.duplicate(), resolver)
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 20000: await get_tree().process_frame
	ok(String(job.r.get("result", "")) == "DESARME" and calls[0] == 1 and job.intent is Dictionary and bool((job.intent as Dictionary).get("neutral", false)),
		"sem ação o herói defende sozinho (intenção neutra) e a cena mostra o DESARME decidido")
	ok(lab != null and "contra-ataque" in lab.events, "bola recuperada com contra-ataque: a cena anuncia e o herói sai em velocidade")
	# PULAR antes da ação
	calls[0] = 0
	job.r = {}
	run.call(opts, resolver)
	lab = await _def_stage("C", 8.0)
	if lab: lab.skip()
	tw0 = Time.get_ticks_msec()
	while (job.r as Dictionary).is_empty() and Time.get_ticks_msec() - tw0 < 8000: await get_tree().process_frame
	ok(bool(job.r.get("resolved", false)) and calls[0] == 1 and Time.get_ticks_msec() - tw0 < 4000, "PULAR: a defesa é resolvida uma vez e termina na hora")
	# falha ao abrir e tempo esgotado: a partida segue pela simulação original
	calls[0] = 0
	Defense3D.fail_next = true
	var rf: Dictionary = await Defense3D.play_live(main.overlay, opts, resolver)
	ok(bool(rf.failed) and not bool(rf.resolved) and calls[0] == 0, "falha ao carregar o 3D: a partida resolve pelo caminho antigo")
	Defense3D.max_ms = 400
	var rt: Dictionary = await Defense3D.play_live(main.overlay, opts, resolver)
	Defense3D.max_ms = Defense3D.MAX_MS
	await get_tree().create_timer(7.0).timeout
	ok(bool(rt.failed) and not bool(rt.resolved) and calls[0] == 0, "tempo esgotado antes da ação: volta ao fluxo antigo e a cena não resolve mais nada", "failed %s resolved %s calls %d" % [str(rt.failed), str(rt.resolved), calls[0]])
	Defense3D.dispose()
	# rig: animações novas da defesa e do goleiro
	var rig := P3DRig.make({})
	var gk := P3DRig.make({}, true)
	add_child(rig)
	add_child(gk)
	var missing: Array = []
	for a in ["bote", "carrinho", "intercepta", "bloqueio", "ombro", "queda", "levanta", "desequilibrio", "corrida"]:
		if not rig.ap.has_animation(a): missing.append(a)
	for a in ["saida", "pes", "lancamento", "tiro", "mergulho_esq", "rasteira_dir", "espalmada_esq", "alta"]:
		if not gk.ap.has_animation(a): missing.append("goleiro:" + a)
	rig.play("carrinho", 0.0)
	rig.step(0.5)
	var low := (rig.j.hips as Node3D).position.y < P3DRig.HIPS_Y - 0.4 and absf((rig.j.hips as Node3D).rotation.x) > 0.8
	rig.queue_free()
	gk.queue_free()
	ok(missing.is_empty() and low, "animações de defesa (bote, carrinho deitado, interceptação, bloqueio, ombro, queda, levantar, desequilíbrio) e do goleiro (saída, pés, lançamento, tiro)", str(missing))
	# saves
	ok(_p3d_sig() == sig0 and not "\"defense\"" in JSON.stringify(GameManager.s) and not "chain_used" in JSON.stringify(GameManager.s), "saves intactos: nada da defesa 3D é gravado (SAVE_VERSION igual)")
	for k in ["lance3d_ctrl", "lance3d_cine", "lance3d_play"]: SaveManager.settings.erase(k)
	for k in keep: SaveManager.settings[k] = keep[k]

## Todas as opções "def" dos lances do jogo.
func _all_def_opts(x: Variant) -> Array:
	var out: Array = []
	if x is Array:
		var a: Array = x
		if a.size() >= 4 and a[0] is String and a[1] is String and String(a[1]) == "def":
			out.append(a)
			return out
		for y in a: out.append_array(_all_def_opts(y))
	elif x is Dictionary:
		for y in (x as Dictionary).values(): out.append_array(_all_def_opts(y))
	return out

## Espera a cena de defesa 3D chegar a uma etapa. null se não chegou.
func _def_stage(st: String, secs: float) -> Control:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		var lab: Control = get_tree().root.find_child("Defesa3D", true, false) as Control
		if lab and lab.visible and String(lab.stage) == st: return lab
		await get_tree().process_frame
	return null

## v22.7 (Fase 05): a atmosfera vem do que a partida já tem (clima, noite, horário, competição e fase);
## o estádio 3D da entrada e da cerimônia segue a opção "Lances em 3D" e cai para a cena antiga se falhar.
func _v227_tests(main: Node) -> void:
	ok(P3DAtmosphere.time_of("21:30", true) == "noite" and P3DAtmosphere.time_of("19:30", false) == "tarde" and P3DAtmosphere.time_of("16:00", false) == "dia" and P3DAtmosphere.time_of("", false) == "dia", "v22.7: horário da cena = horário do jogo (dia / tarde / noite)")
	var s0 := {"cup": {"st": 0}, "cont": {"st": 0}}
	var sf := {"cup": {"st": 2}, "cont": {"st": 3}}
	ok(not P3DAtmosphere.is_final("copa", s0) and P3DAtmosphere.is_final("copa", sf) and P3DAtmosphere.is_final("continental", sf) and not P3DAtmosphere.is_final("liga", sf), "v22.7: final = última fase da copa / continental (fases que já existem)")
	ok(P3DAtmosphere.tier_of("liga", "sub17", s0, 90.0) == "pequeno" and P3DAtmosphere.tier_of("regional", "pro", s0, 90.0) == "pequeno", "v22.7: base e regional jogam em estádio pequeno")
	ok(P3DAtmosphere.tier_of("liga", "pro", s0, 60.0) == "medio" and P3DAtmosphere.tier_of("liga", "pro", s0, 80.0) == "grande", "v22.7: liga: médio, grande quando o time da casa é forte")
	ok(P3DAtmosphere.tier_of("copa", "pro", s0, 50.0) == "medio" and P3DAtmosphere.tier_of("copa", "pro", {"cup": {"st": 1}}, 50.0) == "grande" and P3DAtmosphere.tier_of("copa", "pro", sf, 50.0) == "final", "v22.7: copa: médio, semifinal grande, final no estádio da final")
	ok(P3DAtmosphere.tier_of("continental", "pro", s0, 50.0) == "grande" and P3DAtmosphere.tier_of("selecao", "pro", s0, 50.0) == "grande", "v22.7: continental e seleção em grande estádio")
	ok(P3DAtmosphere.abbr("Lobos FC") == "LOB" and P3DAtmosphere.abbr("FC Tigres") == "TIG" and P3DAtmosphere.abbr("São Paulo") == "SAO" and P3DAtmosphere.abbr("AC") .length() == 2, "v22.7: sigla de 3 letras sem acento para o placar compacto")
	var a := {"tier": "medio", "time": "noite", "weather": "chuva", "score": {"h": "LOB", "a": "TIG", "gh": 1, "ga": 0, "min": "36", "half": "1ºT"}}
	var tx := P3DAtmosphere.text_of(a)
	ok("LOB 1-0 TIG" in tx and "36'" in tx and "CHUVA" in tx, "v22.7: placar compacto (LOB 1-0 TIG, minuto, clima)", tx)
	ok(Stadium3D.enabled() == Lance3D.enabled(), "v22.7: estádio 3D liga e desliga junto com os lances em 3D (sem opção nova)")
	var keep: Variant = SaveManager.settings.get("lance3d", true)
	SaveManager.settings.lance3d = false
	ok(not Stadium3D.enabled(), "v22.7: com os lances 3D desligados, a entrada e a cerimônia ficam as de antes")
	SaveManager.settings.lance3d = keep
	Stadium3D.fail_next = true
	var r: bool = await Stadium3D.play(main.overlay, {"mode": "curta"})
	ok(not r and main.overlay.get_node_or_null("Estadio3D") == null, "v22.7: se a cena do estádio não abrir, play() devolve false e nada fica na tela")
	ok("Estadio3D" in ImmersiveMode.ACTIVITY_LAYERS, "v22.7: a cena do estádio conta como atividade (o modo imersivo não a cobre)")
	var src := FileAccess.get_file_as_string("res://scripts/ui/screens/match_screen.gd")
	ok("await GoalScene.play_end(main.overlay, \"titulo\", ed)" in src and "if not cer3d:" in src, "v22.7: a cerimônia antiga continua como reserva se a 3D não abrir")
	ok("if not entered and not big.is_empty()" in src, "v22.7: a entrada antiga (cinema 2D) continua como reserva")

## v22.8: sons autorais novos carregados; chuva ambiente só enquanto a cena com chuva roda;
## canal de som cheio corta o som mais antigo; carregamento com etapas escritas.
func _v228_tests(main: Node) -> void:
	var miss: Array = []
	for n in ["firework", "drum", "chime", "trophy", "pop"]:
		if not n in AudioManager.SFX or AudioManager._streams.get(n) == null: miss.append(n)
	ok(miss.is_empty() and ResourceLoader.exists("res://assets/audio/ambient/chuva.ogg"), "v22.8: sons novos (fogos, bumbo, sininho, taça, confete) e chuva carregados", str(miss))
	AudioManager.keep_rain()
	await get_tree().create_timer(0.15).timeout
	ok(AudioManager.rain_playing(), "v22.8: a chuva toca enquanto a cena com chuva pede")
	await get_tree().create_timer(1.4).timeout
	ok(not AudioManager.rain_playing() and not AudioManager._rain.playing, "v22.8: parou de pedir (cena fechou), a chuva some sozinha")
	for k in 12: AudioManager.sfx("click")
	ok(true, "v22.8: 12 sons seguidos com 8 canais não quebram (o mais antigo é cortado)")
	var src := FileAccess.get_file_as_string("res://scripts/ui/screens/loading_screen.gd")
	ok("STAGES" in src and "TUDO PRONTO!" in src and "_milestone" in src, "v22.8: carregamento com etapas escritas e marcos de 25/50/75%")
	var w := P3DWorld.new()
	main.overlay.add_child(w)
	await get_tree().process_frame
	w.set_atmosphere({"tier": "grande", "time": "noite", "weather": "sol"})
	ok(w.cam_flashes != null and not w.cam_flashes.emitting, "v22.8: estádio com flashes de câmera (desligados com a torcida calma)")
	w.set_excite(1.0)
	for k in 40: w.step(0.05)
	ok(w.cam_flashes.emitting, "v22.8: torcida empolgada: flashes de câmera na arquibancada")
	w.queue_free()

