extends Control
## PIXEL 3D GOAL LAB: Fase 01 do "Pixel 3D Revolution".
##
## Laboratório independente: uma finalização de futebol em 3D com cara de pixel art.
## NÃO está ligado à carreira: não lê nem grava save, não chama o MatchEngine, não mexe no
## GameManager nem em Engine.time_scale. Os resultados (GOL, DEFESA, ERRO) são só do protótipo.
##
## Etapas: A aproximação (câmera apresenta atacante e bola) -> B preparação -> C swipe ->
## D chute (câmera acompanha a bola) -> E resultado -> F comemoração. PULAR CENA ou um toque
## fora do swipe pula. Todo o tempo passa pelo passo fixo da simulação (1/120 s), com a câmera
## lenta local (time_k): pular cena só adianta a mesma simulação, então o resultado é o mesmo.

signal done(result: String)

const PROFILES := {
	"ALTO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 2200, "outline": true, "particles": 1.3, "shadow_hi": true},
	"EQUILIBRADO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1400, "outline": true, "particles": 1.0},
	"ECONOMICO": {"shrink": 4, "shadows": false, "fog": false, "flares": false, "crowd": 450, "outline": false, "particles": 0.4},
}
const PROFILE_TXT := {"ALTO": "ALTO", "EQUILIBRADO": "EQUILIBRADO", "ECONOMICO": "ECONÔMICO"}
const KITS := [
	{"name": "VERMELHO", "shirt": Color("#c4182c"), "shorts": Color("#f2f2f2"), "socks": Color("#c4182c"), "num": Color("#ffffff")},
	{"name": "AZUL", "shirt": Color("#2a5fc9"), "shorts": Color("#f2f2f2"), "socks": Color("#2a5fc9"), "num": Color("#ffffff")},
	{"name": "VERDE", "shirt": Color("#1f8a4c"), "shorts": Color("#f2f2f2"), "socks": Color("#f2f2f2"), "num": Color("#ffffff")},
	{"name": "PRETO E OURO", "shirt": Color("#17171c"), "shorts": Color("#17171c"), "socks": Color("#ffd21f"), "num": Color("#ffd21f")},
	{"name": "BRANCO", "shirt": Color("#f2f2f2"), "shorts": Color("#14204a"), "socks": Color("#f2f2f2"), "num": Color("#14204a")},
]
const KEEPER_KIT := {"shirt": Color("#f08a1c"), "shorts": Color("#1c1c24"), "socks": Color("#f08a1c"), "gloves": Color("#e8ff5a"),
	"num": Color("#1c1c24"), "number": "1", "skin": Color("#b97a52"), "hair": Color("#111111")}
const CAMS := ["ATRÁS", "TV", "BAIXA"]
const STAGE_TXT := {"": "PRONTO", "A": "ETAPA A · APROXIMAÇÃO", "B": "ETAPA B · PREPARAÇÃO", "C": "ETAPA C · DESLIZE PARA CHUTAR",
	"D": "ETAPA D · CHUTE", "E": "ETAPA E · RESULTADO", "F": "ETAPA F · COMEMORAÇÃO", "FIM": "FIM DO LANCE"}

var ball_spot := Vector3(-1.4, P3DBall.R, 15.5)
var kick_spot := Vector3(-1.72, 0.0, 15.95)        # pé de apoio ao lado da bola (chute de direita)
var run_start := Vector3(-2.15, 0.0, 17.3)      # corrida curta: ~1,4 m até a bola
const KEEPER_HOME := Vector3(0.0, 0.0, 0.55)
const RUN_TIME := 0.5
const SIM_DT := 1.0 / 120.0
const REACH := 2.05            # dos pés às mãos com o goleiro esticado
const PUSH_SPEED := 4.2        # deslocamento lateral do goleiro no impulso (m/s)
const MAX_PUSH := 1.5

var profile_name := "EQUILIBRADO"
var reduced := false
var dev := true
var cam_mode := 0
var kit_i := 0
var stage := ""
var result := ""
var result_detail := ""
var shot := {}
var events: Array[String] = []
var time_k := 1.0
var seed_value := -1            # >= 0: sorteio fixo (testes); -1: aleatório
var rng := RandomNumberGenerator.new()
var fps_now := 0.0
var fps_avg := 0.0

var svc: SubViewportContainer
var sv: SubViewport
var world: P3DWorld
var cam: Camera3D
var shooter: P3DRig
var keeper: P3DRig
var ball: P3DBall
var _preview: MultiMeshInstance3D
var _reticle: MeshInstance3D

# UI
var _title: Label
var _stage_lbl: Label
var _dev_lbl: Label
var _banner: Label
var _banner_sub: Label
# v23.9 (Fase 9): faixa do autor do gol (só na partida) e ponto onde a bola entrou
var _strip: PanelContainer
var _strip_top: Label
var _strip_bot: Label
var scorer := ""
var minute_txt := ""
var assist := false
var score_fn := Callable()
var strip_text := ""
var shot_log: Array[String] = []
var _goal_at := Vector3.ZERO
# v24.0 (Fase 10): efeitos discretos. Todos somem com "movimento reduzido"; o rastro também no ECONÔMICO.
const TRAIL_N := 12
const TRAIL_MIN_SPEED := 14.0
var _trail: MeshInstance3D
var _trail_im: ImmediateMesh
var _trail_pts := PackedVector3Array()
var trail_count := 0             # pontos do rastro no último quadro (testes)
var _vig: ColorRect
var vignette_k := 0.0            # força da borda escura da câmera lenta (testes)
var _ui_t := 0.0
## v24.4: aquecimento dos efeitos. No renderizador Compatibilidade (OpenGL ES 3, o do Android) o
## sombreador só é compilado no primeiro desenho; sem isso, o rastro e a borda escura compilavam
## no meio do chute e o celular engasgava justo ali. Nos primeiros quadros depois de montar a cena,
## os dois são desenhados transparentes (não aparecem) e o primeiro chute já sai liso.
const FX_WARM_FRAMES := 3
var fx_warm_left := FX_WARM_FRAMES   # quadros de aquecimento que faltam (testes)
var fx_warmed := false               # os dois efeitos já foram desenhados uma vez (testes)
var _hint: Label
var _power_bg: ColorRect
var _power_fill: ColorRect
var _btn := {}
var _font_big: Font
var _font_ui: Font

# sequência e simulação
var _seq := 0
var _skip_req := false
var _skip_intro := false
var _acc := 0.0
var _sim_time := 0.0
var _phase := ""               # "", "runup", "kick", "after", "cel_run", "cel"
var _run_t := 0.0
var _kick_t := 0.0
var _launched := false
var _launch_time := 0.0
var _react_delay := 0.2
var _gk := {}
var _saved := false
var _post_hit := false
var _cel_from := Vector3.ZERO
var _cel_to := Vector3.ZERO
var _cel_t := 0.0
var celebration := ""          # Fase 9: comemoração escolhida no último gol (os testes leem)
var _result_time := 0.0
# câmera
var _shot_name := "orbit"
var _blend_from := Transform3D()
var _fov_from := 45.0
var _blend_t := 1.0
var _blend_dur := 0.6
var _cam_clock := 0.0
var _chase_pos := Vector3.ZERO
var _shake := 0.0
var _slow_to := 1.0
var _slow_until := 0.0
var _slow_used := false
# swipe
var _touching := false
var _pts := PackedVector2Array()
var _t_down := 0
var _use_mouse := false
var _last_hint := ""
# efeitos e áudio
var _fx: Array[CPUParticles3D] = []
var _sfx_pool: Array[AudioStreamPlayer] = []
var _amb: AudioStreamPlayer
var _streams := {}
var _fps_frames := 0
var _fps_time := 0.0
## v24.2 (Fase 12): amostras ignoradas no começo do lance (carregamento e compilação de sombreadores
## engasgam o primeiro segundo e não dizem nada sobre o aparelho)
const FPS_WARMUP := 2
var _fps_skip := 0
var _fps_hist: Array[float] = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	reduced = _initial_reduced()
	dev = OS.is_debug_build()
	_use_mouse = not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false))
	_font_big = load("res://assets/fonts/Teko.ttf")
	_font_ui = load("res://assets/fonts/Exo2.ttf")
	_build_view()
	_build_scene()
	_build_ui()
	_build_audio()
	set_profile(profile_name)
	restart()

## Animações reduzidas: começa com a configuração do jogo (só leitura); o botão muda só aqui.
func _initial_reduced() -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	if sm and sm.get("settings") is Dictionary:
		return String((sm.settings as Dictionary).get("anim", "full")) == "reduced"
	return false

func _exit_tree() -> void:
	for p in _sfx_pool: p.stop()
	if _amb: _amb.stop()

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
	_vig = ColorRect.new()
	_vig.name = "VinhetaCameraLenta"
	_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vsh := Shader.new()
	vsh.code = "shader_type canvas_item;\nuniform float k = 0.0;\nvoid fragment() {\n\tvec2 d = (UV - 0.5) * vec2(1.0, 0.72);\n\tfloat v = smoothstep(0.30, 0.68, length(d));\n\tCOLOR = vec4(0.0, 0.0, 0.0, v * k);\n}\n"
	var vm := ShaderMaterial.new()
	vm.shader = vsh
	_vig.material = vm
	_vig.visible = false
	add_child(_vig)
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
	cam.fov = 45.0
	cam.near = 0.05
	cam.far = 220.0
	sv.add_child(cam)
	cam.current = true
	shooter = P3DRig.make(KITS[0])
	sv.add_child(shooter)
	keeper = P3DRig.make(KEEPER_KIT, true)
	sv.add_child(keeper)
	ball = P3DBall.new()
	sv.add_child(ball)
	ball.event.connect(_on_ball)
	# mira: anel no gol e trajetória pontilhada
	var um := StandardMaterial3D.new()
	um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	um.albedo_color = Color("#ffd21f")
	um.no_depth_test = true
	_reticle = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.34
	tm.rings = 12
	tm.ring_segments = 4
	_reticle.mesh = tm
	_reticle.rotation = Vector3(PI * 0.5, 0, 0)
	_reticle.material_override = um
	_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle.visible = false
	sv.add_child(_reticle)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dot := BoxMesh.new()
	dot.size = Vector3(0.09, 0.09, 0.09)
	mm.mesh = dot
	mm.instance_count = 16
	_preview = MultiMeshInstance3D.new()
	_preview.multimesh = mm
	_preview.material_override = um
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.visible = false
	sv.add_child(_preview)

