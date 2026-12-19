extends Screen
## v22.9 — PLAYER CREATOR 2.0: criação e personalização do jogador em 3D.
##
## Substitui a escolha dos 5 heróis prontos na NOVA CARREIRA. A tela antiga (creation_screen.gd)
## continua no jogo como reserva: Configurações > "Criador clássico" volta para ela.
## Passos: IDENTIDADE > APARÊNCIA (cabelo, rosto, pele, barba, detalhes) > CORPO > UNIFORME >
## POSIÇÃO > VISUALIZAÇÃO 3D > CONFIRMAR. Voltar não perde nada; a carreira só nasce no CONFIRMAR,
## pelo mesmo ponto oficial da tela antiga (CreationScreen.start_career).
## A aparência é só visual: os atributos seguem o sistema original (estilo, posição, pé).

const STEPS := ["IDENTIDADE", "APARÊNCIA", "CORPO", "UNIFORME", "POSIÇÃO", "VISUALIZAÇÃO 3D", "CONFIRMAR"]
const TABS := ["CABELO", "ROSTO", "PELE", "BARBA", "DETALHES"]
const ANIMS := [["idle", "Parado"], ["caminha", "Andar"], ["corrida", "Correr"], ["sprint", "Arrancar"], ["giro", "Girar"],
	["pula", "Pular"], ["chute", "Chutar"], ["passe", "Passe"], ["drible", "Driblar"], ["comemora", "Comemorar"],
	["vitoria", "Vitória"], ["lamento", "Derrota"], ["alonga", "Alongar"], ["pose", "Apresentação"]]
const MONTHS := ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"]
const MDAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

var step := 0
var tab := 0
var look: Dictionary = {}
var nome := ""
var sobrenome := ""
var apelido := ""
var nat := "Brasil"
var nasc := {"d": 15, "m": 3}
var pos := "Atacante"
var pos2: Array = []
var num := 9
var pe := "Destro"
var sty := "Finalizador"
var pers := "competitivo"
var diff := "normal"
var anim := "idle"
var warn := ""

# prévia 3D
var stage: Control
var vpc: SubViewportContainer
var vp: SubViewport
var rig: P3DRig
var pivot: Node3D
var cam: Camera3D
var yaw := 0.0
var yaw_to := 0.0
var zoom := 1.0
var view := "frente"
var spin := false
var _touches := {}
var _pinch0 := 0.0
var _zoom0 := 1.0
var info_l: Label
var spin_b: Button

# moldura
var head_l: Label
var dots: HBoxContainer
var tabs_row: HBoxContainer
var panel: VBoxContainer
var opts_scroll: ScrollContainer
var bottom: VBoxContainer
var _icons: Dictionary = {}
var _started := false
var rng := RandomNumberGenerator.new()
## v26.5: edição da aparência no meio da carreira (tela JOGADOR > EDITAR APARÊNCIA). Só o visual:
## sem identidade, sem posição; o último passo salva a aparência na carreira e volta para JOGADOR.
var edit := false
const EDIT_STEPS := [1, 2, 3, 5, 6]

func _ready() -> void:
	use_scroll = false
	cascade_in = false
	edit = main != null and bool(main.get_meta("creator_edit", false)) and GameManager.has_career() and PlayerLook.is_custom(GameManager.s)
	if edit: _load_career()
	else: _restore_draft()
	super._ready()

## Modo edição: começa da aparência salva na carreira (o rascunho da criação nova fica intacto).
func _load_career() -> void:
	var s: Dictionary = GameManager.s
	look = PlayerLook.sanitize(s.look)
	apelido = String(s.get("nick", ""))
	nome = String(s.get("n", ""))
	pos = String(s.get("pos", pos))
	num = int(s.get("num", num))
	step = 1
	tab = 0

## Passos do fluxo atual (a criação tem os 7; a edição, só os visuais).
func _order() -> Array:
	return EDIT_STEPS if edit else range(STEPS.size())

func _next_step(d: int) -> int:
	var o := _order()
	var k := o.find(step)
	return int(o[clampi(k + d, 0, o.size() - 1)]) if k >= 0 else step

func _leave_edit() -> void:
	if main: main.remove_meta("creator_edit")
	main.go("player")

## Rascunho só na memória (voltar ao menu e entrar de novo mantém as escolhas; nada vai para o save).
func _draft() -> Dictionary:
	return {"step": step, "tab": tab, "look": look, "nome": nome, "sobrenome": sobrenome, "apelido": apelido, "nat": nat,
		"nasc": nasc, "pos": pos, "pos2": pos2, "num": num, "pe": pe, "sty": sty, "pers": pers, "diff": diff}

func _save_draft() -> void:
	if edit: return   # a edição não mexe no rascunho de uma criação nova
	if main: main.set_meta("creator_draft", _draft().duplicate(true))

func _restore_draft() -> void:
	look = PlayerLook.defaults()
	if main and main.has_meta("creator_draft"):
		var d: Dictionary = main.get_meta("creator_draft")
		for k in d: set(k, d[k])
		look = PlayerLook.sanitize(look)

