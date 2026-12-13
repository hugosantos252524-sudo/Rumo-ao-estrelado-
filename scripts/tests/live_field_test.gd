extends Node
## v23.0 GAMEPLAY AO VIVO — Fase 1: campo inteiro, jogador, bola, câmera e movimento.
## Roda com --headless (lógica e física) ou sob xvfb com "shots" (também salva capturas).
## A simulação é avançada em passos fixos pelo próprio teste (sem depender do quadro).
const SCENE := "res://scenes/live/live_field.tscn"
var ok := 0
var fail := 0
var lf: LiveField
var shots := false
var out_dir := "user://live_shots"

func check(c: bool, msg: String) -> void:
	if c: ok += 1
	else:
		fail += 1
		print("FAIL ", msg)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "shots": shots = true
		if a.begins_with("out="): out_dir = a.substr(4)
	get_tree().root.size = Vector2i(720, 1280)   # celular em pé (o campo é pensado para retrato)
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var files0 := _user_files()
	lf = (load(SCENE) as PackedScene).instantiate()
	add_child(lf)
	await get_tree().process_frame
	print("LIVE montagem %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	lf.set_process(false)
	await _structure()
	await _movement()
	await _pickup_and_dribble()
	await _long_touch_and_roll()
	await _goal_and_posts()
	await _out_of_bounds()
	await _camera()
	await _input_events()
	await _flick_and_keeper()
	await _marker_checks()
	_perf()
	check(_user_files() == files0, "nada gravado em user:// pelo campo ao vivo")
	print("LIVE ok=%d fail=%d" % [ok, fail])
	get_tree().quit(0 if fail == 0 else 1)

func _sim(sec: float) -> void:
	var n := int(sec / LiveField.STEP)
	for i in n:
		lf._sim(LiveField.STEP)
	lf._camera(sec)

func _shot(nm: String) -> void:
	if not shots: return
	lf.set_process(false)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(nm + ".png"))

func _structure() -> void:
	check(lf.world is LiveWorld, "campo é o LiveWorld")
	check(lf.world.get_node_or_null("Gol") != null and lf.world.goal_b != null, "dois gols")
	check(is_equal_approx(lf.world.goal_b.position.z, LiveWorld.LEN), "segundo gol na outra ponta (z=105)")
	check(lf.world.get_node_or_null("EstadioB") != null, "a outra metade do estádio existe")
	check(lf.world.get_children().filter(func(c): return String(c.name).begins_with("EstadioB")).size() == 1, "só uma cópia do estádio")
	check(lf.keepers.size() == 2, "dois goleiros")
	check(lf.ball.position.distance_to(Vector3(0, LiveBall.R, 52.5)) < 0.01, "bola no centro do campo")
	check(not lf.has_ball, "começa sem a bola")
	await _shot("01_saida")

