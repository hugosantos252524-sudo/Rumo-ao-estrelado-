class_name MissionSys
extends RefCounted
## Missões (v20.2): sistema único, definido em data/missions/missions.json.
##
## Regras do projeto:
## - o progresso é LIDO dos contadores que já existem (gols, assistências, jogos, treinos, títulos,
##   transferências, relações, atributos, confiança). A missão guarda só a linha de base de cada um;
## - prazos contam os dias do calendário central (sem segundo calendário);
## - estados: disponivel, ativa, concluida, falhou, cancelada;
## - metas da semana, desafio do treinador, diretoria e objetivos da temporada continuam nos seus
##   sistemas e aparecem na mesma tela (MISSÕES), sem mudar de comportamento.
##
## Save: s.missions = {"v", "on": {id: entrada}, "hist": [...], "ended": {id: {...}}, "gap"}

const VERSION := 1
const MAX_ACTIVE := 4       # missões de oferta ativas ao mesmo tempo (as automáticas não contam)
const MAX_OFFERS := 2       # disponíveis ao mesmo tempo
const OFFER_DAYS := 10      # quanto tempo uma oferta fica disponível
const OFFER_GAP := 4        # dias entre uma oferta nova e a próxima
const HIST_MAX := 40

const ST_NAME := {"disponivel": "Disponível", "ativa": "Ativa", "concluida": "Concluída", "falhou": "Falhou", "cancelada": "Cancelada"}
const CAT_NAME := {"pessoal": "Pessoal", "treinador": "Treinador", "clube": "Clube", "temporada": "Temporada", "patrocinador": "Patrocinador",
	"relacionamento": "Relacionamento", "treino": "Treino", "partida": "Partida", "especial": "Especial", "rival": "Rival"}
## Categorias ligadas ao clube atual: mudar de clube cancela a missão (sem penalidade).
const CLUB_BOUND := ["treinador", "clube"]
const MAIN_ATTR := {"Atacante": "fin", "Meia": "pas", "Volante": "mar", "Zagueiro": "mar"}
const FX_NAME := {"coach": "técnico", "mor": "moral", "conf": "confiança", "rep": "reputação", "pop": "popularidade", "en": "energia"}

# ---------- dados ----------
static func defs() -> Array: return Data.missions
static func def(id: String) -> Dictionary:
	for d in Data.missions:
		if d.id == id: return d
	return {}

static func ensure(s: Dictionary) -> Dictionary:
	if not s.has("missions") or not (s.missions is Dictionary):
		s.missions = {"v": VERSION, "on": {}, "hist": [], "ended": {}, "gap": 0}
	var m: Dictionary = s.missions
	for k in ["on", "ended"]:
		if not (m.get(k) is Dictionary): m[k] = {}
	if not (m.get("hist") is Array): m.hist = []
	if not m.has("gap"): m.gap = 0
	# entradas de missões que saíram do catálogo ficam guardadas, mas sem uso (nunca são apagadas)
	return m

static func abs_day(s: Dictionary) -> int: return CoachChallenge.abs_day(s)

# ---------- leitura dos contadores existentes ----------
static func value(s: Dictionary, k: String, e: Dictionary = {}) -> float:
	if k == "ga": return float(s.get("g", 0)) + float(s.get("as", 0))
	if k == "board": return float(s.get("board", {}).get("conf", 0))
	if k.begins_with("ss:"):
		var ss: Dictionary = s.get("season_stats", {})
		var sk := k.substr(3)
		if sk == "avg": return float(ss.get("rs", 0)) / float(ss.gm) if int(ss.get("gm", 0)) > 0 else 0.0
		return float(ss.get(sk, 0))
	if k.begins_with("rel:"): return RelationshipSys.value(s, k.substr(4))
	if k.begins_with("attr:"):
		var ak := k.substr(5)
		if ak == "main": ak = String(e.get("ak", MAIN_ATTR.get(s.get("pos", ""), "pas")))
		return float(s.get("a", {}).get(ak, 0))
	if "." in k:
		var cur: Variant = s
		for part in k.split("."):
			if not (cur is Dictionary) or not cur.has(part): return 0.0
			cur = cur[part]
		return float(cur) if (cur is int or cur is float) else 0.0
	var v: Variant = s.get(k, 0)
	if v is Array: return float(v.size())
	if v is int or v is float: return float(v)
	return 1.0 if v == true else 0.0

