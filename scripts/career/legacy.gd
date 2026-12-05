class_name LegacySys
extends RefCounted
## Legado da carreira: pontuação e título final, mostrados na aposentadoria e no Hall da Fama.

const TIERS := [[2600, "LENDA MUNDIAL"], [1800, "ÍDOLO ETERNO"], [1100, "GRANDE CRAQUE"], [500, "BOM PROFISSIONAL"], [0, "CARREIRA HONESTA"]]

static func score(s: Dictionary) -> int:
	var avg := PlayerLogic.avg_rating(s)
	var v: float = int(s.gm) * (0.9 if s.pos in ["Zagueiro", "Volante"] else 0.5) + int(s.g) * 2.0 + int(s["as"]) * 1.2 + _titles_pts(s)
	v += s.get("awards", []).size() * 15.0 + int(s.nt.gm) * 3.0 + int(s.get("intl_titles", 0)) * 40.0 + maxf(0.0, avg - 6.0) * 60.0
	return int(round(v * Difficulty.k(s, "legacy")))

static func tier(sc: int) -> String:
	for t in TIERS:
		if sc >= int(t[0]): return t[1]
	return TIERS[-1][1]

## Encerrar a carreira por vontade própria (a partir dos 33 anos).
static func can_retire(s: Dictionary) -> bool:
	return int(s.age) >= 33 and not s.get("retired", false)

static func retire(s: Dictionary) -> void:
	s.retired = true
	s.legacy = {"score": score(s), "tier": tier(score(s)), "age": int(s.age), "seas": int(s.seas)}
	NewsSys.add(s, "%s anuncia a aposentadoria aos %d anos. Legado: %s." % [s.n, s.age, String(s.legacy.tier).to_lower()], "carreira")

# ------------------------------------------------------------------ despedida (v15.5)
## "Hora de parar?" no fim da temporada: a partir dos 34 anos se o corpo começou a cair
## (OVR menor que no começo da temporada), ou a partir dos 36 de qualquer jeito.
static func should_offer_retirement(s: Dictionary, rec: Dictionary) -> bool:
	if s.get("retired", false): return false
	var age := int(s.age)
	if age >= 36: return true
	return age >= 34 and int(rec.get("ovr1", rec.get("ovr0", 0))) < int(rec.get("ovr0", 0))

## O clube aposenta a camisa de quem virou ídolo (ou lenda).
static func number_retired(s: Dictionary) -> bool:
	return tier(score(s)) in ["LENDA MUNDIAL", "ÍDOLO ETERNO"]

## Fecha a despedida: registra no legado e vira notícia. Aposenta se ainda não aposentou.
static func finish_farewell(s: Dictionary, scored: bool, sc: Array) -> void:
	if not s.get("retired", false): retire(s)
	var shirt := number_retired(s)
	s.legacy.farewell = {"scored": scored, "sc": sc, "shirt": shirt, "num": int(s.num), "club": String(s.club)}
	s.legacy.erase("needs_farewell")
	s.erase("retire_offer")
	NewsSys.add(s, "Jogo de despedida de %s: %d x %d e estádio lotado%s." % [s.n, int(sc[0]), int(sc[1]), " com gol de pênalti" if scored else ""], "carreira")
	if shirt:
		NewsSys.add(s, "%s aposenta a camisa %d em homenagem a %s." % [s.club, int(s.num), s.n], "premio")

## Títulos no legado: 25 pontos cada; o Torneio Regional (5 jogos) vale 8 (v18.0).
static func _titles_pts(s: Dictionary) -> float:
	var v := 0.0
	for t in s.get("titles", []):
		# títulos podem ser texto (saves antigos) ou {n, seas, club}
		var tn: String = String(t.get("n", "")) if t is Dictionary else String(t)
		v += 8.0 if tn == RegionalSys.NAME else 25.0
	return v