func _label(txt: String, font: Font, sz: int, col: Color, outline := 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color("#0a0608"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build_ui() -> void:
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_right = -20
	top.offset_top = 18
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_title = _label("PIXEL 3D GOAL LAB", _font_big, 46, Color("#ffd21f"), 8)
	top.add_child(_title)
	_stage_lbl = _label("", _font_big, 30, Color("#ffffff"), 6)
	top.add_child(_stage_lbl)
	_dev_lbl = _label("", _font_ui, 17, Color("#8affa8"), 4)
	top.add_child(_dev_lbl)
	_banner = _label("", _font_big, 132, Color.WHITE, 14)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.anchor_top = 0.24
	_banner.anchor_bottom = 0.24
	_banner.offset_left = 0
	_banner.offset_right = 0
	_banner.visible = false
	add_child(_banner)
	_banner_sub = _label("", _font_big, 38, Color.WHITE, 8)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.anchor_left = 0.0
	_banner_sub.anchor_right = 1.0
	_banner_sub.anchor_top = 0.24
	_banner_sub.anchor_bottom = 0.24
	_banner_sub.offset_top = 150
	_banner_sub.visible = false
	add_child(_banner_sub)
	_strip = PanelContainer.new()
	_strip.name = "FaixaDoGol"
	var strip_sb := StyleBoxFlat.new()
	strip_sb.bg_color = Color(0.04, 0.06, 0.12, 0.86)
	strip_sb.border_color = Color("#ffd21f")
	strip_sb.border_width_left = 10
	strip_sb.corner_radius_top_right = 10
	strip_sb.corner_radius_bottom_right = 10
	strip_sb.content_margin_left = 26
	strip_sb.content_margin_right = 26
	strip_sb.content_margin_top = 10
	strip_sb.content_margin_bottom = 12
	_strip.add_theme_stylebox_override("panel", strip_sb)
	_strip.anchor_left = 0.0
	_strip.anchor_top = 0.66
	_strip.anchor_bottom = 0.66
	_strip.offset_left = 0
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip_top = _label("", _font_big, 40, Color("#ffd21f"), 6)
	_strip_bot = _label("", _font_big, 32, Color.WHITE, 6)
	vb.add_child(_strip_top)
	vb.add_child(_strip_bot)
	_strip.add_child(vb)
	_strip.visible = false
	add_child(_strip)
	_hint = _label("DESLIZE O DEDO EM DIREÇÃO AO GOL", _font_big, 40, Color("#ffd21f"), 8)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.anchor_left = 0.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 0.66
	_hint.anchor_bottom = 0.66
	_hint.offset_left = 24
	_hint.offset_right = -24
	_hint.visible = false
	add_child(_hint)
	_power_bg = ColorRect.new()
	_power_bg.color = Color(0, 0, 0, 0.55)
	_power_bg.anchor_left = 0.15
	_power_bg.anchor_right = 0.85
	_power_bg.anchor_top = 0.74
	_power_bg.anchor_bottom = 0.74
	_power_bg.offset_bottom = 18
	_power_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_bg.visible = false
	add_child(_power_bg)
	_power_fill = ColorRect.new()
	_power_fill.color = Color("#ffd21f")
	_power_fill.anchor_bottom = 1.0
	_power_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_bg.add_child(_power_fill)
	# botões: duas fileiras de quatro, embaixo (funciona em telas estreitas e largas)
	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -196
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.08, 0.82)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 12
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var defs := [[["start", "INICIAR"], ["restart", "REINICIAR"], ["skip", "PULAR CENA"], ["kit", "UNIFORME"]],
		[["cam", "CÂMERA"], ["reduced", "ANIM. REDUZ."], ["profile", "PERFIL"], ["dev", "DEV"]]]
	for row in defs:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		rows.add_child(h)
		for d in row:
			var b := Button.new()
			b.name = "btn_" + String(d[0])
			b.text = String(d[1])
			b.custom_minimum_size = Vector2(0, 76)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.add_theme_font_override("font", _font_big)
			b.add_theme_font_size_override("font_size", 27)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_on_button.bind(String(d[0])))
			h.add_child(b)
			_btn[String(d[0])] = b
	_refresh_buttons()

func _build_audio() -> void:
	var bus := "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	for _i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_sfx_pool.append(p)
	for n in ["kick", "whoosh", "save", "impact", "net", "goal", "crowd_roar", "applause", "ooh", "whistle", "fall", "drum", "post", "bounce"]:
		var path := "res://assets/audio/sfx/%s.wav" % n
		if ResourceLoader.exists(path): _streams[n] = load(path)
	var amb_path := "res://assets/audio/ambient/torcida.ogg"
	if ResourceLoader.exists(amb_path):
		var st: AudioStream = load(amb_path)
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		_amb = AudioStreamPlayer.new()
		_amb.bus = "Ambient" if AudioServer.get_bus_index("Ambient") != -1 else bus
		_amb.stream = st
		_amb.volume_db = -9.0
		add_child(_amb)
		_amb.play()

