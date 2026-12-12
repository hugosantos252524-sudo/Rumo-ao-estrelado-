extends "res://scripts/tests/p3d_def_shots.gd"
## v22.7 (Fase 05): entrada em campo e cerimônia de campeão no estádio 3D.
## Parte 1 (galeria): entrada completa (túnel inflável) num estádio grande à noite, entrada curta num
## estádio pequeno de dia com chuva, cerimônia da final (taça, confete, fogos); confere as etapas, que a
## taça sobe, que PULAR termina na hora e mede os quadros por segundo.
## Parte 2 (carreira): a entrada 3D aparece antes do apito sem o relógio andar e na ordem da transmissão
## (escalações > entrada > alinhamento > apito); a cerimônia abre no estádio da final; se a cena não
## abrir, play() devolve false (quem chama mostra a cena antiga); nada novo no save.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/p3d_stadium_shots.tscn

const OUT6 := "user://shots_fase05"
const KIT := {"shirt": Color("#c41e3a"), "shorts": Color("#0b0709"), "socks": Color("#c41e3a"), "num": Color("#ffffff"), "number": "10"}
const FOE := {"shirt": Color("#f5a623"), "shorts": Color("#111111"), "socks": Color("#f5a623"), "num": Color("#111111")}
var fps_st := 0.0

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT6)
	var keep := SaveManager.settings.duplicate(true)
	var save_ver := int(SaveManager.SAVE_VERSION)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	SaveManager.settings.lance3d_play = "sempre"
	await _gallery6()
	await _career6()
	_check(int(SaveManager.SAVE_VERSION) == save_ver, "SAVE_VERSION igual")
	SaveManager.settings = keep
	SaveManager.save_settings()
	print("ESTADIO3D: %d falha(s), %.1f quadros/s na entrada" % [fails, fps_st])
	get_tree().quit(0 if fails == 0 else 1)

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT6, n])
	print("  captura " + n)

func _atm(tier: String, time: String, weather: String) -> Dictionary:
	return {"tier": tier, "time": time, "weather": weather, "home": [Color("#c41e3a"), Color("#0b0709")], "away": [Color("#f5a623"), Color("#111111")],
		"home_name": "Lobos FC", "screen": "LOB 0 x 0 TIG"}

