class_name EventSys
extends RefCounted
## Eventos narrativos (dados em data/events/events.json): condição -> texto -> escolhas -> consequência.

static func eligible(s: Dictionary) -> Array:
	var out := []
	var seen: Array = s.get("seen", [])
	for e in Data.events.random:
		if seen.slice(-3).has(e.id): continue
		# conversa não se repete enquanto estiver entre os últimos 10 eventos
		if e.get("dlg", false) and (seen.has(e.id) or not DialogueSys.available(s, e)): continue
		if _cond(s, e.cond): out.append(e)
	return out

static func _cond(s: Dictionary, c: Dictionary) -> bool:
	var L: Dictionary = s.life
	var fl: Dictionary = s.get("flags", {})
	for k in c:
		# v21.5: histórias com ramos. "flag:x" exige a marca x (deixada por uma escolha anterior)
		# e "noflag:x" exige que ela não exista.
		if String(k).begins_with("flag:"):
			if not fl.has(String(k).substr(5)): return false
			continue
		if String(k).begins_with("noflag:"):
			if fl.has(String(k).substr(7)): return false
			continue
		if not _ok(s, L, k, float(c[k])):
			return false
	return true

## v21.5: o evento continua uma história (tem condição "flag:")?
static func is_chain(e: Dictionary) -> bool:
	for k in e.get("cond", {}):
		if String(k).begins_with("flag:"): return true
	return false

static func _ok(s: Dictionary, L: Dictionary, k: String, v: float) -> bool:
	match k:
		"coach_lt": return float(s.coach) < v
		"no_rel": return not L.rel and int(s.age) >= LoveSys.MIN_AGE
		"rel": return bool(L.rel)
		"love_gte": return float(L.love) >= v
		"pop_gte": return float(s.pop) >= v
		"rep_gte": return float(s.rep) >= v
		"gm_gte": return int(s.gm) >= v
		"age_lte": return int(s.age) <= v
		"coach_gte": return float(s.coach) >= v
		"money_gte": return float(s.money) >= v
		# v21.1 (Fase 9): conversas com rival, diretoria e patrocinador
		"rv": return s.has("rv") and not (s.rv as Dictionary).is_empty()
		"heat_gte": return int(s.get("rv", {}).get("heat", 0)) >= v
		"sp": return not (s.get("sp", []) as Array).is_empty()
		"pro": return String(s.get("stage", "")) == "pro"
		"board_lt": return s.has("board") and float(s.board.get("conf", 60)) < v
		"board_gte": return s.has("board") and float(s.board.get("conf", 60)) >= v
	return true

const FOLLOW_SHARE := 0.75  # conversa de retorno de promessa
const DLG_SHARE := 0.35     # conversa comum com memória
const CHAIN_SHARE := 0.6    # v21.5: capítulo seguinte de uma história com ramos

static func roll(s: Dictionary, chance: float = 0.6) -> Dictionary:
	var el := eligible(s)
	if el.is_empty() or GameManager.rng.randf() >= chance: return {}
	# v20.3: conversa que continua uma promessa (cobrança, elogio, lembrete) tem prioridade;
	# as outras conversas têm uma fatia fixa, para não se perderem no meio dos eventos comuns.
	var fol := el.filter(func(x): return x.get("follow", false))
	var dlg := el.filter(func(x): return x.get("dlg", false))
	var chain := el.filter(func(x): return is_chain(x))
	var pool := el
	if not fol.is_empty() and GameManager.rng.randf() < FOLLOW_SHARE: pool = fol
	elif not chain.is_empty() and GameManager.rng.randf() < CHAIN_SHARE: pool = chain
	elif not dlg.is_empty() and GameManager.rng.randf() < DLG_SHARE: pool = dlg
	var e: Dictionary = PlayerLogic.pick(pool)
	var seen: Array = s.get("seen", [])
	seen.append(e.id)
	s.seen = seen.slice(-10)
	return e

static func fill(s: Dictionary, t: String) -> String:
	t = t.replace("{n}", String(s.nick)).replace("{gf}", String(s.life.get("gf", ""))).replace("{rival}", String(s.get("rv", {}).get("n", "Um rival")))
	if "{clube}" in t: t = t.replace("{clube}", String(s.get("club", "clube")))
	if "{patro}" in t: t = t.replace("{patro}", sponsor_name(s))
	return t

## Patrocinador de maior contrato (v21.1), para as conversas com a marca.
static func sponsor_name(s: Dictionary) -> String:
	var best := {}
	for sp in s.get("sp", []):
		if best.is_empty() or int(sp.weekly) > int(best.weekly): best = sp
	return String(best.get("n", "marca"))

