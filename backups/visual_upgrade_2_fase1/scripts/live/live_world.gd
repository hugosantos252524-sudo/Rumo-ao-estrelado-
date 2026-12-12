class_name LiveWorld
extends P3DWorld
## v23.0 GAMEPLAY AO VIVO (Fase 1): o campo INTEIRO (105 x 68 m) a partir do estádio do laboratório 3D.
## O gol de ataque continua em z = 0 (o mesmo do P3DWorld, com a rede que estufa); o seu gol fica em
## z = LEN, virado para o outro lado. A outra metade do estádio é uma cópia girada da primeira: as
## mesmas malhas e a mesma torcida (nada recalculado, poucas chamadas de desenho a mais).
## Nada daqui decide jogo nem grava nada.

const LEN := 105.0
const WID := 68.0
const HW := WID * 0.5
var goal_b: Node3D
var _stad_b: Node3D
var _stad_src: Node3D

func _ready() -> void:
	super._ready()
	var ga := get_node_or_null("Gol") as Node3D
	if ga:
		goal_b = ga.duplicate() as Node3D
		goal_b.name = "GolB"
		goal_b.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, LEN))
		add_child(goal_b)
	_mirror_stadium()

## Gramado e linhas do campo inteiro (uma malha só para as linhas).
func _build_pitch() -> void:
	var g := MeshInstance3D.new()
	_grass = g
	g.name = "Gramado"
	var pm := PlaneMesh.new()
	pm.size = Vector2(96, 133)
	g.mesh = pm
	g.position = Vector3(0, 0, LEN * 0.5)
	g.material_override = P3DArt.tex_mat("grass_live", P3DArt.grass_tex(), Vector3(96.0 / 11.0, 133.0 / 11.0, 1))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.12
	for e in [[0.0, 1.0], [LEN, -1.0]]:
		_end_lines(st, float(e[0]), float(e[1]), w)
	P3DArt.ground_line(st, Vector3(-HW, 0, 0), Vector3(-HW, 0, LEN), w, WHITE)                  # laterais
	P3DArt.ground_line(st, Vector3(HW, 0, 0), Vector3(HW, 0, LEN), w, WHITE)
	P3DArt.ground_line(st, Vector3(-HW, 0, LEN * 0.5), Vector3(HW, 0, LEN * 0.5), w, WHITE)     # meio-campo
	P3DArt.ground_arc(st, Vector3(0, 0, LEN * 0.5), 9.15, 0.0, TAU, w, WHITE, 36)               # grande círculo
	P3DArt.ground_arc(st, Vector3(0, 0, LEN * 0.5), 0.16, 0.0, TAU, 0.32, WHITE, 8)             # marca do centro
	var lines := MeshInstance3D.new()
	lines.name = "Linhas"
	lines.mesh = st.commit()
	lines.material_override = P3DArt.vcol_mat(true)
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)

## Linhas de uma ponta do campo: z0 = linha de fundo, d = +1 (campo cresce para +Z) ou -1.
func _end_lines(st: SurfaceTool, z0: float, d: float, w: float) -> void:
	P3DArt.ground_line(st, Vector3(-HW, 0, z0), Vector3(HW, 0, z0), w, WHITE)
	for x in [-20.16, 20.16]:
		P3DArt.ground_line(st, Vector3(x, 0, z0), Vector3(x, 0, z0 + d * 16.5), w, WHITE)
	P3DArt.ground_line(st, Vector3(-20.16, 0, z0 + d * 16.5), Vector3(20.16, 0, z0 + d * 16.5), w, WHITE)
	for x in [-9.16, 9.16]:
		P3DArt.ground_line(st, Vector3(x, 0, z0), Vector3(x, 0, z0 + d * 5.5), w, WHITE)
	P3DArt.ground_line(st, Vector3(-9.16, 0, z0 + d * 5.5), Vector3(9.16, 0, z0 + d * 5.5), w, WHITE)
	var a0 := asin((16.5 - 11.0) / 9.15)
	var pen := Vector3(0, 0, z0 + d * 11.0)
	if d > 0.0: P3DArt.ground_arc(st, pen, 9.15, a0, PI - a0, w, WHITE, 18)
	else: P3DArt.ground_arc(st, pen, 9.15, PI + a0, TAU - a0, w, WHITE, 18)
	P3DArt.ground_arc(st, pen, 0.16, 0.0, TAU, 0.32, WHITE, 8)
	if d > 0.0:
		P3DArt.ground_arc(st, Vector3(-HW, 0, z0), 1.0, 0.0, PI * 0.5, w, WHITE, 6)
		P3DArt.ground_arc(st, Vector3(HW, 0, z0), 1.0, PI * 0.5, PI, w, WHITE, 6)
	else:
		P3DArt.ground_arc(st, Vector3(-HW, 0, z0), 1.0, PI * 1.5, TAU, w, WHITE, 6)
		P3DArt.ground_arc(st, Vector3(HW, 0, z0), 1.0, PI, PI * 1.5, w, WHITE, 6)

## Mudou o estádio (porte, cores): a metade de trás acompanha.
func _rebuild() -> void:
	super._rebuild()
	_mirror_stadium()

func _mirror_stadium() -> void:
	if _stad == null or _stad == _stad_src: return
	if is_instance_valid(_stad_b):
		remove_child(_stad_b)
		_stad_b.queue_free()
	_stad_src = _stad
	_stad_b = _stad.duplicate() as Node3D
	_stad_b.name = "EstadioB"
	_stad_b.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, LEN))
	add_child(_stad_b)
