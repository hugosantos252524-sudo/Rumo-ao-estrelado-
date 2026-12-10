extends Screen
## INVENTÁRIO (v19.2): o jogador equipado (boneco com as cores dos itens), os espaços de
## equipamento, a mochila por categoria e a ficha de cada item (equipar, desequipar, comparar,
## revisar, vender). O bônus mostrado aqui vem de EquipSys.bonus(), o mesmo usado na partida.

var cat := "todas"
var fig: KitFigure

func build() -> void:
	var s := S()
	EquipSys.ensure(s)
	back_button("player")
	hero_header("vestiario", "Inventário", "Seu material de jogo · saldo %s" % FinanceSys.fmt(float(s.money)))
	_showcase(s)
	_slots(s)
	_backpack(s)

# ---------- vitrine: boneco + resumo dos bônus ----------
func _showcase(s: Dictionary) -> void:
	var c := UI.card(UI.GOLD.darkened(0.3), Color("#120809"))
	var h := UI.hbox(14)
	var stage := PanelContainer.new()
	var sst := UI.sb(Color("#0d0507"), Color("#3a1218"), 2, 20, 8)
	stage.add_theme_stylebox_override("panel", sst)
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fig = KitFigure.new(s, Vector2(236, 518))
	fig.slot_tapped.connect(_on_slot)
	stage.add_child(fig)
	h.add_child(stage)
	var v := UI.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var o := PlayerLogic.ovr(s)
	var ob := PlayerLogic.base_ovr(s)
	v.add_child(UI.label("OVR EM CAMPO", UI.FS - 7, UI.MUTED, true))
	var ol := UI.disp(str(o), 84, UI.GOLD)
	v.add_child(ol)
	v.add_child(UI.label("base %d · itens %s" % [ob, ("%+d" % (o - ob))], UI.FS - 5, UI.GREEN if o > ob else UI.MUTED, true))
	v.add_child(UI.label("BÔNUS DOS ITENS", UI.FS - 7, UI.MUTED, true))
	var b := EquipSys.bonus(s)
	var any := false
	for k in Data.attr_keys():
		var n := int(b.get(k, 0))
		if n == 0: continue
		any = true
		var row := UI.hbox(6)
		var nl := UI.label(Data.attr_name(k), UI.FS - 5, UI.WHITE)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nl)
		row.add_child(UI.label("%+d" % n, UI.FS - 4, UI.GREEN if n > 0 else UI.RED, true))
		v.add_child(row)
	if not any: v.add_child(UI.label("Nenhum bônus ainda", UI.FS - 6, UI.MUTED))
	var im := EquipSys.injury_mult(s)
	if im < 0.999: v.add_child(UI.label("Risco de lesão -%d%%" % int(round((1.0 - im) * 100)), UI.FS - 6, UI.BLUE, true))
	var tb := EquipSys.train_bonus(s)
	if tb > 0.0: v.add_child(UI.label("Treino +%d%% de chance de evoluir" % int(round(tb * 100)), UI.FS - 6, UI.BLUE, true))
	v.add_child(UI.small("Limite: +%d por atributo, somando todos os itens." % EquipSys.CAP_ATTR))
	var shop := UI.button("LOJA", func(): main.go("shop"), "primary", 76)
	v.add_child(shop)
	h.add_child(v)
	c.add_child(h)
	box.add_child(c)
	box.add_child(UI.small("Toque numa parte do corpo do jogador para trocar o item daquele espaço."))

func _on_slot(sl: String) -> void:
	var s := S()
	var uid := EquipSys.equipped_uid(s, sl)
	if uid != "": _detail(uid)
	else: _pick(sl)

# ---------- espaços ----------
func _slots(s: Dictionary) -> void:
	var sv := UI.section(box, "ESPAÇOS DE EQUIPAMENTO", UI.GOLD)
	var lock := EquipSys.sponsor_brand_lock(s)
	if lock != "": sv.add_child(UI.label("Cláusula do contrato com Chuteiras Alfa: só chuteira da marca Alfa no pé até o fim da temporada %d." % EquipSys.lock_until(s), UI.FS - 6, UI.GOLD))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sl in EquipSys.SLOTS:
		g.add_child(_slot_card(s, sl))
	sv.add_child(g)

