extends Node
## Auditoria pesada: carreiras longas com escolhas aleatórias e checagem de invariantes a cada dia.
##   godot --headless --path . res://scenes/tests/stress.tscn

var problems := {}

func bad(k: String, info: String) -> void:
	if not problems.has(k): problems[k] = [0, info]
	problems[k][0] += 1

func check(s: Dictionary, ctx: String) -> void:
	for k in ["en"]:
		if int(s[k]) < 0 or int(s[k]) > 100: bad("energia fora de 0..100", "%s %s=%s" % [ctx, k, s[k]])
	for k in ["mor", "conf", "coach", "rep", "pop"]:
		var v := float(s[k])
		if is_nan(v) or v < 0 or v > 100: bad(k + " fora de 0..100", "%s %s" % [ctx, v])
	for k in s.a:
		if int(s.a[k]) < 20 or int(s.a[k]) > 99: bad("atributo fora de 20..99", "%s %s=%d" % [ctx, k, s.a[k]])
	if is_nan(float(s.money)) or is_inf(float(s.money)): bad("dinheiro inválido", ctx)
	if int(s.day) < 0 or int(s.day) >= s.cal.size(): bad("dia fora do calendário", "%s day=%d" % [ctx, s.day])
	if not CalendarSys.validate(s).is_empty(): bad("calendário inválido", "%s %s" % [ctx, CalendarSys.validate(s)])
	if int(s.lg.ci) < 0 or int(s.lg.ci) >= s.lg.t.size() or s.lg.t[int(s.lg.ci)].n != s.club: bad("clube fora da liga", "%s club=%s" % [ctx, s.club])
	if int(s.inj_days) < 0: bad("lesão negativa", ctx)
	if int(s.get("susp", 0)) < 0: bad("suspensão negativa", ctx)
	if int(s.pts) < 0: bad("pontos negativos", ctx)
	if s.news.size() > 120: bad("notícias sem limite", ctx)
	if int(s.lg.rd) > 14: bad("rodada > 14", "%s rd=%d" % [ctx, s.lg.rd])
	var tot := 0
	for t in s.lg.t: tot += int(t.j)
	if tot != int(s.lg.rd) * s.lg.t.size(): bad("jogos da tabela inconsistentes", "%s j=%d rd=%d" % [ctx, tot, s.lg.rd])
	if s.cup.alive and int(s.cup.st) > 3: bad("copa fase inválida", ctx)
	if s.has("board") and (float(s.board.conf) < 0 or float(s.board.conf) > 100): bad("diretoria fora de 0..100", ctx)
	if int(s.inj_days) > 0 and not s.has("inj"): bad("lesão sem diagnóstico", ctx)
	if s.has("cont") and int(s.cont.get("st", 0)) > 4: bad("continental fase inválida", ctx)
	for o in s.offers:
		if o.club == s.club and not o.get("renew", false): bad("proposta do próprio clube", ctx)
	var ach_ids := {}
	for a in s.ach:
		if ach_ids.has(a.id): bad("conquista duplicada", ctx)
		ach_ids[a.id] = 1