func _sfx(n: String, db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(n): return
	var pick: AudioStreamPlayer = null
	var oldest := -1.0
	for p in _sfx_pool:
		if not p.playing:
			pick = p
			break
		if p.get_playback_position() > oldest:    # v22.8: todos ocupados: corta o que já tocou mais
			oldest = p.get_playback_position()
			pick = p
	pick.stream = _streams[n]
	pick.volume_db = db
	pick.pitch_scale = pitch
	pick.play()

# ---------------------------------------------------------------- controles

func _on_button(id: String) -> void:
	match id:
		"start": start()
		"restart": restart()
		"skip": skip()
		"kit": cycle_kit()
		"cam": cycle_camera()
		"reduced": set_reduced(not reduced)
		"profile": set_profile({"ALTO": "EQUILIBRADO", "EQUILIBRADO": "ECONOMICO"}.get(profile_name, "ALTO"))
		"dev":
			dev = not dev
			_refresh_buttons()

func _refresh_buttons() -> void:
	if _btn.is_empty(): return
	(_btn.cam as Button).text = "CÂM: " + String(CAMS[cam_mode])
	(_btn.reduced as Button).text = "REDUZ.: " + ("SIM" if reduced else "NÃO")
	(_btn.profile as Button).text = String(PROFILE_TXT.get(profile_name, profile_name))
	(_btn.dev as Button).text = "DEV: " + ("SIM" if dev else "NÃO")
	(_btn.kit as Button).text = String(KITS[kit_i].name)
	(_btn.start as Button).disabled = stage not in ["", "FIM"]
	(_btn.skip as Button).disabled = stage in ["", "C", "FIM"]
	_dev_lbl.visible = dev

func cycle_kit() -> void:
	kit_i = (kit_i + 1) % KITS.size()
	shooter.set_kit(KITS[kit_i])
	_refresh_buttons()

func cycle_camera() -> void:
	cam_mode = (cam_mode + 1) % CAMS.size()
	if stage in ["", "B", "C"]: _cam("swipe" if stage != "" else "orbit", 0.5)
	_refresh_buttons()

func set_reduced(v: bool) -> void:
	reduced = v
	if reduced:
		_shake = 0.0
		_slow_to = 1.0
		time_k = 1.0
	_refresh_buttons()

func set_profile(n: String) -> void:
	if not PROFILES.has(n): return
	profile_name = n
	var p: Dictionary = PROFILES[n]
	svc.stretch_shrink = int(p.shrink)
	world.apply_profile(p)
	P3DArt.set_outline(bool(p.outline))
	if ball and ball.mesh and ball.mesh.material_override:
		(ball.mesh.material_override as StandardMaterial3D).next_pass = P3DArt.outline_mat() if bool(p.outline) else null
	_refresh_buttons()

func render_size() -> Vector2i:
	return sv.size

# ---------------------------------------------------------------- sequência

## Volta tudo para o começo (bola na marca, atacante e goleiro em posição).
func restart() -> void:
	_seq += 1
	stage = ""
	result = ""
	result_detail = ""
	events.clear()
	shot = {}
	time_k = 1.0
	_slow_to = 1.0
	_slow_used = false
	_skip_req = false
	_skip_intro = false
	_phase = ""
	_launched = false
	_saved = false
	_post_hit = false
	_touching = false
	_pts = PackedVector2Array()
	_gk = {"phase": "wait"}
	_cross_t = 0.0
	_head_started = false
	ball.place(cross_from if header else ball_spot)
	shooter.position = run_start
	shooter.rotation = Vector3.ZERO
	shooter.look_at(Vector3(ball_spot.x, 0, ball_spot.z - 6.0), Vector3.UP)
	shooter.play("idle", 0.0)
	keeper.position = KEEPER_HOME
	keeper.rotation = Vector3(0, PI, 0)
	keeper.play("espera", 0.0)
	_reticle.visible = false
	_preview.visible = false
	_banner.visible = false
	_banner_sub.visible = false
	_strip.visible = false
	strip_text = ""
	shot_log.clear()
	_trail_pts.clear()
	_hint.visible = false
	_power_bg.visible = false
	world.set_excite(0.2)
	for f in _fx:
		if is_instance_valid(f): f.queue_free()
	_fx.clear()
	_cam("orbit", 0.0)
	_set_stage("")

func _set_stage(s: String) -> void:
	stage = s
	_stage_lbl.text = String(STAGE_TXT.get(s, s))
	_refresh_buttons()

## INICIAR FINALIZAÇÃO.
func start() -> void:
	if stage == "FIM": restart()
	if stage != "": return
	if seed_value >= 0: rng.seed = seed_value
	else: rng.randomize()
	_run(_seq)

## PULAR CENA: na apresentação vai direto ao swipe; depois do chute, termina o lance na hora.
func skip() -> void:
	if match_mode and stage in ["A", "B", "C"]:
		_skip_all = true
		_skip_req = true
		return
	if stage in ["A", "B"]:
		_skip_intro = true
		_skip_req = true
	elif stage in ["D", "E", "F"]:
		_skip_req = true

func _wait(t: float, id: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		if id != _seq or not is_inside_tree(): return false
		if _skip_req or _skip_intro:
			_skip_req = false
			return id == _seq
		await get_tree().process_frame
	return id == _seq

func _run(id: int) -> void:
	_set_stage("A")
	shooter.play("idle")
	keeper.play("espera")
	_cam("orbit", 0.6)
	if not await _wait(1.0 if reduced else 2.6, id): return
	_set_stage("B")
	shooter.play("preparo")
	keeper.play("preparo")
	_cam("swipe", 0.3 if (reduced or _skip_intro) else 1.0)
	shooter.look_at(Vector3(ball_spot.x + 0.2, 0, ball_spot.z - 8.0), Vector3.UP)
	if not await _wait(0.5 if reduced else 1.3, id): return
	# espera a câmera assentar: a mira depende dela
	while _blend_t < 1.0:
		if id != _seq: return
		await get_tree().process_frame
	_skip_intro = false
	_skip_req = false
	_set_stage("C")
	_hint.text = "DESLIZE O DEDO EM DIREÇÃO AO GOL"
	_hint.visible = true

## Chute a partir de um gesto já pronto (usado pela entrada de toque e pelos testes).
func swipe(points: PackedVector2Array, dur: float) -> Dictionary:
	if stage != "C" or (match_mode and resolved): return {"valid": false, "reason": "fora da etapa do swipe"}
	var s := P3DShot.from_swipe(points, dur, size.y, aim)
	if not bool(s.valid):
		_hint.text = String(s.reason).to_upper()
		_last_hint = String(s.reason)
		return s
	if match_mode:
		# v22.3: o gesto vira intenção e vai para o MatchEngine (uma vez); a cena mostra o que voltou
		if resolver.is_valid() and not resolved:
			if not _resolve(P3DMatchBridge.intent_from_swipe(s, shot_type)): return s
		shot = forced_shot(forced, s.target, float(s.power))
		shot.len = s.get("len", 0.0)
	else:
		shot = s
	_kick_seq(_seq)
	return s

func _kick_seq(id: int) -> void:
	_set_stage("D")
	_hint.visible = false
	_power_bg.visible = false
	_reticle.visible = false
	_preview.visible = false
	_phase = "cross" if header else "runup"
	_run_t = 0.0
	_cross_t = 0.0
	_head_started = false
	_run_from = shooter.position
	shooter.play("corrida", 0.1)
	shooter.look_at(kick_spot + (kick_spot - _run_from), Vector3.UP)
	_aim_flat = Vector3(float(shot.target.x) * 0.5 + ball_spot.x * 0.5, 0, -2.0)
	if header: _sfx("kick", -5.0, 1.15)   # o cruzamento sai da ponta
	# até sair um resultado (ou o tempo do lance acabar)
	var t0 := Time.get_ticks_msec()
	while result == "":
		if id != _seq or not is_inside_tree(): return
		if _skip_req:
			_skip_req = false
			_fast_forward()
			break
		if _launched and _sim_time - _launch_time > 4.5:
			_finish("ERRO", "A BOLA PAROU NO CAMINHO")
		if Time.get_ticks_msec() - t0 > 20000: _finish("ERRO", "TEMPO ESGOTADO")
		await get_tree().process_frame
	if id != _seq: return
	if stage == "FIM": return
	_set_stage("E")
	_show_banner()
	# v23.9 (Fase 9): no gol, a câmera passa para trás da rede e mostra a rede estufando
	var net_cut := result == "GOL" and cine and not reduced
	# v24.4: na partida, lance sem gol segue mais rápido (o gol mantém o tempo de festa)
	var quick := match_mode and result != "GOL"
	if not await _wait_sim(0.5 if net_cut else (0.9 if quick else 1.3), id):
		if id != _seq: return
		_fast_forward()
		return
	if net_cut:
		_cam("net_back", 0.3)
		if not await _wait_sim(0.8, id):
			if id != _seq: return
			_fast_forward()
			return
	_set_stage("F")
	_celebrate()
	if not await _wait_sim(1.6 if (reduced or not cine) else (1.5 if quick else (2.2 if match_mode else 3.0)), id):
		if id != _seq: return
	_end_lance()

var _run_from := Vector3.ZERO
var _aim_flat := Vector3.ZERO

## Espera um tempo de simulação (respeita a câmera lenta). false = pulou ou reiniciou.
func _wait_sim(t: float, id: int) -> bool:
	var s0 := _sim_time
	while _sim_time - s0 < t:
		if id != _seq or not is_inside_tree(): return false
		if _skip_req:
			_skip_req = false
			return false
		await get_tree().process_frame
	return true

## Pular: roda a mesma simulação até o fim, sem desenhar, e vai para o quadro final.
func _fast_forward() -> void:
	var n := 0
	while result == "" and n < 1440:
		_sim_step(SIM_DT)
		n += 1
	if result == "": _finish("ERRO", "A BOLA PAROU NO CAMINHO")
	time_k = 1.0
	_slow_to = 1.0
	_show_banner()
	_celebrate()
	for _k in 60: _sim_step(SIM_DT)
	_end_lance()

func _end_lance() -> void:
	time_k = 1.0
	_slow_to = 1.0
	_set_stage("FIM")
	_show_banner()
	done.emit(result)

# ---------------------------------------------------------------- simulação

func _process(delta: float) -> void:
	_fps_frames += 1
	_fps_time += delta
	if _fps_time >= 0.5:
		fps_now = _fps_frames / _fps_time
		if _fps_skip > 0: _fps_skip -= 1
		else: _fps_hist.append(fps_now)
		if _fps_hist.size() > 20: _fps_hist.pop_front()
		var s := 0.0
		for f in _fps_hist: s += f
		fps_avg = s / maxf(_fps_hist.size(), 1)
		_fps_frames = 0
		_fps_time = 0.0
		if dev: _update_dev()
	# câmera lenta local (nunca Engine.time_scale)
	if Time.get_ticks_msec() > _slow_until and _slow_to < 1.0 and _slow_until > 0: _slow_to = 1.0
	time_k = move_toward(time_k, 1.0 if reduced else _slow_to, delta * 3.5)
	var sd := delta * time_k
	_acc += sd
	var n := 0
	while _acc >= SIM_DT and n < 16:
		_sim_step(SIM_DT)
		_acc -= SIM_DT
		n += 1
	if n >= 16: _acc = 0.0
	world.step(sd)
	var now := Time.get_ticks_msec()
	for i in range(_fx.size() - 1, -1, -1):
		var f := _fx[i]
		if not is_instance_valid(f):
			_fx.remove_at(i)
		elif now > int(f.get_meta("until", 0)):
			f.queue_free()
			_fx.remove_at(i)
		else:
			f.speed_scale = time_k
	_slowmo_check()
	_update_camera(delta)
	_update_fx_ui(delta)
	# na partida: se o aparelho não aguenta, cai para o perfil econômico (vale até fechar o jogo)
	# v24.1: o ALTO desce para o EQUILIBRADO se o aparelho não aguenta (sem marcar o aparelho como fraco)
	if match_mode and profile_name == "ALTO" and _fps_hist.size() >= 3 and fps_avg < 28.0:
		alto_cap = true
		set_profile("EQUILIBRADO")
		_fps_hist.clear()
	if match_mode and profile_name == "EQUILIBRADO" and _fps_hist.size() >= 3 and fps_avg < 26.0:
		auto_profile = "ECONOMICO"
		set_profile("ECONOMICO")

func _sim_step(dt: float) -> void:
	_sim_time += dt
	shooter.step(dt)
	keeper.step(dt)
	match _phase:
		"cross":
			_cross_step(dt)
		"head_after":
			_kick_t += dt
			if _kick_t > 0.75:
				_phase = "after"
				shooter.play("idle", 0.2)
		"runup":
			_run_t += dt
			var k := clampf(_run_t / RUN_TIME, 0.0, 1.0)
			shooter.position = _run_from.lerp(kick_spot, k)
			if k >= 1.0:
				_phase = "kick"
				_kick_t = 0.0
				shooter.look_at(_aim_flat, Vector3.UP)
				shooter.play("chute", 0.05)
		"kick":
			_kick_t += dt
			if not _launched and _kick_t >= P3DRig.KICK_HIT: _launch()
			if _kick_t > 0.3 and _kick_t < 0.6: shooter.position += -shooter.global_transform.basis.z * dt * 0.8
			if _kick_t > 0.8:
				_phase = "after"
				shooter.play("idle", 0.2)
		"cel_run":
			_cel_t += dt
			if celebration == "joelhos":
				# corre e desliza de joelhos na grama, freando até parar
				var kk := clampf(_cel_t / 1.3, 0.0, 1.0)
				shooter.position = _cel_from.lerp(_cel_to, 1.0 - (1.0 - kk) * (1.0 - kk))
				if kk >= 0.4 and shooter.current() != "joelhos": shooter.play("joelhos", 0.12)
				if kk >= 1.0: _phase = "cel"
			else:
				var k2 := clampf(_cel_t / 0.9, 0.0, 1.0)
				shooter.position = _cel_from.lerp(_cel_to, k2)
				if k2 >= 1.0:
					_phase = "cel"
					shooter.play(celebration if celebration != "" else "comemora", 0.15)
	if match_mode and forced == "IMPEDIMENTO" and _launched and result == "" and _sim_time - _launch_time >= OFFSIDE_CALL_AT:
		_call_offside()
	if _launched and not _gk.get("reacted", false) and _sim_time - _launch_time >= _react_delay:
		_keeper_react()
	_keeper_step(dt)
	# v22.3: na partida o goleiro só encosta na bola quando o motor decidiu DEFESA
	if _phase != "cross":
		ball.step(dt, _keeper_points() if not _saved and (not match_mode or forced == "DEFESA") else [])

## v25.4: o cruzamento voa da ponta até a cabeça do herói, que corre e salta no tempo certo;
## a cabeçada sai da altura em que a testa encontrou a bola (a física do chute segue igual daí em diante).
func _cross_step(dt: float) -> void:
	_cross_t += dt
	var run_end := CROSS_TIME - P3DRig.HEAD_HIT
	var kr := clampf(_cross_t / maxf(run_end, 0.05), 0.0, 1.0)
	shooter.position = _run_from.lerp(kick_spot, kr)
	if kr >= 1.0 and not _head_started:
		_head_started = true
		shooter.look_at(_aim_flat, Vector3.UP)
		shooter.play("cabeceio", 0.05)
	var k := clampf(_cross_t / CROSS_TIME, 0.0, 1.0)
	var hit := kick_spot + Vector3(0.0, 2.0, -0.1)
	ball.place(cross_from.lerp(hit, k) + Vector3(0.0, CROSS_APEX * 4.0 * k * (1.0 - k), 0.0))
	if k >= 1.0:
		head_hit = shooter.head_point()
		ball.place(head_hit)
		_phase = "head_after"
		_kick_t = 0.0
		_launch()

## v24.4: apito e bandeira na hora do chute; o lance já não vale (a bola pode até entrar).
func _call_offside() -> void:
	_finish("IMPEDIMENTO", String(FORCED_DETAIL.IMPEDIMENTO))
	_sfx("whistle", 0.0)
	_slow_to = 1.0
	world.set_excite(0.25)

func _launch() -> void:
	_launched = true
	_launch_time = _sim_time
	# v25.4: cabeçada sai mais lenta que um chute e sem efeito
	var spd := clampf(float(shot.speed) * 0.72, 13.0, 21.0) if header else float(shot.speed)
	var crv := 0.0 if header else float(shot.curve)
	var v := P3DShot.launch(ball.position, shot.target, spd, crv)
	ball.kick(v, crv)
	_react_delay = 0.17 + rng.randf_range(0.0, 0.06)
	if forced == "GOL": _react_delay = 0.28 + rng.randf_range(0.0, 0.08)
	elif forced == "DEFESA": _react_delay = 0.1
	var pw := float(shot.power)
	_sfx("kick", 2.0, 0.9 + pw * 0.25)
	_sfx("whoosh", -6.0, 0.8 + pw * 0.4)
	if not header: _burst("dust", ball.position, 1.0)
	_kick_shake(0.08 + pw * 0.12)
	_chase_pos = cam.global_position
	_cam("chase", 0.35)

func _kick_shake(a: float) -> void:
	if not reduced: _shake = maxf(_shake, a)

## Câmera lenta quando a bola chega ao gol pelo lado de dentro (só com animações completas).
func _slowmo_check() -> void:
	if reduced or not cine or _slow_used or not _launched or result != "" or not ball.flying: return
	if ball.position.z > 3.2 or ball.vel.z >= 0.0: return
	var t := P3DShot.time_to_z(ball.position, ball.vel, 0.0)
	if t < 0.0: return
	var at := P3DShot.at(ball.position, ball.vel, 0.0 if ball.touched else ball.curve, t)
	if P3DShot.inside_frame(at, P3DBall.R):
		_slow_used = true
		_slow_to = 0.3
		_slow_until = Time.get_ticks_msec() + 1100

# ---------------------------------------------------------------- goleiro

## O goleiro lê a trajetória depois do tempo de reação e escolhe a defesa:
## bloqueio (bola no corpo), alta (salto), mergulho, rasteira ou espalmada para os lados.
func _keeper_react() -> void:
	_gk.reacted = true
	if ball.held_by != null or not ball.flying: return
	var t := P3DShot.time_to_z(ball.position, ball.vel, KEEPER_HOME.z)
	if t < 0.0: return
	var cross := P3DShot.at(ball.position, ball.vel, 0.0 if ball.touched else ball.curve, t)
	# lance da partida com GOL já decidido: metade das vezes o goleiro vai no canto errado
	if forced == "GOL" and rng.randf() < 0.5: cross.x = -cross.x
	var dx := cross.x - keeper.position.x
	var h := cross.y
	_gk.cross = cross
	# bola claramente para fora: só acompanha com os olhos e dá um passo
	if absf(cross.x) > P3DShot.GOAL_HALF + 1.0 or h > P3DShot.GOAL_H + 0.9:
		_gk_set("watch", "preparo", keeper.position + Vector3(clampf(dx, -0.4, 0.4), 0, 0), 0.0, 0.0, 0.35)
		return
	var side := signf(dx) if absf(dx) > 0.01 else 1.0
	var tag := "esq" if side > 0.0 else "dir"     # o goleiro olha para +Z: o lado +X é a esquerda dele
	var fast := ball.vel.length() > 23.0
	if absf(dx) < 0.55 and h < 1.75:
		_gk_set("block", "bloqueio", Vector3(cross.x, 0, KEEPER_HOME.z), 0.0, 0.0, clampf(t, 0.12, 0.3))
	elif absf(dx) < 1.1 and h >= 1.75:
		var lift := clampf(h - 2.3, 0.0, 0.55)
		_gk_set("high", "alta", Vector3(cross.x - side * 0.15, lift, KEEPER_HOME.z), 0.0, 0.0, clampf(t, 0.18, 0.4))
	else:
		var anim := ("rasteira_" if h < 0.6 else ("espalmada_" if fast else "mergulho_")) + tag
		var lift2 := clampf(h - REACH * 0.96, 0.0, 0.55)
		var th := acos(clampf((h - lift2 - 0.15) / REACH, -0.05, 0.97))
		var feet_x := cross.x - side * REACH * sin(th)
		var shift := clampf(feet_x - keeper.position.x, -minf(MAX_PUSH, PUSH_SPEED * t), minf(MAX_PUSH, PUSH_SPEED * t))
		var dur := clampf(t, 0.2, 0.55)
		# sem tempo para esticar tudo: o giro fica pela metade
		var roll := side * th * clampf(t / 0.22, 0.35, 1.0)
		_gk_set("dive", anim, Vector3(keeper.position.x + shift, lift2, KEEPER_HOME.z), roll, 0.0, dur)
	if String(_gk.kind) == "dive": _sfx("whoosh", -10.0, 1.3)

func _gk_set(kind: String, anim: String, to: Vector3, roll: float, _pitch: float, dur: float) -> void:
	_gk.kind = kind
	_gk.phase = "move"
	_gk.t = 0.0
	_gk.dur = dur
	_gk.from = keeper.position
	_gk.to = to
	_gk.roll0 = keeper.rotation.z
	_gk.roll = roll
	keeper.play(anim, 0.06)

func _keeper_step(dt: float) -> void:
	var ph := String(_gk.get("phase", "wait"))
	if ph == "move":
		_gk.t = float(_gk.t) + dt
		var k := clampf(float(_gk.t) / float(_gk.dur), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 2.2)
		var to: Vector3 = _gk.to
		var from: Vector3 = _gk.from
		var p := from.lerp(to, e)
		if String(_gk.kind) in ["dive", "high"]: p.y = to.y * sin(k * PI * 0.5)
		keeper.position = p
		keeper.rotation = Vector3(0, PI, lerpf(float(_gk.roll0), float(_gk.roll), e))
		if k >= 1.0:
			_gk.phase = "hold"
			_gk.t = 0.0
	elif ph == "hold":
		_gk.t = float(_gk.t) + dt
		if String(_gk.kind) == "dive" and float(_gk.t) > 0.25:
			_gk.phase = "fall"
			_gk.t = 0.0
			_gk.from = keeper.position
			_gk.roll0 = keeper.rotation.z
	elif ph == "fall":
		_gk.t = float(_gk.t) + dt
		var k2 := clampf(float(_gk.t) / 0.3, 0.0, 1.0)
		var from2: Vector3 = _gk.from
		keeper.position = Vector3(from2.x, lerpf(from2.y, 0.0, k2), from2.z)
		var lie := signf(float(_gk.roll)) * 1.45
		keeper.rotation = Vector3(0, PI, lerpf(float(_gk.roll0), lie, k2))
		if k2 >= 1.0:
			_gk.phase = "down"
			_burst("dust", keeper.position + Vector3(signf(float(_gk.roll)) * 0.9, 0.05, 0), 0.6)
			_sfx("fall", -6.0)
	elif ph == "getup":
		_gk.t = float(_gk.t) + dt
		var k3 := clampf(float(_gk.t) / 0.45, 0.0, 1.0)
		var from3: Vector3 = _gk.from
		keeper.position = from3.lerp(Vector3(from3.x, 0.0, from3.z), k3)
		keeper.rotation = Vector3(0, PI, lerpf(float(_gk.roll0), 0.0, k3))
		if k3 >= 1.0: _gk.phase = "stand"

## Pontos de contato do goleiro: luvas, antebraços, cabeça, peito, quadril e canelas [posição, raio].
func _keeper_points() -> Array:
	if forced in ["GOL", "ERRO"]: return []     # o resultado da partida manda: o goleiro não toca na bola
	var j: Dictionary = keeper.j
	if forced == "DEFESA":
		# defesa decidida: luvas e corpo um pouco maiores para o contato acontecer sempre
		var big := [[keeper.hand_l.global_position, 0.34], [keeper.hand_r.global_position, 0.34],
			[(j.spine as Node3D).global_position + (j.spine as Node3D).global_transform.basis.y * 0.28, 0.4],
			[(j.hips as Node3D).global_position, 0.36], [(j.head as Node3D).global_position, 0.26]]
		return big
	var pts := [[keeper.hand_l.global_position, 0.17], [keeper.hand_r.global_position, 0.17],
		[(j.fore_l as Node3D).global_position, 0.11], [(j.fore_r as Node3D).global_position, 0.11],
		[(j.head as Node3D).global_position + (j.head as Node3D).global_transform.basis.y * 0.17, 0.16],
		[(j.spine as Node3D).global_position + (j.spine as Node3D).global_transform.basis.y * 0.28, 0.24],
		[(j.hips as Node3D).global_position, 0.22],
		[(j.shin_l as Node3D).global_position, 0.12], [(j.shin_r as Node3D).global_position, 0.12]]
	return pts

# ---------------------------------------------------------------- eventos da bola

func _on_ball(kind: String, at: Vector3) -> void:
	events.append(kind)
	match kind:
		"keeper":
			if _saved or result != "": return
			_saved = true
			var spd := ball.vel.length()
			var k := String(_gk.get("kind", ""))
			var catch_it := (k in ["block", "high", ""] and spd < 26.0) or (k == "dive" and spd < 16.0) or (k == "watch" and spd < 20.0)
			if match_mode and rebound_show: catch_it = false      # v22.3: o motor deu rebote: o goleiro espalma
			if catch_it:
				var hm := (keeper.hand_l.global_position + keeper.hand_r.global_position) * 0.5
				ball.global_position = hm + Vector3(0, 0, 0.12)
				ball.hold(keeper.hand_l, ball.global_position - keeper.hand_l.global_position)
				_sfx("save", 0.0, 0.95)
				_finish("DEFESA", "ENCAIXOU")
			else:
				var side := signf(at.x - keeper.position.x) if absf(at.x - keeper.position.x) > 0.05 else 1.0
				ball.vel = Vector3(side * rng.randf_range(4.0, 7.0), absf(ball.vel.y) * 0.3 + rng.randf_range(2.0, 3.5), absf(ball.vel.z) * 0.22 + 1.2)
				ball.curve = 0.0
				ball.flying = true
				_sfx("save", 2.0, 1.1)
				_burst("spark", at, 0.6)
				_kick_shake(0.12)
				_finish("DEFESA", "ESPALMOU" if (k == "dive" or rebound_show) else "DEFESA COM O CORPO")
			_cam("keeper", 0.35)
		"post":
			_post_hit = true
			_sfx("post", 2.0)   # v27.3: metal da trave (antes um impacto genérico)
			_burst("spark", at, 1.0)
			_kick_shake(0.25)
			if result == "": _cam("goal_side", 0.3)
			if match_mode and forced == "TRAVE" and result == "": _post_out(at)
		"goal":
			if result != "": return
			if match_mode and forced in ["TRAVE", "ERRO", "IMPEDIMENTO"]:
				_post_out(at)      # o motor decidiu sem gol: a bola explode na trave e volta
				return
			if forced == "DEFESA":
				# último recurso: o goleiro tira em cima da linha (a partida decidiu defesa)
				ball.vel = Vector3(signf(at.x if absf(at.x) > 0.05 else 1.0) * 5.0, 2.5, 3.0)
				ball.position.z = 0.25
				ball.scored = false
				ball.curve = 0.0
				_sfx("save", 2.0, 1.1)
				_burst("spark", at, 0.6)
				_saved = true
				_finish("DEFESA", "TIROU EM CIMA DA LINHA")
				_cam("keeper", 0.35)
				return
			_goal_at = at
			var det := "NA TRAVE E PARA DENTRO" if _post_hit else _goal_detail(at)
			_finish("GOL", det)
			_sfx("goal", 0.0)
			_sfx("crowd_roar", 0.0)
			world.set_excite(1.0)
			_burst("confetti", Vector3(0, 6.0, 3.0), 1.0)
			_kick_shake(0.3)
			_cam("goal_side", 0.3)
		"net":
			world.net_hit(at, ball.vel.length() * 0.035 + 0.25)
			_sfx("net", 0.0)
		"out":
			if result != "": return
			if match_mode and forced == "IMPEDIMENTO":
				_finish("IMPEDIMENTO", "A BANDEIRA SUBIU")
				_sfx("whistle", 0.0)
				_cam("miss", 0.4)
				return
			_finish("ERRO", "NA TRAVE" if _post_hit else ("POR CIMA DO TRAVESSÃO" if at.y >= P3DShot.GOAL_H else "PARA FORA"))
			_sfx("ooh", 0.0)
			_cam("miss", 0.4)
		"ground":
			_burst("grass", at, 0.5)
			# v27.3: baque na grama, mais alto quanto mais forte a bola chega (quiques fracos ficam mudos)
			var sp := ball.vel.length()
			if sp > 2.5: _sfx("bounce", clampf(-14.0 + sp * 1.2, -14.0, 0.0), randf_range(0.95, 1.05))
		"stop":
			if result == "":
				_finish("ERRO", "FRACO: A BOLA NÃO CHEGOU")
				_sfx("ooh", -3.0)

func _goal_detail(at: Vector3) -> String:
	if at.y > 1.75 and absf(at.x) > 2.3: return "NO ÂNGULO"
	if at.y < 0.45: return "RASTEIRO, NO CANTO" if absf(at.x) > 2.0 else "RASTEIRO"
	if absf(at.x) > 2.3: return "NO CANTO"
	return "NO MEIO DO GOL"

func _finish(r: String, detail: String) -> void:
	if result != "": return
	# v22.3: na partida a cena SEMPRE termina com o que o MatchEngine decidiu
	if match_mode and forced != "" and r != forced:
		r = forced
		detail = String(FORCED_DETAIL.get(forced, detail))
	result = r
	result_detail = detail
	_result_time = _sim_time

func _show_banner() -> void:
	if result == "": return
	if not _banner.visible:
		# v24.0 (Fase 10): entra crescendo de leve e assenta (só aparece, com movimento reduzido)
		_banner.pivot_offset = _banner.size * 0.5
		_banner.modulate.a = 0.0
		_banner.scale = Vector2.ONE if reduced else Vector2(1.35, 1.35)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_banner, "modulate:a", 1.0, 0.18)
		if not reduced: tw.tween_property(_banner, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner.visible = true
	_banner_sub.visible = true
	_banner.text = {"GOL": "GOL!", "DEFESA": "DEFESA!", "ERRO": "ERROU!", "TRAVE": "NA TRAVE!", "IMPEDIMENTO": "IMPEDIMENTO"}.get(result, result)
	_banner.add_theme_color_override("font_color", {"GOL": Color("#ffd21f"), "DEFESA": Color("#6fe3ff"), "ERRO": Color("#ff6b6b"), "TRAVE": Color("#ffa23a"), "IMPEDIMENTO": Color("#ffd21f")}.get(result, Color.WHITE))
	var kmh := int(round(float(shot.get("speed", 0.0)) * 3.6))
	_banner_sub.text = "%s · %d KM/H · FORÇA %d%%" % [result_detail, kmh, int(round(float(shot.get("power", 0.0)) * 100.0))]
	if result == "IMPEDIMENTO": _banner_sub.text = result_detail
	elif result == "DEFESA" and rebound_show: _banner_sub.text = "%s · A BOLA SOBRA NA ÁREA!" % result_detail
	_show_strip()

## v24.0 (Fase 10): efeitos discretos de interface e de lance.
func _update_fx_ui(delta: float) -> void:
	_ui_t += delta
	# aviso do swipe: pulsa de leve enquanto espera o gesto
	if _hint.visible and stage == "C" and not reduced:
		_hint.modulate.a = 0.8 + 0.2 * sin(_ui_t * 3.4)
	else:
		_hint.modulate.a = 1.0
	# câmera lenta: a borda da imagem escurece um pouco (some quando a velocidade volta)
	vignette_k = 0.0 if reduced else clampf((1.0 - time_k) / 0.6, 0.0, 1.0) * 0.5
	var warm := fx_warm_left > 0
	if warm:
		fx_warm_left -= 1
		if fx_warm_left == 0: fx_warmed = true
	_vig.visible = vignette_k > 0.01 or warm
	if _vig.visible: (_vig.material as ShaderMaterial).set_shader_parameter("k", vignette_k)
	_update_trail(warm)

## Rastro da bola: fita fina e transparente atrás da bola rápida (nada de partícula: uma malha só).
func _update_trail(warm := false) -> void:
	if _trail == null:
		_trail_im = ImmediateMesh.new()
		_trail = MeshInstance3D.new()
		_trail.name = "RastroDaBola"
		_trail.top_level = true
		_trail.mesh = _trail_im
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_trail.material_override = m
		ball.get_parent().add_child(_trail)
	var on := not reduced and profile_name != "ECONOMICO" and ball.flying and ball.vel.length() > TRAIL_MIN_SPEED
	if on:
		_trail_pts.append(ball.global_position)
		while _trail_pts.size() > TRAIL_N: _trail_pts.remove_at(0)
	elif _trail_pts.size() > 0:
		_trail_pts.remove_at(0)       # some pela cauda em poucos quadros
		if _trail_pts.size() > 0: _trail_pts.remove_at(0)
	trail_count = _trail_pts.size()
	_trail_im.clear_surfaces()
	var n := _trail_pts.size()
	var cp := cam.global_position
	if n < 3:
		if warm:
			# aquecimento: um pedacinho transparente na frente da câmera (compila o material)
			var f := -cam.global_transform.basis.z * 3.0
			var r := cam.global_transform.basis.x * 0.05
			_trail_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for v in [cp + f - r, cp + f + r, cp + f * 1.1 - r, cp + f * 1.1 + r]:
				_trail_im.surface_set_color(Color(1.0, 0.98, 0.9, 0.0))
				_trail_im.surface_add_vertex(v)
			_trail_im.surface_end()
		return
	_trail_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var p := _trail_pts[i]
		var a := float(i) / float(n - 1)
		var d := (_trail_pts[mini(i + 1, n - 1)] - _trail_pts[maxi(i - 1, 0)])
		var side := d.cross(cp - p)
		side = side.normalized() * P3DBall.R * 0.7 * a if side.length() > 0.0001 else Vector3.ZERO
		_trail_im.surface_set_color(Color(1.0, 0.98, 0.9, 0.38 * a * a))
		_trail_im.surface_add_vertex(p + side)
		_trail_im.surface_set_color(Color(1.0, 0.98, 0.9, 0.38 * a * a))
		_trail_im.surface_add_vertex(p - side)
	_trail_im.surface_end()

## v23.9 (Fase 9): faixa de TV com o autor do gol, o minuto e o placar atualizado.
## O placar vem do MatchEngine (score_fn); a cena nunca soma gol por conta própria.
func _show_strip() -> void:
	if not match_mode or result != "GOL" or scorer == "":
		_strip.visible = false
		return
	_strip_top.text = "%s %s%s" % ["GOL! PASSE DE" if assist else "GOL DE", scorer.to_upper(), (" · %s'" % minute_txt) if minute_txt != "" else ""]
	var sc: Array = score_fn.call() if score_fn.is_valid() else []
	_strip_bot.text = ("%s %d x %d %s" % [String(sc[0]).to_upper(), int(sc[1]), int(sc[2]), String(sc[3]).to_upper()]) if sc.size() >= 4 else ""
	_strip_bot.visible = _strip_bot.text != ""
	strip_text = _strip_top.text + ("\n" + _strip_bot.text if _strip_bot.visible else "")
	if not _strip.visible:
		_strip.visible = true
		_strip.modulate.a = 0.0
		_strip.position.x = -60.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_strip, "modulate:a", 1.0, 0.25)
		tw.tween_property(_strip, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Etapa F: o atacante corre para a lateral e comemora (gol); o goleiro vibra (defesa); lamento (erro).
func _celebrate() -> void:
	if result == "GOL":
		_phase = "cel_run"
		_cel_t = 0.0
		celebration = P3DRig.pick_celebration(result_detail, rng)
		_cel_from = shooter.position
		_cel_to = shooter.position + Vector3(3.6, 0, 2.4)
		shooter.look_at(Vector3(_cel_to.x + 2.0, 0, _cel_to.z + 1.5), Vector3.UP)
		shooter.play("corrida", 0.1)
		_sfx("applause", -2.0)
		_sfx("drum", -4.0)      # v22.8: o bumbo da torcida no gol
		_cam("celebrate", 0.7)
		if _gk.get("phase", "") in ["down", "hold"]: _gk_getup()
	elif result == "DEFESA":
		_phase = "after"
		shooter.play("lamento", 0.2)
		if _gk.get("phase", "") in ["down", "hold", "fall"]: _gk_getup()
		keeper.play("comemora", 0.2)
		_sfx("applause", -6.0)
		_cam("keeper_cel", 0.7)
	else:
		_phase = "after"
		shooter.play("lamento", 0.2)
		_cam("celebrate", 0.7)

func _gk_getup() -> void:
	_gk.phase = "getup"
	_gk.t = 0.0
	_gk.from = keeper.position
	_gk.roll0 = keeper.rotation.z

# ---------------------------------------------------------------- efeitos

func _burst(kind: String, at: Vector3, amount_k: float) -> void:
	var pk: float = float(PROFILES[profile_name].particles) * (0.5 if reduced else 1.0) * fx_k
	if pk <= 0.01: return
	if kind == "confetti" and reduced: return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.position = at
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	bm.material = mat
	p.mesh = bm
	match kind:
		"dust":
			bm.size = Vector3(0.07, 0.07, 0.07)
			p.amount = maxi(4, int(22 * amount_k * pk))
			p.lifetime = 0.7
			p.direction = Vector3(0, 1, 0)
			p.spread = 70.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 2.6
			p.gravity = Vector3(0, -6, 0)
			p.color = Color("#7a6a48")
		"grass":
			bm.size = Vector3(0.05, 0.05, 0.05)
			p.amount = maxi(3, int(10 * amount_k * pk))
			p.lifetime = 0.5
			p.direction = Vector3(0, 1, 0)
			p.spread = 50.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 2.0
			p.gravity = Vector3(0, -8, 0)
			p.color = Color("#3c9a3c")
		"spark":
			bm.size = Vector3(0.05, 0.05, 0.05)
			p.amount = maxi(4, int(14 * amount_k * pk))
			p.lifetime = 0.4
			p.direction = Vector3(0, 0, 1)
			p.spread = 180.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.5
			p.gravity = Vector3(0, -6, 0)
			p.color = Color("#fff6d8")
		"confetti":
			bm.size = Vector3(0.12, 0.02, 0.08)
			p.amount = maxi(10, int(110 * amount_k * pk))
			p.lifetime = 2.6
			p.explosiveness = 0.6
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(7, 0.5, 4)
			p.direction = Vector3(0, -1, 0)
			p.spread = 25.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.5
			p.gravity = Vector3(0, -2.2, 0)
			p.angular_velocity_min = -360.0
			p.angular_velocity_max = 360.0
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
			g.colors = PackedColorArray([Color("#ffd21f"), Color("#c4182c"), Color("#ffffff"), Color("#2f6fd6")])
			g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
			p.color_initial_ramp = g
	sv.add_child(p)
	p.emitting = true
	_fx.append(p)
	p.set_meta("until", Time.get_ticks_msec() + int((p.lifetime + 0.6) * 1000.0 / maxf(time_k, 0.3)))

# ---------------------------------------------------------------- câmera

func _cam(n: String, dur: float) -> void:
	_blend_from = cam.global_transform
	_fov_from = cam.fov
	if n != _shot_name: _cam_clock = 0.0
	shot_log.append(n)
	_shot_name = n
	if n == "chase": _chase_pos = cam.global_position
	_blend_dur = maxf(dur * (0.5 if reduced else 1.0), 0.0)
	_blend_t = 0.0 if _blend_dur > 0.0 else 1.0

func _look(pos: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(at - pos, Vector3.UP), pos)

## Enquadramentos. Devolve [transform, fov].
func _shot_xf(n: String, dt: float) -> Array:
	var sp := shooter.global_position
	match n:
		"orbit":
			# gira da lateral para trás do atacante: termina perto da câmera do swipe
			var ang := 0.25 if reduced else maxf(0.12, 1.05 - _cam_clock * 0.34)
			# centro puxado para o atacante e raio maior: o corpo inteiro cabe no retrato
			var c := sp.lerp(ball_spot, 0.45) + Vector3(0, 0.75, 0)
			return [_look(c + Vector3(sin(ang) * 8.0, 1.05, cos(ang) * 8.0), c), 44.0]
		"swipe":
			# v25.4: no cabeceio a câmera recua e sobe: o herói (que vai correr para a bola) e o gol no quadro
			if header: return [_look(ball_spot + Vector3(-0.4, 3.6, 10.2), Vector3(0.0, -0.9, 0.0)), 50.0]
			match cam_mode:
				# câmera por cima do ombro: a bola fica acima dos botões e o gol no terço de cima
				1: return [_look(Vector3(0.6, 7.5, ball_spot.z + 9.0), Vector3(-0.8, 0.0, 10.0)), 46.0]
				2: return [_look(ball_spot + Vector3(-0.35, 0.95, 3.6), Vector3(0.0, -0.4, 0.0)), 50.0]
				_: return [_look(ball_spot + Vector3(-0.5, 2.9, 7.2), Vector3(0.0, -2.2, 0.0)), 50.0]
		"chase":
			var bp := ball.global_position
			var desired := bp + Vector3(0.9, 1.1, 3.4)
			desired.z = maxf(desired.z, 2.8)
			_chase_pos = _chase_pos.lerp(desired, 1.0 - exp(-dt * 7.0))
			return [_look(_chase_pos, bp + Vector3(0, 0.25, -2.5)), 46.0]
		"goal_side":
			var sx := -1.0 if ball.global_position.x > 0.0 else 1.0
			return [_look(Vector3(sx * 5.4, 1.35, 3.0), Vector3(-sx * 0.4, 1.0, -0.4)), 46.0]
		"net_back":
			# atrás do gol, um pouco de lado: a rede estufa na frente da câmera e o atacante aparece ao fundo
			var gx := clampf(_goal_at.x, -3.2, 3.2)
			var side := 1.0 if gx <= 0.0 else -1.0
			# retrato: o campo de visão horizontal é estreito, então a câmera fica na linha da bola
			var pos := Vector3(gx * 0.85 + side * 0.5, 2.4, -P3DBall.NET_DEPTH_BOTTOM - 3.0 - (0.0 if reduced else _cam_clock * 0.3))
			return [_look(pos, Vector3(gx * 0.55, 0.55, 3.2)), 52.0]
		"keeper":
			var kp := keeper.global_position
			var s2 := 1.0 if kp.x <= 0.0 else -1.0
			return [_look(kp + Vector3(s2 * 1.9, 1.35, 3.6), kp + Vector3(0, 0.8, 0)), 44.0]
		"keeper_cel":
			var kp2 := keeper.global_position
			var a2 := 2.6 + (0.0 if reduced else _cam_clock * 0.25)
			return [_look(kp2 + Vector3(sin(a2) * 3.2, 1.3, absf(cos(a2)) * 3.2 + 0.6), kp2 + Vector3(0, 0.9, 0)), 42.0]
		"miss":
			# atrás e acima do atacante, olhando para o gol: vê-se o chute passando ao lado da trave
			var bx := clampf(ball.global_position.x, -8.0, 8.0)
			var gpt := Vector3(bx * 0.5, 0.6, 0.0)
			var away := Vector3(kick_spot.x - gpt.x, 0.0, kick_spot.z - gpt.z).normalized()
			var mpos := kick_spot + away * 5.5 + Vector3(0.6, 3.0, 0.0)
			return [_look(mpos, gpt.lerp(kick_spot, 0.3)), 52.0]
		"celebrate":
			var a := 0.9 + (0.0 if reduced else _cam_clock * 0.3)
			# v24.5: mais afastada e mirando acima da cabeça: o jogador inteiro fica na metade de baixo
			# e o letreiro (GOL!/ERROU!) não cobre o rosto
			var c2 := sp + Vector3(0, 1.35, 0)
			return [_look(c2 + Vector3(sin(a) * 6.2, 0.95, cos(a) * 6.2), c2), 42.0]
	return [cam.global_transform, cam.fov]

func _update_camera(delta: float) -> void:
	_cam_clock += delta
	var r := _shot_xf(_shot_name, delta)
	var target: Transform3D = r[0]
	var fov: float = r[1]
	if _blend_t < 1.0:
		_blend_t = minf(1.0, _blend_t + delta / maxf(_blend_dur, 0.001))
		var e := smoothstep(0.0, 1.0, _blend_t)
		cam.global_transform = _blend_from.interpolate_with(target, e)
		cam.fov = lerpf(_fov_from, fov, e)
	else:
		cam.global_transform = target
		cam.fov = fov
	if _shake > 0.001 and not reduced:
		cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25
		_shake *= exp(-delta * 9.0)

## Ponto da tela -> plano do gol (z = 0). É a mira do swipe.
func aim(p: Vector2) -> Vector3:
	var vp := (p - svc.position) / svc.size * Vector2(sv.size)
	var o := cam.project_ray_origin(vp)
	var d := cam.project_ray_normal(vp)
	if d.z > -0.0001: return Vector3(0, P3DShot.MAX_Y, 0)
	var t := -o.z / d.z
	return o + d * t

## Mundo -> ponto da tela do laboratório (para os testes mirarem um canto do gol).
func screen_of(w: Vector3) -> Vector2:
	var vp := cam.unproject_position(w)
	return svc.position + vp / Vector2(sv.size) * svc.size

# ---------------------------------------------------------------- toque e mouse

func _on_input(ev: InputEvent) -> void:
	var pos := Vector2.ZERO
	var kind := ""
	if ev is InputEventScreenTouch:
		if (ev as InputEventScreenTouch).index != 0: return
		pos = (ev as InputEventScreenTouch).position
		kind = "down" if (ev as InputEventScreenTouch).pressed else "up"
	elif ev is InputEventScreenDrag:
		if (ev as InputEventScreenDrag).index != 0: return
		pos = (ev as InputEventScreenDrag).position
		kind = "move"
	elif _use_mouse and ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (ev as InputEventMouseButton).position
		kind = "down" if (ev as InputEventMouseButton).pressed else "up"
	elif _use_mouse and ev is InputEventMouseMotion and _touching:
		pos = (ev as InputEventMouseMotion).position
		kind = "move"
	else:
		return
	get_viewport().set_input_as_handled()
	match kind:
		"down":
			_touching = true
			_pts = PackedVector2Array([pos])
			_t_down = Time.get_ticks_msec()
		"move":
			if not _touching: return
			if _pts.size() < 96: _pts.append(pos)
			else: _pts[_pts.size() - 1] = pos
			if stage == "C": _update_aim_preview()
		"up":
			if not _touching: return
			_touching = false
			if _pts.size() == 0 or _pts[_pts.size() - 1].distance_to(pos) > 0.5: _pts.append(pos)
			var dur := (Time.get_ticks_msec() - _t_down) / 1000.0
			var moved := _pts[0].distance_to(pos)
			if stage == "C":
				_power_bg.visible = false
				swipe(_pts, dur)
			elif moved < 24.0 and stage not in ["", "FIM"]:
				skip()

## Mira ao vivo: anel no gol, linha pontilhada e barra de força.
func _update_aim_preview() -> void:
	if _pts.size() < 2: return
	var dur := maxf((Time.get_ticks_msec() - _t_down) / 1000.0, 0.05)
	var s := P3DShot.from_swipe(_pts, dur, size.y, aim)
	if not bool(s.valid):
		_reticle.visible = false
		_preview.visible = false
		return
	var tgt: Vector3 = s.target
	_reticle.visible = true
	_reticle.global_position = Vector3(tgt.x, tgt.y, 0.02)
	var v := P3DShot.launch(ball.position, tgt, float(s.speed), float(s.curve))
	var t_end := P3DShot.time_to_z(ball.position, v, 0.0)
	var pts := P3DShot.preview(ball.position, v, float(s.curve), _preview.multimesh.instance_count, maxf(t_end, 0.1))
	for i in pts.size():
		_preview.multimesh.set_instance_transform(i, Transform3D(Basis(), pts[i]))
	_preview.visible = true
	_power_bg.visible = true
	_power_fill.anchor_right = float(s.power)
	_power_fill.color = Color("#ff6b6b") if float(s.power) > 0.86 else Color("#ffd21f")

func _update_dev() -> void:
	var rs := sv.size
	_dev_lbl.text = "FPS %d (média %d) · render %dx%d · %s\nchamadas %d · objetos %d · nós %d · %s" % [
		int(round(fps_now)), int(round(fps_avg)), rs.x, rs.y, PROFILE_TXT[profile_name],
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"reduzidas" if reduced else "completas"]

## Média de FPS durante `seconds` (para o relatório de desempenho).
func measure(seconds: float) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var frames := 0
	var worst := 0.0
	var last := t0
	while (Time.get_ticks_usec() - t0) < int(seconds * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	var el := (Time.get_ticks_usec() - t0) / 1000000.0
	return {"fps": frames / el, "worst_ms": worst, "frames": frames, "render": sv.size, "profile": profile_name,
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))}

# ---------------------------------------------------------------- modo partida (v22.1 / v22.3)
## A mesma cena 3D, dentro da partida da carreira.
## v22.1: só MOSTRA o lance; o resultado já veio do MatchEngine em opts.outcome.
## v22.3 (Fase 02): com opts.resolve, a cena abre ANTES do resultado. O gesto do jogador vira uma
## intenção (P3DMatchBridge), a intenção vai para o MatchEngine (resolve) UMA vez, e a cena mostra o
## resultado que voltou: GOL, DEFESA (com rebote), ERRO, TRAVE ou IMPEDIMENTO. A animação nunca decide.

static var auto_profile := ""   # "ECONOMICO" depois que um aparelho fraco foi detectado
## v24.2 (Fase 12): o ALTO caiu uma vez nesta sessão? Então os próximos lances já começam no
## EQUILIBRADO (antes cada lance voltava ao ALTO e engasgava de novo). Só na memória: não vai para o save.
static var alto_cap := false

## Perfil para a qualidade escolhida em Configurações "maxima" (ALTA), respeitando a queda da sessão.
static func maxima_profile() -> String:
	if auto_profile == "ECONOMICO": return "ECONOMICO"
	return "EQUILIBRADO" if alto_cap else "ALTO"
const FORCED_DETAIL := {"GOL": "NA REDE", "DEFESA": "O GOLEIRO PEGA", "ERRO": "PARA FORA", "TRAVE": "NA TRAVE", "IMPEDIMENTO": "A BANDEIRA SUBIU ANTES DO CHUTE"}
## v24.4: o impedimento é marcado logo que a bola sai do pé (antes a cena esperava a bola sair
## pela linha de fundo e só então dizia "impedimento", parecendo um chute para fora).
const OFFSIDE_CALL_AT := 0.12
const SWIPE_WAIT := 3.5    # segundos esperando o dedo; depois o herói chuta sozinho
const TOUCH_WAIT := 6.0    # modo simplificado: um pouco mais de tempo para escolher o canto
var match_mode := false
var forced := ""
var resolver := Callable()
var resolved := false
var res_out := {}
var intent_sent := {}
var rebound_show := false
var ctrl := "deslizar"          # "deslizar" ou "toque" (simplificado)
var shot_type := "colocado"
var types: Array = []
var cine := true
var fx_k := 1.0
var _skip_all := false
## v25.4: cabeceio em 3D. O companheiro cruza da ponta, o herói corre, salta e cabeceia na hora em que
## a bola chega. O gesto escolhe o canto; o MatchEngine continua decidindo se foi gol (igual ao chute).
var header := false
var cross_from := Vector3.ZERO
var head_hit := Vector3.ZERO       # onde a testa encontrou a bola no último cabeceio (testes)
var _cross_t := 0.0
var _head_started := false
const CROSS_TIME := 0.95
const CROSS_APEX := 3.4
var _panel: PanelContainer
var _caption: Label
var _scoreboard: Control
var _skip_btn: Button
var _type_row: HBoxContainer
var _corner_row: HBoxContainer

## Começa o lance da partida. Não espera: quem chama acompanha `stage` até "FIM" (ou o sinal done).
func play_match(opts: Dictionary) -> void:
	match_mode = true
	# v24.2: cada lance mede o aparelho do zero, sem os quadros do carregamento
	_fps_hist.clear()
	_fps_frames = 0
	_fps_time = 0.0
	_fps_skip = FPS_WARMUP
	resolver = opts.get("resolve", Callable())
	resolved = false
	res_out = {}
	intent_sent = {}
	rebound_show = bool(opts.get("rebound", false))
	forced = "" if resolver.is_valid() else String(opts.get("outcome", "GOL"))
	ctrl = String(opts.get("ctrl", "deslizar"))
	types = (opts.get("types", []) as Array).duplicate()
	shot_type = String(opts.get("type", types[0] if not types.is_empty() else "colocado"))
	header = shot_type == "cabeceio" and String(opts.get("kind", "shot")) != "pen"
	cine = bool(opts.get("cine", true))
	fx_k = clampf(float(opts.get("fx", 1.0)), 0.0, 1.0)
	scorer = String(opts.get("scorer", ""))
	minute_txt = String(opts.get("minute", ""))
	assist = bool(opts.get("assist", false))
	score_fn = opts.get("score_fn", Callable())
	if seed_value >= 0: rng.seed = seed_value
	else: rng.randomize()
	_place_for(String(opts.get("kind", "shot")))
	if opts.has("kit"):
		shooter.apply_look((opts.kit as Dictionary).get("look", {}))   # v22.9: aparência do jogador criado
		shooter.set_kit(opts.kit)
	if opts.has("keeper_kit"): keeper.set_kit(opts.keeper_kit)
	if _amb: _amb.stop()           # a partida já tem a torcida dela
	dev = false
	cam_mode = 0
	var q := String(opts.get("quality", "auto"))
	if q == "economico": set_profile("ECONOMICO")
	elif q == "alta": set_profile("EQUILIBRADO")
	elif q == "maxima": set_profile(maxima_profile())
	elif auto_profile != "": set_profile(auto_profile)
	_match_ui(String(opts.get("caption", "")))
	_apply_atmos(opts)
	restart()
	_run_match(_seq)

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

func _place_for(kind: String) -> void:
	if header:
		# a cabeçada sai da área (entre a marca do pênalti e a pequena área); o cruzamento vem de uma ponta
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		ball_spot = Vector3(rng.randf_range(-2.2, 2.2), P3DBall.R, rng.randf_range(6.8, 9.6))
		kick_spot = Vector3(ball_spot.x, 0.0, ball_spot.z + 0.12)
		run_start = kick_spot + Vector3(-side * 0.8, 0.0, 2.3)
		cross_from = Vector3(side * 17.0, P3DBall.R, rng.randf_range(3.5, 8.5))
		return
	if kind == "pen":
		ball_spot = Vector3(0.0, P3DBall.R, 11.0)
	else:
		ball_spot = Vector3(rng.randf_range(-4.2, 3.2), P3DBall.R, rng.randf_range(12.5, 16.5))
	kick_spot = ball_spot + Vector3(-0.32, -P3DBall.R, 0.45)
	run_start = ball_spot + Vector3(-0.75, -P3DBall.R, 1.8)

func _match_ui(caption: String) -> void:
	_panel.visible = false
	_title.visible = false
	_stage_lbl.visible = false
	_dev_lbl.visible = false
	_hint.visible = false
	if _caption == null:
		_caption = _label(caption, _font_big, 36, Color.WHITE, 8)
		_caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.offset_top = 34
		add_child(_caption)
		_skip_btn = _mk_btn("btn_pular_3d", "PULAR", 30)
		_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_skip_btn.offset_left = -200
		_skip_btn.offset_top = -120
		_skip_btn.offset_right = -24
		_skip_btn.offset_bottom = -36
		_skip_btn.pressed.connect(skip)
		add_child(_skip_btn)
		# v22.3: tipos de chute que a situação permite (fileira no alto)
		_type_row = HBoxContainer.new()
		_type_row.name = "TiposDeChute"
		_type_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_type_row.offset_top = 112
		_type_row.offset_left = 20
		_type_row.offset_right = -20
		_type_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_type_row.add_theme_constant_override("separation", 10)
		add_child(_type_row)
		# v22.3: modo simplificado: tocar no canto (sem deslizar)
		_corner_row = HBoxContainer.new()
		_corner_row.name = "Cantos"
		_corner_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_corner_row.offset_top = -250
		_corner_row.offset_bottom = -140
		_corner_row.offset_left = 24
		_corner_row.offset_right = -24
		_corner_row.add_theme_constant_override("separation", 12)
		add_child(_corner_row)
		for c in [[-1, "ESQUERDA"], [0, "MEIO"], [1, "DIREITA"]]:
			var b := _mk_btn("btn_canto_%d" % (int(c[0]) + 1), String(c[1]), 32)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(kick_corner.bind(int(c[0])))
			_corner_row.add_child(b)
	_caption.text = caption
	for ch in _type_row.get_children(): ch.queue_free()
	if types.size() > 1:
		for t in types:
			var b := _mk_btn("btn_tipo_" + String(t), String(P3DMatchBridge.TYPES.get(t, {}).get("n", String(t).to_upper())), 24)
			b.toggle_mode = true
			b.button_pressed = String(t) == shot_type
			b.pressed.connect(set_shot_type.bind(String(t)))
			_type_row.add_child(b)
	_show_controls(false)

func _mk_btn(n: String, txt: String, fs: int) -> Button:
	var b := Button.new()
	b.name = n
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 76)
	b.add_theme_font_override("font", _font_big)
	b.add_theme_font_size_override("font_size", fs)
	return b

