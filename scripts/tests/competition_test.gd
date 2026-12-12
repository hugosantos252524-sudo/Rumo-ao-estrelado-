extends Node
## v23.1 WORLD FOOTBALL DATABASE — Fase 2: motor de competições (regras, tabela de jogos,
## classificação com desempate da liga, fim de temporada, acesso e rebaixamento na pirâmide).
## Só lógica: roda com --headless. Não escreve nada em user://.
var ok := 0
var fail := 0

func check(c: bool, msg: String) -> void:
	if c: ok += 1
	else:
		fail += 1
		print("FAIL ", msg)

func _str(id: String) -> int:
	return WorldDB.strength(id)

func _ready() -> void:
	var files0 := _user_files()
	var sf := Callable(self, "_str")
	_rules_ok()
	_schedule_ok()
	_season_guards(sf)
	_determinism(sf)
	_tiebreaks()
	_pyramid_en(sf)
	_pyramid_cross(sf)
	_coverage()
	check(CompetitionSys.next_label("2025/26") == "2026/27", "rótulo 2025/26 -> 2026/27")
	check(CompetitionSys.next_label("2099/00") == "2100/01", "rótulo na virada do século")
	check(CompetitionSys.next_label("2025") == "2026", "rótulo de ano único")
	check(_user_files() == files0, "nada gravado em user://")
	print("COMP ok=%d fail=%d" % [ok, fail])
	get_tree().quit(1 if fail > 0 else 0)

func _user_files() -> Array:
	var out: Array = []
	var d := DirAccess.open("user://")
	if d:
		for f in d.get_files(): out.append(f)
	out.sort()
	return out

# ---- regras: toda divisão da pirâmide tem regra e a troca entre divisões fecha
func _rules_ok() -> void:
	var all := CompetitionSys.rules_all()
	check(not all.is_empty(), "rules.json carregado")
	for cc in (all.pyramids as Dictionary).keys():
		var pyr := CompetitionSys.pyramid(cc)
		for i in pyr.size():
			var r := CompetitionSys.rules(pyr[i])
			check(not r.is_empty(), "regra de %s" % pyr[i])
			check(WorldDB.competition(pyr[i]).size() > 0, "%s existe no banco" % pyr[i])
			check(r.get("verified", true) == false, "%s marcada como não conferida" % pyr[i])
			for k in r.tiebreak: check(k in CompetitionSys.TIEBREAKS, "%s: critério %s conhecido" % [pyr[i], k])
			if i + 1 < pyr.size():
				var lo := CompetitionSys.rules(pyr[i + 1])
				var down := int(r.relegate) + (1 if r.get("cross_playoff", false) else 0)
				var up := int(lo.promote) + int(lo.get("promote_playoff_spots", 0))
				check(down == up, "%s/%s: descem %d, sobem %d" % [pyr[i], pyr[i + 1], down, up])
	check(CompetitionSys.rules("CP-AR-1").is_empty(), "Argentina (zonas) sem regra inventada")

# ---- tabela de jogos: turno e returno, todos contra todos, 1 jogo por rodada
func _schedule_ok() -> void:
	for n in [20, 24, 18, 5]:
		var sc := CompetitionSys.schedule(n, 2, 7)
		var need: int = (n - 1 if n % 2 == 0 else n) * 2
		check(sc.size() == need, "n=%d: %d rodadas (%d)" % [n, need, sc.size()])
		var pairs := {}
		var homes := {}
		var good_rounds := true
		for rd in sc:
			var seen := {}
			for g in rd:
				if seen.has(g[0]) or seen.has(g[1]): good_rounds = false
				seen[g[0]] = true
				seen[g[1]] = true
				pairs["%d-%d" % [g[0], g[1]]] = int(pairs.get("%d-%d" % [g[0], g[1]], 0)) + 1
				homes[g[0]] = int(homes.get(g[0], 0)) + 1
			if seen.size() != (n if n % 2 == 0 else n - 1): good_rounds = false
		check(good_rounds, "n=%d: cada clube joga no máximo 1 vez por rodada" % n)
		var all_once := true
		for a in n:
			for b in n:
				if a != b and int(pairs.get("%d-%d" % [a, b], 0)) != 1: all_once = false
		check(all_once, "n=%d: cada confronto uma vez em casa e uma fora" % n)
		check(homes.size() == n and homes.values().all(func(v): return v == n - 1), "n=%d: mandos iguais" % n)