func _movement() -> void:
	lf.kickoff()
	var p0 := lf.hero.position
	lf.press_world(p0 + Vector3(0, 0, -1.5))
	_sim(0.8)
	check(lf.hero.position.distance_to(p0 + Vector3(0, 0, -1.5)) < 0.5, "toque perto: anda até o ponto")
	check(lf.stats.max_speed < LiveField.RUN, "toque perto: não dispara (%.1f)" % lf.stats.max_speed)
	lf.release()
	_sim(0.6)
	check(Vector3(lf.hero_vel.x, 0, lf.hero_vel.z).length() < 0.1, "soltou: freia e para")
	# longe: dispara
	lf.stats.max_speed = 0.0
	var start := lf.hero.position
	lf.press_world(start + Vector3(14, 0, -30))
	_sim(1.6)
	check(lf.stats.max_speed > LiveField.RUN + 0.5, "dedo longe: dispara (%.1f)" % lf.stats.max_speed)
	check(lf.hero.current() == "sprint", "animação de arrancada (%s)" % lf.hero.current())
	var dirv := (lf.hero.position - start).normalized()
	check(dirv.dot(Vector3(14, 0, -30).normalized()) > 0.95, "corre na direção do dedo")
	var fwd := Vector3(-sin(lf.hero.rotation.y), 0, -cos(lf.hero.rotation.y))
	check(fwd.dot(dirv) > 0.9, "corpo virado para onde corre")
	lf.release()
	_sim(1.0)
	check(lf.hero.current() == "idle", "parado: animação parada (%s)" % lf.hero.current())
	# Fase 7 (Visual Upgrade 2.0): sonda do campo ao vivo. Andando e correndo de verdade (toque na
	# tela), o pé de apoio desliza menos de 20% do caminho do corpo.
	for c in [[Vector3(0, 0, -2.6), "caminha"], [Vector3(10, 0, -34), "sprint"]]:
		var st0 := lf.hero.position
		lf.press_world(st0 + (c[0] as Vector3))
		var slide := 0.0
		var moved := 0.0
		var prev_foot := ""
		var prev_fp := Vector3.ZERO
		var prev_hp := lf.hero.position
		for i in int(1.6 / LiveField.STEP):
			lf._sim(LiveField.STEP)
			var fl: Vector3 = (lf.hero.j.shin_l as Node3D).global_transform * P3DRig.SOLE
			var fr: Vector3 = (lf.hero.j.shin_r as Node3D).global_transform * P3DRig.SOLE
			var low := "l" if fl.y < fr.y else "r"
			var fp: Vector3 = fl if low == "l" else fr
			if fp.y > P3DRig.GROUND_Y + 0.008 or lf.hero.current() != c[1]: low = ""
			if low != "" and low == prev_foot:
				slide += Vector2(fp.x - prev_fp.x, fp.z - prev_fp.z).length()
				moved += Vector2(lf.hero.position.x - prev_hp.x, lf.hero.position.z - prev_hp.z).length()
			prev_foot = low
			prev_fp = fp
			prev_hp = lf.hero.position
		print("LIVE deslizamento %s: %.0f%% de %.1f m" % [c[1], slide / maxf(moved, 0.001) * 100.0, moved])
		check(moved > 0.3 and slide / maxf(moved, 0.001) < 0.2, "Fase 7: no campo ao vivo (%s) o pé de apoio desliza menos de 20%% (%.0f%% de %.1f m)" % [c[1], slide / maxf(moved, 0.001) * 100.0, moved])
		lf.release()
		_sim(0.8)
	# não sai do mapa
	lf.press_world(Vector3(200, 0, 52))
	_sim(12.0)
	check(lf.hero.position.x <= LiveWorld.HW + 3.01, "não foge do campo (x=%.1f)" % lf.hero.position.x)
	lf.release()
	_sim(0.5)

func _pickup_and_dribble() -> void:
	lf.kickoff()
	check(not lf.has_ball, "antes de encostar não tem a bola")
	lf.press_world(Vector3(0, 0, 40))
	_sim(1.2)
	check(lf.has_ball, "encostou na bola: domina")
	check(lf.ball.carrier == lf.hero, "a bola tem dono (condução)")
	if OS.has_environment("LIVE_DEBUG"): print("DBG2 hero=%s ball=%s mesh=%s" % [lf.hero.position, lf.ball.position, lf.ball.mesh.global_position])
	await _shot("02_conducao")
	var maxgap := 0.0
	for i in 180:
		lf.press_world(lf.hero.position + Vector3(sin(i * 0.03) * 6.0, 0, -12))
		lf._sim(LiveField.STEP)
		maxgap = maxf(maxgap, Vector2(lf.ball.position.x - lf.hero.position.x, lf.ball.position.z - lf.hero.position.z).length())
	check(maxgap < 1.3, "condução: bola colada no pé (máx %.2f m)" % maxgap)
	check(absf(lf.ball.position.y - LiveBall.R) < 0.01, "condução: bola no chão")
	check(lf.stats.max_speed < LiveField.SPRINT, "com a bola corre um pouco menos")
	lf.release()
	_sim(0.8)
	check(lf.has_ball, "parou: continua com a bola")

