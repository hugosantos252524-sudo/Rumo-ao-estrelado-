class_name HubKit
## HUB 2.0 (v22.5): peças reutilizáveis do design system (vermelho escuro, preto e dourado).
## Tudo é montado com o UI kit existente (cores, fontes, caixas e animações de toque): nada de
## tema paralelo. Medidas: toque mínimo 72 px, cantos 16-20 px, respiro 12-16 px.

const INK := Color("#0e0608")        # fundo dos cartões
const EDGE := Color("#5a1620")       # borda padrão
const GOLD_EDGE := Color("#8a6a1e")  # borda dourada discreta

## Cartão do HUB: fundo escuro, borda fina e brilho suave da cor de destaque.
static func card(accent: Color = UI.RED, pad: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	var st := UI.sb(INK, Color(accent, 0.55), 2, 20, pad)
	st.shadow_color = Color(accent, 0.18)
	st.shadow_size = 10
	p.add_theme_stylebox_override("panel", GlassBox.make(st, 0.10))
	return p

## Título de seção (ícone + texto em caixa alta + "VER TUDO" opcional à direita).
static func head(title: String, icon: Texture2D = null, col: Color = UI.GOLD, more: Callable = Callable(), more_txt: String = "VER TUDO") -> HBoxContainer:
	var h := UI.hbox(8)
	if icon:
		var ic := UI.tex(icon, Vector2(30, 30))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var l := UI.label(title.to_upper(), UI.FS - 5, col, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	if more.is_valid():
		var b := link(more_txt, more)
		h.add_child(b)
	return h

## Link discreto com seta ("VER TUDO >"), com área de toque de 72 px.
static func link(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = t + "  ›"
	b.custom_minimum_size = Vector2(150, 72)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_theme_font_override("font", UI.bold())
	b.add_theme_font_size_override("font_size", UI.FS - 8)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, UI.RED.lightened(0.25))
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, UI.sb(Color(0, 0, 0, 0), Color.TRANSPARENT, 0, 12, 6))
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

## Número grande + legenda (resumo da carreira, placar de treino...).
static func stat_cell(value: String, label: String, col: Color = UI.WHITE) -> VBoxContainer:
	var v := UI.vbox(-6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.disp(value, 46, col, HORIZONTAL_ALIGNMENT_CENTER))
	var l := UI.label(label.to_upper(), 15, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(l)
	return v

## Pílula de informação (data, horário, estádio).
static func pill(t: String, col: Color = UI.MUTED, icon: Texture2D = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color("#1a0c11"), Color(col, 0.35), 1, 14, 8))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UI.hbox(6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon:
		var ic := UI.tex(icon, Vector2(24, 24))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(ic)
	var l := UI.label(t, UI.FS - 9, col, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	p.add_child(h)
	return p

## Caixa do OVR (dourada), como uma carta.
static func ovr_box(ovr: int, side: int = 84) -> PanelContainer:
	var p := PanelContainer.new()
	var st := UI.sb(Color("#2a1a06"), UI.GOLD, 2, 14, 4)
	st.shadow_color = Color(UI.GOLD, 0.25)
	st.shadow_size = 8
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(side, side)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UI.vbox(-10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var o := UI.label("OVR", 14, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	o.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(o)
	v.add_child(UI.disp(str(ovr), int(side * 0.55), UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	p.add_child(v)
	return p

## Energia: ícone de bateria, porcentagem e barra colorida.
static func energy(en: int, w: int = 150) -> VBoxContainer:
	var v := UI.vbox(2)
	v.custom_minimum_size.x = w
	var h := UI.hbox(6)
	var ic := UI.tex(Assets.lib_icon("bateria"), Vector2(24, 24))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var l := UI.label("%d%%" % en, UI.FS - 7, UI.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(l)
	v.add_child(h)
	v.add_child(UI.bar(float(en), 100, energy_color(en), 10))
	return v

static func energy_color(en: int) -> Color:
	return UI.GREEN if en >= 50 else (UI.GOLD if en >= 30 else UI.RED)

## Botão discreto de voltar (seta), usado na barra de contexto e nos módulos imersivos.
static func back_pill(cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(80, 80)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "Voltar"
	var st := UI.sb(Color("#1a0c11"), EDGE, 2, 40, 0)
	b.add_theme_stylebox_override("normal", GlassBox.make(st))
	var hv := UI.sb(Color("#24101a"), UI.RED, 2, 40, 0)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", hv)
	var ch := UI.Chev.new(UI.RED.lightened(0.25), true)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ch)
	UI.when_ready(b, func(): ch.position = b.size / 2.0 - ch.size / 2.0)
	UI.press_fx(b)
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

## Atalho com arte: imagem do módulo ao fundo, ícone, título e subtítulo. Toque abre o módulo.
static func tile(title: String, sub: String, bg: Texture2D, icon: Texture2D, cb: Callable, accent: Color = UI.RED, badge: String = "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var st := UI.sb(Color("#120709"), Color(accent, 0.6), 2, 18, 0)
	b.add_theme_stylebox_override("normal", st)
	var hv := UI.sb(Color("#1c0b10"), accent.lightened(0.2), 2, 18, 0)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", st)
	if bg:
		var img := UI.tex(bg, Vector2.ZERO, true)
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.offset_left = 3
		img.offset_top = 3
		img.offset_right = -3
		img.offset_bottom = -3
		img.modulate = Color(0.62, 0.52, 0.56)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(img)
	var shade := TextureRect.new()
	shade.texture = _shade()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.offset_left = 12
	v.offset_right = -10
	v.offset_bottom = -10
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon:
		var ic := UI.tex(icon, Vector2(44, 44))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ic)
	var tl := UI.disp(title.to_upper(), 27, UI.WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	if sub != "":
		var sl := UI.label(sub, 15, UI.GOLD, true)
		sl.autowrap_mode = TextServer.AUTOWRAP_OFF
		sl.clip_text = true
		sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sl)
	b.add_child(v)
	if badge != "":
		var bd := UI.badge(badge, UI.GOLD)
		bd.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bd.position = Vector2(-56, 8)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bd)
		UI.when_ready(b, func(): bd.position = Vector2(b.size.x - bd.size.x - 8, 8))
	UI.press_fx(b)
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

static var _shade_tex: GradientTexture2D
static func _shade() -> GradientTexture2D:
	if _shade_tex: return _shade_tex
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.02, 0.03, 0.05))
	g.set_color(1, Color(0.04, 0.02, 0.03, 0.92))
	_shade_tex = GradientTexture2D.new()
	_shade_tex.gradient = g
	_shade_tex.fill_from = Vector2(0, 0.15)
	_shade_tex.fill_to = Vector2(0, 1)
	_shade_tex.width = 4
	_shade_tex.height = 64
	return _shade_tex

## Escudo + nome curto (próximo compromisso, placar).
static func crest_name(n: String, side: int = 84, size: int = 22) -> VBoxContainer:
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.tex(Assets.crest(n), Vector2(0, side)))
	var l := UI.label(n.to_upper(), size, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(l)
	return v

## Sigla de 3 letras de um time (placar compacto): "Lobos FC" -> "LOB".
static func short3(n: String) -> String:
	var t := n.strip_edges().to_upper()
	for p in ["FC ", "EC ", "SC ", "AC ", "CA ", "CR ", "SE ", "CD ", "AD "]:
		if t.begins_with(p) and t.length() > p.length() + 2: t = t.substr(p.length())
	var out := ""
	for ch in t:
		if ch >= "A" and ch <= "Z" or ch in "ÁÉÍÓÚÂÊÔÃÕÇ": out += ch
		if out.length() == 3: break
	return out if out.length() == 3 else t.left(3)