func _season_guards(sf: Callable) -> void:
	var en := CompetitionSys.participants("CP-EN-1", "2025/26")
	check(en.size() == 20, "Premier League 2025/26 com 20 clubes do banco")
	check(CompetitionSys.new_season("CP-EN-1", "2025/26", en.slice(0, 19), 1).is_empty(), "recusa quantidade errada")
	var dup := en.duplicate()
	dup[1] = dup[0]
	check(CompetitionSys.new_season("CP-EN-1", "2025/26", dup, 1).is_empty(), "recusa clube repetido")
	check(CompetitionSys.new_season("CP-XX-9", "2025/26", en, 1).is_empty(), "recusa competição sem regra")
	var lg := CompetitionSys.new_season("CP-EN-1", "2025/26", en, 11)
	var t0 := Time.get_ticks_usec()
	CompetitionSys.play_all(lg, sf)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("COMP temporada de 38 rodadas: %.1f ms" % ms)
	check(bool(lg.done) and int(lg.round) == 38, "38 rodadas jogadas")
	check(CompetitionSys.play_round(lg, sf).is_empty(), "temporada encerrada não joga mais")
	var st := CompetitionSys.standings(lg)
	var games := 0
	var pts := 0
	var gf := 0
	var ga := 0
	var draws := 0
	for r in st:
		games += int(r.p)
		pts += int(r.pts)
		gf += int(r.gf)
		ga += int(r.ga)
		draws += int(r.d)
	check(st.all(func(r): return int(r.p) == 38), "todos com 38 jogos")
	check(gf == ga, "gols pró = gols contra")
	check(pts == 3 * (380 - draws / 2) + draws, "pontos batem com vitórias e empates")
	for i in st.size() - 1: check(int(st[i].pts) >= int(st[i + 1].pts), "ordem por pontos %d" % i)
	var o := CompetitionSys.outcome(lg)
	check(o.champion == st[0].id, "campeão é o 1º")
	check((o.relegated as Array) == [st[17].id, st[18].id, st[19].id], "3 últimos rebaixados")
	# placar decidido fora (o jogo do clube do jogador) é respeitado
	var lg2 := CompetitionSys.new_season("CP-EN-1", "2025/26", en, 11)
	var g0: Array = (lg2.sched as Array)[0][0]
	var key := "%s|%s" % [en[g0[0]], en[g0[1]]]
	var res := CompetitionSys.play_round(lg2, sf, {key: [5, 4]})
	check(res[0] == [en[g0[0]], en[g0[1]], 5, 4], "placar fixo usado")
	check(int(lg2.tab[en[g0[0]]].gf) == 5 and int(lg2.tab[en[g0[1]]].pts) == 0, "placar fixo na tabela")

func _determinism(sf: Callable) -> void:
	var en := CompetitionSys.participants("CP-EN-1", "2025/26")
	var a := CompetitionSys.new_season("CP-EN-1", "2025/26", en, 99)
	var b := CompetitionSys.new_season("CP-EN-1", "2025/26", en, 99)
	var c := CompetitionSys.new_season("CP-EN-1", "2025/26", en, 100)
	CompetitionSys.play_all(a, sf)
	CompetitionSys.play_all(b, sf)
	CompetitionSys.play_all(c, sf)
	check(a.res == b.res, "mesma semente, mesma temporada")
	check(a.res != c.res, "semente diferente, temporada diferente")
	# os fortes terminam em média acima dos fracos (30 temporadas)
	var top := 0.0
	var low := 0.0
	var by_str := en.duplicate()
	by_str.sort_custom(func(x, y): return WorldDB.strength(x) > WorldDB.strength(y))
	for s in 30:
		var lg := CompetitionSys.new_season("CP-EN-1", "2025/26", en, 500 + s)
		CompetitionSys.play_all(lg, sf)
		var st := CompetitionSys.standings(lg)
		for r in st:
			if r.id in by_str.slice(0, 5): top += r.pos
			if r.id in by_str.slice(15, 20): low += r.pos
	print("COMP posição média: 5 mais fortes %.1f, 5 mais fracos %.1f" % [top / 150.0, low / 150.0])
	check(top < low, "força pesa na classificação")

