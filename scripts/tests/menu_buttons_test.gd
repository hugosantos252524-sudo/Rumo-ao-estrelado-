extends Node
## v27.1: cada botão do menu principal faz a SUA função (pedido do dono: "quando eu aperto um botão
## ele entra no jogo"). Antes, COMPETIÇÕES, MERCADO DA BOLA, FOOTBALL SOCIAL, PERSONALIZAR e o sino
## de Avisos entravam no INÍCIO da carreira e só 0,75 s depois tentavam abrir o módulo; se a entrada
## demorava ou era desviada, o jogador ficava no jogo e o módulo não abria.
## Aqui cada botão é tocado com um toque de tela de verdade (aperta e solta no centro) e confere:
##  - o destino é o módulo pedido, direto, sem passar pelo INÍCIO;
##  - CONTINUAR entra no INÍCIO; NOVA e CARREGAR mostram os espaços sem abrir carreira;
##  - Configurações, Presente e Mensagens abrem a própria tela sem abrir carreira;
##  - arrastar para rolar a tela começando em cima de um botão não dispara o botão.
## Carreira de teste no slot 3 (o arquivo de antes volta no fim).
const SLOT := 3
const BACKUP := "user://test_backup_menu_buttons"
var ok := 0
var fail := 0
var main: Node
var _seen: Array = []
var shots := ""   # "shots=DIR": salva a tela de cada destino (evidência)

func check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func btn(n: String) -> Button:
	if main.current == null: return null
	return main.current.find_child(n, true, false) as Button

## Toque de verdade: aperta e solta no centro do botão (o Godot converte em clique para a interface).
func tap(b: Button) -> void:
	if b == null:
		check(false, "botão encontrado na tela")
		return
	UI._last_tap_ms = -1000
	if main.current.get("scroll"): main.current.scroll.ensure_control_visible(b)
	await get_tree().process_frame
	await get_tree().process_frame
	var p := b.get_global_rect().get_center()
	var d := InputEventScreenTouch.new()
	d.index = 0
	d.position = p
	d.pressed = true
	Input.parse_input_event(d)
	await get_tree().process_frame
	var u := InputEventScreenTouch.new()
	u.index = 0
	u.position = p
	u.pressed = false
	Input.parse_input_event(u)
	await get_tree().process_frame

## Anota cada tela por onde o jogo passa (para saber se passou pelo INÍCIO).
func _track() -> void:
	while is_inside_tree():
		if main and (_seen.is_empty() or _seen[-1] != main.current_name): _seen.append(String(main.current_name))
		await get_tree().process_frame

func _snap(n: String) -> void:
	if shots == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, n])

func wait_for(name: String, secs := 4.0) -> void:
	var t := Time.get_ticks_msec()
	while (main.current_name != name or main.is_navigating) and Time.get_ticks_msec() - t < int(secs * 1000.0): await wait(0.05)
	await wait(0.9)   # espera também um "abre depois" atrasado (o defeito antigo usava 0,75 s)

func wait_menu() -> void:
	var t := Time.get_ticks_msec()
	while (main.current_name != "menu" or main.is_navigating) and Time.get_ticks_msec() - t < 15000: await wait(0.1)
	await wait(0.6)

func back_to_menu() -> void:
	main.exit_to_menu()
	await wait_menu()
	if main.current and main.current.get("mode") != "":
		main.current.mode = ""
		main.current.refresh()
		await wait(0.4)

