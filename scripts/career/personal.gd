class_name PersonalSys
extends RefCounted
## v20.7 (Fase 8): vida pessoal que disputa o dia com a carreira.
##
## 1) COMPROMISSOS: um convite pessoal (jantar com os pais dela, aniversário da mãe, casamento do
##    primo...) cai num dia de treino, tático ou folga DO CALENDÁRIO ÚNICO (campo `pc` do próprio dia;
##    nenhum calendário novo). No dia, ir ao compromisso é uma das opções e substitui a atividade
##    (num dia de treino, o técnico não gosta). Se o dia termina sem você ir, conta como falta.
## 2) DISCUSSÕES: faltar ao compromisso, furar um encontro, esquecer o aniversário dela e semanas de
##    crise no namoro ou de família distante podem virar uma discussão (uma aberta por vez).
##    A discussão tira a concentração no PRÓXIMO jogo (−3% ou −5% nas decisões) até vocês se acertarem.
##
## Os efeitos de relacionamento usam os sistemas que já existem (LoveSys, RelationshipSys, s.life);
## o registro fica no histórico de relações (rel_log). O save só ganha `s.pessoal` e o campo `pc` dos dias.

const INVITE_CH := 0.45        # chance de um convite por semana
const FOCUS := [0.0, 0.03, 0.05]
const ARG_DAYS := 10           # uma discussão esquecida esfria sozinha depois de 10 dias
static var last_invite: Dictionary = {}   # v20.8: convite que chegou no último fechamento de semana (para a cena)
const WHO_TXT := {"love": "", "family": "a família", "amigos": "os amigos", "pop": "a torcida"}

static func R() -> float: return GameManager.rng.randf()

static func ensure(s: Dictionary) -> void:
	if not s.has("pessoal") or not (s.pessoal is Dictionary):
		s.pessoal = {"arg": {}, "last_inv": -99}
	if not s.pessoal.has("arg"): s.pessoal.arg = {}
	if not s.pessoal.has("last_inv"): s.pessoal.last_inv = -99

static func catalog() -> Array:
	return Data.life.get("commitments", []) if Data.life.has("commitments") else []

static func item(id: String) -> Dictionary:
	for c in catalog():
		if String(c.id) == id: return c
	return {}

## Nome de quem está do outro lado ("Ana", "a família"...).
static func who_name(s: Dictionary, who: String) -> String:
	if who == "love": return LoveSys.name_of(s, LoveSys.partner_id(s)) if LoveSys.has_partner(s) else "ela"
	return String(WHO_TXT.get(who, who))

static func fill(s: Dictionary, t: String) -> String:
	var out := t
	if "{par}" in out: out = out.replace("{par}", who_name(s, "love"))
	if s.has("vida") and s.vida.has("parents"):
		out = out.replace("{mae}", String(s.vida.parents.mae)).replace("{pai}", String(s.vida.parents.pai))
	if "{filho}" in out:
		var ks: Array = s.vida.get("kids", []) if s.has("vida") else []
		out = out.replace("{filho}", String(ks[0].n) if ks.size() > 0 else "seu filho")
	return out

static func eligible(s: Dictionary, c: Dictionary) -> bool:
	match String(c.get("need", "")):
		"partner": return LoveSys.has_partner(s)
		"kids": return s.has("vida") and not (s.vida.get("kids", []) as Array).is_empty()
	return true

# ------------------------------------------------------------------ convites
## Fechamento da semana: talvez chegue um convite para um dia dos próximos 7.
static func weekly_invite(s: Dictionary, force: bool = false) -> Dictionary:
	ensure(s)
	LoveSys.ensure(s)
	if s.get("retired", false) or (not force and R() >= INVITE_CH): return {}
	var day0 := int(s.day)
	# um convite em aberto por vez
	for d in range(day0, mini(day0 + 8, s.cal.size())):
		if (s.cal[d] as Dictionary).has("pc") and String(s.cal[d].pc.get("res", "")) == "": return {}
	var pool := catalog().filter(func(c): return eligible(s, c))
	if pool.is_empty(): return {}
	pool.shuffle()
	for c in pool:
		var days := []
		for d in range(day0 + 1, mini(day0 + 8, s.cal.size() - 1)):
			var e: Dictionary = s.cal[d]
			if not e.done and not e.has("pc") and String(e.t) in (c.days as Array): days.append(d)
		if days.is_empty(): continue
		var dd: int = days[GameManager.rng.randi() % days.size()]
		var pc := {"id": String(c.id), "t": fill(s, String(c.t)), "who": String(c.who), "res": ""}
		s.cal[dd].pc = pc
		s.pessoal.last_inv = LoveSys.abs_day(s)
		NotifCenter.push(s, "familia" if String(c.who) == "family" else "relacionamentos", "CONVITE: " + String(pc.t).to_upper(),
			"%s, %s. No mesmo dia você tem %s: escolha o que fazer." % [CalendarSys.long_date(s, dd), String(c.d).to_lower(), CalendarSys.label(s.cal[dd]).to_lower()],
			"home", "pc:%d:%d" % [int(s.seas), dd])
		return {"day": dd, "pc": pc}
	return {}

