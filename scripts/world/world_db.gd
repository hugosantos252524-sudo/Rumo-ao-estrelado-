class_name WorldDB
extends RefCounted
## Banco Mundial de Clubes (v19.1): clubes reais de 100 países (OpenFootball, CC0), gerado por
## tools/clubdb/import_clubs.py em data/world/. Carregamento sob demanda:
##  - index.json (leve): busca, filtros e paginação, sem abrir os arquivos dos países;
##  - clubs/<PAÍS>.json: ficha completa, apelidos, atributos SIMULADOS e visual genérico,
##    com cache dos últimos países abertos (nada de milhares de clubes na memória ao mesmo tempo).
## O ID (ex.: BR-000003) é permanente: é ele que vai para o save, as propostas e a liga.

const DIR := "res://data/world/"
const CACHE_MAX := 6
const I_ID := 0
const I_NAME := 1
const I_SHORT := 2
const I_CC := 3
const I_LEAGUE := 4
const I_DIV := 5
const I_STATUS := 6
const I_KIND := 7
const I_STR := 8
const I_SEARCH := 9

static var _rows: Array = []
static var _by_id: Dictionary = {}
static var _countries: Dictionary = {}
static var _comps: Dictionary = {}
static var _cache: Dictionary = {}
static var _cache_order: Array = []
static var _meta: Dictionary = {}

static func _json(p: String) -> Variant:
	if not FileAccess.file_exists(p): return null
	return JSON.parse_string(FileAccess.get_file_as_string(p))

static func ready() -> bool:
	if not _rows.is_empty(): return true
	var idx: Variant = _json(DIR + "index.json")
	if not (idx is Dictionary): return false
	_rows = idx.rows
	for i in _rows.size(): _by_id[String(_rows[i][I_ID])] = i
	for c in _json(DIR + "countries.json"): _countries[String(c.id)] = c
	for c in _json(DIR + "competitions.json"): _comps[String(c.id)] = c
	var m: Variant = _json(DIR + "meta.json")
	_meta = m if m is Dictionary else {}
	return true

static var _cc_rows: Array = []

## Participações clube x competição x temporada (club_competitions.json), carregadas na 1ª consulta.
static func club_competitions() -> Array:
	if _cc_rows.is_empty():
		var v: Variant = _json(DIR + "club_competitions.json")
		_cc_rows = v if v is Array else []
	return _cc_rows

static func meta() -> Dictionary:
	ready()
	return _meta

static func count() -> int:
	ready()
	return _rows.size()

static func has(id: String) -> bool:
	ready()
	return _by_id.has(id)

## Linha do índice (id, nome, curto, país, liga, divisão, situação, tipo, força simulada).
static func row(id: String) -> Array:
	ready()
	return _rows[_by_id[id]] if _by_id.has(id) else []

static func short_name(id: String) -> String:
	var r := row(id)
	return String(r[I_SHORT]) if not r.is_empty() else ""

static func strength(id: String) -> int:
	var r := row(id)
	return int(r[I_STR]) if not r.is_empty() else 0

static func countries() -> Array:
	ready()
	var out: Array = _countries.values()
	out.sort_custom(func(a, b): return String(a.name) < String(b.name))
	return out

static func country(cc: String) -> Dictionary:
	ready()
	return _countries.get(cc, {})

static func country_name(cc: String) -> String:
	return String(country(cc).get("name", cc))

static func competition(id: String) -> Dictionary:
	ready()
	return _comps.get(id, {})

static func competitions(cc: String = "") -> Array:
	ready()
	return _comps.values().filter(func(c): return cc == "" or String(c.get("country", "")) == cc)

## Arquivo do país (cache LRU).
static func _country_file(cc: String) -> Dictionary:
	if _cache.has(cc):
		_cache_order.erase(cc)
		_cache_order.append(cc)
		return _cache[cc]
	var d: Variant = _json(DIR + "clubs/%s.json" % cc)
	if not (d is Dictionary): return {}
	var by := {}
	for c in d.clubs: by[String(c.id)] = c
	d["by"] = by
	_cache[cc] = d
	_cache_order.append(cc)
	while _cache_order.size() > CACHE_MAX:
		_cache.erase(_cache_order.pop_front())
	return d

static func cached_countries() -> int: return _cache.size()

## Ficha completa: dados reais (null = desconhecido) + apelidos + simulados + visual.
static func club(id: String) -> Dictionary:
	if not has(id): return {}
	var d := _country_file(id.split("-")[0])
	if d.is_empty() or not d.by.has(id): return {}
	var c: Dictionary = d.by[id].duplicate()
	c["aliases"] = d.aliases.get(id, [])
	c["sim"] = d.sim.get(id, {})
	c["assets"] = d.assets.get(id, {})
	return c

static func assets(id: String) -> Dictionary:
	if not has(id): return {}
	var d := _country_file(id.split("-")[0])
	return d.get("assets", {}).get(id, {}) if not d.is_empty() else {}

