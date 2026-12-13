extends Node3D
## Fase 8: fotos do goleiro, do árbitro e da bola (antes/depois), fundo neutro.
var OUT := OS.get_environment("KIT_OUT")
func _ready() -> void:
	get_tree().create_timer(40.0).timeout.connect(func(): get_tree().quit())
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("#2a3448")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("#8090b0"); e.ambient_light_energy = 0.9
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-25), 0); add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#3a8a3e"); g.material_override = gm; add_child(g)
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	var lab = load("res://scripts/labs/pixel3d_stadium_lab.gd")
	var gk := P3DRig.make({"shirt": Color("#e8a020"), "shorts": Color("#202020"), "gloves": Color("#2e9e4f")}, true)
	gk.position = Vector3(-0.8, 0, 0); gk.rotation.y = PI + 0.35; add_child(gk)
	var rf := P3DRig.make(lab.REF_KIT, false)
	rf.position = Vector3(0.8, 0, 0); rf.rotation.y = PI - 0.35; add_child(rf)
	for r in [gk, rf]: r.step(0.0)
	cam.position = Vector3(0, 1.1, 4.6); cam.look_at(Vector3(0, 0.9, 0))
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/corpo.png")
	# luvas de perto
	cam.position = Vector3(-0.8, 1.0, 1.6); cam.look_at(Vector3(-0.8, 0.85, 0))
	for i in 2: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/goleiro.png")
	cam.position = Vector3(0.8, 1.25, 1.4); cam.look_at(Vector3(0.8, 1.15, 0))
	for i in 2: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/arbitro.png")
	var b := P3DBall.new(); add_child(b); b.position = Vector3(0, 0.14, 2.0)
	b.mesh.rotation = Vector3(0.5, 0.7, 0)
	cam.position = Vector3(0, 0.42, 2.75); cam.look_at(Vector3(0, 0.14, 2.0))
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/bola.png")
	get_tree().quit()
