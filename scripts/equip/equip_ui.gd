class_name EquipUI
extends RefCounted
## Peças visuais do inventário e da loja (v19.2): card de item (moldura na cor da raridade),
## texto de detalhe e tabela de comparação. Tudo lê EquipSys; nada aqui altera o save.

const INK := Color("#0b0709")

static func rar_col(it: Dictionary) -> Color:
	return EquipSys.RAR_COLOR.get(String(it.get("rar", "comum")), Color.GRAY)

static func rar_name(it: Dictionary) -> String:
	return String(EquipSys.RAR_NAME.get(String(it.get("rar", "comum")), "Comum"))

static func cat_name(it: Dictionary) -> String:
	for c in EquipSys.CATS:
		if c[0] == String(it.get("cat", "")): return String(c[1])
	return ""

## Ícone do item numa moldura com a cor da raridade (brilho maior nas raridades altas).
static func icon_box(it: Dictionary, sz: int = 76) -> PanelContainer:
	var col := rar_col(it)
	var p := PanelContainer.new()
	var st := UI.sb(Color(col.darkened(0.75), 0.95), col, 3, 16, 4)
	var r := EquipSys.RARITIES.find(String(it.get("rar", "comum")))
	if r >= 2:
		st.shadow_color = Color(col, 0.25 + 0.1 * r)
		st.shadow_size = 4 + 3 * r
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := UI.tex(EquipSys.icon(String(it.get("id", ""))), Vector2(sz, sz))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(t)
	return p

## Card tocável de item: ícone, nome, raridade, linha extra e (opcional) etiqueta à direita.
static func item_card(it: Dictionary, sub: String, cb: Callable, tag: String = "", tag_col: Color = UI.GOLD, cond: float = -1.0) -> Button:
	var col := rar_col(it)
	var b := UI.button("", cb, "ghost", 120)
	var st := UI.sb(Color("#140a0d"), col.darkened(0.35), 2, 18, 12)
	st.border_width_left = 6
	st.border_color = col.darkened(0.2)
	b.add_theme_stylebox_override("normal", GlassBox.make(st))
	var hv := UI.sb(Color("#1d0e14"), col, 2, 18, 12)
	hv.border_width_left = 6
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	var h := UI.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	h.offset_left = 16; h.offset_right = -14; h.offset_top = 10; h.offset_bottom = -10
	h.add_child(icon_box(it, 72))
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var nm := UI.label(String(it.get("n", "")), UI.FS - 1, UI.WHITE, true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	var rl := UI.label("%s · %s" % [rar_name(it).to_upper(), cat_name(it)], UI.FS - 7, col.lightened(0.15), true)
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rl)
	if sub != "":
		var sl := UI.label(sub, UI.FS - 7, UI.MUTED)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sl)
	if cond >= 0.0 and EquipSys.wear_on():
		var cb2 := UI.bar(cond, 100, UI.GREEN if cond >= 60 else UI.GOLD if cond >= 30 else UI.RED, 8)
		cb2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(cb2)
	h.add_child(v)
	if tag != "":
		var tg := UI.badge(tag, tag_col)
		tg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tg)
	b.add_child(h)
	var fit := func():
		if is_instance_valid(h) and is_instance_valid(b):
			b.custom_minimum_size.y = maxf(120.0, h.get_combined_minimum_size().y + 20.0)
	h.resized.connect(func(): fit.call_deferred())
	return b

static func _hex(c: Color) -> String: return c.to_html(false)

## Diferença de OVR/atributos (preview de EquipSys) em BBCode.
static func diff_bb(pv: Dictionary) -> String:
	var o0 := int(pv.get("ovr0", 0))
	var o1 := int(pv.get("ovr1", 0))
	var oc := UI.GREEN if o1 > o0 else UI.RED if o1 < o0 else UI.MUTED
	var t := "OVR %d [color=#%s][b]→ %d[/b][/color]" % [o0, _hex(oc), o1]
	var parts := []
	for k in Data.attr_keys():
		if pv.get("diff", {}).has(k):
			var v := int(pv.diff[k])
			parts.append("[color=#%s]%s %s%d[/color]" % [_hex(UI.GREEN if v > 0 else UI.RED), Data.attr_name(k), "+" if v > 0 else "", v])
	if not parts.is_empty(): t += "\n" + ", ".join(parts)
	return t

