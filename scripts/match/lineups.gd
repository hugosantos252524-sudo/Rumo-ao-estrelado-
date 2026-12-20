class_name Lineups
extends RefCounted
## v21.2: escalações dos dois times para a apresentação antes do jogo e para o campo ao vivo.
##
## - Seu time: o elenco do save (`s.squad`, criado por `LeagueSys.make_squad`) no 4-3-3 que o
##   campo ao vivo já usa, com o herói na vaga da posição dele (no banco, se o técnico não confia).
## - Adversário: o banco de clubes não tem jogadores. Por decisão do produtor, cada clube recebe um
##   ELENCO FICTÍCIO FIXO, criado uma vez com o mesmo gerador de nomes do seu elenco e guardado na
##   carreira (`s.opp_sq`). Sempre o mesmo para aquele clube; nenhum jogador real.
## - Formação do adversário: uma por clube, fixa, entre as que o campo sabe desenhar.
## O gerador usa um sorteio próprio (semente pelo clube): não mexe no sorteio do jogo.

## Vagas por formação: [posição, x, profundidade] (profundidade 0 = linha do próprio gol, 1 = meio-campo).
## A ordem é a mesma das vagas do campo ao vivo (`PitchView.home_base`/`away_base`).
const FORMS := {
	"4-3-3": [["Lateral", 0.15, 0.38], ["Zagueiro", 0.37, 0.30], ["Zagueiro", 0.63, 0.30], ["Lateral", 0.85, 0.38],
		["Volante", 0.5, 0.55], ["Meia", 0.3, 0.72], ["Meia", 0.7, 0.72], ["Ponta", 0.15, 0.92], ["Atacante", 0.5, 0.98], ["Ponta", 0.85, 0.92]],
	"4-4-2": [["Lateral", 0.15, 0.38], ["Zagueiro", 0.37, 0.30], ["Zagueiro", 0.63, 0.30], ["Lateral", 0.85, 0.38],
		["Meia", 0.15, 0.62], ["Volante", 0.38, 0.68], ["Volante", 0.62, 0.68], ["Meia", 0.85, 0.62], ["Atacante", 0.4, 0.92], ["Atacante", 0.6, 0.92]],
	"4-2-3-1": [["Lateral", 0.15, 0.38], ["Zagueiro", 0.37, 0.30], ["Zagueiro", 0.63, 0.30], ["Lateral", 0.85, 0.38],
		["Volante", 0.38, 0.55], ["Volante", 0.62, 0.55], ["Ponta", 0.15, 0.78], ["Meia", 0.5, 0.76], ["Ponta", 0.85, 0.78], ["Atacante", 0.5, 0.95]],
	"3-5-2": [["Zagueiro", 0.28, 0.32], ["Zagueiro", 0.5, 0.28], ["Zagueiro", 0.72, 0.32], ["Lateral", 0.1, 0.6],
		["Volante", 0.38, 0.55], ["Volante", 0.62, 0.55], ["Lateral", 0.9, 0.6], ["Meia", 0.5, 0.74], ["Atacante", 0.4, 0.94], ["Atacante", 0.6, 0.94]],
	"4-1-4-1": [["Lateral", 0.15, 0.38], ["Zagueiro", 0.37, 0.30], ["Zagueiro", 0.63, 0.30], ["Lateral", 0.85, 0.38],
		["Volante", 0.5, 0.5], ["Ponta", 0.15, 0.72], ["Meia", 0.38, 0.7], ["Meia", 0.62, 0.7], ["Ponta", 0.85, 0.72], ["Atacante", 0.5, 0.95]],
}
const MY_FORM := "4-3-3"
const OPP_FORMS := ["4-4-2", "4-3-3", "4-2-3-1", "3-5-2", "4-1-4-1"]
const BENCH_POS := ["Goleiro", "Zagueiro", "Lateral", "Volante", "Meia", "Atacante", "Ponta"]
const ABBR := {"Goleiro": "GOL", "Zagueiro": "ZAG", "Lateral": "LAT", "Volante": "VOL", "Meia": "MEI", "Atacante": "ATA", "Ponta": "PON"}
## Vaga do herói no 4-3-3 (a mesma do campo ao vivo).
const HERO_SLOT := {"Zagueiro": 1, "Volante": 4, "Meia": 5, "Atacante": 8}
const CACHE_MAX := 24        # elencos de adversários guardados na carreira (os mais recentes)
const VERSION := 1

