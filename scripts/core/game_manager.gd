extends Node
## GameManager: dono de TODO o estado da carreira (`s`) e do fluxo diário.
## DIA -> EVENTO -> AÇÃO -> CONSEQUÊNCIA -> ATUALIZAÇÃO -> SAVE -> PRÓXIMO DIA

signal state_changed
signal day_changed(day: int)
signal toast_requested(text: String, kind: String)
signal news_added(item: Dictionary)
signal level_up(lvl: int)

const CS := preload("res://scripts/calendar/calendar.gd")

var s: Dictionary = {}
var slot := 0
var rng := RandomNumberGenerator.new()
var match_session: MatchEngine = null
## Momentos grandes da vida pessoal (casamento, nascimento): a interface mostra com destaque.
signal life_moment(r: Dictionary)
var muted_signals := false   # usado pelos testes para simulações rápidas

func _ready() -> void:
	rng.randomize()
	get_tree().auto_accept_quit = false

func has_career() -> bool: return not s.is_empty()

# ---------- notificações ----------
func toast(t: String, kind: String = "info") -> void:
	if not muted_signals: toast_requested.emit(t, kind)
func notify_news(item: Dictionary) -> void:
	if not muted_signals: news_added.emit(item)
func emit_level_up(l: int) -> void:
	NotifCenter.push(s, "evolucao", "VOCÊ EVOLUIU!", "Seu jogador alcançou o nível %d. Distribua os pontos de atributo." % l, "player", "lvl:%d" % l)
	if not muted_signals:
		level_up.emit(l)
		toast("NÍVEL %d! +3 pontos de atributo" % l, "level")
func changed() -> void:
	if not muted_signals: state_changed.emit()

# ---------- carreira ----------
## v22.9: nacionalidade escolhida no editor (só as seleções que o jogo já tem cadastradas).
static func _nat_of(opts: Dictionary) -> String:
	var n := String(opts.get("nat", "Brasil"))
	return n if (Data.teams.get("national_colors", {}) as Dictionary).has(n) else "Brasil"

## opts: hero, nome, apelido, pos, num, pe, estilo, pers, slot
func new_career(opts: Dictionary) -> void:
	var h := Data.hero(opts.get("hero", "M01"))
	var pos: String = opts.get("pos", h.posicao)
	var sty: String = opts.get("estilo", h.estilo)
	var pe: String = opts.get("pe", h.pe)
	var age := 16
	slot = int(opts.get("slot", 1))
	rng.seed = int(opts.get("seed", Time.get_ticks_usec()))
	s = {
		"v": SaveManager.SAVE_VERSION, "diff": String(opts.get("diff", "normal")), "hero": PlayerLook.ID if opts.get("look") is Dictionary else h.id, "n": opts.get("nome", h.nome), "nick": opts.get("apelido", h.apelido),
		"pos": pos, "num": int(opts.get("num", h.numero)), "pe": pe, "sty": sty, "pers": opts.get("pers", h.personalidade),
		"nat": _nat_of(opts), "age": age, "a": PlayerLogic.make_attributes(sty, pos, age, pe), "traits": [],
		"lvl": 1, "xp": 0, "pts": 0, "tp": 0, "tu": 0, "en": 100, "mor": 70.0, "conf": 50.0, "rep": 4.0, "pop": 5.0, "coach": 40.0,
		"money": 100.0, "sal": 50, "cy": 2, "stage": "sub17", "club": Data.teams.player_club, "clubs": [{"n": Data.teams.player_club, "seas": 1}],
		"seas": 1, "day": 0, "gm": 0, "g": 0, "as": 0, "rs": 0.0, "lastR": 6.5, "form": [], "mins": 0, "starts": 0, "motm": 0, "hat": 0,
		"inj_days": 0, "susp": 0, "yc": 0, "tb": 0.0, "trc": 0, "news": [], "seen": [], "offers": [], "own": [], "sp": [], "ach": [], "titles": [],
		"agent": false, "transfers": 0, "intl": 0, "cups": 0, "wc": 0, "league_titles": 0, "intl_titles": 0,
		"nt": {"call": 0, "gm": 0, "g": 0}, "soc": {"fol": 300, "posts": []}, "hist": [], "ledger": [], "lg": {}, "drift": {},
		"pending_ev": "", "retired": false,
	}
	# v22.9 (Player Creator 2.0): aparência e identidade do editor (só visual / informativo)
	if opts.get("look") is Dictionary:
		s.look = PlayerLook.sanitize(opts.look)
		var p2: Array = []
		for p in (opts.get("pos2", []) as Array):
			if String(p) in Data.positions() and String(p) != pos and not String(p) in p2 and p2.size() < 2: p2.append(String(p))
		s.pos2 = p2
		var nd: Dictionary = opts.get("nasc", {})
		s.nasc = {"d": clampi(int(nd.get("d", 1)), 1, 31), "m": clampi(int(nd.get("m", 1)), 1, 12)}
	var tr: Array = Data.attributes.traits
	s.traits = [PlayerLogic.pick(tr)]
	s.pot = mini(96, PlayerLogic.ovr(s) + 9 + int(maxf(0, (23 - age) * 2.2)))
	PlayerLogic.apply_personality(s, s.pers)
	LifeSys.ensure(s)
	RelationshipSys.ensure(s)
	VidaSys.ensure(s)
	CoachChallenge.S(s)
	s.lg = LeagueSys.make(int(Data.stage("sub17").bonus), s.club)
	s.squad = LeagueSys.make_squad(s, 50)
	SeasonSys.setup(s)
	s.ovr_hist = [PlayerLogic.base_ovr(s)]
	EquipSys.ensure(s)
	WeeklyGoals.make(s)
	MissionSys.ensure(s)
	DialogueSys.ensure(s)
	MissionSys.refresh(s)
	NewsSys.add(s, "%s, jovem %s de %d anos, chega à base do %s." % [s.n, String(pos).to_lower(), age, s.club], "carreira")
	save_now()
	changed()

