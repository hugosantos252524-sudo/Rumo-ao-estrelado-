extends Node
## v21.5: capturas e checagens das animações novas do herói (as 15 folhas enviadas).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/hd_anim_shots.tscn
## 1) folha de contato: cada animação nova em 3 quadros, com o uniforme original e com as cores
##    de outro clube (confere a troca de cor pela máscara);
## 2) a cena do gol com cada variante (cabeceio, cabeceio alto, peixinho, colocado, voleio,
##    bicicleta) no quadro do contato;
## 3) os momentos de desarme e drible com as animações novas.

const OUT := "user://shots_hd"
var n := 0
var ok := 0
var fails: Array = []
var host: Control

func _check(c: bool, nm: String) -> void:
	if c: ok += 1
	else:
		fails.append(nm)
		print("HD FALHA: ", nm)

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	host = Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var bg := ColorRect.new()
	bg.color = Color("#1d5a2c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(bg)
	await get_tree().process_frame
	# --- checagens de dados
	_check(HeroAnim.hd_ready(), "atlas novo carregado")
	var names := ["cabeceio_alto", "cabeceio_hd", "interceptar", "carrinho_hd", "peixinho", "bicicleta", "voleio", "colocado", "elastico", "pedalada", "proteger", "correr_costas", "correr_frente", "arrancada", "pose"]
	var miss := 0
	for nm in names:
		if not HeroAnim.has_anim(nm): miss += 1
	_check(miss == 0, "15 animações novas (%d faltando)" % miss)
	_check(HeroAnim.has_anim("chutar") and HeroAnim.has_anim("cabeceio") and HeroAnim.has_anim("lesao"), "animações antigas continuam")
	var hits_ok := true
	for nm in names:
		var a: Dictionary = HeroAnim.meta().anims[nm]
		if a.has("hit") and (int(a.hit) < 0 or int(a.hit) >= (a.frames as Array).size()): hits_ok = false
	_check(hits_ok, "quadro do contato dentro da animação")
	# tamanho na tela: a altura das poses novas fica perto da do andar (k igualado)
	var walk_h := _screen_h("andar", 0)
	var worst := 0.0
	for nm in ["correr_frente", "correr_costas", "colocado", "elastico", "proteger", "arrancada", "pose"]:
		worst = maxf(worst, absf(_screen_h(nm, 0) / walk_h - 1.0))
	print("HD diferença máxima de altura: %.0f%%" % (worst * 100.0))
	_check(worst < 0.2, "altura parecida com a do andar (%.0f%%)" % (worst * 100.0))
	# --- 1) folhas de contato
	var cols := [[], [Color("#1f4fc4"), Color("#f2f2f2")], [Color("#f2c200"), Color("#1d7a3a")]]
	var page := 0
	for chunk in [names.slice(0, 5), names.slice(5, 10), names.slice(10, 15)]:
		var nodes: Array = []
		for r in chunk.size():
			var nm := String(chunk[r])
			var fr: Array = HeroAnim.meta().anims[nm].frames
			for c in 3:
				var fi: int = 0 if fr.size() == 1 else [0, fr.size() / 2, int(HeroAnim.meta().anims[nm].get("hit", fr.size() - 1))][c]
				var h := HeroAnim.make("M01" if c < 2 else "M05", cols[c], nm, 1.6)
				h.set_anchors_preset(Control.PRESET_FULL_RECT)
				h.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				h.foot = Vector2(120 + c * 240, 230 + r * 245)
				h.hold(nm, fi)
				host.add_child(h)
				nodes.append(h)
			var lb := Label.new()
			lb.text = nm
			lb.position = Vector2(8, 4 + r * 245)
			lb.add_theme_font_size_override("font_size", 22)
			host.add_child(lb)
			nodes.append(lb)
		await get_tree().create_timer(0.2).timeout
		await _shot("folha_%d" % page)
		page += 1
		for x in nodes: x.queue_free()
		await get_tree().process_frame
	# troca de cor: um quadro do carrinho com uniforme azul não pode continuar vermelho
	_check(await _kit_changes(), "uniforme troca de cor no atlas novo")
	# --- 2) cena do gol com cada variante, no quadro do contato
	var vp := get_viewport().get_visible_rect().size
	for nm in ["cabeceio_hd", "cabeceio_alto", "peixinho", "colocado", "voleio", "bicicleta"]:
		var gs := GoalScene.new()
		gs.set_anchors_preset(Control.PRESET_FULL_RECT)
		gs.size = vp
		host.add_child(gs)
		var res := [null]
		get_tree().create_timer(0.01).timeout.connect(func(): res[0] = await gs._shot_hd("M01", vp, Color("#c4182c"), Color("#0b0709"), nm))
		var ht := HeroAnim.hit_time(nm)
		await get_tree().create_timer(ht + 0.12).timeout
		await _shot("gol_%s" % nm)
		var t0 := Time.get_ticks_msec()
		while res[0] == null and Time.get_ticks_msec() - t0 < 4000: await get_tree().process_frame
		_check(res[0] == true, "cena %s termina sozinha" % nm)
		gs.queue_free()
		await get_tree().process_frame
	# --- 3) desarme e drible
	for pair in [["desarme", "carrinho_hd"], ["desarme", "interceptar"], ["drible", "elastico"], ["drible", "pedalada"], ["drible", "proteger"]]:
		var gs2 := GoalScene.new()
		gs2.set_anchors_preset(Control.PRESET_FULL_RECT)
		gs2.size = vp
		gs2._moment_anim_name = String(pair[1])
		host.add_child(gs2)
		var done := [false]
		get_tree().create_timer(0.01).timeout.connect(func():
			await gs2._moment(String(pair[0]), "M02", 61, "Teste", [Color("#1f4fc4"), Color("#f2f2f2")])
			done[0] = true)
		await get_tree().create_timer(HeroAnim.hit_time(String(pair[1])) + 0.2).timeout
		await _shot("lance_%s" % pair[1])
		var t1 := Time.get_ticks_msec()
		while not done[0] and Time.get_ticks_msec() - t1 < 6000: await get_tree().process_frame
		_check(done[0], "lance %s termina" % pair[1])
		if is_instance_valid(gs2): gs2.queue_free()
		await get_tree().process_frame
	print("HD ok %d falhas %d capturas %d" % [ok, fails.size(), n])
	get_tree().quit(0 if fails.is_empty() else 1)

func _screen_h(nm: String, fi: int) -> float:
	var a: Dictionary = HeroAnim.meta().anims[nm]
	var f: Array = HeroAnim.meta().frames[String((a.frames as Array)[fi])]
	return float(f[5]) * float(a.get("k", 1.0))

func _kit_changes() -> bool:
	var imgs: Array = []
	for cs in [[], [Color("#1f4fc4"), Color("#f2f2f2")]]:
		var h := HeroAnim.make("M01", cs, "carrinho_hd", 2.0)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.foot = Vector2(360, 700)
		h.hold("carrinho_hd", 0)
		host.add_child(h)
		await get_tree().create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		imgs.append(get_viewport().get_texture().get_image())
		h.queue_free()
		await get_tree().process_frame
	# conta pixels vermelhos fortes nas duas versões
	var reds := [0, 0]
	for i in 2:
		var im: Image = imgs[i]
		for y in range(400, 760, 3):
			for x in range(160, 560, 3):
				var c := im.get_pixel(x, y)
				if c.r > 0.45 and c.g < 0.2 and c.b < 0.2: reds[i] += 1
	print("HD pixels vermelhos: original %d, azul %d" % reds)
	return reds[0] > 200 and reds[1] < reds[0] * 0.4

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
	n += 1
