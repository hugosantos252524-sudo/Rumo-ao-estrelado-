extends Control
## v25.4: cabeceio em 3D. O companheiro cruza da ponta, o herói corre, salta e cabeceia na hora em que a
## bola chega. O gesto escolhe o canto; o MatchEngine continua decidindo o resultado (a cena só mostra).
## Abre só a cena do lance (sem carreira, sem save).
var ok := 0
var fail := 0
var lab: Control
var max_y := 0.0
var min_absx := 99.0
var anim_at_hit := ""
var head_y := 0.0
var launched_from_y := 0.0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t0 := Time.get_ticks_msec()
	print("== CABECEIO 3D (v25.4) ==")
	var safety := get_tree().create_timer(150.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		get_tree().quit(2))
	lab = (load(Lance3D.SCENE) as PackedScene).instantiate()
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.seed_value = 11
	add_child(lab)
	await get_tree().process_frame
	await get_tree().process_frame
	# 1) cabeceio com gol imposto: cruzamento da ponta, salto e cabeçada no canto mirado
	lab.play_match({"outcome": "GOL", "types": ["cabeceio"], "type": "cabeceio", "cine": false, "caption": "70' · CABECEAR"})
	_check(lab.header, "tipo cabeceio abre a cena de cabeçada")
	_check(absf(lab.ball.position.x) > 15.0 and lab.ball.position.y < 0.5, "antes do gesto a bola está na ponta, com quem vai cruzar", str(lab.ball.position))
	_check(lab.ball_spot.z > 6.0 and lab.ball_spot.z < 10.0 and absf(lab.ball_spot.x) < 2.5, "o herói cabeceia de dentro da área", str(lab.ball_spot))
	await _to_stage("C", 12.0)
	_check(lab.stage == "C", "chega na etapa do gesto", lab.stage)
	_check("CABECEAR" in String(lab._hint.text), "a dica fala em cabecear", String(lab._hint.text))
	await _swipe(Vector3(2.4, 1.6, 0.0))
	await _follow(10.0)
	_check(lab.result == "GOL", "o lance termina como o motor decidiu (gol)", lab.result)
	_check(max_y > 3.0, "o cruzamento sobe em curva antes de chegar à cabeça", "%.2f m" % max_y)
	_check(min_absx < 3.0, "a bola sai da ponta e chega até a área", "%.2f" % min_absx)
	_check(anim_at_hit == "cabeceio", "o herói está no salto de cabeceio quando a bola chega", anim_at_hit)
	_check(head_y > 1.75 and head_y < 2.9, "a cabeçada sai da altura da testa no salto", "%.2f m" % head_y)
	_check(absf(launched_from_y - head_y) < 0.6, "a bola parte da cabeça (não do chão)", "%.2f / %.2f" % [launched_from_y, head_y])
	_check(float(lab.shot.target.x) > 0.0, "a bola vai para o lado que o jogador mirou", "%.2f" % float(lab.shot.target.x))
	await _to_stage("FIM", 10.0)
	# 2) defesa imposta: o goleiro pega a cabeçada
	lab.play_match({"outcome": "DEFESA", "types": ["cabeceio"], "type": "cabeceio", "cine": false})
	await _to_stage("C", 12.0)
	await _swipe(Vector3(-1.0, 1.0, 0.0))
	await _follow(10.0)
	_check(lab.result == "DEFESA", "defesa imposta: o goleiro fica com a cabeçada", lab.result)
	await _to_stage("FIM", 10.0)
	# 3) com o motor: a cena manda uma intenção uma vez e mostra o que voltou
	var calls := [0]
	var got := [{}]
	var res_fn := func(it: Dictionary) -> Dictionary:
		calls[0] += 1
		got[0] = it
		return {"fx": "chute", "t": "A cabeçada sai por cima do gol.", "saved": false}
	lab.play_match({"resolve": res_fn, "types": ["cabeceio"], "type": "cabeceio", "cine": false})
	await _to_stage("C", 12.0)
	await _swipe(Vector3(1.5, 2.0, 0.0))
	await _follow(10.0)
	_check(calls[0] == 1, "o motor resolve a cabeçada uma vez só", str(calls[0]))
	_check(String((got[0] as Dictionary).get("type", "")) == "cabeceio", "a intenção enviada é de cabeceio", str(got[0]))
	_check(lab.result == "ERRO", "resultado do motor (para fora) vira ERRO na cena", lab.result)
	await _to_stage("FIM", 10.0)
	# 4) PULAR antes do gesto: a mesma simulação roda de uma vez e termina
	lab.play_match({"outcome": "GOL", "types": ["cabeceio"], "type": "cabeceio", "cine": false})
	await _to_stage("C", 12.0)
	lab.skip()
	await _to_stage("FIM", 6.0)
	_check(lab.stage == "FIM" and lab.result == "GOL", "pular a cabeçada termina o lance com o resultado decidido", "%s %s" % [lab.stage, lab.result])
	# 5) chute normal segue igual (nada de cruzamento)
	lab.play_match({"outcome": "GOL", "types": ["colocado"], "type": "colocado", "cine": false})
	_check(not lab.header and is_equal_approx(lab.ball.position.y, P3DBall.R) and absf(lab.ball.position.x) < 5.0, "chute comum continua com a bola parada na frente do herói", str(lab.ball.position))
	lab.skip()
	await _to_stage("FIM", 8.0)
	print("CABECEIO 3D: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)

var shots := 0

func _swipe(to: Vector3) -> void:
	shots += 1
	if OS.get_environment("HEAD_OUT") != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("HEAD_OUT") + "/cabeceio_gesto_%d.png" % shots)
	max_y = 0.0
	min_absx = 99.0
	anim_at_hit = ""
	head_y = 0.0
	launched_from_y = 0.0
	for _k in 10: await get_tree().process_frame
	var p0: Vector2 = lab.screen_of(lab.ball_spot) + Vector2(0, 30)
	var p1: Vector2 = lab.screen_of(to)
	var pts := PackedVector2Array()
	for i in 7: pts.append(p0.lerp(p1, i / 6.0))
	var s: Dictionary = lab.swipe(pts, 0.24)
	if not bool(s.get("valid", false)): print("  swipe inválido: ", s.get("reason", ""))

## Acompanha o cruzamento e a cabeçada quadro a quadro.
func _follow(limit: float) -> void:
	var t := 0.0
	var was_launched := false
	var out := OS.get_environment("HEAD_OUT")
	var shot_cross := false
	var shot_hit := false
	while lab.result == "" and t < limit:
		if out != "" and not shot_cross and lab._phase == "cross" and lab._cross_t > 0.55:
			shot_cross = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/cabeceio_cruzamento_%d.png" % shots)
		if out != "" and not shot_hit and lab._phase == "head_after" and lab._kick_t > 0.05:
			shot_hit = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/cabeceio_cabecada_%d.png" % shots)
		if lab._phase == "cross":
			max_y = maxf(max_y, lab.ball.position.y)
			min_absx = minf(min_absx, absf(lab.ball.position.x))
		if lab._launched and not was_launched:
			was_launched = true
			anim_at_hit = lab.shooter.current()
			head_y = lab.head_hit.y
			launched_from_y = lab.ball.position.y
		await get_tree().process_frame
		t += get_process_delta_time()

func _to_stage(st: String, limit: float) -> void:
	var t := 0.0
	while lab.stage != st and t < limit:
		if st != "FIM" and lab.stage == "FIM": return
		await get_tree().process_frame
		t += get_process_delta_time()
