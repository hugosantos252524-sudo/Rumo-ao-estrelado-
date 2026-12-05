class_name Charts
extends RefCounted
## Gráficos desenhados em código: radar de atributos e linha de evolução.

static func radar(values: Dictionary, maxv: float = 99.0, col: Color = UI.RED) -> Control:
	var c := RadarChart.new()
	c.values = values
	c.maxv = maxv
	c.col = col
	return c

static func bars(labels: Array, a: Array, b: Array, ca: Color = UI.RED, cb: Color = UI.GOLD) -> Control:
	var c := BarChart.new()
	c.labels = labels
	c.a = a
	c.b = b
	c.ca = ca
	c.cb = cb
	return c

static func line(points: Array, col: Color = UI.GOLD, lo: float = 40, hi: float = 99) -> Control:
	var c := LineChart.new()
	c.points = points
	c.col = col
	c.lo = lo
	c.hi = hi
	return c


class RadarChart extends Control:
	var values: Dictionary = {}
	var maxv := 99.0
	var col := UI.RED
	var k := 0.0   # 0..1 animação de crescimento

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 420)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween()
		tw.tween_method(func(v: float):
			k = v
			queue_redraw(), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var keys := values.keys()
		var n := keys.size()
		if n < 3: return
		var c := size / 2 + Vector2(0, 6)
		var r := minf(size.x, size.y) / 2 - 56
		for ring in [0.25, 0.5, 0.75, 1.0]:
			var pts := PackedVector2Array()
			for i in n + 1:
				var a := -PI / 2 + TAU * float(i % n) / n
				pts.append(c + Vector2(cos(a), sin(a)) * r * ring)
			draw_polyline(pts, Color(1, 1, 1, 0.12 if ring < 1.0 else 0.3), 2)
		for i in n:
			var a := -PI / 2 + TAU * float(i) / n
			draw_line(c, c + Vector2(cos(a), sin(a)) * r, Color(1, 1, 1, 0.1), 1)
		var poly := PackedVector2Array()
		for i in n:
			var a := -PI / 2 + TAU * float(i) / n
			var v := clampf(float(values[keys[i]]) / maxv, 0, 1) * k
			poly.append(c + Vector2(cos(a), sin(a)) * r * v)
		draw_colored_polygon(poly, Color(col, 0.35))
		var closed := poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, col, 4, true)
		for p in poly:
			draw_circle(p, 6, Color.WHITE)
			draw_circle(p, 4, col)
		var f := UI.display()
		for i in n:
			var a := -PI / 2 + TAU * float(i) / n
			var lp := c + Vector2(cos(a), sin(a)) * (r + 34)
			var t := "%s %d" % [Data.attr_short(keys[i]), int(values[keys[i]])]
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			draw_string(f, lp - Vector2(w / 2, -10), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UI.WHITE)


class LineChart extends Control:
	var points: Array = []
	var col := UI.GOLD
	var lo := 40.0
	var hi := 99.0
	var k := 0.0
	var money := false   # eixo e valor em euros (1,2M / 350k)

	func _f(v: float) -> String:
		if not money: return str(int(round(v)))
		var a := absf(v)
		var t := ("%.1fM" % (a / 1e6)) if a >= 1e6 else (("%dk" % int(a / 1000)) if a >= 1000 else str(int(a)))
		return ("-" if v < 0 else "") + t

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 220)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween()
		tw.tween_method(func(v: float):
			k = v
			queue_redraw(), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var m := Vector2(52, 18)
		var w := size.x - m.x - 16
		var h := size.y - m.y * 2
		var f := UI.body()
		for i in 5:
			var y := m.y + h * i / 4.0
			draw_line(Vector2(m.x, y), Vector2(m.x + w, y), Color(1, 1, 1, 0.08), 1)
			draw_string(f, Vector2(4, y + 7), _f(hi - (hi - lo) * i / 4.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.MUTED)
		if points.size() < 2:
			draw_string(f, Vector2(m.x + 10, size.y / 2), "A evolução aparece depois de algumas semanas.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.MUTED)
			return
		var pts := PackedVector2Array()
		var shown := maxi(2, int(ceil(points.size() * k)))
		for i in shown:
			var x := m.x + w * float(i) / (points.size() - 1)
			var y := m.y + h * (1.0 - clampf((float(points[i]) - lo) / (hi - lo), 0, 1))
			pts.append(Vector2(x, y))
		var fill := pts.duplicate()
		fill.append(Vector2(pts[-1].x, m.y + h))
		fill.append(Vector2(pts[0].x, m.y + h))
		draw_colored_polygon(fill, Color(col, 0.15))
		draw_polyline(pts, col, 4, true)
		draw_circle(pts[-1], 7, Color.WHITE)
		draw_circle(pts[-1], 5, col)
		var lt := _f(float(points[shown - 1]))
		var lw := UI.display().get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(UI.display(), Vector2(minf(pts[-1].x - 20, size.x - lw - 4), pts[-1].y - 14), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.WHITE)


class BarChart extends Control:
	var labels: Array = []
	var a: Array = []
	var b: Array = []
	var ca := UI.RED
	var cb := UI.GOLD
	var k := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 240)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween()
		tw.tween_method(func(v: float):
			k = v
			queue_redraw(), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var n := labels.size()
		if n == 0: return
		var mx := 1.0
		for v in a + b: mx = maxf(mx, float(v))
		var top := 34.0
		var h := size.y - top - 30
		var slot := size.x / n
		var bw := minf(28.0, slot * 0.32)
		var f := UI.body()
		var fd := UI.display()
		for i in n:
			var x := slot * i + slot / 2
			var ha := h * float(a[i]) / mx * k
			var hb := h * float(b[i]) / mx * k
			draw_rect(Rect2(x - bw - 2, top + h - ha, bw, ha), ca)
			draw_rect(Rect2(x + 2, top + h - hb, bw, hb), cb)
			draw_string(fd, Vector2(x - bw - 2, top + h - ha - 6), str(a[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
			draw_string(fd, Vector2(x + 2, top + h - hb - 6), str(b[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
			var t: String = labels[i]
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(f, Vector2(x - w / 2, size.y - 8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.MUTED)
		draw_rect(Rect2(8, 4, 14, 14), ca)
		draw_string(f, Vector2(28, 17), "Gols", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.WHITE)
		draw_rect(Rect2(90, 4, 14, 14), cb)
		draw_string(f, Vector2(110, 17), "Assistências", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.WHITE)
