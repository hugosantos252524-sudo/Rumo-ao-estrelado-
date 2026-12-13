class_name Studio
extends RefCounted
## CENTRAL OFICIAL HUGO GAME STUDIO — notícias, atualizações, correções, eventos e comunicados.
## Os dados vêm de data/studio/news.json (offline, sem fingir servidor). A estrutura já serve para
## receber notícias remotas no futuro: basta acrescentar itens com o mesmo formato.
## Lido/não lido fica nas configurações (vale para todas as carreiras).

## Link oficial da comunidade (um lugar só para trocar quando precisar).
const COMMUNITY_URL := "https://chat.whatsapp.com/DqrHovGa6cz9z5U8KMB6uw"

const TYPES := {
	"update": ["ATUALIZAÇÃO", "ic_reforma", Color("#3d8bff")],
	"news": ["NOTÍCIA", "ic_noticia", Color("#e8e8e8")],
	"content": ["NOVO CONTEÚDO", "ic_partida", Color("#2ecc71")],
	"fix": ["CORREÇÃO", "ic_manutencao", Color("#ff8a3d")],
	"event": ["EVENTO", "ic_campeonato", Color("#f5c542")],
	"announcement": ["COMUNICADO", "ic_comunicado", Color("#ff4d5e")],
}

static func items() -> Array:
	var src: Array = Data.studio.get("news", []) as Array
	# v24.2: desempate pela posição no arquivo (a mais nova vem primeiro). Antes, notícias do mesmo dia
	# podiam sair em qualquer ordem, porque a ordenação não é estável.
	var idx := []
	for i in src.size(): idx.append(i)
	idx.sort_custom(func(a, b):
		var da := String(src[a].get("date", ""))
		var db := String(src[b].get("date", ""))
		return da > db if da != db else a < b)
	var arr: Array = []
	for i in idx: arr.append(src[i])
	return arr

static func is_read(id: String) -> bool:
	return (SaveManager.settings.get("news_read", {}) as Dictionary).has(id)

static func unread() -> int:
	var n := 0
	for it in items():
		if not is_read(String(it.id)): n += 1
	return n

static func mark_read(id: String) -> void:
	var r: Dictionary = SaveManager.settings.get("news_read", {})
	r[id] = true
	SaveManager.settings.news_read = r
	SaveManager.save_settings()

static func mark_all() -> void:
	for it in items(): mark_read(String(it.id))

## Abre a comunidade no WhatsApp (ou no navegador). Devolve false se o sistema não conseguiu abrir.
static func open_community() -> bool:
	return OS.shell_open(COMMUNITY_URL) == OK

static func when(it: Dictionary) -> String:
	var d := String(it.get("date", ""))
	if d.length() < 10: return ""
	return "%s/%s/%s" % [d.substr(8, 2), d.substr(5, 2), d.substr(0, 4)]
