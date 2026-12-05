class_name NotifScheduler
extends RefCounted
## Agendamento das notificações do sistema (v19.0). No Rumo ao Estrelato o tempo da carreira só
## anda quando o jogador joga, então com o jogo fechado nenhum jogo "acontece": os avisos são
## LEMBRETES DE RETORNO montados com o estado real da carreira (próximo jogo de verdade, proposta
## esperando resposta, evento pendente). Nunca há urgência falsa ("você perdeu um jogo").
##
## Regras: 24 h, 3 dias e 7 dias sem jogar (configuráveis); respeita o interruptor geral, a
## categoria "retorno", o horário silencioso (empurra para o fim dele, sem acumular), o máximo por
## dia e por semana; tudo é cancelado quando o jogador volta (main.gd: ao retomar o app).

const RULES := [[24, "reminder_24h"], [72, "reminder_3d"], [168, "reminder_7d"]]   # horas sem jogar
const BASE_ID := 4100

## Monta o plano (sem agendar): lista de {id, at, ch, title, body, target, priv}. now: unix.
static func plan(s: Dictionary, now: int) -> Array:
	var out := []
	if s.is_empty() or not NotifPrefs.cat_on("retorno"): return out
	var n := NotifPrefs.data()
	var sent: Array = (n.sent as Array).filter(func(t): return int(t) > now - 7 * 86400)
	var week_left := int(n.max_week) - sent.size()
	var per_day := {}
	for t in sent: per_day[_day_key(int(t))] = int(per_day.get(_day_key(int(t)), 0)) + 1
	var ctx := _context(s)
	for i in RULES.size():
		if week_left <= 0: break
		var at := _out_of_quiet(now + int(RULES[i][0]) * 3600)
		var dk := _day_key(at)
		if int(per_day.get(dk, 0)) >= int(n.max_day): continue
		per_day[dk] = int(per_day.get(dk, 0)) + 1
		week_left -= 1
		var msg := _message(i, ctx)
		out.append({"id": BASE_ID + i, "at": at, "ch": "lembretes", "title": msg[0], "body": msg[1], "target": ctx.target, "priv": ""})
	return out

## Agenda o plano no Android (se o plugin estiver no APK). Devolve quantos foram agendados.
static func commit(s: Dictionary) -> int:
	if not NotifPrefs.enabled() or not LocalNotif.available() or not LocalNotif.system_enabled(): return 0
	LocalNotif.cancel_all()
	var now := int(Time.get_unix_time_from_system())
	var n := NotifPrefs.data()
	var k := 0
	for p in plan(s, now):
		if LocalNotif.schedule(int(p.id), int(p.at), String(p.ch), String(p.title), String(p.body), String(p.target), String(p.priv)):
			k += 1
			(n.sent as Array).append(int(p.at))
			NotifAnalytics.count("agendadas", "retorno")
	n.sent = (n.sent as Array).slice(-30)
	NotifPrefs.save()
	return k

## O jogador voltou: some com os lembretes pendentes.
static func on_return() -> void:
	LocalNotif.cancel_all()
	var n := NotifPrefs.data()
	var now := int(Time.get_unix_time_from_system())
	# lembretes que ainda não chegaram não contam no limite da semana
	n.sent = (n.sent as Array).filter(func(t): return int(t) <= now)
	n.last_session = now
	NotifPrefs.save()

## Estado real da carreira para o texto do lembrete.
static func _context(s: Dictionary) -> Dictionary:
	var ctx := {"target": "home", "detail": ""}
	if not GameManager.pending_event().is_empty():
		ctx.detail = "Um acontecimento da sua carreira espera a sua decisão."
		ctx.target = "home"
	elif (s.get("offers", []) as Array).size() > 0:
		ctx.detail = "Há uma proposta de transferência esperando a sua resposta."
		ctx.target = "transfers"
	else:
		var nd := CalendarSys.next_match_day(s) if s.has("cal") else -1
		if nd >= 0:
			ctx.detail = "Próximo jogo: %s." % CalendarSys.describe(s, nd)
			ctx.target = "match"
	return ctx

static func _message(i: int, ctx: Dictionary) -> Array:
	var base: Array = [["SEU CAMINHO CONTINUA", "Seu caminho até o estrelato continua. Que tal voltar?"],
		["SEU PRÓXIMO CAPÍTULO", "Seu próximo capítulo está esperando por você no Rumo ao Estrelato."],
		["SUA CARREIRA TE ESPERA", "Faz tempo que você não entra em campo. Sua carreira continua disponível!"]][i]
	var body := String(base[1])
	if String(ctx.detail) != "": body += " " + String(ctx.detail)
	return [String(base[0]), body]

## Empurra o horário para fora do silêncio (para o fim dele, mais uns minutos: sem acumular).
static func _out_of_quiet(at: int) -> int:
	var t := at
	for k in 24:
		var h := int(Time.get_datetime_dict_from_unix_time(t + _tz()).hour)
		if not NotifPrefs.in_quiet(h): return t
		t += 3600
	return t

static func _tz() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

static func _day_key(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + _tz())
	return "%d-%d-%d" % [d.year, d.month, d.day]
