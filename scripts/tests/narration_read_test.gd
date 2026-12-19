extends Control
## v26.9: leitura da narração LENTA / NORMAL / RÁPIDA, separada da velocidade da partida.
## Confere: o multiplicador de leitura de cada opção; que ele muda só o tempo de leitura (não a velocidade
## da partida); a opção nas Configurações; e a pausa dramática antes do gol narrado.
## Não cria carreira nem mexe em saves; as configurações voltam ao que eram no fim.
var ok := 0
var fail := 0
const MS := preload("res://scripts/ui/screens/match_screen.gd")

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var keep_set: Dictionary = SaveManager.settings.duplicate(true)
	var safety := get_tree().create_timer(120.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		SaveManager.settings = keep_set
		SaveManager.save_settings()
		get_tree().quit(2))
	print("== LEITURA DA NARRAÇÃO (v26.9) ==")
	await get_tree().process_frame
	SaveManager.settings.hugo_tips = false
	_test_mult()
	await _test_settings_screen()
	SaveManager.settings = keep_set
	SaveManager.save_settings()
	if ok + fail < 9: fail += 1   # o teste não rodou de verdade (erro de script)
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

func _test_mult() -> void:
	var it := {"t": "O Lobos troca passes com paciência e encontra espaço pelo meio."}
	SaveManager.settings.erase("narr_read")
	_check(is_equal_approx(MS.read_mult(), 1.0), "sem escolha a leitura é a NORMAL", "%.2f" % MS.read_mult())
	var normal: float = MS.wait_secs(it, 1.0)
	SaveManager.settings.narr_read = "lenta"
	var lenta: float = MS.wait_secs(it, 1.0)
	SaveManager.settings.narr_read = "rapida"
	var rapida: float = MS.wait_secs(it, 1.0)
	_check(lenta >= normal * 1.3, "LENTA: cada frase fica bem mais tempo", "%.2f s x %.2f s" % [lenta, normal])
	_check(rapida < normal and rapida >= normal * 0.6, "RÁPIDA: menos tempo, mas ainda dá para ler", "%.2f s x %.2f s" % [rapida, normal])
	SaveManager.settings.narr_read = "xyz"
	_check(is_equal_approx(MS.read_mult(), 1.0), "valor inválido volta para NORMAL")
	# a velocidade da partida continua sendo a dela: a leitura não mexe no match_speed
	SaveManager.settings.match_speed = 1.6
	SaveManager.settings.narr_read = "lenta"
	var lenta_rapida: float = MS.wait_secs(it, 1.6)
	_check(is_equal_approx(float(SaveManager.settings.match_speed), 1.6), "escolher a leitura não muda a velocidade da partida")
	_check(is_equal_approx(lenta_rapida, lenta / 1.6), "leitura e velocidade se combinam (LENTA na partida Rápida)", "%.2f s" % lenta_rapida)
	# pausa dramática: antes do gol a narração respira
	SaveManager.settings.narr_read = "normal"
	_check(MS.suspense_secs({"t": "GOL!", "goal": 0}) > 0.3, "pausa dramática antes do gol", "%.2f s" % MS.suspense_secs({"t": "GOL!", "goal": 0}))
	# o item de gol como o MatchEngine manda para a narração (match_engine.gd, _advance)
	_check(MS.suspense_secs({"m": 30, "t": "GOL!", "goal": 1, "who": "", "fx": "", "id": 0}) > 0.3, "pausa dramática também no gol do adversário")
	_check(MS.suspense_secs(it) == 0.0, "frase comum não tem pausa dramática")

func _test_settings_screen() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	while main.is_navigating and Time.get_ticks_msec() - t0 < 20000: await get_tree().create_timer(0.1).timeout
	SaveManager.settings.narr_read = "normal"
	SaveManager.settings.match_speed = 1.0
	main.go("settings")
	await get_tree().create_timer(0.8).timeout
	var sec: Label = null
	for l in main.current.find_children("*", "Label", true, false):
		if String((l as Label).text) == "LEITURA DA NARRAÇÃO": sec = l
	_check(sec != null, "Configurações: seção LEITURA DA NARRAÇÃO")
	var lenta_btn: BaseButton = null
	for b in main.current.find_children("*", "BaseButton", true, false):
		var txt := ""
		if b is Button: txt = String((b as Button).text)
		for l in b.find_children("*", "Label", true, false): txt += String((l as Label).text)
		if txt.strip_edges() == "Lenta": lenta_btn = b
	_check(lenta_btn != null, "Configurações: opção Lenta")
	await _shot(main, lenta_btn)
	if lenta_btn:
		lenta_btn.pressed.emit()
		await get_tree().create_timer(0.5).timeout
		_check(String(SaveManager.settings.get("narr_read", "")) == "lenta", "tocar em Lenta grava a escolha", String(SaveManager.settings.get("narr_read", "")))
	main.queue_free()
	await get_tree().process_frame

## Captura de evidência (só com `-- shots=PASTA`): a seção nova na tela de Configurações.
func _shot(main: Node, sec: Control) -> void:
	if sec == null: return
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("shots="): dir = String(a).substr(6)
	if dir == "" or sec == null: return
	var sc: ScrollContainer = null
	var n: Node = sec
	while n != null and sc == null:
		if n is ScrollContainer: sc = n
		n = n.get_parent()
	if sc:
		sc.ensure_control_visible(sec)
		await get_tree().process_frame
		sc.scroll_vertical += 260   # a seção inteira (título, texto e opções) no meio da tela
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join("v26.9_leitura_da_narracao.png"))
	print("  captura: ", dir.path_join("v26.9_leitura_da_narracao.png"))
