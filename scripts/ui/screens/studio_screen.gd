extends Screen
## CENTRAL OFICIAL HUGO GAME STUDIO: novidades, atualizações, correções, eventos e comunicados,
## com lido/não lido, e o botão da COMUNIDADE OFICIAL (abre o WhatsApp fora do jogo).

var open_id := ""

func build() -> void:
	open_id = String(main.get_meta("studio_open", ""))
	back_button("more")
	_header()
	if open_id != "":
		_article(open_id)
		return
	_community()
	_list()

func _header() -> void:
	var c := UI.card(UI.RED, Color("#140608"))
	var h := UI.hbox(14)
	h.add_child(UI.tex(Assets.tex("res://assets/ui/logo_mobile.png"), Vector2(150, 64)))
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.disp("CENTRAL OFICIAL", 44, Color.WHITE))
	v.add_child(UI.label("HUGO GAME STUDIO", UI.FS - 5, UI.GOLD, true))
	h.add_child(v)
	var n := Studio.unread()
	if n > 0: h.add_child(UI.badge("%d NOVA%s" % [n, "S" if n > 1 else ""], UI.RED))
	c.add_child(h)
	box.add_child(c)

func _community() -> void:
	var c := UI.section(box, "COMUNIDADE OFICIAL", UI.GREEN)
	var h := UI.hbox(12)
	h.add_child(UI.tex(Assets.life_icon("ic_comunicado"), Vector2(96, 86)))
	h.add_child(UI.label("Entre na comunidade oficial da HUGO GAME STUDIO. Receba novidades, converse com outros jogadores e acompanhe o desenvolvimento do Rumo ao Estrelato Mobile.", UI.FS - 3, Color.WHITE))
	c.add_child(h)
	c.add_child(UI.button("ENTRAR NA COMUNIDADE", _join, "green", 96))
	c.add_child(UI.small("Abre o WhatsApp (ou o navegador) fora do jogo. Sua carreira fica salva."))

func _join() -> void:
	AudioManager.sfx("click")
	if Studio.open_community(): return
	# sem WhatsApp/navegador: mostra o link para copiar (nunca trava a navegação)
	main.modal("Não foi possível abrir", "Copie o link e abra no navegador:\n\n%s" % Studio.COMMUNITY_URL, [
		{"t": "COPIAR LINK", "cb": func():
			DisplayServer.clipboard_set(Studio.COMMUNITY_URL)
			main.toast("Link copiado!", "ok")}, {"t": "FECHAR", "style": "ghost"}], Assets.life_icon("ic_comunicado"), {}, UI.GREEN)

func _list() -> void:
	var c := UI.section(box, "NOVIDADES", UI.RED)
	if Studio.unread() > 0:
		c.add_child(UI.button("Marcar todas como lidas", func():
			Studio.mark_all()
			main.refresh_nav_badges()
			refresh(), "ghost", 72))
	# v24.2: a lista cresce a cada versão (87 notícias). As primeiras saem na hora e o resto entra
	# aos poucos (lazy_list da v23.0), então abrir a Central não fica mais lento a cada atualização.
	lazy_list(Studio.items(), _row, c, 8, 6)

func _row(it: Dictionary) -> Control:
	var tp: Array = Studio.TYPES.get(String(it.get("type", "news")), Studio.TYPES.news)
	var unread := not Studio.is_read(String(it.id))
	var b := Button.new()
	b.name = "Noticia_" + String(it.id)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 112)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col: Color = tp[2]
	b.add_theme_stylebox_override("normal", UI.sb(Color("#1a0c10") if unread else Color("#120a0c"), col if unread else Color("#3a1a20"), 2, 14, 12))
	b.add_theme_stylebox_override("hover", UI.sb(Color("#22101a"), col, 2, 14, 12))
	b.add_theme_stylebox_override("pressed", UI.sb(Color("#2a0f17"), col, 2, 14, 12))
	var h := UI.hbox(12)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.tex(Assets.life_icon(String(tp[1])), Vector2(80, 72)))
	var v := UI.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UI.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(UI.label(String(tp[0]), 15, col, true))
	if unread: top.add_child(UI.label("● NOVO", 15, UI.RED, true))
	v.add_child(top)
	var t := UI.label(String(it.title), UI.FS - 2, Color.WHITE if unread else UI.MUTED, true)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	v.add_child(UI.label(Studio.when(it) + ((" · versão " + String(it.version)) if it.has("version") else ""), 15, UI.MUTED))
	h.add_child(v)
	b.add_child(h)
	UI.press_fx(b)
	var id: String = it.id
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("page")
		main.set_meta("studio_open", id)
		refresh()
		if is_instance_valid(scroll): scroll.scroll_vertical = 0)
	return b

## Notícia completa: ao abrir, fica marcada como lida (o contador diminui).
func _article(id: String) -> void:
	var it: Dictionary = {}
	for x in Studio.items():
		if String(x.id) == id: it = x
	if it.is_empty():
		main.set_meta("studio_open", "")
		_list()
		return
	Studio.mark_read(id)
	main.refresh_nav_badges()
	var tp: Array = Studio.TYPES.get(String(it.get("type", "news")), Studio.TYPES.news)
	var c := UI.card(tp[2], Color("#120a0c"))
	var v := UI.vbox(10)
	var h := UI.hbox(12)
	h.add_child(UI.tex(Assets.life_icon(String(tp[1])), Vector2(96, 86)))
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(String(tp[0]), UI.FS - 4, tp[2], true))
	# título vem dos dados: quebra linha em vez de alargar a tela
	var tt := UI.disp(String(it.title).to_upper(), 40, Color.WHITE)
	tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tt)
	tv.add_child(UI.small("HUGO GAME STUDIO · " + Studio.when(it) + ((" · versão " + String(it.version)) if it.has("version") else "")))
	h.add_child(tv)
	v.add_child(h)
	v.add_child(UI.label(String(it.body), UI.FS - 2, Color.WHITE))
	if String(it.get("type", "")) in ["announcement", "event"]:
		v.add_child(UI.button("ENTRAR NA COMUNIDADE", _join, "green", 88))
	c.add_child(v)
	box.add_child(c)
	FX.pop_in(c, 0.0, 0.94)
	box.add_child(UI.button("VOLTAR PARA AS NOVIDADES", func():
		main.set_meta("studio_open", "")
		refresh(), "ghost", 80))