## Tipos e cantos só aparecem enquanto o jogador pode chutar (etapas B e C), uma vez por lance.
func _show_controls(on: bool) -> void:
	if _type_row: _type_row.visible = on and resolver.is_valid() and not resolved and _type_row.get_child_count() > 0
	if _corner_row: _corner_row.visible = on and resolver.is_valid() and not resolved and ctrl == "toque"

func set_shot_type(t: String) -> void:
	if resolved or not t in types: return
	shot_type = t
	for b in _type_row.get_children():
		if b is Button: (b as Button).set_pressed_no_signal(String(b.name) == "btn_tipo_" + t)

## Manda a intenção ao MatchEngine (uma vez só) e guarda o resultado que a cena vai mostrar.
## false = o motor não tinha mais lance (partida simulada no meio): a cena termina sem chute.
func _resolve(intent: Dictionary) -> bool:
	if resolved: return forced != ""
	resolved = true
	_show_controls(false)
	intent_sent = intent
	var out: Variant = resolver.call(intent) if resolver.is_valid() else {}
	res_out = out if out is Dictionary else {}
	forced = P3DMatchBridge.outcome_of(res_out)
	rebound_show = bool(res_out.get("rebound", false))
	if forced == "":
		result = ""
		_set_stage("FIM")
		done.emit("")
		return false
	return true

