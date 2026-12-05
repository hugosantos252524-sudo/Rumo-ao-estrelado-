extends Control
## Tela de carregamento: pré-carrega telas, artes e sons em lotes (sem travar a animação),
## mostrando o logo, o mascote correndo com a bola, a barra de progresso e dicas do Hugo.

var main: Node
var queue: Array = []
var total := 0
var done := 0
var bar_fill: ColorRect
var bar_bg: Control
var pct: Label
var tip: Label
var runner: TextureRect
var frame := 0
var t_start := 0
const MIN_TIME := 2.2   # tempo mínimo de marca (o carregamento real costuma ser mais rápido)
const RUN_FRAMES := 5

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	t_start = Time.get_ticks_msec()
	_build()
	_fill_queue()
	total = queue.size()
	_tick_runner()
	_next_tip()
	_load_step()

func _build() -> void:
	var vg := TextureRect.new()
	vg.texture = Assets.tex("res://assets/backgrounds/menu_estadio.webp")
	vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vg.modulate = Color(0.6, 0.45, 0.5, 0.0)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vg)
	create_tween().tween_property(vg, "modulate:a", 0.28, 1.2)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 22)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	# logo na mesma posição do splash (emenda sem corte) e depois "respira"
	var logo := UI.tex(Assets.tex("res://assets/ui/logo_mobile.png"), Vector2(600, 252))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	UI.when_ready(logo, func():
		logo.pivot_offset = logo.size / 2
		var tw := logo.create_tween().set_loops()
		tw.tween_property(logo, "scale", Vector2(1.04, 1.04), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(logo, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_shine(logo))
	# mascote correndo (quadros da arte de referência)
	var frame_box := PanelContainer.new()
	var st := UI.sb(Color("#1a0a0f"), UI.RED, 3, 22, 4)
	UI.glow(st, UI.RED, 14, 0.4)
	frame_box.add_theme_stylebox_override("panel", st)
	frame_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame_box.clip_contents = true
	runner = UI.tex(Assets.tex("res://assets/menu/corrida_0.webp"), Vector2(200, 214), true)
	frame_box.add_child(runner)
	col.add_child(frame_box)
	# barra de progresso com brilho
	var bwrap := CenterContainer.new()
	col.add_child(bwrap)
	bar_bg = Panel.new()
	bar_bg.custom_minimum_size = Vector2(520, 22)
	bar_bg.add_theme_stylebox_override("panel", UI.sb(Color("#2a141b"), Color("#5a1620"), 2, 11, 0))
	bwrap.add_child(bar_bg)
	bar_fill = ColorRect.new()
	bar_fill.color = UI.RED
	bar_fill.position = Vector2(3, 3)
	bar_fill.size = Vector2(0, 16)
	bar_bg.add_child(bar_fill)
	pct = UI.disp("0%", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(pct)
	var tipbox := HBoxContainer.new()
	tipbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tipbox.add_theme_constant_override("separation", 14)
	tipbox.custom_minimum_size.x = 640
	tipbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hugo := UI.tex(Assets.hugo("explicando"), Vector2(84, 84))
	hugo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tipbox.add_child(hugo)
	tip = UI.label("", 22, UI.MUTED)
	tip.custom_minimum_size.x = 520
	tipbox.add_child(tip)
	col.add_child(tipbox)
	var foot := UI.label("HUGO GAME STUDIO  ·  v" + String(ProjectSettings.get_setting("application/config/version", "")), 18, Color(1, 1, 1, 0.45), true, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(foot)

## Tudo o que as primeiras telas usam: cenas, artes principais, rostos, escudos e sons.
func _fill_queue() -> void:
	for k in main.SCREENS:
		if k != "loading": queue.append(["scene", k])
	for p in ["res://assets/menu/key_art.webp", "res://assets/menu/faixa_corrida.webp", "res://assets/ui/logo.webp",
			"res://assets/news2/banner.webp", "res://assets/backgrounds/vestiario.webp", "res://assets/backgrounds/casa_familia.webp"]:
		queue.append(["tex", p])
	for i in RUN_FRAMES + 1:
		queue.append(["tex", "res://assets/menu/corrida_%d.webp" % i])
	for h in Data.hero_list():
		queue.append(["body", h.id])
		for e in ["neutro", "confiante", "feliz", "comemorando", "triste", "cansado"]:
			queue.append(["face", h.id, e])
	for t in Data.teams.league:
		queue.append(["tex", t.crest])
	for t in CalendarSys.LABEL:
		queue.append(["cal", t])
	for e in ["feliz", "explicando", "confiante", "pensativo"]:
		queue.append(["hugo", e])

func _load_one(it: Array) -> void:
	match it[0]:
		"scene":
			if not main._packed.has(it[1]):
				main._packed[it[1]] = load(main.SCREENS[it[1]])
		"tex": Assets.tex(it[1])
		"body": Assets.hero_body(it[1])
		"face": Assets.hero_face(it[1], it[2])
		"cal": Assets.cal_icon(it[1])
		"hugo": Assets.hugo(it[1])

## Carrega em lotes pequenos por quadro: a animação continua fluida.
func _load_step() -> void:
	while not queue.is_empty():
		var t0 := Time.get_ticks_usec()
		while not queue.is_empty() and Time.get_ticks_usec() - t0 < 6000:
			_load_one(queue.pop_front())
			done += 1
		_set_progress(float(done) / maxf(1.0, float(total)) * 0.9)
		await get_tree().process_frame
		if not is_inside_tree(): return
	# completa a barra no tempo mínimo da marca
	var left := MIN_TIME - (Time.get_ticks_msec() - t_start) / 1000.0
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.9, 1.0, maxf(0.35, left)).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if not is_inside_tree(): return
	_finish()

func _set_progress(p: float) -> void:
	if bar_fill == null: return
	bar_fill.size.x = (bar_bg.size.x - 6) * clampf(p, 0, 1)
	pct.text = "%d%%" % int(round(p * 100))

func _finish() -> void:
	if not is_inside_tree() or main.current_name != "loading": return
	# o mascote comemora (último quadro) e a tela segue para o menu
	runner.texture = Assets.tex("res://assets/menu/corrida_5.webp")
	FX.punch(runner, 1.15)
	AudioManager.sfx("ok")
	await get_tree().create_timer(0.45).timeout
	if is_inside_tree() and main.current_name == "loading":
		main.show_menu()

func _tick_runner() -> void:
	while is_inside_tree() and done < total + 1:
		runner.texture = Assets.tex("res://assets/menu/corrida_%d.webp" % (frame % RUN_FRAMES))
		frame += 1
		await get_tree().create_timer(0.11).timeout
		if bar_fill and bar_fill.size.x >= bar_bg.size.x - 7: break

func _next_tip() -> void:
	var tips := []
	for t in Data.hugo:
		var p: String = String(t.pages[0])
		p = p.replace("[b]", "").replace("[/b]", "").replace("[i]", "").replace("[/i]", "").replace("{n}", "craque")
		if p.length() < 140: tips.append(p)
	while is_inside_tree():
		tip.text = "Dica do Hugo: " + String(PlayerLogic.pick(tips) if tips.size() else "")
		tip.modulate.a = 0
		create_tween().tween_property(tip, "modulate:a", 1.0, 0.3)
		await get_tree().create_timer(2.4).timeout

func _shine(n: Control) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 1, 1, 0.5))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(120, n.size.y * 1.5)
	r.rotation = deg_to_rad(16)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.clip_contents = true
	n.add_child(r)
	var tw := r.create_tween().set_loops()
	tw.tween_property(r, "position", Vector2(n.size.x + 60, -40), 1.1).from(Vector2(-200, -40)).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.9)