func build() -> void:
	box.add_theme_constant_override("separation", 8)
	_build_header()
	stage = Control.new()
	stage.clip_contents = true
	stage.custom_minimum_size = Vector2(0, _stage_h())
	box.add_child(stage)
	_build_preview()
	tabs_row = UI.hbox(6)
	box.add_child(tabs_row)
	opts_scroll = ScrollContainer.new()
	opts_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	opts_scroll.scroll_deadzone = 100000
	opts_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(opts_scroll)
	scroll = opts_scroll            # a rolagem por toque da tela base passa a valer para as opções
	panel = UI.vbox(12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opts_scroll.add_child(panel)
	bottom = UI.vbox(8)
	box.add_child(bottom)
	_show_step()

func _stage_h() -> int:
	return 700 if step == 5 else (380 if step in [0, 4, 6] else 470)

# ---------------------------------------------------------------- cabeçalho

func _build_header() -> void:
	var h := UI.hbox(12)
	var logo := UI.tex(load("res://assets/ui/logo_mobile.png") if ResourceLoader.exists("res://assets/ui/logo_mobile.png") else null, Vector2(84, 84))
	h.add_child(logo)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.disp("EDITAR APARÊNCIA" if edit else "CRIAÇÃO DO JOGADOR", 36, UI.WHITE))
	head_l = UI.label("", UI.FS - 4, UI.GOLD, true)
	v.add_child(head_l)
	dots = UI.hbox(6)
	v.add_child(dots)
	h.add_child(v)
	box.add_child(h)

func _update_header() -> void:
	var o := _order()
	var cur := maxi(0, o.find(step))
	head_l.text = "PASSO %d DE %d · %s" % [cur + 1, o.size(), "SALVAR" if edit and step == 6 else STEPS[step]]
	UI.clear(dots)
	for i in o.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(52 if i == cur else 30, 10)
		d.color = UI.GOLD if i == cur else (UI.RED if i < cur else Color("#4a1520"))
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(d)

# ---------------------------------------------------------------- prévia 3D

func _build_preview() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", UI.sb(Color("#12070a"), Color("#5a1620"), 2, 18, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(bg)
	vpc = SubViewportContainer.new()
	vpc.name = "Previa3D"
	vpc.stretch = true
	vpc.set_anchors_preset(Control.PRESET_FULL_RECT)
	vpc.offset_left = 3; vpc.offset_top = 3; vpc.offset_right = -3; vpc.offset_bottom = -3
	vpc.mouse_filter = Control.MOUSE_FILTER_STOP
	vpc.gui_input.connect(_on_stage_input)
	stage.add_child(vpc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vpc.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#1c0b10")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#7a6670")
	e.ambient_light_energy = 0.55
	env.environment = e
	vp.add_child(env)
	# luz de estúdio: principal, preenchimento quente e contraluz fria
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-38), deg_to_rad(150), 0)
	key.light_energy = 1.25
	key.shadow_enabled = true
	vp.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(1.8, 1.6, -2.2)
	fill.light_color = Color("#ffcf9a")
	fill.light_energy = 0.8
	fill.omni_range = 6.0
	vp.add_child(fill)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.4, 2.4, 1.8)
	rim.light_color = Color("#8ab4ff")
	rim.light_energy = 1.4
	rim.omni_range = 5.0
	vp.add_child(rim)
	# palco: disco com anel aceso e parede de fundo em degradê
	var floor_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95; cm.bottom_radius = 1.0; cm.height = 0.06
	floor_mi.mesh = cm
	floor_mi.position.y = -0.03
	floor_mi.material_override = P3DArt.mat(Color("#2a1418"))
	vp.add_child(floor_mi)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.97; tm.outer_radius = 1.03
	ring.mesh = tm
	ring.scale = Vector3(1, 0.4, 1)
	ring.material_override = P3DArt.mat(Color("#e0283c"), false, true)
	vp.add_child(ring)
	var wall := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(9, 6)
	wall.mesh = qm
	wall.position = Vector3(0, 2.2, 2.6)
	wall.rotation.y = PI
	var g := Gradient.new()
	g.set_color(0, Color("#4a1220")); g.set_color(1, Color("#12070a"))
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill_to = Vector2(0, 1); gt.width = 8; gt.height = 64
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_texture = gt
	wall.material_override = wm
	vp.add_child(wall)
	pivot = Node3D.new()
	vp.add_child(pivot)
	rig = P3DRig.make(_kit())
	pivot.add_child(rig)
	rig.apply_look(look)
	rig.play(anim, 0.0)
	cam = Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	_place_cam(true)
	# controles sobre a prévia
	var side := UI.vbox(6)
	side.set_anchors_preset(Control.PRESET_TOP_LEFT)
	side.position = Vector2(10, 10)
	for vw in [["frente", "FRENTE"], ["lado", "LADO"], ["costas", "COSTAS"], ["rosto", "ROSTO"]]:
		var id: String = vw[0]
		var b := _mini_btn(String(vw[1]), func(): _set_view(id))
		side.add_child(b)
	stage.add_child(side)
	var zr := UI.vbox(6)
	zr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zr.position = Vector2(-90, 10)
	zr.add_child(_mini_btn("+", func(): _zoom_by(0.85), 80))
	zr.add_child(_mini_btn("-", func(): _zoom_by(1.18), 80))
	stage.add_child(zr)
	spin_b = _mini_btn("GIRAR", func():
		spin = not spin
		_style_spin(), 150)
	spin_b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	spin_b.position = Vector2(-160, -70)
	stage.add_child(spin_b)
	_style_spin()
	info_l = UI.label("", UI.FS - 6, UI.WHITE, true)
	info_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	info_l.anchor_top = 1.0
	info_l.anchor_bottom = 1.0
	info_l.offset_left = 14
	info_l.offset_top = -46
	info_l.offset_right = 520
	info_l.offset_bottom = -12
	info_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_l.add_theme_color_override("font_outline_color", Color.BLACK)
	info_l.add_theme_constant_override("outline_size", 6)
	stage.add_child(info_l)
	_update_info()

