extends Control
## Laboratório do goleiro (v17.5): fotos do goleiro do campo e da disputa de pênaltis em pé,
## no meio do salto e no salto completo.  xvfb-run godot --path . res://scenes/tests/keeper_lab.tscn
const OUT := "user://keeperlab"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	size = Vector2(720, 1280)
	var bg := ColorRect.new()
	bg.color = Color("#0b0709")
	bg.size = size
	add_child(bg)
	var pv := PitchView.new()
	pv.position = Vector2(20, 20)
	pv.size = Vector2(680, 420)
	pv.custom_minimum_size = pv.size
	add_child(pv)
	pv.setup("shot", true)
	pv.zoom = 1.6
	var so := Shootout.new()
	so.position = Vector2(40, 470)
	add_child(so)
	for st in [[0.0, 0.0, 0.0, "1_em_pe"], [0.5, 0.45, 0.6, "2_saltando"], [1.0, 1.0, 0.9, "3_voando"], [-1.0, -1.0, 0.0, "4_no_chao"]]:
		pv.kd = st[0]
		pv.queue_redraw()
		so.queue_redraw()
		so.keeper_dive = st[1]
		so.keeper_x = 0.5 + st[1] * 0.3
		so.keeper_up = st[2]
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, st[3]])
	pv.kd = 0.0
	pv.replay("shot", true, true)
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/5_replay.png" % OUT)
	await get_tree().create_timer(2.0).timeout
	print("KEEPER LAB ok")
	get_tree().quit()
