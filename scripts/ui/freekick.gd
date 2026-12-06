class_name FreeKick
extends Shootout
## v20.6 (Fase 7): minigame de cobrança de falta. Herda da disputa de pênaltis o estádio, o gol,
## o goleiro (KeeperSys), o cobrador e a barra de força. Acrescenta a barreira, a mira livre no gol,
## o efeito (com a curva da bola desenhada) e o voo da bola em curva.
## As regras ficam em FreeKickSys (scripts/match/freekick.gd); esta tela só coleta os toques e anima.

var fk: Dictionary = {}
var fk_phase := ""              # aim | curve | power | ""
var aim_pt := Vector2(0.5, 0.5) # ponto mirado (unidades de gol)
var aim_set := false
var curve := 0.0
var curve_t := 0.0
var curve_speed := 2.2
var fly := -1.0                 # 0..1 durante o voo da bola
var fly_p := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var wall_up := 0.0              # barreira pulando (0..1)
var wall_col := Color("#3a6fd8")
var wall_edge := Color.WHITE
var _wl: Control

func _ready() -> void:
	super._ready()
	if _mid:
		_wl = _layer(func(): _wall(_wl))
		move_child(_wl, _mid.get_index())

func _process(dt: float) -> void:
	super._process(dt)
	if fk_phase == "curve":
		curve_t += dt * curve_speed
		curve = sin(curve_t)
	if fly >= 0.0:
		var q := _bez(fly)
		ball = Vector2(q.x / maxf(size.x, 1.0), q.y / maxf(size.y, 1.0))
	if _wl: _wl.queue_redraw()

# ------------------------------------------------------------------ geometria (tela)
func _gx(x: float) -> float:
	var g := _goal_rect()
	return g.position.x + x * g.size.x

func _start() -> Vector2:
	return Vector2(_gx(float(fk.get("s", 0.5))), size.y * 0.93)

## Linha do chão no plano da barreira. Na regra ela fica no meio do caminho (t = 0,5); na tela
## fica mais perto da câmera (perspectiva), e a curva da bola passa por ela nesse mesmo t.
func _wall_y() -> float:
	return lerpf(_start().y, _goal_rect().end.y, 0.4)

func _wall_u() -> float:
	return _goal_rect().size.y * 0.27 * 1.45

func _wall_h() -> float:
	return _wall_u() * 2.2

## Os três pontos da curva da bola até `aim` (unidades de gol) com o efeito `c`.
## A altura no meio do caminho mostra se a bola passa por cima da barreira (mira alta) ou não.
func path_for(aim: Vector2, c: float, over: float = -1.0) -> Array:
	var g := _goal_rect()
	var p0 := _start()
	var p2 := Vector2(_gx(aim.x), g.position.y + aim.y * g.size.y)
	var hb := (over if over >= 0.0 else (1.3 if aim.y < 0.5 else 0.35)) * _wall_h()
	var mid := Vector2((p0.x + p2.x) / 2.0 + c * FreeKickSys.CURVE_K * g.size.x, _wall_y() - hb)
	# ponto de controle para a curva passar por `mid` em t = 0,5
	var p1 := (mid - 0.25 * p0 - 0.25 * p2) / 0.5
	return [p0, p1, p2]

func _bez(t: float) -> Vector2:
	var a: Vector2 = fly_p[0]
	var b: Vector2 = fly_p[1]
	var c: Vector2 = fly_p[2]
	var u := 1.0 - t
	return a * u * u + b * 2.0 * u * t + c * t * t

func _taker_pos() -> Vector2:
	var bx := _start().x if not fk.is_empty() else size.x * 0.5
	var run := clampf(kick_t / 0.85, 0.0, 1.0)
	return Vector2(bx - size.x * 0.21, size.y * 1.1).lerp(Vector2(bx - size.x * 0.075, size.y * 1.0), run)

# ------------------------------------------------------------------ toque
func tap(local: Vector2) -> void:
	if fk_phase == "aim":
		var g := _goal_rect()
		aim_pt = Vector2(clampf((local.x - g.position.x) / g.size.x, 0.03, 0.97), clampf((local.y - g.position.y) / g.size.y, 0.06, 0.94))
		aim_set = true
		fk_phase = ""
		tapped.emit(local)
	elif fk_phase == "curve":
		fk_phase = ""
		tapped.emit(local)
	else:
		super.tap(local)

