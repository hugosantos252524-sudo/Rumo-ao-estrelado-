class_name FreeKickSys
extends RefCounted
## v20.6 (Fase 7): regras do minigame de cobrança de falta. Funções puras, sem tela:
## a tela (`scripts/ui/freekick.gd`) só coleta mira, efeito e força e mostra o resultado.
##
## Coordenadas em "unidades de gol": x 0 = trave esquerda, 1 = trave direita; y 0 = travessão,
## 1 = chão. A bola sai de `s` (x da bola, visto de trás do cobrador). A barreira fica no meio do
## caminho (plano t = 0,5) e cobre ali o trecho [w0, w1]. O goleiro espera em `kx`.
##
## O minigame NÃO decide o lance sozinho: ele gera um ajuste (`mod`) somado à chance normal da
## jogada (MatchEngine.prob) e um "risco" (como a bola se perde se o lance não der certo).
## O sorteio final continua no motor da partida, então a calibração do jogo não muda.

const CURVE_K := 0.3          # quanto o efeito desvia a bola no meio do caminho
const MOD_MIN := -0.15
const MOD_MAX := 0.09
const WALL_JUMP := 0.4        # chance de a barreira pular
const BALL_M := 0.015         # meia largura da bola no plano da barreira
const BASE := 0.02            # cobrança com força na zona: calibragem para o jogador médio empatar com a v20.5

## Monta a falta: lado (pelo texto do lance), barreira, goleiro e se a barreira vai pular.
## `text` é a narração do lance ("lateral" põe a bola no lado; "frontal" no meio).
static func setup(text: String, gk: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var t := text.to_lower()
	var side := 0
	if "lateral" in t: side = -1 if r.randf() < 0.5 else 1
	elif "frontal" in t: side = 0
	else:
		var q := r.randf()
		side = 0 if q < 0.5 else (-1 if q < 0.75 else 1)
	var s := clampf(0.5 + side * 0.42 + r.randf_range(-0.04, 0.04), 0.0, 1.0)
	# a barreira fecha o lado do gol mais perto da bola (no meio: um dos lados, sorteado);
	# o goleiro fica no outro lado
	var near := side if side != 0 else (-1 if r.randf() < 0.5 else 1)
	var n := 5 if side == 0 else 3
	var g0 := 0.0 if near < 0 else 0.4
	var g1 := 0.6 if near < 0 else 1.0
	if side != 0:
		g0 = 0.0 if near < 0 else 0.55
		g1 = 0.45 if near < 0 else 1.0
	var kx := 0.76 if near < 0 else 0.24
	return {"side": side, "s": s, "near": near, "n": n, "g0": g0, "g1": g1,
		"w0": (s + g0) / 2.0 - BALL_M, "w1": (s + g1) / 2.0 + BALL_M, "kx": kx,
		"jump": r.randf() < WALL_JUMP, "reach": reach(gk)}

## Alcance do goleiro (em largura de gol): mergulho e posicionamento acima de 55 aumentam.
static func reach(gk: Dictionary) -> float:
	if gk.is_empty(): return 0.15
	return clampf(0.15 + (float(gk.get("mer", 60)) - 60.0) * 0.003 + (float(gk.get("pos", 60)) - 60.0) * 0.0015, 0.08, 0.24)

## Onde a bola passa no plano da barreira (x).
static func mid_x(fk: Dictionary, aim: Vector2, curve: float) -> float:
	return (float(fk.s) + aim.x) / 2.0 + curve * CURVE_K

## Avalia a cobrança. aim = ponto mirado no gol; curve -1..1 (efeito); side -1 fraco · 0 na zona ·
## 1 forte demais; hit 0 fora da zona · 1 na zona · 2 no centro dourado.
## Retorna {mod, risk ("", "barreira", "fora", "defesa"), route, mid, angle}.
static func judge(fk: Dictionary, aim: Vector2, curve: float, side: int, hit: int) -> Dictionary:
	var ax := clampf(aim.x, 0.0, 1.0)
	var ay := clampf(aim.y, 0.0, 1.0)
	var mid := mid_x(fk, Vector2(ax, ay), curve)
	var in_wall := mid > float(fk.w0) and mid < float(fk.w1)
	var high := ay < 0.5
	var edge := minf(ax, 1.0 - ax)
	var angle := high and edge < 0.18
	var res := {"mod": 0.0, "risk": "", "route": "", "mid": mid, "angle": angle}
	if hit <= 0 and side < 0:
		res.mod = MOD_MIN * 0.8
		res.risk = "barreira" if in_wall else "defesa"
		res.route = "fraco"
		return res
	if hit <= 0:
		res.mod = MOD_MIN
		res.risk = "fora"
		res.route = "forte"
		return res
	var mod := BASE
	if in_wall:
		if high:
			res.route = "por_cima"
			if bool(fk.jump) and hit < 2:
				res.risk = "barreira"; mod -= 0.06          # a barreira pulou e pegou a bola alta
			elif absf(curve) < 0.2 and hit < 2:
				res.risk = "fora"; mod -= 0.04              # passou a barreira, mas sem efeito não desce
			else: mod += 0.02
		elif bool(fk.jump):
			res.route = "por_baixo"; mod += 0.04            # a barreira pulou: rasteira passa por baixo
		else:
			res.route = "barreira"; res.risk = "barreira"; mod -= 0.10
	else:
		res.route = "contorna"; mod += 0.03
	if hit >= 2: mod += 0.04
	if edge < 0.18:
		mod += 0.03
		if angle: mod += 0.02
	elif edge > 0.35: mod -= 0.03
	# o goleiro: perto dele é defesa; no lado dele, sem força perfeita, ele chega mais longe
	var rc := float(fk.reach) * (1.0 if hit >= 2 else 1.35)
	if absf(ax - float(fk.kx)) < rc and res.risk == "":
		res.risk = "defesa"
		mod -= 0.07
	res.mod = clampf(mod, MOD_MIN, MOD_MAX)
	return res

## Cobrança sem toque nenhum (o tempo acabou): mira no meio do gol, sem efeito, força média.
static func idle_input() -> Dictionary:
	return {"aim": Vector2(0.5, 0.5), "curve": 0.0, "side": 0, "hit": 1}
