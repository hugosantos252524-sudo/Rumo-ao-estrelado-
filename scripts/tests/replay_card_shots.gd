extends Node
## v22.0: capturas e verificações do replay do lance narrado (gol e grande defesa, com toque para
## pular), do cartão mostrado pelo árbitro no campo (amarelo e vermelho, expulso saindo) e da
## substituição (placa do quarto árbitro, herói saindo e entrando).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/replay_card_shots.tscn

const OUT := "user://shots_replay"
var n := 0
var fails := 0
var pv: PitchView

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var bg := ColorRect.new()
	bg.color = Color("#0d1117")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(bg)
	await get_tree().process_frame
	pv = PitchView.new()
	pv.position = Vector2(10, 140)
	pv.size = Vector2(700, 900)
	host.add_child(pv)
	await get_tree().process_frame
	pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55, "4-3-3")
	pv.number = 10
	pv.kickoff(0)
	pv.free_play = true
	await get_tree().create_timer(1.0).timeout
	await _goal_replay()
	await _skip_test()
	await _save_replay()
	await _cards()
	await _subs()
	await _hero_red()
	print("REPLAY ok %d capturas, %d falhas" % [n, fails])
	get_tree().quit(0 if fails == 0 else 1)

## o ponto do chute no lance original e no replay
func _strike_point() -> Vector2:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
		if pv._run_shot: return pv.ball
	return Vector2(-9, -9)

func _wait_idle(ms: int = 9000) -> void:
	var t0 := Time.get_ticks_msec()
	while pv.anim_busy() and Time.get_ticks_msec() - t0 < ms: await get_tree().process_frame

func _goal_replay() -> void:
	pv.goal_anim(0, "colocado", "Rafael", "Diego")
	var a: Vector2 = await _strike_point()
	await _wait_idle()
	var c0 := pv.ball
	var t0 := Time.get_ticks_msec()
	var r0 := pv.replays_shown
	var done := [false]
	var run := func():
		await pv.live_replay()
		done[0] = true
	run.call()
	_check(pv.replay_on and is_equal_approx(Engine.time_scale, PitchView.REPLAY_SPEED), "replay: selo REPLAY e câmera lenta")
	var b: Vector2 = await _strike_point()
	_check(a.distance_to(b) < 0.03, "replay: o chute sai do mesmo ponto do lance (%.3f)" % a.distance_to(b))
	await get_tree().create_timer(0.25).timeout
	await _shot("replay_gol_chute")
	while not done[0] and Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	_check(done[0] and pv.replays_shown == r0 + 1, "replay do gol termina (%.1f s)" % dt)
	_check(is_equal_approx(Engine.time_scale, 1.0) and not pv.replay_on and pv.free_play, "depois do replay: velocidade normal e jogo corrido")
	_check(pv.ball.distance_to(c0) < 0.05 and pv.celebrate <= 0.0, "depois do replay o campo volta como estava")
	await get_tree().create_timer(0.8).timeout

func _skip_test() -> void:
	var t0 := Time.get_ticks_msec()
	var done := [false]
	var run := func():
		await pv.live_replay()
		done[0] = true
	run.call()
	await get_tree().create_timer(0.4).timeout
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(300, 400)
	pv._gui_input(ev)
	while not done[0] and Time.get_ticks_msec() - t0 < 5000: await get_tree().process_frame
	_check(done[0] and (Time.get_ticks_msec() - t0) < 1800, "toque no campo pula o replay (%d ms)" % (Time.get_ticks_msec() - t0))
	_check(is_equal_approx(Engine.time_scale, 1.0) and pv.mouse_filter == Control.MOUSE_FILTER_IGNORE, "depois de pular: velocidade normal e o campo não segura toques")
	await get_tree().create_timer(0.6).timeout

func _save_replay() -> void:
	pv.kickoff(1)
	pv.free_play = true
	await get_tree().create_timer(0.4).timeout
	pv.chance_anim(0, "espalmada")
	await _wait_idle()
	var saves := pv.saves_shown
	var done := [false]
	var run := func():
		await pv.live_replay()
		done[0] = true
	run.call()
	var t0 := Time.get_ticks_msec()
	var shot := false
	while not done[0] and Time.get_ticks_msec() - t0 < 12000:
		await get_tree().process_frame
		if not shot and absf(pv.kd) > 0.6:
			shot = true
			await _shot("replay_defesa")
	_check(done[0] and shot, "replay da espalmada com o goleiro no salto")
	_check(pv.saves_shown == saves and pv.last_save == "espalmada", "o replay não conta como defesa nova")
	await get_tree().create_timer(0.6).timeout

