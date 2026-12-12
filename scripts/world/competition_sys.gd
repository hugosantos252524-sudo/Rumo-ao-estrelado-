class_name CompetitionSys
extends RefCounted
## v23.1 WORLD FOOTBALL DATABASE (Fase 2): motor de competições com REGRAS PRÓPRIAS por liga.
##
## Uma temporada de liga é um Dictionary pequeno (vai para o save só quando a carreira usar):
##   {comp, season, teams: [ID], sched: [[[i, j], ...] por rodada], round, tab: {ID: linha}, res: [...], done}
## Regras de cada competição em data/world/rules.json:
##   - formato (pontos corridos em turno e returno), pontos por vitória/empate,
##   - critérios de desempate NA ORDEM da competição (pts, saldo, gols, confronto direto, vitórias...),
##   - acesso direto, rebaixamento direto e vagas de playoff (acesso e permanência).
## Nada daqui inventa clube: os participantes vêm do banco (club_competitions) ou da temporada anterior
## depois do acesso e rebaixamento. Simulação com sorteio próprio (semente da temporada): não mexe no
## sorteio da carreira e dá o mesmo resultado se rodar de novo com a mesma semente.

const RULES_PATH := "res://data/world/rules.json"
const TIEBREAKS := ["pts", "gd", "gf", "wins", "h2h_pts", "h2h_gd", "h2h_gf", "away_gf"]
static var _rules: Dictionary = {}

static func rules_all() -> Dictionary:
	if _rules.is_empty():
		var f := FileAccess.open(RULES_PATH, FileAccess.READ)
		if f:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary: _rules = v
	return _rules

static func rules(comp: String) -> Dictionary:
	var all := rules_all()
	var r: Dictionary = (all.get("competitions", {}) as Dictionary).get(comp, {})
	return r

## Pirâmide de um país: competições da 1ª à última divisão cadastrada (só as que têm regras).
static func pyramid(country: String) -> Array:
	var p: Variant = (rules_all().get("pyramids", {}) as Dictionary).get(country, [])
	return p if p is Array else []

# ---------------------------------------------------------------- temporada

## Cria a temporada de uma liga com estes participantes. Recusa (devolve {}) se a quantidade não
## bate com o regulamento, se houver clube repetido ou se as regras não existem.
static func new_season(comp: String, season: String, teams: Array, seed: int) -> Dictionary:
	var r := rules(comp)
	if r.is_empty(): return {}
	var n := teams.size()
	if n != int(r.get("teams", n)): return {}
	var seen := {}
	for t in teams:
		if seen.has(t): return {}
		seen[t] = true
	var tab := {}
	for t in teams: tab[t] = {"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0, "agf": 0}
	return {"comp": comp, "season": season, "teams": teams.duplicate(), "sched": schedule(n, int(r.get("legs", 2)), seed),
		"round": 0, "tab": tab, "res": [], "done": false, "seed": seed}

## Tabela de jogos pelo método do círculo (com folga quando o número de clubes é ímpar).
## legs = 2: o returno espelha o turno com os mandos trocados. Mando alternado para ninguém
## jogar 3 vezes seguidas em casa por causa da rotação.
static func schedule(n: int, legs := 2, seed := 0) -> Array:
	var ids: Array = range(n)
	if n % 2 == 1: ids.append(-1)
	var m := ids.size()
	var first: Array = []
	for rd in m - 1:
		var games: Array = []
		for k in m >> 1:
			var a: int = ids[k]
			var b: int = ids[m - 1 - k]
			if a < 0 or b < 0: continue
			games.append([a, b] if (rd + k) % 2 == 0 else [b, a])
		first.append(games)
		ids.insert(1, ids.pop_back())
	# a ordem das rodadas muda com a semente (cada temporada tem a sua sequência)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(first.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = first[i]
		first[i] = first[j]
		first[j] = tmp
	var out: Array = first.duplicate(true)
	if legs >= 2:
		for rd in first:
			var back: Array = []
			for g in rd: back.append([g[1], g[0]])
			out.append(back)
	return out

static func rounds(lg: Dictionary) -> int:
	return (lg.sched as Array).size()

## Simula a próxima rodada. strength: força de cada clube (ID -> 1..99). fixed: placares já
## decididos fora daqui (ex.: o jogo do clube do jogador), {"ID_casa|ID_fora": [g0, g1]}.
static func play_round(lg: Dictionary, strength: Callable, fixed: Dictionary = {}) -> Array:
	if bool(lg.done): return []
	var rd := int(lg.round)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lg.seed) * 1000 + rd
	var out: Array = []
	for g in (lg.sched as Array)[rd]:
		var h: String = lg.teams[int(g[0])]
		var a: String = lg.teams[int(g[1])]
		var key := h + "|" + a
		var sc: Array = fixed.get(key, [])
		if sc.size() != 2:
			var sh := float(strength.call(h))
			var sa := float(strength.call(a))
			sc = [_pois(rng, _lambda(sh, sa, true)), _pois(rng, _lambda(sa, sh, false))]
		_apply(lg, h, a, int(sc[0]), int(sc[1]))
		out.append([h, a, int(sc[0]), int(sc[1])])
	(lg.res as Array).append(out)
	lg.round = rd + 1
	if int(lg.round) >= rounds(lg): lg.done = true
	return out