func _until(lab: Control, cond: Callable, limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < int(limit * 1000.0): await get_tree().process_frame

# ------------------------------------------------------------------ parte 1: galeria

func _gallery6() -> void:
	var lab: Control = (load("res://scenes/labs/pixel3d_stadium_lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	await get_tree().create_timer(0.5).timeout
	# entrada completa: grande estádio, noite
	var t0 := Time.get_ticks_msec()
	lab.play_match({"mode": "entrada", "atmos": _atm("grande", "noite", "sol"), "kit": KIT, "foe_kit": FOE,
		"title": "ARENA DOS LOBOS", "sub": "COPA NACIONAL · 21:30 · NOITE · SOL", "teams": "LOBOS FC x TIGRES", "banner_sub": "GRANDE ESTÁDIO"})
	await get_tree().create_timer(1.4).timeout
	_check(lab.stage == "A" and lab._title.visible and lab._title.text == "ARENA DOS LOBOS", "entrada: plano geral com o nome do estádio")
	await _snap("30_entrada_plano_geral")
	var f0 := Engine.get_frames_drawn()
	var tf := Time.get_ticks_msec()
	await _until(lab, func(): return lab.stage == "B", 4.0)
	var hx0: float = lab.hero.position.x
	await get_tree().create_timer(1.6).timeout
	fps_st = float(Engine.get_frames_drawn() - f0) / maxf(0.001, (Time.get_ticks_msec() - tf) / 1000.0)
	_check(lab.stage == "B" and "tunel" in lab.events and lab._tunnel.visible, "entrada: os times saem do túnel inflável")
	var walked: bool = lab.hero.position.x > hx0 + 1.0
	_check(walked, "entrada: a fila anda para fora do túnel", "x %.1f -> %.1f" % [hx0, lab.hero.position.x])
	await _snap("31_entrada_tunel")
	await _until(lab, func(): return lab.stage == "C", 5.0)
	await get_tree().create_timer(1.2).timeout
	_check(lab.stage == "C" and "alinhamento" in lab.events and lab._banner.visible and lab._banner.text == "LOBOS FC x TIGRES", "entrada: alinhamento com os dois times e o confronto")
	await _snap("32_entrada_alinhamento")
	await _until(lab, func(): return lab.stage == "FIM", 4.0)
	var dur := (Time.get_ticks_msec() - t0) / 1000.0
	_check(lab.stage == "FIM" and "fim" in lab.events and dur < 11.0, "entrada completa termina sozinha (%.1f s)" % dur)
	# entrada curta: estádio pequeno, dia de chuva (sem túnel; plano geral e alinhamento)
	lab.play_match({"mode": "curta", "atmos": _atm("pequeno", "dia", "chuva"), "kit": KIT, "foe_kit": FOE,
		"title": "ESTÁDIO MUNICIPAL", "sub": "SUB-17 · 10:00 · DIA · CHUVA", "teams": "LOBOS FC x TIGRES"})
	await get_tree().create_timer(1.2).timeout
	_check(not lab._tunnel.visible and lab.world.rain.visible, "curta: sem túnel, com a chuva do jogo")
	await _snap("33_curta_estadio_pequeno_chuva")
	await _until(lab, func(): return lab.stage == "C", 3.0)
	await get_tree().create_timer(1.0).timeout
	await _snap("34_curta_alinhamento")
	_check(not ("tunel" in lab.events) and "alinhamento" in lab.events, "curta: vai direto ao alinhamento")
	await _until(lab, func(): return lab.stage == "FIM", 4.0)
	# PULAR
	lab.play_match({"mode": "entrada", "atmos": _atm("medio", "tarde", "nublado"), "kit": KIT})
	await get_tree().create_timer(0.6).timeout
	lab._skip_btn.pressed.emit()
	await get_tree().process_frame
	_check(lab.stage == "FIM" and lab.skipped and "pulou" in lab.events, "PULAR termina a entrada na hora")
	# cerimônia: estádio da final (mesmo pedindo outro porte), taça, confete e fogos
	lab.play_match({"mode": "cerimonia", "atmos": _atm("medio", "noite", "sol"), "kit": KIT,
		"title": "ARENA DOS LOBOS", "sub": "LOBOS FC 2 x 1 TIGRES", "cup": "COPA NACIONAL"})
	await get_tree().create_timer(1.0).timeout
	_check(String(lab.world.atmos.tier) == "final" and lab._podium.visible and lab.trophy.visible, "cerimônia: estádio da final, pódio e taça")
	await _until(lab, func(): return lab.trophy_lifted, 4.0)
	_check(lab.trophy_lifted and "taca" in lab.events, "cerimônia: o herói chega ao pódio e ergue a taça")
	await _until(lab, func(): return lab.stage == "C", 3.0)
	await get_tree().create_timer(1.6).timeout
	_check("confete" in lab.events and lab._confetti.emitting and lab._banner.text == "CAMPEÃO!" and lab._banner_sub.text == "COPA NACIONAL", "cerimônia: CAMPEÃO, confete e nome da taça")
	var th: Vector3 = lab.trophy.global_position
	_check(th.y > 1.6, "a taça está no alto (nas mãos do herói)", "y %.2f" % th.y)
	await _snap("35_cerimonia_campeao")
	await _until(lab, func(): return lab.stage == "FIM", 5.0)
	_check(lab.stage == "FIM", "cerimônia termina sozinha")
	# perfil econômico: menos confete
	lab.play_match({"mode": "cerimonia", "quality": "economico", "kit": KIT, "cup": "COPA"})
	await get_tree().process_frame
	_check(lab._confetti.amount <= 90 and lab.world.crowd.multimesh.visible_instance_count <= int(450 * 1.6), "perfil ECONÔMICO: menos confete e torcida", "%d" % lab._confetti.amount)
	lab.skip()
	lab.queue_free()
	await get_tree().process_frame

func TUNNEL_X() -> float:
	return -37.4

# ------------------------------------------------------------------ parte 2: carreira

func _career6() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2271})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	var keys0: Array = GameManager.s.keys()
	var built0 := Stadium3D.built
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	var msc: Control = main.current
	msc._begin()     # INICIAR PARTIDA
	var st: Control = null
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 30000:
		await get_tree().process_frame
		var ls: Node = main.overlay.get_node_or_null("LineupScene")
		if ls and ls.has_method("_close"): ls._close()
		st = main.overlay.get_node_or_null("Estadio3D") as Control
		if st and st.visible and String(st.stage) in ["A", "B", "C"]: break
	_check(st != null, "a entrada em campo abre o estádio 3D antes do apito")
	if st:
		ms = GameManager.match_session
		_check(msc.flow.current_cine() == "PLAYER_ENTRANCE" and ms.i == 0 and int(ms.minute) <= 1, "durante a entrada o relógio não anda (etapa PLAYER_ENTRANCE)", "%s i=%d" % [msc.flow.current_cine(), ms.i])
		var a0 := P3DAtmosphere.of(ms, GameManager.s)
		_check(String(st.world.atmos.tier) == String(a0.tier) and String(st.world.atmos.weather) == ms.weather, "a entrada usa o estádio e o clima do jogo", "%s / %s" % [st.world.atmos.tier, st.world.atmos.weather])
		_check(st.mode == ("curta" if msc._big_match().is_empty() else "entrada"), "jogo comum: entrada curta; jogo grande: com túnel", st.mode)
		await get_tree().create_timer(0.6).timeout
		await _snap("36_carreira_entrada_" + String(st.world.atmos.tier))
		var tk := Time.get_ticks_msec()
		while not ("KICKOFF" in msc.flow.history) and Time.get_ticks_msec() - tk < 30000: await get_tree().process_frame
		_check("alinhamento" in Stadium3D.last_events or "pulou" in Stadium3D.last_events, "a cena terminou (alinhamento)", str(Stadium3D.last_events))
		_check(msc.flow.follows(["LINEUP_PRESENTATION", "PLAYER_ENTRANCE", "TEAM_ALIGNMENT", "KICKOFF"]), "ordem da transmissão: escalações > entrada > alinhamento > apito", str(msc.flow.history))
		_check(main.overlay.get_node_or_null("Estadio3D") == null, "depois da entrada a cena some (fica guardada)")
	_check(Stadium3D.built - built0 <= 1, "a cena do estádio é montada uma vez só")
	# cerimônia no estádio da final (a mesma função que o fim de jogo usa)
	if msc and is_instance_valid(msc):
		var oc: Dictionary = msc._stadium_opts("cerimonia")
		oc.cup = "COPA NACIONAL"
		var t_c := Time.get_ticks_msec()
		var box := {"done": false, "r": false}    # lambdas copiam variáveis simples: o resultado vai num dicionário
		var task := func() -> void:
			box.r = await Stadium3D.play(main.overlay, oc)
			box.done = true
		task.call()
		await get_tree().create_timer(0.5).timeout
		var stc := main.overlay.get_node_or_null("Estadio3D") as Control
		if stc: await _until(stc, func(): return stc.trophy_lifted, 8.0)
		_check(stc != null and String(stc.world.atmos.tier) == "final" and stc.trophy_lifted, "cerimônia na carreira: estádio da final e taça erguida", "%s %s" % [str(stc != null), str(stc.events) if stc else ""])
		await _snap("37_carreira_cerimonia")
		while not box.done and Time.get_ticks_msec() - t_c < 20000: await get_tree().process_frame
		_check(bool(box.r) and "confete" in Stadium3D.last_events, "cerimônia completa (confete)", str(Stadium3D.last_events))
		# se a cena não abrir, play() devolve false e o jogo mostra a cena antiga
		Stadium3D.fail_next = true
		var r: bool = await Stadium3D.play(main.overlay, oc)
		_check(not r, "cena que não abre: play() devolve false (fica a cena de antes)")
		# fecha o jogo
		if GameManager.match_session != null:
			GameManager.match_session.simulate_rest()
			msc._finish()
		await get_tree().create_timer(1.5).timeout
		_check(GameManager.today().done, "fim de jogo registrado na carreira", String(GameManager.today().get("res", "")))
	var added: Array = []
	for k in GameManager.s.keys():
		if not k in keys0: added.append(k)
	_check(not added.any(func(k): return String(k) in ["estadio3d", "stadium", "estadio", "cerimonia", "atmos"]), "nenhum campo novo no save", str(added))
	var tv := Time.get_ticks_msec()
	while main.overlay.get_child_count() > 0 and Time.get_ticks_msec() - tv < 6000: await get_tree().process_frame
	for c in main.overlay.get_children(): c.queue_free()
	if main.modal_open: main.close_modal()