func load_slot(n: int) -> bool:
	var st := SaveManager.load_slot(n)
	if st.is_empty(): return false
	s = st
	slot = n
	if s.has("rng"):
		rng.state = String(s.rng).to_int()
	# migrações (inventário v19.2, missões v20.2) ficam todas em SaveManager.migrate()
	MissionSys.refresh(s)
	match_session = null
	changed()
	return true

func continue_last() -> bool:
	var n := int(SaveManager.settings.last_slot)
	if n > 0 and SaveManager.has_slot(n):
		return load_slot(n)
	for i in range(1, SaveManager.SLOTS + 1):
		if SaveManager.has_slot(i): return load_slot(i)
	return false

func save_now() -> bool:
	if s.is_empty() or slot <= 0: return false
	s.rng = str(rng.state)  # texto: 64 bits não cabem num número JSON
	var ok := SaveManager.save_slot(slot, s)
	if not ok: _warn_save_failed()
	return ok

## v20.2: falha de save aparece na tela (antes só ia para o log). No máximo um aviso a cada 20 s.
var _last_save_warn := -100000
func _warn_save_failed() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_save_warn < 20000: return
	_last_save_warn = now
	toast("Não foi possível salvar agora. O último save continua seguro; tente de novo ou libere espaço no aparelho.", "bad")

func close_career() -> void:
	save_now()
	s = {}
	match_session = null

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		CrashGuard.clear()   # foi para o fundo ou fechou: não é queda
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		if has_career() and match_session == null:
			save_now()
		SaveManager.save_settings()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()

# ---------- dia ----------
func today() -> Dictionary: return CalendarSys.today(s)
func injured() -> bool: return int(s.get("inj_days", 0)) > 0

## Ações possíveis no compromisso de hoje.
func actions() -> Array:
	var acts := _day_actions()
	if acts.is_empty(): return acts
	# v20.7: compromisso pessoal marcado para hoje disputa o dia (entra como 2ª opção)
	var pc := PersonalSys.option(s)
	if not pc.is_empty() and String(today().t) in [CS.TREINO, CS.TATICO, CS.FOLGA]:
		acts.insert(mini(1, acts.size()), pc)
	# discussão em aberto: dá para conversar numa folga ou num dia de recuperação
	if String(today().t) in [CS.FOLGA, CS.RECUPERACAO]:
		var mu := PersonalSys.make_up_option(s)
		if not mu.is_empty(): acts.append(mu)
	return acts

