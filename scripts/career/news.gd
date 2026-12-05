class_name NewsSys
extends RefCounted
## Notícias: cada notícia é um evento datado com categoria (define imagem e etiqueta).

const CAT_IMG := {
	"carreira": "thumb_jogador", "partida": "thumb_gol", "derrota": "thumb_derrota", "lesao": "thumb_lesao",
	"mercado": "thumb_mercado", "proposta": "thumb_proposta", "premio": "thumb_premio", "rival": "thumb_polemica",
	"polemica": "thumb_polemica", "contrato": "thumb_renovacao", "assist": "thumb_assist", "clube": "thumb_jogador",
}
const CAT_TAG := {
	"mercado": "tag_mercado", "proposta": "tag_transferencias", "lesao": "tag_lesao", "polemica": "tag_polemica",
	"rival": "tag_polemica", "premio": "tag_destaque", "partida": "tag_destaque", "carreira": "tag_futuro",
}
const MAX := 120

static func add(s: Dictionary, t: String, cat: String = "clube") -> void:
	var item := {"d": int(s.get("day", 0)), "seas": int(s.get("seas", 1)), "t": t.replace("{C}", String(s.get("club", ""))), "cat": cat, "new": true}
	var arr: Array = s.get("news", [])
	arr.push_front(item)
	if arr.size() > MAX:
		arr.resize(MAX)
	s.news = arr
	NotifCenter.from_news(s, item)   # v19.0: toda notícia real também vai para a Central de Notificações
	GameManager.notify_news(item)

static func unread(s: Dictionary) -> int:
	var n := 0
	for x in s.get("news", []):
		if x.get("new", false): n += 1
	return n

static func mark_read(s: Dictionary) -> void:
	for x in s.get("news", []):
		x.new = false

## Visual da notícia (miniatura, etiqueta e ícone de papel), pela categoria e pelo texto.
static func visual(item: Dictionary) -> Dictionary:
	var t := String(item.get("t", "")).to_lower()
	var cat: String = item.get("cat", "clube")
	var th := "vitoria"
	var tag := "destaque"
	var pap := "jogador"
	if "hat-trick" in t or "primeiro gol" in t or ("gol" in t and cat == "partida"): th = "gol"; pap = "bola"
	elif "assist" in t: th = "assist"; pap = "bola"
	elif "brilha" in t or "melhor em campo" in t: th = "fala"; pap = "estrela"
	elif "convoca" in t or "seleção" in t: th = "convocado"; tag = "convocacao"; pap = "estrela"
	elif cat == "lesao" or "lesion" in t or "lesão" in t: th = "lesao"; tag = "lesao"; pap = "lesao"
	elif cat == "derrota" or "criticado" in t or "cai na" in t or "eliminado" in t: th = "derrota"; tag = "polemica"; pap = "alerta"
	elif cat == "premio" or "campeão" in t or "conquista" in t: th = "premio"; tag = "destaque"; pap = "trofeu"
	elif cat == "contrato" or "renova" in t: th = "renovacao"; tag = "futuro"; pap = "acordo"
	elif cat == "proposta": th = "proposta"; tag = "transferencias"; pap = "mercado"
	elif cat == "mercado" or "oficial:" in t or "patrocínio" in t:
		th = "europa" if ("europa" in t or "internacional" in t) else "mercado"
		tag = "mercado"; pap = "acordo"
	elif cat == "polemica" or cat == "rival" or "expulso" in t: th = "polemica"; tag = "polemica"; pap = "alerta"
	elif "técnico" in t or "elogia" in t or "cobra" in t or "andrade" in t: th = "treinador"; tag = "destaque"; pap = "jogador"
	elif cat == "carreira": th = "fala"; tag = "futuro"; pap = "estrela"
	elif "lidera" in t or "vence" in t or "avança" in t: th = "vitoria"; pap = "trofeu"
	return {"thumb": "res://assets/news2/thumb_%s.webp" % th, "tag": "res://assets/news2/tag_%s.webp" % tag, "paper": "res://assets/news2/papel_%s.webp" % pap}

## Notícias de rotina (conquista, nível) não viram manchete se houver algo mais relevante.
static func is_routine(item: Dictionary) -> bool:
	var t := String(item.get("t", ""))
	return t.begins_with("Conquista desbloqueada") or "sobe para o nível" in t or t.begins_with("Meta da semana")

static func headline(s: Dictionary) -> int:
	var arr: Array = s.get("news", [])
	for i in mini(arr.size(), 15):
		if not is_routine(arr[i]): return i
	return 0
