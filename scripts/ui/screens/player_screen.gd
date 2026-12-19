extends Screen
## JOGADOR: ficha completa em uma tela (corpo, atributos, habilidades, estatísticas, histórico).

func build() -> void:
	var s := S()
	var top := UI.hbox(16)
	top.add_child(HeroStage.new(Assets.hero_body(s.hero), Vector2(220, 460), UI.GOLD))
	var iv := UI.vbox(8)
	iv.add_child(UI.title(String(s.n).to_upper(), UI.WHITE))
	iv.add_child(UI.label("\"%s\" · #%d · %s" % [s.nick, s.num, s.pos], UI.FS - 2, UI.GOLD, true))
	iv.add_child(UI.small("%d anos · %s · %s · %s" % [s.age, s.pe, s.sty, Data.attributes.personalities[s.pers].n]))
	var ov := UI.hbox(10)
	ov.add_child(_big("OVR", str(PlayerLogic.ovr(s)), UI.RED))
	ov.add_child(_big("POT", str(s.pot), UI.GOLD))
	ov.add_child(_big("NÍV", str(s.lvl), UI.BLUE))
	iv.add_child(ov)
	EquipSys.ensure(s)
	var ob := PlayerLogic.base_ovr(s)
	if PlayerLogic.ovr(s) != ob: iv.add_child(UI.label("OVR base %d · %+d dos equipamentos" % [ob, PlayerLogic.ovr(s) - ob], UI.FS - 6, UI.GREEN, true))
	var inv_b := UI.button("INVENTÁRIO", func(): main.go("inventory"), "primary", 72)
	inv_b.set_meta("go", "inventory")
	iv.add_child(inv_b)
	if PlayerLook.is_custom(s):
		# v26.5: o jogador criado pode trocar o visual a qualquer momento (só a aparência muda)
		var ed_b := UI.button("EDITAR APARÊNCIA", func():
			main.set_meta("creator_edit", true)
			main.go("creator"), "ghost", 64)
		ed_b.name = "BtnEditarAparencia"
		iv.add_child(ed_b)
	UI.stat(iv, "XP para o nível %d" % (int(s.lvl) + 1), s.xp, int(s.lvl) * 100, UI.BLUE, "%d/%d" % [s.xp, int(s.lvl) * 100])
	iv.add_child(UI.small("Traços: " + ", ".join(s.traits)))
	iv.add_child(UI.small("Valor de mercado: " + FinanceSys.fmt(PlayerLogic.market_value(s))))
	top.add_child(iv)
	box.add_child(top)
	# card colecionável
	var cs := UI.section(box, "SEU CARD", UI.GOLD)
	var cc := CenterContainer.new()
	cc.add_child(PlayerCard.new(s))
	cs.add_child(cc)
	var ovr := PlayerLogic.base_ovr(s)
	var nxt: int = [65, 75, 85, 100][PlayerCard.tier_index(ovr)]
	cs.add_child(UI.label("Toque no card para virar", 16, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	if nxt < 100: cs.add_child(UI.small("Próxima categoria (%s) com OVR %d." % [PlayerCard.TIER_NAME[PlayerCard.TIERS[PlayerCard.tier_index(ovr) + 1]], nxt]))
	# radar
	var rv := UI.section(box, "PERFIL DE ATRIBUTOS")
	rv.add_child(Charts.radar(s.a, 99, UI.RED))
	# atributos
	var av := UI.section(box, "ATRIBUTOS" + ("  ·  %d ponto(s) para gastar" % s.pts if int(s.pts) > 0 else ""))
	var w := Data.weights(s.pos)
	var keys: Array = Data.attr_keys()
	var eqb := EquipSys.bonus(s)
	for i in keys.size():
		var k: String = keys[i]
		var h := UI.hbox(8)
		var sv := UI.vbox(2)
		var eb := int(eqb.get(k, 0))
		UI.stat(sv, Data.attr_name(k) + ("  ★" if int(w[i]) >= 3 else ""), PlayerLogic.attr(s, k), 99, UI.RED if int(w[i]) >= 2 else Color("#a33a4a"),
			("%d (%d %s%d itens)" % [PlayerLogic.attr(s, k), int(s.a[k]), "+" if eb > 0 else "-", absi(eb)]) if eb != 0 else "")
		h.add_child(sv)
		if int(s.pts) > 0:
			var b := UI.button("+", func():
				if PlayerLogic.spend_point(s, k):
					AudioManager.sfx("level")
					GameManager.save_now()
					GameManager.changed()
					refresh(), "green", 64)
			b.custom_minimum_size.x = 88
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			h.add_child(b)
		av.add_child(h)
	av.add_child(UI.small("★ = atributo importante para %s." % String(s.pos).to_lower()))
	if not eqb.is_empty(): av.add_child(UI.small("Valores já com o bônus dos equipamentos; os pontos gastos vão para o atributo base."))
	# habilidades
	var hv := UI.section(box, "HABILIDADES")
	var sk := PlayerLogic.skills(s)
	if sk.is_empty(): hv.add_child(UI.small("Chegue a 75 num atributo-chave para liberar habilidades."))
	for x in sk:
		hv.add_child(UI.badge(String(x[0]).to_upper(), UI.GOLD))
	var tree := PlayerLogic.skill_tree(s)
	hv.add_child(UI.label("Árvore %s (%d ponto(s) de talento)" % [s.sty, int(s.tp) - int(s.tu)], UI.FS - 3, UI.MUTED, true))
	for i in tree.size():
		var on: bool = i < int(s.tu)
		var avail: bool = i == int(s.tu) and int(s.tp) > int(s.tu)
		var t: Array = tree[i]
		var line := "%s  (+%d%% em %s)" % [t[0], int(float(t[2]) * 100), {"shot": "chutes", "pass": "passes", "dribble": "dribles", "def": "defesa", "*": "lances decisivos"}.get(t[1], t[1])]
		if avail:
			hv.add_child(UI.option("LIBERAR: " + String(t[0]), line, func():
				s.tu = int(s.tu) + 1
				AudioManager.sfx("level")
				GameManager.save_now()
				refresh(), UI.GOLD))
		else:
			hv.add_child(UI.label(("[ATIVA] " if on else "[bloqueada] ") + line, UI.FS - 4, UI.GREEN if on else UI.MUTED))
	# estatísticas
	var stv := UI.section(box, "CARREIRA")
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p in [["Jogos", s.gm], ["Gols", s.g], ["Assist.", s["as"]], ["Média", "%.2f" % PlayerLogic.avg_rating(s)], ["Títulos", s.titles.size()], ["Seguidores", s.soc.fol],
			["Seleção", s.nt.gm], ["Melhor em campo", s.motm], ["Conquistas", s.ach.size()]]:
		g.add_child(_big(p[0], str(p[1]), UI.WHITE))
	stv.add_child(g)
	stv.add_child(UI.label("EVOLUÇÃO DO OVR", UI.FS - 4, UI.GOLD, true))
	stv.add_child(Charts.line(s.get("ovr_hist", []), UI.GOLD, maxf(30, float(s.get("ovr_hist", [60]).min()) - 5) if s.get("ovr_hist", []).size() > 0 else 40.0, minf(99, float(s.pot) + 3)))
	var form: Array = s.form
	if form.size() > 0:
		stv.add_child(UI.small("Últimas notas: " + "  ".join(form.map(func(x): return "%.1f" % float(x)))))
	if s.hist.size() > 0:
		var bs := UI.section(box, "GOLS E ASSISTÊNCIAS POR TEMPORADA")
		var last: Array = s.hist.slice(-8)
		bs.add_child(Charts.bars(last.map(func(r): return "T%d" % int(r.seas)), last.map(func(r): return int(r.g)), last.map(func(r): return int(r["as"]))))
		var hs := UI.section(box, "HISTÓRICO")
		for r in s.hist:
			hs.add_child(UI.label("T%d · %s (%s) · %dº · %d J · %d G · %d A · média %.2f%s" % [r.seas, r.club, Data.stage(r.stage).tag, r.pos, r.gm, r.g, r["as"], r.avg, "  CAMPEÃO" if r.champion else ""], UI.FS - 5))
	if s.titles.size() > 0:
		var ts := UI.section(box, "TÍTULOS")
		for t in s.titles:
			ts.add_child(UI.label("%s · temporada %d · %s" % [t.n, t.seas, t.club], UI.FS - 4, UI.GOLD))

func _big(lbl: String, val: String, col: Color) -> VBoxContainer:
	var v := UI.vbox(0)
	var n := UI.label(val, UI.FS + 10, col, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(n)
	if not Motion.reduced() and val.is_valid_int() and int(val) > 3: FX.count(n, maxf(0.0, float(val) - 14.0), float(val), "%d", 0.9)
	v.add_child(UI.label(lbl, UI.FS - 8, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
	return v