func _ready() -> void:
	get_tree().root.size = Vector2i(720, 1280)
	await get_tree().process_frame
	OS.low_processor_usage_mode = false
	print("== BOTÕES DO MENU (v27.1) ==")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = a.substr(6)
	if shots != "": DirAccess.make_dir_recursive_absolute(shots)
	var keep: Dictionary = {}
	for suf in ["", ".bak", ".tmp"]:
		var p: String = SaveManager.path(SLOT) + String(suf)
		if FileAccess.file_exists(p): keep[p] = FileAccess.get_file_as_bytes(p)
	var keep_set := {}
	for k in ["loading", "menu", "hugo_tips", "last_slot"]:
		if SaveManager.settings.has(k): keep_set[k] = SaveManager.settings[k]
	SaveManager.settings.loading = "classico"
	SaveManager.settings.erase("menu")
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.last_slot = SLOT
	# cópia em disco antes de apagar: se o teste parar no meio, o save do slot 3 continua guardado
	DirAccess.make_dir_recursive_absolute(BACKUP)
	for p in keep:
		var bf := FileAccess.open(BACKUP + "/" + String(p).get_file(), FileAccess.WRITE)
		if bf: bf.store_buffer(keep[p]); bf.close()
	SaveManager.delete_slot(SLOT)
	GameManager.new_career({"hero": "M01", "slot": SLOT, "seed": 27})
	for _k in 4: GameManager.auto_day()
	GameManager.close_career()
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await wait_menu()
	_track()
	check(main.current_name == "menu" and main.current.get("stage") != null, "abre no menu novo", main.current_name)
	# módulos da carreira: direto no módulo, sem passar pelo INÍCIO
	for it in [["Botao_COMPETIÇÕES", "club"], ["Botao_MERCADO_DA_BOLA", "transfers"], ["Botao_FOOTBALL_SOCIAL", "social"],
			["Botao_PERSONALIZAR", "inventory"], ["Icone_Avisos", "notifs"]]:
		var b := btn(String(it[0]))
		if b == null:
			check(false, "botão " + String(it[0]))
			continue
		_seen = [String(main.current_name)]
		await tap(b)
		await wait_for(String(it[1]))
		check(main.current_name == String(it[1]) and GameManager.has_career(), "%s abre %s" % [it[0], it[1]], main.current_name)
		check(not "home" in _seen, "%s não passa pelo INÍCIO" % it[0], " > ".join(_seen))
		await _snap("v27.1_menu_%s" % String(it[1]))
		await back_to_menu()
	# CONTINUAR: entra no INÍCIO
	_seen = ["menu"]
	await tap(btn("Botao_CONTINUAR_CARREIRA"))
	await wait_for("home")
	check(main.current_name == "home" and GameManager.has_career(), "CONTINUAR entra no INÍCIO", main.current_name)
	await back_to_menu()
	# NOVA e CARREGAR: só mostram os espaços
	for n in ["Botao_NOVA_CARREIRA", "Botao_CARREGAR_CARREIRA"]:
		await tap(btn(n))
		await wait(0.6)
		var slots := 0
		for l in main.current.find_children("*", "Label", true, false):
			if String(l.text).begins_with("ESPAÇO"): slots += 1
		check(main.current_name == "menu" and slots > 0 and not GameManager.has_career(), "%s mostra os espaços sem abrir carreira" % n, "%s, %d espaços" % [main.current_name, slots])
		main.current.mode = ""
		main.current.refresh()
		await wait(0.5)
	# ícones de cima que não são da carreira
	for it in [["Icone_Configuracoes", "settings"], ["Icone_Presente", "studio"], ["Icone_Mensagens", "studio"]]:
		var b := btn(String(it[0]))
		if b == null:
			check(false, "ícone " + String(it[0]))
			continue
		await tap(b)
		await wait_for(String(it[1]), 3.0)
		check(main.current_name == String(it[1]) and not GameManager.has_career(), "%s abre %s sem abrir carreira" % [it[0], it[1]], main.current_name)
		await back_to_menu()
	# arrastar começando em cima do CONTINUAR rola a tela e não entra no jogo
	var cb := btn("Botao_CONTINUAR_CARREIRA")
	if cb:
		main.current.scroll.ensure_control_visible(cb)
		await wait(0.2)
		var p := cb.get_global_rect().get_center()
		var y0: int = main.current.scroll.scroll_vertical
		var d := InputEventScreenTouch.new()
		d.position = p
		d.pressed = true
		Input.parse_input_event(d)
		await get_tree().process_frame
		for k in 8:
			var dr := InputEventScreenDrag.new()
			dr.position = p + Vector2(0, -12.0 * (k + 1))
			dr.relative = Vector2(0, -12)
			Input.parse_input_event(dr)
			await get_tree().process_frame
		var u := InputEventScreenTouch.new()
		u.position = p + Vector2(0, -96)
		u.pressed = false
		Input.parse_input_event(u)
		await wait(1.2)
		check(main.current_name == "menu" and not GameManager.has_career(), "arrastar sobre CONTINUAR rola e não entra no jogo", main.current_name)
		check(int(main.current.scroll.scroll_vertical) != y0 or main.current.scroll.get_v_scroll_bar().max_value <= main.current.scroll.size.y + 1, "a tela rolou")
	# limpeza
	main.queue_free()
	await wait(0.3)
	if GameManager.has_career(): GameManager.close_career()
	SaveManager.delete_slot(SLOT)
	for p in keep:
		var f := FileAccess.open(String(p), FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	for k in ["loading", "menu", "hugo_tips", "last_slot"]:
		if keep_set.has(k): SaveManager.settings[k] = keep_set[k]
		else: SaveManager.settings.erase(k)
	SaveManager.save_settings()   # as escolhas de teste não ficam no disco
	for p in keep:
		DirAccess.remove_absolute(BACKUP + "/" + String(p).get_file())
	if ok + fail < 19: fail += 1   # um erro de script no meio não passa como aprovado
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)
