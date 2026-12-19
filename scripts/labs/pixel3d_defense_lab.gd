class_name P3DDefenseLab
extends "res://scripts/labs/pixel3d_play_lab.gd"
## v22.6 (Fase 04): DEFESA em 3D dentro da partida (marcação, desarme, carrinho, interceptação,
## bloqueio, disputa física, cobertura e goleiro).
##
##   O MOTOR DECIDE. A DEFESA REAGE. O GOLEIRO PROTEGE. O JOGADOR PARTICIPA. A CARREIRA REGISTRA.
##
## A cena abre ANTES do resultado: o atacante adversário vem com a bola na direção do seu gol, o
## herói se posiciona entre ele e o gol (sem dar o bote cedo), um companheiro fecha a linha do passe
## (marcação por zona), outro acompanha o atacante que corre nas costas (marcação individual) e a
## linha de defesa fica na altura do bloco do time (alto, médio ou baixo). O anel embaixo do atacante
## fica VERDE quando a distância é a certa para o bote.
## O jogador desliza o dedo até o atacante (bote; deslize longo = carrinho), até a linha do passe
## (interceptação), para trás (acompanhar) ou segura o dedo (disputa no corpo); ou toca num botão.
## O gesto vira uma intenção (P3DDefenseBridge), a intenção vai UMA vez para o MatchEngine e a cena
## mostra o que o motor decidiu. Sem gesto, o herói defende sozinho (intenção neutra).
## A animação nunca decide. Nada é gravado. Usa os mesmos blocos da Fase 03 (campo, jogadores, bola).

const OWN_KEEPER_KIT := {"shirt": Color("#27b05a"), "shorts": Color("#14301e"), "socks": Color("#27b05a"), "gloves": Color("#f4f4f4"),
	"num": Color("#14301e"), "number": "1", "skin": Color("#c58c62"), "hair": Color("#2a1a10")}
const WINDOW_MIN := 1.6        # anel verde: distância boa para o bote
const WINDOW_MAX := 3.4
const HOLD_SECS := 0.45        # segurar o dedo parado = disputa no corpo
const CARRIER_SPEED := 1.3

# --- estado público (o pool Defense3D e os testes leem) ---
var dtype := "bote"            # ação do jogador (ou a do lance oferecido pelo motor)
var block := "medio"
var line_z := 18.0
var keeper_act := ""
var dist_kind := ""
var chain := false
var in_window := false         # o atacante está na distância certa agora?

var _timing: MeshInstance3D    # anel embaixo do atacante (verde = hora do bote)
var _def_line: MultiMeshInstance3D
var _side := 1.0
var _t := 0.0

func _build_scene() -> void:
	super._build_scene()
	var um := StandardMaterial3D.new()
	um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	um.albedo_color = Color("#ff6a4a")
	um.no_depth_test = true
	_timing = _ring(0.62, 0.84, um)
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.albedo_color = Color(1, 1, 1, 0.45)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dot := BoxMesh.new()
	dot.size = Vector3(0.5, 0.03, 0.09)
	mm.mesh = dot
	mm.instance_count = 22
	_def_line = MultiMeshInstance3D.new()
	_def_line.name = "LinhaDeDefesa"
	_def_line.multimesh = mm
	_def_line.material_override = lm
	_def_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_def_line.visible = false
	sv.add_child(_def_line)

# ---------------------------------------------------------------- lance da partida

## Começa a defesa. opts: base (tipo do lance oferecido), types, block, pos, resolve, ctrl, cine, fx,
## quality, kit, foe_kit, caption. Sem resolve (laboratório/testes): outcome, keeper, dist, chain.
func play_match(opts: Dictionary) -> void:
	dtype = String(opts.get("base", opts.get("type", "bote")))
	if not P3DDefenseBridge.DEF_TYPES.has(dtype): dtype = "bote"
	block = String(opts.get("block", "medio"))
	if not P3DDefenseBridge.BLOCK_LINE.has(block): block = "medio"
	line_z = float(P3DDefenseBridge.BLOCK_LINE[block])
	keeper_act = String(opts.get("keeper", ""))
	dist_kind = String(opts.get("dist", ""))
	chain = bool(opts.get("chain", false))
	in_window = false
	_t = 0.0
	keeper.set_kit(OWN_KEEPER_KIT)
	var o2 := opts.duplicate()
	if (o2.get("types", []) as Array).is_empty(): o2.types = P3DDefenseBridge.buttons_for(dtype, String(opts.get("pos", "Volante")))
	o2.type = dtype
	o2.kind = "def"
	if not o2.has("outcome"): o2.outcome = "DESARME"
	if not o2.has("caption"): o2.caption = P3DDefenseBridge.BLOCK_TXT.get(block, "")
	super.play_match(o2)

