extends Node
## Gera um boneco de teste (jogador simples, com hierarquia de articulações e animações
## "idle" e "chute") e exporta como GLB, o mesmo formato que o Tripo entrega.
## Serve só para validar o pipeline sem gastar créditos. Uso:
##   godot --headless --path tools/pixel_pipeline res://make_test_model.tscn -- out=/caminho/teste.glb

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

func _part(parent: Node3D, nm: String, mesh: Mesh, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(c)
	parent.add_child(mi)
	return mi

func _pivot(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = nm
	p.position = pos
	parent.add_child(p)
	return p

func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c

func _ready() -> void:
	var out := "user://teste.glb"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	var skin := Color(0.85, 0.62, 0.45)
	var shirt := Color(0.80, 0.12, 0.15)
	var shorts := Color(0.95, 0.95, 0.95)
	var sock := Color(0.80, 0.12, 0.15)
	var boot := Color(0.1, 0.1, 0.1)
	var root := Node3D.new()
	root.name = "Jogador"
	var hips := _pivot(root, "hips", Vector3(0, 0.95, 0))
	_part(hips, "shorts", BoxMesh.new(), Vector3(0, -0.05, 0), shorts).scale = Vector3(0.36, 0.2, 0.22)
	var chest := _pivot(hips, "spine", Vector3(0, 0.05, 0))
	_part(chest, "torso", BoxMesh.new(), Vector3(0, 0.25, 0), shirt).scale = Vector3(0.4, 0.45, 0.22)
	var head := _pivot(chest, "head", Vector3(0, 0.5, 0))
	var hm := SphereMesh.new(); hm.radius = 0.13; hm.height = 0.28
	_part(head, "face", hm, Vector3(0, 0.12, 0), skin)
	var hair := SphereMesh.new(); hair.radius = 0.135; hair.height = 0.16
	_part(head, "hair", hair, Vector3(0, 0.2, -0.01), Color(0.15, 0.1, 0.07))
	var limbs := {}
	for side in [["l", -1.0], ["r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var arm := _pivot(chest, "arm_" + s, Vector3(0.25 * x, 0.45, 0))
		_part(arm, "sleeve_" + s, _cap(0.06, 0.22), Vector3(0, -0.09, 0), shirt)
		_part(arm, "forearm_" + s, _cap(0.05, 0.3), Vector3(0, -0.3, 0), skin)
		var leg := _pivot(hips, "leg_" + s, Vector3(0.1 * x, -0.12, 0))
		_part(leg, "thigh_" + s, _cap(0.075, 0.38), Vector3(0, -0.17, 0), skin)
		var shin := _pivot(leg, "shin_" + s, Vector3(0, -0.38, 0))
		_part(shin, "sock_" + s, _cap(0.065, 0.36), Vector3(0, -0.17, 0), sock)
		_part(shin, "boot_" + s, BoxMesh.new(), Vector3(0, -0.36, 0.05), boot).scale = Vector3(0.11, 0.08, 0.22)
		limbs[s] = {"arm": arm, "leg": leg, "shin": shin}
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _idle())
	lib.add_animation("chute", _kick())
	ap.add_animation_library("", lib)
	add_child(root)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_scene(root, st)
	if err == OK: err = doc.write_to_filesystem(st, out)
	print("GLB: ", out, " err=", err)
	get_tree().quit(0 if err == OK else 1)

func _rot_track(a: Animation, path: String, keys: Array) -> void:
	var t := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(t, NodePath(path))
	for k in keys:
		a.rotation_track_insert_key(t, k[0], Quaternion.from_euler(k[1]))

func _idle() -> Animation:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, NodePath("hips"))
	a.position_track_insert_key(t, 0.0, Vector3(0, 0.95, 0))
	a.position_track_insert_key(t, 0.5, Vector3(0, 0.93, 0))
	a.position_track_insert_key(t, 1.0, Vector3(0, 0.95, 0))
	_rot_track(a, "hips/spine/arm_l", [[0.0, Vector3(0, 0, -0.08)], [0.5, Vector3(0, 0, -0.12)], [1.0, Vector3(0, 0, -0.08)]])
	_rot_track(a, "hips/spine/arm_r", [[0.0, Vector3(0, 0, 0.08)], [0.5, Vector3(0, 0, 0.12)], [1.0, Vector3(0, 0, 0.08)]])
	return a

func _kick() -> Animation:
	var a := Animation.new()
	a.length = 0.8
	# perna direita: recua, chuta e volta; braços equilibram
	_rot_track(a, "hips/leg_r", [[0.0, Vector3(0, 0, 0)], [0.25, Vector3(0.7, 0, 0)], [0.45, Vector3(-1.2, 0, 0)], [0.8, Vector3(0, 0, 0)]])
	_rot_track(a, "hips/leg_r/shin_r", [[0.0, Vector3(0, 0, 0)], [0.25, Vector3(1.3, 0, 0)], [0.45, Vector3(0.1, 0, 0)], [0.8, Vector3(0, 0, 0)]])
	_rot_track(a, "hips/spine/arm_l", [[0.0, Vector3(0, 0, -0.1)], [0.45, Vector3(-0.9, 0, -0.6)], [0.8, Vector3(0, 0, -0.1)]])
	_rot_track(a, "hips/spine/arm_r", [[0.0, Vector3(0, 0, 0.1)], [0.45, Vector3(0.7, 0, 0.5)], [0.8, Vector3(0, 0, 0.1)]])
	_rot_track(a, "hips/spine", [[0.0, Vector3(0, 0, 0)], [0.45, Vector3(-0.25, 0, 0)], [0.8, Vector3(0, 0, 0)]])
	return a
