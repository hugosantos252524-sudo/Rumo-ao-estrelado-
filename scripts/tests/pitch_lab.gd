extends Control
## Laboratório do minicampo: monta o jogo corrido em cada clima, dispara um gol e fotografa.
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/pitch_lab.tscn
const OUT := "user://pitchlab"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	for cfg in [["sol", false], ["sol", true], ["chuva", false], ["nublado", false]]:
		var pv := PitchView.new()
		pv.custom_minimum_size = Vector2(0, 420)
		pv.position = Vector2(20, 300)
		pv.size = Vector2(680, 420)
		add_child(pv)
		await get_tree().process_frame
		pv.live_start("Atacante", [Color("#c4182c"), Color("#0b0709")], [Color("#f2f2f2"), Color("#2f6fd6")], 0.55)
		pv.set_weather(String(cfg[0]), bool(cfg[1]))
		pv.kickoff(0)
		pv.free_play = true
		await get_tree().create_timer(2.0).timeout
		await _shot("%s%s" % [cfg[0], "_noite" if cfg[1] else ""])
		if cfg[0] == "sol" and not cfg[1]:
			pv.goal_anim(0)
			await get_tree().create_timer(1.05).timeout
			await _shot("gol_comemoracao")
		pv.queue_free()
		await get_tree().process_frame
	print("PITCHLAB ok")
	get_tree().quit()

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