## Compromisso pessoal de hoje ainda em aberto (ou vazio).
static func today_pc(s: Dictionary) -> Dictionary:
	var e: Dictionary = CalendarSys.today(s)
	if e.has("pc") and String(e.pc.get("res", "")) == "" and not e.done: return e.pc
	return {}

## Próximo compromisso em aberto (hoje ou nos próximos 7 dias): {"day", "pc"} ou vazio.
static func next_pc(s: Dictionary) -> Dictionary:
	for d in range(int(s.day), mini(int(s.day) + 8, s.cal.size())):
		var e: Dictionary = s.cal[d]
		if e.has("pc") and String(e.pc.get("res", "")) == "" and not (d == int(s.day) and e.done):
			return {"day": d, "pc": e.pc}
	return {}

## Opção do dia para ir ao compromisso (entra depois da opção principal do dia).
static func option(s: Dictionary) -> Dictionary:
	var pc := today_pc(s)
	if pc.is_empty(): return {}
	var c := item(String(pc.id))
	var e: Dictionary = CalendarSys.today(s)
	var d := String(c.get("d", ""))
	if int(c.get("km", 0)) > 0: d += " · viagem (−%d energia)" % energy_cost(c)
	if String(e.t) in ["TREINO", "TATICO"] and int(s.get("inj_days", 0)) <= 0: d += " · perde o %s, técnico −2" % ("treino" if String(e.t) == "TREINO" else "trabalho tático")
	return {"id": "compromisso", "t": "Ir: " + String(pc.t), "d": d}

static func energy_cost(c: Dictionary) -> int:
	return 2 + int(c.get("km", 0)) / 60

## Efeitos de um compromisso (ir ou faltar).
static func _apply(s: Dictionary, who: String, fx: Dictionary, ctx: String) -> Dictionary:
	var shown := {}
	var lfx := {}
	for k in fx:
		var v := float(fx[k])
		match k:
			"mood", "lvl", "trust":
				if LoveSys.has_partner(s): lfx[k] = v
			"family":
				RelationshipSys.change(s, "family", v, ctx)
				shown["family"] = v
			"happy", "stress":
				s.life[k] = clampf(float(s.life.get(k, 50)) + v, 0, 100)
			"mor", "pop", "en":
				PlayerLogic.ch(s, {k: v}, "")
				shown[k] = v
	if not lfx.is_empty() and who == "love":
		var sh := LoveSys.apply(s, LoveSys.partner_id(s), lfx, ctx)
		for k in sh: shown[k] = sh[k]
	return shown

## Ir ao compromisso de hoje (ação do dia).
static func attend(s: Dictionary) -> Dictionary:
	ensure(s)
	var pc := today_pc(s)
	if pc.is_empty(): return {"title": "Sem compromisso", "text": "Nada marcado para hoje.", "fx": {}, "blocked": true, "expr": "pensativo"}
	var c := item(String(pc.id))
	var e: Dictionary = CalendarSys.today(s)
	var who := String(pc.who)
	var fx := {}
	var cost := float(c.get("cost", 0))
	if cost > 0.0 and float(s.money) < cost:
		return {"title": "Sem dinheiro", "text": "Você precisa de %s para ir." % FinanceSys.fmt(cost), "fx": {}, "blocked": true, "expr": "pensativo"}
	if cost > 0.0:
		s.money = float(s.money) - cost
		FinanceSys.record(s, -cost, String(pc.t))
		fx.money = -cost
	var en := energy_cost(c) if int(c.get("km", 0)) > 0 else 0
	if en > 0:
		PlayerLogic.ch(s, {"en": -en}, "")
		fx.en = -en
	var shown := _apply(s, who, c.get("go", {}), "Foi: " + String(pc.t))
	for k in shown: fx[k] = shown[k]
	var txt := "Você foi. %s" % _go_line(s, who)
	if String(e.t) in ["TREINO", "TATICO"] and int(s.get("inj_days", 0)) <= 0:
		var cpen := -1.0 if float(s.coach) >= 70 else -2.0
		PlayerLogic.ch(s, {"coach": cpen}, "Faltou ao %s: %s" % ["treino" if String(e.t) == "TREINO" else "tático", String(pc.t)])
		fx.coach = cpen
		txt += " O técnico liberou, mas anotou a falta."
	# se havia discussão com quem te convidou, aparecer resolve
	var arg: Dictionary = s.pessoal.arg
	if not arg.is_empty() and String(arg.who) == who:
		s.pessoal.arg = {}
		txt += " A discussão ficou para trás."
	pc.res = "foi"
	return {"title": String(pc.t), "text": txt, "fx": fx, "expr": "feliz", "scene": "foi", "sd": scene_data(s, who, String(pc.t), "")}