static func play_all(lg: Dictionary, strength: Callable) -> void:
	while not bool(lg.done): play_round(lg, strength)

static func _lambda(ts: float, os: float, home: bool) -> float:
	return clampf((1.35 if home else 1.1) * pow(maxf(ts, 1.0) / maxf(os, 1.0), 2), 0.3, 3.2)

static func _pois(rng: RandomNumberGenerator, lam: float) -> int:
	var L := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= rng.randf()
		if p <= L: break
		k += 1
	return k

static func _apply(lg: Dictionary, h: String, a: String, gh: int, ga: int) -> void:
	var r := rules(String(lg.comp))
	var pw := int(r.get("win", 3))
	var pd := int(r.get("draw", 1))
	var th: Dictionary = lg.tab[h]
	var ta: Dictionary = lg.tab[a]
	th.p += 1
	ta.p += 1
	th.gf += gh
	th.ga += ga
	ta.gf += ga
	ta.ga += gh
	ta.agf += ga
	if gh > ga:
		th.w += 1
		ta.l += 1
		th.pts += pw
	elif gh < ga:
		ta.w += 1
		th.l += 1
		ta.pts += pw
	else:
		th.d += 1
		ta.d += 1
		th.pts += pd
		ta.pts += pd

# ---------------------------------------------------------------- classificação

## Classificação na ordem dos critérios da competição. Devolve [{id, pos, p, w, d, l, gf, ga, gd, pts}].
## Confronto direto: minitabela só entre os clubes empatados em pontos (vale para 2 ou mais clubes).
static func standings(lg: Dictionary) -> Array:
	var r := rules(String(lg.comp))
	var tb: Array = r.get("tiebreak", ["pts", "gd", "gf"])
	var rows: Array = []
	var by_pts := {}
	for id in lg.teams:
		var t: Dictionary = lg.tab[id]
		var row := {"id": id, "p": t.p, "w": t.w, "d": t.d, "l": t.l, "gf": t.gf, "ga": t.ga, "gd": int(t.gf) - int(t.ga),
			"pts": t.pts, "agf": t.agf, "h2h_pts": 0, "h2h_gd": 0, "h2h_gf": 0}
		rows.append(row)
		if not by_pts.has(row.pts): by_pts[row.pts] = []
		by_pts[row.pts].append(row)
	for grp in by_pts.values():
		if (grp as Array).size() > 1: _mini_table(lg, grp, r)
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		for k in tb:
			var a := _crit(x, String(k))
			var b := _crit(y, String(k))
			if a != b: return a > b
		return String(x.id) < String(y.id))   # último recurso estável (o regulamento manda sortear)
	for i in rows.size(): rows[i].pos = i + 1
	return rows

static func _crit(x: Dictionary, k: String) -> int:
	match k:
		"wins": return int(x.w)
		"away_gf": return int(x.agf)
	return int(x.get(k, 0))

