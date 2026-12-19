class_name TrainingSys
extends RefCounted
## Treino individual/coletivo, sessão tática, recuperação e fisioterapia.
## Probabilidades e custos portados da versão HTML (train/tx).

const COST := [10, 20, 32]
const GAIN := [0.35, 0.6, 0.8]
const INT_NAME := ["Leve", "Moderado", "Intenso"]

static func R() -> float: return GameManager.rng.randf()

static func has_asset(s: Dictionary, id: String) -> bool: return id in s.get("own", [])

## Chance de evoluir um atributo num treino individual.
static func gain_chance(s: Dictionary, ints: int) -> float:
	var age := int(s.get("age", 20))
	var k := 1.0 if age <= 29 else (0.6 if age <= 32 else 0.3)
	return (GAIN[ints - 1] + (0.07 if has_asset(s, "nut") else 0.0)) * k * Difficulty.k(s, "train")

static func injury_chance(s: Dictionary, ints: int) -> float:
	return (0.01 + ints * 0.02 + (0.08 if int(s.en) < 30 else 0.0)) * Difficulty.k(s, "inj") * EquipSys.injury_mult(s)

## Treino interativo (v16.3): a nota do minigame (0 a 3 acertos) multiplica a chance de evoluir.
## -1 = treino simulado (chance normal). 3/3 = execução perfeita: XP extra.
const SCORE_MULT := [0.7, 0.95, 1.15, 1.35]
const PERFECT_XP := 5
## Tipo de minigame por atributo: precisão (barra), ritmo (anel) ou reflexo (alvo).
const DRILL_KIND := {"fin": "precisao", "pas": "precisao", "for": "precisao", "dri": "ritmo", "vel": "ritmo",
	"res": "ritmo", "vis": "reflexo", "dec": "reflexo", "mar": "reflexo"}
## Largura da zona de acerto por dificuldade (fração da largura normal).
const ZONE_DIFF := {"facil": 1.3, "normal": 1.0, "dificil": 0.85, "lenda": 0.72}

static func drill_kind(k: String) -> String:
	return String(DRILL_KIND.get(k, "precisao"))

## Tamanho da zona de acerto do minigame (0..1 da barra / tolerância do anel / janela do reflexo).
## Atributo alto = zona um pouco maior (você já domina o fundamento); intenso = mais difícil.
static func drill_zone(s: Dictionary, k: String, ints: int) -> float:
	var a := float(PlayerLogic.attr(s, k))   # equipamento ajuda no minigame
	var base := 0.2 * (1.0 + (a - 50.0) / 220.0) * float(ZONE_DIFF.get(Difficulty.id_of(s), 1.0))
	return clampf(base * [1.15, 1.0, 0.85][clampi(ints, 1, 3) - 1], 0.09, 0.32)

static func gain_chance_scored(s: Dictionary, ints: int, score: int) -> float:
	var c := gain_chance(s, ints)
	if score < 0: return c
	return clampf(c * float(SCORE_MULT[clampi(score, 0, 3)]), 0.0, 0.97)

## v26.6: a chance de verdade do sorteio (nota do minigame + bônus do item de treino equipado).
## A tela usa esta mesma conta, então o número mostrado é o número sorteado.
## Limitada a 100% (o sorteio com 1,04 e com 1,0 dá o mesmo resultado; a tela não mostra 104%).
static func effective_chance(s: Dictionary, ints: int, score: int = -1) -> float:
	return minf(1.0, gain_chance_scored(s, ints, score) * (1.0 + EquipSys.train_bonus(s)))

## Teto de um atributo pelo treino (potencial + 8, no máximo 99).
static func attr_cap(s: Dictionary) -> int:
	return mini(99, int(s.pot) + 8)

## Registra o resultado do minigame (recordes e contadores para conquistas).
static func record_drill(s: Dictionary, k: String, score: int) -> void:
	if score < 0: return
	if not s.has("drill"): s.drill = {"n": 0, "perf": 0, "streak": 0, "best": 0, "by": {}}
	var d: Dictionary = s.drill
	d.n = int(d.n) + 1
	if score == 3:
		d.perf = int(d.perf) + 1
		d.streak = int(d.streak) + 1
	else:
		d.streak = 0
	d.best = maxi(int(d.best), int(d.streak))
	var by: Dictionary = d.by
	by[k] = int(by.get(k, 0)) + score

