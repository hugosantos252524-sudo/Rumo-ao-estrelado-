extends Control
## Visual Upgrade 2.0, Fase 9 (v23.9): câmera atrás da rede e faixa do autor do gol.
## Abre só a cena do lance (sem carreira, sem save). O resultado é imposto como no replay da partida
## (opts.outcome, decidido pelo MatchEngine); o placar vem de uma função, como na partida.
var ok := 0
var fail := 0
var lab: Control
var calls := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t0 := Time.get_ticks_msec()
	print("== CÂMERA E FAIXA DO GOL (Fase 9) ==")
	var safety := get_tree().create_timer(170.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		get_tree().quit(2))
	lab = (load(Lance3D.SCENE) as PackedScene).instantiate()
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.seed_value = 7
	add_child(lab)
	await get_tree().process_frame
	await get_tree().process_frame
	var score := func() -> Array:
		calls += 1
		return ["Casa FC", 2, 1, "Fora EC"]
	# 1) gol na partida: lateral do gol -> atrás da rede; faixa com nome, minuto e placar do motor
	await _play({"outcome": "GOL", "scorer": "Teste", "minute": "23", "score_fn": score, "cine": true})
	await _to_stage("E", 12.0)
	var log1: Array = lab.shot_log.duplicate()
	_check(lab.result == "GOL", "o lance termina em gol (imposto pelo motor)", lab.result)
	# a câmera atrás da rede: atrás da linha do gol e com o ponto do gol no quadro
	await _until_shot("net_back", 3.0)
	await get_tree().create_timer(0.35).timeout
	_check(lab._shot_name == "net_back", "câmera passa para trás da rede durante o gol", lab._shot_name)
	var cz: float = lab.cam.global_position.z
	_check(cz < -P3DBall.NET_DEPTH_BOTTOM, "câmera fica atrás do fundo da rede", "%.2f" % cz)
	_check(lab.cam.is_position_in_frustum(lab._goal_at), "o ponto onde a bola entrou aparece no quadro")
	var out := OS.get_environment("CINE_OUT")
	if out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/rede_atras.png")
	await _to_stage("F", 6.0)
	var log2: Array = lab.shot_log.duplicate()
	var gi := log2.find("goal_side")
	var ni := log2.find("net_back")
	_check(gi >= 0 and ni > gi, "câmera: lateral do gol e depois atrás da rede", str(log2))
	_check(not ("net_back" in log1), "atrás da rede só depois do gol")
	_check(lab.strip_text == "GOL DE TESTE · 23'\nCASA FC 2 x 1 FORA EC", "faixa com autor, minuto e placar lido do motor", lab.strip_text.replace("\n", " | "))
	_check(lab._strip.visible, "faixa aparece no gol")
	_check(calls >= 1, "o placar vem da função do motor (a cena não soma gol)", str(calls))
	var r := lab.get_viewport_rect().size
	var sr: Rect2 = lab._strip.get_global_rect()
	_check(sr.position.y > r.y * 0.55 and sr.end.y < r.y * 0.85 and sr.size.x <= r.x, "faixa dentro da tela, abaixo do gol e longe dos botões", str(sr))
	await _to_stage("FIM", 10.0)
	_check(lab.stage == "FIM" and lab.result == "GOL", "o lance termina normalmente")
	# 2) defesa: sem faixa e sem câmera atrás da rede
	await _play({"outcome": "DEFESA", "scorer": "Teste", "minute": "40", "score_fn": score, "cine": true})
	await _to_stage("FIM", 16.0)
	_check(lab.result == "DEFESA", "defesa imposta pelo motor", lab.result)
	_check(not lab._strip.visible and lab.strip_text == "", "sem faixa quando não é gol")
	_check(not lab.shot_log.has("net_back"), "sem câmera atrás da rede quando não é gol")
	# 3) passe para gol: a faixa diz que foi assistência
	await _play({"outcome": "GOL", "scorer": "Teste", "minute": "70", "assist": true, "score_fn": score, "cine": true})
	await _to_stage("F", 14.0)
	_check(lab.strip_text.begins_with("GOL! PASSE DE TESTE · 70'"), "assistência aparece na faixa", lab.strip_text.replace("\n", " | "))
	await _to_stage("FIM", 10.0)
	# 4) cena reaproveitada sem dados de placar (laboratório): sem faixa
	await _play({"outcome": "GOL", "cine": true})
	await _to_stage("F", 14.0)
	_check(not lab._strip.visible, "sem nome do jogador, sem faixa (cena reaproveitada zera os dados)")
	await _to_stage("FIM", 10.0)
	# 5) movimento reduzido: sem corte para trás da rede
	lab.set_reduced(true)
	await _play({"outcome": "GOL", "scorer": "Teste", "minute": "88", "score_fn": score, "cine": true})
	await _to_stage("FIM", 14.0)
	_check(lab.result == "GOL" and not lab.shot_log.has("net_back"), "movimento reduzido: sem o corte de câmera", str(lab.shot_log))
	_check(lab.strip_text.begins_with("GOL DE TESTE · 88'"), "movimento reduzido: a faixa continua")
	lab.set_reduced(false)
	var src := FileAccess.get_file_as_string("res://scripts/labs/pixel3d_goal_lab.gd")
	_check(not ("sc[0] +=" in src) and not ("sc[1] +=" in src), "a cena do gol não altera o placar")
	print("CÂMERA E FAIXA DO GOL: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)

func _play(opts: Dictionary) -> void:
	lab.play_match(opts)
	await _to_stage("C", 12.0)
	var p0: Vector2 = lab.screen_of(lab.ball.position) + Vector2(0, 30)
	var p1: Vector2 = lab.screen_of(Vector3(2.4, 1.3, 0.0))
	var pts := PackedVector2Array()
	for i in 7: pts.append(p0.lerp(p1, i / 6.0))
	var s: Dictionary = lab.swipe(pts, 0.24)
	if not bool(s.get("valid", false)): print("  swipe inválido: ", s.get("reason", ""))

func _to_stage(st: String, limit: float) -> void:
	var t := 0.0
	while lab.stage != st and t < limit:
		if st != "FIM" and lab.stage == "FIM": return
		await get_tree().process_frame
		t += get_process_delta_time()

func _until_shot(n: String, limit: float) -> void:
	var t := 0.0
	while lab._shot_name != n and t < limit:
		await get_tree().process_frame
		t += get_process_delta_time()