func _day_actions() -> Array:
	var e := today()
	match e.t:
		CS.TREINO:
			if injured():
				return [{"id": "tratamento", "t": "Tratamento no departamento médico", "d": "Lesão −1 dia extra · +5 energia"}]
			return [{"id": "individual", "t": "Treino individual", "d": "Escolha atributo e intensidade"},
				{"id": "coletivo", "t": "Treino coletivo", "d": "−15 energia · técnico +2 · XP +10"},
				{"id": "leve", "t": "Treino leve", "d": "+5 energia · XP +2"}]
		CS.TATICO:
			return [{"id": "adversario", "t": "Estudar o adversário", "d": "+4% nas decisões do próximo jogo"},
				{"id": "bola_parada", "t": "Bola parada", "d": "+3% nas decisões · −5 energia"},
				{"id": "poupar", "t": "Fazer o mínimo", "d": "+5 energia · técnico −1"}]
		CS.RECUPERACAO:
			return [{"id": "regenerativo", "t": "Regenerativo com o grupo", "d": "+10 energia · técnico +1"},
				{"id": "fisio", "t": "Fisioterapia particular", "d": "€ 300 · +22 energia ou −3 dias de lesão"},
				{"id": "descanso", "t": "Descanso total", "d": "+15 energia · moral +1"}]
		CS.FOLGA:
			return LifeSys.folga_options(s)
		CS.VIAGEM:
			return [{"id": "dormir", "t": "Dormir na viagem", "d": "Chega descansado"},
				{"id": "elenco", "t": "Resenha com o elenco", "d": "Companheiros +3 · mais cansaço"},
				{"id": "estudar", "t": "Ver vídeos do adversário", "d": "+2% nas decisões"}]
		CS.COLETIVA:
			return [{"id": "coletiva", "t": "Ir à coletiva", "d": "Responder aos jornalistas"}]
		CS.EVENTO:
			match e.get("ev", ""):
				"apresentacao":
					return [{"id": "discurso_time", "t": "\"Vim para somar ao grupo.\"", "d": "Companheiros +5"},
						{"id": "discurso_meta", "t": "\"Quero ser titular e artilheiro.\"", "d": "Confiança +5 · técnico −1"},
						{"id": "discurso_trab", "t": "\"Vou trabalhar em silêncio.\"", "d": "Técnico +3"}]
				"janela":
					return [{"id": "janela", "t": "Acompanhar o mercado", "d": "Propostas podem chegar"}]
				"fim":
					return [{"id": "fim", "t": "Encerrar a temporada", "d": "Premiação, evolução e próxima temporada"}]
	return []