## Treino individual focado em um atributo. ints: 1..3. score: nota do minigame (-1 = simulado).
static func train(s: Dictionary, k: String, ints: int, score: int = -1) -> Dictionary:
	ints = clampi(ints, 1, 3)
	var cost: int = COST[ints - 1]
	var res := {"title": "Treino %s de %s" % [INT_NAME[ints - 1].to_lower(), Data.attr_name(k)], "gain": {}, "fx": {}, "inj": 0, "expr": "determinado"}
	if int(s.en) < cost:
		res.title = "Sem energia"
		res.text = "Você está esgotado. Descanse antes de treinar forte."
		res.expr = "cansado"
		res.blocked = true
		return res
	s.en = int(s.en) - cost
	res.fx.en = -cost
	s.trc = int(s.get("trc", 0)) + 1
	var cap := attr_cap(s)
	var gained := false
	record_drill(s, k, score)
	if score >= 0: res.score = score
	var chance := effective_chance(s, ints, score)   # a chance mostrada na tela: antes do desgaste do item
	EquipSys.wear(s, "training")
	if int(s.a[k]) < cap and R() < chance:
		s.a[k] = int(s.a[k]) + 1
		res.gain[k] = 1
		gained = true
	var xp := ints * 6 if gained else ints * 3
	if score == 3: xp += PERFECT_XP
	PlayerLogic.gain_xp(s, xp)
	res.fx.xp = xp
	if R() < injury_chance(s, ints):
		var days := 3 + GameManager.rng.randi_range(0, 4) * ints
		MedicalSys.injure(s, days, "Treino %s de %s" % [INT_NAME[ints - 1].to_lower(), Data.attr_name(k).to_lower()])
		res.inj = days
		res.expr = "triste"
		NewsSys.add(s, "%s sente uma lesão no treino e fica %d dias fora." % [s.n, days], "lesao")
	if gained:
		res.text = "+1 %s! O trabalho está dando resultado." % Data.attr_name(k).to_upper()
		res.expr = "feliz"
		AudioManager.sfx("level")
	elif res.inj == 0:
		res.text = "Bom esforço. O ganho virá com constância."
	else:
		res.text = "Você sentiu a coxa no último exercício. %d dias de tratamento." % res.inj
	if score >= 0:
		res.text += "\n\nExecução: %d de 3%s" % [score, " · PERFEITA! +%d XP" % PERFECT_XP if score == 3 else ("" if score > 0 else " · o técnico pediu mais concentração")]
		if score == 3: PlayerLogic.ch(s, {"coach": 1}, "Treino perfeito")
	CoachChallenge.check(s)
	return res

## Treino coletivo: menos evolução individual, mais confiança do técnico e entrosamento.
static func team_training(s: Dictionary) -> Dictionary:
	var res := {"title": "Treino coletivo", "fx": {"en": -15, "xp": 10, "coach": 2, "mor": 1}, "gain": {}, "expr": "confiante"}
	if int(s.en) < 15:
		return {"title": "Sem energia", "text": "Você mal se aguenta em pé. Descanse.", "blocked": true, "expr": "cansado", "fx": {}}
	PlayerLogic.ch(s, {"en": -15, "mor": 1}, "Treino coletivo")
	PlayerLogic.ch(s, {"coach": 2}, "Dedicação no treino coletivo")
	PlayerLogic.gain_xp(s, 10)
	RelationshipSys.change(s, "team", 1.5, "Treino coletivo")
	s.trc = int(s.get("trc", 0)) + 1
	res.text = "Entrosamento com o grupo. O técnico gostou da intensidade."
	return res

## Dia tático: escolhe o foco e ganha bônus na próxima partida.
static func tactical(s: Dictionary, focus: String) -> Dictionary:
	var res := {"title": "Treino tático", "fx": {}, "expr": "pensativo"}
	match focus:
		"adversario":
			s.tb = 0.04
			PlayerLogic.ch(s, {"coach": 1}, "Estudou o adversário")
			res.fx = {"coach": 1}
			res.text = "Você estudou os vídeos do adversário. +4% de acerto nas decisões do próximo jogo."
		"bola_parada":
			# v26.2: troca de verdade com "adversário": rende mais (+5%), mas cansa e não agrada o técnico
			s.tb = 0.05
			PlayerLogic.ch(s, {"en": -5}, "")
			res.fx = {"en": -5}
			res.text = "Jogadas ensaiadas até a exaustão. +5% de acerto nas decisões do próximo jogo."
		_:
			PlayerLogic.ch(s, {"en": 5, "coach": -1}, "Pouca atenção no tático")
			res.fx = {"en": 5, "coach": -1}
			res.text = "Você fez o mínimo e poupou energia. O técnico percebeu."
	PlayerLogic.gain_xp(s, 4)
	return res

## Recuperação / descanso.
static func recover(s: Dictionary, kind: String) -> Dictionary:
	var res := {"title": "Recuperação", "fx": {}, "expr": "neutro"}
	match kind:
		"fisio":
			if float(s.money) < 300:
				return {"title": "Sem dinheiro", "text": "A fisioterapia particular custa € 300.", "blocked": true, "fx": {}, "expr": "pensativo"}
			s.money = float(s.money) - 300
			FinanceSys.record(s, -300, "Fisioterapia")
			if int(s.get("inj_days", 0)) > 0:
				s.inj_days = maxi(0, int(s.inj_days) - 3)
				res.fx = {"money": -300}   # v26.2: o cartão mostra o custo também com lesão
				res.text = "Sessão intensa de fisioterapia. Recuperação acelerada (−3 dias de lesão)."
			else:
				PlayerLogic.ch(s, {"en": 22}, "")
				res.fx = {"en": 22, "money": -300}
				res.text = "Massagem e crioterapia. Pernas novas."
		"descanso":
			PlayerLogic.ch(s, {"en": 15, "mor": 1}, "")
			res.fx = {"en": 15, "mor": 1}
			res.text = "Você descansou e recarregou as energias."
		_:
			PlayerLogic.ch(s, {"en": 10}, "")
			PlayerLogic.ch(s, {"coach": 1}, "Recuperação regenerativa com o grupo")
			res.fx = {"en": 10, "coach": 1}
			res.text = "Regenerativo leve com o grupo."
	return res