func _long_touch_and_roll() -> void:
	check(lf.has_ball, "tem a bola para o toque longo")
	var from := lf.ball.position
	lf.long_touch()
	check(not lf.has_ball and lf.ball.flying, "toque longo: a bola sai do pé")
	_sim(0.1)
	check(not lf.has_ball, "não domina de novo logo depois do toque")
	_sim(6.0)
	var d := Vector2(lf.ball.position.x - from.x, lf.ball.position.z - from.z).length()
	check(d > 10.0 and d < 40.0, "toque longo anda entre 10 e 40 m (%.1f)" % d)
	check(not lf.ball.flying, "a bola para de rolar (atrito)")
	check(int(lf.stats.events.get("ground", 0)) >= 1, "quicou no chão")

func _goal_and_posts() -> void:
	lf.has_ball = false
	lf.ball.place(Vector3(0, LiveBall.R, 9.0))
	lf.hero.position = Vector3(0, 0, 12.0)
	lf.ball.kick(Vector3(0.6, 3.0, -20.0), 0.0)
	_sim(1.0)
	check(lf.ball.scored and lf.ball.side == "a", "chute no meio do gol: GOL (gol de ataque)")
	check(lf.last_event == "net" or int(lf.stats.events.get("net", 0)) >= 1, "bola estufa a rede")
	check(lf.ball.position.z < 0.0 and lf.ball.position.z > -2.2, "bola fica dentro do gol")
	check(lf._banner.visible and lf._banner.text == "GOL!", "aviso de GOL")
	await _shot("03_gol")
	_sim(2.6)
	check(lf.ball.position.distance_to(Vector3(0, LiveBall.R, 52.5)) < 0.01, "depois do gol: bola no centro")
	# trave
	lf.has_ball = false
	lf.ball.place(Vector3(3.66, 1.0, 6.0))
	lf.ball.kick(Vector3(0.0, 0.0, -18.0), 0.0)
	var ev0 := int(lf.stats.events.get("post", 0))
	_sim(0.6)
	check(int(lf.stats.events.get("post", 0)) > ev0, "bola na trave bate e volta")
	check(not lf.ball.scored, "trave não é gol")
	# gol do outro lado (contra)
	lf.ball.place(Vector3(0, LiveBall.R, LiveWorld.LEN - 8.0))
	lf.ball.kick(Vector3(0, 2.0, 18.0), 0.0)
	_sim(1.0)
	check(lf.ball.scored and lf.ball.side == "b", "o gol do outro lado também funciona")
	_sim(2.6)

func _out_of_bounds() -> void:
	lf.has_ball = false
	lf.ball.place(Vector3(30, LiveBall.R, 40))
	lf.ball.kick(Vector3(12, 1.0, 0), 0.0)
	_sim(0.8)
	check(lf.last_event == "lateral" or int(lf.stats.events.get("lateral", 0)) >= 1, "saiu pela lateral")
	_sim(1.6)
	check(absf(lf.ball.position.x) < LiveWorld.HW and not lf.ball.flying, "lateral: bola reposta dentro do campo")
	lf.ball.place(Vector3(10, LiveBall.R, 4))
	lf.ball.kick(Vector3(0, 0.5, -14), 0.0)
	_sim(0.8)
	check(int(lf.stats.events.get("fundo_a", 0)) >= 1, "saiu pela linha de fundo")
	_sim(1.6)
	check(lf.ball.position.z > 0.0 and not lf.ball.flying, "tiro de meta: bola reposta")

