extends "res://scripts/tests/p3d_def_shots.gd"
## v22.7 (Fase 05): estádios, torcida, clima e iluminação nas cenas 3D.
## Parte 1 (galeria): a mesma cena com os quatro portes de estádio (pequeno, médio, grande, final),
## horários (dia, tarde, noite) e climas (sol, nublado, chuva, calor); confere o que muda (torcida,
## telão, chuva, refletores, fogos), que repetir a mesma atmosfera não remonta o estádio, que sem
## atmosfera fica o estádio de sempre e mede os quadros por segundo no pior caso (grande + chuva).
## Parte 2 (partida de verdade): a cena 3D usa o clima, a noite e o horário que o MatchEngine sorteou
## (nada novo é sorteado), mostra o placar compacto e a partida termina sem campo novo no save.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/p3d_atmos_shots.tscn

const OUT5 := "user://shots_fase05"
const A := {"home": ["#c41e3a", "#0b0709"], "away": ["#f5a623", "#111111"], "home_name": "Lobos FC",
	"screen": "LOB 1 x 0 TIG", "score": {"h": "LOB", "a": "TIG", "gh": 1, "ga": 0, "min": "36", "half": "1ºT"}}
var fps_worst := 0.0

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT5)
	var keep := SaveManager.settings.duplicate(true)
	var save_ver := int(SaveManager.SAVE_VERSION)
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.match_choices = true   # v26.4: as capturas tocam nos cartões de opção (modo manual)
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	SaveManager.settings.lance3d_ctrl = "deslizar"
	SaveManager.settings.lance3d_cine = true
	SaveManager.settings.lance3d_play = "sempre"
	await _gallery5()
	await _career5()
	_check(int(SaveManager.SAVE_VERSION) == save_ver, "SAVE_VERSION igual (nada da atmosfera é gravado)")
	SaveManager.settings = keep
	SaveManager.save_settings()
	print("FASE05: %d falha(s), %.1f quadros/s no pior caso (grande + chuva)" % [fails, fps_worst])
	get_tree().quit(0 if fails == 0 else 1)

func _snap(n: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT5, n])
	print("  captura " + n)

func _atm(tier: String, time: String, weather: String) -> Dictionary:
	var a: Dictionary = A.duplicate(true)
	a.tier = tier
	a.time = time
	a.weather = weather
	return a

# ------------------------------------------------------------------ parte 1: galeria