func _mini_btn(t: String, cb: Callable, w: int = 120) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 52)
	b.add_theme_font_size_override("font_size", UI.FS - 7)
	b.add_theme_font_override("font", UI.bold())
	b.add_theme_stylebox_override("normal", UI.sb(Color(0.06, 0.02, 0.03, 0.78), Color("#7a1f2c"), 2, 12, 6))
	b.add_theme_stylebox_override("hover", UI.sb(Color(0.12, 0.04, 0.06, 0.85), UI.RED, 2, 12, 6))
	b.add_theme_stylebox_override("pressed", UI.sb(Color("#7a0f1e"), UI.WHITE, 2, 12, 6))
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

func _style_spin() -> void:
	spin_b.add_theme_stylebox_override("normal", UI.sb(Color("#7a0f1e") if spin else Color(0.06, 0.02, 0.03, 0.78), UI.GOLD if spin else Color("#7a1f2c"), 2, 12, 6))
	spin_b.add_theme_color_override("font_color", UI.GOLD if spin else UI.WHITE)

func _set_view(v: String) -> void:
	view = v
	spin = false
	_style_spin()
	match v:
		"frente": yaw_to = _near(0.0); zoom = 1.0
		"lado": yaw_to = _near(PI * 0.5); zoom = 1.0
		"costas": yaw_to = _near(PI); zoom = 1.0
		"rosto": yaw_to = _near(0.0); zoom = 0.34

func _near(a: float) -> float:
	return yaw + wrapf(a - yaw, -PI, PI)

func _zoom_by(k: float) -> void:
	zoom = clampf(zoom * k, 0.3, 1.3)

func _place_cam(snap := false) -> void:
	if cam == null: return
	var sc := float(PlayerLook.dims(look).scale)
	var face := clampf((1.0 - zoom) / 0.7, 0.0, 1.0)      # 0 = corpo inteiro, 1 = rosto
	var tgt := Vector3(0, lerpf(0.98, 1.72, face) * sc, 0)
	var dist := 4.1 * zoom
	var p := tgt + Vector3(0, 0.12 + 0.18 * (1.0 - face), -dist)
	if snap: cam.position = p
	else: cam.position = cam.position.lerp(p, 0.2)
	cam.look_at(cam.position + (tgt - p).normalized(), Vector3.UP)

func _process(dt: float) -> void:
	if rig == null or not is_instance_valid(rig): return
	rig.step(dt)
	if spin: yaw_to += dt * 0.9
	yaw = lerpf(yaw, yaw_to, minf(1.0, dt * 9.0))
	pivot.rotation.y = yaw
	_place_cam()

