class_name FigArt
extends RefCounted
## Jogador em pé (v19.4): o mesmo boneco em todas as telas (campo da partida, treino, pênaltis,
## cena do gol). Tudo em UNIDADES: pés em (0,0), cabeça em y≈-2.45, ombros ±0.45. Quem chama
## posiciona/escala com draw_set_transform(pés, rotação, Vector2(u, u)) e depois volta ao normal.

## Elipse girada (sombras, chuteiras).
static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, ang: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(ang))
	ci.draw_colored_polygon(pts, col)

## Corpo em unidades (pés em 0,0; cabeça em y≈-2.45). Desenhar com draw_set_transform na escala u.
## arms: 0 correndo · 1 comemorando (braços para cima) · 2 goleiro pronto (luvas à frente)
## · 3 goleiro voando (braços esticados acima da cabeça) · 4 braços abertos (equilíbrio no chute).
## kick: pose do chute (perna lançada).
static func fig(ci: CanvasItem, body: Color, edge: Color, shorts: Color, sock: Color, skin: Color, hair: Color, hid: int, fx: float, back: bool, ph: float, run: float, pat: int, arms: int, gloves: bool = false, kick: bool = false) -> void:
	var ink := Color(0.03, 0.04, 0.05, 0.6)
	var s := sin(ph) * run
	var bob := -absf(cos(ph)) * 0.09 * run
	var dir := signf(fx) if absf(fx) > 0.3 else 0.0
	var hip := Vector2(0, -1.0 + bob)
	var boot := Color("#151515")
	# pernas (a de trás primeiro), joelho dobrando na passada
	var legs := [-1.0, 1.0]
	if dir > 0.0: legs = [1.0, -1.0]
	for k in legs:
		var sw: float = s * k
		var spread := 0.19 if arms < 2 else 0.34
		var foot := Vector2(k * spread + sw * 0.3 * dir, -maxf(0.0, sw) * (0.3 if dir == 0.0 else 0.16) + sw * 0.05)
		if kick:
			# chute (visto de trás): perna de apoio fincada, a outra lançada para frente e para cima
			foot = Vector2(-0.16, 0.0) if k < 0.0 else Vector2(0.62, -0.42)
		var h0: Vector2 = hip + Vector2(k * 0.16, 0)
		var knee: Vector2 = (h0 + foot) * 0.5 + Vector2(dir * 0.1 * absf(sw) + k * (0.05 if arms == 2 else 0.0), 0)
		ci.draw_line(h0, knee, ink, 0.34)
		ci.draw_line(knee, foot, ink, 0.32)
		ci.draw_line(h0, knee, skin, 0.24)
		ci.draw_line(knee + Vector2(0, -0.04), foot + Vector2(0, -0.08), sock, 0.24)
		ellipse(ci, foot + Vector2(dir * 0.07, -0.03), 0.19, 0.1, 0.0, ink)
		ellipse(ci, foot + Vector2(dir * 0.07, -0.05), 0.16, 0.08, 0.0, boot)
	# calção
	var sh := PackedVector2Array([Vector2(-0.38, -1.32), Vector2(0.38, -1.32), Vector2(0.41, -0.9), Vector2(0.04, -0.88), Vector2(0, -0.98), Vector2(-0.04, -0.88), Vector2(-0.41, -0.9)])
	for i in sh.size(): sh[i].y += bob
	poly_ink(ci, sh, shorts, ink)
	ci.draw_line(Vector2(0.38, -1.3 + bob), Vector2(0.41, -0.92 + bob), Color(0, 0, 0, 0.18), 0.12)
	# braços atrás do tronco quando ele está de lado (o de trás)
	var sho := [Vector2(-0.43, -1.94 + bob), Vector2(0.43, -1.94 + bob)]
	var hands := []
	for i in 2:
		var k := -1.0 if i == 0 else 1.0
		var a := -s * k
		var hnd: Vector2
		match arms:
			1: hnd = Vector2(k * 0.68, -2.95 + absf(a) * 0.15)
			2: hnd = Vector2(k * 0.78, -2.05 + sin(ph * 0.65) * 0.06)
			3: hnd = Vector2(k * 0.22, -3.25)
			4: hnd = Vector2(k * 0.9, -1.9 + k * 0.12)
			_: hnd = Vector2(k * 0.55 + a * 0.2 * dir, -1.3 + absf(a) * 0.12 * (1.0 if dir != 0.0 else 0.5) - a * 0.05 * (1.0 - absf(dir)))
		hands.append(hnd + Vector2(0, bob))
	# tronco
	var tor := PackedVector2Array([Vector2(-0.45, -1.98), Vector2(-0.3, -2.1), Vector2(0.3, -2.1), Vector2(0.45, -1.98), Vector2(0.38, -1.22), Vector2(-0.38, -1.22)])
	for i in tor.size(): tor[i].y += bob
	poly_ink(ci, tor, body, ink)
	var stripe := edge if edge.v < 0.92 else body.darkened(0.25)
	match pat:
		1:
			for x in [-0.22, 0.0, 0.22]:
				ci.draw_line(Vector2(x, -2.07 + bob), Vector2(x * 0.88, -1.25 + bob), Color(stripe, 0.9), 0.1)
		2:
			ci.draw_line(Vector2(-0.4, -1.98 + bob), Vector2(0.35, -1.3 + bob), Color(stripe, 0.92), 0.16)
		3:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.43, -1.8 + bob), Vector2(0.43, -1.8 + bob), Vector2(0.42, -1.64 + bob), Vector2(-0.42, -1.64 + bob)]), Color(stripe, 0.92))
	# luz e sombra (luz vem da esquerda)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0.16, -2.08 + bob), Vector2(0.3, -2.1 + bob), Vector2(0.45, -1.98 + bob), Vector2(0.38, -1.22 + bob), Vector2(0.14, -1.22 + bob)]), Color(0, 0, 0, 0.14))
	ci.draw_line(Vector2(-0.3, -2.0 + bob), Vector2(-0.32, -1.5 + bob), Color(1, 1, 1, 0.16), 0.09)
	ci.draw_line(Vector2(-0.37, -1.25 + bob), Vector2(0.37, -1.25 + bob), Color(0, 0, 0, 0.22), 0.06)
	# gola
	if back:
		ci.draw_line(Vector2(-0.16, -2.09 + bob), Vector2(0.16, -2.09 + bob), edge, 0.07)
	else:
		ci.draw_polyline(PackedVector2Array([Vector2(-0.16, -2.09 + bob), Vector2(0, -1.92 + bob), Vector2(0.16, -2.09 + bob)]), edge, 0.07)
	# braços (manga curta na cor da camisa, antebraço de pele, luva no goleiro)
	var slv := edge if pat == 0 else body.darkened(0.06)
	for i in 2:
		var s0: Vector2 = sho[i]
		var hnd: Vector2 = hands[i]
		var el := s0.lerp(hnd, 0.5) + Vector2((-1.0 if i == 0 else 1.0) * 0.06, 0)
		ci.draw_line(s0, el, ink, 0.26)
		ci.draw_line(el, hnd, ink, 0.22)
		ci.draw_line(s0, el, body, 0.19)
		ci.draw_line(s0, s0.lerp(el, 0.6), slv, 0.21)
		ci.draw_line(el, hnd, skin if (arms < 2 or arms == 4) else body, 0.15)
		if gloves or arms == 2 or arms == 3:
			ci.draw_circle(hnd, 0.17, Color("#7cff4f"))
			ci.draw_circle(hnd, 0.13, Color("#f4f4f4"))
		else:
			ci.draw_circle(hnd, 0.1, skin)
	# pescoço e cabeça
	var hc := Vector2(fx * 0.05, -2.45 + bob)
	ci.draw_line(Vector2(0, -2.2 + bob), Vector2(0, -2.04 + bob), skin.darkened(0.15), 0.2)
	ci.draw_circle(hc, 0.41, ink)
	ci.draw_circle(hc, 0.36, skin)
	var hcol := hair.lerp(skin, 0.45) if hid % 4 == 2 else hair
	if back:
		ci.draw_circle(hc + Vector2(0, -0.02), 0.355, hcol)
		ci.draw_circle(hc + Vector2(-0.35, 0.04), 0.07, skin.darkened(0.1))
		ci.draw_circle(hc + Vector2(0.35, 0.04), 0.07, skin.darkened(0.1))
	else:
		var cap := PackedVector2Array()
		var off := Vector2(-fx * 0.06, -0.03)
		for i in 13:
			var a := PI + PI * i / 12.0
			cap.append(hc + off + Vector2(cos(a) * 0.375, sin(a) * 0.36))
		cap.append(hc + off + Vector2(0.3, -0.06))
		cap.append(hc + off + Vector2(-0.3, -0.06))
		ci.draw_colored_polygon(cap, hcol)
		var ec := Color("#1a1410")
		if absf(fx) < 0.45:
			ci.draw_circle(hc + Vector2(fx * 0.12 - 0.13, 0.05), 0.05, ec)
			ci.draw_circle(hc + Vector2(fx * 0.12 + 0.13, 0.05), 0.05, ec)
		else:
			ci.draw_circle(hc + Vector2(fx * 0.2, 0.04), 0.05, ec)
		ci.draw_line(hc + Vector2(fx * 0.12 - 0.07, 0.2), hc + Vector2(fx * 0.12 + 0.07, 0.2), Color(0.35, 0.15, 0.1, 0.6), 0.04)
	match hid % 4:
		1:
			for i in 5:
				var a := PI + PI * (i + 0.5) / 5.0
				ci.draw_circle(hc + Vector2(cos(a), sin(a)) * 0.33, 0.12, hcol.lightened(0.07))
		3:
			ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-0.18, -0.3), hc + Vector2(0.14, -0.56), hc + Vector2(0.2, -0.28)]), hcol.lightened(0.12))
	ci.draw_circle(hc + Vector2(-0.13, -0.15), 0.09, Color(1, 1, 1, 0.16))

static func poly_ink(ci: CanvasItem, pts: PackedVector2Array, col: Color, ink: Color) -> void:
	var c := Vector2.ZERO
	for q in pts: c += q
	c /= float(pts.size())
	var big := PackedVector2Array()
	for q in pts: big.append(c + (q - c) * 1.0 + (q - c).normalized() * 0.06)
	ci.draw_colored_polygon(big, ink)
	ci.draw_colored_polygon(pts, col)
