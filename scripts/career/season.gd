class_name SeasonSys
extends RefCounted
## Temporada: categorias de base, Copa, seleção, objetivos, fim de temporada e nova temporada.

static func R() -> float: return GameManager.rng.randf()

## Prepara liga, copa, objetivos e calendário da temporada atual.
## v26.2: anos de contrato restantes na virada (não fica negativo; 0 = contrato vencido, renovação oferecida)
static func next_contract_years(cy: int) -> int:
	return maxi(0, cy - 1)

static func setup(s: Dictionary) -> void:
	var stg := Data.stage(s.stage)
	if not s.lg.get("foreign", false):
		var drift: Dictionary = s.get("drift", {})
		var t := []
		for c in Data.teams.league:
			t.append(LeagueSys._row(c.n, int(c.s) + int(stg.bonus) + int(drift.get(c.n, 0))))
		var ci := 0
		for i in t.size():
			if t[i].n == s.club: ci = i
		s.lg = {"rd": 0, "t": t, "ci": ci, "foreign": false}
	else:
		s.lg.rd = 0
		for r in s.lg.t:
			for k in ["p", "j", "w", "e", "l", "gf", "ga"]: r[k] = 0
	s.cup = {"alive": s.stage == "pro", "st": 0, "opp": "", "s": 60}
	s.season_stats = {"gm": 0, "g": 0, "as": 0, "rs": 0.0}
	s.scorers = {}
	s.strikers = {}
	if s.has("rv") and not s.rv.is_empty(): s.rv.g = 0
	s.day = 0
	s.objectives = make_objectives(s)
	RivalSys.ensure(s)
	BoardSys.setup(s)
	BoardSys.check_captain(s)
	CalendarSys.build(s, 0)

static func make_objectives(s: Dictionary) -> Array:
	var pos: String = s.pos
	var o := [{"k": "gm", "t": "Disputar 10 partidas", "v": 10}]
	if pos == "Atacante": o.append({"k": "g", "t": "Marcar 6 gols", "v": 6})
	elif pos == "Meia": o.append({"k": "as", "t": "Dar 5 assistências", "v": 5})
	else: o.append({"k": "avg", "t": "Nota média 6.5+", "v": 6.5})
	o.append({"k": "pos", "t": "Terminar entre os 4 primeiros", "v": 4})
	return o

static func objective_value(s: Dictionary, ob: Dictionary) -> float:
	var ss: Dictionary = s.season_stats
	match ob.k:
		"avg": return float(ss.rs) / float(ss.gm) if int(ss.gm) > 0 else 0.0
		"pos": return float(LeagueSys.position(s))
	return float(ss.get(ob.k, 0))

static func objective_done(s: Dictionary, ob: Dictionary) -> bool:
	var v := objective_value(s, ob)
	return v <= float(ob.v) if ob.k == "pos" else v >= float(ob.v)

# ---------- Copa ----------
static func cup_draw(s: Dictionary) -> void:
	var c: Dictionary = s.cup
	var opts := []
	for i in s.lg.t.size():
		if i != int(s.lg.ci): opts.append(s.lg.t[i])
	var t: Dictionary = PlayerLogic.pick(opts)
	c.opp = t.n
	c.s = int(t.s) + int(c.st) * 2

## Resultado da partida da copa (empate = pênaltis).
static func cup_result(s: Dictionary, g0: int, g1: int, pen: Dictionary = {}) -> String:
	var c: Dictionary = s.cup
	var won := g0 > g1
	var txt := ""
	if g0 == g1:
		won = bool(pen.won) if pen.has("won") else R() < 0.45 + (float(PlayerLogic.attr(s, "fin")) - 60) * 0.004
		txt = pen_text(s, pen, won, "Copa Nacional")
	var phase: String = Data.competitions.cup.phases[mini(int(c.st), 2)]
	if won:
		c.st = int(c.st) + 1
		if int(c.st) >= 3:
			c.alive = false
			s.cups = int(s.get("cups", 0)) + 1
			_title(s, "Copa Nacional")
			NewsSys.add(s, "CAMPEÃO! O %s conquista a Copa Nacional com %s." % [s.club, s.n], "premio")
			return "CAMPEÃO DA COPA!" + txt
		NewsSys.add(s, "O %s avança na Copa Nacional (%s)." % [s.club, phase], "partida")
		return "Classificado!" + txt
	c.alive = false
	_remove_future_cup(s)
	NewsSys.add(s, "O %s cai na %s da Copa Nacional." % [s.club, phase.to_lower()], "derrota")
	return "Eliminado da Copa." + txt

