class_name LoveSys
extends RefCounted
## NAMORO — 12 personagens (retrato + expressões), com nível de relacionamento (0–100), afinidade,
## confiança, humor e ciúmes. Nada avança sozinho: depende de conversas, encontros, presentes,
## tempo, carreira e dinheiro. Etapas: Conhecidos → Amizade → Interesse → Namoro → Relacionamento
## sério → Compromisso profundo, com pedido de namoro, noivado e casamento explícitos.
## Estados do casal: HARMONIA, ATENÇÃO, TENSÃO, CRISE, RECONCILIAÇÃO (nascem das decisões).
## O par atual também fica em s.life.rel / gf / love (compatível com eventos e telas antigas).

const MIN_AGE := 18
const ST_HARMONIA := "HARMONIA"
const ST_ATENCAO := "ATENÇÃO"
const ST_TENSAO := "TENSÃO"
const ST_CRISE := "CRISE"
const ST_RECON := "RECONCILIAÇÃO"

static func R() -> float: return GameManager.rng.randf()

static func abs_day(s: Dictionary) -> int:
	return (int(s.get("seas", 1)) - 1) * CalendarSys.season_length() + int(s.get("day", 0))

static func ensure(s: Dictionary) -> void:
	LifeSys.ensure(s)
	if not s.has("love") or not (s.love is Dictionary):
		s.love = {"cur": "", "stage": "", "contacts": {}, "ex": [], "since": 0, "last_talk": -99, "last_gift": -99,
			"last_meet": -99, "gift_streak": 0, "msg": {}, "date": {}, "wedding": {}, "hist": [], "talk_seen": [],
			"crisis_weeks": 0, "recon_until": -1, "week_touch": false, "kids_wish": 0}
		_migrate_legacy(s)
	if not s.love.has("kids_wish"): s.love.kids_wish = 0

## Save antigo: a namorada era só um nome (life.gf) e um número (life.love). Vira uma das 12
## personagens (pelo nome, se bater; senão uma escolhida pelo nome, mantendo o nome antigo).
static func _migrate_legacy(s: Dictionary) -> void:
	var L: Dictionary = s.life
	if not L.get("rel", false) or String(L.get("gf", "")) == "": return
	var old_name := String(L.gf)
	var gid := ""
	for g in Data.girls:
		if _plain(String(g.n)) == _plain(old_name): gid = g.id
	if gid == "" and Data.girls.size() > 0:
		gid = String(Data.girls[absi(old_name.hash()) % Data.girls.size()].id)
	if gid == "": return
	var c := contact(s, gid)
	if not _plain(String(Data.girl(gid).get("n", ""))) == _plain(old_name): c.nick = old_name
	if int(s.get("age", 16)) >= MIN_AGE:
		c.lvl = clampf(60.0 + float(L.get("love", 40)) * 0.3, 60.0, 90.0)
		c.trust = 60.0
		c.mood = 65.0
		s.love.cur = gid
		s.love.stage = "namoro"
		s.love.since = abs_day(s)
		_sync(s)
	else:
		# antes dos 18 o romance fica como amizade (sem punição)
		c.lvl = 35.0
		L.rel = false
		L.gf = ""
		L.love = 0

static func _plain(t: String) -> String:
	var a := "áàâãéêíóôõúçÁÀÂÃÉÊÍÓÔÕÚÇ"
	var b := "aaaaeeiooouc" + "aaaaeeiooouc"
	var out := ""
	for ch in t.to_lower():
		var i := a.find(ch)
		out += b[i] if i >= 0 else ch
	return out

static func adult(s: Dictionary) -> bool: return int(s.get("age", 16)) >= MIN_AGE

## Contato (cria com valores iniciais se não existir).
static func contact(s: Dictionary, gid: String) -> Dictionary:
	var cs: Dictionary = s.love.contacts
	if not cs.has(gid):
		var g := Data.girl(gid)
		cs[gid] = {"lvl": 12.0, "trust": 40.0, "mood": 60.0, "aff": 30.0, "jealous": float(g.get("jealous", 40)), "met": abs_day(s)}
	return cs[gid]

static func partner_id(s: Dictionary) -> String:
	ensure(s)
	return String(s.love.cur)

static func has_partner(s: Dictionary) -> bool: return partner_id(s) != ""