## Executa uma ação do dia e devolve {title, text, fx, expr}. O dia fica concluído.
func do_action(id: String, p: Dictionary = {}) -> Dictionary:
	var e := today()
	if e.done and id != "fim": return {"title": "Já concluído", "text": "Você já cumpriu o compromisso de hoje.", "fx": {}}
	var r := {}
	match id:
		"individual": r = TrainingSys.train(s, p.get("k", "fin"), int(p.get("ints", 2)), int(p.get("score", -1)))
		"coletivo": r = TrainingSys.team_training(s)
		"leve":
			PlayerLogic.ch(s, {"en": 5}, "")
			PlayerLogic.gain_xp(s, 2)
			r = {"title": "Treino leve", "text": "Trabalho técnico sem forçar.", "fx": {"en": 5, "xp": 2}, "expr": "neutro"}
		"tratamento":
			s.inj_days = maxi(0, int(s.inj_days) - 1)
			PlayerLogic.ch(s, {"en": 5}, "")
			r = {"title": "Departamento médico", "text": "Tratamento em dia. Faltam %d dia(s)." % s.inj_days, "fx": {"en": 5}, "expr": "pensativo"}
		"adversario", "bola_parada", "poupar": r = TrainingSys.tactical(s, id)
		"regenerativo", "fisio", "descanso": r = TrainingSys.recover(s, id)
		"descansar", "encontro", "familia", "amigos", "redes", "extra", "conhecer", "familia_casa": r = LifeSys.folga(s, id, p)
		"dormir", "elenco", "estudar": r = _travel(e, id)
		"compromisso": r = PersonalSys.attend(s)
		"pazes": r = PersonalSys.make_up(s)
		"coletiva": r = EventSys.press_answer(s, int(p.get("i", 0)))
		"discurso_time":
			RelationshipSys.change(s, "team", 5, "Discurso de apresentação")
			r = {"title": "Apresentação", "text": "O grupo te recebe com palmas.", "fx": {}, "expr": "feliz"}
		"discurso_meta":
			PlayerLogic.ch(s, {"conf": 5}, "")
			PlayerLogic.ch(s, {"coach": -1}, "Prometeu demais na apresentação")
			DialogueSys.promise(s, {"who": "coach", "m": "pes_promessa", "t": "ser titular e artilheiro"})
			r = {"title": "Apresentação", "text": "A imprensa adorou a ambição. O técnico, nem tanto.", "fx": {"conf": 5, "coach": -1}, "expr": "confiante"}
		"discurso_trab":
			PlayerLogic.ch(s, {"coach": 3}, "Postura humilde na apresentação")
			r = {"title": "Apresentação", "text": "O técnico aprova a postura.", "fx": {"coach": 3}, "expr": "determinado"}
		"janela":
			var n := TransferSys.gen_offers(s)
			NewsSys.add(s, "Meio da temporada: %s lidera a liga." % LeagueSys.table(s)[0].n, "clube")
			r = {"title": "Janela de transferências", "text": ("%d clube(s) fizeram proposta. Veja em CLUBE > Transferências." % n) if n > 0 else "Nenhuma proposta por enquanto. Continue jogando bem.", "fx": {}, "expr": "pensativo"}
		"fim":
			MissionSys.before_season_end(s)
			var rec := SeasonSys.end_season(s)
			MissionSys.after_season_end(s)
			r = {"title": "Fim da temporada %d" % rec.seas, "text": _recap_text(rec), "fx": {}, "expr": "comemorando" if rec.champion else "confiante", "season": rec}
			_after_day()
			changed()
			return r
		_:
			return {"title": "?", "text": "Ação desconhecida.", "fx": {}}
	if r.get("blocked", false):
		return r
	e.done = true
	e.res = r.get("title", "")
	WeeklyGoals.check(s)
	MissionSys.check(s)
	AchievementSys.check(s)
	save_now()
	changed()
	return r

func _travel(e: Dictionary, id: String) -> Dictionary:
	var km := int(e.get("km", 200))
	var cost := 3 + km / 120
	var fx := {}
	var txt := ""
	match id:
		"dormir":
			fx = {"en": -cost}
			txt = "Fone no ouvido e sono. Você chega a %s inteiro." % e.get("to", "")
		"elenco":
			fx = {"en": -(cost + 4)}
			RelationshipSys.change(s, "team", 3, "Resenha na viagem")
			txt = "Baralho, música e risada. O grupo está unido."
		_:
			fx = {"en": -(cost + 2)}
			s.tb = maxf(float(s.get("tb", 0)), 0.02)
			txt = "Você estudou o lateral adversário. +2% nas decisões amanhã."
	PlayerLogic.ch(s, fx, "")
	return {"title": "Viagem: %d km" % km, "text": txt, "fx": fx, "expr": "neutro"}

func _recap_text(rec: Dictionary) -> String:
	var t := "%s terminou em %dº. Você: %d jogos, %d gols, %d assistências, nota média %.2f.\nOVR %d → %d. Objetivos cumpridos: %d/3." % [
		rec.club, rec.pos, rec.gm, rec.g, rec["as"], rec.avg, rec.ovr0, rec.ovr1, rec.objs]
	if rec.champion: t = "CAMPEÃO! " + t
	if rec.get("promoted", "") != "": t += "\n" + rec.promoted
	return t

# ---------- evento aleatório do dia (folga) ----------
func pending_event() -> Dictionary:
	var id: String = s.get("pending_ev", "")
	if id == "": return {}
	for e in Data.events.random:
		if e.id == id: return e
	return {}

func resolve_event(i: int) -> Dictionary:
	var e := pending_event()
	if e.is_empty(): return {}
	s.pending_ev = ""
	var r := EventSys.apply(s, e, i)
	MissionSys.check(s)
	save_now()
	changed()
	return r

# ---------- partida ----------
## Pode jogar hoje? Lesão/suspensão: o time joga sem você.
func can_play() -> bool:
	return not injured() and int(s.get("susp", 0)) <= 0

