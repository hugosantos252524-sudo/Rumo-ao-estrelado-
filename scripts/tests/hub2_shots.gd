extends Node
## v22.5 (HUB 2.0): interface imersiva. Abre o jogo pela cena principal, cria uma carreira de teste e
## percorre: HUB (cabeçalho, próximo compromisso, notícias/eventos, resumo, atalhos), cada módulo
## (barra de baixo some, VOLTAR leva de volta, a rolagem do HUB volta onde estava), a partida
## imersiva (placar compacto, campo maior, lance decisivo, pausa, VOLTAR do Android, finalização 3D,
## fim de jogo), a interface CLÁSSICA (reversão), outras resoluções e o save intacto.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/hub2_shots.tscn

const OUT := "user://shots_hub2"
var fails := 0
var main: Node
var ms: MatchEngine

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	var save_ver := int(SaveManager.SAVE_VERSION)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	SaveManager.settings.lance3d_ctrl = "assistir"
	SaveManager.settings.lance3d_play = "nunca"
	SaveManager.settings.erase("ui_hub")          # padrão: HUB 2.0
	SaveManager.settings.erase("android_fs")
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
	await _wait(1.0)
	_check(not main.top.visible and not main.nav.get_parent().visible, "menu principal: sem barras da carreira")
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2250})
	var keys0: Array = GameManager.s.keys()
	main.enter_career()
	await _wait(1.2)

	print("\n-- 1) HUB 2.0 --")
	_check(ImmersiveMode.enabled() and main.current_name == "home", "o padrão é o HUB 2.0 e a carreira entra no HUB")
	_check(main.top.visible and main.top_mode == "hub", "HUB: cabeçalho do jogador em cima", main.top_mode)
	_check(main.nav.get_parent().visible, "HUB: navegação principal visível embaixo")
	var s := GameManager.s
	var top_txt := _texts(main.top)
	_check(String(s.nick).to_upper() in top_txt and ("%d ANOS" % int(s.age)) in top_txt and String(s.pos).to_upper() in top_txt, "cabeçalho com nome, posição e idade reais")
	_check(str(PlayerLogic.ovr(s)) in top_txt and ("%d%%" % int(s.en)) in top_txt and FinanceSys.fmt(float(s.money)) in top_txt, "cabeçalho com OVR, energia e saldo reais")
	var home_txt := _texts(main.current)
	for t in ["PRÓXIMO COMPROMISSO", "NOTÍCIAS", "EVENTOS", "RESUMO DA CARREIRA", "JOGADOR", "TREINAMENTO", "PARTIDA", "CLUBE", "VIDA PESSOAL", "CALENDÁRIO"]:
		_check(t in home_txt, "HUB mostra " + t)
	_check(("TEMPORADA %d" % (CalendarSys.FIRST_YEAR + int(s.seas) - 1)) in home_txt, "faixa com a data e a temporada do save")
	_check(_dead_buttons(main.current).is_empty() and _dead_buttons(main.top).is_empty(), "HUB: nenhum botão sem ação", str(_dead_buttons(main.current)))
	await _shot("01_hub_topo")
	await _scroll_to(main.current, 900)
	await _shot("02_hub_meio")
	await _scroll_to(main.current, 1900)
	await _shot("03_hub_atalhos")
	_check(_overflow(main.current) <= 2.0 and _overflow(main.top) <= 2.0, "HUB: nada passa da largura da tela", str(_overflow(main.current)))

	print("\n-- 2) módulos pelos atalhos do HUB: barra de baixo some, VOLTAR volta, rolagem preservada --")
	var shots := {"player": "04_jogador", "training": "05_treinamento", "club": "06_clube", "life": "07_vida", "calendar": "08_calendario"}
	for target in ["player", "training", "club", "life", "calendar"]:
		await _scroll_to(main.current, 700)
		var y0: int = main.current.scroll.scroll_vertical
		var tile := _tile(target)
		_check(tile != null, "atalho do HUB para " + target)
		if tile == null: continue
		tile.pressed.emit()
		await _wait(0.9)
		_check(main.current_name == target, "o atalho abre " + target, main.current_name)
		_check(not main.nav.get_parent().visible and main.top_mode == "ctx", target + ": navegação de baixo oculta e barra de contexto em cima")
		_check(String(ImmersiveMode.TITLES[target][0]) in _texts(main.top), target + ": título do módulo na barra")
		_check(_dead_buttons(main.current).is_empty() and _dead_buttons(main.top).is_empty(), target + ": nenhum botão sem ação", str(_dead_buttons(main.current)))
		_check(_overflow(main.current) <= 2.0 and _overflow(main.top) <= 2.0, target + ": nada passa da largura")
		await _shot(shots[target])
		var back := _find_back()
		_check(back != null and back.get_global_rect().size.y >= 72, target + ": botão VOLTAR discreto com toque de 72 px")
		if back: back.pressed.emit()
		await _wait(0.9)
		_check(main.current_name == "home" and main.nav.get_parent().visible and main.top_mode == "hub", target + ": VOLTAR leva ao HUB com a navegação de volta", main.current_name)
		await _wait(0.2)
		_check(absi(int(main.current.scroll.scroll_vertical) - y0) <= 4, target + ": a rolagem do HUB volta onde estava", "%d -> %d" % [y0, int(main.current.scroll.scroll_vertical)])

	print("\n-- 3) caminho com mais de um nível e VOLTAR do Android --")
	main.go("player")
	await _wait(0.6)
	main.go("inventory")
	await _wait(0.6)
	main._back()
	await _wait(0.6)
	_check(main.current_name == "player", "VOLTAR do Android: inventário -> jogador (origem registrada)", main.current_name)
	main._back()
	await _wait(0.6)
	_check(main.current_name == "home", "VOLTAR do Android: jogador -> HUB", main.current_name)
	main.go("more")
	await _wait(0.6)
	main.go("settings")
	await _wait(0.6)
	_check(main.top_mode == "ctx" and "INTERFACE" in _texts(main.current), "Configurações (na carreira): barra de contexto e opção INTERFACE")
	await _scroll_to(main.current, 99999)
	await _shot("09_configuracoes_interface")
	main._back()
	await _wait(0.6)
	_check(main.current_name == "more", "VOLTAR: configurações -> MAIS", main.current_name)
	main._back()
	await _wait(0.6)
	_check(main.current_name == "home", "VOLTAR: MAIS -> HUB", main.current_name)
	# telas de nível 2 com destino próprio (sem origem): departamento médico volta ao HUB
	main.imm.stack.clear()
	main.go("medical")
	await _wait(0.6)
	main.imm.stack.clear()
	main._back()
	await _wait(0.6)
	_check(main.current_name == "home", "sem origem registrada, o VOLTAR usa o destino da própria tela", main.current_name)

	print("\n-- 4) partida imersiva --")
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	await _calm()
	main.go("home")
	await _wait(0.9)
	await _calm()
	_check("IR PARA A PARTIDA" in _texts(main.current), "dia de jogo: o HUB mostra IR PARA A PARTIDA")
	await _shot("10_hub_dia_de_jogo")
	var ir := _button_text(main.current, "IR PARA A PARTIDA")
	if ir: ir.pressed.emit()
	await _wait(0.9)
	_check(main.current_name == "match" and main.top_mode == "ctx" and not main.nav.get_parent().visible, "pré-jogo: barra de contexto, sem navegação de baixo")
	await _shot("11_pre_jogo")
	GameManager.start_match()
	ms = GameManager.match_session
	ms.ev = ms.ev.filter(func(e): return not e.has("goal") and not e.get("opp_red", false))
	var dec := ["Você recebe na entrada da área.", [["Chutar no canto", "shot", "fin", 0.45], ["Tocar para o companheiro", "pass", "pas", 0.5], ["Segurar a bola", "hold", "dec", 0.6]]]
	var nd := 0
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			e.dec = dec
			e.erase("sp")
			e.erase("last")
			nd += 1
			if nd >= 6: break
	main.go("match")
	await _wait(1.0)
	# espera a abertura da partida (confronto, escalações, apito) para a captura do jogo ao vivo
	var ti := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ti < 30000 and (main.current.running or _overlay_busy()):
		await get_tree().process_frame
		if main.modal_open: main.close_modal()
	await _wait(1.5)
	_check(not main.top.visible and not main.nav.get_parent().visible and main.imm.profile == "partida", "ao vivo: sem cabeçalho do perfil e sem navegação (perfil partida)", main.imm.profile)
	# v25.1: sem minicampo 2D a partida é a central da narração; o campo ampliado só vale na reversão
	if main.current.legacy_pitch():
		var pitch: Control = main.current.pitch
		_check(is_instance_valid(pitch) and pitch.get_parent().custom_minimum_size.y >= 420, "campo ampliado (antes 330 px)", str(pitch.get_parent().custom_minimum_size.y) if is_instance_valid(pitch) else "-")
	else:
		var cn: Node = main.current.find_child("CentralNarracao", true, false)
		_check(cn != null and (cn as Control).is_visible_in_tree() and main.current.pitch == null, "partida narrada: central da narração na tela e sem minicampo 2D")
	_check(main.current.find_child("BtnPausa", true, false) != null and main.current.find_child("CartaoJogador", true, false) != null, "placar compacto com pausa e cartão do jogador no campo")
	_check(main.current.score_lbl.get_global_rect().size.y < 120, "placar compacto")
	await _shot("12_partida_ao_vivo")
	var sr: Rect2 = main.current.score_lbl.get_global_rect()
	_check(sr.position.y >= 0.0 and sr.end.y <= get_viewport().get_visible_rect().size.y, "jogo corrido: o placar continua na tela", str(sr.position.y))
	await _wait_decision(40.0)
	if main.modal_open: main.close_modal()
	if main.current.legacy_pitch():
		_check(not main.current._feed_card.visible, "lance decisivo: narração e pressão recolhem (interface reduzida)")
	else:
		_check(main.current._feed_card.visible and not main.current._mom_bar.visible, "lance decisivo: a narração fica e a barra de pressão recolhe")
	await _scroll_to(main.current, 0)
	await _shot("13_lance_decisivo")
	# pausa pelo botão II
	var mn0 := int(main.current._shown_min)
	main.current.find_child("BtnPausa", true, false).pressed.emit()
	await _wait(0.4)
	_check(main.modal_open and main.current.paused, "botão II abre a PAUSA e a partida para")
	await _shot("14_pausa")
	await _wait(1.0)
	_check(int(main.current._shown_min) == mn0 and ms.cur.has("dec"), "pausada: relógio e lance parados")
	main.close_modal()
	await _wait(0.3)
	_check(not main.current.paused, "fechar a pausa continua a partida")
	# VOLTAR do Android na partida: abre a pausa (não sai)
	main._back()
	await _wait(0.4)
	_check(main.current_name == "match" and main.modal_open and main.current.paused, "VOLTAR do Android na partida abre a pausa (não sai sem querer)")
	main.close_modal()
	await _wait(0.3)
	# tentar ir para outra tela: a trava da partida continua valendo
	_check(not main.go("home") and main.current_name == "match", "a partida ao vivo não é abandonada pela navegação")
	if main.modal_open: main.close_modal()
	await _wait(0.3)
	# finalização 3D (Fase 02) sem as barras do HUB
	var si := -1
	var opts: Array = ms.pending.get("opts", []) if ms.pending is Dictionary else []
	for k in opts.size():
		if String(opts[k].kind) == "shot": si = k
	_check(si >= 0, "o lance tem a opção de chute")
	if si >= 0:
		var bs := _buttons()
		bs[si].pressed.emit()
		var l3 := await _wait_node("Lance3D", 8.0)
		_check(l3 != null, "chute abre a finalização 3D")
		if l3:
			await _wait(1.2)
			_check(main.imm.activity_open() and not main.top.visible and not main.nav.get_parent().visible, "finalização 3D: atividade aberta e nenhuma barra do HUB")
			await _shot("15_finalizacao_3d")
			main._back()
			await _wait(0.3)
			_check(main.current_name == "match" and not main.modal_open, "VOLTAR do Android durante a finalização 3D não troca de tela")
			if is_instance_valid(l3) and l3.has_method("skip"): l3.skip()
		await _wait_result(16.0)
	_check(int(ms.sc[0]) <= 1, "o gol (se houve) foi contado uma vez", "%d x %d" % [ms.sc[0], ms.sc[1]])
	# fim de jogo: simular o resto
	main.current.sim_rest_and_finish()
	var tf := Time.get_ticks_msec()
	while GameManager.match_session != null and Time.get_ticks_msec() - tf < 20000: await get_tree().process_frame
	await _wait(1.5)
	if main.modal_open: main.close_modal()
	_check(GameManager.match_session == null and main.current_name == "match" and main.top_mode == "ctx", "fim de jogo: a barra de contexto volta (com VOLTAR)", main.top_mode)
	await _shot("16_fim_de_jogo")
	main._back()
	await _wait(0.9)
	_check(main.current_name == "home" and main.nav.get_parent().visible, "depois do jogo, VOLTAR leva ao HUB com a navegação", main.current_name)

	print("\n-- 5) interface CLÁSSICA (reversão segura) --")
	SaveManager.settings.ui_hub = "classico"
	main.relayout()
	await _wait(0.5)
	_check(main.top_mode == "full" and main.nav.get_parent().visible, "CLÁSSICA: barra completa e navegação no HUB")
	main.go("club")
	await _wait(0.8)
	_check(main.top_mode == "full" and main.nav.get_parent().visible and main.current_name == "club", "CLÁSSICA: navegação continua visível nos módulos (como antes)")
	await _shot("17_classica_clube")
	main.go("home")
	await _wait(0.8)
	_check("COMO VOCÊ ESTÁ" in _texts(main.current), "CLÁSSICA: o INÍCIO anterior está inteiro")
	await _shot("18_classica_inicio")
	SaveManager.settings.erase("ui_hub")
	main.relayout()
	main.refresh_current()
	await _wait(0.5)
	_check(main.top_mode == "hub", "de volta ao HUB 2.0")

	print("\n-- 6) tela cheia do Android (regra; o efeito real só aparece no aparelho) --")
	_check(ImmersiveMode.system_bars_for("hub") == DisplayServer.WINDOW_MODE_FULLSCREEN, "padrão SEMPRE: barras do sistema ocultas no HUB (como antes)")
	SaveManager.settings.android_fs = "atividades"
	_check(ImmersiveMode.system_bars_for("hub") == DisplayServer.WINDOW_MODE_WINDOWED and ImmersiveMode.system_bars_for("partida") == DisplayServer.WINDOW_MODE_FULLSCREEN and ImmersiveMode.system_bars_for("contexto") == DisplayServer.WINDOW_MODE_FULLSCREEN, "SÓ NAS ATIVIDADES: barras no HUB, tela cheia nos módulos e na partida")
	SaveManager.settings.erase("android_fs")

	print("\n-- 7) outras resoluções (retrato) --")
	for res in [Vector2i(720, 1560), Vector2i(720, 1440), Vector2i(720, 1280)]:
		DisplayServer.window_set_size(res)
		get_tree().root.size = res
		await _wait(0.6)
		main.go("club" if main.current_name == "home" else "home")
		await _wait(0.8)
		if main.current_name != "home":
			main.go("home")
			await _wait(0.8)
		var vh := get_viewport().get_visible_rect().size
		_check(_overflow(main.current) <= 2.0 and _overflow(main.top) <= 2.0 and main.nav.get_parent().get_global_rect().end.y <= vh.y + 2.0, "HUB em %dx%d: cabe na largura e a navegação fica dentro da tela" % [res.x, res.y], str(vh))
		if res.y != 1280: await _shot("19_hub_%dx%d" % [res.x, res.y])

	print("\n-- 8) save intacto --")
	_check(int(SaveManager.SAVE_VERSION) == save_ver, "SAVE_VERSION não mudou", str(save_ver))
	var extra: Array = GameManager.s.keys().filter(func(k): return not k in keys0 and ("hub" in String(k) or "imm" in String(k) or "scroll" in String(k)))
	_check(extra.is_empty(), "nenhum campo novo de interface no save", str(extra))
	SaveManager.delete_slot(3)
	print("\nHUB2: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

# ---------------------------------------------------------------- ajudantes
## Cenas do dia (convite, nível, evolução) e avisos por cima: espera saírem (fecha os modais).
func _calm() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		if main.modal_open: main.close_modal()
		if not _overlay_busy(): break
		for c in main.overlay.get_children():
			if String(c.name).begins_with("LifeScene") and c.has_method("skip"): c.skip()
		await _wait(0.3)
	await _wait(0.5)

func _overlay_busy() -> bool:
	for c in main.overlay.get_children():
		if c is CanvasItem and (c as CanvasItem).visible and not c.is_queued_for_deletion() and not String(c.name).ends_with("Guardado") and not String(c.name).ends_with("Guardada"):
			for n in ["LifeScene", "Evolucao", "LineupScene", "EntranceScene", "Stinger", "GoalScene", "LevelHero"]:
				if String(c.name).begins_with(n): return true
	return false

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _texts(n: Node) -> String:
	var out := PackedStringArray()
	for c in n.find_children("*", "", true, false):
		if (c is Label or c is Button) and (c as CanvasItem).is_visible_in_tree(): out.append(String(c.text))
	return " | ".join(out)

func _tile(target: String) -> Button:
	var title: String = {"player": "JOGADOR", "training": "TREINAMENTO", "club": "CLUBE", "life": "VIDA PESSOAL", "calendar": "CALENDÁRIO"}[target]
	for b in main.current.find_children("*", "Button", true, false):
		if b.custom_minimum_size.y == 150:
			for l in b.find_children("*", "Label", true, false):
				if String(l.text) == title: return b
	return null

func _find_back() -> Button:
	for b in main.top.find_children("*", "Button", true, false):
		if String(b.tooltip_text) == "Voltar": return b
	return null

func _button_text(n: Node, t: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if String(b.text) == t and b.is_visible_in_tree(): return b
	return null

## Botões visíveis sem nenhuma ação ligada (nem pressed nem toque direto).
func _dead_buttons(n: Node) -> Array:
	var dead := []
	for b in n.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled: continue
		if b.pressed.get_connections().size() > 0 or b.button_down.get_connections().size() > 0 or b.toggled.get_connections().size() > 0 or b.gui_input.get_connections().size() > 0: continue
		dead.append("%s '%s'" % [b.get_class(), String(b.get("text")).left(24)])
	return dead

func _overflow(n: Node) -> float:
	var vw := get_viewport().get_visible_rect().size.x
	var worst := 0.0
	for c in n.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or _clipped(c): continue
		worst = maxf(worst, c.get_global_rect().end.x - vw)
	return worst

func _clipped(c: Node) -> bool:
	var p := c.get_parent()
	while p:
		if p is Control and ((p as Control).clip_contents or p is ScrollContainer): return true
		p = p.get_parent()
	return false

func _scroll_to(scr: Node, y: int) -> void:
	if scr.get("scroll") != null and is_instance_valid(scr.scroll):
		scr.scroll.scroll_vertical = y
	await _wait(0.4)

func _buttons() -> Array:
	if not is_instance_valid(main.current) or main.current.get("action_box") == null or not is_instance_valid(main.current.action_box): return []
	return main.current.action_box.find_children("*", "Button", true, false)

func _wait_decision(limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.25).timeout
		if main.modal_open: main.close_modal()
		var bs := _buttons()
		if bs.size() >= 3: break
		if bs.size() == 1 and String(bs[0].text) == "CONTINUAR": bs[0].pressed.emit()
	await get_tree().create_timer(0.8).timeout

func _wait_result(limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.2).timeout
		if main.overlay.get_node_or_null("Lance3D") == null and _buttons().any(func(b): return String(b.text) == "CONTINUAR"): break
	await get_tree().create_timer(0.4).timeout

func _wait_node(n: String, limit: float) -> Control:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		var x: Node = main.overlay.get_node_or_null(n)
		if x and (x as CanvasItem).visible: return x
		await get_tree().process_frame
	return null

func _shot(n: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
	print("  captura " + n)

func _check(ok: bool, what: String, extra: String = "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (" + extra + ")" if extra != "" else ""))
