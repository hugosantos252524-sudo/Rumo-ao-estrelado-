extends Control
## v24.6: espaços de carreira. Cria duas carreiras, apaga uma pelo fluxo real do menu (duas
## confirmações) e confere que a outra ficou intacta. Guarda e devolve os saves que já existiam.
##   xvfb-run -a godot --path . res://scenes/tests/slots_test.tscn
var ok := 0
var fail := 0
var _keep := {}

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _backup() -> void:
	for i in range(1, SaveManager.SLOTS + 1):
		for suf in ["", ".bak", ".tmp"]:
			var p: String = SaveManager.path(i) + String(suf)
			if FileAccess.file_exists(p): _keep[p] = FileAccess.get_file_as_bytes(p)

func _restore() -> void:
	for i in range(1, SaveManager.SLOTS + 1): SaveManager.delete_slot(i)
	DirAccess.make_dir_recursive_absolute(SaveManager.DIR)
	for p: String in _keep.keys():
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f: f.store_buffer(_keep[p]); f.close()

func _btn(root: Node, txt: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and String((b as Button).text).strip_edges() == txt: return b
	return null

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(150.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		_restore()
		get_tree().quit(2))
	print("== ESPAÇOS DE CARREIRA ==")
	await get_tree().process_frame
	_backup()
	SaveManager.settings.hugo_tips = false
	for i in range(1, SaveManager.SLOTS + 1): SaveManager.delete_slot(i)
	# 1) duas carreiras em espaços diferentes
	GameManager.new_career({"hero": "M01", "slot": 1, "seed": 11, "nome": "Teste Um", "apelido": "Teste Um"})
	for _k in 3: GameManager.auto_day()
	GameManager.close_career()
	GameManager.new_career({"hero": "M02", "slot": 2, "seed": 22, "nome": "Teste Dois", "apelido": "Teste Dois"})
	for _k in 5: GameManager.auto_day()
	GameManager.close_career()
	_check(SaveManager.has_slot(1) and SaveManager.has_slot(2), "duas carreiras salvas em espaços diferentes")
	_check(not SaveManager.has_slot(3), "o espaço 3 continua vazio")
	var l1 := SaveManager.slot_label(1)
	var l2 := SaveManager.slot_label(2)
	_check(l1.begins_with("Teste Um") and "·" in l1 and "Temporada" in l1, "rótulo do espaço 1 mostra nome, clube e temporada", l1)
	_check(l2.begins_with("Teste Dois"), "rótulo do espaço 2 é o da segunda carreira", l2)
	_check(SaveManager.slot_saved_at(1).length() == 16, "data do último save aparece", SaveManager.slot_saved_at(1))
	_check(SaveManager.slot_label(3) == "" and SaveManager.slot_saved_at(3) == "", "espaço vazio não inventa rótulo nem data")
	var before2 := FileAccess.get_file_as_bytes(SaveManager.path(2))
	var day2 := int(SaveManager.load_slot(2).get("day", -1))
	_check(FileAccess.file_exists(SaveManager.path(1) + ".bak"), "o espaço 1 tem cópia de segurança")
	var keep_settings: String = JSON.stringify(SaveManager.settings)
	# 2) apagar pelo menu: duas confirmações, e cancelar não apaga
	SaveManager.settings.menu = "classico"
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await _wait(0.1)
	await _wait(0.8)
	_check(main.current_name == "menu", "o menu abriu")
	var menu: Node = main.host.get_child(0)
	menu.call("_confirm_delete", 1)
	await _wait(0.4)
	var body_ok := false
	for l in main.overlay.find_children("*", "", true, false):
		if (l is Label or l is RichTextLabel) and "Teste Um" in String(l.get("text")): body_ok = true
	_check(body_ok, "a confirmação mostra de quem é a carreira")
	var cancel := _btn(main.overlay, "CANCELAR")
	_check(cancel != null, "primeira confirmação tem CANCELAR")
	if cancel: cancel.pressed.emit()
	await _wait(0.4)
	_check(SaveManager.has_slot(1), "cancelar não apaga nada")
	menu.call("_confirm_delete", 1)
	await _wait(0.4)
	var cont := _btn(main.overlay, "CONTINUAR")
	_check(cont != null, "primeira confirmação tem CONTINUAR (não apaga direto)")
	if cont: cont.pressed.emit()
	await _wait(0.4)
	_check(SaveManager.has_slot(1), "depois de CONTINUAR a carreira ainda existe (falta a segunda confirmação)")
	var yes := _btn(main.overlay, "SIM, APAGAR")
	_check(yes != null, "segunda confirmação pede SIM, APAGAR")
	if yes: yes.pressed.emit()
	await _wait(0.5)
	# 3) só o espaço escolhido sumiu
	_check(not SaveManager.has_slot(1), "o espaço 1 foi apagado")
	_check(not FileAccess.file_exists(SaveManager.path(1)) and not FileAccess.file_exists(SaveManager.path(1) + ".bak") and not FileAccess.file_exists(SaveManager.path(1) + ".tmp"), "save, cópia e temporário do espaço 1 sumiram")
	_check(SaveManager.has_slot(2), "a outra carreira continua lá")
	_check(FileAccess.get_file_as_bytes(SaveManager.path(2)) == before2, "o arquivo do espaço 2 não mudou nem um byte")
	_check(GameManager.load_slot(2) and String(GameManager.s.n) == "Teste Dois" and int(GameManager.s.day) == day2, "o espaço 2 carrega a mesma carreira, no mesmo dia", "dia %d" % int(GameManager.s.get("day", -1)))
	GameManager.s = {}
	# 4) configurações não mudam (menu de teste à parte)
	SaveManager.settings.erase("menu")
	var now := JSON.parse_string(JSON.stringify(SaveManager.settings)) as Dictionary
	var was := JSON.parse_string(keep_settings) as Dictionary
	now.erase("hugo_tips"); was.erase("hugo_tips"); now.erase("menu"); was.erase("menu"); now.erase("last_slot"); was.erase("last_slot")
	# a fila de notificações é estado do jogo aberto (o menu agenda avisos), não escolha do jogador
	for k in ["notif", "notif_stats"]: now.erase(k); was.erase(k)
	var diff: Array = []
	for k in now: if not was.has(k) or str(was[k]) != str(now[k]): diff.append(k)
	for k in was: if not now.has(k): diff.append(k)
	_check(diff.is_empty(), "apagar uma carreira não mexe nas configurações", str(diff))
	main.queue_free()
	await _wait(0.2)
	_restore()
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)
