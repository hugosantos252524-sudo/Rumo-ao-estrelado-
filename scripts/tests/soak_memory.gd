extends Node
## v22.2: sessão longa (como um jogador no celular): várias partidas com lances 3D, idas e voltas
## entre as telas e dias no calendário. Mede memória, texturas, objetos e nós órfãos depois de
## cada rodada. Crescimento contínuo = vazamento (no Android o sistema fecha o app sem aviso).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/soak_memory.tscn

var ROUNDS := 8
var fails := 0
var main: Node
var rows: Array = []
var worst_frame := 0.0
var _last_t := 0

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 222})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("rounds="): ROUNDS = int(String(a).substr(7))
	for r in ROUNDS:
		await _round(r)
		await _settle()
		rows.append(_snap(r))
		var x: Dictionary = rows[-1]
		print("  rodada %2d  mem %6.1f MB  tex %6.1f MB  video %6.1f MB  obj %6d  nós %5d  órfãos %4d  rec %5d" % [r, x.mem, x.tex, x.vid, x.obj, x.nodes, x.orph, x.res])
	# análise: compara a 3ª rodada (tudo já carregado) com a última
	var a: Dictionary = rows[mini(2, rows.size() - 1)]
	var b: Dictionary = rows[-1]
	_check(b.mem - a.mem < 40.0, "memória estável na sessão longa", "%.1f -> %.1f MB" % [a.mem, b.mem])
	# a textura sobe e desce (o cache solta o que ninguém usa): compara o pico da 1ª metade com o da 2ª
	var h := maxi(1, rows.size() / 2)
	var p1 := 0.0
	var p2 := 0.0
	for i in rows.size():
		if i < h: p1 = maxf(p1, rows[i].tex)
		else: p2 = maxf(p2, rows[i].tex)
	_check(rows.size() < 2 or p2 - p1 < 24.0, "memória de textura estável (pico 1ª metade x 2ª metade)", "%.1f -> %.1f MB" % [p1, p2])
	_check(b.nodes - a.nodes < 400, "número de nós estável (telas e cenas liberadas)", "%d -> %d" % [a.nodes, b.nodes])
	_check(b.orph - a.orph < 50, "sem nós órfãos acumulando", "%d -> %d" % [a.orph, b.orph])
	_check(b.obj - a.obj < 4000, "objetos estáveis", "%d -> %d" % [a.obj, b.obj])
	_check(b.vid < 512.0, "memória de vídeo abaixo de 512 MB", "%.1f MB" % b.vid)
	if true:
		for id in Node.get_orphan_node_ids():
			var o: Object = instance_from_id(id)
			if o is Label: print("  órfão Label: '%s' nome=%s fs=%d align=%d wrap=%d min=%s filhos=%d mods=%s vis=%s" % [String(o.text).left(60), o.name, o.get_theme_font_size("font_size"), o.horizontal_alignment, o.autowrap_mode, o.custom_minimum_size, o.get_child_count(), o.modulate, o.get_meta("stk", "?")])
	print("  pior quadro da sessão: %.0f ms" % worst_frame)
	print("SOAK: %d falha(s)" % fails)
	get_tree().quit(0 if fails == 0 else 1)

var _orph := 0
func _process(_d: float) -> void:
	var oc := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if oc > _orph and main:
		var ov: Array = []
		if main.get("overlay"): for c in main.overlay.get_children(): ov.append(String(c.name))
		var lab: Node = main.overlay.get_node_or_null("Lance3D") if main.get("overlay") else null
		print("  [órfãos %d -> %d] tela=%s overlay=%s lab=%s modal=%s" % [_orph, oc, main.current_name, ov, String(lab.stage) if lab else "-", main.modal_open])
	_orph = oc
	var t := Time.get_ticks_msec()
	if _last_t > 0 and main and main.current_name == "match": worst_frame = maxf(worst_frame, t - _last_t)
	_last_t = t

func _snap(r: int) -> Dictionary:
	return {"r": r,
		"mem": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"tex": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		"vid": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"obj": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orph": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))}

func _settle() -> void:
	main.go("home")
	for i in 30: await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout

func _round(r: int) -> void:
	# telas do dia a dia
	for scr in ["home", "player", "training", "club", "calendar", "more", "settings", "home"]:
		if main.modal_open: main.close_modal()
		main.go(scr)
		await get_tree().create_timer(0.25).timeout
	if main.modal_open: main.close_modal()
	# até a próxima partida
	var guard := 0
	while GameManager.today().t != "PARTIDA" and guard < 40:
		GameManager.auto_day()
		guard += 1
	if GameManager.today().t != "PARTIDA": return
	GameManager.s.en = 100
	GameManager.s.inj_days = 0
	GameManager.s.susp = 0
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	GameManager.start_match()
	var ms: MatchEngine = GameManager.match_session
	if ms == null: return
	main.go("match")
	# até 4 decisões pela tela (chute = lance 3D quando há chance)
	for k in 4:
		await _wait_decision(30.0)
		if main.modal_open: main.close_modal()
		if _buttons().size() < 2: break
		ms.tb = 2.0 if (r + k) % 2 == 0 else -2.0
		_press(_shot_idx(ms))
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500:
			var lab: Node = main.overlay.get_node_or_null("Lance3D")
			if lab:
				# metade vê até o fim (auto-chute), metade toca PULAR
				if k % 2 == 1:
					await get_tree().create_timer(1.5).timeout
					if is_instance_valid(lab): lab.skip()
				break
			await get_tree().process_frame
		await _wait_result(20.0)
		_press_text("CONTINUAR")
	ms.tb = 0.0
	if GameManager.match_session:
		GameManager.match_session.simulate_rest()
		if main.current and main.current.has_method("_finish"): main.current._finish()
	await get_tree().create_timer(1.2).timeout
	if main.modal_open: main.close_modal()
	if not GameManager.today().done:
		pass
	GameManager.end_day()

func _shot_idx(ms: MatchEngine) -> int:
	var opts: Array = ms.cur.dec[1] if ms.cur.has("dec") else []
	for i in opts.size():
		if String(opts[i][1]) == "shot": return i
	return 0

func _buttons() -> Array:
	if not is_instance_valid(main.current) or main.current.get("action_box") == null or not is_instance_valid(main.current.action_box): return []
	return main.current.action_box.find_children("*", "Button", true, false)

func _press(idx: int) -> void:
	var b := _buttons()
	if b.size() > 0: b[mini(idx, b.size() - 1)].pressed.emit()

func _press_text(t: String) -> void:
	for b in _buttons():
		if String(b.text) == t:
			b.pressed.emit()
			return

func _wait_decision(limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.25).timeout
		if main.modal_open: main.close_modal()
		var bs := _buttons()
		if bs.size() >= 3: break
		if bs.size() == 1 and String(bs[0].text) == "CONTINUAR": bs[0].pressed.emit()
	await get_tree().create_timer(0.5).timeout

func _wait_result(limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < limit:
		await get_tree().create_timer(0.2).timeout
		if main.overlay.get_node_or_null("Lance3D") == null and _buttons().any(func(b): return String(b.text) == "CONTINUAR"): break
	await get_tree().create_timer(0.3).timeout

func _check(ok: bool, what: String, extra: String = "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (" + extra + ")" if extra != "" else ""))