static func _norm(t: String) -> String:
	var s := t.to_lower().strip_edges()
	for p in [["á", "a"], ["à", "a"], ["â", "a"], ["ã", "a"], ["ä", "a"], ["é", "e"], ["ê", "e"], ["è", "e"], ["ë", "e"], ["í", "i"], ["ï", "i"],
			["ó", "o"], ["ô", "o"], ["õ", "o"], ["ö", "o"], ["ú", "u"], ["ü", "u"], ["ç", "c"], ["ñ", "n"], ["ß", "ss"], ["ø", "o"], ["å", "a"]]:
		s = s.replace(p[0], p[1])
	return s

## Busca paginada. f: {q, country, league, division (0 = qualquer), status ("a" ativos | "h" históricos | ""),
## kind ("p" principais | "")}. Devolve {rows, total, page, pages}.
static func search(f: Dictionary, page: int = 0, per: int = 20) -> Dictionary:
	ready()
	var q := _norm(String(f.get("q", "")))
	var cc := String(f.get("country", ""))
	var lg := String(f.get("league", ""))
	var dv := int(f.get("division", 0))
	var st := String(f.get("status", "a"))
	var kd := String(f.get("kind", "p"))
	var hits := []
	for r in _rows:
		if cc != "" and r[I_CC] != cc: continue
		if lg != "" and String(r[I_LEAGUE] if r[I_LEAGUE] != null else "") != lg: continue
		if dv > 0 and int(r[I_DIV] if r[I_DIV] != null else 0) != dv: continue
		if st != "" and r[I_STATUS] != st: continue
		if kd != "" and r[I_KIND] != kd: continue
		if q != "" and not q in String(r[I_SEARCH]): continue
		hits.append(r)
	# sem busca por nome: os clubes mais fortes (e com liga conhecida) primeiro
	if q == "":
		hits.sort_custom(func(a, b): return int(a[I_STR]) > int(b[I_STR]) if int(a[I_STR]) != int(b[I_STR]) else String(a[I_NAME]) < String(b[I_NAME]))
	var pages := maxi(1, ceili(hits.size() / float(per)))
	page = clampi(page, 0, pages - 1)
	return {"rows": hits.slice(page * per, page * per + per), "total": hits.size(), "page": page, "pages": pages}

## Clubes da mesma competição (temporada mais recente conhecida), para montar a liga.
static func league_members(league: String) -> Array:
	ready()
	return _rows.filter(func(r): return r[I_LEAGUE] != null and String(r[I_LEAGUE]) == league and r[I_STATUS] == "a" and r[I_KIND] == "p")

## Candidatos a fazer proposta: ativos, principais, força perto do nível do jogador.
static func offer_pool(lo: int, hi: int, exclude: Array = []) -> Array:
	ready()
	return _rows.filter(func(r): return r[I_STATUS] == "a" and r[I_KIND] == "p" and int(r[I_STR]) >= lo and int(r[I_STR]) <= hi and not String(r[I_ID]) in exclude)

## Monta uma liga de 8 com o clube real: mesma competição; sem liga conhecida, mesmo país e força parecida.
static func league_for(id: String) -> Dictionary:
	var me := row(id)
	if me.is_empty(): return {}
	var pool: Array = []
	var lname := ""
	if me[I_LEAGUE] != null:
		pool = league_members(String(me[I_LEAGUE]))
		lname = String(competition(String(me[I_LEAGUE])).get("name", ""))
	if pool.size() < 8:
		var st := int(me[I_STR])
		pool = _rows.filter(func(r): return r[I_CC] == me[I_CC] and r[I_STATUS] == "a" and r[I_KIND] == "p")
		pool.sort_custom(func(a, b): return absi(int(a[I_STR]) - st) < absi(int(b[I_STR]) - st))
		lname = "Liga de " + country_name(String(me[I_CC]))
	pool = pool.filter(func(r): return r[I_ID] != id)
	var st0 := int(me[I_STR])
	pool.sort_custom(func(a, b): return absi(int(a[I_STR]) - st0) < absi(int(b[I_STR]) - st0))
	var picked: Array = [me] + pool.slice(0, 7)
	var t := []
	var w := {}
	var used := {}
	for r in picked:
		var nm := String(r[I_SHORT])
		if used.has(nm): nm = String(r[I_NAME])   # dois clubes com o mesmo nome curto: usa o nome completo
		used[nm] = true
		t.append({"n": nm, "s": int(r[I_STR])})
		w[nm] = String(r[I_ID])
	return {"teams": t, "w": w, "name": lname}

## ID do clube real por nome dentro da carreira (liga atual, clube atual, propostas). Sem chute por nome solto.
static func id_for_team(n: String) -> String:
	if not GameManager.has_career(): return ""
	var s: Dictionary = GameManager.s
	if s.has("lg") and s.lg.has("w") and s.lg.w.has(n): return String(s.lg.w[n])
	if n == String(s.get("club", "")) and s.has("club_wid"): return String(s.club_wid)
	if s.has("cont") and String(s.cont.get("opp", "")) == n and s.cont.has("wid"): return String(s.cont.wid)
	for of in s.get("offers", []):
		if String(of.get("club", "")) == n and of.has("wid"): return String(of.wid)
	return ""
