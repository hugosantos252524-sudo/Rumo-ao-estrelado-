class_name Farewell
extends RefCounted
## Jogo de despedida (v15.5): sequência cinematográfica no estádio lotado antes do legado.
## Entrada → família em campo → homenagem do técnico → mensagem do rival (ou do capitão) →
## o último pênalti da carreira → o estádio canta o seu nome (e a camisa é aposentada se você
## virou ídolo) → OBRIGADO. No fim, a carreira é encerrada e a tela de legado abre.

## Um passo da sequência: espera o jogador escolher uma das opções.
class Step extends Control:
	signal chosen(i: int)

static func _step(main: Node, layer: Control, title: String, text: String, img: Texture2D, opts: Array, accent: Color = UI.GOLD) -> int:
	var st := Step.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(st)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.add_child(center)
	var c := UI.card(accent, Color(0.06, 0.02, 0.03, 0.92))
	c.custom_minimum_size = Vector2(640, 0)
	center.add_child(c)
	var v := UI.vbox(14)
	if img:
		var pt := UI.portrait(img, 170, accent)
		pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(pt)
	var tl := UI.disp(title, 52, accent, HORIZONTAL_ALIGNMENT_CENTER)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tl)
	v.add_child(UI.label(text, UI.FS - 1, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER))
	for i in opts.size():
		var n: int = i
		var b := UI.button(String(opts[i]), func(): st.chosen.emit(n), "gold" if i == 0 else "ghost", 88)
		v.add_child(b)
	c.add_child(v)
	FX.pop_in(c, 0.0, 0.9)
	Motion.shine_once(c, 0.25, 18.0)
	var i: int = await st.chosen
	AudioManager.sfx("click")
	var tw := st.create_tween()
	tw.tween_property(st, "modulate:a", 0.0, 0.18)
	tw.tween_callback(st.queue_free)
	return i

