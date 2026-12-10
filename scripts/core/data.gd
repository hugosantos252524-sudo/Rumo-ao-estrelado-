extends Node
## Dados estáticos do jogo (separados do código). Tudo vem de res://data/*.json.

var attributes: Dictionary
var heroes: Dictionary
var cast: Dictionary
var achievements: Array
var economy: Dictionary
var rivals: Array
var teams: Dictionary
var competitions: Dictionary
var match_events: Dictionary
var events: Dictionary
var hugo: Array
var coach: Dictionary
var girls: Array = []     # 12 personagens do namoro (data/life/girls.json)
var life: Dictionary = {} # catálogos da vida: encontros, presentes, imóveis, veículos, investimentos...
var talks: Array = []     # conversas com escolhas
var studio: Dictionary = {} # Central Oficial (data/studio/news.json)
var missions: Array = []  # missões (data/missions/missions.json, v20.2)

func _ready() -> void:
	reload()

func reload() -> void:
	attributes = _load("players/attributes.json")
	heroes = _load("players/heroes.json")
	cast = _load("players/cast.json")
	achievements = _load("players/achievements.json")
	economy = _load("players/economy.json")
	rivals = _load("players/rivals.json")
	teams = _load("teams/teams.json")
	competitions = _load("competitions/competitions.json")
	match_events = _load("matches/match_events.json")
	events = _load("events/events.json")
	# v20.3: conversas com memória (técnico, empresário, imprensa, família, elenco) no mesmo fluxo de eventos
	(events.random as Array).append_array(_load("dialogues/conversations.json").get("conversations", []))
	hugo = _load("dialogues/hugo.json")
	coach = _load("dialogues/coach.json")
	girls = _load("life/girls.json").get("girls", [])
	life = _load("life/life.json")
	talks = _load("life/talks.json").get("talks", [])
	studio = _load("studio/news.json")
	missions = _load("missions/missions.json").get("missions", [])

func _load(rel: String) -> Variant:
	var path := "res://data/" + rel
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Data: não abriu " + path)
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v == null:
		push_error("Data: JSON inválido " + path)
		return {}
	return norm(v)

## JSON devolve todo número como float: inteiros voltam a ser int (ex.: semanas da Copa).
static func norm(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in v: d[k] = norm(v[k])
		return d
	if v is Array:
		var a := []
		for x in v: a.append(norm(x))
		return a
	# só inteiros de verdade viram int (tolerância ABSOLUTA: a relativa arredondava valores grandes,
	# ex.: 807884,6 virava 807885 ao salvar/carregar)
	if v is float and absf(v - round(v)) < 1e-6 and absf(v) < 1e15:
		return int(round(v))
	return v

# ---------- atalhos ----------
func attr_keys() -> Array: return attributes.keys
func attr_name(k: String) -> String: return attributes.names.get(k, k)
func attr_short(k: String) -> String: return attributes.short.get(k, k.to_upper())
func positions() -> Array: return attributes.positions
func weights(pos: String) -> Array: return attributes.weights.get(pos, attributes.weights.Meia)

func hero(id: String) -> Dictionary:
	for h in heroes.heroes:
		if h.id == id:
			return h
	return heroes.heroes[0]

func hero_list() -> Array: return heroes.heroes

func league_team(n: String) -> Dictionary:
	for t in teams.league:
		if t.n == n:
			return t
	return {}

## Cores do uniforme [principal, secundária] de qualquer time (liga, exterior, seleções).
## Times sem cores cadastradas recebem uma paleta fixa derivada do nome (sempre a mesma).
const KIT_PALETTE := [["#1565c0", "#ffffff"], ["#c62828", "#ffffff"], ["#2e7d32", "#ffffff"], ["#6a1b9a", "#ffd54f"],
	["#ef6c00", "#111111"], ["#00838f", "#ffffff"], ["#ad1457", "#ffffff"], ["#37474f", "#ffca28"],
	["#f9a825", "#1a237e"], ["#4e342e", "#ffcc80"], ["#283593", "#ef5350"], ["#00695c", "#ffeb3b"]]

func team_colors(n: String) -> Array:
	var t := league_team(n)
	if t.has("cores"): return [Color(t.cores[0]), Color(t.cores[1])]
	var pcols: Dictionary = teams.get("pool_colors", {})
	if pcols.has(n): return [Color(pcols[n][0]), Color(pcols[n][1])]
	for f in teams.foreign:
		if f.n == n and f.has("cores"): return [Color(f.cores[0]), Color(f.cores[1])]
	var wid := WorldDB.id_for_team(n)
	if wid != "":
		var k: Dictionary = WorldDB.assets(wid).get("kits", {}).get("home", {})
		if not k.is_empty(): return [Color(String(k.c1)), Color(String(k.c2))]
	var nc: Dictionary = teams.get("national_colors", {})
	var key := n
	if n == "Seleção" and GameManager.has_career(): key = String(GameManager.s.get("nat", "Brasil"))
	if nc.has(key): return [Color(nc[key][0]), Color(nc[key][1])]
	if n == "Atlético Continental" and teams.has("filler_colors"):
		return [Color(teams.filler_colors[0]), Color(teams.filler_colors[1])]
	var pal: Array = KIT_PALETTE[absi(n.hash()) % KIT_PALETTE.size()]
	return [Color(pal[0]), Color(pal[1])]

func girl(id: String) -> Dictionary:
	for g in girls:
		if g.id == id: return g
	return {}

func life_item(list: String, id: String) -> Dictionary:
	for it in life.get(list, []):
		if String(it.id) == id: return it
	return {}

func hugo_tutorial(id: String) -> Dictionary:
	for t in hugo:
		if t.id == id:
			return t
	return {}

func stage(id: String) -> Dictionary:
	for s in competitions.stages:
		if s.id == id:
			return s
	return competitions.stages[-1]
