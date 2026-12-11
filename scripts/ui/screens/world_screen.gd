extends Screen
## CLUBES DO MUNDO (v19.1): consulta ao Banco Mundial de Clubes (dados reais, fonte e data de
## verificação em cada ficha). Busca por nome, filtro por país e divisão, paginação de 20 em 20.
## Escudos e uniformes são GENÉRICOS do jogo (gerados pelo ID); atributos de jogo são simulados.

const PER := 20
var q := ""
var cc := ""
var div := 0
var hist := false
var page := 0
var detail := ""
var _gen := 0

func build() -> void:
	if detail != "":
		_detail()
		return
	back_button("more")
	var m := WorldDB.meta()
	header("Clubes do Mundo", "%d clubes reais em atividade · %d países" % [int(m.get("active_main_clubs", WorldDB.count())), WorldDB.countries().size()], UI.BLUE)
	# busca
	var hb := UI.hbox(10)
	var le := LineEdit.new()
	le.placeholder_text = "Buscar clube ou cidade"
	le.text = q
	le.custom_minimum_size = Vector2(0, 76)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.add_theme_font_size_override("font_size", UI.FS)
	le.text_submitted.connect(func(t): q = t; page = 0; refresh())
	hb.add_child(le)
	var go := UI.button("BUSCAR", func(): q = le.text; page = 0; refresh(), "primary", 76)
	go.custom_minimum_size.x = 170
	hb.add_child(go)
	box.add_child(hb)
	# país
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(0, 76)
	ob.add_theme_font_size_override("font_size", UI.FS - 2)
	ob.add_item("Todos os países (%d)" % WorldDB.countries().size())
	ob.set_item_metadata(0, "")
	var sel := 0
	for c in WorldDB.countries():
		ob.add_item("%s (%d)" % [c.name, int(c.get("clubs", 0))])
		ob.set_item_metadata(ob.item_count - 1, String(c.id))
		if String(c.id) == cc: sel = ob.item_count - 1
	ob.select(sel)
	ob.item_selected.connect(func(i): cc = String(ob.get_item_metadata(i)); page = 0; refresh())
	box.add_child(ob)
	# divisão + históricos
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	var dl := UI.label("Divisão", UI.FS - 4, UI.MUTED)
	dl.custom_minimum_size.y = 64
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chips.add_child(dl)
	for d in [[0, "Todas"], [1, "1ª"], [2, "2ª"], [3, "3ª"], [4, "4ª"]]:
		var dv: int = d[0]
		chips.add_child(_flow_chip(UI.chip(String(d[1]), dv == div, func(): div = dv; page = 0; refresh(), UI.BLUE)))
	chips.add_child(_flow_chip(UI.chip("Históricos", hist, func(): hist = not hist; page = 0; refresh(), UI.MUTED)))
	box.add_child(chips)
	# resultados
	var r := WorldDB.search({"q": q, "country": cc, "division": div, "status": "h" if hist else "a", "kind": "" if hist else "p"}, page, PER)
	box.add_child(UI.small("%d clube(s) encontrado(s)%s" % [r.total, " · divisão = liga da temporada mais recente conhecida" if div > 0 else ""]))
	var rows: Array = []
	for row in r.rows:
		var id := String(row[WorldDB.I_ID])
		var lg := String(WorldDB.competition(String(row[WorldDB.I_LEAGUE])).get("name", "")) if row[WorldDB.I_LEAGUE] != null else "Divisão não informada"
		var b := UI.nav_row(String(row[WorldDB.I_NAME]), "%s · %s" % [WorldDB.country_name(String(row[WorldDB.I_CC])), lg],
			func(): detail = id; refresh(); scroll.scroll_vertical = 0, UI.BLUE, Assets.lib_icon("selo_estrela"))
		b.set_meta("wid", id)
		box.add_child(b)
		rows.append(b)
	if r.total == 0:
		box.add_child(UI.label("Nenhum clube com esse filtro.", UI.FS - 2, UI.MUTED))
	# paginação
	if int(r.pages) > 1:
		var ph := UI.hbox(10)
		var pv := UI.button("<", func(): page = maxi(0, page - 1); refresh(); scroll.scroll_vertical = 0, "ghost", 76)
		pv.custom_minimum_size.x = 110
		pv.disabled = page == 0
		ph.add_child(pv)
		var lb := UI.label("Página %d de %d" % [int(r.page) + 1, int(r.pages)], UI.FS - 2, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph.add_child(lb)
		var nx := UI.button(">", func(): page = mini(int(r.pages) - 1, page + 1); refresh(); scroll.scroll_vertical = 0, "ghost", 76)
		nx.custom_minimum_size.x = 110
		nx.disabled = page >= int(r.pages) - 1
		ph.add_child(nx)
		box.add_child(ph)
	box.add_child(UI.small("Fonte: OpenFootball (CC0). Escudos e uniformes são criações genéricas do jogo; força e reputação são valores simulados."))
	_fill_crests(rows)

## Escudos gerados aos poucos (3 por quadro): a lista aparece na hora, sem travar.
func _fill_crests(rows: Array) -> void:
	_gen += 1
	var gen := _gen
	for i in rows.size():
		if gen != _gen or not is_inside_tree(): return
		if not is_instance_valid(rows[i]): return   # a lista foi refeita (nova busca/página)
		var b: Control = rows[i]
		var trs := b.find_children("*", "TextureRect", true, false)
		if not trs.is_empty(): (trs[0] as TextureRect).texture = CrestArt.texture(String(b.get_meta("wid")), 48)
		if i % 3 == 2: await get_tree().process_frame

func refresh() -> void:
	UI.clear(box)
	build()

func _line(parent: Node, k: String, v: Variant) -> void:
	var h := UI.hbox(10)
	var a := UI.label(k, UI.FS - 4, UI.MUTED)
	a.custom_minimum_size.x = 230
	h.add_child(a)
	var t := "não informado" if v == null or str(v) == "" else str(v)
	var b := UI.label(t, UI.FS - 3, UI.WHITE if t != "não informado" else Color("#7d6a70"), t != "não informado")
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	parent.add_child(h)

func _detail() -> void:
	var c := WorldDB.club(detail)
	var bk := UI.button("VOLTAR À LISTA", func(): detail = ""; refresh(), "ghost", 80)
	bk.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bk.custom_minimum_size.x = 320
	box.add_child(bk)
	if c.is_empty():
		box.add_child(UI.label("Clube não encontrado.", UI.FS, UI.MUTED))
		return
	var top := UI.hbox(18)
	top.add_child(UI.tex(CrestArt.texture(detail, 128), Vector2(128, 128)))
	var tv := UI.vbox(4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := UI.title(String(c.short).to_upper())
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(nm)
	var off := UI.label(String(c.get("official", c.name)), UI.FS - 3, UI.MUTED)
	off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(off)
	tv.add_child(UI.badge("HISTÓRICO" if c.status != "ativo" else "ATIVO", UI.MUTED if c.status != "ativo" else UI.GREEN))
	top.add_child(tv)
	box.add_child(top)
	var sec := UI.section(box, "FICHA (DADOS REAIS)", UI.BLUE)
	_line(sec, "ID permanente", c.id)
	_line(sec, "Nome", c.name)
	_line(sec, "Apelido", c.get("nickname"))
	_line(sec, "País", "%s (%s)" % [WorldDB.country_name(String(c.country)), c.continent])
	_line(sec, "Cidade", c.city)
	if c.get("region") != null: _line(sec, "Região", c.region)
	_line(sec, "Fundação", c.founded)
	if c.get("dissolved") != null: _line(sec, "Encerrou", c.dissolved)
	var stn: Variant = c.get("stadium_name")
	if stn != null and c.get("capacity") != null: stn = "%s (%s lugares)" % [stn, _thousands(int(c.capacity))]
	_line(sec, "Estádio", stn)
	var lg: Variant = null
	if c.get("league") != null:
		lg = "%s · temporada %s" % [WorldDB.competition(String(c.league)).get("name", c.league), c.get("league_season", "")]
	_line(sec, "Liga atual", lg)
	_line(sec, "Divisão", ("%dª" % int(c.division)) if c.get("division") != null else null)
	var al: Array = c.get("aliases", [])
	if not al.is_empty(): _line(sec, "Outros nomes", ", ".join(al.slice(0, 6)))
	_line(sec, "Fonte", String(c.source).replace("openfootball/clubs:", "OpenFootball · "))
	_line(sec, "Verificado em", c.verified)
	var sim: Dictionary = c.get("sim", {})
	if not sim.is_empty():
		var ss := UI.section(box, "ATRIBUTOS DE JOGO (SIMULADOS)", UI.GOLD)
		ss.add_child(UI.small("Estimados pelo balanceamento do jogo a partir do país e da divisão. Não são dados oficiais."))
		for k in [["strength", "Força do elenco"], ["reputation", "Reputação"], ["finance", "Capacidade financeira"], ["training", "Estrutura de treino"],
				["infrastructure", "Infraestrutura"], ["fans", "Torcida"], ["prestige", "Prestígio"]]:
			UI.stat(ss, String(k[1]), float(sim.get(k[0], 0)), 100, UI.GOLD)
	var kits: Dictionary = c.get("assets", {}).get("kits", {})
	if not kits.is_empty():
		var ks := UI.section(box, "UNIFORMES (GENÉRICOS DO JOGO)", UI.BLUE)
		var kh := UI.hbox(14)
		for k in [["home", "Titular"], ["away", "Reserva"], ["third", "Alternativo"], ["gk", "Goleiro"]]:
			var kv := UI.vbox(4)
			kv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sh := KitSwatch.new()
			sh.kit = kits.get(k[0], {})
			sh.custom_minimum_size = Vector2(0, 92)
			kv.add_child(sh)
			kv.add_child(UI.label(String(k[1]), UI.FS - 6, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
			kh.add_child(kv)
		ks.add_child(kh)

static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out

## Camisa genérica desenhada (duas cores + padrão: liso, listras, faixa, diagonal).
class KitSwatch extends Control:
	var kit: Dictionary = {}
	func _draw() -> void:
		var c1 := Color(String(kit.get("c1", "#888888")))
		var c2 := Color(String(kit.get("c2", "#ffffff")))
		var w := minf(size.x, 90.0)
		var o := Vector2((size.x - w) / 2.0, 4)
		var h := size.y - 8
		var body := PackedVector2Array([o + Vector2(w * 0.2, h * 0.08), o + Vector2(w * 0.38, 0), o + Vector2(w * 0.62, 0), o + Vector2(w * 0.8, h * 0.08),
			o + Vector2(w, h * 0.3), o + Vector2(w * 0.84, h * 0.42), o + Vector2(w * 0.8, h * 0.34), o + Vector2(w * 0.8, h), o + Vector2(w * 0.2, h),
			o + Vector2(w * 0.2, h * 0.34), o + Vector2(w * 0.16, h * 0.42), o + Vector2(0, h * 0.3)])
		draw_colored_polygon(body, c1)
		var pat := int(kit.get("pattern", 0))
		var clip := Rect2(o + Vector2(w * 0.2, h * 0.06), Vector2(w * 0.6, h * 0.94))
		match pat:
			1:
				var x := clip.position.x + 6
				while x < clip.end.x - 4:
					draw_rect(Rect2(x, clip.position.y, 7, clip.size.y), c2)
					x += 16
			2: draw_rect(Rect2(clip.position.x, clip.position.y + clip.size.y * 0.32, clip.size.x, clip.size.y * 0.18), c2)
			3: draw_colored_polygon(PackedVector2Array([clip.position, clip.position + Vector2(clip.size.x * 0.35, 0), clip.end, clip.end - Vector2(clip.size.x * 0.35, 0)]), c2)
		draw_polyline(body + PackedVector2Array([body[0]]), c2.darkened(0.3) if pat == 0 else Color(0, 0, 0, 0.5), 2.0, true)
		draw_arc(o + Vector2(w * 0.5, 0), w * 0.12, 0, PI, 10, c2, 3.0, true)


## v21.8: chip numa HFlowContainer com a largura do próprio texto (sem quebra, não some).
func _flow_chip(c: Button) -> Button:
	c.autowrap_mode = TextServer.AUTOWRAP_OFF
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.custom_minimum_size.x = 96
	return c
