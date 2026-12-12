class_name UI
extends RefCounted
## Kit visual: identidade preto / vermelho / branco neon. Tudo com Containers e âncoras (mobile-first).

const BG := Color("#0b0709")
const PANEL := Color("#170b10")
const PANEL2 := Color("#24101a")
const RED := Color("#e0283c")
const RED_D := Color("#7a0f1e")
const GOLD := Color("#f5c542")
const WHITE := Color("#fff4f5")
const MUTED := Color("#c9a9b0")
const GREEN := Color("#3ddc7a")
const BLUE := Color("#4aa3ff")
const FS_BASE := 25   # fonte base (viewport de 720 px de largura)
## Fonte base em uso: muda com "Tamanho do texto" (Configurações) sem mexer na largura do layout.
static var FS := 25

static var _last_bar := {}
static var _last_tap_ms := -1000

## Proteção contra toque duplo: ignora um segundo toque em menos de 300 ms.
static func tap_ok() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms < 300: return false
	_last_tap_ms = now
	return true
static var _body: FontVariation
static var _bold: FontVariation
static var _display: FontVariation
static var _theme: Theme

## Exo 2 (texto) e Teko (títulos/placar), fontes variáveis: um arquivo, vários pesos.
static func _font(path: String, wght: int, skew: float = 0.0) -> FontVariation:
	var f := FontVariation.new()
	var base: Font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): wght}
	if skew != 0.0:
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(skew, 1), Vector2.ZERO)
	return f

static func body() -> FontVariation:
	if _body == null: _body = _font("res://assets/fonts/Exo2.ttf", 500)
	return _body

static func bold() -> FontVariation:
	if _bold == null: _bold = _font("res://assets/fonts/Exo2.ttf", 760)
	return _bold

## Fonte de exibição: condensada e inclinada, estilo transmissão esportiva.
static func display() -> FontVariation:
	if _display == null: _display = _font("res://assets/fonts/Teko.ttf", 620, -0.18)
	return _display

static func disp(t: String, size: int = 52, col: Color = WHITE, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: Color = Color(0, 0, 0, 0)) -> Label:
	var l := label(t, size, col, false, align)
	l.add_theme_font_override("font", display())
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	if outline.a > 0:
		l.add_theme_color_override("font_outline_color", outline)
		l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l

## Brilho neon (sombra colorida) num StyleBox.
static func glow(st: StyleBoxFlat, col: Color, size: int = 12, alpha: float = 0.35) -> StyleBoxFlat:
	st.shadow_color = Color(col, alpha)
	st.shadow_size = size
	return st

