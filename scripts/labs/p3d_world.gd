class_name P3DWorld
extends Node3D
## PIXEL 3D GOAL LAB: campo, gol com rede, estádio, torcida e luz noturna.
## Feito para celular intermediário: o que se repete vira UMA malha (linhas, arquibancadas, placas,
## torres) ou UM MultiMesh (torcida). São poucas chamadas de desenho para o estádio inteiro.
## Gol na linha z = 0, centrado em x = 0; o campo cresce para +Z (para o atacante).

const HALF := P3DShot.GOAL_HALF
const H := P3DShot.GOAL_H
const WHITE := Color("#f2f2ee")

var env: WorldEnvironment
var sun: DirectionalLight3D
var fill: DirectionalLight3D   # Visual Upgrade 2.0, Fase 6: luz de preenchimento suave (sem sombra)
var crowd: MultiMeshInstance3D
var crowd_mat: ShaderMaterial
var crowd_total := 0
var net: MeshInstance3D
var _net_mesh: ImmediateMesh
var _net_mat: StandardMaterial3D
var _net_t := 0.0
var _net_at := Vector3.ZERO
var _net_amp := 0.0
## Fase 9 (Visual Upgrade 2.0): a rede do fundo é uma grade de molas (deslocamento para trás em cada
## nó). O impacto empurra os nós perto da bola, o movimento passa para os vizinhos e para sozinho.
const NET_NU := 18            # vãos na largura (19 nós)
const NET_NV := 7             # vãos na altura (8 nós)
const NET_C2 := 45.0          # rigidez entre vizinhos (m²/s²)
const NET_K := 18.0           # mola de volta ao lugar (1/s²)
const NET_DAMP := 3.2         # amortecimento (1/s)
const NET_SUB := 1.0 / 120.0  # passo da simulação
var _net_d := PackedFloat32Array()     # deslocamento de cada nó (m, para trás)
var _net_v := PackedFloat32Array()     # velocidade de cada nó
var _net_acc := 0.0
var net_sim_steps := 0                 # passos simulados (os testes conferem que a rede para)
var flares: Array[Sprite3D] = []
var excite := 0.2
var _excite_to := 0.2
## v22.7 (Fase 05): atmosfera do jogo. Porte do estádio, horário, clima e as cores das torcidas vêm
## da partida (MatchEngine.weather / night / kick, competição e fase): nada disso é sorteado aqui.
const ATMOS_DEFAULT := {"tier": "medio", "time": "noite", "weather": "sol", "home": [], "away": [], "screen": "", "home_name": ""}
const TIERS := ["pequeno", "medio", "grande", "final"]
var atmos: Dictionary = ATMOS_DEFAULT.duplicate(true)
var _stad: Node3D
var _grass: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _screen_lbl: Label3D
var flags: MultiMeshInstance3D
var flag_mat: ShaderMaterial
var rain: CPUParticles3D
var cam_flashes: CPUParticles3D   # v22.8: flashes de câmera na torcida (pontos da própria arquibancada)
var fireworks: Array[CPUParticles3D] = []
var _prof: Dictionary = {}
var _fw_t := -1.0
var _fw_next := 0
var _built_key := ""
var _sky_key := ""

func _ready() -> void:
	_build_env()
	_build_pitch()
	_build_goal()
	_rebuild()
	_apply_sky()
	_draw_net()
	_share_sun_shadows()

## Fase 6: cor e força do preenchimento por horário (frio à noite, céu de dia, lilás contra o laranja da tarde)
const FILL_COLORS := {"noite": Color("#7286c8"), "dia": Color("#bcd4ff"), "tarde": Color("#9a8ad8")}
const FILL_ENERGY := {"noite": 0.30, "dia": 0.22, "tarde": 0.32}

func _build_env() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#060914")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#3a4668")
	e.ambient_light_energy = 0.75
	e.fog_enabled = true
	e.fog_light_color = Color("#0b1022")
	e.fog_density = 0.008
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.name = "Refletores"
	sun.light_color = Color("#e8eeff")
	sun.light_energy = 1.05
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(28), 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 36.0
	sun.shadow_blur = 0.0
	add_child(sun)
	# preenchimento: vem do lado oposto ao refletor, fraco e sem sombra, para o lado escuro
	# dos jogadores não virar uma mancha preta (custa quase nada: luz direcional sem sombra)
	fill = DirectionalLight3D.new()
	fill.name = "Preenchimento"
	fill.light_color = FILL_COLORS.noite
	fill.light_energy = FILL_ENERGY.noite
	fill.light_specular = 0.0
	fill.shadow_enabled = false
	fill.rotation = Vector3(deg_to_rad(-34), deg_to_rad(28) + PI, 0)
	add_child(fill)

func _build_pitch() -> void:
	var g := MeshInstance3D.new()
	_grass = g
	g.name = "Gramado"
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 72)
	g.mesh = pm
	g.position = Vector3(0, 0, 26)
	g.material_override = P3DArt.tex_mat("grass", P3DArt.grass_tex(), P3DArt.grass_uv(80.0, 72.0))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	# linhas: uma malha só
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.12
	P3DArt.ground_line(st, Vector3(-34, 0, 0), Vector3(34, 0, 0), w, WHITE)                    # linha de fundo
	P3DArt.ground_line(st, Vector3(-20.16, 0, 0), Vector3(-20.16, 0, 16.5), w, WHITE)          # grande área
	P3DArt.ground_line(st, Vector3(20.16, 0, 0), Vector3(20.16, 0, 16.5), w, WHITE)
	P3DArt.ground_line(st, Vector3(-20.16, 0, 16.5), Vector3(20.16, 0, 16.5), w, WHITE)
	P3DArt.ground_line(st, Vector3(-9.16, 0, 0), Vector3(-9.16, 0, 5.5), w, WHITE)             # pequena área
	P3DArt.ground_line(st, Vector3(9.16, 0, 0), Vector3(9.16, 0, 5.5), w, WHITE)
	P3DArt.ground_line(st, Vector3(-9.16, 0, 5.5), Vector3(9.16, 0, 5.5), w, WHITE)
	# meia-lua: arco de raio 9,15 em volta da marca do pênalti, só a parte fora da área
	var a0 := asin((16.5 - 11.0) / 9.15)
	P3DArt.ground_arc(st, Vector3(0, 0, 11.0), 9.15, a0, PI - a0, w, WHITE, 18)
	P3DArt.ground_arc(st, Vector3(0, 0, 11.0), 0.16, 0.0, TAU, 0.32, WHITE, 8)                 # marca do pênalti
	P3DArt.ground_arc(st, Vector3(-34, 0, 0), 1.0, 0.0, PI * 0.5, w, WHITE, 6)                 # escanteios
	P3DArt.ground_arc(st, Vector3(34, 0, 0), 1.0, PI * 0.5, PI, w, WHITE, 6)
	P3DArt.ground_line(st, Vector3(-34, 0, 0), Vector3(-34, 0, 60), w, WHITE)                  # laterais
	P3DArt.ground_line(st, Vector3(34, 0, 0), Vector3(34, 0, 60), w, WHITE)
	var lines := MeshInstance3D.new()
	lines.name = "Linhas"
	lines.mesh = st.commit()
	lines.material_override = P3DArt.line_mat()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)