func _build_actions() -> void:
	for ch in _act_row.get_children():
		_act_row.remove_child(ch)        # sai já da fileira: os botões novos mantêm os nomes
		ch.queue_free()
	for t in types:
		var nm := String((P3DDefenseBridge.DEF_TYPES.get(t, {}) as Dictionary).get("n", String(t).to_upper()))
		var b := _mk_btn("btn_acao_" + String(t), nm, 22 if types.size() > 3 else 26)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(press_action.bind(String(t)))
		_act_row.add_child(b)

## Posições: o atacante (foes[0]) vem com a bola; o herói entre ele e o gol; companheiros na linha
## do bloco (um na zona do passe, outro no homem que infiltra); o goleiro do seu time no gol.
func _setup_positions() -> void:
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	var cx := rng.randf_range(-4.0, 4.0)
	var c := foes[0]
	c.position = Vector3(cx, 0, line_z + 9.0 + rng.randf_range(-1.0, 1.0))
	hero.position = Vector3(cx * 0.8, 0, line_z + 3.5)
	foes[1].position = Vector3(cx + _side * 9.0, 0, c.position.z - 3.0)      # aberto: a opção de passe
	foes[2].position = Vector3(cx - _side * 5.5, 0, line_z + 2.5)            # o que corre nas costas
	mates[0].position = Vector3(cx + _side * 4.5, 0, line_z + 0.5)           # zona: linha do passe
	mates[1].position = Vector3(foes[2].position.x * 0.9, 0, line_z)        # individual: no homem
	roles.assign(["zona", "individual"])
	keeper.position = Vector3(0, 0, 0.6)
	keeper.rotation = Vector3(0, PI, 0)
	keeper.play("espera", 0.0)
	for r in [hero] + mates + foes:
		home[r] = r.position
		(r as P3DRig).play("idle", 0.0)
	_face(c, Vector3(cx * 0.5, 0, 0))
	_face(hero, c.position)
	for m in mates: _face(m, c.position)
	_face(foes[1], Vector3(foes[1].position.x, 0, 0))
	_face(foes[2], Vector3(foes[2].position.x, 0, 0))
	_carrier = c
	ball.place(c.position + Vector3(0, P3DBall.R, -0.55))
	_ai_on = true
	_marker.visible = false
	_mate_ring.visible = false
	_line.visible = false
	_banner.visible = false
	_banner_sub.visible = false
	_hint.visible = false
	_finish_btn.visible = false
	_act_row.visible = false
	_timing.visible = true
	var n := _def_line.multimesh.instance_count
	for k in n:
		_def_line.multimesh.set_instance_transform(k, Transform3D(Basis(), Vector3(-16.0 + 32.0 * float(k) / float(n - 1), 0.03, line_z)))
	_def_line.visible = true
	_cam_follow = null
	var mid := (hero.position + c.position) * 0.5
	_cam_target = mid + Vector3(0, 0, -3.0)
	_cam_pos = mid + Vector3(mid.x * 0.4, 9.5, 11.0)
	cam.global_position = _cam_pos
	cam.look_at(_cam_target, Vector3.UP)

## Distância do atacante ao herói (o tempo do bote).
func carrier_dist() -> float:
	return foes[0].position.distance_to(hero.position)

## Ponto da linha do passe (entre o atacante e o companheiro dele aberto).
func lane_point() -> Vector3:
	return foes[0].position.lerp(foes[1].position, 0.45)

