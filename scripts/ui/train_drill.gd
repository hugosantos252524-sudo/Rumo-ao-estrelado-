class_name TrainDrill
extends Control
## Treino interativo (v16.3): 3 repetições de um minigame de toque, conforme o atributo.
##   PRECISÃO (finalização, passe, força): o marcador vai e volta na barra; pare na zona verde
##     (no miolo dourado = perfeito).
##   RITMO (drible, velocidade, resistência): o anel fecha sobre o cone; toque quando ele
##     encostar no círculo-alvo.
##   REFLEXO (visão, leitura, marcação): um dos companheiros acende; toque nele rápido.
## Cada acerto conta 1 (perfeito também); a nota (0..3) vai para TrainingSys.train.
## PULAR encerra e o treino é simulado com a chance normal (-1).

signal attempt_done(hit: int)   # 0 errou · 1 acertou · 2 perfeito

const CW := 620.0
const CH := 230.0
const FEED := {0: ["ERROU", Color("#ff6a78")], 1: ["BOA!", Color("#3ddc7a")], 2: ["PERFEITO!", Color("#f5c542")]}

var kind := "precisao"
var zone := 0.2
var rep := 0
var state := "idle"      # idle | play | wait (reflexo antes de acender) | done
var t := 0.0
# precisão
var mark := 0.0
var dirx := 1.0
var z0 := 0.4
var speed := 1.3
# ritmo
var ring := 150.0
var ring_t := 1.3
const RT := 42.0
# reflexo
var spots: Array = []
var lit := -1
var lit_t := 0.0
var window := 0.55
var wait_t := 1.0
var wrong := -1
var flash := 0.0
var flash_col := Color.WHITE