## Aplica a escolha i do evento e devolve o texto de resultado.
static func apply(s: Dictionary, e: Dictionary, i: int) -> Dictionary:
	var o: Dictionary = e.o[i]
	var ctx := "%s: %s" % [e.nm, o.t]
	var fx: Dictionary = DialogueSys.adjust_fx(s, o, o.get("fx", {}))
	for k in fx:
		if k == "coach":
			PlayerLogic.ch(s, {"coach": fx[k]}, ctx)
		else:
			PlayerLogic.ch(s, {k: fx[k]}, "")
	if o.has("money"):
		s.money = float(s.money) + float(o.money)
		FinanceSys.record(s, float(o.money), e.nm)
	for k in o.get("attr", {}):
		s.a[k] = mini(99, int(s.a[k]) + int(o.attr[k]))
	# v21.5: a escolha marca a carreira (abre ou fecha o próximo capítulo da história)
	if o.has("flag") or o.has("unflag"):
		var fl: Dictionary = s.get("flags", {})
		for f in (o.get("flag", []) if o.get("flag") is Array else [o.get("flag", "")]):
			if String(f) != "": fl[String(f)] = int(s.get("day", 0))
		for f in (o.get("unflag", []) if o.get("unflag") is Array else [o.get("unflag", "")]):
			fl.erase(String(f))
		s.flags = fl
	var L: Dictionary = s.life
	var lf: Dictionary = o.get("life", {})
	for k in lf:
		var v := float(lf[k])
		match k:
			"start_rel": LifeSys.start_relationship(s)
			"love": RelationshipSys.change(s, "love", v, ctx)
			"gf_mood", "gf_trust":
				if s.has("love") and LoveSys.has_partner(s):
					LoveSys.apply(s, LoveSys.partner_id(s), {"mood" if k == "gf_mood" else "trust": v}, ctx)
			"happy", "stress": L[k] = clampf(float(L[k]) + v, 0, 100)
			"family": RelationshipSys.change(s, "family", v, ctx)
			"captain": RelationshipSys.change(s, "captain", v, ctx)
			"team": RelationshipSys.change(s, "team", v, ctx)
			"agent": RelationshipSys.change(s, "agent", v, ctx)
			"rival_heat":
				if s.has("rv"):
					s.rv.heat = mini(100, int(s.rv.heat) + int(v))
			"scout": TransferSys.gen_offers(s)
	if L.rel and float(L.love) < 12:
		LoveSys.pull_legacy(s)
		LoveSys.breakup(s, false, "Desgaste")
	var fxo := fx.duplicate()
	if o.has("money"): fxo.money = o.money
	var r := {"title": e.nm, "text": fill(s, o.res), "fx": fxo, "expr": "feliz" if fx.get("mor", 0) > 0 else "pensativo"}
	if e.get("dlg", false) or o.has("promise") or o.has("close") or o.has("give_up"):
		DialogueSys.after_choice(s, e, o, r)
	return r

## Coletiva por contexto (v15.4): o momento (pré-jogo, vitória, empate, derrota) e a situação
## (você marcou, clássico contra o rival, boato de transferência, má fase, liderança) escolhem
## a pergunta e as 4 respostas. A escolha é estável no mesmo dia (a tela e a resposta batem).
static func press_tags(s: Dictionary, res: String) -> Array:
	var t: Array = [{"vitória": "vitoria", "empate": "empate", "derrota": "derrota"}.get(res, "pre")]
	var lm: Dictionary = s.get("last_match", {})
	if res != "" and int((lm.get("st", {}) as Dictionary).get("g", 0)) > 0: t.append("gol")
	var opp := String(lm.get("opp", ""))
	if res == "" and s.has("lg") and (s.lg.t as Array).size() > 1:
		# pré-jogo: o próximo adversário da liga
		var oi := LeagueSys.opponent_index(s, int(s.lg.rd))
		if oi >= 0 and oi < (s.lg.t as Array).size(): opp = String(s.lg.t[oi].n)
	if opp != "" and s.has("rv") and RivalSys.is_rival_team(s, opp): t.append("rival")
	if (s.get("offers", []) as Array).size() > 0: t.append("boato")
	var form: Array = s.get("form", [])
	if form.size() >= 3:
		var sm := 0.0
		for r in form.slice(-3): sm += float(r)
		if sm / 3.0 < 6.0: t.append("ma_fase")
	if s.has("lg") and s.stage == "pro" and LeagueSys.position(s) == 1 and int(s.lg.rd) >= 3: t.append("lider")
	return t

static func press_set(s: Dictionary, res: String) -> Dictionary:
	var sets: Array = Data.events.get("press_sets", [])
	if sets.is_empty(): return {"q": press_questions(s, res)[0], "o": Data.events.press.o}
	var tags := press_tags(s, res)
	var specific := []
	var generic := []
	for p in sets:
		var ctx: Array = p.ctx
		if not ctx.all(func(x): return x in tags): continue
		if ctx.size() > 1: specific.append(p)
		else: generic.append(p)
	var pk := int(s.get("seas", 1)) * 1000 + int(s.get("day", 0)) * 7 + tags.size()
	var pool: Array = specific if specific.size() > 0 and pk % 10 < 6 else generic
	if pool.is_empty(): pool = generic if generic.size() > 0 else specific
	if pool.is_empty(): return {"q": press_questions(s, res)[0], "o": Data.events.press.o}
	var p: Dictionary = pool[pk % pool.size()]
	var q := String(p.q).replace("{n}", String(s.nick)).replace("{opp}", String((s.get("last_match", {}) as Dictionary).get("opp", "")))
	return {"id": p.id, "q": q, "o": p.o}

## Coletiva de imprensa (2 perguntas). res = "vitória"/"empate"/"derrota"/"" (pré-jogo).
static func press_questions(s: Dictionary, res: String) -> Array:
	var P: Dictionary = Data.events.press
	var q1: String = P.q[0].replace("{res}", res if res != "" else "próximo jogo chegando")
	if res == "":
		q1 = "\"%s, o que esperar do próximo jogo?\"" % s.nick
	return [q1.replace("{n}", String(s.nick)), P.q[1]]

static func press_answer(s: Dictionary, i: int, res: String = "") -> Dictionary:
	var opts: Array = press_set(s, res).o
	var o: Dictionary = opts[clampi(i, 0, opts.size() - 1)]
	var e := {"nm": "Coletiva", "sp": "press", "o": [o]}
	return apply(s, e, 0)
