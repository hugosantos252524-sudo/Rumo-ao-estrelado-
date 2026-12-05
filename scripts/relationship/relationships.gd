class_name RelationshipSys
extends RefCounted
## Relacionamentos: técnico, capitão, companheiros, empresário, família, namorada e torcida.
## Cada mudança registra o MOTIVO (contexto), mostrado na tela de Relações.

const WHO := {
	"coach": "Técnico", "captain": "Capitão", "team": "Companheiros", "agent": "Empresário",
	"family": "Família", "love": "Namorada", "pop": "Torcida",
}

static func ensure(s: Dictionary) -> void:
	if not s.has("rel"):
		s.rel = {"captain": 50, "team": 50, "agent": 50, "family": 70}
	if not s.has("rel_log"):
		s.rel_log = []

static func value(s: Dictionary, who: String) -> float:
	ensure(s)
	match who:
		"coach": return float(s.coach)
		"pop": return float(s.pop)
		"love": return float(s.life.love) if s.life.get("rel", false) else 0.0
	return float(s.rel.get(who, 50))

static func change(s: Dictionary, who: String, v: float, ctx: String = "") -> void:
	ensure(s)
	match who:
		"coach": s.coach = clampf(float(s.coach) + v, 0, 100)
		"pop": s.pop = clampf(float(s.pop) + v, 0, 100)
		"love":
			s.life.love = clampf(float(s.life.love) + v, 0, 100)
			if s.has("love") and String(s.love.get("cur", "")) != "":
				LoveSys.contact(s, String(s.love.cur)).lvl = float(s.life.love)
		_: s.rel[who] = clampf(float(s.rel.get(who, 50)) + v, 0, 100)
	log_change(s, who, v, ctx)

static func log_change(s: Dictionary, who: String, v: float, ctx: String) -> void:
	ensure(s)
	if v == 0: return
	var arr: Array = s.rel_log
	arr.push_front({"d": int(s.get("day", 0)), "seas": int(s.get("seas", 1)), "who": who, "v": snappedf(v, 0.1), "ctx": ctx if ctx != "" else "Rotina da carreira"})
	if arr.size() > 40: arr.resize(40)

static func level_for(who: String, v: float) -> String:
	if who == "pop":
		if v >= 80: return "Ídolo"
		if v >= 55: return "Famoso"
		if v >= 30: return "Conhecido"
		if v >= 12: return "Promessa local"
		return "Desconhecido"
	return level(v)

static func level(v: float) -> String:
	if v >= 85: return "Excelente"
	if v >= 65: return "Boa"
	if v >= 45: return "Neutra"
	if v >= 25: return "Tensa"
	return "Ruim"

## Influência dos relacionamentos no dia a dia (chamado no fim de cada semana).
static func weekly(s: Dictionary) -> void:
	ensure(s)
	var L: Dictionary = s.life
	if float(s.rel.team) >= 70: s.mor = clampf(float(s.mor) + 1, 0, 100)
	if float(s.rel.family) < 30: L.stress = clampf(float(L.stress) + 3, 0, 100)
	# namoro: desgaste, crises e término ficam no LoveSys (estado do casal)

# ---------- companheiros (elenco vivo) ----------
const MATE_ATTR := {"Goleiro": "dec", "Zagueiro": "mar", "Lateral": "vel", "Volante": "pas", "Meia": "vis", "Atacante": "fin", "Ponta": "dri"}

static func can_talk(s: Dictionary) -> bool:
	return int(s.get("tm_day", -1)) != CoachChallenge.abs_day(s)

## Interação com um companheiro (uma por dia). kind: conversa | treino | conselho
static func mate_action(s: Dictionary, idx: int, kind: String) -> Dictionary:
	var p: Dictionary = s.squad[idx]
	if not can_talk(s):
		return {"title": "Hoje não", "text": "Você já passou um tempo com um companheiro hoje.", "fx": {}, "blocked": true, "expr": "pensativo"}
	s.tm_day = CoachChallenge.abs_day(s)
	var first := String(p.n).get_slice(" ", 0)
	var res := {"title": first, "fx": {}, "expr": "feliz"}
	match kind:
		"conversa":
			p.rel = mini(100, int(p.rel) + 6)
			change(s, "team", 1, "Conversa com " + first)
			res.text = "Vocês riem das histórias da base. %s agora confia mais em você." % first
		"treino":
			if int(s.en) < 10:
				return {"title": "Sem energia", "text": "Descanse antes do treino extra.", "fx": {}, "blocked": true, "expr": "cansado"}
			p.rel = mini(100, int(p.rel) + 4)
			s.en = int(s.en) - 8
			res.fx = {"en": -8}
			var k: String = MATE_ATTR.get(p.pos, "pas")
			if GameManager.rng.randf() < 0.3 and int(s.a[k]) < mini(99, int(s.pot) + 8):
				s.a[k] = int(s.a[k]) + 1
				res.text = "Treino extra com %s: +1 %s!" % [first, Data.attr_name(k).to_upper()]
				res.expr = "comemorando"
			else:
				res.text = "Vocês ficam 30 minutos a mais no campo. Entrosamento em alta."
		"conselho":
			p.rel = mini(100, int(p.rel) + 3)
			PlayerLogic.ch(s, {"conf": 2, "mor": 1}, "")
			res.fx = {"conf": 2, "mor": 1}
			res.text = "\"Joga simples e confia no seu jogo\", diz %s. Você sai mais confiante." % first
			res.expr = "confiante"
	if int(p.rel) >= 80 and not p.get("partner", false):
		p.partner = true
		NewsSys.add(s, "%s e %s formam parceria afinada no %s." % [s.n, p.n, s.club], "clube")
		res.text += "\n\n[b]PARCERIA FORMADA![/b] Em campo vocês se entendem melhor (+1%% nas decisões)."
	return res

## Bônus de entrosamento na partida: +1% por parceiro, até +3%.
static func partner_bonus(s: Dictionary) -> float:
	var n := 0
	for p in s.get("squad", []):
		if p.get("partner", false): n += 1
	return minf(0.03, 0.01 * n)