## Texto e consequências da disputa de pênaltis (v16.5). Sem `pen` (jogo simulado) = sorteio.
static func pen_text(s: Dictionary, pen: Dictionary, won: bool, comp: String) -> String:
	if not pen.has("ga"):
		return " Nos pênaltis, o %s %s." % [s.club, "vence" if won else "é eliminado"]
	var txt := " Nos pênaltis (%d x %d), o %s %s." % [int(pen.ga), int(pen.gb), s.club, "vence" if won else "é eliminado"]
	match String(pen.get("hero", "")):
		"gol":
			if bool(pen.get("decisive", false)) and won:
				PlayerLogic.ch(s, {"pop": 4, "mor": 5, "conf": 4}, "Converteu o pênalti decisivo")
				NewsSys.add(s, "Gelo nas veias! %s bate o 5º pênalti e classifica o %s na %s." % [s.n, s.club, comp], "premio")
				txt += " Você bateu o pênalti decisivo e marcou!"
			else:
				PlayerLogic.ch(s, {"conf": 2}, "Converteu na disputa de pênaltis")
				txt += " Você converteu a sua cobrança."
		"perdeu":
			PlayerLogic.ch(s, {"mor": -4, "conf": -3}, "Perdeu pênalti na disputa")
			NewsSys.add(s, "%s perde a cobrança na disputa de pênaltis da %s." % [s.n, comp], "derrota" if not won else "partida")
			txt += " Você perdeu a sua cobrança."
	s.pens = int(s.get("pens", 0)) + 1
	if won: s.pens_won = int(s.get("pens_won", 0)) + 1
	return txt

static func _remove_future_cup(s: Dictionary) -> void:
	for d in range(int(s.day) + 1, s.cal.size()):
		var e: Dictionary = s.cal[d]
		if e.t == CalendarSys.PARTIDA and e.get("comp", "") == "copa":
			s.cal[d] = {"t": CalendarSys.TATICO, "done": false}
			if d + 1 < s.cal.size() and s.cal[d + 1].t == CalendarSys.RECUPERACAO:
				s.cal[d + 1] = {"t": CalendarSys.FOLGA, "done": false}

## Jogo simulado (quando o jogador está lesionado ou suspenso).
static func sim_score(ts: float, os: float) -> Array:
	return [LeagueSys.pois(LeagueSys.lambda(ts, os, true)), LeagueSys.pois(LeagueSys.lambda(os, ts, false))]

# ---------- Seleção ----------
## Na segunda-feira das semanas de convocação.
static func call_up(s: Dictionary, week: int) -> bool:
	if s.stage != "pro": return false
	var sc := PlayerLogic.base_ovr(s) + float(s.rep) * 0.3 + (float(s.lastR) - 6) * 3 - R() * 8
	if sc < 68:
		if float(s.rep) > 15:
			PlayerLogic.ch(s, {"mor": -2}, "")
			NewsSys.add(s, "%s fica fora da convocação da seleção." % s.n, "carreira")
		return false
	var wc := int(s.seas) % 4 == 0 and week == 10
	var kind := "Copa do Mundo" if wc else ("Amistoso" if week == 3 else "Eliminatória")
	var mine := String(s.get("nat", "Brasil"))
	# v22.9: com nacionalidade escolhida no editor, a seleção nunca enfrenta ela mesma
	var pool: Array = (Data.teams.national_opponents as Array).filter(func(x): return String(x[0]) != mine)
	if pool.is_empty(): pool = Data.teams.national_opponents
	var o: Array = PlayerLogic.pick(pool)
	s.nt.call = int(s.nt.call) + 1
	PlayerLogic.ch(s, {"pop": 3, "rep": 2, "mor": 5}, "")
	NewsSys.add(s, "%s é convocado para a seleção (%s) contra %s!" % [s.n, kind, o[0]], "premio")
	var d := int(s.day) + 2
	s.cal[d] = {"t": CalendarSys.PARTIDA, "comp": "selecao", "kind": kind, "opp": o[0], "s": int(o[1]), "wc": wc, "done": false}
	if s.cal[d + 1].t == CalendarSys.FOLGA:
		s.cal[d + 1] = {"t": CalendarSys.RECUPERACAO, "done": false}
	GameManager.toast("CONVOCADO PARA A SELEÇÃO!", "ok")
	return true

static func national_result(s: Dictionary, e: Dictionary, sm: Dictionary) -> void:
	if e.get("wc", false) and sm.w:
		s.wc = int(s.get("wc", 0)) + 1
		_title(s, "Copa do Mundo")
		NewsSys.add(s, "%s É CAMPEÃO DO MUNDO!" % String(s.n).to_upper(), "premio")

static func _title(s: Dictionary, n: String) -> void:
	var t: Array = s.get("titles", [])
	t.append({"n": n, "seas": int(s.seas), "club": s.club})
	s.titles = t

