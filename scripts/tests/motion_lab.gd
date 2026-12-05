extends Control
## Laboratório de movimento: dispara cada efeito do Motion/FX, fotografa e confere que tudo
## some sozinho (sem vazar nós). Erros de shader aparecem na saída como "SHADER ERROR".
##   xvfb-run godot --path . res://scenes/tests/motion_lab.tscn
const OUT := "user://motionlab"
var fails := 0

func ok(c: bool, n: String, extra: String = "") -> void:
	if not c: fails += 1
	print(("  OK   " if c else "  FAIL ") + n + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(OUT)
	SaveManager.settings.anim = "full"
	SaveManager.settings.bg_fx = true
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	await get_tree().process_frame
	var base := get_child_count()
	var c := Vector2(size.x / 2, size.y * 0.42)
	# 1) fundo + brilho em painel + holográfico + brilho em imagem
	Motion.stadium_beams(self)
	var card := UI.card(UI.GOLD, Color("#1a0f05"))
	card.custom_minimum_size = Vector2(420, 260)
	card.position = Vector2(150, 160)
	card.size = Vector2(420, 260)
	add_child(card)
	card.add_child(UI.disp("CARD LENDÁRIO", 48, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	Motion.foil(card, 0.28)
	Motion.shine(card, 1.2, 0.5)
	var logo := UI.tex(Assets.tex("res://assets/ui/logo_mobile.png"), Vector2(360, 150))
	logo.position = Vector2(180, 480)
	logo.size = Vector2(360, 150)
	add_child(logo)
	Motion.shine_tex(logo, 1.2, 0.8)
	var cta := UI.button("AVANÇAR PARA O PRÓXIMO DIA", func(): pass, "primary", 96)
	cta.position = Vector2(60, 700)
	cta.size = Vector2(600, 96)
	add_child(cta)
	Motion.glow_pulse(cta)
	await _shot("01_fundo_brilho_holo", 0.75)
	await _shot("01b_fundo_brilho_holo", 0.5)
	for n in [card, logo, cta]: n.queue_free()
	# 2) raios + estrelas + onda + flash
	Motion.rays(self, c, 640, UI.GOLD, 2.0)
	Motion.burst(self, c, UI.GOLD, 24)
	Motion.ring(self, c, UI.GOLD, 420)
	Motion.flare(self, c + Vector2(120, -80), Color.WHITE, 320)
	FX.sparkle(self, c + Vector2(-160, 60), UI.GREEN)
	await _shot("02_raios_estrelas", 0.25)
	# 3) linhas de velocidade + tensão
	Motion.speedlines(self, 1.2)
	Motion.tension(self, 1.4)
	await _shot("03_velocidade_tensao", 0.45)
	# 4) faixa GOOOL! com raios + confete
	FX.banner(self, "GOOOL!", UI.RED, "Léo, de cabeça", 0.9)
	FX.confetti(self, c, 90)
	await _shot("04_banner_gol", 0.5)
	# 5) tarja de lance (lower third) + placar virando
	Motion.lower_third(self, "GOL · 67'", "Léo · 2º gol na partida", UI.GREEN, Assets.icon("bola"), 1.2)
	var sc := UI.disp("1 - 0", 90, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	sc.position = Vector2(210, 1000)
	sc.size = Vector2(300, 110)
	add_child(sc)
	Motion.flip(sc, "2 - 0", UI.GREEN)
	await _shot("05_tarja_placar", 0.5)
	sc.queue_free()
	# 6) stinger (transição de transmissão)
	var covered := [false]
	Motion.stinger(self, func(): covered[0] = true)
	await _shot("06a_stinger_entrando", 0.12)
	await _shot("06b_stinger_coberto", 0.3)
	await _shot("06c_stinger_saindo", 0.18)
	await get_tree().create_timer(2.6).timeout
	ok(covered[0], "stinger chama a troca de tela no meio (tela coberta)")
	# tudo o que é de um tiro sumiu (fica só o fundo animado, que é permanente)
	var left: Array = get_children().slice(base).filter(func(n): return not n.is_queued_for_deletion() and n.name != "Beams")
	ok(left.is_empty(), "efeitos de um tiro somem sozinhos", str(left.map(func(n): return n.name)))
	# modo reduzido: sem stinger chamativo, sem linhas de velocidade, sem brilho em loop
	SaveManager.settings.anim = "reduced"
	var n0 := get_child_count()
	Motion.speedlines(self)
	var tmp := Panel.new()
	add_child(tmp)
	Motion.shine(tmp)
	ok(get_child_count() == n0 + 1 and tmp.get_child_count() == 0, "animações reduzidas: sem linhas de velocidade e sem brilho em loop")
	var cov2 := [false]
	Motion.stinger(self, func(): cov2[0] = true)
	await get_tree().create_timer(0.5).timeout
	ok(cov2[0], "animações reduzidas: a troca de tela continua acontecendo (só sem as faixas)")
	SaveManager.settings.anim = "full"
	print("\nMOTION: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _shot(n: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
