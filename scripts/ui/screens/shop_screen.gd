extends Screen
## LOJA DE EQUIPAMENTOS (v19.2): estoque da semana (raridade = disponibilidade), busca,
## filtros por categoria e raridade, comparação com o que está equipado, compra com confirmação
## (desconta o dinheiro da carreira; sem saldo não compra) e histórico de transações.

var tab := "loja"
var cat := "todas"
var rar := ""
var q := ""

func build() -> void:
	var s := S()
	EquipSys.ensure(s)
	if main and main.has_meta("shop_tab"):
		tab = String(main.get_meta("shop_tab"))
		main.remove_meta("shop_tab")
	back_button("inventory")
	var d := EquipSys.next_restock_days(s)
	header("Loja", "Saldo %s · estoque novo em %d dia(s)" % [FinanceSys.fmt(float(s.money)), d], UI.GOLD)
	var tabs := UI.hbox(10)
	tabs.add_child(UI.chip("VITRINE", tab == "loja", func(): tab = "loja"; refresh(), UI.GOLD))
	tabs.add_child(UI.chip("PATROCÍNIO", tab == "sp", func(): tab = "sp"; refresh(), UI.GOLD))
	tabs.add_child(UI.chip("HISTÓRICO", tab == "hist", func(): tab = "hist"; refresh(), UI.GOLD))
	box.add_child(tabs)
	match tab:
		"hist": _history(s)
		"sp": _sponsor(s)
		_: _store(s)

# ---------- vitrine ----------
func _store(s: Dictionary) -> void:
	var hb := UI.hbox(10)
	var le := LineEdit.new()
	le.placeholder_text = "Buscar item ou marca"
	le.text = q
	le.custom_minimum_size = Vector2(0, 76)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.add_theme_font_size_override("font_size", UI.FS)
	le.text_submitted.connect(func(t): q = t; refresh())
	hb.add_child(le)
	var go := UI.button("BUSCAR", func(): q = le.text; refresh(), "primary", 76)
	go.custom_minimum_size.x = 170
	hb.add_child(go)
	box.add_child(hb)
	var stock := EquipSys.stock(s)
	var cf := HFlowContainer.new()
	cf.add_theme_constant_override("h_separation", 8)
	cf.add_theme_constant_override("v_separation", 8)
	for c in EquipSys.CATS:
		var id: String = c[0]
		var ch := UI.chip(String(c[1]), id == cat, func(): cat = id; refresh(), UI.GOLD)
		ch.size_flags_horizontal = Control.SIZE_FILL
		ch.custom_minimum_size.x = 150 if String(c[1]).length() < 12 else 300
		cf.add_child(ch)
	box.add_child(cf)
	var rf := HFlowContainer.new()
	rf.add_theme_constant_override("h_separation", 8)
	rf.add_theme_constant_override("v_separation", 8)
	var all := UI.chip("Todas", rar == "", func(): rar = ""; refresh(), UI.MUTED)
	all.size_flags_horizontal = Control.SIZE_FILL
	all.custom_minimum_size.x = 120
	rf.add_child(all)
	for r in EquipSys.RARITIES:
		var rid: String = r
		var ch := UI.chip(String(EquipSys.RAR_NAME[rid]), rid == rar, func(): rar = rid; refresh(), EquipSys.RAR_COLOR[rid])
		ch.size_flags_horizontal = Control.SIZE_FILL
		ch.custom_minimum_size.x = 120
		rf.add_child(ch)
	box.add_child(rf)
	var qn := q.to_lower().strip_edges()
	var list := stock.filter(func(it):
		if cat != "todas" and String(it.cat) != cat: return false
		if rar != "" and String(it.rar) != rar: return false
		if qn != "" and not qn in (String(it.n) + " " + String(it.get("brand", ""))).to_lower(): return false
		return true)
	list.sort_custom(func(a, b): return int(a.price) < int(b.price))
	box.add_child(UI.small("%d item(ns) à venda nesta semana. Raros, épicos e lendários nem sempre aparecem." % list.size()))
	# v23.0: os cartões entram aos poucos (os primeiros na hora), sem travar a abertura da loja
	lazy_list(list, func(it): return _store_card(s, it))
	if list.is_empty(): box.add_child(UI.label("Nenhum item com esse filtro nesta semana.", UI.FS - 3, UI.MUTED))