static func name_of(s: Dictionary, gid: String) -> String:
	var c: Dictionary = s.love.contacts.get(gid, {})
	if c.has("nick"): return String(c.nick)
	return String(Data.girl(gid).get("n", gid.capitalize()))

static func age_of(s: Dictionary, gid: String) -> int:
	return maxi(MIN_AGE, int(s.age) + int(Data.girl(gid).get("age", 1)))

## Etapa mostrada (o namoro precisa de pedido: sem ele, no máximo "Clima de romance").
static func stage_label(s: Dictionary, gid: String) -> String:
	var c := contact(s, gid)
	var lv := float(c.lvl)
	if gid == partner_id(s):
		match String(s.love.stage):
			"casado": return "Casamento"
			"noivo": return "Noivado"
		if lv >= 90: return "Compromisso profundo"
		if lv >= 75: return "Relacionamento sério"
		return "Namoro"
	if gid in s.love.ex: return "Ex-namorada"
	if lv >= 60: return "Clima de romance"
	if lv >= 40: return "Interesse"
	if lv >= 20: return "Amizade"
	return "Conhecidos"

static func stage_icon(s: Dictionary, gid: String) -> String:
	match stage_label(s, gid):
		"Casamento": return "casamento"
		"Noivado": return "noivado"
		"Namoro", "Relacionamento sério", "Compromisso profundo": return "namoro"
		"Ex-namorada": return "conhecidos"   # coração partido
		"Clima de romance", "Interesse": return "interesse"
	return "amizade"

## Estado do casal: nasce de humor e confiança (não é sorteado).
static func state(s: Dictionary) -> String:
	if not has_partner(s): return ""
	var c := contact(s, partner_id(s))
	if abs_day(s) <= int(s.love.recon_until): return ST_RECON
	var m := float(c.mood)
	var t := float(c.trust)
	if m >= 60 and t >= 55: return ST_HARMONIA
	if m >= 40: return ST_ATENCAO
	if m >= 22: return ST_TENSAO
	return ST_CRISE

static func state_color(st: String) -> Color:
	match st:
		ST_HARMONIA: return UI.GREEN
		ST_ATENCAO: return UI.GOLD
		ST_TENSAO: return Color("#ff8a3d")
		ST_CRISE: return UI.RED
		ST_RECON: return UI.BLUE
	return UI.MUTED

## Expressão do retrato conforme o momento.
static func expr(s: Dictionary, gid: String) -> String:
	var c := contact(s, gid)
	var m := float(c.mood)
	if gid == partner_id(s):
		if float(c.jealous) >= 70 and m < 55: return "ciumenta"
		if m < 25: return "brava"
		if m < 40: return "triste"
		if m >= 80 and float(c.lvl) >= 70: return "apaixonada"
	if m >= 70: return "feliz"
	return "normal"

## Aplica efeitos no contato (lvl/mood/trust/aff/jealous) e devolve o que mostrar no resultado.
static func apply(s: Dictionary, gid: String, fx: Dictionary, ctx: String = "") -> Dictionary:
	var c := contact(s, gid)
	var shown := {}
	for k in fx:
		var v := float(fx[k])
		if v == 0: continue
		match k:
			"lvl":
				# relacionamento: fora de um namoro não passa de 74 (precisa do pedido)
				var cap := 100.0 if gid == partner_id(s) else 74.0
				c.lvl = clampf(float(c.lvl) + v, 0.0, cap)
				shown["rel"] = v
			"mood":
				c.mood = clampf(float(c.mood) + v, 0.0, 100.0)
				shown["humor"] = v
			"trust":
				c.trust = clampf(float(c.trust) + v, 0.0, 100.0)
				shown["trust"] = v
			"aff":
				c.aff = clampf(float(c.aff) + v, 0.0, 100.0)
			"jealous":
				c.jealous = clampf(float(c.jealous) + v, 0.0, 100.0)   # (não aparece no resumo: subir ciúme não é "ganho")
	if gid == partner_id(s):
		s.love.week_touch = true
		_sync(s)
		if ctx != "" and shown.has("rel"): RelationshipSys.log_change(s, "love", float(shown.rel), ctx)
	return shown

## Mantém s.life.rel/gf/love iguais ao par atual (eventos e telas antigas leem dali).
static func _sync(s: Dictionary) -> void:
	var L: Dictionary = s.life
	var gid := String(s.love.cur)
	if gid == "":
		L.rel = false
		L.gf = ""
		L.love = 0
		return
	L.rel = true
	L.gf = name_of(s, gid)
	L.love = float(contact(s, gid).lvl)

