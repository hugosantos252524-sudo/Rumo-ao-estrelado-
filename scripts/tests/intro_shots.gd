extends Node
## v20.9: capturas da abertura (HUGO GAME STUDIO), do carregamento (por etapa: 30%, 60%, 95%),
## do chute ao gol no fim da barra e da entrada no menu, para conferir a animação.
## xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/intro_shots.tscn

const OUT := "user://shots_intro"
var main: Node
var n := 0

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.loading = "classico"  # v23.1: captura a tela anterior (a 3D tem loading3d_test)
	var t0 := Time.get_ticks_msec()
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	for t in [0.25, 0.55, 0.9]:
		while (Time.get_ticks_msec() - t0) / 1000.0 < t:
			await get_tree().process_frame
		await _shot("abertura")
	for p in [0.3, 0.6, 0.95]:
		while main.current_name == "loading" and float(main.current.get("_p")) < p and not bool(main.current.get("_finishing")):
			await get_tree().process_frame
		if main.current_name == "loading": await _shot("barra_%d" % int(p * 100))
	while main.current_name == "loading" and not bool(main.current.get("_finishing")):
		await get_tree().process_frame
	var tk := Time.get_ticks_msec()
	for t in [0.12, 0.28, 0.42, 0.6]:
		while (Time.get_ticks_msec() - tk) / 1000.0 < t and main.current_name == "loading":
			await get_tree().process_frame
		if main.current_name == "loading": await _shot("chute")
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	await _shot("menu_entrando")
	await get_tree().create_timer(1.6).timeout
	await _shot("menu")
	print("intro até o menu: %.2fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	get_tree().quit()

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/i%02d_%s.png" % [OUT, n, tag])
	n += 1
