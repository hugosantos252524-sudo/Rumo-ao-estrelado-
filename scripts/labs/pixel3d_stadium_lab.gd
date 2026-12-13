class_name P3DStadiumLab
extends Control
## v22.7 (Fase 05): o estádio em 3D fora dos lances. Duas cenas curtas, só de assistir (não decidem
## nada e não gravam nada):
##  - "entrada": plano geral do estádio (porte, céu, clima e torcida do jogo), os dois times saindo
##    do túnel inflável e o alinhamento com a torcida vibrando (fogos na final). "curta" = só o plano
##    geral e o alinhamento (jogos comuns).
##  - "cerimonia": a grande final ganha. Pódio com a taça, o herói levanta o troféu, companheiros
##    pulando, confete e fogos.
## PULAR (ou tocar na tela) encerra na hora. Com animações reduzidas a cena nem abre (Stadium3D).

const PROFILES := {
	"ALTO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1750, "outline": true, "particles": 1.3, "shadow_hi": true},
	"EQUILIBRADO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1100, "outline": true, "particles": 1.0},
	"ECONOMICO": {"shrink": 4, "shadows": false, "fog": false, "flares": false, "crowd": 380, "outline": false, "particles": 0.4},
}
const GOAL_LAB := preload("res://scripts/labs/pixel3d_goal_lab.gd")
const REF_KIT := {"shirt": Color("#16161a"), "shorts": Color("#16161a"), "socks": Color("#16161a"), "num": Color("#ffd21f"), "number": "",
	"shirt2": Color("#e8e8e8"), "badge": Color("#ffd21f"), "ref": true}   # Fase 8: gola e cordão brancos, distintivo amarelo
const AWAY_DEFAULT := {"shirt": Color("#f2f2f2"), "shorts": Color("#1d2a5c"), "socks": Color("#f2f2f2"), "num": Color("#1d2a5c")}
const PER_TEAM := 5
const TUNNEL := Vector3(-37.4, 0, 30.0)
const TUBE_LEN := 5.0
const WALK_SPEED := 2.1
const GOLD := Color("#ffd21f")

# --- estado público (o pool Stadium3D e os testes leem) ---
var stage := ""          # "" | "A" plano geral | "B" túnel / caminho até a taça | "C" alinhamento / taça erguida | "FIM"
var mode := "entrada"    # "entrada" | "curta" | "cerimonia"
var events: Array[String] = []
var skipped := false
var profile_name := "EQUILIBRADO"
var trophy_lifted := false

var svc: SubViewportContainer
var sv: SubViewport
var world: P3DWorld
var cam: Camera3D
var hero: P3DRig
var home_rigs: Array[P3DRig] = []
var away_rigs: Array[P3DRig] = []
var referee: P3DRig
var trophy: Node3D
var _tunnel: Node3D
var _podium: Node3D
var _confetti: CPUParticles3D
var _sparks: Array[CPUParticles3D] = []
var _font_big: Font
var _title: Label
var _sub: Label
var _banner: Label
var _banner_sub: Label
var _skip_btn: Button
var _t := 0.0
var _len := 8.4
var _cuts: Array = []     # [tempo, estágio]
var _done_cb := Callable()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font_big = load("res://assets/fonts/Teko.ttf")
	_build_view()
	_build_scene()
	_build_ui()
	set_profile(profile_name)

func set_profile(n: String) -> void:
	if not PROFILES.has(n): return
	profile_name = n
	var p: Dictionary = PROFILES[n]
	svc.stretch_shrink = int(p.shrink)
	world.apply_profile(p)
	P3DArt.set_outline(bool(p.outline))
	if _confetti: _confetti.amount = 220 if bool(p.flares) else 90

# ---------------------------------------------------------------- construção

func _build_view() -> void:
	svc = SubViewportContainer.new()
	svc.name = "Pixel3D"
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = P3DArt.PIXEL_POST
	post.shader = sh
	svc.material = post
	add_child(svc)
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(sv)
	var catcher := Control.new()
	catcher.name = "Toque"
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_on_input)
	add_child(catcher)