## Mudanças feitas pelo código antigo (RelationshipSys.change("love")) voltam para o contato.
static func pull_legacy(s: Dictionary) -> void:
	ensure(s)
	if has_partner(s):
		contact(s, partner_id(s)).lvl = clampf(float(s.life.love), 0, 100)

static func _hist(s: Dictionary, t: String) -> void:
	var h: Array = s.love.hist
	h.push_front({"t": t, "d": CalendarSys.date_str(s)})
	if h.size() > 30: h.resize(30)

static func _pers_mod(gid: String, opt: Dictionary) -> Dictionary:
	var fx: Dictionary = (opt.get("fx", {}) as Dictionary).duplicate()
	var p: String = Data.girl(gid).get("pers", "")
	var pm: Dictionary = (opt.get("p", {}) as Dictionary).get(p, {})
	for k in pm: fx[k] = float(fx.get(k, 0)) + float(pm[k])
	return fx

# ---------------------------------------------------------------- conhecer
## Conhecer alguém novo (uma por dia). ctx: "festa" | "redes" | "academia" | "evento".
static func meet(s: Dictionary, ctx: String = "festa") -> Dictionary:
	ensure(s)
	if not adult(s):
		return {"title": "Ainda não", "text": "Foco na base: a vida amorosa abre aos 18 anos.", "fx": {}, "expr": "pensativo"}
	var known: Dictionary = s.love.contacts
	var pool := []
	for g in Data.girls:
		if not known.has(g.id): pool.append(g)
	if pool.is_empty():
		return {"title": "Agenda cheia", "text": "Você já conhece todo mundo por aqui.", "fx": {}, "expr": "neutro"}
	var g: Dictionary = pool[GameManager.rng.randi() % pool.size()]
	var c := contact(s, g.id)
	c.lvl = 14.0 + R() * 10.0 + float(s.pop) * 0.08
	s.love.last_meet = abs_day(s)
	var where: String = {"festa": "numa festa de aniversário", "redes": "pelas redes sociais", "academia": "na academia", "evento": "num evento do clube"}.get(ctx, "por acaso")
	s.life.gf = String(g.n) if not has_partner(s) else s.life.gf
	return {"title": "Você conheceu %s" % g.n, "text": "Vocês se conheceram %s. %s, %d anos, %s. Ela salvou seu número." % [where, g.n, age_of(s, g.id), String(g.prof).to_lower()],
		"fx": {}, "expr": "feliz", "girl": g.id}

# ---------------------------------------------------------------- conversar
static func can_talk(s: Dictionary) -> bool:
	ensure(s)
	return int(s.love.last_talk) != abs_day(s)

## Escolhe uma conversa que faça sentido agora (contexto: quem é ela, último jogo, crise...).
static func pick_talk(s: Dictionary, gid: String) -> Dictionary:
	ensure(s)
	var dating := gid == partner_id(s)
	var married := dating and String(s.love.stage) == "casado"
	var c := contact(s, gid)
	var lm: Dictionary = s.get("last_match", {})
	var recent := int(lm.get("day", -9)) >= int(s.day) - 1 and lm.has("sc")
	var res := ""
	if recent: res = "after_win" if int(lm.sc[0]) > int(lm.sc[1]) else ("after_loss" if int(lm.sc[0]) < int(lm.sc[1]) else "")
	var wants := []
	if dating and state(s) == ST_CRISE: wants = ["crisis"]
	elif dating and float(c.jealous) >= 65 and float(s.pop) >= 35 and R() < 0.5: wants = ["jealous"]
	elif dating and res != "": wants = [res]
	var seen: Array = s.love.get("talk_seen", [])
	var cand := []
	for t in Data.talks:
		var w := String(t.get("when", "any"))
		var ok := false
		if wants.size() > 0: ok = w in wants
		elif not dating: ok = w in ["contact", "any"]
		elif married: ok = w in ["dating", "married", "any"]
		else: ok = w in ["dating", "any"]
		if ok and float(c.lvl) < float(t.get("min", 0)): ok = false
		if ok: cand.append(t)
	if cand.is_empty():
		for t in Data.talks:
			if String(t.get("when", "any")) in (["dating", "any"] if dating else ["contact", "any"]): cand.append(t)
	var fresh := cand.filter(func(t): return not (String(t.id) in seen))
	if fresh.size() > 0: cand = fresh
	return cand[GameManager.rng.randi() % cand.size()] if cand.size() > 0 else {}

