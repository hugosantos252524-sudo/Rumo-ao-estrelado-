class_name HalftimeScene
extends GoalScene
## v21.1: cena do intervalo (~3 s), no estilo das cenas de gol e da vida pessoal. Vestiário ao
## fundo, o técnico entra pela esquerda e desenha a jogada na prancheta: os X (seu time) e os O
## (adversário) aparecem, as setas se traçam e a bola percorre o caminho. Embaixo, a fala do
## técnico muda com o placar (na frente, empatado ou atrás).
## Toque em qualquer lugar pula. Com "animações reduzidas" a cena não roda.

## d: {sc: [seu time, adversário], club, opp, cols}
static func run(host: Control, d: Dictionary) -> void:
	if Motion.reduced() or not is_instance_valid(host): return
	if host.get_node_or_null("HalftimeScene") != null: return
	var sc := HalftimeScene.new()
	sc.name = "HalftimeScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	await sc._show(d)
	if is_instance_valid(sc): sc.queue_free()

## Situação do placar: "frente", "empate" ou "atras".
static func state(sc: Array) -> String:
	var a := int(sc[0]) if sc.size() > 0 else 0
	var b := int(sc[1]) if sc.size() > 1 else 0
	if a > b: return "frente"
	if a < b: return "atras"
	return "empate"

## Fala do técnico e o desenho da prancheta para cada situação.
static func plan(st: String) -> Dictionary:
	match st:
		"frente":
			return {"line": "Estamos na frente. Segura a posse e mata no contra-ataque.", "mood": "feliz",
				"arrows": [[Vector2(0.3, 0.78), Vector2(0.5, 0.6)], [Vector2(0.5, 0.6), Vector2(0.78, 0.3)], [Vector2(0.78, 0.3), Vector2(0.56, 0.12)]]}
		"atras":
			return {"line": "Vamos virar! Pressão lá em cima e todo mundo no ataque.", "mood": "bravo",
				"arrows": [[Vector2(0.2, 0.62), Vector2(0.24, 0.24)], [Vector2(0.24, 0.24), Vector2(0.5, 0.16)], [Vector2(0.8, 0.6), Vector2(0.62, 0.2)]]}
	return {"line": "Jogo aberto. Abre pelos lados e arrisca de fora da área.", "mood": "determinado",
		"arrows": [[Vector2(0.5, 0.72), Vector2(0.16, 0.42)], [Vector2(0.16, 0.42), Vector2(0.42, 0.2)], [Vector2(0.62, 0.5), Vector2(0.52, 0.14)]]}

## Prancheta: campo verde-escuro com as marcações em giz, X e O, setas tracejadas que se
## desenham conforme `k` avança (0..1) e a bola de giz no fim do traço.
class Board extends Control:
	var k := 0.0
	var marks := 0.0
	var arrows: Array = []
	var xs := [Vector2(0.3, 0.78), Vector2(0.5, 0.6), Vector2(0.78, 0.3), Vector2(0.2, 0.62), Vector2(0.62, 0.5)]
	var os := [Vector2(0.42, 0.34), Vector2(0.64, 0.28), Vector2(0.3, 0.4), Vector2(0.5, 0.08)]
	func _process(_dt: float) -> void: queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("#5a3a1c"))
		var b := r.grow(-14)
		draw_rect(b, Color("#1f4a33"))
		var chalk := Color(1, 1, 1, 0.55)
		draw_rect(b.grow(-10), chalk, false, 3.0)
		var m := b.grow(-10)
		draw_line(Vector2(m.position.x, m.get_center().y), Vector2(m.end.x, m.get_center().y), chalk, 3.0)
		draw_arc(m.get_center(), m.size.x * 0.14, 0, TAU, 40, chalk, 3.0)
		var bw := m.size.x * 0.5
		draw_rect(Rect2(m.get_center().x - bw / 2, m.position.y, bw, m.size.y * 0.16), chalk, false, 3.0)
		draw_rect(Rect2(m.get_center().x - bw / 2, m.end.y - m.size.y * 0.16, bw, m.size.y * 0.16), chalk, false, 3.0)
		var u := m.size.x * 0.045
		# marcas: aparecem uma a uma
		var n := xs.size() + os.size()
		for i in n:
			var a := clampf(marks * n - i, 0.0, 1.0)
			if a <= 0.0: continue
			var s := u * (0.6 + 0.4 * a)
			if i < xs.size():
				var c: Vector2 = m.position + (xs[i] as Vector2) * m.size
				var col := Color(1.0, 0.86, 0.3, a)
				draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 5.0)
				draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 5.0)
			else:
				var c2: Vector2 = m.position + (os[i - xs.size()] as Vector2) * m.size
				draw_arc(c2, s, 0, TAU, 24, Color(1, 0.45, 0.45, a), 5.0)
		# setas tracejadas, uma depois da outra
		var na := arrows.size()
		var tip := Vector2(-1, -1)
		for j in na:
			var e := clampf(k * na - j, 0.0, 1.0)
			if e <= 0.0: break
			var p0: Vector2 = m.position + (arrows[j][0] as Vector2) * m.size
			var p1: Vector2 = m.position + (arrows[j][1] as Vector2) * m.size
			var pe := p0.lerp(p1, e)
			var seg := 18.0
			var L := p0.distance_to(pe)
			var dirv := (p1 - p0).normalized()
			var d := 0.0
			while d < L:
				draw_line(p0 + dirv * d, p0 + dirv * minf(d + seg * 0.6, L), Color.WHITE, 4.0)
				d += seg
			if e >= 1.0:
				var nrm := Vector2(-dirv.y, dirv.x)
				draw_colored_polygon(PackedVector2Array([p1, p1 - dirv * 22 + nrm * 11, p1 - dirv * 22 - nrm * 11]), Color.WHITE)
			tip = pe
		if tip.x >= 0.0:
			draw_circle(tip, u * 0.55, Color.WHITE)
			draw_circle(tip, u * 0.55, Color(0, 0, 0, 0.5), false, 2.0)

