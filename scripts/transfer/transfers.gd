class_name TransferSys
extends RefCounted
## Propostas, negociação, renovação e transferência (nacional e internacional).

static func R() -> float: return GameManager.rng.randf()

## Gera propostas (meio e fim de temporada). Portado de genOffers.
static func gen_offers(s: Dictionary) -> int:
	if s.stage != "pro" or s.get("retired", false):
		return 0
	var o := PlayerLogic.base_ovr(s)
	var sc := o + float(s.rep) * 0.4 + (float(s.lastR) - 6) * 2
	var offers: Array = s.get("offers", [])
	var n0 := offers.size()
	var pool := []
	if not s.lg.get("foreign", false):
		for t in s.lg.t:
			if t.n != s.club: pool.append({"n": t.n, "s": int(t.s), "intl": false})
	if o >= 78:
		for f in Data.teams.foreign:
			if f.n != s.club: pool.append({"n": f.n, "s": int(f.s), "intl": true, "pais": f.pais})
	# v19.1: clubes reais do Banco Mundial (ID permanente na proposta). Sorteio pequeno e coerente
	# com o nível do jogador: força simulada do clube perto da "cotação" dele.
	if o >= 70 and WorldDB.ready():
		var mine: Array = [String(s.get("club_wid", ""))]
		for x in offers: mine.append(String(x.get("wid", "")))
		var lvl := o + int(float(s.rep) / 10.0)   # nível do jogador na escala de força dos clubes
		var cand := WorldDB.offer_pool(lvl - 14, lvl + 2, mine)
		for _k in mini(3, cand.size()):
			var r: Array = cand[GameManager.rng.randi_range(0, cand.size() - 1)]
			var nm := String(r[WorldDB.I_SHORT])
			if nm == s.club or pool.any(func(p): return p.n == nm): continue
			pool.append({"n": nm, "s": int(r[WorldDB.I_STR]), "intl": true, "pais": WorldDB.country_name(String(r[WorldDB.I_CC])), "wid": String(r[WorldDB.I_ID])})
	for c in pool:
		if sc >= c.s - 8 and R() < 0.35 and offers.size() < 4 and not _has(offers, c.n):
			var sal := int(120 + (o - 40) * 18 + float(s.rep) * 10 + (c.s - 55) * 30)
			if s.get("agent", false): sal = int(sal * 1.1)
			var of := {"club": c.n, "s": c.s, "sal": maxi(sal, int(s.sal) + 50), "y": GameManager.rng.randi_range(2, 4), "intl": c.intl,
				"pais": c.get("pais", ""), "fee": PlayerLogic.market_value(s), "exp": int(s.day) + 14, "seas": int(s.seas)}
			if c.has("wid"): of["wid"] = c.wid
			offers.append(of)
	s.offers = offers
	var added := offers.size() - n0
	if added > 0:
		NewsSys.add(s, "%s recebe %d proposta(s) de outros clubes." % [s.n, added], "proposta")
		GameManager.toast("Nova proposta de transferência!", "proposta")
	return added

static func _has(offers: Array, club: String) -> bool:
	for x in offers:
		if x.club == club: return true
	return false

static func renewal_offer(s: Dictionary) -> void:
	if s.stage != "pro": return
	var offers: Array = s.get("offers", [])
	if _has(offers, s.club): return
	offers.push_front({"club": s.club, "s": int(s.lg.t[int(s.lg.ci)].s), "sal": int(float(s.sal) * 1.25) + 50, "y": 3, "intl": false, "renew": true,
		"fee": 0, "exp": int(s.day) + 30, "seas": int(s.seas)})
	s.offers = offers
	NewsSys.add(s, "O %s oferece renovação de contrato a %s." % [s.club, s.n], "contrato")

## v26.2: na virada da temporada o dia volta a 0. As propostas feitas na temporada que acabou (e as da
## diretoria, feitas no último dia) passam a contar o prazo na temporada nova. Antes ficavam para sempre.
static func rebase_offers(s: Dictionary, d_end: int) -> void:
	for x in s.get("offers", []):
		if int(x.get("seas", s.seas)) >= int(s.seas) - 1:
			x.exp = int(x.exp) - d_end
			x.seas = int(s.seas)

static func expire(s: Dictionary) -> void:
	s.offers = s.get("offers", []).filter(func(x): return int(x.exp) >= int(s.day) and int(x.get("seas", s.seas)) == int(s.seas))

# ---------- negociação ----------
## Teto secreto do clube: até quanto ele aceita pagar.
static func max_salary(s: Dictionary, of: Dictionary) -> int:
	if not of.has("base"): of.base = int(of.sal)
	var k := 1.15 + float(s.rep) / 400.0 + (0.1 if s.get("agent", false) else 0.0) + (0.05 if of.get("intl", false) else 0.0)
	return int(int(of.base) * k)

## Chance de o clube aceitar (mostrada ao jogador enquanto ele ajusta a proposta).
static func accept_chance(s: Dictionary, of: Dictionary, ask: int, years: int) -> float:
	var base := int(of.get("base", of.sal))
	var mx := max_salary(s, of)
	var ratio := clampf(float(ask - base) / maxf(1.0, float(mx - base)), -1.0, 1.6)
	var p := 0.95 - maxf(0.0, ratio) * 0.75
	var ideal := 4 if int(s.age) <= 24 else (2 if int(s.age) >= 30 else 3)
	p -= absi(years - ideal) * 0.06
	if ask > mx: p -= 0.25
	return clampf(p, 0.03, 0.97)