## Vida pessoal ao longo da carreira: decisões aleatórias de verdade (conhecer, conversar,
## encontro, presente, pedidos, casamento, filhos, imóveis, carros, investimentos, estilo).
func _life_actions(s: Dictionary) -> void:
	var R := GameManager.rng
	if R.randf() > 0.25: return
	LoveSys.ensure(s)
	if LoveSys.adult(s):
		if not LoveSys.has_partner(s):
			if s.love.contacts.size() < 4 and R.randf() < 0.3: LoveSys.meet(s, "redes")
			for gid in s.love.contacts.keys():
				if LoveSys.can_talk(s) and R.randf() < 0.5:
					var t := LoveSys.pick_talk(s, gid)
					if not t.is_empty(): LoveSys.talk(s, gid, t, R.randi() % t.o.size())
				if LoveSys.can_ask_out(s, gid) and R.randf() < 0.3: LoveSys.ask_out(s, gid)
				elif LoveSys.can_reconcile(s, gid) and R.randf() < 0.1: LoveSys.reconcile(s, gid)
				if R.randf() < 0.1: LoveSys.gift(s, gid, PlayerLogic.pick(["flores", "perfume"]))
		else:
			var gid := LoveSys.partner_id(s)
			if LoveSys.can_talk(s) and R.randf() < 0.6:
				var t2 := LoveSys.pick_talk(s, gid)
				if not t2.is_empty(): LoveSys.talk(s, gid, t2, R.randi() % t2.o.size())
			if not s.love.msg.is_empty() and R.randf() < 0.6: LoveSys.answer_msg(s, R.randi() % 3)
			if R.randf() < 0.15: LoveSys.gift(s, gid, PlayerLogic.pick(["flores", "perfume", "relogio", "joia"]))
			if LoveSys.is_folga(s) and R.randf() < 0.4: LoveSys.go_date(s, gid, PlayerLogic.pick(["cafe", "casa", "cinema", "praia", "jantar", "show", "viagem"]))
			elif R.randf() < 0.1: LoveSys.schedule_date(s, gid, "cinema")
			if s.love.get("move", false): LoveSys.move_choice(s, PlayerLogic.pick(["junto", "distancia", "terminar"]))
			if LoveSys.can_propose(s) and R.randf() < 0.3: LoveSys.propose(s, R.randi() % 3)
			if String(s.love.stage) == "noivo" and s.love.wedding.is_empty() and R.randf() < 0.3: LoveSys.plan_wedding(s, PlayerLogic.pick(["simples", "classico", "grande"]))
			if VidaSys.can_have_kids(s) and R.randf() < 0.2: VidaSys.plan_kids(s)
			if R.randf() < 0.01 and String(s.love.stage) != "casado": LoveSys.breakup(s, true)
	if VidaSys.can_family(s) and R.randf() < 0.3: VidaSys.family_action(s, PlayerLogic.pick(["pais", "passeio", "filhos"]))
	for i in (s.vida.kids as Array).size():
		if R.randf() < 0.05: VidaSys.set_school(s, i, R.randi() % 3)
	if R.randf() < 0.08:
		var h: Dictionary = PlayerLogic.pick(Data.life.houses)
		if R.randf() < 0.5: VidaSys.buy_home(s, String(h.id))
		else: VidaSys.buy_home(s, String(h.id), 0.2 + R.randf() * 0.3, PlayerLogic.pick([150, 300, 450]))
	if R.randf() < 0.03 and not (s.vida.homes as Array).is_empty():
		var hs: Dictionary = PlayerLogic.pick(s.vida.homes)
		if R.randf() < 0.5: VidaSys.payoff_home(s, String(hs.id))
		else: VidaSys.sell_home(s, String(hs.id))
	if R.randf() < 0.06: VidaSys.buy_car(s, String(PlayerLogic.pick(Data.life.vehicles).id))
	if R.randf() < 0.03 and not (s.vida.cars as Array).is_empty(): VidaSys.sell_car(s, R.randi() % (s.vida.cars as Array).size())
	if R.randf() < 0.02: VidaSys.buy_slot(s)
	if R.randf() < 0.1 and float(s.money) > 1000:
		VidaSys.invest(s, String(PlayerLogic.pick(Data.life.investments).id), float(s.money) * R.randf() * 0.4)
	if R.randf() < 0.05 and VidaSys.total_inv(s) > 0:
		var ks: Array = (s.vida.inv as Dictionary).keys()
		if not ks.is_empty():
			var k: String = PlayerLogic.pick(ks)
			VidaSys.withdraw(s, k, VidaSys.invested(s, k) * R.randf())
	if R.randf() < 0.02: VidaSys.set_style(s, R.randi_range(1, 4))

var _was_married := false