func start_match() -> MatchEngine:
	var e := today()
	if e.t != CS.PARTIDA or e.done: return null
	if e.get("comp", "") == "copa" and String(s.cup.opp) == "":
		SeasonSys.cup_draw(s)
	if e.get("comp", "") == "continental" and String(s.cont.opp) == "":
		ContinentalSys.draw(s)
	var role: String = s.get("match_role", "plano")
	if role == "ataque" and float(s.coach) < 50:
		PlayerLogic.ch(s, {"coach": -1}, "Pediu liberdade para atacar")
	elif role == "marcacao":
		PlayerLogic.ch(s, {"coach": 1}, "Se ofereceu para ajudar na marcação")
	match_session = MatchEngine.new(s, e)
	AudioManager.set_context("partida")
	return match_session

## Fecha a partida, aplica consequências e conclui o dia.
func finish_match(pen: Dictionary = {}) -> Dictionary:
	if match_session == null: return {}
	var e := today()
	var sm := match_session.finish()
	BoardSys.after_match(s, sm)
	match e.get("comp", "liga"):
		"copa":
			sm.cup = SeasonSys.cup_result(s, sm.sc[0], sm.sc[1], pen)
			s.cup.opp = ""
		"continental":
			sm.cup = ContinentalSys.result(s, sm.sc[0], sm.sc[1], pen)
		"regional":
			sm.cup = RegionalSys.result(s, sm.sc[0], sm.sc[1])
		"selecao":
			SeasonSys.national_result(s, e, sm)
	if pen.has("ga"): sm.pen = pen
	e.done = true
	e.res = "%d x %d %s" % [sm.sc[0], sm.sc[1], sm.opp] + ((" (pên. %d x %d)" % [int(pen.ga), int(pen.gb)]) if pen.has("ga") else "")
	e.r = sm.r
	match_session = null
	WeeklyGoals.note_rating(s, float(sm.r))
	WeeklyGoals.check(s)
	CoachChallenge.check(s)
	MissionSys.after_match(s, float(sm.r))
	AchievementSys.check(s)
	save_now()
	changed()
	return sm

## Jogador fora (lesão/suspensão): o jogo acontece sem ele.
func skip_match() -> Dictionary:
	var e := today()
	if e.t != CS.PARTIDA or e.done: return {}
	var why := "lesionado" if injured() else "suspenso"
	if int(s.get("susp", 0)) > 0 and not injured():
		s.susp = int(s.susp) - 1
	var res := {}
	match e.get("comp", "liga"):
		"liga":
			var rd := int(e.round)
			var oi := LeagueSys.opponent_index(s, rd)
			var sc := SeasonSys.sim_score(float(s.lg.t[int(s.lg.ci)].s), float(s.lg.t[oi].s))
			LeagueSys.play_round(s, sc[0], sc[1])
			res = {"sc": sc, "opp": s.lg.t[oi].n}
		"copa":
			if String(s.cup.opp) == "": SeasonSys.cup_draw(s)
			var sc2 := SeasonSys.sim_score(float(s.lg.t[int(s.lg.ci)].s), float(s.cup.s))
			res = {"sc": sc2, "opp": s.cup.opp, "cup": SeasonSys.cup_result(s, sc2[0], sc2[1])}
			s.cup.opp = ""
		"continental":
			if String(s.cont.opp) == "": ContinentalSys.draw(s)
			var opp_c: String = s.cont.opp
			var sc3 := SeasonSys.sim_score(float(s.lg.t[int(s.lg.ci)].s), float(s.cont.s))
			res = {"sc": sc3, "opp": opp_c, "cup": ContinentalSys.result(s, sc3[0], sc3[1])}
		"regional":
			var ro := RegionalSys.opp(s, int(e.get("ri", 0)))
			var sc4 := SeasonSys.sim_score(float(s.lg.t[int(s.lg.ci)].s), float(ro.s))
			res = {"sc": sc4, "opp": String(ro.n), "cup": RegionalSys.result(s, sc4[0], sc4[1])}
		_:
			res = {"sc": [0, 0], "opp": e.get("opp", "")}
			NewsSys.add(s, "%s é cortado da seleção por estar %s." % [s.n, why], "carreira")
	PlayerLogic.ch(s, {"mor": -1}, "")
	e.done = true
	e.res = "%d x %d %s (sem você)" % [res.sc[0], res.sc[1], res.opp]
	save_now()
	changed()
	return {"title": "Você ficou de fora", "text": "Você está %s. %s %d x %d %s.%s" % [why, s.club, res.sc[0], res.sc[1], res.opp, (" " + res.cup) if res.has("cup") else ""], "fx": {}, "expr": "triste"}