## Texto completo da ficha do item. x = instância no save (vazio para item da loja).
static func detail_bb(s: Dictionary, it: Dictionary, x: Dictionary = {}) -> String:
	var col := rar_col(it)
	var t := "[color=#%s][b]%s[/b][/color] · %s%s\n" % [_hex(col), rar_name(it).to_upper(), cat_name(it), (" · marca " + String(it.brand)) if String(it.get("brand", "")) != "" else ""]
	t += "%s\n\n" % String(it.get("d", ""))
	t += "[b]Atributos do item:[/b] %s\n" % EquipSys.stat_line(it)
	var sl: Array = EquipSys.slots_for(it)
	t += "[b]Espaço:[/b] %s\n" % " ou ".join(sl.map(func(k): return String(EquipSys.SLOT_NAME.get(k, k))))
	var rq: Dictionary = it.get("req", {})
	var rqs := []
	if rq.has("pos"): rqs.append("posição " + "/".join(rq.pos))
	if int(rq.get("lvl", 0)) > 0: rqs.append("nível %d" % int(rq.lvl))
	if int(rq.get("rep", 0)) > 0: rqs.append("reputação %d" % int(rq.rep))
	if not rqs.is_empty(): t += "[b]Requisitos:[/b] %s\n" % ", ".join(rqs)
	if String(it.get("excl", "")) != "": t += "[color=#%s]Exclusivo do patrocínio %s.[/color]\n" % [_hex(UI.GOLD), it.excl]
	if not x.is_empty() and EquipSys.wear_on():
		t += "[b]Conservação:[/b] %d%% (rende %d%% do bônus)\n" % [int(round(float(x.get("cond", 100)))), int(round(EquipSys.efficiency(s, x) * 100))]
	var why := EquipSys.block_reason(s, it)
	if why != "": t += "[color=#%s]%s[/color]\n" % [_hex(UI.RED), why]
	return t.strip_edges()

## Tabela lado a lado: item equipado no espaço x item novo (atributos de equipamento).
static func compare_bb(s: Dictionary, it: Dictionary, slot: String) -> String:
	var cur_x := EquipSys.inst(s, EquipSys.equipped_uid(s, slot))
	var cur := EquipSys.item(String(cur_x.id)) if not cur_x.is_empty() else {}
	var t := "[b]%s[/b]\n" % String(EquipSys.SLOT_NAME.get(slot, slot))
	t += "[table=3]"
	t += "[cell][color=#%s]Atributo[/color]  [/cell][cell][color=#%s]%s[/color]  [/cell][cell][color=#%s]%s[/color][/cell]" % [_hex(UI.MUTED), _hex(UI.MUTED), (String(cur.n) if not cur.is_empty() else "Vazio"), _hex(rar_col(it)), String(it.n)]
	var any := false
	for k in EquipSys.STAT_ORDER:
		var a := int(cur.get("st", {}).get(k, 0)) if not cur.is_empty() else 0
		var b := int(it.get("st", {}).get(k, 0))
		if a == 0 and b == 0: continue
		any = true
		var c := UI.GREEN if b > a else UI.RED if b < a else UI.WHITE
		t += "[cell]%s  [/cell][cell]%s  [/cell][cell][color=#%s]%s[/color][/cell]" % [EquipSys.STAT_NAME[k], ("%+d" % a) if a != 0 else "-", _hex(c), ("%+d" % b) if b != 0 else "-"]
	var ta := float(cur.get("train", 0.0)) if not cur.is_empty() else 0.0
	var tb := float(it.get("train", 0.0))
	if ta > 0 or tb > 0:
		any = true
		t += "[cell]Treino  [/cell][cell]+%d%%  [/cell][cell][color=#%s]+%d%%[/color][/cell]" % [int(ta * 100), _hex(UI.GREEN if tb > ta else UI.RED if tb < ta else UI.WHITE), int(tb * 100)]
	t += "[/table]"
	if not any: t += "\nNenhum dos dois dá bônus (item visual)."
	return t
