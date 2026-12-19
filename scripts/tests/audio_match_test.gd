extends Control
## v26.7: som da partida narrada. A torcida acompanha a pressão do jogo, apitos e cartões narrados
## têm apito, o gol sofrido cala a torcida por alguns segundos, o mesmo som não empilha em
## sequência e a torcida para junto com a pausa. Nada disso muda o placar (o MatchEngine decide).
## Roda numa carreira de teste no slot 3; o save do slot vai para arquivo antes e volta no fim.
var ok := 0
var fail := 0
const BK := "user://audio_match_slot3"
const SUFS := ["", ".bak", ".tmp"]

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _shot(name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			await get_tree().create_timer(0.5).timeout
			get_viewport().get_texture().get_image().save_png(arg.substr(6) + "/" + name + ".png")

func _restore_slot3() -> void:
	if not FileAccess.file_exists(BK + ".mark"): return
	SaveManager.delete_slot(3)
	for suf in SUFS:
		var b: String = BK + String(suf) + ".keep"
		if FileAccess.file_exists(b):
			DirAccess.copy_absolute(b, SaveManager.path(3) + String(suf))
			DirAccess.remove_absolute(b)
	DirAccess.remove_absolute(BK + ".mark")

func _btn(root: Node, text: String) -> Button:
	if root == null: return null
	for b in root.find_children("*", "Button", true, false):
		if String((b as Button).text) == text and not b.is_queued_for_deletion(): return b
	return null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(200.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		_restore_slot3()
		get_tree().quit(2))
	print("== SOM DA PARTIDA NARRADA (v26.7) ==")
	await get_tree().process_frame
	var keep_set: Dictionary = SaveManager.settings.duplicate(true)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # a partida espera no lance (o teste controla a fila)
	_restore_slot3()
	for suf in SUFS:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): DirAccess.copy_absolute(p, BK + String(suf) + ".keep")
	var mk := FileAccess.open(BK + ".mark", FileAccess.WRITE)
	if mk: mk.store_string("1"); mk.close()
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 267, "nome": "Teste Som", "apelido": "Som"})
	await _run()
	GameManager.match_session = null
	GameManager.s = {}
	_restore_slot3()
	SaveManager.settings = keep_set
	if ok + fail < 14: fail += 1   # o teste não rodou de verdade (erro de script)
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

func _log() -> Array:
	var l = AudioManager.get("sfx_log")
	return l if l is Array else []

func _amb() -> AudioStreamPlayer:
	return AudioManager.get("_amb") as AudioStreamPlayer

func _run() -> void:
	# 1) o mesmo som duas vezes no mesmo instante toca uma vez só
	_check(AudioManager.get("sfx_log") is Array, "o AudioManager registra os últimos sons tocados")
	var n0 := _log().size()
	AudioManager.sfx("ooh")
	AudioManager.sfx("ooh")
	var oohs := 0
	for i in range(n0, _log().size()):
		if String(_log()[i]) == "ooh": oohs += 1
	_check(oohs == 1, "o mesmo som em sequência não empilha", "%d vez(es)" % oohs)
	# sons de rajada (flashes de foto, rede) continuam tocando todos
	n0 = _log().size()
	AudioManager.sfx("shutter")
	AudioManager.sfx("shutter")
	_check(_log().slice(n0).count("shutter") == 2, "rajada de flashes continua com som em cada flash")
	# partida de verdade, parada no primeiro lance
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
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	msc._begin()
	var tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 45000:
		await get_tree().create_timer(0.1).timeout
		var ms: MatchEngine = GameManager.match_session
		if ms != null and ms.pending.get("kind", "") == "decision" and not msc.running and msc.queue.is_empty(): break
	_check(AudioManager.context == "partida" and _amb() != null and _amb().playing, "a torcida está tocando na partida")
	# 2) a torcida acompanha a pressão: o seu time pressionando = torcida mais alta
	msc._push_mom(-0.6)
	await get_tree().create_timer(1.0).timeout
	var low := _amb().volume_db
	msc._push_mom(1.2)
	await get_tree().create_timer(1.0).timeout
	var high := _amb().volume_db
	_check(high > low + 3.0, "a torcida sobe quando o seu time pressiona", "%.1f dB → %.1f dB" % [low, high])
	# 3) apito narrado (impedimento) e cartão têm apito
	await get_tree().create_timer(3.0).timeout
	n0 = _log().size()
	msc._add_line({"m": 30, "t": "Gol anulado! A bandeira estava levantada: impedimento.", "fx": "apito"})
	_check(_log().slice(n0).has("whistle"), "apito narrado tem som de apito")
	await get_tree().create_timer(3.0).timeout
	n0 = _log().size()
	msc._add_line({"m": 31, "t": "Cartão amarelo para o zagueiro adversário.", "fx": "amarelo"})
	_check(_log().slice(n0).has("whistle"), "cartão narrado tem som de apito")
	# 4) gol sofrido: a torcida cala e depois volta
	var before := _amb().volume_db
	msc._add_line({"m": 33, "t": "Gol do adversário. Que pena.", "goal": 1})
	await get_tree().create_timer(0.8).timeout
	var duck := _amb().volume_db
	_check(duck < before - 8.0, "gol sofrido: a torcida cala", "%.1f dB → %.1f dB" % [before, duck])
	await get_tree().create_timer(4.0).timeout
	_check(_amb().volume_db > duck + 6.0, "depois do gol sofrido a torcida volta", "%.1f dB" % _amb().volume_db)
	# 4b) início, intervalo e fim já apitam nas próprias cenas: a frase narrada não apita de novo
	await get_tree().create_timer(3.0).timeout
	n0 = _log().size()
	msc._add_line({"m": 45, "t": "Fim do primeiro tempo. Placar: 0 x 1.", "fx": "apito"})
	_check(not _log().slice(n0).has("whistle"), "frase do intervalo não repete o apito da cena")
	# 4c) pausa logo depois do gol sofrido: na volta, a torcida volta também
	msc._add_line({"m": 46, "t": "Gol do adversário de novo.", "goal": 1})
	await get_tree().create_timer(0.6).timeout
	msc._set_paused(true)
	await get_tree().create_timer(3.0).timeout
	msc._set_paused(false)
	await get_tree().create_timer(1.2).timeout
	_check(_amb().volume_db > -12.0, "pausa durante a torcida calada: na volta ela volta", "%.1f dB" % _amb().volume_db)
	# 5) pausa: a torcida pausa junto
	msc._set_paused(true)
	await get_tree().process_frame
	_check(_amb().stream_paused, "partida pausada: a torcida pausa")
	msc._set_paused(false)
	await get_tree().process_frame
	_check(not _amb().stream_paused, "volta da pausa: a torcida volta")
	# 6) sair da partida com ela pausada: a torcida não continua fora do estádio
	msc._set_paused(true)
	AudioManager.set_context("carreira")
	AudioManager.ambient_pause(false)
	await get_tree().process_frame
	_check(not _amb().playing and not _amb().stream_paused, "sair com a partida pausada: a torcida não toca fora do estádio")
	AudioManager.set_context("partida")
	msc._set_paused(false)
	var ms_end: MatchEngine = GameManager.match_session
	if ms_end != null:
		ms_end.simulate_rest()
		msc._finish()
		await get_tree().create_timer(0.5).timeout
	main.queue_free()
	await get_tree().process_frame
