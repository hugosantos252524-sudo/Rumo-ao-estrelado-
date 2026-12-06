extends Node
## v21.0: capturas da vitrine do herói (tela de criação): as 6 jogadas por estilo em
## vários momentos e a tela de criação real rolada até a vitrine.
## xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/showcase_shots.tscn

const OUT := "user://shots_vitrine"
const STYLES := ["Finalizador", "Velocista", "Armador", "Driblador", "Defensor", "Físico"]
const HEROES := ["M01", "M02", "M03", "M04", "M05"]
var main: Node

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.hugo_tips = false
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	# 1) as seis jogadas, três por captura (cada uma num quadro diferente do ciclo)
	var layer := ColorRect.new()
	layer.color = Color("#0e0709")
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(layer)
	for batch in 2:
		var shows: Array = []
		for i in 3:
			var k: int = batch * 3 + i
			var sc := HeroShowcase.new(HEROES[k % HEROES.size()], STYLES[k], k == 0)
			sc.position = Vector2(30, 40 + i * 410)
			sc.size = Vector2(660, 234)
			layer.add_child(sc)
			shows.append(sc)
		var tk := Time.get_ticks_msec()
		for t in [0.5, 1.1, 1.5, 1.8, 2.2, 2.7, 3.3]:
			while (Time.get_ticks_msec() - tk) / 1000.0 < t:
				await get_tree().process_frame
			await _shot("v%d_%02d" % [batch, int(t * 10)])
		for s in shows: s.queue_free()
	layer.queue_free()
	# 2) a tela de criação de verdade, rolada até a vitrine, trocando de estilo
	main.set_meta("new_slot", 3)
	main.go("creation")
	await get_tree().create_timer(0.6).timeout
	for st in ["Finalizador", "Driblador"]:
		main.current.sty = st
		main.current.refresh()
		await get_tree().process_frame
		var shs: Array = main.current.find_children("*", "HeroShowcase", true, false)
		if shs.size() > 0:
			var sc2: ScrollContainer = main.current.scroll
			sc2.scroll_vertical = int(shs[0].get_global_rect().position.y - sc2.get_global_rect().position.y + sc2.scroll_vertical - 520)
		await get_tree().create_timer(1.6).timeout
		await _shot("criacao_" + st)
	get_tree().quit()

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, tag])
