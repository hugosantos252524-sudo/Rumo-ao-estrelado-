class_name HeroStage
extends Control
## Palco do herói (v16.2): a arte de corpo inteiro sob um holofote. Cone de luz vindo de cima
## (degradê aditivo), brilho oval no chão, poeira de luz flutuando no feixe e o corpo
## "respirando". Usado no INÍCIO e na ficha do JOGADOR.

var tex: Texture2D
var accent := UI.RED
var body: TextureRect
var cone: Control

class Cone extends Control:
	var col := Color.WHITE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var top_w := w * 0.16
		var bot_w := w * 0.98
		var cx := w * 0.5
		var pts := PackedVector2Array([Vector2(cx - top_w / 2, 0), Vector2(cx + top_w / 2, 0),
			Vector2(cx + bot_w / 2, h * 0.9), Vector2(cx - bot_w / 2, h * 0.9)])
		var c0 := Color(col, 0.42)
		var c1 := Color(col, 0.0)
		# miolo mais claro: duas camadas (feixe largo + núcleo estreito)
		draw_polygon(pts, PackedColorArray([c0, c0, c1, c1]))
		var core := PackedVector2Array([Vector2(cx - top_w * 0.25, 0), Vector2(cx + top_w * 0.25, 0),
			Vector2(cx + bot_w * 0.22, h * 0.8), Vector2(cx - bot_w * 0.22, h * 0.8)])
		draw_polygon(core, PackedColorArray([Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.3), c1, c1]))
		# brilho oval no chão (anéis concêntricos esmaecendo)
		var floor_y := h * 0.92
		for i in 6:
			var k := 1.0 - float(i) / 6.0
			var rw := w * 0.46 * (0.35 + 0.65 * (1.0 - k))
			_ellipse(Vector2(cx, floor_y), Vector2(rw, rw * 0.2), Color(col, 0.09 * k + 0.02))
		_ellipse(Vector2(cx, floor_y), Vector2(w * 0.2, w * 0.035), Color(0, 0, 0, 0.45))

	func _ellipse(c: Vector2, r: Vector2, cl: Color) -> void:
		var p := PackedVector2Array()
		for i in 28:
			var a := TAU * float(i) / 28.0
			p.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		draw_colored_polygon(p, cl)

func _init(t: Texture2D = null, sz: Vector2 = Vector2(170, 330), col: Color = UI.RED) -> void:
	tex = t
	accent = col
	custom_minimum_size = sz

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cone = Cone.new()
	cone.col = accent.lerp(Color.WHITE, 0.35)
	cone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	cone.material = am
	add_child(cone)
	body = UI.tex(tex, custom_minimum_size)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Motion.sprite_rim(body, accent)
	add_child(body)
	resized.connect(_layout)
	_layout()
	if Motion.reduced(): return
	FX.breathe(body)
	# balanço leve do corpo (peso passando de uma perna para a outra)
	var sw := body.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sw.tween_property(body, "rotation_degrees", 0.7, 2.6)
	sw.tween_property(body, "rotation_degrees", -0.5, 2.6)
	if not Motion.ambient(): return
	var tw := cone.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cone, "modulate:a", 0.65, 2.4)
	tw.tween_property(cone, "modulate:a", 1.0, 2.4)
	_motes()

func _layout() -> void:
	var sz := size if size.x > 0 else custom_minimum_size
	cone.position = Vector2(-sz.x * 0.15, -8)
	cone.size = Vector2(sz.x * 1.3, sz.y + 6)
	cone.queue_redraw()
	body.position = Vector2.ZERO
	body.size = sz
	body.pivot_offset = Vector2(sz.x / 2, sz.y)

## Poeira de luz flutuando dentro do feixe.
func _motes() -> void:
	var sz := custom_minimum_size
	var p := CPUParticles2D.new()
	p.amount = 10
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.position = Vector2(sz.x / 2, sz.y * 0.55)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(sz.x * 0.35, sz.y * 0.4)
	p.direction = Vector2(0, -1)
	p.spread = 40
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 4
	p.initial_velocity_max = 14
	p.texture = Assets.tex("res://assets/fx/p/glow.webp")
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.07
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 0.95, 0.85, 0.7))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))   # v20.9: add_point reordena os pontos
	p.color_ramp = g
	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = am
	add_child(p)
	move_child(p, 1)
