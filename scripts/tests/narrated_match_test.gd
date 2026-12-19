extends Control
## v25.1: partida narrada. Sem minicampo 2D na partida (pré-jogo com escalação em lista, central de
## narração em cartões cronológicos, estado da partida no placar); o minicampo só volta com a chave
## de reversão "match_pitch2d". Roda numa carreira de teste no slot 3 (o save do slot é restaurado).
var ok := 0
var fail := 0
const MS := preload("res://scripts/ui/screens/match_screen.gd")
const TAGS := ["GOL", "JOGADA", "CHANCE", "SEU LANCE", "CARTÃO", "ARBITRAGEM", "SUBSTITUIÇÃO", "NARRAÇÃO"]

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _shot(name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			await get_tree().create_timer(0.4).timeout
			get_viewport().get_texture().get_image().save_png(arg.substr(6) + "/" + name + ".png")

func _pitches(n: Node) -> Array:
	return n.find_children("*", "", true, false).filter(func(c): return c is PitchView and not c.is_queued_for_deletion())

func _buttons(msc: Node) -> Array:
	if not is_instance_valid(msc.action_box): return []
	return msc.action_box.find_children("*", "Button", true, false)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(300.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		get_tree().quit(2))
	print("== PARTIDA NARRADA (v25.1) ==")
	await get_tree().process_frame
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.erase("match_pitch2d")
	# v26.4: este teste toca nos cartões de opção do lance: roda com a chave de reversão das escolhas
	# manuais (o modo padrão, sem escolhas, é coberto pelo auto_lance_test)
	SaveManager.settings.match_choices = true
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	var keep: Dictionary = {}
	for suf in ["", ".bak", ".tmp"]:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): keep[p] = FileAccess.get_file_as_bytes(p)
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 77, "nome": "Teste Narrado", "apelido": "Narradinho"})
	_check(not MS.legacy_pitch(), "por padrão a partida é narrada (sem minicampo 2D)")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	var gs: Dictionary = GameManager.s
	var gg := 0
	while GameManager.today().t != "PARTIDA" and gg < 30:
		GameManager.auto_day(); gg += 1
	gs.en = 100; gs.coach = 60.0; gs.inj_days = 0; gs.susp = 0
	main.go("match")
	await get_tree().create_timer(0.6).timeout
	var msc: Node = main.current
	var lst: Node = msc.find_child("EscalacaoLista", true, false)
	_check(lst != null, "pré-jogo: escalação em lista")
	_check(_pitches(msc).is_empty(), "pré-jogo: nenhum minicampo 2D na tela")
	if lst:
		var rows: Array = lst.get_children().filter(func(c): return c is PanelContainer)
		var hero_rows := 0
		for r in rows:
			for l in r.find_children("*", "Label", true, false):
				if l.name == "SeloVoce" and String((l as Label).text) == "VOCÊ": hero_rows += 1
		_check(rows.size() == 11, "a lista tem os 11 titulares", str(rows.size()))
		_check(hero_rows == 1, "o seu atleta aparece destacado uma vez na lista", str(hero_rows))
		var bench_ok := false
		for l in lst.find_children("*", "Label", true, false):
			if String((l as Label).text) == "RESERVAS": bench_ok = true
		_check(bench_ok, "a lista mostra os reservas")
	await _shot("narr_pre")
	msc._begin()
	var opts: Array = []
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 60000:
		await get_tree().create_timer(0.25).timeout
		msc = main.current
		opts = _buttons(msc).filter(func(b): return not String(b.text).begins_with("SIMULAR"))
		if opts.size() >= 2: break
	_check(opts.size() >= 2, "a partida chega a um lance seu com opções", str(opts.size()))
	var ms: MatchEngine = GameManager.match_session
	var central: Node = msc.find_child("CentralNarracao", true, false)
	_check(central != null and (central as Control).is_visible_in_tree(), "a central da narração está na tela")
	_check(_pitches(msc).is_empty() and msc.pitch == null, "durante a partida: nenhum minicampo 2D")
	var feed: Node = msc.feed
	var cards: Array = feed.get_children().filter(func(c): return not c.is_queued_for_deletion()) if feed else []
	var tags_ok := cards.size() > 0
	for c in cards:
		if not (c.has_meta("tag") and String(c.get_meta("tag")) in TAGS): tags_ok = false
	_check(tags_ok, "narração em cartões (minuto, tipo e time)", "%d cartões" % cards.size())
	_check(cards.size() <= MS.FEED_MAX, "a narração mostra no máximo %d cartões" % MS.FEED_MAX, str(cards.size()))
	var st := String(msc.state_text())
	_check(st.begins_with("AO VIVO · ") and msc._state_lbl != null and String(msc._state_lbl.text) == st, "o placar mostra o estado da partida", st)
	_check(msc._shown_min == int(ms.minute) and msc._shown_sc == [int(ms.sc[0]), int(ms.sc[1])], "relógio e placar mostrados batem com a partida no lance")
	# a narração conta a jogada antes de todo gol que já aconteceu
	var narr: Array = ms.narr
	var goals_ok := true
	for i in narr.size():
		if narr[i].has("goal") and not narr[i].get("player", false) and int(narr[i].get("id", 0)) > 0:
			if i == 0 or not narr[i - 1].has("build"): goals_ok = false
	_check(goals_ok, "gol narrado vem depois da jogada que o construiu")
	var line_tags := {}
	for it in narr: line_tags[String(msc.line_kind(it).tag)] = true
	_check(line_tags.has("ARBITRAGEM"), "o apito inicial aparece como arbitragem", str(line_tags.keys()))
	await _shot("narr_lance")
	msc._set_paused(true)
	_check(String(msc._state_lbl.text) == "PAUSADA", "pausar muda o estado para PAUSADA")
	msc._set_paused(false)
	_check(String(msc._state_lbl.text).begins_with("AO VIVO"), "voltar da pausa: AO VIVO de novo")
	# durante o lance: a partida não anda e um segundo toque não abre outro lance
	var i0 := ms.i
	var m0 := int(ms.minute)
	var sc0 := [int(ms.sc[0]), int(ms.sc[1])]
	print("  botões: ", opts.map(func(b): return String(b.text).left(30)))
	if opts.size() > 0:
		opts[0].pressed.emit()
		await get_tree().process_frame
		_check(msc._lance_open, "o lance fica aberto enquanto é resolvido")
		if opts.size() > 1 and is_instance_valid(opts[1]): opts[1].pressed.emit()
		await get_tree().create_timer(0.4).timeout
		_check(int(ms.minute) == m0, "o relógio da partida fica parado durante o lance", "%d -> %d" % [m0, int(ms.minute)])
	var has_res := false
	var tr := Time.get_ticks_msec()
	while not has_res and Time.get_ticks_msec() - tr < 25000:
		await get_tree().create_timer(0.25).timeout
		has_res = _buttons(msc).any(func(b): return String(b.text) == "CONTINUAR") and main.overlay.get_node_or_null("GoalScene") == null
	_check(has_res, "depois do lance, o resultado com CONTINUAR")
	_check(not msc._lance_open, "o lance fechou")
	var dsc: int = int(ms.sc[0]) + int(ms.sc[1]) - sc0[0] - sc0[1]
	_check(dsc >= 0 and dsc <= 1, "um lance muda o placar no máximo em um gol", "%s -> %s" % [str(sc0), str(ms.sc)])
	_check(_pitches(msc).is_empty(), "depois do lance: nenhum minicampo 2D")
	await _shot("narr_result")
	var cont: Array = _buttons(msc).filter(func(b): return String(b.text) == "CONTINUAR")
	if cont.size() > 0:
		cont[0].pressed.emit()
		await get_tree().create_timer(2.5).timeout
		_check(ms.i >= i0 and msc._shown_min >= m0, "a partida segue depois do lance")
	var cards2: Array = msc.feed.get_children().filter(func(c): return not c.is_queued_for_deletion()) if is_instance_valid(msc.feed) else []
	_check(cards2.size() <= MS.FEED_MAX, "a narração continua limitada", str(cards2.size()))
	# v25.2: estatísticas ao vivo (só leem a narração)
	var fake := [{"goal": 0}, {"build": 1}, {"goal": 1}, {"chance": 1}, {"chance": 0}, {"player": true, "kind": "shot", "fx": "gol"},
		{"player": true, "kind": "pass", "fx": "assist"}, {"player": true, "kind": "pen", "fx": ""}, {"player": true, "kind": "def", "fx": "amarelo"}, {"opp_red": true, "fx": "vermelho"}]
	var ls: Dictionary = MS.live_stats(fake)
	_check(ls.sh == [5, 2] and ls.gl == [3, 1] and ls.cards == [1, 1], "estatísticas: finalizações, gols e cartões contados certo", str(ls))
	var sl: Node = msc.find_child("PainelEstatisticas", true, false)
	var live := MS.live_stats(ms.narr)
	_check(sl != null and String(sl.text).begins_with("FINALIZAÇÕES %d x %d" % [int(live.sh[0]), int(live.sh[1])]) and String(sl.text) == String(msc.stats_text()), "painel de estatísticas na central da narração", String(sl.text) if sl else "-")
	_check(int(live.gl[0]) == int(ms.sc[0]) and int(live.gl[1]) == int(ms.sc[1]), "os gols narrados batem com o placar", "%s x %s" % [str(live.gl), str(ms.sc)])
	# v25.3: nomes de verdade na narração (sem mexer nos sorteios do jogo)
	var rs0 := ms.rng.state
	var t_opp := String(ms._named("Susto! O atacante adversário chuta e o goleiro do seu time espalma.", 1))
	var t_us := String(ms._named("O goleiro adversário faz um milagre e salva o gol certo.", 0))
	var oxi: Array = ms._opp_xi()
	var named_opp := false
	for p in oxi: if String(p.n) in t_opp or String(p.n) in t_us: named_opp = true
	_check(oxi.size() == 11 and named_opp and not "adversário" in t_opp and not "do seu time" in t_opp, "a narração dá nome aos jogadores", t_opp + " | " + t_us)
	_check(ms.rng.state == rs0, "dar nomes não mexe no sorteio da partida")
	var keep_sq = GameManager.s.get("opp_sq")
	GameManager.s.erase("opp_sq")
	_check(String(ms._named("O atacante deles cabeceia sozinho, mas para fora.", 1)) == "O atacante deles cabeceia sozinho, mas para fora." and not GameManager.s.has("opp_sq"), "sem elenco guardado do adversário: texto de antes e nada criado no save")
	if keep_sq != null: GameManager.s.opp_sq = keep_sq
	ms.simulate_rest()
	msc._finish()
	await get_tree().create_timer(0.5).timeout
	_check(String(msc.state_text()) == "ENCERRADA", "fim de jogo: ENCERRADA", String(msc.state_text()))
	var tdone := Time.get_ticks_msec()
	while not GameManager.today().done and Time.get_ticks_msec() - tdone < 8000: await get_tree().create_timer(0.2).timeout
	_check(GameManager.today().done, "o dia do jogo fica concluído")
	# chave de reversão: o minicampo antigo volta só se ela estiver ligada
	SaveManager.settings.match_pitch2d = true
	_check(MS.legacy_pitch(), "a chave de reversão liga o minicampo antigo")
	SaveManager.settings.erase("match_pitch2d")
	_check(not MS.legacy_pitch(), "sem a chave, partida narrada")
	SaveManager.settings.erase("match_choices")
	main.queue_free()
	await get_tree().process_frame
	GameManager.match_session = null
	GameManager.s = {}
	SaveManager.delete_slot(3)
	for p: String in keep.keys():
		var f := FileAccess.open(String(p), FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)