func _slot_card(s: Dictionary, sl: String) -> Button:
	var uid := EquipSys.equipped_uid(s, sl)
	var x := EquipSys.inst(s, uid)
	var it := EquipSys.item(String(x.id)) if not x.is_empty() else {}
	var keeper_only := sl == "gloves" and String(s.get("pos", "")) != "Goleiro"
	var col := EquipUI.rar_col(it) if not it.is_empty() else Color("#4a1520")
	var b := UI.button("", func(): _on_slot(sl), "ghost", 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("slot", sl)
	var st := UI.sb(Color("#140a0d"), col, 2, 16, 10)
	b.add_theme_stylebox_override("normal", GlassBox.make(st))
	var v := UI.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	v.offset_left = 12; v.offset_right = -10; v.offset_top = 8; v.offset_bottom = -8
	var hl := UI.label(String(EquipSys.SLOT_NAME[sl]).to_upper(), UI.FS - 9, UI.MUTED, true)
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hl)
	var h := UI.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not it.is_empty():
		h.add_child(EquipUI.icon_box(it, 52))
	var nl := UI.label(String(it.n) if not it.is_empty() else ("Só goleiros" if keeper_only else "Vazio"), UI.FS - 6, UI.WHITE if not it.is_empty() else UI.MUTED, not it.is_empty())
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(nl)
	v.add_child(h)
	if not x.is_empty() and EquipSys.wear_on():
		var cd := float(x.get("cond", 100))
		var pb := UI.bar(cd, 100, UI.GREEN if cd >= 60 else UI.GOLD if cd >= 30 else UI.RED, 8)
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pb)
	b.add_child(v)
	var fit := func():
		if is_instance_valid(v) and is_instance_valid(b):
			b.custom_minimum_size.y = maxf(150.0, v.get_combined_minimum_size().y + 16.0)
	v.resized.connect(func(): fit.call_deferred())
	return b

# ---------- mochila ----------
func _backpack(s: Dictionary) -> void:
	var items: Array = s.inv.items
	var bv := UI.section(box, "MOCHILA · %d ITEM(NS)" % items.size(), UI.RED)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	for c in EquipSys.CATS:
		var id: String = c[0]
		var n := items.filter(func(x): return id == "todas" or String(EquipSys.item(String(x.id)).get("cat", "")) == id).size()
		if n == 0 and id != "todas" and id != cat: continue
		var ch := UI.chip("%s (%d)" % [c[1], n], id == cat, func(): cat = id; refresh(), UI.GOLD)
		ch.size_flags_horizontal = Control.SIZE_FILL
		ch.custom_minimum_size.x = 150 if String(c[1]).length() < 12 else 300
		chips.add_child(ch)
	bv.add_child(chips)
	var shown := 0
	# equipados primeiro, depois por raridade (mais rara primeiro)
	var list := items.duplicate()
	list.sort_custom(func(a, b):
		var ea := EquipSys.is_equipped(s, String(a.uid))
		var eb := EquipSys.is_equipped(s, String(b.uid))
		if ea != eb: return ea
		return EquipSys.RARITIES.find(String(EquipSys.item(String(a.id)).get("rar", ""))) > EquipSys.RARITIES.find(String(EquipSys.item(String(b.id)).get("rar", ""))))
	for x in list:
		var it := EquipSys.item(String(x.id))
		if it.is_empty(): continue
		if cat != "todas" and String(it.get("cat", "")) != cat: continue
		var uid := String(x.uid)
		var eq := EquipSys.is_equipped(s, uid)
		var blocked := EquipSys.block_reason(s, it) != ""
		var card := EquipUI.item_card(it, EquipSys.stat_line(it), func(): _detail(uid),
			"EQUIPADO" if eq else ("BLOQUEADO" if blocked else ""), UI.GREEN if eq else UI.RED, float(x.get("cond", 100)))
		card.set_meta("uid", uid)
		bv.add_child(card)
		shown += 1
	if shown == 0: bv.add_child(UI.label("Nada nesta categoria. Passe na LOJA.", UI.FS - 4, UI.MUTED))
	var hist: Array = s.inv.get("hist", [])
	bv.add_child(UI.button("HISTÓRICO DE COMPRAS E VENDAS (%d)" % hist.size(), func():
		main.set_meta("shop_tab", "hist")
		main.go("shop"), "ghost", 72))

# ---------- ficha do item ----------
func _detail(uid: String) -> void:
	var s := S()
	var x := EquipSys.inst(s, uid)
	if x.is_empty(): return
	var it := EquipSys.item(String(x.id))
	var eq := EquipSys.is_equipped(s, uid)
	var body := EquipUI.detail_bb(s, it, x)
	var btns: Array = []
	if eq:
		var sl := ""
		for k in (s.inv.eq as Dictionary).keys():
			if String(s.inv.eq[k]) == uid: sl = String(k)
		body += "\n\n[b]Equipado em:[/b] %s" % String(EquipSys.SLOT_NAME.get(sl, sl))
		btns.append({"t": "DESEQUIPAR", "cb": func(): _act(EquipSys.unequip(s, sl), "Item guardado na mochila.")})
	else:
		var why := EquipSys.can_equip(s, uid)
		if why == "":
			var pv := EquipSys.preview(s, uid, _best_slot(s, it))
			body += "\n\n[b]Se equipar:[/b] " + EquipUI.diff_bb(pv)
			btns.append({"t": "EQUIPAR", "cb": func(): _act(EquipSys.equip(s, uid, _best_slot(s, it)), "Equipado!")})
		else:
			body += "\n\n[color=#%s]Não dá para equipar: %s[/color]" % [UI.RED.to_html(false), why]
		btns.append({"t": "COMPARAR COM O EQUIPADO", "cb": func(): _compare(it, uid), "style": "ghost"})
	var rc := EquipSys.repair_cost(s, x)
	if EquipSys.wear_on() and rc > 0:
		btns.append({"t": "REVISAR (%s)" % FinanceSys.fmt(rc), "cb": func():
			var r := EquipSys.repair(s, uid)
			_done(r), "style": "ghost"})
	if int(it.get("price", 0)) > 0 or String(it.get("excl", "")) != "":
		btns.append({"t": "VENDER (%s)" % FinanceSys.fmt(EquipSys.sell_value(s, x)), "cb": func(): _confirm_sell(uid), "style": "ghost"})
	btns.append({"t": "FECHAR", "style": "ghost"})
	main.modal(String(it.n).to_upper(), body, btns, EquipSys.icon(String(it.id)), {}, EquipUI.rar_col(it))