func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c

func _build_goal() -> void:
	var frame := Node3D.new()
	frame.name = "Gol"
	add_child(frame)
	var wm := P3DArt.mat(WHITE, true)
	for x in [-HALF, HALF]:
		var p := MeshInstance3D.new()
		p.mesh = _cyl(0.06, H + 0.06)
		p.position = Vector3(x, (H + 0.06) * 0.5, 0)
		p.material_override = wm
		frame.add_child(p)
	var bar := MeshInstance3D.new()
	bar.mesh = _cyl(0.06, HALF * 2.0 + 0.12)
	bar.rotation = Vector3(0, 0, PI * 0.5)
	bar.position = Vector3(0, H, 0)
	bar.material_override = wm
	frame.add_child(bar)
	# suportes de trás (finos, cinza)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gc := Color("#9aa0a8")
	for x in [-HALF, HALF]:
		P3DArt.box(st, Transform3D(Basis(), Vector3(x, H, -P3DBall.NET_DEPTH_TOP * 0.5)), Vector3(0.05, 0.05, P3DBall.NET_DEPTH_TOP), gc)
		var top := Vector3(x, H, -P3DBall.NET_DEPTH_TOP)
		var bot := Vector3(x, 0.03, -P3DBall.NET_DEPTH_BOTTOM)
		var mid := (top + bot) * 0.5
		var b := Basis.looking_at((top - bot).normalized(), Vector3(1, 0, 0))
		P3DArt.box(st, Transform3D(b, mid), Vector3(0.05, 0.05, (top - bot).length()), gc)
		P3DArt.box(st, Transform3D(Basis(), Vector3(x, 0.03, -P3DBall.NET_DEPTH_BOTTOM * 0.5)), Vector3(0.05, 0.05, P3DBall.NET_DEPTH_BOTTOM), gc)
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.03, -P3DBall.NET_DEPTH_BOTTOM)), Vector3(HALF * 2.0, 0.05, 0.05), gc)
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, H, -P3DBall.NET_DEPTH_TOP)), Vector3(HALF * 2.0, 0.05, 0.05), gc)
	var sup := MeshInstance3D.new()
	sup.mesh = st.commit()
	sup.material_override = P3DArt.vcol_mat()
	frame.add_child(sup)
	# rede: linhas (ImmediateMesh), redesenhada só quando a bola bate nela
	_net_mesh = ImmediateMesh.new()
	net = MeshInstance3D.new()
	net.name = "Rede"
	net.mesh = _net_mesh
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_net_mat = StandardMaterial3D.new()
	_net_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_net_mat.albedo_color = Color(0.92, 0.92, 0.95, 0.85)
	_net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frame.add_child(net)

## Ponto da rede de trás (u: 0..1 de uma trave à outra, v: 0..1 de baixo para cima), já deformado.
func _back(u: float, v: float) -> Vector3:
	var p := Vector3(lerpf(-HALF, HALF, u), v * H, lerpf(-P3DBall.NET_DEPTH_BOTTOM, -P3DBall.NET_DEPTH_TOP, v))
	return p + _bulge(p)

func _roof(u: float, w: float) -> Vector3:
	var p := Vector3(lerpf(-HALF, HALF, u), H, -w * P3DBall.NET_DEPTH_TOP)
	return p + _bulge(p) * 0.4

func _side(sx: float, w: float, v: float) -> Vector3:
	var back_z := lerpf(-P3DBall.NET_DEPTH_BOTTOM, -P3DBall.NET_DEPTH_TOP, v)
	var p := Vector3(sx, v * H, back_z * w)
	return p + _bulge(p) * 0.5

func _bulge(p: Vector3) -> Vector3:
	if _net_amp <= 0.0 or _net_d.is_empty(): return Vector3.ZERO
	return Vector3(0, 0, -net_disp_at(p.x, p.y))

## Deslocamento da rede (m) no ponto (x, y) do fundo, interpolado entre os nós.
func net_disp_at(x: float, y: float) -> float:
	if _net_d.is_empty(): return 0.0
	var fu := clampf((x + HALF) / (HALF * 2.0), 0.0, 1.0) * NET_NU
	var fv := clampf(y / H, 0.0, 1.0) * NET_NV
	var i := mini(int(fu), NET_NU - 1)
	var k := mini(int(fv), NET_NV - 1)
	var a := fu - i
	var b := fv - k
	var w := NET_NU + 1
	return lerpf(lerpf(_net_d[k * w + i], _net_d[k * w + i + 1], a), lerpf(_net_d[(k + 1) * w + i], _net_d[(k + 1) * w + i + 1], a), b)

## Maior deslocamento atual da rede (m).
func net_peak() -> float:
	var m := 0.0
	for x in _net_d: m = maxf(m, absf(x))
	return m

func _net_sim(dt: float) -> void:
	var w := NET_NU + 1
	var du := HALF * 2.0 / NET_NU
	var dv := H / NET_NV
	var cu := NET_C2 / (du * du)
	var cv := NET_C2 / (dv * dv)
	_net_acc += dt
	var energy := 0.0
	while _net_acc >= NET_SUB:
		_net_acc -= NET_SUB
		net_sim_steps += 1
		energy = 0.0
		for k in NET_NV + 1:
			for i in NET_NU + 1:
				var n := k * w + i
				# presa nas traves e no chão; a borda de cima segue o teto (livre)
				if i == 0 or i == NET_NU or k == 0:
					_net_v[n] = 0.0
					continue
				var d := _net_d[n]
				var up := _net_d[n + w] if k < NET_NV else d
				var lap := cu * (_net_d[n - 1] + _net_d[n + 1] - 2.0 * d) + cv * (_net_d[n - w] + up - 2.0 * d)
				_net_v[n] += (lap - NET_K * d - NET_DAMP * _net_v[n]) * NET_SUB
		for n in _net_d.size():
			_net_d[n] = clampf(_net_d[n] + _net_v[n] * NET_SUB, -0.25, 0.9)
			energy = maxf(energy, absf(_net_d[n]) + absf(_net_v[n]) * 0.05)
	if energy < 0.006 and _net_t > 0.5:
		_net_d.fill(0.0)
		_net_v.fill(0.0)
		_net_amp = 0.0

