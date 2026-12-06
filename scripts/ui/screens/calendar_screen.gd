extends Screen
## CALENDÁRIO mensal (DOM a SÁB): ícone por compromisso, próxima partida com escudos, legenda.
## Tocar num dia mostra os detalhes. As setas trocam o mês dentro da temporada.

const MONTHS_FULL := ["", "JANEIRO", "FEVEREIRO", "MARÇO", "ABRIL", "MAIO", "JUNHO", "JULHO", "AGOSTO", "SETEMBRO", "OUTUBRO", "NOVEMBRO", "DEZEMBRO"]
const WD := ["DOM", "SEG", "TER", "QUA", "QUI", "SEX", "SÁB"]

var month_keys: Array = []   # [[ano, mês], ...] meses que a temporada cobre
var sel := -1

func build() -> void:
	var s := S()
	_months(s)
	if sel < 0:
		var dt := CalendarSys.date_dict(s)
		sel = maxi(0, month_keys.find([int(dt.year), int(dt.month)]))
	back_button("more")
	var hh := UI.hbox(12)
	hh.add_child(UI.tex(Assets.lib_icon("calendario"), Vector2(70, 70)))
	hh.add_child(UI.label("CALENDÁRIO", UI.FS + 14, UI.WHITE, true))
	box.add_child(hh)
	_next_match(s)
	_month_grid(s)
	_legend()

func _months(s: Dictionary) -> void:
	month_keys.clear()
	for d in s.cal.size():
		var dt := CalendarSys.date_dict(s, d)
		var k := [int(dt.year), int(dt.month)]
		if not k in month_keys: month_keys.append(k)

# ---------- próxima partida ----------
func _next_match(s: Dictionary) -> void:
	var md := CalendarSys.next_match_day(s)
	var v := UI.section(box, "", UI.RED)
	var hd := UI.hbox(10)
	hd.add_child(UI.tex(Assets.cal_icon("PARTIDA"), Vector2(46, 46)))
	hd.add_child(UI.label("PRÓXIMA PARTIDA", UI.FS + 2, UI.WHITE, true))
	v.add_child(hd)
	if md < 0:
		v.add_child(UI.small("Sem jogos restantes nesta temporada."))
		return
	var e: Dictionary = s.cal[md]
	var opp := CalendarSys.opponent(s, e)
	var row := UI.hbox(6)
	row.add_child(_crest(s.club if e.get("comp", "") != "selecao" else "Seleção", Assets.crest(s.club)))
	var vs := UI.label("VS", UI.FS + 22, UI.RED, true, HORIZONTAL_ALIGNMENT_CENTER)
	vs.add_theme_color_override("font_outline_color", Color.WHITE)
	vs.add_theme_constant_override("outline_size", 3)
	row.add_child(vs)
	row.add_child(_crest(opp, Assets.crest(opp)))
	v.add_child(row)
	var comp_name: String = Data.stage(s.stage).n if e.get("comp", "liga") == "liga" else ("Copa Nacional" if e.comp == "copa" else "Copa Continental" if e.comp == "continental" else (RegionalSys.NAME if e.comp == "regional" else "Seleção · " + String(e.get("kind", ""))))
	var home: bool = e.get("comp", "liga") != "liga" or LeagueSys.is_home(s, int(e.round))
	var stadium: String = Data.league_team(s.club if home else opp).get("estadio", "Estádio adversário")
	for it in [["selo_taca", comp_name], ["jornal_estadio", stadium], ["calendario", CalendarSys.long_date(s, md)], ["raio", CalendarSys.kickoff(e) + ("  ·  hoje!" if md == int(s.day) else "  ·  em %d dia(s)" % (md - int(s.day)))]]:
		var r := PanelContainer.new()
		r.add_theme_stylebox_override("panel", UI.sb(Color("#1d0d12"), Color("#5a1620"), 2, 12, 10))
		var h := UI.hbox(12)
		h.add_child(UI.tex(Assets.lib_icon(it[0]), Vector2(40, 40)))
		h.add_child(UI.label(it[1], UI.FS - 3, UI.WHITE))
		r.add_child(h)
		v.add_child(r)

