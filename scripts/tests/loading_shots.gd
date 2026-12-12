extends Node
## v22.8: tela de carregamento: etapas escritas, marcos de 25/50/75%, reflexo na barra, flashes na
## torcida, poeira do herói e o gol no fim. Captura a abertura, o meio e o fim; confere que chega ao menu.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/loading_shots.tscn
const OUT := "user://shots_v228"
var fails := 0

func _check(ok: bool, what: String, extra := "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (%s)" % extra if extra != "" else ""))

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
	print("  captura " + n)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(720, 1280))
	SaveManager.settings.anim = "full"
	SaveManager.settings.loading = "classico"  # v23.1: captura a tela anterior (a 3D tem loading3d_test)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	var ld: Control = null
	while ld == null and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
		if main.current_name == "loading": ld = main.current
	_check(ld != null, "o jogo abre pela tela de carregamento")
	if ld == null:
		get_tree().quit(1)
		return
	await get_tree().create_timer(0.5).timeout
	await _snap("01_abertura_estudio")
	# segura a barra no meio para ver as etapas e os efeitos com calma
	await get_tree().create_timer(1.0).timeout
	await _snap("02_carregando")
	var seen := {}
	var marks_ok := false
	var t1 := Time.get_ticks_msec()
	while main.current_name == "loading" and Time.get_ticks_msec() - t1 < 15000:
		await get_tree().process_frame
		if is_instance_valid(ld) and ld.stage_l: seen[ld.stage_l.text] = true
		if is_instance_valid(ld) and (ld._marks as Dictionary).size() == 3: marks_ok = true
		if is_instance_valid(ld) and ld._p > 0.6 and not seen.has("_meio"):
			seen["_meio"] = true
			await _snap("03_carregando_meio")
		if is_instance_valid(ld) and ld._finishing and not seen.has("_gol"):
			seen["_gol"] = true
			await get_tree().create_timer(0.3).timeout
			await _snap("04_gol_fim")
	_check(marks_ok, "marcos de 25%, 50% e 75%")
	_check(seen.size() >= 3, "etapas escritas aparecem", str(seen.keys()))
	_check(seen.has("TUDO PRONTO!"), "no fim: TUDO PRONTO!")
	_check(main.current_name == "menu", "carregamento termina no menu", main.current_name)
	print("CARREGAMENTO: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)
