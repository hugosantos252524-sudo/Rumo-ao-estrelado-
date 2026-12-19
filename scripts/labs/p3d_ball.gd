class_name P3DBall
extends Node3D
## PIXEL 3D GOAL LAB: bola 3D com física própria, simples e determinística.
## Gravidade e efeito lateral constante no voo (o mesmo modelo de P3DShot, então a mira bate);
## quica no chão, bate nas traves e no travessão, entra na rede (que amortece) e é desviada pelo goleiro.
## Passo fixo de 1/120 s chamado pelo laboratório, já com a câmera lenta aplicada.

signal event(kind: String, at: Vector3)    # "post", "goal", "out", "net", "keeper", "ground", "stop"

const R := 0.14              # um pouco maior que a real (0,11 m) para ler bem em baixa resolução
const POST_R := 0.06
const HALF := P3DShot.GOAL_HALF
const H := P3DShot.GOAL_H
const NET_DEPTH_TOP := 1.0
const NET_DEPTH_BOTTOM := 2.0
const GRASS_BOUNCE_KEEP := 0.8   # v26.8: fração da velocidade horizontal que sobra a cada quique

var vel := Vector3.ZERO
var curve := 0.0
var flying := false
var scored := false
var crossed := false         # já passou da linha do gol (dentro ou fora)
var touched := false         # já bateu em algo (efeito some)
var held_by: Node3D = null   # goleiro segurou a bola
var hold_offset := Vector3.ZERO
var t_flight := 0.0
var mesh: MeshInstance3D
var _shadow: MeshInstance3D
var _post_cool := 0.0

func _ready() -> void:
	mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2.0
	sm.radial_segments = 16    # Fase 8: mais redonda (era 10 x 6); ainda poucos triângulos
	sm.rings = 10
	mesh.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_texture = P3DArt.ball_tex()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.next_pass = P3DArt.outline_mat() if P3DArt.outline_on else null
	mesh.material_override = m
	add_child(mesh)
	_shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.36, 0.36)
	_shadow.mesh = pm
	var shm := StandardMaterial3D.new()
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.albedo_color = Color(0, 0, 0, 0.7)
	shm.albedo_texture = P3DArt.blob_tex()
	shm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_shadow.material_override = shm
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

func place(p: Vector3) -> void:
	position = p
	vel = Vector3.ZERO
	curve = 0.0
	flying = false
	scored = false
	crossed = false
	touched = false
	held_by = null
	t_flight = 0.0
	_sync_shadow()

func kick(v: Vector3, c: float) -> void:
	vel = v
	curve = c
	flying = true
	t_flight = 0.0

func speed() -> float:
	return vel.length()

func _sync_shadow() -> void:
	if _shadow:
		_shadow.global_position = Vector3(global_position.x, 0.011, global_position.z)
		_shadow.global_rotation = Vector3.ZERO
		_shadow.scale = Vector3.ONE * clampf(1.0 - (position.y - R) * 0.18, 0.4, 1.0)

## Um passo da física. keeper_pts: pontos de contato do goleiro [posição, raio] (mãos, corpo).
func step(dt: float, keeper_pts: Array = []) -> void:
	if held_by:
		global_position = held_by.global_position + hold_offset
		_sync_shadow()
		return
	if not flying: return
	t_flight += dt
	_post_cool = maxf(0.0, _post_cool - dt)
	var prev := position
	var acc := Vector3(0.0 if touched else curve, -P3DShot.G, 0.0)
	vel += acc * dt
	position += vel * dt
	# rolar/girar: eixo perpendicular ao movimento
	var hv := Vector3(vel.x, 0, vel.z)
	if hv.length() > 0.05:
		var axis := Vector3.UP.cross(hv.normalized()).normalized()
		mesh.rotate(axis, vel.length() / R * dt)
	# goleiro
	if not scored:
		for kp in keeper_pts:
			var c: Vector3 = kp[0]
			var rr: float = kp[1]
			var dvec := position - c
			if dvec.length() < R + rr:
				var n := dvec.normalized() if dvec.length() > 0.001 else Vector3(0, 0, 1)
				position = c + n * (R + rr + 0.005)
				touched = true
				event.emit("keeper", position)
				return
	# traves e travessão
	if _post_cool <= 0.0:
		for seg in [[Vector3(-HALF, 0, 0), Vector3(-HALF, H, 0)], [Vector3(HALF, 0, 0), Vector3(HALF, H, 0)], [Vector3(-HALF, H, 0), Vector3(HALF, H, 0)]]:
			var q := Geometry3D.get_closest_point_to_segment(position, seg[0], seg[1])
			var dv := position - q
			if dv.length() < R + POST_R:
				var n := dv.normalized() if dv.length() > 0.001 else Vector3(0, 0, 1)
				position = q + n * (R + POST_R + 0.005)
				var vn := vel.dot(n)
				if vn < 0.0: vel -= (1.0 + 0.62) * vn * n
				vel *= 0.85
				touched = true
				_post_cool = 0.08
				event.emit("post", q)
				break
	# linha do gol
	if not crossed and prev.z >= 0.0 and position.z < 0.0:
		crossed = true
		var k := prev.z / maxf(prev.z - position.z, 0.0001)
		var at := prev.lerp(position, k)
		if P3DShot.inside_frame(at, R):
			scored = true
			event.emit("goal", at)
		else:
			event.emit("out", at)
	# rede (só com a bola dentro do gol)
	if scored:
		var z_back := -NET_DEPTH_BOTTOM + (NET_DEPTH_BOTTOM - NET_DEPTH_TOP) * clampf(position.y / H, 0.0, 1.0)
		if position.z < z_back + R:
			position.z = z_back + R
			if vel.length() > 2.0: event.emit("net", position)
			vel = Vector3(vel.x * 0.25, vel.y * 0.3, absf(vel.z) * 0.12)
		if absf(position.x) > HALF - R:
			position.x = signf(position.x) * (HALF - R)
			vel.x *= -0.2
		if position.y > H - R:
			position.y = H - R
			vel.y = -absf(vel.y) * 0.2
	# chão
	if position.y < R:
		position.y = R
		if vel.y < -1.2:
			if not touched: event.emit("ground", position)
			vel.y = -vel.y * 0.52
			# v26.8: a grama segura a bola no quique (antes ela quicava sem perder nada, como num piso liso)
			vel.x *= GRASS_BOUNCE_KEEP
			vel.z *= GRASS_BOUNCE_KEEP
			touched = true
		else:
			vel.y = 0.0
		vel.x *= 1.0 - 1.6 * dt
		vel.z *= 1.0 - 1.6 * dt
		if Vector3(vel.x, 0, vel.z).length() < 0.25 and absf(vel.y) < 0.2:
			flying = false
			event.emit("stop", position)
	_sync_shadow()

## Goleiro encaixou: a bola vai junto das mãos.
func hold(by: Node3D, offset: Vector3) -> void:
	held_by = by
	hold_offset = offset
	flying = false
	vel = Vector3.ZERO
