extends Node
## v22.2: lista as texturas na memória de vídeo (caminho, tamanho, formato, MB) em cada tela.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/vram_audit.tscn

var main: Node

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(720, 1280))
	SaveManager.settings.hugo_tips = false
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_dump("MENU")
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 7})
	main.enter_career()
	await get_tree().create_timer(1.5).timeout
	for scr in ["home", "player", "training", "club", "calendar", "more", "match", "home"]:
		if main.modal_open: main.close_modal()
		main.go(scr)
		await get_tree().create_timer(0.5).timeout
	_dump("DEPOIS DE TODAS AS TELAS")
	get_tree().quit()

func _dump(tag: String) -> void:
	var seen := {}
	for k in Assets._cache:
		var t: Texture2D = Assets._cache[k]
		if t: seen[t.get_rid()] = [String(k), t, "cache"]
	for n in get_tree().root.find_children("*", "", true, false):
		for prop in ["texture", "texture_normal", "icon"]:
			if prop in n:
				var t: Variant = n.get(prop)
				if t is Texture2D and not seen.has(t.get_rid()): seen[t.get_rid()] = [t.resource_path if t.resource_path != "" else t.get_class(), t, "cena"]
	var rows: Array = []
	var tot := 0.0
	for r in seen.values():
		var t: Texture2D = r[1]
		var mb := t.get_width() * t.get_height() * 4 / 1048576.0
		tot += mb
		rows.append([mb, t.get_width(), t.get_height(), r[0], r[2]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("== %s: %d texturas, ~%.1f MB (RGBA)  monitor=%.1f MB  cache=%d" % [tag, rows.size(), tot, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Assets._cache.size()])
	for r in rows.slice(0, 30):
		print("  %6.2f MB  %4dx%-4d %-5s %s" % [r[0], r[1], r[2], r[4], r[3]])
