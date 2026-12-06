class_name MatchFlow
extends RefCounted
## v21.2: controlador de etapas da partida ao vivo (seção 18 do prompt mestre).
## Não decide nada do jogo: só registra em que etapa a tela está e impede duas cenas de cinema ao
## mesmo tempo. O relógio e o placar continuam só no MatchEngine; enquanto uma cena roda, a tela
## não pede o próximo evento ao motor (cada cena é aguardada antes do `_step` seguinte).
##
## Ordem natural: PRE_MATCH_INTRO > LINEUP_PRESENTATION > PLAYER_ENTRANCE (jogos grandes) >
## TEAM_ALIGNMENT > KICKOFF > LIVE_GAMEPLAY > (GOAL_CELEBRATION > REPLAY > MATCH_RESUME)* >
## HALF_TIME > SECOND_HALF > ... > FULL_TIME > MATCH_RESULT.

const STAGES := ["PRE_MATCH_INTRO", "LINEUP_PRESENTATION", "PLAYER_ENTRANCE", "TEAM_ALIGNMENT", "KICKOFF",
	"LIVE_GAMEPLAY", "GOAL_CELEBRATION", "REPLAY", "MATCH_RESUME", "HALF_TIME", "SECOND_HALF", "FULL_TIME", "MATCH_RESULT"]
## Etapas que são cenas de cinema (uma por vez).
const CINEMATIC := ["PRE_MATCH_INTRO", "LINEUP_PRESENTATION", "PLAYER_ENTRANCE", "TEAM_ALIGNMENT", "GOAL_CELEBRATION", "REPLAY", "HALF_TIME", "FULL_TIME"]
## Uma cena que não avisou o fim (tela trocada no meio) não segura a partida para sempre.
const CINE_TIMEOUT_MS := 30000
const HISTORY_MAX := 80

var stage := ""
var history: Array = []
var _cine := ""
var _cine_at := 0

## Muda de etapa (repetir a mesma etapa não duplica o histórico).
func mark(st: String) -> void:
	if not st in STAGES:
		push_warning("MatchFlow: etapa desconhecida %s" % st)
		return
	if stage == st: return
	stage = st
	history.append(st)
	if history.size() > HISTORY_MAX: history.pop_front()

## Começa uma cena de cinema. false = já existe outra rodando (a nova não deve tocar).
func begin(st: String) -> bool:
	if busy(): return false
	mark(st)
	if st in CINEMATIC:
		_cine = st
		_cine_at = Time.get_ticks_msec()
	return true

## Fim da cena (só a dona da trava libera).
func end(st: String) -> void:
	if _cine == st: _cine = ""

func busy() -> bool:
	if _cine == "": return false
	if Time.get_ticks_msec() - _cine_at > CINE_TIMEOUT_MS:
		_cine = ""
		return false
	return true

func current_cine() -> String:
	return _cine if busy() else ""

## Nova partida.
func reset() -> void:
	stage = ""
	history.clear()
	_cine = ""

## A ordem do histórico respeita a sequência pedida? (cada etapa de `seq` aparece depois da anterior)
func follows(seq: Array) -> bool:
	var at := -1
	for st in seq:
		var found := -1
		for k in range(at + 1, history.size()):
			if history[k] == st:
				found = k
				break
		if found < 0: return false
		at = found
	return true
