class_name NotifAnalytics
extends RefCounted
## Métricas agregadas e LOCAIS (v19.0): quantas notificações foram criadas, agendadas e abertas,
## por categoria. Nada sai do aparelho (não há servidor). Servem só para avaliar quais avisos
## são úteis; nunca para mandar mais avisos.

static func _st() -> Dictionary:
	var st: Dictionary = SaveManager.settings
	if not st.has("notif_stats") or not (st.notif_stats is Dictionary): st.notif_stats = {}
	return st.notif_stats

static func count(kind: String, cat: String = "") -> void:
	var d := _st()
	d[kind] = int(d.get(kind, 0)) + 1
	if cat != "":
		var k := "%s:%s" % [kind, cat]
		d[k] = int(d.get(k, 0)) + 1

static func get_count(kind: String, cat: String = "") -> int:
	return int(_st().get(kind if cat == "" else "%s:%s" % [kind, cat], 0))
