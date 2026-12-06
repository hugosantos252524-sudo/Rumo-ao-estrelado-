class_name HeroShowcase
extends Control
## Vitrine do herói (v21.0): na tela de criação, o herói em pixel art demonstra num
## campinho de treino a jogada que combina com o ESTILO escolhido. O ciclo se repete
## sozinho; ao trocar herói, estilo ou camisa a tela é reconstruída e a vitrine junto.
##   Finalizador: conduz e chuta no gol, comemora.
##   Velocista:   arrancada com poeira e rastro, freia e abre os braços.
##   Armador:     conduz e lança a bola rasteira na argola de treino.
##   Driblador:   zigue-zague entre os cones e comemora.
##   Defensor:    a bola vem rolando e ele chega de carrinho.
##   Físico:      cruzamento do alto, cabeceio no gol e joelhada.
## Todos os nós e tweens pertencem à vitrine: se a tela for trocada no meio, nada sobra.

const H := 200.0
const GROUND := 172.0
const PX := 1.0
const BALL := 20.0

var hero_id := "M01"
var style := "Finalizador"
var ten := false
var hero: HeroAnim
var ball: TextureRect
var goal: TextureRect
var cones: Array[TextureRect] = []
var target: TextureRect
var caption: Label
var cycles := 0          # quantos ciclos completos já rodaram (para testes)
var _tw: Tween

## Campinho listrado com a linha de cal e uma faixa de luz.
class Pitch extends Control:
	var ground := 172.0
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size).grow(3), Color("#0b0709"))
		draw_rect(Rect2(Vector2.ZERO, size).grow(1), Color("#5a1620"))
		var n := 12
		for i in n:
			var col := Color("#23733a") if i % 2 == 0 else Color("#1f6834")
			draw_rect(Rect2(w * i / n, 0, w / n + 1, h), col)
		# arquibancada escura no fundo e linha de cal no chão
		draw_rect(Rect2(0, 0, w, h * 0.26), Color("#120a0d"))
		for i in 40:
			var x := fmod(float(i) * 37.0, w)
			var y := 6.0 + fmod(float(i) * 13.0, h * 0.2)
			draw_rect(Rect2(x, y, 3, 3), Color(1, 0.9, 0.7, 0.10 + 0.05 * float(i % 3)))
		draw_rect(Rect2(0, h * 0.26, w, 3), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(0, ground + 6, w, 3), Color(1, 1, 1, 0.7))
		draw_rect(Rect2(0, h - 2, w, 2), Color(0, 0, 0, 0.35))

func _init(id: String = "M01", sty: String = "Finalizador", wears_ten: bool = false) -> void:
	hero_id = id
	style = sty
	ten = wears_ten
	custom_minimum_size = Vector2(0, H + 34)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _ready() -> void:
	var pitch := Pitch.new()
	pitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch.ground = GROUND
	pitch.size = Vector2(_w(), H)
	add_child(pitch)
	caption = Label.new()
	caption.text = "VITRINE: " + style.to_upper() + " - " + String(Data.attributes.style_desc.get(style, ""))
	caption.add_theme_font_size_override("font_size", UI.FS - 6)
	caption.add_theme_color_override("font_color", UI.GOLD)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, H + 4)
	caption.size = Vector2(_w(), 28)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	_props()
	if not HeroAnim.available(): return
	hero = HeroAnim.make(hero_id, [], "frente", PX)
	hero.set_number(ten)
	hero.size = Vector2(1, 1)
	hero.foot = Vector2.ZERO
	add_child(hero)
	ball = _sprite("res://assets/fx/intro/bola_px.png", Vector2(BALL, BALL))
	ball.visible = false
	resized.connect(_on_resized)
	if Motion.reduced():
		# sem animação contínua: o herói fica de braços cruzados ao lado do material do estilo
		hero.position = Vector2(_w() * 0.4, GROUND)
		hero.play("bracos")
		return
	# espera o contêiner dar a largura de verdade antes de calcular o percurso
	await get_tree().process_frame
	if is_inside_tree(): _cycle()

func _w() -> float:
	return size.x if size.x > 10.0 else 640.0

func _on_resized() -> void:
	for c in get_children():
		if c is Pitch: (c as Control).size = Vector2(_w(), H)
	if caption: caption.size.x = _w()
	_place_props()