static func talk(s: Dictionary, gid: String, t: Dictionary, idx: int) -> Dictionary:
	ensure(s)
	var o: Dictionary = t.o[clampi(idx, 0, t.o.size() - 1)]
	var fx := _pers_mod(gid, o)
	var shown := apply(s, gid, fx, "Conversa: " + String(o.t))
	s.love.last_talk = abs_day(s)
	var seen: Array = s.love.talk_seen
	seen.append(String(t.id))
	s.love.talk_seen = seen.slice(-8)
	if String(t.get("when", "")) == "crisis" and float(fx.get("mood", 0)) > 0:
		s.love.recon_until = abs_day(s) + 7
		_hist(s, "Reconciliação depois de uma crise")
	var good := float(fx.get("mood", 0)) + float(fx.get("lvl", 0)) * 2 + float(fx.get("trust", 0)) >= 2
	PlayerLogic.ch(s, {"mor": 1 if good else -1}, "")
	return {"title": name_of(s, gid), "text": "\"%s\"" % String(o.get("r", "...")).trim_prefix("\"").trim_suffix("\""), "fx": shown, "expr": "feliz" if good else "pensativo", "girl": gid}

# ---------------------------------------------------------------- encontros
static func is_folga(s: Dictionary) -> bool:
	return GameManager.today().t == CalendarSys.FOLGA

static func date_list(s: Dictionary, gid: String) -> Array:
	var c := contact(s, gid)
	var out := []
	for d in Data.life.dates:
		var dd: Dictionary = d.duplicate()
		dd.ok = float(s.money) >= float(d.cost) and float(c.lvl) >= float(d.get("min_lvl", 0))
		dd.liked = String(d.id) in Data.girl(gid).get("likes", [])
		out.append(dd)
	return out

## Encontro: só em dia de FOLGA (o calendário manda). Caro não é sinônimo de melhor: o que conta
## é o que ela gosta, a personalidade e o momento do casal.
static func go_date(s: Dictionary, gid: String, did: String) -> Dictionary:
	ensure(s)
	var d := Data.life_item("dates", did)
	if d.is_empty(): return {}
	if float(s.money) < float(d.cost):
		return {"title": "Sem dinheiro", "text": "Esse programa custa %s." % FinanceSys.fmt(float(d.cost)), "fx": {}, "expr": "pensativo"}
	var g := Data.girl(gid)
	var liked: bool = did in g.get("likes", [])
	var k := 1.5 if liked else 0.85
	var p := String(g.get("pers", ""))
	if p in ["timida", "familia"] and float(d.cost) >= 200: k *= 0.75     # acha exagerado
	if p == "vaidosa" and float(d.cost) >= 200: k *= 1.25
	var c := contact(s, gid)
	if float(c.lvl) < 30 and did == "viagem": k *= 0.5
	var fx := {"lvl": round(float(d.lvl) * k), "mood": round(float(d.mood) * k), "trust": float(d.trust)}
	s.money = float(s.money) - float(d.cost)
	FinanceSys.record(s, -float(d.cost), "Encontro: " + String(d.n))
	var shown := apply(s, gid, fx, "Encontro: " + String(d.n))
	PlayerLogic.ch(s, {"en": int(d.get("en", 0)), "mor": 2}, "")
	s.life.happy = clampf(float(s.life.happy) + 5, 0, 100)
	s.life.dates = int(s.life.get("dates", 0)) + 1
	if String(s.love.date.get("gid", "")) == gid: s.love.date = {}
	if int(s.life.dates) == 1 or did == "viagem": _hist(s, "%s com %s" % [String(d.n), name_of(s, gid)])
	shown["money"] = -float(d.cost)
	var line := "Ela adorou! Era exatamente o que ela queria." if liked else ("Foi bom, mas ela já pensa num programa diferente." if k < 1 else "Uma noite agradável.")
	return {"title": "%s com %s" % [String(d.n), name_of(s, gid)], "text": line, "fx": shown, "expr": "feliz", "girl": gid}

