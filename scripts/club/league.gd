class_name LeagueSys
extends RefCounted
## Liga, tabela, tabela de jogos (turno e returno), elenco e rival.

static func R() -> float: return GameManager.rng.randf()

## Liga de 8 clubes. `bonus` ajusta a força pela categoria (Sub-17 / Sub-20 / Profissional).
static func make(bonus: int, club: String, foreign: bool = false) -> Dictionary:
	var t := []
	if foreign:
		var names := []
		for f in Data.teams.foreign:
			t.append(_row(f.n, int(f.s)))
			names.append(f.n)
		if not club in names:
			t[t.size() - 1] = _row(club, 80)
	else:
		for c in Data.teams.league:
			t.append(_row(c.n, int(c.s) + bonus))
	# o calendário de turno e returno exige número par de clubes
	if t.size() % 2 == 1:
		t.append(_row("Atlético Continental", 78))
	var ci := 0
	for i in t.size():
		if t[i].n == club:
			ci = i
	return {"rd": 0, "t": t, "ci": ci, "foreign": foreign}

## v19.1: liga de 8 com clubes REAIS do Banco Mundial (mesma competição do clube; sem liga
## conhecida, mesmo país e força parecida). lg.w guarda nome -> ID permanente de cada clube.
static func make_world(wid: String, club: String) -> Dictionary:
	var L := WorldDB.league_for(wid)
	if L.is_empty(): return make(0, club, true)
	var t := []
	var ci := 0
	var w: Dictionary = L.w
	for r in L.teams:
		var nm := String(r.n)
		if String(w.get(nm, "")) == wid and nm != club:
			# o clube do jogador aparece com o mesmo nome da proposta
			w.erase(nm)
			nm = club
			w[nm] = wid
		t.append(_row(nm, int(r.s)))
		if nm == club: ci = t.size() - 1
	if t.size() % 2 == 1: t.append(_row("Atlético Continental", 70))
	return {"rd": 0, "t": t, "ci": ci, "foreign": true, "w": w, "wname": String(L.name)}

## Nome da liga para a tabela e os títulos.
static func title(s: Dictionary) -> String:
	if not s.lg.get("foreign", false): return Data.stage(s.stage).n
	return String(s.lg.get("wname", "Liga Europeia"))

## Ao chegar numa liga no meio da temporada, as rodadas já disputadas são simuladas
## (a tabela fica coerente com a rodada atual).
static func catch_up(s: Dictionary, rounds: int) -> void:
	for _r in rounds:
		var oi := opponent_index(s, int(s.lg.rd))
		var ts := float(s.lg.t[int(s.lg.ci)].s)
		var os := float(s.lg.t[oi].s)
		var home := is_home(s, int(s.lg.rd))
		play_round(s, pois(lambda(ts, os, home)), pois(lambda(os, ts, not home)))

static func _row(n: String, s: int) -> Dictionary:
	return {"n": n, "s": s, "p": 0, "j": 0, "w": 0, "e": 0, "l": 0, "gf": 0, "ga": 0}

## Método do círculo: 7 rodadas no turno, espelhadas no returno (14 no total).
static func schedule(n: int = 8) -> Array:
	var idx := range(n)
	var rounds := []
	for r in n - 1:
		var pairs := []
		for i in n / 2:
			var a: int = idx[i]
			var b: int = idx[n - 1 - i]
			pairs.append([a, b] if (r + i) % 2 == 0 else [b, a])
		rounds.append(pairs)
		var last: int = idx.pop_back()
		idx.insert(1, last)
	var back := []
	for pr in rounds:
		var m := []
		for p in pr:
			m.append([p[1], p[0]])
		back.append(m)
	return rounds + back

static func _pair(s: Dictionary, rd: int) -> Array:
	var ci := int(s.lg.ci)
	for p in schedule(s.lg.t.size())[rd % 14]:
		if int(p[0]) == ci or int(p[1]) == ci:
			return p
	return [ci, (ci + 1) % s.lg.t.size()]

static func opponent_index(s: Dictionary, rd: int) -> int:
	var p := _pair(s, rd)
	return int(p[1]) if int(p[0]) == int(s.lg.ci) else int(p[0])

static func is_home(s: Dictionary, rd: int) -> bool:
	return int(_pair(s, rd)[0]) == int(s.lg.ci)

static func pois(lam: float) -> int:
	var L := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= R()
		if p <= L:
			break
		k += 1
	return k

static func lambda(ts: float, os: float, home: bool) -> float:
	return clampf((1.2 if home else 1.1) * pow(ts / os, 2), 0.4, 3.0)

## Joga uma rodada inteira. g0/g1 = placar do time do jogador (já decidido na partida).
static func play_round(s: Dictionary, g0: int, g1: int, my_goals: int = 0) -> void:
	var lg: Dictionary = s.lg
	var t: Array = lg.t
	var ci := int(lg.ci)
	var rv_g := 0
	for p in schedule(t.size())[int(lg.rd) % 14]:
		var x := int(p[0])
		var y := int(p[1])
		var a: int
		var b: int
		if x == ci or y == ci:
			a = g0 if x == ci else g1
			b = g1 if x == ci else g0
		else:
			a = pois(lambda(t[x].s, t[y].s, true))
			b = pois(lambda(t[y].s, t[x].s, false))
		_res(t[x], a, b)
		_res(t[y], b, a)
		rv_g += _credit(s, t[x].n, a, my_goals if x == ci else 0)
		rv_g += _credit(s, t[y].n, b, my_goals if y == ci else 0)
	lg.rd = int(lg.rd) + 1
	RivalSys.tick(s, rv_g)

