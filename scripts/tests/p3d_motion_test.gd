extends Node
## v27.2: movimento dos jogadores no 3D (cena de construção de jogada).
## Confere: (1) a passada acompanha a velocidade (devagar = caminhada, rápido = corrida/sprint);
## antes tudo era "corrida", e devagar o jogador arrastava o pé ou corria no lugar;
## (2) jogadores não se atravessam: dois no mesmo lugar se afastam até a distância mínima;
## (3) sem sombra dupla: com a sombra do sol ligada, a sombra redonda embaixo vira só um contato suave.
## A cena nunca decide o lance: o resultado aqui é forçado pelo "motor" de teste.
##   xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 720x1280 res://scenes/tests/p3d_motion_test.tscn

var fails := 0
var checks := 0

func ok(c: bool, msg: String, extra := "") -> void:
	checks += 1
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	OS.low_processor_usage_mode = false
	print("== MOVIMENTO NO 3D (v27.2) ==")
	# (1) passada pela velocidade (função pura do boneco)
	var rig_s: Script = load("res://scripts/labs/p3d_rig.gd")
	ok(String(rig_s.call("gait_for", 0.1)) == "idle", "parado: idle")
	ok(String(rig_s.call("gait_for", 1.4)) == "caminha", "1,4 m/s: caminhada")
	ok(String(rig_s.call("gait_for", 4.5)) == "corrida", "4,5 m/s: corrida")
	ok(String(rig_s.call("gait_for", 7.5)) == "sprint", "7,5 m/s: sprint")
	var pl: Control = (load("res://scenes/labs/pixel3d_play_lab.tscn") as PackedScene).instantiate()
	add_child(pl)
	await get_tree().create_timer(0.4).timeout
	pl.seed_value = 3
	var res_fn := func(_it: Dictionary) -> Dictionary: return {"play": {"kind": "pass", "type": "curto"}, "ok": true}
	pl.play_match({"kind": "pass", "types": ["curto"], "type": "curto", "resolve": res_fn, "cine": false, "quality": "equilibrado"})
	var guard := Time.get_ticks_msec()
	while pl.stage != "A" and Time.get_ticks_msec() - guard < 8000: await get_tree().process_frame
	ok(pl.stage == "A", "a cena chega na construção", pl.stage)
	pl._ai_on = false   # o teste move os jogadores à mão
	var m: P3DRig = pl.mates[0]
	var dt := 1.0 / 60.0
	pl._move_toward(m, m.position + Vector3(0, 0, -6), 1.3, dt)
	ok(String(m.ap.current_animation) == "caminha", "andar devagar usa a caminhada", String(m.ap.current_animation))
	pl._move_toward(m, m.position + Vector3(0, 0, -6), pl.RUN_SPEED, dt)
	ok(String(m.ap.current_animation) == "corrida", "na velocidade de corrida usa a corrida", String(m.ap.current_animation))
	# (2) separação: um marcador em cima do companheiro e outro em cima do herói
	var f0: P3DRig = pl.foes[0]
	var f1: P3DRig = pl.foes[1]
	f0.position = m.position + Vector3(0.05, 0, 0.02)
	f1.position = pl.hero.position + Vector3(-0.03, 0, 0.04)
	var hero0: Vector3 = pl.hero.position
	pl._ai_on = true
	for k in 3: await get_tree().process_frame   # poucos quadros: a IA sozinha não desfaz a sobreposição
	pl._ai_on = false
	var dmin := 99.0
	var all: Array = [pl.hero] + Array(pl.mates) + Array(pl.foes)
	for a in all.size():
		for b in range(a + 1, all.size()):
			var pa: Vector3 = (all[a] as Node3D).position
			var pb: Vector3 = (all[b] as Node3D).position
			dmin = minf(dmin, Vector2(pa.x - pb.x, pa.z - pb.z).length())
	var sep: float = float(pl.get("MIN_SEP")) if pl.get("MIN_SEP") != null else 0.9
	ok(dmin >= sep - 0.05, "ninguém atravessa ninguém (distância mínima entre jogadores)", "%.2f m" % dmin)
	ok(pl.hero.position.distance_to(hero0) < 0.01, "o herói (controlado pela cena) não é empurrado", "%.3f m" % pl.hero.position.distance_to(hero0))
	# (2b) travado por outro jogador (não saiu do lugar no quadro): não corre no lugar
	pl._move_toward(m, m.position + Vector3(0, 0, -6), pl.RUN_SPEED, dt)
	var still: Array = (Array(pl.mates) + Array(pl.foes)).map(func(r): return (r as Node3D).position)
	pl._gait_from_motion(still, dt)
	ok(String(m.ap.current_animation) == "idle", "travado no lugar: fica parado em vez de correr no lugar", String(m.ap.current_animation))
	# (3) sombra: perfil com sol -> sombra redonda vira contato suave
	pl.world.apply_profile(pl.PROFILES["EQUILIBRADO"])
	await get_tree().process_frame
	var a_on: float = (m.shadow.material_override as StandardMaterial3D).albedo_color.a
	pl.world.apply_profile(pl.PROFILES["ECONOMICO"])
	await get_tree().process_frame
	var a_off: float = (m.shadow.material_override as StandardMaterial3D).albedo_color.a
	ok(a_on < 0.5, "com sombra do sol: a sombra redonda fica suave (sem sombra dupla)", "alfa %.2f" % a_on)
	ok(a_off >= 0.7, "sem sombra do sol (econômico): a sombra redonda continua forte", "alfa %.2f" % a_off)
	pl.queue_free()
	if checks < 12: fails += 1
	print("MOVIMENTO 3D: %d verificações, %d falha(s)" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