func _draw_net() -> void:
	_net_mesh.clear_surfaces()
	_net_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _net_mat)
	var nu := 18
	var nv := 7
	for i in nu + 1:
		var u := float(i) / nu
		for k in nv:
			_net_mesh.surface_add_vertex(_back(u, float(k) / nv))
			_net_mesh.surface_add_vertex(_back(u, float(k + 1) / nv))
		for k in 3:
			_net_mesh.surface_add_vertex(_roof(u, float(k) / 3))
			_net_mesh.surface_add_vertex(_roof(u, float(k + 1) / 3))
	for k in nv + 1:
		var v := float(k) / nv
		for i in nu:
			_net_mesh.surface_add_vertex(_back(float(i) / nu, v))
			_net_mesh.surface_add_vertex(_back(float(i + 1) / nu, v))
	for k in 4:
		for i in nu:
			_net_mesh.surface_add_vertex(_roof(float(i) / nu, float(k) / 3))
			_net_mesh.surface_add_vertex(_roof(float(i + 1) / nu, float(k) / 3))
	for sx in [-HALF, HALF]:
		for k in nv + 1:
			var v := float(k) / nv
			for w in 4:
				_net_mesh.surface_add_vertex(_side(sx, float(w) / 4, v))
				_net_mesh.surface_add_vertex(_side(sx, float(w + 1) / 4, v))
		for w in 5:
			for k in nv:
				_net_mesh.surface_add_vertex(_side(sx, float(w) / 4, float(k) / nv))
				_net_mesh.surface_add_vertex(_side(sx, float(w) / 4, float(k + 1) / nv))
	_net_mesh.surface_end()

## A bola estufou a rede em `at` com força `amp` (m).
func net_hit(at: Vector3, amp: float) -> void:
	_net_at = at
	_net_amp = clampf(amp, 0.1, 0.7)
	_net_t = 0.0
	var w := NET_NU + 1
	if _net_d.size() != w * (NET_NV + 1):
		_net_d.resize(w * (NET_NV + 1))
		_net_v.resize(w * (NET_NV + 1))
		_net_d.fill(0.0)
		_net_v.fill(0.0)
	# o impacto dá velocidade aos nós perto da bola (mais forte no centro do toque)
	for k in NET_NV + 1:
		for i in NET_NU + 1:
			var p := Vector2(lerpf(-HALF, HALF, float(i) / NET_NU), float(k) / NET_NV * H)
			var g := exp(-p.distance_squared_to(Vector2(at.x, at.y)) / 0.35)
			if g > 0.01: _net_v[k * w + i] += _net_amp * 16.0 * g

func step(dt: float) -> void:
	if _net_amp > 0.0:
		_net_t += dt
		_net_sim(dt)
		if _net_t > 3.0:    # garantia: nunca fica balançando para sempre
			_net_amp = 0.0
			_net_d.fill(0.0)
			_net_v.fill(0.0)
		_draw_net()
	excite = move_toward(excite, _excite_to, dt * 1.5)
	if crowd_mat: crowd_mat.set_shader_parameter("excite", excite)
	# v22.8: flashes de câmera na arquibancada quando a torcida se empolga
	if cam_flashes: cam_flashes.emitting = excite > 0.55 and bool(_prof.get("flares", true))
	if flag_mat: flag_mat.set_shader_parameter("excite", excite)
	# a chuva acompanha a câmera (a caixa de emissão é menor que o campo)
	if rain and rain.visible and is_inside_tree():
		AudioManager.keep_rain()      # v22.8: som da chuva só enquanto a cena com chuva está rodando
		var cam := get_viewport().get_camera_3d()
		if cam:
			var fw := -cam.global_transform.basis.z
			fw.y = 0.0
			rain.global_position = cam.global_position + fw.normalized() * 9.0 + Vector3(0, 9.0, 0)
	if _fw_t >= 0.0:
		while _fw_next < fireworks.size() and _fw_t >= 0.35 * _fw_next:
			if is_instance_valid(fireworks[_fw_next]):
				fireworks[_fw_next].restart()
				if _fw_next % 2 == 0: AudioManager.sfx("firework")   # um estouro a cada dois (não embola)
			_fw_next += 1
		_fw_t += dt
		if _fw_next >= fireworks.size(): _fw_t = -1.0

func set_excite(v: float) -> void:
	_excite_to = clampf(v, 0.0, 1.0)
	if v >= 0.99 and String(atmos.tier) == "final": launch_fireworks()

## Fogos de artifício (só no estádio da final). Não faz nada nos outros portes.
func launch_fireworks() -> void:
	if fireworks.is_empty() or not bool(_prof.get("flares", true)): return
	_fw_t = 0.0
	_fw_next = 0

## --- estádio (v22.7, Fase 05: quatro portes) ---
## pequeno: base e sub-20 (uma arquibancada baixa, árvores, postes) · medio: ligas (o estádio de antes)
## grande: competições importantes (dois anéis, cobertura, telão) · final: o grande + faixas e fogos.

## Muda porte, horário, clima e torcida. Geometria só é refeita quando o porte ou as cores mudam.
func set_atmosphere(a: Dictionary) -> void:
	var na: Dictionary = ATMOS_DEFAULT.duplicate(true)
	na.merge(a, true)
	if not TIERS.has(String(na.tier)): na.tier = "medio"
	if not ["dia", "tarde", "noite"].has(String(na.time)): na.time = "noite"
	if not ["sol", "nublado", "chuva", "calor"].has(String(na.weather)): na.weather = "sol"
	atmos = na
	if _stad == null: return   # antes do _ready: ele monta com estes valores
	_rebuild()
	_apply_sky()
	if not _prof.is_empty(): apply_profile(_prof)

func _key() -> String:
	return "%s|%s|%s" % [atmos.tier, str(atmos.home), str(atmos.away)]

func _rebuild() -> void:
	var k := _key()
	if _stad != null and k == _built_key:
		_set_screen()
		return
	_built_key = k
	if _stad != null:
		remove_child(_stad)
		_stad.queue_free()
	flares.clear()
	fireworks.clear()
	_fw_t = -1.0
	_screen_lbl = null
	crowd = null
	flags = null
	cam_flashes = null
	_stad = Node3D.new()
	_stad.name = "Estadio"
	add_child(_stad)
	_build_stadium()
	_set_screen()

