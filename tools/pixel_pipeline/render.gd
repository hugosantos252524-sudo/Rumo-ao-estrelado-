extends Node
## Renderiza um modelo GLB (Tripo ou outro) em quadros PNG com câmera, luz e tamanho fixos,
## para virar sprite em pixel art (pixelize.py). O modelo é carregado em tempo de execução
## (GLTFDocument), sem precisar do editor. Uso (precisa de tela; no servidor, xvfb-run):
##   godot --path tools/pixel_pipeline -- model=x.glb out=pasta anim=chute frames=8 \
##         angles=0,45,90 size=256 elev=20 light=-45
## Saída: <out>/<anim>_a<ângulo>_f<quadro>.png e <out>/render.json (parâmetros usados).

var opt := {"model": "", "out": "user://render", "anim": "", "frames": "8", "angles": "0",
	"size": "256", "elev": "20", "light": "-45", "margin": "1.15"}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0: opt[a.substr(0, i)] = a.substr(i + 1)
	var err := await _run()
	get_tree().quit(err)

func _run() -> int:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(String(opt.model), st) != OK:
		push_error("não consegui ler o modelo: " + String(opt.model)); return 1
	var model: Node3D = doc.generate_scene(st)
	var size := int(opt.size)
	var vp := SubViewport.new()
	vp.size = Vector2i(size, size)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var turntable := Node3D.new()
	vp.add_child(turntable)
	turntable.add_child(model)
	# luz e ambiente fixos em relação à câmera: todos os ângulos recebem a mesma iluminação
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-50, float(opt.light), 0)
	vp.add_child(key)
	# enquadramento pela caixa do modelo (no quadro 0 da animação)
	var ap: AnimationPlayer = _find_player(model)
	var anim := String(opt.anim)
	if ap and anim != "" and ap.has_animation(anim):
		ap.play(anim); ap.seek(0.0, true); ap.pause()
	await _frames(2)
	var box := _aabb(model)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(box.size.y, maxf(box.size.x, box.size.z)) * float(opt.margin)
	var c := box.get_center()
	var elev := deg_to_rad(float(opt.elev))
	cam.position = c + Vector3(0, sin(elev), cos(elev)) * 10.0
	vp.add_child(cam)
	cam.look_at(c, Vector3.UP)
	cam.current = true
	DirAccess.make_dir_recursive_absolute(String(opt.out))
	var length := ap.get_animation(anim).length if ap and ap.has_animation(anim) else 0.0
	var nframes := maxi(1, int(opt.frames))
	var files := []
	for ang_s in String(opt.angles).split(","):
		turntable.rotation_degrees.y = float(ang_s)
		for f in nframes:
			if length > 0.0:
				ap.seek(length * float(f) / float(nframes), true)
			await _frames(3)
			var img := vp.get_texture().get_image()
			var fn := "%s/%s_a%03d_f%02d.png" % [opt.out, anim if anim != "" else "pose", int(ang_s), f]
			img.save_png(fn)
			files.append(fn.get_file())
	var meta := opt.duplicate()
	meta["files"] = files
	meta["animations"] = Array(ap.get_animation_list()) if ap else []
	meta["godot"] = Engine.get_version_info().string
	var fa := FileAccess.open(String(opt.out) + "/render.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  "))
	print("RENDER OK: %d quadros em %s" % [files.size(), opt.out])
	return 0

func _frames(n: int) -> void:
	for i in n: await RenderingServer.frame_post_draw

func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for ch in n.get_children():
		var r := _find_player(ch)
		if r: return r
	return null

func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
