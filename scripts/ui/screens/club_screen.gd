extends Screen
## CLUBE: clube atual, tabela, elenco vivo, rival e atalhos de transferências/finanças.

func build() -> void:
	var s := S()
	var t := Data.league_team(s.club)
	var hv := UI.section(box, "", UI.RED)
	var h := UI.hbox(14)
	h.add_child(UI.tex(Assets.crest(s.club), Vector2(130, 130)))
	var iv := UI.vbox(4)
	iv.add_child(UI.title(String(s.club).to_upper()))
	iv.add_child(UI.small("%s · %s" % [t.get("cidade", "Europa"), t.get("estadio", "Estádio")]))
	iv.add_child(UI.label("%dº lugar · %s" % [LeagueSys.position(s), Data.stage(s.stage).n], UI.FS - 2, UI.GOLD, true))
	if s.stage == "pro":
		iv.add_child(UI.small(("Contrato: %d ano(s)" % s.cy if int(s.cy) > 0 else "Contrato vencido: renove") + " · Salário %s/sem" % FinanceSys.fmt(s.sal)))
	h.add_child(iv)
	hv.add_child(h)
	var bh := UI.hbox(8)
	bh.add_child(UI.button("TRANSFERÊNCIAS" + (" (%d)" % s.offers.size() if s.offers.size() else ""), func(): main.go("transfers"), "gold" if s.offers.size() else "ghost", 76))
	bh.add_child(UI.button("FINANÇAS", func(): main.go("finances"), "ghost", 76))
	hv.add_child(bh)
	# tabela
	var tv := UI.section(box, "CLASSIFICAÇÃO · rodada %d de 14" % int(s.lg.rd))
	var tb := LeagueSys.table(s)
	for i in tb.size():
		var r: Dictionary = tb[i]
		var me: bool = r.n == s.club
		var row := UI.hbox(8)
		row.add_child(UI.label("%d" % (i + 1), UI.FS - 3, UI.GOLD if me else UI.MUTED, true))
		row.get_child(0).custom_minimum_size.x = 36
		row.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row.add_child(UI.tex(Assets.crest(r.n), Vector2(36, 36)))
		row.add_child(UI.label(r.n, UI.FS - 3, UI.GOLD if me else UI.WHITE, me))
		var pts := UI.label("%d pts · %d:%d" % [r.p, r.gf, r.ga], UI.FS - 4, UI.WHITE, me, HORIZONTAL_ALIGNMENT_RIGHT)
		row.add_child(pts)
		tv.add_child(_table_row(row, i, tb.size(), me))
	if s.has("reg") and int(s.reg.get("seas", -1)) == int(s.seas):
		var rg: Dictionary = s.reg
		var rtxt := "%s: CAMPEÃO" % RegionalSys.NAME.to_upper() if bool(rg.champ) else "%s: %d pts em %d/%d jogos (campeão faz %d)" % [RegionalSys.NAME.to_upper(), int(rg.p), int(rg.j), RegionalSys.GAMES, RegionalSys.CHAMP_PTS]
		tv.add_child(UI.badge(rtxt, UI.GOLD if bool(rg.champ) else UI.GREEN))
	if ContinentalSys.active(s):
		tv.add_child(UI.badge("COPA CONTINENTAL: vivo · %s" % ContinentalSys.phase(s), UI.BLUE))
	if s.stage == "pro" and s.cup.alive:
		tv.add_child(UI.badge("COPA NACIONAL: vivo · próxima fase %s" % Data.competitions.cup.phases[mini(int(s.cup.st), 2)], UI.GOLD))
	# diretoria
	if s.has("board"):
		var brd_b: Dictionary = s.board
		var brd_bv := UI.section(box, "DIRETORIA", UI.GOLD)
		var brd_bh := UI.hbox(14)
		brd_bh.add_child(UI.portrait(Assets.npc("pres", BoardSys.mood(s)), 110, UI.GOLD))
		var brd_bvv := UI.vbox(4)
		brd_bvv.add_child(UI.label("Presidente Augusto Lobo", UI.FS - 2, UI.WHITE, true))
		brd_bvv.add_child(UI.label("Meta: " + String(brd_b.label), UI.FS - 3, UI.GOLD, true))
		UI.stat(brd_bvv, "Confiança da diretoria", float(brd_b.conf), 100, UI.GREEN if float(brd_b.conf) >= 60 else (UI.GOLD if float(brd_b.conf) >= 40 else UI.RED))
		brd_bh.add_child(brd_bvv)
		brd_bv.add_child(brd_bh)
		if brd_b.has("last"): brd_bv.add_child(UI.small("Última avaliação: " + String(brd_b.last)))
	# artilharia
	var av := UI.section(box, "ARTILHARIA")
	var i2 := 1
	for sc in LeagueSys.top_scorers(s, 8):
		var me: bool = sc.get("me", false)
		var rvl: bool = sc.get("rival", false)
		var row3 := UI.hbox(8)
		row3.add_child(UI.label("%dº" % i2, UI.FS - 4, UI.GOLD if me else UI.MUTED, true))
		row3.get_child(0).custom_minimum_size.x = 44
		row3.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row3.add_child(UI.tex(Assets.crest(sc.c), Vector2(32, 32)))
		row3.get_child(1).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row3.add_child(UI.label(String(sc.n) + ("  (você)" if me else ("  (rival)" if rvl else "")), UI.FS - 4, UI.GOLD if me else (UI.RED if rvl else UI.WHITE), me))
		var gl := UI.disp(str(sc.g), 34, UI.GOLD if me else UI.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		gl.size_flags_horizontal = Control.SIZE_SHRINK_END
		row3.add_child(gl)
		av.add_child(row3)
		i2 += 1
	# rival
	if s.has("rv"):
		var rv: Dictionary = s.rv
		var rs := UI.section(box, "RIVAL DIRETO", UI.GOLD)
		var rh := UI.hbox(14)
		rh.add_child(UI.portrait(Assets.rival_img(int(rv.id)), 110, UI.GOLD))
		var rvv := UI.vbox(4)
		rvv.add_child(UI.label(String(rv.n).to_upper(), UI.FS, UI.WHITE, true))
		rvv.add_child(UI.small("%s · %s · %s" % [rv.titulo, rv.pos, rv.c]))
		rvv.add_child(UI.label("Gols na temporada: %d   ·   Você: %d" % [rv.g, s.season_stats.g], UI.FS - 3))
		UI.stat(rvv, "Rivalidade", rv.heat, 100, UI.RED)
		rh.add_child(rvv)
		rs.add_child(rh)
	# elenco
	var ev := UI.section(box, "ELENCO")
	var cap := LeagueSys.captain(s) if not s.get("captain", false) else {"n": String(s.n) + " (você)"}
	ev.add_child(UI.small("Capitão: %s · relação %s" % [cap.n, RelationshipSys.level(float(s.rel.captain))]))
	ev.add_child(UI.small("Toque num companheiro: conversar, treinar junto ou pedir conselho (1 por dia). Relação 80+ forma parceria e dá bônus em campo."))
	var sq: Array = s.get("squad", [])
	for idx in sq.size():
		var p: Dictionary = sq[idx]
		var n: int = idx
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", UI.sb(Color("#1d0d12") if not p.get("partner", false) else Color("#2a2208"), UI.GOLD if p.get("partner", false) else Color("#3a1a20"), 2, 12, 10))
		var mh := HBoxContainer.new()
		mh.set_anchors_preset(Control.PRESET_FULL_RECT)
		mh.offset_left = 14
		mh.offset_right = -14
		mh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nm := UI.label("#%d %s%s%s" % [p.num, p.n, "  (C)" if p.get("cap", false) else "", "  ★ PARCEIRO" if p.get("partner", false) else ""], UI.FS - 5, UI.GOLD if p.get("partner", false) else UI.WHITE, true)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mh.add_child(nm)
		var rv2 := VBoxContainer.new()
		rv2.custom_minimum_size.x = 190
		rv2.alignment = BoxContainer.ALIGNMENT_CENTER
		rv2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var inf := UI.label("%s · %d anos · OVR %d" % [POS_AB.get(p.pos, p.pos), p.age, p.ovr], 16, UI.MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
		inf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv2.add_child(inf)
		var rb := UI.bar(float(p.rel), 100, UI.GOLD if int(p.rel) >= 80 else (UI.GREEN if int(p.rel) >= 55 else UI.RED), 8)
		rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv2.add_child(rb)
		mh.add_child(rv2)
		b.add_child(mh)
		UI.press_fx(b)
		b.pressed.connect(func(): if UI.tap_ok(): _mate(n))
		ev.add_child(b)
	var you := UI.label("#%d %s (você) · %s · OVR %d" % [s.num, s.nick, s.pos, PlayerLogic.ovr(s)], UI.FS - 3, UI.GOLD, true)
	ev.add_child(you)

const POS_AB := {"Goleiro": "GOL", "Zagueiro": "ZAG", "Lateral": "LAT", "Volante": "VOL", "Meia": "MEI", "Atacante": "ATA", "Ponta": "PON"}

func _mate(i: int) -> void:
	var s := S()
	var p: Dictionary = s.squad[i]
	var first := String(p.n).get_slice(" ", 0)
	if not RelationshipSys.can_talk(s):
		main.toast("Você já passou um tempo com um companheiro hoje", "info")
		return
	var opts := [{"t": "Conversar no vestiário", "style": "ghost", "cb": func(): _do_mate(i, "conversa")},
		{"t": "Treinar junto (−8 energia)", "style": "ghost", "cb": func(): _do_mate(i, "treino")}]
	if int(p.age) >= 26 or p.get("cap", false):
		opts.append({"t": "Pedir conselho", "style": "ghost", "cb": func(): _do_mate(i, "conselho")})
	opts.append({"t": "Agora não", "style": "ghost"})
	# v19.3: companheiro sem arte própria mostra o escudo do clube (antes aparecia a foto do
	# vestiário no lugar do rosto); o capitão continua com o retrato dele.
	main.modal("%s · %s" % [first.to_upper(), p.pos], "%d anos · OVR %d\nRelação %d/100 (%s)" % [p.age, p.ovr, p.rel, RelationshipSys.level(float(p.rel))], opts, Assets.npc("cap", "sorrindo") if p.get("cap", false) else Assets.crest(String(s.club)))

func _do_mate(i: int, kind: String) -> void:
	var r := RelationshipSys.mate_action(S(), i, kind)
	GameManager.save_now()
	GameManager.changed()
	main.result(r, refresh)

## Linha da classificação (v16.2): faixa zebrada, marca de zona à esquerda (verde = G-4,
## vermelha = últimos dois) e a linha do seu time em vidro dourado com brilho.
func _table_row(row: Control, i: int, n: int, me: bool) -> Control:
	var zone := UI.GREEN if i < 4 else (UI.RED if i >= n - 2 and n > 6 else Color(0, 0, 0, 0))
	var bg := Color(UI.GOLD, 0.13) if me else (Color(1, 1, 1, 0.035) if i % 2 == 0 else Color(0, 0, 0, 0))
	var st := UI.sb(bg, Color(UI.GOLD, 0.75) if me else Color(0, 0, 0, 0), 2 if me else 0, 10, 8)
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	st.border_width_left = 6
	st.border_color = zone if zone.a > 0 and not me else st.border_color
	if not me and zone.a == 0: st.border_width_left = 0
	if me:
		st.border_color = UI.GOLD
		st.shadow_color = Color(UI.GOLD, 0.25)
		st.shadow_size = 8
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", st)
	p.add_child(row)
	if me and not Motion.reduced(): UI.when_ready(p, func(): Motion.shine_once(p, 0.5, 10.0))
	return p