func _camera() -> void:
	lf.kickoff()
	var seen := 0
	var total := 0
	for i in 420:
		var a := i * 0.015
		lf.press_world(Vector3(sin(a) * 25.0, 0, 52.0 - i * 0.12))
		lf._sim(LiveField.STEP)
		lf._camera(LiveField.STEP)
		total += 1
		if lf.on_screen(lf.hero.position + Vector3(0, 1.0, 0)) and lf.on_screen(lf.ball.position): seen += 1
		elif OS.has_environment("LIVE_DEBUG") and i % 20 == 0:
			print("DBG i=%d sv=%s hero=%s scr=%s ball=%s has=%s" % [i, lf.sv.size, lf.hero.position, lf.cam.unproject_position(lf.hero.position + Vector3(0, 1, 0)), lf.cam.unproject_position(lf.ball.position), lf.has_ball])
	check(seen >= total - 3, "câmera: jogador e bola na tela (%d de %d quadros)" % [seen, total])
	await _shot("04_corrida")
	# bola longe: o plano abre para caber os dois
	lf.release()
	lf.has_ball = false
	lf.ball.carrier = null
	lf.ball.place(lf.hero.position + Vector3(6, 0, -18))
	for i in 120:
		lf._sim(LiveField.STEP)
		lf._camera(LiveField.STEP)
	check(lf.on_screen(lf.ball.position) and lf.on_screen(lf.hero.position + Vector3(0, 1.0, 0)), "bola longe: os dois continuam na tela")
	# canto do campo
	lf.ball.place(Vector3(-33, LiveBall.R, 2))
	lf.hero.position = Vector3(-32, 0, 3)
	for i in 120:
		lf._sim(LiveField.STEP)
		lf._camera(LiveField.STEP)
	check(lf.on_screen(lf.hero.position + Vector3(0, 1.0, 0)), "canto do campo: jogador na tela")
	await _shot("05_canto")

func _input_events() -> void:
	lf.kickoff()
	for i in 60:
		lf._sim(LiveField.STEP)
		lf._camera(LiveField.STEP)
	var c := lf.size * Vector2(0.5, 0.35)
	var tdown := InputEventScreenTouch.new()
	tdown.index = 0
	tdown.pressed = true
	tdown.position = c
	lf._on_input(tdown)
	check(lf.steering, "toque na tela: começa a correr")
	var g: Variant = lf.ground_at(c)
	check(g != null and (g as Vector3).z < lf.hero.position.z, "toque acima do jogador = ponto à frente no campo")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = c + Vector2(120, 0)
	lf._on_input(drag)
	check(lf.target.x > (g as Vector3).x, "arrastar muda o destino")
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = drag.position
	lf._on_input(up)
	check(not lf.steering, "soltou o dedo: para de mandar correr")
	# dois toques com a bola = toque longo
	lf.has_ball = true
	lf.ball.carrier = lf.hero
	var k0 := int(lf.stats.kicks)
	for n in 2:
		lf._on_input(tdown)
		lf._on_input(up)
		lf._clock += 0.1
	check(int(lf.stats.kicks) == k0 + 1, "dois toques rápidos com a bola: toque longo")
	# segundo dedo é ignorado (não atrapalha)
	var t2 := InputEventScreenTouch.new()
	t2.index = 1
	t2.pressed = true
	t2.position = c
	lf.release()
	lf._on_input(t2)
	check(not lf.steering, "segundo dedo não comanda")

func _perf() -> void:
	lf.kickoff()
	lf.press_world(Vector3(10, 0, 20))
	var a := Time.get_ticks_usec()
	for i in 600:
		lf._sim(LiveField.STEP)
	var per := (Time.get_ticks_usec() - a) / 600.0 / 1000.0
	print("LIVE custo da simulação: %.3f ms por passo (jogador + bola + 2 goleiros)" % per)
	check(per < 2.0, "simulação barata (%.3f ms por passo)" % per)

func _user_files() -> Dictionary:
	var r := {}
	var d := DirAccess.open("user://")
	if d == null: return r
	for f in d.get_files():
		if f.ends_with(".json") or f.ends_with(".sav") or f.ends_with(".save") or f.ends_with(".cfg"):
			r[f] = FileAccess.get_modified_time("user://" + f)
	return r

