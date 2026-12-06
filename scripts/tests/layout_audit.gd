extends Node
## Auditoria de layout: nenhuma tela pode passar da largura (720 px) em nenhum tamanho de texto.
##   godot --headless --path . res://scenes/tests/layout_audit.tscn

const SCREENS := ["home", "player", "training", "match", "club", "more", "calendar", "settings", "transfers", "finances",
	"life", "relationships", "news", "achievements", "hof", "social", "medical", "hugo", "studio",
	"life:familia", "life:imoveis", "life:garagem", "life:invest", "life:financas", "inventory", "shop", "world", "missions"]
var fails := 0

## Dentro de um pai que recorta DE PROPÓSITO (clip_contents) e cabe na tela: o excesso não aparece.
## Só valem recortes dentro da própria tela: o contêiner de telas (host) e a rolagem vertical
## recortam tudo, e texto cortado na lateral é defeito — não pode passar como "recortado".
var stop_at: Node = null
func _clipped(c: Control, vw: float) -> bool:
	var p := c.get_parent()
	while p and p is Control and p != stop_at:
		var pc := p as Control
		var vscroll := pc is ScrollContainer and (pc as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED
		if pc.clip_contents and not vscroll and pc.get_global_rect().end.x <= vw + 2.0: return true
		p = p.get_parent()
	return false

func _ready() -> void:
	SaveManager.settings.hugo_tips = false
	SaveManager.delete_slot(2)
	GameManager.new_career({"hero": "M04", "slot": 2, "seed": 12})
	for _k in 12: GameManager.auto_day()
	# vida completa para medir as abas cheias (namoro, filhos, casa, carros, investimentos)
	var s: Dictionary = GameManager.s
	s.age = 24
	s.stage = "pro"
	s.sal = 3000
	s.money = 900000.0
	s.love.cur = "renata"
	s.love.stage = "casado"
	LoveSys.contact(s, "renata").lvl = 92.0
	LoveSys._sync(s)
	s.love.msg = {"tid": "noite_casal", "d": "hoje"}
	s.vida.kids.append({"n": "Benício", "sex": "m", "born": int(s.seas) - 9, "pers": "Agitado", "int": "Videogame", "rel": 80.0, "edu": 30.0, "school": 2})
	VidaSys.buy_home(s, "casa_4")
	VidaSys.buy_car(s, "carro_super")
	VidaSys.invest(s, "negocios", 50000)
	for _w in 3: VidaSys.weekly(s)
	# copas vivas: selos com a fase (texto longo) no CLUBE
	s.cup = {"alive": true, "st": 0, "opp": "", "s": 60}   # "Quartas de final": o nome de fase mais longo
	ContinentalSys.qualify(s, 1)
	ContinentalSys.draw(s)
	# legado com despedida e camisa aposentada (selo longo)
	s.legacy = {"score": 1975, "tier": "ÍDOLO ETERNO", "age": 36, "seas": 20, "farewell": {"scored": true, "sc": [4, 2], "shirt": true, "num": 10, "club": "Atlético Continental"}}
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.8).timeout
	var vw := get_viewport().get_visible_rect().size.x
	# também a tela de legado e cada notícia aberta da Central Oficial (títulos vêm dos dados)
	var list: Array = SCREENS.duplicate()
	list.append("legacy")
	for it in Studio.items(): list.append("studio@" + String(it.id))
	for k in [0.9, 1.0, 1.3]:
		SaveManager.settings.ui_scale = k
		main.apply_ui_scale()
		var bad := []
		for sc0 in list:
			var sc: String = String(sc0).get_slice(":", 0).get_slice("@", 0)
			main.set_meta("studio_open", String(sc0).get_slice("@", 1) if "@" in String(sc0) else "")
			if ":" in String(sc0): main.set_meta("life_tab", String(sc0).get_slice(":", 1))
			elif sc == "life": main.set_meta("life_tab", "rel")
			main.go(sc)
			await get_tree().create_timer(0.32).timeout
			stop_at = main.current
			var worst := 0.0
			for c in main.current.find_children("*", "Control", true, false):
				if c.is_visible_in_tree() and not _clipped(c, vw): worst = maxf(worst, c.get_global_rect().end.x - vw)
			# texto espremido em coluna: rótulo que quebra linha com largura de poucas letras
			for lb in main.current.find_children("*", "Label", true, false):
				var L := lb as Label
				if L.is_visible_in_tree() and L.autowrap_mode != TextServer.AUTOWRAP_OFF and L.text.strip_edges().length() >= 8 and L.size.x < 48.0 and L.size.x > 0.0:
					bad.append("%s(texto em coluna: '%s' com %d px)" % [String(sc0), L.text.left(24), int(L.size.x)])
					break
			if worst > 2.0:
				# o culpado: o controle mais "fundo" que passa da borda
				var culprit := ""
				var depth := -1
				for c in main.current.find_children("*", "Control", true, false):
					if c.is_visible_in_tree() and not _clipped(c, vw) and c.get_global_rect().end.x - vw > 2.0:
						var d := str(c.get_path()).count("/")
						if d > depth:
							depth = d
							culprit = "%s '%s' min=%s" % [c.get_class(), String(c.get("text")).left(30) if c.get("text") != null else "", str(c.get_combined_minimum_size())]
				bad.append("%s(+%d: %s)" % [String(sc0), int(worst), culprit])
		var top_over := 0.0
		for c in main.top.find_children("*", "Control", true, false):
			if c.is_visible_in_tree(): top_over = maxf(top_over, c.get_global_rect().end.x - vw)
		var ok := bad.is_empty() and top_over <= 2.0
		if not ok: fails += 1
		print(("  OK   " if ok else "  FAIL ") + "texto %d%%: nenhuma tela passa da largura  %s %s" % [int(k * 100), str(bad), ("barra superior +%d" % int(top_over)) if top_over > 2 else ""])
	SaveManager.settings.ui_scale = 1.0
	SaveManager.delete_slot(2)
	print("\nLAYOUT: %d falha(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
