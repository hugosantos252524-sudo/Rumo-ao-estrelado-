class_name WeeklyGoals
extends RefCounted
## Metas da semana (portadas do HTML): 3 metas novas toda segunda-feira, +20 XP cada,
## bônus de € 200 e moral +3 se cumprir todas.

static func make(s: Dictionary) -> void:
	var pos: String = s.pos
	var third := ["g", "Marcar um gol", 1] if pos == "Atacante" else (["as", "Dar uma assistência", 1] if pos == "Meia" else ["r", "Nota 6.8+ numa partida", 68])
	s.wg = {"w": CoachChallenge.abs_day(s) / 7, "bonus": false, "best_r": 0.0, "goals": [
		{"k": "gm", "t": "Jogar uma partida", "b": int(s.gm), "n": 1, "done": false},
		{"k": "trc", "t": "Treinar 2 vezes", "b": int(s.get("trc", 0)), "n": 2, "done": false},
		{"k": third[0], "t": third[1], "b": int(s.get(third[0], 0)) if third[0] != "r" else 0, "n": third[2], "done": false}]}

static func progress(s: Dictionary, g: Dictionary) -> int:
	if g.k == "r":
		return 1 if float(s.wg.best_r) * 10 >= float(g.n) else 0
	return int(s.get(g.k, 0)) - int(g.b)

static func target(g: Dictionary) -> int:
	return 1 if g.k == "r" else int(g.n)

## Confere metas (chamado após ações, partidas e virada de dia). Devolve quantas foram cumpridas agora.
static func check(s: Dictionary) -> int:
	if not s.has("wg"): make(s)
	var n := 0
	for g in s.wg.goals:
		if not g.done and progress(s, g) >= target(g):
			g.done = true
			n += 1
			PlayerLogic.gain_xp(s, 20)
			GameManager.toast("META DA SEMANA: %s  (+20 XP)" % g.t, "ok")
	if not s.wg.bonus and s.wg.goals.all(func(g): return g.done):
		s.wg.bonus = true
		s.money = float(s.money) + 200
		FinanceSys.record(s, 200, "Bônus: metas da semana")
		PlayerLogic.ch(s, {"mor": 3}, "")
		GameManager.toast("TODAS AS METAS DA SEMANA! +€ 200 · moral +3", "ok")
	return n

static func note_rating(s: Dictionary, r: float) -> void:
	if not s.has("wg"): make(s)
	s.wg.best_r = maxf(float(s.wg.best_r), r)
