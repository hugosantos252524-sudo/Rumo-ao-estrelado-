class_name RegionalSys
extends RefCounted
## Torneio Regional (v18.0): 5 jogos no meio de semana (quarta), em TODAS as categorias (Sub-17,
## Sub-20 e profissional), contra 5 times sorteados da sua liga. Tabela própria de pontos: quem
## soma 10 pontos ou mais (de 15) é campeão: título no currículo, reputação e popularidade.
## Estado em `s.reg` = {seas, opps: [{n, s}], j, p, w, d, l, gf, ga, champ}. Saves antigos: criado
## na primeira vez que o calendário é montado.

const NAME := "Torneio Regional"
const WEEKS := [1, 6, 7, 13, 14]
const GAMES := 5
const CHAMP_PTS := 10

static func ensure(s: Dictionary) -> void:
	if s.has("reg") and int(s.reg.get("seas", -1)) == int(s.seas): return
	var opps := []
	if s.has("lg"):
		var pool := []
		for i in (s.lg.t as Array).size():
			if i != int(s.lg.ci): pool.append(s.lg.t[i])
		pool.shuffle()
		for t in pool.slice(0, GAMES):
			opps.append({"n": String(t.n), "s": int(t.s)})
	while opps.size() < GAMES:
		opps.append({"n": "Seleção Regional", "s": 60})
	s.reg = {"seas": int(s.seas), "opps": opps, "j": 0, "p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "champ": false}

static func opp(s: Dictionary, ri: int) -> Dictionary:
	ensure(s)
	var o: Array = s.reg.opps
	return o[clampi(ri, 0, o.size() - 1)]

## Resultado de um jogo do torneio. Devolve o texto para o fim de jogo.
static func result(s: Dictionary, g0: int, g1: int) -> String:
	ensure(s)
	var r: Dictionary = s.reg
	r.j = int(r.j) + 1
	r.gf = int(r.gf) + g0
	r.ga = int(r.ga) + g1
	if g0 > g1:
		r.w = int(r.w) + 1
		r.p = int(r.p) + 3
	elif g0 == g1:
		r.d = int(r.d) + 1
		r.p = int(r.p) + 1
	else:
		r.l = int(r.l) + 1
	var txt := "%s: %d ponto(s) em %d jogo(s)." % [NAME, int(r.p), int(r.j)]
	if int(r.j) >= GAMES and not bool(r.champ):
		if int(r.p) >= CHAMP_PTS:
			r.champ = true
			SeasonSys._title(s, NAME)
			PlayerLogic.ch(s, {"rep": 3, "pop": 3, "mor": 5}, "Campeão do %s" % NAME)
			NewsSys.add(s, "CAMPEÃO! O %s conquista o %s com %d pontos." % [s.club, NAME, int(r.p)], "premio")
			txt = "CAMPEÃO DO %s! %d pontos." % [NAME.to_upper(), int(r.p)]
		else:
			NewsSys.add(s, "O %s termina o %s com %d pontos (campeão faz %d)." % [s.club, NAME, int(r.p), CHAMP_PTS], "partida")
			txt = "%s encerrado: %d pontos (precisava de %d)." % [NAME, int(r.p), CHAMP_PTS]
	return txt

## Pontos ainda possíveis: o título ainda está em jogo?
static func alive(s: Dictionary) -> bool:
	ensure(s)
	return int(s.reg.p) + (GAMES - int(s.reg.j)) * 3 >= CHAMP_PTS and not bool(s.reg.champ)