func _store_card(s: Dictionary, it: Dictionary) -> Control:
	var id := String(it.id)
	var why := EquipSys.block_reason(s, it)
	var price := int(it.price)
	var sub := EquipSys.stat_line(it)
	var tag := FinanceSys.fmt(price)
	var tc := UI.GOLD if float(s.money) >= price else UI.RED
	if why != "":
		sub += "\n" + why
	else:
		var pv := EquipSys.preview_id(s, id)
		var dd := int(pv.ovr1) - int(pv.ovr0)
		if dd != 0: sub += "\nSe equipar: OVR %+d" % dd
	var own := EquipSys.owned(s, id)
	if own > 0: sub += "\nVocê já tem %d" % own
	var card := EquipUI.item_card(it, sub, func(): _detail(id), tag, tc)
	card.set_meta("item", id)
	return card

func _detail(id: String) -> void:
	var s := S()
	var it := EquipSys.item(id)
	var price := int(it.price)
	var body := EquipUI.detail_bb(s, it)
	body += "\n\n[b]Preço:[/b] [color=#%s]%s[/color] · saldo %s" % [UI.GOLD.to_html(false), FinanceSys.fmt(price), FinanceSys.fmt(float(s.money))]
	if EquipSys.block_reason(s, it) == "":
		body += "\n[b]Se equipar:[/b] " + EquipUI.diff_bb(EquipSys.preview_id(s, id))
	var btns: Array = []
	btns.append({"t": "COMPRAR (%s)" % FinanceSys.fmt(price), "cb": func(): _confirm(id)})
	btns.append({"t": "COMPARAR COM O EQUIPADO", "cb": func(): _compare(id), "style": "ghost"})
	btns.append({"t": "FECHAR", "style": "ghost"})
	main.modal(String(it.n).to_upper(), body, btns, EquipSys.icon(id), {}, EquipUI.rar_col(it))

func _compare(id: String) -> void:
	var s := S()
	var it := EquipSys.item(id)
	var sl: String = EquipSys.slots_for(it)[0]
	var t := EquipUI.compare_bb(s, it, sl)
	if EquipSys.block_reason(s, it) == "": t += "\n\n" + EquipUI.diff_bb(EquipSys.preview_id(s, id))
	main.modal("COMPARAR", t, [{"t": "VOLTAR", "cb": func(): _detail(id)}], null, {}, UI.BLUE)

func _confirm(id: String) -> void:
	var s := S()
	var it := EquipSys.item(id)
	var price := int(it.price)
	var rq: Dictionary = it.get("req", {})
	if rq.has("pos") and not String(s.get("pos", "")) in rq.pos:
		AudioManager.sfx("bad")
		main.modal("NÃO SERVE PARA VOCÊ", EquipSys.block_reason(s, it), [], EquipSys.icon(id), {}, UI.RED)
		return
	if float(s.money) < price:
		AudioManager.sfx("bad")
		main.modal("SALDO INSUFICIENTE", "Faltam [b]%s[/b] para comprar %s." % [FinanceSys.fmt(price - float(s.money)), it.n], [], EquipSys.icon(id), {}, UI.RED)
		return
	var warn := ""
	if EquipSys.block_reason(s, it) != "": warn = "\n[color=#%s]%s Você pode comprar e guardar até cumprir.[/color]" % [UI.GOLD.to_html(false), EquipSys.block_reason(s, it)]
	main.modal("CONFIRMAR COMPRA", "Comprar [b]%s[/b] por [b]%s[/b]?\nSaldo depois: %s%s" % [it.n, FinanceSys.fmt(price), FinanceSys.fmt(float(s.money) - price), warn],
		[{"t": "CONFIRMAR", "cb": func(): _buy(id)}, {"t": "CANCELAR", "style": "ghost"}], EquipSys.icon(id), {}, UI.GOLD)

