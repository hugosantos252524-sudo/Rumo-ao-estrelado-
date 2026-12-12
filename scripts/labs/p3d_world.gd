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
var crowd: MultiMeshInstance3D
var crowd_mat: ShaderMaterial
var crowd_total := 0
var net: MeshInstance3D
var _net_mesh: ImmediateMesh
var _net_mat: StandardMaterial3D
var _net_t := 0.0
var _net_at := Vector3.ZERO
var _net_amp := 0.0
var flares: Array[Sprite3D] = []
var excite := 0.2
var _excite_to := 0.2

func _ready() -> void:
	_build_env()
	_build_pitch()
	_build_goal()
	_build_stadium()
	_build_crowd()
	_draw_net()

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

func _build_pitch() -> void:
	var g := MeshInstance3D.new()
	g.name = "Gramado"
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 72)
	g.mesh = pm
	g.position = Vector3(0, 0, 26)
	g.material_override = P3DArt.tex_mat("grass", P3DArt.grass_tex(), Vector3(80.0 / 11.0, 72.0 / 11.0, 1))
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
	lines.material_override = P3DArt.vcol_mat(true)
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
	if _net_amp <= 0.0: return Vector3.ZERO
	var d2 := Vector2(p.x - _net_at.x, p.y - _net_at.y).length_squared()
	var env_t := exp(-_net_t * 4.0) * cos(_net_t * 16.0)
	return Vector3(0, 0, -_net_amp * exp(-d2 / 0.7) * env_t)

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

func step(dt: float) -> void:
	if _net_amp > 0.0:
		_net_t += dt
		if _net_t > 1.4:
			_net_amp = 0.0
		_draw_net()
	excite = move_toward(excite, _excite_to, dt * 1.5)
	if crowd_mat: crowd_mat.set_shader_parameter("excite", excite)

func set_excite(v: float) -> void:
	_excite_to = clampf(v, 0.0, 1.0)

## --- estádio ---

func _build_stadium() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var concrete := Color("#262b38")
	var step_c := Color("#1d2130")
	# arquibancada atrás do gol (degraus) e dos dois lados
	for i in 6:
		var z := -7.0 - i * 1.1
		var hgt := 0.8 + i * 0.75
		P3DArt.box(st, Transform3D(Basis(), Vector3(0, hgt * 0.5, z)), Vector3(70, hgt, 1.1), step_c if i % 2 else concrete)
	for sx in [-1.0, 1.0]:
		for i in 6:
			var x: float = sx * (38.0 + i * 1.1)
			var hgt := 0.8 + i * 0.75
			P3DArt.box(st, Transform3D(Basis(), Vector3(x, hgt * 0.5, 22)), Vector3(1.1, hgt, 56), step_c if i % 2 else concrete)
	# torres dos refletores
	for p in [Vector3(-30, 0, -11), Vector3(30, 0, -11), Vector3(-41, 0, 34), Vector3(41, 0, 34)]:
		P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, 11, 0)), Vector3(0.7, 22, 0.7), Color("#3a3f4c"))
		P3DArt.box(st, Transform3D(Basis(), p + Vector3(0, 22.4, 0)), Vector3(4.2, 2.6, 0.5), Color("#4a4f5c"))
	# placas de publicidade (sem marcas reais: só o estúdio e o jogo)
	var boards := [Color("#c4182c"), Color("#14204a"), Color("#ffd21f"), Color("#14204a")]
	for i in 8:
		P3DArt.box(st, Transform3D(Basis(), Vector3(-28 + i * 8, 0.45, -4.2)), Vector3(7.8, 0.9, 0.2), boards[i % 4])
	var stad := MeshInstance3D.new()
	stad.name = "Estadio"
	stad.mesh = st.commit()
	stad.material_override = P3DArt.vcol_mat()
	stad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stad)
	# painéis acesos dos refletores (sem luz de verdade: só brilho) e textos das placas
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color("#fff6d8")
	for p in [Vector3(-30, 22.4, -10.7), Vector3(30, 22.4, -10.7), Vector3(-41, 22.4, 34.3), Vector3(41, 22.4, 34.3)]:
		var pan := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.8, 2.2, 0.1)
		pan.mesh = bm
		pan.position = p
		pan.material_override = lamp
		if p.z > 0: pan.rotation.y = PI
		add_child(pan)
		var f := Sprite3D.new()
		f.texture = P3DArt.blob_tex(true)
		f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		f.pixel_size = 0.9
		f.modulate = Color(1.0, 0.95, 0.8, 0.55)
		f.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		f.shaded = false
		f.position = p + Vector3(0, 0, 0.4 if p.z < 0 else -0.4)
		add_child(f)
		flares.append(f)
	var texts := ["HUGO GAME STUDIO", "RUMO AO ESTRELATO", "HUGO GAME STUDIO", "RUMO AO ESTRELATO"]
	for i in 8:
		var l := Label3D.new()
		l.text = texts[i % 4]
		l.font_size = 40
		l.pixel_size = 0.012
		l.outline_size = 0
		l.shaded = false
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		l.modulate = Color("#14204a") if i % 4 == 2 else Color("#ffffff")
		l.position = Vector3(-28 + i * 8, 0.45, -4.09)
		add_child(l)

