extends Screen

static var _last_msg := ""   # última mensagem dela que já tocou o aviso
## INÍCIO: compromisso do dia (fluxo central), próximos dias, status e avisos.

func build() -> void:
	# v22.5: HUB 2.0 (padrão) ou a interface anterior (Configurações > Interface > CLÁSSICA)
	if ImmersiveMode.enabled():
		_hub2(S())
		return
	_classic()

func _classic() -> void:
	var s := S()
	_hero_banner(s)
	DayPanel.build(box, self)
	# próximos 7 dias
	var cv := UI.section(box, "PRÓXIMOS DIAS")
	var strip := UI.hbox(6)
	for d in range(int(s.day) + 1, mini(int(s.day) + 8, s.cal.size())):
		var e: Dictionary = s.cal[d]
		var col: Color = CalendarSys.COLOR.get(e.t, UI.RED)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.sb(col.darkened(0.7), col.darkened(0.2), 2, 12, 4))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv := UI.vbox(2)
		pv.add_child(UI.label(CalendarSys.WEEKDAYS[CalendarSys.weekday(d)], 16, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
		pv.add_child(UI.tex(Assets.cal_icon(e.t), Vector2(0, 40)))
		var lb := UI.label(CalendarSys.label(e).left(7), 14, col.lightened(0.3), true, HORIZONTAL_ALIGNMENT_CENTER)
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF
		pv.add_child(lb)
		p.add_child(pv)
		strip.add_child(p)
	cv.add_child(strip)
	cv.add_child(UI.button("VER CALENDÁRIO COMPLETO", func(): main.go("calendar"), "ghost", 66))
	# status
	var st := UI.section(box, "COMO VOCÊ ESTÁ")
	var hh := UI.hbox(14)
	hh.add_child(UI.portrait(Assets.hero_face(s.hero, PlayerLogic.mood(s)), 130, UI.RED))
	var bars := UI.vbox(6)
	UI.stat(bars, "Energia", s.en, 100, UI.GREEN)
	UI.stat(bars, "Moral", s.mor, 100, UI.GOLD)
	UI.stat(bars, "Confiança", s.conf, 100, UI.BLUE)
	UI.stat(bars, "Confiança do técnico", s.coach, 100, UI.RED)
	hh.add_child(bars)
	st.add_child(hh)
	if GameManager.injured():
		st.add_child(UI.option("LESIONADO · %d dia(s)" % s.inj_days, String(MedicalSys.info(s).type) + " · abrir departamento médico", func(): main.go("medical"), UI.RED))
	_life_card(s)
	_alerts(s)
	_weekly_goals(s)
	_season_goals(s)
	var nv := UI.section(box, "ÚLTIMAS NOTÍCIAS")
	for n in s.news.slice(0, 3):
		nv.add_child(UI.label("• " + String(n.t), UI.FS - 4, UI.WHITE if n.get("new", false) else UI.MUTED))
	nv.add_child(UI.button("ABRIR NOTÍCIAS", func(): main.go("news"), "ghost", 66))

## Avisos que pedem ação (propostas, desafio do técnico, missões, pontos e habilidades).
func _alerts(s: Dictionary) -> void:
	var alerts := []
	if s.offers.size() > 0: alerts.append(["%d proposta(s) de transferência" % s.offers.size(), "transfers"])
	if s.cc.st == "offer": alerts.append(["Desafio do treinador esperando resposta", "training"])
	var mdisp := MissionSys.list(s, "disponivel").size()
	if mdisp > 0: alerts.append(["%d missão(ões) disponível(is)" % mdisp, "missions"])
	if int(s.pts) > 0: alerts.append(["%d ponto(s) de atributo para distribuir" % s.pts, "player"])
	if int(s.get("tp", 0)) > int(s.get("tu", 0)) and int(s.tu) < 4: alerts.append(["Nova habilidade disponível", "player"])
	for a in alerts:
		var target: String = a[1]
		box.add_child(UI.nav_row(a[0], "Toque para ver", func(): main.go(target), UI.GOLD, UI.go_icon(target)))

## Metas da semana (as mesmas do sistema semanal; só exibição).
func _weekly_goals(s: Dictionary) -> void:
	if s.has("wg"):
		var wv := UI.section(box, "METAS DA SEMANA", UI.GREEN)
		for g in s.wg.goals:
			var pr: int = mini(WeeklyGoals.progress(s, g), WeeklyGoals.target(g))
			var row := UI.hbox(10)
			row.add_child(UI.tex(Assets.lib_icon("selo_estrela" if g.done else "alvo"), Vector2(40, 40)))
			row.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			row.add_child(UI.label(g.t, UI.FS - 3, UI.GREEN if g.done else UI.WHITE, g.done))
			var pl := UI.label("%d/%d" % [pr, WeeklyGoals.target(g)], UI.FS - 3, UI.GREEN if g.done else UI.MUTED, true, HORIZONTAL_ALIGNMENT_RIGHT)
			pl.autowrap_mode = TextServer.AUTOWRAP_OFF
			pl.size_flags_horizontal = Control.SIZE_SHRINK_END
			row.add_child(pl)
			wv.add_child(row)
		wv.add_child(UI.small("+20 XP por meta · todas: +€ 200 e moral +3" + ("  ·  BÔNUS GARANTIDO!" if s.wg.bonus else "")))

## Objetivos da temporada (do SeasonSys; só exibição).
func _season_goals(s: Dictionary) -> void:
	var ob := UI.section(box, "OBJETIVOS DA TEMPORADA")
	for o in s.objectives:
		var done := SeasonSys.objective_done(s, o)
		var val := SeasonSys.objective_value(s, o)
		var txt := "%.2f" % val if o.k == "avg" else str(int(val))
		ob.add_child(UI.label(("[OK] " if done else "[  ] ") + String(o.t) + "  (" + txt + ")", UI.FS - 3, UI.GREEN if done else UI.WHITE))

const MOOD_TXT := {"feliz": "MOTIVADO", "confiante": "CONFIANTE", "neutro": "FOCADO", "cansado": "CANSADO", "triste": "ABALADO"}

## Painel do protagonista: arte de corpo inteiro, OVR/POT, humor e forma recente.
func _hero_banner(s: Dictionary) -> void:
	var c := UI.card(UI.RED, Color("#1a0a0f"))
	var h := UI.hbox(10)
	c.add_child(h)
	h.add_child(HeroStage.new(Assets.hero_body(s.hero), Vector2(170, 330), UI.RED))
	var v := UI.vbox(6)
	v.add_child(UI.disp(String(s.n).to_upper(), 46, UI.WHITE))
	v.add_child(UI.label("%s · %s · %d anos" % [s.pos, s.sty, s.age], UI.FS - 5, UI.MUTED))
	var nums := UI.hbox(18)
	for it in [["OVR", PlayerLogic.ovr(s), UI.RED], ["POT", s.pot, UI.GOLD], ["NÍVEL", s.lvl, UI.BLUE]]:
		var nv := UI.vbox(-8)
		nv.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var num := UI.disp(str(it[1]), 72, it[2], HORIZONTAL_ALIGNMENT_CENTER)
		nv.add_child(num)
		if not Motion.reduced() and int(it[1]) > 3: FX.count(num, maxf(0.0, float(it[1]) - 14.0), float(it[1]), "%d", 0.9)
		var nl := UI.label(it[0], 16, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		nl.autowrap_mode = TextServer.AUTOWRAP_OFF
		nv.add_child(nl)
		nums.add_child(nv)
	v.add_child(nums)
	var mood := PlayerLogic.mood(s)
	v.add_child(UI.badge("HUMOR: " + String(MOOD_TXT.get(mood, "FOCADO")), UI.GREEN if mood in ["feliz", "confiante"] else (UI.GOLD if mood == "neutro" else UI.RED)))
	var fh := UI.hbox(6)
	var fl := UI.label("FORMA", 16, UI.MUTED, true)
	fl.autowrap_mode = TextServer.AUTOWRAP_OFF
	fh.add_child(fl)
	fh.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var form: Array = s.get("form", [])
	if form.is_empty():
		fh.add_child(UI.label("sem jogos ainda", 16, UI.MUTED))
	for r in form:
		var rv := float(r)
		var col := UI.GREEN if rv >= 7.0 else (UI.GOLD if rv >= 6.0 else UI.RED)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.sb(col.darkened(0.45), col, 2, 10, 6))
		var l := UI.label("%.1f" % rv, 17, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		p.add_child(l)
		fh.add_child(p)
	v.add_child(fh)
	h.add_child(v)
	box.add_child(c)

## SUA VIDA: o resumo da vida pessoal no INÍCIO (parceira, mensagem, encontro, família, patrimônio).
func _life_card(s: Dictionary) -> void:
	VidaSys.ensure(s)
	var pink := Color("#ff5f7a")
	var sec := UI.section(box, "SUA VIDA", pink)
	if LoveSys.has_partner(s):
		var gid := LoveSys.partner_id(s)
		var c := LoveSys.contact(s, gid)
		var h := UI.hbox(12)
		h.add_child(UI.portrait(Assets.girl(gid, LoveSys.expr(s, gid)), 96, pink))
		var v := UI.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.label(LoveSys.name_of(s, gid), UI.FS + 2, Color.WHITE, true))
		v.add_child(UI.label("%s · %d/100" % [LoveSys.stage_label(s, gid), int(c.lvl)], UI.FS - 5, pink, true))
		var st := LoveSys.state(s)
		v.add_child(UI.badge(st, LoveSys.state_color(st)))
		h.add_child(v)
		sec.add_child(h)
		if not s.love.msg.is_empty():
			sec.add_child(UI.option("%s mandou uma mensagem" % LoveSys.name_of(s, gid), "Toque para responder", func(): _open_life("rel"), pink))
			# toque de celular só quando a mensagem é nova (não a cada redesenho do INÍCIO)
			var mk := "%s:%s" % [str(s.love.msg.get("tid", "")), str(s.love.msg.get("d", ""))]
			if mk != _last_msg:
				_last_msg = mk
				AudioManager.sfx("message")
		var dd: Dictionary = s.love.date
		if not dd.is_empty():
			sec.add_child(UI.small("Encontro marcado: %s (%s)" % [CalendarSys.date_str(s, int(dd.day)), Data.life_item("dates", String(dd.id)).get("n", "")]))
		var bd := LoveSys.birthday_in(s)
		if bd >= 0 and bd <= 5: sec.add_child(UI.badge("Aniversário dela " + ("HOJE" if bd == 0 else "em %d dia(s)" % bd), UI.GOLD))
	elif LoveSys.adult(s):
		sec.add_child(UI.label("Coração livre · %d pessoa(s) conhecida(s)" % (s.love.contacts as Dictionary).size(), UI.FS - 3, Color.WHITE, true))
	var kids := (s.vida.kids as Array).size()
	var fam := "Harmonia familiar %d%%" % int(VidaSys.harmony(s)) + (" · %d filho(s)" % kids if kids > 0 else "")
	if int(s.vida.preg) >= 0: fam += " · bebê a caminho"
	sec.add_child(UI.label(fam, UI.FS - 5, UI.GOLD, true))
	# v20.7: compromisso pessoal marcado e discussão em aberto
	var np := PersonalSys.next_pc(s)
	if not np.is_empty():
		var dd0 := int(np.day) - int(s.day)
		sec.add_child(UI.badge("%s: %s" % ["HOJE" if dd0 == 0 else CalendarSys.short_date(s, int(np.day)), String(np.pc.t)], UI.GOLD))
	var ag := PersonalSys.arg_open(s)
	if not ag.is_empty() and not bool(ag.get("used", false)):
		sec.add_child(UI.badge("Discussão com %s: converse numa folga" % String(ag.n), UI.RED))
	var w := VidaSys.wealth(s)
	sec.add_child(UI.label("Patrimônio %s · felicidade %d · estresse %d" % [FinanceSys.fmt(float(w.net)), int(s.life.happy), int(s.life.stress)], UI.FS - 6, UI.MUTED))
	sec.add_child(UI.button("ABRIR VIDA", func(): _open_life("rel"), "ghost", 72))

func _open_life(tab: String) -> void:
	main.set_meta("life_tab", tab)
	main.go("life")

# ======================================================================= HUB 2.0 (v22.5)
## Centro da carreira: data e temporada, próximo compromisso, o dia de hoje (mesmo painel de
## sempre), notícias e eventos, resumo da carreira e atalhos com arte para os módulos.
## Tudo vem do save; nenhum número inventado.
func _hub2(s: Dictionary) -> void:
	_hub_date(s)
	_hub_next(s)
	DayPanel.build(box, self)   # o compromisso do dia continua sendo o fluxo central
	if GameManager.injured():
		box.add_child(UI.option("LESIONADO · %d dia(s)" % s.inj_days, String(MedicalSys.info(s).type) + " · abrir departamento médico", func(): main.go("medical"), UI.RED))
	_alerts(s)
	_hub_news_events(s)
	_hub_summary(s)
	_hub_tiles(s)
	_life_card(s)
	_weekly_goals(s)
	_season_goals(s)

## Faixa com a data de hoje e a temporada.
func _hub_date(s: Dictionary) -> void:
	var c := HubKit.card(UI.GOLD, 10)
	var h := UI.hbox(10)
	var ic := UI.tex(Assets.lib_icon("calendario"), Vector2(32, 32))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var yr := CalendarSys.FIRST_YEAR + int(s.seas) - 1
	var l := UI.label("%s   |   TEMPORADA %d · %s" % [CalendarSys.date_str(s).to_upper(), yr, String(Data.stage(s.stage).n).to_upper()], UI.FS - 8, UI.GOLD, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	c.add_child(h)
	box.add_child(c)

## Próximo compromisso: o próximo jogo do calendário (escudos, competição, data, horário, mando).
func _hub_next(s: Dictionary) -> void:
	var md := CalendarSys.next_match_day(s)
	var c := HubKit.card(UI.RED)
	var v := UI.vbox(10)
	c.add_child(v)
	v.add_child(HubKit.head("PRÓXIMO COMPROMISSO", Assets.icon("bola"), UI.GOLD, func(): main.go("calendar"), "CALENDÁRIO"))
	if md < 0:
		v.add_child(UI.label("Sem jogos restantes nesta temporada.", UI.FS - 4, UI.MUTED))
		box.add_child(c)
		return
	var e: Dictionary = s.cal[md]
	var comp := String(e.get("comp", "liga"))
	var opp := CalendarSys.opponent(s, e)
	var home := true if comp != "liga" else LeagueSys.is_home(s, int(e.round))
	var us: String = String(s.club) if comp != "selecao" else "Seleção"
	var row := UI.hbox(6)
	row.add_child(HubKit.crest_name(us if home else opp, 92, 20))
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(UI.disp("VS", 52, UI.RED.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(mid)
	row.add_child(HubKit.crest_name(opp if home else us, 92, 20))
	v.add_child(row)
	var cl := ""
	if comp == "liga": cl = "%s · %dª RODADA" % [String(Data.stage(s.stage).n).to_upper(), int(e.round) + 1]
	else: cl = CalendarSys.describe(s, md).to_upper()
	var cll := UI.label(cl, UI.FS - 7, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
	cll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cll)
	var dd := md - int(s.day)
	var when := "HOJE" if dd == 0 else ("AMANHÃ" if dd == 1 else "EM %d DIAS" % dd)
	var pills := UI.hbox(8)
	pills.add_child(HubKit.pill("%s %s" % [CalendarSys.WEEKDAYS[CalendarSys.weekday(md)], CalendarSys.short_date(s, md)], UI.WHITE, Assets.lib_icon("calendario")))
	pills.add_child(HubKit.pill(CalendarSys.kickoff(e), UI.WHITE))
	pills.add_child(HubKit.pill("EM CASA" if home else "FORA", UI.GOLD if home else UI.MUTED, Assets.icon("estadio")))
	pills.add_child(HubKit.pill(when, UI.GREEN if dd == 0 else UI.GOLD))
	v.add_child(pills)
	# estádio: o mesmo dado do calendário (banco da liga); só aparece quando existe
	var stadium := String(Data.league_team(us if home else opp).get("estadio", ""))
	if stadium != "": v.add_child(HubKit.pill(stadium, UI.MUTED, Assets.lib_icon("jornal_estadio")))
	# no dia do jogo o botão IR PARA A PARTIDA fica no painel do dia, logo abaixo (um só)
	if dd > 0: v.add_child(UI.button("VER PRÉ-JOGO", func(): main.go("match"), "ghost", 72))
	box.add_child(c)

## Notícias (a mais recente, com miniatura) e eventos dos próximos dias, lado a lado.
func _hub_news_events(s: Dictionary) -> void:
	var h := UI.hbox(12)
	# notícias
	var nc := HubKit.card(UI.RED, 12)
	nc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nv := UI.vbox(8)
	nc.add_child(nv)
	var unread := NewsSys.unread(s)
	nv.add_child(HubKit.head("NOTÍCIAS" + (" (%d)" % unread if unread > 0 else ""), Assets.lib_icon("jornal1"), UI.GOLD))
	var news: Array = s.get("news", [])
	if news.is_empty():
		nv.add_child(UI.label("Nenhuma notícia ainda.", UI.FS - 7, UI.MUTED))
	else:
		var it: Dictionary = news[0]
		var th := UI.tex(Assets.tex(String(NewsSys.visual(it).thumb)), Vector2(0, 110), true)
		th.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.add_child(th)
		var nl := UI.label(String(it.t), UI.FS - 8, UI.WHITE if it.get("new", false) else UI.MUTED, true)
		nl.max_lines_visible = 3
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nv.add_child(nl)
	nv.add_child(UI.button("VER TODAS", func(): main.go("news"), "ghost", 72))
	h.add_child(nc)
	# eventos (do calendário único: só os compromissos fora da rotina de treino)
	var ec := HubKit.card(UI.GOLD, 12)
	ec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ev := UI.vbox(8)
	ec.add_child(ev)
	ev.add_child(HubKit.head("EVENTOS", Assets.lib_icon("selo_estrela"), UI.GOLD))
	var n := 0
	for d in range(int(s.day) + 1, mini(int(s.day) + 21, s.cal.size())):
		var e: Dictionary = s.cal[d]
		var t := String(e.t)
		var personal: bool = e.has("pc") and String(e.pc.get("res", "")) == ""
		if t in ["TREINO", "TATICO", "RECUPERACAO"] and not personal: continue
		var r := UI.hbox(8)
		var ic := UI.tex(Assets.cal_icon(t), Vector2(34, 34))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(ic)
		var rv := UI.vbox(-2)
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dl := UI.label(CalendarSys.short_date(s, d), 14, CalendarSys.COLOR.get(t, UI.GOLD), true)
		dl.autowrap_mode = TextServer.AUTOWRAP_OFF
		rv.add_child(dl)
		var txt := String(e.pc.t) if personal else CalendarSys.describe(s, d)
		if txt == "": txt = CalendarSys.label(e)
		var tl := UI.label(txt, 15, UI.WHITE, true)
		tl.max_lines_visible = 2
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rv.add_child(tl)
		r.add_child(rv)
		ev.add_child(r)
		n += 1
		if n >= 3: break
	if n == 0: ev.add_child(UI.label("Só treinos nos próximos dias.", UI.FS - 7, UI.MUTED))
	ev.add_child(UI.button("CALENDÁRIO", func(): main.go("calendar"), "ghost", 72))
	h.add_child(ec)
	box.add_child(h)

## Resumo da carreira (totais reais do save), forma recente e conquistas.
func _hub_summary(s: Dictionary) -> void:
	var c := HubKit.card(UI.RED)
	var v := UI.vbox(10)
	c.add_child(v)
	v.add_child(HubKit.head("RESUMO DA CARREIRA", Assets.lib_icon("grafico_sobe"), UI.GOLD, func(): main.go("player"), "JOGADOR"))
	var row := UI.hbox(4)
	var gm := int(s.get("gm", 0))
	var avg := "-" if gm == 0 else "%.1f" % (float(s.get("rs", 0.0)) / float(gm))
	row.add_child(HubKit.stat_cell(str(int(s.get("g", 0))), "Gols", UI.WHITE))
	row.add_child(HubKit.stat_cell(str(int(s.get("as", 0))), "Assist.", UI.WHITE))
	row.add_child(HubKit.stat_cell(str(gm), "Partidas", UI.WHITE))
	row.add_child(HubKit.stat_cell(avg, "Média", UI.GOLD))
	v.add_child(row)
	var ss: Dictionary = s.get("season_stats", {})
	if not ss.is_empty():
		var sl := UI.label("Nesta temporada: %d jogo(s) · %d gol(s) · %d assistência(s)" % [int(ss.get("gm", 0)), int(ss.get("g", 0)), int(ss.get("as", 0))], UI.FS - 8, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(sl)
	var fh := UI.hbox(6)
	var fl := UI.label("FORMA", 15, UI.MUTED, true)
	fl.autowrap_mode = TextServer.AUTOWRAP_OFF
	fl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fh.add_child(fl)
	var form: Array = s.get("form", [])
	if form.is_empty(): fh.add_child(UI.label("sem jogos ainda", 15, UI.MUTED))
	for r in form:
		var rv := float(r)
		var col := UI.GREEN if rv >= 7.0 else (UI.GOLD if rv >= 6.0 else UI.RED)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.sb(col.darkened(0.45), col, 2, 10, 6))
		var l := UI.label("%.1f" % rv, 16, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		p.add_child(l)
		fh.add_child(p)
	v.add_child(fh)
	var ach := (s.get("ach", []) as Array).size()
	v.add_child(UI.nav_row("CONQUISTAS: %d de %d" % [ach, Data.achievements.size()], "%d título(s) · %d vez(es) melhor em campo" % [(s.get("titles", []) as Array).size(), int(s.get("motm", 0))], func(): main.go("achievements"), UI.GOLD, Assets.lib_icon("selo_taca")))
	box.add_child(c)

## Atalhos com arte para os módulos (3 x 2). Subtítulos com dados reais.
func _hub_tiles(s: Dictionary) -> void:
	var md := CalendarSys.next_match_day(s)
	var dd := md - int(s.day) if md >= 0 else -1
	var pos := ""
	if s.get("lg", {}).has("t"): pos = "%dº na liga" % LeagueSys.position(s)
	var tiles := [
		["Jogador", "OVR %d · POT %d" % [PlayerLogic.ovr(s), int(s.pot)], "evolucao", Assets.icon("medalha"), "player", str(int(s.pts)) if int(s.pts) > 0 else ""],
		["Treinamento", "Energia %d%%" % int(s.en), "ct", Assets.icon("chuteira"), "training", "!" if String(s.cc.st) == "offer" else ""],
		["Partida", "Jogo hoje" if dd == 0 else ("Sem jogos" if dd < 0 else "Em %d dia(s)" % dd), "jogo", Assets.icon("bola"), "match", ""],
		["Clube", pos if pos != "" else String(s.club), "sede", Assets.icon("escudo"), "club", str(s.offers.size()) if s.offers.size() > 0 else ""],
		["Vida pessoal", "Felicidade %d" % int(s.get("life", {}).get("happy", 0)), "casa_familia", Assets.lib_icon("coracao"), "life", ""],
		["Calendário", CalendarSys.short_date(s, int(s.day)), "sala_treinador", Assets.lib_icon("calendario"), "calendar", ""],
	]
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for t in tiles:
		var target := String(t[4])
		g.add_child(HubKit.tile(String(t[0]), String(t[1]), Assets.bg(String(t[2])), t[3], func(): main.go(target), UI.RED, String(t[5])))
	box.add_child(g)
