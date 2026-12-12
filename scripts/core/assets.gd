extends Node
## Cache central de recursos visuais. Toda tela pede sprites por aqui:
## um caminho -> uma textura carregada uma única vez (sem duplicar memória).

const EXPR_ALIAS := {
	"": "neutro", "neutro": "neutro", "confiante": "confiante", "determinado": "confiante", "serio": "confiante",
	"feliz": "feliz", "sorrindo": "feliz", "comemorando": "comemorando", "gol": "comemorando",
	"surpreso": "surpreso", "pensativo": "pensativo", "preocupado": "pensativo",
	"irritado": "irritado", "bravo": "irritado", "frustrado": "irritado",
	"triste": "triste", "cansado": "cansado",
}
const NPC_ALIAS := {
	"coach": {"feliz": "feliz", "irritado": "bravo", "pensativo": "pensativo", "determinado": "determinado", "confiante": "serio"},
	"agent": {"feliz": "sorrindo", "pensativo": "pensativo", "confiante": "serio", "determinado": "serio"},
	"cap": {"feliz": "sorrindo", "determinado": "determinado", "irritado": "gritando", "confiante": "serio"},
	"press": {"feliz": "sorrindo", "surpreso": "surpresa", "pensativo": "curiosa", "confiante": "serena"},
	"pres": {"feliz": "satisfeito", "irritado": "bravo", "pensativo": "pensativo", "confiante": "serio"},
}
const HUGO_ALIAS := {"determinado": "confiante", "irritado": "serio", "triste": "pensativo", "comemorando": "animado", "cansado": "neutro"}

var _cache: Dictionary = {}
## v22.2: artes do pré-carregamento (lista fixa da tela de carregamento) ficam presas no cache
var pinning := false
var _pinned: Dictionary = {}
var hits := 0
var loads := 0

func tex(path: String) -> Texture2D:
	if pinning: _pinned[path] = true
	if _cache.has(path):
		hits += 1
		var c: Texture2D = _cache[path]
		# v22.2: usada agora = vai para o fim da fila (as mais antigas saem primeiro no trim)
		_cache.erase(path)
		_cache[path] = c
		return c
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null:
		push_warning("Assets: faltando " + path)
	loads += 1
	_cache[path] = t
	return t

func cached_count() -> int: return _cache.size()

## v22.2: o cache crescia a sessão inteira (cada tela nova somava texturas na memória de vídeo e,
## no celular, o Android acabava fechando o jogo). Acima de CACHE_SOFT, solta as texturas mais
## antigas que nenhuma tela está usando (só o cache segura). As que estão na tela continuam vivas.
const CACHE_SOFT := 90
const CACHE_KEEP := 60
func trim() -> int:
	if _cache.size() <= CACHE_SOFT: return 0
	var drop: Array = []
	for k in _cache:
		if _cache.size() - drop.size() <= CACHE_KEEP: break
		if _pinned.has(k): continue
		var t: Texture2D = _cache[k]
		# referências: a do cache + a desta variável = ninguém mais usa
		if t == null or t.get_reference_count() <= 2: drop.append(k)
		t = null
	for k in drop: _cache.erase(k)
	return drop.size()

## Rosto do protagonista com uma das 10 expressões (Determinado usa a arte Confiante).
func hero_face(hero_id: String, expr: String = "neutro") -> Texture2D:
	# v22.9: jogador criado no editor: arte desenhada a partir da aparência dele (mesma do 3D)
	if hero_id == PlayerLook.ID:
		var lk := PlayerLook.of_career()
		if not lk.is_empty(): return AvatarArt.face(lk, expr, AvatarArt.career_kit(lk))
	var h := Data.hero(hero_id)
	var e: String = EXPR_ALIAS.get(expr, "neutro")
	return tex("%s/%s.webp" % [h.sprite_dir, e])

func hero_body(hero_id: String) -> Texture2D:
	if hero_id == PlayerLook.ID:
		var lk := PlayerLook.of_career()
		if not lk.is_empty(): return AvatarArt.body(lk, AvatarArt.career_kit(lk))
	return tex("%s/corpo.webp" % Data.hero(hero_id).sprite_dir)

func hero_portrait(hero_id: String) -> Texture2D:
	if hero_id == PlayerLook.ID:
		var lk := PlayerLook.of_career()
		if not lk.is_empty(): return AvatarArt.portrait(lk, AvatarArt.career_kit(lk))
	return tex("%s/retrato.webp" % Data.hero(hero_id).sprite_dir)