func _build_scene() -> void:
	world = P3DWorld.new()
	sv.add_child(world)
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.near = 0.05
	cam.far = 260.0
	sv.add_child(cam)
	cam.current = true
	for k in PER_TEAM:
		var h := P3DRig.make({"number": str([10, 7, 9, 5, 4][k])})
		h.name = "Casa%d" % k
		sv.add_child(h)
		home_rigs.append(h)
		var a := P3DRig.make(AWAY_DEFAULT.merged({"number": str([8, 11, 3, 6, 2][k])}))
		a.name = "Visitante%d" % k
		sv.add_child(a)
		away_rigs.append(a)
	hero = home_rigs[0]
	referee = P3DRig.make(REF_KIT)
	referee.name = "Arbitro"
	sv.add_child(referee)
	_build_tunnel()
	_build_podium()
	_confetti = _make_confetti()
	sv.add_child(_confetti)

## Túnel inflável (como nas transmissões): sai da arquibancada lateral para dentro do campo.
func _build_tunnel() -> void:
	_tunnel = Node3D.new()
	_tunnel.name = "TunelInflavel"
	sv.add_child(_tunnel)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color("#c4182c")
	var dark := Color("#5a0c16")
	var x0 := TUNNEL.x
	var x1 := TUNNEL.x + TUBE_LEN
	var zc := TUNNEL.z
	for sz in [-1.0, 1.0]:
		P3DArt.box(st, Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 1.4, zc + sz * 2.0)), Vector3(TUBE_LEN, 2.8, 0.3), red)
		P3DArt.box(st, Transform3D(Basis(), Vector3(x1, 1.5, zc + sz * 2.05)), Vector3(0.5, 3.0, 0.45), Color("#f2f2f2"))
	P3DArt.box(st, Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 2.95, zc)), Vector3(TUBE_LEN, 0.3, 4.3), red)
	P3DArt.box(st, Transform3D(Basis(), Vector3(x1, 3.1, zc)), Vector3(0.5, 0.6, 4.55), Color("#f2f2f2"))
	P3DArt.box(st, Transform3D(Basis(), Vector3(x0 - 0.6, 1.4, zc)), Vector3(0.4, 2.8, 3.7), dark)   # fundo escuro (o corredor)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = P3DArt.vcol_mat()
	_tunnel.add_child(mi)
	var lb := Label3D.new()
	lb.text = "RUMO AO ESTRELATO"
	lb.font_size = 48
	lb.pixel_size = 0.0075
	lb.outline_size = 0
	lb.shaded = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lb.position = Vector3(x1 + 0.27, 3.1, zc)
	lb.rotation.y = PI * 0.5
	_tunnel.add_child(lb)
	for sz in [-1.0, 1.0]:
		var sp := _make_sparks()
		sp.position = Vector3(x1 + 0.6, 0.1, zc + sz * 2.8)
		_tunnel.add_child(sp)
		_sparks.append(sp)

