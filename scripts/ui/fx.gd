class_name FX
extends RefCounted
## Efeitos visuais animados (Tween + CPUParticles2D, leves para celular intermediário).

const FAIXA_SCALE := 3.0
const CONFETTI := [Color("#e0283c"), Color("#fff4f5"), Color("#f5c542"), Color("#ff5a6c")]

## "Soco" de escala: chama atenção para um elemento.
static func punch(n: Control, amount: float = 1.18, t: float = 0.32) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree(): return
	n.pivot_offset = n.size / 2
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2(amount, amount), t * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, t * 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Entrada com escala + opacidade (para cards, chips e resultados).
static func pop_in(n: Control, delay: float = 0.0, from: float = 0.6) -> void:
	n.modulate.a = 0.0
	n.scale = Vector2(from, from)
	var go := func():
		if not is_instance_valid(n) or not n.is_inside_tree(): return
		n.pivot_offset = n.size / 2
		var tw := n.create_tween().set_parallel(true)
		tw.tween_property(n, "modulate:a", 1.0, 0.18).set_delay(delay)
		tw.tween_property(n, "scale", Vector2.ONE, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if n.is_inside_tree(): go.call()
	else: n.ready.connect(go, CONNECT_ONE_SHOT)
	_failsafe(n, delay + 0.8)

## Entrada em sequência para itens de lista. Só mexe em opacidade e escala:
## animar `position` dentro de Containers briga com o layout (os itens saíam do card).
static func slide_in(n: Control, delay: float = 0.0, _dist: float = 40.0) -> void:
	n.modulate.a = 0.0
	var wr: WeakRef = weakref(n)   # roda adiado: a tela pode ter sido trocada (Godot 4.6+ avisa de captura liberada)
	var go := func():
		var n2: Control = wr.get_ref()
		if n2 == null or not n2.is_inside_tree(): return
		_slide_go(n2, delay)
	if n.is_inside_tree(): go.call_deferred()
	else: n.ready.connect(func(): go.call_deferred(), CONNECT_ONE_SHOT)
	_failsafe(n, delay + 0.8)

static func _slide_go(n: Control, delay: float) -> void:
	n.pivot_offset = Vector2(n.size.x / 2, n.size.y)
	n.scale = Vector2(0.97, 0.85)
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(n, "modulate:a", 1.0, 0.22).set_delay(delay)
	tw.tween_property(n, "scale", Vector2.ONE, 0.3).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Garantia: se algo impedir a animação, o elemento nunca fica invisível nem encolhido.
static func _failsafe(n: Control, t: float) -> void:
	var wr: WeakRef = weakref(n)   # referência fraca: o nó pode ser liberado antes do timer
	var arm := func():
		var node: Control = wr.get_ref()
		if node == null or not node.is_inside_tree(): return
		node.get_tree().create_timer(t).timeout.connect(func():
			var x: Control = wr.get_ref()
			if x:
				x.modulate.a = 1.0
				x.scale = Vector2.ONE)
	if n.is_inside_tree(): arm.call()
	else: n.ready.connect(arm, CONNECT_ONE_SHOT)

## Tremor de tela/elemento (gol, gol sofrido, cartão).
static func shake(n: Control, strength: float = 14.0, t: float = 0.4) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or Motion.reduced(): return
	# uma tela inteira descansa sempre em (0, 0): se o tremor começar no meio da transição
	# deslizante, guardar a posição "de agora" deixaria a tela torta depois do tremor
	var base := Vector2.ZERO if n is Screen else n.position
	var tw := n.create_tween()
	var steps := 8
	for i in steps:
		var k := 1.0 - float(i) / steps
		tw.tween_property(n, "position", base + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k, t / steps)
	tw.tween_property(n, "position", base, 0.05)

## Texto que sobe e some (+1 GOL, +40 XP, -15 energia).
static func float_text(host: Control, text: String, pos: Vector2, col: Color = UI.GOLD, size: int = 34) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var l := UI.label(text, size, col, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(l)
	l.reset_size()
	l.position = pos - l.size / 2
	l.pivot_offset = l.size / 2
	l.scale = Vector2(0.4, 0.4)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 110, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.75)
	tw.chain().tween_callback(l.queue_free)

## Explosão de confete (CPUParticles2D one-shot, removida sozinha).
static func confetti(host: Control, pos: Vector2, amount: int = 60, colors: Array = CONFETTI) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	for c in colors:
		var p := CPUParticles2D.new()
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = maxi(4, amount / colors.size() / (2 if Motion.reduced() else 1))
		p.texture = Assets.tex("res://assets/fx/p/confetti.webp")
		p.lifetime = 1.8
		p.position = pos
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 20
		p.direction = Vector2(0, -1)
		p.spread = 75
		p.initial_velocity_min = 380
		p.initial_velocity_max = 760
		p.gravity = Vector2(0, 900)
		p.angular_velocity_min = -540
		p.angular_velocity_max = 540
		p.angle_min = 0
		p.angle_max = 360
		p.scale_amount_min = 0.55
		p.scale_amount_max = 1.0
		p.damping_min = 40
		p.damping_max = 90
		p.color = c
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.set_offset(1, 1.0)
		g.add_point(0.75, Color(1, 1, 1, 1))
		p.color_ramp = g
		host.add_child(p)
		p.emitting = true
		p.finished.connect(p.queue_free)

## Faísca radial curta (decisão certa, conquista).
static func sparkle(host: Control, pos: Vector2, col: Color = UI.GOLD) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 22
	p.lifetime = 0.7
	p.position = pos
	p.spread = 180
	p.initial_velocity_min = 220
	p.initial_velocity_max = 420
	p.gravity = Vector2.ZERO
	p.damping_min = 300
	p.damping_max = 400
	p.texture = Assets.tex("res://assets/fx/p/star.webp")
	p.scale_amount_min = 0.14
	p.scale_amount_max = 0.32
	p.angle_min = 0
	p.angle_max = 90
	p.color = col
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = am
	host.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

## Faixa grande no centro: GOOOL!, VITÓRIA, NÍVEL 5, CONQUISTA...
static func banner(host: Control, text: String, col: Color = UI.RED, sub: String = "", hold: float = 0.9, face: Texture2D = null) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	# raios de luz girando atrás da faixa
	Motion.rays(layer, Vector2(host.size.x / 2, host.size.y * 0.42), host.size.x * 1.35, col.lightened(0.35), hold + 0.75, 0.42, 14.0)
	var stripe := ColorRect.new()
	stripe.color = Color(col.darkened(0.55), 0.92)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vh := host.size.y
	stripe.size = Vector2(host.size.x + 200, 230 if sub != "" else 190)
	stripe.position = Vector2(-100, vh * 0.42 - stripe.size.y / 2)
	stripe.rotation = deg_to_rad(-4)
	stripe.pivot_offset = stripe.size / 2
	layer.add_child(stripe)
	var edge := ColorRect.new()
	edge.color = col
	edge.size = Vector2(stripe.size.x, 8)
	stripe.add_child(edge)
	var edge2 := edge.duplicate()
	edge2.position.y = stripe.size.y - 8
	stripe.add_child(edge2)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UI.label(text, 86 if text.length() <= 9 else 58, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.add_theme_color_override("font_outline_color", col)
	t.add_theme_constant_override("outline_size", 14)
	v.add_child(t)
	if sub != "":
		v.add_child(UI.label(sub, 30, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
	stripe.add_child(v)
	if face:
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 330
		t.add_theme_font_size_override("font_size", 72)
		var fp := TextureRect.new()
		fp.texture = face
		fp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fp.size = Vector2(170, stripe.size.y + 40)
		fp.position = Vector2(130, -20)
		fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.add_child(fp)
		var ft := fp.create_tween()
		ft.tween_property(fp, "position:x", 150.0, 0.25).from(-60.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Motion.shine_once(stripe, 0.22, 0.0)
	AudioManager.sfx("impact")
	stripe.scale = Vector2(1, 0)
	t.pivot_offset = Vector2(stripe.size.x / 2, 60)
	var tw := layer.create_tween()
	tw.tween_property(stripe, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(t, "scale", Vector2(1.12, 1.12), 0.18).from(Vector2(2.2, 2.2))
	tw.tween_property(t, "scale", Vector2.ONE, 0.2)
	tw.tween_interval(hold)
	tw.tween_property(stripe, "position:x", stripe.position.x + host.size.x * 1.4, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(layer, "modulate:a", 0.0, 0.28)
	tw.tween_callback(layer.queue_free)

## Cartão amarelo/vermelho girando até o centro.
static func card(host: Control, red: bool) -> void:
	# v19.4: o braço do árbitro sobe da beirada segurando o cartão (cantos arredondados, brilho que
	# atravessa, leve balanço) e a tela escurece um pouco em volta; depois ele baixa e some.
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var c := RefCard.new()
	c.red = red
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(c)
	var tw := c.create_tween()
	tw.tween_property(c, "k", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# v27.3: estalo do cartão quando o braço do árbitro termina de subir (no tween do próprio cartão:
	# se o cartão sai da tela antes, o som não toca)
	tw.tween_callback(func(): AudioManager.sfx("card"))
	tw.tween_property(c, "shine", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.25)
	tw.tween_property(c, "k", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(c.queue_free)

class RefCard extends Control:
	var k := 0.0
	var shine := 0.0
	var red := false
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var kk := clampf(k, 0.0, 1.2)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28 * clampf(k, 0.0, 1.0)))
		var t := Time.get_ticks_msec() / 1000.0
		var hand := Vector2(w * 0.66, h * 1.12).lerp(Vector2(w * 0.56, h * 0.5), kk)
		var shoulder := Vector2(w * 1.05, h * 1.25)
		# braço (manga preta, punho amarelo) e mão
		var wrist := hand + Vector2(34, 70)
		draw_line(shoulder, wrist, Color(0, 0, 0, 0.5), 92.0)
		draw_line(shoulder, wrist, Color("#151515"), 80.0)
		draw_line(shoulder.lerp(wrist, 0.55), wrist, Color("#202020"), 70.0)
		draw_line(wrist.lerp(shoulder, 0.12), wrist, Color("#f5c542"), 74.0)
		var skin := Color("#c98a5e")
		draw_line(wrist, hand + Vector2(6, 12), skin, 52.0)
		draw_circle(hand + Vector2(6, 12), 30.0, skin)
		# cartão (girado, balançando)
		var rot := deg_to_rad(-9.0 + sin(t * 3.0) * 2.5)
		var cs := 1.35
		var cc := hand + Vector2(-8, -150)
		draw_set_transform(cc, rot, Vector2(cs, cs))
		var col := Color("#e0283c") if red else Color("#f5c542")
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0.35)
		st.set_corner_radius_all(14)
		draw_style_box(st, Rect2(Vector2(-70, -100) + Vector2(8, 10), Vector2(140, 200)))
		st.bg_color = col
		st.anti_aliasing = true
		draw_style_box(st, Rect2(Vector2(-70, -100), Vector2(140, 200)))
		var st2 := StyleBoxFlat.new()
		st2.bg_color = Color(1, 1, 1, 0.16)
		st2.corner_radius_top_left = 14
		st2.corner_radius_top_right = 14
		draw_style_box(st2, Rect2(Vector2(-70, -100), Vector2(140, 74)))
		draw_rect(Rect2(Vector2(40, -100), Vector2(30, 200)), Color(0, 0, 0, 0.1))
		# brilho que atravessa o cartão
		if shine > 0.0 and shine < 1.0:
			var sx := lerpf(-110.0, 90.0, shine)
			var x0 := clampf(sx, -66.0, 66.0)
			var x1 := clampf(sx + 34.0, -66.0, 66.0)
			if x1 > x0: draw_rect(Rect2(Vector2(x0, -96), Vector2(x1 - x0, 192)), Color(1, 1, 1, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# dedos por cima da borda de baixo do cartão
		var base := cc + Vector2(0, 96 * cs).rotated(rot)
		for i in 4:
			draw_circle(base + Vector2(-34 + i * 20, 4).rotated(rot) * cs, 13.0 * cs, skin.darkened(0.05 * i))
		draw_circle(base + Vector2(30, -20).rotated(rot) * cs, 12.0 * cs, skin.lightened(0.05))

## Lampejo de cor sobre a tela.
static func flash(host: Control, col: Color, alpha: float = 0.3, t: float = 0.45) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var r := ColorRect.new()
	r.color = Color(col, alpha * (0.4 if Motion.reduced() else 1.0))   # lampejo suave no modo reduzido
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, t)
	tw.tween_callback(r.queue_free)

## Contador animado (nota da partida, dinheiro).
static func count(l: Label, from: float, to: float, fmt: String = "%d", t: float = 0.8) -> void:
	var go := func():
		if not is_instance_valid(l): return
		var tw := l.create_tween()
		tw.tween_method(func(x): l.text = fmt % x, from, to, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	l.text = fmt % from
	if l.is_inside_tree(): go.call()
	else: l.ready.connect(go, CONNECT_ONE_SHOT)

# ---------- polimento ----------
## Onda (ripple) a partir do ponto tocado, recortada pelo botão.
class Ripple extends Control:
	var r := 0.0
	var a := 0.35
	var center := Vector2.ZERO
	func _draw() -> void:
		draw_circle(center, r, Color(1, 1, 1, a))

static func ripple(b: Control, at: Vector2) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree(): return
	b.clip_contents = true
	var rp := Ripple.new()
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.set_anchors_preset(Control.PRESET_FULL_RECT)
	rp.center = at
	b.add_child(rp)
	var maxr := b.size.length()
	var tw := rp.create_tween().set_parallel(true)
	tw.tween_method(func(v: float):
		rp.r = v
		rp.queue_redraw(), 10.0, maxr, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float):
		rp.a = v
		rp.queue_redraw(), 0.3, 0.0, 0.45)
	tw.chain().tween_callback(rp.queue_free)

## Raios de luz girando (fundo de celebração).
class Rays extends Control:
	var ang := 0.0
	var col := Color(1, 0.85, 0.3)
	func _draw() -> void:
		var c := size / 2
		var R := size.length()
		for i in 16:
			var a0 := ang + TAU * i / 16.0
			var pts := PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * R, c + Vector2(cos(a0 + 0.12), sin(a0 + 0.12)) * R])
			draw_colored_polygon(pts, Color(col, 0.13))

## v26.1: herói da tela de EVOLUÇÃO (abaixo do cartão, y 0,77–0,93). Termina de braços cruzados,
## para não ficar igual à subida de nível (que repete "comemorar"). Sem carreira, sem a folha de
## animação ou com movimento reduzido, a tela segue só com o cartão.
static func _evo_hero(layer: Control, vp: Vector2, gs: Dictionary) -> HeroAnim:
	if not HeroAnim.available() or Motion.reduced() or gs.is_empty():
		return null
	var cols: Array = Data.team_colors(String(gs.get("club", "")))
	var me := HeroAnim.make(String(gs.get("hero", "M01")), cols if cols.size() >= 2 else [], "frente", vp.y * 0.16 / 115.0)
	me.name = "EvoHero"
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.mouse_filter = Control.MOUSE_FILTER_IGNORE
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.set_number(HeroAnim.hero_wears_ten())
	me.foot = Vector2(vp.x * 0.5, vp.y * 0.93)
	layer.add_child(me)
	return me

## Subida de nível: raios girando + rosto comemorando + número grande. Toque para fechar.
static func level_up(host: Control, face: Texture2D, lvl: int) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var rays := Rays.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rays)
	Motion.rays(layer, Vector2(host.size.x / 2, host.size.y * 0.4), host.size.x * 1.6, UI.GOLD, -1.0, 0.5, 16.0)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(v)
	var fp := UI.portrait(face, 230, UI.GOLD)
	fp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(fp)
	v.add_child(UI.disp("NÍVEL %d" % lvl, 110, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Color("#7a4c00")))
	v.add_child(UI.label("+3 pontos de atributo  ·  +1 ponto de talento", 26, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	# v19.9: o herói em pixel art comemora (braços para cima, repetindo) embaixo do nível
	if HeroAnim.available() and not Motion.reduced() and GameManager.s is Dictionary and not (GameManager.s as Dictionary).is_empty():
		var gs: Dictionary = GameManager.s
		var cols: Array = Data.team_colors(String(gs.get("club", "")))
		var me := HeroAnim.make(String(gs.get("hero", "M01")), cols if cols.size() >= 2 else [], "comemorar", 1.6)
		me.name = "LevelHero"
		me.custom_minimum_size = Vector2(200, 190)
		me.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		me.set_number(HeroAnim.hero_wears_ten())
		me.finished.connect(func(_a):
			if is_instance_valid(me):
				await me.get_tree().create_timer(0.35).timeout
				if is_instance_valid(me): me.play("comemorar"))
		v.add_child(me)
	v.add_child(UI.label("toque para continuar", 18, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	layer.modulate.a = 0
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, 0.2)
	var spin := rays.create_tween().set_loops()
	spin.tween_method(func(x: float):
		rays.ang = x
		rays.queue_redraw(), 0.0, TAU / 16.0, 1.2)
	UI.when_ready(fp, func():
		fp.pivot_offset = fp.size / 2
		fp.scale = Vector2(0.3, 0.3)
		var t2 := fp.create_tween()
		t2.tween_property(fp, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		var fc := fp.global_position - layer.global_position + fp.size / 2
		Motion.ring(layer, fc, UI.GOLD, 560, 0.6)
		Motion.flare(layer, fc + Vector2(80, -70), Color.WHITE, 300, 0.6)
		Motion.burst(layer, fc, UI.GOLD, 22)
		confetti(host, Vector2(host.size.x / 2, host.size.y * 0.35), 90, [UI.GOLD, Color.WHITE, UI.RED]))
	var wl: WeakRef = weakref(layer)   # o timer pode disparar depois do toque ter fechado a camada
	var close := func():
		var ly: Control = wl.get_ref()
		if ly == null or ly.is_queued_for_deletion(): return
		var t3 := ly.create_tween()
		t3.tween_property(ly, "modulate:a", 0.0, 0.2)
		t3.tween_callback(ly.queue_free)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed: close.call())
	host.get_tree().create_timer(3.5).timeout.connect(func(): close.call())

## Conquista: medalha deslizando do topo com brilho.
static func achievement(host: Control, name: String, hold: float = 2.0) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var p := PanelContainer.new()
	var st := UI.sb(Color("#1a1206"), UI.GOLD, 3, 18, 14)
	UI.glow(st, UI.GOLD, 14, 0.4)
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var badge := "res://assets/lib/icones/selo_taca.webp"
	for a in Data.achievements:
		if String(a.n).to_upper() == name.to_upper() and a.has("badge"): badge = a.badge
	var ic := UI.tex(Assets.tex(badge), Vector2(96, 96))
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = 520
	var cl := UI.label("CONQUISTA DESBLOQUEADA", 18, UI.GOLD, true)
	cl.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(cl)
	var nl := UI.disp(name.to_upper(), 40, Color.WHITE)
	nl.clip_text = true
	nl.custom_minimum_size.x = 500
	v.add_child(nl)
	h.add_child(v)
	p.add_child(h)
	host.add_child(p)
	p.custom_minimum_size = Vector2(660, 0)
	p.size = Vector2(660, 0)
	p.reset_size()
	p.position = Vector2((host.size.x - 660) / 2, -160)
	var tw := p.create_tween()
	tw.tween_property(p, "position:y", 130.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		punch(ic, 1.35)
		sparkle(host, p.position + Vector2(60, 50), UI.GOLD)
		AudioManager.sfx("fanfare")
		Motion.burst(host, p.position + Vector2(60, 50), UI.GOLD, 14)
		Motion.ring(host, p.position + Vector2(60, 50), UI.GOLD, 220, 0.5)
		var sh := TextureRect.new()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.5))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))   # v20.9: add_point reordena os pontos
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 32
		gt.height = 2
		sh.texture = gt
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_SCALE
		sh.size = Vector2(90, p.size.y * 2)
		sh.rotation = deg_to_rad(18)
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(sh)
		var t2 := sh.create_tween()
		t2.tween_property(sh, "position", Vector2(p.size.x + 40, -40), 0.7).from(Vector2(-140, -40)))
	tw.tween_interval(hold)
	tw.tween_property(p, "position:y", -200.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)

## Respiração (idle) para artes de personagem.
static func breathe(n: Control, amount: float = 0.015, t: float = 1.6) -> void:
	UI.when_ready(n, func():
		n.pivot_offset = Vector2(n.size.x / 2, n.size.y)
		var tw := n.create_tween().set_loops()
		tw.tween_property(n, "scale", Vector2(1.0 - amount * 0.4, 1.0 + amount), t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(n, "scale", Vector2.ONE, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))


# ---------- torcida no estádio (fundo do placar) ----------
class Crowd extends Control:
	var dots: Array = []
	var t := 0.0
	var excite := 0.0
	var flashes: Array = []
	var cols := [Color("#c4182c"), Color("#0b0709"), Color("#fff4f5"), Color("#e0283c"), Color("#7a0f1e")]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for row in 9:
			for i in 46:
				dots.append([float(i) / 45.0 + rng.randf_range(-0.008, 0.008), float(row) / 8.0, cols[rng.randi() % cols.size()], rng.randf() * TAU])
	func cheer() -> void:
		excite = 1.0
	func _process(delta: float) -> void:
		t += delta
		excite = maxf(0.0, excite - delta * 0.45)
		if randf() < 0.05 + excite * 0.5:
			flashes.append([Vector2(randf(), randf() * 0.55), 1.0])
		for f in flashes: f[1] -= delta * 4.0
		flashes = flashes.filter(func(f): return f[1] > 0)
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color("#100609"))
		var stand_h := h * 0.62
		for d in dots:
			var y: float = 8 + d[1] * stand_h
			var jump: float = sin(t * 9.0 + d[3]) * (1.0 + excite * 7.0) - excite * 4.0
			var c: Color = d[2]
			draw_circle(Vector2(d[0] * w, y + jump), 3.4, Color(c, 0.5 + 0.35 * (1.0 - d[1])))
		for f in flashes:
			var p: Vector2 = f[0]
			draw_circle(Vector2(p.x * w, 8 + p.y * stand_h), 3.0 + f[1] * 3.0, Color(1, 1, 1, f[1]))
		# refletores
		for x in [0.12, 0.88]:
			draw_circle(Vector2(w * x, 6), 10, Color(1, 0.95, 0.8, 0.9))
			draw_circle(Vector2(w * x, 6), 34, Color(1, 0.95, 0.8, 0.12))
		# escurece por baixo para o placar ficar legível
		var steps := 12
		for i in steps:
			var a := float(i) / steps
			draw_rect(Rect2(0, h * 0.35 + h * 0.65 * a, w, h * 0.65 / steps + 1), Color(0.05, 0.02, 0.03, 0.25 + a * 0.6))

# ---------- revelação do card (subiu de categoria) ----------
static func card_reveal(host: Control, s: Dictionary) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var rays := Rays.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rays)
	var spin := rays.create_tween().set_loops()
	spin.tween_method(func(x: float):
		rays.ang = x
		rays.queue_redraw(), 0.0, TAU / 16.0, 1.4)
	Motion.rays(layer, Vector2(host.size.x / 2, host.size.y / 2 + 40), host.size.x * 1.7, UI.GOLD, -1.0, 0.55, 18.0)
	var card := PlayerCard.new(s)
	layer.add_child(card)
	var tier := PlayerCard.tier_of(PlayerLogic.base_ovr(s))
	var title := UI.disp("CARD EVOLUIU: " + String(PlayerCard.TIER_NAME[tier]), 54, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Color("#7a4c00"))
	title.position = Vector2(host.size.x / 2 - 340, 140)
	title.size = Vector2(680, 70)
	title.add_theme_font_size_override("font_size", 46)
	layer.add_child(title)
	card.position = Vector2(host.size.x / 2 - PlayerCard.W / 2, host.size.y / 2 - PlayerCard.H / 2 + 40)
	card.pivot_offset = Vector2(PlayerCard.W / 2, PlayerCard.H / 2)
	card.scale = Vector2(0.05, 0.05)
	card.rotation = -0.6
	layer.modulate.a = 0
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, 0.2)
	var t2 := card.create_tween()
	t2.tween_property(card, "scale", Vector2(1.1, 1.1), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.parallel().tween_property(card, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(card, "scale", Vector2.ONE, 0.2)
	t2.tween_callback(func():
		var cc := Vector2(host.size.x / 2, host.size.y / 2 + 40)
		Motion.ring(layer, cc, UI.GOLD, 700, 0.6)
		Motion.burst(layer, cc, UI.GOLD, 26)
		AudioManager.sfx("sparkle")
		Motion.foil(card, 0.18, 20.0)
		Motion.shine_once(card, 0.0, 20.0)
		confetti(host, Vector2(host.size.x / 2, host.size.y * 0.4), 110, [UI.GOLD, Color.WHITE, UI.RED]))
	AudioManager.sfx("level")
	var wl: WeakRef = weakref(layer)   # o timer pode disparar depois do toque ter fechado a camada
	var close := func():
		var ly: Control = wl.get_ref()
		if ly == null or ly.is_queued_for_deletion(): return
		var t3 := ly.create_tween()
		t3.tween_property(ly, "modulate:a", 0.0, 0.2)
		t3.tween_callback(ly.queue_free)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed: close.call())
	host.get_tree().create_timer(4.5).timeout.connect(func(): close.call())

# ---------- virada de dia: folha de calendário ----------
static func day_flip(host: Control, s: Dictionary, prev_day: int, new_day: int, label: String, col: Color) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	var page := PanelContainer.new()
	var st := UI.sb(Color("#f4efe6"), col, 4, 18, 0)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 18
	page.add_theme_stylebox_override("panel", st)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.custom_minimum_size = Vector2(300, 330)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", UI.sb(col, Color.TRANSPARENT, 0, 14, 8))
	var top := UI.disp("", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	band.add_child(top)
	v.add_child(band)
	var big := UI.disp("", 150, Color("#1a0d0f"), HORIZONTAL_ALIGNMENT_CENTER)
	big.remove_theme_color_override("font_shadow_color")
	v.add_child(big)
	var lb := UI.disp("", 30, col.darkened(0.2), HORIZONTAL_ALIGNMENT_CENTER)
	lb.remove_theme_color_override("font_shadow_color")
	v.add_child(lb)
	page.add_child(v)
	layer.add_child(page)
	var set_day := func(d: int, lbl: String):
		var dt := CalendarSys.date_dict(s, d)
		top.text = "%s · %s" % [CalendarSys.WEEKDAYS[CalendarSys.weekday(d)], String(CalendarSys.MONTHS[dt.month]).to_upper()]
		big.text = str(dt.day)
		lb.text = lbl
	set_day.call(prev_day, "")
	page.reset_size()
	page.position = Vector2(host.size.x / 2 - page.size.x / 2, host.size.y * 0.3)
	page.pivot_offset = Vector2(page.size.x / 2, 0)
	page.modulate.a = 0
	var tw := page.create_tween()
	tw.tween_property(page, "modulate:a", 1.0, 0.12)
	tw.tween_interval(0.15)
	tw.tween_property(page, "scale:y", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		set_day.call(new_day, label)
		AudioManager.sfx("page"))
	tw.tween_property(page, "scale:y", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(page, "position:y", page.position.y - 80, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(page, "modulate:a", 0.0, 0.3)
	tw.tween_callback(layer.queue_free)

## Faixa de efeito da partida (sprite: GOL!, DESARME!, INTERVALO!...). Entra deslizando com brilho,
## segura e sai. Pequena e rápida: um lance comum não vira uma explosão.
static func faixa(host: Control, name: String, y: float = -1.0, hold: float = 1.0, scale_k: float = 1.0) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var t: Texture2D = Assets.faixa(name)
	if t == null: return
	var r := TextureRect.new()
	r.texture = t
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# v17: as faixas foram ampliadas 3x (super-resolução); o tamanho na tela continua o de antes
	var w := minf(host.size.x * 0.62, t.get_width() / FAIXA_SCALE * 1.35) * scale_k
	r.size = Vector2(w, w * float(t.get_height()) / float(t.get_width()))
	var yy := y if y >= 0 else host.size.y * 0.3
	r.position = Vector2(host.size.x + 20, yy)
	r.pivot_offset = r.size / 2
	host.add_child(r)
	var x0 := (host.size.x - r.size.x) / 2
	var tw := r.create_tween()
	tw.tween_property(r, "position:x", x0 - 14, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "position:x", x0, 0.12)
	tw.parallel().tween_property(r, "scale", Vector2(1.08, 1.08), 0.1)
	tw.tween_property(r, "scale", Vector2.ONE, 0.12)
	tw.tween_interval(hold)
	tw.tween_property(r, "position:x", -r.size.x - 30, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(r, "modulate:a", 0.0, 0.22)
	tw.tween_callback(r.queue_free)

## EVOLUÇÃO! — OVR antigo → novo, atributos que subiram e brilho. Toque para fechar.
static func evolution(host: Control, s: Dictionary, old_ovr: int, new_ovr: int, deltas: Dictionary) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var layer := Control.new()
	layer.name = "Evolucao"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var rays := Rays.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rays)
	Motion.rays(layer, Vector2(host.size.x / 2, host.size.y * 0.42), host.size.x * 1.6, UI.GOLD, -1.0, 0.45, 14.0)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var c := UI.card(UI.GOLD, Color("#16110a"))
	c.custom_minimum_size = Vector2(600, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UI.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UI.disp("EVOLUÇÃO!", 72, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Color("#7a4c00")))
	var h := UI.hbox(16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(UI.portrait(Assets.hero_face(s.hero, "comemorando"), 130, UI.GOLD))
	var nv := UI.vbox(0)
	nv.add_child(UI.disp(String(s.nick).to_upper(), 46, Color.WHITE))
	var ov := UI.disp("%d → %d" % [old_ovr, old_ovr], 76, Color.WHITE)
	nv.add_child(ov)
	nv.add_child(UI.label("+%d OVR" % (new_ovr - old_ovr), UI.FS + 4, UI.GREEN, true))
	h.add_child(nv)
	v.add_child(h)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	var k := 0
	for a in deltas:
		if int(deltas[a]) <= 0: continue
		var l := UI.disp("%s +%d" % [Data.attr_short(a), int(deltas[a])], 34, UI.GREEN)
		grid.add_child(l)
		pop_in(l, 0.5 + 0.08 * k)
		k += 1
	if k > 0: v.add_child(grid)
	var bar := UI.bar(0, 100, UI.GOLD, 14)
	v.add_child(bar)
	v.add_child(UI.label("toque para continuar", 16, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	c.add_child(v)
	center.add_child(c)
	# v26.1: o herói em pixel art embaixo do cartão: de frente enquanto o OVR sobe, comemora no fim
	var me := _evo_hero(layer, host.size, s)
	layer.create_tween().tween_callback(func(): AudioManager.sfx("riser")).set_delay(0.25)   # v26.1: som sobe junto com o OVR até o "level"
	layer.modulate.a = 0
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, 0.2)
	tw.tween_method(func(x: float): if is_instance_valid(ov): ov.text = "%d → %d" % [old_ovr, int(round(x))], float(old_ovr), float(new_ovr), 0.7).set_delay(0.25)
	tw.parallel().tween_property(bar, "value", 100.0, 0.9).set_delay(0.25)
	tw.tween_callback(func():
		if is_instance_valid(ov): punch(ov, 1.3)
		confetti(host, Vector2(host.size.x / 2, host.size.y * 0.35), 70)
		if is_instance_valid(me):
			me.play("comemorar")
			me.create_tween().tween_callback(func():
				if is_instance_valid(me): me.play("bracos")).set_delay(HeroAnim.length_of("comemorar"))
		AudioManager.sfx("level"))
	var wl: WeakRef = weakref(layer)   # o timer pode disparar depois do toque ter fechado a camada
	var close := func():
		var ly: Control = wl.get_ref()
		if ly == null or ly.is_queued_for_deletion(): return
		var t3 := ly.create_tween()
		t3.tween_property(ly, "modulate:a", 0.0, 0.2)
		t3.tween_callback(ly.queue_free)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed: close.call())
	host.get_tree().create_timer(4.2).timeout.connect(func(): close.call())