func _cards() -> void:
	var c0 := pv.cards_shown
	pv.card_anim(1, false, 4)
	var t0 := Time.get_ticks_msec()
	var shot := false
	while Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
		if not shot and pv._card_t > 0.0 and pv._card_t < 1.3:
			shot = true
			_check(pv.ref.distance_to(pv.ap[4]) < 0.14, "amarelo: o árbitro está ao lado do jogador (%.3f)" % pv.ref.distance_to(pv.ap[4]))
			_check(pv._lament_id == 24 and pv._lament_t > 0.0, "amarelo: quem levou põe as mãos na cabeça")
			await _shot("cartao_amarelo")
		if shot and pv._card_t <= 0.0 and pv._card_run.x < -0.5: break
	_check(shot and pv.cards_shown == c0 + 1 and pv.sent_off.is_empty(), "amarelo mostrado, ninguém sai")
	await get_tree().create_timer(0.5).timeout
	var vis0 := pv.visible_players()
	pv.card_anim(1, true, 6)
	t0 = Time.get_ticks_msec()
	var red_shot := false
	var walk_shot := false
	while Time.get_ticks_msec() - t0 < 12000:
		await get_tree().process_frame
		if not red_shot and pv._card_t > 0.0 and pv._card_t < 1.3:
			red_shot = true
			await _shot("cartao_vermelho")
		if red_shot and not walk_shot and pv._leaving.has(6):
			await get_tree().create_timer(0.8).timeout
			walk_shot = true
			await _shot("expulso_saindo")
		if pv.sent_off.has(6): break
	_check(pv.sent_off.has(6) and pv.hidden_a.has(6), "vermelho: o expulso sai do campo")
	_check(pv.visible_players() == vis0 - 1, "o adversário fica com um a menos (%d -> %d)" % [vis0, pv.visible_players()])
	# o expulso não volta depois de um lance (absorver/devolver os jogadores)
	pv._unabsorb()
	_check(pv.hidden_a.has(6), "o expulso continua fora depois de um lance")
	await get_tree().create_timer(0.5).timeout

func _subs() -> void:
	var s0 := pv.subs_shown
	pv.sub_anim(false, "10", "12")
	await get_tree().create_timer(0.6).timeout
	_check(pv._board_t > 0.0, "substituição: o quarto árbitro levanta a placa")
	await _shot("substituicao_placa")
	var t0 := Time.get_ticks_msec()
	while not pv.hero_off and Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	_check(pv.hero_off and pv.subs_shown == s0 + 1, "o herói sai e o reserva ocupa a vaga")
	await get_tree().create_timer(1.5).timeout
	await _shot("reserva_em_campo")
	pv.sub_anim(true, "12", "10")
	t0 = Time.get_ticks_msec()
	while pv.hero_off and Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	_check(not pv.hero_off, "o herói entra de novo pela mesma vaga")
	pv.bench_hero()
	_check(pv.hero_off, "no banco: um reserva joga na vaga do herói")
	pv.hero_on_now()
	_check(not pv.hero_off, "antes de um lance seu, o herói entra na hora")
	await get_tree().create_timer(0.5).timeout

func _hero_red() -> void:
	pv.card_anim(0, true, -1)
	var t0 := Time.get_ticks_msec()
	var shot := false
	while not pv.hero_gone and Time.get_ticks_msec() - t0 < 14000:
		await get_tree().process_frame
		if not shot and pv._card_t > 0.0 and pv._card_t < 1.2:
			shot = true
			await _shot("heroi_vermelho")
	_check(pv.hero_gone, "vermelho para o herói: ele sai e a vaga fica vazia")
	# o jogo corrido não passa mais para o herói expulso
	var bad := 0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
		if pv.poss == 0 and pv.holder == -1: bad += 1
	_check(bad == 0, "ninguém passa a bola para o expulso (%d quadros)" % bad)
	pv.card_anim(0, false, -1)
	_check(pv._card_run.x < -0.5, "expulso não recebe outro cartão")

func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  FALHA  ") + what)
	if not ok: fails += 1

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, nm])
	n += 1