func _crest(n: String, t: Texture2D) -> VBoxContainer:
	var v := UI.vbox(4)
	var c := UI.tex(t, Vector2(0, 120))
	v.add_child(c)
	v.add_child(UI.label(n.to_upper(), UI.FS - 2, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	return v

# ---------- grade do mês ----------
func _month_grid(s: Dictionary) -> void:
	var key: Array = month_keys[sel]
	var c := UI.card(UI.RED, Color("#100709"))
	var v := UI.vbox(10)
	c.add_child(v)
	box.add_child(c)
	var head := UI.hbox(8)
	var prev := UI.button("<", func(): _go(-1), "ghost", 64)
	prev.custom_minimum_size.x = 88
	prev.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	prev.disabled = sel <= 0
	head.add_child(prev)
	var tv := UI.vbox(0)
	var ml := UI.rich("[center][b]%s / [color=#e0283c]%d[/color][/b][/center]" % [MONTHS_FULL[key[1]], key[0]], UI.FS + 6)
	tv.add_child(ml)
	tv.add_child(UI.label("Temporada %d · %s" % [s.seas, Data.stage(s.stage).n], UI.FS - 7, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	head.add_child(tv)
	var nxt := UI.button(">", func(): _go(1), "ghost", 64)
	nxt.custom_minimum_size.x = 88
	nxt.size_flags_horizontal = Control.SIZE_SHRINK_END
	nxt.disabled = sel >= month_keys.size() - 1
	head.add_child(nxt)
	v.add_child(head)
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in WD:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.sb(Color("#b3172b"), Color("#ff4a5c"), 1, 8, 4))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := UI.label(w, 18, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		p.add_child(l)
		g.add_child(p)
	# dias do mês na temporada
	var days := {}
	for d in s.cal.size():
		var dt := CalendarSys.date_dict(s, d)
		if int(dt.year) == key[0] and int(dt.month) == key[1]:
			days[int(dt.day)] = d
	var first := Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict({"year": key[0], "month": key[1], "day": 1, "hour": 12}))
	var ndays := _days_in_month(key[0], key[1])
	for _i in int(first.weekday):
		g.add_child(_empty())
	var next_md := CalendarSys.next_match_day(s)
	var cells := []
	for dn in range(1, ndays + 1):
		var cell: Control = _cell(s, dn, days.get(dn, -1), next_md)
		g.add_child(cell)
		cells.append(cell)
	while g.get_child_count() % 7 != 0:
		g.add_child(_empty())
	v.add_child(g)
	for i in cells.size():
		FX.pop_in(cells[i], 0.012 * i, 0.85)

func _days_in_month(y: int, m: int) -> int:
	if m == 2: return 29 if (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)) else 28
	return 30 if m in [4, 6, 9, 11] else 31

func _empty() -> Control:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color("#0c0608"), Color("#1d0d12"), 1, 8, 0))
	p.custom_minimum_size = Vector2(0, 118)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _cell(s: Dictionary, dn: int, d: int, next_md: int) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 118)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	if d < 0:
		b.add_theme_stylebox_override("normal", UI.sb(Color("#0c0608"), Color("#1d0d12"), 1, 8, 0))
		b.disabled = true
		b.add_theme_stylebox_override("disabled", UI.sb(Color("#0c0608"), Color("#1d0d12"), 1, 8, 0))
		var l0 := UI.label("%02d" % dn, 18, Color(1, 1, 1, 0.25), true)
		l0.position = Vector2(6, 2)
		b.add_child(l0)
		return b
	var e: Dictionary = s.cal[d]
	var is_match: bool = e.t == CalendarSys.PARTIDA
	var today: bool = d == int(s.day)
	var nextm: bool = d == next_md and not today
	var bg := Color("#5c0b17") if is_match else Color("#170b10")
	var border := Color("#ff3348") if is_match else Color("#3a1a20")
	var bw := 2
	if nextm or today:
		border = UI.GOLD
		bw = 4
	b.add_theme_stylebox_override("normal", UI.sb(bg, border, bw, 8, 0))
	b.add_theme_stylebox_override("hover", UI.sb(bg.lightened(0.08), border, bw, 8, 0))
	b.add_theme_stylebox_override("pressed", UI.sb(bg.darkened(0.2), UI.GOLD, 4, 8, 0))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wd := int(CalendarSys.date_dict(s, d).weekday)
	var nl := UI.label("%02d" % dn, 19, UI.GOLD if today or nextm else (Color("#ff4a5c") if wd == 0 or is_match else Color.WHITE), true)
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(nl)
	if is_match:
		var opp := CalendarSys.opponent(s, e)
		var cr := UI.tex(Assets.crest(opp), Vector2(34, 34))
		cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(cr)
	# compromissos da vida pessoal no mesmo dia (encontro, casamento, aniversário dela)
	var pe := _personal(s, d)
	if not pe.is_empty():
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not is_match: top.add_child(sp)
		var pic := UI.tex(Assets.life_icon(String(pe[0][0])), Vector2(30, 28))
		top.add_child(pic)
		# v20.8: compromisso ainda por vir "respira" no calendário
		if d >= int(s.day) and not e.done: FX.breathe(pic, 0.12, 0.7)
	v.add_child(top)
	var ic := UI.tex(Assets.cal_icon(e.t), Vector2(0, 44))
	if e.done: ic.modulate = Color(1, 1, 1, 0.45)
	v.add_child(ic)
	var lbl := "Próxima" if nextm else ("HOJE" if today else _short(e))
	var ll := UI.label(lbl, 15, UI.GOLD if nextm or today else Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	ll.autowrap_mode = TextServer.AUTOWRAP_OFF
	ll.clip_text = true
	ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ll)
	if e.done:
		var ok := UI.label(_done_txt(e), 13, UI.GREEN, true, HORIZONTAL_ALIGNMENT_CENTER)
		ok.autowrap_mode = TextServer.AUTOWRAP_OFF
		ok.clip_text = true
		ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ok)
	b.add_child(v)
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		_detail(d))
	if today:
		UI.when_ready(b, func(): _pulse(b))
	return b

