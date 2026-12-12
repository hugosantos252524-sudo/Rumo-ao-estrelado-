extends Node
## v22.9: filma as animações do boneco 3D quadro a quadro (folha de conferência visual).
## Grava em user://anim_strip/<anim>_<n>.png. Não toca em saves nem em configurações.

const ANIMS := ["idle", "caminha", "corrida", "sprint", "giro", "pula", "chute", "passe", "drible",
	"comemora", "vitoria", "lamento", "alonga", "pose"]
const FRAMES := 16

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://anim_strip")
	var vp := SubViewport.new()
	vp.size = Vector2i(240, 300)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#1b2233")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(1.25, 1.2, -1.75)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.88, 0))
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 6)
	floor_m.mesh = pm
	vp.add_child(floor_m)
	var rig := P3DRig.make({"number": "8"})
	vp.add_child(rig)
	var lk := PlayerLook.defaults()
	rig.apply_look(lk)
	var t0 := Time.get_ticks_msec()
	var made := 0
	for a in ANIMS:
		if not rig.ap.has_animation(a):
			print("ANIM_STRIP falta ", a)
			continue
		var anim := rig.ap.get_animation(a)
		rig.play(a, 0.0)
		for f in FRAMES:
			var t := anim.length * float(f) / float(FRAMES if anim.loop_mode != Animation.LOOP_NONE else FRAMES - 1)
			rig.ap.seek(t, true)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("user://anim_strip/%s_%d.png" % [a, f])
			made += 1
	var keys := 0
	var anim_i := rig.ap.get_animation("corrida")
	for tr in anim_i.get_track_count(): keys += anim_i.track_get_key_count(tr)
	# biblioteca compartilhada: dois bonecos de linha usam a mesma
	var r2 := P3DRig.make({})
	var shared := r2.ap.get_animation_library("") == rig.ap.get_animation_library("")
	r2.free()
	print("ANIM_STRIP quadros=%d chaves_corrida=%d compartilhada=%s em %dms" % [made, keys, str(shared), Time.get_ticks_msec() - t0])
	get_tree().quit()