## Marca o encontro no próximo dia de FOLGA (aparece no calendário com um coração).
static func schedule_date(s: Dictionary, gid: String, did: String) -> int:
	ensure(s)
	for i in range(int(s.day) + (0 if is_folga(s) else 1), s.cal.size()):
		if s.cal[i].t == CalendarSys.FOLGA and not (i == int(s.day) and GameManager.today().done):
			s.love.date = {"gid": gid, "id": did, "day": i}
			return i
	return -1

# ---------------------------------------------------------------- presentes
static func gift(s: Dictionary, gid: String, iid: String) -> Dictionary:
	ensure(s)
	var it := Data.life_item("gifts", iid)
	if it.is_empty() or float(s.money) < float(it.cost):
		return {"title": "Sem dinheiro", "text": "Não dá para comprar agora.", "fx": {}, "expr": "pensativo"}
	var g := Data.girl(gid)
	var liked: bool = iid in g.get("gifts", [])
	var k := 1.6 if liked else 1.0
	# presentes seguidos perdem o efeito
	var gap := abs_day(s) - int(s.love.last_gift)
	s.love.gift_streak = (int(s.love.gift_streak) + 1) if gap < 7 else 0
	k /= 1.0 + float(s.love.gift_streak) * 0.6
	if String(g.get("pers", "")) in ["timida", "independente"] and float(it.cost) >= 1200: k *= 0.7
	var fx := {"lvl": round(float(it.lvl) * k), "mood": round(float(it.mood) * k)}
	s.money = float(s.money) - float(it.cost)
	FinanceSys.record(s, -float(it.cost), "Presente: " + String(it.n))
	s.love.last_gift = abs_day(s)
	var shown := apply(s, gid, fx, "Presente: " + String(it.n))
	if float(it.cost) >= 1000: _hist(s, "Presente especial (%s)" % String(it.n))
	shown["money"] = -float(it.cost)
	var line := "Ela amou! \"Como você sabia?\"" if liked else ("\"De novo? Obrigada...\"" if int(s.love.gift_streak) >= 2 else "Ela agradece com um sorriso.")
	return {"title": "Presente para %s" % name_of(s, gid), "text": line, "fx": shown, "expr": "feliz", "girl": gid}

# ---------------------------------------------------------------- pedidos e casamento
static func can_ask_out(s: Dictionary, gid: String) -> bool:
	return adult(s) and not has_partner(s) and float(contact(s, gid).lvl) >= 55 and not (gid in s.love.ex and float(contact(s, gid).trust) < 50)

static func ask_out(s: Dictionary, gid: String) -> Dictionary:
	ensure(s)
	var c := contact(s, gid)
	var ch := clampf(0.3 + (float(c.lvl) - 55) * 0.025 + (float(c.trust) - 45) * 0.01 + float(s.pop) * 0.002, 0.1, 0.95)
	if R() < ch:
		s.love.cur = gid
		s.love.stage = "namoro"
		s.love.since = abs_day(s)
		s.love.crisis_weeks = 0
		c.lvl = maxf(float(c.lvl), 60.0)
		c.mood = minf(100.0, float(c.mood) + 12)
		s.love.ex.erase(gid)
		_sync(s)
		_hist(s, "Início do namoro com %s" % name_of(s, gid))
		NewsSys.add(s, "%s assume namoro com %s." % [s.n, name_of(s, gid)], "polemica")
		PlayerLogic.ch(s, {"mor": 5}, "")
		s.life.happy = clampf(float(s.life.happy) + 10, 0, 100)
		return {"title": "Vocês estão namorando!", "text": "%s diz sim com um sorriso enorme." % name_of(s, gid), "fx": {"mor": 5}, "expr": "comemorando", "girl": gid}
	apply(s, gid, {"mood": -6, "lvl": -3})
	return {"title": "Ainda não...", "text": "\"Gosto de você, mas quero ir com calma.\" Talvez com mais tempo e confiança.", "fx": {"rel": -3}, "expr": "triste", "girl": gid}

static func since_days(s: Dictionary) -> int: return abs_day(s) - int(s.love.since)

static func can_propose(s: Dictionary) -> bool:
	if String(s.love.stage) != "namoro": return false
	var c := contact(s, partner_id(s))
	return float(c.lvl) >= 85 and float(c.trust) >= 70 and since_days(s) >= 90