func _init(k: String = "precisao", z: float = 0.2) -> void:
	kind = k
	zone = z
	custom_minimum_size = Vector2(CW, CH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_process(true)
	for i in 5:
		spots.append(Vector2(0.12 + 0.19 * i, 0.38 + (0.28 if i % 2 == 1 else 0.0)))

func start_rep(i: int) -> void:
	rep = i
	t = 0.0
	wrong = -1
	match kind:
		"precisao":
			speed = 1.15 + 0.3 * i
			z0 = GameManager.rng.randf_range(0.12, 0.88 - zone)
			mark = 0.0
			dirx = 1.0
			state = "play"
		"ritmo":
			ring_t = maxf(0.85, 1.35 - 0.18 * i)
			ring = 160.0
			state = "play"
		"reflexo":
			lit = -1
			window = 0.25 + zone * 1.5 - 0.04 * i
			wait_t = GameManager.rng.randf_range(0.6, 1.6)
			state = "wait"
	queue_redraw()

func _process(dt: float) -> void:
	if flash > 0.0: flash = maxf(0.0, flash - dt * 2.5)
	if state in ["play", "wait"]:
		t += dt
		match kind:
			"precisao":
				mark += dirx * speed * dt
				if mark >= 1.0: mark = 1.0; dirx = -1.0
				elif mark <= 0.0: mark = 0.0; dirx = 1.0
				if t > 6.0: _finish(0)
			"ritmo":
				ring = lerpf(160.0, 0.0, clampf(t / ring_t, 0.0, 1.0))
				if ring < RT - _tol(): _finish(0)
			"reflexo":
				if state == "wait" and t >= wait_t:
					state = "play"
					lit = GameManager.rng.randi_range(0, spots.size() - 1)
					lit_t = 0.0
					AudioManager.sfx("whistle")
				elif state == "play":
					lit_t += dt
					if lit_t > window: _finish(0)
	queue_redraw()

func _tol() -> float:
	return clampf(zone * 95.0, 9.0, 30.0)

## Toque do jogador (posição local no canvas; fora dele também vale nos modos sem alvo).
func tap(local: Vector2) -> void:
	match kind:
		"precisao":
			if state != "play": return
			var c := z0 + zone / 2.0
			if absf(mark - c) <= zone * 0.5 * 0.35: _finish(2)
			elif mark >= z0 and mark <= z0 + zone: _finish(1)
			else: _finish(0)
		"ritmo":
			if state != "play": return
			var d := absf(ring - RT)
			if d <= _tol() * 0.35: _finish(2)
			elif d <= _tol(): _finish(1)
			else: _finish(0)
		"reflexo":
			if state == "wait":
				_finish(0)   # antecipou
				return
			if state != "play": return
			var best := -1
			for i in spots.size():
				if local.distance_to(_spot(i)) < 62.0: best = i
			if best == lit:
				_finish(2 if lit_t <= window * 0.45 else 1)
			else:
				wrong = best
				_finish(0)

func _finish(hit: int) -> void:
	if state == "done" or state == "idle": return
	state = "done"
	flash = 1.0
	flash_col = FEED[hit][1]
	queue_redraw()
	attempt_done.emit(hit)

func _spot(i: int) -> Vector2:
	return Vector2(spots[i].x * size.x, spots[i].y * size.y)

# ------------------------------------------------------------------ desenho
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0d1a12")
	bg.border_color = Color(1, 1, 1, 0.12)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(18)
	bg.anti_aliasing = true
	draw_style_box(bg, r)
	# faixas de grama ao fundo
	for i in 6:
		if i % 2 == 0: draw_rect(Rect2(10 + i * (size.x - 20) / 6.0, 8, (size.x - 20) / 6.0, size.y - 16), Color(1, 1, 1, 0.025))
	match kind:
		"precisao": _draw_precisao()
		"ritmo": _draw_ritmo()
		"reflexo": _draw_reflexo()
	if flash > 0.0:
		var fb := bg.duplicate()
		fb.bg_color = Color(flash_col, 0.22 * flash)
		fb.border_color = Color(flash_col, flash)
		draw_style_box(fb, r)

func _draw_precisao() -> void:
	var x0 := 40.0
	var w := size.x - 80.0
	var y := size.y * 0.62
	# gol estilizado no alto (o alvo do chute/passe)
	var gw := 220.0
	var gx := size.x / 2 - gw / 2
	draw_rect(Rect2(gx, 22, gw, 70), Color(1, 1, 1, 0.06))
	for i in 9: draw_line(Vector2(gx + i * gw / 8.0, 22), Vector2(gx + i * gw / 8.0, 92), Color(1, 1, 1, 0.12), 1.0)
	for j in 4: draw_line(Vector2(gx, 22 + j * 70 / 3.0), Vector2(gx + gw, 22 + j * 70 / 3.0), Color(1, 1, 1, 0.12), 1.0)
	draw_polyline(PackedVector2Array([Vector2(gx, 94), Vector2(gx, 20), Vector2(gx + gw, 20), Vector2(gx + gw, 94)]), Color.WHITE, 5.0, true)
	# trilho
	var tr := StyleBoxFlat.new()
	tr.bg_color = Color(0, 0, 0, 0.55)
	tr.set_corner_radius_all(14)
	tr.anti_aliasing = true
	draw_style_box(tr, Rect2(x0, y - 16, w, 32))
	# zona verde + miolo dourado
	var zb := StyleBoxFlat.new()
	zb.bg_color = Color("#3ddc7a", 0.75)
	zb.border_color = Color("#b6ffd0")
	zb.set_border_width_all(2)
	zb.set_corner_radius_all(10)
	zb.anti_aliasing = true
	draw_style_box(zb, Rect2(x0 + z0 * w, y - 16, zone * w, 32))
	var core := zone * 0.35
	var cx := x0 + (z0 + zone / 2.0) * w
	draw_rect(Rect2(cx - core * w / 2.0, y - 16, core * w, 32), Color("#f5c542", 0.95))
	# marcador
	var mx := x0 + mark * w
	draw_circle(Vector2(mx, y), 26.0, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(mx - 4, y - 30, 8, 60), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 12, y - 42), Vector2(mx + 12, y - 42), Vector2(mx, y - 28)]), Color.WHITE)
	# a bola sobe para o gol conforme o marcador (dica visual da direção)
	var bx := lerpf(gx + 20, gx + gw - 20, mark)
	BallArt.draw(self, Vector2(bx, 58), 10.0, mark * 18.0, 0.0 if dirx > 0 else PI)

func _draw_ritmo() -> void:
	var c := Vector2(size.x / 2, size.y * 0.52)
	# trilha de cones (o drible passando entre eles)
	for i in 5:
		var px := 70.0 + i * (size.x - 140.0) / 4.0
		if i == 2: continue
		_cone(Vector2(px, c.y + 30), 0.6)
	_cone(c + Vector2(0, 26), 1.0)
	# alvo
	draw_arc(c, RT, 0, TAU, 48, Color("#f5c542"), 4.0, true)
	draw_arc(c, RT + _tol(), 0, TAU, 48, Color("#3ddc7a", 0.35), 2.0, true)
	draw_arc(c, maxf(RT - _tol(), 2.0), 0, TAU, 48, Color("#3ddc7a", 0.35), 2.0, true)
	# anel fechando
	if state == "play":
		var near := 1.0 - clampf(absf(ring - RT) / 60.0, 0.0, 1.0)
		draw_arc(c, ring, 0, TAU, 64, Color.WHITE.lerp(Color("#3ddc7a"), near), 6.0, true)

