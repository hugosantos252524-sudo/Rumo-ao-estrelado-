class_name MenuIcon
extends Control
## v23.2: ícones do menu principal novo, desenhados em vetor (nenhuma imagem de terceiros).
## Desenhados numa grade de 100 x 100 e escalados para o tamanho do controle.

var kind := "seta":
	set(v):
		kind = v
		queue_redraw()
var col := Color.WHITE

func _ready() -> void:
	resized.connect(queue_redraw)

func _k() -> float:
	return minf(size.x, size.y) / 100.0

func _o() -> Vector2:
	var k := _k()
	return (size - Vector2(100, 100) * k) / 2.0

func P(x: float, y: float) -> Vector2:
	return _o() + Vector2(x, y) * _k()

func _poly(pts: Array, c: Color) -> void:
	var arr := PackedVector2Array()
	for p in pts: arr.append(P(p.x, p.y))
	draw_colored_polygon(arr, c)

func _line(pts: Array, c: Color, w: float) -> void:
	var arr := PackedVector2Array()
	for p in pts: arr.append(P(p.x, p.y))
	draw_polyline(arr, c, w * _k(), true)

func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(P(x, y), Vector2(w, h) * _k()), c)

func _circ(x: float, y: float, r: float, c: Color) -> void:
	draw_circle(P(x, y), r * _k(), c)

func _draw() -> void:
	var W := col
	var GOLD := Color("#f5c542")
	match kind:
		"seta":
			_line([Vector2(30, 18), Vector2(66, 50), Vector2(30, 82)], W, 11)
		"seta_esq":
			_line([Vector2(70, 18), Vector2(34, 50), Vector2(70, 82)], Color("#ff4d5e"), 11)
		"play":
			_poly([Vector2(26, 14), Vector2(84, 50), Vector2(26, 86)], W)
		"corredor":
			_circ(62, 14, 10, W)
			_line([Vector2(56, 28), Vector2(44, 56)], W, 13)                       # tronco
			_line([Vector2(54, 32), Vector2(74, 44), Vector2(88, 36)], W, 8)       # braço da frente
			_line([Vector2(52, 32), Vector2(34, 38), Vector2(22, 50)], W, 8)       # braço de trás
			_line([Vector2(44, 56), Vector2(62, 70), Vector2(58, 92)], W, 9)       # perna da frente
			_line([Vector2(44, 56), Vector2(28, 74), Vector2(8, 72)], W, 9)        # perna de trás
		"pasta":
			_poly([Vector2(8, 22), Vector2(38, 22), Vector2(46, 32), Vector2(92, 32), Vector2(92, 82), Vector2(8, 82)], Color(0.82, 0.82, 0.86))
			_poly([Vector2(8, 42), Vector2(92, 42), Vector2(86, 82), Vector2(14, 82)], Color(0.96, 0.96, 0.98))
		"taca":
			_poly([Vector2(24, 12), Vector2(76, 12), Vector2(72, 40), Vector2(60, 56), Vector2(40, 56), Vector2(28, 40)], GOLD)
			_line([Vector2(26, 18), Vector2(10, 20), Vector2(14, 36), Vector2(30, 42)], GOLD, 7)
			_line([Vector2(74, 18), Vector2(90, 20), Vector2(86, 36), Vector2(70, 42)], GOLD, 7)
			_rect(44, 56, 12, 18, GOLD.darkened(0.15))
			_rect(30, 74, 40, 14, GOLD)
			_poly([Vector2(36, 16), Vector2(44, 16), Vector2(40, 44), Vector2(34, 40)], Color(1, 1, 1, 0.35))
		"troca":
			_line([Vector2(14, 34), Vector2(80, 34)], W, 10)
			_poly([Vector2(70, 18), Vector2(92, 34), Vector2(70, 50)], W)
			_line([Vector2(86, 66), Vector2(20, 66)], W, 10)
			_poly([Vector2(30, 50), Vector2(8, 66), Vector2(30, 82)], W)
		"celular":
			draw_rect(Rect2(P(26, 6), Vector2(48, 88) * _k()), W, false, 7 * _k())
			_rect(40, 84, 20, 4, W)
			draw_rect(Rect2(P(34, 32), Vector2(32, 24) * _k()), W)
			_poly([Vector2(40, 56), Vector2(50, 56), Vector2(38, 66)], W)
			for x in [42, 50, 58]: _circ(x, 44, 3, Color("#160a0d"))
			_circ(76, 10, 11, Color("#e0182a"))
		"camisa":
			_poly([Vector2(30, 10), Vector2(42, 10), Vector2(50, 18), Vector2(58, 10), Vector2(70, 10), Vector2(94, 26), Vector2(84, 44),
				Vector2(74, 38), Vector2(74, 92), Vector2(26, 92), Vector2(26, 38), Vector2(16, 44), Vector2(6, 26)], W)
			# "10" em bloco
			_rect(34, 40, 7, 34, Color("#160a0d"))
			draw_rect(Rect2(P(48, 40), Vector2(18, 34) * _k()), Color("#160a0d"), false, 6 * _k())
		"presente":
			_rect(12, 40, 76, 50, W)
			_rect(8, 28, 84, 16, W)
			_rect(44, 28, 12, 62, Color("#c4182c"))
			_line([Vector2(50, 28), Vector2(34, 12), Vector2(26, 22), Vector2(50, 28)], W, 6)
			_line([Vector2(50, 28), Vector2(66, 12), Vector2(74, 22), Vector2(50, 28)], W, 6)
		"carta":
			draw_rect(Rect2(P(6, 20), Vector2(88, 60) * _k()), W)
			_line([Vector2(8, 24), Vector2(50, 56), Vector2(92, 24)], Color("#160a0d"), 7)
		"sino":
			_poly([Vector2(50, 10), Vector2(68, 20), Vector2(74, 44), Vector2(76, 64), Vector2(88, 76), Vector2(12, 76), Vector2(24, 64),
				Vector2(26, 44), Vector2(32, 20)], W)
			_circ(50, 86, 9, W)
		"engrenagem":
			for i in 8:
				var a := TAU * i / 8.0
				var c := Vector2(50, 50) + Vector2(cos(a), sin(a)) * 36
				_circ(c.x, c.y, 11, W)
			_circ(50, 50, 34, W)
			_circ(50, 50, 14, Color("#160a0d"))
