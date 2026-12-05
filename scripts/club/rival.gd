class_name RivalSys
extends RefCounted
## Rival direto (retratos dos 10 rivais da versão HTML).

static func ensure(s: Dictionary) -> void:
	if s.has("rv") and not s.rv.is_empty():
		return
	var others := []
	for i in s.lg.t.size():
		if i != int(s.lg.ci):
			others.append(s.lg.t[i].n)
	var pool: Array = Data.rivals
	var i := GameManager.rng.randi() % pool.size()
	var r: Dictionary = pool[i]
	s.rv = {"id": int(r.id), "n": r.nome, "titulo": r.titulo, "pos": r.pos, "c": PlayerLogic.pick(others), "g": 0, "heat": 10, "met": 0}

static func tick(s: Dictionary, g: int = 0) -> void:
	ensure(s)
	var v: Dictionary = s.rv
	v.g = int(v.g) + g
	v.heat = mini(100, int(v.heat) + 1)
	if g >= 2:
		NewsSys.add(s, "%s, do %s, marcou %d gols na rodada e é visto como seu rival direto." % [v.n, v.c, g], "rival")
	if GameManager.rng.randf() < 0.08 and int(v.heat) > 20:
		v.heat = mini(100, int(v.heat) + 5)
		NewsSys.add(s, "A mídia compara %s e %s: quem leva a melhor nesta temporada?" % [s.n, v.n], "rival")

static func is_rival_team(s: Dictionary, team: String) -> bool:
	return s.has("rv") and s.rv.get("c", "") == team