## Chute com o resultado imposto: alvo e força escolhidos para dar GOL, DEFESA, ERRO ou TRAVE.
func forced_shot(outcome: String, aim_at: Variant = null, power := -1.0) -> Dictionary:
	if aim_at is Vector3: return _forced_from_aim(outcome, aim_at, power)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var t := Vector3.ZERO
	var sp := 20.0
	match outcome:
		"GOL":
			t = Vector3(side * rng.randf_range(2.4, 3.2), rng.randf_range(0.25, 2.0), 0.0)
			sp = rng.randf_range(22.0, 29.0)
		"DEFESA":
			t = Vector3(side * rng.randf_range(0.2, 1.3), rng.randf_range(0.3, 1.5), 0.0)
			sp = rng.randf_range(15.0, 19.0)
		"TRAVE":
			t = _post_target(side, rng.randf_range(0.4, 2.0), rng.randf() < 0.3)
			sp = rng.randf_range(20.0, 26.0)
		"IMPEDIMENTO":
			t = Vector3(side * rng.randf_range(0.8, 2.8), rng.randf_range(0.3, 1.6), 0.0)
			sp = rng.randf_range(18.0, 24.0)
		_:
			if rng.randf() < 0.35: t = Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(3.0, 3.6), 0.0)
			else: t = Vector3(side * rng.randf_range(4.4, 5.6), rng.randf_range(0.3, 1.8), 0.0)
			sp = rng.randf_range(20.0, 27.0)
	return {"valid": true, "target": t, "speed": sp, "power": clampf((sp - 13.0) / 18.0, 0.0, 1.0), "curve": 0.0}

