class_name BallArt
extends RefCounted
## Bola realista (v18.1): sprite 3D renderizado (tools/ball_v181.py) com 24 quadros de rotação +
## camada de luz fixa. `draw()` desenha num CanvasItem: o quadro escolhido pela distância rolada,
## girado na direção do movimento, e a luz por cima SEM girar (o brilho fica sempre no alto-esquerda).

const FRAMES := 24
const SZ := 96.0
static var _sheet: Texture2D
static var _shade: Texture2D

static func _load() -> void:
	if _sheet == null: _sheet = Assets.tex("res://assets/fx/ball_sheet.png")
	if _shade == null: _shade = Assets.tex("res://assets/fx/ball_shade.png")

## c: centro · r: raio em px · roll: quanto já rolou (em raios) · dir: ângulo do movimento na tela.
static func draw(ci: CanvasItem, c: Vector2, r: float, roll: float, dir: float) -> void:
	_load()
	if _sheet == null:
		ci.draw_circle(c, r, Color.WHITE)
		return
	var idx := int(fposmod(roll / TAU * FRAMES, FRAMES))
	var src := Rect2(idx * SZ, 0, SZ, SZ)
	# o quadro "rola para cima": gira para alinhar com a direção do movimento
	ci.draw_set_transform(c, dir + PI / 2.0, Vector2.ONE)
	ci.draw_texture_rect_region(_sheet, Rect2(-r, -r, r * 2.0, r * 2.0), src)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _shade: ci.draw_texture_rect(_shade, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)

## Sombra no gramado: encolhe, clareia e se afasta (luz do alto-esquerda) quando a bola sobe.
static func shadow(ci: CanvasItem, ground: Vector2, r: float, height_px: float) -> void:
	var hk := clampf(height_px / 90.0, 0.0, 0.8)
	var off := Vector2(r * 0.35, r * 0.45) + Vector2(height_px * 0.35, height_px * 0.12)
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(ground + off + Vector2(cos(a) * r * (1.05 - hk * 0.35), sin(a) * r * (0.62 - hk * 0.2)))
	ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.42 * (1.0 - hk * 0.7)))