func check_life(s: Dictionary, ctx: String) -> void:
	if not s.has("love") or not s.has("vida"): return bad("vida pessoal ausente", ctx)
	if String(s.love.stage) == "casado": _was_married = true
	elif _was_married: bad("casamento terminou (não deveria)", ctx)
	var L: Dictionary = s.life
	if bool(L.rel) != LoveSys.has_partner(s): bad("namoro inconsistente (life.rel x love.cur)", ctx)
	if LoveSys.has_partner(s) and String(L.gf) != LoveSys.name_of(s, LoveSys.partner_id(s)): bad("nome da namorada inconsistente", ctx)
	if LoveSys.has_partner(s) and not LoveSys.adult(s): bad("namoro antes dos 18", ctx)
	for gid in s.love.contacts:
		var c: Dictionary = s.love.contacts[gid]
		for k in ["lvl", "mood", "trust", "aff", "jealous"]:
			var v := float(c.get(k, 0))
			if is_nan(v) or v < -0.01 or v > 100.01: bad("contato fora de 0..100", "%s %s.%s=%s" % [ctx, gid, k, v])
		if Data.girl(String(gid)).is_empty(): bad("contato sem personagem", ctx)
	if String(s.love.stage) in ["noivo", "casado"] and not LoveSys.has_partner(s): bad("noivado/casamento sem par", ctx)
	if (s.vida.kids as Array).size() > 4: bad("filhos além do limite", ctx)
	if (s.vida.kids as Array).size() > 0 and String(s.love.stage) != "casado" and not s.vida.get("_kids_ok", false):
		pass   # (filhos continuam na família se o casal se separar — permitido)
	for h in s.vida.homes:
		if float(h.debt) < -0.01 or float(h.value) <= 0 or is_nan(float(h.value)): bad("imóvel com valor/dívida inválidos", "%s %s" % [ctx, str(h)])
		if VidaSys.house(String(h.id)).is_empty(): bad("imóvel desconhecido", ctx)
	var ids := {}
	for h in s.vida.homes:
		if ids.has(h.id): bad("imóvel duplicado", ctx)
		ids[h.id] = 1
	if (s.vida.cars as Array).size() > VidaSys.car_capacity(s): bad("garagem acima da capacidade", "%s %d/%d" % [ctx, (s.vida.cars as Array).size(), VidaSys.car_capacity(s)])
	var mc := int(s.vida.main_car)
	if mc >= (s.vida.cars as Array).size() or (mc < 0 and not (s.vida.cars as Array).is_empty()): bad("veículo principal inválido", "%s main=%d n=%d" % [ctx, mc, (s.vida.cars as Array).size()])
	if not (s.vida.homes as Array).is_empty() and not VidaSys.owns_home(s, String(s.vida.main_home)): bad("residência principal inválida", ctx)
	for k in s.vida.inv:
		var iv := float(s.vida.inv[k])
		if is_nan(iv) or iv < 0: bad("investimento inválido", "%s %s=%s" % [ctx, k, iv])
	var w := VidaSys.wealth(s)
	if is_nan(float(w.net)) or is_inf(float(w.net)): bad("patrimônio inválido", ctx)
	for k in ["happy", "stress"]:
		if float(L[k]) < 0 or float(L[k]) > 100: bad("vida %s fora de 0..100" % k, ctx)

