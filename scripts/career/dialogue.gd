class_name DialogueSys
extends RefCounted
## Diálogos com memória (v20.3).
##
## As conversas continuam no sistema de eventos (EventSys: condição, texto, escolhas e consequência).
## Este módulo acrescenta a MEMÓRIA:
## - promessas feitas numa conversa abrem uma missão (MissionSys) e ficam registradas;
## - quando a missão termina, a promessa vira cumprida ou quebrada, e a pessoa lembra;
## - a próxima conversa com essa pessoa muda: texto, humor no retrato, opções e peso da sua palavra.
##
## Save: s.dlg = {"v", "seq", "prom": [promessas], "mem": {quem: {"kept", "broken", "last", "lt", "at", "ack", "club"}}}
## Promessas e memória do técnico e do elenco valem só no clube em que foram feitas (sync_club).
## v21.1 (Fase 9): rival, diretoria, torcida e patrocinador também lembram. Diretoria e torcida
## são do clube (recomeçam na transferência); o rival e o patrocinador acompanham a carreira.

const VERSION := 1
const PROM_MAX := 30
const DUE_DAYS := 7          # lembrete quando faltam até 7 dias
const MOOD_DAYS := 60        # quanto tempo uma promessa recente pesa no humor
const WHO := {"coach": "técnico", "agent": "empresário", "press": "imprensa", "family": "família", "team": "elenco",
	"rival": "rival", "board": "diretoria", "fans": "torcida", "sponsor": "patrocinador"}
## Com o artigo certo ("à imprensa", "ao técnico").
const WHO_TO := {"coach": "ao técnico", "agent": "ao empresário", "press": "à imprensa", "family": "à família", "team": "ao elenco",
	"rival": "ao rival", "board": "à diretoria", "fans": "à torcida", "sponsor": "ao patrocinador"}
## Promessas e memória que pertencem ao clube atual (o técnico e o elenco mudam com a transferência).
const CLUB_WHO := ["coach", "team", "board", "fans"]
const SP_WHO := {"coach": "coach", "agent": "agent", "press": "press", "family": "family", "captain": "team", "team": "team",
	"rival": "rival", "board": "board", "fans": "fans", "sponsor": "sponsor"}

static func ensure(s: Dictionary) -> Dictionary:
	if not s.has("dlg") or not (s.dlg is Dictionary):
		s.dlg = {"v": VERSION, "seq": 0, "prom": [], "mem": {}}
	var d: Dictionary = s.dlg
	if not (d.get("prom") is Array): d.prom = []
	if not (d.get("mem") is Dictionary): d.mem = {}
	if not d.has("seq"): d.seq = 0
	return d

static func mem_of(s: Dictionary, who: String) -> Dictionary:
	var d := ensure(s)
	sync_club(s)
	if not d.mem.has(who):
		d.mem[who] = {"kept": 0, "broken": 0, "last": "", "lt": "", "at": -1, "ack": -1, "club": String(s.get("club", ""))}
	return d.mem[who]

## Depois de uma transferência, as promessas ao técnico e ao elenco do clube antigo ficam anuladas
## (sem efeito) e a memória deles recomeça: o técnico novo não ouviu nada.
static func sync_club(s: Dictionary) -> void:
	var d: Variant = s.get("dlg", null)
	if not (d is Dictionary): return
	var club := String(s.get("club", ""))
	for p in d.get("prom", []):
		if p.st == "aberta" and p.who in CLUB_WHO and String(p.get("club", club)) != club:
			p.st = "anulada"
	for who in CLUB_WHO:
		var mem: Variant = d.get("mem", {})
		if not (mem is Dictionary): continue
		var m: Variant = mem.get(who, null)
		if m is Dictionary and String(m.get("club", club)) != club:
			mem.erase(who)

