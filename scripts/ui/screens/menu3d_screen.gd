extends "res://scripts/ui/screens/menu_screen.gd"
## v23.2 MENU PRINCIPAL NOVO (referência enviada pelo dono): o jogador 3D de perto no estádio à noite,
## com a estátua cinza dele ao fundo; barra de cima com o logo THE FOOTBALL LIFE e quatro botões
## (presente, mensagens, avisos, configurações); seis botões grandes (NOVA CARREIRA, CARREGAR
## CARREIRA, COMPETIÇÕES, MERCADO DA BOLA, FOOTBALL SOCIAL, PERSONALIZAR) e o carrossel
## DESTAQUES DA TEMPORADA com as novidades da Central Oficial.
##
## Reaproveita do menu anterior (que continua no jogo e volta em Configurações > Interface) toda a
## lógica: espaços de save, CONTINUAR/CARREGAR, entrada oficial na carreira (main.enter_career) e
## as confirmações. Os botões que levam a módulos da carreira (competições, mercado, social,
## personalizar, avisos) entram pela porta oficial direto no módulo pedido (v27.1). Sem carreira
## salva, explicam o caminho e não abrem nada.

const BTN_H := 84
var stage: LoadingStage3D
var _slide := 0
var _slides: Array = []
var _car_title: Label
var _car_body: Label
var _car_img: TextureRect
var _car_dots: Array = []
var _car_timer := 0.0

func _enter_tree() -> void:
	CrashGuard.enter("menu3d")

func _exit_tree() -> void:
	CrashGuard.leave("menu3d")

func build() -> void:
	box.add_theme_constant_override("separation", 10)
	_stage_bg()
	_top_bar()
	var gap := Control.new()
	gap.name = "AreaDoJogador"
	gap.custom_minimum_size = Vector2(0, 250)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	match mode:
		"new": _slots(true)
		"load": _slots(false)
		_: _main_buttons()
	if mode == "":
		_carousel()
	_intro_done = true

# ---------------------------------------------------------------- fundo 3D

func _stage_bg() -> void:
	if is_instance_valid(stage): return
	stage = LoadingStage3D.new()
	stage.menu = true
	stage.low = String(SaveManager.settings.get("lance3d_q", "auto")) == "economico" or Motion.reduced()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	move_child(stage, 0)
	# escurece embaixo (botões legíveis) e um pouco em cima (barra do logo)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.14, 0.34, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.01, 0.02, 0.85), Color(0.02, 0.01, 0.02, 0.0), Color(0.02, 0.01, 0.02, 0.0),
		Color(0.03, 0.01, 0.02, 0.55), Color(0.03, 0.01, 0.02, 0.92)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	var sh := TextureRect.new()
	sh.name = "Sombra"
	sh.texture = gt
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.stretch_mode = TextureRect.STRETCH_SCALE
	sh.set_anchors_preset(Control.PRESET_FULL_RECT)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sh)
	move_child(sh, 1)
	stage.auto_step = true
	# carrossel: troca de destaque a cada 5 s (timer próprio; o _process da tela é da rolagem)
	var tm := Timer.new()
	tm.name = "TimerDestaques"
	tm.wait_time = 1.0
	tm.autostart = true
	tm.timeout.connect(func():
		if _slides.size() > 1 and is_visible_in_tree():
			_car_timer += 1.0
			if _car_timer >= 5.0: _show_slide(_slide + 1))
	add_child(tm)

# ---------------------------------------------------------------- barra de cima

func _top_bar() -> void:
	var row := UI.hbox(10)
	row.name = "BarraDoMenu"
	row.custom_minimum_size = Vector2(0, 86)
	var logo := VBoxContainer.new()
	logo.add_theme_constant_override("separation", -10)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t1 := UI.disp("THE FOOTBALL LIFE", 40, Color.WHITE)
	t1.name = "Logo"
	var t2 := UI.disp("RUMO AO ESTRELATO", 27, UI.GOLD)
	logo.add_child(t1)
	logo.add_child(t2)
	var mark := MenuIcon.new()
	mark.kind = "corredor"
	mark.custom_minimum_size = Vector2(58, 64)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	row.add_child(logo)
	var su := Studio.unread()
	row.add_child(_icon_btn("presente", "Presente", 1 if _has_gift() else 0, true, _on_gift))
	row.add_child(_icon_btn("carta", "Mensagens", su, false, _on_mail))
	row.add_child(_icon_btn("sino", "Avisos", 0, false, func(): _career_go("notifs", "Os avisos")))
	row.add_child(_icon_btn("engrenagem", "Configuracoes", 0, false, func(): main.go("settings")))
	box.add_child(row)
	if not _intro_done:
		row.modulate.a = 0.0
		row.create_tween().tween_property(row, "modulate:a", 1.0, 0.35)

