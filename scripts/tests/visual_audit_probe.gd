extends Node
## Visual Upgrade 2.0, Fase 1 (auditoria): fotografa e mede o jogador 3D original (P3DRig) sem alterar nada do jogo.
## Uso: xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/visual_audit_probe.tscn -- out=/pasta
## Fotos: giro (frente, 3/4, lado, costas), com e sem sombra, dia/tarde/noite, animações. Medidas: peças,
## materiais, triângulos, animações e a velocidade "natural" de cada passada (para conferir o deslizamento dos pés).

var OUT := "user://visual_audit"
var stage: LoadingStage3D
var hero: P3DRig

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with(k + "="): return String(a).substr(k.length() + 1)
	return d

func _snap(n: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

func _cam(yaw_deg: float, dist := 6.8, h := 1.05, look_y := 0.95) -> void:
	var a := deg_to_rad(yaw_deg)
	var c := hero.global_position + Vector3(0, look_y, 0)
	# o boneco olha para +Z (girado como na tela de carregamento): yaw 0 = câmera na frente dele
	stage.cam.global_position = c + Vector3(sin(a) * dist, h - look_y + 0.15, cos(a) * dist)
	stage.cam.look_at(c, Vector3.UP)
	var kl: Node3D = stage.key_light
	if kl is OmniLight3D:   # luzes pontuais seguem o jogador como em step()
		stage.key_light.global_position = hero.global_position + Vector3(2.4, 2.6, -1.6)
		stage.rim_light.global_position = hero.global_position + Vector3(-1.6, 2.2, 1.8)

func _pose(anim: String, t: float) -> void:
	hero.play(anim, 0.0)
	hero.ap.seek(t, true)
	hero.ap.advance(0.0)

func _ready() -> void:
	OUT = _arg("out", OUT)
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(720, 1280))
	var ui := Control.new()
	ui.position = Vector2.ZERO
	ui.size = Vector2(720, 1280)
	add_child(ui)
	stage = LoadingStage3D.new()
	ui.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	await get_tree().process_frame
	print("VISUAL_AUDIT palco %s, viewport interno %s" % [stage.size, stage.sv.size])
	stage.set_process(false)
	hero = stage.hero
	if _arg("palco", "") != "":
		await _stage_run()
		return
	hero.position = Vector3(0, 0, 14)
	hero.rotation = Vector3(0, PI, 0)   # como na tela de carregamento: de frente para +Z
	stage.ball.place(Vector3(-0.32, P3DBall.R, 14.45))
	_report()
	# 1) giro com a luz da tela de carregamento (noite)
	_pose("idle", 0.0)
	for yaw in [0.0, 35.0, 90.0, 180.0]:
		_cam(yaw)
		await _snap("giro_%03d" % int(yaw))
	_cam(0.0, 2.4, 1.55, 1.45)
	await _snap("rosto_noite")
	# 2) mesma pose sem a sombra do refletor: a mancha escura da coxa some?
	_cam(0.0, 3.4, 0.9, 0.75)
	await _snap("coxa_com_sombra")
	stage.world.sun.shadow_enabled = false
	await _snap("coxa_sem_sombra")
	stage.key_light.visible = false
	await _snap("coxa_sem_luz_chave")
	stage.key_light.visible = true
	stage.rim_light.visible = false
	await _snap("coxa_sem_recorte")
	stage.rim_light.visible = true
	stage.world.sun.shadow_enabled = true
	# 3) horários
	for tm in ["dia", "tarde", "noite"]:
		var a: Dictionary = stage.world.atmos.duplicate()
		a.time = tm
		stage.world.set_atmosphere(a)
		_cam(25.0, 8.0, 1.2, 0.9)
		await _snap("luz_%s" % tm)
	# 4) animações (quadros-chave)
	var shots := [["caminha", 0.0], ["caminha", 0.28], ["corrida", 0.0], ["corrida", 0.15], ["sprint", 0.0],
		["chute", 0.14], ["chute", P3DRig.KICK_HIT], ["chute", 0.42], ["drible", 0.18], ["passe", 0.3], ["comemora", 0.3], ["lamento", 0.9]]
	for s in shots:
		_pose(String(s[0]), float(s[1]))
		_cam(90.0, 6.8, 1.0, 0.85)
		await _snap("anim_%s_%03d" % [s[0], int(float(s[1]) * 100)])
	print("VISUAL_AUDIT fim, fotos em ", ProjectSettings.globalize_path(OUT))
	get_tree().quit(0)

func _report() -> void:
	var meshes := 0
	var tris := 0
	var mats := {}
	for role in hero.roles:
		for mi in hero.roles[role]:
			meshes += 1
			tris += 12
			mats[(mi as MeshInstance3D).material_override] = true
	print("VISUAL_AUDIT peças=%d triângulos≈%d materiais=%d papéis=%s" % [meshes, tris, mats.size(), str(hero.roles.keys())])
	var names := hero.ap.get_animation_list()
	print("VISUAL_AUDIT animações=%d: %s" % [names.size(), ", ".join(names)])
	for k in ["rendering/shading/overrides/force_vertex_shading", "rendering/shading/overrides/force_lambert_over_burley", "rendering/lights_and_shadows/directional_shadow/size", "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"]:
		print("VISUAL_AUDIT config %s = %s" % [k, str(ProjectSettings.get_setting(k))])
	print("VISUAL_AUDIT escala=%.3f altura_quadril=%.2f" % [hero.scale.x, P3DRig.HIPS_Y])
	# velocidade natural de cada passada: velocidade do pé de apoio em relação ao corpo (pé mais baixo)
	for an in ["caminha", "corrida", "sprint", "drible"]:
		var a: Animation = hero.ap.get_animation(an)
		var n := 120
		var dt := a.length / n
		var sum := 0.0
		var cnt := 0
		var prev := {}
		for i in n + 1:
			hero.play(an, 0.0)
			hero.ap.seek(i * dt, true)
			hero.ap.advance(0.0)
			var feet := {}
			for s in ["l", "r"]:
				var sh: Node3D = hero.j["shin_" + s]
				feet[s] = hero.to_local(sh.global_transform * Vector3(0, -0.38, -0.05))
			var low := "l" if feet.l.y < feet.r.y else "r"
			if prev.has(low) and absf(feet[low].y - minf(feet.l.y, feet.r.y)) < 0.001:
				var v: float = (feet[low].z - prev[low].z) / dt   # + = pé indo para trás (o boneco olha para -Z)
				sum += v
				cnt += 1
			prev = feet
		print("VISUAL_AUDIT passada %s: ciclo %.2f s, pé de apoio a %+.2f m/s em relação ao corpo (+ = para trás)" % [an, a.length, sum / maxf(1, cnt)])

## Modo palco=1: a tela de carregamento rodando de verdade (step), com recorte no jogador.
## Em cada instante tira duas fotos: com a sombra do refletor e sem ela.
func _stage_run() -> void:
	var marks := [0.6, 1.4, 2.6, 3.6, 4.6, 5.2, 6.9, 7.6, 8.6]
	var dt := 1.0 / 60.0
	var mi := 0
	while mi < marks.size():
		stage.step(dt)
		if stage.t >= float(marks[mi]):
			await _snap("palco_%02d_sombra" % int(float(marks[mi]) * 10))
			stage.world.sun.shadow_enabled = false
			await _snap("palco_%02d_sem" % int(float(marks[mi]) * 10))
			stage.world.sun.shadow_enabled = true
			mi += 1
	print("VISUAL_AUDIT palco fim")
	get_tree().quit(0)