func _ready() -> void:
	await get_tree().process_frame
	GameManager.muted_signals = true
	var t0 := Time.get_ticks_msec()
	var careers := 0
	var days := 0
	var matches := 0
	var transfers := 0
	# argumentos: [dificuldade] [slot]  (ex.: -- dificil 5). Padrão: normal no slot 3.
	var args := OS.get_cmdline_user_args()
	var diff: String = args[0] if args.size() > 0 else "normal"
	var slot: int = int(args[1]) if args.size() > 1 else 3
	var tiers := {}
	var gpg := []
	var pl := {"conv": 0, "foi": 0, "faltou": 0, "disc": 0, "cheia": 0}   # v20.7: vida pessoal
	for h in Data.hero_list():
		for rep in 2:
			GameManager.new_career({"hero": h.id, "slot": slot, "seed": 1000 + careers * 17, "diff": diff})
			_was_married = false
			var s: Dictionary = GameManager.s
			careers += 1
			var last_arg := -1
			var guard := 0
			while int(s.seas) <= 25 and not s.get("retired", false) and guard < 3200:
				# "hora de parar?": às vezes o jogador aceita a despedida (carreiras de duração variada)
				if s.get("retire_offer", false):
					if GameManager.rng.randf() < 0.35:
						LegacySys.finish_farewell(s, GameManager.rng.randf() < 0.8, [4, 2])
						break
					s.retire_offer = false
				guard += 1
				var ctx := "%s T%d d%d" % [h.apelido, s.seas, s.day]
				var e := GameManager.today()
				# escolhas aleatórias de verdade (não só a primeira)
				if not GameManager.pending_event().is_empty():
					var pe := GameManager.pending_event()
					GameManager.resolve_event(GameManager.rng.randi() % pe.o.size())
				if not e.done:
					if e.t == "PARTIDA":
						if GameManager.can_play():
							if PersonalSys.focus_pen(s) > 0.0: pl.cheia += 1
							var m := GameManager.start_match()
							while true:
								var st := m.advance()
								if st.kind == "end": break
								if st.kind == "halftime": m.halftime(GameManager.rng.randi() % 3); continue
								m.choose(GameManager.rng.randi() % st.opts.size())
							GameManager.finish_match()
							matches += 1
						else:
							GameManager.skip_match()
					else:
						var acts := GameManager.actions()
						if not PersonalSys.today_pc(s).is_empty():
							pl.conv += 1
						if acts.size() > 0:
							var a: Dictionary = acts[GameManager.rng.randi() % acts.size()]
							if String(a.id) == "compromisso": pl.foi += 1
							GameManager.do_action(a.id, {"k": PlayerLogic.pick(Data.attr_keys()), "ints": GameManager.rng.randi_range(1, 3), "i": GameManager.rng.randi() % 4})
						if not GameManager.today().done: GameManager.today().done = true
				# decisões de carreira aleatórias
				if s.offers.size() > 0 and GameManager.rng.randf() < 0.3:
					var i: int = GameManager.rng.randi() % s.offers.size()
					if GameManager.rng.randf() < 0.5:
						TransferSys.propose(s, i, int(int(s.offers[i].sal) * (1.0 + GameManager.rng.randf() * 0.4)), GameManager.rng.randi_range(1, 5))
					elif i < s.offers.size():
						var club0: String = s.club
						TransferSys.accept(s, i)
						if s.club != club0: transfers += 1
				if int(s.inj_days) > 0 and GameManager.rng.randf() < 0.5:
					MedicalSys.treat(s, PlayerLogic.pick(["padrao", "fisio", "camara", "voltar"]))
				if int(s.pts) > 0: PlayerLogic.spend_point(s, PlayerLogic.pick(Data.attr_keys()))
				if s.cc.st == "offer":
					if GameManager.rng.randf() < 0.5: CoachChallenge.accept(s)
					else: CoachChallenge.refuse(s)
				if s.get("squad", []).size() > 0 and GameManager.rng.randf() < 0.2:
					RelationshipSys.mate_action(s, GameManager.rng.randi() % s.squad.size(), ["conversa", "treino", "conselho"][GameManager.rng.randi() % 3])
				if GameManager.rng.randf() < 0.02:
					for a in Data.economy.assets: FinanceSys.buy(s, a.id)
				_life_actions(s)
				_mission_actions(s, ctx)
				if not (s.get("pers", null) is String): bad("personalidade do jogador sobrescrita", ctx)
				var ag: Dictionary = PersonalSys.arg_open(s)
				if not ag.is_empty() and int(ag.day) != last_arg:
					last_arg = int(ag.day)
					pl.disc += 1
				check(s, ctx)
				check_life(s, ctx)
				if GameManager.today().get("ev", "") == "fim" and not GameManager.today().done:
					GameManager.do_action("fim")
				else:
					GameManager.end_day()
				days += 1
				if GameManager.rng.randf() < 0.01:
					# salvar e reabrir no meio da carreira
					GameManager.save_now()
					var before: Dictionary = SaveManager.fix_types(GameManager.s)
					GameManager.load_slot(slot)
					s = GameManager.s
					var dd := _diff(before, GameManager.s, "s")
					if dd != "": bad("save/load divergente", ctx + " campo " + dd)
			if guard >= 3200: bad("carreira travada (não avança)", "%s T%d d%d %s" % [h.apelido, s.seas, s.day, GameManager.today()])
			var mt := {}
			for it in s.missions.ended:
				mt.ok = int(mt.get("ok", 0)) + int(s.missions.ended[it].get("ok", 0))
				mt.n = int(mt.get("n", 0)) + int(s.missions.ended[it].get("n", 0))
			var mh := {}
			for it in s.missions.hist: mh[it.st] = int(mh.get(it.st, 0)) + 1
			print("   missões: %d cumpridas de %d encerradas · últimas 40: %s" % [int(mt.get("ok", 0)), int(mt.get("n", 0)), str(mh)])
			var pst := {}
			for pr in s.dlg.prom: pst[pr.st] = int(pst.get(pr.st, 0)) + 1
			print("   promessas (últimas %d guardadas): %s" % [(s.dlg.prom as Array).size(), str(pst)])
			var vw := VidaSys.wealth(s)
			print("   vida: %s %s · filhos %d · imóveis %d · carros %d · investimentos %s · patrimônio %s" % [String(s.love.stage) if LoveSys.has_partner(s) else "solteiro", LoveSys.name_of(s, LoveSys.partner_id(s)) if LoveSys.has_partner(s) else "", (s.vida.kids as Array).size(), (s.vida.homes as Array).size(), (s.vida.cars as Array).size(), FinanceSys.fmt(VidaSys.total_inv(s)), FinanceSys.fmt(float(vw.net))])
			print("%s #%d (%s, %s): %d temporadas, idade %d, OVR %d, %s, %d títulos (%d intern.)%s, %d jogos, %d gols (%.2f/jogo), legado %d %s" % [h.apelido, rep, s.pos, Difficulty.name_of(s), s.seas, s.age, PlayerLogic.ovr(s), s.club, s.titles.size(), int(s.get("intl_titles", 0)), " CAPITÃO" if s.get("captain", false) else "", s.gm, s.g, float(s.g) / maxf(1.0, float(s.gm)), LegacySys.score(s), LegacySys.tier(LegacySys.score(s))])
			var tn := LegacySys.tier(LegacySys.score(s))
			tiers[tn] = int(tiers.get(tn, 0)) + 1
			gpg.append("%s %.2f" % [String(s.pos).left(3), float(s.g) / maxf(1.0, float(s.gm))])
	print("\nDIFICULDADE %s · legado: %s · gols/jogo: %s" % [diff, str(tiers), ", ".join(gpg)])
	pl.faltou = int(pl.conv) - int(pl.foi)
	print("\nVIDA PESSOAL: convites no dia %d · foi %d · faltou %d · discussões %d · jogos com a cabeça cheia %d de %d" % [pl.conv, pl.foi, pl.faltou, pl.disc, pl.cheia, matches])
	print("\nCARREIRAS %d · DIAS %d · PARTIDAS %d · TRANSFERÊNCIAS %d · %.1fs" % [careers, days, matches, transfers, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PROBLEMAS: %d tipos" % problems.size())
	for k in problems: print("  [%dx] %s  ex: %s" % [problems[k][0], k, problems[k][1]])
	get_tree().quit(1 if problems.size() > 0 else 0)

## Primeiro caminho onde dois estados diferem (para diagnosticar save/load).
func _diff(a: Variant, b: Variant, path: String) -> String:
	if typeof(a) != typeof(b): return "%s (%s vs %s)" % [path, str(a).left(40), str(b).left(40)]
	if a is Dictionary:
		for k in a:
			if not b.has(k): return "%s.%s (sumiu)" % [path, k]
			var d := _diff(a[k], b[k], "%s.%s" % [path, k])
			if d != "": return d
		for k in b:
			if not a.has(k): return "%s.%s (novo)" % [path, k]
		return ""
	if a is Array:
		if a.size() != b.size(): return "%s (tamanho %d vs %d)" % [path, a.size(), b.size()]
		for i in a.size():
			var d2 := _diff(a[i], b[i], "%s[%d]" % [path, i])
			if d2 != "": return d2
		return ""
	# Godot 4.7: o save grava o número exato, mas a leitura de JSON pode errar na 16ª/17ª casa
	# (o 4.3 já perdia isso gravando só 15 dígitos). Diferença relativa até 1e-12 conta como igual.
	if a is float and b is float: return "" if absf(a - b) <= 1e-12 * maxf(1.0, absf(a)) else "%s (%s vs %s)" % [path, var_to_str(a), var_to_str(b)]
	return "" if str(a) == str(b) else "%s (%s vs %s)" % [path, str(a).left(40), str(b).left(40)]

## v20.2: o robô aceita parte das missões, às vezes desiste, e confere a integridade.
func _mission_actions(s: Dictionary, ctx: String) -> void:
	if not s.has("missions"):
		bad("save sem missões", ctx)
		return
	for e in MissionSys.list(s, "disponivel"):
		if GameManager.rng.randf() < 0.6: MissionSys.accept(s, e.id)
		elif GameManager.rng.randf() < 0.3: MissionSys.decline(s, e.id)
	for e in MissionSys.list(s, "ativa"):
		if GameManager.rng.randf() < 0.004: MissionSys.cancel(s, e.id)
	if MissionSys.active_count(s) > MissionSys.MAX_ACTIVE: bad("missões: ativas acima do limite", ctx)
	if MissionSys.list(s, "disponivel").size() > MissionSys.MAX_OFFERS: bad("missões: ofertas acima do limite", ctx)
	for id in s.missions.on:
		var e: Dictionary = s.missions.on[id]
		if MissionSys.def(id).is_empty(): bad("missões: entrada sem definição", ctx + " " + str(id))
		if not String(e.get("st", "")) in ["disponivel", "ativa"]: bad("missões: estado inválido em aberto", ctx + " " + str(e))
		if e.get("st", "") == "ativa" and not e.has("b"): bad("missões: ativa sem linha de base", ctx + " " + str(id))
	for it in s.missions.hist:
		if not String(it.st) in ["concluida", "falhou", "cancelada"]: bad("missões: estado final inválido", ctx + " " + str(it))
	# v20.3: toda promessa aberta tem a missão ativa
	if not s.has("dlg"):
		bad("save sem memória das conversas", ctx)
		return
	for p in DialogueSys.open_promises(s):
		if s.missions.on.get(p.m, {}).get("st", "") != "ativa": bad("promessa aberta sem missão ativa", ctx + " " + str(p))