## Roda a despedida inteira. `done` é chamado no fim (abre o legado).
static func play(main: Node, s: Dictionary, done: Callable = Callable()) -> void:
	var host: Control = main.overlay
	var layer := Control.new()
	layer.name = "Farewell"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(layer)
	var bg := TextureRect.new()
	bg.texture = Assets.bg("menu_estadio")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.55, 0.45, 0.5)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	Motion.stadium_beams(layer)
	AudioManager.set_context("festa")
	var nick := String(s.nick)
	var club := String(s.club)
	var fans := 40 + int(clampf(float(s.pop), 0, 100) * 0.5)
	var vp: Vector2 = host.size
	# 1) entrada
	Motion.rays(layer, Vector2(vp.x / 2, vp.y * 0.3), vp.x * 1.4, UI.GOLD, -1.0, 0.35, 14.0)
	await _step(main, layer, "JOGO DE DESPEDIDA", "%s x Amigos de %s\nEstádio lotado: %d mil torcedores vieram se despedir." % [club, nick, fans],
		Assets.hero_face(s.hero, "feliz"), ["ENTRAR EM CAMPO"])
	FX.confetti(layer, Vector2(vp.x / 2, vp.y * 0.3), 90)
	AudioManager.sfx("goal")
	# 2) família
	var fam_img: Texture2D = null
	var fam_txt := ""
	if s.has("love") and LoveSys.has_partner(s):
		var gid := LoveSys.partner_id(s)
		fam_img = Assets.girl(gid, "apaixonada")
		var kids: Array = s.get("vida", {}).get("kids", [])
		fam_txt = "%s entra em campo com você%s. A arquibancada aplaude de pé." % [LoveSys.name_of(s, gid), (" e %s" % ", ".join(kids.map(func(k): return String(k.n)))) if kids.size() > 0 else ""]
	else:
		fam_img = Assets.life_icon("mae")
		fam_txt = "Seus pais assistem da tribuna. Sua mãe não segura as lágrimas."
	await _step(main, layer, "FAMÍLIA EM CAMPO", fam_txt, fam_img, ["ACENAR PARA A TORCIDA"], Color("#ff5f7a"))
	# 3) técnico
	var tr := LegacySys.tier(LegacySys.score(s))
	var coach_q: String = {"LENDA MUNDIAL": "\"Treinei muitos craques. Nenhum como você. O futebol vai sentir a sua falta.\"",
		"ÍDOLO ETERNO": "\"Você virou parte da história deste clube. Obrigado por cada treino.\"",
		"GRANDE CRAQUE": "\"Que carreira, garoto. Você honrou cada camisa que vestiu.\""}.get(tr, "\"Você deu tudo em campo. É disso que o torcedor lembra.\"")
	await _step(main, layer, "HOMENAGEM DO TÉCNICO", coach_q, Assets.npc("coach", "feliz"), ["AGRADECER"])
	# 4) rival (ou capitão)
	if s.has("rv"):
		await _step(main, layer, "MENSAGEM DO RIVAL", "%s manda um vídeo: \"Você me fez melhor. Foi uma honra disputar cada lance contigo.\"" % String(s.rv.n),
			Assets.rival_img(int(s.rv.id)), ["RESPONDER COM UM ABRAÇO"], UI.RED)
	else:
		await _step(main, layer, "O CAPITÃO", "\"O vestiário não vai ser o mesmo sem você.\"", Assets.npc("cap", "determinado"), ["ABRAÇAR O GRUPO"])
	# 5) o último pênalti da carreira
	Motion.tension(layer, 2.4, UI.GOLD)
	var pick := await _step(main, layer, "89' · PÊNALTI!", "O juiz marca pênalti e o estádio inteiro pede: é seu. O último chute da carreira.",
		Assets.fx("penalti"), ["BATER NO CANTO", "CAVADINHA", "BATER FORTE NO MEIO", "DEIXAR O GAROTO DA BASE BATER"], UI.RED)
	var scored := false
	var res_t := ""
	var p: float = [0.85, 0.7, 0.8, 0.0][pick]
	if pick == 3:
		res_t = "Você entrega a bola para o menino da base. Ele marca, corre e pula no seu colo. O estádio vem abaixo."
	elif GameManager.rng.randf() < p:
		scored = true
		res_t = "GOL! O último gol da carreira. Você corre para a torcida e beija o escudo."
	else:
		res_t = "O goleiro defende... e mesmo assim o estádio inteiro aplaude de pé."
	var sc := [3 + (1 if scored or pick == 3 else 0), 2 + GameManager.rng.randi_range(0, 1)]
	if scored or pick == 3:
		FX.banner(layer, "GOOOL!", UI.RED, "despedida de %s" % nick, 0.8, Assets.hero_face(s.hero, "comemorando"))
		FX.confetti(layer, Vector2(vp.x / 2, vp.y * 0.42), 100, [UI.GOLD, Color.WHITE, UI.RED])
		AudioManager.sfx("goal")
		await layer.get_tree().create_timer(1.6).timeout
	else:
		AudioManager.sfx("ooh")
	await _step(main, layer, "%s %d x %d AMIGOS" % [club.to_upper(), sc[0], sc[1]], res_t, Assets.hero_face(s.hero, "comemorando" if scored else "feliz"), ["CONTINUAR"])
	# 6) o canto e a camisa
	var shirt := LegacySys.number_retired(s)
	var cant := "Aos 90 minutos o estádio inteiro canta: \"%s! %s!\"" % [nick.to_upper(), nick.to_upper()]
	if shirt:
		cant += "\n\nO presidente entra em campo com uma moldura: o %s aposenta a camisa %d. Ninguém mais vai usá-la." % [club, int(s.num)]
	Motion.flare(layer, Vector2(vp.x * 0.3, vp.y * 0.25), Color.WHITE, 260, 0.5)
	Motion.flare(layer, Vector2(vp.x * 0.7, vp.y * 0.2), Color.WHITE, 220, 0.5)
	AudioManager.sfx("shutter")
	await _step(main, layer, "CAMISA %d APOSENTADA" % int(s.num) if shirt else "O ESTÁDIO CANTA", cant, Assets.npc("pres", "feliz") if shirt else Assets.hero_face(s.hero, "feliz"), ["DESPEDIR-SE"])
	# 7) obrigado
	LegacySys.finish_farewell(s, scored, sc)
	GameManager.save_now()
	Motion.rays(layer, Vector2(vp.x / 2, vp.y * 0.42), vp.x * 1.6, UI.GOLD, 3.0, 0.55, 16.0)
	FX.banner(layer, "OBRIGADO, %s!" % nick.to_upper(), UI.GOLD, "fim de uma carreira", 1.6)
	FX.confetti(layer, Vector2(vp.x / 2, vp.y * 0.35), 120, [UI.GOLD, Color.WHITE, UI.RED])
	AudioManager.sfx("fanfare")
	await layer.get_tree().create_timer(2.6).timeout
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)
	if done.is_valid(): done.call()
