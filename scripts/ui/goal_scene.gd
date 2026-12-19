class_name GoalScene
extends Control
## Cena do gol (v18.0): pequena cinemática de ~3 s quando VOCÊ marca (ou dá a assistência).
##   Plano 1 (0,0–0,9 s): close na rede: a bola entra com rastro, a rede estufa, flash e tremor.
##   Plano 2 (0,9–2,6 s): o estádio (zoom lento + flashes dos fotógrafos), o corpo do herói entra
##     correndo com linhas de velocidade, close do rosto comemorando, "GOOOL!" e a tarja do minuto.
##   Plano 3 (2,6–3,1 s): corte em diagonal vermelho e a cena sai.
## Faixas de cinema o tempo todo. Toque em qualquer lugar pula. `play()` devolve quando termina.

signal finished

## Close na rede (v19.3, refeito): estádio à noite ao fundo (torcida na cor do time, flashes de
## celular, refletores e placa de LED), gramado em perspectiva, gol com profundidade (rede do
## fundo, laterais e teto), a bola grande vindo da câmera com rastro, a rede afundando onde ela
## bate e ondulando depois, respingos de grama/água e tremor.
class NetShot extends Control:
	var bulge := 0.0          # 0..1: a rede estufando
	var ball_t := 0.0         # 0..1: trajeto da bola
	var flash := 0.0
	var shake := 0.0
	var team := Color("#c41e3a")
	var kd := 0.0             # v19.4: goleiro adversário se jogando (-1 esquerda .. 0 em pé)
	var _since := -1.0
	var _tt := 0.0
	var _crowd: Texture2D
	var _glow: Texture2D
	var _keeper: HeroAnim
	const DIVE_FRAME := 1
	var _top: Control
	var _g: Dictionary = {}
	func _ready() -> void:
		_crowd = Assets.tex("res://assets/fx/crowd_strip.webp")
		_glow = Assets.tex("res://assets/fx/p/flare.webp")
		if HeroAnim.available():
			_keeper = HeroAnim.make("M03", [Color("#ffcc33"), Color("#151515")], "frente", 1.0)
			_keeper.set_anchors_preset(Control.PRESET_FULL_RECT)
			_keeper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_keeper.shadow = false
			_keeper.set_number(false)
			add_child(_keeper)
			_top = Control.new()
			_top.set_anchors_preset(Control.PRESET_FULL_RECT)
			_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_top.draw.connect(func(): _front(_top))
			add_child(_top)
	func _process(d: float) -> void:
		_tt += d
		if _top: _top.queue_redraw()
		if bulge > 0.01 and _since < 0.0: _since = 0.0
		elif _since >= 0.0: _since += d
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 12.0
		var hz := h * 0.34
		# céu noturno e torcida
		draw_rect(Rect2(0, 0, w, hz), Color("#060a14"))
		for i in 6:
			draw_rect(Rect2(0, hz * 0.18 + i * hz * 0.03, w, hz * 0.03 + 1), Color(team.darkened(0.6), 0.05 * i))
		var cr := Rect2(Vector2(-20, hz * 0.4) + off * 0.4, Vector2(w + 40, hz * 0.52))
		if _crowd: draw_texture_rect(_crowd, cr, true, team.lerp(Color.WHITE, 0.4).darkened(0.25))
		var bk := floorf(_tt * 8.0)
		for k in 16:
			var hx := fposmod(sin((k + bk * 13.0) * 12.9898) * 43758.5453, 1.0)
			var hy := fposmod(sin((k + bk * 7.0) * 78.233) * 12345.678, 1.0)
			draw_circle(Vector2(hx * w, cr.position.y + hy * cr.size.y), 2.5 + 2.0 * hy, Color(1, 1, 0.92, 0.8))
		if _glow:
			for x in [w * 0.1, w * 0.9]:
				draw_texture_rect(_glow, Rect2(Vector2(x, hz * 0.12) - Vector2(140, 140), Vector2(280, 280)), false, Color(1, 0.95, 0.8, 0.55))
		# placa de LED (passa a cor do time)
		var led := Rect2(0, hz - h * 0.035, w, h * 0.035)
		draw_rect(led, Color("#0a0a0a"))
		var seg := w / 6.0
		var sh := fmod(_tt * 260.0, seg * 2.0)
		for i in 9:
			var x0 := -seg * 2.0 + i * seg + sh
			draw_rect(Rect2(x0 + 4, led.position.y + 4, seg - 8, led.size.y - 8), team if i % 2 == 0 else Color(1, 0.84, 0.3))
		draw_rect(Rect2(0, led.position.y, w, 2), Color(1, 1, 1, 0.25))
		# gramado em perspectiva (faixas que crescem para perto)
		for i in 12:
			var a := float(i) / 12.0
			var b := float(i + 1) / 12.0
			var y0 := hz + (h - hz) * a * a
			var y1 := hz + (h - hz) * b * b
			draw_rect(Rect2(0, y0, w, y1 - y0 + 1), Color("#22843f") if i % 2 == 0 else Color("#1b7035"))
		draw_rect(Rect2(0, hz, w, (h - hz) * 0.12), Color(0, 0, 0, 0.18))
		# gol: moldura da frente e plano do fundo
		var F0 := Vector2(w * 0.07, h * 0.36) + off
		var F1 := Vector2(w * 0.93, h * 0.71) + off
		var B0 := Vector2(w * 0.17, h * 0.405) + off
		var B1 := Vector2(w * 0.83, h * 0.615) + off
		var hit := B0.lerp(B1, 0.5) + Vector2((B1.x - B0.x) * 0.2, -(B1.y - B0.y) * 0.12)
		# linha do gol e pequena área
		draw_line(Vector2(0, F1.y), Vector2(w, F1.y), Color(1, 1, 1, 0.8), 5.0)
		draw_line(Vector2(-w * 0.2, h * 0.86), Vector2(w * 1.2, h * 0.86), Color(1, 1, 1, 0.55), 7.0)
		# sombra do gol no gramado
		draw_colored_polygon(PackedVector2Array([Vector2(F0.x, F1.y), Vector2(F1.x, F1.y), Vector2(B1.x, B1.y), Vector2(B0.x, B1.y)]), Color(0, 0, 0, 0.28))
		var ncol := Color(1, 1, 1, 0.42)
		var cols := 20
		var rows := 11
		# rede do fundo (afunda com a bola e ondula depois)
		for i in cols + 1:
			var pts := PackedVector2Array()
			for j in rows + 1: pts.append(_np(B0, B1, hit, float(i) / cols, float(j) / rows))
			draw_polyline(pts, ncol, 1.6, true)
		for j in rows + 1:
			var pts2 := PackedVector2Array()
			for i in cols + 1: pts2.append(_np(B0, B1, hit, float(i) / cols, float(j) / rows))
			draw_polyline(pts2, ncol, 1.6, true)
		# laterais e teto (ligam a moldura ao fundo)
		var nside := Color(1, 1, 1, 0.3)
		for k in 9:
			var f := float(k) / 8.0
			draw_line(Vector2(F0.x, lerpf(F0.y, F1.y, f)), Vector2(B0.x, lerpf(B0.y, B1.y, f)), nside, 1.4, true)
			draw_line(Vector2(F1.x, lerpf(F0.y, F1.y, f)), Vector2(B1.x, lerpf(B0.y, B1.y, f)), nside, 1.4, true)
		for k in 5:
			var f := float(k) / 4.0
			draw_line(Vector2(lerpf(F0.x, B0.x, f), lerpf(F0.y, B0.y, f)), Vector2(lerpf(F0.x, B0.x, f), lerpf(F1.y, B1.y, f)), nside, 1.4, true)
			draw_line(Vector2(lerpf(F1.x, B1.x, f), lerpf(F0.y, B0.y, f)), Vector2(lerpf(F1.x, B1.x, f), lerpf(F1.y, B1.y, f)), nside, 1.4, true)
		for k in 13:
			var f := float(k) / 12.0
			draw_line(Vector2(lerpf(F0.x, F1.x, f), F0.y), Vector2(lerpf(B0.x, B1.x, f), B0.y), nside, 1.2, true)
		for k in 3:
			var f := float(k + 1) / 4.0
			draw_line(Vector2(lerpf(F0.x, B0.x, f), lerpf(F0.y, B0.y, f)), Vector2(lerpf(F1.x, B1.x, f), lerpf(F0.y, B0.y, f)), nside, 1.2, true)
		# fundo de apoio (ferros de trás)
		draw_polyline(PackedVector2Array([Vector2(B0.x, B1.y), B0, Vector2(B1.x, B0.y), B1]), Color(0.75, 0.75, 0.78, 0.7), 4.0, true)
		# goleiro adversário (v19.4): espera no meio e voa para o lado errado.
		# v19.6: é o mesmo boneco pixel art dos jogadores (uniforme amarelo e preto); antes era vetorial
		var gu := (F1.y - F0.y) * 0.19
		var al := absf(kd)
		var gx := lerpf((F0.x + F1.x) * 0.5, (B0.x + B1.x) * 0.5, 0.4) + kd * (F1.x - F0.x) * 0.24
		var gy := lerpf(F1.y, B1.y, 0.4)
		var grot := kd * deg_to_rad(78.0)
		var gc := Vector2(gx, gy - gu * 1.4 - gu * 0.5 * al)     # centro do corpo (gira em volta dele)
		FigArt.ellipse(self, Vector2(gx, gy), gu * (0.8 + 1.1 * al), gu * 0.22, 0.0, Color(0, 0, 0, 0.3))
		if _keeper != null:
			var kp := gu * 3.0 / 112.0
			_keeper.px = kp
			_keeper.rot = grot
			var dive := al > 0.15
			# no mergulho: o quadro de braços esticados acima da cabeça (da comemoração), parado
			if dive and _keeper.anim != "comemorar":
				_keeper.play("comemorar")
				_keeper.speed = 0.0
				_keeper.t = (float(DIVE_FRAME) + 0.5) / 8.0
			elif not dive and _keeper.anim != "frente":
				_keeper.play("frente")
				_keeper.speed = 1.0
			var half := 112.0 * kp * float(HeroAnim.meta().anims[_keeper.anim].get("k", 1.0)) * 0.5
			_keeper.foot = gc + Vector2(0, half).rotated(grot) + Vector2(0, sin(_tt * 5.0) * gu * 0.04 * (1.0 - al))
			_g = {"F0": F0, "F1": F1, "B0": B0, "B1": B1, "hit": hit, "off": off, "w": w, "h": h}
			return
		draw_set_transform(gc + Vector2(0, gu * 1.4).rotated(grot), grot, Vector2(gu, gu))
		FigArt.fig(self, Color("#ffcc33"), Color("#ffe58a"), Color("#151515"), Color("#c99a20"), Color("#b97a50"), Color("#1d140e"), 2, 0.0, false, _tt * 5.0, 0.2 * (1.0 - al), 3, 3 if al > 0.15 else 2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_g = {"F0": F0, "F1": F1, "B0": B0, "B1": B1, "hit": hit, "off": off, "w": w, "h": h}
		_front(self)
	## Bola, traves da frente, respingos e flash: por cima do goleiro (v19.6: numa camada própria
	## quando o goleiro é o boneco animado, que é um nó filho).
	func _front(ci: CanvasItem) -> void:
		if _g.is_empty(): return
		var w: float = _g.w
		var h: float = _g.h
		var F0: Vector2 = _g.F0
		var F1: Vector2 = _g.F1
		var B0: Vector2 = _g.B0
		var B1: Vector2 = _g.B1
		var hit: Vector2 = _g.hit
		var off: Vector2 = _g.off
		# bola (vem da câmera, encolhe até a rede) e rastro
		var from := Vector2(w * 0.3, h * 1.08) + off
		var bt := clampf(ball_t, 0.0, 1.0)
		var dent := _np(B0, B1, hit, (hit.x - B0.x) / (B1.x - B0.x), (hit.y - B0.y) / (B1.y - B0.y))
		var bp := from.lerp(dent, bt) if bt < 1.0 else dent
		var br := lerpf(92.0, 24.0, pow(bt, 0.7))
		for k in 7:
			var tk := clampf(bt - k * 0.045, 0.0, 1.0)
			ci.draw_circle(from.lerp(hit, tk), lerpf(92.0, 24.0, pow(tk, 0.7)) * (1.0 - k * 0.1), Color(1, 1, 1, 0.11 - k * 0.014))
		var front := bt < 0.55
		if not front: BallArt.draw(ci, bp, br, bt * 11.0, (hit - from).angle())
		# traves da frente (com sombra e luz) por cima da bola que entrou
		var post := 17.0
		var pl := PackedVector2Array([Vector2(F0.x, F1.y), F0, Vector2(F1.x, F0.y), Vector2(F1.x, F1.y)])
		ci.draw_polyline(pl, Color(0, 0, 0, 0.35), post + 6.0, true)
		ci.draw_polyline(pl, Color("#f2f2f2"), post, true)
		ci.draw_line(F0 + Vector2(post * 0.25, post * 0.5), Vector2(F0.x + post * 0.25, F1.y), Color(0.7, 0.7, 0.74), post * 0.3)
		ci.draw_line(Vector2(F1.x + post * 0.25, F0.y + post * 0.5), Vector2(F1.x + post * 0.25, F1.y), Color(0.7, 0.7, 0.74), post * 0.3)
		ci.draw_line(F0 + Vector2(0, post * 0.3), Vector2(F1.x, F0.y + post * 0.3), Color(0.72, 0.72, 0.76), post * 0.3)
		ci.draw_line(F0 - Vector2(0, post * 0.25), Vector2(F1.x, F0.y - post * 0.25), Color(1, 1, 1), post * 0.2)
		if front: BallArt.draw(ci, bp, br, bt * 11.0, (hit - from).angle())
		# respingos no impacto
		if _since >= 0.0 and _since < 0.7:
			var k2 := _since / 0.7
			for i in 22:
				var a := TAU * fposmod(sin(i * 91.7) * 437.5, 1.0)
				var sp := 120.0 + 240.0 * fposmod(sin(i * 17.3) * 917.1, 1.0)
				var q := hit + Vector2(cos(a), sin(a) * 0.8) * sp * k2 + Vector2(0, 260.0 * k2 * k2)
				ci.draw_circle(q, 3.5 * (1.0 - k2) + 1.0, Color(1, 1, 1, 0.9 * (1.0 - k2)) if i % 3 else Color(0.5, 0.9, 0.5, 0.9 * (1.0 - k2)))
		if flash > 0.0: ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash * 0.55))
	## Ponto da rede do fundo: afunda em volta do impacto (vai para trás = encolhe para o centro)
	## e, depois do gol, ondula em anéis que se apagam.
	func _np(B0: Vector2, B1: Vector2, hit: Vector2, u: float, v: float) -> Vector2:
		var p := Vector2(lerpf(B0.x, B1.x, u), lerpf(B0.y, B1.y, v))
		var d := p.distance_to(hit) / ((B1.x - B0.x) * 0.5)
		var k := maxf(0.0, 1.0 - d * d) * bulge
		var rip := 0.0
		if _since >= 0.0:
			rip = sin(d * 14.0 - _since * 22.0) * exp(-_since * 3.0) * maxf(0.0, 1.0 - d) * 7.0
		return p.lerp(hit, k * 0.3) + Vector2(0, -k * 18.0 + rip)