static func propose(s: Dictionary, ring: int) -> Dictionary:
	ensure(s)
	var rg: Dictionary = Data.life.rings[clampi(ring, 0, Data.life.rings.size() - 1)]
	if float(s.money) < float(rg.cost): return {"title": "Sem dinheiro", "text": "O anel custa %s." % FinanceSys.fmt(float(rg.cost)), "fx": {}, "expr": "pensativo"}
	s.money = float(s.money) - float(rg.cost)
	FinanceSys.record(s, -float(rg.cost), "Anel de noivado")
	var gid := partner_id(s)
	var c := contact(s, gid)
	var ch := clampf(0.55 + (float(c.lvl) - 85) * 0.03 + (float(c.trust) - 70) * 0.015 + ring * 0.05, 0.3, 0.97)
	if String(Data.girl(gid).get("pers", "")) == "independente": ch -= 0.15
	if R() < ch:
		s.love.stage = "noivo"
		apply(s, gid, {"mood": 15, "lvl": 4})
		_hist(s, "Noivado (%s)" % String(rg.n))
		NewsSys.add(s, "%s pede %s em casamento. Ela disse SIM!" % [s.n, name_of(s, gid)], "premio")
		PlayerLogic.ch(s, {"mor": 8}, "")
		s.life.happy = clampf(float(s.life.happy) + 12, 0, 100)
		return {"title": "ELA DISSE SIM!", "text": "Um momento inesquecível. Vocês estão noivos.", "fx": {"mor": 8, "money": -float(rg.cost)}, "expr": "comemorando", "girl": gid}
	apply(s, gid, {"mood": -5})
	return {"title": "\"Ainda não estou pronta...\"", "text": "Ela guarda o anel com carinho, mas pede mais tempo.", "fx": {"money": -float(rg.cost)}, "expr": "triste", "girl": gid}

## Casamento: escolhe o tipo e a data cai num dia de FOLGA daqui a pelo menos 2 semanas.
static func plan_wedding(s: Dictionary, wid: String) -> Dictionary:
	ensure(s)
	var w := Data.life_item("weddings", wid)
	if w.is_empty() or String(s.love.stage) != "noivo": return {}
	if float(s.money) < float(w.cost): return {"title": "Sem dinheiro", "text": "Esse casamento custa %s." % FinanceSys.fmt(float(w.cost)), "fx": {}, "expr": "pensativo"}
	var day := -1
	for i in range(int(s.day) + 14, s.cal.size()):
		if s.cal[i].t == CalendarSys.FOLGA:
			day = i
			break
	if day < 0: return {"title": "Sem data", "text": "Não há data livre nesta temporada. Planeje na próxima.", "fx": {}, "expr": "pensativo"}
	s.money = float(s.money) - float(w.cost)
	FinanceSys.record(s, -float(w.cost), "Casamento: " + String(w.n))
	s.love.wedding = {"id": wid, "day": day, "seas": int(s.seas)}
	_hist(s, "Casamento marcado (%s)" % CalendarSys.date_str(s, day))
	return {"title": "Casamento marcado!", "text": "%s em %s, com %d convidados." % [String(w.n), CalendarSys.long_date(s, day), int(w.guests)], "fx": {"money": -float(w.cost)}, "expr": "feliz", "girl": partner_id(s)}