## O swipe do jogador vira o chute mais próximo possível do que ele mirou, dentro do resultado decidido.
func _forced_from_aim(outcome: String, aim_at: Vector3, power: float) -> Dictionary:
	var side := signf(aim_at.x) if absf(aim_at.x) > 0.05 else (-1.0 if rng.randf() < 0.5 else 1.0)
	var t := Vector3.ZERO
	var pw := clampf(power if power >= 0.0 else 0.6, 0.0, 1.0)
	var sp := lerpf(17.0, 29.0, pw)
	match outcome:
		"GOL":
			t = Vector3(side * clampf(absf(aim_at.x), 2.2, 3.2), clampf(aim_at.y, 0.25, 2.05), 0.0)
			sp = maxf(sp, 21.0)
		"DEFESA":
			t = Vector3(side * clampf(absf(aim_at.x) * 0.4, 0.2, 1.3), clampf(aim_at.y * 0.7, 0.3, 1.5), 0.0)
			sp = clampf(sp, 15.0, 19.0)
		"TRAVE":
			t = _post_target(side, clampf(aim_at.y, 0.4, 2.0), aim_at.y > 2.1)
			sp = clampf(sp, 19.0, 27.0)
		"IMPEDIMENTO":
			t = Vector3(clampf(aim_at.x, -3.0, 3.0), clampf(aim_at.y, 0.25, 2.0), 0.0)
		_:
			if aim_at.y > 2.1: t = Vector3(clampf(aim_at.x, -2.6, 2.6), maxf(aim_at.y, 3.0), 0.0)
			else: t = Vector3(side * maxf(absf(aim_at.x) + 1.4, 4.4), clampf(aim_at.y, 0.3, 1.8), 0.0)
			sp = maxf(sp, 20.0)
	return {"valid": true, "target": t, "speed": sp, "power": clampf((sp - 13.0) / 18.0, 0.0, 1.0), "curve": 0.0, "aimed": true}

