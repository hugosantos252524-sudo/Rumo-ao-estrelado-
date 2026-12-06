extends Node
## v21.2: capturas do pré-jogo: escalações pela tela do jogo (consulta), abertura do confronto com
## mandante e visitante, escalações dos dois times (revelação, mandante, visitante), cerimônia no
## meio-campo (times alinhados, capitães com o árbitro) e a saída de bola.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/lineup_shots.tscn

const OUT := "user://shots_escalacao"
var n := 0

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 20000:
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 212})
	main.enter_career()
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	GameManager.s.gm = 3   # jogo comum (sem a entrada em campo dos jogos grandes)
	var tg := Time.get_ticks_msec()
	while main.current_name != "match" and Time.get_ticks_msec() - tg < 10000:
		if main.modal_open: main.close_modal()
		main.go("match")
		await get_tree().create_timer(0.5).timeout
	print("LINEUP tela=%s" % main.current_name)
	await get_tree().create_timer(0.8).timeout
	# 1) consulta pelo botão da tela do jogo
	var bt: Array = main.current.find_children("*", "Button", true, false).filter(func(b): return String(b.text).begins_with("VER ESCALAÇÕES"))
	print("LINEUP botao=%d" % bt.size())
	if bt.size() > 0:
		main.current.scroll.scroll_vertical = 0
		bt[0].pressed.emit()
		await _shot("e1_consulta_mandante", 2.4)
		var sc: Node = main.overlay.get_node_or_null("LineupScene")
		if sc:
			sc._tab("away")
			await _shot("e2_consulta_visitante", 2.4)
			sc._close()
		await get_tree().create_timer(0.5).timeout
	# 2) pré-jogo completo
	main.current._begin()
	var msc: Node = main.current
	var t0 := Time.get_ticks_msec()
	while msc.flow.stage != "PRE_MATCH_INTRO" and Time.get_ticks_msec() - t0 < 5000: await get_tree().process_frame
	await _shot("e3_abertura", 2.2)
	var ls: Node = null
	t0 = Time.get_ticks_msec()
	while ls == null and Time.get_ticks_msec() - t0 < 6000:
		await get_tree().process_frame
		ls = main.overlay.get_node_or_null("LineupScene")
	if ls:
		await _shot("e4_revelando", 0.75)
		await _shot("e5_mandante", 1.3)
		while is_instance_valid(ls) and ls.side != "away": await get_tree().process_frame
		await _shot("e6_visitante", 2.0)
	t0 = Time.get_ticks_msec()
	while not (msc.pitch != null and msc.pitch.cer_on) and Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	await _shot("e7a_tunel", 0.55)
	await _shot("e7b_fila", 0.75)
	while msc.pitch != null and msc.pitch.cer_on and msc.pitch._cer_phase != 1: await get_tree().process_frame
	await _shot("e7_alinhados", 0.5)
	while msc.pitch != null and msc.pitch.cer_on and msc.pitch._cer_phase != 2: await get_tree().process_frame
	await _shot("e8_capitaes", 0.9)
	while msc.pitch != null and msc.pitch.cer_on: await get_tree().process_frame
	await _shot("e9_apito", 0.9)
	print("LINEUP etapas %s" % str(msc.flow.history))
	# 3) v21.3: entrada dos jogos grandes com o adversário e o árbitro
	if HeroAnim.available():
		SaveManager.settings.anim = "full"
		var host: Control = main.overlay
		get_tree().create_timer(0.01).timeout.connect(func():
			await GoalScene.play_entrance(host, String(GameManager.s.hero), Data.team_colors(String(GameManager.s.club)), "CLÁSSICO", "%s x %s" % [GameManager.s.club, msc.ms.opp], Data.team_colors(String(msc.ms.opp))))
		await _shot("e10_entrada_grande", 2.9)
		await get_tree().create_timer(2.5).timeout
	print("LINEUP ok %d" % n)
	get_tree().quit()

func _shot(nm: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	var main: Node = get_child(0)
	if main.modal_open:   # aviso da vida pessoal por cima: fecha para a captura mostrar a cena
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
	n += 1
