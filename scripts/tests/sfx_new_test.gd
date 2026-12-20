extends Node
## v27.3: sons novos (autorais, sintetizados em tools/sfx_v273.py) ligados aos momentos certos.
## Confere: (1) os cinco sons existem no AudioManager e têm a duração esperada;
## (2) o cartão levantado pelo árbitro (FX.card) estala; (3) no lance 3D de construção a bola que
## chega no companheiro faz o toque de passe e o passe por cima quica na grama; (4) no lance de gol a
## trave soa como metal e a bola quicando na grama faz o baque; (5) o apito final é o de três toques.
## Só som: o MatchEngine continua decidindo tudo.
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 res://scenes/tests/sfx_new_test.tscn

const NEW := {"pass": [0.1, 0.4], "bounce": [0.1, 0.5], "post": [0.8, 2.0], "card": [0.15, 0.5], "whistle_end": [1.5, 2.5]}
var fails := 0
var checks := 0

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _log() -> Array:
	return AudioManager.get("sfx_log") as Array

func _pool_has(lab: Node, n: String) -> bool:
	for p in lab.get("_sfx_pool"):
		var a := p as AudioStreamPlayer
		if a.stream and a.stream.resource_path.ends_with("/%s.wav" % n): return true
	return false

func _ready() -> void:
	OS.low_processor_usage_mode = false
	print("== SONS NOVOS (v27.3) ==")
	# (1) os sons existem e têm a duração certa
	var streams: Dictionary = AudioManager.get("_streams")
	for n in NEW:
		var s: AudioStream = streams.get(n)
		var len := s.get_length() if s else 0.0
		ok(s != null and len >= float(NEW[n][0]) and len <= float(NEW[n][1]), "som \"%s\" carregado" % n, "%.2f s" % len)
	# (2) cartão
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var n0 := _log().size()
	FX.card(host, false)
	await get_tree().create_timer(0.8).timeout
	ok(_log().slice(n0).has("card"), "o cartão levantado estala")
	host.queue_free()
	# (3) lance de construção: chegada do passe e quique do passe por cima
	var pl: Control = (load("res://scenes/labs/pixel3d_play_lab.tscn") as PackedScene).instantiate()
	add_child(pl)
	await get_tree().create_timer(0.4).timeout
	pl.seed_value = 3
	var res_fn := func(_it: Dictionary) -> Dictionary: return {"play": {"kind": "pass", "type": "curto"}, "ok": true}
	pl.play_match({"kind": "pass", "types": ["curto"], "type": "curto", "resolve": res_fn, "cine": false, "quality": "equilibrado"})
	var g := Time.get_ticks_msec()
	while pl.stage != "A" and Time.get_ticks_msec() - g < 8000: await get_tree().process_frame
	pl._ai_on = false
	var id: int = pl._seq
	n0 = _log().size()
	await pl._ball_travel(pl.mates[0].position + Vector3(0, P3DBall.R, 0), 0.3, false, id)
	ok(_log().slice(n0).has("pass"), "a bola que chega no companheiro faz o toque de passe", str(_log().slice(n0)))
	n0 = _log().size()
	await pl._ball_travel(pl.mates[1].position + Vector3(0, P3DBall.R, 0), 0.5, true, id)
	ok(_log().slice(n0).has("bounce"), "o passe por cima quica na grama", str(_log().slice(n0)))
	pl.queue_free()
	# (4) lance de gol: trave e quique
	var gl: Node = (load("res://scenes/labs/pixel3d_goal_lab.tscn") as PackedScene).instantiate()
	add_child(gl)
	await get_tree().create_timer(0.4).timeout
	for p in gl.get("_sfx_pool"): (p as AudioStreamPlayer).stop()
	gl.ball.event.emit("post", Vector3(3.66, 1.0, 0.0))
	ok(_pool_has(gl, "post"), "bola na trave soa como metal")
	gl.ball.vel = Vector3(0, -5.0, -8.0)
	gl.ball.event.emit("ground", Vector3(0, 0.1, 6.0))
	ok(_pool_has(gl, "bounce"), "bola quicando forte na grama faz o baque")
	gl.queue_free()
	# (5) apito final
	var ms_s: Script = load("res://scripts/ui/screens/match_screen.gd")
	ok(str(ms_s.get("END_WHISTLE")) == "whistle_end", "o fim de jogo usa o apito de três toques")
	if checks < 11: fails += 1
	print("SONS NOVOS: %d verificações, %d falha(s)" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
