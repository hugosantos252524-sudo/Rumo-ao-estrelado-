extends Screen
## VIDA — relacionamentos, família, imóveis, garagem, investimentos e finanças numa tela só.
## As abas trocam o conteúdo dentro do mesmo container (sem empilhar telas). Cada aba tem um
## objetivo principal; ações que custam dinheiro mostram o preço antes e respeitam o saldo.

const TABS := [["rel", "Relações", "v19_rel"], ["familia", "Família", "v19_familia"], ["imoveis", "Imóveis", "v19_imoveis"],
	["garagem", "Garagem", "v19_garagem"], ["invest", "Investir", "v19_invest"], ["financas", "Finanças", "v19_financas"]]
const PINK := Color("#ff5f7a")
## Dica do Hugo de cada aba (aparece uma vez, na primeira visita).
const TAB_TIP := {"rel": "namorada", "familia": "familia", "imoveis": "casa", "garagem": "garagem", "invest": "investimentos", "financas": "financas"}

var tab := "rel"
var _veh_filter := "todos"

func build() -> void:
	var s := S()
	VidaSys.ensure(s)
	tab = String(main.get_meta("life_tab", "rel"))
	_header(s)
	_tabs()
	match tab:
		"rel": _rel(s)
		"familia": _familia(s)
		"imoveis": _imoveis(s)
		"garagem": _garagem(s)
		"invest": _invest(s)
		"financas": _financas(s)

func _go_tab(id: String) -> void:
	main.set_meta("life_tab", id)
	refresh()
	Motion.cascade(box, 6, 0.04)
	if is_instance_valid(scroll): scroll.scroll_vertical = 0
	if TAB_TIP.has(id): main.hugo_once(String(TAB_TIP[id]), "life")

func _done(r: Dictionary) -> void:
	GameManager.save_now()
	GameManager.changed()
	main.result(r, refresh)

# ------------------------------------------------------------------ topo e abas
func _header(s: Dictionary) -> void:
	var c := UI.card(PINK, Color("#1a0a10"))
	var h := UI.hbox(14)
	h.add_child(UI.tex(Assets.life_icon("ic_conquista"), Vector2(84, 76)))
	var v := UI.vbox(0)
	v.add_child(UI.disp("VIDA", 58, Color.WHITE))
	v.add_child(UI.small("Sua história fora dos gramados"))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var w := VidaSys.wealth(s)
	var r := UI.vbox(0)
	r.add_child(UI.label("PATRIMÔNIO", 15, UI.MUTED, true, HORIZONTAL_ALIGNMENT_RIGHT))
	r.add_child(UI.disp(FinanceSys.fmt(w.net), 34, UI.GREEN if float(w.net) >= 0 else UI.RED, HORIZONTAL_ALIGNMENT_RIGHT))
	r.add_child(UI.label("Felicidade %d · %s" % [int(s.life.happy), String(VidaSys.style(s).n)], 15, UI.GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT))
	h.add_child(r)
	c.add_child(h)
	box.add_child(c)

func _tabs() -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for t in TABS:
		var id: String = t[0]
		var on := id == tab
		var b := Button.new()
		b.name = "Aba_" + id
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", UI.glow(UI.sb(Color("#3a0d18") if on else Color("#160a0d"), PINK if on else Color("#4a1520"), 2, 14, 6), PINK, 10 if on else 0, 0.4 if on else 0.0))
		b.add_theme_stylebox_override("hover", UI.sb(Color("#22101a"), PINK, 2, 14, 6))
		b.add_theme_stylebox_override("pressed", UI.sb(Color("#2a0f17"), PINK, 2, 14, 6))
		var hb := UI.hbox(6)
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(UI.tex(Assets.life_icon(t[2]), Vector2(52, 52)))
		var l := UI.label(String(t[1]), UI.FS - 4, Color.WHITE if on else UI.MUTED, true)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(l)
		b.add_child(hb)
		UI.press_fx(b)
		b.pressed.connect(func():
			if not UI.tap_ok(): return
			AudioManager.sfx("click")
			_go_tab(id))
		g.add_child(b)
	box.add_child(g)

# ------------------------------------------------------------------ RELACIONAMENTOS
func _rel(s: Dictionary) -> void:
	if not LoveSys.adult(s):
		var c := UI.section(box, "VIDA AMOROSA", PINK)
		var h := UI.hbox(12)
		h.add_child(UI.portrait(Assets.hugo("confiante"), 100, UI.GOLD))
		h.add_child(UI.label("\"Agora o foco é a base, craque. A vida amorosa abre quando você fizer 18 anos. Até lá: família, amigos e treino!\"", UI.FS - 2, UI.WHITE, true))
		c.add_child(h)
		c.add_child(UI.small("Faltam %d temporada(s)." % (LoveSys.MIN_AGE - int(s.age))))
		return
	if s.love.get("move", false): _move_card(s)
	if LoveSys.has_partner(s): _partner(s)
	else: _single(s)

func _stage_bar(lvl: float) -> Control:
	var v := UI.vbox(2)
	var b := UI.bar(lvl, 100, PINK, 14)
	v.add_child(b)
	return v

func _humor_word(m: float) -> String:
	if m >= 80: return "Radiante"
	if m >= 60: return "Feliz"
	if m >= 40: return "Tranquila"
	if m >= 22: return "Chateada"
	return "Magoada"