## Envia a proposta. O clube aceita, faz contraproposta ou (sem paciência) desiste.
static func propose(s: Dictionary, idx: int, ask: int, years: int) -> Dictionary:
	var of: Dictionary = s.offers[idx]
	if not of.has("base"): of.base = int(of.sal)
	if not of.has("rounds"): of.rounds = 3
	if of.get("agreed", false):
		return {"ok": true, "t": "Acordo já fechado. É só assinar."}
	var p := accept_chance(s, of, ask, years)
	of.rounds = int(of.rounds) - 1
	if R() < p:
		of.sal = ask
		of.y = years
		of.agreed = true
		return {"ok": true, "t": "%s ACEITA: € %d por semana, %d anos." % [String(of.club).to_upper(), ask, years]}
	if int(of.rounds) <= 0:
		if R() < 0.35:
			s.offers.remove_at(idx)
			return {"ok": false, "gone": true, "t": "O %s encerrou a negociação e retirou a proposta." % of.club}
		return {"ok": false, "t": "O %s não melhora mais: é pegar ou largar (€ %d, %d anos)." % [of.club, of.sal, of.y]}
	# v26.2: o clube contrapõe no meio do caminho até o teto, não direto no teto (pedido absurdo não compensa)
	var mx := max_salary(s, of)
	var counter := mini(mx, int((int(of.sal) + mini(ask, mx)) / 2.0))
	of.sal = maxi(int(of.sal), counter)
	return {"ok": false, "counter": true, "t": "Contraproposta do %s: € %d por semana, %d anos. (%d rodada(s) restante(s))" % [of.club, of.sal, of.y, of.rounds]}

## Atalho antigo (pedir +15%), mantido para compatibilidade.
static func negotiate(s: Dictionary, idx: int) -> Dictionary:
	var of: Dictionary = s.offers[idx]
	return propose(s, idx, int(int(of.sal) * 1.15), int(of.y))

static func accept(s: Dictionary, idx: int) -> Dictionary:
	var of: Dictionary = s.offers[idx]
	s.offers.remove_at(idx)
	if of.get("renew", false):
		s.sal = int(of.sal)
		s.cy = int(of.y)
		PlayerLogic.ch(s, {"coach": 4, "mor": 4}, "Renovou o contrato")
		NewsSys.add(s, "%s renova com o %s até %d." % [s.n, s.club, CalendarSys.FIRST_YEAR + int(s.seas) - 1 + int(of.y)], "contrato")
		return {"t": "Contrato renovado por %d anos." % of.y}
	var old: String = s.club
	s.club = of.club
	s.sal = int(of.sal)
	s.cy = int(of.y)
	s.transfers = int(s.get("transfers", 0)) + 1
	var hist: Array = s.get("clubs", [])
	hist.append({"n": of.club, "seas": int(s.seas)} if not of.has("wid") else {"n": of.club, "seas": int(s.seas), "wid": String(of.wid)})
	s.clubs = hist
	if of.has("wid"): s.club_wid = String(of.wid)
	else: s.erase("club_wid")
	if of.intl:
		s.intl = 1
		var keep_rd := int(s.lg.rd)
		s.lg = LeagueSys.make_world(String(of.wid), of.club) if of.has("wid") else LeagueSys.make(0, of.club, true)
		LeagueSys.catch_up(s, keep_rd)
	else:
		for k in s.lg.t.size():
			if s.lg.t[k].n == of.club:
				s.lg.ci = k
	# a carreira mexe na vida pessoal: mudar de país pede uma decisão do casal e mexe com os filhos
	var new_country: String = String(of.get("pais", "")) if of.intl else "Brasil"
	if new_country != String(s.get("pais_atual", "Brasil")):
		s.pais_atual = new_country
		if s.has("love") and LoveSys.has_partner(s): s.love.move = true
		if s.has("vida"):
			for k in s.vida.kids:
				k.rel = clampf(float(k.rel) - 5, 0, 100)
			if not (s.vida.kids as Array).is_empty():
				NewsSys.add(s, "A família de %s se prepara para a mudança: escola nova para as crianças." % s.n, "carreira")
	if ContinentalSys.active(s) and String(s.cont.get("club", "")) != s.club:
		s.cont.alive = false
	s.coach = 45.0
	s.captain = false
	RelationshipSys.ensure(s)
	s.rel.team = 45.0
	s.rel.captain = 45.0
	s.squad = LeagueSys.make_squad(s, int(of.s) - 4)
	s.offers = []
	RivalSys.ensure(s)
	NewsSys.add(s, "OFICIAL: %s deixa o %s e assina com o %s por %d anos." % [s.n, old, of.club, of.y], "mercado")
	CalendarSys.build(s, int(s.day) + 1)
	AchievementSys.check(s)
	return {"t": "Bem-vindo ao %s!" % of.club}

static func refuse(s: Dictionary, idx: int) -> void:
	var of: Dictionary = s.offers[idx]
	s.offers.remove_at(idx)
	if of.get("renew", false):
		PlayerLogic.ch(s, {"coach": -3}, "Recusou a renovação")
