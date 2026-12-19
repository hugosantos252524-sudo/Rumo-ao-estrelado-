class_name LifeScene
extends GoalScene
## v20.8: cenas curtas (~2,5 s) da vida pessoal, no mesmo estilo das cenas de gol e de lesão.
##   convite   : o celular vibra no quarto e o envelope do convite salta da tela.
##   foi       : você chega ao compromisso (herói andando) e quem te convidou aparece feliz.
##   discussao : noite de chuva, nuvem com raio e o coração se parte ao meio.
##   pazes     : as duas metades do coração voltam a se encaixar, com brilho e corações.
## Sprites novos em pixel art: assets/fx/life (gerados por tools/life_fx_v208.py).
## Toque em qualquer lugar pula. Com "animações reduzidas" a cena não roda.

const DIR := "res://assets/fx/life/"
const PINK := Color("#ff5f7a")

## d: {title, sub, who, gid, hero, cols}
static func run(host: Control, kind: String, d: Dictionary) -> void:
	if Motion.reduced() or not is_instance_valid(host): return
	# uma cena por vez (dois momentos no mesmo dia não se empilham)
	if host.get_node_or_null("LifeScene") != null: return
	var sc := LifeScene.new()
	sc.name = "LifeScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	match kind:
		"convite": await sc._invite(d)
		"foi": await sc._went(d)
		"discussao": await sc._argument(d)
		"pazes": await sc._makeup(d)
	if is_instance_valid(sc): sc.queue_free()

## Cena que combina com o resultado de uma ação/momento (vazio = nenhuma).
static func kind_for(r: Dictionary) -> String:
	return String(r.get("scene", ""))

# ----------------------------------------------------------------- peças
static func sprite(name: String) -> Texture2D:
	return Assets.tex(DIR + name + ".png")

