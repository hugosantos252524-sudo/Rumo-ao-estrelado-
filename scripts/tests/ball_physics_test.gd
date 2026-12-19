extends Node
## v26.8: física da bola no 3D.
## Confere: (1) a bola perde velocidade horizontal ao quicar na grama (antes quicava sem perder nada,
## parecia bola de borracha num piso liso); (2) no passe longo (por cima) a bola toca o chão e dá
## um pulinho antes do domínio do companheiro (antes descia em arco e grudava no pé do companheiro).
## A cena nunca decide o lance: aqui o resultado é forçado no laboratório (PASSE).
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 res://scenes/tests/ball_physics_test.tscn

var fails := 0
var checks := 0

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	OS.low_processor_usage_mode = false
	var t0 := Time.get_ticks_msec()
	_bounce_checks()
	await _lofted_pass_checks()
	print("FISICA DA BOLA: %d verificações, %d falha(s) em %.1fs" % [checks, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fails > 0 else 0)

## Quique simulado com o passo fixo da cena (1/120 s).
func _bounce_checks() -> void:
	var b := P3DBall.new()
	add_child(b)
	b.place(Vector3(0, 1.2, 14.0))
	b.kick(Vector3(1.0, -2.0, -9.0), 0.0)
	var dt := 1.0 / 120.0
	var before := 0.0
	var after := 0.0
	var grounds := [0]   # lambda captura por valor: contador em array
	b.event.connect(func(k: String, _at: Vector3) -> void: if k == "ground": grounds[0] += 1)
	for i in 600:
		var hv0 := Vector2(b.vel.x, b.vel.z).length()
		var vy0 := b.vel.y
		b.step(dt)
		if vy0 < -1.2 and b.vel.y > 0.0 and before == 0.0:
			before = hv0
			after = Vector2(b.vel.x, b.vel.z).length()
		if not b.flying: break
	ok(int(grounds[0]) == 1, "a bola avisa o primeiro toque no chão", str(grounds[0]))
	ok(before > 0.0 and after < before * 0.9, "no quique a bola perde velocidade horizontal (grama)", "%.2f -> %.2f m/s" % [before, after])
	ok(after > before * 0.6, "mas não para seco (continua rolando)", "%.2f -> %.2f m/s" % [before, after])
	ok(not b.flying, "a bola termina parada no chão", "y %.2f" % b.position.y)
	b.queue_free()

func _lofted_pass_checks() -> void:
	var pl: Control = (load("res://scenes/labs/pixel3d_play_lab.tscn") as PackedScene).instantiate()
	add_child(pl)
	await get_tree().create_timer(0.4).timeout
	pl.seed_value = 3
	# o "motor" de teste responde passe longo certo; a cena só mostra o que ele decidiu
	var res_fn := func(_it: Dictionary) -> Dictionary: return {"play": {"kind": "pass", "type": "longo"}, "ok": true}
	pl.play_match({"kind": "pass", "types": ["longo"], "type": "longo", "resolve": res_fn, "cine": false, "quality": "economico"})
	var ys: Array = []
	var top := 0.0
	var guard := Time.get_ticks_msec()
	while pl.stage != "FIM" and pl.stage != "E" and Time.get_ticks_msec() - guard < 15000:
		if pl.stage == "C" and not pl.resolved: pl.press_action("longo")
		if pl.stage == "D":
			var y: float = pl.ball.position.y
			ys.append(y)
			top = maxf(top, y)
		await get_tree().process_frame
	ys.append(pl.ball.position.y)   # a última posição (o quadro em que a jogada termina)
	# a cena registra o toque na grama (não depende de um quadro cair na hora exata)
	ok(top > 1.0, "passe longo vai por cima", "altura %.2f m" % top)
	ok(int(pl.lob_landings) == 1, "o passe longo toca o chão uma vez antes do domínio", str(pl.lob_landings))
	# a curva de altura da cena: no chão em LOB_LAND, pulinho menor depois, no chão no fim
	var lab_s: Script = pl.get_script()
	var hh := 3.0
	var land: float = pl.LOB_LAND
	var at_land: float = lab_s.call("_lob_height", land, hh)
	var hop: float = lab_s.call("_lob_height", (land + 1.0) * 0.5, hh)
	var at_end: float = lab_s.call("_lob_height", 1.0, hh)
	var peak: float = lab_s.call("_lob_height", land * 0.5, hh)
	ok(absf(at_land) < 0.001 and absf(at_end) < 0.001, "a bola está na grama no toque e no fim", "%.3f / %.3f" % [at_land, at_end])
	ok(hop > 0.1 and hop < peak * 0.4, "e dá um pulinho menor antes de chegar ao companheiro", "pulinho %.2f m de %.2f m" % [hop, peak])
	ok(ys.size() > 0 and absf(float(ys[ys.size() - 1]) - P3DBall.R) < 0.05, "a bola termina no chão, no pé do companheiro")
	ok(pl.forced == "PASSE", "o resultado continua o que foi pedido (a cena não decide)", str(pl.result))
	pl.queue_free()