## Formação fixa do clube adversário.
static func form_for(club: String) -> String:
	return OPP_FORMS[absi(hash("form:" + club)) % OPP_FORMS.size()]

## Posições do campo ao vivo (10 jogadores de linha) para a formação. away: o adversário (ataca para baixo).
static func live_slots(f: String, away: bool) -> Array:
	var out := []
	for sl in FORMS.get(f, FORMS[MY_FORM]):
		var d := float(sl[2])
		out.append(Vector2(float(sl[1]), d if away else 2.0 - d))
	return out

## Elenco fictício fixo do clube adversário: {f, base, xi: [11], bench: [7]}. Guardado em s.opp_sq.
static func opp_squad(s: Dictionary, club: String, base: float) -> Dictionary:
	if not (s.get("opp_sq") is Dictionary): s.opp_sq = {}
	var cache: Dictionary = s.opp_sq
	if cache.has(club) and cache[club] is Dictionary and (cache[club].get("xi", []) as Array).size() == 11:
		var sq: Dictionary = cache[club]
		# o clube ficou mais forte ou mais fraco desde a última vez: os mesmos jogadores, outro nível
		var dlt := roundi(base - float(sq.get("base", base)))
		if absi(dlt) >= 4:
			for p in sq.xi + sq.bench: p.ovr = clampi(int(p.ovr) + dlt, 35, 94)
			sq.base = base
		sq.at = int(s.get("seas", 1)) * 1000 + int(s.get("day", 0))
		return sq
	var sq2 := _make(s, club, base)
	cache[club] = sq2
	if cache.size() > CACHE_MAX:
		var oldest := ""
		var oa := 1 << 40
		for k in cache:
			if k != club and int(cache[k].get("at", 0)) < oa:
				oa = int(cache[k].get("at", 0))
				oldest = k
		if oldest != "": cache.erase(oldest)
	return sq2

static func _make(s: Dictionary, club: String, base: float) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("sq:%s:%s" % [club, PlayerLogic.seed_name(s)])  # v27.5: nome original
	var fn: Array = Data.events.rival_first
	var ln: Array = Data.events.rival_last
	var used := {String(s.get("n", "")): true}
	var f := form_for(club)
	var b := roundi(base)
	var gk := KeeperSys.of(club, base)
	var mk := func(pos: String, num: int, ovr: int) -> Dictionary:
		var n := ""
		for _k in 12:
			n = "%s %s" % [fn[r.randi() % fn.size()], ln[r.randi() % ln.size()]]
			if not used.has(n): break
		used[n] = true
		var age := r.randi_range(18, 34)
		return {"n": n, "pos": pos, "num": num, "ovr": ovr, "age": age}
	var xi := [mk.call("Goleiro", 1, clampi(roundi(KeeperSys.rating(gk)), 35, 94))]
	var slots: Array = FORMS[f]
	for i in slots.size():
		xi.append(mk.call(String(slots[i][0]), i + 2, clampi(b + r.randi_range(-6, 6), 35, 94)))
	var bench := []
	for i in BENCH_POS.size():
		bench.append(mk.call(BENCH_POS[i], 12 + i, clampi(b - 4 + r.randi_range(-6, 4), 35, 94)))
	var cap := 1
	for i in range(1, xi.size()):
		if int(xi[i].age) >= 27 and int(xi[i].ovr) >= int(xi[cap].ovr): cap = i
	xi[cap].cap = true
	return {"v": VERSION, "f": f, "base": base, "xi": xi, "bench": bench, "at": int(s.get("seas", 1)) * 1000 + int(s.get("day", 0))}

