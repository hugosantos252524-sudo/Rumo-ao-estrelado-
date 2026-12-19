class_name LifeSys
extends RefCounted
## Vida pessoal: folga, namorada, família, casa, felicidade e estresse.

static func ensure(s: Dictionary) -> void:
	if not s.has("life"):
		s.life = {"rel": false, "gf": "", "love": 0, "happy": 60, "stress": 25, "home": 1, "dates": 0}

## Atividades possíveis num dia de FOLGA.
static func folga_options(s: Dictionary) -> Array:
	ensure(s)
	var o := [
		{"id": "descansar", "t": "Descansar em casa", "d": "+20 energia"},
		{"id": "familia", "t": "Visitar a família", "d": "Família +6 · felicidade +6"},
		{"id": "amigos", "t": "Sair com os companheiros", "d": "Companheiros +5 · −€ 120"},
		{"id": "redes", "t": "Postar nas redes sociais", "d": "Popularidade e seguidores"},
		{"id": "extra", "t": "Treino extra por conta própria", "d": "+XP · risco de lesão"},
	]
	LoveSys.ensure(s)
	if LoveSys.has_partner(s):
		var dd: Dictionary = s.love.date
		var nm := LoveSys.name_of(s, LoveSys.partner_id(s))
		if not dd.is_empty() and int(dd.day) == int(s.day):
			o.insert(0, {"id": "encontro", "t": "Encontro marcado com %s" % nm, "d": String(Data.life_item("dates", String(dd.id)).get("n", "Encontro")) + " · escolha o programa"})
		else:
			o.insert(1, {"id": "encontro", "t": "Encontro com %s" % nm, "d": "Escolha o programa: café, cinema, praia, jantar..."})
	elif LoveSys.adult(s):
		o.append({"id": "conhecer", "t": "Sair para conhecer pessoas", "d": "Festa com amigos · −€ 60"})
	if s.has("vida") and not (s.vida.kids as Array).is_empty():
		o.insert(1, {"id": "familia_casa", "t": "Dia com a família", "d": "Filhos e parceira · felicidade"})
	return o

static func folga(s: Dictionary, id: String, p: Dictionary = {}) -> Dictionary:
	ensure(s)
	var L: Dictionary = s.life
	match id:
		"descansar":
			PlayerLogic.ch(s, {"en": 20}, "")
			L.stress = clampf(float(L.stress) - 8, 0, 100)
			return {"title": "Dia de descanso", "text": "Sofá, série e sono em dia.", "fx": {"en": 20}, "expr": "feliz"}
		"encontro":
			# a tela escolhe o programa (LoveSys.go_date); sem escolha, um jantar simples em casa
			var did := String(p.get("date", s.love.date.get("id", "casa") if not s.love.date.is_empty() else "casa"))
			return LoveSys.go_date(s, LoveSys.partner_id(s), did)
		"conhecer":
			if float(s.money) < 60:   # v26.2: não deixa o saldo negativo
				return {"title": "Sem dinheiro", "text": "Sair para conhecer gente custa € 60.", "blocked": true, "fx": {}, "expr": "pensativo"}
			s.money = float(s.money) - 60
			FinanceSys.record(s, -60, "Saída com amigos")
			PlayerLogic.ch(s, {"mor": 2, "en": -4}, "")
			var mt := LoveSys.meet(s, "festa")
			if mt.get("fx") is Dictionary: mt.fx["money"] = -60   # v26.2: o cartão mostra o custo
			return mt
		"familia_casa":
			VidaSys.ensure(s)
			s.vida.fam_last = -99
			return VidaSys.family_action(s, "filhos")
		"familia":
			RelationshipSys.change(s, "family", 6, "Visitou a família na folga")
			L.happy = clampf(float(L.happy) + 6, 0, 100)
			L.stress = clampf(float(L.stress) - 6, 0, 100)
			PlayerLogic.ch(s, {"mor": 2, "en": 8}, "")
			return {"title": "Almoço em família", "text": "A comida da mãe e o orgulho do pai recarregam qualquer um.", "fx": {"mor": 2, "en": 8}, "expr": "feliz"}
		"amigos":
			if float(s.money) < 120:   # v26.2: não deixa o saldo negativo
				return {"title": "Sem dinheiro", "text": "A saída com o elenco custa € 120.", "blocked": true, "fx": {}, "expr": "pensativo"}
			s.money = float(s.money) - 120
			FinanceSys.record(s, -120, "Saída com o elenco")
			RelationshipSys.change(s, "team", 5, "Saiu com os companheiros")
			PlayerLogic.ch(s, {"mor": 3, "en": -4}, "")
			if not LoveSys.has_partner(s) and LoveSys.adult(s) and GameManager.rng.randf() < 0.25:
				var mr := LoveSys.meet(s, "festa")
				return {"title": "Noite com o elenco", "text": "No meio da noite você conhece %s. Vocês trocam contato." % String(Data.girl(String(mr.get("girl", ""))).get("n", "alguém")), "fx": {"mor": 3, "money": -120}, "expr": "feliz", "girl": mr.get("girl", "")}
			return {"title": "Noite com o elenco", "text": "Risadas, histórias de vestiário e um grupo mais unido.", "fx": {"mor": 3, "en": -4, "money": -120}, "expr": "feliz"}
		"redes":
			return SocialSys.post(s)
		"extra":
			var k: String = PlayerLogic.pick(Data.attr_keys())
			var r := TrainingSys.train(s, k, 1)
			r.title = "Treino extra: " + Data.attr_name(k)
			return r
	return {"title": "Folga", "text": "Dia tranquilo.", "fx": {}, "expr": "neutro"}

## Eventos antigos ("começar relacionamento"): agora é CONHECER alguém (o namoro precisa de pedido).
static func start_relationship(s: Dictionary, _name: String = "") -> void:
	ensure(s)
	if LoveSys.has_partner(s) or not LoveSys.adult(s): return
	var r := LoveSys.meet(s, "evento")
	var gid := String(r.get("girl", ""))
	if gid != "":
		LoveSys.apply(s, gid, {"lvl": 14, "mood": 6})
		NewsSys.add(s, "%s é visto conversando com %s." % [s.n, LoveSys.name_of(s, gid)], "polemica")

## Efeitos semanais da vida pessoal (portado do adv da versão HTML).
static func weekly(s: Dictionary) -> void:
	ensure(s)
	var L: Dictionary = s.life
	if float(L.happy) >= 70:
		PlayerLogic.ch(s, {"mor": 1, "conf": 0.5}, "")
	if float(L.stress) >= 70:
		PlayerLogic.ch(s, {"mor": -2, "en": -3}, "")
	L.stress = clampf(float(L.stress) + (2 if int(s.en) < 40 else -1), 0, 100)
	L.happy = clampf(float(L.happy) + (1 if float(s.mor) >= 60 else -1), 0, 100)
