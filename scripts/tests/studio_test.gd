extends Control
## v24.3: Central Oficial. Ordem das notícias do mesmo dia e lista montada aos poucos.
## Usa o espaço 3 de testes (o mesmo dos auditores) e apaga no fim.
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t0 := Time.get_ticks_msec()
	var safety := get_tree().create_timer(120.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		get_tree().quit(2))
	print("== CENTRAL OFICIAL ==")
	# 1) ordem: mais recente primeiro; no mesmo dia, a ordem do arquivo (a mais nova vem antes)
	var src: Array = Data.studio.get("news", [])
	var its: Array = Studio.items()
	_check(its.size() == src.size(), "todas as notícias aparecem", "%d" % its.size())
	_check(String(its[0].id) == String(src[0].id), "a notícia mais nova vem primeiro", String(its[0].id))
	var good := true
	for i in range(1, its.size()):
		var da := String(its[i - 1].get("date", ""))
		var db := String(its[i].get("date", ""))
		if da < db or (da == db and src.find(its[i - 1]) > src.find(its[i])): good = false
	_check(good, "notícias do mesmo dia ficam na ordem do arquivo (não embaralham)")
	var again: Array = Studio.items()
	var same := true
	for i in its.size(): if String(its[i].id) != String(again[i].id): same = false
	_check(same, "a ordem é sempre a mesma")
	# 2) a tela abre rápido e monta a lista inteira em poucos quadros
	await get_tree().process_frame
	SaveManager.settings.hugo_tips = false
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M02", "slot": 3, "seed": 9})
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	main.set_meta("studio_open", "")
	var t1 := Time.get_ticks_usec()
	main.go("studio")
	var ms := (Time.get_ticks_usec() - t1) / 1000.0
	var guard := 0
	while main.is_navigating and guard < 120:
		await get_tree().process_frame
		guard += 1
	var rows0: int = main.current.find_children("Noticia_*", "Button", true, false).size()
	_check(rows0 >= 8 and rows0 < src.size(), "as primeiras notícias aparecem na hora, o resto vem depois", "%d de %d" % [rows0, src.size()])
	var frames := 0
	while main.current.find_children("Noticia_*", "Button", true, false).size() < src.size() and frames < 120:
		await get_tree().process_frame
		frames += 1
	var rows: Array = main.current.find_children("Noticia_*", "Button", true, false)
	_check(rows.size() == src.size(), "a lista termina de montar", "%d em %d quadros" % [rows.size(), frames])
	_check(rows.size() > 0 and String(rows[0].name) == "Noticia_" + String(src[0].id), "a primeira da tela é a mais nova", String(rows[0].name) if rows.size() > 0 else "")
	print("  tempo para abrir: %.0f ms (computador de testes)" % ms)
	main.queue_free()
	SaveManager.delete_slot(3)
	print("CENTRAL: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)