## Progresso de um objetivo (na unidade do alvo).
static func obj_progress(s: Dictionary, e: Dictionary, i: int) -> float:
	var d := def(String(e.get("id", "")))
	if d.is_empty() or i >= d.obj.size(): return 0.0
	var o: Dictionary = d.obj[i]
	var bs: Array = e.get("b", [])
	var b := float(bs[i]) if i < bs.size() else 0.0
	match String(o.get("m", "d")):
		"r": return value(s, o.k, e)
		"s": return float(e.get("streak", 0))
		"v":
			if o.k == "best_r": return float(e.get("best", 0.0))
			if o.k == "avg_r":
				var gm := int(s.gm) - int(e.get("gm0", s.gm))
				if gm < int(o.get("min_gm", 1)): return 0.0
				return (float(s.rs) - float(e.get("rs0", s.rs))) / float(gm)
			return 0.0
	return value(s, o.k, e) - b

static func obj_done(s: Dictionary, e: Dictionary, i: int) -> bool:
	var d := def(String(e.get("id", "")))
	return obj_progress(s, e, i) >= float(d.obj[i].n) - 0.0001

static func all_done(s: Dictionary, e: Dictionary) -> bool:
	var d := def(String(e.get("id", "")))
	if d.is_empty(): return false
	for i in d.obj.size():
		if not obj_done(s, e, i): return false
	return true

# ---------- pré-requisitos ----------
static func eligible(s: Dictionary, d: Dictionary) -> bool:
	if s.get("retired", false): return false
	var r: Dictionary = d.get("req", {})
	if r.has("stage") and not (String(s.stage) in r.stage): return false
	if r.has("pos") and not (String(s.pos) in r.pos): return false
	if int(s.get("gm", 0)) < int(r.get("min_gm", 0)): return false
	if int(s.get("seas", 1)) < int(r.get("min_seas", 0)): return false
	if int(s.get("lvl", 1)) > int(r.get("max_lvl", 999)): return false
	if float(s.get("rep", 0)) < float(r.get("min_rep", -1)): return false
	if float(s.get("coach", 0)) > float(r.get("max_coach", 999)): return false
	if r.has("max_board") and value(s, "board") > float(r.max_board): return false
	if r.get("agent", false) and not s.get("agent", false): return false
	if r.get("sponsor", false) and (s.get("sp", []) as Array).is_empty(): return false
	if r.get("rival", false) and (s.get("rv", {}) as Dictionary).is_empty(): return false
	for k in r:
		if String(k).begins_with("max_rel:") and value(s, String(k).substr(4)) > float(r[k]): return false
	for a in r.get("after", []):
		if not _ever_done(s, String(a)): return false
	return true

static func _ever_done(s: Dictionary, id: String) -> bool:
	return int(ensure(s).ended.get(id, {}).get("ok", 0)) > 0

## A missão pode aparecer agora? (não está aberta e já passou o intervalo de repetição)
static func can_open(s: Dictionary, d: Dictionary) -> bool:
	var m := ensure(s)
	if m.on.has(d.id): return false
	if not m.ended.has(d.id): return true
	var en: Dictionary = m.ended[d.id]
	var rep: Dictionary = d.get("rep", {})
	if rep.is_empty(): return false
	if rep.get("season", false): return int(en.get("seas", 0)) < int(s.seas)
	return abs_day(s) >= int(en.get("at", 0)) + int(rep.get("cd", 30))

# ---------- ciclo de vida ----------
static func _baseline(s: Dictionary, d: Dictionary, e: Dictionary) -> void:
	if String(d.id) == "tre_principal" or _uses(d, "attr:main"):
		e.ak = String(MAIN_ATTR.get(s.pos, "pas"))
	var b := []
	for o in d.obj: b.append(value(s, o.k, e))
	e.b = b
	e.gm0 = int(s.gm); e.rs0 = float(s.rs); e.st0 = int(s.get("starts", 0))
	e.best = 0.0; e.streak = 0
	e.seas = int(s.seas); e.club = String(s.club); e.since = abs_day(s)
	var dl: Variant = d.get("dl", 0)
	e.left = -1 if (dl is String or int(dl) <= 0) else int(dl)