func _icon_btn(kind: String, nm: String, badge: int, dot: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.name = "Icone_" + nm
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(66, 66)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st := UI.sb(Color("#120a0d", 0.92), Color("#5a1d26"), 2, 14, 0)
	b.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate()
	hv.border_color = UI.RED
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	var ic := MenuIcon.new()
	ic.kind = kind
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 13; ic.offset_top = 13; ic.offset_right = -13; ic.offset_bottom = -13
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	if badge > 0 or dot:
		var bd := PanelContainer.new()
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd.add_theme_stylebox_override("panel", UI.sb(Color("#e0182a"), Color(1, 1, 1, 0.9), 2, 12, 0))
		if badge > 0 and not dot:
			var l := UI.label(str(mini(badge, 9)), 15, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
			l.custom_minimum_size = Vector2(22, 22)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			bd.add_child(l)
			bd.position = Vector2(46, -6)
		else:
			bd.custom_minimum_size = Vector2(16, 16)
			bd.position = Vector2(52, -4)
		b.add_child(bd)
	UI.press_fx(b)
	b.pressed.connect(func():
		if _entering or main.is_navigating or not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

# ---------------------------------------------------------------- botões principais

func _main_buttons() -> void:
	var last := _last_slot()
	var items := []
	if last > 0:
		var meta := SaveManager.slot_meta(last)
		items.append(_big("CONTINUAR CARREIRA", "%s · %s" % [meta.n, meta.club], "play", _load.bind(last), true))
	items.append(_big("NOVA CARREIRA", "Comece sua jornada no futebol.", "corredor", func(): mode = "new"; refresh(), last <= 0))
	items.append(_big("CARREGAR CARREIRA", "Continue de onde parou." if SaveManager.any_save() else "Nenhuma carreira salva ainda.", "pasta",
		func():
			if not SaveManager.any_save():
				main.toast("Ainda não há carreira salva. Comece uma NOVA CARREIRA.", "info")
				return
			mode = "load"
			refresh()))
	items.append(_big("COMPETIÇÕES", "Veja ligas, copas e torneios disponíveis.", "taca", func(): _career_go("club", "As competições")))
	items.append(_big("MERCADO DA BOLA", "Transferências, propostas e rumores.", "troca", func(): _career_go("transfers", "O mercado da bola")))
	items.append(_big("FOOTBALL SOCIAL", "Acompanhe notícias, interaja com fãs e publique sua evolução.", "celular", func(): _career_go("social", "O Football Social")))
	items.append(_big("PERSONALIZAR", "Edite seu jogador, visual, número e estilo.", "camisa", func(): _career_go("inventory", "A personalização")))
	var k := 0
	for b in items:
		box.add_child(b)
		if not _intro_done: FX.slide_in(b, 0.25 + 0.06 * k)
		k += 1

func _big(text: String, sub: String, icon: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.name = "Botao_" + text.replace(" ", "_")
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, BTN_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := UI.sb(Color("#b3121f") if primary else Color("#0e0a0c", 0.94), Color("#ff6a78") if primary else Color("#4a2a30"), 2, 16, 0)
	if primary: UI.glow(st, UI.RED, 14, 0.5)
	b.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate()
	hv.border_color = UI.RED if not primary else Color("#ffb0b8")
	b.add_theme_stylebox_override("hover", hv)
	var pr: StyleBoxFlat = st.duplicate()
	pr.bg_color = st.bg_color.darkened(0.3)
	b.add_theme_stylebox_override("pressed", pr)
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 22
	h.offset_right = -22
	h.add_theme_constant_override("separation", 20)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := MenuIcon.new()
	ic.kind = icon
	ic.custom_minimum_size = Vector2(62, 54)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", -6)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.disp(text, 36, Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(l)
	var sl := UI.label(sub, 17, Color(1, 0.92, 0.93, 0.85))
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.max_lines_visible = 2
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(sl)
	h.add_child(tv)
	var arr := MenuIcon.new()
	arr.kind = "seta"
	arr.custom_minimum_size = Vector2(26, 40)
	arr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(arr)
	b.add_child(h)
	UI.press_fx(b)
	b.pressed.connect(func():
		if _entering or main.is_navigating or not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	if primary:
		b.clip_contents = true
		UI.when_ready(b, func(): _shine_btn(b))
	return b

# ---------------------------------------------------------------- portas para a carreira

## Módulo da carreira pedido no menu: entra pela porta oficial (a última carreira salva) direto no
## módulo. Sem carreira salva, só explica o caminho.
func _career_go(target: String, what: String) -> void:
	var last := _last_slot()
	if last <= 0:
		main.toast("%s abre dentro da carreira: comece uma NOVA CARREIRA." % what, "info")
		return
	if _entering or main.is_navigating: return
	# v27.1: entra pelo MESMO fluxo oficial do CONTINUAR (_load: carrega o save e pede
	# main.enter_career()), mas a entrada termina direto no módulo pedido, sem passar pelo INÍCIO
	var m: Node = main
	var meta := SaveManager.slot_meta(last)
	await _load(last, target)
	# diz de quem é a carreira que abriu (com mais de uma carreira salva, não fica a dúvida)
	if is_instance_valid(m) and m.has_active_career and GameManager.has_career():
		m.toast("Carreira de %s · %s" % [String(meta.get("n", "")), String(meta.get("club", ""))], "info")

func _has_gift() -> bool:
	return Studio.unread() > 0

func _on_gift() -> void:
	main.set_meta("studio_open", "")
	main.go("studio")

func _on_mail() -> void:
	main.set_meta("studio_open", "")
	main.go("studio")

# ---------------------------------------------------------------- destaques da temporada

func _carousel() -> void:
	_slides.clear()
	# as três novidades mais recentes (pela versão; a data sozinha empata em dias de várias versões)
	var all := Studio.items()
	all.sort_custom(func(a, b): return float(String(a.get("version", "0"))) > float(String(b.get("version", "0"))))
	for it in all:
		if _slides.size() >= 3: break
		_slides.append(it)
	if _slides.is_empty(): return
	var card := Button.new()
	card.name = "Destaques"
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 156)
	card.clip_contents = true
	var st := UI.glow(UI.sb(Color("#140a0d", 0.96), UI.RED, 3, 18, 0), UI.RED, 10, 0.4)
	card.add_theme_stylebox_override("normal", st)
	card.add_theme_stylebox_override("hover", st)
	card.add_theme_stylebox_override("pressed", st)
	_car_img = TextureRect.new()
	_car_img.position = Vector2(14, 12)
	_car_img.size = Vector2(196, 132)
	_car_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_car_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_car_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_car_img)
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", UI.sb(Color("#c4182c"), Color.TRANSPARENT, 0, 6, 8))
	tag.position = Vector2(224, 12)
	var tl := UI.disp("DESTAQUES DA TEMPORADA", 24, UI.GOLD)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tl)
	card.add_child(tag)
	_car_title = UI.label("", 22, Color.WHITE, true)
	_car_title.position = Vector2(224, 58)
	_car_title.size = Vector2(400, 30)
	_car_title.clip_text = true
	# v24.5: título comprido termina em reticências (antes era cortado no meio da palavra)
	_car_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_car_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_car_title)
	_car_body = UI.label("", 17, UI.MUTED)
	_car_body.position = Vector2(224, 90)
	_car_body.size = Vector2(400, 66)
	_car_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_car_body.max_lines_visible = 3
	_car_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_car_body)
	UI.when_ready(card, func():
		var w := card.size.x
		_car_title.size.x = w - 224 - 58
		_car_body.size.x = w - 224 - 58
		for side in [-1, 1]:
			var a := Button.new()
			a.name = "Destaque_" + ("anterior" if side < 0 else "proximo")
			a.flat = true
			a.focus_mode = Control.FOCUS_NONE
			a.size = Vector2(52, card.size.y)
			a.position = Vector2(w - 52 if side > 0 else 0, 0)
			var ar := MenuIcon.new()
			ar.kind = "seta" if side > 0 else "seta_esq"
			ar.position = Vector2(14, card.size.y / 2 - 18)
			ar.size = Vector2(24, 36)
			ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			a.add_child(ar)
			a.pressed.connect(func():
				if not UI.tap_ok(): return
				AudioManager.sfx("click")
				_show_slide(_slide + side))
			card.add_child(a))
	card.pressed.connect(func():
		if _entering or main.is_navigating or not UI.tap_ok(): return
		AudioManager.sfx("click")
		main.set_meta("studio_open", String(_slides[_slide].get("id", "")))
		main.go("studio"))
	box.add_child(card)
	var dots := UI.hbox(10)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_dots.clear()
	for i in _slides.size():
		var d := Panel.new()
		d.custom_minimum_size = Vector2(14, 14)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.add_theme_stylebox_override("panel", UI.sb(Color.WHITE, Color.TRANSPARENT, 0, 7, 0))
		dots.add_child(d)
		_car_dots.append(d)
	box.add_child(dots)
	_show_slide(0)

const SLIDE_IMG := {"update": "paper_estrela", "content": "paper_bola", "event": "paper_trofeu", "news": "paper_geral", "fix": "paper_alerta", "announcement": "paper_geral"}

func _show_slide(i: int) -> void:
	if _slides.is_empty() or not is_instance_valid(_car_title): return
	_slide = posmod(i, _slides.size())
	_car_timer = 0.0
	var it: Dictionary = _slides[_slide]
	_car_title.text = String(it.get("title", ""))
	var body := String(it.get("body", "")).split("\n")[0]
	_car_body.text = body
	_car_img.texture = Assets.news_img(String(SLIDE_IMG.get(String(it.get("type", "news")), "paper_geral")))
	for k in _car_dots.size():
		(_car_dots[k] as Control).modulate = Color("#e0182a") if k == _slide else Color(1, 1, 1, 0.35)
	if not Motion.reduced():
		for n in [_car_title, _car_body, _car_img]:
			n.modulate.a = 0.0
			n.create_tween().tween_property(n, "modulate:a", 1.0, 0.25)
