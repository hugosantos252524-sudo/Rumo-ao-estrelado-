class_name NotifySys
extends RefCounted
## Central de notificações: tudo o que pede atenção do jogador, com destino na interface.

static func items(s: Dictionary) -> Array:
	var out := []
	if s.is_empty(): return out
	if s.offers.size() > 0:
		out.append({"t": "%d proposta(s) de transferência" % s.offers.size(), "go": "transfers", "c": UI.BLUE})
	if s.cc.st == "offer":
		out.append({"t": "O treinador lançou um desafio", "go": "training", "c": UI.GOLD})
	var mdisp := MissionSys.list(s, "disponivel").size()
	if mdisp > 0:
		out.append({"t": "%d missão(ões) esperando resposta" % mdisp, "go": "missions", "c": UI.GOLD})
	if int(s.pts) > 0:
		out.append({"t": "%d ponto(s) de atributo para distribuir" % s.pts, "go": "player", "c": UI.GREEN})
	if int(s.get("tp", 0)) > int(s.get("tu", 0)) and int(s.get("tu", 0)) < 4:
		out.append({"t": "Nova habilidade para liberar", "go": "player", "c": UI.GREEN})
	if s.stage == "pro" and int(s.cy) <= 1:
		out.append({"t": "Seu contrato termina no fim da temporada", "go": "transfers", "c": UI.RED})
	if int(s.get("inj_days", 0)) > 0:
		out.append({"t": "Lesionado: %d dia(s) de recuperação" % s.inj_days, "go": "medical", "c": UI.RED})
	var nd := int(s.day) + 1
	if nd < s.cal.size() and s.cal[nd].t == CalendarSys.PARTIDA:
		out.append({"t": "Amanhã tem jogo: " + CalendarSys.describe(s, nd), "go": "match", "c": UI.RED})
	if not GameManager.pending_event().is_empty():
		out.append({"t": "Um evento espera a sua decisão", "go": "home", "c": UI.GOLD})
	var un := NewsSys.unread(s)
	if un > 0:
		out.append({"t": "%d notícia(s) nova(s)" % un, "go": "news", "c": UI.WHITE})
	if s.has("wg"):
		var left := 0
		for g in s.wg.goals:
			if not g.done: left += 1
		if left > 0 and CalendarSys.weekday(int(s.day)) >= 4:
			out.append({"t": "%d meta(s) da semana pendente(s)" % left, "go": "home", "c": UI.GREEN})
	# vida pessoal (prioridade alta primeiro; no máximo 3 avisos para não bombardear)
	if s.has("love") and s.has("vida"):
		var life_n := []
		if s.love.get("move", false):
			life_n.append({"t": "Mudança de país: decida com %s" % LoveSys.name_of(s, LoveSys.partner_id(s)), "go": "life", "c": UI.RED, "tab": "rel"})
		var wd: Dictionary = s.love.wedding
		if not wd.is_empty() and int(wd.day) - int(s.day) <= 3 and int(wd.day) >= int(s.day):
			life_n.append({"t": "Seu casamento é %s" % ("HOJE" if int(wd.day) == int(s.day) else "em %d dia(s)" % (int(wd.day) - int(s.day))), "go": "life", "c": UI.GOLD, "tab": "rel"})
		if not s.love.msg.is_empty() and LoveSys.has_partner(s):
			life_n.append({"t": "%s enviou uma mensagem" % LoveSys.name_of(s, LoveSys.partner_id(s)), "go": "life", "c": Color("#ff5f7a"), "tab": "rel"})
		var dd: Dictionary = s.love.date
		if not dd.is_empty() and int(dd.day) == int(s.day):
			life_n.append({"t": "Encontro marcado hoje com %s" % LoveSys.name_of(s, String(dd.gid)), "go": "home", "c": Color("#ff5f7a")})
		var bd := LoveSys.birthday_in(s)
		if bd >= 0 and bd <= 2:
			life_n.append({"t": "Aniversário de %s %s" % [LoveSys.name_of(s, LoveSys.partner_id(s)), "HOJE" if bd == 0 else "em %d dia(s)" % bd], "go": "life", "c": UI.GOLD, "tab": "rel"})
		if int(s.vida.preg) >= 0 and int(s.vida.preg) - VidaSys.abs_week(s) <= 1:
			life_n.append({"t": "O bebê chega nos próximos dias!", "go": "life", "c": UI.GOLD, "tab": "familia"})
		out.append_array(life_n.slice(0, 3))
	if SocialSys.can_post(s) and float(s.pop) >= 10:
		out.append({"t": "Seus fãs esperam um post hoje", "go": "social", "c": Color("#ff5fa2")})
	return out