func _cone(at: Vector2, k: float) -> void:
	var h := 34.0 * k
	draw_colored_polygon(PackedVector2Array([at + Vector2(-14 * k, 0), at + Vector2(14 * k, 0), at + Vector2(0, -h)]), Color("#ff8a1f"))
	draw_line(at + Vector2(-8 * k, -h * 0.45), at + Vector2(8 * k, -h * 0.45), Color.WHITE, 3.0 * k)
	draw_rect(Rect2(at + Vector2(-18 * k, -2), Vector2(36 * k, 5 * k)), Color("#c25a00"))

func _draw_reflexo() -> void:
	var f := UI.bold()
	for i in spots.size():
		var p := _spot(i)
		var on := i == lit and state in ["play", "done"]
		if on:
			var k := clampf(1.0 - lit_t / window, 0.0, 1.0) if state == "play" else 1.0
			draw_circle(p, 50.0, Color("#f5c542", 0.25))
			draw_arc(p, 46.0, -PI / 2, -PI / 2 + TAU * k, 40, Color("#f5c542"), 5.0, true)
		if i == wrong: draw_circle(p, 44.0, Color("#ff6a78", 0.3))
		# jogador visto de cima (ombros + cabeça)
		var col := Color("#f5c542") if on else Color("#e0283c")
		draw_colored_polygon(_ellipse(p + Vector2(3, 5), Vector2(26, 15)), Color(0, 0, 0, 0.35))
		var body := _ellipse(p, Vector2(26, 14))
		draw_colored_polygon(body, col)
		var lit_half := body.slice(10, 20)   # metade de cima (ombros iluminados)
		lit_half.append(body[0])
		draw_colored_polygon(lit_half, col.lightened(0.25))
		draw_circle(p, 10.5, Color("#c98a5e"))
		draw_arc(p + Vector2(0, -1), 8.5, PI, TAU, 12, Color("#2a1810"), 6.0)
		draw_string(f, p + Vector2(-6, 42), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.6))
	if state == "wait":
		draw_string(f, Vector2(0, 30), "ESPERE O PASSE...", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(1, 1, 1, 0.7))

func _ellipse(c: Vector2, rr: Vector2) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		p.append(c + Vector2(cos(a) * rr.x, sin(a) * rr.y))
	return p

# ------------------------------------------------------------------ sessão completa
class Layer extends Control:
	var drill: TrainDrill
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(drill):
			drill.tap(drill.get_global_transform().affine_inverse() * (get_global_transform() * ev.position))
			accept_event()

const HINT := {"precisao": "Toque para parar o marcador na zona VERDE (dourado = perfeito)",
	"ritmo": "Toque quando o anel encostar no círculo DOURADO",
	"reflexo": "Toque no companheiro que ACENDER, o mais rápido possível"}
const KIND_NAME := {"precisao": "PRECISÃO", "ritmo": "RITMO", "reflexo": "REFLEXO"}