func _sprite(path: String, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Assets.tex(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = sz
	t.pivot_offset = sz / 2
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

## Material de treino de cada estilo.
func _props() -> void:
	if style in ["Finalizador", "Físico"]:
		goal = _sprite("res://assets/fx/intro/gol_lado.png", Vector2(104, 120))
		goal.flip_h = true
	elif style == "Armador":
		target = _sprite("res://assets/fx/showcase/alvo.png", Vector2(42, 42))
	elif style == "Driblador":
		for i in 3:
			cones.append(_sprite("res://assets/fx/showcase/cone.png", Vector2(27, 36)))
	_place_props()

func _place_props() -> void:
	var w := _w()
	if goal:
		goal.position = Vector2(w - 118, GROUND - 112)
	if target:
		target.position = Vector2(w - 70, GROUND - 30)
	for i in cones.size():
		cones[i].position = Vector2(w * (0.36 + 0.17 * i), GROUND - 30)

## Um ciclo da jogada do estilo; no fim, chama o próximo.
func _cycle() -> void:
	if not is_inside_tree() or hero == null: return
	if _tw and _tw.is_valid(): _tw.kill()
	var w := _w()
	hero.flip = false
	hero.speed = 1.0
	hero.modulate.a = 1.0
	hero.position = Vector2(54, GROUND)
	hero.play("frente")
	ball.visible = false
	ball.rotation = 0.0
	_tw = create_tween()
	match style:
		"Velocista": _velocista(w)
		"Armador": _armador(w)
		"Driblador": _driblador(w)
		"Defensor": _defensor(w)
		"Físico": _fisico(w)
		_: _finalizador(w)
	_tw.tween_interval(0.5)
	_tw.tween_property(hero, "modulate:a", 0.0, 0.25)
	_tw.tween_callback(func():
		cycles += 1
		ball.visible = false
		_cycle.call_deferred())

## Som só no primeiro ciclo: a vitrine repete sem parar e não pode virar barulho.
func _sfx(n: String) -> void:
	if cycles == 0: AudioManager.sfx(n)

func _anim(n: String) -> Callable:
	return func(): if is_instance_valid(hero): hero.play(n)

func _run_to(x: float, dur: float, n: String) -> void:
	_tw.tween_callback(_anim(n))
	_tw.tween_property(hero, "position:x", x, dur)

## Bola voando em arco de a para b.
func _fly(a: Vector2, b: Vector2, dur: float, arc: float, spin: float) -> void:
	_tw.tween_callback(func():
		ball.visible = true
		ball.position = a - ball.size / 2)
	var f := func(k: float):
		ball.position = a.lerp(b, k) + Vector2(0, -arc * sin(k * PI)) - ball.size / 2
		ball.rotation = k * spin
	_tw.tween_method(f, 0.0, 1.0, dur)

func _goal_hit(at: Vector2) -> void:
	_tw.tween_callback(func():
		if not is_inside_tree(): return
		_sfx("net")
		Motion.flare(self, at, Color(1, 0.95, 0.8), 200, 0.35)
		FX.sparkle(self, at + Vector2(0, -20), UI.GOLD)
		if goal:
			goal.pivot_offset = Vector2(52, 120)
			var gt := goal.create_tween()
			gt.tween_property(goal, "scale", Vector2(1.1, 0.95), 0.07)
			gt.tween_property(goal, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK))

func _dust(at: Vector2) -> void:
	if not is_inside_tree(): return
	var d := _sprite("res://assets/fx/showcase/poeira.png", Vector2(30, 21))
	d.position = at - Vector2(15, 18)
	d.modulate.a = 0.9
	var t := d.create_tween().set_parallel(true)
	t.tween_property(d, "position", d.position + Vector2(-18, -10), 0.45)
	t.tween_property(d, "scale", Vector2(1.5, 1.5), 0.45)
	t.tween_property(d, "modulate:a", 0.0, 0.45)
	t.chain().tween_callback(d.queue_free)

func _finalizador(w: float) -> void:
	_tw.tween_interval(0.35)
	var kx := w - 290.0
	_run_to(kx, 1.3, "conduzir")
	_tw.tween_callback(func(): _sfx("kick"))
	_tw.tween_callback(_anim("chutar"))
	_tw.tween_interval(8.0 / 14.0)
	var from := Vector2(kx + 41 * PX, GROUND - 21 * PX)
	var to := Vector2(w - 58, GROUND - 52)
	_fly(from, to, 0.3, 30, 10.0)
	_goal_hit(to)
	_tw.tween_interval(0.3)
	_tw.tween_callback(_anim("comemorar"))
	_tw.tween_interval(1.3)

func _velocista(w: float) -> void:
	_tw.tween_interval(0.3)
	_tw.tween_callback(func():
		_sfx("whoosh")
		_dust(hero.position))
	_tw.tween_callback(func(): hero.speed = 1.6)
	_tw.tween_callback(_anim("correr"))
	var trail := func(x: float):
		hero.position.x = x
		if int(x) % 70 < 9: _dust(Vector2(x - 20, GROUND))
	_tw.tween_method(trail, 54.0, w - 120.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.tween_callback(func():
		hero.speed = 1.0
		_dust(hero.position + Vector2(20, 0))
		Motion.ring(self, hero.position + Vector2(0, -50), UI.GOLD, 160, 0.45))
	_tw.tween_callback(_anim("bracos"))
	_tw.tween_interval(1.4)

func _armador(w: float) -> void:
	_tw.tween_interval(0.3)
	var kx := w * 0.38
	_run_to(kx, 1.0, "conduzir")
	_tw.tween_callback(func(): _sfx("kick"))
	_tw.tween_callback(_anim("passe"))
	_tw.tween_interval(6.0 / 14.0)
	var from := Vector2(kx + 63 * PX, GROUND - 44 * PX)
	var to := Vector2(w - 49, GROUND - 9)
	_fly(from, to, 0.55, 26, 14.0)
	_tw.tween_callback(func():
		if not is_inside_tree(): return
		_sfx("ok")
		Motion.ring(self, to, UI.GOLD, 150, 0.5)
		FX.sparkle(self, to, UI.GOLD))
	_tw.tween_interval(0.2)
	_tw.tween_callback(_anim("bracos"))
	_tw.tween_interval(1.3)

func _driblador(w: float) -> void:
	_tw.tween_interval(0.3)
	_tw.tween_callback(_anim("conduzir"))
	var end_x := w * 0.86
	# zigue-zague: a profundidade (y e escala) alterna ao passar por cada cone
	var weave := func(k: float):
		var x := lerpf(54.0, end_x, k)
		var wv := sin(k * PI * 3.0)
		hero.position = Vector2(x, GROUND + wv * 9.0)
		var s := 1.0 + wv * 0.05
		hero.scale = Vector2(s, s)
		hero.z_index = 1 if wv > 0.0 else 0
	_tw.tween_method(weave, 0.0, 1.0, 2.0)
	_tw.tween_callback(func():
		hero.scale = Vector2.ONE
		hero.z_index = 0
		_sfx("ok")
		FX.sparkle(self, hero.position + Vector2(0, -60), UI.GOLD))
	_tw.tween_callback(_anim("comemorar"))
	_tw.tween_interval(1.3)

func _defensor(w: float) -> void:
	var meet := w * 0.55
	_tw.tween_interval(0.2)
	# a bola vem rolando da direita
	var a := Vector2(w + 20, GROUND - BALL * 0.5)
	var b := Vector2(meet + 70 * PX, GROUND - 19 * PX)
	_tw.tween_callback(_anim("correr"))
	_tw.set_parallel(true)
	_tw.tween_property(hero, "position:x", meet - 70.0, 0.9)
	_tw.tween_callback(func():
		ball.visible = true
		ball.position = a - ball.size / 2)
	var roll := func(k: float):
		ball.position = a.lerp(b, k) - ball.size / 2
		ball.rotation = -k * 12.0
	_tw.tween_method(roll, 0.0, 1.0, 1.08)
	_tw.set_parallel(false)
	_tw.tween_callback(func(): _sfx("whoosh"))
	_tw.tween_callback(_anim("carrinho"))
	_tw.tween_property(hero, "position:x", meet, 2.0 / 11.0)
	_tw.tween_callback(func():
		_sfx("kick")
		_dust(hero.position + Vector2(30, 0)))
	_fly(b, Vector2(w + 40, GROUND - 60), 0.4, 40, 12.0)
	_tw.tween_interval(0.35)
	_tw.tween_callback(_anim("bracos"))
	_tw.tween_interval(1.2)

func _fisico(w: float) -> void:
	var hx := w - 300.0
	_tw.tween_interval(0.2)
	_run_to(hx, 1.0, "correr")
	var head := Vector2(hx + 19 * PX, GROUND - 87 * PX)
	_tw.tween_callback(_anim("cabeceio"))
	_fly(Vector2(hx - 160, -30), head, 2.0 / 11.0, 0, 6.0)
	_tw.tween_callback(func():
		ball.visible = false
		_sfx("kick"))
	_tw.tween_interval(3.0 / 11.0)
	var to := Vector2(w - 58, GROUND - 62)
	_fly(head, to, 0.3, 10, 8.0)
	_goal_hit(to)
	_tw.tween_interval(0.25)
	_tw.tween_callback(_anim("joelhada"))
	_tw.tween_interval(1.3)
