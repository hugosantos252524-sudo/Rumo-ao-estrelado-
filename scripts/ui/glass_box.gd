class_name GlassBox
extends StyleBox
## Painel com acabamento de vidro (v16.2): o StyleBoxFlat de sempre (fundo, borda, cantos, sombra)
## + um brilho que desce do topo e esmaece (degradê por vértice, respeitando os cantos arredondados)
## + um fio de luz na borda de cima. O brilho puxa a cor da borda: cada card ganha a luz do tema.
## Custo: ~50 triângulos por card, desenhados direto no RenderingServer.

const SEG := 7          # pontos por canto arredondado
var flat: StyleBoxFlat
var gloss := 0.11      # intensidade do brilho no topo
var gloss_h := 110.0    # altura máxima do degradê (px)
var tint := Color.WHITE

static func make(f: StyleBoxFlat, strength: float = 0.11) -> GlassBox:
	var g := GlassBox.new()
	g.flat = f
	g.gloss = strength
	g.tint = Color.WHITE.lerp(f.border_color, 0.45) if f.border_color.a > 0 else Color.WHITE
	g.content_margin_left = f.content_margin_left
	g.content_margin_right = f.content_margin_right
	g.content_margin_top = f.content_margin_top
	g.content_margin_bottom = f.content_margin_bottom
	f.changed.connect(g.emit_changed)   # sombra pulsando etc. redesenha o painel
	return g

func _get_draw_rect(rect: Rect2) -> Rect2:
	if flat == null: return rect
	var g := rect.grow(float(flat.shadow_size))
	return g.merge(Rect2(g.position + flat.shadow_offset, g.size))

func _draw(ci: RID, rect: Rect2) -> void:
	if flat == null: return
	flat.draw(ci, rect)
	if gloss <= 0.0 or rect.size.x < 24 or rect.size.y < 24: return
	var bw := float(flat.border_width_left)
	var bt := float(flat.border_width_top)
	var r := maxf(float(flat.corner_radius_top_left) - bw, 0.0)
	var x0 := rect.position.x + bw
	var x1 := rect.end.x - bw
	var y0 := rect.position.y + bt
	var gh := minf(gloss_h, rect.size.y * 0.55)
	var y1 := y0 + gh
	# contorno de cima (com os dois cantos), da esquerda para a direita
	var top: PackedVector2Array = []
	for i in SEG + 1:
		var a := PI + (PI / 2.0) * float(i) / SEG
		top.append(Vector2(x0 + r + cos(a) * r, y0 + r + sin(a) * r))
	for i in SEG + 1:
		var a := PI * 1.5 + (PI / 2.0) * float(i) / SEG
		top.append(Vector2(x1 - r + cos(a) * r, y0 + r + sin(a) * r))
	var pts: PackedVector2Array = []
	var cols: PackedColorArray = []
	var w := maxf(x1 - x0, 1.0)
	for i in top.size() - 1:
		var p0: Vector2 = top[i]
		var p1: Vector2 = top[i + 1]
		if p1.x - p0.x < 0.01: continue
		var b0 := Vector2(p0.x, y1)
		var b1 := Vector2(p1.x, y1)
		var c0 := _col(p0, y0, gh, x0, w)
		var c1 := _col(p1, y0, gh, x0, w)
		var cb0 := _col(b0, y0, gh, x0, w)
		var cb1 := _col(b1, y0, gh, x0, w)
		pts.append_array([p0, p1, b1, p0, b1, b0])
		cols.append_array([c0, c1, cb1, c0, cb1, cb0])
	if pts.size() >= 3:
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), pts, cols)
	# fio de luz na borda de cima (mais forte no meio-esquerda, some nas laterais)
	var line: PackedVector2Array = []
	var lc: PackedColorArray = []
	for p in top:
		var q: Vector2 = p + Vector2(0, 1)
		line.append(q)
		var fx := clampf((q.x - x0) / w, 0.0, 1.0)
		var k := clampf(1.0 - absf(fx - 0.38) * 2.0, 0.0, 1.0)
		lc.append(Color(tint, gloss * 2.4 * k))
	RenderingServer.canvas_item_add_polyline(ci, line, lc, 1.5, true)

func _col(p: Vector2, y0: float, gh: float, x0: float, w: float) -> Color:
	var fy := clampf((p.y - y0) / gh, 0.0, 1.0)
	var fx := clampf((p.x - x0) / w, 0.0, 1.0)
	# mais luz no alto e à esquerda (como um refletor vindo de cima)
	var a := gloss * (1.0 - fy) * (1.0 - fy) * (1.15 - fx * 0.5)
	return Color(tint, a)
