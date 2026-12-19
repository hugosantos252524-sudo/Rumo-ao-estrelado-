extends Control
## v26.5: editar a aparência do jogador criado a qualquer momento da carreira (tela JOGADOR >
## EDITAR APARÊNCIA). Só o visual muda: nome, posição, número e atributos ficam como estavam.
## Heróis clássicos (M01...) têm aparência fixa e não mostram o botão.
## Roda numa carreira de teste no slot 3; o save do slot vai para arquivo antes e volta no fim.
var ok := 0
var fail := 0
const BK := "user://creator_edit_slot3"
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
	var safety := get_tree().create_timer(240.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		_restore_slot3()
		get_tree().quit(2))
	print("== EDITAR APARÊNCIA NA CARREIRA (v26.5) ==")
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
	var look0 := PlayerLook.defaults()
	GameManager.new_career({"hero": PlayerLook.ID, "look": look0, "slot": 3, "seed": 2651, "nome": "Teste Visual", "apelido": "Visu",
		"pos": "Meia", "num": 8, "pe": "Canhoto", "estilo": "Driblador"})
	await _run()
	GameManager.match_session = null
	GameManager.s = {}
	_restore_slot3()
	SaveManager.settings = keep_set
	if ok + fail < 14: fail += 1   # o teste não rodou de verdade (erro de script)
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)

func _run() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	while main.modal_open:
		main.close_modal()
		await get_tree().create_timer(0.3).timeout
	var s: Dictionary = GameManager.s
	var keep := {"n": s.n, "nick": s.nick, "pos": s.pos, "num": s.num, "pe": s.pe, "sty": s.sty, "a": (s.a as Dictionary).duplicate(), "hero": s.hero}
	var look_before: Dictionary = (s.look as Dictionary).duplicate(true)
	main.go("player")
	await get_tree().create_timer(0.6).timeout
	var eb := _btn(main.current, "EDITAR APARÊNCIA")
	_check(eb != null, "tela JOGADOR tem EDITAR APARÊNCIA para o jogador criado")
	if eb == null:
		main.queue_free()
		return
	# 1) abre o editor já com a aparência da carreira, sem os passos de identidade e posição
	eb.pressed.emit()
	await get_tree().create_timer(0.8).timeout
	var cr: Node = main.current
	_check(main.current_name == "creator" and bool(cr.get("edit")), "abre o criador no modo de edição", main.current_name)
	_check(cr.look == PlayerLook.sanitize(look_before), "o editor começa com a aparência atual")
	_check(int(cr.step) == 1, "começa em APARÊNCIA (sem IDENTIDADE)", str(cr.step))
	await _shot("editar_aparencia")
	var new_hair := "#d8b040" if String(cr.look.get("hair_col", "")) != "#d8b040" else "#202020"
	cr.look.hair_col = new_hair
	cr._look_changed()
	var visited := [int(cr.step)]
	for k in 6:
		var nb := _btn(cr.bottom, "CONTINUAR")
		if nb == null: break
		nb.pressed.emit()
		await get_tree().create_timer(0.45).timeout   # toques com menos de 0,3 s são ignorados (UI.tap_ok)
		visited.append(int(cr.step))
	_check(not visited.has(0) and not visited.has(4) and visited.back() == 6, "passa só por aparência, corpo, uniforme, 3D e salvar", str(visited))
	var sb := _btn(cr.bottom, "SALVAR APARÊNCIA")
	_check(sb != null, "o último passo salva (não cria carreira)")
	await get_tree().create_timer(0.4).timeout
	if sb: sb.pressed.emit()
	var tw := Time.get_ticks_msec()
	while main.current_name != "player" and Time.get_ticks_msec() - tw < 5000: await get_tree().create_timer(0.1).timeout
	s = GameManager.s
	_check(main.current_name == "player", "volta para a tela JOGADOR", main.current_name)
	_check(String(s.look.get("hair_col", "")) == new_hair, "a aparência nova fica na carreira", String(s.look.get("hair_col", "")))
	var same := true
	for k in keep.keys():
		if k == "a":
			if (s.a as Dictionary) != (keep.a as Dictionary): same = false
		elif s.get(k) != keep[k]: same = false
	_check(same, "nome, apelido, posição, número, pé, estilo e atributos não mudam")
	var meta := SaveManager.slot_meta(3)
	_check(meta.get("look") is Dictionary and String((meta.look as Dictionary).get("hair_col", "")) == new_hair, "a aparência nova foi salva no slot")
	await _shot("editar_aparencia_salva")
	# 2) entrar e voltar sem salvar não muda nada
	var look_saved: Dictionary = (s.look as Dictionary).duplicate(true)
	while main.is_navigating: await get_tree().process_frame   # a troca de tela termina antes do toque
	await get_tree().create_timer(0.4).timeout
	eb = _btn(main.current, "EDITAR APARÊNCIA")
	if eb:
		eb.pressed.emit()
		await get_tree().create_timer(0.8).timeout
		cr = main.current
		_check(main.current_name == "creator", "abre o editor de novo", main.current_name)
		if main.current_name != "creator":
			main.queue_free()
			return
		cr.look.hair_col = "#ffffff"
		cr._look_changed()
		var vb := _btn(cr.bottom, "VOLTAR")
		if vb: vb.pressed.emit()
		tw = Time.get_ticks_msec()
		while main.current_name != "player" and Time.get_ticks_msec() - tw < 5000: await get_tree().create_timer(0.1).timeout
	_check(main.current_name == "player" and GameManager.s.look == look_saved, "VOLTAR sem salvar não muda a aparência")
	# 3) depois de editar, a criação de carreira nova começa do zero (o modo edição não vaza)
	_check(not main.has_meta("creator_edit"), "o modo de edição não fica ligado depois")
	# 4) herói clássico: aparência fixa, sem o botão
	GameManager.s.hero = "M01"
	main.go("home")
	await get_tree().create_timer(0.5).timeout
	main.go("player")
	await get_tree().create_timer(0.6).timeout
	_check(_btn(main.current, "EDITAR APARÊNCIA") == null, "herói clássico não tem EDITAR APARÊNCIA")
	GameManager.s.hero = PlayerLook.ID
	main.queue_free()
	await get_tree().process_frame
