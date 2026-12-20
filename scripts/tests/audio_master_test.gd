extends Node
## v27.4: volume geral e "silenciar tudo" nas Configurações.
## Confere: (1) o volume GERAL controla o barramento Master (metade = cerca de -6 dB) sem mexer nos
## volumes de cada categoria; (2) SILENCIAR TUDO cala o Master e, ao desligar, tudo volta como estava;
## (3) a tela de Configurações mostra o controle Geral e o botão de silenciar, e o botão funciona.
## As configurações do aparelho são restauradas e gravadas no fim.
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 res://scenes/tests/audio_master_test.tscn

const KEYS := ["master", "mute_all", "music", "sfx", "voice", "ambient", "hugo_tips"]
var fails := 0
var checks := 0

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _master() -> int: return AudioServer.get_bus_index("Master")

func _all(n: Node, out: Array) -> Array:
	out.append(n)
	for c in n.get_children(): _all(c, out)
	return out

func _ready() -> void:
	OS.low_processor_usage_mode = false
	print("== VOLUME GERAL (v27.4) ==")
	var keep := {}
	for k in KEYS:
		if SaveManager.settings.has(k): keep[k] = SaveManager.settings[k]
	SaveManager.settings.hugo_tips = false
	# (1) volume geral
	AudioManager.set_volume("sfx", 0.8)
	AudioManager.set_volume("master", 0.5)
	var db := AudioServer.get_bus_volume_db(_master())
	ok(absf(db - linear_to_db(0.5)) < 0.1, "GERAL na metade baixa o Master", "%.1f dB" % db)
	ok(is_equal_approx(float(SaveManager.settings.get("sfx", -1)), 0.8), "o volume dos efeitos fica como estava")
	# (2) silenciar tudo
	var can_mute := AudioManager.has_method("set_mute_all")
	if can_mute: AudioManager.call("set_mute_all", true)
	ok(can_mute and AudioServer.is_bus_mute(_master()), "SILENCIAR TUDO cala o Master")
	if can_mute: AudioManager.call("set_mute_all", false)
	ok(can_mute and not AudioServer.is_bus_mute(_master()) and absf(AudioServer.get_bus_volume_db(_master()) - linear_to_db(0.5)) < 0.1, "ao voltar, o volume geral é o mesmo de antes")
	AudioManager.set_volume("master", 0.0)
	ok(AudioServer.is_bus_mute(_master()), "GERAL no zero também cala")
	AudioManager.set_volume("master", 1.0)
	# (3) tela de Configurações
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t < 25000: await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	main.go("settings")
	t = Time.get_ticks_msec()
	while (main.current_name != "settings" or main.is_navigating) and Time.get_ticks_msec() - t < 5000: await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	var nodes := _all(main.current, [])
	var sliders := nodes.filter(func(n): return n is HSlider)
	var has_geral := nodes.any(func(n): return n is Label and String(n.text).begins_with("Geral"))
	var mute_btn: Button = null
	for n in nodes:
		if n is Button and "SILENCIAR" in String(n.text).to_upper(): mute_btn = n
	ok(sliders.size() >= 5 and has_geral, "a tela mostra o volume Geral", "%d controles" % sliders.size())
	ok(mute_btn != null, "a tela mostra SILENCIAR TUDO")
	if mute_btn:
		UI._last_tap_ms = -1000   # proteção contra toque duplo (300 ms): cada toque do teste é um toque novo
		mute_btn.pressed.emit()
		await get_tree().create_timer(0.3).timeout
		ok(AudioServer.is_bus_mute(_master()) and bool(SaveManager.settings.get("mute_all", false)), "tocar em SILENCIAR TUDO cala o jogo")
		var nodes2 := _all(main.current, [])
		var again: Button = null
		for n in nodes2:
			if n is Button and is_instance_valid(n) and not n.is_queued_for_deletion() and "PARA LIGAR" in String(n.text).to_upper(): again = n
		ok(again != null, "com o som desligado o botão avisa e oferece ligar de novo")
		UI._last_tap_ms = -1000
		if again: again.pressed.emit()
		await get_tree().create_timer(0.3).timeout
		ok(not AudioServer.is_bus_mute(_master()), "tocar de novo devolve o som")
	if screenshot_dir() != "":
		var img := get_viewport().get_texture().get_image()
		img.save_png(screenshot_dir().path_join("v27.4_config_audio.png"))
	# restaura
	for k in KEYS:
		if keep.has(k): SaveManager.settings[k] = keep[k]
		else: SaveManager.settings.erase(k)
	SaveManager.save_settings()
	AudioManager.apply_volumes()
	if checks < 10: fails += 1
	print("VOLUME GERAL: %d verificações, %d falha(s)" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)

func screenshot_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): return a.substr(6)
	return ""