## Seu time no 4-3-3: {f, xi: [11], bench: [até 7]}. Cada jogador: {n, pos, num, ovr, cap?, hero?}.
## sq: o elenco de onde sair (o do clube; na seleção, um elenco fixo da seleção).
static func mine(s: Dictionary, sq: Array = [], benched: bool = false) -> Dictionary:
	if sq.is_empty(): sq = s.get("squad", [])
	var hero := {"n": String(s.get("nick", s.get("n", "Você"))), "pos": String(s.get("pos", "Meia")), "num": int(s.get("num", 10)),
		"ovr": PlayerLogic.ovr(s), "hero": true}
	var pool: Array = []
	for p in sq:
		if not p.get("hero", false): pool.append(p)
	pool.sort_custom(func(a, b): return int(a.ovr) > int(b.ovr))
	var used := {}
	var take := func(pos: String) -> Dictionary:
		for p in pool:
			if not used.has(p) and String(p.pos) == pos:
				used[p] = true
				return p
		for p in pool:
			if not used.has(p) and String(p.pos) != "Goleiro":
				used[p] = true
				return p
		return {}
	var xi := []
	var gk: Dictionary = take.call("Goleiro")
	if not gk.is_empty():
		var gr := _row(gk, "Goleiro")
		gr.sl = 0
		xi.append(gr)
	var hs: int = -1 if benched else int(HERO_SLOT.get(String(s.get("pos", "Meia")), 5))
	var slots: Array = FORMS[MY_FORM]
	for i in slots.size():
		if i == hs:
			var h := hero.duplicate()
			h.slot_pos = String(slots[i][0])
			h.sl = i + 1
			xi.append(h)
			continue
		var p: Dictionary = take.call(String(slots[i][0]))
		if not p.is_empty():
			var rw := _row(p, String(slots[i][0]))
			rw.sl = i + 1
			xi.append(rw)
	var bench := []
	if benched: bench.append(hero.duplicate())
	for p in pool:
		if bench.size() >= 7: break
		if not used.has(p): bench.append(_row(p, String(p.pos)))
	# capitão: o do elenco, se estiver em campo; senão o mais forte dos titulares
	var ci := -1
	for i in xi.size():
		if xi[i].get("cap", false): ci = i
	if ci < 0:
		for i in xi.size():
			if not xi[i].get("hero", false) and (ci < 0 or int(xi[i].ovr) > int(xi[ci].ovr)): ci = i
		if ci >= 0: xi[ci].cap = true
	for p in bench: p.erase("cap")
	return {"f": MY_FORM, "xi": xi, "bench": bench}

static func _row(p: Dictionary, slot_pos: String) -> Dictionary:
	var r := {"n": String(p.n), "pos": String(p.pos), "num": int(p.get("num", 0)), "ovr": int(p.get("ovr", 50)), "slot_pos": slot_pos}
	if p.get("cap", false): r.cap = true
	return r

## Capitão e goleiro de uma escalação.
static func captain(l: Dictionary) -> Dictionary:
	for p in l.get("xi", []):
		if p.get("cap", false): return p
	return {}

static func keeper(l: Dictionary) -> Dictionary:
	var xi: Array = l.get("xi", [])
	return xi[0] if not xi.is_empty() and String(xi[0].pos) == "Goleiro" else {}

## Nome curto para a placa (primeiro nome; o herói usa o apelido). dup: primeiros nomes repetidos
## no time ganham a inicial do sobrenome ("Wesley C.").
static func short(p: Dictionary, dup: Dictionary = {}) -> String:
	if p.get("hero", false): return String(p.n)
	var f := String(p.n).get_slice(" ", 0)
	if int(dup.get(f, 0)) > 1 and String(p.n).get_slice_count(" ") > 1:
		return "%s %s." % [f, String(p.n).get_slice(" ", 1).left(1)]
	return f

## Quantas vezes cada primeiro nome aparece na lista (para o short).
static func first_counts(lst: Array) -> Dictionary:
	var c := {}
	for p in lst:
		if p.get("hero", false): continue
		var f := String(p.n).get_slice(" ", 0)
		c[f] = int(c.get(f, 0)) + 1
	return c