static func _uses(d: Dictionary, k: String) -> bool:
	for o in d.obj:
		if o.k == k: return true
	return false

## Abre uma missão. Automáticas e de evento começam ativas; as de oferta ficam disponíveis.
static func open(s: Dictionary, id: String, force_active: bool = false) -> bool:
	var d := def(id)
	if d.is_empty() or not can_open(s, d): return false
	var m := ensure(s)
	var e := {"id": id}
	if d.get("kind", "offer") == "offer" and not force_active:
		e.st = "disponivel"
		e.offer_left = OFFER_DAYS
		e.seas = int(s.seas)
		m.on[id] = e
		NotifCenter.push(s, "carreira", "NOVA MISSÃO DISPONÍVEL", "%s: %s" % [d.t, d.d], "missions", "mis:%s:%d:%d" % [id, int(s.seas), int(s.day)])
		return true
	e.st = "ativa"
	_baseline(s, d, e)
	m.on[id] = e
	if d.get("kind", "") == "event":
		GameManager.toast("NOVA MISSÃO: %s" % d.t, "coach")
		NotifCenter.push(s, "carreira", "NOVA MISSÃO", "%s: %s" % [d.t, d.d], "missions", "mis:%s:%d:%d" % [id, int(s.seas), int(s.day)])
	return true

static func accept(s: Dictionary, id: String) -> bool:
	var m := ensure(s)
	var e: Dictionary = m.on.get(id, {})
	if e.get("st", "") != "disponivel": return false
	if active_count(s) >= MAX_ACTIVE: return false
	var d := def(id)
	e.st = "ativa"
	e.erase("offer_left")
	_baseline(s, d, e)
	if d.get("giver", "") == "coach": PlayerLogic.ch(s, {"coach": 1}, "Aceitou a missão: " + String(d.t))
	return true

## Recusar uma oferta: ela some e só volta depois do intervalo de repetição.
static func decline(s: Dictionary, id: String) -> bool:
	var m := ensure(s)
	var e: Dictionary = m.on.get(id, {})
	if e.get("st", "") != "disponivel": return false
	m.on.erase(id)
	_mark_end(s, id, false, int(e.get("seas", s.seas)))
	return true

## Desistir de uma missão ativa (estado Cancelada) com a consequência definida nos dados.
static func cancel(s: Dictionary, id: String, reason: String = "") -> bool:
	var m := ensure(s)
	var e: Dictionary = m.on.get(id, {})
	if e.get("st", "") != "ativa": return false
	var d := def(id)
	var fx := {}
	if reason == "":   # desistência do jogador
		fx = _apply(s, d.get("cancel", {}), "Desistiu da missão: " + String(d.get("t", id)))
	_finish(s, id, "cancelada", fx, reason)
	return true

static func active_count(s: Dictionary) -> int:
	var n := 0
	for id in ensure(s).on:
		var e: Dictionary = s.missions.on[id]
		if e.get("st", "") == "ativa" and def(id).get("kind", "offer") == "offer": n += 1
	return n

static func list(s: Dictionary, st: String) -> Array:
	var out := []
	for id in ensure(s).on:
		var e: Dictionary = s.missions.on[id]
		if e.get("st", "") == st and not def(id).is_empty(): out.append(e)
	return out

## Aplica recompensa ou consequência. Devolve o fx aplicado (para mostrar ao jogador).
static func _apply(s: Dictionary, r: Dictionary, ctx: String) -> Dictionary:
	var fx := {}
	if r.is_empty(): return fx
	var cf: Dictionary = r.get("fx", {})
	if not cf.is_empty():
		PlayerLogic.ch(s, cf, ctx)
		for k in cf: fx[k] = cf[k]
	if int(r.get("xp", 0)) != 0:
		PlayerLogic.gain_xp(s, int(r.xp))
		fx.xp = int(r.xp)
	if float(r.get("money", 0)) != 0:
		s.money = float(s.money) + float(r.money)
		FinanceSys.record(s, float(r.money), "Missão: " + ctx.get_slice(": ", 1))
		fx.money = float(r.money)
	for who in r.get("rel", {}):
		RelationshipSys.change(s, who, float(r.rel[who]), ctx)
	if String(r.get("news", "")) != "":
		NewsSys.add(s, String(r.news).replace("{n}", String(s.n)), "carreira")
	return fx