static func _mini_table(lg: Dictionary, grp: Array, r: Dictionary) -> void:
	var idx := {}
	for row in grp: idx[String(row.id)] = row
	var pw := int(r.get("win", 3))
	var pd := int(r.get("draw", 1))
	for rd in lg.res:
		for g in rd:
			if not (idx.has(g[0]) and idx.has(g[1])): continue
			var h: Dictionary = idx[g[0]]
			var a: Dictionary = idx[g[1]]
			var gh := int(g[2])
			var ga := int(g[3])
			h.h2h_gf += gh
			a.h2h_gf += ga
			h.h2h_gd += gh - ga
			a.h2h_gd += ga - gh
			if gh > ga: h.h2h_pts += pw
			elif gh < ga: a.h2h_pts += pw
			else:
				h.h2h_pts += pd
				a.h2h_pts += pd

# ---------------------------------------------------------------- fim de temporada

## Resultado da temporada pelas regras: campeão, acesso direto, rebaixamento direto e quem
## disputa playoff (acesso e permanência). Os playoffs são decididos em `resolve_playoffs`.
static func outcome(lg: Dictionary) -> Dictionary:
	var r := rules(String(lg.comp))
	var st := standings(lg)
	var ids: Array = st.map(func(x): return String(x.id))
	var n := ids.size()
	var up := int(r.get("promote", 0))
	var down := int(r.get("relegate", 0))
	var o := {"comp": lg.comp, "season": lg.season, "champion": ids[0], "table": ids,
		"promoted": ids.slice(0, up), "relegated": ids.slice(n - down, n),
		"up_playoff": _slots(ids, r.get("promote_playoff", [])), "down_playoff": _slots(ids, r.get("relegate_playoff", []))}
	return o

## Posições (1 = primeiro) -> IDs. Posição negativa conta de baixo (-1 = último).
static func _slots(ids: Array, pos: Variant) -> Array:
	var out: Array = []
	if not (pos is Array): return out
	for p in pos:
		var i := int(p) - 1 if int(p) > 0 else ids.size() + int(p)
		if i >= 0 and i < ids.size(): out.append(ids[i])
	return out

## Mata-mata simples entre dois clubes (ida e volta; empate no agregado: pênaltis 50%).
static func tie(a: String, b: String, strength: Callable, rng: RandomNumberGenerator) -> String:
	var sa := float(strength.call(a))
	var sb := float(strength.call(b))
	var ga := _pois(rng, _lambda(sa, sb, true)) + _pois(rng, _lambda(sa, sb, false))
	var gb := _pois(rng, _lambda(sb, sa, false)) + _pois(rng, _lambda(sb, sa, true))
	if ga != gb: return a if ga > gb else b
	return a if rng.randf() < 0.5 else b

## Playoff de acesso de uma divisão: chave entre os classificados (1º x último, 2º x penúltimo...)
## até sobrar `spots` vencedores. Devolve os IDs que sobem.
static func playoff_winners(teams: Array, spots: int, strength: Callable, rng: RandomNumberGenerator) -> Array:
	var cur := teams.duplicate()
	while cur.size() > spots and cur.size() >= 2:
		var nxt: Array = []
		var m := cur.size()
		for k in m >> 1: nxt.append(tie(cur[k], cur[m - 1 - k], strength, rng))
		if m % 2 == 1: nxt.append(cur[m >> 1])
		cur = nxt
	return cur

# ---------------------------------------------------------------- pirâmide (acesso e rebaixamento)

