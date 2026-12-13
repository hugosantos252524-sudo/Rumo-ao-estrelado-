extends Node3D
## Fase 7: tiras de quadros vistos de lado (corrida, caminhada, comemoração) para comparar antes/depois.
var OUT := OS.get_environment("GAIT_OUT")
func _ready() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("#20283a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("#8090b0"); e.ambient_light_energy = 0.8
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0); add_child(sun)
	# chão com faixas a cada 0,5 m para ver o pé escorregar
	for i in 80:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(3, 0.02, 0.5); m.mesh = b
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#2f7d32") if i % 2 == 0 else Color("#3f9a43"); m.material_override = mat
		m.position = Vector3(0, -0.025, -i * 0.5 + 2.0); add_child(m)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.6
	cam.rotation = Vector3(0, deg_to_rad(90), 0); add_child(cam)
	await get_tree().process_frame
	for c in [["corrida", 5.6, 0.6], ["caminha", 1.8, 0.84], ["comemora", 0.0, 2.6]]:
		var r := P3DRig.make({})
		add_child(r)
		r.play(c[0], 0.0)
		var v: float = c[1]
		var dt := 1.0 / 60.0
		for k in 30: r.position.z -= v * dt; r.step(dt)
		var n := 8
		var per := float(c[2]) / n
		for i in n:
			cam.position = Vector3(4.0, 0.9, r.position.z)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [OUT, c[0], i])
			var t := 0.0
			while t < per - 0.0001: r.position.z -= v * dt; r.step(dt); t += dt
		r.queue_free()
		await get_tree().process_frame
	get_tree().quit()