func _partner(s: Dictionary) -> void:
	var gid := LoveSys.partner_id(s)
	var g := Data.girl(gid)
	var c := LoveSys.contact(s, gid)
	var st := LoveSys.state(s)
	var card := UI.card(PINK, Color("#170910"))
	var v := UI.vbox(10)
	var h := UI.hbox(14)
	var pic := UI.portrait(Assets.girl(gid, LoveSys.expr(s, gid)), 170, PINK)
	h.add_child(pic)
	FX.breathe(pic)
	var info := UI.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.disp(LoveSys.name_of(s, gid).to_upper(), 50, Color.WHITE))
	info.add_child(UI.label("%d anos · %s" % [LoveSys.age_of(s, gid), g.get("prof", "")], UI.FS - 4, UI.MUTED, true))
	var sh := UI.hbox(6)
	sh.add_child(UI.tex(Assets.life_icon("etapa_" + LoveSys.stage_icon(s, gid)), Vector2(40, 36)))
	sh.add_child(UI.label(LoveSys.stage_label(s, gid), UI.FS - 1, PINK, true))
	info.add_child(sh)
	info.add_child(UI.label("Relacionamento %d/100" % int(c.lvl), UI.FS - 6, UI.WHITE, true))
	info.add_child(_stage_bar(float(c.lvl)))
	info.add_child(UI.badge(st, LoveSys.state_color(st)))
	h.add_child(info)
	v.add_child(h)
	var q := UI.label("\"%s\"" % g.get("quote", ""), UI.FS - 5, Color(1, 0.85, 0.9, 0.85))
	v.add_child(q)
	# medidores
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 10)
	gr.add_theme_constant_override("v_separation", 6)
	for it in [["Humor", _humor_word(float(c.mood)), float(c.mood), UI.GOLD], ["Confiança", "%d%%" % int(c.trust), float(c.trust), UI.BLUE],
			["Afinidade", "%d%%" % int(c.aff), float(c.aff), PINK], ["Ciúmes", "Alto" if float(c.jealous) >= 65 else ("Médio" if float(c.jealous) >= 40 else "Baixo"), float(c.jealous), UI.RED]]:
		var cell := UI.vbox(2)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lh := UI.hbox(6)
		var a := UI.label(String(it[0]), UI.FS - 6, UI.MUTED, true)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lh.add_child(a)
		lh.add_child(UI.label(String(it[1]), UI.FS - 5, it[3], true, HORIZONTAL_ALIGNMENT_RIGHT))
		cell.add_child(lh)
		cell.add_child(UI.bar(float(it[2]), 100, it[3], 8))
		gr.add_child(cell)
	v.add_child(gr)
	card.add_child(v)
	box.add_child(card)
	FX.pop_in(card, 0.0, 0.92)
	_message(s, gid)
	_actions(s, gid)
	_next_steps(s, gid)
	_history(s)

## Mensagem dela esperando resposta (as escolhas mudam o relacionamento).
func _message(s: Dictionary, gid: String) -> void:
	var m: Dictionary = s.love.msg
	if m.is_empty(): return
	var t: Dictionary = {}
	for x in Data.talks:
		if String(x.id) == String(m.tid): t = x
	if t.is_empty(): return
	var c := UI.section(box, "MENSAGEM DE %s" % LoveSys.name_of(s, gid).to_upper(), PINK)
	var h := UI.hbox(10)
	h.add_child(UI.portrait(Assets.girl(gid, "normal"), 84, PINK))
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", UI.sb(Color("#2a1018"), Color("#5a1c2c"), 2, 16, 14))
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.add_child(UI.label(String(t.t), UI.FS - 2, Color.WHITE, true))
	h.add_child(bubble)
	c.add_child(h)
	c.add_child(UI.small(String(m.get("d", ""))))
	for i in t.o.size():
		var n: int = i
		c.add_child(UI.button(String(t.o[i].t), func():
			var r := LoveSys.answer_msg(s, n)
			_done(r), "ghost", 76))

func _actions(s: Dictionary, gid: String) -> void:
	var c := UI.section(box, "INTERAGIR", PINK)
	var talk_ok := LoveSys.can_talk(s)
	c.add_child(UI.option("Conversar", "Uma conversa por dia" if talk_ok else "Vocês já conversaram hoje", func(): _talk(s, gid), PINK if talk_ok else UI.MUTED))
	var dd: Dictionary = s.love.date
	var date_txt := "Hoje é folga: escolha o programa" if LoveSys.is_folga(s) else "Marca no próximo dia de folga"
	if not dd.is_empty(): date_txt = "Marcado para %s: %s" % [CalendarSys.date_str(s, int(dd.day)), Data.life_item("dates", String(dd.id)).get("n", "")]
	c.add_child(UI.option("Encontro", date_txt, func(): _date_picker(s, gid), PINK))
	c.add_child(UI.option("Dar presente", "Flores, perfume, relógio ou joia", func(): _gift_picker(s, gid), PINK))
	var stg := String(s.love.stage)
	if stg == "namoro":
		var okp := LoveSys.can_propose(s)
		c.add_child(UI.option("Pedir em noivado", "Pronto para o grande passo" if okp else "Requer relacionamento 85+, confiança 70+ e 90 dias juntos", func():
			if LoveSys.can_propose(s): _ring_picker(s)
			else: main.toast("Ainda não é o momento: fortaleça o relacionamento.", "info"), UI.GOLD if okp else UI.MUTED))
	elif stg == "noivo":
		var wd: Dictionary = s.love.wedding
		if wd.is_empty(): c.add_child(UI.option("Planejar o casamento", "Escolha o tamanho da festa (e o custo)", func(): _wedding_picker(s), UI.GOLD))
		else: c.add_child(UI.option("Casamento marcado", CalendarSys.long_date(s, int(wd.day)), func(): main.go("calendar"), UI.GOLD))
	elif stg == "casado":
		if VidaSys.can_have_kids(s): c.add_child(UI.option("Ter filhos", "Conversar e decidir juntos", func():
			main.modal("Aumentar a família?", "Filhos mudam tudo: rotina, despesas e prioridades. Vocês decidem juntos.", [
				{"t": "CONVERSAR SOBRE ISSO", "cb": func(): _done(VidaSys.plan_kids(s))}, {"t": "AGORA NÃO", "style": "ghost"}], Assets.girl(gid, "apaixonada")), UI.GOLD))
		elif int(s.vida.preg) >= 0: c.add_child(UI.option("Bebê a caminho", "Chega em %d semana(s)" % maxi(0, int(s.vida.preg) - VidaSys.abs_week(s)), func(): _go_tab("familia"), UI.GOLD))
	if stg != "casado":
		c.add_child(UI.button("Terminar o relacionamento", func():
			main.modal("Terminar com %s?" % LoveSys.name_of(s, gid), "Vocês vão seguir caminhos diferentes. A moral cai por um tempo.", [
				{"t": "TERMINAR", "cb": func(): _done(LoveSys.breakup(s, true))}, {"t": "CANCELAR", "style": "ghost"}], Assets.girl(gid, "triste")), "ghost", 72))