# ---- desempate: confronto direto (Espanha) x saldo (Inglaterra)
func _tiebreaks() -> void:
	var ids := ["A", "B", "C", "D"]
	for comp in ["CP-ES-1", "CP-EN-1"]:
		var lg := {"comp": comp, "teams": ids, "res": [], "tab": {}}
		for t in ids: lg.tab[t] = {"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0, "agf": 0}
		var games := [["A", "B", 1, 0], ["B", "A", 0, 0], ["B", "C", 6, 0], ["D", "A", 1, 0], ["C", "D", 0, 0]]
		for g in games: CompetitionSys._apply(lg, g[0], g[1], g[2], g[3])
		lg.res = [games]
		# A e B: 4 pontos cada; A ganhou o confronto (1x0, 0x0), B tem saldo muito maior
		var st := CompetitionSys.standings(lg)
		var pa := 0
		var pb := 0
		for r in st:
			if r.id == "A": pa = r.pos
			if r.id == "B": pb = r.pos
		if comp == "CP-ES-1": check(pa < pb, "Espanha: confronto direto antes do saldo")
		else: check(pb < pa, "Inglaterra: saldo antes do confronto direto")

# ---- pirâmide inglesa real (4 divisões completas no banco): 5 temporadas seguidas
func _pyramid_en(sf: Callable) -> void:
	var pyr := CompetitionSys.pyramid("EN")
	var season := "2025/26"
	var cur := {}
	var all0 := {}
	for c in pyr:
		cur[c] = CompetitionSys.participants(c, season)
		for t in cur[c]: all0[t] = true
	check(all0.size() == 20 + 24 + 24 + 24, "92 clubes distintos na pirâmide inglesa")
	var hist: Array = []
	var t0 := Time.get_ticks_usec()
	for y in 5:
		var seasons := {}
		for i in pyr.size():
			var lg := CompetitionSys.new_season(pyr[i], season, cur[pyr[i]], 1000 * y + i)
			check(not lg.is_empty(), "%s %s criada" % [pyr[i], season])
			CompetitionSys.play_all(lg, sf)
			seasons[pyr[i]] = lg
		var adv := CompetitionSys.advance_country("EN", seasons, 77 + y, sf)
		check(not adv.has("error"), "avanço %s: %s" % [season, adv.get("error", "ok")])
		if adv.has("error"): return
		var moved := {}
		for m in adv.moves:
			if m.kind in ["promovido", "rebaixado"]:
				check(not moved.has(m.club), "%s movido uma vez só" % m.club)
				moved[m.club] = true
		check(moved.size() == 2 * (3 + 3 + 4), "%s: 20 trocas de divisão (%d)" % [season, moved.size()])
		# promovidos de verdade vieram do topo da tabela de baixo; rebaixados do fundo
		var lo_tab: Array = CompetitionSys.outcome(seasons["CP-EN-2"]).table
		for m in adv.moves:
			if m.kind == "promovido" and m.from == "CP-EN-2": check(lo_tab.find(m.club) < 6, "promovido do Championship entre os 6 primeiros")
		var all1 := {}
		for c in pyr:
			check((adv.next[c] as Array).size() == int(CompetitionSys.rules(c).teams), "%s mantém o tamanho" % c)
			for t in adv.next[c]:
				check(not all1.has(t), "%s em uma divisão só" % t)
				all1[t] = true
		check(all1.size() == all0.size() and all1.keys().all(func(k): return all0.has(k)), "ninguém sumiu nem foi inventado")
		hist.append_array(adv.history)
		cur = adv.next
		season = CompetitionSys.next_label(season)
	print("COMP 5 temporadas x 4 divisões: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	check(hist.size() == 20 and hist[19].season == "2029/30", "histórico de 5 temporadas guardado")
	check(hist.all(func(h): return WorldDB.has(h.champion)), "campeões são clubes do banco")

# ---- playoff entre divisões (Alemanha: 16º da Bundesliga x 3º da 2. Bundesliga)
func _pyramid_cross(sf: Callable) -> void:
	var seasons := {}
	for c in CompetitionSys.pyramid("DE"):
		var lg := CompetitionSys.new_season(c, "2025/26", CompetitionSys.participants(c, "2025/26"), 5)
		check(not lg.is_empty(), "%s criada" % c)
		if lg.is_empty(): return
		CompetitionSys.play_all(lg, sf)
		seasons[c] = lg
	var adv := CompetitionSys.advance_country("DE", seasons, 3, sf)
	check(not adv.has("error"), "avanço Alemanha: %s" % adv.get("error", "ok"))
	if adv.has("error"): return
	var po: Array = adv.moves.filter(func(m): return m.kind == "playoff_entre_divisoes")
	check(po.size() == 1, "1 playoff entre divisões")
	var t1: Array = CompetitionSys.outcome(seasons["CP-DE-1"]).table
	var t2: Array = CompetitionSys.outcome(seasons["CP-DE-2"]).table
	check(po[0].a == t1[15] and po[0].b == t2[2], "16º x 3º")
	var w: String = po[0].winner
	check(w in adv.next["CP-DE-1"], "vencedor do playoff na Bundesliga")
	var loser: String = po[0].b if w == po[0].a else po[0].a
	check(loser in adv.next["CP-DE-2"], "perdedor do playoff na 2. Bundesliga")
	var ups: Array = adv.moves.filter(func(m): return m.kind == "promovido")
	check(ups.size() == 2 or ups.size() == 3, "2 ou 3 promovidos")

func _coverage() -> void:
	var en := CompetitionSys.coverage("EN")
	check(en.size() == 4 and en.all(func(c): return c.status == "completa"), "Inglaterra: 4 divisões completas")
	var it := CompetitionSys.coverage("IT")
	var b: Dictionary = it[1]
	check(b.status == "incompleta" and b.have == 19 and b.need == 20, "Serie B marcada incompleta (19 de 20)")
	var br := CompetitionSys.coverage("BR")
	check(br[1].status == "incompleta", "Série B do Brasil marcada incompleta")
	var rep := []
	for cc in (CompetitionSys.rules_all().pyramids as Dictionary).keys():
		for c in CompetitionSys.coverage(cc): rep.append("%s %d/%d %s" % [c.comp, c.have, c.need, c.status])
	print("COMP cobertura: ", ", ".join(rep))