func _buy(id: String) -> void:
	var s := S()
	var r := EquipSys.buy(s, id)
	if not r.get("ok", false):
		AudioManager.sfx("bad")
		main.toast(String(r.t), "bad")
		refresh()
		return
	AudioManager.sfx("cash")
	GameManager.save_now()
	refresh()
	var uid := String(r.uid)
	var it := EquipSys.item(id)
	var btns: Array = []
	if EquipSys.can_equip(s, uid) == "":
		btns.append({"t": "EQUIPAR AGORA", "cb": func():
			var why := EquipSys.equip(s, uid)
			main.toast("Equipado!" if why == "" else why, "ok" if why == "" else "bad")
			GameManager.save_now()
			refresh()})
	btns.append({"t": "VER INVENTÁRIO", "cb": func(): main.go("inventory"), "style": "ghost"})
	btns.append({"t": "CONTINUAR COMPRANDO", "style": "ghost"})
	main.modal("COMPRA FEITA", String(r.t), btns, EquipSys.icon(id), {"money": -int(it.price)}, UI.GREEN)

# ---------- patrocínio ----------
func _sponsor(s: Dictionary) -> void:
	box.add_child(UI.label("Equipamentos exclusivos não são vendidos: chegam ao fechar contrato com o patrocinador e ficam com você.", UI.FS - 4, UI.MUTED))
	var active := (s.get("sp", []) as Array).map(func(sp): return String(sp.n))
	var got: Array = s.inv.get("rewards", [])
	for it in EquipSys.catalog():
		var ex := String(it.get("excl", ""))
		if ex == "": continue
		var st := "RECEBIDO" if String(it.id) in got else ("CONTRATO ATIVO" if ex in active else "BLOQUEADO")
		var sub := "Patrocinador: %s\n%s" % [ex, EquipSys.stat_line(it)]
		if ex == "Chuteiras Alfa": sub += "\nCláusula: só chuteira Alfa no pé na temporada da assinatura e na seguinte." + ((" (vale até a temporada %d)" % EquipSys.lock_until(s)) if EquipSys.sponsor_brand_lock(s) != "" else "")
		var id := String(it.id)
		box.add_child(EquipUI.item_card(it, sub, func(): main.modal(String(it.n).to_upper(), EquipUI.detail_bb(s, it), [], EquipSys.icon(id), {}, EquipUI.rar_col(it)),
			st, UI.GREEN if st == "RECEBIDO" else UI.GOLD if st == "CONTRATO ATIVO" else UI.MUTED))

# ---------- histórico ----------
func _history(s: Dictionary) -> void:
	var h: Array = s.inv.get("hist", [])
	var sv := UI.section(box, "TRANSAÇÕES (%d)" % h.size(), UI.GOLD)
	if h.is_empty():
		sv.add_child(UI.label("Nenhuma compra ou venda ainda.", UI.FS - 3, UI.MUTED))
		return
	var spent := 0
	var got := 0
	for e in h:
		var v := int(e.v)
		if v < 0: spent -= v
		else: got += v
	sv.add_child(UI.label("Gasto: %s · recebido: %s" % [FinanceSys.fmt(spent), FinanceSys.fmt(got)], UI.FS - 4, UI.WHITE, true))
	for e in h:
		var v := int(e.v)
		var row := UI.hbox(8)
		var l := UI.label("T%d · dia %d · %s: %s" % [int(e.get("seas", 1)), int(e.get("d", 0)), String(e.k), String(e.n)], UI.FS - 5, UI.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(UI.label(("+" if v > 0 else "") + FinanceSys.fmt(v) if v != 0 else "grátis", UI.FS - 4, UI.GREEN if v > 0 else UI.RED if v < 0 else UI.GOLD, true))
		sv.add_child(row)
