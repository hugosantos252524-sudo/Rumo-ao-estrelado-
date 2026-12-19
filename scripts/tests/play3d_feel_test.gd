extends Node
## v26.2: sensação do lance 3D de construção (pixel3d_play_lab), com gol forçado no laboratório
## (sem MatchEngine: aqui só a cena, que nunca decide nada).
## Confere: a bola rola (o modelo gira) no passe/drible; o goleiro se arma antes do chute;
## a câmera treme no chute/gol e NÃO treme com movimento reduzido; depois do gol a bola cai no
## fundo da rede e fica no chão (antes ficava parada no ar na linha do gol).
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 res://scenes/tests/play3d_feel_test.tscn

const OUT := "user://shots_v262"
var fails := 0
var checks := 0

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	var t0 := Time.get_ticks_msec()
	var r1 := await _run_goal(false, true)
	ok(r1.spun, "drible: a bola gira enquanto rola", "%.2f rad" % r1.spin)
	ok(r1.preparo, "o goleiro se arma (preparo) antes do chute")
	ok(r1.shake_max > 0.2, "a câmera treme no chute e mais forte no gol", "%.2f" % r1.shake_max)
	ok(r1.end_z < -1.0, "depois do gol a bola vai para o fundo da rede", "z %.2f" % r1.end_z)
	ok(absf(r1.end_y - P3DBall.R) < 0.05, "e termina no chão (não fica parada no ar)", "y %.2f" % r1.end_y)
	ok(r1.result == "GOL", "o resultado continua o que foi pedido (a cena não decide)", r1.result)
	ok(r1.shake_reuse == 0.0, "lance seguinte na mesma cena começa sem tremor", "%.2f" % r1.shake_reuse)
	var r2 := await _run_goal(true, false)
	ok(r2.shake_max == 0.0, "movimento reduzido: a câmera não treme", "%.2f" % r2.shake_max)
	ok(r2.result == "GOL", "movimento reduzido: o lance termina igual", r2.result)
	# v26.3: o lance de DEFESA com o mesmo peso (a cena de defesa reaproveita a de construção)
	var d1 := await _run_def("GOL_SOFRIDO", true)
	ok(d1.spun_carry, "defesa: a bola gira no pé do atacante enquanto ele conduz", "%.2f rad" % d1.spin_carry)
	ok(d1.shake_max > 0.2, "defesa: a câmera treme no gol sofrido", "%.2f" % d1.shake_max)
	ok(d1.shake_end < 0.01, "defesa: o tremor passa (a câmera volta ao lugar)", "%.3f" % d1.shake_end)
	ok(d1.end_z < -1.0 and absf(d1.end_y - P3DBall.R) < 0.05, "defesa: no gol sofrido a bola cai no fundo da rede", "z %.2f y %.2f" % [d1.end_z, d1.end_y])
	ok(d1.result == "GOL_SOFRIDO", "defesa: o resultado é o que o motor decidiu", d1.result)
	var d2 := await _run_def("DISPUTA", false)
	ok(d2.shake_max >= 0.1, "defesa: a trombada na disputa sacode a câmera", "%.2f" % d2.shake_max)
	ok(d2.result == "DISPUTA", "defesa: disputa termina como o motor decidiu", d2.result)
	ok(await _turn_in_place_spin() < 0.05, "conduzindo: virar no lugar não faz a bola girar")
	ok(await _stale_bump() == 0.0, "lance trocado no meio: o lance antigo não sacode a câmera do novo")
	print("SENSACAO 3D: %d verificações, %d falha(s) em %.1fs" % [checks, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fails > 0 else 0)

## Roda um lance de drible com gol forçado e mede o que a cena mostrou.
func _run_goal(reduced: bool, shot: bool) -> Dictionary:
	var pl: Control = (load("res://scenes/labs/pixel3d_play_lab.tscn") as PackedScene).instantiate()
	add_child(pl)
	await get_tree().create_timer(0.4).timeout
	pl.seed_value = 7
	# o "motor" de teste responde gol de drible; a cena só mostra o que ele decidiu
	var res_fn := func(_it: Dictionary) -> Dictionary: return {"play": {"kind": "dribble"}, "fx": "gol", "ok": true}
	pl.play_match({"kind": "dribble", "resolve": res_fn, "cine": false, "quality": "economico"})
	pl.reduced = reduced
	var b0: Basis = pl.ball.mesh.basis
	var out := {"spun": false, "spin": 0.0, "preparo": false, "shake_max": 0.0, "end_z": 0.0, "end_y": 0.0, "result": ""}
	var shot_taken := false
	var t := Time.get_ticks_msec()
	while pl.stage != "E" and pl.stage != "FIM" and Time.get_ticks_msec() - t < 20000:
		if pl.stage == "C" and not pl.resolved and Time.get_ticks_msec() - t > 300:
			pl.press_action(String(pl.types[0]))
		var sh: float = float(pl.get("shake")) if pl.get("shake") != null else 0.0
		out.shake_max = maxf(out.shake_max, sh)
		var kap: AnimationPlayer = pl.keeper.ap
		if kap and kap.current_animation == "preparo": out.preparo = true
		var ang: float = (pl.ball.mesh.basis.get_rotation_quaternion() * b0.get_rotation_quaternion().inverse()).get_angle()
		out.spin = maxf(out.spin, ang)
		if shot and not shot_taken and Time.get_ticks_msec() - t > 1500:
			shot_taken = true
			await _snap("v26.2_lance3d_meio")
		await get_tree().process_frame
	# o quique da bola dentro da rede dura ~0,6 s depois do gol
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 1000:
		out.shake_max = maxf(out.shake_max, float(pl.get("shake")) if pl.get("shake") != null else 0.0)
		await get_tree().process_frame
	if shot: await _snap("v26.2_lance3d_rede")
	out.spun = out.spin > 0.5
	out.end_z = pl.ball.position.z
	out.end_y = pl.ball.position.y
	out.result = String(pl.result)
	# a cena é reaproveitada no lance seguinte; escondida, ela para de processar: sobra de tremor não passa adiante
	pl.set("shake", 0.3)
	pl.play_match({"kind": "dribble", "resolve": res_fn, "cine": false, "quality": "economico"})
	out.shake_reuse = float(pl.get("shake")) if pl.get("shake") != null else 0.0
	pl.queue_free()
	await get_tree().create_timer(0.3).timeout
	return out

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

## v26.3: lance de defesa com o resultado respondido por um "motor" de teste.
func _run_def(outcome: String, shot: bool) -> Dictionary:
	var dl: Control = (load("res://scenes/labs/pixel3d_defense_lab.tscn") as PackedScene).instantiate()
	add_child(dl)
	await get_tree().create_timer(0.4).timeout
	dl.seed_value = 11
	var res_fn := func(_it: Dictionary) -> Dictionary: return {"defense": {"outcome": outcome}}
	dl.play_match({"base": "bote", "resolve": res_fn, "cine": false, "quality": "economico"})
	dl.reduced = false   # o teste não depende do "reduzir movimento" salvo na máquina
	var b0: Basis = dl.ball.mesh.basis
	var out := {"spun_carry": false, "spin_carry": 0.0, "shake_max": 0.0, "shake_end": 0.0, "end_z": 0.0, "end_y": 0.0, "result": ""}
	var t := Time.get_ticks_msec()
	while dl.stage != "E" and dl.stage != "FIM" and Time.get_ticks_msec() - t < 20000:
		if dl.stage in ["A", "C"]:
			var ang: float = (dl.ball.mesh.basis.get_rotation_quaternion() * b0.get_rotation_quaternion().inverse()).get_angle()
			out.spin_carry = maxf(out.spin_carry, ang)
		if dl.stage == "C" and not dl.resolved and Time.get_ticks_msec() - t > 900:
			dl.press_action(String(dl.types[0]))
		out.shake_max = maxf(out.shake_max, float(dl.get("shake")) if dl.get("shake") != null else 0.0)
		await get_tree().process_frame
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 1200:
		out.shake_max = maxf(out.shake_max, float(dl.get("shake")) if dl.get("shake") != null else 0.0)
		await get_tree().process_frame
	out.shake_end = float(dl.get("shake")) if dl.get("shake") != null else 0.0
	if shot: await _snap("v26.3_defesa_gol_sofrido")
	out.spun_carry = out.spin_carry > 0.5
	out.end_z = dl.ball.position.z
	out.end_y = dl.ball.position.y
	out.result = String(dl.result)
	dl.queue_free()
	await get_tree().create_timer(0.3).timeout
	return out

## v26.3: o herói só gira o corpo (sem andar) com a bola no pé: ângulo que a bola girou.
func _turn_in_place_spin() -> float:
	var pl: Control = (load("res://scenes/labs/pixel3d_play_lab.tscn") as PackedScene).instantiate()
	add_child(pl)
	await get_tree().create_timer(0.4).timeout
	var res_fn := func(_it: Dictionary) -> Dictionary: return {"play": {"kind": "dribble"}, "fx": "gol", "ok": true}
	pl.play_match({"kind": "dribble", "resolve": res_fn, "cine": false, "quality": "economico"})
	pl._ai_on = false
	pl._carrier = pl.hero
	for _i in 3: await get_tree().process_frame
	var b0: Basis = pl.ball.mesh.basis
	for i in 8:
		pl._face(pl.hero, pl.hero.position + Vector3(sin(i * 0.8), 0, cos(i * 0.8)) * 3.0)
		await get_tree().process_frame
	var ang: float = (pl.ball.mesh.basis.get_rotation_quaternion() * b0.get_rotation_quaternion().inverse()).get_angle()
	print("    giro no lugar: %.3f rad" % ang)
	pl.queue_free()
	await get_tree().create_timer(0.3).timeout
	return ang

## v26.3: a cena de defesa é trocada de lance no meio do gol sofrido; mede o tremor do lance novo.
func _stale_bump() -> float:
	var dl: Control = (load("res://scenes/labs/pixel3d_defense_lab.tscn") as PackedScene).instantiate()
	add_child(dl)
	await get_tree().create_timer(0.4).timeout
	var gol := func(_it: Dictionary) -> Dictionary: return {"defense": {"outcome": "GOL_SOFRIDO"}}
	dl.play_match({"base": "bote", "resolve": gol, "cine": false, "quality": "economico"})
	dl.reduced = false
	var t := Time.get_ticks_msec()
	while not dl.resolved and Time.get_ticks_msec() - t < 8000:
		if dl.stage == "C": dl.press_action(String(dl.types[0]))
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout   # o atacante está passando pelo herói (dentro de um _wait)
	var nunca := func(_it: Dictionary) -> Dictionary: return {}
	dl.play_match({"base": "bote", "resolve": nunca, "cine": false, "quality": "economico"})
	dl.reduced = false
	var mx := 0.0
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 2500:
		mx = maxf(mx, float(dl.get("shake")))
		await get_tree().process_frame
	print("    tremor herdado: %.3f" % mx)
	dl.queue_free()
	await get_tree().create_timer(0.3).timeout
	return mx