## IA defensiva (leve): ninguém corre atrás da bola à toa.
##  - herói: entre o atacante e o gol; recua quando ele chega perto demais (temporiza);
##  - zona: fecha a linha do passe, sempre um pouco mais perto do gol que a bola;
##  - individual: lado do gol do atacante que infiltra;
##  - linha: ninguém passa da linha do bloco para trás antes da hora; distância mínima entre eles.
## Atacantes: o da bola conduz em arrancadas; o aberto acompanha; o outro ataca as costas.
func _ai_step(dt: float) -> void:
	_t += dt
	var c := foes[0]
	var goal := Vector3(0, 0, 0)
	var sp := CARRIER_SPEED + 0.9 * sin(_t * 2.2)
	var c_to := Vector3(c.position.x * 0.97, 0, maxf(line_z - 3.0, c.position.z - 1.0))
	if c.position.z > line_z - 2.5: _move_toward(c, c_to, maxf(sp, 0.3), dt)
	else: c.play("idle")
	_face(c, goal)
	var d := carrier_dist()
	var want := c.position + (goal - c.position).normalized() * 2.2
	if d < 2.2 and hero.position.z > line_z - 1.5:
		want = c.position + (goal - c.position).normalized() * 2.4
		_move_toward(hero, want, 1.1, dt)
	elif d > 3.2:
		_move_toward(hero, want, 1.6, dt)
	else:
		hero.play("preparo")
	_face(hero, c.position)
	# aberto acompanha a bola; o outro ataca as costas
	_move_toward(foes[1], Vector3(foes[1].position.x, 0, c.position.z - 2.0), RUN_SPEED * 0.45, dt)
	_face(foes[1], c.position)
	_move_toward(foes[2], Vector3(foes[2].position.x + _side * 0.4, 0, maxf(line_z - 3.0, 2.0)), 1.4, dt)
	_face(foes[2], goal)
	# zona: na linha do passe, lado do gol
	var lp := lane_point()
	var zw := Vector3(lp.x, 0, minf(lp.z - 1.5, line_z + 2.0))
	_move_toward(mates[0], _apart(mates[0], zw), RUN_SPEED * 0.6, dt)
	_face(mates[0], c.position)
	# individual: entre o atacante das costas e o gol
	var mk := foes[2].position + (goal - foes[2].position).normalized() * 1.2
	mk.x += -signf(foes[2].position.x + 0.01) * 0.5
	_move_toward(mates[1], _apart(mates[1], mk), RUN_SPEED * 0.75, dt)
	_face(mates[1], foes[2].position)

## Distância mínima entre os defensores (evita colisão e amontoado).
func _apart(r: Node3D, want: Vector3) -> Vector3:
	var w := want
	for o in [hero] + mates:
		if o == r: continue
		var dd := Vector3(w.x - (o as Node3D).position.x, 0, w.z - (o as Node3D).position.z)
		if dd.length() < 1.5: w += dd.normalized() * (1.5 - dd.length()) if dd.length() > 0.01 else Vector3(1.5, 0, 0)
	return w

func _process(dt: float) -> void:
	super._process(dt)
	if stage in ["A", "C"] and _timing:
		var d := carrier_dist()
		in_window = d >= WINDOW_MIN and d <= WINDOW_MAX
		_timing.global_position = foes[0].position + Vector3(0, 0.03, 0)
		(_timing.material_override as StandardMaterial3D).albedo_color = Color("#7dffa0") if in_window else (Color("#ffd21f") if d > WINDOW_MAX else Color("#ff6a4a"))
		_timing.visible = true
	elif _timing:
		_timing.visible = false

## Câmera: mais perto no duelo, enquadrando o herói e o atacante; segue a bola depois.
func _cam_step(dt: float) -> void:
	var focus: Vector3
	if stage in ["A", "C"]: focus = (hero.position + foes[0].position) * 0.5
	elif _cam_follow != null: focus = _cam_follow.position
	else: focus = Vector3(ball.position.x, 0, ball.position.z)
	var close := 0.85 if cine and not reduced else 1.0
	var want_t := Vector3(focus.x * 0.85, 0.0, focus.z - 3.5)
	var want_p := Vector3(focus.x * 0.6, 9.5 * close, focus.z + 11.0 * close)
	var k := 1.0 - exp(-dt * 3.2)
	_cam_target = _cam_target.lerp(want_t, k)
	_cam_pos = _cam_pos.lerp(want_p, k)
	cam.global_position = _cam_pos
	cam.look_at(_cam_target, Vector3.UP)
	_apply_shake(dt)   # v26.3: a defesa também sente o tranco (antes o tremor nunca aparecia aqui)

# ---------------------------------------------------------------- sequência

func _run(id: int) -> void:
	_set_stage("A")
	var quick := reduced or not cine
	await _wait(0.4 if quick else 1.0, id)
	if id != _seq: return
	if _skip_all:
		await _play_out(id)
		return
	_set_stage("C")
	_act_row.visible = resolver.is_valid()
	_hint.text = ("TOQUE NUMA AÇÃO" if ctrl == "toque" else "DESLIZE ATÉ O ATACANTE NO ANEL VERDE") if resolver.is_valid() else ""
	_hint.visible = _hint.text != ""
	var t0 := Time.get_ticks_msec()
	var wait := TOUCH_WAIT if ctrl == "toque" else GESTURE_WAIT
	while stage == "C" and id == _seq and is_inside_tree():
		var timeout := Time.get_ticks_msec() - t0 > int(wait * 1000.0) and not _touching
		if _skip_all or timeout or carrier_dist() < 0.9:
			# sem ação: o herói defende sozinho (intenção neutra: a chance de sempre)
			if not resolved and not _resolve(P3DDefenseBridge.intent_neutral()): return
			await _play_out(id)
			return
		await get_tree().process_frame