func _show(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var stage := _base("vestiario", Color(0.02, 0.05, 0.1, 0.5))
	var sc: Array = d.get("sc", [0, 0])
	var st := state(sc)
	var pl := plan(st)
	AudioManager.sfx("whistle")
	_big_text(stage, "INTERVALO", vp.y * 0.07, Color.WHITE, UI.BLUE, 110, 0.1)
	# placar parcial logo abaixo
	var score := UI.disp("%s %d x %d %s" % [String(d.get("club", "")), int(sc[0]), int(sc[1]), String(d.get("opp", ""))], 40, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
	score.add_theme_constant_override("outline_size", 10)
	score.size = Vector2(vp.x, 60)
	score.position = Vector2(0, vp.y * 0.07 + 130)
	score.modulate.a = 0.0
	stage.add_child(score)
	score.create_tween().tween_property(score, "modulate:a", 1.0, 0.25).set_delay(0.35)
	# prancheta
	var bsz := Vector2(vp.x * 0.74, vp.x * 0.88)
	var board := Board.new()
	board.arrows = pl.arrows
	board.size = bsz
	board.position = Vector2(vp.x * 0.5 - bsz.x * 0.36, vp.y * 0.22)
	board.pivot_offset = bsz / 2.0
	board.rotation = 0.05
	board.scale = Vector2(0.6, 0.6)
	board.modulate.a = 0.0
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(board)
	var bt := board.create_tween().set_parallel(true)
	bt.tween_property(board, "scale", Vector2.ONE, 0.35).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bt.tween_property(board, "modulate:a", 1.0, 0.2).set_delay(0.25)
	bt.tween_property(board, "rotation", -0.02, 0.35).set_delay(0.25)
	var mk := board.create_tween()
	mk.tween_interval(0.55)
	mk.tween_property(board, "marks", 1.0, 0.6)
	mk.tween_callback(func(): AudioManager.sfx("click"))
	mk.tween_property(board, "k", 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# técnico entra pela esquerda, ao lado da prancheta
	var por := UI.portrait(Assets.npc("coach", String(pl.mood)), 200, UI.BLUE)
	por.position = Vector2(-260, vp.y * 0.22 + bsz.y - 150)
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(por)
	por.create_tween().tween_property(por, "position:x", 24.0, 0.4).set_delay(0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tag(stage, String(pl.line), vp.y * 0.22 + bsz.y + 80, {"frente": UI.GREEN, "atras": UI.RED}.get(st, UI.GOLD), 0.9)
	await _wait(3.1)
	await _out()

## Faixa de texto que entra da esquerda (mesma da cena da vida pessoal).
func _tag(stage: Control, txt: String, y: float, col: Color, delay: float) -> void:
	if txt == "": return
	var vp := get_viewport_rect().size
	var p := PanelContainer.new()
	var stb := UI.sb(Color(0, 0, 0, 0.78), col, 0, 12, 16)
	stb.border_width_left = 8
	p.add_theme_stylebox_override("panel", stb)
	var l := UI.label(txt, UI.FS, Color.WHITE, true)
	l.custom_minimum_size.x = vp.x - 120
	p.add_child(l)
	p.position = Vector2(-vp.x, y)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(p)
	p.create_tween().tween_property(p, "position:x", 40.0, 0.32).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