func _gallery5() -> void:
	var lab: Control = (load("res://scenes/labs/pixel3d_defense_lab.tscn") as PackedScene).instantiate()
	lab.seed_value = 11
	add_child(lab)
	await get_tree().create_timer(0.5).timeout
	var w: P3DWorld = lab.world
	# sem atmosfera: o estádio de sempre (médio, noite, sem placar)
	lab.play_match({"base": "bote", "block": "medio", "pos": "Volante", "outcome": "DESARME"})
	await _wait_stage(lab, "C", 6.0)
	_check(String(w.atmos.tier) == "medio" and String(w.atmos.time) == "noite", "sem atmosfera: o estádio de antes (médio, noite)")
	_check(w.env.environment.background_mode == Environment.BG_COLOR, "noite limpa usa o fundo escuro de antes")
	_check(not lab._scoreboard.visible, "sem dados da partida o placar compacto não aparece")
	var n_medio := int(w.crowd_total)
	lab.skip()
	await _wait_stage(lab, "FIM", 6.0)
	var cases := [
		["pequeno", "dia", "sol", "01_estadio_pequeno_dia"],
		["medio", "tarde", "nublado", "02_estadio_medio_tarde_nublado"],
		["grande", "noite", "sol", "03_grande_estadio_noite"],
		["grande", "noite", "chuva", "04_grande_estadio_chuva"],
		["medio", "dia", "calor", "05_estadio_medio_calor"],
		["pequeno", "tarde", "chuva", "06_estadio_pequeno_tarde_chuva"],
		["final", "noite", "sol", "07_estadio_da_final"],
	]
	var counts := {}
	var fills := {}
	for c in cases:
		lab.play_match({"base": "bote", "block": "medio", "pos": "Volante", "outcome": "DESARME", "atmos": _atm(c[0], c[1], c[2]), "caption": "36' · DAR O BOTE"})
		await _wait_stage(lab, "C", 6.0)
		counts[c[0]] = int(w.crowd_total)
		_check(String(w.atmos.tier) == c[0] and String(w.atmos.time) == c[1] and String(w.atmos.weather) == c[2], "%s / %s / %s aplicado" % [c[0], c[1], c[2]])
		_check((w.rain != null and w.rain.visible) == (c[2] == "chuva"), "chuva só quando o motor diz chuva (%s)" % c[2])
		var lit := w.flares.size() > 0 and bool(w.flares[0].get_meta("lit", true))
		_check(lit == (c[1] != "dia"), "refletores acesos de tarde e de noite, apagados de dia (%s)" % c[1])
		_check((w._screen_lbl != null) == (c[0] in ["grande", "final"]), "telão só nos estádios grandes (%s)" % c[0])
		_check(w.fireworks.is_empty() == (c[0] != "final"), "fogos só no estádio da final (%s)" % c[0])
		if c[2] == "sol" or not fills.has(c[1]): fills[c[1]] = [w.fill.light_color, w.fill.light_energy, w.sun.light_color]
		_check(w.fill != null and not w.fill.shadow_enabled and w.fill.light_energy > 0.1 and w.fill.light_energy < w.sun.light_energy, "Fase 6: preenchimento suave, sem sombra e mais fraco que o refletor (%s)" % c[1], "%.2f / %.2f" % [w.fill.light_energy if w.fill else 0.0, w.sun.light_energy])
		_check(w.sun.shadow_enabled == bool(w._prof.get("shadows", true)), "Fase 6: sombra segue o perfil (%s)" % c[0])
		_check(lab._scoreboard.visible and "LOB 1-0 TIG" in String((lab._scoreboard.get_node("Texto") as Label).text), "placar compacto no alto (LOB 1-0 TIG)")
		if c[0] == "final":
			w.launch_fireworks()
			await get_tree().create_timer(0.9).timeout
		if c[2] == "chuva" and c[0] == "grande":
			var f0 := Engine.get_frames_drawn()
			var t0 := Time.get_ticks_msec()
			await get_tree().create_timer(2.0).timeout
			fps_worst = float(Engine.get_frames_drawn() - f0) / maxf(0.001, (Time.get_ticks_msec() - t0) / 1000.0)
		await _snap(c[3])
		lab.skip()
		await _wait_stage(lab, "FIM", 6.0)
	# Fase 6: cor do preenchimento por horário
	var fn: Color = fills.noite[0]
	var fd: Color = fills.dia[0]
	_check(fn.b > fn.r + 0.15, "Fase 6: preenchimento frio à noite", fn.to_html(false))
	_check(fd.b >= fd.r and fd.get_luminance() > fn.get_luminance(), "Fase 6: preenchimento claro de céu durante o dia", fd.to_html(false))
	if fills.has("tarde"):
		var ft: Color = fills.tarde[0]
		var st: Color = fills.tarde[2]
		_check(ft.b > ft.r and st.r > st.b, "Fase 6: à tarde o refletor é quente e o preenchimento é frio", "%s / %s" % [st.to_html(false), ft.to_html(false)])
	var fdir := -w.fill.global_transform.basis.z
	var sdir := -w.sun.global_transform.basis.z
	_check(Vector2(fdir.x, fdir.z).dot(Vector2(sdir.x, sdir.z)) < 0.0, "Fase 6: preenchimento vem do lado oposto ao refletor")
	_check(int(counts.pequeno) < n_medio and n_medio < int(counts.grande), "torcida: pequeno < médio < grande", "%d / %d / %d" % [int(counts.pequeno), n_medio, int(counts.grande)])
	# mesma atmosfera duas vezes: não remonta o estádio (só o placar e o céu, se mudarem)
	var a1 := _atm("grande", "noite", "sol")
	lab.play_match({"base": "bote", "outcome": "DESARME", "atmos": a1})
	await _wait_stage(lab, "C", 6.0)
	var st1: Node = w._stad
	a1.screen = "LOB 2 x 0 TIG"
	lab.play_match({"base": "bote", "outcome": "DESARME", "atmos": a1})
	await _wait_stage(lab, "C", 6.0)
	_check(w._stad == st1 and is_instance_valid(st1), "a mesma atmosfera não remonta o estádio")
	_check(w._screen_lbl != null and w._screen_lbl.text == "LOB 2 x 0 TIG", "o telão mostra o placar novo")
	# Visual Upgrade 2.0, Fase 5: refletores com lâmpadas separadas, escadas sem torcida, mureta na cor do clube
	var refl := w._stad.get_node("Refletores") as MeshInstance3D
	var cells := (refl.mesh as ArrayMesh).surface_get_array_len(0) / 36
	_check(cells >= 2 * w.flares.size() * 3 and cells > 60, "Fase 5: refletores com lâmpadas separadas (não um painel liso)", "%d lâmpadas" % cells)
	var mm: MultiMesh = w.crowd.multimesh
	var in_aisle := 0
	for i in mm.instance_count:
		var p := mm.get_instance_transform(i).origin
		if p.z < -6.0 and absf(p.x) < 38.0:
			var k := roundf(p.x / P3DWorld.AISLE)
			if absf(k) >= 1.0 and absf(p.x - k * P3DWorld.AISLE) < 0.6: in_aisle += 1
	_check(in_aisle == 0 and mm.instance_count > 0, "Fase 5: escadas de acesso sem torcedor em cima", "%d em escadas" % in_aisle)
	var h0: Array = w.atmos.home as Array
	_check(h0.size() > 0 and w._accent().is_equal_approx(P3DWorld._col(h0[0], Color.BLACK)), "Fase 5: mureta com a cor do clube da casa", w._accent().to_html(false))
	# perfil econômico: menos torcedores e menos chuva
	lab.play_match({"base": "bote", "outcome": "DESARME", "atmos": _atm("grande", "noite", "chuva"), "quality": "economico"})
	await _wait_stage(lab, "C", 6.0)
	_check(w.crowd.multimesh.visible_instance_count <= int(380 * 1.6) and w.rain.amount <= 320, "perfil ECONÔMICO: torcida e chuva reduzidas", "%d / %d" % [w.crowd.multimesh.visible_instance_count, w.rain.amount])
	_check(not w.sun.shadow_enabled and w.fill.visible and not w.fill.shadow_enabled, "Fase 6: perfil ECONÔMICO sem sombra (o preenchimento continua)")
	var sh_ok := true
	for path in ["res://scripts/live/live_field.gd", "res://scripts/labs/pixel3d_goal_lab.gd", "res://scripts/labs/pixel3d_play_lab.gd", "res://scripts/labs/pixel3d_stadium_lab.gd"]:
		var profs: Dictionary = (load(path) as GDScript).get_script_constant_map().get("PROFILES", {})
		for pn in profs:
			if bool(profs[pn].shadows) != (pn != "ECONOMICO"): sh_ok = false
	_check(sh_ok, "Fase 6: sombra ligada só nos perfis médio/alto em todos os campos 3D")
	lab.skip()
	await _wait_stage(lab, "FIM", 6.0)
	# torcida reage ao lance (a cena pede; o estádio só mostra)
	w.set_excite(1.0)
	await get_tree().create_timer(0.8).timeout
	_check(float(w.crowd_mat.get_shader_parameter("excite")) > 0.8 and float(w.flag_mat.get_shader_parameter("excite")) > 0.8, "torcida e bandeiras vibram juntas")
	lab.queue_free()
	await get_tree().process_frame
	# finalização (cena do chute) com o estádio da final
	var gl: Control = (load("res://scenes/labs/pixel3d_goal_lab.tscn") as PackedScene).instantiate()
	gl.seed_value = 5
	add_child(gl)
	await get_tree().create_timer(0.5).timeout
	gl.play_match({"outcome": "GOL", "kind": "shot", "atmos": _atm("final", "noite", "sol"), "caption": "88' · FINALIZAR", "cine": false})
	var tg := Time.get_ticks_msec()
	while String(gl.result) == "" and Time.get_ticks_msec() - tg < 12000: await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	_check(String(gl.world.atmos.tier) == "final" and gl._scoreboard.visible, "a finalização também usa o estádio e o placar da partida")
	await _snap("08_final_gol_fogos")
	gl.queue_free()
	await get_tree().process_frame