## Visual Upgrade 2.0, Fase 5: profundidade nas arquibancadas.
##  - fileiras de trás um pouco mais escuras (sombra da cobertura / distância);
##  - escadas de acesso (corredores mais claros, sem torcida) a cada AISLE metros;
##  - mureta na frente com faixa na cor do clube da casa e parede no fundo.
const AISLE := 12.0

func _accent() -> Color:
	var h: Array = atmos.home as Array
	return _col(h[0] if h.size() > 0 else null, Color("#c4182c"))

func _in_aisle(v: float, a: float, b: float) -> bool:
	var mid := (a + b) * 0.5
	var k := roundf((v - mid) / AISLE)
	return absf(v - (mid + k * AISLE)) < 0.7 and absf(k) >= 1.0 and absf(v - a) > 2.0 and absf(v - b) > 2.0

## Arquibancada atrás do gol: `rows` degraus indo para -Z a partir de z0, de x0 a x1.
func _stand_back(st: SurfaceTool, spots: Array, rows: int, x0: float, x1: float, z0: float, y0: float, gap := 0.62, sc := 1.0) -> void:
	var concrete := Color("#262b38")
	var step_c := Color("#1d2130")
	var stair := Color("#3b4152")
	var mid := (x0 + x1) * 0.5
	for i in rows:
		var z := z0 - i * 1.1
		var top := y0 + 0.8 + i * 0.75
		var c: Color = (step_c if i % 2 else concrete).darkened(0.035 * i)
		P3DArt.box(st, Transform3D(Basis(), Vector3(mid, top * 0.5, z)), Vector3(x1 - x0, top, 1.1), c)
		var k := 1.0
		while mid + k * AISLE < x1 - 2.0:
			for sgn in [-1.0, 1.0]:
				P3DArt.box(st, Transform3D(Basis(), Vector3(mid + sgn * k * AISLE, top * 0.5 + 0.03, z)), Vector3(1.2, top + 0.06, 1.12), stair.darkened(0.03 * i))
			k += 1.0
		var x := x0 + 1.0
		while x < x1 - 1.0:
			if not _in_aisle(x, x0, x1): spots.append([Vector3(x, top + 0.25 * sc, z), 0.0, sc])
			x += gap
	var front := z0 + 0.7
	P3DArt.box(st, Transform3D(Basis(), Vector3(mid, y0 + 0.55, front)), Vector3(x1 - x0, 1.1, 0.25), Color("#151821"))
	P3DArt.box(st, Transform3D(Basis(), Vector3(mid, y0 + 1.1, front + 0.01)), Vector3(x1 - x0, 0.16, 0.27), _accent())
	var back_top := y0 + 0.8 + (rows - 1) * 0.75 + 1.6
	P3DArt.box(st, Transform3D(Basis(), Vector3(mid, back_top * 0.5, z0 - rows * 1.1 + 0.4)), Vector3(x1 - x0, back_top, 0.3), Color("#141720"))
	
## Arquibancada lateral (sx = -1 esquerda, +1 direita), degraus indo para fora a partir de x_in.
func _stand_side(st: SurfaceTool, spots: Array, sx: float, rows: int, x_in: float, za: float, zb: float, y0: float, gap := 0.62, sc := 1.0) -> void:
	var concrete := Color("#262b38")
	var step_c := Color("#1d2130")
	var stair := Color("#3b4152")
	var mid := (za + zb) * 0.5
	for i in rows:
		var x: float = sx * (x_in + i * 1.1)
		var top := y0 + 0.8 + i * 0.75
		var c: Color = (step_c if i % 2 else concrete).darkened(0.035 * i)
		P3DArt.box(st, Transform3D(Basis(), Vector3(x, top * 0.5, mid)), Vector3(1.1, top, zb - za), c)
		var k := 1.0
		while mid + k * AISLE < zb - 2.0:
			for sgn in [-1.0, 1.0]:
				if mid + sgn * k * AISLE > za + 2.0:
					P3DArt.box(st, Transform3D(Basis(), Vector3(x, top * 0.5 + 0.03, mid + sgn * k * AISLE)), Vector3(1.12, top + 0.06, 1.2), stair.darkened(0.03 * i))
			k += 1.0
		var z := za + 1.0
		while z < zb - 1.0:
			if not _in_aisle(z, za, zb): spots.append([Vector3(x, top + 0.25 * sc, z), -sx * PI * 0.5, sc])
			z += gap
	var fx: float = sx * (x_in - 0.7)
	P3DArt.box(st, Transform3D(Basis(), Vector3(fx, y0 + 0.55, mid)), Vector3(0.25, 1.1, zb - za), Color("#151821"))
	P3DArt.box(st, Transform3D(Basis(), Vector3(fx - sx * 0.01, y0 + 1.1, mid)), Vector3(0.27, 0.16, zb - za), _accent())
	var back_top := y0 + 0.8 + (rows - 1) * 0.75 + 1.6
	P3DArt.box(st, Transform3D(Basis(), Vector3(sx * (x_in + rows * 1.1 - 0.4), back_top * 0.5, mid)), Vector3(0.3, back_top, zb - za), Color("#141720"))

func _tree(st: SurfaceTool, p: Vector3, h: float) -> void:
	P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, h * 0.25, 0)), Vector3(0.5, h * 0.5, 0.5), Color("#4a3426"))
	P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, h * 0.62, 0)), Vector3(h * 0.55, h * 0.42, h * 0.55), Color("#24572f"))
	P3DArt.box(st, Transform3D(Basis(), p + Vector3(0.2, h * 0.92, -0.1)), Vector3(h * 0.36, h * 0.26, h * 0.36), Color("#2f6b3a"))

