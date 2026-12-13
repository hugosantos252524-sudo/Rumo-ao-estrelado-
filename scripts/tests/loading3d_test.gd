extends Node
## v23.1 TELA DE CARREGAMENTO 3D. Duas partes:
##  A) o palco 3D sozinho: ciclo de 9 s quadro a quadro (jogador e bola no quadro, chute com física,
##     sem salto de posição no laço, fim com braços cruzados);
##  B) a tela de verdade dentro do main: barra só com progresso real (nunca à frente, nunca volta),
##     sem espera artificial depois do fim, chega ao menu, telas pré-carregadas, volta para a anterior.
## Com "shots" (sob xvfb) também salva capturas de cada segundo do ciclo.
var ok := 0
var fail := 0
var shots := false
var out_dir := "user://loading3d_shots"

func check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else:
		fail += 1
		print("FAIL ", msg, ("  (" + extra + ")") if extra != "" else "")

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "shots": shots = true
		if a.begins_with("out="): out_dir = a.substr(4)
	if shots: DirAccess.make_dir_recursive_absolute(out_dir)
	get_tree().root.size = Vector2i(720, 1280)
	await get_tree().process_frame
	await _stage_part()
	await _screen_part()
	print("LOADING3D ok=%d fail=%d" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)

func _snap(n: String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])

# ---------------------------------------------------------------- A) palco

