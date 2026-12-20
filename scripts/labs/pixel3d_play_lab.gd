class_name P3DPlayLab
extends Control
## v22.4 (Fase 03): CONSTRUÇÃO DE JOGADA em 3D (passe, drible e disputa de bola) dentro da partida.
##
##   O MOTOR SIMULA. O JOGADOR PARTICIPA. OS COMPANHEIROS SE MOVIMENTAM.
##   A CÂMERA APRESENTA. A CARREIRA REGISTRA.
##
## A cena abre ANTES do resultado: o herói com a bola, dois companheiros se movimentando
## (apoio, infiltração, amplitude, desmarque) e três marcadores (pressão, marcação e cobertura).
## O jogador desliza o dedo (o anel mostra o destino e a linha mostra a trajetória) ou toca numa
## ação (PASSE, PASSE LONGO, DRIBLE, PROTEGER BOLA...). O gesto vira uma intenção (P3DPlayBridge),
## a intenção vai UMA vez para o MatchEngine (resolver) e a cena mostra o que o motor decidiu.
## Sem gesto, o herói faz a jogada sozinho (intenção neutra). A animação nunca decide.
## Nada é gravado. Usa os mesmos blocos do Pixel 3D Goal Lab (campo, jogadores, bola).

signal done(result: String)

const KEEPER_KIT := {"shirt": Color("#f08a1c"), "shorts": Color("#1c1c24"), "socks": Color("#f08a1c"), "gloves": Color("#e8ff5a"),
	"num": Color("#1c1c24"), "number": "1", "skin": Color("#b97a52"), "hair": Color("#111111")}
const FOE_KIT := {"shirt": Color("#f2f2f2"), "shorts": Color("#1d2a5c"), "socks": Color("#f2f2f2"), "num": Color("#1d2a5c"), "number": "4"}
const PROFILES := {
	"ALTO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1750, "outline": true, "particles": 1.3, "shadow_hi": true},
	"EQUILIBRADO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1100, "outline": true, "particles": 1.0},
	"ECONOMICO": {"shrink": 4, "shadows": false, "fog": false, "flares": false, "crowd": 380, "outline": false, "particles": 0.4},
}
const GOAL_LAB := preload("res://scripts/labs/pixel3d_goal_lab.gd")   # perfil automático (aparelho fraco)
const GESTURE_WAIT := 4.0      # segundos esperando o dedo; depois o herói decide sozinho
const TOUCH_WAIT := 6.0        # modo simplificado (botões): um pouco mais de tempo
const RUN_SPEED := 5.2         # m/s dos companheiros e marcadores
const BALL_SPOT := Vector3(-2.0, P3DBall.R, 31.0)

# --- estado público (o pool Play3D e os testes leem) ---
var stage := ""                # "", "A" apresentação, "C" esperando a ação, "D" jogada, "E" resultado, "FIM"
var result := ""
var result_detail := ""
var events: Array[String] = []
var kind := "pass"             # "pass" ou "dribble"
var ptype := "curto"
var types: Array = []
var ctrl := "deslizar"
var cine := true
var fx_k := 1.0
var reduced := false
var resolver := Callable()
var resolved := false
var res_out := {}
var intent_sent := {}
var forced := ""
var finish_now := false        # o jogador tocou em FINALIZAR na jogada armada
var gestures := 0              # gestos aceitos (anti-gesto duplo: só o primeiro vale)
var rejected := 0              # gestos ignorados (duplos, curtos demais ou fora da hora)
var profile_name := "EQUILIBRADO"
var seed_value := -1
var rng := RandomNumberGenerator.new()

var svc: SubViewportContainer
var sv: SubViewport
var world: P3DWorld
var cam: Camera3D
var hero: P3DRig
var keeper: P3DRig
var ball: P3DBall
var mates: Array[P3DRig] = []
var foes: Array[P3DRig] = []
var roles: Array[String] = []          # papel de cada companheiro: "apoio", "profundidade", "amplitude"
var home := {}                         # posição de origem de cada jogador (volta depois do lance)
var _sfx_pool: Array = []              # contrato do pool; o áudio vai pelo AudioManager do jogo

var _marker: MeshInstance3D            # anel no destino do passe / do drible
var _mate_ring: MeshInstance3D         # anel embaixo de quem vai receber
var _line: MultiMeshInstance3D         # trajetória pontilhada
var _caption: Label
var _scoreboard: Control
var _hint: Label
var _banner: Label
var _banner_sub: Label
var _skip_btn: Button
var _finish_btn: Button
var _act_row: HBoxContainer
var _font_big: Font