func _spr(stage: Control, name: String, sz: Vector2, center: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = sprite(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.size = sz
	t.position = center - sz / 2.0
	t.pivot_offset = sz / 2.0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(t)
	return t

static func _bg_for(who: String) -> String:
	match who:
		"love": return "namorada"
		"family": return "casa_familia"
	return "bairro"

static func _face(d: Dictionary, mood: String) -> Texture2D:
	var who := String(d.get("who", ""))
	if who == "love" and String(d.get("gid", "")) != "":
		return Assets.girl(String(d.gid), {"bom": "apaixonada", "ruim": "brava"}.get(mood, "feliz"))
	if who == "family": return Assets.life_icon("mae")
	return Assets.hero_face(String(d.get("hero", "")), "feliz" if mood == "bom" else "triste")

## Faixa de texto embaixo do título (o nome do compromisso, o motivo da briga...).
func _tag(stage: Control, txt: String, y: float, col: Color, delay: float) -> void:
	if txt == "": return
	var vp := get_viewport_rect().size
	var p := PanelContainer.new()
	var st := UI.sb(Color(0, 0, 0, 0.78), col, 0, 12, 16)
	st.border_width_left = 8
	p.add_theme_stylebox_override("panel", st)
	var l := UI.label(txt, UI.FS, Color.WHITE, true)
	l.custom_minimum_size.x = vp.x - 120
	p.add_child(l)
	p.position = Vector2(-vp.x, y)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(p)
	p.create_tween().tween_property(p, "position:x", 40.0, 0.32).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Corações (ou gotas) subindo/caindo sem parar até a cena sair.
func _drift(stage: Control, name: String, n: int, up: bool, sz: float, tint: Color = Color.WHITE) -> void:
	var vp := get_viewport_rect().size
	for i in n:
		var x := randf_range(0.04, 0.96) * vp.x
		var s := sz * randf_range(0.6, 1.2)
		var t := _spr(stage, name, Vector2(s, s), Vector2(x, vp.y * (1.08 if up else -0.08)))
		t.modulate = tint
		t.modulate.a = 0.0 if up else 0.85
		var dur := randf_range(1.1, 2.0) if up else randf_range(0.45, 0.8)
		var tw := t.create_tween().set_loops()
		tw.tween_interval(randf_range(0.0, 0.9) if i > 0 else 0.0)
		if up:
			tw.tween_property(t, "modulate:a", 0.9, 0.2)
			tw.parallel().tween_property(t, "position:y", vp.y * randf_range(0.15, 0.5), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(t, "position:x", t.position.x + randf_range(-60, 60), dur).set_trans(Tween.TRANS_SINE)
			tw.tween_property(t, "modulate:a", 0.0, 0.25)
			tw.tween_callback(func(): t.position.y = vp.y * 1.08)
		else:
			tw.tween_property(t, "position:y", vp.y * 1.05, dur).from(-s)

# ----------------------------------------------------------------- cenas
func _invite(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var stage := _base("quarto", Color(0.06, 0.02, 0.12, 0.55))
	var ph := _spr(stage, "celular", Vector2(240, 340), Vector2(vp.x / 2, vp.y * 1.2))
	var tw := ph.create_tween()
	tw.tween_property(ph, "position:y", vp.y * 0.42 - 170, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# vibra duas vezes
	for k in 2:
		tw.tween_callback(func(): AudioManager.sfx("message"))
		for j in 5:
			tw.tween_property(ph, "rotation", 0.09 if j % 2 == 0 else -0.09, 0.04)
		tw.tween_property(ph, "rotation", 0.0, 0.04)
		tw.tween_interval(0.12)
	# v26.0: o herói chega olhando o celular e comemora quando o convite aparece (abaixo dos textos)
	var me := _hero_walk_in(stage, d, vp.y * 0.17 / 115.0, vp.x * 0.28, vp.y * 0.935, 0.8, "frente")
	if not await _wait(0.95): return _out()
	if me != null and is_instance_valid(me):
		me.play("comemorar")
		me.create_tween().tween_callback(func():
			if is_instance_valid(me): me.play("bracos")).set_delay(HeroAnim.length_of("comemorar"))
	# o envelope salta da tela (os raios ficam atrás dele)
	Motion.rays(stage, Vector2(vp.x / 2, vp.y * 0.25), vp.x * 1.2, UI.GOLD, 2.0, 0.4, 12.0)
	var env := _spr(stage, "convite", Vector2(300, 280), Vector2(vp.x / 2, vp.y * 0.4))
	env.scale = Vector2(0.2, 0.2)
	env.modulate.a = 0.0
	var et := env.create_tween().set_parallel(true)
	et.tween_property(env, "position:y", vp.y * 0.25 - 140, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	et.tween_property(env, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	et.tween_property(env, "modulate:a", 1.0, 0.15)
	ph.create_tween().tween_property(ph, "modulate:a", 0.35, 0.3)
	AudioManager.sfx("sparkle")
	env.create_tween().tween_callback(func():
		if is_instance_valid(stage): FX.sparkle(stage, Vector2(vp.x / 2 + 120, vp.y * 0.18), UI.GOLD)).set_delay(0.35)
	_big_text(stage, "CONVITE!", vp.y * 0.47, UI.GOLD, Color("#5c0b17"), 120, 0.35)
	_tag(stage, String(d.get("title", "")), vp.y * 0.6, UI.GOLD, 0.5)
	_tag(stage, String(d.get("sub", "")), vp.y * 0.6 + 110, PINK, 0.65)
	if not await _wait(1.9): return _out()
	await _out()

func _went(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var who := String(d.get("who", ""))
	var stage := _base(_bg_for(who), Color(0.35, 0.16, 0.02, 0.22))
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return
	_hero_walk_in(stage, d, vp.y * 0.3 / 115.0, vp.x * 0.3, vp.y * 0.9, 0.9, "bracos")
	# quem te convidou aparece feliz, num quadro que pulsa
	var por := UI.portrait(_face(d, "bom"), 230, PINK if who == "love" else UI.GOLD)
	por.position = Vector2(vp.x * 0.62, vp.y * 0.5)
	por.pivot_offset = Vector2(125, 125)
	por.scale = Vector2.ZERO
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(por)
	var pt := por.create_tween()
	pt.tween_interval(0.75)
	pt.tween_callback(func(): AudioManager.sfx("ok"))
	pt.tween_property(por, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pt.tween_property(por, "scale", Vector2(1.05, 1.05), 0.4).set_trans(Tween.TRANS_SINE)
	pt.tween_property(por, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_SINE)
	if who == "love":
		_drift(stage, "coracao", 14, true, 56)
	else:
		por.create_tween().tween_callback(func():
			if is_instance_valid(stage): FX.confetti(stage, Vector2(vp.x / 2, vp.y * 0.3), 80)).set_delay(0.9)
		_drift(stage, "coracao", 6, true, 44, Color(1, 0.85, 0.55))
	_big_text(stage, "VOCÊ FOI!", vp.y * 0.16, UI.GOLD, Color("#5c0b17"), 120, 0.5)
	_tag(stage, String(d.get("title", "")), vp.y * 0.3, UI.GOLD, 0.7)
	if not await _wait(2.6): return _out()
	await _out()

## v26.0: herói parado de frente, azulado e "cabisbaixo" (balança devagar), que vira de costas
## aos 1,4 s. Ocupa o lugar do retrato triste (y 0,57–0,69), abaixo do título "DISCUSSÃO" (0,70).
func _sad_hero(stage: Control, d: Dictionary, vp: Vector2) -> HeroAnim:
	if not HeroAnim.available(): return null
	var me := HeroAnim.make(String(d.get("hero", "")), d.get("cols", [UI.RED, Color.BLACK]), "frente", vp.y * 0.14 / 115.0)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.mouse_filter = Control.MOUSE_FILTER_IGNORE
	me.foot = Vector2(vp.x * 0.84, vp.y * 0.69)
	me.modulate = Color(0.75, 0.8, 0.95, 0.0)
	stage.add_child(me)
	me.create_tween().tween_property(me, "modulate:a", 1.0, 0.25).set_delay(0.2)
	var sag := me.create_tween().set_loops(3)
	sag.tween_property(me, "foot:y", vp.y * 0.69 + 4.0, 0.3).set_trans(Tween.TRANS_SINE)
	sag.tween_property(me, "foot:y", vp.y * 0.69, 0.3).set_trans(Tween.TRANS_SINE)
	me.create_tween().tween_callback(func():
		if is_instance_valid(me): me.play("costas")).set_delay(1.4)
	return me

## Herói animado entra andando pela esquerda até `to_x` e termina na animação `end_anim`
## (v25.9: usado em "você foi" e em "pazes feitas"). Sem a folha de animação, a cena segue sem ele.
func _hero_walk_in(stage: Control, d: Dictionary, px: float, to_x: float, gy: float, dur: float, end_anim: String) -> HeroAnim:
	if not HeroAnim.available(): return null
	var vp := get_viewport_rect().size
	var me := HeroAnim.make(String(d.get("hero", "")), d.get("cols", [UI.RED, Color.BLACK]), "andar", px)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.mouse_filter = Control.MOUSE_FILTER_IGNORE
	me.foot = Vector2(-vp.x * 0.15, gy)
	stage.add_child(me)
	var mt := me.create_tween()
	mt.tween_property(me, "foot:x", to_x, dur)
	mt.tween_callback(func(): me.play(end_anim))
	return me

func _argument(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var stage := _base("cidade", Color(0.02, 0.04, 0.14, 0.62))
	AudioManager.sfx("heartbeat")
	_drift(stage, "gota", 34, false, 30, Color(0.8, 0.9, 1.0))
	var cloud := _spr(stage, "nuvem", Vector2(420, 245), Vector2(vp.x / 2, -140))
	cloud.create_tween().tween_property(cloud, "position:y", vp.y * 0.06, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# coração inteiro no centro
	var c := Vector2(vp.x / 2, vp.y * 0.42)
	var whole := _spr(stage, "coracao", Vector2(280, 280), c)
	whole.scale = Vector2(0.4, 0.4)
	var wt := whole.create_tween()
	wt.tween_property(whole, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	wt.tween_property(whole, "scale", Vector2(1.08, 1.08), 0.14)
	wt.tween_property(whole, "scale", Vector2.ONE, 0.14)
	if not await _wait(0.75): return _out()
	# raio: clarão, tremor e o coração parte
	var bolt := _spr(stage, "raio", Vector2(120, 180), Vector2(vp.x / 2 + 20, vp.y * 0.22))
	bolt.modulate.a = 0.0
	var bt := bolt.create_tween()
	bt.tween_property(bolt, "modulate:a", 1.0, 0.04)
	bt.tween_interval(0.12)
	bt.tween_property(bolt, "modulate:a", 0.0, 0.2)
	AudioManager.sfx("impact")
	FX.flash(stage, Color(0.85, 0.9, 1.0), 0.6, 0.35)
	FX.shake(stage, 14.0, 0.35)
	whole.visible = false
	for side in [-1, 1]:
		var half := _spr(stage, "coracao_esq" if side < 0 else "coracao_dir", Vector2(280, 280), c)
		var ht := half.create_tween().set_parallel(true)
		ht.tween_property(half, "position:x", half.position.x + side * 70.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ht.tween_property(half, "position:y", half.position.y + 40.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ht.tween_property(half, "rotation", side * 0.35, 0.5)
		ht.tween_property(half, "modulate", Color(0.75, 0.7, 0.8), 0.6)
	# os dois rostos, cada um de um lado
	var a := UI.portrait(_face(d, "ruim"), 150, UI.RED)
	a.position = Vector2(30, vp.y * 0.56)
	# v26.0: do lado direito, o próprio herói (frio, cabisbaixo), que depois vira de costas
	var faces: Array = [a]
	var me := _sad_hero(stage, d, vp)
	if me == null:
		var b := UI.portrait(Assets.hero_face(String(d.get("hero", "")), "triste"), 150, Color("#7a8ca8"))
		b.position = Vector2(vp.x - 200, vp.y * 0.56)
		faces.append(b)
	for p in faces:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.modulate.a = 0.0
		stage.add_child(p)
		p.create_tween().tween_property(p, "modulate:a", 1.0, 0.25).set_delay(0.2)
	_big_text(stage, "DISCUSSÃO", vp.y * 0.7, Color("#ff8a96"), Color("#2a0610"), 110, 0.25)
	_tag(stage, String(d.get("title", "")), vp.y * 0.8, UI.RED, 0.45)
	_tag(stage, String(d.get("sub", "")), vp.y * 0.8 + 100, Color("#7a8ca8"), 0.6)
	if not await _wait(2.3): return _out()
	await _out()

func _makeup(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var who := String(d.get("who", ""))
	var stage := _base(_bg_for(who), Color(0.4, 0.2, 0.05, 0.28))
	var c := Vector2(vp.x / 2, vp.y * 0.36)
	AudioManager.sfx("whoosh")   # v26.1: as metades do coração entram com som
	# v25.9: o herói chega enquanto o coração se junta e comemora no encaixe
	var me := _hero_walk_in(stage, d, vp.y * 0.17 / 115.0, vp.x * 0.22, vp.y * 0.705, 0.6, "comemorar")
	if me != null:
		me.create_tween().tween_callback(func():
			if is_instance_valid(me): me.play("bracos")).set_delay(0.6 + HeroAnim.length_of("comemorar"))
	var halves := []
	for side in [-1, 1]:
		var half := _spr(stage, "coracao_esq" if side < 0 else "coracao_dir", Vector2(300, 300), c + Vector2(side * vp.x * 0.45, 60))
		half.rotation = side * 0.5
		halves.append(half)
		var ht := half.create_tween().set_parallel(true)
		ht.tween_property(half, "position", c - Vector2(150, 150), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ht.tween_property(half, "rotation", 0.0, 0.6)
	if not await _wait(0.6): return _out()
	# encaixe: clarão, coração inteiro pulsando e raios dourados
	for h in halves: (h as Control).visible = false
	Motion.rays(stage, c, vp.x * 1.4, PINK, 2.0, 0.5, 14.0)
	var whole := _spr(stage, "coracao", Vector2(300, 300), c)
	AudioManager.sfx("sparkle")
	AudioManager.sfx("chime")   # v26.1: sino no encaixe (antes "ok", que embolava com o brilho)
	FX.flash(stage, Color(1, 0.9, 0.95), 0.5, 0.4)
	var wt := whole.create_tween().set_loops(3)
	wt.tween_property(whole, "scale", Vector2(1.12, 1.12), 0.22).set_trans(Tween.TRANS_SINE)
	wt.tween_property(whole, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)
	FX.sparkle(stage, c + Vector2(120, -110), UI.GOLD)
	FX.sparkle(stage, c + Vector2(-130, -60), Color.WHITE)
	_drift(stage, "coracao", 10, true, 48)
	var por := UI.portrait(_face(d, "bom"), 170, PINK if who == "love" else UI.GOLD)
	por.position = Vector2(vp.x / 2 - 95, vp.y * 0.53)
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	por.modulate.a = 0.0
	stage.add_child(por)
	por.create_tween().tween_property(por, "modulate:a", 1.0, 0.25).set_delay(0.15)
	_big_text(stage, "PAZES FEITAS!", vp.y * 0.12, Color.WHITE, Color("#b0123a"), 104, 0.1)
	_tag(stage, String(d.get("title", "")), vp.y * 0.74, PINK, 0.35)
	if not await _wait(2.0): return _out()
	await _out()