func _build_stadium() -> void:
	var tier := String(atmos.tier)
	var big := tier == "grande" or tier == "final"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array = []
	var lamps: Array = []     # [posição, tamanho, deslocamento do brilho]
	var dark := Color("#3a3f4c")
	match tier:
		"pequeno":
			_stand_back(st, spots, 3, -18.0, 18.0, -7.0, 0.0)
			_stand_side(st, spots, -1.0, 3, 38.0, 4.0, 40.0, 0.0)
			# cobertura simples de zinco sobre a arquibancada de trás
			P3DArt.box(st, Transform3D(Basis(), Vector3(0, 4.9, -8.2)), Vector3(37, 0.25, 4.2), Color("#5a2a2e"))
			for x in [-17.5, -6.0, 6.0, 17.5]:
				P3DArt.box(st, Transform3D(Basis(), Vector3(x, 2.45, -10.0)), Vector3(0.25, 4.9, 0.25), dark)
			# alambrado do outro lado e árvores em volta
			P3DArt.box(st, Transform3D(Basis(), Vector3(37.5, 0.7, 22)), Vector3(0.12, 1.4, 56), Color("#8c939e"))
			P3DArt.box(st, Transform3D(Basis(), Vector3(-37.0, 0.7, -3.5)), Vector3(0.12, 1.4, 14), Color("#8c939e"))
			var r := RandomNumberGenerator.new()
			r.seed = 5501
			var x := -44.0
			while x < 44.0:
				if absf(x) > 19.5: _tree(st, Vector3(x, 0, -6.5 - r.randf() * 3.0), 5.0 + r.randf() * 2.5)
				_tree(st, Vector3(x + 1.5, 0, -12.5 - r.randf() * 3.0), 6.0 + r.randf() * 3.0)
				x += 3.4 + r.randf() * 1.6
			var z := -2.0
			while z < 56.0:
				_tree(st, Vector3(41.0 + r.randf() * 3.0, 0, z), 5.5 + r.randf() * 2.5)
				z += 3.6 + r.randf() * 1.8
			# postes baixos de luz
			for p in [Vector3(-24, 0, -9), Vector3(24, 0, -9), Vector3(-38, 0, 36), Vector3(38, 0, 36)]:
				P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, 7, 0)), Vector3(0.4, 14, 0.4), dark)
				lamps.append([p + Vector3(0, 14.2, 0.3 if p.z < 0 else -0.3), Vector3(2.4, 1.3, 0.1), Vector3(0, 0, 0.4 if p.z < 0 else -0.4)])
		"medio":
			_stand_back(st, spots, 6, -35.0, 35.0, -7.0, 0.0)
			for sx in [-1.0, 1.0]: _stand_side(st, spots, sx, 6, 38.0, -4.0, 48.0, 0.0)
			for p in [Vector3(-30, 0, -11), Vector3(30, 0, -11), Vector3(-41, 0, 34), Vector3(41, 0, 34)]:
				P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, 11, 0)), Vector3(0.7, 22, 0.7), dark)
				P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, 22.4, 0)), Vector3(4.2, 2.6, 0.5), Color("#4a4f5c"))
				lamps.append([p + Vector3(0, 22.4, 0.3), Vector3(3.8, 2.2, 0.1), Vector3(0, 0, 0.4 if p.z < 0 else -0.4)])
		_:
			# dois anéis: o de baixo colado no campo, o de cima recuado e mais alto (gente mais espaçada lá)
			_stand_back(st, spots, 6, -40.0, 40.0, -7.0, 0.0)
			_stand_back(st, spots, 6, -44.0, 44.0, -14.6, 5.0, 0.86, 1.25)
			for sx in [-1.0, 1.0]:
				_stand_side(st, spots, sx, 6, 38.0, -6.0, 52.0, 0.0)
				_stand_side(st, spots, sx, 5, 45.6, -8.0, 54.0, 5.0, 0.86, 1.25)
			# faixa de concreto entre os anéis e cobertura
			P3DArt.box(st, Transform3D(Basis(), Vector3(0, 5.2, -13.6)), Vector3(88, 0.9, 0.5), Color("#c4182c") if tier == "final" else Color("#14204a"))
			P3DArt.box(st, Transform3D(Basis(), Vector3(0, 17.4, -17.5)), Vector3(96, 0.6, 13), Color("#2a2f3c"))
			for sx in [-1.0, 1.0]:
				P3DArt.box(st, Transform3D(Basis(), Vector3(sx * 50.5, 16.2, 23)), Vector3(12, 0.6, 64), Color("#2a2f3c"))
				P3DArt.box(st, Transform3D(Basis(), Vector3(sx * 45.2, 5.2, 23)), Vector3(0.5, 0.9, 62), Color("#c4182c") if tier == "final" else Color("#14204a"))
			# telão atrás do gol, em cima do anel superior
			P3DArt.box(st, Transform3D(Basis(), Vector3(0, 13.4, -21.4)), Vector3(14.2, 6.2, 0.5), Color("#101218"))
			for x in [-5.5, 5.5]:
				P3DArt.box(st, Transform3D(Basis(), Vector3(x, 15.4, -22.0)), Vector3(0.4, 4.0, 0.4), dark)
			# fileira de refletores na borda da cobertura (sem torres)
			for i in 13:
				lamps.append([Vector3(-42 + i * 7.0, 16.85, -11.2), Vector3(3.2, 0.7, 0.1), Vector3(0, -0.2, 0.5)])
			for sx in [-1.0, 1.0]:
				for i in 6:
					lamps.append([Vector3(sx * 44.6, 15.65, -2 + i * 10.0), Vector3(0.1, 0.7, 3.2), Vector3(-sx * 0.5, -0.2, 0)])
	# placas de publicidade (sem marcas reais: só o estúdio e o jogo)
	var boards := [Color("#c4182c"), Color("#14204a"), Color("#ffd21f"), Color("#14204a")]
	var nb := 6 if tier == "pequeno" else (8 if tier == "medio" else 10)
	var bx0 := -float(nb) * 4.0 + 4.0
	# Fase 5: moldura escura contínua atrás das placas e placas também nas laterais (sem texto)
	P3DArt.box(st, Transform3D(Basis(), Vector3(bx0 + (nb - 1) * 4.0, 0.5, -4.34)), Vector3(nb * 8.0 + 0.3, 1.08, 0.12), Color("#0b0d13"))
	for i in nb:
		P3DArt.box(st, Transform3D(Basis(), Vector3(bx0 + i * 8, 0.45, -4.2)), Vector3(7.8, 0.9, 0.2), boards[i % 4])
		P3DArt.box(st, Transform3D(Basis(), Vector3(bx0 + i * 8, 0.93, -4.2)), Vector3(7.8, 0.06, 0.22), (boards[i % 4] as Color).lightened(0.35))
	if tier != "pequeno":
		for sx in [-1.0, 1.0]:
			var zz := -1.0
			var j := 0
			while zz < 34.0:
				P3DArt.box(st, Transform3D(Basis(), Vector3(sx * 35.6, 0.45, zz + 3.9)), Vector3(0.2, 0.9, 7.8), boards[(j + 1) % 4])
				P3DArt.box(st, Transform3D(Basis(), Vector3(sx * 35.6, 0.93, zz + 3.9)), Vector3(0.22, 0.06, 7.8), (boards[(j + 1) % 4] as Color).lightened(0.35))
				zz += 8.0
				j += 1
	# Fase 5: moldura escura atrás de cada refletor (as lâmpadas vão na malha "Refletores")
	for l in lamps:
		var fsz: Vector3 = l[1]
		var back: Vector3 = -(l[2] as Vector3).normalized() * 0.12
		P3DArt.box(st, Transform3D(Basis(), (l[0] as Vector3) + back), fsz + Vector3(0.3 if fsz.x > 0.2 else 0.12, 0.3, 0.3 if fsz.z > 0.2 else 0.12), Color("#1e2129"))
	var stad := MeshInstance3D.new()
	stad.name = "Arquibancadas"
	stad.mesh = st.commit()
	stad.material_override = P3DArt.vcol_mat()
	stad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stad.add_child(stad)
	# painéis dos refletores (brilho sem luz de verdade); de dia ficam apagados
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.albedo_color = Color("#fff6d8")
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Fase 5: cada refletor é uma moldura escura com lâmpadas separadas (antes: um painel liso)
	for l in lamps:
		var sz: Vector3 = l[1]
		var along_x := sz.x >= sz.z
		var long := sz.x if along_x else sz.z
		var cols := maxi(2, roundi(long / 0.8))
		var rws := maxi(1, roundi(sz.y / 0.65))
		for ci in cols:
			for ri in rws:
				var u := (ci + 0.5) / cols * long - long * 0.5
				var v := (ri + 0.5) / rws * sz.y - sz.y * 0.5
				var off := Vector3(u, v, 0) if along_x else Vector3(0, v, u)
				var cs := Vector3(long / cols * 0.72, sz.y / rws * 0.66, 0.12) if along_x else Vector3(0.12, sz.y / rws * 0.66, long / cols * 0.72)
				P3DArt.box(lst, Transform3D(Basis(), (l[0] as Vector3) + off), cs, Color.WHITE)
	var lm := MeshInstance3D.new()
	lm.name = "Refletores"
	lm.mesh = lst.commit()
	lm.material_override = _lamp_mat
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stad.add_child(lm)
	var step_f := 1 if lamps.size() <= 4 else 3
	for i in range(0, lamps.size(), step_f):
		var l: Array = lamps[i]
		var f := Sprite3D.new()
		f.texture = P3DArt.blob_tex(true)
		f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		f.pixel_size = 0.6 if tier != "pequeno" else 0.42   # Fase 5: brilho menor, o refletor aparece
		f.modulate = Color(1.0, 0.95, 0.8, 0.55)
		f.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		f.shaded = false
		f.position = (l[0] as Vector3) + (l[2] as Vector3)
		_stad.add_child(f)
		flares.append(f)
	var texts := ["HUGO GAME STUDIO", "RUMO AO ESTRELATO", "HUGO GAME STUDIO", "RUMO AO ESTRELATO"]
	for i in nb:
		var lb := Label3D.new()
		lb.text = texts[i % 4]
		lb.font_size = 40
		lb.pixel_size = 0.012
		lb.outline_size = 0
		lb.shaded = false
		lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		lb.modulate = Color("#14204a") if i % 4 == 2 else Color("#ffffff")
		lb.position = Vector3(bx0 + i * 8, 0.45, -4.09)
		_stad.add_child(lb)
	if big:
		_screen_lbl = Label3D.new()
		_screen_lbl.name = "Telao"
		_screen_lbl.font_size = 64
		_screen_lbl.pixel_size = 0.03
		_screen_lbl.outline_size = 0
		_screen_lbl.shaded = false
		_screen_lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_screen_lbl.modulate = Color("#ffd21f")
		_screen_lbl.width = 420.0
		_screen_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_screen_lbl.position = Vector3(0, 13.4, -21.1)
		_stad.add_child(_screen_lbl)
	if tier == "final":
		for p in [Vector3(-26, 6.0, -13.3), Vector3(26, 6.0, -13.3)]:
			var fl := Label3D.new()
			fl.text = "FINAL"
			fl.font_size = 96
			fl.pixel_size = 0.03
			fl.outline_size = 0
			fl.shaded = false
			fl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fl.modulate = Color("#ffd21f")
			fl.position = p
			_stad.add_child(fl)
		for p in [Vector3(-30, 18.5, -12), Vector3(30, 18.5, -12), Vector3(-47, 17.0, 26), Vector3(47, 17.0, 26), Vector3(0, 19.5, -13)]:
			fireworks.append(_firework(p))
	_build_crowd(spots, tier)
	_build_flags(spots, tier)

