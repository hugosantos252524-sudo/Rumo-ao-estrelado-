class_name NotifPrefs
extends RefCounted
## Preferências de notificação (v19.0), globais (valem para todas as carreiras) e persistentes em
## SaveManager.settings.notif. Nada aqui apaga ou mexe em dados de carreira.

const CATS := ["partidas", "treino", "carreira", "evolucao", "relacionamentos", "familia", "financas", "comunidade", "atualizacoes", "retorno"]
const DEFAULTS := {
	"enabled": true,            # interruptor geral
	"cats": {},                 # categoria -> bool (ausente = ligada)
	"quiet_on": true,
	"quiet_from": 22,           # 22:00
	"quiet_to": 8,              # 08:00
	"max_day": 2,               # lembretes (promocionais) por dia
	"max_week": 5,              # lembretes por semana
	"privacy": true,            # tela bloqueada: textos discretos para vida pessoal/finanças
	"asked": false,             # a apresentação "FIQUE POR DENTRO" já apareceu
	"denied": false,            # o jogador recusou (não insistir)
	"last_session": 0,          # unix da última sessão (reengajamento)
	"sent": [],                 # unix dos lembretes agendados (controle de frequência)
}

static func data() -> Dictionary:
	var st: Dictionary = SaveManager.settings
	if not st.has("notif") or not (st.notif is Dictionary): st.notif = {}
	var n: Dictionary = st.notif
	for k in DEFAULTS:
		if not n.has(k): n[k] = DEFAULTS[k].duplicate() if DEFAULTS[k] is Dictionary or DEFAULTS[k] is Array else DEFAULTS[k]
	return n

static func save() -> void:
	SaveManager.save_settings()

static func enabled() -> bool: return bool(data().enabled)

static func cat_on(cat: String) -> bool:
	var n := data()
	return bool(n.enabled) and bool((n.cats as Dictionary).get(cat, true))

static func set_cat(cat: String, on: bool) -> void:
	(data().cats as Dictionary)[cat] = on
	save()

static func set_enabled(on: bool) -> void:
	data().enabled = on
	save()

## Está dentro do horário silencioso? (aceita intervalos que viram a meia-noite, ex.: 22h–8h)
static func in_quiet(hour: int) -> bool:
	var n := data()
	if not bool(n.quiet_on): return false
	var a := int(n.quiet_from)
	var b := int(n.quiet_to)
	if a == b: return false
	return (hour >= a or hour < b) if a > b else (hour >= a and hour < b)
