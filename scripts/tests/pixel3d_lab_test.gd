extends Node
## Testes do PIXEL 3D GOAL LAB (Fase 01). Roda com tela (xvfb): o laboratório desenha em 3D.
##   xvfb-run -a godot --path . --resolution 720x1280 res://scenes/tests/pixel3d_lab_test.tscn
## Capturas em user://shots_p3d/. Medidas de FPS em user://shots_p3d/medidas.json.
## Confere também que nada da carreira muda: saves, configurações e Engine.time_scale.

const OUT := "user://shots_p3d"
var lab: Control
var fails := 0
var checks := 0
var shots := 0
var metrics := {}

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, n])
	shots += 1

func frames(n: int) -> void:
	for _i in n: await get_tree().process_frame

func wait_stage(s: String, limit := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while lab.stage != s and Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().process_frame
	return lab.stage == s

## Assinatura dos saves e das configurações (o laboratório não pode mexer em nada disso).
func _career_sig() -> String:
	var parts := []
	for dir_path in ["user://saves", "user://"]:
		var d := DirAccess.open(dir_path)
		if d == null: continue
		for f in d.get_files():
			if f.ends_with(".json") or f.ends_with(".cfg") or f.ends_with(".bak") or f.ends_with(".tmp"):
				var full: String = String(dir_path).path_join(f)
				parts.append(f + ":" + FileAccess.get_md5(full))
	parts.sort()
	var sm := get_node_or_null("/root/SaveManager")
	if sm: parts.append(JSON.stringify(sm.settings))
	return "|".join(parts)

## Gesto simulado: mouse (que o projeto converte em toque) ou toque direto.
func gesture(target: Vector3, dur: float, touch: bool, bend := 0.0) -> void:
	var a: Vector2 = lab.screen_of(lab.ball.global_position) + Vector2(0, 30)
	var b: Vector2 = lab.screen_of(target)
	var n := 8
	var perp := Vector2(-(b - a).y, (b - a).x).normalized()
	_press(a, true, touch)
	await frames(1)
	for i in range(1, n + 1):
		var k := float(i) / n
		var p := a.lerp(b, k) + perp * bend * sin(k * PI)
		_move(p, touch, p - a.lerp(b, float(i - 1) / n))
		await get_tree().create_timer(dur / n).timeout
	_press(b, false, touch)
	await frames(2)

func _press(p: Vector2, down: bool, touch: bool) -> void:
	if touch:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p
		e.pressed = down
		Input.parse_input_event(e)
	else:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.position = p
		m.global_position = p
		m.pressed = down
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(m)

func _move(p: Vector2, touch: bool, rel: Vector2) -> void:
	if touch:
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = p
		e.relative = rel
		Input.parse_input_event(e)
	else:
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		m.relative = rel
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)

