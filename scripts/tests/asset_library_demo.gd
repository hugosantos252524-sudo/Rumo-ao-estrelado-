extends Control
## Asset Hunter: vitrine da biblioteca de futebol (assets/library). Cena independente de avaliação:
## não é aberta pelo jogo, não toca em saves nem na partida e fica fora do APK (scenes/tests/*).
## Interativo:  godot --path . res://scenes/tests/asset_library_demo.tscn
## Automático (valida tudo, tira capturas e fecha):
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/asset_library_demo.tscn -- --auto
const LIB := "res://assets/library"
const OUT := "user://shots_asset_hunter"
const PAGES := ["JOGADORES", "BOLAS E EQUIPAMENTOS", "ESTÁDIO E TORCIDA", "MODELOS 3D", "GRAMADO", "SONS"]
const ANIMS := {"idle": "PARADO", "run": "CORRIDA", "kick": "CHUTE", "celebrate": "COMEMORAÇÃO", "defeat": "DERROTA"}
const GOLD := Color("#f2c14e")
const BG := Color("#0f1a14")

var catalog: Array = []
var page_box: VBoxContainer
var tabs: HBoxContainer
var foot: Label
var info: Label
var anim_sprites: Array = []     # [TextureRect, AtlasTexture, frames, fps, t]
var cur_anim := "idle"
var vp: SubViewport
var cam: Camera3D
var model_root: Node3D
var cam_ang := 0.6
var cam_dist := 12.0
var model_stats := {}
var player: AudioStreamPlayer
var fails := 0
var auto := false

func _check(ok: bool, what: String, extra := "") -> void:
	if not ok: fails += 1
	print(("  OK  " if ok else "  FALHA  ") + what + ("  (%s)" % extra if extra != "" else ""))

func _ready() -> void:
	auto = "--auto" in OS.get_cmdline_user_args()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var f := FileAccess.open(LIB + "/catalog.json", FileAccess.READ)
	if f: catalog = JSON.parse_string(f.get_as_text()).get("itens", [])
	_build_ui()
	player = AudioStreamPlayer.new(); add_child(player)
	_show(0)
	if auto: _run_auto.call_deferred()