func _build_crowd() -> void:
	var cm := BoxMesh.new()
	cm.size = Vector3(0.42, 0.5, 0.3)
	# a parte de cima vira "cabeça" no shader (pele); o corpo leva a cor da instância
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = cm
	var spots: Array = []
	for i in 6:
		var z := -7.0 - i * 1.1
		var y := 0.8 + i * 0.75
		var x := -34.0
		while x < 34.0:
			spots.append(Vector3(x, y + 0.25, z))
			x += 0.62
	for sx in [-1.0, 1.0]:
		for i in 6:
			var x: float = sx * (38.0 + i * 1.1)
			var y := 0.8 + i * 0.75
			var z := -4.0
			while z < 48.0:
				spots.append(Vector3(x, y + 0.25, z))
				z += 0.62
	var r := RandomNumberGenerator.new()
	r.seed = 9021
	# embaralha: o perfil econômico mostra só os primeiros N e a torcida fica rala por igual
	for i in range(spots.size() - 1, 0, -1):
		var k := r.randi_range(0, i)
		var tmp = spots[i]
		spots[i] = spots[k]
		spots[k] = tmp
	var pal := [Color("#c4182c"), Color("#c4182c"), Color("#f2f2f2"), Color("#1c1c24"), Color("#ffd21f"), Color("#2f6fd6"), Color("#8a1a24")]
	mm.instance_count = spots.size()
	for i in spots.size():
		var p: Vector3 = spots[i]
		var b := Basis()
		if absf(p.x) > 35.0: b = Basis(Vector3.UP, -signf(p.x) * PI * 0.5)
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(r.randf_range(-0.08, 0.08), 0, 0)))
		mm.set_instance_color(i, (pal[r.randi_range(0, pal.size() - 1)] as Color).darkened(r.randf_range(0.0, 0.25)))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), 0, 0))
	crowd_total = spots.size()
	crowd = MultiMeshInstance3D.new()
	crowd.name = "Torcida"
	crowd.multimesh = mm
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = P3DArt.CROWD_SHADER
	crowd_mat = ShaderMaterial.new()
	crowd_mat.shader = sh
	crowd.material_override = crowd_mat
	add_child(crowd)

## Perfil gráfico: sombras, névoa, brilho dos refletores e quantidade de torcedores.
func apply_profile(p: Dictionary) -> void:
	sun.shadow_enabled = bool(p.shadows)
	env.environment.fog_enabled = bool(p.fog)
	for f in flares: f.visible = bool(p.flares)
	crowd.multimesh.visible_instance_count = mini(int(p.crowd), crowd_total)