## Até a etapa C (swipe), pulando a apresentação se pedido.
func to_swipe(skip_intro: bool) -> bool:
	lab.restart()
	await frames(2)
	lab.start()
	if skip_intro:
		await frames(3)
		lab.skip()
	return await wait_stage("C", 10.0)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var sig0 := _career_sig()
	var nodes0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("== PIXEL 3D GOAL LAB (Fase 01)")
	var t_open := Time.get_ticks_msec()
	lab = load("res://scenes/labs/pixel3d_goal_lab.tscn").instantiate()
	add_child(lab)
	await frames(4)
	ok(lab.is_inside_tree() and lab.world != null and lab.shooter != null and lab.keeper != null and lab.ball != null, "laboratório abre com campo, atacante, goleiro e bola", "%d ms" % (Time.get_ticks_msec() - t_open))
	lab.seed_value = 7
	lab.dev = true
	lab._refresh_buttons()
	# cena 3D de verdade: modelos com articulações, bola esférica, gol, rede e torcida
	ok(lab.shooter.j.size() >= 11 and lab.shooter.ap.has_animation("idle") and lab.shooter.ap.has_animation("preparo") and lab.shooter.ap.has_animation("corrida")
		and lab.shooter.ap.has_animation("chute") and lab.shooter.ap.has_animation("comemora"), "atacante 3D com as cinco animações (parado, preparo, corrida, chute, comemoração)")
	var gk_anims := ["espera", "preparo", "mergulho_esq", "mergulho_dir", "rasteira_esq", "alta", "espalmada_esq", "comemora"]
	var all_gk := true
	for a in gk_anims: all_gk = all_gk and lab.keeper.ap.has_animation(a)
	ok(all_gk, "goleiro 3D com espera, preparo, mergulhos, rasteira, alta, espalmada e comemoração")
	ok(lab.world.crowd.multimesh.instance_count > 1000 and lab.world.net != null, "estádio com torcida instanciada (MultiMesh) e rede", str(lab.world.crowd.multimesh.instance_count))
	ok(lab.svc.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and lab.svc.stretch and lab.sv.size.x <= 260, "imagem em baixa resolução ampliada sem suavização (pixel 3D)", "%dx%d" % [lab.sv.size.x, lab.sv.size.y])
	ok(String(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility", "renderizador global continua GL Compatibility")
	await frames(30)
	await snap("01_abertura_pronto")

	# --- perfis e desempenho (cena parada, câmera girando) ---
	for pn in ["EQUILIBRADO", "ECONOMICO"]:
		lab.set_profile(pn)
		await frames(10)
		var m: Dictionary = await lab.measure(3.0)
		metrics[pn] = {"fps": snappedf(float(m.fps), 0.1), "pior_quadro_ms": snappedf(float(m.worst_ms), 0.1), "render": "%dx%d" % [lab.sv.size.x, lab.sv.size.y],
			"chamadas_de_desenho": int(m.draw_calls)}
		print("  medida %s: %.1f FPS, pior quadro %.1f ms, render %dx%d, %d chamadas" % [pn, float(m.fps), float(m.worst_ms), lab.sv.size.x, lab.sv.size.y, int(m.draw_calls)])
	ok(metrics.EQUILIBRADO.render == "240x426" or metrics.EQUILIBRADO.render == "240x427", "perfil equilibrado renderiza em 240x427", String(metrics.EQUILIBRADO.render))
	ok(metrics.ECONOMICO.render == "180x320", "perfil econômico renderiza em 180x320", String(metrics.ECONOMICO.render))
	ok(int(metrics.ECONOMICO.chamadas_de_desenho) < int(metrics.EQUILIBRADO.chamadas_de_desenho), "perfil econômico desenha menos (sem contorno e sem brilho)", "%d < %d" % [int(metrics.ECONOMICO.chamadas_de_desenho), int(metrics.EQUILIBRADO.chamadas_de_desenho)])
	await snap("02_perfil_economico")
	lab.set_profile("EQUILIBRADO")

	# --- sequência completa com GOL (mouse) ---
	lab.restart()
	await frames(2)
	lab.start()
	await get_tree().create_timer(1.0).timeout
	ok(lab.stage == "A", "etapa A: aproximação começa", lab.stage)
	await snap("03_etapa_A_aproximacao")
	ok(await wait_stage("B", 4.0), "etapa B: preparação")
	await get_tree().create_timer(0.6).timeout
	await snap("04_etapa_B_preparacao")
	ok(await wait_stage("C", 5.0), "etapa C: espera o swipe")
	# mira durante o gesto (captura no meio do gesto)
	var corner := Vector3(-3.0, 2.0, 0)
	var a0: Vector2 = lab.screen_of(lab.ball.global_position) + Vector2(0, 30)
	var b0: Vector2 = lab.screen_of(corner)
	_press(a0, true, false)
	await frames(1)
	for i in range(1, 6):
		_move(a0.lerp(b0, i / 8.0), false, (b0 - a0) / 8.0)
		await get_tree().create_timer(0.015).timeout
	await frames(2)
	ok(lab._reticle.visible and lab._preview.visible and lab._power_bg.visible, "durante o gesto aparecem a mira no gol, a trajetória e a força")
	await snap("05_etapa_C_mira")
	for i in range(6, 9):
		_move(a0.lerp(b0, i / 8.0), false, (b0 - a0) / 8.0)
		await get_tree().create_timer(0.015).timeout
	_press(b0, false, false)
	await frames(2)
	ok(lab.stage == "D" and lab.shot.get("valid", false), "swipe com mouse vira chute", "%s força %.2f" % [lab.stage, float(lab.shot.get("power", 0.0))])
	var tgt: Vector3 = lab.shot.get("target", Vector3.ZERO)
	ok(tgt.x < -2.0 and tgt.y > 1.2, "a mira segue o fim do gesto (canto superior esquerdo)", "%.2f, %.2f" % [tgt.x, tgt.y])
	var t_l := Time.get_ticks_msec()
	while not lab._launched and Time.get_ticks_msec() - t_l < 3000: await get_tree().process_frame
	await get_tree().create_timer(0.12).timeout
	await snap("06_etapa_D_chute")
	var slow_seen := 1.0
	var t_r := Time.get_ticks_msec()
	while lab.result == "" and Time.get_ticks_msec() - t_r < 8000:
		await get_tree().process_frame
		slow_seen = minf(slow_seen, lab.time_k)
		if lab.result == "" and lab.ball.position.z < 1.2 and lab.ball.position.z > 0.2 and shots < 8: await snap("07_bola_chegando")
	ok(lab.result == "GOL", "chute forte no ângulo vira GOL", "%s · %s" % [lab.result, lab.result_detail])
	ok(slow_seen < 0.6, "câmera lenta no momento do gol (local, sem Engine.time_scale)", "%.2f" % slow_seen)
	ok(Engine.time_scale == 1.0, "Engine.time_scale continua 1")
	await get_tree().create_timer(0.35).timeout
	await snap("08_etapa_E_gol_rede")
	ok("net" in lab.events and lab.world._net_amp > 0.0 or "net" in lab.events, "a bola estufa a rede", str(lab.events))
	ok(await wait_stage("F", 4.0), "etapa F: comemoração")
	await get_tree().create_timer(1.3).timeout
	await snap("09_etapa_F_comemoracao")
	ok(await wait_stage("FIM", 6.0), "lance termina sozinho", lab.stage)
	ok(lab._banner.visible and lab._banner.text == "GOL!", "resultado na tela", lab._banner.text)

	# --- DEFESA (toque direto) ---
	ok(await to_swipe(true), "pular a apresentação leva direto ao swipe")
	await gesture(Vector3(0.4, 1.0, 0), 0.5, true)
	ok(lab.stage == "D", "swipe com toque vira chute", lab.stage)
	t_r = Time.get_ticks_msec()
	var keeper_moved := 0.0
	var k0: Vector3 = lab.keeper.position
	while lab.result == "" and Time.get_ticks_msec() - t_r < 8000:
		await get_tree().process_frame
		keeper_moved = maxf(keeper_moved, lab.keeper.position.distance_to(k0))
	ok(lab.result == "DEFESA", "chute fraco no meio: DEFESA", "%s · %s" % [lab.result, lab.result_detail])
	await get_tree().create_timer(0.3).timeout
	await snap("10_defesa")
	await wait_stage("F", 4.0)
	await get_tree().create_timer(1.0).timeout
	await snap("11_goleiro_comemora")
	await wait_stage("FIM", 6.0)

	# --- mergulho do goleiro (chute no canto baixo, à meia força) ---
	ok(await to_swipe(true), "de novo no swipe")
	await gesture(Vector3(2.9, 0.4, 0), 0.32, true)
	t_r = Time.get_ticks_msec()
	var dove := false
	var max_roll := 0.0
	while lab.result == "" and Time.get_ticks_msec() - t_r < 8000:
		await get_tree().process_frame
		max_roll = maxf(max_roll, absf(lab.keeper.rotation.z))
		if String(lab._gk.get("kind", "")) == "dive": dove = true
	ok(dove and max_roll > 0.6, "goleiro reage à trajetória e mergulha no canto", "giro %.2f · %s" % [max_roll, lab.result])
	await snap("12_mergulho_" + lab.result.to_lower())
	lab.skip()
	await wait_stage("FIM", 4.0)

	# --- ERRO (bem para fora) ---
	ok(await to_swipe(true), "swipe pronto para o chute para fora")
	await gesture(Vector3(6.4, 1.1, 0), 0.28, true)
	t_r = Time.get_ticks_msec()
	while lab.result == "" and Time.get_ticks_msec() - t_r < 8000: await get_tree().process_frame
	ok(lab.result == "ERRO", "chute para fora: ERRO", "%s · %s" % [lab.result, lab.result_detail])
	await get_tree().create_timer(0.3).timeout
	await snap("13_erro")
	lab.skip()
	await wait_stage("FIM", 4.0)

	# --- gesto inválido (para baixo) não chuta ---
	ok(await to_swipe(true), "swipe pronto para o gesto inválido")
	var bp: Vector2 = lab.screen_of(lab.ball.global_position)
	var r_bad: Dictionary = lab.swipe(PackedVector2Array([bp, bp + Vector2(40, 120)]), 0.2)
	ok(not bool(r_bad.valid) and lab.stage == "C", "gesto para baixo não chuta e explica", String(r_bad.reason))

	# --- pular cena: mesmo resultado, na hora ---
	var g_pts := PackedVector2Array()
	var ga: Vector2 = lab.screen_of(lab.ball.global_position) + Vector2(0, 30)
	var gb: Vector2 = lab.screen_of(Vector3(-2.6, 1.6, 0))
	for i in 9: g_pts.append(ga.lerp(gb, i / 8.0))
	lab.seed_value = 11
	ok(await to_swipe(true), "swipe pronto (referência sem pular)")
	lab.swipe(g_pts, 0.16)
	t_r = Time.get_ticks_msec()
	while lab.result == "" and Time.get_ticks_msec() - t_r < 8000: await get_tree().process_frame
	var ref_res: String = lab.result
	var ref_det: String = lab.result_detail
	lab.skip()
	await wait_stage("FIM", 4.0)
	ok(await to_swipe(true), "swipe pronto (mesmo gesto, pulando)")
	lab.swipe(g_pts, 0.16)
	await frames(2)
	var t_s := Time.get_ticks_msec()
	lab.skip()
	await frames(2)
	ok(lab.stage == "FIM" and lab.result == ref_res and lab.result_detail == ref_det, "PULAR CENA termina o lance na hora com o mesmo resultado", "%s/%s · %d ms" % [lab.result, ref_res, Time.get_ticks_msec() - t_s])
	ok((lab._btn.skip as Button).disabled and not (lab._btn.start as Button).disabled, "no fim: PULAR desligado, INICIAR ligado")

	# --- animações reduzidas ---
	lab.set_reduced(true)
	lab.seed_value = 7
	var t_red := Time.get_ticks_msec()
	ok(await to_swipe(false), "animações reduzidas: apresentação curta até o swipe")
	var intro_ms := Time.get_ticks_msec() - t_red
	ok(intro_ms < 3500, "apresentação reduzida dura pouco", "%d ms" % intro_ms)
	await gesture(Vector3(-3.0, 2.0, 0), 0.12, true)
	var min_k := 1.0
	var shake_max := 0.0
	t_r = Time.get_ticks_msec()
	while lab.stage != "FIM" and Time.get_ticks_msec() - t_r < 10000:
		await get_tree().process_frame
		min_k = minf(min_k, lab.time_k)
		shake_max = maxf(shake_max, lab._shake)
	var confetti := 0
	for f in lab._fx:
		if is_instance_valid(f) and f.amount >= 40: confetti += 1
	ok(min_k == 1.0 and shake_max == 0.0 and confetti == 0, "reduzidas: sem câmera lenta, sem tremor e sem confete", "k %.2f · tremor %.2f · %s" % [min_k, shake_max, lab.result])
	await snap("14_reduzidas_fim")
	lab.set_reduced(false)

	# --- uniforme, câmera, interface ---
	var c_before: Color = lab.shooter.kit.shirt
	lab.cycle_kit()
	ok(lab.shooter.kit.shirt != c_before, "MUDAR UNIFORME troca as cores do clube", String(lab.KITS[lab.kit_i].name))
	lab.cycle_kit()
	lab.cycle_kit()
	lab.cycle_camera()
	ok(await to_swipe(true), "swipe com a câmera TV")
	await get_tree().create_timer(0.3).timeout
	await snap("15_camera_tv_uniforme")
	lab.cycle_camera()
	lab.restart()
	await frames(5)
	await snap("16_camera_baixa_pronto")
	lab.cycle_camera()
	var ok_ui := true
	for k in lab._btn:
		var b: Button = lab._btn[k]
		var r := b.get_global_rect()
		if r.size.y < 60 or r.position.x < 0 or r.end.x > 721 or r.end.y > 1281: ok_ui = false
	ok(ok_ui, "oito botões dentro da tela vertical, com altura de toque")
	# tela estreita (celular 9:20)
	get_window().size = Vector2i(540, 1200)
	await frames(6)
	var ok_narrow := true
	for k in lab._btn:
		var r2: Rect2 = (lab._btn[k] as Button).get_global_rect()
		if r2.end.x > lab.size.x + 1 or r2.size.x < 60: ok_narrow = false
	ok(ok_narrow, "botões cabem numa tela mais estreita", "%dx%d" % [int(lab.size.x), int(lab.size.y)])
	await snap("17_tela_estreita")
	get_window().size = Vector2i(720, 1280)
	await frames(4)

	# --- carreira intacta e limpeza ---
	ok(_career_sig() == sig0, "saves e configurações da carreira não mudaram")
	ok(Engine.time_scale == 1.0, "Engine.time_scale continua 1 no fim")
	lab.queue_free()
	lab = null
	await frames(10)
	var nodes1 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans1 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	ok(nodes1 <= nodes0 + 2 and orphans1 <= orphans0, "fechar o laboratório libera os nós (sem órfãos)", "nós %d -> %d · órfãos %d -> %d" % [nodes0, nodes1, orphans0, orphans1])
	metrics["condicoes"] = "xvfb + Mesa llvmpipe (renderização por software, CPU), 720x1280; NÃO representa um celular"
	var f := FileAccess.open(OUT + "/medidas.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(metrics, "  "))
	f.close()
	print("PIXEL3D: %d verificações, %d capturas, %d falha(s)" % [checks, shots, fails])
	get_tree().quit(1 if fails > 0 else 0)