var _seq := 0
var _k := 1.0                  # multiplica as durações (PULAR = quase zero)
var _skip_all := false
var _touching := false
var _pts := PackedVector2Array()
var _t_down := 0
var _use_mouse := false
var _ai_on := true
var _carrier: Node3D = null    # quem está com a bola (a bola acompanha o pé)
var _carry_from: Node3D = null  # v26.3: quem conduzia no quadro anterior (para girar a bola só com o deslocamento)
var _carry_prev := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _cam_pos := Vector3.ZERO
var _cam_follow: Node3D = null
var _target_mate := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_use_mouse = not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false))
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
	cam.fov = 50.0
	cam.near = 0.05
	cam.far = 220.0
	sv.add_child(cam)
	cam.current = true
	hero = P3DRig.make({})
	hero.name = "Heroi"
	sv.add_child(hero)
	for n in 2:
		var m := P3DRig.make({"number": str(7 + n * 2)})
		m.name = "Companheiro%d" % n
		sv.add_child(m)
		mates.append(m)
	for n in 3:
		var f := P3DRig.make(FOE_KIT.merged({"number": str(3 + n)}))
		f.name = "Marcador%d" % n
		sv.add_child(f)
		foes.append(f)
	keeper = P3DRig.make(KEEPER_KIT, true)
	sv.add_child(keeper)
	ball = P3DBall.new()
	sv.add_child(ball)
	var um := StandardMaterial3D.new()
	um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	um.albedo_color = Color("#ffd21f")
	um.no_depth_test = true
	_marker = _ring(0.55, 0.75, um)
	var um2 := um.duplicate() as StandardMaterial3D
	um2.albedo_color = Color("#7dffa0")
	_mate_ring = _ring(0.6, 0.8, um2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dot := BoxMesh.new()
	dot.size = Vector3(0.14, 0.05, 0.14)
	mm.mesh = dot
	mm.instance_count = 18
	_line = MultiMeshInstance3D.new()
	_line.multimesh = mm
	_line.material_override = um
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visible = false
	sv.add_child(_line)

func _ring(r0: float, r1: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r0
	tm.outer_radius = r1
	tm.rings = 14
	tm.ring_segments = 4
	mi.mesh = tm
	mi.scale = Vector3(1, 0.12, 1)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	sv.add_child(mi)
	return mi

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
	return l

func _mk_btn(n: String, txt: String, fs: int) -> Button:
	var b := Button.new()
	b.name = n
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 76)
	b.add_theme_font_override("font", _font_big)
	b.add_theme_font_size_override("font_size", fs)
	return b

func _build_ui() -> void:
	_caption = _label("", 36, Color.WHITE)
	_caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_caption.offset_top = 34
	add_child(_caption)
	_hint = _label("", 34, Color("#ffd21f"))
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.offset_top = 190
	_hint.visible = false
	add_child(_hint)
	_banner = _label("", 96, Color("#ffd21f"), 14)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.offset_top = -170
	_banner.offset_bottom = -60
	_banner.visible = false
	add_child(_banner)
	_banner_sub = _label("", 32, Color.WHITE)
	_banner_sub.set_anchors_preset(Control.PRESET_CENTER)
	_banner_sub.anchor_left = 0.0
	_banner_sub.anchor_right = 1.0
	_banner_sub.offset_top = -50
	_banner_sub.offset_bottom = 0
	_banner_sub.visible = false
	add_child(_banner_sub)
	# ações de contexto (PASSE, PASSE LONGO, DRIBLE, PROTEGER BOLA...): fileira embaixo
	_act_row = HBoxContainer.new()
	_act_row.name = "Acoes"
	_act_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_act_row.offset_top = -250
	_act_row.offset_bottom = -140
	_act_row.offset_left = 16
	_act_row.offset_right = -16
	_act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_act_row.add_theme_constant_override("separation", 8)
	_act_row.visible = false
	add_child(_act_row)
	_skip_btn = _mk_btn("btn_pular_3d", "PULAR", 30)
	_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_btn.offset_left = -200
	_skip_btn.offset_top = -120
	_skip_btn.offset_right = -24
	_skip_btn.offset_bottom = -36
	_skip_btn.pressed.connect(skip)
	add_child(_skip_btn)
	# FINALIZAR: aparece quando a jogada armou uma chance (a finalização é a da Fase 02)
	_finish_btn = _mk_btn("btn_finalizar", "FINALIZAR", 38)
	_finish_btn.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_finish_btn.offset_left = 60
	_finish_btn.offset_right = -60
	_finish_btn.offset_top = -270
	_finish_btn.offset_bottom = -170
	_finish_btn.visible = false
	_finish_btn.pressed.connect(press_finish)
	add_child(_finish_btn)

# ---------------------------------------------------------------- lance da partida

## Começa a jogada. Não espera: quem chama acompanha `stage` até "FIM".
## opts: kind ("pass"/"dribble"), type, types, resolve (Callable(intent) -> res), ctrl, cine, fx,
## quality, kit, foe_kit, caption.
func play_match(opts: Dictionary) -> void:
	_seq += 1
	kind = "dribble" if String(opts.get("kind", "pass")) == "dribble" else "pass"
	types = (opts.get("types", []) as Array).duplicate()
	if types.is_empty(): types = P3DPlayBridge.buttons_for(kind, "curto")
	ptype = String(opts.get("type", types[0]))
	resolver = opts.get("resolve", Callable())
	ctrl = String(opts.get("ctrl", "deslizar"))
	cine = bool(opts.get("cine", true))
	fx_k = clampf(float(opts.get("fx", 1.0)), 0.0, 1.0)
	reduced = Motion.reduced() if is_inside_tree() else false
	resolved = false
	res_out = {}
	intent_sent = {}
	forced = "" if resolver.is_valid() else String(opts.get("outcome", "PASSE"))
	finish_now = false
	shake = 0.0   # v26.2: a cena é reaproveitada; tremor do lance anterior não passa adiante
	gestures = 0
	rejected = 0
	result = ""
	result_detail = ""
	events.clear()
	_skip_all = false
	_k = 1.0
	_touching = false
	_pts = PackedVector2Array()
	if seed_value >= 0: rng.seed = seed_value
	else: rng.randomize()
	if opts.has("kit"):
		hero.apply_look((opts.kit as Dictionary).get("look", {}))   # v22.9: aparência do jogador criado
		hero.set_kit(opts.kit)
		# v22.9: companheiros vestem o uniforme, mas não copiam a pele/cabelo do protagonista
		var mk: Dictionary = (opts.kit as Dictionary).duplicate()
		for k in ["skin", "hair", "look"]: mk.erase(k)
		for m in mates: m.set_kit(mk.merged({"number": m.kit.get("number", "7"), "skin": P3DRig.KIT_DEFAULT.skin, "hair": P3DRig.KIT_DEFAULT.hair}, true))
	if opts.has("foe_kit"):
		for f in foes: f.set_kit((opts.foe_kit as Dictionary).merged({"number": f.kit.get("number", "4")}, true))
	var q := String(opts.get("quality", "auto"))
	if q == "economico" or (q == "auto" and GOAL_LAB.auto_profile == "ECONOMICO"): set_profile("ECONOMICO")
	elif q == "maxima": set_profile(GOAL_LAB.maxima_profile())
	else: set_profile("EQUILIBRADO")
	_caption.text = String(opts.get("caption", ""))
	_apply_atmos(opts)
	_build_actions()
	_setup_positions()
	_run(_seq)

## v22.7 (Fase 05): estádio, horário, clima e torcida da partida (opts.atmos, montado pelo
## P3DAtmosphere com os dados do MatchEngine) e o placar compacto no alto. Sem atmos: o estádio de sempre.
func _apply_atmos(opts: Dictionary) -> void:
	var a: Dictionary = opts.get("atmos", {})
	world.set_atmosphere(a)
	if _scoreboard == null:
		_scoreboard = P3DAtmosphere.scoreboard(a)
		_scoreboard.position = Vector2(12, 8)
		add_child(_scoreboard)
	var txt := P3DAtmosphere.text_of(a)
	(_scoreboard.get_node("Texto") as Label).text = txt
	_scoreboard.visible = txt != ""
	if _caption: _caption.offset_top = 62 if txt != "" else 34

func _build_actions() -> void:
	for ch in _act_row.get_children(): ch.queue_free()
	var names: Dictionary = P3DPlayBridge.types_of(kind)
	for t in types:
		var b := _mk_btn("btn_acao_" + String(t), String(names.get(t, {}).get("b", names.get(t, {}).get("n", String(t).to_upper()))), 22 if types.size() > 3 else 26)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(press_action.bind(String(t)))
		_act_row.add_child(b)

## Posições iniciais: herói com a bola no meio-campo de ataque, companheiros em apoio e
## infiltração, marcadores entre a bola e o gol, goleiro no gol.
func _setup_positions() -> void:
	var bx := BALL_SPOT.x + rng.randf_range(-3.0, 3.0)
	var spot := Vector3(bx, P3DBall.R, BALL_SPOT.z + rng.randf_range(-2.0, 2.0))
	ball.place(spot)
	hero.position = Vector3(spot.x, 0, spot.z + 0.55)
	_face(hero, Vector3(spot.x * 0.5, 0, 0))
	roles.assign(["apoio", "profundidade"] if kind == "pass" else ["amplitude", "profundidade"])
	var side := 1.0 if bx < 0.0 else -1.0
	mates[0].position = Vector3(spot.x + side * 9.0, 0, spot.z - 3.0)
	mates[1].position = Vector3(spot.x - side * 6.0, 0, spot.z - 9.0)
	foes[0].position = Vector3(spot.x + rng.randf_range(-0.6, 0.6), 0, spot.z - 4.5)     # pressão na bola
	foes[1].position = Vector3(mates[1].position.x + 0.8, 0, mates[1].position.z - 2.0)   # marca a infiltração
	foes[2].position = Vector3(spot.x + side * 5.0, 0, spot.z - 8.0)                      # cobertura / linha de passe
	keeper.position = Vector3(0, 0, 0.6)
	keeper.rotation = Vector3(0, PI, 0)
	keeper.play("espera", 0.0)
	for r in [hero] + mates + foes:
		home[r] = r.position
		(r as P3DRig).play("idle", 0.0)
	for f in foes: _face(f, hero.position)
	for m in mates: _face(m, Vector3(m.position.x, 0, 0))
	_carrier = hero
	_ai_on = true
	_marker.visible = false
	_mate_ring.visible = false
	_line.visible = false
	_banner.visible = false
	_banner_sub.visible = false
	_hint.visible = false
	_finish_btn.visible = false
	_act_row.visible = false
	_cam_follow = hero
	_cam_target = hero.position + Vector3(0, 0, -6)
	_cam_pos = hero.position + Vector3(0, 11.0, 12.5)
	cam.global_position = _cam_pos
	cam.look_at(_cam_target, Vector3.UP)

func _face(r: Node3D, at: Vector3) -> void:
	var p := Vector3(at.x, r.position.y, at.z)
	if p.distance_to(r.position) > 0.05: r.look_at(p, Vector3.UP)

func _set_stage(s: String) -> void:
	stage = s
	events.append("stage:" + s)

# ---------------------------------------------------------------- quadro a quadro

func _process(dt: float) -> void:
	if stage == "" or stage == "FIM" and not visible: return
	var sdt := minf(dt, 0.05)
	for r in [hero, keeper] + mates + foes: (r as P3DRig).step(sdt)
	world.step(sdt)
	if _ai_on and stage in ["A", "C"]:
		var before: Array = (mates + foes).map(func(r): return (r as Node3D).position)
		_ai_step(sdt)
		_separate(sdt)
		_gait_from_motion(before, sdt)
	if _carrier and is_instance_valid(_carrier):
		var fw := -_carrier.global_transform.basis.z
		# v26.3: a bola gira só com o deslocamento de quem conduz (virar no lugar ou trocar de dono não gira)
		if _carrier == _carry_from: roll_ball(_carrier.position - _carry_prev)
		_carry_from = _carrier
		_carry_prev = _carrier.position
		ball.place(_carrier.position + Vector3(fw.x, 0, fw.z).normalized() * 0.55 + Vector3(0, P3DBall.R, 0))
	else:
		_carry_from = null
	_cam_step(sdt)

## IA dos companheiros (leve): apoio perto da bola, infiltração nas costas da defesa, amplitude
## aberta na lateral; todos fogem do marcador mais próximo (desmarque). Marcadores: um pressiona a
## bola, um acompanha a infiltração, um fecha a linha de passe.
func _ai_step(dt: float) -> void:
	var bp := ball.position
	for n in mates.size():
		var m := mates[n]
		var want := m.position
		match roles[n]:
			"apoio": want = Vector3(bp.x + signf(m.position.x - bp.x + 0.01) * 7.0, 0, bp.z - 2.0)
			"profundidade": want = Vector3(clampf(m.position.x, -12.0, 12.0), 0, maxf(15.0, bp.z - 14.0))
			"amplitude": want = Vector3(signf(m.position.x + 0.01) * 15.0, 0, bp.z - 5.0)
		var near := _nearest(foes, m.position)
		if near and near.position.distance_to(m.position) < 3.0:
			want += (m.position - near.position).normalized() * 2.5            # desmarque
		_move_toward(m, want, RUN_SPEED * (1.15 if roles[n] == "profundidade" else 0.8), dt)
		_face(m, bp if roles[n] != "profundidade" else Vector3(m.position.x, 0, 0))
	# marcadores
	_move_toward(foes[0], bp + (Vector3(0, 0, 0) - bp).normalized() * 2.6, RUN_SPEED * 0.55, dt)
	_face(foes[0], bp)
	var deep := mates[1].position
	_move_toward(foes[1], Vector3(deep.x + 0.7, 0, deep.z - 1.6), RUN_SPEED, dt)
	_face(foes[1], bp)
	var lane := bp.lerp(mates[0].position, 0.55)
	_move_toward(foes[2], Vector3(lane.x, 0, lane.z - 1.0), RUN_SPEED * 0.6, dt)
	_face(foes[2], bp)

## v27.2: distância mínima entre dois jogadores (m); abaixo disso os corpos se atravessavam.
const MIN_SEP := 0.9
## Velocidade máxima do empurrão da separação (m/s).
const PUSH_SPEED := 8.0

## Afasta os jogadores da IA que ficaram encostados demais. O herói (controlado) e o goleiro não são
## empurrados: são obstáculos fixos. Entre dois da IA, cada um anda metade da sobreposição. O empurrão
## tem velocidade máxima (PUSH_SPEED): uma sobreposição grande se desfaz em alguns quadros, sem salto.
func _separate(dt: float) -> void:
	var movers: Array = mates + foes
	var fixed: Array = [hero, keeper]
	var cap := PUSH_SPEED * dt
	for _pass in 2:
		for a in movers.size():
			var ra := movers[a] as P3DRig
			for f in fixed: _push_apart(ra, f as Node3D, cap)
			for b in range(a + 1, movers.size()):
				var rb := movers[b] as P3DRig
				var d := Vector3(ra.position.x - rb.position.x, 0, ra.position.z - rb.position.z)
				var l := d.length()
				if l >= MIN_SEP: continue
				var n := d / l if l > 0.001 else Vector3(1, 0, 0).rotated(Vector3.UP, float(a + b))
				var half := minf((MIN_SEP - l) * 0.5, cap)
				ra.position += n * half
				rb.position -= n * half
	# por último, ninguém fica dentro do herói ou do goleiro (os empurrões entre pares podem ter devolvido)
	for r in movers:
		for f in fixed: _push_apart(r as Node3D, f as Node3D, 1e9)

## A passada mostrada segue o deslocamento real do quadro (depois da separação): quem está travado
## por outro jogador fica parado ou anda, em vez de correr no lugar.
func _gait_from_motion(before: Array, dt: float) -> void:
	if dt <= 0.0: return
	var movers: Array = mates + foes
	for k in mini(movers.size(), before.size()):
		var r := movers[k] as P3DRig
		var p0: Vector3 = before[k]
		r.play(P3DRig.gait_for(Vector2(r.position.x - p0.x, r.position.z - p0.z).length() / dt))

func _push_apart(r: Node3D, obstacle: Node3D, cap: float) -> void:
	if obstacle == null or not is_instance_valid(obstacle): return
	var d := Vector3(r.position.x - obstacle.position.x, 0, r.position.z - obstacle.position.z)
	var l := d.length()
	if l >= MIN_SEP: return
	var n := d / l if l > 0.001 else Vector3(0, 0, -1)
	r.position += n * minf(MIN_SEP - l, cap)

func _nearest(arr: Array, p: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for a in arr:
		var d := (a as Node3D).position.distance_to(p)
		if d < bd:
			bd = d
			best = a
	return best

func _move_toward(r: P3DRig, to: Vector3, speed: float, dt: float) -> void:
	var d := Vector3(to.x - r.position.x, 0, to.z - r.position.z)
	if d.length() < 0.25:
		r.play("idle")
		return
	var stepd := minf(d.length(), speed * dt)
	r.position += d.normalized() * stepd
	# v27.2: a passada segue a velocidade de verdade (quem chega devagar anda, quem dispara corre mais)
	r.play(P3DRig.gait_for(stepd / dt if dt > 0.0 else speed))

## Câmera de transmissão: alta e atrás da jogada, seguindo quem está com a bola.
func _cam_step(dt: float) -> void:
	var focus: Vector3 = ball.position if _cam_follow == null else _cam_follow.position
	var want_t := Vector3(focus.x * 0.8, 0.0, focus.z - 7.0)
	var want_p := Vector3(focus.x * 0.6, 10.5, focus.z + 11.5)
	var k := 1.0 - exp(-dt * 3.2)
	_cam_target = _cam_target.lerp(want_t, k)
	_cam_pos = _cam_pos.lerp(want_p, k)
	cam.global_position = _cam_pos
	cam.look_at(_cam_target, Vector3.UP)
	_apply_shake(dt)

## v26.2/26.3: tremor da câmera (depois do look_at, para não girar a mira); decai rápido.
## A cena de defesa tem a própria câmera e chama isto também.
func _apply_shake(dt: float) -> void:
	if shake > 0.001:
		cam.global_position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * shake
		shake *= exp(-dt * 9.0)
	else:
		shake = 0.0

# ---------------------------------------------------------------- sequência

func _wait(t: float, id: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while id == _seq and is_inside_tree() and Time.get_ticks_msec() - t0 < int(t * _k * 1000.0):
		await get_tree().process_frame
	return id == _seq

func _run(id: int) -> void:
	_set_stage("A")
	var quick := reduced or not cine
	await _wait(0.4 if quick else 1.1, id)
	if id != _seq: return
	if _skip_all:
		await _play_out(id)
		return
	_set_stage("C")
	_act_row.visible = resolver.is_valid()
	_hint.text = ("TOQUE NUMA AÇÃO" if ctrl == "toque" else ("DESLIZE ATÉ UM COMPANHEIRO" if kind == "pass" else "DESLIZE PARA DRIBLAR")) if resolver.is_valid() else ""
	_hint.visible = _hint.text != ""
	var t0 := Time.get_ticks_msec()
	var wait := TOUCH_WAIT if ctrl == "toque" else GESTURE_WAIT
	while stage == "C" and id == _seq and is_inside_tree():
		if _skip_all or (Time.get_ticks_msec() - t0 > int(wait * 1000.0) and not _touching):
			# sem ação: o herói decide sozinho (intenção neutra: o lance de sempre)
			if not resolved and not _resolve({}): return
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
	forced = P3DPlayBridge.outcome_of(res_out)
	if forced == "":
		result = ""
		_set_stage("FIM")
		done.emit("")
		return false
	var pl: Dictionary = res_out.get("play", {})
	if pl.has("type"): ptype = String(pl.type)
	return true

## Botão de ação (modo simplificado ou atalho): faz a jogada com aquele tipo.
func press_action(t: String) -> Dictionary:
	if stage != "C" or resolved or not t in types:
		rejected += 1
		return {"valid": false}
	ptype = t
	var it := P3DPlayBridge.intent_simple(kind, t, _target_for_type(t))
	_target_mate = int(it.get("target", _target_for_type(t)))
	gestures += 1
	if not _resolve(it): return {"valid": false}
	_play_out(_seq)
	return it

func _target_for_type(t: String) -> int:
	if kind != "pass": return 0
	return 1 if t in ["profundidade", "longo"] else 0

## FINALIZAR (jogada armada): a cena termina e a partida abre a finalização da Fase 02.
func press_finish() -> void:
	if not _finish_btn.visible: return
	finish_now = true
	_finish_btn.visible = false
	_k = 0.001
	_end()

func skip() -> void:
	if stage in ["", "FIM"]: return
	_skip_all = true
	_k = 0.001

# ---------------------------------------------------------------- gesto

func _on_input(ev: InputEvent) -> void:
	var pos := Vector2.ZERO
	var kd := ""
	if ev is InputEventScreenTouch:
		if (ev as InputEventScreenTouch).index != 0: return
		pos = (ev as InputEventScreenTouch).position
		kd = "down" if (ev as InputEventScreenTouch).pressed else "up"
	elif ev is InputEventScreenDrag:
		if (ev as InputEventScreenDrag).index != 0: return
		pos = (ev as InputEventScreenDrag).position
		kd = "move"
	elif _use_mouse and ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (ev as InputEventMouseButton).position
		kd = "down" if (ev as InputEventMouseButton).pressed else "up"
	elif _use_mouse and ev is InputEventMouseMotion and _touching:
		pos = (ev as InputEventMouseMotion).position
		kd = "move"
	else:
		return
	get_viewport().set_input_as_handled()
	match kd:
		"down":
			_touching = true
			_pts = PackedVector2Array([pos])
			_t_down = Time.get_ticks_msec()
		"move":
			if not _touching: return
			if _pts.size() < 96: _pts.append(pos)
			else: _pts[_pts.size() - 1] = pos
			if stage == "C" and not resolved: _preview_gesture()
		"up":
			if not _touching: return
			_touching = false
			if _pts.size() == 0 or _pts[_pts.size() - 1].distance_to(pos) > 0.5: _pts.append(pos)
			var dur := (Time.get_ticks_msec() - _t_down) / 1000.0
			if stage == "C" and not resolved: swipe(_pts, dur)
			elif _pts[0].distance_to(pos) < 24.0 and stage not in ["", "FIM"] and not _finish_btn.visible: skip()
			else: rejected += 1

## Ponto da tela onde aparece um ponto do mundo (testes e indicadores).
func screen_of(p: Vector3) -> Vector2:
	var v := cam.unproject_position(p)
	var vp := Vector2(sv.size)
	return Vector2(v.x / maxf(vp.x, 1.0) * size.x, v.y / maxf(vp.y, 1.0) * size.y)

## Ponto do chão (y = 0) embaixo de um ponto da tela.
func ground_at(screen: Vector2) -> Variant:
	var vp := sv.size
	var sp := Vector2(screen.x / maxf(size.x, 1.0) * vp.x, screen.y / maxf(size.y, 1.0) * vp.y)
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	if absf(d.y) < 0.001: return null
	var t := -o.y / d.y
	if t < 0.0: return null
	return o + d * t

## Lê o gesto (sem decidir nada): alvo, companheiro, distância, tipo e precisão.
func read_gesture(points: PackedVector2Array, dur: float) -> Dictionary:
	if points.size() < 2: return {"valid": false, "reason": "toque curto"}
	var first := points[0]
	var last := points[points.size() - 1]
	var len_n := first.distance_to(last) / maxf(size.y, 1.0)
	if len_n < 0.035: return {"valid": false, "reason": "toque curto"}
	if kind == "pass":
		var gp: Variant = ground_at(last)
		if gp == null: return {"valid": false, "reason": "fora do campo"}
		var tgt: Vector3 = gp
		var mi := 0
		var bd := 1e9
		for n in mates.size():
			var d := mates[n].position.distance_to(tgt)
			if d < bd:
				bd = d
				mi = n
		var runner := roles[mi] == "profundidade"
		var ahead := runner and tgt.z < mates[mi].position.z - 1.5
		var ideal := mates[mi].position + (Vector3(0, 0, -3.0) if ahead else Vector3.ZERO)
		var dist := ball.position.distance_to(tgt)
		var t := P3DPlayBridge.pass_type_from_gesture(dist, dur, ahead)
		if not t in types: t = ptype
		var prec := 1.0 - clampf(ideal.distance_to(tgt) / 6.0, 0.0, 1.0)
		var power := clampf(len_n / 0.5, 0.0, 1.0)
		return {"valid": true, "kind": "pass", "type": t, "target": mi, "point": tgt, "dist": dist, "precision": prec, "power": power}
	# drible: direção do deslize, trocas de lado e para onde o marcador da cobertura está
	var d2 := last - first
	var dir := Vector2(d2.x, -d2.y).normalized()
	var rev := 0
	var last_sx := 0.0
	for n in range(1, points.size()):
		var dx := points[n].x - points[n - 1].x
		if absf(dx) < 6.0: continue
		var sx := signf(dx)
		if last_sx != 0.0 and sx != last_sx: rev += 1
		last_sx = sx
	var t2 := P3DPlayBridge.dribble_type_from_gesture(dir, rev, len_n)
	if not t2 in types: t2 = ptype
	var side := -1 if dir.x < -0.3 else (1 if dir.x > 0.3 else 0)
	var cover := signf(foes[2].position.x - hero.position.x)
	var prec2 := 0.55
	if side != 0: prec2 = 0.85 if float(side) != cover else 0.3        # foge da cobertura?
	if t2 == "proteger": prec2 = 0.6
	if t2 == "finta": prec2 = clampf(0.9 - dur, 0.2, 0.9)                 # finta rápida engana mais
	return {"valid": true, "kind": "dribble", "type": t2, "side": side, "precision": prec2, "dir": dir}

## Indicador ao vivo: anel no destino, linha da trajetória e anel em quem vai receber.
func _preview_gesture() -> void:
	if _pts.size() < 2: return
	var g := read_gesture(_pts, maxf((Time.get_ticks_msec() - _t_down) / 1000.0, 0.05))
	if not bool(g.get("valid", false)):
		_marker.visible = false
		_line.visible = false
		_mate_ring.visible = false
		return
	var to: Vector3
	if kind == "pass":
		to = g.point
		_mate_ring.global_position = mates[int(g.target)].position + Vector3(0, 0.03, 0)
		_mate_ring.visible = true
	else:
		var dv: Vector2 = g.dir
		to = hero.position + Vector3(dv.x, 0, -dv.y).normalized() * 3.5
	_marker.global_position = Vector3(to.x, 0.04, to.z)
	_marker.visible = true
	var lofted := kind == "pass" and String(g.type) == "longo"
	var n := _line.multimesh.instance_count
	for k in n:
		var u := float(k + 1) / float(n)
		var p := ball.position.lerp(to, u)
		p.y = 0.08 + (sin(u * PI) * minf(4.0, ball.position.distance_to(to) * 0.15) if lofted else 0.0)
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
	ptype = String(g.type)
	var it: Dictionary
	if kind == "pass":
		_target_mate = int(g.target)
		it = P3DPlayBridge.pass_intent(ptype, "deslizar", float(g.precision), float(g.power), _target_mate, float(g.dist))
	else:
		it = P3DPlayBridge.dribble_intent(ptype, "deslizar", float(g.precision), int(g.side))
	if not _resolve(it): return {"valid": false, "reason": "sem lance"}
	_play_out(_seq)
	return g

# ---------------------------------------------------------------- a jogada (resultado já decidido)

func _play_out(id: int) -> void:
	if id != _seq or stage in ["D", "E", "FIM"]: return
	_set_stage("D")
	_ai_on = false
	_act_row.visible = false
	_hint.visible = false
	_line.visible = false
	_marker.visible = _marker.visible and not _skip_all
	if not resolved and not _resolve({}): return
	if kind == "pass": await _play_pass(id)
	else: await _play_dribble(id)
	if id != _seq: return
	await _show_result(id)

func _tw_move(n: Node3D, to: Vector3, dur: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(n, "position", to, maxf(dur * _k, 0.001))
	return tw

## Bola de A até B (rasteira ou por cima). Devolve quando chega.
## v27.3: arrive_sfx = som quando a bola chega (o toque de passe no pé de quem recebe).
func _ball_travel(to: Vector3, dur: float, lofted: bool, id: int, arrive_sfx := "pass") -> void:
	_carrier = null
	_cam_follow = null
	var from := ball.position
	var tw := create_tween()
	var h := minf(4.5, from.distance_to(to) * 0.16) if lofted else 0.0
	var prev := [from]
	var landed := [false]
	tw.tween_method(func(u: float) -> void:
		var p := from.lerp(to, u)
		p.y = P3DBall.R + _lob_height(u, h)
		ball.place(p)
		roll_ball(p - (prev[0] as Vector3))
		prev[0] = p
		# v26.8: a bola alta toca a grama antes do domínio (som e respingo de grama)
		if lofted and not landed[0] and u >= LOB_LAND and id == _seq:
			landed[0] = true
			lob_landings += 1
			AudioManager.sfx("bounce")   # v27.3: baque da bola na grama (antes era o som do chute)
			_grass_puff(Vector3(p.x, 0.05, p.z)), 0.0, 1.0, maxf(dur * _k, 0.001))
	await tw.finished
	if id != _seq: return
	if arrive_sfx != "": AudioManager.sfx(arrive_sfx)

## v26.8: passe por cima. A bola desce na grama aos LOB_LAND do caminho e dá um pulinho (LOB_HOP da
## altura) até o pé do companheiro; antes descia em arco e grudava no pé dele, sem tocar o chão.
const LOB_LAND := 0.78
const LOB_HOP := 0.2
var lob_landings := 0   # quantas vezes a bola alta tocou a grama (conferido nos testes)
static func _lob_height(u: float, h: float) -> float:
	if h <= 0.0: return 0.0
	if u < LOB_LAND: return sin(u / LOB_LAND * PI) * h
	return sin((u - LOB_LAND) / (1.0 - LOB_LAND) * PI) * h * LOB_HOP

## v26.8: respingo de grama onde a bola quica (some com movimento reduzido ou efeitos desligados).
func _grass_puff(at: Vector3) -> void:
	if reduced or fx_k <= 0.0 or not is_inside_tree(): return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(3, int(10 * fx_k))
	p.lifetime = 0.5
	p.direction = Vector3(0, 1, 0)
	p.spread = 50.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -8, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#3c9a3c")
	bm.material = mat
	p.mesh = bm
	world.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

## v26.2: a bola gira no sentido do deslocamento (antes deslizava parada em passes e dribles).
func roll_ball(d: Vector3) -> void:
	var hd := Vector3(d.x, 0.0, d.z)
	if hd.length() > 0.001:
		ball.mesh.rotate(Vector3.UP.cross(hd.normalized()).normalized(), hd.length() / P3DBall.R)

## v26.2: depois do gol a bola cai no fundo da rede e quica (antes ficava parada no ar na linha).
func ball_into_net(goal_pt: Vector3, id: int) -> void:
	var rest := Vector3(goal_pt.x * 0.9, P3DBall.R, -P3DBall.NET_DEPTH_BOTTOM + 0.3)
	var from := ball.position
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		if id != _seq: return
		var p := Vector3(lerpf(from.x, rest.x, u), lerpf(from.y, rest.y, u * u), lerpf(from.z, rest.z, u))
		roll_ball(p - ball.position)
		ball.place(p), 0.0, 1.0, maxf(0.35 * _k, 0.001))
	tw.tween_method(func(u: float) -> void:
		if id != _seq: return
		ball.place(Vector3(rest.x, P3DBall.R + sin(u * PI) * 0.15, rest.z)), 0.0, 1.0, maxf(0.24 * _k, 0.001))

## v26.2: o goleiro se arma (pulinho de prontidão) quando o atacante prepara o chute.
## Não é mergulho: a reação ao chute continua só depois do contato (GK_REACT).
func keeper_set() -> void:
	if keeper.ap and keeper.ap.has_animation("preparo"): keeper.play("preparo", 0.08)

## v26.2: tremor curto da câmera no chute, na trombada e no gol (sem movimento reduzido)
var shake := 0.0
## id: o lance que pediu o tremor; um lance antigo (trocado no meio) não sacode a câmera do novo.
func bump(amount: float, id: int) -> void:
	if id != _seq or reduced or fx_k <= 0.0: return
	shake = maxf(shake, amount * fx_k)

## v25.0: o goleiro só reage depois que a bola sai do pé (tempo de reação humano). Antes do chute
## ele pode se posicionar, mas nunca mergulha numa bola que ainda não foi chutada, nem se teleporta.
const GK_REACT := 0.15
var gk_reacts: Array = []   # ms entre a bola sair do pé e o goleiro reagir (conferido nos testes)
func _shot_with_keeper(to: Vector3, dur: float, anim: String, gk_to: Vector3, id: int) -> void:
	var t_kick := Time.get_ticks_msec()
	_ball_travel(to, dur, false, id, "kick")   # sem await: a bola já está no ar enquanto o goleiro lê a trajetória
	var react := minf(GK_REACT, dur * 0.45)
	await _wait(react, id)
	if id != _seq: return
	gk_reacts.append(Time.get_ticks_msec() - t_kick)
	keeper.play(anim, 0.05)
	if gk_to.distance_to(keeper.position) > 0.01: _tw_move(keeper, gk_to, maxf(dur - react, 0.08))
	await _wait(dur - react + 0.02, id)

func _kick_anim(r: P3DRig, at: Vector3, id: int) -> void:
	_face(r, at)
	r.play("chute", 0.05)
	await _wait(P3DRig.KICK_HIT, id)
	AudioManager.sfx("kick")
	bump(0.06, id)

func _play_pass(id: int) -> void:
	var mi := clampi(_target_mate, 0, mates.size() - 1)
	if intent_sent.is_empty() and forced != "": mi = 1 if ptype in ["profundidade", "longo"] else 0
	var mate := mates[mi]
	var lofted := ptype == "longo"
	var lead := Vector3(0, 0, -2.5) if ptype == "profundidade" else Vector3.ZERO
	var dest := mate.position + lead + Vector3(0, P3DBall.R, 0)
	match forced:
		"DESARME":
			# o marcador da pressão chega antes do passe
			_tw_move(foes[0], hero.position + Vector3(0.2, 0, -0.8), 0.35)
			foes[0].play("corrida")
			await _wait(0.35, id)
			foes[0].play("chute", 0.05)
			_carrier = foes[0]
			hero.play("lamento", 0.1)
			AudioManager.sfx("impact")
			bump(0.18, id)
			_dispute_txt("DESARME")
			_tw_move(foes[0], foes[0].position + Vector3(0, 0, 4.0), 0.9)
			foes[0].play("corrida")
			await _wait(0.9, id)
			return
		"INTERCEPTADO":
			await _kick_anim(hero, dest, id)
			var cut := ball.position.lerp(dest, 0.55)
			cut.y = 0.0
			_tw_move(foes[2], cut, 0.5)
			foes[2].play("corrida")
			await _ball_travel(Vector3(cut.x, P3DBall.R, cut.z), 0.5, lofted, id)
			_carrier = foes[2]
			foes[2].play("idle")
			_dispute_txt("INTERCEPTACAO")
			_tw_move(foes[2], foes[2].position + Vector3(0, 0, 5.0), 1.0)
			foes[2].play("corrida")
			await _wait(1.0, id)
			return
	await _kick_anim(hero, dest, id)
	if ptype == "profundidade": _tw_move(mate, mate.position + lead, 0.6)
	mate.play("corrida")
	await _ball_travel(dest, 0.75 if lofted else 0.55, lofted, id)
	if id != _seq: return
	_carrier = mate
	_cam_follow = mate
	mate.play("idle")
	match forced:
		"ASSISTENCIA":
			# o companheiro finaliza e marca (o motor já decidiu: assistência sua)
			var goal_pt := Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.3, 1.6), -0.3)
			keeper_set()
			await _kick_anim(mate, Vector3(0, 0, 0), id)
			await _shot_with_keeper(goal_pt, 0.55, "mergulho_esq" if goal_pt.x > 0.0 else "mergulho_dir", keeper.position, id)
			world.net_hit(goal_pt, 1.0 * fx_k)
			ball_into_net(goal_pt, id)
			bump(0.3, id)
			AudioManager.sfx("net")
			world.set_excite(1.0)
		"CHANCE":
			# tabela: a bola volta para o herói, que entra na área
			var spot := Vector3(clampf(hero.position.x * 0.5, -6.0, 6.0), 0, 15.5)
			_tw_move(hero, spot, 0.8)
			hero.play("corrida")
			await _wait(0.3, id)
			await _kick_anim(mate, spot, id)
			await _ball_travel(spot + Vector3(0, P3DBall.R, -0.6), 0.5, false, id)
			_carrier = hero
			_cam_follow = hero
			hero.play("idle")
			_face(hero, Vector3(0, 0, 0))
		"IMPEDIMENTO":
			AudioManager.sfx("whistle")

func _play_dribble(id: int) -> void:
	var presser := foes[0]
	var side := -1.0 if ptype == "corte_esq" else (1.0 if ptype == "corte_dir" else (signf(rng.randf() - 0.5)))
	match forced:
		"DESARME":
			_tw_move(hero, hero.position + Vector3(side * 0.6, 0, -1.2), 0.35)
			hero.play("corrida")
			_tw_move(presser, hero.position + Vector3(side * 0.6, 0, -1.9), 0.35)
			await _wait(0.35, id)
			presser.play("chute", 0.05)
			AudioManager.sfx("impact")
			bump(0.18, id)
			_carrier = presser
			hero.play("lamento", 0.1)
			_dispute_txt("DESARME")
			_tw_move(presser, presser.position + Vector3(-side * 1.5, 0, 4.0), 0.9)
			presser.play("corrida")
			await _wait(0.9, id)
			return
		"DUELO":
			# ombro a ombro: os dois correm juntos e o marcador ganha no corpo
			var to := hero.position + Vector3(side * 1.5, 0, -3.0)
			_tw_move(hero, to, 0.7)
			_tw_move(presser, to + Vector3(side * 0.55, 0, -0.2), 0.7)
			hero.play("corrida")
			presser.play("corrida")
			await _wait(0.7, id)
			AudioManager.sfx("impact")
			bump(0.18, id)
			_carrier = presser
			_tw_move(hero, hero.position + Vector3(-side * 0.9, 0, 0.4), 0.3)
			hero.play("lamento", 0.1)
			_dispute_txt("DUELO")
			await _wait(0.6, id)
			return
		"INTERCEPTADO":
			# toque longo demais: a cobertura chega antes
			var away := hero.position + Vector3(side * 2.0, 0, -4.0)
			_carrier = null
			_tw_move(foes[2], away, 0.55)
			foes[2].play("corrida")
			await _ball_travel(away + Vector3(0, P3DBall.R, 0), 0.55, false, id)
			_carrier = foes[2]
			hero.play("lamento", 0.1)
			_dispute_txt("INTERCEPTACAO")
			await _wait(0.6, id)
			return
		"PROTEGIDA":
			# de costas para o marcador, corpo entre a bola e ele
			_face(hero, hero.position + Vector3(0, 0, 3.0))
			hero.play("preparo", 0.1)
			_tw_move(presser, hero.position + Vector3(0, 0, -0.9), 0.4)
			presser.play("corrida")
			await _wait(0.4, id)
			presser.play("idle")
			AudioManager.sfx("impact")
			bump(0.18, id)
			_dispute_txt("PROTECAO")
			await _wait(0.8, id)
			_face(hero, Vector3(hero.position.x, 0, 0))
			return
	# drible certo (DRIBLE, CHANCE ou GOL): finta/corte e passa pelo marcador
	if ptype == "finta" or ptype == "mudanca":
		_tw_move(hero, hero.position + Vector3(-side * 0.5, 0, -0.3), 0.18)
		await _wait(0.18, id)
	_tw_move(presser, presser.position + Vector3(-side * 1.2, 0, 0.6), 0.45)   # o marcador vai no lado errado
	presser.play("chute", 0.05)
	var past := hero.position + Vector3(side * 2.2, 0, -5.5)
	_tw_move(hero, past, 0.7)
	hero.play("corrida")
	AudioManager.sfx("whoosh")
	await _wait(0.7, id)
	hero.play("idle")
	_face(hero, Vector3(0, 0, 0))
	if forced == "GOL":
		var goal_pt := Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.3, 1.5), -0.3)
		_tw_move(hero, Vector3(clampf(hero.position.x * 0.6, -5.0, 5.0), 0, 14.0), 0.6)
		hero.play("corrida")
		await _wait(0.6, id)
		keeper_set()
		await _kick_anim(hero, Vector3(0, 0, 0), id)
		await _shot_with_keeper(goal_pt, 0.5, "mergulho_esq" if goal_pt.x > 0.0 else "mergulho_dir", keeper.position, id)
		world.net_hit(goal_pt, 1.0 * fx_k)
		ball_into_net(goal_pt, id)
		bump(0.3, id)
		AudioManager.sfx("net")
		world.set_excite(1.0)