## Uma explosão de fogos: partículas de CPU (funcionam igual no Compatibility de todo aparelho).
func _firework(p: Vector3) -> CPUParticles3D:
	var fw := CPUParticles3D.new()
	fw.name = "Fogos"
	fw.position = p
	fw.emitting = false
	fw.one_shot = true
	fw.amount = 56
	fw.lifetime = 1.5
	fw.explosiveness = 0.95
	fw.direction = Vector3.UP
	fw.spread = 180.0
	fw.initial_velocity_min = 5.0
	fw.initial_velocity_max = 8.5
	fw.gravity = Vector3(0, -3.5, 0)
	fw.damping_min = 1.2
	fw.damping_max = 2.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.35, 0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = m
	fw.mesh = qm
	var gr := Gradient.new()
	var cols := [Color("#ffd21f"), Color("#ff4d5e"), Color("#ffffff"), Color("#6fd0ff")]
	var c: Color = cols[fireworks.size() % cols.size()]
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(c.r, c.g, c.b, 0.0))
	gr.add_point(0.25, c)
	fw.color_ramp = gr
	_stad.add_child(fw)
	return fw

## Cor de um item da lista de cores do time (Color ou "#rrggbb").
static func _col(v: Variant, fb: Color) -> Color:
	if v is Color: return v
	if v is String and String(v).is_valid_html_color(): return Color.html(String(v))
	return fb

func _crowd_palette(cols: Array) -> Array:
	if cols.size() < 2:
		return [Color("#c4182c"), Color("#c4182c"), Color("#f2f2f2"), Color("#1c1c24"), Color("#ffd21f"), Color("#2f6fd6"), Color("#8a1a24")]
	var c0 := _col(cols[0], Color("#c4182c"))
	var c1 := _col(cols[1], Color("#f2f2f2"))
	return [c0, c0, c0, c0.darkened(0.25), c1, c1, Color("#f2f2f2"), Color("#1c1c24")]