func _talk(s: Dictionary, gid: String) -> void:
	if not LoveSys.can_talk(s):
		main.toast("Vocês já conversaram hoje.", "info")
		return
	var t := LoveSys.pick_talk(s, gid)
	if t.is_empty(): return
	var btns := []
	for i in t.o.size():
		var n: int = i
		btns.append({"t": String(t.o[i].t), "style": "ghost", "cb": func(): _done(LoveSys.talk(s, gid, t, n))})
	main.modal(LoveSys.name_of(s, gid), "\"%s\"" % String(t.t), btns, Assets.girl(gid, LoveSys.expr(s, gid)), {}, PINK)

func _date_picker(s: Dictionary, gid: String) -> void:
	var folga: bool = LoveSys.is_folga(s) and not GameManager.today().done
	var btns := []
	for d in LoveSys.date_list(s, gid):
		var did: String = d.id
		var tag := ("  ♥" if d.liked else "")
		var t := "%s · %s%s" % [d.n, FinanceSys.fmt(float(d.cost)), tag]
		if not d.ok:
			btns.append({"t": t + " (indisponível)", "style": "ghost", "cb": func(): main.toast("Sem saldo ou relacionamento ainda baixo para esse programa.", "info")})
		elif folga:
			btns.append({"t": t, "style": "ghost", "cb": func():
				var r := LoveSys.go_date(s, gid, did)
				GameManager.today().done = true   # o encontro é a atividade da folga
				_done(r)})
		else:
			btns.append({"t": t, "style": "ghost", "cb": func():
				var day := LoveSys.schedule_date(s, gid, did)
				if day < 0: main.toast("Não há folga livre nesta temporada.", "info")
				else:
					GameManager.save_now()
					main.toast("Encontro marcado para %s." % CalendarSys.date_str(s, day), "ok")
					refresh()})
	btns.append({"t": "CANCELAR"})
	main.modal("Encontro com %s" % LoveSys.name_of(s, gid), ("Hoje é folga! Escolha o programa." if folga else "O encontro fica marcado no próximo dia de folga do calendário.") + "\n♥ = o que ela mais gosta. Caro nem sempre é melhor.", btns, Assets.girl(gid, "feliz"), {}, PINK)

func _gift_picker(s: Dictionary, gid: String) -> void:
	var btns := []
	for it in Data.life.gifts:
		var iid: String = it.id
		var ok := float(s.money) >= float(it.cost)
		btns.append({"t": "%s · %s%s" % [it.n, FinanceSys.fmt(float(it.cost)), "" if ok else " (sem saldo)"], "style": "ghost", "cb": func():
			if ok: _done(LoveSys.gift(s, gid, iid))
			else: main.toast("Saldo insuficiente.", "info")})
	btns.append({"t": "CANCELAR"})
	main.modal("Presente para %s" % LoveSys.name_of(s, gid), "Saldo: %s. Presentes seguidos perdem o efeito." % FinanceSys.fmt(float(s.money)), btns, Assets.life_icon("ic_presente"), {}, PINK)

func _ring_picker(s: Dictionary) -> void:
	var btns := []
	for i in Data.life.rings.size():
		var rg: Dictionary = Data.life.rings[i]
		var n: int = i
		btns.append({"t": "%s · %s" % [rg.n, FinanceSys.fmt(float(rg.cost))], "style": "ghost", "cb": func(): _done(LoveSys.propose(s, n))})
	btns.append({"t": "CANCELAR"})
	main.modal("O pedido", "Escolha o anel. Ela vai lembrar desse momento para sempre.", btns, Assets.life_icon("etapa_noivado"), {}, UI.GOLD)

func _wedding_picker(s: Dictionary) -> void:
	var btns := []
	for w in Data.life.weddings:
		var wid: String = w.id
		btns.append({"t": "%s · %s · %d convidados" % [w.n, FinanceSys.fmt(float(w.cost)), int(w.guests)], "style": "ghost", "cb": func(): _done(LoveSys.plan_wedding(s, wid))})
	btns.append({"t": "CANCELAR"})
	main.modal("Planejar o casamento", "A data cai num dia de folga daqui a pelo menos duas semanas. Saldo: %s." % FinanceSys.fmt(float(s.money)), btns, Assets.life_icon("etapa_casamento"), {}, UI.GOLD)

func _move_card(s: Dictionary) -> void:
	var gid := LoveSys.partner_id(s)
	var c := UI.section(box, "MUDANÇA DE PAÍS", UI.RED)
	var h := UI.hbox(10)
	h.add_child(UI.portrait(Assets.girl(gid, "triste"), 90, UI.RED))
	h.add_child(UI.label("Você vai jogar em %s. E agora, %s?" % [String(s.get("pais_atual", "outro país")), LoveSys.name_of(s, gid)], UI.FS - 1, Color.WHITE, true))
	c.add_child(h)
	for o in LoveSys.move_options(s):
		var oid: String = o.id
		var b := UI.button(String(o.t), func(): _done(LoveSys.move_choice(s, oid)), "ghost", 76)
		b.disabled = not o.ok
		c.add_child(b)

func _next_steps(s: Dictionary, gid: String) -> void:
	var c := LoveSys.contact(s, gid)
	var stg := String(s.love.stage)
	var steps := [["Relacionamento acima de 75", float(c.lvl) >= 75], ["Confiança acima de 70", float(c.trust) >= 70],
		["90 dias juntos (%d)" % LoveSys.since_days(s), LoveSys.since_days(s) >= 90], ["Noivado", stg in ["noivo", "casado"]], ["Casamento", stg == "casado"]]
	var bd := LoveSys.birthday_in(s)
	var sec := UI.section(box, "PRÓXIMOS PASSOS", PINK)
	if bd >= 0 and bd <= 10:
		sec.add_child(UI.badge("Aniversário dela em %d dia(s): não esqueça!" % bd if bd > 0 else "HOJE é aniversário dela!", UI.GOLD))
	for st in steps:
		var h := UI.hbox(8)
		h.add_child(UI.label("✔" if st[1] else "○", UI.FS, UI.GREEN if st[1] else UI.MUTED, true))
		h.add_child(UI.label(String(st[0]), UI.FS - 4, Color.WHITE if st[1] else UI.MUTED))
		sec.add_child(h)

