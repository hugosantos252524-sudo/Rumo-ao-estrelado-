extends Control
## Tela de carregamento (v20.9): abertura da HUGO GAME STUDIO, logo com impacto e o herói
## conduzindo a bola num gramado que é a própria barra de progresso. Aos 100% ele chuta e a bola
## entra no gol do fim da barra. O pré-carregamento (telas, artes e sons em lotes pequenos por
## quadro) corre por baixo de tudo isso, sem travar a animação. Toque pula a abertura.

var main: Node
var queue: Array = []
var total := 0
var done := 0
var pct: Label
var tip: Label
var track: Track
var hero: HeroAnim
var goal: TextureRect
var logo: TextureRect
var sting: Control
var t_start := 0
var _p := 0.0
var _finishing := false
# v22.8: etapa escrita embaixo da porcentagem, marcos de 25/50/75%, flashes na torcida, poeira
var stage_l: Label
var _stage_i := -1
var _marks := {}
var _t := 0.0
var _flash_t := 0.0
var _dust_t := 0.0
const STAGES := ["PREPARANDO O GRAMADO", "AQUECENDO OS JOGADORES", "ABRINDO OS PORTÕES", "A TORCIDA ESTÁ CHEGANDO", "TUDO PRONTO!"]
const MIN_TIME := 2.1   # tempo mínimo de marca (o carregamento real costuma ser mais rápido)
const STING_TIME := 1.15
const TRACK_W := 560.0
const TRACK_H := 58.0

## Gramado da barra de progresso: listras de corte, faixa já percorrida mais clara, linha de cal.
## v22.8: um reflexo passa pela parte já percorrida (a barra "brilha" enquanto carrega).
class Track extends Control:
	var p := 0.0
	var gloss := -1.0      # posição do reflexo (0..1 da parte percorrida); < 0 = sem reflexo
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(4), Color("#0b0709"))
		draw_rect(r.grow(2), Color("#5a1620"))
		var n := 14
		for i in n:
			var x0 := w * i / n
			var col := Color("#1a5a2e") if i % 2 == 0 else Color("#174f29")
			draw_rect(Rect2(x0, 0, w / n + 1, h), col)
		# parte percorrida: grama acesa
		var fw := w * clampf(p, 0, 1)
		for i in n:
			var x0 := w * i / n
			if x0 > fw: break
			var col := Color("#2f9a4c") if i % 2 == 0 else Color("#2a8a44")
			draw_rect(Rect2(x0, 0, minf(w / n + 1, fw - x0), h), col)
		draw_rect(Rect2(0, h - 7, w, 3), Color(1, 1, 1, 0.75))   # linha de cal
		draw_rect(Rect2(0, 0, w, 2), Color(1, 1, 1, 0.12))
		if fw > 2:
			draw_rect(Rect2(fw - 3, 0, 3, h), Color(1, 0.85, 0.4, 0.9))   # frente dourada
			draw_rect(Rect2(fw - 14, 0, 11, h), Color(1, 0.85, 0.4, 0.18))
		if gloss >= 0.0 and fw > 40:
			var gx := fw * gloss
			for k in 3:     # faixa diagonal em 3 tiras (mais forte no meio)
				var a: float = [0.07, 0.16, 0.07][k]
				var x := gx - 18 + k * 12
				if x > 0 and x + 12 < fw:
					draw_colored_polygon(PackedVector2Array([Vector2(x + 10, 0), Vector2(x + 22, 0), Vector2(x + 12, h - 7), Vector2(x, h - 7)]), Color(1, 1, 1, a))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	t_start = Time.get_ticks_msec()
	_build()
	_fill_queue()
	total = queue.size()
	_next_tip()
	if not Motion.reduced():
		_sting()
	_load_step()