# ------------------------------------------------------------------ parte 2: partida de verdade

func _career5() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var tw_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - tw_menu < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 2270})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	GameManager.do_action("discurso_time"); GameManager.end_day()
	while GameManager.today().t != "PARTIDA": GameManager.auto_day()
	GameManager.s.en = 100; GameManager.s.coach = 60.0
	GameManager.s.pos = "Volante"
	var keys0: Array = GameManager.s.keys()
	main.go("match")
	await get_tree().create_timer(0.5).timeout
	GameManager.start_match()
	ms = GameManager.match_session
	ms.ev = ms.ev.filter(func(e): return not e.has("goal") and not e.get("opp_red", false))
	for e in ms.ev:
		if e.has("dec") and not e.get("ht", false):
			e.dec = DEF_DEC
			e.erase("sp")
			e.erase("last")
	var s: Dictionary = GameManager.s
	var a0 := P3DAtmosphere.of(ms, s)
	_check(String(a0.weather) == ms.weather, "clima da cena = clima do MatchEngine (%s)" % ms.weather)
	_check(String(a0.time) == P3DAtmosphere.time_of(ms.kick, ms.night), "horário da cena = horário do jogo (%s, %s)" % [ms.kick, a0.time])
	_check(String(a0.tier) == ("pequeno" if String(s.stage) != "pro" else String(a0.tier)), "base (%s) joga em estádio pequeno" % String(s.stage), String(a0.tier))
	main.go("match")
	await _wait_decision(40.0)
	if main.modal_open: main.close_modal()
	var lab: Control = await _open("def")
	_check(lab != null, "o lance de defesa abre a cena 3D")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		var w: P3DWorld = lab.world
		_check(String(w.atmos.weather) == ms.weather and String(w.atmos.time) == String(a0.time) and String(w.atmos.tier) == String(a0.tier), "a cena da partida está no estádio, horário e clima do jogo", "%s / %s / %s" % [w.atmos.tier, w.atmos.time, w.atmos.weather])
		_check((w.rain != null and w.rain.visible) == (ms.weather == "chuva"), "chuva na cena só se o jogo é de chuva")
		var us := P3DAtmosphere.abbr(String(s.club))
		_check(lab._scoreboard.visible and us in String((lab._scoreboard.get_node("Texto") as Label).text), "placar compacto com a sigla do clube (%s)" % us, String((lab._scoreboard.get_node("Texto") as Label).text))
		await _snap("20_partida_atmosfera_" + String(w.atmos.tier) + "_" + String(w.atmos.weather))
		lab.skip()
		await _after(lab)
	# o mesmo jogo com chuva (o motor decide o clima; aqui o teste troca para ver a cena reagir)
	var w0 := ms.weather
	ms.weather = "chuva"
	_refill(2)
	lab = await _open("def")
	if lab:
		await _wait_stage(lab, "C", 8.0)
		_check(lab.world.rain != null and lab.world.rain.visible, "jogo de chuva: chove na cena 3D")
		await _snap("21_partida_chuva")
		lab.skip()
		await _after(lab)
	ms.weather = w0
	if GameManager.match_session != null:
		GameManager.match_session.simulate_rest()
		main.current._finish()
	await get_tree().create_timer(1.0).timeout
	_check(GameManager.today().done, "fim de jogo registrado na carreira", String(GameManager.today().get("res", "")))
	var added: Array = []
	for k in GameManager.s.keys():
		if not k in keys0: added.append(k)
	_check(not added.any(func(k): return String(k) in ["atmos", "weather3d", "stadium", "estadio", "clima"]), "nenhum campo novo de atmosfera no save", str(added))
	var tv := Time.get_ticks_msec()
	while main.overlay.get_child_count() > 0 and Time.get_ticks_msec() - tv < 10000: await get_tree().process_frame
	for c in main.overlay.get_children(): c.queue_free()
	if main.modal_open: main.close_modal()
