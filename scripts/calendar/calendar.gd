class_name CalendarSys
extends RefCounted
## Calendário: sistema central de tempo. Cada dia tem exatamente UM compromisso.
## Fluxo: DIA -> EVENTO -> AÇÃO -> CONSEQUÊNCIA -> ATUALIZAÇÃO -> SAVE -> PRÓXIMO DIA.

const PARTIDA := "PARTIDA"
const TREINO := "TREINO"
const TATICO := "TATICO"
const FOLGA := "FOLGA"
const RECUPERACAO := "RECUPERACAO"
const VIAGEM := "VIAGEM"
const COLETIVA := "COLETIVA"
const EVENTO := "EVENTO"

const LABEL := {
	"PARTIDA": "PARTIDA", "TREINO": "TREINO", "TATICO": "TÁTICO", "FOLGA": "FOLGA",
	"RECUPERACAO": "RECUPERAÇÃO", "VIAGEM": "VIAGEM", "COLETIVA": "COLETIVA", "EVENTO": "EVENTO ESPECIAL",
}
const COLOR := {
	"PARTIDA": Color("#e0283c"), "TREINO": Color("#3ddc7a"), "TATICO": Color("#4aa3ff"), "FOLGA": Color("#b48cff"),
	"RECUPERACAO": Color("#5fe0d0"), "VIAGEM": Color("#f5c542"), "COLETIVA": Color("#ff8a3d"), "EVENTO": Color("#ff5fa2"),
}
const ICON := {
	"PARTIDA": "bola", "TREINO": "chuteira", "TATICO": "grafico", "FOLGA": "controle",
	"RECUPERACAO": "medalha", "VIAGEM": "estadio", "COLETIVA": "grupo", "EVENTO": "trofeu",
}
const WEEKDAYS := ["SEG", "TER", "QUA", "QUI", "SEX", "SÁB", "DOM"]
const MONTHS := ["", "jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]
const SEASON_WEEKS := 14
const FIRST_YEAR := 2027

static func season_length() -> int: return 7 + SEASON_WEEKS * 7 + 1

## (Re)gera o calendário da temporada a partir de `from_day` (dias passados são preservados).
static func build(s: Dictionary, from_day: int = 0) -> void:
	var old: Array = s.get("cal", [])
	var cal := []
	var cup_weeks: Array = Data.competitions.cup.weeks
	var nt_weeks: Array = Data.competitions.national.call_weeks
	RegionalSys.ensure(s)
	var reg_i := 0
	# pré-temporada
	cal.append(_e(EVENTO, {"ev": "apresentacao", "title": "Apresentação do elenco"}))
	cal.append(_e(TREINO))
	cal.append(_e(TATICO))
	cal.append(_e(TREINO))
	cal.append(_e(FOLGA))
	cal.append(_e(TREINO))
	cal.append(_e(COLETIVA, {"title": "Coletiva de início de temporada"}))
	for w in range(1, SEASON_WEEKS + 1):
		var rd := w - 1
		var home := LeagueSys.is_home(s, rd)
		var opp := LeagueSys.opponent_index(s, rd)
		var midweek := false
		cal.append(_e(TREINO) if w == 1 else _e(RECUPERACAO))                     # SEG
		cal.append(_e(TREINO))                                                     # TER
		if w in cup_weeks and s.cup.alive and s.stage == "pro":                    # QUA
			cal.append(_e(PARTIDA, {"comp": "copa", "week": w}))
			midweek = true
		elif w in ContinentalSys.WEEKS and ContinentalSys.active(s):
			cal.append(_e(PARTIDA, {"comp": "continental", "week": w}))
			midweek = true
		elif w in nt_weeks:
			cal.append(_e(TATICO, {"nt_slot": true, "week": w}))
		elif w in RegionalSys.WEEKS:
			# Torneio Regional (v18.0): jogo de quarta em todas as categorias
			cal.append(_e(PARTIDA, {"comp": "regional", "week": w, "ri": reg_i}))
			reg_i += 1
			midweek = true
		else:
			cal.append(_e(TATICO))
		if w == 7:                                                                 # QUI
			cal.append(_e(EVENTO, {"ev": "janela", "title": "Janela de transferências"}))
		elif midweek:
			cal.append(_e(RECUPERACAO))
		else:
			cal.append(_e(FOLGA))
		cal.append(_e(COLETIVA, {"title": "Coletiva pré-jogo"}) if w % 3 == 0 else _e(TREINO))   # SEX
		var dist := int(Data.league_team(s.lg.t[opp].n).get("dist_km", 300)) if not home else 0
		cal.append(_e(VIAGEM, {"km": dist, "to": s.lg.t[opp].n}) if not home else _e(TATICO))    # SÁB
		cal.append(_e(PARTIDA, {"comp": "liga", "round": rd, "week": w}))                        # DOM
	cal.append(_e(EVENTO, {"ev": "fim", "title": "Fim de temporada"}))
	for i in range(mini(from_day, old.size())):
		cal[i] = old[i]
	# costura entre dias antigos e novos: jogo sempre seguido de recuperação, viagem sempre antes de jogo
	for i in range(maxi(0, from_day - 1), cal.size() - 1):
		if cal[i].t == PARTIDA and not cal[i + 1].t in [RECUPERACAO, EVENTO] and i + 1 >= from_day and i + 1 < cal.size() - 1:
			cal[i + 1] = _e(RECUPERACAO)
		if cal[i].t == VIAGEM and cal[i + 1].t != PARTIDA and i >= from_day:
			cal[i] = _e(TATICO)
	# v20.7: convite pessoal já marcado num dia futuro continua lá se o novo dia ainda permitir
	for i in range(from_day if from_day > 0 else cal.size(), mini(old.size(), cal.size())):
		if (old[i] as Dictionary).has("pc") and String(cal[i].t) in (PersonalSys.item(String(old[i].pc.get("id", ""))).get("days", []) as Array):
			cal[i].pc = old[i].pc
	s.cal = cal
	assert(validate(s).is_empty())

static func _e(t: String, extra: Dictionary = {}) -> Dictionary:
	var d := {"t": t, "done": false}
	d.merge(extra)
	return d

## Verifica conflitos: um compromisso por dia, sem dois jogos em dias seguidos,
## recuperação depois de jogo e viagem só antes de jogo fora.
static func validate(s: Dictionary) -> Array:
	var errs := []
	var cal: Array = s.cal
	for i in cal.size():
		var e: Dictionary = cal[i]
		if not LABEL.has(e.t):
			errs.append("dia %d tipo inválido" % i)
		if e.t == PARTIDA and i > 0 and cal[i - 1].t == PARTIDA:
			errs.append("dia %d: dois jogos seguidos" % i)
		if e.t == VIAGEM and (i + 1 >= cal.size() or cal[i + 1].t != PARTIDA):
			errs.append("dia %d: viagem sem jogo" % i)
		if e.t == PARTIDA and i + 1 < cal.size() - 1 and not cal[i + 1].t in [RECUPERACAO, EVENTO]:
			errs.append("dia %d: jogo sem recuperação" % i)
	return errs

static func today(s: Dictionary) -> Dictionary:
	return s.cal[clampi(int(s.day), 0, s.cal.size() - 1)]

static func entry(s: Dictionary, d: int) -> Dictionary:
	return s.cal[d] if d >= 0 and d < s.cal.size() else {}

static func weekday(d: int) -> int: return d % 7
static func week_of(d: int) -> int: return d / 7   # 0 = pré-temporada

static func date_dict(s: Dictionary, d: int = -1) -> Dictionary:
	if d < 0: d = int(s.day)
	var base := Time.get_unix_time_from_datetime_dict({"year": FIRST_YEAR + int(s.seas) - 1, "month": 2, "day": 1, "hour": 12})
	return Time.get_datetime_dict_from_unix_time(base + d * 86400)

static func date_str(s: Dictionary, d: int = -1) -> String:
	if d < 0: d = int(s.day)
	var dt := date_dict(s, d)
	return "%s, %02d %s %d" % [WEEKDAYS[weekday(d)], dt.day, MONTHS[dt.month], dt.year]

static func short_date(s: Dictionary, d: int) -> String:
	var dt := date_dict(s, d)
	return "%02d/%02d" % [dt.day, dt.month]

const MONTHS_LONG := ["", "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]
const WEEKDAYS_LONG := ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]

static func long_date(s: Dictionary, d: int) -> String:
	var dt := date_dict(s, d)
	return "%s, %d de %s de %d" % [WEEKDAYS_LONG[weekday(d)], dt.day, MONTHS_LONG[dt.month], dt.year]

## Horário do jogo por competição.
static func kickoff(e: Dictionary) -> String:
	match e.get("comp", "liga"):
		"copa": return "21:30"
		"continental": return "21:00"
		"selecao": return "21:45"
		"regional": return "19:30"
	return "16:00"

static func opponent(s: Dictionary, e: Dictionary) -> String:
	match e.get("comp", "liga"):
		"liga": return s.lg.t[LeagueSys.opponent_index(s, int(e.round))].n
		"copa": return String(s.cup.opp) if String(s.cup.opp) != "" else "Sorteio"
		"continental": return String(s.cont.opp) if String(s.cont.opp) != "" else "Sorteio"
		"regional": return String(RegionalSys.opp(s, int(e.get("ri", 0))).n)
	return e.get("opp", "?")

static func label(e: Dictionary) -> String: return LABEL.get(e.get("t", ""), "?")

static func next_match_day(s: Dictionary) -> int:
	for i in range(int(s.day), s.cal.size()):
		if s.cal[i].t == PARTIDA:
			return i
	return -1

## Descrição curta do compromisso (usada no INÍCIO e no calendário).
static func describe(s: Dictionary, d: int) -> String:
	var e := entry(s, d)
	match e.get("t", ""):
		PARTIDA:
			var comp: String = e.get("comp", "liga")
			if comp == "liga":
				var rd := int(e.round)
				var oi := LeagueSys.opponent_index(s, rd)
				return "%s %s %s · Rodada %d" % [s.club, "x" if LeagueSys.is_home(s, rd) else "@", s.lg.t[oi].n, rd + 1]
			if comp == "continental":
				return "Copa Continental · %s" % ContinentalSys.phase(s)
			if comp == "copa":
				return "Copa Nacional · %s" % Data.competitions.cup.phases[mini(int(s.cup.st), 2)]
			if comp == "regional":
				return "%s · jogo %d de %d x %s" % [RegionalSys.NAME, int(e.get("ri", 0)) + 1, RegionalSys.GAMES, RegionalSys.opp(s, int(e.get("ri", 0))).n]
			return "Seleção · %s x %s" % [e.get("kind", "Amistoso"), e.get("opp", "?")]
		VIAGEM: return "Viagem para %s (%d km)" % [e.get("to", "?"), int(e.get("km", 0))]
		EVENTO, COLETIVA: return e.get("title", label(e))
		TREINO: return "Treino no CT"
		TATICO: return "Treino tático e estudo do adversário"
		FOLGA: return "Dia livre"
		RECUPERACAO: return "Recuperação física"
	return ""