## Prancheta do lance (v19.3, cena da ASSISTÊNCIA): quadro tático em giz: você (dourado) lança,
## a seta curva desenha o passe até o companheiro, ele finaliza e a rede acende.
class TeleShot extends Control:
	var k := 0.0              # 0..1: progresso do lance
	var team := Color("#c41e3a")
	func _process(_d: float) -> void: queue_redraw()
	func _bez(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
		return a.lerp(c, t).lerp(c.lerp(b, t), t)
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0c3a22"))
		for i in 12:
			if i % 2 == 0: draw_rect(Rect2(0, h * i / 12.0, w, h / 12.0), Color(1, 1, 1, 0.025))
		var L := Color(1, 1, 1, 0.45)
		var top := h * 0.2
		draw_rect(Rect2(w * 0.06, top, w * 0.88, h * 0.66), L, false, 3.0)
		draw_rect(Rect2(w * 0.22, top, w * 0.56, h * 0.17), L, false, 3.0)
		draw_rect(Rect2(w * 0.37, top, w * 0.26, h * 0.065), L, false, 3.0)
		draw_arc(Vector2(w * 0.5, top + h * 0.17), w * 0.12, 0.35, PI - 0.35, 20, L, 3.0)
		draw_arc(Vector2(w * 0.5, top + h * 0.66), w * 0.17, PI, TAU, 32, L, 3.0)
		draw_rect(Rect2(w * 0.41, top - 26, w * 0.18, 26), Color(1, 1, 1, 0.85), false, 4.0)
		var f := UI.display()
		draw_string(f, Vector2(w * 0.07, top - 46), "ANÁLISE DO LANCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1, 0.8))
		var A := Vector2(w * 0.22, h * 0.7)
		var C := Vector2(w * 0.12, h * 0.36)
		var B := Vector2(w * 0.62, h * 0.33)
		var G := Vector2(w * 0.54, top - 10)
		# marcadores adversários (X vermelhos)
		for q in [Vector2(w * 0.42, h * 0.52), Vector2(w * 0.74, h * 0.45), Vector2(w * 0.36, h * 0.38), Vector2(w * 0.5, h * 0.27), Vector2(w * 0.68, h * 0.62)]:
			draw_line(q - Vector2(14, 14), q + Vector2(14, 14), Color("#ff5a6a"), 5.0)
			draw_line(q - Vector2(14, -14), q + Vector2(14, -14), Color("#ff5a6a"), 5.0)
		var kp := clampf(k / 0.58, 0.0, 1.0)
		var ks := clampf((k - 0.64) / 0.22, 0.0, 1.0)
		# seta do passe (giz dourado, com brilho), desenhada aos poucos
		var pts := PackedVector2Array()
		var n := int(40 * kp)
		for i in n + 1: pts.append(_bez(A, C, B, float(i) / 40.0))
		if pts.size() > 1:
			draw_polyline(pts, Color(1, 0.84, 0.3, 0.25), 16.0, true)
			draw_polyline(pts, UI.GOLD, 6.0, true)
			var e := pts[pts.size() - 1]
			var dv := (e - pts[pts.size() - 2]).normalized()
			draw_colored_polygon(PackedVector2Array([e + dv * 18, e - dv * 10 + dv.orthogonal() * 14, e - dv * 10 - dv.orthogonal() * 14]), UI.GOLD)
		if kp > 0.45:
			draw_string(f, _bez(A, C, B, 0.45) + Vector2(-150, 0), "PASSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(UI.GOLD, minf(1.0, (kp - 0.45) * 4.0)))
		# finalização do companheiro
		if ks > 0.0:
			var se := B.lerp(G, ks)
			draw_line(B, se, Color(1, 1, 1, 0.3), 14.0)
			draw_line(B, se, Color.WHITE, 5.0)
		# jogadores
		draw_circle(B, 30, Color(0, 0, 0, 0.4))
		draw_circle(B, 26, team)
		draw_arc(B, 26, 0, TAU, 32, Color.WHITE, 3.0)
		draw_circle(A, 34, Color(1, 0.85, 0.3, 0.25 + 0.15 * sin(k * 30.0)))
		draw_circle(A, 26, team.lightened(0.15))
		draw_arc(A, 26, 0, TAU, 32, UI.GOLD, 4.0)
		draw_string(f, A + Vector2(-60, 66), "VOCÊ", HORIZONTAL_ALIGNMENT_CENTER, 120, 28, UI.GOLD)
		# bola
		var bp := _bez(A, C, B, kp) if ks <= 0.0 else B.lerp(G, ks)
		BallArt.draw(self, bp + Vector2(16, -16) * (1.0 - ks), 15.0, k * 20.0, 0.0)
		# rede acende
		if k > 0.86:
			var rk := clampf((k - 0.86) / 0.14, 0.0, 1.0)
			draw_arc(G, 30 + 160 * rk, 0, TAU, 40, Color(1, 0.84, 0.3, 1.0 - rk), 6.0)
			draw_rect(Rect2(w * 0.41, top - 26, w * 0.18, 26), Color(1, 0.84, 0.3, 0.6 * (1.0 - rk)))


## Versão antiga (corpo parado inclinado), usada se o atlas de animação faltar.
func _moment_static(kind: String, hero: String, stage: Control, vp: Vector2, c0: Color, c1: Color) -> void:
	var bsz := Vector2(vp.x * 0.5, vp.y * 0.56)
	var body := UI.tex(Assets.hero_body(hero), bsz)
	body.size = bsz
	body.pivot_offset = bsz * Vector2(0.5, 1.0)
	Motion.sprite_rim(body, UI.GOLD, 0.8)
	if kind == "desarme":
		AudioManager.sfx("whoosh")
		# o herói entra de carrinho (inclinado, rente ao chão) e tira a bola
		body.rotation_degrees = -24.0
		body.position = Vector2(vp.x * 1.05, vp.y * 0.24)
		stage.add_child(body)
		var ball := BallFly.new()
		ball.set_anchors_preset(Control.PRESET_FULL_RECT)
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball.a = Vector2(vp.x * 0.5, vp.y * 0.78)
		ball.b = Vector2(-vp.x * 0.15, vp.y * 0.42)
		ball.r = 30.0
		stage.add_child(ball)
		var dust := CPUParticles2D.new()
		dust.amount = 60
		dust.lifetime = 0.7
		dust.emitting = false
		dust.one_shot = true
		dust.explosiveness = 0.8
		dust.position = ball.a + Vector2(30, 20)
		dust.direction = Vector2(-1, -0.6)
		dust.spread = 50
		dust.gravity = Vector2(0, 700)
		dust.initial_velocity_min = 220
		dust.initial_velocity_max = 520
		dust.scale_amount_min = 3.0
		dust.scale_amount_max = 7.0
		dust.color = Color(0.45, 0.7, 0.3, 0.9)
		stage.add_child(dust)
		var tw := body.create_tween()
		tw.tween_property(body, "position:x", vp.x * 0.32, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			AudioManager.sfx("impact")
			if is_instance_valid(stage):
				dust.emitting = true
				Motion.flare(stage, ball.a, Color.WHITE, 360, 0.35)
				Motion.ring(stage, ball.a, UI.GOLD, 300, 0.4)
				FX.shake(stage, 12.0, 0.3))
		tw.tween_property(body, "position:x", vp.x * 0.27, 1.1).set_trans(Tween.TRANS_SINE)
		var btw := ball.create_tween()
		btw.tween_interval(0.26)
		btw.tween_property(ball, "t", 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		AudioManager.sfx("whoosh")
		# o marcador (silhueta) fica para trás, desequilibrado; o herói passa deixando rastro
		var opp := UI.tex(Assets.hero_body("M02" if hero != "M02" else "M04"), bsz * 0.92)
		opp.size = bsz * 0.92
		opp.flip_h = true
		opp.pivot_offset = opp.size * Vector2(0.5, 1.0)
		opp.position = Vector2(vp.x * 0.42, vp.y * 0.27)
		opp.modulate = Color(0.06, 0.06, 0.1, 0.92)
		stage.add_child(opp)
		var otw := opp.create_tween().set_parallel(true)
		otw.tween_property(opp, "rotation_degrees", 22.0, 0.5).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		otw.tween_property(opp, "position:x", vp.x * 0.6, 0.5).set_delay(0.18)
		otw.tween_property(opp, "modulate:a", 0.45, 0.5).set_delay(0.3)
		var ghosts := []
		for i in 3:
			var g := UI.tex(Assets.hero_body(hero), bsz)
			g.size = bsz
			g.pivot_offset = body.pivot_offset
			g.modulate = Color(c0.lightened(0.4), 0.28 - 0.07 * i)
			g.position = Vector2(-vp.x * 0.6, vp.y * 0.25)
			g.rotation_degrees = 8.0
			stage.add_child(g)
			ghosts.append(g)
		body.rotation_degrees = 8.0
		body.position = Vector2(-vp.x * 0.6, vp.y * 0.25)
		stage.add_child(body)
		for i in 3:
			var g: TextureRect = ghosts[i]
			var gt := g.create_tween()
			gt.tween_interval(0.05 * (i + 1))
			gt.tween_property(g, "position:x", vp.x * (0.06 - 0.09 * i), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			gt.tween_property(g, "modulate:a", 0.0, 0.4)
		var tw2 := body.create_tween()
		tw2.tween_property(body, "position:x", vp.x * 0.1, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw2.parallel().tween_property(body, "rotation_degrees", -3.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw2.tween_callback(func():
			if is_instance_valid(stage): Motion.burst(stage, Vector2(vp.x * 0.5, vp.y * 0.5), UI.GOLD, 18))
		tw2.tween_property(body, "position:x", vp.x * 0.16, 0.9).set_trans(Tween.TRANS_SINE)

## v19.5: o lance com o herói ANIMADO (folha de sprites). Desarme: o rival vem conduzindo, o herói
## entra correndo e dá o carrinho; a bola espirra. Drible: o rival tenta o carrinho e o herói passa
## conduzindo. O rival é uma silhueta escura (outro modelo, uniforme escuro).
func _moment_anim(kind: String, hero: String, stage: Control, vp: Vector2, c0: Color, c1: Color) -> void:
	var px := vp.y * 0.4 / 115.0
	var gy := vp.y * 0.64
	var opp := HeroAnim.make("M04" if hero != "M04" else "M02", [Color("#2a2f3a"), Color("#101218")], "conduzir", px * 0.95)
	opp.set_anchors_preset(Control.PRESET_FULL_RECT)
	opp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	opp.modulate = Color(0.42, 0.44, 0.52)
	opp.flip = true
	stage.add_child(opp)
	var me := HeroAnim.make(hero, [c0, c1], "correr", px)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.add_child(me)
	if kind == "desarme":
		AudioManager.sfx("whoosh")
		opp.foot = Vector2(vp.x * 0.98, gy)
		me.foot = Vector2(-vp.x * 0.2, gy)
		var contact := Vector2(vp.x * 0.56, gy - 14.0)
		var ot := opp.create_tween()
		ot.tween_property(opp, "foot:x", vp.x * 0.66, 0.5).set_trans(Tween.TRANS_SINE)
		var mt := me.create_tween()
		mt.tween_property(me, "foot:x", vp.x * 0.2, 0.3)
		mt.tween_callback(func(): me.play("carrinho2"); me.t = 1.0 / 11.0)
		mt.tween_property(me, "foot:x", vp.x * 0.47, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		mt.tween_callback(func():
			if not is_instance_valid(stage): return
			AudioManager.sfx("impact")
			AudioManager.sfx("fall")
			opp.play("correr")
			opp.speed = 0.0
			opp.pivot_offset = opp.foot
			opp.create_tween().tween_property(opp, "rotation_degrees", 24.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			opp.create_tween().tween_property(opp, "modulate:a", 0.5, 0.6)
			var ball := BallFly.new()
			ball.set_anchors_preset(Control.PRESET_FULL_RECT)
			ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ball.a = contact
			ball.b = Vector2(vp.x * 1.15, vp.y * 0.3)
			ball.r = 26.0
			stage.add_child(ball)
			ball.create_tween().tween_property(ball, "t", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_dust(stage, contact, Vector2(1, -0.6))
			Motion.flare(stage, contact, Color.WHITE, 360, 0.35)
			Motion.ring(stage, contact, UI.GOLD, 300, 0.4)
			FX.shake(stage, 12.0, 0.3))
		mt.tween_property(me, "foot:x", vp.x * 0.52, 0.5).set_trans(Tween.TRANS_SINE)
	else:
		AudioManager.sfx("whoosh")
		opp.play("frente")
		opp.flip = false
		opp.foot = Vector2(vp.x * 0.7, gy)
		me.play("conduzir")
		me.foot = Vector2(-vp.x * 0.22, gy)
		var ot := opp.create_tween()
		ot.tween_interval(0.12)
		ot.tween_callback(func(): opp.flip = true; opp.play("carrinho2"))
		ot.tween_property(opp, "foot:x", vp.x * 0.38, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ot.tween_callback(func(): if is_instance_valid(stage): _dust(stage, Vector2(vp.x * 0.4, gy), Vector2(-1, -0.4)))
		ot.parallel().tween_property(opp, "modulate:a", 0.55, 0.5).set_delay(0.2)
		var mt := me.create_tween()
		mt.tween_property(me, "foot:x", vp.x * 0.5, 0.5).set_trans(Tween.TRANS_SINE)
		mt.tween_callback(func():
			if is_instance_valid(stage): Motion.burst(stage, Vector2(vp.x * 0.5, vp.y * 0.48), UI.GOLD, 18))
		mt.tween_property(me, "foot:x", vp.x * 0.74, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		mt.parallel().tween_property(me, "speed", 0.55, 0.9)

## v21.5: desarme ou drible com as folhas novas (o marcador de branco já vem desenhado na arte).
func _moment_hd(anim_name: String, kind: String, hero: String, stage: Control, vp: Vector2, c0: Color, c1: Color) -> void:
	var px := vp.y * 0.4 / 115.0
	var gy := vp.y * 0.64
	var me := HeroAnim.make(hero, [c0, c1], anim_name, px)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	me.foot = Vector2(vp.x * 0.3, gy)
	stage.add_child(me)
	AudioManager.sfx("whoosh")
	me.create_tween().tween_property(me, "foot:x", vp.x * 0.46, HeroAnim.length_of(anim_name) + 0.3).set_trans(Tween.TRANS_SINE)
	var ht := HeroAnim.hit_time(anim_name)
	if ht < 0.0: return
	var tw := me.create_tween()
	tw.tween_interval(ht)
	tw.tween_callback(func():
		if not is_instance_valid(stage) or not is_instance_valid(me): return
		var cp := me.contact_point()
		if kind == "desarme":
			AudioManager.sfx("impact")
			_dust(stage, cp, Vector2(1, -0.6))
			Motion.flare(stage, cp, Color.WHITE, 360, 0.35)
			Motion.ring(stage, cp, UI.GOLD, 300, 0.4)
			FX.shake(stage, 12.0, 0.3)
		else:
			AudioManager.sfx("kick")
			Motion.burst(stage, cp, UI.GOLD, 18)
			Motion.ring(stage, cp, Color.WHITE, 240, 0.35)
		me.speed = 0.5
		me.create_tween().tween_property(me, "speed", 1.0, 0.4).set_delay(0.1))

## Terra/grama levantada num lance.
func _dust(stage: Control, at: Vector2, dir: Vector2) -> void:
	var dust := CPUParticles2D.new()
	dust.amount = 50
	dust.lifetime = 0.7
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.position = at
	dust.direction = dir
	dust.spread = 45
	dust.gravity = Vector2(0, 700)
	dust.initial_velocity_min = 200
	dust.initial_velocity_max = 480
	dust.scale_amount_min = 3.0
	dust.scale_amount_max = 7.0
	dust.color = Color(0.45, 0.7, 0.3, 0.9)
	stage.add_child(dust)
	dust.emitting = true
## Bola que voa (cena do desarme): parada em `a` até t > 0, depois sai em arco até `b`.
## v19.6: fogo de artifício animado (folha CC0 de jellyfizh, OpenGameArt: 6x5 quadros),
## convertido para branco para tingir com as cores do clube. Some sozinho no fim.
class Firework extends Control:
	const SHEET := "res://assets/fx/firework_sheet.webp"
	var tex: Texture2D
	var at := Vector2.ZERO
	var d := 280.0
	var t := 0.0
	var fps := 24.0
	func _ready() -> void:
		tex = Assets.tex(SHEET)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void:
		t += dt
		if t * fps >= 30.0: queue_free()
		queue_redraw()
	func _draw() -> void:
		if tex == null: return
		var i := mini(int(t * fps), 29)
		var fw := tex.get_width() / 6.0
		var fh := tex.get_height() / 5.0
		draw_texture_rect_region(tex, Rect2(at - Vector2(d, d) * 0.5, Vector2(d, d)), Rect2((i % 6) * fw, (i / 6) * fh, fw, fh))
	static func spawn(host: Control, pos: Vector2, col: Color, size_px: float) -> void:
		if not ResourceLoader.exists(SHEET): return
		var f := Firework.new()
		f.set_anchors_preset(Control.PRESET_FULL_RECT)
		f.at = pos
		f.d = size_px
		f.modulate = col.lightened(0.15)
		f.fps = randf_range(22.0, 28.0)
		host.add_child(f)

class BallFly extends Control:
	var t := 0.0
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var r := 26.0
	var arc := 160.0          # v19.6: altura da curva (0 = passe rasteiro)
	var shadow := true
	var shrink := 0.35
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void:
		var p := a.lerp(b, t) - Vector2(0, sin(t * PI) * arc)
		if shadow: draw_circle(a.lerp(b, t) + Vector2(6, r * 0.9), r * (1.0 - t * 0.5), Color(0, 0, 0, 0.3 * (1.0 - t)))
		BallArt.draw(self, p, r * (1.0 - shrink * t), t * 16.0, (b - a).angle())

## v20.5: a tela da partida avisa quando começa a prorrogação (91 a 120 em vez de "90+X").
static var extra_time := false
static func mtxt(m: int) -> String:
	return ("90+%d" % (m - 90)) if (m > 90 and not extra_time) else str(m)

## Roda a cena sobre `host` (normalmente o overlay da tela principal). Devolve quando termina.
## mode: "gol" (close na rede) ou "assist" (prancheta do passe e título ASSISTÊNCIA!).
static func play(host: Control, hero: String, minute: int, title: String = "GOOOL!", sub: String = "", team_cols: Array = [], mode: String = "gol") -> void:
	var sc := GoalScene.new()
	sc.name = "GoalScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	sc._mode = mode
	await sc._run(hero, minute, title, sub, team_cols)
	if is_instance_valid(sc): sc.queue_free()

var _skip := false
var _mode := "gol"
var _shot_kind := ""        # v19.6: "" = sorteia (chute 70%, cabeceio 30%); testes fixam um
var _shot_anim := ""        # v21.5: força a animação nova do lance (testes); "" = sorteia
var _moment_anim_name := "" # v21.5: idem para o desarme/drible

## v21.5: animações das folhas novas por tipo de lance. Só muda o que aparece na tela: o
## resultado do lance já foi decidido pelo motor da partida antes da cena.
const SHOT_HD := {
	"cabeceio": ["cabeceio_hd", "cabeceio_alto", "peixinho"],
	"chute": ["colocado", "colocado", "voleio", "voleio", "bicicleta"],
}
const MOMENT_HD := {
	"desarme": ["carrinho_hd", "interceptar"],
	"drible": ["elastico", "pedalada", "proteger"],
}

static func pick_hd(table: Dictionary, kind: String, forced: String = "") -> String:
	if not HeroAnim.hd_ready(): return ""
	if forced != "" and HeroAnim.has_anim(forced): return forced
	var opts: Array = table.get(kind, [])
	if opts.is_empty(): return ""
	var n := String(opts[randi() % opts.size()])
	return n if HeroAnim.has_anim(n) else ""

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		_skip = true
		accept_event()

func _wait(t: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		if _skip or not is_inside_tree(): return false
		await get_tree().process_frame
	return true

func _run(hero: String, minute: int, title: String, sub: String, team_cols: Array) -> void:
	var vp := get_viewport_rect().size
	if is_equal_approx(anchor_left, anchor_right): size = vp
	var c0: Color = team_cols[0] if team_cols.size() > 0 else UI.RED
	var c1: Color = team_cols[1] if team_cols.size() > 1 else Color.WHITE
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.08)
	# ---------------- plano 1 (assistência): a prancheta do passe
	if _mode == "assist":
		# v19.6: antes da prancheta, o passe do herói (animado)
		if HeroAnim.available() and not Motion.reduced():
			if not await _shot(hero, vp, c0, c1, "passe"): return _out()
		var tele := TeleShot.new()
		tele.team = c0
		tele.set_anchors_preset(Control.PRESET_FULL_RECT)
		tele.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tele)
		var tb := _letterbox(vp)
		for i in 3:
			await get_tree().process_frame
			if not is_inside_tree(): return
		AudioManager.sfx("whoosh")
		var ttw := tele.create_tween()
		ttw.tween_property(tele, "k", 0.86, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		ttw.tween_callback(func():
			AudioManager.sfx("net")
			AudioManager.sfx("goal"))
		ttw.tween_property(tele, "k", 1.0, 0.3)
		if not await _wait(1.5): return _out()
		tele.queue_free()
		await _stage(hero, minute, "ASSISTÊNCIA!", sub, c0, c1, vp, tb, "feliz")
		return
	# ---------------- plano 0 (v19.5): o chute, de lado, com o herói animado (folha de sprites)
	var shot_done := false
	if HeroAnim.available() and not Motion.reduced():
		var kind := "cabeceio" if (_shot_kind == "cabeceio" or (_shot_kind == "" and randf() < 0.3)) else "chute"
		var hd := pick_hd(SHOT_HD, kind, _shot_anim)
		if hd != "":
			if not await _shot_hd(hero, vp, c0, c1, hd): return _out()
		elif not await _shot(hero, vp, c0, c1, kind): return _out()
		shot_done = true
	# ---------------- plano 1: a rede
	var net := NetShot.new()
	net.team = c0
	net.set_anchors_preset(Control.PRESET_FULL_RECT)
	net.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(net)
	var bars := _letterbox(vp)
	# v19.3: espera a rede desenhar de verdade (texturas/shaders carregando travam os primeiros
	# quadros; sem isso a bola "pulava" direto para o fundo da rede).
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return
	AudioManager.sfx("whoosh" if shot_done else "kick")
	net.create_tween().tween_property(net, "kd", -1.0, 0.3).set_delay(0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := net.create_tween()
	tw.tween_property(net, "ball_t", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		AudioManager.sfx("net")
		AudioManager.sfx("goal")
		net.flash = 1.0
		net.shake = 1.0)
	tw.tween_property(net, "bulge", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(net, "flash", 0.0, 0.3)
	tw.parallel().tween_property(net, "shake", 0.0, 0.45)
	tw.tween_property(net, "bulge", 0.55, 0.3).set_trans(Tween.TRANS_SINE)
	if not await _wait(1.15): return _out()
	net.queue_free()
	await _stage(hero, minute, title, sub, c0, c1, vp, bars, "comemorando")

## v21.5: plano 0 com as folhas novas. A bola já vem desenhada na arte; no quadro do contato
## entram o som, o clarão, o anel e o tranco da tela. Devolve false se a cena foi pulada.
func _shot_hd(hero: String, vp: Vector2, c0: Color, c1: Color, anim_name: String) -> bool:
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var st_img := UI.tex(Assets.bg("jogo"), vp, true)
	st_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	st_img.modulate = Color(0.62, 0.55, 0.6)
	stage.add_child(st_img)
	st_img.pivot_offset = Vector2(vp.x * 0.6, vp.y * 0.6)
	st_img.create_tween().tween_property(st_img, "scale", Vector2(1.16, 1.16), 1.6).from(Vector2(1.04, 1.04))
	var tint := ColorRect.new()
	tint.color = Color(c0.darkened(0.7), 0.42)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(tint)
	var px := vp.y * 0.42 / 115.0
	var gy := vp.y * 0.84
	var me := HeroAnim.make(hero, [c0, c1], anim_name, px)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# a arte já anda dentro do quadro; o corpo avança um pouco para dar velocidade
	me.foot = Vector2(vp.x * 0.36, gy)
	stage.add_child(me)
	Motion.speedlines(stage, 1.2, Color.WHITE, 0.2)
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return false
	me.t = 0.0
	me.create_tween().tween_property(me, "foot:x", vp.x * 0.44, HeroAnim.length_of(anim_name)).set_trans(Tween.TRANS_SINE)
	var ht := HeroAnim.hit_time(anim_name)
	var hit_done := false
	var guard := 0
	var end_t := HeroAnim.length_of(anim_name) + 0.25
	while me.t < end_t:
		await get_tree().process_frame
		guard += 1
		if _skip or not is_inside_tree() or guard > 600:
			if is_instance_valid(stage): stage.queue_free()
			return false
		if not hit_done and ht >= 0.0 and me.t >= ht:
			hit_done = true
			var cp := me.contact_point()
			AudioManager.sfx("kick")
			Motion.flare(stage, cp, Color.WHITE, 340, 0.3)
			Motion.ring(stage, cp, UI.GOLD, 280, 0.38)
			FX.shake(stage, 9.0, 0.22)
			# um instante de câmera lenta no contato
			me.speed = 0.45
			me.create_tween().tween_property(me, "speed", 1.0, 0.35).set_delay(0.12)
	if is_instance_valid(stage): stage.queue_free()
	return true

## Plano 0 (v19.5): o herói corre e chuta, visto de lado; a bola sai do pé no quadro do contato.
## Devolve false se a cena foi pulada (toque) ou saiu da árvore.
func _shot(hero: String, vp: Vector2, c0: Color, c1: Color, kind: String = "chute") -> bool:
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var st_img := UI.tex(Assets.bg("jogo"), vp, true)
	st_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	st_img.modulate = Color(0.62, 0.55, 0.6)
	stage.add_child(st_img)
	st_img.pivot_offset = Vector2(vp.x * 0.7, vp.y * 0.6)
	st_img.create_tween().tween_property(st_img, "scale", Vector2(1.18, 1.18), 1.4).from(Vector2(1.04, 1.04))
	var tint := ColorRect.new()
	tint.color = Color(c0.darkened(0.7), 0.42)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(tint)
	var px := vp.y * 0.42 / 115.0
	var gy := vp.y * 0.86
	var me := HeroAnim.make(hero, [c0, c1], "correr", px)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.foot = Vector2(-vp.x * 0.18, gy)
	stage.add_child(me)
	Motion.speedlines(stage, 1.2, Color.WHITE, 0.22)
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return false
	var tw := me.create_tween()
	tw.tween_property(me, "foot:x", vp.x * 0.3, 0.32)
	# v19.6: três lances diferentes. Cabeceio: cruzamento do alto e a cabeçada no quadro em que a
	# folha desenha a bola na testa. Passe (assistência): rasteiro para a direita.
	if kind == "cabeceio":
		var head := Vector2(18.1, -85.1) * px      # bola na testa, no quadro 6_7 da folha (medida no atlas)
		var cross := BallFly.new()
		cross.set_anchors_preset(Control.PRESET_FULL_RECT)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.a = Vector2(vp.x * 1.1, vp.y * 0.2)
		cross.b = Vector2(vp.x * 0.33, gy) + head
		cross.r = 8.5 * px
		cross.arc = -vp.y * 0.04
		cross.shadow = false
		cross.shrink = 0.0
		stage.add_child(cross)
		AudioManager.sfx("whoosh")
		# o cruzamento anda junto com o relógio do lance: chega na testa no quadro da cabeçada
		var total := 0.32 + 2.0 / 11.0
		var el := 0.0
		var started := false
		var g0 := 0
		while true:
			await get_tree().process_frame
			g0 += 1
			if _skip or not is_inside_tree() or g0 > 400: return false
			el += get_process_delta_time()
			if not started and el >= 0.32:
				started = true
				me.play("cabeceio")
				me.create_tween().tween_property(me, "foot:x", vp.x * 0.33, 0.18)
			# troca de bola um quadro antes: o herói ainda vai avançar o relógio neste quadro
			if started and me.t + get_process_delta_time() * 1.5 >= 2.0 / 11.0: break
			cross.b = Vector2(me.foot.x if started else vp.x * 0.33, gy) + head
			cross.t = clampf(el / total, 0.0, 1.0)
		cross.queue_free()          # daqui em diante a bola é a da folha (na testa)
		var hp: Vector2 = me.foot + head
		while me.frame_index() < 3:
			await get_tree().process_frame
			g0 += 1
			if _skip or not is_inside_tree() or g0 > 400: return false
		AudioManager.sfx("kick")
		var hb := BallFly.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.a = hp
		hb.b = Vector2(vp.x * 1.25, vp.y * 0.42)
		hb.r = 8.5 * px
		hb.arc = vp.y * 0.03
		hb.shadow = false
		stage.add_child(hb)
		hb.create_tween().tween_property(hb, "t", 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		Motion.flare(stage, hp, Color.WHITE, 320, 0.3)
		Motion.ring(stage, hp, UI.GOLD, 260, 0.35)
		FX.shake(stage, 8.0, 0.22)
		# o quadro 4 da folha redesenha a bola sobre a cabeça: pula direto para a aterrissagem
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 450:
			if me.t >= 3.55 / 11.0 and me.t < 5.0 / 11.0: me.t = 5.0 / 11.0
			await get_tree().process_frame
			if _skip or not is_inside_tree():
				if is_instance_valid(stage): stage.queue_free()
				return false
		if is_instance_valid(stage): stage.queue_free()
		return true
	if not await _wait(0.32): return false
	var is_pass := kind == "passe"
	me.play("passe" if is_pass else "chutar")
	me.t = 2.0 / 14.0
	me.create_tween().tween_property(me, "foot:x", vp.x * 0.36, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var guard := 0
	while me.frame_index() < (6 if is_pass else 8):
		await get_tree().process_frame
		guard += 1
		if _skip or not is_inside_tree() or guard > 240: return false
	AudioManager.sfx("kick")
	var bo: Array = HeroAnim.meta().get("balls", {}).get("4_5" if is_pass else "3_7", [41.0, -20.0])
	var bp: Vector2 = me.foot + Vector2(float(bo[0]), float(bo[1])) * px
	var ball := BallFly.new()
	ball.set_anchors_preset(Control.PRESET_FULL_RECT)
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ball.a = bp
	ball.b = Vector2(vp.x * 1.25, gy - 4.0 * px if is_pass else vp.y * 0.34)
	ball.r = 6.0 * px
	if is_pass:
		ball.arc = vp.y * 0.035
		ball.shrink = 0.1
	stage.add_child(ball)
	ball.create_tween().tween_property(ball, "t", 1.0, 0.42 if is_pass else 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if is_pass else Tween.EASE_IN)
	Motion.flare(stage, bp, Color.WHITE, 220 if is_pass else 320, 0.3)
	Motion.ring(stage, bp, UI.GOLD, 260, 0.35)
	if not is_pass: FX.shake(stage, 8.0, 0.22)
	var ok := await _wait(0.45 if is_pass else 0.4)
	if is_instance_valid(stage): stage.queue_free()
	return ok

## Plano 2: o estádio e o herói (comum ao gol e à assistência).
func _stage(hero: String, minute: int, title: String, sub: String, c0: Color, c1: Color, vp: Vector2, bars: Control, expr: String) -> void:
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	move_child(stage, bars.get_index())
	var st_img := UI.tex(Assets.bg("jogo"), vp, true)
	st_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	st_img.modulate = Color(0.75, 0.62, 0.66)
	stage.add_child(st_img)
	st_img.pivot_offset = vp / 2.0
	st_img.create_tween().tween_property(st_img, "scale", Vector2(1.14, 1.14), 2.0).from(Vector2(1.0, 1.0))
	var tint := ColorRect.new()
	tint.color = Color(c0.darkened(0.5), 0.45)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(tint)
	Motion.rays(stage, Vector2(vp.x * 0.42, vp.y * 0.48), vp.x * 1.6, UI.GOLD, 2.0, 0.4, 14.0)
	Motion.speedlines(stage, 1.6, Color.WHITE, 0.35)
	# v21.4: com a folha animada, a comemoração é uma coreografia de verdade (o herói corre e
	# comemora no gramado, os companheiros chegam para o abraço). Sem ela, o corpo parado de antes.
	var anim_cel := HeroAnim.available() and not Motion.reduced()
	if anim_cel:
		var turf := Turf.new()
		turf.gy = vp.y * CEL_GY
		turf.set_anchors_preset(Control.PRESET_FULL_RECT)
		turf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(turf)
		_cel_anim(stage, hero, c0, c1, vp, _cel_style(title))
	# corpo do herói entra correndo (da esquerda, inclinado)
	var body := UI.tex(Assets.hero_body(hero), Vector2(vp.x * 0.62, vp.y * 0.72))
	body.size = Vector2(vp.x * 0.62, vp.y * 0.72)
	body.position = Vector2(-vp.x * 0.7, vp.y * 0.2)
	body.pivot_offset = body.size * Vector2(0.5, 1.0)
	body.rotation_degrees = -8.0
	Motion.sprite_rim(body, UI.GOLD, 0.8)
	if anim_cel: body.queue_free()
	else:
		stage.add_child(body)
		var bt := body.create_tween().set_parallel(true)
		bt.tween_property(body, "position:x", vp.x * 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		bt.tween_property(body, "rotation_degrees", 3.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.chain().tween_property(body, "position:x", vp.x * 0.04, 1.3).set_trans(Tween.TRANS_SINE)
	AudioManager.sfx("whoosh")
	# flashes dos fotógrafos
	for i in 5:
		var fx := Vector2(randf_range(0.1, 0.9) * vp.x, randf_range(0.15, 0.45) * vp.y)
		var ft := get_tree().create_timer(0.15 + i * 0.22)
		ft.timeout.connect(func(): if is_instance_valid(stage): Motion.flare(stage, fx, Color.WHITE, 200, 0.35))
	# close do rosto comemorando (moldura dourada, entra girando)
	var fsz := 180 if anim_cel else 250
	var face := UI.portrait(Assets.hero_face(hero, expr), fsz, UI.GOLD)
	face.position = Vector2(vp.x * 0.68, vp.y * 0.105) if anim_cel else Vector2(vp.x * 0.5, vp.y * 0.22)
	face.pivot_offset = Vector2(fsz / 2.0, fsz * 0.58)
	face.scale = Vector2(0.2, 0.2)
	face.rotation_degrees = 20.0
	stage.add_child(face)
	var ftw := face.create_tween().set_parallel(true)
	ftw.tween_property(face, "scale", Vector2.ONE, 0.38).set_delay(0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ftw.tween_property(face, "rotation_degrees", -4.0, 0.38).set_delay(0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# GOOOL! enorme
	var big := UI.disp(title, 150 if title.length() <= 8 else 92, Color.WHITE if title.length() <= 8 else UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, c0.darkened(0.3))
	big.add_theme_constant_override("outline_size", 18)
	big.size = Vector2(vp.x, 180)
	big.position = Vector2(0, vp.y * (CEL_GY + 0.015) if anim_cel else vp.y * 0.6)
	big.pivot_offset = big.size / 2.0
	big.scale = Vector2(2.4, 2.4)
	big.modulate.a = 0.0
	stage.add_child(big)
	var gtw := big.create_tween().set_parallel(true)
	gtw.tween_property(big, "scale", Vector2.ONE, 0.3).set_delay(0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gtw.tween_property(big, "modulate:a", 1.0, 0.15).set_delay(0.45)
	gtw.chain().tween_callback(func():
		if is_instance_valid(stage):
			FX.confetti(stage, Vector2(vp.x / 2, vp.y * 0.55), 110, [c0, c1, UI.GOLD, Color.WHITE])
			FX.shake(stage, 10.0, 0.35)
			AudioManager.sfx("crowd_roar"))
	# tarja: minuto e quem fez
	var lt := PanelContainer.new()
	var lst := UI.sb(Color(0, 0, 0, 0.8), UI.GOLD, 0, 10, 16)
	lst.border_width_left = 8
	lt.add_theme_stylebox_override("panel", lst)
	lt.add_child(UI.disp("%s'  ·  %s" % [mtxt(minute), sub], 40, UI.GOLD))
	lt.position = Vector2(-vp.x, vp.y * (0.835 if anim_cel else 0.78))
	stage.add_child(lt)
	lt.create_tween().tween_property(lt, "position:x", 24.0, 0.3).set_delay(0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not await _wait(CEL_T if anim_cel else 1.75): return _out()
	await _out()

# ---------------------------------------------------------------- v21.4: comemorações animadas
const CEL_GY := 0.68             # chão do gramado na cena (fração da altura)
const CEL_T := 2.7               # duração da comemoração animada (antes 1,75 s com o corpo parado)
const CEL_STYLES := ["joelhada", "salto", "aviao", "ceu"]

## Estilo da comemoração: sorteado (é só visual). Assistência: o herói aponta para quem fez.
func _cel_style(title: String) -> String:
	if title == "ASSISTÊNCIA!": return "ceu"
	if _force_style != "": return _force_style
	return String(CEL_STYLES[randi() % CEL_STYLES.size()])

static var _force_style := ""   # testes e capturas: força um estilo

## Gramado da cena de gol: faixas de corte em perspectiva e a linha lateral, do chão para baixo.
class Turf extends Control:
	var gy := 0.0
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var top := gy - h * 0.05
		draw_rect(Rect2(0, top, w, h - top), Color("#1d6431"))
		var k := 0
		var y := top
		var band := h * 0.022
		while y < h:
			if k % 2 == 0: draw_rect(Rect2(0, y, w, band), Color("#237638"))
			y += band
			band *= 1.22
			k += 1
		draw_rect(Rect2(0, top, w, 4), Color(1, 1, 1, 0.75))
		draw_rect(Rect2(0, top - h * 0.012, w, h * 0.012), Color(0, 0, 0, 0.3))

## Herói animado da comemoração (pés no gramado), na frente dos companheiros.
func _cel_actor(stage: Control, id: String, cols: Array, px: float, x: float, gy: float) -> HeroAnim:
	var a := HeroAnim.make(id, cols, "correr", px)
	a.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.foot = Vector2(x, gy)
	stage.add_child(a)
	return a

## A coreografia (corre e não trava nada: cada parte é um tween do próprio boneco).
## joelhada: desliza de joelhos levantando grama · salto: pula com o soco no ar e aterrissa ·
## aviao: corre de braços abertos inclinando nas curvas · ceu: para e aponta para o céu, com luz.
## No fim, dois companheiros chegam correndo para o abraço.
func _cel_anim(stage: Control, hero: String, c0: Color, c1: Color, vp: Vector2, style: String) -> void:
	set_meta("cel_style", style)
	var px := vp.y * 0.36 / 115.0
	var gy := vp.y * CEL_GY
	var cols := [c0, c1]
	# companheiros (atrás do herói): entram pela direita depois do lance principal
	var mates: Array = ["M02", "M03", "M04", "M05", "M01"].filter(func(x): return x != hero)
	var pals: Array = []
	for k in 2:
		var m := _cel_actor(stage, String(mates[k]), cols, px * 0.9, vp.x * (1.25 + k * 0.18), gy - vp.y * 0.012)
		m.name = "Companheiro%d" % (k + 1)
		m.flip = true
		m.modulate = Color(0.74, 0.74, 0.8)
		m.set_number(false)
		m.visible = false
		pals.append(m)
	var me := _cel_actor(stage, hero, cols, px, -vp.x * 0.25, gy)
	me.name = "Comemora"
	me.set_number(HeroAnim.hero_wears_ten())
	var stop_x := vp.x * 0.5
	var tw := me.create_tween()
	match style:
		"joelhada":
			stop_x = vp.x * 0.62
			tw.tween_property(me, "foot:x", vp.x * 0.2, 0.42)
			tw.tween_callback(func():
				me.hold("joelhada", 1)
				AudioManager.sfx("whoosh"))
			tw.tween_property(me, "foot:x", stop_x, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			# grama voando atrás dos joelhos durante o deslize
			for i in 10:
				get_tree().create_timer(0.45 + i * 0.07).timeout.connect(func():
					if is_instance_valid(stage) and is_instance_valid(me): _dust(stage, me.foot + Vector2(-px * 18.0, 0), Vector2(-1, -0.5)))
		"salto":
			tw.tween_property(me, "foot:x", stop_x, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func(): me.hold("comemorar", 1))
			tw.tween_property(me, "squash", Vector2(1.14, 0.84), 0.08)
			tw.tween_callback(func(): AudioManager.sfx("whoosh"))
			tw.tween_property(me, "lift", vp.y * 0.15, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(me, "squash", Vector2(0.92, 1.1), 0.12)
			tw.tween_property(me, "squash", Vector2.ONE, 0.1)
			tw.tween_property(me, "lift", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				if not is_instance_valid(stage): return
				_dust(stage, me.foot, Vector2(-1, -0.3))
				_dust(stage, me.foot, Vector2(1, -0.3))
				FX.shake(stage, 9.0, 0.25)
				AudioManager.sfx("impact"))
			tw.tween_property(me, "squash", Vector2(1.2, 0.8), 0.06)
			tw.tween_property(me, "squash", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func(): me.hold("comemorar", 3))
		"aviao":
			stop_x = vp.x * 0.6
			me.hold("comemorar", 2)
			tw.tween_property(me, "foot:x", vp.x * 0.3, 0.45).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(me, "rot", -0.16, 0.45).set_trans(Tween.TRANS_SINE)
			tw.tween_property(me, "foot:x", stop_x, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(me, "rot", 0.13, 0.35).set_trans(Tween.TRANS_SINE)
			tw.tween_property(me, "rot", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			# sobe e desce um pouco, como se planasse
			var bob := me.create_tween()
			bob.tween_property(me, "lift", vp.y * 0.012, 0.25).set_trans(Tween.TRANS_SINE)
			bob.tween_property(me, "lift", 0.0, 0.25).set_trans(Tween.TRANS_SINE)
			bob.set_loops(3)
			Motion.speedlines(stage, 1.0, Color.WHITE, 0.25)
		_:
			tw.tween_property(me, "foot:x", stop_x, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func():
				me.play("comemorar")
				me.speed = 1.0)
			tw.tween_interval(HeroAnim.length_of("comemorar") * 0.85)
			tw.tween_callback(func():
				me.hold("comemorar", 3)
				if not is_instance_valid(stage): return
				var hand := Vector2(me.foot.x, me.foot.y - px * 118.0)
				Motion.rays(stage, hand, vp.x * 0.9, Color(1, 0.95, 0.7), 1.6, 0.5, 10.0)
				Motion.flare(stage, hand, Color(1, 0.95, 0.75), 260, 0.6)
				FX.confetti(stage, Vector2(vp.x * 0.5, vp.y * 0.1), 50, [UI.GOLD, Color.WHITE, Color(1, 0.9, 0.5)]))
	tw.tween_callback(func():
		if is_instance_valid(stage) and is_instance_valid(me):
			Motion.flare(stage, me.foot - Vector2(0, px * 70.0), Color(1, 0.95, 0.7), 300, 0.45))
	# o abraço: os dois companheiros chegam e pulam junto
	for k in pals.size():
		var m: HeroAnim = pals[k]
		var side := 1.0 if k == 0 else -1.0
		var at := stop_x + side * vp.x * (0.2 + 0.03 * k)
		var mt := m.create_tween()
		mt.tween_interval(1.05 + k * 0.12)
		mt.tween_callback(func(): m.visible = true)
		mt.tween_property(m, "foot:x", clampf(at, vp.x * 0.08, vp.x * 0.92), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		mt.tween_callback(func():
			m.hold("comemorar", 1)
			if at < stop_x: m.flip = false)
		for j in 2:
			mt.tween_property(m, "lift", vp.y * 0.05, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			mt.tween_property(m, "lift", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# o herói por cima de todos
	stage.move_child(me, stage.get_child_count() - 1)

## Faixas de cinema (em cima e embaixo).
func _letterbox(vp: Vector2) -> Control:
	var b := Control.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = Vector2(vp.x, vp.y * 0.09)
		r.position = Vector2(0, -r.size.y if top else vp.y)
		b.add_child(r)
		r.create_tween().tween_property(r, "position:y", 0.0 if top else vp.y - r.size.y, 0.2).set_trans(Tween.TRANS_CUBIC)
	return b

## Saída: corte em diagonal vermelho varre a tela e tudo some.
func _out() -> void:
	if not is_inside_tree(): return
	var vp := get_viewport_rect().size
	var slash := Polygon2D.new()
	slash.color = UI.RED
	slash.polygon = PackedVector2Array([Vector2(0, 0), Vector2(vp.x * 0.7, 0), Vector2(vp.x * 0.3, vp.y), Vector2(-vp.x * 0.4, vp.y)])
	slash.position = Vector2(-vp.x * 1.1, 0)
	add_child(slash)
	var tw := create_tween()
	tw.tween_property(slash, "position:x", vp.x * 1.2, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.2).set_delay(0.2)
	await tw.finished
	finished.emit()

# ======================================================================
# CENAS DE FIM DE JOGO E TÍTULO (v18.2)
# ======================================================================
## kind: "vitoria" · "derrota" · "titulo" · "empate" · "apresentacao" (v19.9).
## d: {club, opp, sc:[a,b], hero, cols, trophy, name}
static func play_end(host: Control, kind: String, d: Dictionary) -> void:
	# uma cena anterior ainda saindo não pode "roubar" o nome (a nova ficaria com nome automático)
	var old := host.get_node_or_null("EndScene")
	if old: old.name = "EndSceneSaindo%d" % old.get_instance_id()
	var sc := GoalScene.new()
	sc.name = "EndScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	match kind:
		"vitoria": await sc._victory(d)
		"derrota": await sc._defeat(d)
		"titulo": await sc._trophy(d)
		"empate": await sc._draw_end(d)
		"apresentacao": await sc._signing(d)
	if is_instance_valid(sc): sc.queue_free()

func _base(img: String, tint: Color) -> Control:
	var vp := get_viewport_rect().size
	if is_equal_approx(anchor_left, anchor_right): size = vp  # ancorado em tela cheia, o pai já define o tamanho
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var st_img := UI.tex(Assets.bg(img), vp, true)
	st_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	st_img.modulate = Color(0.7, 0.6, 0.64)
	stage.add_child(st_img)
	st_img.pivot_offset = vp / 2.0
	st_img.create_tween().tween_property(st_img, "scale", Vector2(1.12, 1.12), 3.2).from(Vector2.ONE).set_trans(Tween.TRANS_SINE)
	var t := ColorRect.new()
	t.color = tint
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(t)
	_letterbox(vp)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
	return stage

func _big_text(stage: Control, txt: String, y: float, col: Color, outline: Color, size_px: int = 130, delay: float = 0.3) -> Label:
	var vp := get_viewport_rect().size
	var big := UI.disp(txt, size_px, col, HORIZONTAL_ALIGNMENT_CENTER, outline)
	big.add_theme_constant_override("outline_size", 16)
	big.size = Vector2(vp.x, size_px + 30)
	big.position = Vector2(0, y)
	big.pivot_offset = big.size / 2.0
	big.scale = Vector2(2.2, 2.2)
	big.modulate.a = 0.0
	stage.add_child(big)
	var tw := big.create_tween().set_parallel(true)
	tw.tween_property(big, "scale", Vector2.ONE, 0.3).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(big, "modulate:a", 1.0, 0.15).set_delay(delay)
	return big

## Vitória: escudo cresce com raios, placar "carimba", rosto feliz, confete e o estádio aceso.
func _victory(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var cols: Array = d.get("cols", [UI.RED, Color.WHITE])
	var stage := _base("jogo", Color(Color(cols[0]).darkened(0.55), 0.4))
	AudioManager.sfx("crowd_roar")
	Motion.rays(stage, Vector2(vp.x / 2, vp.y * 0.3), vp.x * 1.5, UI.GOLD, 2.6, 0.45, 14.0)
	var crest := UI.tex(Assets.crest(String(d.get("club", ""))), Vector2(250, 250))
	crest.size = Vector2(250, 250)
	crest.position = Vector2(vp.x / 2 - 125, vp.y * 0.105)
	crest.pivot_offset = Vector2(125, 125)
	crest.scale = Vector2(0.1, 0.1)
	stage.add_child(crest)
	crest.create_tween().tween_property(crest, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Motion.shine_tex(crest, 1.6, 0.7)
	var sc: Array = d.get("sc", [1, 0])
	var score := _big_text(stage, "%d  x  %d" % [int(sc[0]), int(sc[1])], vp.y * 0.375, Color.WHITE, Color.BLACK, 110, 0.45)
	score.create_tween().tween_callback(func():
		AudioManager.sfx("impact")
		if is_instance_valid(stage): FX.shake(stage, 9.0, 0.3)).set_delay(0.75)
	_big_text(stage, "VITÓRIA!", vp.y * 0.49, UI.GOLD, Color(cols[0]).darkened(0.3), 120, 0.85)
	# v25.7: uma frase conforme o placar (como na derrota e no empate)
	var vline := UI.label("\"%s\"" % victory_quote(int(sc[0]), int(sc[1]), String(d.get("comp", "liga")) == "liga", bool(d.get("pen", false))), UI.FS, Color(1, 1, 1, 0.85), false, HORIZONTAL_ALIGNMENT_CENTER)
	vline.size = Vector2(vp.x - 60, 60)
	vline.position = Vector2(30, maxf(vp.y * 0.592, vp.y * 0.49 + 150.0))   # abaixo da caixa do título (150 px)
	vline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	vline.add_theme_constant_override("outline_size", 8)
	vline.modulate.a = 0.0
	stage.add_child(vline)
	vline.create_tween().tween_property(vline, "modulate:a", 1.0, 0.4).set_delay(1.1)
	if HeroAnim.available() and not Motion.reduced():
		# v19.6: o herói entra correndo e comemora (antes era só o retrato)
		_celebrate(stage, String(d.get("hero", "M01")), cols, vp.y * 0.89, vp.y * 0.25 / 115.0, 0.9, ["comemorar"])
	else:
		var face := UI.portrait(Assets.hero_face(String(d.get("hero", "M01")), "comemorando"), 200, UI.GOLD)
		face.position = Vector2(vp.x / 2 - 100, vp.y * 0.645)
		face.pivot_offset = Vector2(100, 115)
		face.scale = Vector2(0.2, 0.2)
		stage.add_child(face)
		face.create_tween().tween_property(face, "scale", Vector2.ONE, 0.35).set_delay(1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# v19.3: os dois times numa tarja própria (antes ficava espremido entre o escudo e o confete)
	var opp := PanelContainer.new()
	var ost := UI.sb(Color(0, 0, 0, 0.72), UI.GOLD, 2, 22, 10)
	ost.content_margin_left = 26
	ost.content_margin_right = 26
	opp.add_theme_stylebox_override("panel", ost)
	opp.add_child(UI.disp("%s  x  %s" % [String(d.get("club", "")).to_upper(), String(d.get("opp", "")).to_upper()], 34, Color.WHITE))
	opp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var oc := CenterContainer.new()
	oc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc.position = Vector2(0, vp.y * 0.305)
	oc.size = Vector2(vp.x, 64)
	oc.add_child(opp)
	stage.add_child(oc)
	oc.modulate.a = 0.0
	oc.create_tween().tween_property(oc, "modulate:a", 1.0, 0.25).set_delay(0.35)
	for i in 6:
		get_tree().create_timer(0.9 + i * 0.18).timeout.connect(func():
			if is_instance_valid(stage):
				Motion.flare(stage, Vector2(randf_range(0.1, 0.9) * vp.x, randf_range(0.1, 0.4) * vp.y), Color.WHITE, 180, 0.3))
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(stage): FX.confetti(stage, Vector2(vp.x / 2, vp.y * 0.35), 120, [cols[0], cols[1], UI.GOLD, Color.WHITE]))
	if not await _wait(2.8): return _out()
	await _out()

## v19.6: o herói animado entra correndo pela esquerda até o centro e faz a comemoração
## (anims em sequência; a última fica parada no quadro final). gy = linha dos pés.
func _celebrate(stage: Control, hero: String, cols: Array, gy: float, px: float, delay: float, seq: Array) -> void:
	var vp := get_viewport_rect().size
	var me := HeroAnim.make(hero, [Color(cols[0]), Color(cols[1])] if cols.size() >= 2 else [], "correr", px)
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.set_number(HeroAnim.hero_wears_ten())
	me.foot = Vector2(-vp.x * 0.25, gy)
	me.visible = false
	stage.add_child(me)
	if not await _wait(delay): return
	if not is_instance_valid(me): return
	me.visible = true
	var tw := me.create_tween()
	tw.tween_property(me, "foot:x", vp.x * 0.5, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	for a in seq:
		if not is_instance_valid(me) or not HeroAnim.has_anim(String(a)): return
		me.play(String(a))
		AudioManager.sfx("whoosh")
		var dur := HeroAnim.length_of(String(a))
		if String(a) == "joelhada":
			me.create_tween().tween_property(me, "foot:x", vp.x * 0.62, dur).set_ease(Tween.EASE_OUT)
			if is_instance_valid(stage): _dust(stage, me.foot, Vector2(-1, 0))
		if not await _wait(dur): return
	if is_instance_valid(me) and is_instance_valid(stage):
		Motion.flare(stage, me.foot - Vector2(0, vp.y * 0.12), Color(1, 0.95, 0.7), 260, 0.4)

## Derrota: curta e sóbria: chuva, luzes fracas, rosto triste e o placar.
func _defeat(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var stage := _base("vestiario", Color(0.02, 0.03, 0.08, 0.62))
	var rain := CPUParticles2D.new()
	rain.amount = 90
	rain.lifetime = 0.9
	rain.preprocess = 0.9
	rain.position = Vector2(vp.x / 2, -20)
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(vp.x * 0.6, 10)
	rain.direction = Vector2(0.15, 1)
	rain.spread = 3
	rain.gravity = Vector2(0, 900)
	rain.initial_velocity_min = 700
	rain.initial_velocity_max = 900
	rain.scale_amount_min = 1.0
	rain.scale_amount_max = 2.0
	rain.color = Color(0.7, 0.8, 1.0, 0.35)
	stage.add_child(rain)
	var face := UI.portrait(Assets.hero_face(String(d.get("hero", "M01")), "triste"), 230, Color("#5a6a8a"))
	face.position = Vector2(vp.x / 2 - 115, vp.y * 0.2)
	face.modulate = Color(0.8, 0.85, 1.0, 0.0)
	stage.add_child(face)
	face.create_tween().tween_property(face, "modulate:a", 1.0, 0.6)
	var sc: Array = d.get("sc", [0, 1])
	var walk: bool = HeroAnim.available() and not Motion.reduced() and d.has("hero")
	var up := 0.085 if walk else 0.0   # abre espaço para o herói que passa embaixo
	_big_text(stage, "%d  x  %d" % [int(sc[0]), int(sc[1])], vp.y * (0.5 - up), Color(0.85, 0.88, 0.95), Color.BLACK, 100, 0.4)
	_big_text(stage, "DERROTA", vp.y * (0.62 - up), Color("#ff6a78"), Color.BLACK, 90, 0.6)
	var line := UI.label("\"%s\"" % defeat_quote(int(sc[0]), int(sc[1]), bool(d.get("pen", false))), UI.FS, Color(1, 1, 1, 0.8), false, HORIZONTAL_ALIGNMENT_CENTER)
	line.size = Vector2(vp.x - 60, 60)
	line.position = Vector2(30, vp.y * (0.64 if walk else 0.76))
	line.modulate.a = 0.0
	stage.add_child(line)
	line.create_tween().tween_property(line, "modulate:a", 1.0, 0.5).set_delay(0.9)
	# v26.1: o apito vem de quem chama (match_screen); o "ooh" da torcida entra com o título DERROTA (0,6 s), não na tela vazia
	stage.create_tween().tween_callback(func(): AudioManager.sfx("ooh")).set_delay(0.6)
	# v19.8: o herói atravessa o gramado devagar, na chuva (luz fria). v25.6: maior e mais visível;
	# para no meio do campo de frente, cabisbaixo, antes de sair.
	if walk:
		var me := _end_hero(stage, d, "andar", vp.y * 0.2 / 115.0, Vector2(vp.x * 0.12, vp.y * 0.89))
		if me:
			me.speed = 0.7
			me.modulate = Color(0.86, 0.9, 1.0, 0.0)
			var tw := me.create_tween()
			tw.tween_property(me, "modulate:a", 1.0, 0.45)
			tw.parallel().tween_property(me, "foot:x", vp.x * 0.5, 1.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func():
				if is_instance_valid(me) and HeroAnim.has_anim("frente"): me.play("frente"))
	if not await _wait(2.8): return _out()
	await _out()

## v25.7: frase da vitória conforme o placar (goleada, sem sofrer gol, no sufoco).
## pts: o jogo vale pontos (liga); pen: decidido nos pênaltis. Mata-mata e pênaltis não falam em pontos.
static func victory_quote(a: int, b: int, pts: bool = true, pen: bool = false) -> String:
	if pen: return "Nervos de aço! Classificado nos pênaltis."
	if a - b >= 3: return "Show de bola! Atuação de gala."
	if b == 0: return "Vitória com o gol fechado lá atrás."
	if not pts: return "Vitória no mata-mata! O caminho segue."
	if a - b == 1: return "Suado, mas os três pontos são nossos!"
	return "Três pontos na conta. Que siga assim!"

## v25.6: frase da derrota conforme o placar (apertada, pesada, sem marcar).
static func defeat_quote(a: int, b: int, pen: bool = false) -> String:
	if pen: return "Caiu nos pênaltis. Dói, mas o time lutou até o fim."
	if b - a >= 3: return "Dia duro. Erguer a cabeça e trabalhar dobrado."
	if a == 0: return "Faltou o gol. Na próxima a bola entra."
	if b - a == 1: return "Perdeu no detalhe. Cabeça erguida, o próximo jogo é a resposta."
	return "Cabeça erguida. O próximo jogo é a resposta."

## v25.6: frase do empate conforme o placar.
static func draw_quote(a: int, _b: int) -> String:
	if a == 0: return "Jogo travado. Um ponto e muita coisa para ajustar."
	if a >= 3: return "Que jogo! Ninguém merecia perder."
	return "Um ponto na conta. Agora é virar a chave."

## v19.9: herói animado para as cenas de fim de jogo e de apresentação (null sem a folha / reduzido).
func _end_hero(stage: Control, d: Dictionary, anim: String, px: float, foot: Vector2) -> HeroAnim:
	if not HeroAnim.available() or Motion.reduced() or not d.has("hero"): return null
	var cols: Array = d.get("cols", [])
	var me := HeroAnim.make(String(d.get("hero", "M01")), [Color(cols[0]), Color(cols[1])] if cols.size() >= 2 else [], anim, px)
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.set_number(HeroAnim.hero_wears_ten() if not d.has("num") else int(d.num) == 10)
	me.foot = foot
	stage.add_child(me)
	return me

## v19.9 Empate: luz neutra, os dois escudos frente a frente, o placar e "EMPATE" prateado; o herói
## entra andando e para com as mãos na cintura (quadros "bracos").
func _draw_end(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var cols: Array = d.get("cols", [UI.RED, Color.WHITE])
	var stage := _base("jogo", Color(0.05, 0.07, 0.1, 0.62))
	AudioManager.sfx("whistle")
	var silver := Color("#c9d2de")
	for k in 2:
		var club := String(d.get("club" if k == 0 else "opp", ""))
		var cr := UI.tex(Assets.crest(club), Vector2(190, 190))
		cr.size = Vector2(190, 190)
		cr.pivot_offset = Vector2(95, 95)
		var x_to := vp.x * (0.27 if k == 0 else 0.73) - 95.0
		cr.position = Vector2(x_to + (-vp.x * 0.5 if k == 0 else vp.x * 0.5), vp.y * 0.13)
		stage.add_child(cr)
		cr.create_tween().tween_property(cr, "position:x", x_to, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	var vs := UI.disp("X", 64, silver, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
	vs.size = Vector2(vp.x, 80)
	vs.position = Vector2(0, vp.y * 0.13 + 55)
	vs.modulate.a = 0.0
	stage.add_child(vs)
	vs.create_tween().tween_property(vs, "modulate:a", 1.0, 0.3).set_delay(0.45)
	var walk := HeroAnim.available() and not Motion.reduced() and d.has("hero")
	var sc: Array = d.get("sc", [1, 1])
	var score := _big_text(stage, "%d  x  %d" % [int(sc[0]), int(sc[1])], vp.y * (0.33 if walk else 0.4), Color.WHITE, Color.BLACK, 110, 0.5)
	score.create_tween().tween_callback(func(): AudioManager.sfx("impact")).set_delay(0.8)
	_big_text(stage, "EMPATE", vp.y * (0.45 if walk else 0.53), silver, Color("#2a3140"), 110, 0.8)
	var line := UI.label("\"%s\"" % draw_quote(int(sc[0]), int(sc[1])), UI.FS, Color(1, 1, 1, 0.78), false, HORIZONTAL_ALIGNMENT_CENTER)
	line.size = Vector2(vp.x - 60, 60)
	line.position = Vector2(30, vp.y * (0.57 if walk else 0.68))
	line.modulate.a = 0.0
	stage.add_child(line)
	line.create_tween().tween_property(line, "modulate:a", 1.0, 0.4).set_delay(1.0)
	var me := _end_hero(stage, d, "andar", vp.y * 0.22 / 115.0, Vector2(-vp.x * 0.15, vp.y * 0.89))
	if me:
		var tw := me.create_tween()
		tw.tween_property(me, "foot:x", vp.x * 0.5, 1.5).set_delay(0.3)
		tw.tween_callback(func():
			if is_instance_valid(me) and HeroAnim.has_anim("bracos"): me.play("bracos"))
	if not await _wait(2.8): return _out()
	await _out()

## v19.9 Apresentação no clube novo (transferência): fundo da sala de contratos, escudo do clube que
## cresce com raios, o herói entra com o uniforme novo e para de frente para os fotógrafos (flashes);
## "APRESENTADO!" e o nome do clube; no fim ergue os braços.
func _signing(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var cols: Array = d.get("cols", [UI.RED, Color.WHITE])
	var stage := _base("transferencia", Color(Color(cols[0]).darkened(0.6), 0.5))
	AudioManager.sfx("applause")
	Motion.rays(stage, Vector2(vp.x / 2, vp.y * 0.24), vp.x * 1.5, Color(cols[0]).lightened(0.3), 3.0, 0.4, 14.0)
	var crest := UI.tex(Assets.crest(String(d.get("club", ""))), Vector2(240, 240))
	crest.size = Vector2(240, 240)
	crest.position = Vector2(vp.x / 2 - 120, vp.y * 0.11)
	crest.pivot_offset = Vector2(120, 120)
	crest.scale = Vector2(0.1, 0.1)
	stage.add_child(crest)
	crest.create_tween().tween_property(crest, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Motion.shine_tex(crest, 1.4, 0.6)
	var hero_ok := HeroAnim.available() and not Motion.reduced() and d.has("hero")
	_big_text(stage, "APRESENTADO!", vp.y * (0.33 if hero_ok else 0.4), UI.GOLD, Color(cols[0]).darkened(0.35), 96, 0.5)
	var nm := _big_text(stage, String(d.get("club", "")).to_upper(), vp.y * (0.43 if hero_ok else 0.52), Color.WHITE, Color.BLACK, 60, 0.75)
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.clip_text = false
	if d.has("years"):
		var yl := UI.label("Contrato de %d anos" % int(d.years), UI.FS, Color(1, 1, 1, 0.8), true, HORIZONTAL_ALIGNMENT_CENTER)
		yl.size = Vector2(vp.x, 40)
		yl.position = Vector2(0, vp.y * (0.52 if hero_ok else 0.62))
		yl.modulate.a = 0.0
		stage.add_child(yl)
		yl.create_tween().tween_property(yl, "modulate:a", 1.0, 0.3).set_delay(1.0)
	# flashes dos fotógrafos dos dois lados
	for i in 10:
		get_tree().create_timer(0.6 + i * 0.17).timeout.connect(func():
			if is_instance_valid(stage):
				var side := -1.0 if i % 2 == 0 else 1.0
				Motion.flare(stage, Vector2(vp.x * (0.5 + side * randf_range(0.28, 0.45)), vp.y * randf_range(0.6, 0.85)), Color.WHITE, 200, 0.25)
				if i % 3 == 0: AudioManager.sfx("click"))
	var me := _end_hero(stage, d, "andar", vp.y * 0.24 / 115.0, Vector2(-vp.x * 0.15, vp.y * 0.89))
	if me:
		var tw := me.create_tween()
		tw.tween_property(me, "foot:x", vp.x * 0.5, 1.2).set_delay(0.4)
		tw.tween_callback(func():
			if is_instance_valid(me): me.play("frente"))
		tw.tween_interval(0.6)
		tw.tween_callback(func():
			if is_instance_valid(me):
				me.play("comemorar")
				Motion.flare(stage, me.foot - Vector2(0, vp.y * 0.13), Color(1, 0.95, 0.7), 260, 0.4))
	else:
		var face := UI.portrait(Assets.hero_face(String(d.get("hero", "M01")), "comemorando"), 200, UI.GOLD)
		face.position = Vector2(vp.x / 2 - 100, vp.y * 0.68)
		stage.add_child(face)
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_instance_valid(stage): FX.confetti(stage, Vector2(vp.x / 2, vp.y * 0.3), 90, [cols[0], cols[1], UI.GOLD, Color.WHITE]))
	if not await _wait(3.4): return _out()
	await _out()

## Título: o troféu sobe girando a luz, fogos de artifício, "CAMPEÃO!" e o nome da competição.
func _trophy(d: Dictionary) -> void:
	var vp := get_viewport_rect().size
	var cols: Array = d.get("cols", [UI.RED, Color.WHITE])
	# v19.3: fundo do estádio escurecido (o fundo "troféus" tinha uma taça gigante disputando
	# com a taça de verdade) + pedestal iluminado onde o troféu pousa.
	var stage := _base("jogo", Color(0.1, 0.06, 0.0, 0.68))
	AudioManager.sfx("fanfare")
	AudioManager.sfx("applause")
	Motion.rays(stage, Vector2(vp.x / 2, vp.y * 0.36), vp.x * 1.8, UI.GOLD, 3.2, 0.6, 18.0)
	var ped := Panel.new()
	var pst := UI.sb(Color("#1a1206"), UI.GOLD.darkened(0.2), 3, 14, 0)
	pst.shadow_color = Color(1, 0.8, 0.3, 0.35)
	pst.shadow_size = 26
	ped.add_theme_stylebox_override("panel", pst)
	ped.size = Vector2(380, 46)
	ped.position = Vector2(vp.x / 2 - 190, vp.y * 0.14 + 394)
	ped.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ped.modulate.a = 0.0
	stage.add_child(ped)
	ped.create_tween().tween_property(ped, "modulate:a", 1.0, 0.3).set_delay(0.45)
	var tro := UI.tex(Assets.tex(String(d.get("trophy", "res://assets/trophies/liga.png"))), Vector2(340, 420))
	tro.size = Vector2(340, 420)
	tro.position = Vector2(vp.x / 2 - 170, vp.y + 20)
	tro.pivot_offset = Vector2(170, 210)
	stage.add_child(tro)
	var tw := tro.create_tween()
	tw.tween_property(tro, "position:y", vp.y * 0.14, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		AudioManager.sfx("trophy")   # v26.1: som próprio da taça (antes o "impact" genérico)
		if is_instance_valid(stage):
			Motion.flare(stage, Vector2(vp.x / 2, vp.y * 0.3), Color.WHITE, 520, 0.6)
			Motion.ring(stage, Vector2(vp.x / 2, vp.y * 0.36), UI.GOLD, 700, 0.6))
	Motion.shine_tex(tro, 1.4, 0.8)
	var bob := tro.create_tween().set_loops()
	bob.tween_property(tro, "rotation_degrees", 2.5, 0.9).set_delay(0.8).set_trans(Tween.TRANS_SINE)
	bob.tween_property(tro, "rotation_degrees", -2.5, 0.9).set_trans(Tween.TRANS_SINE)
	# v19.6: com o herói animado embaixo, o texto sobe um pouco para abrir espaço
	var with_hero: bool = HeroAnim.available() and not Motion.reduced() and d.has("hero")
	_big_text(stage, "CAMPEÃO!", vp.y * (0.55 if with_hero else 0.62), UI.GOLD, Color("#5a3a00"), 130, 0.85)
	var nm := UI.disp(String(d.get("name", "")).to_upper(), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	nm.size = Vector2(vp.x, 56)
	nm.position = Vector2(0, vp.y * (0.668 if with_hero else 0.76))
	nm.modulate.a = 0.0
	stage.add_child(nm)
	nm.create_tween().tween_property(nm, "modulate:a", 1.0, 0.4).set_delay(1.1)
	# v19.6: o herói entra correndo e escorrega de joelhos na frente da taça
	if with_hero:
		_celebrate(stage, String(d.get("hero", "M01")), cols, vp.y * 0.89, vp.y * 0.2 / 115.0, 1.2, ["joelhada"])
	# fogos: estouros de cor em pontos aleatórios
	for i in 8:
		get_tree().create_timer(0.9 + i * 0.25).timeout.connect(func():
			if is_instance_valid(stage):
				var at := Vector2(randf_range(0.12, 0.88) * vp.x, randf_range(0.1, 0.45) * vp.y)
				var fc: Color = [UI.GOLD, cols[0], Color.WHITE, cols[1]][i % 4]
				Firework.spawn(stage, at, fc if fc.get_luminance() > 0.15 else UI.GOLD, randf_range(240.0, 360.0))
				Motion.burst(stage, at, fc, 10)
				# v26.1: estouro de fogos em metade dos rojões (todos juntos encheriam as 8 vozes e cortariam o aplauso)
				AudioManager.sfx("firework" if i % 2 == 0 else "sparkle"))
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(stage): FX.confetti(stage, Vector2(vp.x / 2, vp.y * 0.3), 140, [UI.GOLD, Color.WHITE, cols[0]]))
	if not await _wait(3.2): return _out()
	await _out()


# ======================================================================
# LANCES DE DESTAQUE (v19.3): DESARME e DRIBLE
# ======================================================================
## Cena curta (~1,6 s) de um lance seu que deu certo. kind: "desarme" ou "drible".
## Toque pula. Devolve quando termina.
static func play_moment(host: Control, kind: String, hero: String, minute: int, nick: String, team_cols: Array = []) -> void:
	var sc := GoalScene.new()
	sc.name = "MomentScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	await sc._moment(kind, hero, minute, nick, team_cols)
	if is_instance_valid(sc): sc.queue_free()

func _moment(kind: String, hero: String, minute: int, nick: String, team_cols: Array) -> void:
	var vp := get_viewport_rect().size
	var c0: Color = team_cols[0] if team_cols.size() > 0 else UI.RED
	var c1: Color = team_cols[1] if team_cols.size() > 1 else Color.WHITE
	var stage := _base("jogo", Color(c0.darkened(0.65), 0.55))
	# faixa diagonal na cor do time varre a tela
	var band := Polygon2D.new()
	band.color = Color(c0, 0.8)
	band.polygon = PackedVector2Array([Vector2(0, vp.y * 0.36), Vector2(vp.x, vp.y * 0.26), Vector2(vp.x, vp.y * 0.56), Vector2(0, vp.y * 0.66)])
	band.position.x = -vp.x * 1.1
	stage.add_child(band)
	band.create_tween().tween_property(band, "position:x", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var band2 := Polygon2D.new()
	band2.color = Color(c1 if c1.v > 0.3 else UI.GOLD, 0.9)
	band2.polygon = PackedVector2Array([Vector2(0, vp.y * 0.665), Vector2(vp.x, vp.y * 0.565), Vector2(vp.x, vp.y * 0.58), Vector2(0, vp.y * 0.68)])
	band2.position.x = vp.x * 1.1
	stage.add_child(band2)
	band2.create_tween().tween_property(band2, "position:x", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Motion.speedlines(stage, 1.3, Color.WHITE, 0.3)
	for i in 2:
		await get_tree().process_frame
		if not is_inside_tree(): return
	var mhd := pick_hd(MOMENT_HD, kind, _moment_anim_name)
	if mhd != "":
		_moment_hd(mhd, kind, hero, stage, vp, c0, c1)
	elif HeroAnim.available():
		_moment_anim(kind, hero, stage, vp, c0, c1)
	else:
		_moment_static(kind, hero, stage, vp, c0, c1)
	var title := "DESARME!" if kind == "desarme" else "DRIBLE!"
	_big_text(stage, title, vp.y * 0.69, Color.WHITE, c0.darkened(0.35), 120, 0.28)
	var lt := PanelContainer.new()
	var lst := UI.sb(Color(0, 0, 0, 0.8), UI.GOLD, 0, 10, 16)
	lst.border_width_left = 8
	lt.add_theme_stylebox_override("panel", lst)
	lt.add_child(UI.disp("%s'  ·  %s" % [mtxt(minute), nick.to_upper()], 38, UI.GOLD))
	lt.position = Vector2(-vp.x, vp.y * 0.81)
	lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(lt)
	lt.create_tween().tween_property(lt, "position:x", 24.0, 0.3).set_delay(0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(stage): AudioManager.sfx("crowd_roar")
	if not await _wait(1.8): return _out()
	await _out()

# ======================================================================
# v19.5: ENTRADA EM CAMPO e LESÃO (herói animado pela folha de sprites)
# ======================================================================
## Estádio visto de lado para a entrada dos times: túnel à esquerda, arquibancada com bandeiras
## tremulando nas cores do clube, faixa da torcida, refletores e flashes, gramado com a linha.
class WalkOut extends Control:
	var c0 := Color.RED
	var c1 := Color.BLACK
	var t := 0.0
	var _bulbs: Array = []
	func _ready() -> void:
		for i in 26:
			_bulbs.append([randf(), randf_range(0.2, 0.5), randf() * TAU, randf_range(3.0, 7.0)])
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		# refletores: dois cones de luz descendo dos cantos
		for side in [0.0, 1.0]:
			var top := Vector2(w * (0.06 + side * 0.88), h * 0.05)
			var pts := PackedVector2Array([top, Vector2(w * (0.25 + side * 0.25), h * 0.86), Vector2(w * (0.55 + side * 0.25), h * 0.86)])
			if side > 0.5: pts = PackedVector2Array([top, Vector2(w * 0.2, h * 0.86), Vector2(w * 0.5, h * 0.86)])
			var a := 0.13 + 0.03 * sin(t * 2.0 + side * 2.0)
			draw_polygon(pts, PackedColorArray([Color(1, 1, 0.9, a), Color(1, 1, 0.9, 0.0), Color(1, 1, 0.9, 0.0)]))
			draw_circle(top, 26.0, Color(1, 1, 0.95, 0.9))
			draw_circle(top, 60.0, Color(1, 1, 0.9, 0.18))
		# flashes de celular/câmera na arquibancada
		for b in _bulbs:
			var on := sin(t * float(b[3]) + float(b[2])) > 0.86
			if on: draw_circle(Vector2(float(b[0]) * w, (0.2 + float(b[1]) * 0.42) * h), 3.5, Color(1, 1, 1, 0.95))
		# bandeiras tremulando (listradas nas cores do clube)
		for i in 7:
			var bx := w * (0.12 + i * 0.135)
			var by := h * (0.36 + 0.03 * float(i % 2))
			draw_line(Vector2(bx, by), Vector2(bx, by + h * 0.12), Color(0.85, 0.85, 0.85, 0.9), 3.0)
			var fw := w * 0.1
			var fh := h * 0.045
			var segs := 8
			for k in 3:
				var poly := PackedVector2Array()
				for j in segs + 1:
					var x := float(j) / segs * fw
					var y0 := fh * float(k) / 3.0 + sin(t * 6.0 + x * 0.06 + i) * 6.0 * (x / fw)
					poly.append(Vector2(bx + x, by + y0))
				for j in range(segs, -1, -1):
					var x := float(j) / segs * fw
					var y1 := fh * float(k + 1) / 3.0 + sin(t * 6.0 + x * 0.06 + i) * 6.0 * (x / fw)
					poly.append(Vector2(bx + x, by + y1))
				draw_colored_polygon(poly, c0 if k != 1 else (c1 if c1.v > 0.15 or c0.v < 0.3 else Color.WHITE))
		# faixa da torcida (ondulando) — o texto fica num Label por cima
		var fy := h * 0.555
		var fx0 := w * 0.3
		var fx1 := w * 0.98
		var n := 14
		for j in n:
			var xa := lerpf(fx0, fx1, float(j) / n)
			var xb := lerpf(fx0, fx1, float(j + 1) / n)
			var oa := sin(t * 3.0 + j * 0.6) * 4.0
			var ob := sin(t * 3.0 + (j + 1) * 0.6) * 4.0
			var col := c0.darkened(0.08 * float(j % 2))
			draw_colored_polygon(PackedVector2Array([Vector2(xa, fy + oa), Vector2(xb, fy + ob), Vector2(xb, fy + h * 0.06 + ob), Vector2(xa, fy + h * 0.06 + oa)]), col)
		# gramado e linha lateral
		draw_rect(Rect2(0, h * 0.66, w, h * 0.34), Color("#1f6a34"))
		for k in 6:
			draw_rect(Rect2(0, h * (0.66 + k * 0.057), w, h * 0.028), Color("#24793b"))
		draw_rect(Rect2(0, h * 0.66, w, 5), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(0, h * 0.655, w, h * 0.008), Color(0, 0, 0, 0.35))
		# túnel (arco escuro com luz no fundo)
		var tx := w * 0.0
		var tw := w * 0.26
		var ty := h * 0.44
		draw_rect(Rect2(tx, ty, tw, h * 0.225), Color("#2b2f36"))
		draw_rect(Rect2(tx + tw * 0.12, ty + h * 0.025, tw * 0.76, h * 0.2), Color("#08090c"))
		draw_circle(Vector2(tx + tw * 0.5, ty + h * 0.12), tw * 0.28, Color(1, 0.95, 0.8, 0.12))
		draw_rect(Rect2(tx, ty - h * 0.02, tw, h * 0.02), c0)
		for k in 4:
			draw_circle(Vector2(tx + tw * (0.2 + k * 0.2), ty + h * 0.012), 4.0, Color(1, 1, 0.85, 0.9))

## Entrada em campo antes de um jogo grande. title: "ESTREIA!", "FINAL!"... sub: "Clube x Rival".
static func play_entrance(host: Control, hero: String, cols: Array, title: String, sub: String, opp_cols: Array = []) -> void:
	var sc := GoalScene.new()
	sc.name = "EntranceScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	await sc._entrance(hero, cols, title, sub, opp_cols)
	if is_instance_valid(sc): sc.queue_free()

func _entrance(hero: String, cols: Array, title: String, sub: String, opp_cols: Array = []) -> void:
	var vp := get_viewport_rect().size
	var c0: Color = cols[0] if cols.size() > 0 else UI.RED
	var c1: Color = cols[1] if cols.size() > 1 else Color.BLACK
	var stage := _base("jogo", Color(0.02, 0.03, 0.08, 0.55))
	var wo := WalkOut.new()
	wo.c0 = c0
	wo.c1 = c1
	wo.set_anchors_preset(Control.PRESET_FULL_RECT)
	wo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(wo)
	# texto da faixa: claro em faixa escura, escuro em faixa clara (amarelo, branco)
	var ftc := Color.WHITE if c0.get_luminance() < 0.55 else Color("#14161c")
	var fl := UI.disp("VAMOS, CAMPEÃO!" if title != "ESTREIA!" else "BEM-VINDO, CRAQUE!", 34, ftc, HORIZONTAL_ALIGNMENT_CENTER)
	fl.size = Vector2(vp.x * 0.68, vp.y * 0.06)
	fl.position = Vector2(vp.x * 0.3, vp.y * 0.555)
	fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage.add_child(fl)
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return
	AudioManager.sfx("applause")
	AudioManager.sfx("crowd_roar")
	var px := vp.y * 0.25 / 115.0
	var gy := vp.y * 0.86
	var mates: Array = ["M02", "M03", "M04", "M05", "M01"].filter(func(x): return x != hero)
	var walkers: Array = []
	# v21.3: ao fundo (menor e mais escura), a fila do adversário com o árbitro na frente, saindo
	# do túnel junto com a nossa. Param à esquerda, o árbitro entre os dois times.
	# Corpos genéricos da mesma folha, só com o uniforme do outro time.
	var ox := vp.x * 0.13
	if opp_cols.size() >= 2:
		var back: Array = [["REF", [Color("#17181c"), Color("#26272c")]]]
		for k in 4: back.append(["M0%d" % (k + 2), opp_cols])
		for k in back.size():
			var b := HeroAnim.make(String(back[k][0]) if k > 0 else "M03", back[k][1], "andar", px * 0.72)
			b.name = "Arbitro" if k == 0 else "Adv%d" % k
			b.set_anchors_preset(Control.PRESET_FULL_RECT)
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b.foot = Vector2(ox, gy - vp.y * 0.07)
			b.modulate = Color(0.46, 0.47, 0.55) if k > 0 else Color(0.62, 0.62, 0.66)
			b.set_number(false)
			b.visible = false
			b.t = randf() * 0.5
			stage.add_child(b)
			var bx: float = vp.x * (0.37 - k * 0.09)   # árbitro no meio, o adversário à esquerda
			var btw := b.create_tween()
			btw.tween_interval(0.05 + k * (vp.x * 0.15) / (vp.x * 0.4))
			btw.tween_callback(func(): b.visible = true)
			btw.tween_property(b, "foot:x", bx, (bx - ox) / (vp.x * 0.4))
			btw.tween_callback(func(): b.play("frente"))
		set_meta("back_file", back.size())
	# fila: um companheiro na frente, o herói, e mais três atrás. Saem do túnel em fila e chegam juntos.
	var order: Array = [mates[0], hero, mates[1], mates[2], mates[3]]
	var tx := vp.x * 0.13
	var walk_v := vp.x * 0.4
	for i in order.size():
		var me_i: bool = order[i] == hero
		var a := HeroAnim.make(String(order[i]), [c0, c1], "andar", px if me_i else px * 0.92)
		a.set_anchors_preset(Control.PRESET_FULL_RECT)
		a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		a.foot = Vector2(tx, gy if me_i else gy - vp.y * 0.012)
		a.modulate = Color.WHITE if me_i else Color(0.52, 0.53, 0.6)
		a.set_number(me_i and HeroAnim.hero_wears_ten())
		a.visible = false
		a.t = randf() * 0.5
		stage.add_child(a)
		walkers.append(a)
	# o herói por cima dos outros
	stage.move_child(walkers[1], stage.get_child_count() - 1)
	for i in walkers.size():
		var a: HeroAnim = walkers[i]
		var tw := a.create_tween()
		# com o adversário em campo, o seu time fica na metade direita (o herói continua em destaque)
		var gap := 0.1 if opp_cols.size() >= 2 else 0.16
		var stop_x: float = vp.x * ((0.95 if opp_cols.size() >= 2 else 0.88) - i * gap)
		tw.tween_interval(0.15 + i * (vp.x * gap) / walk_v)
		tw.tween_callback(func(): a.visible = true)
		tw.tween_property(a, "foot:x", stop_x, (stop_x - tx) / walk_v)
		if i == 1:
			tw.tween_callback(func():
				a.play("bracos")
				if is_instance_valid(stage):
					Motion.flare(stage, a.foot - Vector2(0, vp.y * 0.13), UI.GOLD, 380, 0.6)
					AudioManager.sfx("crowd_roar"))
		else:
			tw.tween_callback(func(): a.play("frente"))
	_big_text(stage, title, vp.y * 0.1, Color.WHITE, c0.darkened(0.35), 110 if title.length() <= 10 else 76, 0.25)
	var lt := PanelContainer.new()
	var lst := UI.sb(Color(0, 0, 0, 0.8), UI.GOLD, 0, 10, 16)
	lst.border_width_left = 8
	lt.add_theme_stylebox_override("panel", lst)
	lt.add_child(UI.disp(sub.to_upper(), 34, UI.GOLD))
	lt.position = Vector2(-vp.x, vp.y * 0.2)
	lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(lt)
	lt.create_tween().tween_property(lt, "position:x", 24.0, 0.3).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not await _wait(3.9): return _out()
	await _out()

## Lesão no fim do jogo: o herói cai segurando a perna; tela avermelhada e o tempo fora.
static func play_injury(host: Control, hero: String, days: int, cols: Array) -> void:
	var sc := GoalScene.new()
	sc.name = "InjuryScene"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	await sc._injury(hero, days, cols)
	if is_instance_valid(sc): sc.queue_free()

func _injury(hero: String, days: int, cols: Array) -> void:
	var vp := get_viewport_rect().size
	var c0: Color = cols[0] if cols.size() > 0 else UI.RED
	var c1: Color = cols[1] if cols.size() > 1 else Color.BLACK
	var stage := _base("jogo", Color(0.35, 0.02, 0.04, 0.55))
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return
	var px := vp.y * 0.34 / 115.0
	var gy := vp.y * 0.86
	var me := HeroAnim.make(hero, [c0, c1], "correr", px)
	me.set_number(HeroAnim.hero_wears_ten())
	me.set_anchors_preset(Control.PRESET_FULL_RECT)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.foot = Vector2(-vp.x * 0.2, gy)
	stage.add_child(me)
	var tw := me.create_tween()
	tw.tween_property(me, "foot:x", vp.x * 0.5, 0.45)
	tw.tween_callback(func():
		me.play("lesao")
		AudioManager.sfx("fall")
		AudioManager.sfx("ooh")
		if is_instance_valid(stage):
			FX.shake(stage, 10.0, 0.3)
			FX.flash(stage, UI.RED, 0.35, 0.5)
			_dust(stage, me.foot, Vector2(1, 0)))
	# caído, o corpo fica à esquerda da cabeça: desliza até o centro da tela
	tw.tween_property(me, "foot:x", vp.x * 0.68, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# cruz médica pulsando (placa branca com a cruz vermelha)
	var cs := vp.x * 0.2
	var cross := Panel.new()
	cross.add_theme_stylebox_override("panel", UI.sb(Color.WHITE, UI.RED, 6, int(cs * 0.22), 0))
	cross.size = Vector2(cs, cs)
	cross.position = Vector2(vp.x * 0.5 - cs * 0.5, vp.y * 0.13)
	cross.pivot_offset = Vector2(cs, cs) * 0.5
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [Rect2(cs * 0.39, cs * 0.16, cs * 0.22, cs * 0.68), Rect2(cs * 0.16, cs * 0.39, cs * 0.68, cs * 0.22)]:
		var bar := ColorRect.new()
		bar.color = UI.RED
		bar.position = r.position
		bar.size = r.size
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.add_child(bar)
	cross.modulate.a = 0.0
	cross.scale = Vector2(0.4, 0.4)
	stage.add_child(cross)
	var ct := cross.create_tween()
	ct.tween_interval(0.5)
	ct.tween_property(cross, "modulate:a", 1.0, 0.15)
	ct.parallel().tween_property(cross, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ct.tween_property(cross, "scale", Vector2(1.1, 1.1), 0.35).set_trans(Tween.TRANS_SINE)
	ct.tween_property(cross, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)
	_big_text(stage, "LESÃO", vp.y * 0.3, Color.WHITE, UI.RED.darkened(0.3), 130, 0.55)
	var lt := PanelContainer.new()
	var lst := UI.sb(Color(0, 0, 0, 0.8), UI.RED, 0, 10, 16)
	lst.border_width_left = 8
	lt.add_theme_stylebox_override("panel", lst)
	lt.add_child(UI.disp("%d DIAS FORA" % days, 40, Color("#ff8a96")))
	lt.position = Vector2(-vp.x, vp.y * 0.45)
	lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(lt)
	lt.create_tween().tween_property(lt, "position:x", 24.0, 0.3).set_delay(0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	lt.create_tween().tween_callback(func(): AudioManager.sfx("whoosh")).set_delay(0.8)   # v26.1: a faixa "X DIAS FORA" entra com som
	if not await _wait(2.6): return _out()
	await _out()