static func _res(r: Dictionary, gf: int, ga: int) -> void:
	r.j = int(r.j) + 1
	r.gf = int(r.gf) + gf
	r.ga = int(r.ga) + ga
	if gf > ga:
		r.w = int(r.w) + 1
		r.p = int(r.p) + 3
	elif gf == ga:
		r.e = int(r.e) + 1
		r.p = int(r.p) + 1
	else:
		r.l = int(r.l) + 1

static func table(s: Dictionary) -> Array:
	var t: Array = s.lg.t.duplicate()
	t.sort_custom(func(a, b):
		if int(a.p) != int(b.p): return int(a.p) > int(b.p)
		var da := int(a.gf) - int(a.ga)
		var db := int(b.gf) - int(b.ga)
		if da != db: return da > db
		return int(a.gf) > int(b.gf))
	return t

static func position(s: Dictionary) -> int:
	var tb := table(s)
	for i in tb.size():
		if tb[i].n == s.club:
			return i + 1
	return tb.size()

## Força do time do jogador numa partida (o jogador influencia o coletivo).
static func team_strength(s: Dictionary) -> float:
	return float(s.lg.t[int(s.lg.ci)].s) + round((PlayerLogic.ovr(s) - 65) * 0.1)

# ---------- elenco vivo ----------
static func make_squad(s: Dictionary, base: int) -> Array:
	var fn: Array = Data.events.rival_first
	var ln: Array = Data.events.rival_last
	var pos := ["Goleiro", "Goleiro", "Zagueiro", "Zagueiro", "Zagueiro", "Lateral", "Lateral", "Volante", "Volante", "Meia", "Meia", "Meia", "Atacante", "Atacante", "Atacante", "Ponta", "Ponta"]
	var used := {s.n: true}
	var sq := []
	for i in pos.size():
		var n := ""
		for _k in 10:
			n = "%s %s" % [PlayerLogic.pick(fn), PlayerLogic.pick(ln)]
			if not used.has(n): break
		used[n] = true
		var age := GameManager.rng.randi_range(17, 33)
		sq.append({"n": n, "pos": pos[i], "ovr": clampi(base + GameManager.rng.randi_range(-6, 6) + (age - 24) / 3, 40, 92), "age": age,
			"num": i + 1 if i + 1 != int(s.num) else 99, "rel": GameManager.rng.randi_range(35, 60)})
	var cap := 0
	for i in sq.size():
		if int(sq[i].age) >= 27 and int(sq[i].ovr) >= int(sq[cap].ovr):
			cap = i
	sq[cap].cap = true
	return sq

static func captain(s: Dictionary) -> Dictionary:
	for p in s.get("squad", []):
		if p.get("cap", false):
			return p
	return {"n": "Capitão", "rel": 50}

static func teammate(s: Dictionary, near_pos: String = "") -> String:
	var sq: Array = s.get("squad", [])
	if sq.is_empty(): return "seu companheiro"
	var c := []
	for p in sq:
		if p.pos != "Goleiro" and (near_pos == "" or p.pos == near_pos):
			c.append(p)
	if c.is_empty(): c = sq
	return String(PlayerLogic.pick(c).n).get_slice(" ", 0)

# ---------- artilharia ----------
## Goleadores de cada clube (3 nomes, gerados uma vez por temporada).
static func strikers(s: Dictionary, team: String) -> Array:
	if not s.has("scorers"): s.scorers = {}
	if not s.has("strikers"): s.strikers = {}
	if s.strikers.has(team): return s.strikers[team]
	var names := []
	if team == s.club and s.has("squad"):
		for p in s.squad:
			if p.pos in ["Atacante", "Ponta", "Meia"] and names.size() < 3: names.append(p.n)
	while names.size() < 3:
		names.append("%s %s" % [PlayerLogic.pick(Data.events.rival_first), PlayerLogic.pick(Data.events.rival_last)])
	s.strikers[team] = names
	return names

## Distribui os gols do time entre seus goleadores. Devolve os gols do rival nesta partida.
static func _credit(s: Dictionary, team: String, goals: int, mine: int) -> int:
	var rv := 0
	var names := strikers(s, team)
	var rival_club: String = s.get("rv", {}).get("c", "")
	for k in goals:
		if k < mine: continue   # gols do próprio jogador ficam em season_stats
		if team == rival_club and R() < 0.4:
			rv += 1
			continue
		var q := R()
		var n: String = names[0] if q < 0.5 else (names[1] if q < 0.8 else names[2])
		var sc: Dictionary = s.scorers
		if not sc.has(n): sc[n] = {"c": team, "g": 0}
		sc[n].g = int(sc[n].g) + 1
	return rv

## Tabela de artilheiros (inclui você e o rival).
static func top_scorers(s: Dictionary, n: int = 10) -> Array:
	var arr := []
	for k in s.get("scorers", {}):
		arr.append({"n": k, "c": s.scorers[k].c, "g": int(s.scorers[k].g)})
	arr.append({"n": String(s.n), "c": s.club, "g": int(s.season_stats.g), "me": true})
	if s.has("rv") and not s.rv.is_empty():
		arr.append({"n": String(s.rv.n), "c": s.rv.c, "g": int(s.rv.g), "rival": true})
	arr.sort_custom(func(a, b): return int(a.g) > int(b.g) if int(a.g) != int(b.g) else a.has("me"))
	return arr.slice(0, n)
