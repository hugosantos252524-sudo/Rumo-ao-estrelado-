class_name NotifCenter
extends RefCounted
## Central de Notificações (v19.0): histórico DENTRO do jogo de acontecimentos reais da carreira
## (notícias, nível, salário, vida pessoal, novidades do estúdio). Cada item: ícone por categoria,
## título, texto, data do jogo e hora real, lido/não lido e destino (deep link).
## Guardado em s.ntf (por carreira). Limpar o histórico NÃO toca em nenhum outro dado da carreira.
## Deduplicação por chave: o mesmo acontecimento nunca entra duas vezes.

const MAX_ITEMS := 150
## Categorias: nome, ícone (assets/notify/*.webp) e aba da central.
const CATS := {
	"partidas": {"n": "Partidas", "icon": "calendario", "tab": "partidas"},
	"treino": {"n": "Treinos", "icon": "treino", "tab": "treinos"},
	"carreira": {"n": "Carreira", "icon": "carreira", "tab": "carreira"},
	"evolucao": {"n": "Evolução", "icon": "treino", "tab": "carreira"},
	"conquista": {"n": "Conquistas", "icon": "titulos", "tab": "carreira"},
	"relacionamentos": {"n": "Vida pessoal", "icon": "relacionamentos", "tab": "vida"},
	"familia": {"n": "Família", "icon": "familia", "tab": "familia"},
	"financas": {"n": "Finanças", "icon": "investimentos", "tab": "financas"},
	"comunidade": {"n": "Comunidade", "icon": "midia", "tab": "comunidade"},
	"atualizacoes": {"n": "Atualizações", "icon": "legado", "tab": "atualizacoes"},
	"saude": {"n": "Saúde", "icon": "saude", "tab": "treinos"},
}
const TABS := [["todas", "Todas"], ["carreira", "Carreira"], ["partidas", "Partidas"], ["treinos", "Treinos"], ["vida", "Vida pessoal"],
	["familia", "Família"], ["financas", "Finanças"], ["comunidade", "Comunidade"], ["atualizacoes", "Atualizações"]]
## Notícias do jogo -> categoria da central (+ destino ao tocar).
const NEWS_MAP := {"partida": ["partidas", "match"], "derrota": ["partidas", "match"], "premio": ["conquista", "achievements"],
	"carreira": ["carreira", "player"], "contrato": ["carreira", "transfers"], "proposta": ["carreira", "transfers"],
	"mercado": ["carreira", "transfers"], "clube": ["carreira", "club"], "rival": ["carreira", "club"],
	"polemica": ["comunidade", "social"], "lesao": ["saude", "medical"]}

static func _box(s: Dictionary) -> Dictionary:
	if not s.has("ntf") or not (s.ntf is Dictionary):
		s.ntf = {"items": [], "seq": 0, "keys": []}
	return s.ntf

## Registra um acontecimento real. key: deduplicação (mesmo key = ignora).
## sensitive: vida pessoal/finanças (a versão na tela bloqueada fica discreta).
static func push(s: Dictionary, cat: String, title: String, body: String, target: String = "", key: String = "", sensitive: bool = false) -> Dictionary:
	if s.is_empty(): return {}
	var b := _box(s)
	var keys: Array = b["keys"]
	if key != "":
		if key in keys: return {}
		keys.append(key)
		if keys.size() > 300: b["keys"] = keys.slice(-300)
	b["seq"] = int(b["seq"]) + 1
	var it := {"id": int(b["seq"]), "cat": cat, "title": title, "body": body, "target": target, "read": false, "sens": sensitive,
		"ts": int(Time.get_unix_time_from_system()), "d": int(s.get("day", 0)), "seas": int(s.get("seas", 1))}
	var items: Array = b["items"]
	items.push_front(it)
	if items.size() > MAX_ITEMS: items.resize(MAX_ITEMS)
	NotifAnalytics.count("criadas", cat)
	return it

## Notícia do jogo -> notificação (é chamado por NewsSys.add: todo acontecimento real passa por lá).
static func from_news(s: Dictionary, item: Dictionary) -> void:
	var m: Array = NEWS_MAP.get(String(item.get("cat", "")), ["carreira", "news"])
	var t := String(item.get("t", ""))
	var title: String = {"partidas": "PARTIDA", "conquista": "NOVA CONQUISTA!", "carreira": "CARREIRA", "comunidade": "NA MÍDIA", "saude": "DEPARTAMENTO MÉDICO"}.get(m[0], "NOTÍCIA")
	if "proposta" in t.to_lower() or String(item.get("cat", "")) in ["proposta", "mercado"]: title = "NOVA PROPOSTA!"
	if "CAMPEÃO" in t: title = "TÍTULO!"
	push(s, m[0], title, t, m[1], "news:%d:%d:%s" % [int(item.get("seas", 1)), int(item.get("d", 0)), t.left(40)])

static func items(s: Dictionary, tab: String = "todas") -> Array:
	var all: Array = _box(s)["items"]
	if tab == "todas": return all
	return all.filter(func(x): return String(CATS.get(String(x.cat), {}).get("tab", "")) == tab)

static func unread(s: Dictionary) -> int:
	if s.is_empty() or not s.has("ntf"): return 0
	return (_box(s)["items"] as Array).filter(func(x): return not bool(x.read)).size()

static func mark_read(s: Dictionary, id: int) -> void:
	for x in _box(s)["items"]:
		if int(x.id) == id: x.read = true

static func mark_all(s: Dictionary) -> void:
	for x in _box(s)["items"]: x.read = true

## Limpa só o histórico de notificações (as chaves de deduplicação ficam: nada volta repetido).
static func clear(s: Dictionary) -> void:
	_box(s)["items"] = []

static func icon(cat: String) -> Texture2D:
	var ic := String(CATS.get(cat, {}).get("icon", "carreira"))
	var p := "res://assets/art/cat/%s_icon.webp" % ic   # ícones das categorias (arte da v19.0)
	return Assets.tex(p) if ResourceLoader.exists(p) else Assets.lib_icon("selo_estrela")