# ---------------------------------------------------------------- interface
func _lbl(t: String, size := 22, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new(); l.text = t; l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _btn(t: String, cb: Callable, sel := false) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new(); sb.bg_color = GOLD if sel else Color("#20352a")
	sb.set_corner_radius_all(10); sb.content_margin_left = 10; sb.content_margin_right = 10
	b.add_theme_stylebox_override("normal", sb); b.add_theme_stylebox_override("hover", sb); b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_color_override("font_color", Color.BLACK if sel else Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.BLACK if sel else Color.WHITE)
	b.pressed.connect(cb)
	return b

func _build_ui() -> void:
	var bg := ColorRect.new(); bg.color = BG; bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var m := MarginContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 16)
	add_child(m)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 10); m.add_child(col)
	col.add_child(_lbl("BIBLIOTECA DE FUTEBOL", 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_lbl("Demonstração para avaliação. Nada desta tela entra na partida sem aprovação.", 17, Color("#a8c4b0"), HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid); tabs = HBoxContainer.new()
	for i in PAGES.size():
		var b := _btn(PAGES[i], _show.bind(i)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.add_child(b)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; col.add_child(sc)
	page_box = VBoxContainer.new(); page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_box.add_theme_constant_override("separation", 12); sc.add_child(page_box)
	info = _lbl("", 16, Color("#d8e6dc")); col.add_child(info)
	foot = _lbl("", 16, Color("#7f9c88")); col.add_child(foot)
	var grid_btns := grid.get_children()
	for i in grid_btns.size(): grid_btns[i].set_meta("page", i)

func _items(cat: String) -> Array:
	return catalog.filter(func(e): return String(e.categoria).begins_with(cat))

func _clear() -> void:
	anim_sprites.clear(); vp = null; cam = null; model_root = null
	for c in page_box.get_children(): c.queue_free()

func _show(i: int) -> void:
	_clear()
	for b in (page_box.get_parent().get_parent().get_child(2) as GridContainer).get_children():
		var sel: bool = b.get_meta("page") == i
		var sb: StyleBoxFlat = (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
		sb.bg_color = GOLD if sel else Color("#20352a")
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color.BLACK if sel else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.BLACK if sel else Color.WHITE)
	info.text = ""
	match i:
		0: _page_players()
		1: _page_gear()
		2: _page_stadium()
		3: _page_models()
		4: _page_grass()
		5: _page_sounds()

func _section(t: String) -> void:
	page_box.add_child(_lbl(t, 24, GOLD))

func _card(tex: Texture2D, name: String, e: Dictionary, box := 150.0, nearest := false) -> Control:
	var v := VBoxContainer.new(); v.custom_minimum_size = Vector2(box + 10, box + 56)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#1b2b22"); sb.set_corner_radius_all(8); pc.add_theme_stylebox_override("panel", sb)
	var tr := TextureRect.new(); tr.texture = tex; tr.custom_minimum_size = Vector2(box, box)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if nearest: tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pc.add_child(tr); v.add_child(pc)
	var l := _lbl(name, 14, Color("#d8e6dc"), HORIZONTAL_ALIGNMENT_CENTER); l.custom_minimum_size = Vector2(box, 0); v.add_child(l)
	pc.gui_input.connect(_tap.bind(e))
	return v

func _set_anim(k: String) -> void:
	cur_anim = k
	_show.call_deferred(0)

func _tap(ev: InputEvent, e: Dictionary) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		_describe(e)

func _play(st: AudioStream, e: Dictionary) -> void:
	player.stream = st
	player.play()
	_describe(e)

func _describe(e: Dictionary) -> void:
	info.text = "%s  |  %s  |  %s\nAutor: %s  |  Licença: %s\n%s" % [e.get("id", ""), e.get("nome", ""), e.get("dimensoes", e.get("formato", "")),
		e.get("autor", ""), e.get("licenca", ""), e.get("origem", "")]

func _flow() -> HFlowContainer:
	var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 10); h.add_theme_constant_override("v_separation", 10)
	page_box.add_child(h); return h

func _anim_rect(path: String, frames: int, fw: int, fh: int, scale: float, fps := 8.0, crop := Rect2()) -> TextureRect:
	if crop.size == Vector2.ZERO: crop = Rect2(0, 0, fw, fh)
	var at := AtlasTexture.new(); at.atlas = load(path); at.region = Rect2(crop.position, crop.size)
	var tr := TextureRect.new(); tr.texture = at; tr.custom_minimum_size = crop.size * scale
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim_sprites.append([tr, at, frames, fps, randf() * 2.0, fw, crop])
	return tr

# ---------------------------------------------------------------- páginas
func _page_players() -> void:
	_section("Jogadores pixel art (Soccorpia) - animações")
	var chips := HFlowContainer.new(); chips.add_theme_constant_override("h_separation", 8); page_box.add_child(chips)
	for k in ANIMS:
		chips.add_child(_btn(ANIMS[k], _set_anim.bind(k), k == cur_anim))
	for team in ["home", "away"]:
		page_box.add_child(_lbl("Mandante" if team == "home" else "Visitante", 18, Color("#a8c4b0")))
		var fl := _flow()
		for e in _items("characters/soccorpia"):
			if e.get("animacao", "") != cur_anim or not String(e.arquivo).contains("player_" + team): continue
			var v := VBoxContainer.new()
			v.add_child(_anim_rect(e.arquivo, int(e.quadros), 100, 103, 2.0, 8.0, Rect2(22, 3, 62, 50)))
			v.add_child(_lbl(String(e.arquivo).get_file().get_basename().replace("player_", "").replace("_" + cur_anim, ""), 12, Color("#7f9c88"), HORIZONTAL_ALIGNMENT_CENTER))
			fl.add_child(v)
	page_box.add_child(_lbl("Estilo: pixel art lateral 16x16 ampliado. Serve como referência de animação; não substitui os jogadores atuais.", 15, Color("#a8c4b0")))

func _page_gear() -> void:
	_section("Bolas")
	var fl := _flow()
	for e in _items("football/balls"):
		if String(e.arquivo).contains("rolling_grid"): continue
		fl.add_child(_card(load(e.arquivo), String(e.nome).substr(0, 22), e, 110, String(e.arquivo).contains("pixel")))
	page_box.add_child(_lbl("Bola rolando (grade 8x8 de 128 px)", 18, Color("#a8c4b0")))
	var roll := _flow()
	for e in _items("football/balls"):
		if String(e.arquivo).contains("rolling_grid"):
			var r := _anim_rect(e.arquivo, 64, 128, 128, 0.9, 24.0); r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; roll.add_child(r)
	_section("Goleiro - luvas")
	fl = _flow()
	for e in _items("football/goalkeeper"): fl.add_child(_card(load(e.arquivo), String(e.nome), e, 130))
	_section("Traves e árbitro")
	fl = _flow()
	for e in _items("football/goals"):
		if String(e.formato) == "PNG": fl.add_child(_card(load(e.arquivo), String(e.nome).substr(0, 24), e, 220))
	for e in _items("football/referee"): fl.add_child(_card(load(e.arquivo), String(e.nome), e, 90))

func _page_stadium() -> void:
	_section("Torcida animada (Soccorpia)")
	for act in ["cheer", "boo"]:
		page_box.add_child(_lbl("Comemorando" if act == "cheer" else "Vaiando", 18, Color("#a8c4b0")))
		var fl := _flow()
		var n := 0
		for e in _items("stadiums/crowd"):
			if not String(e.arquivo).contains("_" + act + "_") or n >= 10: continue
			fl.add_child(_anim_rect(e.arquivo, int(e.quadros), 100, 103, 2.0, 6.0, Rect2(22, 3, 62, 50))); n += 1
	_section("Placas de publicidade fictícias")
	var fl2 := _flow()
	for e in _items("stadiums/boards"): fl2.add_child(_card(load(e.arquivo), String(e.nome).substr(0, 30), e, 300))
	_section("Campo visto de cima e tiles")
	var fl3 := _flow()
	for e in _items("stadiums/pitch"): fl3.add_child(_card(load(e.arquivo), String(e.nome).substr(0, 40), e, 640))
	for e in _items("stadiums/tiles"): fl3.add_child(_card(load(e.arquivo), String(e.nome).substr(0, 40), e, 640, true))

func _page_models() -> void:
	_section("Modelos 3D (GLB) comparados com o jogador 3D atual")
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.custom_minimum_size = Vector2(688, 560)
	page_box.add_child(svc)
	vp = SubViewport.new(); vp.size = Vector2i(688, 560); vp.msaa_3d = Viewport.MSAA_2X; svc.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#16241c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.8, 0.78)
	env.environment.ambient_light_energy = 0.6; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_energy = 1.1; vp.add_child(sun)
	cam = Camera3D.new(); cam.fov = 50; vp.add_child(cam)
	model_root = Node3D.new(); vp.add_child(model_root)
	var chips := HFlowContainer.new(); chips.add_theme_constant_override("h_separation", 8); page_box.add_child(chips)
	for e in _items("stadiums/models") + _items("football/goals"):
		if String(e.formato) != "GLB": continue
		chips.add_child(_btn(String(e.arquivo).get_file().get_basename().replace("_", " ").to_upper(), _load_model.bind(e)))
	var stats := _lbl("", 16, Color("#d8e6dc")); stats.name = "Stats"; page_box.add_child(stats)
	var first := _items("football/goals").filter(func(e): return String(e.formato) == "GLB")
	if first.size(): _load_model(first[0])

func _count_tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and n.mesh:
		for s in n.mesh.get_surface_count():
			var arr: Array = n.mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			t += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	for c in n.get_children(): t += _count_tris(c)
	return t

func _aabb(root: Node3D) -> AABB:
	var box := AABB(); var has := false
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var b := (inv * m.global_transform) * m.mesh.get_aabb()
		box = b if not has else box.merge(b); has = true
	return box

func _load_model(e: Dictionary) -> void:
	if model_root == null: return
	for c in model_root.get_children(): c.queue_free()
	var t0 := Time.get_ticks_usec()
	var ps: PackedScene = load(e.arquivo)
	var inst: Node3D = ps.instantiate() if ps else null
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	if inst == null:
		info.text = "Falha ao abrir " + String(e.arquivo); return
	model_root.position = Vector3.ZERO
	model_root.add_child(inst)
	var box := _aabb(inst)
	# o jogador 3D do jogo (P3DRig, 1,8 m) ao lado, para comparar escala; só leitura, nada é salvo
	var rig := P3DRig.make(P3DRig.KIT_DEFAULT)
	model_root.add_child(rig)
	rig.position = Vector3(box.position.x + box.size.x + 1.2, 0, box.get_center().z)
	rig.play("idle")
	var tris := _count_tris(inst)
	var size := box.size
	cam_dist = clampf(maxf(size.x, size.z) * 1.25 + 3.0, 5.0, 160.0)
	model_root.position = -Vector3(box.get_center().x, 0, box.get_center().z)
	model_stats = {"tris": tris, "ms": ms, "size": size, "file": String(e.arquivo)}
	_describe(e)
	var st := page_box.get_node_or_null("Stats") as Label
	if st: st.text = "Triângulos: %d   |   Abrir: %.1f ms   |   Tamanho: %.1f x %.1f x %.1f m\nBoneco vermelho = jogador 3D atual do jogo (escala real de 1,8 m)." % [tris, ms, size.x, size.y, size.z]

func _page_grass() -> void:
	_section("Gramados e texturas (repetição em 2D)")
	var fl := _flow()
	for e in _items("grass"):
		var v := VBoxContainer.new()
		var tr := TextureRect.new(); tr.texture = load(e.arquivo); tr.custom_minimum_size = Vector2(330, 200)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_TILE
		v.add_child(tr); v.add_child(_lbl(String(e.nome), 14, Color("#d8e6dc"))); fl.add_child(v)
		tr.gui_input.connect(_tap.bind(e))
	_section("Comparação de materiais 3D: iluminado x sem luz")
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.custom_minimum_size = Vector2(688, 320); page_box.add_child(svc)
	vp = SubViewport.new(); vp.size = Vector2i(688, 320); svc.add_child(vp)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 30, 0); vp.add_child(sun)
	var c := Camera3D.new(); vp.add_child(c); c.look_at_from_position(Vector3(0, 4.2, 5.2), Vector3(0, 0, 0.6))
	var tex: Texture2D = load(LIB + "/grass/grass004_512_ambientcg.jpg")
	for k in 2:
		var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(4.4, 4.4); mi.mesh = pm
		var m := StandardMaterial3D.new(); m.albedo_texture = tex; m.uv1_scale = Vector3(4, 4, 4)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if k == 1 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mi.material_override = m; mi.position = Vector3(-2.3 + k * 4.6, 0, 0); vp.add_child(mi)
	page_box.add_child(_lbl("Esquerda: iluminado (StandardMaterial3D). Direita: sem luz, como o gramado pixel 3D atual.", 15, Color("#a8c4b0")))

func _page_sounds() -> void:
	_section("Sons de futebol (Freesound, CC0)")
	for e in _items("audio"):
		var st: AudioStream = load(e.arquivo)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10)
		var b := _btn("TOCAR", _play.bind(st, e))
		b.custom_minimum_size = Vector2(120, 56); h.add_child(b)
		var dl := _lbl("%s  (%.1f s)\n%s" % [e.nome, st.get_length() if st else 0.0, e.uso], 17, Color("#d8e6dc"))
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(dl)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		page_box.add_child(h)