func _on_stage_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed: _touches[ev.index] = ev.position
		else: _touches.erase(ev.index)
		if _touches.size() == 2:
			var ps: Array = _touches.values()
			_pinch0 = (ps[0] as Vector2).distance_to(ps[1])
			_zoom0 = zoom
	elif ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if _touches.size() >= 2:
			var ps: Array = _touches.values()
			var dnow := (ps[0] as Vector2).distance_to(ps[1])
			if _pinch0 > 10.0: zoom = clampf(_zoom0 * _pinch0 / maxf(10.0, dnow), 0.3, 1.3)
		else:
			rotate_by(ev.relative.x)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		rotate_by(ev.relative.x)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom_by(0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom_by(1.1)
	elif ev is InputEventMagnifyGesture:
		zoom = clampf(zoom / maxf(0.2, ev.factor), 0.3, 1.3)

## Girar com o dedo (arrastar na horizontal). Público para os testes.
func rotate_by(px: float) -> void:
	spin = false
	if spin_b: _style_spin()
	yaw_to += px * 0.012

func _update_info() -> void:
	if info_l:
		info_l.text = "%s · %.2f m · %d kg" % [_display_name().to_upper(), PlayerLook.height_cm(look) / 100.0, PlayerLook.weight_kg(look)]

func _display_name() -> String:
	var a := apelido.strip_edges()
	if a != "": return a
	return nome.strip_edges() if nome.strip_edges() != "" else "Seu jogador"

## Cores do uniforme da prévia (antes da carreira não há clube: usa as cores escolhidas; na edição,
## as cores do clube atual, como o jogador aparece na carreira).
func _kit() -> Dictionary:
	if edit and GameManager.has_career():
		return PlayerLook.preview_kit(look, Data.team_colors(String(GameManager.s.get("club", ""))), num)
	return PlayerLook.preview_kit(look, [], num)

## Atualiza o boneco sem recarregar a cena (só as peças mudam).
func _look_changed() -> void:
	look = PlayerLook.sanitize(look)
	if rig:
		rig.apply_look(look)
		rig.set_kit(_kit())
		rig.play(anim, 0.0)
	_update_info()
	_save_draft()

# ---------------------------------------------------------------- passos

func _show_step() -> void:
	_update_header()
	stage.custom_minimum_size.y = _stage_h()
	_build_tabs()
	_build_panel()
	_build_bottom()
	_save_draft()
	if opts_scroll: opts_scroll.scroll_vertical = 0
	var want := "idle"
	match step:
		4: want = "preparo"
		5: want = anim if anim != "" else "idle"
		6: want = "pose"
	_play(want)

func _play(n: String) -> void:
	anim = n
	if rig: rig.play(n, 0.25)

func go_step(i: int) -> void:
	if i == step + 1 and not _validate(): return
	step = clampi(i, 0, STEPS.size() - 1)
	if edit and not step in EDIT_STEPS: step = 1
	warn = ""
	_show_step()

func _validate() -> bool:
	if step == 0:
		if nome.strip_edges().length() < 2:
			warn = "Digite o nome do jogador (pelo menos 2 letras)."
			_build_panel()
			GameManager.toast("Digite o nome do jogador", "warn")
			return false
	return true

func _build_tabs() -> void:
	UI.clear(tabs_row)
	tabs_row.visible = step == 1
	if step != 1: return
	for i in TABS.size():
		var k := i
		tabs_row.add_child(UI.chip(TABS[i], i == tab, func():
			tab = k
			_build_tabs()
			_build_panel()
			_save_draft(), UI.GOLD))

func _build_bottom() -> void:
	UI.clear(bottom)
	if step in [1, 2, 3]:
		var r1 := UI.hbox(8)
		r1.add_child(UI.button("RANDOMIZAR", _randomize, "ghost", 72))
		r1.add_child(UI.button("RESTAURAR", _restore, "ghost", 72))
		bottom.add_child(r1)
	var r2 := UI.hbox(8)
	r2.add_child(UI.button("VOLTAR", func():
		if edit and step == int(EDIT_STEPS[0]): _leave_edit()
		elif step == 0: main.go("menu")
		else: go_step(_next_step(-1)), "ghost", 84))
	if step < STEPS.size() - 1:
		r2.add_child(UI.button("CONTINUAR", func(): go_step(_next_step(1)), "primary", 84))
	else:
		var cb := UI.button("SALVAR APARÊNCIA" if edit else "CONFIRMAR", _save_edit if edit else _confirm, "green", 84)
		Motion.glow_pulse(cb, UI.GREEN)
		r2.add_child(cb)
	bottom.add_child(r2)

func _randomize() -> void:
	rng.randomize()
	look = PlayerLook.random(rng)
	_look_changed()
	_build_panel()
	FX.sparkle(stage, stage.size * 0.5)
	AudioManager.sfx("chime")

func _restore() -> void:
	look = PlayerLook.defaults()
	_look_changed()
	_build_panel()

func _build_panel() -> void:
	UI.clear(panel)
	if warn != "": panel.add_child(UI.badge(warn, UI.RED))
	match step:
		0: _p_identity()
		1:
			match tab:
				0: _p_hair()
				1: _p_face()
				2: _p_skin()
				3: _p_beard()
				4: _p_details()
		2: _p_body()
		3: _p_kit()
		4: _p_position()
		5: _p_view()
		6: _p_confirm()

# ---------------------------------------------------------------- componentes

func _title(t: String) -> void:
	panel.add_child(UI.label(t, UI.FS - 2, UI.GOLD, true))

func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(g)
	return g

func _swatches(colors: Array, cur: String, cb: Callable, allow_none := false) -> void:
	var g := _grid(8)
	if allow_none:
		g.add_child(_swatch("", cur == "", cb))
	for c in colors:
		g.add_child(_swatch(String(c), String(c) == cur, cb))

func _swatch(c: String, sel: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 72)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := Color(c) if c != "" else Color("#160b0e")
	b.add_theme_stylebox_override("normal", UI.sb(col, UI.WHITE if sel else Color(0, 0, 0, 0.6), 5 if sel else 2, 14, 0))
	b.add_theme_stylebox_override("hover", UI.sb(col.lightened(0.08), UI.GOLD, 3, 14, 0))
	b.add_theme_stylebox_override("pressed", UI.sb(col, UI.GOLD, 5, 14, 0))
	if c == "":
		b.text = "SEM"
		b.add_theme_font_size_override("font_size", UI.FS - 9)
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call(c))
	return b

