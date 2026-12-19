extends Node
## Capturas das telas (precisa de display: xvfb-run godot --path . res://scenes/tests/screenshots.tscn)

const OUT := "user://shots"

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await _shot_now("00a_carregando", 0.6)   # v20.9: abertura HUGO GAME STUDIO
	await _shot_now("00b_carregando", 1.6)   # gramado-barra com o herói conduzindo a bola
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 20000:
		await get_tree().process_frame
	await _shot_now("00c_menu_entrando", 0.6)
	await get_tree().create_timer(1.8).timeout
	await _shot("01_menu")
	main.set_meta("new_slot", 2)
	main.go("creation"); await _shot("02_criacao")
	GameManager.new_career({"hero": "M03", "slot": 2, "seed": 5})
	main.enter_career(); await _shot("03_inicio")
	main.current.scroll.scroll_vertical = 330; await _shot("03b_presidente")
	GameManager.do_action("discurso_time"); GameManager.end_day()
	main.go("home"); await _shot("04_treino_dia")
	main.current.set_meta("picking", true); main.current.refresh(); await _shot("05_treino_escolha")
	for _k in 6: GameManager.auto_day()
	main.go("player"); await _shot("06_jogador")
	main.current.scroll.scroll_vertical = 540; await _shot_now("40_card_frente", 1.0)
	var pcs: Array = main.current.find_children("*", "", true, false).filter(func(c): return c is PlayerCard)
	if pcs.size() > 0: pcs[0].flip()
	await _shot_now("41_card_verso", 0.6)
	main.current.scroll.scroll_vertical = 560; await _shot_now("06b_radar", 1.0)
	main.current.scroll.scroll_vertical = 2400; await _shot_now("06c_evolucao", 1.0)
	main.go("training"); await _shot("07_treino")
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	main.go("match"); await _shot("08_pre_jogo")
	main.current.scroll.scroll_vertical = 300; await _shot("08b_escalacao")
	main.current.scroll.scroll_vertical = 720; await _shot("08c_papel")
	GameManager.start_match()
	GameManager.match_session.weather = "chuva"
	GameManager.match_session.night = true
	main.go("match")
	await _shot_now("08d_abertura_tv", 1.4)
	await _shot_now("08e_jogo_corrido", 1.9)
	await _shot_now("08f_jogo_corrido2", 0.7)
	await get_tree().create_timer(3.0).timeout
	await _shot("09_partida_decisao")
	var b: Array = main.current.action_box.find_children("*", "Button", true, false)
	if b.size() > 0: b[0].pressed.emit()
	await _shot_now("09b_lance_no_campo", 0.35)
	await get_tree().create_timer(1.8).timeout
	await _shot("10_partida_resultado")
	main.current.scroll.scroll_vertical = 0
	main.current._goal_fx("GOOOL!", "DAVI MARCA!", true)
	await _shot_now("10b_efeito_gol", 0.32)
	await _shot_now("10d_torcida_rede", 1.0)
	FX.card(main.current, false)
	await _shot_now("10c_efeito_cartao", 0.4)
	GameManager.match_session.simulate_rest(); main.current._finish()
	await _shot("11_fim_de_jogo")
	main.current.scroll.scroll_vertical = 560; await _shot("11e_estatisticas")
	var hl_now: Array = GameManager.s.last_match.get("highlights", [])
	if hl_now.size() > 0:
		main.current._replay(hl_now); await _shot_now("11f_melhores_momentos", 1.0)
		await get_tree().create_timer(0.3).timeout
		for c in main.overlay.get_children(): c.queue_free()
	main.current.scroll.scroll_vertical = 1300; await _shot("11c_notas_time")
	main.current.scroll.scroll_vertical = 900; await _shot("11b_jornal_partida")
	main.go("club"); await _shot("12_clube")
	main.current.scroll.scroll_vertical = 1500; await _shot("12b_elenco")
	main.current._mate(3); await _shot("12c_companheiro")
	main.close_modal()
	main.go("more"); await _shot("13_mais")
	main.go("calendar"); await get_tree().create_timer(0.8).timeout; await _shot("14_calendario")
	main.current.scroll.scroll_vertical = 1400; await _shot("14b_calendario_legenda")
	main.go("home"); main.day_banner(); await _shot_now("14c_efeito_novo_dia", 0.75)
	main.go("relationships"); await _shot("15_relacoes")
	main.go("life"); await _shot("16_vida")
	main.go("achievements"); await _shot_now("17c_medalhas", 1.0)
	main.go("news"); await get_tree().create_timer(1.2).timeout; await _shot("17_noticias")
	main.current.scroll.scroll_vertical = 1100; await _shot("17b_noticias_lista")
	main.go("hof"); await _shot("19_hall_da_fama")
	main.go("home"); await get_tree().create_timer(0.4).timeout
	if not GameManager.today().done and GameManager.today().t != "PARTIDA": GameManager.do_action(GameManager.actions()[0].id, {"k": "fin", "ints": 1, "i": 0})
	DayPanel._auto(main.current); await _shot_now("21_rotina", 0.9)
	main.close_modal()
	var g := 0
	while int(GameManager.s.seas) == 1 and g < 200:
		GameManager.muted_signals = true
		GameManager.auto_day(); g += 1
	GameManager.muted_signals = false
	main.go("season"); await _shot_now("22_cerimonia", 1.0)
	main.current.scroll.scroll_vertical = 700; await _shot_now("22c_premios_trofeus", 0.6)
	FX.card_reveal(main.overlay, GameManager.s); await _shot_now("42_card_evoluiu", 1.0)
	await get_tree().create_timer(4.5).timeout
	GameManager.s.captain = true
	main.go("player"); await get_tree().create_timer(0.4).timeout
	main.current.scroll.scroll_vertical = 3200; await _shot_now("39_barras_capitao", 1.0)
	main.go("season"); await get_tree().create_timer(0.3).timeout
	main.current.scroll.scroll_vertical = 700; await _shot("22b_premios")
	main.go("club"); await get_tree().create_timer(0.4).timeout
	main.current.scroll.scroll_vertical = 650; await _shot("23_artilharia")
	var gs: Dictionary = GameManager.s
	gs.offers = [{"club": "Dragões", "s": 70, "sal": 1400, "y": 3, "intl": false, "fee": 900000, "exp": int(gs.day) + 14, "seas": int(gs.seas)}]
	main.go("transfers"); await get_tree().create_timer(0.3).timeout
	gs.offers.append({"club": "Bávaro München", "s": 86, "sal": 5200, "y": 4, "intl": true, "fee": 9000000, "exp": int(gs.day) + 14, "seas": int(gs.seas)})
	main.current.refresh(); await get_tree().create_timer(0.3).timeout
	main.current.scroll.scroll_vertical = 700; await _shot("43_escudos_europa")
	main.current.neg_idx = 0; main.current.neg_ask = 1680; main.current.neg_y = 4; main.current.refresh()
	await _shot("24_negociacao")
	main.go("home"); await get_tree().create_timer(0.3).timeout
	main.current.scroll.scroll_vertical = 1250; await _shot("25_metas")
	main.go("settings"); await _shot("26_config")
	main.current.scroll.scroll_vertical = 900; await _shot("26b_config_notificacoes")
	main.go("notifs"); await _shot("40_central_notificacoes")
	main.maybe_ask_notifications(); await _shot_now("41_pedido_notificacoes", 0.8)
	if main.modal_open: main.close_modal()
	main.go("life"); await _shot("42_vida_icones")
	main.go("world"); await get_tree().create_timer(1.2).timeout; await _shot("43_clubes_do_mundo")
	main.current.detail = String(WorldDB.search({"q": "liverpool", "country": "EN"}, 0, 1).rows[0][0]); main.current.refresh(); await get_tree().create_timer(0.6).timeout; await _shot("44_ficha_clube")
	main.current.scroll.scroll_vertical = 1400; await _shot("45_ficha_simulados")
	var es: Dictionary = GameManager.s
	EquipSys.ensure(es)
	es.money = float(es.money) + 20000.0
	es.lvl = maxi(int(es.lvl), 14); es.rep = maxi(int(es.rep), 40)
	for id in ["EQ-CHU-011", "EQ-CAN-005", "EQ-MEI-003", "EQ-ACE-001", "EQ-ACE-007", "EQ-TRE-004", "EQ-COS-002"]:
		EquipSys.equip(es, EquipSys._add(es, id, "loja"))
	main.go("inventory"); await get_tree().create_timer(1.2).timeout; await _shot("46_inventario")
	main.current.scroll.scroll_vertical = 1100; await _shot("47_inventario_espacos")
	main.go("shop"); await get_tree().create_timer(1.0).timeout; await _shot("48_loja")
	var sid := String(EquipSys.stock(es)[3].id)
	main.current._detail(sid); await _shot_now("49_loja_item", 2.2)
	if main.modal_open: main.close_modal()
	# v20.2: missões (ativas com progresso, disponíveis e rotina)
	var ms: Dictionary = GameManager.s
	MissionSys.ensure(ms)
	for mid in ["tre_rotina", "tec_regular"]:
		ms.missions.ended.erase(mid)
		MissionSys.open(ms, mid, true)
	ms.trc = int(ms.trc) + 5
	ms.missions.ended.erase("par_craque")
	MissionSys.open(ms, "par_craque")
	main.go("missions"); await get_tree().create_timer(1.0).timeout; await _shot("50_missoes")
	main.current.tab = "disp"; main.current.refresh(); await _shot_now("50b_missoes_disponiveis", 0.8)
	main.current.tab = "rotina"; main.current.refresh(); await _shot_now("50c_missoes_rotina", 0.8)
	MedicalSys.injure(GameManager.s, 12, "Treino intenso de finalização")
	GameManager.s.inj_days = 8
	main.go("medical"); await _shot_now("36_medico", 1.3)
	GameManager.s.inj_days = 0
	main.go("hof"); await _shot_now("37_hall_header", 1.3)
	main.go("club"); await get_tree().create_timer(0.4).timeout
	main.current.scroll.scroll_vertical = 720; await _shot("38_diretoria")
	SocialSys.post_kind(GameManager.s, "bastidores")
	main.go("social"); await _shot_now("33_rede_social", 0.8)
	main.go("home"); await get_tree().create_timer(0.3).timeout
	main.show_notifications(); await _shot_now("34_notificacoes", 0.5)
	main.close_modal()
	DayPanel.drill(main, "dri", true); await _shot_now("35_treino_animado", 1.2)
	await get_tree().create_timer(2.5).timeout
	# cena do gol (v18.0): close na rede e o herói comemorando
	GoalScene.play(main.overlay, String(GameManager.s.hero), 37, "GOOOL!", "DAVI MARCA!", [Color("#e0283c"), Color.BLACK])
	await _shot_now("37b_cena_gol_rede", 0.45)
	await _shot_now("37c_cena_gol_heroi", 1.35)
	await get_tree().create_timer(1.6).timeout
	# cenas de fim de jogo e título (v18.2)
	var edd := {"club": String(GameManager.s.club), "opp": "Tigres", "sc": [3, 1], "hero": String(GameManager.s.hero), "cols": Data.team_colors(String(GameManager.s.club)), "trophy": "res://assets/trophies/copa_nacional.png", "name": "Copa Nacional"}
	for kk in [["vitoria", "37d_cena_vitoria", 1.6, 3.5], ["derrota", "37e_cena_derrota", 1.3, 2.8], ["titulo", "37f_cena_titulo", 1.7, 4.0], ["empate", "37g_cena_empate", 2.2, 3.4], ["apresentacao", "37h_cena_apresentacao", 2.9, 4.2]]:
		var ed2 := edd.duplicate()
		if kk[0] == "empate": ed2.sc = [1, 1]
		GoalScene.play_end(main.overlay, kk[0], ed2)
		await _shot_now(kk[1], kk[2])
		await get_tree().create_timer(kk[3] - kk[2]).timeout
	# disputa de pênaltis (v16.5): escolha da ordem e a mira
	Shootout.run(main, GameManager.s, "Tigres", 70.0, 70.0)
	await _shot_now("36b_penaltis_ordem", 0.8)
	var sl: Node = main.overlay.get_node_or_null("Shootout")
	if sl:
		var b5: Array = sl.find_children("*", "Button", true, false)
		if b5.size() > 1: (b5[1] as Button).pressed.emit()
		await _shot_now("36c_penaltis_mira", 0.8)
		if sl.view: sl.view.tap(sl.view._goal_rect().position + Vector2(30, 30))
		await _shot_now("36d_penaltis_forca", 0.6)
		sl.queue_free()
		await get_tree().create_timer(0.3).timeout
	# treino interativo (v16.3): os três minigames
	for kk in [["fin", "35b_minigame_precisao", 1.1], ["dri", "35c_minigame_ritmo", 0.9], ["vis", "35d_minigame_reflexo", 1.75]]:
		TrainDrill.run(main, kk[0], 2)
		await _shot_now(kk[1], kk[2])
		var lay: Node = main.overlay.get_node_or_null("TrainDrill")
		if lay: lay.queue_free()
		await get_tree().create_timer(0.3).timeout
	GameManager.s.pending_ev = "rookie"
	main.go("home"); await get_tree().create_timer(0.3).timeout
	main.current.scroll.scroll_vertical = 330; await _shot("30_evento_novo")
	GameManager.s.pending_ev = ""
	DialogueSys.ensure(GameManager.s)
	GameManager.s.pending_ev = "dlg_tec_titular"
	main.go("home"); await get_tree().create_timer(0.3).timeout
	main.current.scroll.scroll_vertical = 330; await _shot("30b_conversa_promessa")
	GameManager.s.pending_ev = ""
	main.go("home"); await get_tree().create_timer(0.3).timeout
	FX.level_up(main.overlay, Assets.hero_face(GameManager.s.hero, "comemorando"), 7); await _shot_now("27_nivel", 0.8)
	await get_tree().create_timer(3.0).timeout
	FX.evolution(main.overlay, GameManager.s, 70, 74, {"fin": 2, "dri": 1, "vel": 1}); await _shot_now("27b_evolucao", 1.6)   # v26.1: herói comemora embaixo do cartão
	var evo: Node = main.overlay.get_node_or_null("Evolucao")
	if evo: evo.queue_free()
	await get_tree().process_frame
	# v26.2: resultado do treino com ganho: "+1 FIN" sobe com anel verde (marcado como na tela de treino)
	var tr := {"title": "Treino de Finalização", "text": "Você caprichou nas finalizações e evoluiu.", "expr": "comemorando", "gain": {"fin": 1}}
	DayPanel.mark_train_result(tr)
	main.result(tr); await _shot_now("27c_treino_ganho", 0.4)
	main.close_modal()
	await get_tree().create_timer(0.3).timeout
	FX.achievement(main.overlay, "Artilheiro da temporada"); await _shot_now("28_conquista", 0.75)
	await get_tree().create_timer(2.5).timeout
	main.modal("Teste", "Modal com entrada animada.", [], Assets.hugo("feliz")); await _shot_now("29_modal", 0.1)
	main.close_modal()
	var gs2: Dictionary = GameManager.s
	gs2.stage = "pro"
	ContinentalSys.qualify(gs2, 1)
	ContinentalSys.draw(gs2)
	gs2.cal[int(gs2.day)] = {"t": "PARTIDA", "comp": "continental", "done": false}
	main.go("match"); await _shot("31_continental")
	LegacySys.retire(gs2)
	main.go("legacy"); await _shot_now("32_legado", 2.0)
	main.current.scroll.scroll_vertical = 700; await _shot("32b_legado_numeros")
	# v20.7: compromisso pessoal no dia de treino e discussão em aberto
	var ps: Dictionary = GameManager.s
	for dd in range(int(ps.day), ps.cal.size() - 1):
		if String(ps.cal[dd].t) == "TREINO" and not ps.cal[dd].done:
			ps.day = dd
			break
	ps.inj_days = 0
	ps.pending_ev = ""
	var was_ret: bool = ps.get("retired", false)
	ps.retired = false
	ps.cal[int(ps.day)].pc = {"id": "aniversario_mae", "t": PersonalSys.fill(ps, "Aniversário de {mae}, sua mãe"), "who": "family", "res": ""}
	PersonalSys.start_arg(ps, "family", "você anda distante de casa", 1)
	main.go("home"); await get_tree().create_timer(0.6).timeout
	main.current.scroll.scroll_vertical = 380; await _shot("51_compromisso_no_dia")
	await _scroll_to(main, "SUA VIDA"); await _shot("51b_inicio_vida_aviso")
	main.go("calendar"); await get_tree().create_timer(0.8).timeout; await _shot("51c_calendario_compromisso")
	main.current._detail(int(ps.day)); await _shot_now("51d_calendario_detalhe", 1.8)
	main.close_modal()
	# v20.8: cenas animadas da vida pessoal (sprites novos)
	var lw := "love" if LoveSys.has_partner(ps) else "family"
	var sdi := PersonalSys.scene_data(ps, "family", String(ps.cal[int(ps.day)].pc.t), CalendarSys.long_date(ps, int(ps.day)))
	var sdl := PersonalSys.scene_data(ps, lw, "Motivo: você faltou ao jantar", "Próximo jogo: −5% nas decisões")
	for kk in [["convite", "52_cena_convite", 1.75, sdi], ["foi", "52b_cena_compromisso", 1.7, sdi], ["discussao", "52c_cena_discussao", 1.45, sdl], ["pazes", "52d_cena_pazes", 1.2, sdl]]:
		LifeScene.run(main.overlay, kk[0], kk[3])
		await _shot_now(kk[1], kk[2])
		var tl := Time.get_ticks_msec()
		while main.overlay.get_node_or_null("LifeScene") != null and Time.get_ticks_msec() - tl < 6000:
			await get_tree().process_frame
	ps.retired = was_ret
	main.show_menu(); await get_tree().create_timer(1.8).timeout; await _shot("20_menu_com_save")
	SaveManager.settings.hugo_tips = true
	main.hugo_tutorial("treino"); await _shot("18_hugo")
	main.close_modal()
	get_tree().quit()

func _shot_now(n: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

func _shot(n: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

## Rola a tela atual até o cartão cujo título contém `txt` (v20.7).
func _scroll_to(main: Node, txt: String) -> void:
	await get_tree().process_frame
	var sc: ScrollContainer = main.current.scroll
	var found: Control = _find_text(main.current, txt)
	if found:
		sc.scroll_vertical = int(found.get_global_rect().position.y - sc.get_global_rect().position.y + sc.scroll_vertical - 30)

func _find_text(n: Node, txt: String) -> Control:
	if (n is Label and txt in (n as Label).text) or (n is RichTextLabel and txt in (n as RichTextLabel).text): return n as Control
	for c in n.get_children():
		var r := _find_text(c, txt)
		if r: return r
	return null

