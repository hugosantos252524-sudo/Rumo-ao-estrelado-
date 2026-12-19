extends Control
## v26.4: a partida não para mais para o jogador decidir. O seu atleta escolhe sozinho (a melhor
## jogada pelo valor esperado, decidida no MatchEngine), o lance é narrado e o 3D continua mostrando.
## As escolhas manuais só voltam com a chave de reversão "match_choices" (sem botão).
## Roda numa carreira de teste no slot 3; o save do slot vai para arquivo antes e volta no fim.
var ok := 0
var fail := 0
const MS := preload("res://scripts/ui/screens/match_screen.gd")
const BK := "user://auto_lance_slot3"   # backup do slot 3 em arquivo: <BK><sufixo>.keep
const SUFS := ["", ".bak", ".tmp"]

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _shot(name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			await get_tree().create_timer(0.4).timeout
			get_viewport().get_texture().get_image().save_png(arg.substr(6) + "/" + name + ".png")

func _buttons(msc: Node) -> Array:
	if not is_instance_valid(msc) or not is_instance_valid(msc.action_box): return []
	return msc.action_box.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion())

func _opt_buttons(msc: Node) -> Array:
	return _buttons(msc).filter(func(b): return not String(b.text).begins_with("SIMULAR"))

## Restaura o slot 3 a partir do backup em arquivo (se houver) e apaga o backup.
func _restore_slot3() -> void:
	if not FileAccess.file_exists(BK + ".mark"): return
	SaveManager.delete_slot(3)
	for suf in SUFS:
		var b: String = BK + String(suf) + ".keep"
		if FileAccess.file_exists(b):
			DirAccess.copy_absolute(b, SaveManager.path(3) + String(suf))
			DirAccess.remove_absolute(b)
	DirAccess.remove_absolute(BK + ".mark")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(420.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		_restore_slot3()
		get_tree().quit(2))
	print("== LANCE AUTOMÁTICO (v26.4) ==")
	await get_tree().process_frame
	var keep_set: Dictionary = SaveManager.settings.duplicate(true)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.erase("match_pitch2d")
	SaveManager.settings.erase("match_choices")
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	_restore_slot3()
	for suf in SUFS:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): DirAccess.copy_absolute(p, BK + String(suf) + ".keep")
	var mk := FileAccess.open(BK + ".mark", FileAccess.WRITE)
	if mk: mk.store_string("1"); mk.close()
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 264, "nome": "Teste Auto", "apelido": "Autinho"})
	_test_auto_pick_unit()
	await _test_auto_match()
	GameManager.match_session = null
	GameManager.s = {}
	_restore_slot3()
	SaveManager.settings = keep_set
	if ok + fail < 10: fail += 1   # o teste não rodou de verdade (erro de script)
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

