extends Node
## Auditoria de NAVEGAÇÃO com toques reais (InputEventScreenTouch via Input), na cena principal:
## o menu principal não pode abrir módulos da carreira pelos atalhos; a carreira só começa pelos
## fluxos oficiais; toque duplo não abre duas telas; nenhuma camada invisível rouba o toque;
## e o código não tem rotas paralelas de entrada na carreira.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://scenes/tests/nav_audit.tscn

const SLOT := 3
var main: Node
var fails := 0

func ok(c: bool, name: String, extra: String = "") -> void:
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + name + ("  (" + extra + ")" if extra != "" else ""))

func touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)

func tap(pos: Vector2) -> void:
	touch(pos, true)
	await get_tree().process_frame
	touch(pos, false)
	await get_tree().process_frame
	await get_tree().process_frame

func screen_to_vp(p: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * p

func center(c: Control) -> Vector2:
	return screen_to_vp(c.get_global_rect().get_center())

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

## Quem recebe o toque nesse ponto? Precisa ser o próprio botão (ou um filho dele).
func receiver_ok(b: Control) -> bool:
	var m := InputEventMouseMotion.new()
	m.position = center(b)
	Input.parse_input_event(m)
	await get_tree().process_frame
	var h: Control = get_viewport().gui_get_hovered_control()
	return h != null and (h == b or b.is_ancestor_of(h))

func shortcuts() -> Array:
	return main.current.find_children("Atalho_*", "Button", true, false)

func menu_button(text: String) -> Button:
	for b in main.current.find_children("*", "Button", true, false):
		for l in b.find_children("*", "Label", true, false):
			if l.text == text: return b
	return null

func reveal(c: Control) -> void:
	var scr = main.current
	if scr.get("scroll") and scr.scroll:
		scr.scroll.ensure_control_visible(c)
		await get_tree().process_frame
		await get_tree().process_frame

## Testes 1–5 / 8: os cinco atalhos no MENU PRINCIPAL não trocam a cena.
func test_shortcuts(tag: String) -> void:
	var menu_node: Node = main.current
	var sc := shortcuts()
	ok(sc.size() == 5, "%s: os 5 atalhos continuam visíveis no menu" % tag, str(sc.size()))
	for b in sc:
		var nm := String(b.name).trim_prefix("Atalho_")
		await reveal(b)
		ok(await receiver_ok(b), "%s: o toque em %s chega no próprio botão (nenhuma camada por cima)" % [tag, nm])
		var hosts0: int = main.host.get_child_count()
		await tap(center(b))
		await wait(0.45)
		ok(main.current == menu_node and main.current_name == "menu" and main.current_game_state == "MAIN_MENU"
			and main.host.get_child_count() == hosts0 and not GameManager.has_career() and not main.top.visible,
			"%s: tocar %s continua no MENU PRINCIPAL" % [tag, nm], "%s / %s" % [main.current_name, main.current_game_state])
		await wait(0.35)   # passa a proteção de toque duplo antes do próximo

func _ready() -> void:
	await get_tree().process_frame
	OS.low_processor_usage_mode = false
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.last_slot = SLOT
	# uma carreira salva no disco (para existir CONTINUAR CARREIRA) e nada carregado na memória
	SaveManager.delete_slot(SLOT)
	GameManager.new_career({"hero": "M01", "slot": SLOT, "seed": 21})
	for _k in 8: GameManager.auto_day()
	GameManager.close_career()
	# v23.2: esta auditoria é do menu anterior (atalhos, COMO JOGAR); o menu novo tem o menu3d_test
	SaveManager.settings.menu = "classico"
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await wait(3.6)
	# a abertura dura ~3 s; com renderização lenta (software), espera o menu até 8 s
	var t_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t_menu < 16000: await wait(0.1)
	ok(main.current_name == "menu" and main.current_game_state == "MAIN_MENU" and not main.has_active_career, "o jogo abre no MENU PRINCIPAL", main.current_game_state)
	await wait(1.6)   # animações de entrada do menu

	print("\n-- TESTES 1 a 5: atalhos no menu principal --")
	await test_shortcuts("menu")

	print("\n-- botões do menu: cada um recebe só o seu toque --")
	for t in ["CONTINUAR CARREIRA", "NOVA CARREIRA", "CARREGAR CARREIRA", "CONFIGURAÇÕES", "COMO JOGAR"]:
		var mb := menu_button(t)
		if mb == null:
			ok(false, "botão %s existe" % t)
			continue
		await reveal(mb)
		ok(await receiver_ok(mb), "toque em %s chega no próprio botão" % t)

	print("\n-- TESTE 6: CONTINUAR CARREIRA e depois CLUBE --")
	var cont := menu_button("CONTINUAR CARREIRA")
	await reveal(cont)
	var p := center(cont)
	await tap(p)
	await tap(p)   # toque duplo de propósito
	await wait(0.1)
	await tap(p)
	await wait(1.0)
	ok(main.current_name == "home" and main.current_game_state == "CAREER" and main.has_active_career and main.top.visible,
		"CONTINUAR CARREIRA entra na carreira (INÍCIO)", "%s / %s" % [main.current_name, main.current_game_state])
	ok(main.host.get_child_count() == 1, "toque duplo em CONTINUAR não abre duas telas", "%d tela(s)" % main.host.get_child_count())
	await tap(center(main._nav_btns.club.b))
	await wait(0.6)
	ok(main.current_name == "club" and main.current_game_state == "CLUB", "dentro da carreira, CLUBE abre o CLUBE", main.current_name)

	print("\n-- TESTE 7: PARTIDA dentro da carreira --")
	await wait(0.35)
	await tap(center(main._nav_btns.match.b))
	await wait(0.6)
	ok(main.current_name == "match" and main.current_game_state == "MATCH", "dentro da carreira, PARTIDA abre a PARTIDA", main.current_name)

	print("\n-- toque duplo / toques rápidos na barra da carreira --")
	await wait(0.35)
	var pb: Vector2 = center(main._nav_btns.player.b)
	var tb: Vector2 = center(main._nav_btns.training.b)
	await tap(pb)
	await tap(tb)   # segundo toque durante a transição: recusado
	await wait(0.7)
	ok(main.host.get_child_count() == 1 and main.current_name == "player", "toques rápidos não empilham telas (fica a primeira)", "%s, %d tela(s)" % [main.current_name, main.host.get_child_count()])
	await wait(0.35)
	await tap(center(main._nav_btns.home.b))
	await tap(center(main._nav_btns.home.b))
	await wait(0.7)
	ok(main.host.get_child_count() == 1 and main.current_name == "home", "toque duplo numa aba abre uma tela só")

	print("\n-- TESTE 8: voltar ao menu e testar os atalhos de novo --")
	await wait(0.35)
	await tap(center(main._nav_btns.more.b))
	await wait(0.7)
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

	print("\n-- botão VOLTAR do Android no menu/telas de entrada --")
	main.go("settings")
	await wait(0.5)
	main._back()
	await wait(0.5)
	ok(main.current_name == "menu", "VOLTAR em Configurações (sem carreira) retorna ao menu")

	print("\n-- auditoria do código: uma única porta para a carreira --")
	audit_code()

	SaveManager.delete_slot(SLOT)
	print("\nNAVEGAÇÃO: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)

## Varre os scripts do jogo (fora dos testes) procurando rotas paralelas de navegação/entrada.
func audit_code() -> void:
	var files := []
	_collect("res://scripts", files)
	var hits := {"change_scene": [], "load_slot": [], "new_career": [], "enter_career": [], "go_def": [], "nav_class": [], "current_name_set": []}
	for f in files:
		if String(f).begins_with("res://scripts/tests/"): continue
		var src := FileAccess.get_file_as_string(f)
		var lines := src.split("\n")
		for i in lines.size():
			var ln: String = lines[i]
			var code := ln.split("#")[0]
			var at := "%s:%d" % [String(f).get_file(), i + 1]
			if "change_scene" in code: hits.change_scene.append(at)
			if "GameManager.load_slot(" in code: hits.load_slot.append(at)
			if "GameManager.new_career(" in code: hits.new_career.append(at)
			if "enter_career(" in code and not "func enter_career" in code: hits.enter_career.append(at)
			if code.begins_with("func go(") : hits.go_def.append(at)
			if "class_name" in code and ("Navigation" in code or "BottomBar" in code or "MainMenu" in code or "CareerMenu" in code): hits.nav_class.append(at)
			if code.strip_edges().begins_with("current_name =") or code.strip_edges().begins_with("current_name="): hits.current_name_set.append(at)
	ok(hits.change_scene.is_empty(), "nenhum change_scene (uma cena raiz só)", str(hits.change_scene))
	ok(hits.go_def == ["main.gd:%d" % _line_of("res://scripts/ui/main.gd", "func go(")], "uma única função de navegação (main.go)", str(hits.go_def))
	ok(hits.nav_class.is_empty(), "nenhuma classe de navegação paralela", str(hits.nav_class))
	ok(hits.current_name_set.size() == 1, "a tela atual só é definida em main.go", str(hits.current_name_set))
	ok(hits.load_slot.size() == 1 and String(hits.load_slot[0]).begins_with("menu_screen.gd"), "carregar carreira só pelo CONTINUAR/CARREGAR do menu", str(hits.load_slot))
	ok(hits.new_career.size() == 1 and String(hits.new_career[0]).begins_with("creation_screen.gd"), "criar carreira só pela tela de criação", str(hits.new_career))
	var ec_files := {}
	for h in hits.enter_career: ec_files[String(h).split(":")[0]] = true
	ok(ec_files.keys().all(func(k): return k in ["menu_screen.gd", "creation_screen.gd", "main.gd"]), "entrar na carreira só pelos fluxos oficiais", str(hits.enter_career))
	var menu_src := FileAccess.get_file_as_string("res://scripts/ui/screens/menu_screen.gd")
	var sc_fn := menu_src.substr(menu_src.find("func _on_shortcut"), 700)
	ok(not "load_slot" in sc_fn and not "enter_career" in sc_fn, "atalhos do menu não carregam nem entram na carreira")

func _line_of(path: String, needle: String) -> int:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for i in lines.size():
		if lines[i].begins_with(needle): return i + 1
	return -1

func _collect(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.ends_with(".gd"): out.append(dir + "/" + f)
	for sd in d.get_directories():
		_collect(dir + "/" + sd, out)