## Fecha a temporada de um país inteiro e monta os participantes da próxima.
## seasons: {comp: temporada encerrada}. Devolve {next: {comp: [IDs]}, moves: [...], history: [...]}.
## Regras de ligação entre divisões em rules.json ("pyramids" e, em cada competição, quantos sobem,
## descem e como é o playoff entre divisões: "cross_playoff": o último lugar da de cima pega o
## vencedor do playoff da de baixo). A divisão mais baixa cadastrada só troca clubes com a de baixo
## se a de baixo existir no banco (sem clube inventado: senão ninguém cai dela).
static func advance_country(country: String, seasons: Dictionary, seed: int, strength: Callable) -> Dictionary:
	var pyr := pyramid(country)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var outs := {}
	for c in pyr:
		if not seasons.has(c) or not bool((seasons[c] as Dictionary).done): return {"error": "temporada de %s não terminou" % c}
		outs[c] = outcome(seasons[c])
	var next := {}
	for c in pyr: next[c] = (seasons[c].teams as Array).duplicate()
	var moves: Array = []
	for i in pyr.size() - 1:
		var hi: String = pyr[i]
		var lo: String = pyr[i + 1]
		var oh: Dictionary = outs[hi]
		var ol: Dictionary = outs[lo]
		var rl := rules(lo)
		var rh := rules(hi)
		var going_down: Array = (oh.relegated as Array).duplicate()
		var going_up: Array = (ol.promoted as Array).duplicate()
		# playoff de acesso dentro da divisão de baixo
		var po_spots := int(rl.get("promote_playoff_spots", 0))
		var po_winners: Array = []
		if po_spots > 0 and not (ol.up_playoff as Array).is_empty():
			po_winners = playoff_winners(ol.up_playoff, po_spots, strength, rng)
		# playoff entre divisões: o(s) clube(s) da zona de playoff de cima contra os vencedores de baixo
		var cross := bool(rh.get("cross_playoff", false))
		if cross and not (oh.down_playoff as Array).is_empty():
			for k in (oh.down_playoff as Array).size():
				var top_team: String = oh.down_playoff[k]
				if k >= po_winners.size(): break
				var w := tie(top_team, po_winners[k], strength, rng)
				if w != top_team:
					going_down.append(top_team)
					going_up.append(po_winners[k])
				moves.append({"kind": "playoff_entre_divisoes", "a": top_team, "b": po_winners[k], "winner": w, "hi": hi, "lo": lo})
		else:
			going_up.append_array(po_winners)
		if going_up.size() != going_down.size():
			return {"error": "regras de %s/%s não fecham: sobem %d, descem %d" % [hi, lo, going_up.size(), going_down.size()]}
		for t in going_down:
			(next[hi] as Array).erase(t)
			(next[lo] as Array).append(t)
			moves.append({"kind": "rebaixado", "club": t, "from": hi, "to": lo})
		for t in going_up:
			(next[lo] as Array).erase(t)
			(next[hi] as Array).append(t)
			moves.append({"kind": "promovido", "club": t, "from": lo, "to": hi})
	# conferência: ninguém em duas divisões, ninguém sumiu, tamanhos do regulamento mantidos
	var all := {}
	for c in pyr:
		if (next[c] as Array).size() != int(rules(c).get("teams", (next[c] as Array).size())):
			return {"error": "%s ficaria com %d clubes" % [c, (next[c] as Array).size()]}
		for t in next[c]:
			if all.has(t): return {"error": "%s em duas divisões" % t}
			all[t] = c
	var hist: Array = []
	for c in pyr:
		var o: Dictionary = outs[c]
		hist.append({"comp": c, "season": seasons[c].season, "champion": o.champion, "table": o.table,
			"promoted": moves.filter(func(m): return m.kind == "promovido" and m.from == c).map(func(m): return m.club),
			"relegated": moves.filter(func(m): return m.kind == "rebaixado" and m.from == c).map(func(m): return m.club)})
	return {"next": next, "moves": moves, "history": hist}

## Rótulo da temporada seguinte ("2026/27" -> "2027/28"; "2026" -> "2027").
static func next_label(season: String) -> String:
	if "/" in season:
		var a := int(season.get_slice("/", 0)) + 1
		return "%d/%02d" % [a, (a + 1) % 100]
	return str(int(season) + 1)

# ---------------------------------------------------------------- dados do banco

## Participantes de uma competição numa temporada (do banco). Lista vazia se não houver.
static func participants(comp: String, season: String) -> Array:
	var out: Array = []
	for r in WorldDB.club_competitions():
		if String(r.competition) == comp and String(r.season) == season: out.append(String(r.club))
	out.sort()
	return out

## Situação dos dados de cada divisão da pirâmide: completa (bate com o regulamento), incompleta
## (lista menor que o regulamento) ou a cadastrar (sem fonte). Nunca preenchida com clube inventado.
static func coverage(country: String) -> Array:
	var out: Array = []
	for c in pyramid(country):
		var r := rules(c)
		var season := String(r.get("season", ""))
		var n := participants(c, season).size() if season != "" else 0
		var need := int(r.get("teams", 0))
		out.append({"comp": c, "name": String(r.get("name", c)), "season": season, "have": n, "need": need,
			"status": "completa" if n == need and need > 0 else ("a cadastrar" if n == 0 else "incompleta")})
	return out