## v24.7: chute por gesto e goleiro que defende.
func _touch(kind: String, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = kind == "down"
	e.position = pos
	lf._on_input(e)

func _give_ball(at: Vector3) -> void:
	lf.kickoff()
	lf.hero.position = at
	lf.facing = Vector3(0, 0, -1)
	lf.ball.place(at + Vector3(0, LiveBall.R, -0.8))
	lf.has_ball = true
	lf.ball.carrier = lf.hero
	for i in 30:
		lf._sim(LiveField.STEP)
		lf._camera(LiveField.STEP)

func _flick_and_keeper() -> void:
	print("-- chute por gesto e goleiro --")
	var c := lf.size * Vector2(0.5, 0.6)
	# 1) dois toques parados continuam dando o toque longo (não viram chute)
	_give_ball(Vector3(0, 0, 40.0))
	var s0 := int(lf.stats.shots)
	var k0 := int(lf.stats.kicks)
	for n in 2:
		_touch("down", c)
		_touch("up", c)
		lf._clock += 0.1
	check(int(lf.stats.kicks) == k0 + 1 and int(lf.stats.shots) == s0, "dois toques parados: toque longo, não chute")
	# 2) arrastar devagar não chuta (é correr)
	_give_ball(Vector3(0, 0, 40.0))
	s0 = int(lf.stats.shots)
	_touch("down", c)
	lf._clock += 0.6
	_touch("up", c + Vector2(0, -200))
	check(int(lf.stats.shots) == s0 and lf.has_ball, "arrastar devagar não chuta")
	# 3) deslizar rápido para cima chuta para a frente (rumo ao gol de ataque)
	_give_ball(Vector3(0, 0, 40.0))
	s0 = int(lf.stats.shots)
	_touch("down", c)
	lf._clock += 0.12
	_touch("up", c + Vector2(0, -260))
	check(int(lf.stats.shots) == s0 + 1 and not lf.has_ball, "deslizar rápido com a bola: chute")
	check(lf.ball.flying and lf.ball.vel.z < -LiveField.SHOT_MIN * 0.8, "o chute vai para a frente (%.1f m/s)" % -lf.ball.vel.z)
	# 4) gesto mais rápido = chute mais forte
	_give_ball(Vector3(0, 0, 40.0))
	_touch("down", c)
	lf._clock += 0.3
	_touch("up", c + Vector2(0, -120))
	var slow := lf.ball.vel.length()
	_give_ball(Vector3(0, 0, 40.0))
	_touch("down", c)
	lf._clock += 0.08
	_touch("up", c + Vector2(0, -320))
	var fast := lf.ball.vel.length()
	check(fast > slow + 4.0, "gesto rápido chuta mais forte (%.1f > %.1f m/s)" % [fast, slow])
	# 5) chute fraco no meio: o goleiro segura
	_give_ball(Vector3(0, 0, 14.0))
	var sv0 := int(lf.stats.saves)
	lf.flick_shot(Vector3(0, 0, -1), 0.15)
	var saved := false
	for i in 120:
		lf._sim(LiveField.STEP)
		if int(lf.stats.saves) > sv0: saved = true; break
	check(saved and not lf.ball.scored, "chute fraco no meio: o goleiro defende")
	check(lf._banner.visible and lf._banner.text == "DEFESA DO GOLEIRO!", "aviso de defesa")
	# 6) chute forte no canto: o goleiro não alcança, é gol
	_give_ball(Vector3(0, 0, 14.0))
	sv0 = int(lf.stats.saves)
	lf.flick_shot(Vector3(3.0, 0, -14.0), 1.0)
	var scored := false
	for i in 120:
		lf._sim(LiveField.STEP)
		if lf.ball.scored: scored = true; break
	check(scored and int(lf.stats.saves) == sv0, "chute forte no canto: gol")
	# 7) chute torto vai para fora (não vira gol nem impedimento)
	_give_ball(Vector3(0, 0, 14.0))
	lf.flick_shot(Vector3(9.0, 0, -14.0), 0.8)
	var out := false
	for i in 150:
		lf._sim(LiveField.STEP)
		if lf.ball.out_kind != "": out = true; break
	check(out and not lf.ball.scored, "chute torto: tiro de meta, sem gol")
	lf.kickoff()

## v24.9: marcador que tenta o bote (ligado pela tela de Treino).
func _marker_checks() -> void:
	print("-- marcador --")
	check(not lf.marker_on and not lf.marker.visible, "sem pedir, o campo abre sem marcador (testes antigos intactos)")
	var tsrc := FileAccess.get_file_as_string("res://scripts/ui/screens/training_screen.gd")
	check("set_marker\", true)" in tsrc, "o Treino abre o campo com marcador")
	_give_ball(Vector3(0, 0, 40.0))
	lf.set_marker(true)
	check(lf.marker.visible and lf.marker.position.z < lf.hero.position.z, "marcador aparece entre você e o gol")
	var hk: Dictionary = lf._hero_kit()
	var mk := LiveField.marker_kit({"shirt": Color("#c8202e")})
	check(Color(mk.shirt) != Color("#c8202e"), "time de camisa vermelha: marcador com outra cor")
	var mk2 := LiveField.marker_kit({"shirt": Color("#1f4fc8")})
	check(Color(mk2.shirt) != Color("#1f4fc8"), "time de camisa azul: marcador com outra cor")
	# parado com a bola: ele chega e tenta o bote
	var tries0 := int(lf.stats.lost) + int(lf.stats.beaten)
	for i in 360:
		lf._sim(LiveField.STEP)
		if int(lf.stats.lost) + int(lf.stats.beaten) > tries0: break
	check(int(lf.stats.lost) + int(lf.stats.beaten) > tries0, "parado com a bola: o marcador chega e dá o bote")
	# chance: devagar é fácil perder; em disparo é difícil
	_give_ball(Vector3(0, 0, 40.0))
	lf.hero_vel = Vector3.ZERO
	var l0 := int(lf.stats.lost)
	check(lf.tackle_try(0.5) and not lf.has_ball and int(lf.stats.lost) == l0 + 1, "devagar: bote médio tira a bola (DESARME)")
	check(lf._banner.text == "DESARME!", "aviso de desarme")
	_give_ball(Vector3(0, 0, 40.0))
	lf.hero_vel = Vector3(0, 0, -LiveField.SPRINT * 0.9)
	check(not lf.tackle_try(0.5) and lf.has_ball, "em disparo: o mesmo bote não pega (PASSOU)")
	check(lf._banner.text == "PASSOU DO MARCADOR!", "aviso de drible no marcador")
	# bola solta perto dele: afasta para longe do gol
	lf.has_ball = false
	lf.ball.carrier = null
	lf._restart_t = -1.0
	lf._mark_cool = 0.0
	lf.ball.place(lf.marker.position + Vector3(0, LiveBall.R, -0.5))
	var c0 := int(lf.stats.events.get("clear", 0))
	for i in 90:
		lf._sim(LiveField.STEP)
		if int(lf.stats.events.get("clear", 0)) > c0: break
	check(int(lf.stats.events.get("clear", 0)) > c0 and lf.ball.vel.z > 0.0, "bola solta perto do marcador: ele afasta para longe do gol")
	# desligar
	lf.set_marker(false)
	_give_ball(Vector3(0, 0, 40.0))
	var t1 := int(lf.stats.lost) + int(lf.stats.beaten)
	for i in 240: lf._sim(LiveField.STEP)
	check(not lf.marker.visible and int(lf.stats.lost) + int(lf.stats.beaten) == t1 and lf.has_ball, "sem marcador ninguém tira a bola")
	lf.kickoff()