# ---------- avançar ----------
func can_advance() -> bool:
	var e := today()
	return bool(e.done) and pending_event().is_empty() and match_session == null and not s.get("retired", false)

## ATUALIZAÇÃO -> SAVE -> PRÓXIMO DIA
func end_day() -> Dictionary:
	if not can_advance():
		return {"ok": false}
	var info := {"ok": true, "week": false}
	# recuperação natural da noite
	var rec := 6 + VidaSys.rest_bonus(s)   # conforto da casa ajuda a recuperar
	s.en = mini(100, int(s.en) + rec)
	if int(s.inj_days) > 0:
		s.inj_days = int(s.inj_days) - 1 - (1 if "phy" in s.own and int(s.day) % 2 == 0 else 0)
		if int(s.inj_days) <= 0:
			s.inj_days = 0
			NewsSys.add(s, "%s está recuperado e volta a treinar." % s.n, "carreira")
	# v20.7: compromisso pessoal de hoje que ficou sem você vira falta (e talvez discussão)
	var arg0: Dictionary = PersonalSys.arg_open(s).duplicate()
	PersonalSys.close_day(s, today())
	s.day = int(s.day) + 1
	_after_day()
	MissionSys.daily(s)
	if CalendarSys.weekday(int(s.day)) == 0 and CalendarSys.week_of(int(s.day)) >= 1:
		info.week = true
		info.fin = _weekly()
	_arrive()
	# v20.8: discussão nova (falta, encontro furado, aniversário esquecido, crise) vira momento com cena
	var arg1: Dictionary = PersonalSys.arg_open(s)
	if not arg1.is_empty() and (arg0.is_empty() or int(arg0.get("day", -1)) != int(arg1.day) or String(arg0.get("why", "")) != String(arg1.why)):
		info.arg = arg1
		life_moment.emit(PersonalSys.arg_moment(s, arg1))
	if info.get("week", false) and not PersonalSys.last_invite.is_empty():
		info.invite = PersonalSys.last_invite
		life_moment.emit(PersonalSys.invite_moment(s, PersonalSys.last_invite))
		PersonalSys.last_invite = {}
	AchievementSys.check(s)
	save_now()
	day_changed.emit(int(s.day))
	changed()
	return info

func _after_day() -> void:
	CoachChallenge.check(s)
	CoachChallenge.maybe_offer(s)
	TransferSys.expire(s)

func _weekly() -> Dictionary:
	var fin := FinanceSys.weekly(s)
	if int(fin.get("sal", 0)) > 0:
		NotifCenter.push(s, "financas", "SALÁRIO DEPOSITADO!", "Seu pagamento da semana foi registrado: %s." % FinanceSys.fmt(float(fin.sal)), "finances",
			"sal:%d:%d" % [int(s.seas), int(s.day)], true)
	WeeklyGoals.make(s)
	SocialSys.weekly(s)
	BoardSys.check_captain(s)
	if s.get("captain", false): RelationshipSys.change(s, "team", 0.5, "Liderança como capitão")
	var oh: Array = s.get("ovr_hist", [])
	oh.append(PlayerLogic.base_ovr(s))
	s.ovr_hist = oh.slice(-60)
	LifeSys.weekly(s)
	RelationshipSys.weekly(s)
	var vw := VidaSys.weekly(s)
	LoveSys.weekly(s)
	PersonalSys.weekly(s)
	PersonalSys.last_invite = PersonalSys.weekly_invite(s)
	if s.vida.has("last_birth"):
		life_moment.emit(s.vida.last_birth)
		s.vida.erase("last_birth")
	fin.vida = vw
	s.pop = maxf(0.0, float(s.pop) - 0.3)
	s.soc.fol = int(round(float(s.soc.fol) * (1.0 + float(s.pop) / 2500.0)))
	var w := CalendarSys.week_of(int(s.day))
	if w in Data.competitions.national.call_weeks:
		SeasonSys.call_up(s, w)
	return fin