func _build_crowd(spots: Array, tier: String) -> void:
	var cm := BoxMesh.new()
	cm.size = Vector3(0.42, 0.5, 0.3)
	# a parte de cima vira "cabeça" no shader (pele); o corpo leva a cor da instância
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = cm
	var r := RandomNumberGenerator.new()
	r.seed = 9021
	# embaralha: o perfil econômico mostra só os primeiros N e a torcida fica rala por igual
	for i in range(spots.size() - 1, 0, -1):
		var k := r.randi_range(0, i)
		var tmp = spots[i]
		spots[i] = spots[k]
		spots[k] = tmp
	# estádio pequeno nunca lota
	var n := spots.size() if tier != "pequeno" else int(spots.size() * 0.6)
	var pal_h := _crowd_palette(atmos.home as Array)
	var pal_a := _crowd_palette(atmos.away as Array)
	var has_away := (atmos.away as Array).size() >= 2
	mm.instance_count = n
	for i in n:
		var sp: Array = spots[i]
		var p: Vector3 = sp[0]
		var sc: float = sp[2]
		var b := Basis(Vector3.UP, float(sp[1])).scaled(Vector3(sc, sc, sc))
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(r.randf_range(-0.08, 0.08), 0, 0)))
		# setor visitante: a ponta direita da arquibancada de trás
		var away := has_away and p.z < -5.0 and p.x > 22.0
		var pal: Array = pal_a if away else pal_h
		mm.set_instance_color(i, (pal[r.randi_range(0, pal.size() - 1)] as Color).darkened(r.randf_range(0.0, 0.25)))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), 0))
	crowd_total = n
	crowd = MultiMeshInstance3D.new()
	crowd.name = "Torcida"
	crowd.multimesh = mm
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = P3DArt.CROWD_SHADER
	crowd_mat = ShaderMaterial.new()
	crowd_mat.shader = sh
	crowd_mat.set_shader_parameter("excite", excite)
	crowd.material_override = crowd_mat
	_stad.add_child(crowd)
	_build_flashes(spots, n)

## v22.8: flashes de câmera: partículas curtíssimas nascendo em lugares da própria torcida.
func _build_flashes(spots: Array, n: int) -> void:
	var pts := PackedVector3Array()
	var step := maxi(1, n / 160)
	for i in range(0, n, step):
		pts.append((spots[i][0] as Vector3) + Vector3(0, 0.55, 0))
	if pts.is_empty(): return
	var c := CPUParticles3D.new()
	c.name = "FlashesDeCamera"
	c.emitting = false
	c.amount = 14
	c.lifetime = 0.12
	c.randomness = 0.6
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	c.emission_points = pts
	c.gravity = Vector3.ZERO
	c.initial_velocity_min = 0.0
	c.initial_velocity_max = 0.0
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.3
	var qm := QuadMesh.new()
	qm.size = Vector2(0.45, 0.45)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = P3DArt.blob_tex(true)
	m.albedo_color = Color(1.0, 0.97, 0.9, 1.0)
	qm.material = m
	c.mesh = qm
	cam_flashes = c
	_stad.add_child(c)

## Bandeiras na torcida: um MultiMesh só, tremulando no shader (mais forte quando a torcida vibra).
func _build_flags(spots: Array, tier: String) -> void:
	var nf := {"pequeno": 6, "medio": 16, "grande": 26, "final": 40}.get(tier, 16) as int
	var qm := QuadMesh.new()
	qm.size = Vector2(1.3, 0.85)
	qm.subdivide_width = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = qm
	var r := RandomNumberGenerator.new()
	r.seed = 7707
	var pal_h: Array = atmos.home as Array
	var pal_a: Array = atmos.away as Array
	var c0 := _col(pal_h[0], Color("#c4182c")) if pal_h.size() >= 2 else Color("#c4182c")
	var c1 := _col(pal_h[1], Color("#f2f2f2")) if pal_h.size() >= 2 else Color("#f2f2f2")
	mm.instance_count = mini(nf, spots.size())
	for i in mm.instance_count:
		var sp: Array = spots[r.randi_range(0, spots.size() - 1)]
		var p: Vector3 = sp[0]
		var away := pal_a.size() >= 2 and p.z < -5.0 and p.x > 22.0
		var a0 := _col(pal_a[0], c0) if away else c0
		var a1 := _col(pal_a[1], c1) if away else c1
		if tier == "final" and i % 5 == 4:
			a0 = Color("#ffd21f")
			a1 = Color("#ffffff")
		var b := Basis(Vector3.UP, float(sp[1]))
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(0, 1.0, 0)))
		mm.set_instance_color(i, a0)
		mm.set_instance_custom_data(i, Color(a1.r, a1.g, a1.b, r.randf()))
	flags = MultiMeshInstance3D.new()
	flags.name = "Bandeiras"
	flags.multimesh = mm
	flags.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = P3DArt.FLAG_SHADER
	flag_mat = ShaderMaterial.new()
	flag_mat.shader = sh
	flag_mat.set_shader_parameter("excite", excite)
	flags.material_override = flag_mat
	_stad.add_child(flags)

func _set_screen() -> void:
	if _screen_lbl == null: return
	var t := String(atmos.get("screen", ""))
	_screen_lbl.text = t if t != "" else String(atmos.get("home_name", "RUMO AO ESTRELATO")).to_upper()

## Texto do telão (placar). Só existe nos estádios grandes.
func set_screen(t: String) -> void:
	atmos.screen = t
	_set_screen()

## --- céu, horário e clima ---