## Texto com a primeira letra maiúscula ("À imprensa").
static func cap_first(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t

## Leitura sem criar nada (para retratos e telas).
static func peek(s: Dictionary, who: String) -> Dictionary:
	var d: Variant = s.get("dlg", {})
	if not (d is Dictionary): return {}
	return (d as Dictionary).get("mem", {}).get(who, {})

static func who_of(e: Dictionary) -> String:
	if e.has("mem"): return String(e.mem.who)
	return String(SP_WHO.get(String(e.get("sp", "")), ""))

static func abs_day(s: Dictionary) -> int: return MissionSys.abs_day(s)

# ---------- promessas ----------
static func open_promises(s: Dictionary, who: String = "") -> Array:
	sync_club(s)
	var out := []
	for p in ensure(s).prom:
		if p.st == "aberta" and (who == "" or p.who == who): out.append(p)
	return out

static func promise_for(s: Dictionary, mid: String) -> Dictionary:
	for p in open_promises(s):
		if p.m == mid: return p
	return {}

## A missão da promessa pode começar agora?
static func can_promise(s: Dictionary, mid: String) -> bool:
	var d := MissionSys.def(mid)
	if d.is_empty(): return false
	if limit_full(s, mid): return false
	return MissionSys.can_open(s, d) and MissionSys.eligible(s, d)

## A promessa abriria uma missão que conta no limite de ativas, e o limite já está cheio.
static func limit_full(s: Dictionary, mid: String) -> bool:
	if MissionSys.def(mid).get("kind", "offer") != "offer": return false
	if MissionSys.ensure(s).on.get(mid, {}).get("st", "") == "ativa": return false
	return MissionSys.active_count(s) >= MissionSys.MAX_ACTIVE

## Faz uma promessa: abre a missão (já ativa) e registra. Se a missão já está ativa, só registra.
static func promise(s: Dictionary, p: Dictionary) -> bool:
	var mid := String(p.get("m", ""))
	var who := String(p.get("who", ""))
	if mid == "" or not WHO.has(who) or not promise_for(s, mid).is_empty(): return false
	var on: Dictionary = MissionSys.ensure(s).on.get(mid, {})
	if on.get("st", "") == "disponivel":
		MissionSys.accept(s, mid)
	elif on.get("st", "") != "ativa":
		if limit_full(s, mid): return false
		if not can_promise(s, mid) and MissionSys.def(mid).get("kind", "") != "event": return false
		if not MissionSys.open(s, mid, true): return false
	if MissionSys.ensure(s).on.get(mid, {}).get("st", "") != "ativa": return false
	var d := ensure(s)
	d.seq = int(d.seq) + 1
	d.prom.push_front({"id": int(d.seq), "who": who, "m": mid, "t": String(p.get("t", MissionSys.def(mid).get("t", mid))),
		"seas": int(s.seas), "day": int(s.day), "st": "aberta", "rem": false, "club": String(s.get("club", ""))})
	if d.prom.size() > PROM_MAX: _trim(d)
	GameManager.toast("PROMESSA %s: %s" % [String(WHO_TO[who]).to_upper(), p.get("t", "")], "coach")
	return true

## Mantém todas as abertas e as encerradas mais recentes.
static func _trim(d: Dictionary) -> void:
	var keep := []
	var closed := 0
	for p in d.prom:
		if p.st == "aberta": keep.append(p)
		elif closed < PROM_MAX - 10:
			keep.append(p)
			closed += 1
	d.prom = keep

## Chamado pelo MissionSys quando uma missão termina.
## concluída -> cumprida; falhou ou desistência -> quebrada; cancelada pelo jogo (troca de clube,
## mudança de ideia combinada na conversa) -> anulada, sem efeito.
static func on_mission_end(s: Dictionary, mid: String, st: String, reason: String) -> void:
	if not s.has("dlg"): return
	var p := promise_for(s, mid)   # promise_for -> open_promises já anula as do clube antigo
	if p.is_empty(): return
	var who := String(p.who)
	if st == "cancelada" and reason != "":
		p.st = "anulada"
		return
	var kept := st == "concluida"
	p.st = "cumprida" if kept else "quebrada"
	var m := mem_of(s, who)
	m[("kept" if kept else "broken")] = int(m.get("kept" if kept else "broken", 0)) + 1
	# duas promessas encerradas no mesmo dia: a quebrada é a que fica na lembrança
	if not (int(m.get("at", -1)) == abs_day(s) and m.get("last", "") == "broken" and kept):
		m.last = "kept" if kept else "broken"
		m.lt = String(p.t)
	m.at = abs_day(s)
	var ctx := "%s a promessa: %s" % ["Cumpriu" if kept else "Quebrou", p.t]
	var k := 1.0 if kept else -1.0
	match who:
		"coach": PlayerLogic.ch(s, {"coach": 3 * k if kept else -4}, ctx)
		"agent": RelationshipSys.change(s, "agent", 3 if kept else -4, ctx)
		"family": RelationshipSys.change(s, "family", 3 if kept else -4, ctx)
		"team":
			RelationshipSys.change(s, "team", 3 if kept else -4, ctx)
			RelationshipSys.change(s, "captain", 2 * k, ctx)
		"press": PlayerLogic.ch(s, {"pop": 2 if kept else -3, "rep": k}, "")
		"rival": _rival_end(s, kept, String(p.t))
		"board":
			# a confiança da diretoria é o mesmo número da avaliação da temporada (BoardSys)
			if s.has("board"): s.board.conf = clampf(float(s.board.conf) + (6.0 if kept else -8.0), 0, 100)
			PlayerLogic.ch(s, {"rep": k}, "")
		"fans":
			RelationshipSys.change(s, "pop", 3 if kept else -4, ctx)
			PlayerLogic.ch(s, {"mor": 2 * k}, "")
		"sponsor": _sponsor_end(s, kept, String(p.t))
	if who == "rival": return   # o rival tem manchete própria
	if kept:
		NewsSys.add(s, "%s cumpre o que prometeu %s: %s." % [s.n, WHO_TO[who], p.t], "carreira")
	else:
		NewsSys.add(s, "%s não cumpre a promessa feita %s (%s). A cobrança aumenta." % [s.n, WHO_TO[who], p.t], "carreira")

## Promessa ao rival: cumprida, a rivalidade esquenta e você ganha moral; quebrada, ele provoca.
static func _rival_end(s: Dictionary, kept: bool, t: String) -> void:
	if not s.has("rv") or (s.rv as Dictionary).is_empty(): return
	var rv: Dictionary = s.rv
	rv.heat = mini(100, int(rv.get("heat", 10)) + (6 if kept else 3))
	if kept:
		PlayerLogic.ch(s, {"conf": 2, "pop": 1}, "")
		NewsSys.add(s, "%s responde %s em campo: %s. A rivalidade esquenta." % [s.n, rv.n, t], "rival")
	else:
		PlayerLogic.ch(s, {"conf": -2, "pop": -2}, "")
		NewsSys.add(s, "%s provoca nas redes: \"Prometeu %s e não fez.\" A torcida rival se diverte." % [rv.n, t], "rival")

## Promessa ao patrocinador: cumprida, bônus de duas semanas do maior contrato (lançado no extrato);
## quebrada, o bônus fica congelado e a imagem sofre.
static func _sponsor_end(s: Dictionary, kept: bool, t: String) -> void:
	var best := {}
	for sp in s.get("sp", []):
		if best.is_empty() or int(sp.weekly) > int(best.weekly): best = sp
	if kept:
		if not best.is_empty():
			var bonus := float(int(best.weekly) * 2)
			s.money = float(s.money) + bonus
			FinanceSys.record(s, bonus, "Bônus de %s: %s" % [best.n, t])
			GameManager.toast("BÔNUS DO PATROCINADOR: € %d" % int(bonus), "ok")
		PlayerLogic.ch(s, {"rep": 1}, "")
	else:
		PlayerLogic.ch(s, {"pop": -1, "rep": -1}, "")

## A pessoa duvida da sua palavra (mais promessas quebradas que cumpridas com ela).
static func doubt(s: Dictionary, who: String) -> bool:
	var m := peek(s, who)
	return int(m.get("broken", 0)) > int(m.get("kept", 0))

## Humor da pessoa: memória recente das promessas pesa mais que a relação.
static func mood(s: Dictionary, who: String) -> String:
	var m := peek(s, who)
	if not m.is_empty() and int(m.get("at", -1)) >= 0 and abs_day(s) - int(m.at) <= MOOD_DAYS:
		if m.get("last", "") == "broken": return "irritado"
		if m.get("last", "") == "kept": return "feliz"
	var v := 50.0
	match who:
		"coach": v = float(s.get("coach", 50))
		"press", "sponsor": v = 50.0
		"team": v = float(s.get("rel", {}).get("team", 50))
		"board": v = float(s.get("board", {}).get("conf", 50))
		"fans": v = 50.0 + (float(s.get("pop", 0)) - 30.0) * 0.6
		"rival": v = 50.0 if int(s.get("rv", {}).get("heat", 10)) < 70 else 25.0
		_: v = float(s.get("rel", {}).get(who, 50))
	if v < 30: return "irritado"
	if v >= 75: return "feliz"
	return "neutro"

## Expressão do retrato numa conversa com memória.
static func expr(s: Dictionary, e: Dictionary) -> String:
	var ex := String(e.get("ex", "neutro"))
	if not e.get("dlg", false): return ex
	var md := mood(s, who_of(e))
	if md == "irritado": return "irritado"
	if md == "feliz": return "feliz"
	return ex

# ---------- conversas ----------
## A conversa pode acontecer agora? (memória e missões necessárias)
static func available(s: Dictionary, e: Dictionary) -> bool:
	if e.has("mem"):
		var who := String(e.mem.who)
		var m := peek(s, who)
		match String(e.mem.need):
			"open": return not open_promises(s, who).is_empty()
			"due": return not due_promise(s, who).is_empty()
			"broken", "kept":
				return m.get("last", "") == ("broken" if e.mem.need == "broken" else "kept") and int(m.get("ack", -1)) != int(m.get("at", -1)) \
					and abs_day(s) - int(m.get("at", 0)) <= 120
	if e.has("need_m"):
		var any := false
		for mid in e.need_m:
			if can_promise(s, String(mid)) and promise_for(s, String(mid)).is_empty(): any = true
		if not any: return false
	return true

## Promessa aberta com prazo perto do fim e ainda sem lembrete.
static func due_promise(s: Dictionary, who: String) -> Dictionary:
	for p in open_promises(s, who):
		if p.get("rem", false): continue
		var e: Dictionary = MissionSys.ensure(s).on.get(p.m, {})
		var left := int(e.get("left", -1))
		if e.get("st", "") == "ativa" and left >= 0 and left <= DUE_DAYS: return p
	return {}

## Texto da conversa conforme a memória (variante "promessa quebrada" ou "cumprida").
static func text(s: Dictionary, e: Dictionary) -> String:
	var t := String(e.get("t", ""))
	var who := who_of(e)
	if e.has("tv") and who != "":
		var m := peek(s, who)
		var tv: Dictionary = e.tv
		if m.get("last", "") == "broken" and tv.has("broken"): t = String(tv.broken)
		elif m.get("last", "") == "kept" and tv.has("kept"): t = String(tv.kept)
	if who != "":
		var dp := due_promise(s, who)
		t = t.replace("{promessa}", String(dp.get("t", "o que você prometeu")))
		t = t.replace("{ultima}", String(peek(s, who).get("lt", "o que você prometeu")))
	return EventSys.fill(s, t)

## Dica abaixo da opção: o que a resposta abre ou fecha.
static func option_hint(s: Dictionary, o: Dictionary) -> String:
	if o.has("promise"):
		var mid := String(o.promise.m)
		if promise_for(s, mid).is_empty() and (can_promise(s, mid) or MissionSys.ensure(s).on.get(mid, {}).get("st", "") in ["disponivel", "ativa"]):
			var t := "Promessa: abre a missão \"%s\"" % MissionSys.def(mid).get("t", mid)
			if doubt(s, String(o.promise.who)): t += " · desconfiam da sua palavra"
			return t
	if o.has("close") and MissionSys.ensure(s).on.has(String(o.close)):
		return "Encerra a missão \"%s\" sem penalidade" % MissionSys.def(String(o.close)).get("t", o.close)
	if o.get("give_up", false):
		return "Desiste da promessa: conta como quebrada"
	return ""

## Efeitos da escolha que dependem da memória. Chamado por EventSys.apply.
## Devolve o fx efetivo (a desconfiança reduz pela metade o ganho de uma promessa).
static func adjust_fx(s: Dictionary, o: Dictionary, fx: Dictionary) -> Dictionary:
	if not o.has("promise") or not doubt(s, String(o.promise.who)): return fx
	var out := {}
	for k in fx:
		var v := float(fx[k])
		out[k] = v / 2.0 if v > 0 else v
	return out

static func after_choice(s: Dictionary, e: Dictionary, o: Dictionary, r: Dictionary) -> void:
	var who := who_of(e)
	var extra := ""
	if o.has("promise"):
		var p: Dictionary = o.promise
		if promise(s, p):
			extra = "Promessa feita: %s." % p.get("t", "")
			if doubt(s, String(p.who)): extra += " Mas a confiança não é a mesma de antes."
		elif limit_full(s, String(p.get("m", ""))):
			extra = "Você já tem %d missões ativas: desta vez a promessa fica só na conversa." % MissionSys.MAX_ACTIVE
		else:
			extra = "Desta vez fica só na conversa: essa meta não pode virar missão agora."
	if o.has("close"):
		var mid := String(o.close)
		var on: Dictionary = MissionSys.ensure(s).on.get(mid, {})
		if on.get("st", "") == "ativa":
			MissionSys.cancel(s, mid, "decidido na conversa")
			extra = "Missão encerrada: %s." % MissionSys.def(mid).get("t", mid)
		elif on.get("st", "") == "disponivel":
			MissionSys.decline(s, mid)
	if o.get("give_up", false) and who != "":
		var dp := due_promise(s, who)
		if dp.is_empty() and not open_promises(s, who).is_empty(): dp = open_promises(s, who)[0]
		if not dp.is_empty():
			MissionSys.cancel(s, String(dp.m))
			extra = "Promessa quebrada: %s." % dp.t
	# memória consumida: a mesma promessa não puxa a mesma conversa de novo
	if e.has("mem") and who != "":
		match String(e.mem.need):
			"broken", "kept":
				var m := mem_of(s, who)
				m.ack = int(m.get("at", -1))
			"due":
				var dp2 := due_promise(s, who)
				if not dp2.is_empty(): dp2.rem = true
	if extra != "":
		r.text = String(r.get("text", "")) + "\n" + extra