## Pódio com a taça (só na cerimônia), arco "CAMPEÃO".
func _build_podium() -> void:
	_podium = Node3D.new()
	_podium.name = "Podio"
	sv.add_child(_podium)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.5, 23.0)), Vector3(0.9, 1.0, 0.9), Color("#14204a"))
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 1.02, 23.0)), Vector3(0.96, 0.06, 0.96), GOLD)
	for sx in [-1.0, 1.0]:
		P3DArt.box(st, Transform3D(Basis(), Vector3(sx * 5.0, 2.6, 21.0)), Vector3(0.7, 5.2, 0.7), Color("#16161a"))
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 5.45, 21.0)), Vector3(10.7, 0.9, 0.7), Color("#16161a"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = P3DArt.vcol_mat()
	_podium.add_child(mi)
	var lb := Label3D.new()
	lb.name = "Arco"
	lb.text = "CAMPEÃO"
	lb.font_size = 72
	lb.pixel_size = 0.016
	lb.outline_size = 0
	lb.shaded = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lb.modulate = GOLD
	lb.position = Vector3(0, 5.45, 21.37)
	_podium.add_child(lb)
	trophy = _make_trophy()
	sv.add_child(trophy)
	_podium.visible = false
	trophy.visible = false

## A taça: blocos dourados (sem nenhum troféu real).
func _make_trophy() -> Node3D:
	var n := Node3D.new()
	n.name = "Taca"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := GOLD
	var g2 := Color("#e0a812")
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.05, 0)), Vector3(0.34, 0.1, 0.34), Color("#3a2414"))
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.13, 0)), Vector3(0.24, 0.06, 0.24), g2)
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.26, 0)), Vector3(0.09, 0.2, 0.09), g)
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.44, 0)), Vector3(0.3, 0.2, 0.3), g)
	P3DArt.box(st, Transform3D(Basis(), Vector3(0, 0.56, 0)), Vector3(0.36, 0.05, 0.36), g2)
	for sx in [-1.0, 1.0]:
		P3DArt.box(st, Transform3D(Basis(), Vector3(sx * 0.2, 0.46, 0)), Vector3(0.06, 0.16, 0.06), g2)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = P3DArt.vcol_mat()
	n.add_child(mi)
	var f := Sprite3D.new()
	f.texture = P3DArt.blob_tex(true)
	f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.pixel_size = 0.012
	f.modulate = Color(1.0, 0.92, 0.5, 0.5)
	f.shaded = false
	f.position = Vector3(0, 0.4, 0)
	n.add_child(f)
	return n

func _quad_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m

func _make_confetti() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.name = "Confete"
	c.emitting = false
	c.amount = 220
	c.lifetime = 4.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(7, 0.5, 5)
	c.position = Vector3(0, 9.0, 24)
	c.direction = Vector3(0, -1, 0)
	c.spread = 40.0
	c.initial_velocity_min = 0.5
	c.initial_velocity_max = 1.6
	c.gravity = Vector3(0, -1.6, 0)
	c.angle_min = 0.0
	c.angle_max = 360.0
	c.angular_velocity_min = -220.0
	c.angular_velocity_max = 220.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.09)
	qm.material = _quad_mat(Color.WHITE)
	c.mesh = qm
	var gr := Gradient.new()
	gr.set_color(0, GOLD)
	gr.set_color(1, Color("#ffffff"))
	gr.add_point(0.33, Color("#c4182c"))
	gr.add_point(0.66, GOLD)
	c.color_initial_ramp = gr
	return c