## seas: temporada a que a missão pertencia (uma missão de temporada que falha na virada fica
## registrada na temporada antiga e pode voltar na nova).
static func _mark_end(s: Dictionary, id: String, ok: bool, seas: int = -1) -> void:
	var en: Dictionary = ensure(s).ended.get(id, {"ok": 0, "n": 0})
	en.n = int(en.get("n", 0)) + 1
	if ok: en.ok = int(en.get("ok", 0)) + 1
	en.seas = int(s.seas) if seas < 0 else seas
	en.at = abs_day(s)
	s.missions.ended[id] = en

static func _finish(s: Dictionary, id: String, st: String, fx: Dictionary = {}, reason: String = "") -> void:
	var m := ensure(s)
	var d := def(id)
	var seas := int(m.on.get(id, {}).get("seas", s.seas))
	m.on.erase(id)
	_mark_end(s, id, st == "concluida", seas)
	var h: Array = m.hist
	h.push_front({"id": id, "st": st, "seas": seas, "day": int(s.day), "fx": fx, "why": reason})
	if h.size() > HIST_MAX: m.hist = h.slice(0, HIST_MAX)
	DialogueSys.on_mission_end(s, id, st, reason)
	var t := String(d.get("t", id))
	match st:
		"concluida":
			GameManager.toast("MISSÃO CUMPRIDA: %s  %s" % [t, fx_text(fx)], "ok")
			NotifCenter.push(s, "conquista", "MISSÃO CUMPRIDA!", "%s. %s" % [t, fx_text(fx)], "missions", "mok:%s:%d:%d" % [id, int(s.seas), int(s.day)])
		"falhou":
			GameManager.toast("Missão perdida: %s" % t, "bad")
			NotifCenter.push(s, "carreira", "MISSÃO NÃO CUMPRIDA", "%s. %s" % [t, fx_text(fx)], "missions", "mfa:%s:%d:%d" % [id, int(s.seas), int(s.day)])
		"cancelada":
			if reason != "":
				NotifCenter.push(s, "carreira", "MISSÃO CANCELADA", "%s: %s" % [t, reason], "missions", "mca:%s:%d:%d" % [id, int(s.seas), int(s.day)])

static func fx_text(fx: Dictionary) -> String:
	var p := []
	for k in fx:
		var v := float(fx[k])
		match k:
			"xp": p.append("XP %+d" % int(v))
			"money": p.append("%s€ %d" % ["+" if v >= 0 else "−", int(absf(v))])
			_: p.append("%s %+d" % [FX_NAME.get(k, k), int(v)])
	return " · ".join(p)

static func reward_text(d: Dictionary) -> String:
	var r: Dictionary = d.get("rw", {})
	var fx := {}
	if int(r.get("xp", 0)) != 0: fx.xp = r.xp
	if float(r.get("money", 0)) != 0: fx.money = r.money
	for k in r.get("fx", {}): fx[k] = r.fx[k]
	return fx_text(fx)

static func fail_text(d: Dictionary) -> String:
	var f: Dictionary = d.get("fail", {})
	return fx_text(f.get("fx", {})) if not f.is_empty() else ""

static func deadline_text(_s: Dictionary, e: Dictionary) -> String:
	var d := def(String(e.id))
	if e.get("st", "") == "disponivel":
		return "Oferta válida por mais %d dia(s)" % int(e.get("offer_left", 0))
	if d.get("dl", 0) is String: return "Até o fim da temporada"
	var left := int(e.get("left", -1))
	return "Sem prazo" if left < 0 else ("Último dia!" if left == 0 else "Faltam %d dia(s)" % left)

# ---------- ganchos (chamados pelo GameManager) ----------
## Depois de cada partida: melhor nota e sequência de titular.
static func after_match(s: Dictionary, r: float) -> void:
	for e in list(s, "ativa"):
		e.best = maxf(float(e.get("best", 0.0)), r)
	check(s)