## Dados para a cena animada (LifeScene, v20.8).
static func scene_data(s: Dictionary, who: String, title: String, sub: String) -> Dictionary:
	return {"title": title, "sub": sub, "who": who, "gid": LoveSys.partner_id(s) if who == "love" and LoveSys.has_partner(s) else "",
		"hero": String(s.get("hero", "")), "cols": Data.team_colors(String(s.get("club", "")))}

## Momento da discussão (cena + texto), para a tela mostrar quando ela começa.
static func arg_moment(s: Dictionary, a: Dictionary) -> Dictionary:
	var pen := int(round(FOCUS[clampi(int(a.sev), 0, 2)] * 100))
	return {"title": "DISCUSSÃO COM %s" % String(a.n).to_upper(), "text": "Motivo: %s. Se vocês não conversarem, a cabeça vai pesar no próximo jogo (−%d%% nas decisões). Converse numa folga ou num dia de recuperação." % [String(a.why), pen],
		"fx": {}, "expr": "triste", "scene": "discussao", "sd": scene_data(s, String(a.who), "Motivo: " + String(a.why), "Próximo jogo: −%d%% nas decisões" % pen)}

## Momento do convite que acabou de chegar.
static func invite_moment(s: Dictionary, inv: Dictionary) -> Dictionary:
	var dd := int(inv.day)
	var c := item(String(inv.pc.id))
	return {"title": "CONVITE: " + String(inv.pc.t).to_upper(), "text": "%s. %s, no mesmo dia do seu %s. Você decide no dia: ir ou ficar na rotina." % [String(c.get("d", "")), CalendarSys.long_date(s, dd), CalendarSys.label(s.cal[dd]).to_lower()],
		"fx": {}, "expr": "pensativo", "scene": "convite", "sd": scene_data(s, String(inv.pc.who), String(inv.pc.t), CalendarSys.long_date(s, dd))}

static func _go_line(s: Dictionary, who: String) -> String:
	match who:
		"love": return "%s não para de sorrir: \"Obrigada por estar aqui.\"" % who_name(s, "love")
		"family": return "A família inteira fica orgulhosa de te ver ali."
		"amigos": return "Os amigos de infância lembram de quando você jogava descalço na rua."
		"pop": return "As crianças pedem foto e autógrafo. Ninguém esquece um dia desses."
	return ""

## O dia terminou sem você ir: falta e, talvez, discussão. Chamado no fim do dia.
static func close_day(s: Dictionary, e: Dictionary) -> Dictionary:
	ensure(s)
	if not e.has("pc") or String(e.pc.get("res", "")) != "": return {}
	var pc: Dictionary = e.pc
	pc.res = "faltou"
	var c := item(String(pc.id))
	if c.is_empty(): return {}
	var who := String(pc.who)
	_apply(s, who, c.get("miss", {}), "Faltou: " + String(pc.t))
	if R() < float(c.get("arg", 0.0)):
		return start_arg(s, who, "você faltou: " + String(pc.t).to_lower(), 2 if float(c.get("arg", 0)) >= 0.7 else 1)
	return {}