func _apply_sky() -> void:
	var tm := String(atmos.time)
	var w := String(atmos.weather)
	if "%s|%s|%s" % [tm, w, _built_key] == _sky_key: return
	_sky_key = "%s|%s|%s" % [tm, w, _built_key]
	var e := env.environment
	var top := Color("#060914")
	var hor := Color("#060914")
	var sun_c := Color("#e8eeff")
	var sun_e := 1.05
	var sun_rot := Vector3(deg_to_rad(-52), deg_to_rad(28), 0)
	var amb := Color("#3a4668")
	var amb_e := 0.75
	var fog_c := Color("#0b1022")
	var fog_d := 0.008
	var lights_on := true
	var fill_c: Color = FILL_COLORS.get(tm, FILL_COLORS.noite)
	var fill_e: float = FILL_ENERGY.get(tm, FILL_ENERGY.noite)
	match tm:
		"dia":
			top = Color("#3f86d8"); hor = Color("#a9d4f5")
			sun_c = Color("#fff3dc"); sun_e = 1.25
			sun_rot = Vector3(deg_to_rad(-58), deg_to_rad(32), 0)
			amb = Color("#8796b8"); amb_e = 0.95
			fog_c = Color("#a9c4e0"); fog_d = 0.004
			lights_on = false
		"tarde":
			top = Color("#2c3a78"); hor = Color("#ff9b5e")
			sun_c = Color("#ffc58a"); sun_e = 1.05
			sun_rot = Vector3(deg_to_rad(-26), deg_to_rad(62), 0)
			amb = Color("#8a6f80"); amb_e = 0.85
			fog_c = Color("#d48a6a"); fog_d = 0.006
	match w:
		"nublado":
			top = top.lerp(Color("#6d7787") if tm != "noite" else Color("#0d1018"), 0.75)
			hor = hor.lerp(Color("#aab2bd") if tm != "noite" else Color("#161a24"), 0.7)
			sun_e *= 0.72
			amb_e += 0.1
			fill_e *= 1.3   # céu fechado: luz mais difusa
			fill_c = fill_c.lerp(Color("#aab4c4"), 0.4)
			fog_c = fog_c.lerp(Color("#9098a4") if tm != "noite" else Color("#141822"), 0.6)
			fog_d *= 1.4
		"chuva":
			top = top.lerp(Color("#4a5361") if tm != "noite" else Color("#0a0c12"), 0.85)
			hor = hor.lerp(Color("#7b8592") if tm != "noite" else Color("#141820"), 0.8)
			sun_e *= 0.55
			amb_e += 0.05
			fill_e *= 1.35
			fill_c = fill_c.lerp(Color("#93a0b4"), 0.45)
			fog_c = fog_c.lerp(Color("#7d8794") if tm != "noite" else Color("#12161e"), 0.7)
			fog_d = maxf(fog_d, 0.006) * 2.0
		"calor":
			if tm != "noite":
				hor = hor.lerp(Color("#ffe1a0"), 0.6)
				sun_c = sun_c.lerp(Color("#fff0c8"), 0.5)
				sun_e *= 1.08
				fill_c = fill_c.lerp(Color("#ffe6c0"), 0.35)
				fog_c = Color("#e8d2a0")
				fog_d = maxf(fog_d, 0.005)
	if tm == "noite" and w == "sol":
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("#060914")
	else:
		var sky_m := ProceduralSkyMaterial.new()
		sky_m.sky_top_color = top
		sky_m.sky_horizon_color = hor
		sky_m.ground_horizon_color = hor
		sky_m.ground_bottom_color = hor.darkened(0.4)
		sky_m.sun_angle_max = 8.0
		sky_m.sun_curve = 0.2
		sky_m.use_debanding = false
		var sky := Sky.new()
		sky.sky_material = sky_m
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		e.sky = sky
		e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.ambient_light_color = amb
	e.ambient_light_energy = amb_e
	e.fog_light_color = fog_c
	e.fog_density = fog_d
	sun.light_color = sun_c
	sun.light_energy = sun_e
	sun.rotation = sun_rot
	if fill:
		fill.light_color = fill_c
		fill.light_energy = fill_e
		# sempre do lado oposto ao sol, um pouco mais baixo
		fill.rotation = Vector3(deg_to_rad(-34), sun_rot.y + PI, 0)
	sun.shadow_opacity = 0.55 if w in ["nublado", "chuva"] else 1.0
	if _lamp_mat: _lamp_mat.albedo_color = Color("#fff6d8") if lights_on else Color("#b9bec6")
	for f in flares: f.set_meta("lit", lights_on)
	# gramado molhado: mais escuro e frio
	if _grass:
		if w == "chuva":
			var gm := (P3DArt.tex_mat("grass", P3DArt.grass_tex(), P3DArt.grass_uv(80.0, 72.0)) as StandardMaterial3D).duplicate() as StandardMaterial3D
			gm.albedo_color = Color(0.78, 0.84, 0.9)
			_grass.material_override = gm
		else:
			_grass.material_override = P3DArt.tex_mat("grass", P3DArt.grass_tex(), P3DArt.grass_uv(80.0, 72.0))
	_set_rain(w == "chuva")

func _set_rain(on: bool) -> void:
	if not on:
		if rain:
			rain.visible = false
			rain.emitting = false
		return
	if rain == null:
		rain = CPUParticles3D.new()
		rain.name = "Chuva"
		rain.lifetime = 0.75
		rain.preprocess = 0.75
		rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain.emission_box_extents = Vector3(22, 1.0, 16)
		rain.direction = Vector3(0.08, -1, 0)
		rain.spread = 3.0
		rain.initial_velocity_min = 22.0
		rain.initial_velocity_max = 28.0
		rain.gravity = Vector3(0, -9.8, 0)
		rain.local_coords = false
		var qm := QuadMesh.new()
		qm.size = Vector2(0.035, 0.7)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.8, 0.86, 0.96, 0.5)
		qm.material = m
		rain.mesh = qm
		rain.position = Vector3(0, 10, 10)
		add_child(rain)
	var amt := 900 if bool(_prof.get("flares", true)) else 320
	if rain.amount != amt: rain.amount = amt
	rain.visible = true
	rain.emitting = true

## Perfil gráfico: sombras, névoa, brilho dos refletores, quantidade de torcedores e de chuva.
## v27.2: avisa os bonecos desta tela se o refletor faz sombra de verdade. Com a sombra real ligada,
## a mancha embaixo do pé vira só um contato suave (antes eram duas sombras escuras sobrepostas).
func _share_sun_shadows() -> void:
	if is_inside_tree() and sun: get_viewport().set_meta(P3DRig.SUN_META, sun.shadow_enabled)

func _exit_tree() -> void:
	# a marca fica na Viewport: sai junto com o mundo, para não valer para uma cena seguinte
	if get_viewport() and get_viewport().has_meta(P3DRig.SUN_META): get_viewport().remove_meta(P3DRig.SUN_META)

func apply_profile(p: Dictionary) -> void:
	_prof = p
	# Fase 6: sombra só nos perfis médio e alto (o econômico desliga); o preenchimento nunca faz sombra
	sun.shadow_enabled = bool(p.shadows)
	_share_sun_shadows()
	# v24.1 (Fase 11): no perfil ALTO a sombra usa 2 faixas (mais nítida perto da câmera)
	var hi := bool(p.get("shadow_hi", false))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if hi else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48.0 if hi else 36.0
	if fill: fill.shadow_enabled = false
	env.environment.fog_enabled = bool(p.fog)
	for f in flares: f.visible = bool(p.flares) and bool(f.get_meta("lit", true))
	# o estádio grande tem mais lugares: o orçamento sobe junto (ainda uma chamada de desenho só)
	var k := {"pequeno": 0.7, "medio": 1.0, "grande": 1.6, "final": 1.6}.get(String(atmos.tier), 1.0) as float
	if crowd: crowd.multimesh.visible_instance_count = mini(int(float(p.crowd) * k), crowd_total)
	if flags: flags.visible = true
	if rain and rain.visible: _set_rain(true)