## Chegada num novo dia: prepara o evento do dia.
func _arrive() -> void:
	var lr := LoveSys.daily(s)
	if not lr.is_empty(): life_moment.emit(lr)
	var e := today()
	match e.t:
		CS.FOLGA:
			var ev := EventSys.roll(s, 0.55)
			if not ev.is_empty(): s.pending_ev = ev.id
		CS.PARTIDA:
			if e.get("comp", "") == "copa" and String(s.cup.opp) == "":
				SeasonSys.cup_draw(s)
				NewsSys.add(s, "Hoje tem Copa Nacional: %s contra o %s." % [Data.competitions.cup.phases[mini(int(s.cup.st), 2)], s.cup.opp], "partida")
			if e.get("comp", "") == "continental" and String(s.cont.opp) == "":
				ContinentalSys.draw(s)
				NewsSys.add(s, "Noite de Copa Continental: %s contra o %s, da Europa." % [ContinentalSys.phase(s), s.cont.opp], "partida")

## Rotina automática até o próximo jogo. Para antes em: evento narrativo, evento especial,
## proposta nova, desafio do treinador, lesão ou energia muito baixa. Devolve o resumo.
func auto_until_match(max_days: int = 14) -> Dictionary:
	var sum := {"days": 0, "fx": {}, "stop": "", "xp0": int(s.xp) + int(s.lvl) * 1000, "en0": int(s.en), "money0": float(s.money)}
	var offers0: int = s.offers.size()
	var cc0: String = s.cc.st
	for _d in max_days:
		var e := today()
		if e.t == CS.PARTIDA and not e.done:
			sum.stop = "Dia de jogo! " + CalendarSys.describe(s, int(s.day))
			break
		if not pending_event().is_empty():
			sum.stop = "Um evento precisa da sua decisão."
			break
		if e.t == CS.EVENTO and not e.done:
			sum.stop = String(e.get("title", "Evento especial")) + " precisa de você."
			break
		if s.offers.size() > offers0:
			sum.stop = "Chegou proposta de transferência!"
			break
		if s.cc.st == "offer" and cc0 != "offer":
			sum.stop = "O treinador lançou um desafio (veja no TREINO)."
			break
		if _d > 0 and not PersonalSys.today_pc(s).is_empty() and not injured():
			sum.stop = "Compromisso pessoal hoje: %s." % String(PersonalSys.today_pc(s).t)
			break
		if not e.done:
			var id := _routine(e)
			do_action(id, {"i": 0})
			if not today().done: today().done = true
		var info := end_day()
		if not info.get("ok", false):
			sum.stop = "Não foi possível avançar."
			break
		sum.days = int(sum.days) + 1
		if injured():
			sum.stop = "Você se lesionou. Cuide da recuperação."
			break
	sum.fx = {"en": int(s.en) - int(sum.en0), "money": float(s.money) - float(sum.money0)}
	return sum

## Escolha "segura" de cada tipo de dia (o que um profissional faria).
func _routine(e: Dictionary) -> String:
	match e.t:
		CS.TREINO: return "tratamento" if injured() else ("coletivo" if int(s.en) >= 45 else "leve")
		CS.TATICO: return "adversario"
		CS.RECUPERACAO: return "regenerativo"
		CS.FOLGA: return "descansar"
		CS.VIAGEM: return "dormir"
		CS.COLETIVA: return "coletiva"
	return ""

## Avança dias automaticamente (usado em testes e no "simular semana").
func auto_day(choose_first := true) -> void:
	var e := today()
	if not e.done:
		if e.t == CS.PARTIDA:
			if can_play():
				start_match()
				match_session.simulate_rest()
				finish_match()
			else:
				skip_match()
		else:
			var acts := actions()
			if acts.is_empty():
				e.done = true
			else:
				var id: String = acts[0].id if choose_first else acts[rng.randi() % acts.size()].id
				do_action(id, {"k": "fin", "ints": 1, "i": 0})
				if not today().done: e.done = true
	if not pending_event().is_empty():
		resolve_event(0)
	if today().get("ev", "") == "fim" and today().t == CS.EVENTO:
		return
	end_day()
