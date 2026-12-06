extends Node
## Auditoria de toque: eventos de touchscreen de verdade (InputEventScreenTouch/Drag via Input),
## em todas as telas. Mede toque curto, rolagem arrastando sobre botões/cards, toque acidental
## durante a rolagem e tamanho mínimo das áreas de toque.
##   godot --headless --path . res://scenes/tests/touch_audit.tscn

var main: Node
var report: Array = []
var fails := 0
var presses := 0

func ok(c: bool, name: String, extra: String = "") -> void:
	if not c: fails += 1
	var line := ("  OK   " if c else "  FAIL ") + name + ("  (" + extra + ")" if extra != "" else "")
	print(line)
	report.append(line)

func touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)

func drag(from: Vector2, to: Vector2, steps: int = 10) -> void:
	touch(from, true)
	await get_tree().process_frame
	var last := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = p
		d.relative = p - last
		d.velocity = (p - last) * 60.0
		last = p
		Input.parse_input_event(d)
		await get_tree().process_frame
	touch(to, false)
	await get_tree().process_frame
	await get_tree().process_frame

func tap(pos: Vector2) -> void:
	touch(pos, true)
	await get_tree().process_frame
	touch(pos, false)
	await get_tree().process_frame
	await get_tree().process_frame

func screen_to_vp(p: Vector2) -> Vector2:
	# eventos de toque chegam em coordenadas de janela; converte do espaço do viewport
	return get_viewport().get_screen_transform() * p

func visible_buttons(root: Node) -> Array:
	var vr := get_viewport().get_visible_rect()
	# visível = dentro da área rolável da tela (não escondido atrás das barras de cima/baixo)
	var sc = root.get("scroll")
	if sc is ScrollContainer and is_instance_valid(sc): vr = vr.intersection((sc as Control).get_global_rect())
	return root.find_children("*", "BaseButton", true, false).filter(func(b):
		return b.is_visible_in_tree() and not b.disabled and vr.encloses(b.get_global_rect().grow(-2)))