func _history(s: Dictionary) -> void:
	var hs: Array = s.love.hist
	if hs.is_empty(): return
	var sec := UI.section(box, "HISTÓRICO DO CASAL", PINK)
	for it in hs.slice(0, 6):
		var h := UI.hbox(8)
		var l := UI.label(String(it.t), UI.FS - 4, Color.WHITE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.label(String(it.d), UI.FS - 7, UI.MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT))
		sec.add_child(h)

## Solteiro: pessoas que você conheceu + conhecer alguém novo.
func _single(s: Dictionary) -> void:
	var c := UI.section(box, "CORAÇÃO LIVRE", PINK)
	c.add_child(UI.small("Conheça pessoas, converse e veja onde isso vai dar. Nada acontece de uma hora para outra."))
	var can_meet := int(s.love.last_meet) <= LoveSys.abs_day(s) - 3
	c.add_child(UI.option("Conhecer alguém pelas redes", "Uma vez a cada 3 dias" if can_meet else "Volte em alguns dias", func():
		if int(s.love.last_meet) > LoveSys.abs_day(s) - 3: return
		_done(LoveSys.meet(s, "redes")), PINK if can_meet else UI.MUTED))
	c.add_child(UI.small("Na folga, \"Sair para conhecer pessoas\" também apresenta gente nova."))
	var cs: Dictionary = s.love.contacts
	if cs.is_empty(): return
	var ids: Array = cs.keys()
	ids.sort_custom(func(a, b): return float(cs[a].lvl) > float(cs[b].lvl))
	var sec := UI.section(box, "PESSOAS QUE VOCÊ CONHECEU", PINK)
	for gid in ids:
		sec.add_child(_contact_row(s, String(gid)))

func _contact_row(s: Dictionary, gid: String) -> Control:
	var g := Data.girl(gid)
	var c := LoveSys.contact(s, gid)
	var card := UI.card(Color("#5a1c2c"), Color("#170a0f"))
	var v := UI.vbox(8)
	var h := UI.hbox(12)
	h.add_child(UI.portrait(Assets.girl_card(gid), 100, PINK))
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.disp(LoveSys.name_of(s, gid).to_upper(), 36, Color.WHITE))
	info.add_child(UI.label("%d anos · %s" % [LoveSys.age_of(s, gid), g.get("prof", "")], UI.FS - 6, UI.MUTED))
	info.add_child(UI.label("%s · %d/100" % [LoveSys.stage_label(s, gid), int(c.lvl)], UI.FS - 4, PINK, true))
	info.add_child(UI.bar(float(c.lvl), 100, PINK, 8))
	h.add_child(info)
	v.add_child(h)
	var bh := UI.hbox(8)
	if gid in s.love.ex:
		if LoveSys.can_reconcile(s, gid): bh.add_child(UI.button("Reconciliar", func(): _done(LoveSys.reconcile(s, gid)), "gold", 72))
		else: v.add_child(UI.small("Ela ainda precisa de tempo."))
	else:
		bh.add_child(UI.button("Conversar", func(): _talk(s, gid), "ghost", 72))
		bh.add_child(UI.button("Encontro", func(): _date_picker(s, gid), "ghost", 72))
		if LoveSys.can_ask_out(s, gid):
			bh.add_child(UI.button("Pedir em namoro", func():
				main.modal("Pedir %s em namoro?" % LoveSys.name_of(s, gid), "Vocês estão em clima de romance. Ela pode dizer sim... ou pedir mais tempo.", [
					{"t": "PEDIR EM NAMORO", "cb": func(): _done(LoveSys.ask_out(s, gid))}, {"t": "AINDA NÃO", "style": "ghost"}], Assets.girl(gid, "apaixonada")), "gold", 72))
	if bh.get_child_count() > 0: v.add_child(bh)
	card.add_child(v)
	return card

# ------------------------------------------------------------------ FAMÍLIA
func _familia(s: Dictionary) -> void:
	var V: Dictionary = s.vida
	var hm := VidaSys.harmony(s)
	var c := UI.card(UI.GOLD, Color("#16110a"))
	var v := UI.vbox(6)
	var h := UI.hbox(10)
	var t := UI.vbox(0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(UI.disp("MINHA FAMÍLIA", 44, Color.WHITE))
	t.add_child(UI.small("Quem está com você dentro e fora dos gramados"))
	h.add_child(t)
	var st := "Unida" if hm >= 70 else ("Estável" if hm >= 50 else "Distante")
	h.add_child(UI.badge(st, UI.GREEN if hm >= 70 else (UI.GOLD if hm >= 50 else UI.RED)))
	v.add_child(h)
	v.add_child(UI.label("Harmonia familiar %d%%" % int(hm), UI.FS - 5, UI.GOLD, true))
	v.add_child(UI.bar(hm, 100, UI.GOLD, 10))
	c.add_child(v)
	box.add_child(c)
	# membros
	var sec := UI.section(box, "MEMBROS DA FAMÍLIA", UI.GOLD)
	var fam := float(s.rel.get("family", 60))
	sec.add_child(_member(Assets.life_icon("pai"), String(V.parents.pai), "Pai", fam, ""))
	sec.add_child(_member(Assets.life_icon("mae"), String(V.parents.mae), "Mãe", fam, ""))
	if LoveSys.has_partner(s):
		var gid := LoveSys.partner_id(s)
		var role: String = {"casado": "Esposa", "noivo": "Noiva"}.get(String(s.love.stage), "Namorada")
		sec.add_child(_member(Assets.girl(gid, LoveSys.expr(s, gid)), LoveSys.name_of(s, gid), "%s · %d anos" % [role, LoveSys.age_of(s, gid)], float(LoveSys.contact(s, gid).mood), ""))
	for i in (V.kids as Array).size():
		var k: Dictionary = V.kids[i]
		var age := VidaSys.kid_age(s, k)
		var kc := _member(Assets.life_icon(VidaSys.kid_icon(s, k)), String(k.n), "%s · %d ano(s) · %s · gosta de %s" % ["Filho" if k.sex == "m" else "Filha", age, k.pers, String(k.int).to_lower()], float(k.rel), "")
		sec.add_child(kc)
		if age >= 4 and age <= 17:
			var sh := UI.hbox(6)
			var idx: int = i
			for si in Data.life.school.size():
				var sc: Dictionary = Data.life.school[si]
				var sid: int = si
				sh.add_child(UI.chip("%s%s" % [sc.n.get_slice(" ", 1).capitalize(), "" if float(sc.cost) == 0 else " %s" % FinanceSys.fmt(float(sc.cost))], int(k.get("school", 0)) == si, func():
					VidaSys.set_school(s, idx, sid)
					GameManager.save_now()
					refresh(), UI.GOLD))
			sec.add_child(sh)
	if int(V.preg) >= 0:
		sec.add_child(UI.badge("Bebê a caminho: chega em %d semana(s)" % maxi(0, int(V.preg) - VidaSys.abs_week(s)), UI.GOLD))
	# ações
	var ac := UI.section(box, "AÇÕES COM A FAMÍLIA", UI.GOLD)
	var ok := VidaSys.can_family(s)
	if not ok: ac.add_child(UI.small("Você já passou um tempo com a família hoje."))
	ac.add_child(UI.option("Ligar para os pais", "%s e %s adoram notícias" % [V.parents.pai, V.parents.mae], func(): if VidaSys.can_family(s): _done(VidaSys.family_action(s, "pais")), UI.GOLD if ok else UI.MUTED))
	if LoveSys.has_partner(s) or not (V.kids as Array).is_empty():
		ac.add_child(UI.option("Passeio em família", "Parque e sorvete · %s" % FinanceSys.fmt(80.0 + 40.0 * (V.kids as Array).size()), func(): if VidaSys.can_family(s): _done(VidaSys.family_action(s, "passeio")), UI.GOLD if ok else UI.MUTED))
	if not (V.kids as Array).is_empty():
		ac.add_child(UI.option("Tempo com os filhos", "Dever de casa, videogame e bola no quintal", func(): if VidaSys.can_family(s): _done(VidaSys.family_action(s, "filhos")), UI.GOLD if ok else UI.MUTED))
	_tree(s)

func _member(img: Texture2D, n: String, sub: String, rel: float, _x: String) -> Control:
	var h := UI.hbox(12)
	h.add_child(UI.portrait(img, 84, UI.GOLD))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.label(n, UI.FS, Color.WHITE, true))
	v.add_child(UI.label(sub, UI.FS - 6, UI.MUTED))
	var rh := UI.hbox(6)
	rh.add_child(UI.label("Relação %d%%" % int(rel), UI.FS - 6, UI.GOLD, true))
	v.add_child(rh)
	v.add_child(UI.bar(rel, 100, UI.GREEN if rel >= 70 else (UI.GOLD if rel >= 45 else UI.RED), 8))
	h.add_child(v)
	return h

