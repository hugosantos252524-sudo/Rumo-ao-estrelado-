extends Node
## v23.0: quanto custa abrir cada tela (CPU, sem desenho). Rodar com --headless.
var main: Node
func _ready() -> void:
	SaveManager.settings.hugo_tips = false
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 25000: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 444})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	for rep in 2:
		for scr in ["home", "player", "training", "club", "calendar", "more", "settings", "inventory", "shop", "life", "news", "missions", "transfers", "achievements", "relationships", "hof", "match"]:
			if main.modal_open: main.close_modal()
			var a := Time.get_ticks_usec()
			main.go(scr)
			var b := Time.get_ticks_usec()
			await get_tree().process_frame
			var c := Time.get_ticks_usec()
			await get_tree().process_frame
			var d := Time.get_ticks_usec()
			print("TELA %d %-14s go=%6.1fms  quadro1=%6.1fms  quadro2=%6.1fms" % [rep, scr, (b - a) / 1000.0, (c - b) / 1000.0, (d - c) / 1000.0])
			await get_tree().create_timer(0.4).timeout
	get_tree().quit()