# ------------------------------------------------------------------ desenho
func _keeper(g: Rect2) -> void:
	super._keeper(g)
	if _kp == null and not fk.is_empty(): _wall(self)

## Barreira: os jogadores do adversário de frente, de braços juntos; pulam quando a bola sai.
func _wall(ci: CanvasItem) -> void:
	if fk.is_empty(): return
	var g := _goal_rect()
	var u := _wall_u()
	var y := _wall_y()
	var x0 := g.position.x + float(fk.w0) * g.size.x
	var x1 := g.position.x + float(fk.w1) * g.size.x
	var n := int(fk.get("n", 4))
	var step := (x1 - x0) / float(n)
	var t := Time.get_ticks_msec() / 1000.0
	for k in n:
		var cx := x0 + step * (k + 0.5)
		var up := wall_up * u * 0.9
		FigArt.ellipse(ci, Vector2(cx, y + 2), u * 0.5, u * 0.15, 0.0, Color(0, 0, 0, 0.3 - 0.15 * wall_up))
		ci.draw_set_transform(Vector2(cx, y - up), 0.0, Vector2(u, u))
		FigArt.fig(ci, wall_col, wall_edge, Color("#151515") if wall_col.v > 0.5 else Color("#f2f2f2"), wall_col.darkened(0.3),
			PitchView.SKINS[(k * 7 + 2) % PitchView.SKINS.size()], PitchView.HAIRS[(k * 5 + 3) % PitchView.HAIRS.size()],
			k + 11, 0.0, false, t * 3.0 + k, 0.08, 0, 0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _hud(ci: CanvasItem) -> void:
	super._hud(ci)
	if fk.is_empty(): return
	var g := _goal_rect()
	var f := UI.bold()
	if fk_phase == "aim":
		var pulse := 0.08 + 0.05 * sin(Time.get_ticks_msec() * 0.006)
		ci.draw_rect(g.grow(-6), Color(UI.GOLD, pulse))
		ci.draw_rect(g.grow(-6), Color(UI.GOLD, 0.55), false, 2.0)
		for k in 2:
			var lx: float = g.position.x + g.size.x * float(k + 1) / 3.0
			ci.draw_line(Vector2(lx, g.position.y + 8), Vector2(lx, g.end.y - 8), Color(UI.GOLD, 0.25), 1.0)
		ci.draw_line(Vector2(g.position.x + 8, g.position.y + g.size.y * 0.5), Vector2(g.end.x - 8, g.position.y + g.size.y * 0.5), Color(UI.GOLD, 0.25), 1.0)
	if aim_set and fly < 0.0:
		var ap := Vector2(_gx(aim_pt.x), g.position.y + aim_pt.y * g.size.y)
		ci.draw_arc(ap, 13.0, 0.0, TAU, 24, UI.GOLD, 3.0, true)
		ci.draw_line(ap - Vector2(20, 0), ap + Vector2(20, 0), UI.GOLD, 2.0)
		ci.draw_line(ap - Vector2(0, 20), ap + Vector2(0, 20), UI.GOLD, 2.0)
	# curva prevista: só a primeira parte (até passar da barreira), em pontinhos
	if aim_set and (fk_phase == "curve" or bar_state == "play"):
		var pts: Array = path_for(aim_pt, curve)
		var keep := fly_p
		fly_p = pts
		for j in 16:
			var tt := 0.05 + 0.04 * j
			var dp := _bez(tt)
			var rr := 5.5 - j * 0.18
			ci.draw_circle(dp, rr + 1.5, Color(0, 0, 0, 0.45))
			ci.draw_circle(dp, rr, Color(UI.GOLD.lerp(Color.WHITE, 0.4), 0.95 - j * 0.035))
		fly_p = keep
	if fk_phase == "curve":
		var x0 := 50.0
		var w := size.x - 100.0
		var y := size.y - 34.0
		var tr := StyleBoxFlat.new()
		tr.bg_color = Color(0, 0, 0, 0.65)
		tr.set_corner_radius_all(12)
		ci.draw_style_box(tr, Rect2(x0, y - 13, w, 26))
		ci.draw_rect(Rect2(x0 + w / 2.0 - 1, y - 13, 2, 26), Color(1, 1, 1, 0.4))
		var mx := x0 + (curve * 0.5 + 0.5) * w
		ci.draw_rect(Rect2(mx - 4, y - 22, 8, 44), UI.GOLD)
		ci.draw_string(f, Vector2(x0, y - 20), "EFEITO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))
		ci.draw_string(f, Vector2(x0 + 8, y + 6), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.6))
		ci.draw_string(f, Vector2(x0 + w - 20, y + 6), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.6))

