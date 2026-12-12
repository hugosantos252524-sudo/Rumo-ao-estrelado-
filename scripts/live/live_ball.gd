class_name LiveBall
extends P3DBall
## v23.0 GAMEPLAY AO VIVO (Fase 1): a bola no campo inteiro.
## Mesma bola do laboratório (malha, sombra, rotação), com a física estendida para os 105 x 68 m:
##  - gravidade e efeito no ar (o efeito some depois do primeiro quique, como no laboratório);
##  - quique no chão com perda de energia e atrito ao rolar (parte proporcional + parte constante:
##    passe firme anda ~20 m, toque curto para logo);
##  - traves e travessões dos DOIS gols, linha de gol (gol / fundo), laterais e rede dos dois lados;
##  - condução: com um dono (`carrier`) a bola não voa; quem conduz chama `dribble_to` a cada passo.
## Eventos: "goal_a" (gol em z = 0, o de ataque), "goal_b" (gol em z = LEN), "fundo_a", "fundo_b",
## "lateral", "post", "net", "ground", "stop". Nada aqui decide resultado de partida da carreira.

const LEN := LiveWorld.LEN
const HW := LiveWorld.HW
const BOUNCE := 0.55
const ROLL_K := 0.75      # atrito proporcional ao rolar (1/s)
const ROLL_C := 0.9       # atrito constante ao rolar (m/s²)
const AIR_K := 0.02       # resistência do ar (1/s)

var carrier: Node3D = null
var side := ""            # "a" / "b": em qual gol a bola entrou
var out_kind := ""        # "", "lateral", "fundo_a", "fundo_b"

func place(p: Vector3) -> void:
	super.place(p)
	carrier = null
	side = ""
	out_kind = ""
	if mesh: mesh.rotation = Vector3.ZERO

func kick(v: Vector3, c: float) -> void:
	carrier = null
	touched = false
	super.kick(v, c)

## Condução: leva a bola até `p` (no chão), girando conforme anda. Chamado por quem está com ela.
func dribble_to(p: Vector3, dt: float, k := 14.0) -> void:
	var prev := position
	var q := Vector3(p.x, R, p.z)
	position = prev.lerp(q, clampf(k * dt, 0.0, 1.0))
	var mv := position - prev
	vel = mv / maxf(dt, 0.0001)
	var hv := Vector3(mv.x, 0, mv.z)
	if hv.length() > 0.0005 and mesh:
		mesh.rotate(Vector3.UP.cross(hv.normalized()).normalized(), hv.length() / R)
	flying = false
	_sync_shadow()

func on_ground() -> bool:
	return position.y <= R + 0.03

func step(dt: float, _keeper_pts: Array = []) -> void:
	if carrier != null or not flying:
		_sync_shadow()
		return
	t_flight += dt
	_post_cool = maxf(0.0, _post_cool - dt)
	var prev := position
	var air := position.y > R + 0.01 or vel.y > 0.01
	var acc := Vector3(curve if (air and not touched) else 0.0, -P3DShot.G if air else 0.0, 0.0)
	vel += acc * dt
	vel *= 1.0 - AIR_K * dt
	position += vel * dt
	var hv := Vector3(vel.x, 0, vel.z)
	if hv.length() > 0.05 and mesh:
		mesh.rotate(Vector3.UP.cross(hv.normalized()).normalized(), hv.length() / R * dt)
	# traves e travessões dos dois gols
	if _post_cool <= 0.0:
		for z in [0.0, LEN]:
			if absf(position.z - z) > 1.0: continue
			for seg in [[Vector3(-HALF, 0, z), Vector3(-HALF, H, z)], [Vector3(HALF, 0, z), Vector3(HALF, H, z)], [Vector3(-HALF, H, z), Vector3(HALF, H, z)]]:
				var q := Geometry3D.get_closest_point_to_segment(position, seg[0], seg[1])
				var dv := position - q
				if dv.length() < R + POST_R:
					var n := dv.normalized() if dv.length() > 0.001 else Vector3(0, 0, 1.0 if z == 0.0 else -1.0)
					position = q + n * (R + POST_R + 0.005)
					var vn := vel.dot(n)
					if vn < 0.0: vel -= (1.0 + 0.62) * vn * n
					vel *= 0.85
					touched = true
					_post_cool = 0.08
					event.emit("post", q)
					break
	# linhas de gol
	if not crossed:
		if prev.z >= 0.0 and position.z < 0.0:
			_cross(prev, 0.0, "a")
		elif prev.z <= LEN and position.z > LEN:
			_cross(prev, LEN, "b")
	# laterais
	if out_kind == "" and absf(position.x) > HW + R:
		out_kind = "lateral"
		event.emit("lateral", position)
	# rede (bola dentro de um dos gols)
	if scored: _net(side == "b")
	# chão
	if position.y < R:
		position.y = R
		if vel.y < -1.2:
			if not touched: event.emit("ground", position)
			vel.y = -vel.y * BOUNCE
			touched = true
		else:
			vel.y = 0.0
	if position.y <= R + 0.001 and absf(vel.y) < 0.01:
		var h := Vector3(vel.x, 0, vel.z)
		var sp := h.length()
		if sp > 0.0:
			var ns := maxf(0.0, sp - (sp * ROLL_K + ROLL_C) * dt)
			h = h * (ns / sp)
			vel.x = h.x
			vel.z = h.z
		if h.length() < 0.15:
			vel = Vector3.ZERO
			flying = false
			event.emit("stop", position)
	_sync_shadow()

func _cross(prev: Vector3, z: float, s: String) -> void:
	crossed = true
	var k := (prev.z - z) / maxf(absf(prev.z - position.z), 0.0001)
	var at := prev.lerp(position, absf(k))
	if P3DShot.inside_frame(Vector3(at.x, at.y, 0), R):
		scored = true
		side = s
		event.emit("goal_" + s, at)
	else:
		out_kind = "fundo_" + s
		event.emit(out_kind, at)

func _net(far: bool) -> void:
	var depth := -NET_DEPTH_BOTTOM + (NET_DEPTH_BOTTOM - NET_DEPTH_TOP) * clampf(position.y / H, 0.0, 1.0)
	if not far:
		if position.z < depth + R:
			position.z = depth + R
			if vel.length() > 2.0: event.emit("net", position)
			vel = Vector3(vel.x * 0.25, vel.y * 0.3, absf(vel.z) * 0.12)
	else:
		if position.z > LEN - depth - R:
			position.z = LEN - depth - R
			if vel.length() > 2.0: event.emit("net", position)
			vel = Vector3(vel.x * 0.25, vel.y * 0.3, -absf(vel.z) * 0.12)
	if absf(position.x) > HALF - R:
		position.x = signf(position.x) * (HALF - R)
		vel.x *= -0.2
	if position.y > H - R:
		position.y = H - R
		vel.y = -absf(vel.y) * 0.2
