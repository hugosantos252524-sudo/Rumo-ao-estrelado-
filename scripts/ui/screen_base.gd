class_name Screen
extends Control
## Base de todas as telas: conteúdo em ScrollContainer (arrastar com o dedo), reconstruído em refresh().

var main: Node
var scroll: ScrollContainer
var box: VBoxContainer
var use_scroll := true
## Entrada em cascata das seções na primeira montagem (telas com entrada própria desligam).
var cascade_in := true
# rolagem por toque própria (funciona sobre botões e cards) com inércia
var _touch := false
var _drag := false
var _touch_start := Vector2.ZERO
var _vel := 0.0
var _last_us := 0
const DEADZONE := 14.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	box = UI.vbox(16)
	if use_scroll:
		scroll = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.scroll_deadzone = 100000   # a rolagem nativa só começa fora dos botões: usamos a nossa
		scroll.follow_focus = false
		margin.add_child(scroll)
		scroll.add_child(box)
	else:
		margin.add_child(box)
	UI.intro_anim = true
	build()
	UI.intro_anim = false
	if cascade_in: Motion.cascade(box)

func S() -> Dictionary: return GameManager.s

## Arrastar em qualquer ponto rola a tela. Se o gesto virar rolagem, o botão sob o dedo é cancelado
## (não dispara ao soltar). Ao soltar, a tela continua com inércia.
func _input(ev: InputEvent) -> void:
	if scroll == null or not is_visible_in_tree() or main == null: return
	if main.get("modal_open") or main.get("current") != self: return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if scroll.get_global_rect().has_point(ev.position):
				_touch = true
				_drag = false
				_touch_start = ev.position
				_vel = 0.0
				set_process(false)
		else:
			if _drag:
				_fling()
			_touch = false
			_drag = false
	elif ev is InputEventScreenDrag and _touch:
		var tot: Vector2 = ev.position - _touch_start
		if not _drag and absf(tot.y) > DEADZONE and absf(tot.y) > absf(tot.x) * 1.2:
			_drag = true
			_cancel_press()
		if _drag:
			scroll.scroll_vertical -= int(round(ev.relative.y))
			var now := Time.get_ticks_usec()
			var dt := maxf(0.001, (now - _last_us) / 1000000.0)
			_last_us = now
			_vel = lerpf(_vel, -ev.relative.y / dt, 0.35)

## Cancela o "pressionar" do botão que estava sob o dedo quando o gesto virou rolagem.
func _cancel_press() -> void:
	var c: Control = get_viewport().gui_get_hovered_control()
	while c and not (c is BaseButton):
		c = c.get_parent() as Control
	if c and not (c as BaseButton).disabled:
		var b := c as BaseButton
		b.disabled = true    # zera o estado de "pressionado" do Godot
		b.disabled = false
		b.scale = Vector2.ONE

func _fling() -> void:
	_vel = clampf(_vel, -6000.0, 6000.0)
	if absf(_vel) > 120.0:
		set_process(true)

func _process(delta: float) -> void:
	if scroll == null or _touch:
		set_process(false)
		return
	var before := scroll.scroll_vertical
	scroll.scroll_vertical += int(round(_vel * delta))
	_vel *= pow(0.04, delta)   # desaceleração suave
	if absf(_vel) < 40.0 or scroll.scroll_vertical == before:
		set_process(false)

## Sobrescrever: monta o conteúdo em `box`.
func build() -> void:
	pass

func refresh() -> void:
	var y := scroll.scroll_vertical if scroll else 0
	_lazy_gen += 1
	UI.clear(box)
	build()
	if scroll:
		await get_tree().process_frame
		# v23.0: se a tela tem lista montada aos poucos, espera ela terminar para voltar à mesma altura
		var g := _lazy_gen
		var guard := 0
		while _lazy_left > 0 and g == _lazy_gen and guard < 120 and is_inside_tree():
			await get_tree().process_frame
			guard += 1
		if is_instance_valid(scroll): scroll.scroll_vertical = y