func _build() -> void:
	var vp := get_viewport_rect().size
	var bg := TextureRect.new()
	bg.texture = Assets.tex("res://assets/backgrounds/menu_estadio.webp")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.62, 0.45, 0.5, 0.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	create_tween().tween_property(bg, "modulate:a", 0.32, 1.2)
	if not Motion.reduced():
		Motion.stadium_beams(self)
	# logo na mesma posição do splash (emenda sem corte), depois "respira" com brilho
	logo = UI.tex(Assets.tex("res://assets/ui/logo_mobile.png"), Vector2(600, 252))
	logo.position = Vector2((vp.x - 600) / 2, vp.y * 0.2)
	logo.size = Vector2(600, 252)
	logo.pivot_offset = logo.size / 2
	add_child(logo)
	UI.when_ready(logo, func():
		var tw := logo.create_tween().set_loops()
		tw.tween_property(logo, "scale", Vector2(1.035, 1.035), 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(logo, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		Motion.shine(logo, 2.6, 0.45))
	# gramado-barra, herói e gol
	var ty := vp.y * 0.6
	track = Track.new()
	track.position = Vector2((vp.x - TRACK_W) / 2, ty)
	track.size = Vector2(TRACK_W, TRACK_H)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(track)
	goal = TextureRect.new()
	goal.texture = Assets.tex("res://assets/fx/intro/gol_lado.png")
	goal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	goal.size = Vector2(104, 120)
	goal.position = Vector2(track.position.x + TRACK_W - 70, ty + TRACK_H - 7 - 120)
	goal.pivot_offset = Vector2(10, 120)
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(goal)
	if HeroAnim.available():
		var ids: Array = []
		for h in Data.hero_list(): ids.append(String(h.id))
		var hid: String = String(ids[randi() % ids.size()]) if ids.size() > 0 else "M01"
		hero = HeroAnim.make(hid, [], "conduzir", 0.95)
		hero.set_number(true)
		hero.size = Vector2(200, 180)
		hero.foot = Vector2(0, 0)
		hero.position = Vector2(track.position.x, ty + TRACK_H - 8)
		add_child(hero)
	pct = UI.disp("0%", 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	pct.position = Vector2(0, ty + TRACK_H + 18)
	pct.size = Vector2(vp.x, 56)
	pct.pivot_offset = Vector2(vp.x / 2, 28)
	add_child(pct)
	stage_l = UI.label("", 22, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	stage_l.name = "Etapa"
	stage_l.position = Vector2(0, ty + TRACK_H + 74)
	stage_l.size = Vector2(vp.x, 30)
	stage_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_l)
	# dica do Hugo num cartão de vidro
	var card := PanelContainer.new()
	var st := UI.sb(Color(0.06, 0.03, 0.05, 0.78), Color(1, 1, 1, 0.12), 2, 22, 16)
	card.add_theme_stylebox_override("panel", st)
	card.position = Vector2(40, vp.y * 0.78)
	card.size = Vector2(vp.x - 80, 120)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	if not Motion.reduced():
		var cy := card.position.y
		card.position.y = cy + 60
		card.modulate.a = 0.0
		var ct := card.create_tween().set_parallel(true)
		ct.tween_property(card, "position:y", cy, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(STING_TIME * 0.8)
		ct.tween_property(card, "modulate:a", 1.0, 0.35).set_delay(STING_TIME * 0.8)
	var tipbox := HBoxContainer.new()
	tipbox.add_theme_constant_override("separation", 16)
	card.add_child(tipbox)
	var hugo := UI.tex(Assets.hugo("explicando"), Vector2(84, 84))
	hugo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tipbox.add_child(hugo)
	tip = UI.label("", 22, UI.MUTED)
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tipbox.add_child(tip)
	var foot := UI.label("HUGO GAME STUDIO  ·  v" + String(ProjectSettings.get_setting("application/config/version", "")), 18, Color(1, 1, 1, 0.45), true, HORIZONTAL_ALIGNMENT_CENTER)
	foot.position = Vector2(0, vp.y - 70)
	foot.size = Vector2(vp.x, 30)
	add_child(foot)

## Abertura da HUGO GAME STUDIO: fundo preto, o emblema entra com clarão, o nome do estúdio
## se abre letra por letra e "apresenta" aparece. Depois a cortina some e o logo do jogo bate.
func _sting() -> void:
	var vp := get_viewport_rect().size
	sting = Control.new()
	sting.name = "Abertura"
	sting.set_anchors_preset(Control.PRESET_FULL_RECT)
	sting.mouse_filter = Control.MOUSE_FILTER_STOP
	sting.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed): _end_sting(0.15))
	add_child(sting)
	var black := ColorRect.new()
	black.color = Color("#07040a")
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sting.add_child(black)
	var c := Vector2(vp.x / 2, vp.y * 0.42)
	Motion.rays(sting, c, 640, UI.RED, STING_TIME + 0.3, 0.35, 14)
	var em := TextureRect.new()
	em.texture = Assets.tex("res://assets/fx/intro/emblema_estudio.png")
	em.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	em.size = Vector2(272, 320)
	em.position = c - em.size / 2
	em.pivot_offset = em.size / 2
	em.scale = Vector2(0.4, 0.4)
	em.modulate.a = 0
	em.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sting.add_child(em)
	var name_l := UI.disp("HUGO GAME STUDIO", 50, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.position = Vector2(0, c.y + 180)
	name_l.size = Vector2(vp.x, 60)
	name_l.visible_ratio = 0.0
	sting.add_child(name_l)
	var sub := UI.label("apresenta", 24, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(0, c.y + 246)
	sub.size = Vector2(vp.x, 34)
	sub.modulate.a = 0
	sting.add_child(sub)
	var tw := em.create_tween()
	tw.tween_interval(0.08)
	tw.tween_callback(func():
		AudioManager.sfx("stinger")
		if is_instance_valid(sting): Motion.flare(sting, c, Color(1, 0.9, 0.8), 520, 0.45))
	tw.tween_property(em, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(em, "scale", Vector2(1.08, 1.08), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(em, "scale", Vector2.ONE, 0.18)
	var tn := name_l.create_tween()
	tn.tween_interval(0.3)
	tn.tween_property(name_l, "visible_ratio", 1.0, 0.35)
	tn.tween_callback(func():
		if is_instance_valid(sting): FX.sparkle(sting, Vector2(vp.x * 0.78, c.y + 196), UI.GOLD))
	tn.tween_property(sub, "modulate:a", 1.0, 0.2)
	# brilhos de 4 pontas (pixel art) piscando em volta do emblema
	var fz: Texture2D = Assets.tex("res://assets/fx/intro/faisca.png")
	var spots := [Vector2(-150, -120), Vector2(140, -150), Vector2(170, 60), Vector2(-165, 90)]
	for i in spots.size():
		var f := TextureRect.new()
		f.texture = fz
		f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		f.size = Vector2(36, 36)
		f.pivot_offset = f.size / 2
		f.position = c + (spots[i] as Vector2) - f.size / 2
		f.scale = Vector2.ZERO
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sting.add_child(f)
		var ft := f.create_tween()
		ft.tween_interval(0.35 + i * 0.12)
		ft.tween_property(f, "scale", Vector2(1.2, 1.2), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ft.parallel().tween_property(f, "rotation", PI / 4, 0.3)
		ft.tween_property(f, "scale", Vector2.ZERO, 0.22).set_ease(Tween.EASE_IN)
	var tend := sting.create_tween()
	tend.tween_interval(STING_TIME)
	tend.tween_callback(_end_sting.bind(0.3))

func _end_sting(t: float) -> void:
	if not is_instance_valid(sting) or sting.has_meta("ending"): return
	sting.set_meta("ending", true)
	sting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := sting.create_tween()
	tw.tween_property(sting, "modulate:a", 0.0, t)
	tw.tween_callback(sting.queue_free)
	# o logo do jogo "bate" quando a cortina abre
	if is_instance_valid(logo):
		logo.scale = Vector2(1.5, 1.5)
		logo.modulate.a = 0.0
		var lt := logo.create_tween().set_parallel(true)
		lt.tween_property(logo, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(t * 0.5)
		lt.tween_property(logo, "modulate:a", 1.0, 0.18).set_delay(t * 0.5)
		lt.chain().tween_callback(func():
			if not is_inside_tree(): return
			AudioManager.sfx("impact")
			Motion.ring(self, logo.position + logo.size / 2, UI.GOLD, 520, 0.5)
			FX.shake(logo, 6.0, 0.2))

## Tudo o que as primeiras telas usam: cenas, artes principais, rostos, escudos e sons.
func _fill_queue() -> void:
	for k in main.SCREENS:
		if k != "loading": queue.append(["scene", k])
	for p in ["res://assets/menu/key_art.webp", "res://assets/menu/faixa_corrida.webp", "res://assets/ui/logo.webp",
			"res://assets/news2/banner.webp", "res://assets/backgrounds/vestiario.webp", "res://assets/backgrounds/casa_familia.webp"]:
		queue.append(["tex", p])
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
	queue.append(["hd"])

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
		"hd": HeroAnim.warm_hd()

## Carrega em lotes pequenos por quadro: a animação continua fluida.
func _load_step() -> void:
	var last := Time.get_ticks_usec()
	while not queue.is_empty():
		var t0 := Time.get_ticks_usec()
		# lote proporcional ao quadro: em aparelho lento cada quadro já demora, então carrega mais
		# por quadro (até 40% dele) em vez de esticar o carregamento
		var budget := clampi(int((t0 - last) * 0.4), 6000, 30000)
		last = t0
		Assets.pinning = true   # v22.2: o pré-carregamento não é solto pelo Assets.trim()
		while not queue.is_empty() and Time.get_ticks_usec() - t0 < budget:
			_load_one(queue.pop_front())
			done += 1
		Assets.pinning = false
		_set_progress(float(done) / maxf(1.0, float(total)) * 0.9)
		await get_tree().process_frame
		if not is_inside_tree(): return
	# completa a barra no tempo mínimo da marca
	var left := MIN_TIME - (Time.get_ticks_msec() - t_start) / 1000.0
	var tw := create_tween()
	tw.tween_method(_set_progress, _p, 1.0, maxf(0.35, left)).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if not is_inside_tree(): return
	_finish()

func _set_progress(p: float) -> void:
	# a barra nunca volta e anda suave mesmo quando um lote pesado chega de uma vez
	_p = maxf(_p, clampf(p, 0, 1))
	if track == null: return
	track.p = _p
	track.queue_redraw()
	pct.text = "%d%%" % int(round(_p * 100))
	if hero:
		hero.position.x = track.position.x + 30 + (TRACK_W - 230) * _p
	_update_stage()
	for m in [25, 50, 75]:
		if _p * 100.0 >= m and not _marks.has(m):
			_marks[m] = true
			_milestone()

## v22.8: etapa do carregamento escrita embaixo da porcentagem (troca com um fade curto).
func _update_stage() -> void:
	var i := clampi(int(_p * 4.0), 0, 3) if _p < 0.999 else 4
	if i == _stage_i or stage_l == null: return
	_stage_i = i
	stage_l.text = STAGES[i] + ("" if i == 4 else "...")
	stage_l.modulate.a = 0.0
	create_tween().tween_property(stage_l, "modulate:a", 1.0, 0.25)

## v22.8: marco de 25/50/75%: sininho, a porcentagem pulsa e a frente da barra solta faíscas.
func _milestone() -> void:
	AudioManager.sfx("chime")
	if Motion.reduced() or pct == null: return
	pct.scale = Vector2(1.18, 1.18)
	pct.create_tween().tween_property(pct, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.sparkle(self, track.position + Vector2(TRACK_W * _p, 8), UI.GOLD)

## v22.8: o reflexo corre pela barra, flashes de câmera piscam na arquibancada do fundo e o herói
## levanta poeira de grama enquanto conduz. Tudo barato (poucos nós, que se apagam sozinhos).
func _process(dt: float) -> void:
	if Motion.reduced() or track == null or _finishing: return
	_t += dt
	track.gloss = fmod(_t * 0.7, 1.4) / 1.2 if fmod(_t * 0.7, 1.4) < 1.2 else -1.0
	track.queue_redraw()
	_flash_t -= dt
	if _flash_t <= 0.0:
		_flash_t = randf_range(0.06, 0.22)
		_camera_flash()
	_dust_t -= dt
	if _dust_t <= 0.0 and hero and _p < 0.99:
		_dust_t = 0.09
		_dust()

func _camera_flash() -> void:
	var vp := get_viewport_rect().size
	var f := ColorRect.new()
	f.color = Color(1, 1, 1, 0.0)
	var s := randf_range(3.0, 6.0)
	f.size = Vector2(s, s)
	f.position = Vector2(randf_range(10, vp.x - 10), randf_range(vp.y * 0.08, vp.y * 0.5))
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	move_child(f, 1)      # atrás do logo e da barra, na frente do fundo
	var tw := f.create_tween()
	tw.tween_property(f, "color:a", randf_range(0.55, 0.95), 0.03)
	tw.tween_property(f, "color:a", 0.0, 0.14)
	tw.tween_callback(f.queue_free)

func _dust() -> void:
	var d := ColorRect.new()
	d.color = [Color("#2f9a4c"), Color("#7ccf6a"), Color("#c9b98a")][randi() % 3]
	d.size = Vector2(5, 5)
	d.position = Vector2(hero.position.x + randf_range(-6, 6), track.position.y + TRACK_H - 12)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(d)
	var tw := d.create_tween().set_parallel(true)
	tw.tween_property(d, "position", d.position + Vector2(randf_range(-26, -10), randf_range(-16, -6)), 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(d, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(d.queue_free)

func _finish() -> void:
	if _finishing or not is_inside_tree() or main.current_name != "loading": return
	_finishing = true
	if is_instance_valid(sting): _end_sting(0.12)
	# o herói chuta e a bola entra no gol do fim da barra
	if hero and not Motion.reduced():
		hero.play("chutar")
		AudioManager.sfx("kick")
		var ball := TextureRect.new()
		ball.texture = Assets.tex("res://assets/fx/intro/bola_px.png")
		ball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ball.size = Vector2(22, 22)
		ball.pivot_offset = ball.size / 2
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var from := hero.position + Vector2(36, -16)
		var to := goal.position + Vector2(48, 74)
		ball.position = from
		ball.visible = false
		add_child(ball)
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_callback(func(): ball.visible = true)
		var fly := func(k: float):
			ball.position = from.lerp(to, k) + Vector2(0, -34 * sin(k * PI)) - ball.size / 2
			ball.rotation = k * 9.0
		tw.tween_method(fly, 0.0, 1.0, 0.22)
		tw.tween_callback(func():
			if not is_inside_tree(): return
			AudioManager.sfx("net")
			AudioManager.sfx("crowd_roar")
			Motion.flare(self, to, Color(1, 0.95, 0.8), 260, 0.35)
			FX.sparkle(self, to + Vector2(0, -30), UI.GOLD)
			var gt := goal.create_tween()
			gt.tween_property(goal, "scale", Vector2(1.12, 0.94), 0.07)
			gt.tween_property(goal, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK)
			hero.play("comemorar"))
		await tw.finished
		await get_tree().create_timer(0.3).timeout
	else:
		AudioManager.sfx("ok")
		await get_tree().create_timer(0.3).timeout
	if is_inside_tree() and main.current_name == "loading":
		main.show_menu()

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