# ---------- Prêmios ----------
## Premiação individual da temporada (antes de zerar estatísticas). Cada prêmio dá reputação e XP.
static func awards(s: Dictionary, rec: Dictionary, avg: float) -> Array:
	var out := []
	var ss: Dictionary = s.season_stats
	var top := LeagueSys.top_scorers(s, 1)
	if not top.is_empty() and top[0].get("me", false) and int(ss.g) > 0:
		out.append({"id": "artilheiro", "n": "ARTILHEIRO", "d": "%d gols na %s" % [ss.g, Data.stage(s.stage).n]})
	if int(ss.gm) >= 10 and avg >= 7.4:
		out.append({"id": "craque", "n": "CRAQUE DA TEMPORADA", "d": "Nota média %.2f" % avg})
	if int(s.age) <= 19 and int(ss.gm) >= 8 and avg >= 6.8:
		out.append({"id": "revelacao", "n": "REVELAÇÃO", "d": "Melhor jovem da temporada"})
	if int(ss["as"]) >= 6:
		out.append({"id": "garcom", "n": "REI DAS ASSISTÊNCIAS", "d": "%d assistências" % ss["as"]})
	if rec.get("champion", false):
		out.push_front({"id": "campeao", "n": "CAMPEÃO", "d": Data.stage(s.stage).n})
	for a in out:
		if a.id == "campeao": continue
		PlayerLogic.ch(s, {"rep": 3, "pop": 2}, "")
		PlayerLogic.gain_xp(s, 50)
		var aw: Array = s.get("awards", [])
		aw.append({"n": a.n, "seas": int(s.seas), "club": s.club})
		s.awards = aw
		NewsSys.add(s, "PRÊMIO: %s é eleito %s da temporada." % [s.n, String(a.n).to_lower()], "premio")
	return out

# ---------- Fim de temporada ----------
static func end_season(s: Dictionary) -> Dictionary:
	var pos := LeagueSys.position(s)
	var ss: Dictionary = s.season_stats
	var avg := float(ss.rs) / float(ss.gm) if int(ss.gm) > 0 else 0.0
	var champion := pos == 1
	var rec := {"seas": int(s.seas), "club": s.club, "stage": s.stage, "pos": pos, "gm": int(ss.gm), "g": int(ss.g), "as": int(ss["as"]), "avg": snappedf(avg, 0.01), "ovr0": PlayerLogic.base_ovr(s), "champion": champion, "objs": 0}
	if champion:
		s.league_titles = int(s.get("league_titles", 0)) + 1
		_title(s, LeagueSys.title(s))
		if s.lg.get("foreign", false): s.intl_titles = int(s.get("intl_titles", 0)) + 1
		NewsSys.add(s, "CAMPEÃO! O %s conquista a %s." % [s.club, Data.stage(s.stage).n], "premio")
	for ob in s.objectives:
		if objective_done(s, ob):
			rec.objs += 1
	if int(rec.objs) > 0:
		PlayerLogic.gain_xp(s, 60 * int(rec.objs))
		PlayerLogic.ch(s, {"coach": 3 * int(rec.objs)}, "Objetivos da temporada cumpridos")
	rec.awards = awards(s, rec, avg)
	rec.top = LeagueSys.top_scorers(s, 3)
	var dv := PlayerLogic.develop(s, int(ss.gm), avg)
	rec.ovr1 = dv.o1
	var hist: Array = s.get("hist", [])
	hist.append(rec)
	s.hist = hist
	# força dos clubes muda um pouco a cada ano
	var drift: Dictionary = s.get("drift", {})
	for c in Data.teams.league:
		drift[c.n] = clampi(int(drift.get(c.n, 0)) + GameManager.rng.randi_range(-2, 2), -6, 6)
	s.drift = drift
	# progressão na base
	var promoted := ""
	if s.stage == "sub17":
		s.stage = "sub20"; s.sal = 90; promoted = "Promovido ao Sub-20!"
	elif s.stage == "sub20":
		s.stage = "pro"; s.sal = 200; s.cy = 3; promoted = "Promovido ao time profissional!"
		s.squad = LeagueSys.make_squad(s, 62)
	if promoted != "":
		NewsSys.add(s, "%s: %s" % [s.n, promoted], "carreira")
	rec.promoted = promoted
	s.age = int(s.age) + 1
	s.seas = int(s.seas) + 1
	if s.stage == "pro" and not promoted.begins_with("Promovido ao time"):
		s.cy = next_contract_years(int(s.cy))
	if int(s.age) >= 38:
		LegacySys.retire(s)
		s.legacy.needs_farewell = true   # aos 38 a carreira acaba, mas a despedida acontece
	else:
		s.retire_offer = LegacySys.should_offer_retirement(s, rec)
	rec.board = BoardSys.evaluate(s, pos)
	ContinentalSys.qualify(s, pos)
	var d_end := int(s.day)
	setup(s)
	TransferSys.rebase_offers(s, d_end)   # v26.2
	if s.stage == "pro":
		if int(s.cy) <= 0: TransferSys.renewal_offer(s)
		TransferSys.gen_offers(s)
	AchievementSys.check(s)
	return rec
