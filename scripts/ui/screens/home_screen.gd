extends Screen

static var _last_msg := ""   # última mensagem dela que já tocou o aviso
## INÍCIO: compromisso do dia (fluxo central), próximos dias, status e avisos.

func build() -> void:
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
	# avisos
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
	# metas da semana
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
	# objetivos e notícias
	var ob := UI.section(box, "OBJETIVOS DA TEMPORADA")
	for o in s.objectives:
		var done := SeasonSys.objective_done(s, o)
		var val := SeasonSys.objective_value(s, o)
		var txt := "%.2f" % val if o.k == "avg" else str(int(val))
		ob.add_child(UI.label(("[OK] " if done else "[  ] ") + String(o.t) + "  (" + txt + ")", UI.FS - 3, UI.GREEN if done else UI.WHITE))
	var nv := UI.section(box, "ÚLTIMAS NOTÍCIAS")
	for n in s.news.slice(0, 3):
		nv.add_child(UI.label("• " + String(n.t), UI.FS - 4, UI.WHITE if n.get("new", false) else UI.MUTED))
	nv.add_child(UI.button("ABRIR NOTÍCIAS", func(): main.go("news"), "ghost", 66))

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