## Confere todas as missões ativas. Devolve quantas foram concluídas agora.
static func check(s: Dictionary) -> int:
	if s.is_empty() or s.get("retired", false): return 0
	var m := ensure(s)
	var n := 0
	for id in m.on.keys():
		var e: Dictionary = m.on[id]
		if e.get("st", "") != "ativa": continue
		var d := def(id)
		if d.is_empty(): continue
		# mudou de clube: missões do clube e do técnico deixam de valer
		if d.cat in CLUB_BOUND and String(e.get("club", s.club)) != String(s.club):
			cancel(s, id, "você mudou de clube")
			continue
		_streak(s, e)
		if all_done(s, e):
			var fx := _apply(s, d.get("rw", {}), "Missão cumprida: " + String(d.t))
			_finish(s, id, "concluida", fx)
			n += 1
	return n

## Sequência como titular, derivada de jogos (gm) e jogos como titular (starts).
static func _streak(s: Dictionary, e: Dictionary) -> void:
	var gm := int(s.gm)
	var st := int(s.get("starts", 0))
	var lg := int(e.get("lg", e.get("gm0", gm)))
	var ls := int(e.get("ls", e.get("st0", st)))
	var dg := gm - lg
	if dg > 0:
		var ds := st - ls
		e.streak = int(e.get("streak", 0)) + dg if ds == dg else maxi(0, ds - (dg - 1))
	e.lg = gm
	e.ls = st

## Virada de dia (end_day): prazos, ofertas que expiram e ofertas novas.
static func daily(s: Dictionary) -> void:
	if s.is_empty() or s.get("retired", false): return
	var m := ensure(s)
	check(s)
	for id in m.on.keys():
		if not m.on.has(id): continue
		var e: Dictionary = m.on[id]
		if e.get("st", "") == "disponivel":
			e.offer_left = int(e.get("offer_left", OFFER_DAYS)) - 1
			if int(e.offer_left) < 0:
				m.on.erase(id)
				_mark_end(s, id, false, int(e.get("seas", s.seas)))
		elif e.get("st", "") == "ativa" and int(e.get("left", -1)) >= 0:
			e.left = int(e.left) - 1
			if int(e.left) < 0: fail(s, id)
	m.gap = int(m.get("gap", 0)) - 1
	refresh(s)

static func fail(s: Dictionary, id: String) -> void:
	var d := def(id)
	var fx := _apply(s, d.get("fail", {}), "Missão não cumprida: " + String(d.get("t", id)))
	_finish(s, id, "falhou", fx)

## Abre as automáticas elegíveis e, no ritmo certo, uma oferta nova.
## A escolha da oferta é determinística (dia + id): não mexe no sorteio do jogo.
static func refresh(s: Dictionary) -> void:
	if s.is_empty() or s.get("retired", false) or not s.has("season_stats"): return
	var m := ensure(s)
	for d in defs():
		if d.get("kind", "offer") == "auto" and can_open(s, d) and eligible(s, d):
			open(s, d.id)
	if int(m.gap) > 0 or list(s, "disponivel").size() >= MAX_OFFERS or active_count(s) >= MAX_ACTIVE: return
	if int(s.get("gm", 0)) < 1 and int(s.get("trc", 0)) < 2: return   # primeiros dias: deixa o jogador conhecer o jogo
	var pool := []
	for d in defs():
		if d.get("kind", "offer") == "offer" and can_open(s, d) and eligible(s, d): pool.append(d)
	if pool.is_empty(): return
	var day := abs_day(s)
	pool.sort_custom(func(a, b): return absi(hash("%s:%d" % [a.id, day])) < absi(hash("%s:%d" % [b.id, day])))
	if open(s, pool[0].id): m.gap = OFFER_GAP

## Fim de temporada, ANTES de zerar as estatísticas: confere o que dá para concluir.
static func before_season_end(s: Dictionary) -> void:
	check(s)

## Fim de temporada, DEPOIS da virada: títulos da última rodada contam; o que tinha prazo
## "temporada" e não foi cumprido falha; ofertas da temporada passada vencem.
static func after_season_end(s: Dictionary) -> void:
	var m := ensure(s)
	check(s)
	for id in m.on.keys():
		if not m.on.has(id): continue
		var e: Dictionary = m.on[id]
		var d := def(id)
		if int(e.get("seas", s.seas)) >= int(s.seas): continue
		if e.get("st", "") == "ativa" and d.get("dl", 0) is String:
			fail(s, id)
		elif e.get("st", "") == "disponivel" and d.get("dl", 0) is String:
			m.on.erase(id)
	m.gap = 0
	refresh(s)
