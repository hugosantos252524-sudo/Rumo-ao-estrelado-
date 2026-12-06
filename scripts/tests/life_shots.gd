extends Node
## v20.8: capturas rápidas das cenas da vida pessoal (quadro a quadro), para conferir a animação.
## xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/life_shots.tscn

const OUT := "user://shots_vida"

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	# v20.9: espera o menu de verdade (a abertura demora mais sem placa de vídeo)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 20000:
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	GameManager.new_career({"hero": "M01", "slot": 2, "seed": 9})
	var s: Dictionary = GameManager.s
	s.age = 22
	LoveSys.ensure(s)
	var gid := String(Data.girls[1].id)
	LoveSys.contact(s, gid)
	s.love.cur = gid
	s.love.stage = "namoro"
	LoveSys._sync(s)
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	var sdi := PersonalSys.scene_data(s, "family", "Bodas de %s e %s" % [s.vida.parents.pai, s.vida.parents.mae], CalendarSys.long_date(s, int(s.day) + 3))
	var sdl := PersonalSys.scene_data(s, "love", "Motivo: você furou o encontro", "Próximo jogo: −5% nas decisões")
	var sdf := PersonalSys.scene_data(s, "love", "Jantar na casa dos pais de " + LoveSys.name_of(s, gid), "")
	for kk in [["convite", sdi, [0.5, 1.2, 1.8, 2.4]], ["foi", sdf, [0.4, 1.0, 1.7, 2.6]], ["discussao", sdl, [0.5, 0.95, 1.4, 2.2]], ["pazes", sdl, [0.3, 0.75, 1.2, 2.0]]]:
		LifeScene.run(main.overlay, kk[0], kk[1])
		var t0 := Time.get_ticks_msec()
		var i := 0
		for t in kk[2]:
			while (Time.get_ticks_msec() - t0) / 1000.0 < t:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [OUT, kk[0], i])
			i += 1
		while main.overlay.get_node_or_null("LifeScene") != null:
			await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
	# "cabeça cheia" na tela da partida (faixa + nuvem de chuva passando)
	PersonalSys.start_arg(s, "love", "você furou o encontro", 2)
	main.go("match")
	await get_tree().create_timer(1.0).timeout
	FX.banner(main.current, "SEM FOCO", Color("#4a5a8a"), "Cabeça cheia: −5% nas decisões", 1.1, Assets.hero_face(String(s.hero), "triste"))
	main.current._storm_cloud()
	await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/cabeca_cheia.png" % OUT)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/cabeca_cheia_nuvem.png" % OUT)
	SaveManager.delete_slot(2)
	get_tree().quit()