## Só o botão PULAR recebe toque direto; o resto passa para a camada (que manda para o jogo).
static func _ignore_mouse(n: Node) -> void:
	if n is Control and not (n is Button): (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in n.get_children(): _ignore_mouse(ch)

## Roda as 3 repetições e devolve a nota (0..3) ou -1 se o jogador pulou.
## v19.8: o herói em pixel art no canto do campo do treino, fazendo o movimento do exercício.
const HERO_MOVE := {"fin": "chutar", "pas": "passe", "vis": "passe", "dri": "conduzir", "vel": "correr",
	"mar": "carrinho", "for": "carrinho", "dec": "bracos", "res": "correr"}

static func hero_inset(pv: Control, h_px: float) -> HeroAnim:
	if not HeroAnim.available() or Motion.reduced(): return null
	var s: Dictionary = GameManager.s
	var cols: Array = Data.team_colors(String(s.get("club", "")))
	var me := HeroAnim.make(String(s.get("hero", "M01")), cols if cols.size() >= 2 else [], "frente", h_px * 0.8 / 112.0)
	me.name = "HeroInset"
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	me.offset_left = 8
	me.offset_right = 8 + h_px * 0.62
	me.offset_top = -h_px
	me.offset_bottom = -6
	me.modulate.a = 0.0
	pv.add_child(me)
	me.create_tween().tween_property(me, "modulate:a", 1.0, 0.25)
	return me

## Uma repetição: acerto faz o movimento (perfeito ainda comemora); erro fica em pé e balança.
static func hero_rep(me: HeroAnim, k: String, hit: int) -> void:
	if me == null or not is_instance_valid(me): return
	var mv := String(HERO_MOVE.get(k, "correr"))
	if hit <= 0:
		me.play("frente")
		var x0 := me.position.x
		var tw := me.create_tween()
		for i in 3:
			tw.tween_property(me, "position:x", x0 + (6.0 if i % 2 == 0 else -6.0), 0.06)
		tw.tween_property(me, "position:x", x0, 0.06)
		return
	me.play(mv)
	var dur := HeroAnim.length_of(mv) if not bool(HeroAnim.meta().anims[mv].loop) else 0.9
	await me.get_tree().create_timer(dur).timeout
	if not is_instance_valid(me): return
	if hit == 2 and HeroAnim.has_anim("comemorar"):
		me.play("comemorar")
		await me.get_tree().create_timer(HeroAnim.length_of("comemorar") + 0.15).timeout
		if not is_instance_valid(me): return
	me.play("frente")

static func run(main: Node, k: String, ints: int) -> int:
	var s := GameManager.s
	var kd := TrainingSys.drill_kind(k)
	var anim: Array = DayPanel.DRILL.get(k, ["hold", "TREINO"])
	var layer := Layer.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.name = "TrainDrill"
	main.overlay.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var c := UI.card(UI.GREEN, Color("#0c1a10"))
	c.custom_minimum_size = Vector2(680, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UI.vbox(8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(v)
	var head := UI.hbox(10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ttl := UI.disp("TREINO DE " + String(anim[1]), 42, Color.WHITE)
	ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)
	head.add_child(UI.badge(KIND_NAME[kd], UI.GOLD))
	v.add_child(head)
	var pv := PitchView.new()
	pv.number = int(s.num)
	pv.custom_minimum_size.y = 250
	pv.clip_contents = true   # a torcida desenhada acima do campo não invade o título
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.set_colors(Data.team_colors(String(s.club)), [Color("#ff9a1f"), Color("#3a2200")])
	v.add_child(pv)
	var hero := hero_inset(pv, 250.0)
	var dots := UI.hbox(10)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dl: Array = []
	for i in 3:
		var d := UI.label("○", 34, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		d.autowrap_mode = TextServer.AUTOWRAP_OFF
		dots.add_child(d)
		dl.append(d)
	var rep_l := UI.label("Repetição 1 de 3", UI.FS - 3, UI.GOLD, true)
	rep_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	rep_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dots.add_child(rep_l)
	v.add_child(dots)
	var game := TrainDrill.new(kd, TrainingSys.drill_zone(s, k, ints))
	game.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(game)
	var hint := UI.label(HINT[kd], UI.FS - 5, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hint)
	var skipped := [false]
	var skip := UI.button("PULAR (TREINO SIMULADO)", func():
		skipped[0] = true
		# destrava a repetição em andamento (o laço vê `skipped` e encerra)
		if is_instance_valid(game) and game.state in ["play", "wait"]: game._finish(0), "ghost", 80)
	v.add_child(skip)
	center.add_child(c)
	_ignore_mouse(c)
	layer.drill = game
	layer.modulate.a = 0.0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.2)
	AudioManager.sfx("whistle")
	await main.get_tree().process_frame
	var score := 0
	var perfect := 0
	for i in 3:
		if not is_instance_valid(game) or skipped[0]: break
		rep_l.text = "Repetição %d de 3" % (i + 1)
		game.start_rep(i)
		var hit: int = await game.attempt_done
		if skipped[0] or not is_instance_valid(game): break
		var fb: Array = FEED[hit]
		(dl[i] as Label).text = "●"
		(dl[i] as Label).add_theme_color_override("font_color", fb[1])
		FX.punch(dl[i], 1.5)
		var at: Vector2 = game.get_global_transform() * (game.size / 2.0) - main.overlay.get_global_transform().origin
		FX.float_text(main.overlay, String(fb[0]), at + Vector2(0, 30), fb[1], 40)   # v25.5: sobe do centro do campo sem cobrir "Repetição"
		if hit > 0:
			score += 1
			AudioManager.sfx("level" if hit == 2 else "click")
			if hit == 2:
				perfect += 1
				Motion.burst(main.overlay, at, UI.GOLD, 12)
		else:
			AudioManager.sfx("ooh")
		hero_rep(hero, k, hit)
		if is_instance_valid(pv):
			await pv.play(String(anim[0]), hit > 0, hit > 0 and String(anim[0]) in ["shot", "pass"])
	if skipped[0]:
		score = -1
	elif score == 3:
		FX.banner(main.overlay, "TREINO PERFEITO!", UI.GOLD, "3 de 3 · +%d XP" % TrainingSys.PERFECT_XP, 0.7)
		FX.confetti(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.4), 60)
		await main.get_tree().create_timer(1.2).timeout
	if is_instance_valid(layer):
		var tw := layer.create_tween()
		tw.tween_property(layer, "modulate:a", 0.0, 0.18)
		tw.tween_callback(layer.queue_free)
	return score