# ------------------------------------------------------------------ discussões
## Abre uma discussão (substitui uma mais leve). sev 1 leve · 2 séria.
static func start_arg(s: Dictionary, who: String, why: String, sev: int) -> Dictionary:
	ensure(s)
	if who == "love" and not LoveSys.has_partner(s): return {}
	var cur: Dictionary = s.pessoal.arg
	if not cur.is_empty() and int(cur.sev) > sev and not bool(cur.get("used", false)): return {}
	var a := {"who": who, "n": who_name(s, who), "why": why, "sev": clampi(sev, 1, 2), "day": LoveSys.abs_day(s), "used": false}
	s.pessoal.arg = a
	s.life.stress = clampf(float(s.life.get("stress", 25)) + 4 * sev, 0, 100)
	if who == "love": LoveSys.apply(s, LoveSys.partner_id(s), {"mood": -3 * sev}, "")
	RelationshipSys.log_change(s, "love" if who == "love" else "family", -float(sev), "Discussão: " + why)
	NotifCenter.push(s, "relacionamentos" if who == "love" else "familia", "DISCUSSÃO COM %s" % String(a.n).to_upper(),
		"Motivo: %s. Isso pode tirar a sua concentração no próximo jogo. Conversem numa folga ou num dia de recuperação." % why, "home",
		"arg:%d" % LoveSys.abs_day(s))
	return a

static func arg_open(s: Dictionary) -> Dictionary:
	ensure(s)
	return s.pessoal.arg

## Queda nas decisões do próximo jogo por causa de uma discussão em aberto.
## Frio sente menos (×0,5); Temperamental sente mais (×1,3).
static func focus_pen(s: Dictionary) -> float:
	ensure(s)
	var a: Dictionary = s.pessoal.arg
	if a.is_empty() or bool(a.get("used", false)): return 0.0
	var p: float = FOCUS[clampi(int(a.sev), 0, 2)]
	var tr: Array = s.get("traits", [])
	if "Frio" in tr: p *= 0.5
	if "Temperamental" in tr: p *= 1.3
	return p

## A partida começou com a cabeça cheia: a discussão já pesou (uma partida só).
static func mark_used(s: Dictionary) -> void:
	ensure(s)
	if not s.pessoal.arg.is_empty(): s.pessoal.arg.used = true

## Fazer as pazes (opção de folga ou de recuperação).
static func make_up(s: Dictionary) -> Dictionary:
	ensure(s)
	var a: Dictionary = s.pessoal.arg
	if a.is_empty(): return {"title": "Tudo em paz", "text": "Não há discussão para resolver.", "fx": {}, "blocked": true, "expr": "feliz"}
	var who := String(a.who)
	var fx := {}
	if who == "love" and LoveSys.has_partner(s):
		var sh := LoveSys.apply(s, LoveSys.partner_id(s), {"mood": 6 + 2 * int(a.sev), "trust": 3}, "Fez as pazes")
		for k in sh: fx[k] = sh[k]
	elif who == "family":
		RelationshipSys.change(s, "family", 3 + int(a.sev), "Fez as pazes com a família")
		fx.family = 3 + int(a.sev)
	s.life.stress = clampf(float(s.life.get("stress", 25)) - 6, 0, 100)
	s.pessoal.arg = {}
	var nm := String(a.n)
	var txt := ("Vocês conversam com calma. %s entende o seu lado, e você entende o dela." % nm) if who == "love" else "Uma ligação longa, sem pressa. Ficou tudo bem com %s." % nm
	return {"title": "Fazendo as pazes", "text": txt, "fx": fx, "expr": "feliz", "scene": "pazes", "sd": scene_data(s, who, "Tudo certo com " + nm, "")}

static func make_up_option(s: Dictionary) -> Dictionary:
	var a := arg_open(s)
	if a.is_empty(): return {}
	return {"id": "pazes", "t": "Conversar e fazer as pazes com %s" % String(a.n), "d": "Resolve a discussão · tira o peso do próximo jogo"}

## Fechamento da semana: crises viram discussão; discussão velha esfria.
static func weekly(s: Dictionary) -> Dictionary:
	ensure(s)
	var a: Dictionary = s.pessoal.arg
	if not a.is_empty() and LoveSys.abs_day(s) - int(a.day) > ARG_DAYS:
		s.pessoal.arg = {}
		a = {}
	if not a.is_empty(): return {}
	if LoveSys.has_partner(s):
		var st := LoveSys.state(s)
		if st == LoveSys.ST_CRISE and R() < 0.5: return start_arg(s, "love", "o relacionamento está em crise", 2)
		if st == LoveSys.ST_TENSAO and R() < 0.25: return start_arg(s, "love", "falta de tempo para o casal", 1)
	if float(s.get("rel", {}).get("family", 70)) < 30 and R() < 0.3:
		return start_arg(s, "family", "você anda distante de casa", 1)
	return {}