## A escolha automática fica no MatchEngine: índice válido, pelo valor esperado, sempre a mesma
## para o mesmo lance e sem mexer no sorteio da partida.
func _test_auto_pick_unit() -> void:
	_check(not MS.manual_choices(), "por padrão o jogador não escolhe: o atleta decide sozinho")
	var ms := MatchEngine.new(GameManager.s.duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
	_check(ms.has_method("auto_pick") and ms.has_method("auto_halftime"), "o MatchEngine sabe escolher o lance e o intervalo")
	if not ms.has_method("auto_pick"): return
	var fake := {"kind": "decision", "opts": [
		{"t": "Segurar a bola", "kind": "hold", "p": 0.8},
		{"t": "Chutar de primeira", "kind": "shot", "p": 0.5}]}
	_check(ms.auto_pick(fake) == 1, "chute com 50% vale mais que segurar com 80%", str(ms.auto_pick(fake)))
	var fake_def := {"kind": "decision", "opts": [
		{"t": "Carrinho", "kind": "def", "p": 0.35}, {"t": "Acompanhar", "kind": "def", "p": 0.7}]}
	_check(ms.auto_pick(fake_def) == 1, "na defesa, a opção mais segura", str(ms.auto_pick(fake_def)))
	_check(ms.auto_pick({"kind": "decision", "opts": []}) == 0, "lance sem opções: índice 0 (sem erro)")
	var rs0 := ms.rng.state
	var valid := true
	var same := true
	var picks := {}
	var n := 0
	while n < 40:
		var r := ms.advance()
		if r.kind == "end": break
		if r.kind == "halftime":
			var h: int = ms.auto_halftime()
			if h < 0 or h > 2: valid = false
			ms.halftime(h)
			continue
		var st0 := ms.rng.state
		var k: int = ms.auto_pick(r)
		if ms.rng.state != st0: rs0 = -1
		if ms.auto_pick(r) != k: same = false
		if k < 0 or k >= (r.opts as Array).size(): valid = false
		picks[String(r.opts[k].kind)] = true
		ms.choose(k)
		n += 1
	_check(n > 3 and valid, "toda escolha automática é um índice válido", "%d lances" % n)
	_check(same, "a escolha é a mesma para o mesmo lance")
	_check(rs0 != -1, "escolher não mexe no sorteio da partida")
	print("  tipos escolhidos: ", picks.keys())
	ms.fol = 30.0
	_check(ms.auto_halftime() == 2, "no intervalo, cansado: poupa energia")
	ms.fol = 90.0
	ms.sc = [0, 2]
	_check(ms.auto_halftime() == 0, "no intervalo, perdendo e inteiro: pede a bola")
	ms.sc = [1, 0]
	_check(ms.auto_halftime() == 1, "no intervalo, ganhando: segue o técnico")

func _test_auto_match() -> void:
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
	while main.modal_open:   # avisos da carreira que abriram com a tela (a captura mostra o lance)
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	msc._begin()
	var ms: MatchEngine = null
	var tms := Time.get_ticks_msec()
	while GameManager.match_session == null and Time.get_ticks_msec() - tms < 30000:
		await get_tree().create_timer(0.1).timeout
	ms = GameManager.match_session
	_check(ms != null, "a partida começa")
	if ms == null:
		main.queue_free()
		return
	# um momento da vida pessoal (convite, discussão, nascimento) que chega com a partida rolando
	# espera o jogo acabar: não abre aviso por cima da partida
	GameManager.life_moment.emit({"title": "MOMENTO DE TESTE", "text": "Chegou durante a partida."})
	await get_tree().create_timer(1.6).timeout
	_check(not main.modal_open, "momento da vida pessoal não abre aviso por cima da partida")
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	# 1) chega um lance seu: nada de cartões de opção, só a escolha do atleta narrada
	var r: Dictionary = {}
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 90000:
		await get_tree().create_timer(0.1).timeout
		msc = main.current
		if ms.pending.get("kind", "") == "decision" and not msc.running:
			r = ms.pending
			await get_tree().create_timer(0.2).timeout
			break
	_check(not r.is_empty(), "a partida chega a um lance seu")
	if r.is_empty():
		main.queue_free()
		return
	var opts_now := _opt_buttons(msc)
	_check(opts_now.is_empty(), "o lance não mostra opções para tocar", str(opts_now.map(func(b): return String(b.text).left(24))))
	var pick_lbl: Node = msc.find_child("EscolhaAuto", true, false)
	var k: int = ms.auto_pick(r)
	var want := String(r.opts[k].t)
	_check(pick_lbl != null and want in String(pick_lbl.text), "a tela mostra a jogada que o atleta escolheu", (String(pick_lbl.text) if pick_lbl else "-") + " | " + want)
	_check(_buttons(msc).any(func(b): return String(b.text).begins_with("SIMULAR")), "simular o resto continua disponível")
	await _shot("auto_lance")
	# com um aviso aberto (modal) o lance espera: nada anda por baixo dele
	var players0: int = ms.narr.filter(func(it): return it.get("player", false)).size()
	if not main.modal_open: main.modal("AVISO DE TESTE", "O lance espera este aviso fechar.")
	await get_tree().create_timer(3.0).timeout
	_check(not msc._lance_open and ms.narr.filter(func(it): return it.get("player", false)).size() == players0, "com um aviso aberto, o lance espera")
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	# 2) sem nenhum toque: o lance é resolvido e a partida segue sozinha
	var i0: int = ms.i
	var resolved := false
	var moved := false
	tw = Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 90000:
		await get_tree().create_timer(0.2).timeout
		if not resolved and ms.narr.filter(func(it): return it.get("player", false)).size() > players0: resolved = true
		if resolved and ms.i > i0 and not is_same(ms.pending, r):
			moved = true
			break
	_check(resolved, "o lance é resolvido sem toque do jogador")
	_check(moved, "a partida continua sozinha depois do resultado")
	# 3) o intervalo também não espera toque (Turbo, para chegar rápido)
	SaveManager.settings.match_speed = 2.5
	tw = Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 150000 and not ms.ht_done and not ms.finished:
		await get_tree().create_timer(0.2).timeout
	_check(ms.ht_done and not ms.finished, "o intervalo passa sem toque do jogador", "min %d" % int(ms.minute))
	SaveManager.settings.match_speed = 1.0
	# 4) chave de reversão: com "match_choices" as opções voltam no próximo lance
	SaveManager.settings.match_choices = true
	_check(MS.manual_choices(), "a chave de reversão liga as escolhas manuais")
	var cards := []
	tw = Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 120000 and not ms.finished:
		await get_tree().create_timer(0.2).timeout
		msc = main.current
		if ms.pending.get("kind", "") == "decision" and not msc.running:
			await get_tree().create_timer(0.3).timeout
			cards = _opt_buttons(msc)
			if cards.size() >= 2: break
		elif ms.pending.get("kind", "") == "halftime" and not msc.running:
			await get_tree().create_timer(0.3).timeout
			var hb := _opt_buttons(msc)
			if hb.size() > 0: hb[0].pressed.emit()
		elif not msc.running:
			var cont := _buttons(msc).filter(func(b): return String(b.text) == "CONTINUAR")
			if cont.size() > 0: cont[0].pressed.emit()
	_check(cards.size() >= 2, "com a chave ligada, o lance volta a mostrar as opções", str(cards.size()))
	SaveManager.settings.erase("match_choices")
	ms.simulate_rest()
	msc._finish()
	await get_tree().create_timer(0.5).timeout
	main.queue_free()
	await get_tree().process_frame
	GameManager.match_session = null
