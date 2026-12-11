extends Node
## Capturas da Central agrupada e das configurações de notificação (v21.8).
## xvfb-run godot --path . res://scenes/tests/notif_shots.tscn

const OUT := "user://notif_shots"

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout
	GameManager.new_career({"hero": "M03", "slot": 3, "seed": 9})
	main.enter_career()
	await get_tree().create_timer(1.5).timeout
	var s: Dictionary = GameManager.s
	NotifCenter.clear(s)
	var now := int(Time.get_unix_time_from_system())
	var plan := [
		[now - 3 * 86400, "financas", "Salário recebido", "R$ 1.400 creditados."],
		[now - 2 * 86400 - 3600, "financas", "Salário recebido", "R$ 1.400 creditados."],
		[now - 86400 - 7200, "partidas", "Vitória por 2 a 1", "Você deu uma assistência."],
		[now - 86400 - 3600, "carreira", "Proposta recebida", "Um clube quer conversar com seu empresário."],
		[now - 5400, "financas", "Salário recebido", "R$ 1.400 creditados."],
		[now - 5000, "financas", "Salário recebido", "R$ 1.400 creditados."],
		[now - 4800, "financas", "Salário recebido", "R$ 1.400 creditados."],
		[now - 1800, "treino", "Treino concluído", "Finalização +1."],
		[now - 300, "partidas", "Próximo jogo amanhã", "Clássico em casa. Descanse bem."],
	]
	for p in plan:
		var it: Dictionary = NotifCenter.push(s, p[1], p[2], p[3], "home")
		if not it.is_empty(): it["ts"] = int(p[0])
	main.go("notifs"); await get_tree().create_timer(1.5).timeout; await _shot("01_central_agrupada")
	main.current.scroll.scroll_vertical = 520; await _shot("01b_central_lista")
	main.go("settings"); await get_tree().create_timer(0.4).timeout
	await _scroll_to(main, "NOTIFICAÇÕES"); await _shot("02_config_notificacoes")
	main.go("world"); await get_tree().create_timer(1.2).timeout; await _shot("03_clubes_chips")
	print("NOTIF_SHOTS OK")
	get_tree().quit()

func _shot(n: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

func _scroll_to(main: Node, txt: String) -> void:
	await get_tree().process_frame
	var sc: ScrollContainer = main.current.scroll
	var found: Control = _find_text(main.current, txt)
	if found:
		sc.scroll_vertical = int(found.get_global_rect().position.y - sc.get_global_rect().position.y + sc.scroll_vertical - 30)

func _find_text(n: Node, txt: String) -> Control:
	if (n is Label and txt == (n as Label).text): return n as Control
	for c in n.get_children():
		var r := _find_text(c, txt)
		if r: return r
	return null