## Acessório: o espaço livre (ou o 1); os demais: o próprio.
func _best_slot(s: Dictionary, it: Dictionary) -> String:
	var opts: Array = EquipSys.slots_for(it)
	if opts.size() > 1:
		for o in opts:
			if EquipSys.equipped_uid(s, o) == "": return String(o)
	return String(opts[0])

func _compare(it: Dictionary, uid: String) -> void:
	var s := S()
	var sl := _best_slot(s, it)
	var t := EquipUI.compare_bb(s, it, sl)
	if EquipSys.can_equip(s, uid, sl) == "": t += "\n\n" + EquipUI.diff_bb(EquipSys.preview(s, uid, sl))
	main.modal("COMPARAR", t, [{"t": "VOLTAR", "cb": func(): _detail(uid)}], null, {}, UI.BLUE)

func _confirm_sell(uid: String) -> void:
	var s := S()
	var x := EquipSys.inst(s, uid)
	if x.is_empty(): return
	var it := EquipSys.item(String(x.id))
	var v := EquipSys.sell_value(s, x)
	var warn := ""
	if String(it.rar) in ["epico", "lendario"]: warn = "\n[color=#%s]Item %s: não volta para a loja tão cedo.[/color]" % [UI.GOLD.to_html(false), EquipUI.rar_name(it).to_lower()]
	main.modal("VENDER?", "Vender [b]%s[/b] por [b]%s[/b]?%s" % [it.n, FinanceSys.fmt(v), warn],
		[{"t": "SIM, VENDER", "cb": func(): _done(EquipSys.sell(s, uid))}, {"t": "CANCELAR", "style": "ghost"}], EquipSys.icon(String(it.id)), {}, UI.RED)

func _act(why: String, ok_msg: String) -> void:
	if why == "":
		AudioManager.sfx("ok")
		main.toast(ok_msg, "ok")
		GameManager.save_now()
	else:
		AudioManager.sfx("bad")
		main.toast(why, "bad")
	refresh()

func _done(r: Dictionary) -> void:
	AudioManager.sfx("ok" if r.get("ok", false) else "bad")
	main.toast(String(r.get("t", "")), "ok" if r.get("ok", false) else "bad")
	if r.get("ok", false): GameManager.save_now()
	refresh()

## Escolher item para um espaço vazio: lista o que serve na mochila.
func _pick(sl: String) -> void:
	var s := S()
	if sl == "gloves" and String(s.get("pos", "")) != "Goleiro":
		main.modal("LUVAS DE GOLEIRO", "Este espaço é só para goleiros. Jogador de linha não recebe bônus de luvas de goleiro.\n\nPara as mãos, use as [b]Luvas Térmicas de Linha[/b] (acessório).", [], null, {}, UI.GOLD)
		return
	var btns: Array = []
	for x in s.inv.items:
		var it := EquipSys.item(String(x.id))
		if not sl in EquipSys.slots_for(it): continue
		if EquipSys.is_equipped(s, String(x.uid)): continue
		var uid := String(x.uid)
		var why := EquipSys.can_equip(s, uid, sl)
		btns.append({"t": String(it.n), "d": (EquipSys.stat_line(it) if why == "" else why), "style": "row", "c": EquipUI.rar_col(it), "icon": EquipSys.icon(String(it.id)),
			"cb": func():
				if why == "": _act(EquipSys.equip(s, uid, sl), "Equipado!")
				else: main.toast(why, "bad")})
	if btns.is_empty():
		main.modal(String(EquipSys.SLOT_NAME[sl]).to_upper(), "Você não tem nenhum item para este espaço. Que tal dar uma olhada na loja?",
			[{"t": "IR PARA A LOJA", "cb": func(): main.go("shop")}, {"t": "FECHAR", "style": "ghost"}], null, {}, UI.GOLD)
		return
	btns.append({"t": "FECHAR", "style": "ghost"})
	main.modal(String(EquipSys.SLOT_NAME[sl]).to_upper(), "Escolha o item para este espaço.", btns, null, {}, UI.GOLD)
