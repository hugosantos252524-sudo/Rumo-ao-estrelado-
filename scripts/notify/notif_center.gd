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

## v21.8: avisos iguais em sequência (mesma categoria e mesmo título, como o salário de cada semana)
## viram uma linha só: [{it (o mais novo), ids, n}]. Os itens guardados não mudam.
static func grouped(list: Array) -> Array:
	var out: Array = []
	for x in list:
		if not out.is_empty():
			var last: Dictionary = out[out.size() - 1]
			var f: Dictionary = last.it
			if String(f.cat) == String(x.cat) and String(f.title) == String(x.title) and _day(int(f.ts)) == _day(int(x.ts)):
				(last.ids as Array).append(int(x.id))
				last.n = int(last.n) + 1
				if not bool(x.read): last.unread = true
				continue
		out.append({"it": x, "ids": [int(x.id)], "n": 1, "unread": not bool(x.read)})
	return out

static func mark_ids(s: Dictionary, ids: Array) -> void:
	for x in _box(s)["items"]:
		if int(x.id) in ids: x.read = true

static func _tz() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

static func _day(ts: int) -> int:
	return int(floor(float(ts + _tz()) / 86400.0))

## Rótulo do dia (hora real): HOJE, ONTEM ou a data.
static func day_label(ts: int, now: int) -> String:
	var dd := _day(now) - _day(ts)
	if dd <= 0: return "HOJE"
	if dd == 1: return "ONTEM"
	var d := Time.get_datetime_dict_from_unix_time(ts + _tz())
	return "%02d/%02d/%d" % [d.day, d.month, d.year]

## Quanto tempo faz (hora real): agora, há 5 min, há 2 h, ou a hora do dia.
static func rel_time(ts: int, now: int) -> String:
	var dt := maxi(0, now - ts)
	if dt < 60: return "agora"
	if dt < 3600: return "há %d min" % (dt / 60)
	if dt < 6 * 3600: return "há %d h" % (dt / 3600)
	var d := Time.get_datetime_dict_from_unix_time(ts + _tz())
	return "%02d:%02d" % [d.hour, d.minute]

static func icon(cat: String) -> Texture2D:
	var ic := String(CATS.get(cat, {}).get("icon", "carreira"))
	var p := "res://assets/art/cat/%s_icon.webp" % ic   # ícones das categorias (arte da v19.0)
	return Assets.tex(p) if ResourceLoader.exists(p) else Assets.lib_icon("selo_estrela")