func _ready() -> void:
	await get_tree().process_frame
	GameManager.muted_signals = false
	SaveManager.settings.hugo_tips = false
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M02", "slot": 3, "seed": 9})
	for _k in 30: GameManager.auto_day()
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	var vp := get_viewport().get_visible_rect().size
	print("viewport ", vp, " janela ", DisplayServer.window_get_size())
	var screens := ["home", "player", "training", "match", "club", "more", "calendar", "news", "achievements", "life",
		"relationships", "transfers", "settings", "hugo", "hof", "social", "medical", "studio", "inventory", "shop", "missions"]
	var small := {}
	for sc in screens:
		main.go(sc)
		await get_tree().create_timer(1.0).timeout
		var cur: Control = main.current
		# 1) rolagem arrastando por cima de botões/cards
		if cur.get("scroll") and cur.scroll and cur.scroll.get_v_scroll_bar().max_value > cur.scroll.size.y + 50:
			var bts := visible_buttons(cur)
			var start := Vector2(vp.x * 0.5, vp.y * 0.7)
			if bts.size() > 0:
				start = (bts[min(2, bts.size() - 1)] as Control).get_global_rect().get_center()
			var y0: int = cur.scroll.scroll_vertical
			var st0 := JSON.stringify(SaveManager.fix_types(GameManager.s)).hash()
			var modal0: bool = main.modal_open
			var name0: String = main.current_name
			await drag(screen_to_vp(start), screen_to_vp(start + Vector2(0, -420)))
			await get_tree().create_timer(0.5).timeout
			var moved: int = cur.scroll.scroll_vertical - y0 if is_instance_valid(cur) else 0
			var side_effect: bool = main.current_name != name0 or main.modal_open != modal0 or JSON.stringify(SaveManager.fix_types(GameManager.s)).hash() != st0
			var room: int = int(cur.scroll.get_v_scroll_bar().max_value - cur.scroll.size.y) - y0
			ok(moved >= mini(120, room - 4), "%s: arrastar sobre botão/card rola a tela" % sc, "rolou %d de %d px disponíveis" % [moved, room])
			ok(not side_effect, "%s: arrastar não aciona botão sem querer" % sc)
			if main.modal_open: main.close_modal()
			if main.current_name != sc:
				main.go(sc)
				await get_tree().create_timer(0.6).timeout
		# 2) tamanho mínimo das áreas de toque (48dp ~ 80 px neste viewport de 720 de largura)
		for b in main.current.find_children("*", "BaseButton", true, false):
			if not b.is_visible_in_tree(): continue
			var r: Rect2 = b.get_global_rect()
			if r.size.y < 72 or r.size.x < 72:
				var key := "%s:%s" % [sc, b.get_class()]
				small[key] = small.get(key, 0) + 1
	print("\n  Botões menores que 72px (por tela): ", small)
	ok(small.is_empty(), "áreas de toque com tamanho mínimo", str(small.size()) + " grupo(s) pequenos")
	# 3) toque curto aciona: aba JOGADOR na navegação
	main.go("home")
	await get_tree().create_timer(0.8).timeout
	var navb: Control = main._nav_btns.player.b
	await tap(screen_to_vp(navb.get_global_rect().get_center()))
	await get_tree().create_timer(0.5).timeout
	ok(main.current_name == "player", "toque curto na navegação abre a aba", main.current_name)
	# toque num botão dentro da rolagem (opção do dia)
	main.go("home")
	await get_tree().create_timer(0.9).timeout
	var opts: Array = visible_buttons(main.current).filter(func(b): return b.text == "" and b.get_global_rect().size.y >= 90)
	if opts.size() > 0:
		var before: bool = GameManager.today().done
		await tap(screen_to_vp((opts[0] as Control).get_global_rect().get_center()))
		await get_tree().create_timer(0.6).timeout
		ok(main.modal_open or GameManager.today().done != before or main.current.get_meta("picking", false), "toque curto numa opção dentro da rolagem funciona")
		if main.modal_open: main.close_modal()
	# toque duplo rápido em AVANÇAR não pode pular 2 dias
	main.go("home")
	await get_tree().create_timer(0.8).timeout
	if not GameManager.today().done and GameManager.today().t != "PARTIDA":
		GameManager.do_action(GameManager.actions()[0].id, {"k": "fin", "ints": 1, "i": 0})
		if not GameManager.today().done: GameManager.today().done = true
		main.current.refresh()
		await get_tree().create_timer(0.8).timeout
	var advb: Array = visible_buttons(main.current).filter(func(b): return String(b.text).begins_with("AVANÇAR"))
	if advb.size() > 0:
		var d0 := int(GameManager.s.day)
		var pos := screen_to_vp((advb[0] as Control).get_global_rect().get_center())
		await tap(pos)
		await tap(pos)
		await get_tree().create_timer(0.6).timeout
		ok(int(GameManager.s.day) == d0 + 1, "toque duplo rápido em AVANÇAR avança só 1 dia", "%d -> %d" % [d0, GameManager.s.day])
	# janela longa (notificações) cabe na tela com rolagem
	main.show_notifications()
	await get_tree().create_timer(0.5).timeout
	var cards: Array = main.overlay.find_children("*", "PanelContainer", true, false)
	var fits := true
	for c in cards:
		if c.is_visible_in_tree() and c.get_global_rect().size.y > get_viewport().get_visible_rect().size.y: fits = false
	ok(fits, "janela de notificações cabe na tela")
	main.close_modal()
	# tempo para montar cada tela (resposta ao toque numa aba)
	var times := {}
	for sc in ["home", "player", "training", "match", "club", "more", "calendar", "news", "achievements", "life", "relationships", "transfers", "settings", "studio", "hugo", "hof", "social", "medical", "inventory", "shop", "missions"]:
		var t0 := Time.get_ticks_usec()
		main.go(sc)
		await get_tree().process_frame
		times[sc] = int((Time.get_ticks_usec() - t0) / 1000)
		await get_tree().create_timer(0.3).timeout
	print("  ms por tela: ", times)
	var worst := 0
	for k in times: worst = maxi(worst, times[k])
	ok(worst < 250, "todas as telas abrem rápido", "pior: %d ms" % worst)
	print("\nTOQUE: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
