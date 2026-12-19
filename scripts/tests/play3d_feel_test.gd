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
