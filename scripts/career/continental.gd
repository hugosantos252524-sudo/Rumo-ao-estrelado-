class_name ContinentalSys
extends RefCounted
## Copa Continental: os 2 primeiros da liga profissional jogam na temporada seguinte.
## Mata-mata (oitavas a final) às quartas-feiras das semanas 2, 5, 9 e 12, contra gigantes estrangeiros.

const NAME := "Copa Continental"
const PHASES := ["Oitavas de final", "Quartas de final", "Semifinal", "Final"]
const WEEKS := [2, 5, 9, 12]

static func active(s: Dictionary) -> bool:
	return s.has("cont") and bool(s.cont.get("alive", false))

static func phase(s: Dictionary) -> String:
	return PHASES[mini(int(s.cont.get("st", 0)), 3)]

## Chamado no fim da temporada, antes de montar a próxima.
static func qualify(s: Dictionary, pos: int) -> void:
	if s.stage == "pro" and pos <= 2 and not s.get("retired", false):
		s.cont = {"alive": true, "st": 0, "opp": "", "s": 80, "club": s.club}
		NewsSys.add(s, "O %s está classificado para a %s!" % [s.club, NAME], "premio")
	else:
		s.cont = {"alive": false, "st": 0, "opp": "", "s": 80}

static func draw(s: Dictionary) -> void:
	if s.lg.has("w") and WorldDB.ready():
		# v19.1: rival real de outro país, força parecida com a fase
		var here := String(s.get("club_wid", "")).split("-")[0]
		var cont := String(WorldDB.country(here).get("continent", ""))
		var cand := WorldDB.offer_pool(70 + int(s.cont.st) * 2, 92).filter(func(r): return String(r[WorldDB.I_CC]) != here and String(WorldDB.country(String(r[WorldDB.I_CC])).get("continent", "")) == cont)
		if not cand.is_empty():
			var r: Array = cand[GameManager.rng.randi_range(0, cand.size() - 1)]
			s.cont.opp = String(r[WorldDB.I_SHORT])
			s.cont.wid = String(r[WorldDB.I_ID])
			s.cont.s = int(r[WorldDB.I_STR]) + int(s.cont.st)
			return
	s.cont.erase("wid")
	var opts := []
	for f in Data.teams.foreign:
		if f.n != s.club: opts.append(f)
	var t: Dictionary = PlayerLogic.pick(opts)
	s.cont.opp = t.n
	s.cont.s = int(t.s) + int(s.cont.st)

## Resultado (empate = pênaltis). Devolve o texto para o fim de jogo.
static func result(s: Dictionary, g0: int, g1: int, pen: Dictionary = {}) -> String:
	var c: Dictionary = s.cont
	var won := g0 > g1
	var txt := ""
	if g0 == g1:
		won = bool(pen.won) if pen.has("won") else GameManager.rng.randf() < 0.45 + (float(PlayerLogic.attr(s, "fin")) - 60) * 0.004
		txt = SeasonSys.pen_text(s, pen, won, NAME)
	var ph := phase(s)
	c.opp = ""
	if won:
		c.st = int(c.st) + 1
		if int(c.st) >= 4:
			c.alive = false
			s.intl_titles = int(s.get("intl_titles", 0)) + 1
			var t: Array = s.get("titles", [])
			t.append({"n": NAME, "seas": int(s.seas), "club": s.club})
			s.titles = t
			PlayerLogic.ch(s, {"rep": 8, "pop": 8, "mor": 10}, "")
			NewsSys.add(s, "CAMPEÃO CONTINENTAL! O %s conquista a %s com %s." % [s.club, NAME, s.n], "premio")
			return "CAMPEÃO DA COPA CONTINENTAL!" + txt
		NewsSys.add(s, "O %s avança na %s (%s)." % [s.club, NAME, ph.to_lower()], "partida")
		return "Classificado na Continental!" + txt
	c.alive = false
	remove_future(s)
	NewsSys.add(s, "O %s cai na %s da %s." % [s.club, ph.to_lower(), NAME], "derrota")
	return "Eliminado da Copa Continental." + txt

static func remove_future(s: Dictionary) -> void:
	for d in range(int(s.day) + 1, s.cal.size()):
		var e: Dictionary = s.cal[d]
		if e.t == CalendarSys.PARTIDA and e.get("comp", "") == "continental":
			s.cal[d] = {"t": CalendarSys.TATICO, "done": false}
			if d + 1 < s.cal.size() and s.cal[d + 1].t == CalendarSys.RECUPERACAO:
				s.cal[d + 1] = {"t": CalendarSys.FOLGA, "done": false}
