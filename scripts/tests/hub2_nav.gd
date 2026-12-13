extends "res://scripts/tests/nav_audit.gd"
## v22.5: a mesma auditoria de navegação por toques reais, agora no HUB 2.0 (padrão).
## No HUB 2.0 a barra de baixo só aparece no HUB (INÍCIO); dentro dos módulos o caminho é o
## botão [<] da barra de contexto. Aqui conferimos os caminhos que o nav_audit (feito para a
## interface clássica) não alcança com a barra escondida.
##   xvfb-run -a godot --path . res://scenes/tests/hub2_nav.tscn

func back_pill() -> Button:
	for b in main.top.find_children("*", "Button", true, false):
		if b.visible and String(b.tooltip_text) == "Voltar": return b
	return null

func _ready() -> void:
	await get_tree().process_frame
	OS.low_processor_usage_mode = false
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.last_slot = SLOT
	var had_ui := SaveManager.settings.has("ui_hub")
	var keep_ui = SaveManager.settings.get("ui_hub", "")
	SaveManager.settings.erase("ui_hub")   # padrão: HUB 2.0
	SaveManager.delete_slot(SLOT)
	GameManager.new_career({"hero": "M01", "slot": SLOT, "seed": 21})
	for _k in 8: GameManager.auto_day()
	GameManager.close_career()
	# v23.2: confere os atalhos do menu anterior; o menu novo tem o menu3d_test
	SaveManager.settings.menu = "classico"
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t_menu < 16000: await wait(0.1)
	await wait(1.6)
	ok(ImmersiveMode.enabled() and main.current_name == "menu", "HUB 2.0 ligado e o jogo abre no MENU PRINCIPAL")
	await test_shortcuts("menu")

	print("\n-- CONTINUAR CARREIRA: entra no HUB --")
	var cont := menu_button("CONTINUAR CARREIRA")
	await reveal(cont)
	var p := center(cont)
	await tap(p)
	await tap(p)
	await wait(1.2)
	ok(main.current_name == "home" and main.current_game_state == "CAREER" and main.top.visible, "CONTINUAR CARREIRA entra no HUB", main.current_name)
	ok(main.host.get_child_count() == 1, "toque duplo em CONTINUAR não abre duas telas", "%d tela(s)" % main.host.get_child_count())
	ok(main.nav.get_parent().visible, "no HUB a barra de baixo aparece")

	print("\n-- módulos pelo HUB: CLUBE e PARTIDA --")
	for pair in [["CLUBE", "club", "CLUB"], ["PARTIDA", "match", "MATCH"]]:
		var tl := menu_button(String(pair[0]))
		ok(tl != null, "atalho %s existe no HUB" % pair[0])
		if tl == null: continue
		await reveal(tl)
		ok(await receiver_ok(tl), "toque no atalho %s chega no próprio botão" % pair[0])
		var tp := center(tl)
		await tap(tp)
		await tap(tp)   # toque duplo de propósito
		await wait(0.8)
		ok(main.current_name == pair[1] and main.current_game_state == pair[2], "atalho %s abre %s" % [pair[0], pair[1]], main.current_name)
		ok(main.host.get_child_count() == 1, "toque duplo no atalho %s abre uma tela só" % pair[0], "%d" % main.host.get_child_count())
		ok(not main.nav.get_parent().visible, "%s: barra de baixo escondida (tela imersiva)" % pair[1])
		var bp := back_pill()
		ok(bp != null, "%s: botão [<] na barra de contexto" % pair[1])
		if bp:
			await tap(center(bp))
			await wait(0.8)
		ok(main.current_name == "home", "%s: [<] volta ao HUB" % pair[1], main.current_name)
		await wait(0.4)

	print("\n-- PARTIDA pela barra de baixo do HUB --")
	await tap(center(main._nav_btns.match.b))
	await wait(0.8)
	ok(main.current_name == "match" and main.current_game_state == "MATCH", "no HUB, a aba PARTIDA abre a PARTIDA", main.current_name)
	main._back()
	await wait(0.8)
	ok(main.current_name == "home", "VOLTAR do Android na PARTIDA (antes do apito) volta ao HUB", main.current_name)
	await wait(0.4)

	print("\n-- SALVAR E VOLTAR AO MENU pelo HUB --")
	await tap(center(main._nav_btns.more.b))
	await wait(0.8)
	var back: Button = null
	for b in main.current.find_children("*", "Button", true, false):
		if String(b.text) == "SALVAR E VOLTAR AO MENU": back = b
	ok(back != null, "botão SALVAR E VOLTAR AO MENU existe")
	if back:
		await reveal(back)
		await tap(center(back))
		await wait(1.4)
	ok(main.current_name == "menu" and main.current_game_state == "MAIN_MENU" and not main.has_active_career and not GameManager.has_career() and not main.top.visible,
		"voltou ao MENU PRINCIPAL sem carreira aberta por baixo", main.current_game_state)
	await wait(1.2)
	await test_shortcuts("menu de novo")

	print("\n-- VOLTAR do Android fora da carreira --")
	main.go("settings")
	await wait(0.5)
	ok(main.current_name == "settings" and not main.top.visible, "Configurações (sem carreira) abre sem barras da carreira")
	main._back()
	await wait(0.5)
	ok(main.current_name == "menu", "VOLTAR em Configurações (sem carreira) retorna ao menu", main.current_name)

	SaveManager.delete_slot(SLOT)
	if had_ui: SaveManager.settings.ui_hub = keep_ui
	SaveManager.save_settings()
	print("\nHUB2 NAVEGAÇÃO: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