## Manda a intenção ao MatchEngine (uma vez só). false = o motor não tinha mais lance.
func _resolve(intent: Dictionary) -> bool:
	if resolved: return forced != ""
	resolved = true
	intent_sent = intent
	_act_row.visible = false
	_hint.visible = false
	var out: Variant = resolver.call(intent) if resolver.is_valid() else {}
	res_out = out if out is Dictionary else {}
	if resolver.is_valid(): forced = P3DDefenseBridge.outcome_of(res_out)
	if forced == "":
		result = ""
		_set_stage("FIM")
		done.emit("")
		return false
	var df: Dictionary = res_out.get("defense", {})
	if String(df.get("type", "")) != "": dtype = String(df.type)
	if df.has("keeper"): keeper_act = String(df.keeper)
	if df.has("dist"): dist_kind = String(df.dist)
	if df.has("chain"): chain = bool(df.chain)
	if keeper_act == "" and forced in ["GOLEIRO", "GOL_SOFRIDO"]: keeper_act = "mergulho"
	return true

## Botão de ação (modo simplificado): defende com aquele tipo.
func press_action(t: String) -> Dictionary:
	if stage != "C" or resolved or not t in types:
		rejected += 1
		return {"valid": false}
	dtype = t
	ptype = t
	var it := P3DDefenseBridge.intent_simple(t)
	gestures += 1
	if not _resolve(it): return {"valid": false}
	_play_out(_seq)
	return it

# ---------------------------------------------------------------- gesto

## Lê o gesto (sem decidir nada): tipo de ação e precisão (o tempo do bote).
func read_gesture(points: PackedVector2Array, dur: float) -> Dictionary:
	var n := points.size()
	var len_n := 0.0 if n < 2 else points[0].distance_to(points[n - 1]) / maxf(size.y, 1.0)
	var d := carrier_dist()
	if n == 0 or len_n < 0.035:
		if n > 0 and dur >= HOLD_SECS:
			var th := P3DDefenseBridge.type_from_gesture(false, false, true, 0.0, dtype, types)
			return {"valid": true, "kind": "def", "type": th, "precision": P3DDefenseBridge.timing_precision(d) * 0.6 + 0.3, "dist": d, "hold": true}
		return {"valid": false, "reason": "toque curto"}
	var gp: Variant = ground_at(points[n - 1])
	if gp == null: return {"valid": false, "reason": "fora do campo"}
	var tgt: Vector3 = gp
	var lp := lane_point()
	var d_c := tgt.distance_to(foes[0].position)
	var d_l := tgt.distance_to(lp)
	var near_lane := d_l < d_c and d_l < 3.5
	var back := not near_lane and tgt.z < hero.position.z - 1.0 and d_c > 2.5
	var t := P3DDefenseBridge.type_from_gesture(near_lane, back, false, len_n, dtype, types)
	var prec := P3DDefenseBridge.timing_precision(d)
	match t:
		"antecipar": prec = 1.0 - clampf(d_l / 4.0, 0.0, 1.0)
		"acompanhar": prec = 0.6
		"pressao": prec = 0.6 if d < WINDOW_MAX + 0.5 else 0.4
	if t in ["bote", "carrinho", "bloqueio", "afastar", "corpo"] and d_c > 4.0: prec *= 0.6     # longe do atacante
	return {"valid": true, "kind": "def", "type": t, "precision": clampf(prec, 0.0, 1.0), "point": tgt, "dist": d, "hold": false}

## Indicador ao vivo: anel no destino, linha do herói até lá e anel em quem ele vai marcar.
func _preview_gesture() -> void:
	if _pts.size() < 2: return
	var g := read_gesture(_pts, maxf((Time.get_ticks_msec() - _t_down) / 1000.0, 0.05))
	if not bool(g.get("valid", false)) or not g.has("point"):
		_marker.visible = false
		_line.visible = false
		_mate_ring.visible = false
		return
	var to: Vector3 = g.point
	_marker.global_position = Vector3(to.x, 0.04, to.z)
	_marker.visible = true
	_mate_ring.global_position = (lane_point() if String(g.type) == "antecipar" else foes[0].position) + Vector3(0, 0.03, 0)
	_mate_ring.visible = String(g.type) != "acompanhar"
	var n := _line.multimesh.instance_count
	for k in n:
		var u := float(k + 1) / float(n)
		var p := hero.position.lerp(to, u)
		p.y = 0.08
		_line.multimesh.set_instance_transform(k, Transform3D(Basis(), p))
	_line.visible = true

