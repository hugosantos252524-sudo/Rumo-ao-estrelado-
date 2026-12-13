extends Node3D
## Fase 9: fotos das comemorações novas (frente e 3/4) e da rede estufando.
var OUT := OS.get_environment("CEL_OUT")
func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func(): get_tree().quit())
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("#2a3448")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("#8090b0"); e.ambient_light_energy = 0.9
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-25), 0); add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#3a8a3e"); g.material_override = gm; add_child(g)
	var cam := Camera3D.new(); cam.fov = 34; add_child(cam)
	var names := ["joelhos", "cruza_bracos", "aponta"]
	var rigs := []
	for i in names.size():
		var r := P3DRig.make({"shirt": Color("#c8102e"), "shorts": Color("#ffffff"), "number": "10"})
		r.position = Vector3((i - 1) * 1.6, 0, 0); r.rotation.y = PI + (i - 1) * -0.25
		add_child(r); r.play(names[i], 0.0); r.step(0.0)
		for k in 30: r.step(1.0 / 30.0)
		rigs.append(r)
	cam.position = Vector3(0, 1.2, 5.6); cam.look_at(Vector3(0, 0.75, 0))
	for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/frente.png")
	cam.position = Vector3(4.2, 1.4, 3.6); cam.look_at(Vector3(0, 0.6, 0))
	for k in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/lado.png")
	get_tree().quit()