func _stage_part() -> void:
	var t0 := Time.get_ticks_usec()
	var st := LoadingStage3D.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(st)
	await get_tree().process_frame
	print("LOADING3D montagem do palco %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	check(st.hero != null and st.world != null and st.ball != null and st.cam != null, "palco com jogador, estádio, bola e câmera")
	check(st.world.crowd != null and st.world.crowd_total > 0, "estádio com torcida")
	check(st.hero.ap.has_animation("ld_cruza") and st.hero.ap.has_animation("ld_olha") and st.hero.ap.has_animation("ld_olha_gol"), "animações novas na biblioteca")
	check(st.dist > 1.5 and st.dist < 6.0, "corrida curta", "%.2f m" % st.dist)
	st.set_process(false)
	var dt := 1.0 / 60.0
	var last_pos := st.hero.position
	var max_jump := 0.0
	var off_hero := 0
	var off_ball := 0
	var frames := 0
	var anims := {}
	var ball_z_at_hit := 0.0
	var ball_far := false
	var hit_dist := 99.0
	var shot_i := 0
	var cpu := 0
	var slide := 0.0
	var moved := 0.0
	var prev_foot := ""
	var prev_fp := Vector3.ZERO
	for f in int(LoadingStage3D.CYCLE * 2.0 / dt) + 2:
		var c0 := Time.get_ticks_usec()
		st.step(dt)
		cpu += Time.get_ticks_usec() - c0
		frames += 1
		anims[st._anim] = true
		var jump := st.hero.position.distance_to(last_pos)
		max_jump = maxf(max_jump, jump)
		# deslizamento: o pé mais baixo (apoio) não deve correr pelo chão enquanto o corpo anda
		if st.loops == 0 and st.t > LoadingStage3D.T_WALK + 0.3 and st.t < LoadingStage3D.T_KICK - 0.15:
			# Fase 7: ponto de apoio = meio da sola; só conta com o pé no chão (na fase de voo da
			# corrida os dois pés estão no ar e nenhum é "de apoio")
			var fl: Vector3 = (st.hero.j.shin_l as Node3D).global_transform * P3DRig.SOLE
			var fr: Vector3 = (st.hero.j.shin_r as Node3D).global_transform * P3DRig.SOLE
			var low := "l" if fl.y < fr.y else "r"
			var fp: Vector3 = fl if low == "l" else fr
			if fp.y > P3DRig.GROUND_Y + 0.008: low = ""    # mesmo critério do gait_test (8 mm)
			if low != "" and low == prev_foot:
				slide += Vector2(fp.x - prev_fp.x, fp.z - prev_fp.z).length()
				moved += jump
			prev_foot = low
			prev_fp = fp
		last_pos = st.hero.position
		var chest := st.hero.global_position + Vector3(0, 1.1, 0)
		if not st.on_screen(chest, 0.06) or not st.on_screen(st.hero.global_position + Vector3(0, 0.05, 0), 0.02): off_hero += 1
		if st.t < LoadingStage3D.T_HIT - 0.05 and st.ball.visible and not st.on_screen(st.ball.global_position, 0.0): off_ball += 1
		if st.loops == 0 and absf(st.t - LoadingStage3D.T_HIT) < dt * 0.6:
			ball_z_at_hit = st.ball.position.z
			# o pé de apoio (posição do jogador) está ao lado da bola na hora do contato
			hit_dist = Vector2(st.hero.position.x, st.hero.position.z).distance_to(Vector2(st.ball.position.x, st.ball.position.z))
		if st.loops == 0 and st.t > LoadingStage3D.T_HIT + 0.6 and st.ball.position.z > ball_z_at_hit + 6.0: ball_far = true
		if shots and st.loops == 0 and st.t >= float(shot_i) + 0.5 and shot_i < 9:
			shot_i += 1
			await _snap("ciclo_%d" % shot_i)
	print("LOADING3D palco: %.3f ms por quadro (CPU), corrida %.2f m, contato a %.2f m da bola" % [cpu / 1000.0 / frames, st.dist, hit_dist])
	check(st.loops == 2 and st.kicks == 2, "dois ciclos completos, dois chutes", "%d ciclos, %d chutes" % [st.loops, st.kicks])
	print("LOADING3D deslizamento do pé de apoio: %.0f%% do caminho andado (%.2f m em %.2f m)" % [slide / maxf(moved, 0.001) * 100.0, slide, moved])
	# Fase 7 (Visual Upgrade 2.0): virou critério de aprovação (era só medida até a v23.6)
	check(moved > 0.5 and slide / maxf(moved, 0.001) < 0.2, "Fase 7: pé de apoio desliza menos de 20% do caminho", "%.0f%%" % (slide / maxf(moved, 0.001) * 100.0))
	check(max_jump < 0.12, "sem salto de posição (nem na volta do ciclo)", "%.3f m" % max_jump)
	check(off_hero == 0, "jogador sempre inteiro no quadro", "%d quadros fora" % off_hero)
	check(off_ball == 0, "bola no quadro até o chute", "%d quadros fora" % off_ball)
	check(hit_dist > 0.3 and hit_dist < 0.75, "pé de apoio ao lado da bola no contato", "%.2f m" % hit_dist)
	check(ball_far, "bola sai com velocidade depois do chute (física)")
	for a in ["idle", "ld_olha", "caminha", "corrida", "chute", "ld_olha_gol", "ld_cruza"]:
		check(anims.has(a), "cena usa a animação " + a)
	# fim no meio da corrida: para e cruza os braços, sem andar mais
	st.t = 3.5
	st.step(dt)
	var p0 := st.hero.position
	st.finish()
	for k in 30: st.step(dt)
	check(st._anim == "ld_cruza" and st.hero.position.distance_to(p0) < 0.001, "fim do carregamento: braços cruzados no lugar")
	if shots: await _snap("fim_bracos_cruzados")
	# Visual Upgrade 2.0, Fase 2: blocos do jogador sem a sombra do refletor no próprio corpo
	# (a mancha marrom da coxa) e com o contorno fechado nos cantos; a sombra no gramado continua.
	var blocks := 0
	var bad_recv := 0
	var bad_outline := 0
	var casts := 0
	for role in st.hero.roles:
		for mi in st.hero.roles[role]:
			blocks += 1
			var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if m == null or not m.disable_receive_shadows: bad_recv += 1
			if m == null or not (m.next_pass is ShaderMaterial): bad_outline += 1
			if (mi as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: casts += 1
	var face_m := st.hero.face_plate.material_override as StandardMaterial3D if st.hero.face_plate else null
	check(blocks >= 30 and bad_recv == 0 and (face_m == null or face_m.disable_receive_shadows), "Fase 2: o corpo não recebe a sombra do refletor (sem mancha na coxa)", "%d blocos, %d com sombra no corpo" % [blocks, bad_recv])
	check(casts == blocks, "Fase 2: o jogador continua projetando sombra no gramado", "%d de %d" % [casts, blocks])
	check(bad_outline == 0, "Fase 2: contorno fechado nos cantos (shader de caixa)", "%d sem" % bad_outline)
	# Visual Upgrade 2.0, Fase 3: acabamento do uniforme (gola, punho, faixa da meia, número com contorno).
	var cnt := func(look: Dictionary, keeper: bool, bone: String) -> int:
		var n := 0
		for p in PlayerLook.parts(look, keeper):
			if String(p[1]) in ["shirt2", "sock_band"] and String(p[0]).begins_with(bone): n += 1
		return n
	var gen := {}
	check(cnt.call(gen, false, "spine") == 1 and cnt.call(gen, false, "arm_") == 2 and cnt.call(gen, false, "shin_") == 2,
		"Fase 3: companheiros e adversários ganham gola, punhos e faixa nas meias",
		"gola %d punhos %d meias %d" % [cnt.call(gen, false, "spine"), cnt.call(gen, false, "arm_"), cnt.call(gen, false, "shin_")])
	check(cnt.call(gen, true, "arm_") == 0 and cnt.call(gen, true, "shin_") == 2, "Fase 3: goleiro (manga longa) sem punho, com faixa na meia")
	var classic := PlayerLook.defaults()
	classic["kit"] = "classico"
	var striped := classic.duplicate(true)
	striped["kit"] = "listrado"
	var spine_top := func(look: Dictionary) -> int:
		var n := 0
		for p in PlayerLook.parts(look, false):
			if String(p[1]) == "shirt2" and String(p[0]) == "spine" and (p[3] as Vector3).y > 0.42: n += 1
		return n
	check(spine_top.call(classic) == 1 and cnt.call(classic, false, "arm_") == 2,
		"Fase 3: estilo com gola e punho próprios não ganha outro por cima", "gola %d punhos %d" % [spine_top.call(classic), cnt.call(classic, false, "arm_")])
	check(spine_top.call(striped) == 1, "Fase 3: listrado ganha a gola que não tinha")
	var band: Array = st.hero.roles.get("sock_band", [])
	var band_c: Color = ((band[0] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color if band.size() > 0 else Color.BLACK
	var sock_c: Color = st.hero.kit.get("socks", Color.BLACK)
	check(band.size() == 2 and Vector3(band_c.r - sock_c.r, band_c.g - sock_c.g, band_c.b - sock_c.b).length() > 0.3,
		"Fase 3: faixa da meia aparece mesmo quando a meia é da segunda cor", "faixa %s meia %s" % [band_c.to_html(false), sock_c.to_html(false)])
	# Visual Upgrade 2.0, Fase 4: gramado maior com variação e linhas que não se quebram de longe.
	var gt := P3DArt.grass_tex()
	var gm := (st.world.get_node("Gramado") as MeshInstance3D).material_override as StandardMaterial3D
	check(gt.get_width() == 128 and is_equal_approx(gm.uv1_scale.x, 80.0 / P3DArt.GRASS_TILE_M),
		"Fase 4: ladrilho do gramado de 44 m (sem repetição a cada 11 m)", "%d px, escala %.2f" % [gt.get_width(), gm.uv1_scale.x])
	var gi := gt.get_image()
	var lum := func(y0: int) -> float:
		var t := 0.0
		for y in range(y0, y0 + 16):
			for x in 128: t += gi.get_pixel(x, y).g
		return t / (16.0 * 128.0)
	var stripe := absf(lum.call(0) - lum.call(16))
	check(stripe > 0.025, "Fase 4: faixas de corte visíveis (diferença média entre faixas)", "%.3f" % stripe)
	var seam := 0.0
	for y in 128: seam = maxf(seam, absf(gi.get_pixel(0, y).g - gi.get_pixel(127, y).g))
	check(seam < 0.09, "Fase 4: ladrilho emenda sem costura", "%.3f" % seam)
	var ln := st.world.get_node("Linhas") as MeshInstance3D
	var lm := ln.material_override as ShaderMaterial
	var uvs: PackedVector2Array = (ln.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var uv_ok := uvs.size() > 100
	for u in uvs:
		if absf(u.length() - 0.06) > 0.002 and absf(u.length() - 0.16) > 0.002: uv_ok = false
	check(lm != null and float(lm.get_shader_parameter("min_half_px")) > 0.5 and uv_ok,
		"Fase 4: linhas com largura mínima na tela (não viram tracejado de longe)", "%d vértices" % uvs.size())
	var nl: Label3D = st.hero.number_lbl
	check(nl.outline_size > 0 and nl.outline_modulate != nl.modulate, "Fase 3: número da camisa com contorno legível", "contorno %d" % nl.outline_size)
	st.set_low(true)
	var any_outline := false
	for role in st.hero.roles:
		for mi in st.hero.roles[role]:
			if ((mi as MeshInstance3D).material_override as StandardMaterial3D).next_pass != null: any_outline = true
	check(not any_outline, "Fase 2: qualidade baixa desliga o contorno novo também")
	check(st.stretch_shrink == 3 and not st.world.sun.shadow_enabled, "qualidade baixa: sem sombra e resolução menor")
	st.queue_free()
	await get_tree().process_frame

# ---------------------------------------------------------------- B) tela de verdade

func _screen_part() -> void:
	var keep: Variant = SaveManager.settings.get("loading", null)
	SaveManager.settings.loading = "3d"
	GameManager.close_career()
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	check(main.current_name == "loading", "jogo abre na tela de carregamento")
	var ld: Node = main.current
	check(ld != null and ld.get("stage3d") != null, "é a tela 3D")
	check(ld.get_node_or_null("Titulo") != null and String(ld.get_node("Titulo").text) == "THE FOOTBALL LIFE", "logo THE FOOTBALL LIFE")
	check(String(ld.get_node("Subtitulo").text) == "RUMO AO ESTRELATO", "subtítulo RUMO AO ESTRELATO")
	check((ld.get("threaded") as Array).size() >= 10, "telas carregando em segundo plano", str((ld.get("threaded") as Array).size()))
	var ahead := 0
	var back := 0
	var last_shown := 0.0
	var max_frame := 0
	var t_prev := Time.get_ticks_usec()
	var t_start := Time.get_ticks_msec()
	var saw_mid := false
	var seq_rec := 0.0
	var kicks_rec := 0
	var anim_rec := ""
	var seq_end_rec := -1
	var left_rec := -1
	while main.current_name == "loading" and Time.get_ticks_msec() - t_start < 20000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		max_frame = maxi(max_frame, now - t_prev)
		t_prev = now
		if not is_instance_valid(ld): break
		seq_rec = float(ld.seq_t)
		kicks_rec = int(ld.stage3d.kicks)
		anim_rec = String(ld.stage3d._anim)
		seq_end_rec = int(ld.t_seq_end_ms)
		left_rec = int(ld.t_left_ms)
		var sh := float(ld.shown)
		if sh > float(ld.real) + 0.0001: ahead += 1
		if sh < last_shown - 0.0001: back += 1
		last_shown = sh
		if sh > 0.3 and sh < 0.9 and not saw_mid:
			saw_mid = true
			await _snap("tela_carregando")
		if bool(ld._finishing) and not ld.has_meta("snap_done"):
			ld.set_meta("snap_done", true)
			check(String(ld.pct.text) == "100%", "100% no fim")
			if shots: await get_tree().create_timer(0.16).timeout
			check(not shots or float(ld.done_l.modulate.a) > 0.5, "aviso de carregamento concluído")
			await _snap("tela_concluida")
	var total_ms := Time.get_ticks_msec() - t_start
	check(main.current_name == "menu", "termina no menu", main.current_name)
	check(ahead == 0, "barra nunca à frente do carregamento real", "%d quadros" % ahead)
	check(back == 0, "barra nunca volta", "%d quadros" % back)
	if is_instance_valid(ld): left_rec = int(ld.t_left_ms)
	var after := left_rec - seq_end_rec if left_rec > 0 and seq_end_rec > 0 else -1
	var seq := seq_rec
	print("LOADING3D tela: %d ms até o menu; sequência %.2f s; %d ms entre o fim da sequência e a troca; maior quadro %.1f ms" % [total_ms, seq, after, max_frame / 1000.0])
	# v23.2 (decisão do dono): a sequência toca inteira antes do menu
	check(seq >= 8.9, "sequência do jogador toca até o fim antes do menu", "%.2f s" % seq)
	check(kicks_rec >= 1, "o chute aconteceu antes do menu")
	check(anim_rec == "ld_cruza", "termina de braços cruzados", anim_rec)
	check(after >= 0 and after < 1400, "menu logo depois da pose final (só a transição)", "%d ms" % after)
	check(main._packed.size() >= 15, "telas pré-carregadas", str(main._packed.size()))
	# a tela anterior continua disponível
	SaveManager.settings.loading = "classico"
	check(main.loading_scene() == main.SCREENS["loading"], "opção ANTERIOR abre a tela de antes")
	SaveManager.settings.loading = "3d"
	check(main.loading_scene() == main.LOADING_3D, "opção 3D abre a tela nova")
	if keep == null: SaveManager.settings.erase("loading")
	else: SaveManager.settings.loading = keep
	main.queue_free()
	await get_tree().process_frame