## O gesto do jogador. Só o PRIMEIRO gesto válido vale (anti-gesto duplo).
func swipe(points: PackedVector2Array, dur: float) -> Dictionary:
	if stage != "C" or resolved:
		rejected += 1
		return {"valid": false, "reason": "fora da hora"}
	var g := read_gesture(points, dur)
	if not bool(g.valid):
		rejected += 1
		_marker.visible = false
		_line.visible = false
		_mate_ring.visible = false
		return g
	gestures += 1
	dtype = String(g.type)
	ptype = dtype
	var it := P3DDefenseBridge.defense_intent(dtype, "segurar" if bool(g.get("hold", false)) else "deslizar", float(g.precision))
	if not _resolve(it): return {"valid": false, "reason": "sem lance"}
	_play_out(_seq)
	return g

# ---------------------------------------------------------------- a defesa (resultado já decidido)

func _play_out(id: int) -> void:
	if id != _seq or stage in ["D", "E", "FIM"]: return
	_set_stage("D")
	_ai_on = false
	_act_row.visible = false
	_hint.visible = false
	_line.visible = false
	_timing.visible = false
	_def_line.visible = false
	_marker.visible = false          # a prévia do gesto sai de cena: agora é a jogada decidida
	_mate_ring.visible = false
	if not resolved and not _resolve(P3DDefenseBridge.intent_neutral()): return
	await _play_def(id)
	if id != _seq: return
	await _show_result(id)

## Bote/carrinho do herói até o atacante (a animação representa a decisão já tomada).
func _hero_in(slide: bool, id: int) -> void:
	var c := foes[0]
	var dir := (hero.position - c.position).normalized()
	var to := c.position + dir * (0.55 if slide else 0.8)
	if slide: to += Vector3(-dir.z, 0, dir.x) * 0.5 * _side      # entra de lado, na bola (sem atravessar o corpo)
	_face(hero, c.position)
	hero.play("carrinho" if slide else "bote", 0.05)
	events.append("anim:" + ("carrinho" if slide else "bote"))
	_tw_move(hero, to, 0.28 if slide else 0.2)
	await _wait(0.24 if slide else 0.18, id)
	AudioManager.sfx("impact")
	bump(0.18, id)   # v26.3: trombada sacode a câmera

## O atacante passa pelo herói (o lance dá errado para a defesa).
func _beaten(id: int) -> void:
	var c := foes[0]
	var slide := dtype == "carrinho"
	if dtype in ["bote", "carrinho"]:
		hero.play("carrinho" if slide else "bote", 0.05)
		events.append("anim:" + ("carrinho" if slide else "bote"))
	else:
		hero.play("desequilibrio", 0.05)
		events.append("anim:desequilibrio")
	var past := Vector3(clampf(c.position.x - _side * 1.6, -9.0, 9.0), 0, clampf(hero.position.z - 2.5, 13.0, 40.0))
	_tw_move(c, past, 0.6)
	c.play("corrida")
	AudioManager.sfx("whoosh")
	await _wait(0.6, id)
	_face(c, Vector3(0, 0, 0))
	if not slide and dtype in ["bote"]: hero.play("desequilibrio", 0.1)

## Chute do atacante em direção ao gol (o goleiro já se posicionou: nada de teleporte).
func _shot_at_goal(id: int) -> Vector3:
	var c := foes[0]
	var shoot_from := Vector3(clampf(c.position.x * 0.7, -7.0, 7.0), 0, clampf(c.position.z - 2.0, 11.0, 16.0))
	_tw_move(c, shoot_from, 0.45)
	c.play("corrida")
	# o goleiro sai da linha e fecha o ângulo (bissetriz do chute), andando
	var kp := Vector3(shoot_from.x * 0.12, 0, 0.6 + clampf((20.0 - shoot_from.z) * 0.08, 0.3, 1.2))
	_tw_move(keeper, kp, 0.45)
	keeper.play("preparo", 0.1)
	await _wait(0.45, id)
	var gx := rng.randf_range(-2.4, 2.4)
	var gy := 0.35
	match keeper_act:
		"alta": gx = clampf(gx * 0.3, -0.8, 0.8); gy = 1.9
		"mergulho", "espalmada": gx = signf(gx + 0.01) * rng.randf_range(1.9, 2.8); gy = rng.randf_range(0.6, 1.8)
		"rasteira": gx = signf(gx + 0.01) * rng.randf_range(1.2, 2.4); gy = 0.25
		"pes": gx = signf(gx + 0.01) * rng.randf_range(0.6, 1.3); gy = 0.2
	await _kick_anim(c, Vector3(gx, 0, 0), id)
	return Vector3(gx, gy, -0.3)