## Alvo em cima da trave (ou do travessão): a bola passa pelo eixo do poste.
func _post_target(side: float, h: float, bar: bool) -> Vector3:
	if bar: return Vector3(side * rng.randf_range(0.6, 2.6), P3DShot.GOAL_H, 0.0)
	return Vector3(side * P3DShot.GOAL_HALF, h, 0.0)

## A bola bateu na trave (ou ia entrar num lance sem gol): volta para o campo e o lance acaba em TRAVE.
func _post_out(at: Vector3) -> void:
	var sx := signf(at.x) if absf(at.x) > 0.05 else 1.0
	ball.vel = Vector3(sx * rng.randf_range(1.5, 3.5), absf(ball.vel.y) * 0.4 + 1.6, absf(ball.vel.z) * 0.35 + 3.0)
	ball.position.z = maxf(ball.position.z, 0.3)
	ball.scored = false
	ball.curve = 0.0
	ball.flying = true
	if forced == "TRAVE":
		_finish("TRAVE", "NO TRAVESSÃO" if at.y > P3DShot.GOAL_H - 0.12 else "NA TRAVE")
		_sfx("ooh", 0.0)
	else:
		_finish(forced, String(FORCED_DETAIL.get(forced, "PARA FORA")))
	_cam("goal_side", 0.3)