## Árvore genealógica: pais → você (+ parceira) → filhos.
func _tree(s: Dictionary) -> void:
	var V: Dictionary = s.vida
	var sec := UI.section(box, "ÁRVORE GENEALÓGICA", UI.GOLD)
	var row1 := UI.hbox(10)
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_child(_node(Assets.life_icon("pai"), String(V.parents.pai)))
	row1.add_child(_node(Assets.life_icon("mae"), String(V.parents.mae)))
	sec.add_child(row1)
	sec.add_child(UI.label("│", UI.FS, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
	var row2 := UI.hbox(10)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_child(_node(Assets.hero_face(s.hero, "feliz"), String(s.nick)))
	if LoveSys.has_partner(s) and String(s.love.stage) in ["noivo", "casado"]:
		row2.add_child(UI.label("♥", UI.FS + 6, PINK, true))
		row2.add_child(_node(Assets.girl(LoveSys.partner_id(s), "feliz"), LoveSys.name_of(s, LoveSys.partner_id(s))))
	sec.add_child(row2)
	if not (V.kids as Array).is_empty():
		sec.add_child(UI.label("│", UI.FS, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
		var row3 := UI.hbox(10)
		row3.alignment = BoxContainer.ALIGNMENT_CENTER
		for k in V.kids: row3.add_child(_node(Assets.life_icon(VidaSys.kid_icon(s, k)), String(k.n)))
		sec.add_child(row3)

func _node(img: Texture2D, n: String) -> Control:
	var v := UI.vbox(2)
	v.add_child(UI.portrait(img, 86, UI.GOLD))
	var l := UI.label(n, UI.FS - 6, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = 90
	v.add_child(l)
	return v

# ------------------------------------------------------------------ IMÓVEIS
func _imoveis(s: Dictionary) -> void:
	var V: Dictionary = s.vida
	if (V.homes as Array).is_empty():
		var c := UI.section(box, "ONDE VOCÊ MORA", UI.BLUE)
		c.add_child(UI.label("Aluguel" if s.stage == "pro" else "Alojamento do clube", UI.FS + 2, Color.WHITE, true))
		c.add_child(UI.small("Casa própria acaba com o aluguel, dá conforto (energia e felicidade) e vira patrimônio."))
	for it in V.homes:
		box.add_child(_home_owned(s, it))
	var sec := UI.section(box, "COMPRAR IMÓVEL", UI.BLUE)
	sec.add_child(UI.small("Saldo: %s. Financiamento: entrada mínima de 20%% (só profissionais) e parcela de até 45%% da renda." % FinanceSys.fmt(float(s.money))))
	for h in Data.life.houses:
		if VidaSys.owns_home(s, String(h.id)): continue
		sec.add_child(_home_offer(s, h))

func _home_owned(s: Dictionary, it: Dictionary) -> Control:
	var h := VidaSys.house(String(it.id))
	var main_h := String(s.vida.main_home) == String(it.id)
	var c := UI.card(UI.BLUE, Color("#0b1220"))
	var v := UI.vbox(8)
	var top := UI.hbox(12)
	top.add_child(UI.tex(Assets.life_icon(String(it.id)), Vector2(170, 150)))
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.disp(String(h.n).to_upper(), 36, Color.WHITE))
	if main_h: info.add_child(UI.badge("RESIDÊNCIA ATUAL", UI.GREEN))
	info.add_child(UI.label(String(h.area), UI.FS - 6, UI.MUTED))
	var base := float(h.price)
	var var_pct := (float(it.value) / base - 1.0) * 100.0
	info.add_child(UI.label("Valor de mercado %s" % FinanceSys.fmt(float(it.value)), UI.FS - 4, Color.WHITE, true))
	info.add_child(UI.label("%s%.1f%% desde a compra" % ["+" if var_pct >= 0 else "", var_pct], UI.FS - 5, UI.GREEN if var_pct >= 0 else UI.RED, true))
	top.add_child(info)
	v.add_child(top)
	v.add_child(UI.small("Conforto %d/5 · capacidade %d pessoas · %d vaga(s) · manutenção %s/semana" % [int(h.comfort), int(h.cap), int(h.slots), FinanceSys.fmt(float(h.maint))]))
	if float(it.debt) > 0:
		v.add_child(UI.label("Financiamento: falta %s · parcela %s/semana · %d semanas" % [FinanceSys.fmt(float(it.debt)), FinanceSys.fmt(float(it.inst)), int(it.weeks)], UI.FS - 5, UI.GOLD, true))
	var bh := UI.hbox(8)
	if float(it.debt) > 0:
		var hid: String = it.id
		bh.add_child(UI.button("QUITAR", func(): _done(VidaSys.payoff_home(s, hid)), "gold", 72))
	var sid: String = it.id
	bh.add_child(UI.button("VENDER", func():
		main.modal("Vender %s?" % h.n, "Você recebe o valor de mercado (%s) menos 4%% de taxas e o que faltar do financiamento." % FinanceSys.fmt(float(it.value)), [
			{"t": "VENDER", "cb": func(): _done(VidaSys.sell_home(s, sid))}, {"t": "CANCELAR", "style": "ghost"}], Assets.life_icon(sid)), "ghost", 72))
	v.add_child(bh)
	c.add_child(v)
	return c

func _home_offer(s: Dictionary, h: Dictionary) -> Control:
	var c := UI.card(Color("#1c2f4f"), Color("#0b1220"))
	var v := UI.vbox(6)
	var top := UI.hbox(12)
	top.add_child(UI.tex(Assets.life_icon(String(h.id)), Vector2(140, 124)))
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(String(h.n), UI.FS + 1, Color.WHITE, true))
	info.add_child(UI.label(FinanceSys.fmt(float(h.price)), UI.FS + 2, UI.GOLD, true))
	info.add_child(UI.small("%s · conforto %d · %d pessoas · %d vaga(s) · manut. %s/sem" % [h.area, int(h.comfort), int(h.cap), int(h.slots), FinanceSys.fmt(float(h.maint))]))
	top.add_child(info)
	v.add_child(top)
	var bh := UI.hbox(8)
	var hid: String = h.id
	var cash := float(s.money) >= float(h.price)
	var b1 := UI.button("À VISTA", func(): _done(VidaSys.buy_home(s, hid)), "green" if cash else "ghost", 72)
	b1.disabled = not cash
	bh.add_child(b1)
	var fin_ok: bool = s.stage == "pro" and float(s.money) >= float(h.price) * 0.2
	var b2 := UI.button("FINANCIAR", func(): _finance_picker(s, h), "gold" if fin_ok else "ghost", 72)
	b2.disabled = not fin_ok
	bh.add_child(b2)
	v.add_child(bh)
	c.add_child(v)
	return c

func _finance_picker(s: Dictionary, h: Dictionary) -> void:
	var price := float(h.price)
	var hid: String = h.id
	var btns := []
	for combo in [[0.2, 450], [0.2, 300], [0.3, 300], [0.5, 150]]:
		var e: float = combo[0]
		var w: int = combo[1]
		if float(s.money) < price * e: continue
		var inst := VidaSys.installment(price * (1.0 - e), w)
		btns.append({"t": "Entrada %d%% (%s) · %d semanas · %s/sem" % [int(e * 100), FinanceSys.fmt(price * e), w, FinanceSys.fmt(inst)], "style": "ghost", "cb": func(): _done(VidaSys.buy_home(s, hid, e, w))})
	btns.append({"t": "CANCELAR"})
	main.modal("Financiar %s" % h.n, "Juros de %.2f%% por semana. A parcela sai automaticamente toda semana. Quite quando quiser." % (float(Data.life.mortgage.rate) * 100), btns, Assets.life_icon(hid), {}, UI.BLUE)

# ------------------------------------------------------------------ GARAGEM
func _garagem(s: Dictionary) -> void:
	var V: Dictionary = s.vida
	var cap := VidaSys.car_capacity(s)
	var tot := 0.0
	var wk := 0.0
	for it in V.cars:
		tot += float(it.value)
		wk += float(VidaSys.vehicle(String(it.id)).cost)
	var head := UI.card(UI.GOLD, Color("#16110a"))
	var hh := UI.hbox(10)
	for it in [["VEÍCULOS", "%d / %d" % [(V.cars as Array).size(), cap]], ["VALOR TOTAL", FinanceSys.fmt(tot)], ["CUSTO/SEMANA", FinanceSys.fmt(wk)]]:
		var cv := UI.vbox(0)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_child(UI.label(String(it[0]), 14, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
		cv.add_child(UI.disp(String(it[1]), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
		hh.add_child(cv)
	head.add_child(hh)
	box.add_child(head)
	var mc := VidaSys.main_car(s)
	if not mc.is_empty():
		var vd := VidaSys.vehicle(String(mc.id))
		var c := UI.section(box, "VEÍCULO PRINCIPAL", UI.GOLD)
		var img := UI.tex(Assets.life_icon(String(mc.id)), Vector2(0, 220))
		c.add_child(img)
		FX.breathe(img, 0.01)
		c.add_child(UI.disp("%s · %s" % [String(vd.n).to_upper(), String(vd.cat)], 36, Color.WHITE))
		UI.stat(c, "Velocidade", float(vd.speed), 360, UI.RED, "%d km/h" % int(vd.speed))
		UI.stat(c, "Conforto", float(vd.comfort) * 20, 100, UI.BLUE, "%d/5" % int(vd.comfort))
		UI.stat(c, "Prestígio", float(vd.prest) * 20, 100, UI.GOLD, "%d/5" % int(vd.prest))
		c.add_child(UI.small("Valor atual %s · manutenção e seguro %s/semana · o prestígio rende popularidade" % [FinanceSys.fmt(float(mc.value)), FinanceSys.fmt(float(vd.cost))]))
	if not (V.cars as Array).is_empty():
		var sec := UI.section(box, "MINHA GARAGEM", UI.GOLD)
		for i in (V.cars as Array).size():
			var it: Dictionary = V.cars[i]
			var vd2 := VidaSys.vehicle(String(it.id))
			var h := UI.hbox(10)
			h.add_child(UI.tex(Assets.life_icon(String(it.id)), Vector2(140, 96)))
			var info := UI.vbox(2)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_child(UI.label(String(vd2.n), UI.FS - 2, Color.WHITE, true))
			info.add_child(UI.small("%s · vale %s" % [vd2.cat, FinanceSys.fmt(float(it.value))]))
			h.add_child(info)
			var idx: int = i
			if i != int(V.main_car):
				h.add_child(UI.button("USAR", func():
					s.vida.main_car = idx
					GameManager.save_now()
					refresh(), "ghost", 72))
			h.add_child(UI.button("VENDER", func(): _done(VidaSys.sell_car(s, idx)), "ghost", 72))
			sec.add_child(h)
	box.add_child(UI.button("Comprar vaga extra (%s)" % FinanceSys.fmt(float(Data.life.slot_price)), func(): _done(VidaSys.buy_slot(s)), "ghost", 76))
	var cat := UI.section(box, "CATÁLOGO", UI.GOLD)
	var fh := UI.hbox(8)
	for f in [["todos", "Todos"], ["carro", "Carros"], ["moto", "Motos"]]:
		var fid: String = f[0]
		fh.add_child(UI.chip(String(f[1]), _veh_filter == fid, func():
			_veh_filter = fid
			refresh(), UI.GOLD))
	cat.add_child(fh)
	for vd3 in Data.life.vehicles:
		if _veh_filter != "todos" and not String(vd3.id).begins_with(_veh_filter): continue
		var row := UI.card(Color("#3a2a10"), Color("#120d08"))
		var h3 := UI.hbox(10)
		h3.add_child(UI.tex(Assets.life_icon(String(vd3.id)), Vector2(150, 102)))
		var inf := UI.vbox(2)
		inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inf.add_child(UI.label(String(vd3.n), UI.FS - 1, Color.WHITE, true))
		inf.add_child(UI.label(FinanceSys.fmt(float(vd3.price)), UI.FS, UI.GOLD, true))
		inf.add_child(UI.small("%s · %d km/h · prestígio %d · %s/sem" % [vd3.cat, int(vd3.speed), int(vd3.prest), FinanceSys.fmt(float(vd3.cost))]))
		h3.add_child(inf)
		var vid: String = vd3.id
		var okb := float(s.money) >= float(vd3.price)
		var b := UI.button("COMPRAR", func(): _done(VidaSys.buy_car(s, vid)), "green" if okb else "ghost", 72)
		b.disabled = not okb
		h3.add_child(b)
		row.add_child(h3)
		cat.add_child(row)

# ------------------------------------------------------------------ INVESTIMENTOS
func _invest(s: Dictionary) -> void:
	var V: Dictionary = s.vida
	var w := VidaSys.wealth(s)
	var c := UI.section(box, "EVOLUÇÃO DO PATRIMÔNIO", UI.GREEN)
	c.add_child(UI.disp(FinanceSys.fmt(w.net), 46, UI.GREEN if float(w.net) >= 0 else UI.RED))
	var wh: Array = V.get("wealth_hist", [])
	if wh.size() >= 2:
		var lo := 1e18
		var hi := -1e18
		for x in wh:
			lo = minf(lo, float(x))
			hi = maxf(hi, float(x))
		if hi - lo < 1000: hi = lo + 1000
		var ch := Charts.line(wh, UI.GREEN, lo, hi)
		ch.money = true
		c.add_child(ch)
	else:
		c.add_child(UI.small("O gráfico aparece depois de algumas semanas."))
	var lw: Dictionary = V.get("last_week", {})
	if lw.has("inv"):
		var g := float(lw.inv)
		c.add_child(UI.label("Rendimento da última semana: %s%s" % ["+" if g >= 0 else "", FinanceSys.fmt(g)], UI.FS - 3, UI.GREEN if g >= 0 else UI.RED, true))
	var pf := UI.section(box, "PERFIL DE INVESTIDOR", UI.GOLD)
	var prof := VidaSys.profile(s)
	pf.add_child(UI.disp(prof, 40, {"CONSERVADOR": UI.BLUE, "MODERADO": UI.GOLD, "ARROJADO": Color("#ff8a3d"), "AGRESSIVO": UI.RED}.get(prof, UI.MUTED)))
	pf.add_child(UI.small("O perfil muda conforme o peso de ações e negócios na carteira. Investimento não tem lucro garantido."))
	var tot := VidaSys.total_inv(s)
	var sec := UI.section(box, "CARTEIRA · saldo %s" % FinanceSys.fmt(float(s.money)), UI.GREEN)
	for p in Data.life.investments:
		var pid: String = p.id
		var amt := VidaSys.invested(s, pid)
		var row := UI.card(Color("#1d4a2c"), Color("#0b140e"))
		var v := UI.vbox(6)
		var h := UI.hbox(10)
		h.add_child(UI.tex(Assets.life_icon(String(p.ic)), Vector2(84, 74)))
		var info := UI.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.label(String(p.n), UI.FS - 1, Color.WHITE, true))
		info.add_child(UI.small("Risco %s · %s" % [String(p.risk).to_lower(), p.desc]))
		h.add_child(info)
		h.add_child(UI.label(FinanceSys.fmt(amt), UI.FS - 1, UI.GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT))
		v.add_child(h)
		if tot > 0: v.add_child(UI.bar(amt, tot, UI.GREEN, 6))
		var bh := UI.hbox(8)
		bh.add_child(UI.button("INVESTIR", func(): _amount_picker(s, pid, true), "green", 72))
		var bw := UI.button("RESGATAR", func(): _amount_picker(s, pid, false), "ghost", 72)
		bw.disabled = amt <= 0
		bh.add_child(bw)
		v.add_child(bh)
		row.add_child(v)
		sec.add_child(row)

func _amount_picker(s: Dictionary, pid: String, put: bool) -> void:
	var p := VidaSys.product(pid)
	var base := float(s.money) if put else VidaSys.invested(s, pid)
	var btns := []
	var opts := [["€ 500", 500.0], ["€ 5.000", 5000.0], ["€ 50.000", 50000.0], ["25%", base * 0.25], ["50%", base * 0.5], ["TUDO", base]]
	for o in opts:
		var a: float = o[1]
		if a < 100 or a > base + 0.5: continue
		btns.append({"t": "%s (%s)" % [o[0], FinanceSys.fmt(a)] if String(o[0]).ends_with("%") or o[0] == "TUDO" else String(o[0]), "style": "ghost", "cb": func():
			_done(VidaSys.invest(s, pid, a) if put else VidaSys.withdraw(s, pid, a))})
	if btns.is_empty():
		main.toast("Saldo insuficiente (mínimo € 100).", "info")
		return
	btns.append({"t": "CANCELAR"})
	main.modal(("Investir em " if put else "Resgatar de ") + String(p.n), "Disponível: %s. Risco %s.%s" % [FinanceSys.fmt(base), String(p.risk).to_lower(), " Resgate de negócios tem taxa de 5%." if pid == "negocios" and not put else ""], btns, Assets.life_icon(String(p.ic)), {}, UI.GREEN)

# ------------------------------------------------------------------ FINANÇAS
func _financas(s: Dictionary) -> void:
	var w := VidaSys.wealth(s)
	var pc := UI.section(box, "PATRIMÔNIO", UI.GREEN)
	for it in [["Dinheiro", w.cash, Color.WHITE], ["Investimentos", w.inv, UI.GREEN], ["Imóveis", w.homes, UI.BLUE], ["Veículos", w.cars, UI.GOLD], ["Dívidas", -float(w.debt), UI.RED]]:
		var h := UI.hbox(8)
		var l := UI.label(String(it[0]), UI.FS - 2, UI.MUTED, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.label(FinanceSys.fmt(float(it[1])), UI.FS - 1, it[2], true, HORIZONTAL_ALIGNMENT_RIGHT))
		pc.add_child(h)
	var tot := UI.hbox(8)
	var tl := UI.disp("PATRIMÔNIO LÍQUIDO", 30, Color.WHITE)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(tl)
	tot.add_child(UI.disp(FinanceSys.fmt(float(w.net)), 34, UI.GREEN if float(w.net) >= 0 else UI.RED, HORIZONTAL_ALIGNMENT_RIGHT))
	pc.add_child(tot)
	if int(s.age) >= 27 or s.get("retired", false): _retirement_card(s)
	var fl := VidaSys.weekly_flow(s)
	var fc := UI.section(box, "FLUXO DA SEMANA", UI.GOLD)
	fc.add_child(UI.label("RECEITAS", UI.FS - 4, UI.GREEN, true))
	for k in fl.inc:
		if float(fl.inc[k]) > 0: fc.add_child(_flow_row(String(k), float(fl.inc[k]), UI.GREEN))
	fc.add_child(UI.label("DESPESAS", UI.FS - 4, UI.RED, true))
	for k in fl.exp:
		if float(fl.exp[k]) > 0: fc.add_child(_flow_row(String(k), -float(fl.exp[k]), UI.RED))
	var net := float(fl.net)
	fc.add_child(_flow_row("SALDO DA SEMANA", net, UI.GREEN if net >= 0 else UI.RED))
	if net < 0: fc.add_child(UI.badge("Atenção: você gasta mais do que ganha.", UI.RED))
	var sc := UI.section(box, "ESTILO DE VIDA", UI.GOLD)
	sc.add_child(UI.small("Quanto maior o padrão, maiores os gastos (e a pressão). Dá para ganhar muito e mesmo assim quebrar."))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for st in Data.life.lifestyles:
		var sid: int = int(st.id)
		var b := UI.chip("%s · ×%s" % [st.n, str(st.mult)], int(s.vida.style) == sid, func():
			VidaSys.set_style(s, sid)
			GameManager.save_now()
			refresh(), UI.GOLD)
		g.add_child(b)
	sc.add_child(g)
	var sv := UI.section(box, "SERVIÇOS PESSOAIS", UI.BLUE)
	for a in Data.economy.assets:
		if not a.id in ["cloth", "phy", "nut"]: continue
		var aid: String = a.id
		var owned: bool = aid in s.get("own", [])
		var ob := UI.option("%s%s" % [a.n, "  ✔" if owned else ""], "%s · %s" % [a.desc, "contratado" if owned else FinanceSys.fmt(float(a.price))], func():
			if FinanceSys.buy(s, aid): _done({"title": String(a.n), "text": "Contratado!", "fx": {"money": -float(a.price)}, "expr": "feliz"}), UI.BLUE)
		ob.disabled = owned or not FinanceSys.can_buy(s, aid)
		sv.add_child(ob)
	var lg := UI.section(box, "EXTRATO", UI.MUTED)
	for e in (s.get("ledger", []) as Array).slice(0, 12):
		lg.add_child(_flow_row(String(e.t), float(e.v), UI.GREEN if float(e.v) >= 0 else UI.RED))

func _flow_row(t: String, v: float, col: Color) -> Control:
	var h := UI.hbox(8)
	var l := UI.label(t, UI.FS - 4, Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.label(("+" if v > 0 else "") + FinanceSys.fmt(v), UI.FS - 4, col, true, HORIZONTAL_ALIGNMENT_RIGHT))
	return h

## Planejamento de aposentadoria: o futebol acaba, as contas não.
func _retirement_card(s: Dictionary) -> void:
	main.hugo_once("aposentadoria", "life")
	var rp := VidaSys.retirement_plan(s)
	var col: Color = {"Aposentadoria garantida": UI.GREEN, "Tranquila": UI.GREEN, "Atenção": UI.GOLD}.get(String(rp.status), UI.RED)
	var c := UI.section(box, "PLANEJAMENTO DE APOSENTADORIA", col)
	c.add_child(UI.small("Quando o salário do futebol acabar, o patrimônio sustenta a família. Investimentos que rendem fazem a diferença."))
	c.add_child(_flow_row("Custo da vida por semana (sem salário)", -float(rp.cost), UI.RED))
	c.add_child(_flow_row("Renda passiva estimada por semana", float(rp.passive), UI.GREEN))
	var yrs := float(rp.years)
	var h := UI.hbox(8)
	var l := UI.disp("AUTONOMIA", 30, Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.disp("PARA SEMPRE" if yrs >= 999 else ("A VIDA TODA" if yrs >= 60 else "%d ANOS" % int(yrs)), 34, col, HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(h)
	c.add_child(UI.badge(String(rp.status).to_upper(), col))