func _make_sparks() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.name = "Faiscas"
	c.emitting = false
	c.amount = 40
	c.lifetime = 0.8
	c.direction = Vector3.UP
	c.spread = 12.0
	c.initial_velocity_min = 5.0
	c.initial_velocity_max = 7.0
	c.gravity = Vector3(0, -6.0, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	qm.material = _quad_mat(Color.WHITE)
	c.mesh = qm
	var gr := Gradient.new()
	gr.set_color(0, Color("#fff6c0"))
	gr.set_color(1, Color(1.0, 0.6, 0.1, 0.0))
	c.color_ramp = gr
	return c

func _label(txt: String, sz: int, col: Color, outline := 8) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _font_big)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color("#0a0608"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _build_ui() -> void:
	_title = _label("", 64, GOLD, 10)
	_title.name = "Titulo"
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 70
	_title.offset_left = 24
	_title.offset_right = -24
	add_child(_title)
	_sub = _label("", 30, Color.WHITE, 8)
	_sub.name = "Subtitulo"
	_sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_sub.offset_top = 150
	_sub.offset_left = 24
	_sub.offset_right = -24
	add_child(_sub)
	_banner = _label("", 96, GOLD, 12)
	_banner.name = "Faixa"
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -340
	_banner.offset_right = 340
	_banner.offset_top = -330
	_banner.offset_bottom = -200
	_banner.visible = false
	add_child(_banner)
	_banner_sub = _label("", 34, Color.WHITE, 8)
	_banner_sub.name = "FaixaSub"
	_banner_sub.set_anchors_preset(Control.PRESET_CENTER)
	_banner_sub.offset_left = -340
	_banner_sub.offset_right = 340
	_banner_sub.offset_top = -200
	_banner_sub.offset_bottom = -140
	_banner_sub.visible = false
	add_child(_banner_sub)
	_skip_btn = Button.new()
	_skip_btn.name = "btn_pular_estadio"
	_skip_btn.text = "PULAR"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.add_theme_font_override("font", _font_big)
	_skip_btn.add_theme_font_size_override("font_size", 30)
	_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_btn.offset_left = -200
	_skip_btn.offset_top = -120
	_skip_btn.offset_right = -24
	_skip_btn.offset_bottom = -36
	_skip_btn.pressed.connect(skip)
	add_child(_skip_btn)

# ---------------------------------------------------------------- cena

## opts: mode ("entrada" | "curta" | "cerimonia"), atmos (P3DAtmosphere), kit (time do herói, com
## pele/número do herói), foe_kit, title (nome do estádio), sub (competição · horário · clima),
## teams ("LOBOS FC x TIGRES"), cup (nome da competição na cerimônia), quality.
func play_match(opts: Dictionary) -> void:
	mode = String(opts.get("mode", "entrada"))
	if not mode in ["entrada", "curta", "cerimonia"]: mode = "entrada"
	events.clear()
	skipped = false
	trophy_lifted = false
	_t = 0.0
	var a: Dictionary = (opts.get("atmos", {}) as Dictionary).duplicate(true)
	if mode == "cerimonia": a.tier = "final"
	world.set_atmosphere(a)
	var q := String(opts.get("quality", "auto"))
	if q == "economico" or (q == "auto" and GOAL_LAB.auto_profile == "ECONOMICO"): set_profile("ECONOMICO")
	elif q == "maxima": set_profile("ALTO")
	else: set_profile("EQUILIBRADO")
	var kit: Dictionary = opts.get("kit", {})
	var fkit: Dictionary = opts.get("foe_kit", AWAY_DEFAULT)
	for k in PER_TEAM:
		if not kit.is_empty():
			var hk := kit.duplicate()
			if k > 0:
				hk.number = str([10, 7, 9, 5, 4][k])
				hk.erase("skin")
				hk.erase("hair")
			else:
				home_rigs[0].apply_look(kit.get("look", {}))   # v22.9: o jogador criado entra com a aparência dele
			home_rigs[k].set_kit(hk)
		away_rigs[k].set_kit((fkit as Dictionary).merged({"number": str([8, 11, 3, 6, 2][k])}, true))
	_title.text = String(opts.get("title", ""))
	_sub.text = String(opts.get("sub", ""))
	_title.visible = true
	_sub.visible = true
	_banner.visible = false
	_banner_sub.visible = false
	# cerimônia: a faixa vai para baixo (o arco CAMPEÃO e a taça ficam no alto da tela)
	var dy := 520.0 if mode == "cerimonia" else 0.0
	_banner.offset_top = -330 + dy
	_banner.offset_bottom = -200 + dy
	_banner_sub.offset_top = -200 + dy
	_banner_sub.offset_bottom = -140 + dy
	_banner.text = String(opts.get("teams", "")) if mode != "cerimonia" else "CAMPEÃO!"
	_banner_sub.text = String(opts.get("cup", "")) if mode == "cerimonia" else String(opts.get("banner_sub", ""))
	_podium.visible = mode == "cerimonia"
	trophy.visible = mode == "cerimonia"
	_tunnel.visible = mode == "entrada"
	_confetti.emitting = false
	for s in _sparks: s.emitting = false
	world.set_excite(0.35)
	match mode:
		"entrada":
			_cuts = [[0.0, "A"], [2.8, "B"], [6.4, "C"]]
			_len = 8.4
		"curta":
			_cuts = [[0.0, "A"], [2.2, "C"]]
			_len = 4.0
		_:
			_cuts = [[0.0, "A"], [2.0, "B"], [3.8, "C"]]
			_len = 7.2
	stage = ""
	_enter("A")
	visible = true

func _enter(st: String) -> void:
	stage = st
	events.append("estagio:" + st)
	_stage_sound(st)
	match st:
		"A":
			_place_lineup(mode == "cerimonia")
			if mode == "entrada":
				for r in _all(): r.visible = false
		"B":
			if mode == "entrada":
				_place_tunnel()
				world.set_excite(0.7)      # v22.8: a torcida levanta (e os flashes começam) quando o time aparece
				for s in _sparks: s.emitting = String(world.atmos.tier) == "final" and bool(world._prof.get("flares", true))
				events.append("tunel")
			else:
				hero.position = Vector3(-2.6, 0, 25.4)
				hero.look_at(Vector3(0, 0, 24.0), Vector3.UP)
				hero.play("caminha", 0.1)
		"C":
			_title.visible = false
			_sub.visible = false
			_banner.visible = _banner.text != ""
			_banner_sub.visible = _banner_sub.text != ""
			world.set_excite(1.0)
			if mode == "cerimonia":
				_confetti.emitting = true
				world.launch_fireworks()
				events.append("confete")
			else:
				_place_lineup(false)
				for r in _all(): r.play("aplaude" if r != referee else "idle", 0.2)
				if String(world.atmos.tier) == "final": world.launch_fireworks()
				events.append("alinhamento")
		"FIM":
			for s in _sparks: s.emitting = false
			events.append("fim")
			if _done_cb.is_valid(): _done_cb.call()

## v22.8: sons de cada etapa (a torcida e o apito da entrada; fanfarra, taça, confete e fogos da festa).
func _stage_sound(st: String) -> void:
	match st:
		"A":
			AudioManager.sfx("crowd_roar" if mode != "cerimonia" else "fanfare")
		"B":
			AudioManager.sfx("drum")
		"C":
			if mode == "cerimonia":
				AudioManager.sfx("pop")
				AudioManager.sfx("applause")
			else:
				AudioManager.sfx("whistle")
				AudioManager.sfx("applause")

func _all() -> Array:
	var out: Array = []
	out.append_array(home_rigs)
	out.append_array(away_rigs)
	out.append(referee)
	return out

## Alinhamento no gramado, de frente para a câmera (cerimônia: companheiros em volta do pódio).
func _place_lineup(ceremony: bool) -> void:
	for r in _all(): r.visible = true
	if ceremony:
		for k in PER_TEAM:
			var h := home_rigs[k]
			_face(h, Vector3([-2.6, -2.2, 2.2, -1.2, 1.3][k], 0, [25.4, 22.4, 22.4, 21.6, 21.6][k]))
			h.play("pula" if k > 0 else "idle", 0.1)
			away_rigs[k].visible = false
		referee.visible = false
		trophy.position = Vector3(0, 1.05, 23.0)
		return
	for k in PER_TEAM:
		_face(home_rigs[k], Vector3(-1.3 * (k + 1), 0, 24.0))
		_face(away_rigs[k], Vector3(1.3 * (k + 1), 0, 24.0))
		home_rigs[k].play("idle", 0.1)
		away_rigs[k].play("idle", 0.1)
	_face(referee, Vector3(0, 0, 24.0))
	referee.play("idle", 0.1)

## Posiciona virado para +Z (para a câmera do alinhamento).
func _face(r: P3DRig, p: Vector3) -> void:
	r.position = p
	r.rotation = Vector3(0, PI, 0)

## Fila dentro do túnel: árbitro na frente, depois os pares (casa à esquerda, visitante à direita).
func _place_tunnel() -> void:
	for r in _all(): r.visible = true
	var x0 := TUNNEL.x - 1.0
	referee.position = Vector3(x0, 0, TUNNEL.z)
	for k in PER_TEAM:
		home_rigs[k].position = Vector3(x0 - 1.5 * (k + 1), 0, TUNNEL.z - 0.75)
		away_rigs[k].position = Vector3(x0 - 1.5 * (k + 1), 0, TUNNEL.z + 0.75)
	for r in _all():
		r.rotation = Vector3(0, -PI * 0.5, 0)       # frente = -Z; girando -90 graus fica de frente para +X
		r.play("caminha", 0.0)

func _process(dt: float) -> void:
	if stage == "" or stage == "FIM": return
	var sdt := minf(dt, 0.05)
	_t += sdt
	for c in _cuts:
		if _t >= float(c[0]) and _stage_idx(String(c[1])) > _stage_idx(stage): _enter(String(c[1]))
	if _t >= _len:
		_enter("FIM")
		return
	for r in _all(): (r as P3DRig).step(sdt)
	world.step(sdt)
	match stage:
		"B":
			if mode == "entrada":
				for r in _all():
					if (r as P3DRig).visible: (r as Node3D).position.x += WALK_SPEED * sdt
			else:
				_walk_to_trophy(sdt)
		"C":
			if mode == "cerimonia": _hold_trophy()
	_cam_step()

func _stage_idx(st: String) -> int:
	return ["", "A", "B", "C", "FIM"].find(st)

func _walk_to_trophy(dt: float) -> void:
	var goal := Vector3(0, 0, 24.1)
	var d := goal - hero.position
	d.y = 0.0
	if d.length() > 0.08:
		hero.position += d.normalized() * minf(d.length(), 1.9 * dt)
		hero.look_at(hero.position + d.normalized(), Vector3.UP)
	elif not trophy_lifted:
		_face(hero, goal)
		hero.play("taca", 0.1)
		trophy_lifted = true
		events.append("taca")
		AudioManager.sfx("trophy")

func _hold_trophy() -> void:
	if not trophy_lifted:
		_face(hero, Vector3(0, 0, 24.1))
		hero.play("taca_loop", 0.1)
		trophy_lifted = true
		events.append("taca")
	if hero.current() == "taca" and not hero.ap.is_playing(): hero.play("taca_loop", 0.1)
	# a taça segue as mãos do herói (entre as duas, um pouco acima)
	if hero.hand_l and hero.hand_r and (hero.current() == "taca_loop" or hero.ap.current_animation_position > 0.5):
		trophy.global_position = (hero.hand_l.global_position + hero.hand_r.global_position) * 0.5 + Vector3(0, 0.05, 0)

func _cam_step() -> void:
	var k := 0.0
	match mode:
		"cerimonia":
			match stage:
				"A":
					k = clampf(_t / 2.0, 0.0, 1.0)
					_look(Vector3(14, 7, 41).lerp(Vector3(5, 3.6, 32), _ease(k)), Vector3(0, 2.2, 22.5))
				"B":
					_look(Vector3(1.4, 1.9, 30.5), Vector3(0, 1.8, 23.5))
				_:
					# começa perto (o herói com a taça) e abre para mostrar o arco CAMPEÃO e a festa
					k = clampf((_t - 3.8) / 2.6, 0.0, 1.0)
					_look(Vector3(1.4, 1.9, 30.5).lerp(Vector3(0.0, 2.7, 34.0), _ease(k)), Vector3(0, 2.3, 23.8).lerp(Vector3(0, 3.1, 22.5), _ease(k)))
		_:
			match stage:
				"A":
					var span := 2.8 if mode == "entrada" else 2.2
					k = clampf(_t / span, 0.0, 1.0)
					_look(Vector3(30, 15, 56).lerp(Vector3(-30, 12, 50), _ease(k)), Vector3(0, 6.5, -6.0))
				"B":
					k = clampf((_t - 2.8) / 3.6, 0.0, 1.0)
					var x := lerpf(-26.0, -20.0, k)
					_look(Vector3(x, 1.7, 33.5), Vector3(lerpf(TUNNEL.x + 2.0, TUNNEL.x + 9.0, k), 1.3, TUNNEL.z))
				_:
					var t0 := 6.4 if mode == "entrada" else 2.2
					k = clampf((_t - t0) / 2.0, 0.0, 1.0)
					_look(Vector3(0, 2.4, 35.0).lerp(Vector3(0, 2.0, 31.5), _ease(k)), Vector3(0, 1.6, 23.5))

func _look(p: Vector3, at: Vector3) -> void:
	cam.position = p
	cam.look_at(at, Vector3.UP)

func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

## PULAR: termina na hora (nada depende da cena).
func skip() -> void:
	if stage == "" or stage == "FIM": return
	skipped = true
	events.append("pulou")
	_enter("FIM")

func _on_input(ev: InputEvent) -> void:
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed):
		skip()
