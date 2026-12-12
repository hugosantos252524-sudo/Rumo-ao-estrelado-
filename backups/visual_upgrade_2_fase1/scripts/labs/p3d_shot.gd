class_name P3DShot
extends RefCounted
## PIXEL 3D GOAL LAB: do gesto (swipe) ao chute. Funções puras, testáveis sem cena.
##
## Regras do gesto:
##  - direção horizontal e vertical: o ponto onde o dedo termina é projetado no plano do gol
##    (a mira aparece no gol enquanto o dedo desliza); horizontal = canto, vertical = altura;
##  - comprimento do gesto e velocidade do gesto: força (velocidade da bola);
##  - força demais sobe a bola (pode ir por cima do travessão);
##  - um gesto que faz curva dá efeito à bola (a curva é compensada para a bola ainda ir à mira);
##  - limites: o gesto precisa subir; mira no máximo 7,5 m para o lado e 4,5 m de altura;
##    velocidade da bola entre 13 e 31 m/s.
## O resultado do chute neste laboratório é só do protótipo: nada aqui toca o MatchEngine.

const GOAL_HALF := 3.66
const GOAL_H := 2.44
const MIN_LEN := 0.07          # fração da altura da tela
const MIN_UP := 0.05
const MAX_X := 7.5
const MAX_Y := 4.5
const SPEED_MIN := 13.0
const SPEED_MAX := 31.0
const CURVE_MAX := 6.0         # m/s² de aceleração lateral
const G := 9.8

## points: posições do dedo na tela; dur: duração do gesto (s); h: altura da tela;
## aim: Callable(Vector2) -> Vector3, a projeção de um ponto da tela no plano do gol (z = 0).
static func from_swipe(points: PackedVector2Array, dur: float, h: float, aim: Callable) -> Dictionary:
	var out := {"valid": false, "reason": ""}
	if points.size() < 2:
		out.reason = "Toque rápido: deslize o dedo em direção ao gol."
		return out
	var a := points[0]
	var b := points[points.size() - 1]
	var d := b - a
	var len_n := d.length() / h
	if -d.y / h < MIN_UP:
		out.reason = "Deslize para cima, em direção ao gol."
		return out
	if len_n < MIN_LEN:
		out.reason = "Gesto curto demais."
		return out
	var gspeed := len_n / maxf(dur, 0.04)      # telas por segundo
	var power := power_of(len_n, gspeed)
	var t: Vector3 = aim.call(b)
	t = Vector3(clampf(t.x, -MAX_X, MAX_X), clampf(t.y, 0.12, MAX_Y), 0.0)
	if power > 0.86: t.y += (power - 0.86) * 9.0     # chute forte demais sobe
	out.valid = true
	out.target = t
	out.power = power
	out.speed = lerpf(SPEED_MIN, SPEED_MAX, power)
	out.curve = curve_of(points, h)
	out.len = len_n
	out.gesture_speed = gspeed
	return out

## Força 0..1: 55% comprimento do gesto, 45% velocidade do gesto.
static func power_of(len_n: float, gspeed: float) -> float:
	return clampf(0.55 * clampf(inverse_lerp(MIN_LEN, 0.6, len_n), 0.0, 1.0) + 0.45 * clampf(inverse_lerp(0.5, 4.0, gspeed), 0.0, 1.0), 0.0, 1.0)

## Efeito: o quanto o meio do gesto sai da reta. Gesto curvado para a direita = a bola sai para a
## direita e volta para a esquerda (aceleração lateral negativa).
static func curve_of(points: PackedVector2Array, h: float) -> float:
	if points.size() < 3: return 0.0
	var a := points[0]
	var b := points[points.size() - 1]
	var d := b - a
	if d.length() < 1.0: return 0.0
	var n := Vector2(-d.y, d.x).normalized()
	var bulge := 0.0
	for i in range(1, points.size() - 1):
		var v := (points[i] - a).dot(n)
		if absf(v) > absf(bulge): bulge = v
	if absf(bulge) / h < 0.015: return 0.0      # tremidinha do dedo não vira efeito
	# num gesto para cima, n aponta para a direita da tela (= +X do mundo, a câmera olha para o gol)
	return clampf(-bulge / h * 60.0, -CURVE_MAX, CURVE_MAX)

## Velocidade inicial para a bola sair de `from` e passar por `target` (plano do gol),
## com aceleração lateral constante `curve` (m/s²) e gravidade. Sem arrasto: a previsão é exata.
static func launch(from: Vector3, target: Vector3, speed: float, curve: float) -> Vector3:
	var flat := Vector2(target.x - from.x, target.z - from.z)
	var t := flat.length() / maxf(speed, 1.0)
	t = maxf(t, 0.08)
	var tx := target.x - 0.5 * curve * t * t
	return Vector3((tx - from.x) / t, (target.y - from.y + 0.5 * G * t * t) / t, (target.z - from.z) / t)

## Posição prevista no tempo t (voo livre, antes de qualquer toque).
static func at(from: Vector3, v: Vector3, curve: float, t: float) -> Vector3:
	return from + v * t + Vector3(0.5 * curve * t * t, -0.5 * G * t * t, 0.0)

## Tempo até a bola chegar ao plano z = zp (voo livre); -1 se não chega.
static func time_to_z(from: Vector3, v: Vector3, zp: float) -> float:
	if absf(v.z) < 0.01: return -1.0
	var t := (zp - from.z) / v.z
	return t if t > 0.0 else -1.0

## Pontos da trajetória prevista (para a linha pontilhada da mira).
static func preview(from: Vector3, v: Vector3, curve: float, n: int, t_end: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		var p := at(from, v, curve, t_end * float(i + 1) / n)
		if p.y < 0.1: p.y = 0.1
		out.append(p)
	return out

## Dentro do gol (bola inteira entre as traves e abaixo do travessão)?
static func inside_frame(p: Vector3, r: float) -> bool:
	return absf(p.x) < GOAL_HALF - r * 0.5 and p.y < GOAL_H - r * 0.5 and p.y > -0.1