func _keeper_anim(act: String, gx: float) -> String:
	var side := "esq" if gx > 0.0 else "dir"          # goleiro virado (PI): o lado dele é o contrário do X do mundo
	match act:
		"saida": return "saida"
		"alta": return "alta"
		"pes": return "pes"
		"rasteira": return "rasteira_" + side
		"espalmada": return "espalmada_" + side
	return "mergulho_" + side

func _play_def(id: int) -> void:
	var c := foes[0]
	_dispute_txt(forced)
	match forced:
		"DESARME":
			await _hero_in(false, id)
			_carrier = hero
			c.play("desequilibrio", 0.05)
			events.append("anim:desequilibrio")
			_cam_follow = hero
			await _wait(0.5, id)
			hero.play("idle", 0.1)
			_face(hero, Vector3(hero.position.x, 0, hero.position.z + 10.0))
		"CARRINHO":
			await _hero_in(true, id)
			var m := mates[0]
			_ball_travel(m.position + Vector3(0, P3DBall.R, 0.6), 0.5, false, id)
			c.play("queda", 0.05)
			events.append("anim:queda")
			await _wait(0.55, id)
			_carrier = m
			_cam_follow = m
			await _wait(0.4, id)
			c.play("levanta", 0.1)
			hero.play("levanta", 0.1)
			events.append("anim:levanta")
			await _wait(0.5, id)
		"INTERCEPTACAO":
			var dest := foes[1].position + Vector3(0, P3DBall.R, 0)
			var cut := hero.position.lerp(lane_point(), 0.85)
			cut.y = 0.0
			_kick_anim(c, dest, id)
			await _wait(P3DRig.KICK_HIT, id)
			_tw_move(hero, cut, 0.42)
			hero.play("intercepta", 0.05)
			events.append("anim:intercepta")
			await _ball_travel(Vector3(cut.x, P3DBall.R, cut.z), 0.42, false, id)
			_carrier = hero
			_cam_follow = hero
			AudioManager.sfx("impact")
			bump(0.18, id)   # v26.3: trombada sacode a câmera
			await _wait(0.5, id)
			hero.play("idle", 0.1)
		"BLOQUEIO":
			var aim := Vector3(rng.randf_range(-2.0, 2.0), 0.5, -0.3)
			var blk := hero.position.lerp(Vector3(aim.x, 0, 0), 0.08)
			_tw_move(hero, blk, 0.2)
			hero.play("bloqueio", 0.05)
			events.append("anim:bloqueio")
			await _kick_anim(c, aim, id)
			await _ball_travel(hero.position + Vector3(0, 0.6, 0.25), 0.18, false, id)
			AudioManager.sfx("impact")
			bump(0.18, id)   # v26.3: trombada sacode a câmera
			var defl := hero.position + Vector3(_side * 7.0, P3DBall.R, 5.0)
			await _ball_travel(defl, 0.6, true, id)
			c.play("lamento", 0.1)
		"DISPUTA":
			var to := hero.position + Vector3(_side * 0.8, 0, -1.2)
			_tw_move(c, to + Vector3(_side * 0.55, 0, 0), 0.4)
			_tw_move(hero, to, 0.4)
			c.play("corrida")
			hero.play("corrida")
			await _wait(0.38, id)
			hero.play("ombro", 0.05)
			events.append("anim:ombro")
			AudioManager.sfx("impact")
			bump(0.18, id)   # v26.3: trombada sacode a câmera
			_carrier = hero
			_cam_follow = hero
			_tw_move(c, c.position + Vector3(_side * 1.2, 0, 0.5), 0.35)
			c.play("desequilibrio", 0.05)
			events.append("anim:desequilibrio")
			await _wait(0.7, id)
		"PRESSAO":
			_tw_move(hero, c.position + (hero.position - c.position).normalized() * 0.9, 0.35)
			hero.play("corrida")
			await _wait(0.35, id)
			hero.play("preparo", 0.05)
			c.play("desequilibrio", 0.05)
			events.append("anim:desequilibrio")
			var m2 := mates[0]
			await _ball_travel(m2.position + Vector3(0, P3DBall.R, 0.5), 0.55, false, id)
			_carrier = m2
			_cam_follow = m2
			await _wait(0.4, id)
		"MARCACAO":
			var wide := Vector3(signf(c.position.x + _side * 0.1) * 15.0, 0, c.position.z - 4.0)
			_tw_move(c, wide, 0.9)
			_tw_move(hero, wide + Vector3(-signf(wide.x) * 0.8, 0, -0.6), 0.9)
			c.play("corrida")
			hero.play("corrida")
			events.append("anim:acompanha")
			await _wait(0.9, id)
			await _kick_anim(c, Vector3(signf(wide.x) * 22.0, 0, wide.z - 4.0), id)
			await _ball_travel(Vector3(signf(wide.x) * 19.0, P3DBall.R, wide.z - 5.0), 0.5, false, id)
			AudioManager.sfx("whistle")
		"AFASTADO":
			var into := hero.position + Vector3(0, 0, -0.6)
			await _kick_anim(c, into, id)
			await _ball_travel(into + Vector3(0, 1.2, 0), 0.5, true, id)
			_face(hero, Vector3(hero.position.x, 0, 60.0))
			hero.play("chute", 0.05)
			events.append("anim:afasta")
			await _wait(P3DRig.KICK_HIT, id)
			AudioManager.sfx("kick")
			await _ball_travel(Vector3(hero.position.x + _side * 6.0, P3DBall.R, hero.position.z + 26.0), 0.9, true, id)
		"FALTA":
			await _hero_in(dtype == "carrinho", id)
			c.play("queda", 0.05)
			events.append("anim:queda")
			_carrier = null
			ball.place(c.position + Vector3(0.3, P3DBall.R, -0.4))
			await _wait(0.45, id)
			AudioManager.sfx("whistle")
			events.append("falta:" + String(res_out.get("fx", "")))
			await _wait(0.5, id)
			if dtype == "carrinho": hero.play("levanta", 0.1)
		"COBERTURA":
			await _beaten(id)
			var cover := mates[1] if mates[1].position.distance_to(c.position) < mates[0].position.distance_to(c.position) else mates[0]
			var meet := c.position + (Vector3(0, 0, 0) - c.position).normalized() * 1.0
			_tw_move(cover, meet, 0.45)
			cover.play("corrida")
			await _wait(0.4, id)
			cover.play("carrinho", 0.05)
			events.append("anim:cobertura")
			AudioManager.sfx("impact")
			bump(0.18, id)   # v26.3: trombada sacode a câmera
			await _ball_travel(c.position + Vector3(_side * 8.0, P3DBall.R, 3.0), 0.6, false, id)
			c.play("queda", 0.05)
			await _wait(0.4, id)
		"GOLEIRO":
			await _beaten(id)
			if keeper_act == "saida":
				# o goleiro sai do gol e abafa nos pés do atacante (correndo até ele, ~7 m/s: sem teleporte)
				var mx := clampf(c.position.x * 0.3, -3.0, 3.0)
				var dur := clampf((c.position.z - 7.4) / 7.5, 0.75, 2.2)
				keeper.play("corrida", 0.05)
				events.append("goleiro:saida")
				_face(c, Vector3(mx, 0, 0))
				_tw_move(c, Vector3(mx, 0, 7.4), dur)
				c.play("corrida")
				_tw_move(keeper, Vector3(mx, 0, 6.1), dur)
				await _wait(maxf(dur - 0.5, 0.0), id)
				keeper.play("saida", 0.05)         # chega abrindo o corpo (a "estrela") na frente do atacante
				await _wait(0.5, id)
				if id != _seq: return
				AudioManager.sfx("impact")
				bump(0.18, id)   # v26.3: trombada sacode a câmera
				_carrier = keeper
				c.play("queda", 0.05)
				await _wait(0.4, id)
			else:
				var gp := await _shot_at_goal(id)
				if id != _seq: return
				var an := _keeper_anim(keeper_act, gp.x)
				events.append("goleiro:" + keeper_act)
				var hand := Vector3(clampf(gp.x, keeper.position.x - 2.2, keeper.position.x + 2.2), gp.y, keeper.position.z - 0.2)
				var gk_to := keeper.position
				if keeper_act in ["mergulho", "rasteira", "espalmada"]:
					gk_to = Vector3(keeper.position.x + clampf(gp.x - keeper.position.x, -1.6, 1.6), 0, keeper.position.z)
				# v25.0: a bola sai primeiro; o goleiro reage depois (nada de defesa antes do chute)
				await _shot_with_keeper(hand, 0.42, an, gk_to, id)
				AudioManager.sfx("impact")
				bump(0.18, id)   # v26.3: trombada sacode a câmera
				if keeper_act == "espalmada":
					await _ball_travel(Vector3(signf(gp.x + 0.01) * 5.5, P3DBall.R, -1.5), 0.45, true, id)
				elif keeper_act == "pes":
					await _ball_travel(Vector3(signf(gp.x + 0.01) * 6.0, P3DBall.R, 6.0), 0.5, false, id)
				else:
					_carrier = null
					ball.place(keeper.position + Vector3(0, 1.1, -0.35))
				await _wait(0.5, id)
			# reposição: com as mãos (lançamento) ou com os pés (tiro de meta / chutão)
			if dist_kind != "":
				var tgt := mates[0].position + Vector3(0, P3DBall.R, 0)
				keeper.play("lancamento" if dist_kind == "mao" else "tiro", 0.1)
				events.append("reposicao:" + dist_kind)
				_face(keeper, tgt)
				await _wait(0.35 if dist_kind == "mao" else P3DRig.KICK_HIT, id)
				_carrier = null
				if dist_kind == "pe": tgt = Vector3(rng.randf_range(-6.0, 6.0), P3DBall.R, 42.0)
				await _ball_travel(tgt, 0.7 if dist_kind == "mao" else 1.0, true, id)
		"GOL_SOFRIDO":
			await _beaten(id)
			var gp2 := await _shot_at_goal(id)
			if id != _seq: return
			# o goleiro voa depois do chute, mas a bola entra (o motor já decidiu)
			events.append("goleiro:" + keeper_act)
			await _shot_with_keeper(gp2, 0.4, _keeper_anim(keeper_act, -gp2.x), Vector3(keeper.position.x - signf(gp2.x + 0.01) * 0.8, 0, keeper.position.z), id)
			world.net_hit(gp2, 1.0 * fx_k)
			ball_into_net(gp2, id)   # v26.3: a bola cai no fundo da rede (como no gol a favor)
			bump(0.3, id)
			AudioManager.sfx("net")