## Nome da disputa (quem ganhou a bola e como) no rodapé do placar.
var _dispute := ""
func _dispute_txt(d: String) -> void:
	_dispute = d
	events.append("disputa:" + d)

func _show_result(id: int) -> void:
	_set_stage("E")
	result = forced
	var ot: Array = P3DPlayBridge.OUTCOME_TXT.get(forced, [forced, "#ffffff"])
	result_detail = String(ot[0])
	_banner.text = String(ot[0])
	_banner.add_theme_color_override("font_color", Color(String(ot[1])))
	var sub := ""
	var mate_name := String((res_out.get("play", {}) as Dictionary).get("mate", ""))
	match forced:
		"PASSE": sub = "%s · %s" % [String(P3DPlayBridge.PASS_TYPES.get(ptype, {}).get("n", "PASSE")), mate_name.to_upper()]
		"ASSISTENCIA": sub = "%s MARCA!" % mate_name.to_upper()
		"CHANCE": sub = "A BOLA É SUA NA ÁREA"
		"INTERCEPTADO": sub = "O ADVERSÁRIO CORTA A LINHA DO PASSE"
		"DESARME": sub = "O MARCADOR CHEGA ANTES"
		"DUELO": sub = "DISPUTA FÍSICA"
		"DRIBLE": sub = String(P3DPlayBridge.DRIB_TYPES.get(ptype, {}).get("n", "DRIBLE"))
		"PROTEGIDA": sub = "O CORPO NA FRENTE DA BOLA"
		"GOL": sub = "DRIBLE E FINALIZAÇÃO"
		"IMPEDIMENTO": sub = "A BANDEIRA SUBIU"
	_banner_sub.text = sub
	_banner.visible = true
	_banner_sub.visible = true
	if forced in ["GOL", "ASSISTENCIA"]:
		AudioManager.sfx("goal")
		if fx_k > 0.0: world.set_excite(1.0)
		mates[0].play("comemora")
		# Fase 9: quem marcou escolhe uma comemoração (a animação não muda o resultado)
		var scorer: P3DRig = hero if forced == "GOL" else mates[clampi(_target_mate, 0, 1)]
		var cel := P3DRig.pick_celebration(sub, rng)
		scorer.play("comemora" if cel == "joelhos" else cel)
	elif forced in ["DESARME", "INTERCEPTADO", "DUELO"]:
		AudioManager.sfx("ooh")
	if forced == "CHANCE" and not _skip_all:
		_finish_btn.visible = true
		_hint.text = "TOQUE EM FINALIZAR"
		_hint.visible = true
	var hold := 0.5 if (reduced or not cine) else 1.4
	if forced == "CHANCE" and not _skip_all: hold = 3.0
	await _wait(hold, id)
	if id != _seq or stage == "FIM": return
	_end()

## Fim do lance: todos voltam para a posição (sem esperar) e a cena avisa quem chamou.
func _end() -> void:
	if stage == "FIM": return
	_finish_btn.visible = false
	_hint.visible = false
	if result == "": result = forced
	for r in home:
		if is_instance_valid(r): (r as Node3D).position = home[r]
	_set_stage("FIM")
	done.emit(result)

## Para os testes e o PULAR: completa o lance agora.
func fast_forward() -> void:
	skip()
