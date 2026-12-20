extends Node
## v27.5: EDITAR NOME E NÚMERO do jogador no meio da carreira (tela JOGADOR).
## Confere as regras (nome de 2 a 24 letras, apelido até 14, camisa de 1 a 99, nome que não é de
## um companheiro), a troca de camisa com o companheiro que já usava o número, e que o sorteio das
## partidas não muda com o nome novo (trocar de nome não vira um "sortear de novo").
## Na tela: o botão abre o editor, SALVAR pede confirmação e grava. Slot 3 com cópia em disco.
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 res://scenes/tests/rename_test.tscn

const SLOT := 3
const BACKUP := "user://test_backup_rename"
var fails := 0
var checks := 0

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _s() -> Dictionary:
	return {"n": "Rafael Souza", "nick": "Rafa", "num": 10, "seas": 1, "day": 3,
		"squad": [{"n": "Bruno Lima", "num": 7}, {"n": "Caio Reis", "num": 9}]}

func _all(n: Node, out: Array) -> Array:
	out.append(n)
	for c in n.get_children(): _all(c, out)
	return out

func _find_btn(root: Node, part: String) -> Button:
	for n in _all(root, []):
		if n is Button and is_instance_valid(n) and not n.is_queued_for_deletion() and part in String(n.text).to_upper(): return n
	return null

func _ready() -> void:
	OS.low_processor_usage_mode = false
	print("== EDITAR NOME E NÚMERO (v27.5) ==")
	var PL: Script = load("res://scripts/player/player_logic.gd")
	var has := PL.has_method("rename")
	# (1) regras
	var s := _s()
	var seed0 := str(PL.call("seed_name", s)) if PL.has_method("seed_name") else "?"
	var err: String = str(PL.call("rename", s, "  Rafael Souza Jr  ", "Rafinha", 11)) if has else "sem função"
	ok(err == "" and s.n == "Rafael Souza Jr" and s.nick == "Rafinha" and int(s.num) == 11, "nome, apelido e camisa trocam", err)
	ok(PL.has_method("seed_name") and str(PL.call("seed_name", s)) == seed0, "o sorteio das partidas continua com o nome original", seed0)
	s = _s()
	err = str(PL.call("rename", s, "R", "", 10)) if has else ""
	ok(err != "" and s.n == "Rafael Souza", "nome curto demais é recusado", err)
	err = str(PL.call("rename", s, "Bruno Lima", "", 10)) if has else ""
	ok(err != "" and s.n == "Rafael Souza", "nome de um companheiro é recusado", err)
	err = str(PL.call("rename", s, "Rafael Souza", "ApelidoGrandeDemais", 10)) if has else ""
	ok(err != "" and s.nick == "Rafa", "apelido comprido demais é recusado", err)
	err = str(PL.call("rename", s, "Rafael Souza", "", 0)) if has else ""
	ok(err != "" and int(s.num) == 10, "camisa fora de 1 a 99 é recusada", err)
	err = str(PL.call("rename", s, "Rafael Souza", "", 9)) if has else "x"
	ok(err == "" and int(s.num) == 9 and int(s.squad[1].num) == 10, "camisa de um companheiro: ele fica com a antiga", "Caio %d" % int(s.squad[1].num))
	err = str(PL.call("rename", s, "Rafael Souza", "", 9)) if has else "x"
	ok(err == "" and s.nick == "Rafael", "apelido vazio vira o primeiro nome", String(s.nick))
	# trocar o nome não sorteia de novo a loja da semana (a loja usa o nome original)
	var s2 := _s()
	var ids := func(a: Array) -> String: return ",".join(a.map(func(it): return String(it.id)))
	var before: String = ids.call(EquipSys.stock(s2))
	if has: PL.call("rename", s2, "Outro Nome Qualquer", "Outro", 10)
	ok(has and String(s2.n) == "Outro Nome Qualquer" and ids.call(EquipSys.stock(s2)) == before, "a loja da semana não muda ao trocar de nome")
	# (2) tela
	var keep: Dictionary = {}
	for suf in ["", ".bak", ".tmp"]:
		var p: String = SaveManager.path(SLOT) + String(suf)
		if FileAccess.file_exists(p): keep[p] = FileAccess.get_file_as_bytes(p)
	DirAccess.make_dir_recursive_absolute(BACKUP)
	for p in keep:
		var bf := FileAccess.open(BACKUP + "/" + String(p).get_file(), FileAccess.WRITE)
		if bf: bf.store_buffer(keep[p]); bf.close()
	var keep_tips = SaveManager.settings.get("hugo_tips", true)
	SaveManager.settings.hugo_tips = false
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t < 25000: await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	GameManager.new_career({"hero": "M01", "slot": SLOT, "seed": 275})
	main.enter_career("player")
	t = Time.get_ticks_msec()
	while (main.current_name != "player" or main.is_navigating) and Time.get_ticks_msec() - t < 8000: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var b := _find_btn(main.current, "EDITAR NOME")
	ok(b != null, "a tela JOGADOR tem EDITAR NOME E NÚMERO", main.current_name)
	if b:
		UI._last_tap_ms = -1000
		b.pressed.emit()
		await get_tree().create_timer(0.5).timeout
		var edits := _all(main.current, []).filter(func(n): return n is LineEdit and is_instance_valid(n))
		ok(edits.size() >= 2, "o editor mostra nome e apelido", "%d campos" % edits.size())
		if edits.size() >= 2:
			(edits[0] as LineEdit).text = "Teste Novo"
			(edits[1] as LineEdit).text = "Testinho"
			var shots0 := ""
			for a in OS.get_cmdline_user_args():
				if a.begins_with("shots="): shots0 = a.substr(6)
			if shots0 != "":
				var sc = main.current.get("scroll")
				if sc is ScrollContainer: (sc as ScrollContainer).ensure_control_visible(edits[0])
				await get_tree().create_timer(0.3).timeout
				get_viewport().get_texture().get_image().save_png(shots0.path_join("v27.5_editor.png"))
			var save_b := _find_btn(main.current, "SALVAR")
			UI._last_tap_ms = -1000
			if save_b: save_b.pressed.emit()
			await get_tree().create_timer(0.6).timeout
			ok(String(GameManager.s.n) != "Teste Novo", "SALVAR pede confirmação antes de gravar")
			if shots0 != "": get_viewport().get_texture().get_image().save_png(shots0.path_join("v27.5_confirmar.png"))
			var conf := _find_btn(main, "CONFIRMAR")
			UI._last_tap_ms = -1000
			if conf: conf.pressed.emit()
			await get_tree().create_timer(0.8).timeout
			ok(String(GameManager.s.n) == "Teste Novo" and String(GameManager.s.nick) == "Testinho", "CONFIRMAR grava o nome novo", String(GameManager.s.n))
			var shots := ""
			for a in OS.get_cmdline_user_args():
				if a.begins_with("shots="): shots = a.substr(6)
			if shots != "": get_viewport().get_texture().get_image().save_png(shots.path_join("v27.5_editar_nome.png"))
	# restaura o slot 3
	GameManager.close_career()
	SaveManager.delete_slot(SLOT)
	for p in keep:
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	SaveManager.settings.hugo_tips = keep_tips
	SaveManager.save_settings()
	if checks < 13: fails += 1
	print("EDITAR NOME: %d verificações, %d falha(s)" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
