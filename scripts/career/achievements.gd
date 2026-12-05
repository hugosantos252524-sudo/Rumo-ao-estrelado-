class_name AchievementSys
extends RefCounted
## Conquistas: regras declarativas em data/players/achievements.json (estatística >= valor).

static func stat(s: Dictionary, k: String) -> float:
	match k:
		"ovr": return PlayerLogic.base_ovr(s)
		"fol": return float(s.soc.fol)
		"nt_call": return float(s.nt.call)
		"nt_g": return float(s.nt.g)
		"titles": return float(s.get("titles", []).size())
		"cups": return float(s.get("cups", 0))
		"league_titles": return float(s.get("league_titles", 0))
		"drill_n": return float(s.get("drill", {}).get("n", 0))
		"drill_perf": return float(s.get("drill", {}).get("perf", 0))
		"drill_best": return float(s.get("drill", {}).get("best", 0))
		"idol": return 1.0 if float(s.pop) >= 80 and float(s.rel.get("team", 0)) >= 70 else 0.0
	return float(s.get(k, 0))

static func check(s: Dictionary) -> Array:
	var got: Array = s.get("ach", [])
	var ids := {}
	for a in got: ids[a.id] = true
	var fresh := []
	for a in Data.achievements:
		if ids.has(a.id): continue
		if stat(s, a.stat) >= float(a.gte):
			var item := {"id": a.id, "n": a.n, "d": int(s.day), "seas": int(s.seas)}
			got.append(item)
			fresh.append(item)
			NewsSys.add(s, "Conquista desbloqueada: %s." % a.n, "premio")
			GameManager.toast("CONQUISTA: " + String(a.n), "ach")
	s.ach = got
	return fresh

static func progress(s: Dictionary, a: Dictionary) -> float:
	return clampf(stat(s, a.stat) / float(a.gte), 0, 1)