# ------------------------------------------------------------------ voo da bola
## Anima a cobrança conforme o resultado do motor: `ok` gol; `miss` barreira, fora ou defesa.
func shoot(inp: Dictionary, ok: bool, miss: String, route: String) -> void:
	var g := _goal_rect()
	var aimv: Vector2 = inp.aim
	var c := float(inp.curve)
	var over := -1.0
	if route == "por_baixo": over = 0.1
	var end := aimv
	if not ok and miss == "fora":
		# por cima do travessão (ou para fora, se a mira era baixa)
		end = Vector2(aimv.x, -0.22) if aimv.y < 0.6 or route == "forte" else Vector2(-0.1 if aimv.x < 0.5 else 1.1, aimv.y)
	fly_p = path_for(end, c, over)
	ball = Vector2(fly_p[0].x / size.x, fly_p[0].y / size.y)
	ball_r = 16.0
	ball_vis = true
	keeper_x = float(fk.kx)
	keeper_dive = 0.0
	keeper_up = 0.0
	hit_p = Vector2(-1, -1)
	kick_t = 0.0
	var tk := create_tween()
	tk.tween_property(self, "kick_t", 0.85, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tk.tween_property(self, "kick_t", 1.0, 0.05)
	await tk.finished
	if not is_inside_tree(): return
	AudioManager.sfx("kick")
	var blocked := not ok and miss == "barreira"
	# a barreira pula (se ia pular) logo depois do chute
	if bool(fk.get("jump", false)):
		var wj := create_tween()
		wj.tween_property(self, "wall_up", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		wj.tween_property(self, "wall_up", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fly = 0.0
	var tw := create_tween().set_parallel(true)
	var dur := 0.62
	tw.tween_property(self, "fly", 0.5 if blocked else 1.0, dur * (0.5 if blocked else 1.0)).set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(self, "ball_r", 11.0 if blocked else 8.0, dur * (0.5 if blocked else 1.0))
	if not blocked:
		# o goleiro: na defesa ele chega na bola; no gol ele se joga e não alcança
		var dirk := signf(end.x - float(fk.kx))
		if dirk == 0.0: dirk = 1.0
		var reach_x := end.x if (miss == "defesa" and not ok) else lerpf(float(fk.kx), end.x, 0.55)
		var kdl := keeper_delay + 0.12
		tw.tween_property(self, "keeper_dive", dirk * (0.9 if absf(end.x - float(fk.kx)) > 0.12 else 0.3), 0.3).set_delay(kdl).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "keeper_x", clampf(reach_x, 0.05, 0.95), 0.32).set_delay(kdl).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "keeper_up", 1.0 if end.y < 0.5 else 0.4, 0.2).set_delay(kdl)
		tw.tween_property(self, "keeper_up", 0.0, 0.3).set_delay(0.3 + kdl).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree(): return
	fly = -1.0
	if ok:
		hit_p = Vector2(ball.x * size.x, ball.y * size.y)
		net_shake = 1.0
		flash = 1.0
		flash_col = UI.GREEN
	elif blocked:
		AudioManager.sfx("save")
		var tb := create_tween()
		tb.tween_property(self, "ball", Vector2(ball.x + (0.08 if ball.x < 0.5 else -0.08), 0.9), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tb.parallel().tween_property(self, "ball_r", 15.0, 0.35)
		flash = 1.0
		flash_col = UI.RED
	elif miss == "defesa":
		AudioManager.sfx("save")
		var t2 := create_tween()
		t2.tween_property(self, "ball", Vector2(ball.x + (0.12 if ball.x < 0.5 else -0.12), 0.8), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flash = 1.0
		flash_col = UI.RED
	else:
		flash = 1.0
		flash_col = UI.RED
	await get_tree().create_timer(0.6).timeout

# ------------------------------------------------------------------ sessão completa
## Roda a cobrança: mira, efeito e força; avalia (FreeKickSys.judge); chama `resolve(judge)`, que
## resolve o lance no motor da partida e devolve o resultado; anima conforme esse resultado.
## Sempre chama `resolve` exatamente uma vez (mesmo se a tela sumir no meio) e devolve o resultado dele.
static func play(main: Node, s: Dictionary, setup: Dictionary, gk: Dictionary, opp: String, choice: String, resolve: Callable) -> Dictionary:
	var layer := Shootout.Layer.new()
	layer.name = "FreeKick"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	main.overlay.add_child(layer)
	Motion.backdrop(layer, 0.7)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var c := UI.card(UI.GOLD, Color("#100a06"))
	c.custom_minimum_size = Vector2(684, 0)
	var v := UI.vbox(8)
	c.add_child(v)
	v.add_child(UI.disp("COBRANÇA DE FALTA", 46, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(choice, UI.FS - 4, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
	var view := FreeKick.new()
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.fk = setup
	var kc: Array = Data.team_colors(String(s.club))
	view.kit = kc[0]
	var oc: Array = Data.team_colors(opp)
	view.wall_col = oc[0] if oc.size() > 0 else Color("#3a6fd8")
	view.wall_edge = oc[1] if oc.size() > 1 else Color.WHITE
	view.keeper_x = float(setup.kx)
	view.keeper_delay = Shootout.reaction_delay(gk)
	v.add_child(view)
	var info := UI.label("", UI.FS - 2, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	info.custom_minimum_size.y = 64
	v.add_child(info)
	center.add_child(c)
	layer.view = view
	Shootout._ignore_mouse(c)
	layer.modulate.a = 0.0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.25)
	AudioManager.sfx("whistle")
	view.set_taker(kc, str(s.get("num", 10)), 99, true)
	var inp := FreeKickSys.idle_input()
	var where := "frontal" if int(setup.side) == 0 else ("pela esquerda" if int(setup.side) < 0 else "pela direita")
	# 1) mira
	info.text = "Falta %s, barreira de %d. No gol, %s. Toque no gol para MIRAR." % [where, int(setup.n), KeeperSys.describe(gk)]
	view.fk_phase = "aim"
	if await _wait_tap(view, 10.0): inp.aim = view.aim_pt
	if not is_instance_valid(view): return resolve.call(FreeKickSys.judge(setup, inp.aim, inp.curve, int(inp.side), int(inp.hit)))
	view.fk_phase = ""
	view.aim_pt = inp.aim
	view.aim_set = true
	# 2) efeito
	info.text = "Agora o EFEITO: a linha mostra a curva da bola. Toque para fixar."
	view.curve_t = GameManager.rng.randf_range(0.0, TAU)
	view.fk_phase = "curve"
	await _wait_tap(view, 8.0)
	if not is_instance_valid(view): return resolve.call(FreeKickSys.judge(setup, inp.aim, inp.curve, int(inp.side), int(inp.hit)))
	view.fk_phase = ""
	inp.curve = view.curve
	# 3) força
	info.text = "A FORÇA: pare na zona verde (dourado = perfeita)."
	view.zone = Shootout.kick_zone(s, false)
	view.z0 = GameManager.rng.randf_range(0.1, 0.9 - view.zone)
	view.speed = 1.25
	view.mark = 0.0
	view.bar_state = "play"
	if not await _wait_tap(view, 7.0): view.bar_state = "done"
	if not is_instance_valid(view): return resolve.call(FreeKickSys.judge(setup, inp.aim, inp.curve, int(inp.side), int(inp.hit)))
	inp.hit = view.bar_result() if view.mark > 0.0 else 0
	inp.side = Shootout.bar_side(view.mark, view.z0, view.zone) if view.mark > 0.0 else -1
	view.bar_state = ""
	var j := FreeKickSys.judge(setup, inp.aim, inp.curve, int(inp.side), int(inp.hit))
	var res: Dictionary = resolve.call(j)
	var fkr: Dictionary = res.get("fk", {})
	info.text = ""
	await view.shoot(inp, bool(res.get("ok", false)), String(fkr.get("miss", "")), String(j.route))
	if not is_instance_valid(info): return res
	info.text = String(res.get("t", ""))
	if res.get("ok", false):
		AudioManager.sfx("goal")
		Motion.burst(main.overlay, view.get_global_transform() * (view.size * Vector2(0.5, 0.4)) - main.overlay.get_global_transform().origin, UI.GOLD, 16)
	else:
		AudioManager.sfx("ooh")
	await main.get_tree().create_timer(1.3).timeout
	if is_instance_valid(layer):
		var tw := layer.create_tween()
		tw.tween_property(layer, "modulate:a", 0.0, 0.25)
		tw.tween_callback(layer.queue_free)
	return res