static func sb(bg: Color, border: Color = Color.TRANSPARENT, bw: int = 0, radius: int = 18, pad: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	s.anti_aliasing = true
	return s

static var _theme_fs := -1
static func theme() -> Theme:
	if _theme and _theme_fs == FS: return _theme
	_theme_fs = FS
	var t := Theme.new()
	t.default_font_size = FS
	t.default_font = body()
	t.set_color("font_color", "Label", WHITE)
	t.set_color("default_color", "RichTextLabel", WHITE)
	t.set_font_size("normal_font_size", "RichTextLabel", FS)
	t.set_font("bold_font", "RichTextLabel", bold())
	t.set_font("font", "Button", display())
	t.set_font_size("font_size", "Button", FS + 9)
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_pressed_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", WHITE)
	t.set_color("font_focus_color", "Button", WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_stylebox("normal", "Button", GlassBox.make(btn_box(RED, Color("#ff6a7a"), Color("#8a0f1f")), 0.16))
	t.set_stylebox("hover", "Button", GlassBox.make(btn_box(Color("#f03a4e"), Color("#ff9aa4"), Color("#8a0f1f")), 0.16))
	t.set_stylebox("pressed", "Button", btn_box(RED_D, Color("#ff5a6c"), RED_D, true))
	t.set_stylebox("disabled", "Button", sb(Color("#3a1c22"), Color("#5a2a32"), 2, 16, 18))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", GlassBox.make(sb(PANEL, Color("#4a1520"), 2, 20, 18), 0.05))
	t.set_stylebox("normal", "LineEdit", sb(Color("#0f080b"), RED, 2, 12, 14))
	t.set_stylebox("focus", "LineEdit", sb(Color("#0f080b"), GOLD, 2, 12, 14))
	t.set_font_size("font_size", "LineEdit", FS + 2)
	t.set_color("font_color", "LineEdit", WHITE)
	var bgp := sb(Color("#2a141b"), Color.TRANSPARENT, 0, 8, 0)
	t.set_stylebox("background", "ProgressBar", bgp)
	t.set_stylebox("fill", "ProgressBar", sb(RED, Color.TRANSPARENT, 0, 8, 0))
	t.set_stylebox("slider", "HSlider", sb(Color("#2a141b"), Color.TRANSPARENT, 0, 8, 6))
	t.set_stylebox("grabber_area", "HSlider", sb(RED, Color.TRANSPARENT, 0, 8, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(Color("#ff5a6c"), Color.TRANSPARENT, 0, 8, 6))
	t.set_icon("grabber", "HSlider", grabber())
	t.set_icon("grabber_highlight", "HSlider", grabber(true))
	t.set_icon("grabber_disabled", "HSlider", grabber())
	t.set_constant("separation", "VBoxContainer", 14)
	t.set_constant("separation", "HBoxContainer", 12)
	t.set_constant("h_separation", "GridContainer", 12)
	t.set_constant("v_separation", "GridContainer", 12)
	_theme = t
	return t

## Botão com "volume": uma sombra sólida deslocada para baixo faz o degrau (afunda ao tocar).
static func btn_box(bg: Color, edge: Color, bottom: Color, pressed: bool = false) -> StyleBoxFlat:
	var st := sb(bg, edge, 2, 14, 18)
	st.shadow_color = Color(bottom, 0.95 if not pressed else 0.6)
	st.shadow_size = 1
	st.shadow_offset = Vector2(0, 1 if pressed else 6)
	if pressed:
		st.content_margin_top += 3
	return st

# ---------- construtores ----------
static func vbox(sep: int = 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v

static func hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h

## Plural automático (v17.9): "1 temporada(s)" -> "1 temporada", "3 ponto(s)" -> "3 pontos",
## "5 item(ns)" -> "5 itens", "2 vez(es)" -> "2 vezes". Usa o número mais perto ANTES da palavra
## (no mesmo trecho); sem número, usa o plural. Aplicado em todo texto de label, botão e janela.
static var _pl_re: RegEx
static var _num_re: RegEx
static func plural(t: String) -> String:
	if not ("(s)" in t or "(ns)" in t or "(es)" in t): return t
	if _pl_re == null:
		_pl_re = RegEx.create_from_string("([A-Za-zÀ-ÿ]+)\\((s|ns|es)\\)")
		_num_re = RegEx.create_from_string("(\\d+)[^\\d]*$")
	var out := t
	var ms := _pl_re.search_all(t)
	for i in range(ms.size() - 1, -1, -1):
		var m: RegExMatch = ms[i]
		var w := m.get_string(1)
		var suf := m.get_string(2)
		var before := t.substr(0, m.get_start())
		var nm := _num_re.search(before)
		var one := nm != null and nm.get_string(1) == "1" and (nm.get_start(1) == 0 or before[nm.get_start(1) - 1] != ".")
		var rep := w
		if not one:
			match suf:
				"ns": rep = w.substr(0, w.length() - 1) + "ns"
				_: rep = w + suf
		out = out.substr(0, m.get_start()) + rep + out.substr(m.get_end())
	return out

static func label(t: String, size: int = FS, col: Color = WHITE, is_bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = plural(t)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if is_bold: l.add_theme_font_override("font", bold())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func title(t: String, col: Color = WHITE) -> Label:
	return disp(t.to_upper(), FS + 30, col)

static func small(t: String, col: Color = MUTED) -> Label:
	return label(t, FS - 4, col)

static func rich(bb: String, size: int = FS) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = plural(bb)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r

static func card(border: Color = Color("#4a1520"), bg: Color = PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	var st := sb(bg, border, 2, 18, 18)
	st.border_width_top = 3
	st.shadow_color = Color(border, 0.22) if border != Color("#4a1520") else Color(0, 0, 0, 0.45)
	st.shadow_size = 10
	st.shadow_offset = Vector2(0, 4)
	p.add_theme_stylebox_override("panel", GlassBox.make(st))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

## Card com cabeçalho e uma VBox interna (retorna a VBox; o card é o pai dela).
static func section(parent: Node, head: String, border: Color = Color("#4a1520")) -> VBoxContainer:
	var c := card(border)
	var v := vbox(10)
	c.add_child(v)
	if head != "":
		v.add_child(strip(head, border if border != Color("#4a1520") else RED))
	parent.add_child(c)
	return v

## Faixa de cabeçalho: barra inclinada + título condensado + linha que esmaece.
static func strip(t: String, col: Color = RED) -> Control:
	var h := hbox(10)
	var bar := ColorRect.new()
	bar.color = col
	bar.custom_minimum_size = Vector2(8, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	var l := disp(t.to_upper(), FS + 8, WHITE)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(l)
	var line := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.9))
	g.set_color(1, Color(col, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 2
	line.texture = gt
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.custom_minimum_size = Vector2(0, 3)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(line)
	# a linha "se desenha" da esquerda para a direita quando a seção aparece (v17.9)
	if not Motion.reduced():
		line.scale.x = 0.0
		line.ready.connect(func():
			var tw := line.create_tween()
			tw.tween_interval(0.08)
			tw.tween_property(line, "scale:x", 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)
	return h

static func button(t: String, cb: Callable, style: String = "primary", h: int = 84) -> Button:
	var b := Button.new()
	b.text = plural(t)
	b.custom_minimum_size = Vector2(0, maxi(h, 80))   # área mínima de toque (~48dp)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.focus_mode = Control.FOCUS_NONE
	match style:
		"ghost":
			b.add_theme_stylebox_override("normal", GlassBox.make(sb(Color("#160b0e"), Color("#5a1620"), 2, 16, 18)))
			b.add_theme_stylebox_override("hover", sb(Color("#22101a"), RED, 2, 16, 18))
			b.add_theme_stylebox_override("pressed", sb(Color("#2a0f17"), RED, 2, 16, 18))
		"gold":
			b.add_theme_stylebox_override("normal", GlassBox.make(btn_box(Color("#3a2a08"), GOLD, Color("#6a4c08")), 0.09))
			b.add_theme_stylebox_override("hover", btn_box(Color("#4a360c"), GOLD, Color("#6a4c08")))
			b.add_theme_stylebox_override("pressed", btn_box(Color("#2a1e06"), GOLD, Color("#6a4c08"), true))
			b.add_theme_color_override("font_color", GOLD)
			Motion.shine(b, 3.8, 0.3, 16.0, Color(1, 0.86, 0.45))   # dourado "de verdade": reflexo passando
		"green":
			b.add_theme_stylebox_override("normal", GlassBox.make(btn_box(Color("#17a64d"), Color("#b6ffd0"), Color("#0a5a28")), 0.16))
			b.add_theme_stylebox_override("hover", btn_box(Color("#1fb456"), Color("#b6ffd0"), Color("#0a5a28")))
			b.add_theme_stylebox_override("pressed", btn_box(Color("#0e7a37"), Color("#b6ffd0"), Color("#0a5a28"), true))
	press_fx(b)
	b.pressed.connect(func():
		if not tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

## Encolhe ao tocar e volta com elástico (sensação de botão físico).
static func press_fx(b: Control) -> void:
	b.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			FX.ripple(b, ev.position))
	b.button_down.connect(func():
		b.pivot_offset = b.size / 2
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.95, 0.95), 0.06))
	b.button_up.connect(func():
		if not b.is_inside_tree(): return
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))

## Botão de opção com título + descrição (lista de ações do dia).
static func option(t: String, d: String, cb: Callable, accent: Color = RED) -> Button:
	var b := button("", cb, "ghost", 96)
	b.add_theme_stylebox_override("normal", GlassBox.make(sb(Color("#160b0e"), accent.darkened(0.35), 2, 16, 18)))
	var v := vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	v.offset_left = 20; v.offset_right = -20; v.offset_top = 10; v.offset_bottom = -10
	var a := label(t, FS, WHITE, true)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(a)
	# v22.2: o rótulo da descrição só nasce quando há descrição (antes ficava solto na memória)
	if d != "":
		var c := label(d, FS - 5, MUTED)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)
	b.add_child(v)
	var base := 104.0 if d != "" else 84.0
	b.custom_minimum_size.y = base
	fit_height(b, v, base, 20.0)
	return b

static func chip(t: String, selected: bool, cb: Callable, col: Color = RED) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 80)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # texto longo quebra linha (não empurra a tela)
	b.add_theme_font_size_override("font_size", FS - 3)
	b.add_theme_font_override("font", bold())
	if selected:
		b.add_theme_stylebox_override("normal", sb(col.darkened(0.2), Color.WHITE, 3, 14, 10))
		b.add_theme_stylebox_override("hover", sb(col.darkened(0.1), Color.WHITE, 3, 14, 10))
	else:
		b.add_theme_stylebox_override("normal", sb(Color("#160b0e"), Color("#5a1620"), 2, 14, 10))
		b.add_theme_stylebox_override("hover", sb(Color("#22101a"), col, 2, 14, 10))
	b.add_theme_stylebox_override("pressed", sb(col.darkened(0.4), Color.WHITE, 3, 14, 10))
	press_fx(b)
	b.pressed.connect(func():
		if not tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

## Verdadeiro enquanto uma tela é montada pela PRIMEIRA vez: as barras enchem do zero.
## (refresh depois de uma ação não refaz a animação de todas as barras: só as que mudaram)
static var intro_anim := false

static func bar(v: float, mx: float, col: Color = RED, h: int = 18) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = mx
	p.value = v
	if intro_anim and v > 0 and not Motion.reduced():
		p.value = 0
		p.ready.connect(func():
			var tw := p.create_tween()
			tw.tween_interval(0.12)
			tw.tween_property(p, "value", v, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, h)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("fill", bar_fill(col, h))
	return p

## Preenchimento de barra com volume (v16.2): a borda de cima, mais clara e "misturada" no fundo
## (border_blend), vira um reflexo em degradê; embaixo, um fio mais escuro dá a curvatura.
static func bar_fill(col: Color, h: int = 18) -> StyleBoxFlat:
	var f := sb(col, col.lightened(0.45), 0, 8, 0)
	f.border_width_top = maxi(2, int(h * 0.45))
	f.border_width_bottom = maxi(1, int(h * 0.15))
	f.border_color = col.lightened(0.42)
	f.border_blend = true
	return f

## Linha "Nome ......... valor" com barra.
static func stat(parent: Node, name: String, v: float, mx: float = 100, col: Color = RED, txt: String = "") -> void:
	var v2 := vbox(4)
	var h := hbox()
	h.add_child(label(name, FS - 3, MUTED))
	var r := label(txt if txt != "" else str(int(round(v))), FS - 2, WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	r.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(r)
	v2.add_child(h)
	var b := bar(v, mx, col, 14)
	var key := name
	var old: float = _last_bar.get(key, v)
	_last_bar[key] = v
	if absf(old - v) > 0.01:
		b.value = old
		b.ready.connect(func():
			var tw := b.create_tween()
			tw.tween_property(b, "value", v, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			if v > old:
				r.add_theme_color_override("font_color", GREEN)
			else:
				r.add_theme_color_override("font_color", Color("#ff6a78"))
			tw.tween_callback(func(): r.add_theme_color_override("font_color", WHITE)).set_delay(0.5), CONNECT_ONE_SHOT)
	v2.add_child(b)
	parent.add_child(v2)

static func tex(t: Texture2D, size: Vector2, cover: bool = false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Retrato com moldura (rosto do jogador, NPC, Hugo).
static func portrait(t: Texture2D, size: int = 120, border: Color = GOLD) -> PanelContainer:
	var p := PanelContainer.new()
	var s := sb(Color("#2a1117"), border, 3, 16, 4)
	# moldura com brilho da cor (v17): o retrato "acende" um pouco sobre o card
	s.shadow_color = Color(border, 0.22)
	s.shadow_size = 7
	p.add_theme_stylebox_override("panel", GlassBox.make(s, 0.0))
	p.custom_minimum_size = Vector2(size, size * 1.15)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var r := tex(t, Vector2(size - 8, size * 1.15 - 8), true)
	Motion.portrait_fx(r, 12.0)
	p.add_child(r)
	return p

## Selo colorido. Curto: compacto, numa linha. Longo (texto vindo dos dados, ex.: fase de copa):
## ocupa a largura disponível e quebra linha — nunca alarga a tela (com texto em 130% um selo
## de 50 letras chegava a 672 px e empurrava o CLUBE inteiro para fora da borda).
const BADGE_WRAP := 22
static func badge(t: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(col.darkened(0.55), col, 2, 12, 10))
	var l := label(t, FS - 6, col.lightened(0.3), true)
	if t.length() > BADGE_WRAP:
		p.size_flags_horizontal = Control.SIZE_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 240   # mesmo num contêiner que encolhe, nunca vira uma letra por linha
	else:
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	return p

static func spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

## Chips de consequência (+2 técnico, −15 energia...).
const FX_NAME := {"en": "energia", "mor": "moral", "conf": "confiança", "coach": "técnico", "rep": "reputação", "pop": "popularidade", "xp": "XP", "money": "€",
	"rel": "relacionamento", "humor": "humor dela", "trust": "confiança dela", "ciume": "ciúmes", "fam": "família", "happy": "felicidade"}
static func fx_row(fx: Dictionary) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	for k in fx:
		var v := float(fx[k])
		if v == 0: continue
		var t := ""
		if k == "money":
			t = ("+" if v > 0 else "") + FinanceSys.fmt(v)
		else:
			var n := str(snappedf(v, 0.1)).trim_suffix(".0")
			t = ("+" if v > 0 else "") + n + " " + String(FX_NAME.get(k, k))
		f.add_child(badge(t, GREEN if v > 0 else RED))
	return f

## Executa `cb` quando o nó estiver na árvore e já com tamanho calculado.
## (Conectar `ready` depois de add_child nunca dispara: o nó já estava pronto.)
## A altura do botão acompanha o conteúdo (texto que quebra linha). Guarda referências fracas:
## o ajuste roda adiado, e a tela pode ter sido trocada nesse meio-tempo (Godot 4.6+ avisa
## quando um lambda captura um nó já liberado).
static func fit_height(b: Control, inner: Control, base: float, pad: float) -> void:
	var wb: WeakRef = weakref(b)
	var wi: WeakRef = weakref(inner)
	var fit := func():
		var bb: Control = wb.get_ref()
		var ii: Control = wi.get_ref()
		if bb and ii:
			bb.custom_minimum_size.y = maxf(base, ii.get_combined_minimum_size().y + pad)
	inner.resized.connect(func(): fit.call_deferred())

static func when_ready(n: Node, cb: Callable) -> void:
	# referência fraca: se a tela for trocada antes do próximo quadro, o nó some sem erro
	var wr: WeakRef = weakref(n)
	var run := func():
		var a: Node = wr.get_ref()
		if a == null or not a.is_inside_tree(): return
		a.get_tree().process_frame.connect(func():
			var b: Node = wr.get_ref()
			if b and b.is_inside_tree() and not b.is_queued_for_deletion(): cb.call(), CONNECT_ONE_SHOT)
	if n.is_inside_tree(): run.call()
	else: n.tree_entered.connect(run, CONNECT_ONE_SHOT)

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

# ---------- acabamento profissional (v16.4) ----------
## Seta ">" desenhada (linhas de navegação) ou "<" (voltar).
class Chev extends Control:
	var col := Color(1, 1, 1, 0.55)
	var left := false
	func _init(c: Color = Color(1, 1, 1, 0.55), l: bool = false) -> void:
		col = c
		left = l
		custom_minimum_size = Vector2(26, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var c := size / 2
		var d := 1.0 if not left else -1.0
		draw_polyline(PackedVector2Array([c + Vector2(-5 * d, -9), c + Vector2(5 * d, 0), c + Vector2(-5 * d, 9)]), col, 3.5, true)

## Ícone por destino (notificações e avisos).
const GO_ICON := {"transfers": "troca", "training": "alvo", "player": "setas_cima", "medical": "raio", "match": "calendario",
	"home": "selo_estrela", "missions": "alvo", "news": "jornal1", "life": "coracao", "social": "conversa", "club": "escudo_azul", "finances": "moedas"}

static func go_icon(go: String) -> Texture2D:
	return Assets.lib_icon(String(GO_ICON.get(go, "selo_estrela")))

## Linha de navegação: ícone num quadrado tingido, título + descrição e seta à direita.
static func nav_row(t: String, d: String, cb: Callable, accent: Color = GOLD, icon: Texture2D = null) -> Button:
	var b := button("", cb, "ghost", 96)
	b.add_theme_stylebox_override("normal", GlassBox.make(sb(Color("#160b0e"), accent.darkened(0.4), 2, 16, 14)))
	var h := hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	h.offset_left = 14; h.offset_right = -16; h.offset_top = 8; h.offset_bottom = -8
	if icon:
		var ib := PanelContainer.new()
		ib.add_theme_stylebox_override("panel", sb(Color(accent, 0.16), Color(accent, 0.45), 1, 14, 6))
		ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var it := tex(icon, Vector2(46, 46))
		it.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ib.add_child(it)
		h.add_child(ib)
	var v := vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var a := label(t, FS - 1, WHITE, true)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(a)
	if d != "":
		var c := label(d, FS - 6, MUTED)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)
	h.add_child(v)
	h.add_child(Chev.new(Color(accent, 0.8)))
	b.add_child(h)
	var base := 96.0 if d != "" else 84.0
	b.custom_minimum_size.y = base
	# texto que quebra linha: a linha cresce junto (a altura depende da largura real)
	fit_height(b, h, base, 16.0)
	return b

## Bolinha do controle deslizante (gerada uma vez): branca com aro vermelho e sombra.
static var _grab: Texture2D
static var _grab_hi: Texture2D
static func grabber(hi: bool = false) -> Texture2D:
	if _grab == null:
		_grab = _make_grab(RED, 1.0)
		_grab_hi = _make_grab(GOLD, 1.12)
	return _grab_hi if hi else _grab

static func _make_grab(ring: Color, k: float) -> Texture2D:
	var n := 44
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var col := Color(0, 0, 0, 0)
			var r_out := 15.0 * k
			var sh := clampf((r_out + 5.0 - Vector2(x + 0.5, y - 1.5).distance_to(c)) / 5.0, 0.0, 1.0) * 0.35
			col = Color(0, 0, 0, sh)
			if d <= r_out + 0.5:
				var a := clampf(r_out + 0.5 - d, 0.0, 1.0)
				var inner := 10.0 * k
				var base := ring if d > inner else Color.WHITE.lerp(Color(0.92, 0.88, 0.9), (d / inner))
				col = col.blend(Color(base, a))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