## v22.9: rosto do espaço de save no menu (a carreira do espaço pode não ser a carregada agora).
func slot_face(meta: Dictionary) -> Texture2D:
	if String(meta.get("hero", "")) == PlayerLook.ID and meta.get("look") is Dictionary:
		return AvatarArt.face(PlayerLook.sanitize(meta.look), "confiante")
	return hero_face(String(meta.get("hero", "M01")) if String(meta.get("hero", "")) != PlayerLook.ID else "M01", "confiante")

func hugo(expr: String = "feliz") -> Texture2D:
	var e: String = HUGO_ALIAS.get(expr, expr)
	var p := "res://assets/hugo/%s.webp" % e
	return tex(p) if ResourceLoader.exists(p) else tex("res://assets/hugo/feliz.webp")

func npc(id: String, expr: String = "neutro") -> Texture2D:
	var e: String = NPC_ALIAS.get(id, {}).get(expr, expr)
	var p := "res://assets/npc/%s/%s.webp" % [id, e]
	if not ResourceLoader.exists(p):
		p = "res://assets/npc/%s/neutro.webp" % id
	return tex(p)

func crest(team_name: String) -> Texture2D:
	var t := Data.league_team(team_name)
	if t.has("crest"):
		return tex(t.crest)
	for f in Data.teams.foreign:
		if f.n == team_name and f.has("crest"): return tex(f.crest)
	var wid := WorldDB.id_for_team(team_name)
	if wid != "": return CrestArt.texture(wid, 96)
	var nc: Dictionary = Data.teams.get("national_crests", {})
	if nc.has(team_name): return tex(nc[team_name])
	if team_name == "Seleção" and GameManager.has_career() and nc.has(String(GameManager.s.get("nat", "Brasil"))):
		return tex(nc[String(GameManager.s.nat)])
	if team_name == "Atlético Continental" and Data.teams.has("filler_crest"): return tex(Data.teams.filler_crest)
	return tex("res://assets/lib/escudos/CR_BOLA.webp")

## Arte do troféu/prêmio pelo nome do título ou id do prêmio.
func trophy(name_or_id: String) -> Texture2D:
	var n := name_or_id.to_lower()
	var id := "liga"
	if "copa do mundo" in n: id = "copa_do_mundo"
	elif "continental" in n: id = "copa_continental"
	elif "copa" in n: id = "copa_nacional"
	elif "artilheiro" in n: id = "artilheiro"
	elif "craque" in n: id = "craque"
	elif "revela" in n: id = "revelacao"
	elif "assist" in n or "garcom" in n: id = "garcom"
	return tex("res://assets/trophies/%s.png" % id)

## Personagens do namoro: expressões (normal, feliz, apaixonada, ciumenta, triste, brava),
## busto grande e retrato de card. Expressão que a personagem não tem cai numa parecida.
const GIRL_ALIAS := {"ciumenta": "brava", "triste": "normal", "irritado": "brava", "comemorando": "feliz", "pensativo": "normal", "neutro": "normal"}
func girl(id: String, expr: String = "normal") -> Texture2D:
	var p := "res://assets/girls/%s/%s.webp" % [id, expr]
	if not ResourceLoader.exists(p):
		p = "res://assets/girls/%s/%s.webp" % [id, GIRL_ALIAS.get(expr, "normal")]
	if not ResourceLoader.exists(p): p = "res://assets/girls/vitoria/normal.webp"
	return tex(p)
func girl_bust(id: String) -> Texture2D: return girl(id, "busto")
func girl_card(id: String) -> Texture2D: return girl(id, "card")
## Ícones da vida (etapas, filhos, imóveis, veículos, investimentos, estilo, gerais "ic_*").
func life_icon(name: String) -> Texture2D: return tex("res://assets/life/%s.webp" % name)
## Faixas de efeito da partida (GOL!, ASSISTÊNCIA!, DESARME!, INTERVALO!...).
func faixa(name: String) -> Texture2D: return tex("res://assets/fx/faixas/%s.webp" % name)

## Ícone branco do tipo de compromisso (calendário).
func cal_icon(t: String) -> Texture2D: return tex("res://assets/icons/cal/%s.png" % String(t).to_lower())

func bg(name: String) -> Texture2D: return tex("res://assets/backgrounds/%s.webp" % name)
func icon(name: String) -> Texture2D: return tex("res://assets/icons/%s.webp" % name)
func lib_icon(name: String) -> Texture2D: return tex("res://assets/lib/icones/%s.webp" % name)
func fx(name: String) -> Texture2D: return tex("res://assets/fx/%s.webp" % name)
func news_img(name: String) -> Texture2D: return tex("res://assets/news/%s.webp" % name)
func cast_img(id: String) -> Texture2D: return tex("res://assets/cast/%s.webp" % id)
func rival_img(i: int) -> Texture2D: return tex("res://assets/rivals/rival_%02d.webp" % i)