## Chamado na chegada de cada dia: casamento, encontro marcado, aniversário dela.
static func daily(s: Dictionary) -> Dictionary:
	ensure(s)
	var V: Dictionary = s.love
	var out := {}
	if not V.wedding.is_empty() and int(V.wedding.get("seas", 0)) == int(s.seas) and int(V.wedding.day) == int(s.day) and String(V.stage) == "noivo":
		var w := Data.life_item("weddings", String(V.wedding.id))
		V.stage = "casado"
		V.wedding = {}
		apply(s, partner_id(s), {"mood": 20, "lvl": 6, "trust": 6})
		s.life.happy = clampf(float(s.life.happy) + float(w.get("happy", 10)), 0, 100)
		PlayerLogic.ch(s, {"mor": 10, "pop": float(w.get("pop", 1))}, "")
		RelationshipSys.change(s, "family", 8, "Casamento")
		_hist(s, "Casamento com %s" % name_of(s, partner_id(s)))
		NewsSys.add(s, "%s se casa com %s em uma cerimônia emocionante." % [s.n, name_of(s, partner_id(s))], "premio")
		out = {"title": "O GRANDE DIA", "text": "Diante de %d convidados, você e %s dizem SIM. Agora são marido e mulher." % [int(w.get("guests", 50)), name_of(s, partner_id(s))], "fx": {"mor": 10}, "expr": "comemorando", "girl": partner_id(s)}
	# encontro marcado que passou sem acontecer
	if not V.date.is_empty() and int(V.date.day) < int(s.day):
		var gid := String(V.date.gid)
		if V.contacts.has(gid):
			apply(s, gid, {"mood": -10, "trust": -5}, "Furou o encontro")
			NewsSys.add(s, "%s ficou chateada: o encontro marcado não aconteceu." % name_of(s, gid), "polemica")
			if gid == partner_id(s): PersonalSys.start_arg(s, "love", "você furou o encontro", 2)
		V.date = {}
	# aniversário dela (o dia da temporada vem dos dados)
	if has_partner(s):
		var bd := int(Data.girl(partner_id(s)).get("bday", -1))
		if bd == int(s.day) - 1 and int(V.get("bday_done", -1)) != int(s.seas):
			# o dia do aniversário passou: lembrou (conversa/presente/encontro no dia) ou esqueceu
			var touched := int(V.last_talk) == abs_day(s) - 1 or int(V.last_gift) == abs_day(s) - 1
			if not touched:
				apply(s, partner_id(s), {"mood": -15, "trust": -4}, "Esqueceu o aniversário dela")
				NewsSys.add(s, "%s esqueceu o aniversário de %s." % [s.n, name_of(s, partner_id(s))], "polemica")
				PersonalSys.start_arg(s, "love", "você esqueceu o aniversário dela", 2)
			else:
				apply(s, partner_id(s), {"mood": 10, "lvl": 3}, "Lembrou do aniversário dela")
			V.bday_done = int(s.seas)
	return out

static func birthday_in(s: Dictionary) -> int:
	if not has_partner(s): return -1
	var bd := int(Data.girl(partner_id(s)).get("bday", -1))
	return bd - int(s.day) if bd >= int(s.day) else -1

# ---------------------------------------------------------------- término e reconciliação
static func breakup(s: Dictionary, by_player: bool, why: String = "") -> Dictionary:
	ensure(s)
	var gid := partner_id(s)
	if gid == "": return {}
	# casamento atravessa as crises (afeta felicidade e família, mas não termina por aqui)
	if String(s.love.stage) == "casado": return {}
	var nm := name_of(s, gid)
	var c := contact(s, gid)
	c.lvl = clampf(float(c.lvl) * 0.5, 15, 45)
	c.mood = 30.0
	var ex: Array = s.love.ex
	if not gid in ex: ex.append(gid)
	s.love.cur = ""
	s.love.stage = ""
	s.love.date = {}
	s.love.wedding = {}
	s.love.crisis_weeks = 0
	_sync(s)
	_hist(s, "Fim do relacionamento com %s" % nm)
	PlayerLogic.ch(s, {"mor": -6 if by_player else -9}, "")
	s.life.happy = clampf(float(s.life.happy) - (10 if by_player else 15), 0, 100)
	NewsSys.add(s, "%s e %s terminam o relacionamento%s." % [s.n, nm, (": " + why) if why != "" else ""], "polemica")
	return {"title": "Fim do relacionamento", "text": ("Você termina com %s. Dói, mas foi uma decisão sua." % nm) if by_player else ("%s termina com você. %s" % [nm, why]), "fx": {"mor": -6 if by_player else -9}, "expr": "triste", "girl": gid}

static func can_reconcile(s: Dictionary, gid: String) -> bool:
	return adult(s) and not has_partner(s) and gid in s.love.ex and float(contact(s, gid).trust) >= 35 and float(contact(s, gid).lvl) >= 35

static func reconcile(s: Dictionary, gid: String) -> Dictionary:
	var c := contact(s, gid)
	if R() < 0.35 + (float(c.trust) - 35) * 0.02:
		s.love.ex.erase(gid)
		s.love.cur = gid
		s.love.stage = "namoro"
		s.love.since = abs_day(s)
		c.lvl = maxf(float(c.lvl), 60.0)
		c.mood = 55.0
		s.love.recon_until = abs_day(s) + 14
		_sync(s)
		_hist(s, "Reconciliação com %s" % name_of(s, gid))
		return {"title": "Uma nova chance", "text": "Vocês conversam com calma e decidem tentar de novo.", "fx": {"mor": 4}, "expr": "feliz", "girl": gid}
	apply(s, gid, {"trust": -3})
	return {"title": "\"Não dá mais.\"", "text": "%s prefere seguir em frente por enquanto." % name_of(s, gid), "fx": {}, "expr": "triste", "girl": gid}