## Botão com miniatura (desenho 2D do próprio jogador com a peça) + nome.
func _thumb(id: String, nome_t: String, sel: bool, tex: Texture2D, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 168)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UI.sb(Color("#2a1117") if sel else Color("#160b0e"), UI.GOLD if sel else Color("#5a1620"), 3 if sel else 2, 14, 4))
	b.add_theme_stylebox_override("hover", UI.sb(Color("#22101a"), UI.RED, 2, 14, 4))
	b.add_theme_stylebox_override("pressed", UI.sb(Color("#3a1420"), UI.WHITE, 3, 14, 4))
	var v := UI.vbox(2)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := UI.tex(tex, Vector2(0, 118))
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(tr)
	var l := UI.label(nome_t, UI.FS - 9, UI.GOLD if sel else UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	b.set_meta("item", id)
	b.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	return b

func _icon(variant: Dictionary) -> Texture2D:
	var k := JSON.stringify(variant, "", true)
	if not _icons.has(k):
		if _icons.size() > 90: _icons.clear()
		_icons[k] = AvatarArt.icon(variant)
	return _icons[k]

func _chips(opts: Array, cur: String, cb: Callable, name_fn: Callable = Callable(), per_row := 3) -> void:
	var row: HBoxContainer = null
	for i in opts.size():
		if i % per_row == 0:
			row = UI.hbox(8)
			panel.add_child(row)
		var v: String = opts[i]
		row.add_child(UI.chip(name_fn.call(v) if name_fn.is_valid() else v, v == cur, func(): cb.call(v)))

func _item_chips(cat: String, key: String, per_row := 3) -> void:
	var names := {}
	var ids_l: Array = []
	for it in PlayerLook.items(cat):
		ids_l.append(String(it.id))
		names[String(it.id)] = String(it.nome)
	_chips(ids_l, String(look.get(key, "")), func(v):
		look[key] = v
		_look_changed()
		_build_panel(), func(v): return names.get(v, v), per_row)

func _slider(t: String, key: String, lo_t: String, hi_t: String) -> void:
	var h := UI.hbox(10)
	h.add_child(UI.label(t, UI.FS - 4, UI.WHITE, true))
	var val := UI.label(lo_t if float(look[key]) < 0.34 else (hi_t if float(look[key]) > 0.66 else "médio"), UI.FS - 6, UI.MUTED)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	panel.add_child(h)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.02
	s.value = float(look[key])
	s.custom_minimum_size = Vector2(0, 56)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	s.add_theme_icon_override("grabber", UI.grabber())
	s.add_theme_icon_override("grabber_highlight", UI.grabber(true))
	s.name = "Slider_" + key
	s.value_changed.connect(func(v):
		look[key] = v
		val.text = lo_t if v < 0.34 else (hi_t if v > 0.66 else "médio")
		_look_changed())
	panel.add_child(s)

# ---------------------------------------------------------------- painéis

func _p_identity() -> void:
	_title("NOME")
	panel.add_child(_line("Nome", nome, 16, func(t): nome = t; _update_info(); _save_draft()))
	panel.add_child(_line("Sobrenome", sobrenome, 18, func(t): sobrenome = t; _save_draft()))
	panel.add_child(_line("Apelido (nome na camisa)", apelido, 12, func(t): apelido = t; _update_info(); _save_draft()))
	_title("NACIONALIDADE")
	var g := _grid(4)
	for n in Data.teams.get("national_colors", {}).keys():
		var nn := String(n)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 110)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sel := nn == nat
		b.add_theme_stylebox_override("normal", UI.sb(Color("#2a1117") if sel else Color("#160b0e"), UI.GOLD if sel else Color("#5a1620"), 3 if sel else 2, 14, 4))
		b.add_theme_stylebox_override("pressed", UI.sb(Color("#3a1420"), UI.WHITE, 3, 14, 4))
		var v := UI.vbox(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(UI.tex(Assets.crest(nn), Vector2(0, 56)))
		var l := UI.label(nn, UI.FS - 10, UI.GOLD if sel else UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		b.pressed.connect(func():
			if not UI.tap_ok(): return
			AudioManager.sfx("click")
			nat = nn
			_save_draft()
			_build_panel())
		g.add_child(b)
	_title("DATA DE NASCIMENTO (16 ANOS)")
	var r := UI.hbox(8)
	r.add_child(UI.button("-", func(): _bday(-1, 0), "ghost", 72))
	r.add_child(UI.label("%02d" % int(nasc.d), UI.FS + 4, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	r.add_child(UI.button("+", func(): _bday(1, 0), "ghost", 72))
	r.add_child(UI.button("-", func(): _bday(0, -1), "ghost", 72))
	r.add_child(UI.label(MONTHS[int(nasc.m) - 1].to_upper(), UI.FS + 4, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	r.add_child(UI.button("+", func(): _bday(0, 1), "ghost", 72))
	panel.add_child(r)

func _bday(dd: int, dm: int) -> void:
	var m := wrapi(int(nasc.m) - 1 + dm, 0, 12) + 1
	var mx: int = MDAYS[m - 1]
	var d := int(nasc.d) + dd
	if d < 1: d = mx
	elif d > mx: d = 1
	nasc = {"d": mini(d, mx), "m": m}
	_save_draft()
	_build_panel()

func _line(ph: String, val: String, mx: int, cb: Callable) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = ph
	le.text = val
	le.max_length = mx
	le.custom_minimum_size = Vector2(0, 74)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_changed.connect(cb)
	return le

func _p_hair() -> void:
	_title("CABELO (%d estilos)" % PlayerLook.items("cabelos").size())
	var g := _grid(4)
	for it in PlayerLook.items("cabelos"):
		var id := String(it.id)
		var lk := look.duplicate(true)
		lk.hair = id
		lk.beard = "BD00"
		g.add_child(_thumb(id, String(it.nome), id == String(look.hair), _icon(lk), func():
			look.hair = id
			_look_changed()
			_build_panel()))
	_title("COR DO CABELO")
	_swatches(PlayerLook.lib().get("cores_cabelo", []), String(look.hair_col), func(c):
		look.hair_col = c
		_look_changed()
		_build_panel())
	_title("MECHAS")
	_swatches(PlayerLook.lib().get("cores_cabelo", []), String(look.hi), func(c):
		look.hi = c
		_look_changed()
		_build_panel(), true)

func _p_face() -> void:
	_title("FORMATO DO ROSTO")
	var g := _grid(3)
	for it in PlayerLook.items("rostos"):
		var id := String(it.id)
		var lk := look.duplicate(true)
		lk.face = id
		g.add_child(_thumb(id, String(it.nome), id == String(look.face), _icon(lk), func():
			look.face = id
			_look_changed()
			_build_panel()))
	_title("EXPRESSÃO")
	var g2 := _grid(3)
	for it in PlayerLook.items("expressoes"):
		var id := String(it.id)
		var lk := look.duplicate(true)
		lk.expr = id
		g2.add_child(_thumb(id, String(it.nome), id == String(look.expr), _icon(lk), func():
			look.expr = id
			_look_changed()
			if rig: rig.set_expr(id)
			_build_panel()))
	_title("OLHOS")
	_item_chips("olhos", "eyes")
	_title("COR DOS OLHOS")
	_swatches(PlayerLook.lib().get("cores_olhos", []), String(look.eye_col), func(c):
		look.eye_col = c
		_look_changed()
		_build_panel())

func _p_skin() -> void:
	_title("TOM DE PELE (%d tons)" % (PlayerLook.lib().get("peles", []) as Array).size())
	panel.add_child(UI.small("A mesma cor vale para rosto, braços, mãos e pernas, no 3D e no 2D."))
	_swatches(PlayerLook.lib().get("peles", []), String(look.skin), func(c):
		look.skin = c
		_look_changed()
		_build_panel())

func _p_beard() -> void:
	_title("BARBA E BIGODE")
	var g := _grid(4)
	for it in PlayerLook.items("barbas"):
		var id := String(it.id)
		var lk := look.duplicate(true)
		lk.beard = id
		g.add_child(_thumb(id, String(it.nome), id == String(look.beard), _icon(lk), func():
			look.beard = id
			_look_changed()
			_build_panel()))
	_title("COR DA BARBA")
	panel.add_child(UI.small("SEM = mesma cor do cabelo."))
	_swatches(PlayerLook.lib().get("cores_cabelo", []), String(look.beard_col), func(c):
		look.beard_col = c
		_look_changed()
		_build_panel(), true)

func _p_details() -> void:
	_title("SOBRANCELHAS")
	_item_chips("sobrancelhas", "brows")
	_title("NARIZ")
	_item_chips("narizes", "nose", 4)
	_title("BOCA")
	_item_chips("bocas", "mouth")
	_title("MARCAS FACIAIS")
	_item_chips("marcas", "marks")

func _p_body() -> void:
	_title("BIOTIPO")
	var names := {}
	var bl: Array = []
	for b in PlayerLook.items("biotipos"):
		bl.append(String(b.id))
		names[String(b.id)] = String(b.nome)
	_chips(bl, String(look.body), func(v):
		look.body = v
		_look_changed()
		_build_panel(), func(v): return names.get(v, v), 3)
	panel.add_child(UI.small("O corpo é só visual: não muda velocidade, força nem nenhum atributo."))
	_slider("ALTURA", "alt", "baixo", "alto")
	_slider("OMBROS", "ombros", "estreitos", "largos")
	_slider("MÚSCULOS", "musc", "definido", "forte")
	_slider("PERNAS", "pernas", "finas", "grossas")
	panel.add_child(UI.label("%.2f m · %d kg" % [PlayerLook.height_cm(look) / 100.0, PlayerLook.weight_kg(look)], UI.FS, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))

func _p_kit() -> void:
	_title("UNIFORME")
	panel.add_child(UI.small("Na carreira o uniforme sempre segue as cores do seu clube; o modelo é o que você escolher."))
	_item_chips("uniformes", "kit")
	_item_chips("mangas", "mangas", 2)
	if String(look.kit) == "personalizado":
		_title("COR PRINCIPAL")
		_swatches(PlayerLook.lib().get("cores_uniforme", []), String(look.kit_c1), func(c):
			look.kit_c1 = c
			_look_changed()
			_build_panel())
		_title("COR SECUNDÁRIA")
		_swatches(PlayerLook.lib().get("cores_uniforme", []), String(look.kit_c2), func(c):
			look.kit_c2 = c
			_look_changed()
			_build_panel())
	_title("CHUTEIRA")
	_item_chips("chuteiras", "boots", 4)
	_title("COR DA CHUTEIRA")
	_swatches(PlayerLook.lib().get("cores_chuteira", []), String(look.boots_c1), func(c):
		look.boots_c1 = c
		_look_changed()
		_build_panel())
	_title("DETALHE DA CHUTEIRA")
	_swatches(PlayerLook.lib().get("cores_chuteira", []), String(look.boots_c2), func(c):
		look.boots_c2 = c
		_look_changed()
		_build_panel())
	_title("ACESSÓRIOS")
	var row: HBoxContainer = null
	var i := 0
	for it in PlayerLook.items("acessorios"):
		if i % 2 == 0:
			row = UI.hbox(8)
			panel.add_child(row)
		i += 1
		var id := String(it.id)
		var on: bool = id in (look.acc as Array)
		var why := "" if on else PlayerLook.conflict(look, id)
		var c := UI.chip(String(it.nome) if why == "" else String(it.nome) + " (indisponível)", on, func():
			if why != "":
				warn = "%s %s." % [String(it.nome), why]
				_build_panel()
				return
			if on: (look.acc as Array).erase(id)
			else: (look.acc as Array).append(id)
			warn = ""
			_look_changed()
			_build_panel(), UI.GOLD)
		if why != "": c.modulate = Color(1, 1, 1, 0.5)
		row.add_child(c)
	_title("COR DOS ACESSÓRIOS")
	_swatches(PlayerLook.lib().get("cores_acessorio", []), String(look.acc_col), func(c):
		look.acc_col = c
		_look_changed()
		_build_panel())

func _p_position() -> void:
	_title("POSIÇÃO PRINCIPAL")
	_chips(Data.positions(), pos, func(v):
		pos = v
		num = int(Data.attributes.numbers.get(v, num))
		pos2.erase(v)
		if rig: rig.set_kit(_kit())
		_save_draft()
		_build_panel(), Callable(), 4)
	_title("POSIÇÕES SECUNDÁRIAS (até 2)")
	var others: Array = Data.positions().filter(func(p): return p != pos)
	var row := UI.hbox(8)
	panel.add_child(row)
	for p in others:
		var pp := String(p)
		row.add_child(UI.chip(pp, pp in pos2, func():
			if pp in pos2: pos2.erase(pp)
			elif pos2.size() < 2: pos2.append(pp)
			_save_draft()
			_build_panel(), UI.GOLD))
	_title("PÉ PREFERIDO")
	_chips(Data.attributes.feet, pe, func(v): pe = v; _save_draft(); _build_panel())
	_title("NÚMERO DA CAMISA")
	var nr := UI.hbox(10)
	nr.add_child(UI.button("-", func(): _num(-1), "ghost", 72))
	nr.add_child(UI.label("CAMISA %d" % num, UI.FS + 4, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	nr.add_child(UI.button("+", func(): _num(1), "ghost", 72))
	panel.add_child(nr)
	_title("ESTILO DE JOGO")
	_chips(Data.attributes.styles.keys(), sty, func(v): sty = v; _save_draft(); _build_panel())
	panel.add_child(UI.small(Data.attributes.style_desc.get(sty, "")))
	_title("PERSONALIDADE")
	var pk: Array = Data.attributes.personalities.keys()
	_chips(pk, pers, func(v): pers = v; _save_draft(); _build_panel(), func(k): return Data.attributes.personalities[k].n)
	panel.add_child(UI.small(Data.attributes.personalities[pers].desc))
	_title("DIFICULDADE")
	_chips(Difficulty.ORDER, diff, func(v): diff = v; _save_draft(); _build_panel(), func(k): return Difficulty.LEVELS[k].n)
	panel.add_child(UI.small(String(Difficulty.LEVELS[diff].d) + ("  (Recomendado)" if diff == "normal" else "")))
	_title("ATRIBUTOS INICIAIS")
	var a := PlayerLogic.make_attributes(sty, pos, 16, pe)
	panel.add_child(UI.label("OVR inicial: %d" % PlayerLogic.ovr({"a": a, "pos": pos}), UI.FS + 2, UI.WHITE, true))
	for k in Data.attr_keys():
		UI.stat(panel, Data.attr_name(k), a[k], 99, UI.RED)
	panel.add_child(UI.small("Os atributos vêm da posição, do estilo e do pé (sistema original). A aparência não muda nada."))

func _num(d: int) -> void:
	num = clampi(num + d, 1, 99)
	if rig: rig.set_kit(_kit())
	_save_draft()
	_build_panel()

func _p_view() -> void:
	_title("ANIMAÇÕES")
	panel.add_child(UI.small("Arraste a prévia para girar; use + e - ou dois dedos para o zoom."))
	var row: HBoxContainer = null
	for i in ANIMS.size():
		if i % 3 == 0:
			row = UI.hbox(8)
			panel.add_child(row)
		var id: String = ANIMS[i][0]
		row.add_child(UI.chip(String(ANIMS[i][1]), id == anim, func():
			_play(id)
			_build_panel(), UI.GOLD))

func _p_confirm() -> void:
	var card := UI.card(UI.GOLD)
	var h := UI.hbox(14)
	h.add_child(UI.portrait(AvatarArt.face(look, String(look.expr), _kit()), 150, UI.GOLD))
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.title(_full_name().to_upper(), UI.GOLD))
	v.add_child(UI.label("\"%s\" · camisa %d" % [_nick(), num], UI.FS - 3, UI.WHITE, true))
	if edit:
		var cs: Dictionary = GameManager.s
		v.add_child(UI.small("%s · %s · %d anos" % [String(cs.get("pos", pos)), String(cs.get("club", "")), int(cs.get("age", 16))]))
		v.add_child(UI.small(PlayerLook.summary(look)))
	else:
		v.add_child(UI.small("%s · nascido em %02d/%s · 16 anos" % [nat, int(nasc.d), MONTHS[int(nasc.m) - 1]]))
		v.add_child(UI.small("%s%s · pé %s" % [pos, (" (também " + ", ".join(pos2) + ")") if not pos2.is_empty() else "", pe.to_lower()]))
		v.add_child(UI.small("%s · %s" % [sty, Data.attributes.personalities[pers].n]))
		v.add_child(UI.small(PlayerLook.summary(look)))
		v.add_child(UI.small("Dificuldade: %s" % Difficulty.LEVELS[diff].n))
	h.add_child(v)
	card.add_child(h)
	panel.add_child(card)
	# arte 2D de corpo inteiro (a mesma das telas da carreira) ao lado do rosto em expressões
	var hb := UI.hbox(8)
	var bt := TextureRect.new()
	bt.texture = AvatarArt.body(look, _kit())
	bt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bt.custom_minimum_size = Vector2(0, 300)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt.name = "Corpo2D"
	hb.add_child(bt)
	var faces := UI.vbox(6)
	faces.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in ["sorrindo", "determinado", "comemorando"]:
		var ft := TextureRect.new()
		ft.texture = AvatarArt.face(look, e, _kit())
		ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ft.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ft.custom_minimum_size = Vector2(0, 96)
		faces.add_child(ft)
	hb.add_child(faces)
	panel.add_child(hb)
	panel.add_child(UI.button("VER PRÉVIA FINAL EM 3D", func(): go_step(5), "gold", 80))
	if edit:
		panel.add_child(UI.small("Só a aparência muda: nome, posição, número e atributos continuam iguais. Toque em SALVAR APARÊNCIA."))
	else:
		panel.add_child(UI.small("Tudo certo? Toque em CONFIRMAR para criar a carreira."))

func _full_name() -> String:
	var n := nome.strip_edges()
	var sn := sobrenome.strip_edges()
	return (n + " " + sn).strip_edges() if n != "" else "Jogador"

func _nick() -> String:
	var a := apelido.strip_edges()
	return a if a != "" else (nome.strip_edges() if nome.strip_edges() != "" else "Craque")

## v26.5: grava a aparência nova na carreira (só o visual) e volta para a tela JOGADOR.
func _save_edit() -> void:
	if _started or main.is_navigating or not GameManager.has_career(): return
	_started = true
	GameManager.s.look = PlayerLook.sanitize(look)
	GameManager.save_now()
	GameManager.toast("Aparência atualizada!", "ok")
	AudioManager.sfx("chime")
	_leave_edit()

func _confirm() -> void:
	if _started or main.is_navigating: return   # toque duplo não cria duas carreiras
	if nome.strip_edges().length() < 2:
		step = 0
		warn = "Digite o nome do jogador (pelo menos 2 letras)."
		_show_step()
		return
	_started = true
	var opts := {"hero": PlayerLook.ID, "look": PlayerLook.sanitize(look), "nome": _full_name(), "apelido": _nick(),
		"nat": nat, "nasc": nasc.duplicate(), "pos": pos, "pos2": pos2.duplicate(), "num": num, "pe": pe,
		"estilo": sty, "pers": pers, "diff": diff}
	if CreationScreen.start_career(main, opts):
		main.remove_meta("creator_draft")
	else:
		_started = false