## Resultado na tela (banner + linha de baixo). Contra-ataque: a bola sai rápido para a frente.
func _show_result(id: int) -> void:
	_set_stage("E")
	result = forced
	var ot: Array = P3DDefenseBridge.OUTCOME_TXT.get(forced, [forced, "#ffffff"])
	result_detail = String(ot[0])
	_banner.text = String(ot[0])
	_banner.add_theme_color_override("font_color", Color(String(ot[1])))
	var sub := ""
	match forced:
		"DESARME": sub = "BOTE NO TEMPO CERTO"
		"CARRINHO": sub = "NA BOLA, SÓ NA BOLA"
		"INTERCEPTACAO": sub = "LEU O PASSE"
		"BLOQUEIO": sub = "O CHUTE PAROU EM VOCÊ"
		"DISPUTA": sub = "OMBRO A OMBRO"
		"PRESSAO": sub = "SEM ESPAÇO PARA PENSAR"
		"MARCACAO": sub = "ATACANTE ANULADO"
		"AFASTADO": sub = "PERIGO AFASTADO"
		"FALTA":
			var fx := String(res_out.get("fx", ""))
			sub = "CARTÃO VERMELHO" if fx == "vermelho" else ("CARTÃO AMARELO" if fx == "amarelo" else "FALTA MARCADA")
		"GOLEIRO":
			sub = String(P3DDefenseBridge.KEEPER_TXT.get(keeper_act, "DEFESA"))
			if dist_kind != "": sub += " · " + String(P3DDefenseBridge.DIST_TXT.get(dist_kind, ""))
		"COBERTURA": sub = "O COMPANHEIRO CHEGA NA COBERTURA"
		"GOL_SOFRIDO": sub = "O ATACANTE PASSOU"
	if chain:
		sub += " · CONTRA-ATAQUE!"
		events.append("contra-ataque")
	_banner_sub.text = sub
	_banner.visible = true
	_banner_sub.visible = true
	if forced == "GOL_SOFRIDO":
		AudioManager.sfx("ooh")
		for f in foes: f.play("comemora")
		hero.play("lamento", 0.1)
		keeper.play("espera", 0.2)
	elif forced == "FALTA":
		AudioManager.sfx("ooh")
	else:
		if fx_k > 0.0: world.set_excite(0.6 * fx_k)
		if forced == "GOLEIRO": keeper.play("comemora", 0.2)
	if chain and not _skip_all and _carrier is P3DRig:
		# contra-ataque: quem recuperou sai em velocidade para o ataque (o próximo lance é a jogada)
		var runner := _carrier as P3DRig
		_face(runner, runner.position + Vector3(0, 0, 10.0))
		runner.play("corrida")
		_cam_follow = runner
		_tw_move(runner, runner.position + Vector3(0, 0, 7.0), 1.0)
	var hold := 0.5 if (reduced or not cine) else 1.4
	await _wait(hold, id)
	if id != _seq or stage == "FIM": return
	_end()

func _end() -> void:
	if stage == "FIM": return
	keeper.position = Vector3(0, 0, 0.6)
	keeper.rotation = Vector3(0, PI, 0)
	super._end()