# ---------------------------------------------------------------- laço
func _process(dt: float) -> void:
	for a in anim_sprites:
		a[4] += dt
		var fr: int = int(a[4] * a[3]) % int(a[2])
		var at: AtlasTexture = a[1]
		if a[5] == 128: at.region = Rect2((fr % 8) * 128, (fr / 8) * 128, 128, 128)
		else: at.region = Rect2(fr * a[5] + a[6].position.x, a[6].position.y, a[6].size.x, a[6].size.y)
	if cam:
		cam_ang += dt * 0.35
		cam.position = Vector3(sin(cam_ang) * cam_dist, cam_dist * 0.45, cos(cam_ang) * cam_dist)
		cam.look_at(Vector3(0, 0.6, 0))
	foot.text = "FPS %d  |  draw calls %d  |  %d itens no catálogo  |  toque num item para ver autor e licença" % [Engine.get_frames_per_second(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), catalog.size()]

# ---------------------------------------------------------------- modo automático
func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
	print("  captura " + n)

func _scan_refs(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn") or f.ends_with(".tres"):
			var p := dir.path_join(f)
			if FileAccess.get_file_as_string(p).contains("assets/library"): out.append(p)
	for s in d.get_directories():
		if s != "tests": _scan_refs(dir.path_join(s), out)

func _fps_avg(sec: float) -> float:
	var n := 0; var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await get_tree().process_frame; n += 1
	return n / sec

func _run_auto() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(720, 1280))
	print("ASSET HUNTER: validação da biblioteca de futebol")
	_check(catalog.size() > 0, "catálogo carregado", "%d itens" % catalog.size())
	var bad := []; var kinds := {}
	for e in catalog:
		var ok := FileAccess.file_exists(e.arquivo) and ResourceLoader.exists(e.arquivo)
		var r = load(e.arquivo) if ok else null
		if r == null: bad.append(e.arquivo)
		kinds[r.get_class() if r else "nulo"] = kinds.get(r.get_class() if r else "nulo", 0) + 1
		for k in ["autor", "origem", "licenca", "categoria", "uso"]:
			if String(e.get(k, "")) == "": bad.append("%s sem %s" % [e.arquivo, k])
	_check(bad.is_empty(), "todos os itens abrem no Godot 4.7 e têm autor, origem, licença, categoria e uso", str(kinds) if bad.is_empty() else str(bad.slice(0, 5)))
	var ids := {}
	for e in catalog: ids[e.id] = true
	_check(ids.size() == catalog.size(), "IDs únicos")
	var fbad := []
	for e in catalog.filter(func(x): return x.has("quadros")):
		var t: Texture2D = load(e.arquivo)
		if t == null or t.get_width() != int(e.quadros) * 100 or t.get_height() != 103: fbad.append(e.arquivo)
	_check(fbad.is_empty(), "spritesheets com quadros de 100x103 conferidos", "%d folhas" % catalog.filter(func(x): return x.has("quadros")).size())
	var alpha_bad := []
	for e in catalog:
		if String(e.categoria).begins_with("characters") or String(e.categoria).begins_with("stadiums/crowd") or String(e.categoria) in ["football/goalkeeper"]:
			var img: Image = (load(e.arquivo) as Texture2D).get_image()
			if img == null or not img.detect_alpha(): alpha_bad.append(e.arquivo)
	_check(alpha_bad.is_empty(), "sprites de jogadores, torcida e luvas com transparência PNG", str(alpha_bad.slice(0, 3)))
	var lic_files := ["CC0-1.0_legalcode.txt", "Kenney_SportsPack_License.txt", "Soccorpia_ggstudios4.txt", "OpenGameArt_registros.txt", "Freesound_registros.txt"]
	var miss := lic_files.filter(func(f): return not FileAccess.file_exists(LIB + "/_licenses/" + f))
	_check(miss.is_empty(), "cópias e registros de licença presentes", str(miss))
	var forbidden := ["basket", "tennis", "golf", "hockey", "rugby", "baseball", "volley", "american", "jabulani", "brazuca"]
	var hits := []
	for e in catalog:
		var low := (String(e.arquivo) + " " + String(e.nome)).to_lower()
		for w in forbidden:
			if low.contains(w): hits.append(e.arquivo)
	_check(hits.is_empty(), "nenhum item de outro esporte ou de bola de marca", str(hits))
	var refs := []
	_scan_refs("res://scripts", refs); _scan_refs("res://scenes", refs)
	_check(refs.is_empty(), "nenhum script ou cena do jogo usa a biblioteca (sem integração automática)", str(refs))
	var ep := FileAccess.get_file_as_string("res://export_presets.cfg")
	_check(ep.contains("assets/library/*"), "biblioteca fora do APK (exclude_filter)")
	var tot := 0.0
	for e in catalog: tot += float(e.kb)
	_check(tot < 12000.0, "biblioteca leve para Android", "%.1f MB" % (tot / 1024.0))
	# páginas + capturas + desempenho
	var names := ["01_jogadores", "02_bolas_equipamentos", "03_estadio_torcida", "04_modelos3d", "05_gramado", "06_sons"]
	for i in PAGES.size():
		_show(i)
		for k in 12: await get_tree().process_frame
		if i == 3:
			var glbs := (_items("stadiums/models") + _items("football/goals")).filter(func(e): return String(e.formato) == "GLB")
			for g in glbs:
				_load_model(g)
				for k in 20: await get_tree().process_frame
				var fps := await _fps_avg(1.5)
				var tris: int = model_stats.get("tris", 0)
				print("    %s: %d triângulos, abrir %.1f ms, %.0f fps (xvfb)" % [String(g.arquivo).get_file(), tris, model_stats.get("ms", 0.0), fps])
				_check(tris > 0, "modelo 3D carrega com malha: " + String(g.arquivo).get_file(), "%d tri" % tris)
				await _snap("04_modelo_" + String(g.arquivo).get_file().get_basename())
			continue
		if i == 0:
			for a in ANIMS:
				cur_anim = a; _show(0)
				for k in 10: await get_tree().process_frame
				await _snap("01_jogadores_" + a)
			cur_anim = "idle"
			continue
		var fps2 := await _fps_avg(1.0)
		print("    página %s: %.0f fps (xvfb)" % [PAGES[i], fps2])
		await _snap(names[i])
		if i == 1 or i == 2:
			var sc := page_box.get_parent() as ScrollContainer
			sc.scroll_vertical = 100000
			for k in 6: await get_tree().process_frame
			await _snap(names[i] + "_b")
			sc.scroll_vertical = 0
	print("ASSET HUNTER: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