## Modo simplificado: tocar num canto chuta (sem deslizar).
func kick_corner(corner: int) -> Dictionary:
	if stage != "C" or resolved: return {"valid": false, "reason": "fora da etapa do chute"}
	var it := P3DMatchBridge.intent_simple(corner, shot_type)
	if not _resolve(it): return {"valid": false, "reason": "sem lance"}
	shot = forced_shot(forced, it.target, float(it.power))
	_kick_seq(_seq)
	return shot

func _match_fast() -> void:
	if resolver.is_valid() and not resolved and not _resolve({}): return
	if shot.is_empty(): shot = forced_shot(forced)
	_show_controls(false)
	_hint.visible = false
	_power_bg.visible = false
	_reticle.visible = false
	_preview.visible = false
	_set_stage("D")
	_phase = "cross" if header else "runup"
	_run_t = 0.0
	_cross_t = 0.0
	_head_started = false
	_run_from = shooter.position
	_aim_flat = Vector3(float(shot.target.x) * 0.5 + ball_spot.x * 0.5, 0, -2.0)
	_fast_forward()

func _run_match(id: int) -> void:
	_skip_all = false
	_set_stage("A")
	shooter.play("idle")
	keeper.play("espera")
	_cam("orbit", 0.0)
	var quick := reduced or not cine
	await _wait(0.5 if quick else 1.4, id)
	if id != _seq: return
	if not _skip_all:
		_set_stage("B")
		_show_controls(true)
		shooter.play("preparo")
		keeper.play("preparo")
		_cam("swipe", 0.6)
		shooter.look_at(Vector3(ball_spot.x + 0.2, 0, ball_spot.z - 8.0), Vector3.UP)
		await _wait(0.3 if quick else 0.8, id)
		if id != _seq: return
	if _skip_all:
		_match_fast()     # PULAR antes do chute: a mesma simulação roda de uma vez até o fim
		return
	# etapa C: o jogador desliza o dedo para chutar (escolhe canto e altura) ou toca num canto
	while _blend_t < 1.0 and id == _seq: await get_tree().process_frame
	if id != _seq: return
	_set_stage("C")
	_show_controls(true)
	_hint.anchor_top = 0.14 if _type_row == null or not _type_row.visible else 0.2
	_hint.anchor_bottom = _hint.anchor_top
	if header:
		_hint.text = "TOQUE NO CANTO PARA CABECEAR" if (ctrl == "toque" and resolver.is_valid()) else "DESLIZE PARA ONDE VAI CABECEAR"
	else:
		_hint.text = "TOQUE NO CANTO PARA CHUTAR" if (ctrl == "toque" and resolver.is_valid()) else "DESLIZE O DEDO PARA CHUTAR"
	_hint.visible = true
	var t0 := Time.get_ticks_msec()
	var wait := TOUCH_WAIT if ctrl == "toque" else SWIPE_WAIT
	while stage == "C" and id == _seq and is_inside_tree():
		if _skip_all:
			_match_fast()
			return
		if Time.get_ticks_msec() - t0 > int(wait * 1000.0) and not _touching:
			# sem gesto: o herói chuta sozinho (intenção neutra: o lance é o de sempre)
			if resolver.is_valid() and not _resolve({}): return
			shot = forced_shot(forced)
			_kick_seq(id)
			return
		await get_tree().process_frame