func _pulse(b: Control) -> void:
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "modulate", Color(1.25, 1.2, 1.0), 0.7)
	tw.tween_property(b, "modulate", Color.WHITE, 0.7)

func _short(e: Dictionary) -> String:
	match e.t:
		"PARTIDA": return "Partida"
		"TREINO": return "Treino"
		"TATICO": return "Tático"
		"FOLGA": return "Folga"
		"RECUPERACAO": return "Recup."
		"VIAGEM": return "Viagem"
		"COLETIVA": return "Coletiva"
	return "Evento"

func _done_txt(e: Dictionary) -> String:
	if e.t == CalendarSys.PARTIDA:
		return String(e.get("res", "")).get_slice(" ", 0) + "x" + String(e.get("res", "")).get_slice(" ", 2)
	return "OK"

func _go(dx: int) -> void:
	sel = clampi(sel + dx, 0, month_keys.size() - 1)
	refresh()

## Vida pessoal marcada no calendário: [[ícone, texto], ...].
func _personal(s: Dictionary, d: int) -> Array:
	var out := []
	if not s.has("love"): return out
	var dd: Dictionary = s.love.date
	if not dd.is_empty() and int(dd.day) == d:
		out.append(["etapa_namoro", "Encontro com %s (%s)" % [LoveSys.name_of(s, String(dd.gid)), Data.life_item("dates", String(dd.id)).get("n", "")]])
	var wd: Dictionary = s.love.wedding
	if not wd.is_empty() and int(wd.day) == d and int(wd.get("seas", s.seas)) == int(s.seas):
		out.append(["etapa_casamento", "Seu casamento"])
	if LoveSys.has_partner(s) and int(Data.girl(LoveSys.partner_id(s)).get("bday", -1)) == d:
		out.append(["ic_aniversario", "Aniversário de %s" % LoveSys.name_of(s, LoveSys.partner_id(s))])
	# v20.7: compromisso pessoal (convite) marcado no próprio dia do calendário
	var e: Dictionary = s.cal[d]
	if e.has("pc"):
		var res := String(e.pc.get("res", ""))
		var tag: String = {"foi": " (você foi)", "faltou": " (você faltou)"}.get(res, " (compromisso)")
		out.append([String(PersonalSys.item(String(e.pc.id)).get("ic", "ic_calendario")), String(e.pc.t) + String(tag)])
	return out

func _detail(d: int) -> void:
	var s := S()
	var e: Dictionary = s.cal[d]
	var txt := "[b]%s[/b]\n%s" % [CalendarSys.label(e), CalendarSys.describe(s, d)]
	for pe in _personal(s, d):
		txt += "\n[color=#ff5f7a]♥ %s[/color]" % String(pe[1])
	if e.t == CalendarSys.PARTIDA: txt += "\nInício: " + CalendarSys.kickoff(e)
	if e.done: txt += "\n\n[color=#3ddc7a]Concluído: %s[/color]" % e.get("res", "")
	elif d == int(s.day): txt += "\n\n[color=#f5c542]É hoje![/color]"
	elif d > int(s.day): txt += "\n\nEm %d dia(s)." % (d - int(s.day))
	main.modal(CalendarSys.long_date(s, d), txt, [], Assets.cal_icon(e.t), {}, CalendarSys.COLOR.get(e.t, UI.RED))

# ---------- legenda ----------
func _legend() -> void:
	var v := UI.section(box, "LEGENDA")
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in ["PARTIDA", "VIAGEM", "TREINO", "FOLGA", "TATICO", "RECUPERACAO", "COLETIVA", "EVENTO"]:
		var h := UI.hbox(10)
		h.add_child(UI.tex(Assets.cal_icon(t), Vector2(44, 44)))
		h.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(UI.label(CalendarSys.LABEL[t].capitalize(), UI.FS - 4, UI.WHITE))
		g.add_child(h)
	v.add_child(g)