# ---------------------------------------------------------------- mensagens e semana
## Mensagem da parceira (uma por vez): responder pela tela de Relacionamentos.
static func pending_msg(s: Dictionary) -> Dictionary:
	ensure(s)
	return s.love.msg

static func answer_msg(s: Dictionary, idx: int) -> Dictionary:
	var m: Dictionary = s.love.msg
	if m.is_empty(): return {}
	var t: Dictionary = {}
	for x in Data.talks:
		if String(x.id) == String(m.tid): t = x
	s.love.msg = {}
	if t.is_empty() or not has_partner(s): return {}
	var r := talk(s, partner_id(s), t, idx)
	s.love.last_talk = -99   # responder mensagem não gasta a conversa do dia
	return r

## Fechamento da semana: tempo sem atenção, ciúmes, crise e mensagens.
static func weekly(s: Dictionary) -> void:
	ensure(s)
	pull_legacy(s)
	var V: Dictionary = s.love
	if not has_partner(s):
		return
	var gid := partner_id(s)
	var c := contact(s, gid)
	var married := String(V.stage) == "casado"
	if not V.week_touch:
		apply(s, gid, {"mood": -7 if not married else -4, "lvl": -1.5})
	else:
		apply(s, gid, {"mood": 1})
	V.week_touch = false
	# fama x ciúmes (só se ela já é ciumenta e você está em evidência)
	if float(s.pop) >= 40 and float(c.jealous) >= 50 and R() < 0.2:
		apply(s, gid, {"jealous": 4, "mood": -3})
	# mensagem da semana (se não houver uma esperando)
	if V.msg.is_empty() and R() < 0.75:
		var t := pick_talk(s, gid)
		if not t.is_empty(): V.msg = {"tid": String(t.id), "d": CalendarSys.date_str(s)}
	# crise prolongada: namoro/noivado podem acabar (casamento atravessa a crise)
	if state(s) == ST_CRISE:
		V.crisis_weeks = int(V.crisis_weeks) + 1
		if V.crisis_weeks >= 3 and not married:
			breakup(s, false, "Falta de tempo e de atenção")
			return
	else:
		V.crisis_weeks = 0
	# felicidade do jogador acompanha o relacionamento
	var st := state(s)
	if st == ST_HARMONIA: s.life.happy = clampf(float(s.life.happy) + 1, 0, 100)
	elif st == ST_CRISE: s.life.stress = clampf(float(s.life.stress) + 3, 0, 100)
	_sync(s)

## Transferência para outro país: decisão do casal.
static func move_options(s: Dictionary) -> Array:
	if not has_partner(s): return []
	var lv := float(contact(s, partner_id(s)).lvl)
	var o := [{"id": "junto", "t": "Convidar para ir junto", "ok": lv >= 75 or String(s.love.stage) in ["noivo", "casado"]},
		{"id": "distancia", "t": "Namoro à distância", "ok": true}, {"id": "terminar", "t": "Terminar antes da mudança", "ok": String(s.love.stage) != "casado"}]
	return o

static func move_choice(s: Dictionary, id: String) -> Dictionary:
	s.love.move = false
	var gid := partner_id(s)
	# a decisão respeita o momento do casal (mesma regra dos botões da tela)
	for o in move_options(s):
		if String(o.id) == id and not o.ok: id = "distancia"
	match id:
		"junto":
			apply(s, gid, {"mood": 8, "trust": 6, "lvl": 3}, "Foi junto na mudança")
			_hist(s, "%s se muda com você" % name_of(s, gid))
			return {"title": "Juntos na mudança", "text": "%s aceita ir com você. Uma nova vida começa." % name_of(s, gid), "fx": {"mor": 3}, "expr": "feliz", "girl": gid}
		"distancia":
			apply(s, gid, {"mood": -8, "trust": -2}, "Namoro à distância")
			return {"title": "Namoro à distância", "text": "Chamadas de vídeo e saudade. Vai exigir atenção toda semana.", "fx": {}, "expr": "pensativo", "girl": gid}
		"terminar":
			return breakup(s, true, "a mudança de país")
	return {}