## v23.0 (Fase 06, travamentos): lista longa montada aos poucos. As primeiras `now` entradas saem
## na hora (o que aparece na tela); o resto entra `per_frame` por quadro, na ordem, dentro de
## `holder` (padrão: um VBox novo no ponto atual da tela). Abrir a loja ou as conquistas não trava
## mais o quadro inteiro. Um refresh() no meio cancela a montagem antiga.
var _lazy_gen := 0
var _lazy_left := 0
func lazy_list(items: Array, make: Callable, holder: Container = null, now := 8, per_frame := 6) -> Container:
	if holder == null:
		holder = UI.vbox(box.get_theme_constant("separation"))
		box.add_child(holder)
	for i in mini(now, items.size()):
		var c: Variant = make.call(items[i])
		if c is Node: holder.add_child(c)
	if items.size() > now: _lazy_fill(items, make, holder, now, per_frame, _lazy_gen)
	return holder

func _lazy_fill(items: Array, make: Callable, holder: Container, from: int, per_frame: int, gen: int) -> void:
	var i := from
	_lazy_left += 1
	while i < items.size():
		await get_tree().process_frame
		if gen != _lazy_gen or not is_instance_valid(holder) or not is_inside_tree(): break
		for k in per_frame:
			if i >= items.size(): break
			var c: Variant = make.call(items[i])
			if c is Node: holder.add_child(c)
			i += 1
	_lazy_left = maxi(0, _lazy_left - 1)

## Cabeçalho de tela (v16.4): barra de destaque vertical + título + subtítulo + linha em degradê.
func header(t: String, sub: String = "", col: Color = UI.RED) -> void:
	var h := UI.hbox(14)
	var bar := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, col.lightened(0.25))
	g.set_color(1, Color(col.darkened(0.5), 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 32
	bar.texture = gt
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.stretch_mode = TextureRect.STRETCH_SCALE
	bar.custom_minimum_size = Vector2(8, 0)
	h.add_child(bar)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl := UI.disp(t.to_upper(), 54, UI.WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tl)
	if sub != "": v.add_child(UI.label(sub, UI.FS - 4, UI.MUTED))
	h.add_child(v)
	box.add_child(h)
	var line := UI.strip("", col)
	line.get_child(0).visible = false   # só a linha em degradê
	box.add_child(line)
	if not Motion.reduced(): FX.slide_in(h, 0.02)

## Cabeçalho ilustrado: arte de fundo esmaecida, gradiente e título grande por cima.
func hero_header(bg: String, title: String, sub: String = "") -> void:
	var f := Control.new()
	f.custom_minimum_size = Vector2(0, 210)
	f.clip_contents = true
	var img := UI.tex(Assets.bg(bg), Vector2.ZERO, true)
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.modulate = Color(0.75, 0.65, 0.7)
	f.add_child(img)
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.02, 0.03, 0.0))
	g.set_color(1, Color(0.04, 0.02, 0.03, 0.95))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var shade := TextureRect.new()
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	f.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.offset_left = 18
	v.offset_bottom = -10
	# título grande que encolhe sozinho se não couber na largura (ex.: DEPARTAMENTO MÉDICO)
	var tsz := 62
	while tsz > 38 and UI.display().get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, tsz).x > 590:
		tsz -= 2
	v.add_child(UI.disp(title.to_upper(), tsz, Color.WHITE))
	if sub != "": v.add_child(UI.label(sub, UI.FS - 4, UI.GOLD, true))
	f.add_child(v)
	box.add_child(f)
	UI.when_ready(img, func():
		img.pivot_offset = img.size / 2
		img.scale = Vector2(1.12, 1.12)
		img.create_tween().tween_property(img, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))

func back_button(to: String) -> void:
	if main == null or not main.can_access_career_module(): to = "menu"
	# v22.5 (HUB 2.0): dentro da carreira o VOLTAR fica na barra de contexto, em cima (um só);
	# a tela só informa o destino dela para quando não houver origem registrada
	set_meta("back_to", to)
	if to != "menu" and ImmersiveMode.enabled(): return
	var b := UI.button("VOLTAR", func(): main.go(to), "ghost", 80)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 196
	b.add_theme_font_size_override("font_size", UI.FS + 3)
	# pílula de vidro com a seta "<" à esquerda do texto
	var st := UI.sb(Color("#1a0c11"), Color("#5a1620"), 2, 40, 18)
	st.content_margin_left = 46
	b.add_theme_stylebox_override("normal", GlassBox.make(st))
	var hv := UI.sb(Color("#24101a"), UI.RED, 2, 40, 18)
	hv.content_margin_left = 46
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	var ch := UI.Chev.new(UI.RED.lightened(0.2), true)
	ch.position = Vector2(16, 27)
	b.add_child(ch)
	box.add_child(b)
