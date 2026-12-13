extends Node
## v23.2 MENU PRINCIPAL NOVO (referência do dono). Confere:
##  - o jogo abre no menu novo (palco 3D com o jogador e a estátua, logo, 4 ícones, 7 botões, destaques);
##  - cada botão recebe o próprio toque e nada passa da largura da tela;
##  - NOVA CARREIRA mostra os espaços; CONTINUAR entra na carreira;
##  - COMPETIÇÕES / MERCADO / SOCIAL / PERSONALIZAR entram pela porta oficial e abrem o módulo;
##  - sem carreira salva esses botões não abrem nada; o carrossel troca; o menu anterior continua.
## Com "shots" (sob xvfb) salva capturas.
const SLOT := 3
var ok := 0
var fail := 0
var shots := false
var out_dir := "user://menu3d_shots"
var main: Node

func check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else:
		fail += 1
		print("FAIL ", msg, ("  (" + extra + ")") if extra != "" else "")

func _snap(n: String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func btn(name: String) -> Button:
	if main.current == null: return null
	return main.current.find_child(name, true, false) as Button

func press(b: Button) -> void:
	UI._last_tap_ms = -1000
	b.pressed.emit()

func receiver_ok(b: Control) -> bool:
	if main.current.get("scroll"): main.current.scroll.ensure_control_visible(b)
	await get_tree().process_frame
	await get_tree().process_frame
	var m := InputEventMouseMotion.new()
	m.position = b.get_global_rect().get_center()
	Input.parse_input_event(m)
	await get_tree().process_frame
	var h: Control = get_viewport().gui_get_hovered_control()
	return h != null and (h == b or b.is_ancestor_of(h))

func wait_menu() -> void:
	var t := Time.get_ticks_msec()
	while (main.current_name != "menu" or main.is_navigating) and Time.get_ticks_msec() - t < 15000: await wait(0.1)
	await wait(0.8)

const BUTTONS := ["Botao_CONTINUAR_CARREIRA", "Botao_NOVA_CARREIRA", "Botao_CARREGAR_CARREIRA", "Botao_COMPETIÇÕES",
	"Botao_MERCADO_DA_BOLA", "Botao_FOOTBALL_SOCIAL", "Botao_PERSONALIZAR"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "shots": shots = true
		if a.begins_with("out="): out_dir = a.substr(4)
	if shots: DirAccess.make_dir_recursive_absolute(out_dir)
	get_tree().root.size = Vector2i(720, 1280)
	await get_tree().process_frame
	OS.low_processor_usage_mode = false
	var keep_loading: Variant = SaveManager.settings.get("loading", null)
	var keep_menu: Variant = SaveManager.settings.get("menu", null)
	SaveManager.settings.loading = "classico"     # este teste é do menu: abre rápido
	SaveManager.settings.erase("menu")              # sem escolha salva: o padrão é o menu novo
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.last_slot = SLOT
	SaveManager.delete_slot(SLOT)
	GameManager.new_career({"hero": "M01", "slot": SLOT, "seed": 21})
	for _k in 6: GameManager.auto_day()
	GameManager.close_career()
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await wait_menu()
	var m: Node = main.current
	check(main.current_name == "menu" and main.current_game_state == "MAIN_MENU", "o jogo abre no menu principal", main.current_name)
	check(m != null and m.get("stage") != null, "é o menu novo (palco 3D)")
	if m == null or m.get("stage") == null:
		_end(keep_loading, keep_menu)
		return
	var st: LoadingStage3D = m.stage
	check(st.menu and st.hero != null and st.statue != null, "jogador 3D e a estátua cinza ao fundo")
	check(st.on_screen(st.hero.position + Vector3(0, 1.55, 0), 0.02), "rosto do jogador no quadro")
	var t0 := st.t
	await wait(0.5)
	check(st.t > t0, "o palco anima sozinho (respiração e câmera)")
	check(m.find_child("Logo", true, false) != null and String(m.find_child("Logo", true, false).text) == "THE FOOTBALL LIFE", "logo THE FOOTBALL LIFE")
	for ic in ["Icone_Presente", "Icone_Mensagens", "Icone_Avisos", "Icone_Configuracoes"]:
		check(btn(ic) != null, "ícone de cima: " + ic)
	var vw := get_viewport().get_visible_rect().size.x
	for n in BUTTONS:
		var b := btn(n)
		check(b != null, "botão " + n)
		if b == null: continue
		var r := b.get_global_rect()
		check(r.position.x >= 0.0 and r.end.x <= vw + 0.5, n + " cabe na largura da tela", str(r))
		check(await receiver_ok(b), "toque em %s chega no próprio botão" % n)
	var car := btn("Destaques")
	check(car != null and (m._slides as Array).size() >= 2, "carrossel DESTAQUES DA TEMPORADA", str((m._slides as Array).size()))
	if m.has_method("_show_slide"): m.scroll.scroll_vertical = 0
	await wait(0.3)
	await _snap("menu_novo")
	if car != null:
		m.scroll.ensure_control_visible(car)
		await wait(0.2)
		await _snap("menu_novo_fim")
		var s0 := int(m._slide)
		var nx := car.find_child("Destaque_proximo", true, false) as Button
		check(nx != null, "seta do carrossel")
		if nx:
			press(nx)
			await wait(0.1)
			check(int(m._slide) == (s0 + 1) % (m._slides as Array).size(), "seta troca o destaque")
	# NOVA CARREIRA -> espaços
	press(btn("Botao_NOVA_CARREIRA"))
	await wait(0.4)
	var has_slot := false
	for b in main.current.find_children("*", "Button", true, false):
		for l in b.find_children("*", "Label", true, false):
			if String(l.text).begins_with("ESPAÇO"): has_slot = true
	check(has_slot and main.current_name == "menu", "NOVA CARREIRA mostra os espaços de save")
	await _snap("menu_novo_espacos")
	main.current.mode = ""
	main.current.refresh()
	await wait(0.4)
	# módulos da carreira pela porta oficial
	for it in [["Botao_COMPETIÇÕES", "club"], ["Botao_MERCADO_DA_BOLA", "transfers"], ["Botao_FOOTBALL_SOCIAL", "social"], ["Botao_PERSONALIZAR", "inventory"]]:
		var b := btn(String(it[0]))
		if b == null:
			check(false, "botão " + String(it[0]))
			continue
		press(b)
		var t := Time.get_ticks_msec()
		while main.current_name != String(it[1]) and Time.get_ticks_msec() - t < 4000: await wait(0.1)
		check(main.current_name == String(it[1]) and main.has_active_career and GameManager.has_career(),
			"%s abre %s dentro da carreira" % [it[0], it[1]], main.current_name)
		if String(it[1]) == "club": await _snap("menu_novo_competicoes")
		await wait(0.7)
		main.exit_to_menu()
		await wait_menu()
		check(main.current_name == "menu" and not GameManager.has_career(), "volta ao menu sem carreira aberta")
	# CONTINUAR
	press(btn("Botao_CONTINUAR_CARREIRA"))
	await wait(1.2)
	check(main.current_name == "home" and main.current_game_state == "CAREER", "CONTINUAR CARREIRA entra no INÍCIO", main.current_name)
	main.exit_to_menu()
	await wait_menu()
	# sem carreira salva: nada abre
	for i in range(1, SaveManager.SLOTS + 1):
		if SaveManager.has_slot(i) and i != SLOT: pass
	var others := false
	for i in range(1, SaveManager.SLOTS + 1):
		if i != SLOT and SaveManager.has_slot(i): others = true
	if not others:
		SaveManager.delete_slot(SLOT)
		main.current.refresh()
		await wait(0.4)
		check(btn("Botao_CONTINUAR_CARREIRA") == null, "sem save não há CONTINUAR")
		var mk: Node = main.current
		press(btn("Botao_MERCADO_DA_BOLA"))
		await wait(1.0)
		check(main.current == mk and main.current_name == "menu" and not GameManager.has_career(), "sem save, MERCADO não abre a carreira")
	# o menu anterior continua
	SaveManager.settings.menu = "classico"
	check(main.menu_scene() == main.SCREENS["menu"], "opção ANTERIOR abre o menu de antes")
	main.exit_to_menu()
	await wait_menu()
	check(main.current.get("stage") == null and main.current.find_children("Atalho_*", "Button", true, false).size() == 5, "menu anterior abre com os 5 atalhos")
	SaveManager.settings.menu = "novo"
	check(main.menu_scene() == main.MENU_3D, "opção NOVO abre o menu novo")
	# qualidade baixa
	var lowst := LoadingStage3D.new()
	lowst.menu = true
	lowst.low = true
	lowst.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lowst)
	await get_tree().process_frame
	check(lowst.stretch_shrink == 3 and lowst.statue != null, "menu em qualidade baixa monta")
	lowst.queue_free()
	_end(keep_loading, keep_menu)

func _end(keep_loading: Variant, keep_menu: Variant) -> void:
	if keep_loading == null: SaveManager.settings.erase("loading")
	else: SaveManager.settings.loading = keep_loading
	if keep_menu == null: SaveManager.settings.erase("menu")
	else: SaveManager.settings.menu = keep_menu
	print("MENU3D ok=%d fail=%d" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)
