extends Control
## v26.6: o treino mostra a chance real (com o bônus do equipamento), avisa o teto antes de cobrar
## energia, a tela TREINO usa as porcentagens de verdade (idade) e o resultado mostra antes → depois.
## Roda numa carreira de teste no slot 3; o save do slot vai para arquivo antes e volta no fim.
var ok := 0
var fail := 0
const BK := "user://training_feedback_slot3"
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

func _has_static(cls: Script, name: String) -> bool:
	for m in cls.get_script_method_list():
		if String(m.name) == name: return true
	return false

func _texts(root: Node) -> String:
	var out := ""
	for l in root.find_children("*", "Label", true, false): out += String((l as Label).text) + "\n"
	for b in root.find_children("*", "Button", true, false): out += String((b as Button).text) + "\n"
	return out

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(180.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		_restore_slot3()
		get_tree().quit(2))
	print("== TREINO: CHANCE REAL, TETO E ANTES/DEPOIS (v26.6) ==")
	await get_tree().process_frame
	var keep_set: Dictionary = SaveManager.settings.duplicate(true)
	SaveManager.settings.hugo_tips = false
	_restore_slot3()
	for suf in SUFS:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): DirAccess.copy_absolute(p, BK + String(suf) + ".keep")
	var mk := FileAccess.open(BK + ".mark", FileAccess.WRITE)
	if mk: mk.store_string("1"); mk.close()
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 266, "nome": "Teste Treino", "apelido": "Treino"})
	await _run()
	GameManager.match_session = null
	GameManager.s = {}
	_restore_slot3()
	SaveManager.settings = keep_set
	if ok + fail < 11: fail += 1   # o teste não rodou de verdade (erro de script)
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

func _run() -> void:
	var s: Dictionary = GameManager.s
	s.age = 22
	# 1) a chance que a tela mostra é a mesma do sorteio (com o bônus do item de treino)
	s.lvl = maxi(int(s.get("lvl", 1)), 30)   # o item de treino do teste exige nível e reputação
	s.rep = maxi(int(s.get("rep", 0)), 100)
	var uid := EquipSys._add(s, "EQ-TRE-004", "teste")
	var eq_msg := EquipSys.equip(s, uid)
	_check(EquipSys.train_bonus(s) > 0.0, "item de treino equipado dá bônus", "%s · %.3f" % [eq_msg, EquipSys.train_bonus(s)])
	var has_eff := _has_static(TrainingSys, "effective_chance")
	_check(has_eff, "TrainingSys.effective_chance existe")
	if has_eff:
		var want: float = TrainingSys.gain_chance_scored(s, 2, 3) * (1.0 + EquipSys.train_bonus(s))
		_check(is_equal_approx(float((load("res://scripts/training/training.gd") as Script).call("effective_chance", s, 2, 3)), want), "a chance efetiva soma o bônus do equipamento", "%.3f" % want)
		var top: float = float((load("res://scripts/training/training.gd") as Script).call("effective_chance", s, 3, 3))
		_check(top <= 1.0, "a chance nunca passa de 100%", "%.3f" % top)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	s = GameManager.s
	s.age = 22
	main.go("training")
	await get_tree().create_timer(0.6).timeout
	var scr: Node = main.current
	var v := VBoxContainer.new()
	add_child(v)
	scr.set_meta("tk", "fin")
	scr.set_meta("ti", 2)
	s.a.fin = mini(99, int(s.pot) + 2)
	DayPanel._trainer(v, scr)
	var shown := int(TrainingSys.gain_chance_scored(s, 2, -1) * (1.0 + EquipSys.train_bonus(s)) * 100)
	_check(("%d%%" % shown) in _texts(v), "o painel mostra a chance com o bônus do equipamento", "%d%% · %s" % [shown, _texts(v).get_slice("\n", 0)])
	# 2) no teto, o botão diz que o treino só dá experiência
	for c in v.get_children(): c.queue_free()
	await get_tree().process_frame
	s.a.fin = mini(99, int(s.pot) + 8)
	DayPanel._trainer(v, scr)
	_check("SÓ XP" in _texts(v), "no teto, o botão avisa que o treino só dá experiência", _texts(v).replace("\n", " | ").left(160))
	_check("risco de lesão" in _texts(v).to_lower(), "no teto, o risco de lesão continua à vista")
	v.queue_free()
	# evidência: o painel de treino no teto, na tela de verdade (sem a cena de evolução por cima)
	for c in main.overlay.get_children(): c.queue_free()
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	scr.set_meta("picking", true)
	scr.refresh()
	await _shot("treino_teto_so_xp")
	scr.set_meta("picking", false)
	# 3) a tela TREINO usa as porcentagens reais (aos 33 anos não é 80%)
	s.age = 33
	main.go("home")
	await get_tree().create_timer(0.5).timeout
	main.go("training")
	await get_tree().create_timer(0.7).timeout
	for c in main.overlay.get_children(): c.queue_free()
	var tt := _texts(main.current)
	var real3 := int(TrainingSys.gain_chance(s, 3) * (1.0 + EquipSys.train_bonus(s)) * 100)
	_check(not "intenso 80%" in tt and ("intenso %d%%" % real3) in tt, "tela TREINO mostra a chance real pela idade", "intenso %d%%" % real3)
	await _shot("treino_chance_real")
	s.age = 22
	# 4) o resultado mostra o atributo antes → depois e o teto
	s.a.fin = 70
	var r := {"title": "t", "text": "+1 FINALIZAÇÃO!", "gain": {"fin": 1}}
	s.a.fin = 71   # o treino já somou o +1
	DayPanel.mark_train_result(r)
	_check("70 → 71" in String(r.text), "resultado mostra antes → depois", String(r.text).replace("\n", " | "))
	_check(String(r.get("pop", "")) == "+1 FIN" and r.get("sfx") == "level", "o +1 subindo e o som continuam iguais")
	var n := {"title": "t", "gain": {}}
	DayPanel.mark_train_result(n)
	_check(not n.has("text") or not "→" in String(n.text), "sem ganho não mostra antes → depois")
	main.queue_free()
	await get_tree().process_frame
