extends Screen
## Telas secundárias (MAIS, Calendário, Notícias, Conquistas, Vida, Relações, Transferências,
## Finanças, Configurações, Guia do Hugo). Uma classe, um modo por cena -> sem telas empilhadas.

@export var mode := "more"
var neg_idx := -1
var neg_ask := 0
var neg_y := 3

func build() -> void:
	match mode:
		"more": _more()
		"news": _news()
		"achievements": _achievements()
		"relationships": _relationships()
		"transfers": _transfers()
		"finances": _finances()
		"settings": _settings()
		"hugo": _hugo()
		"hof": _hof()
		"season": _season()
		"legacy": _legacy()
		"social": _social()
		"medical": _medical()
		"notifs": _notifs()

# ---------- MAIS ----------
func _more() -> void:
	var s := S()
	header("MAIS")
	var su := Studio.unread()
	var md := MissionSys.list(s, "disponivel").size()
	var items := [["studio", "Central Oficial" + (" (%d nova%s)" % [su, "s" if su > 1 else ""] if su > 0 else ""), "Novidades da HUGO GAME STUDIO e comunidade", ""],
		["missions", "Missões" + (" (%d nova%s)" % [md, "s" if md > 1 else ""] if md > 0 else ""), "%d ativa(s) · metas, desafio do treinador e diretoria" % MissionSys.list(s, "ativa").size(), "alvo"],
		["calendar", "Calendário", "Todos os dias da temporada", "calendario"],
		["news", "Notícias" + (" (%d novas)" % NewsSys.unread(s) if NewsSys.unread(s) else ""), "O que falam de você", "jornal1"],
		["life", "Vida", "Namoro, família, casa, garagem e investimentos", "coracao"],
		["relationships", "Relações", "Técnico, elenco, empresário...", "aperto_mao"],
		["transfers", "Transferências" + (" (%d)" % s.offers.size() if s.offers.size() else ""), "Propostas, contrato e empresário", "troca"],
		["finances", "Finanças", "Patrimônio, fluxo da semana e estilo de vida", "moedas"],
		["social", "Rede social", "%s seguidores" % _fol(s.soc.fol), "coracoes"],
		["achievements", "Conquistas", "%d desbloqueadas" % s.ach.size(), "selo_taca"],
		["hof", "Hall da Fama", "Títulos, temporadas e recordes", "selo_coroa"],
		["inventory", "Inventário e Loja", "Chuteiras, caneleiras, acessórios e bônus", "diamante"],
		["world", "Clubes do Mundo", "%d clubes reais de %d países" % [WorldDB.count(), WorldDB.countries().size()], "selo_estrela"],
		["hugo", "Guia do Hugo", "Reveja qualquer explicação", ""],
		["settings", "Configurações", "Volume, dicas e save", ""]]
	var accent := {"studio": UI.RED, "missions": UI.GOLD, "calendar": UI.BLUE, "news": Color("#d8c8cc"), "life": Color("#ff5f7a"), "relationships": UI.GOLD,
		"transfers": UI.BLUE, "finances": UI.GREEN, "social": Color("#ff5f7a"), "achievements": UI.GOLD, "hof": UI.GOLD, "world": UI.BLUE, "inventory": UI.GOLD,
		"hugo": UI.RED, "settings": UI.MUTED}
	for it in items:
		var id: String = it[0]
		var ic: Texture2D = Assets.lib_icon(it[3]) if it[3] != "" else (Assets.hugo("feliz") if id == "hugo" else (Assets.life_icon("ic_comunicado") if id == "studio" else Assets.icon("engrenagem")))
		box.add_child(UI.nav_row(it[1], it[2], func(): main.go(id), accent.get(id, UI.GOLD), ic))
	if LegacySys.can_retire(s):
		box.add_child(UI.button("ENCERRAR A CARREIRA", func():
			main.modal("Pendurar as chuteiras?", "Você tem %d anos. A carreira termina e o seu legado é calculado. Isso não pode ser desfeito." % s.age, [
				{"t": "ENCERRAR CARREIRA", "cb": func():
					# o fim merece cerimônia: jogo de despedida antes do legado
					Farewell.play(main, s, func(): main.go("legacy"))},
				{"t": "CONTINUAR JOGANDO", "style": "ghost"}]), "ghost"))
	if s.get("retired", false):
		box.add_child(UI.button("VER MEU LEGADO", func(): main.go("legacy"), "gold"))
	box.add_child(UI.button("SALVAR E VOLTAR AO MENU", func():
		GameManager.close_career()
		main.show_menu(), "ghost"))

## Legado fora de campo + o que vem depois dos gramados (escolha do caminho).
func _after_football(s: Dictionary) -> void:
	VidaSys.ensure(s)
	var lf := UI.section(box, "LEGADO FORA DE CAMPO", Color("#ff5f7a"))
	if LoveSys.has_partner(s):
		var gid := LoveSys.partner_id(s)
		var h := UI.hbox(10)
		h.add_child(UI.portrait(Assets.girl(gid, "apaixonada" if String(s.love.stage) == "casado" else "feliz"), 84, Color("#ff5f7a")))
		h.add_child(UI.label("%s ao seu lado · %s" % [LoveSys.name_of(s, gid), LoveSys.stage_label(s, gid)], UI.FS - 2, Color.WHITE, true))
		lf.add_child(h)
	var kids: Array = s.vida.kids
	if not kids.is_empty():
		var kg := GridContainer.new()
		kg.columns = 2
		kg.add_theme_constant_override("h_separation", 12)
		kg.add_theme_constant_override("v_separation", 8)
		for k in kids:
			var kh := UI.hbox(8)
			kh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kh.add_child(UI.portrait(Assets.life_icon(VidaSys.kid_icon(s, k)), 64, UI.GOLD))
			var kv := UI.vbox(0)
			kv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kv.alignment = BoxContainer.ALIGNMENT_CENTER
			kv.add_child(UI.label(String(k.n), UI.FS - 2, Color.WHITE, true))
			var ka := VidaSys.kid_age(s, k)
			kv.add_child(UI.small("%s · %s" % [VidaSys.kid_stage_name(ka), "menos de 1 ano" if ka < 1 else ("1 ano" if ka == 1 else "%d anos" % ka)]))
			kh.add_child(kv)
			kg.add_child(kh)
		lf.add_child(kg)
	var rp := VidaSys.retirement_plan(s)
	lf.add_child(UI.label("Patrimônio %s · %d imóvel(is) · %d veículo(s)" % [FinanceSys.fmt(float(rp.net)), (s.vida.homes as Array).size(), (s.vida.cars as Array).size()], UI.FS - 3, UI.GOLD, true))
	var yrs := float(rp.years)
	lf.add_child(UI.small("Renda passiva de %s por semana. %s" % [FinanceSys.fmt(float(rp.passive)), "A família vive tranquila para sempre." if yrs >= 999 else ("O patrimônio sustenta a família pelo resto da vida." if yrs >= 60 else "O dinheiro sustenta a família por cerca de %d anos." % int(yrs))]))
	var ps := UI.section(box, "DEPOIS DOS GRAMADOS", UI.GOLD)
	var chosen := String(s.get("legacy", {}).get("path", ""))
	if chosen != "":
		for p in VidaSys.post_paths(s):
			if String(p.id) == chosen:
				ps.add_child(UI.disp(String(p.n).to_upper(), 44, UI.GOLD))
				ps.add_child(UI.label(String(p.d), UI.FS - 2, Color.WHITE))
		return
	ps.add_child(UI.small("Escolha o próximo capítulo. Alguns caminhos pedem currículo, fama ou patrimônio."))
	for p in VidaSys.post_paths(s):
		var pid: String = p.id
		var ob := UI.option(String(p.n), String(p.d) if p.ok else "Requer %s" % p.need, func():
			var r := VidaSys.choose_path(s, pid)
			if not r.is_empty():
				GameManager.save_now()
				main.result(r, refresh), UI.GOLD if p.ok else UI.MUTED)
		ob.disabled = not p.ok
		ps.add_child(ob)

# ---------- Notícias ----------
func _news() -> void:
	var s := S()
	back_button("more")
	var ban := UI.tex(Assets.tex("res://assets/news2/banner.webp"), Vector2(0, 160), true)
	ban.clip_contents = true
	box.add_child(ban)
	if s.news.is_empty():
		box.add_child(UI.small("Ainda não há notícias."))
		return
	box.add_child(UI.strip("MANCHETE DO DIA"))
	var hi := NewsSys.headline(s)
	var fp := Newspaper.front(s.news[hi], s)
	box.add_child(fp)
	Newspaper.flip_in(self, fp)
	box.add_child(UI.strip("ÚLTIMAS NOTÍCIAS"))
	var k := 0
	for idx in mini(s.news.size(), 40):
		if idx == hi: continue
		var n: Dictionary = s.news[idx]
		var r := Newspaper.row(n, s)
		box.add_child(r)
		if k < 8: FX.slide_in(r, 0.5 + 0.05 * k)
		k += 1
	NewsSys.mark_read(s)
	GameManager.changed()

# ---------- Conquistas ----------
func _achievements() -> void:
	var s := S()
	back_button("more")
	header("CONQUISTAS", "%d de %d desbloqueadas" % [s.ach.size(), Data.achievements.size()])
	var got := {}
	for a in s.ach: got[a.id] = a
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(g)
	# v23.0: as medalhas entram aos poucos (as 3 primeiras linhas na hora, depois uma linha por quadro), sem travar a abertura
	var idx := [0]
	var mk := func(a):
		var k: int = idx[0]
		idx[0] += 1
		var on := got.has(a.id)
		var cell := UI.vbox(4)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UI.tex(Assets.tex(a.get("badge", "res://assets/lib/icones/selo_taca.webp")), Vector2(0, 150))
		if not on: b.modulate = Color(0.28, 0.25, 0.27, 0.85)
		cell.add_child(b)
		var nl := UI.label(a.n, 18, UI.GOLD if on else UI.MUTED, on, HORIZONTAL_ALIGNMENT_CENTER)
		cell.add_child(nl)
		if on:
			cell.add_child(UI.label("T%d" % int(got[a.id].seas), 15, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
			UI.when_ready(b, func(): FX.breathe(b, 0.02, 1.4 + 0.1 * (k % 5)))
		else:
			cell.add_child(UI.bar(AchievementSys.progress(s, a) * 100, 100, UI.GOLD, 8))
		return cell
	lazy_list(Data.achievements, mk, g, 9, 3)

# ---------- Vida ----------
# ---------- Relações ----------
func _relationships() -> void:
	var s := S()
	back_button("more")
	hero_header("vestiario", "Relações", "Cada mudança mostra o motivo.")
	var imgs := {"coach": Assets.npc("coach", "neutro"), "captain": Assets.npc("cap", "neutro"), "team": Assets.bg("vestiario"),
		"agent": Assets.npc("agent", "neutro"), "family": Assets.bg("casa_familia"), "love": DayPanel.speaker_img(s, {"sp": "gf"}), "pop": Assets.bg("jogo")}
	for who in RelationshipSys.WHO:
		if who == "love" and not s.life.rel: continue
		if who == "agent" and not s.agent: continue
		var val := RelationshipSys.value(s, who)
		var c := UI.card()
		var h := UI.hbox(12)
		h.add_child(UI.portrait(imgs[who], 86, UI.RED))
		var v := UI.vbox(4)
		UI.stat(v, "%s · %s" % [RelationshipSys.WHO[who], RelationshipSys.level_for(who, val)], val, 100, UI.BLUE if who == "pop" else (UI.GREEN if val >= 65 else (UI.GOLD if val >= 40 else UI.RED)))
		for l in s.rel_log:
			if l.who == who:
				v.add_child(UI.small("%s%s · %s" % ["+" if float(l.v) > 0 else "", str(l.v), l.ctx]))
				break
		h.add_child(v)
		c.add_child(h)
		box.add_child(c)
	var lv := UI.section(box, "ÚLTIMAS MUDANÇAS")
	for l in s.rel_log.slice(0, 15):
		lv.add_child(UI.label("%s %s%s · %s" % [RelationshipSys.WHO.get(l.who, l.who), "+" if float(l.v) > 0 else "", str(l.v), l.ctx], UI.FS - 5, UI.GREEN if float(l.v) > 0 else UI.RED))

# ---------- Transferências ----------
func _transfers() -> void:
	var s := S()
	if neg_idx >= 0 and neg_idx < s.offers.size():
		_negotiation(s)
		return
	neg_idx = -1
	back_button("club")
	hero_header("mercado", "Transferências", "Valor de mercado " + FinanceSys.fmt(PlayerLogic.market_value(s)))
	var iv := UI.section(box, "SUA SITUAÇÃO")
	iv.add_child(UI.label("Valor de mercado: " + FinanceSys.fmt(PlayerLogic.market_value(s)), UI.FS - 1, UI.GOLD, true))
	if s.stage == "pro":
		iv.add_child(UI.small(("Contrato com o %s: %d ano(s)" % [s.club, s.cy] if int(s.cy) > 0 else "Contrato com o %s vencido: renove" % s.club) + " · %s por semana" % FinanceSys.fmt(s.sal)))
	else:
		iv.add_child(UI.small("Na base o clube não negocia. Propostas chegam quando você subir ao profissional."))
	var av := UI.section(box, "EMPRESÁRIO")
	var ah := UI.hbox(12)
	ah.add_child(UI.portrait(Assets.npc("agent", "sorrindo" if s.agent else "pensativo"), 96, UI.GOLD))
	if s.agent:
		ah.add_child(UI.label("Seu empresário fica com 10% do salário, aumenta propostas em 10% e ajuda na negociação.", UI.FS - 3))
		av.add_child(ah)
		av.add_child(UI.button("DISPENSAR EMPRESÁRIO", func():
			s.agent = false
			GameManager.save_now()
			refresh(), "ghost", 70))
	else:
		ah.add_child(UI.label("\"Com um empresário, você ganha mais e negocia melhor. Fico com 10%.\"", UI.FS - 3))
		av.add_child(ah)
		av.add_child(UI.button("CONTRATAR EMPRESÁRIO", func():
			s.agent = true
			RelationshipSys.change(s, "agent", 10, "Contratou o empresário")
			GameManager.save_now()
			refresh(), "gold", 76))
	var ov := UI.section(box, "PROPOSTAS (%d)" % s.offers.size(), UI.BLUE)
	if s.offers.is_empty():
		ov.add_child(UI.small("Nenhuma proposta agora. Jogue bem: elas chegam no meio e no fim da temporada."))
	for i in s.offers.size():
		var of: Dictionary = s.offers[i]
		var n: int = i
		var c := UI.card(UI.BLUE)
		var v := UI.vbox(8)
		var h := UI.hbox(12)
		h.add_child(UI.tex(Assets.crest(of.club), Vector2(84, 84)))
		var tv := UI.vbox(2)
		tv.add_child(UI.label(("RENOVAÇÃO · " if of.get("renew", false) else ("INTERNACIONAL · " if of.intl else "")) + String(of.club), UI.FS, UI.WHITE, true))
		tv.add_child(UI.small("%s por semana · %d anos · força %d · expira em %d dia(s)" % [FinanceSys.fmt(of.sal), of.y, of.s, maxi(0, int(of.exp) - int(s.day))]))
		h.add_child(tv)
		v.add_child(h)
		var bh := UI.hbox(8)
		bh.add_child(UI.button("ACEITAR", func(): _accept(n), "green", 72))
		bh.add_child(UI.button("NEGOCIAR" if not of.get("agreed", false) else "ACORDO FECHADO", func():
			neg_idx = n
			neg_ask = int(of.sal)
			neg_y = int(of.y)
			refresh(), "ghost", 72))
		bh.add_child(UI.button("RECUSAR", func():
			TransferSys.refuse(s, n)
			GameManager.save_now()
			GameManager.changed()
			refresh(), "ghost", 72))
		v.add_child(bh)
		c.add_child(v)
		ov.add_child(c)

# ---------- mesa de negociação ----------
func _negotiation(s: Dictionary) -> void:
	var of: Dictionary = s.offers[neg_idx]
	if not of.has("base"): of.base = int(of.sal)
	if not of.has("rounds"): of.rounds = 3
	var back := UI.button("VOLTAR ÀS PROPOSTAS", func():
		neg_idx = -1
		refresh(), "ghost", 70)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 320
	box.add_child(back)
	var hc := UI.card(UI.BLUE, Color("#0c1220"))
	var hh := UI.hbox(14)
	hh.add_child(UI.tex(Assets.crest(of.club), Vector2(110, 110)))
	var hv := UI.vbox(2)
	hv.add_child(UI.disp("MESA DE NEGOCIAÇÃO", 40, UI.WHITE))
	hv.add_child(UI.label(String(of.club) + ("  ·  renovação" if of.get("renew", false) else ""), UI.FS - 2, UI.GOLD, true))
	hv.add_child(UI.small("Proposta atual: %s/sem · %d anos · %d rodada(s) de conversa" % [FinanceSys.fmt(of.sal), of.y, of.rounds]))
	hh.add_child(hv)
	hc.add_child(hh)
	box.add_child(hc)
	if of.get("agreed", false):
		var ac := UI.section(box, "ACORDO FECHADO", UI.GREEN)
		ac.add_child(UI.disp("%s / SEMANA · %d ANOS" % [FinanceSys.fmt(of.sal), of.y], 44, UI.GREEN))
		ac.add_child(UI.button("ASSINAR CONTRATO", func(): _accept(neg_idx), "green", 96))
		return
	var v := UI.section(box, "SUA PROPOSTA")
	var lo := int(of.base)
	var hi := int(lo * 1.6)
	var al := UI.disp("%s / semana" % FinanceSys.fmt(neg_ask), 56, UI.GOLD)
	v.add_child(al)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = 10
	sl.value = clampi(neg_ask, lo, hi)
	sl.custom_minimum_size.y = 64
	v.add_child(sl)
	var marks := UI.hbox(0)
	marks.add_child(UI.label("oferta " + FinanceSys.fmt(lo), 16, UI.MUTED))
	marks.add_child(UI.label(FinanceSys.fmt(hi), 16, UI.MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(marks)
	v.add_child(UI.label("Duração do contrato", UI.FS - 3, UI.MUTED, true))
	var yh := UI.hbox(8)
	for y in range(1, 6):
		var yy: int = y
		yh.add_child(UI.chip("%d ano%s" % [y, "s" if y > 1 else ""], y == neg_y, func():
			neg_y = yy
			refresh()))
	v.add_child(yh)
	var cv := UI.section(box, "CHANCE DE O CLUBE ACEITAR")
	var p := TransferSys.accept_chance(s, of, neg_ask, neg_y)
	var pl := UI.disp("%d%%" % int(p * 100), 72, UI.GREEN if p >= 0.6 else (UI.GOLD if p >= 0.35 else UI.RED), HORIZONTAL_ALIGNMENT_CENTER)
	cv.add_child(pl)
	var pb := UI.bar(p * 100, 100, UI.GREEN if p >= 0.6 else (UI.GOLD if p >= 0.35 else UI.RED), 16)
	cv.add_child(pb)
	cv.add_child(UI.small("Pedir muito acima do teto do clube derruba a chance. %s" % ("Seu empresário ajuda (+10%% no teto)." if s.agent else "Um empresário aumentaria o teto do clube.")))
	sl.value_changed.connect(func(x: float):
		neg_ask = int(x)
		al.text = "%s / semana" % FinanceSys.fmt(neg_ask)
		var q := TransferSys.accept_chance(s, of, neg_ask, neg_y)
		pl.text = "%d%%" % int(q * 100)
		var c2 := UI.GREEN if q >= 0.6 else (UI.GOLD if q >= 0.35 else UI.RED)
		pl.add_theme_color_override("font_color", c2)
		pb.value = q * 100
		pb.add_theme_stylebox_override("fill", UI.bar_fill(c2)))
	box.add_child(UI.button("ENVIAR PROPOSTA", func():
		var r := TransferSys.propose(s, neg_idx, neg_ask, neg_y)
		GameManager.save_now()
		GameManager.changed()
		if r.get("gone", false): neg_idx = -1
		elif r.get("counter", false): neg_ask = int(s.offers[neg_idx].sal)
		AudioManager.sfx("ok" if r.ok else "bad")
		main.modal("ACORDO!" if r.ok else ("CONTRAPROPOSTA" if r.get("counter", false) else "RESPOSTA DO CLUBE"), r.t, [], Assets.npc("agent", "sorrindo" if r.ok else "pensativo"), {}, UI.GREEN if r.ok else UI.GOLD)
		refresh(), "gold", 96))

func _accept(i: int) -> void:
	var s := S()
	var of: Dictionary = s.offers[i]
	main.modal("Confirmar?", "%s: %s por semana, %d anos." % [of.club, FinanceSys.fmt(of.sal), of.y], [
		{"t": "ASSINAR", "cb": func():
			neg_idx = -1
			var renew: bool = of.get("renew", false)
			var r := TransferSys.accept(s, i)
			GameManager.save_now()
			GameManager.changed()
			AudioManager.sfx("level")
			# v19.9: clube novo ganha a cena de apresentação, com o herói no uniforme novo
			if not renew and not Motion.reduced():
				await GoalScene.play_end(main.overlay, "apresentacao", {"club": String(s.club), "hero": String(s.hero),
					"cols": Data.team_colors(String(s.club)), "years": int(of.y), "num": int(s.get("num", 10))})
			main.result({"title": "Contrato assinado!", "text": r.t, "expr": "comemorando", "fx": {}}, func(): main.go("club"))},
		{"t": "CANCELAR", "style": "ghost"}], Assets.crest(of.club))

# ---------- Finanças ----------
## Finanças agora vivem na tela VIDA (aba Finanças): uma fonte só, sem tela duplicada.
func _finances() -> void:
	main.set_meta("life_tab", "financas")
	main.go("life")

# ---------- Configurações ----------
func _settings() -> void:
	var st: Dictionary = SaveManager.settings
	back_button("more")
	header("CONFIGURAÇÕES")
	var av := UI.section(box, "ÁUDIO")
	# v27.4: SILENCIAR TUDO (um toque cala o jogo; os volumes abaixo ficam guardados)
	var muted := bool(st.get("mute_all", false))
	av.add_child(UI.button("SOM DESLIGADO · TOCAR PARA LIGAR" if muted else "SILENCIAR TUDO", func():
		AudioManager.set_mute_all(not bool(SaveManager.settings.get("mute_all", false)))
		refresh(), "ghost" if not muted else "primary", 72))
	for p in [["master", "Geral"], ["music", "Música"], ["sfx", "Efeitos"], ["voice", "Voz"], ["ambient", "Ambiente (torcida)"]]:
		var key: String = p[0]
		var name: String = p[1]
		var lb := UI.label("%s · %d%%" % [name, int(round(float(st.get(key, 1.0)) * 100))], UI.FS - 3, UI.MUTED)
		av.add_child(lb)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 1
		sl.step = 0.05
		sl.value = float(st.get(key, 1.0))
		sl.custom_minimum_size.y = 56
		sl.value_changed.connect(func(x):
			AudioManager.set_volume(key, x)
			lb.text = "%s · %d%%" % [name, int(round(x * 100))])
		av.add_child(sl)
	var tv := UI.section(box, "TAMANHO DO TEXTO")
	tv.add_child(UI.small("Letras maiores ou menores em todo o jogo, sem cortar a tela. Vale na hora."))
	var th := UI.hbox(8)
	for v in [0.9, 1.0, 1.15, 1.3]:
		var val: float = v
		th.add_child(UI.chip("%d%%" % int(round(val * 100)), is_equal_approx(float(st.get("ui_scale", 1.0)), val), func():
			st.ui_scale = val
			SaveManager.save_settings()
			main.apply_ui_scale()))
	tv.add_child(th)
	var mv := UI.section(box, "VELOCIDADE DA PARTIDA")
	mv.add_child(UI.small("Ritmo do relógio e do jogo corrido entre os seus lances."))
	var mh := UI.hbox(8)
	for opt in [["Normal", 1.0], ["Rápida", 1.6], ["Turbo", 2.5]]:
		var mval: float = opt[1]
		mh.add_child(UI.chip(String(opt[0]), is_equal_approx(float(st.get("match_speed", 1.0)), mval), func():
			st.match_speed = mval
			SaveManager.save_settings()
			refresh()))
	mv.add_child(mh)
	# v26.9: tempo de leitura das frases, separado da velocidade da partida
	var rv := UI.section(box, "LEITURA DA NARRAÇÃO")
	rv.add_child(UI.small("Quanto tempo cada frase fica na tela. Não muda o resultado nem a velocidade do jogo."))
	var rh := UI.hbox(8)
	for ropt in [["Lenta", "lenta"], ["Normal", "normal"], ["Rápida", "rapida"]]:
		var rval: String = ropt[1]
		rh.add_child(UI.chip(String(ropt[0]), String(st.get("narr_read", "normal")) == rval, func():
			st.narr_read = rval
			SaveManager.save_settings()
			refresh()))
	rv.add_child(rh)
	if GameManager.has_career():
		var dfs := UI.section(box, "DIFICULDADE DA CARREIRA", UI.GOLD)
		var gs: Dictionary = GameManager.s
		dfs.add_child(UI.small(String(Difficulty.LEVELS[Difficulty.id_of(gs)].d)))
		var dh := UI.hbox(8)
		for did in Difficulty.ORDER:
			var dsel: String = did
			dh.add_child(UI.chip(String(Difficulty.LEVELS[did].n), Difficulty.id_of(gs) == did, func():
				if dsel == Difficulty.id_of(gs): return
				main.modal("Mudar para %s?" % Difficulty.LEVELS[dsel].n, "%s\n\nVale a partir do próximo jogo e a troca fica registrada no seu legado." % Difficulty.LEVELS[dsel].d, [
					{"t": "MUDAR", "cb": func():
						Difficulty.set_level(gs, dsel)
						GameManager.save_now()
						main.toast("Dificuldade: " + Difficulty.name_of(gs), "ok")
						refresh()},
					{"t": "CANCELAR", "style": "ghost"}])))
		dfs.add_child(dh)
	var an := UI.section(box, "ANIMAÇÕES")
	an.add_child(UI.small("Completas: transições de transmissão, luzes e brilhos. Reduzidas: movimento mínimo, sem tremor de tela (mais confortável e leve)."))
	var ah := UI.hbox(8)
	for opt in [["Completas", "full"], ["Reduzidas", "reduced"]]:
		var aval: String = opt[1]
		ah.add_child(UI.chip(String(opt[0]), String(st.get("anim", "full")) == aval, func():
			st.anim = aval
			SaveManager.save_settings()
			main.toast("Animações " + ("completas" if aval == "full" else "reduzidas"), "info")
			refresh()))
	an.add_child(ah)
	# v22.5: HUB 2.0 (interface imersiva) ou a interface anterior; tela cheia do Android
	var iv := UI.section(box, "INTERFACE")
	iv.add_child(UI.small("HUB 2.0: o INÍCIO vira o centro da carreira e as atividades ocupam a tela inteira (sem a barra de baixo). Clássica: a interface anterior, com a barra em todas as telas."))
	var ih := UI.hbox(8)
	for opt in [["HUB 2.0", "hub2"], ["CLÁSSICA", "classico"]]:
		var ival: String = opt[1]
		ih.add_child(UI.chip(String(opt[0]), String(st.get("ui_hub", "hub2")) == ival, func():
			st.ui_hub = ival
			SaveManager.save_settings()
			if main and main.has_method("relayout"): main.relayout()
			main.toast("Interface " + ("HUB 2.0" if ival == "hub2" else "clássica"), "info")
			refresh()))
	iv.add_child(ih)
	# v22.9: criador da NOVA CARREIRA (editor 3D novo ou a escolha clássica dos 5 heróis)
	iv.add_child(UI.small("Criador de jogador: EDITOR 3D monta o seu jogador do zero (cabelo, rosto, corpo, uniforme). CLÁSSICO: escolher um dos 5 heróis prontos."))
	var cr := UI.hbox(8)
	for opt in [["EDITOR 3D", "editor"], ["CLÁSSICO", "classico"]]:
		var cval: String = opt[1]
		cr.add_child(UI.chip(String(opt[0]), String(st.get("creator", "editor")) == cval, func():
			st.creator = cval
			SaveManager.save_settings()
			main.toast("Criador de jogador: " + ("editor 3D" if cval == "editor" else "clássico"), "info")
			refresh()))
	iv.add_child(cr)
	# v23.1: tela de carregamento (3D nova ou a anterior)
	iv.add_child(UI.small("Tela de carregamento: 3D mostra o jogador no estádio enquanto o jogo carrega. ANTERIOR: a tela 2D de antes."))
	var lr := UI.hbox(8)
	for opt in [["3D", "3d"], ["ANTERIOR", "classico"]]:
		var lval: String = opt[1]
		lr.add_child(UI.chip(String(opt[0]), String(st.get("loading", "3d")) == lval, func():
			st.loading = lval
			SaveManager.save_settings()
			main.toast("Tela de carregamento: " + ("3D" if lval == "3d" else "anterior"), "info")
			refresh()))
	iv.add_child(lr)
	# v23.2: menu principal (o novo da referência ou o anterior)
	iv.add_child(UI.small("Menu principal: NOVO mostra o jogador 3D no estádio com os botões grandes. ANTERIOR: o menu de antes."))
	var mr := UI.hbox(8)
	for opt in [["NOVO", "novo"], ["ANTERIOR", "classico"]]:
		var mval: String = opt[1]
		mr.add_child(UI.chip(String(opt[0]), String(st.get("menu", "novo")) == mval, func():
			st.menu = mval
			SaveManager.save_settings()
			main.toast("Menu principal: " + ("novo" if mval == "novo" else "anterior"), "info")
			refresh()))
	iv.add_child(mr)
	if OS.get_name() == "Android" or OS.has_feature("editor") or OS.has_feature("pc"):
		var afs := ImmersiveMode.android_bars_mode()
		iv.add_child(UI.chip("Barras do Android: " + ("SEMPRE OCULTAS" if afs == "sempre" else "SÓ OCULTAS NAS ATIVIDADES"), afs == "sempre", func():
			st.android_fs = "atividades" if ImmersiveMode.android_bars_mode() == "sempre" else "sempre"
			SaveManager.save_settings()
			if main and main.get("imm"): ImmersiveMode.apply_system_bars(main.imm.profile)
			refresh()))
	var gv := UI.section(box, "JOGO")
	gv.add_child(UI.chip("Dicas do Hugo: " + ("LIGADAS" if st.hugo_tips else "DESLIGADAS"), st.hugo_tips, func():
		st.hugo_tips = not st.hugo_tips
		SaveManager.save_settings()
		refresh()))
	gv.add_child(UI.chip("Vibração: " + ("LIGADA" if st.vibrate else "DESLIGADA"), st.vibrate, func():
		st.vibrate = not st.vibrate
		SaveManager.save_settings()
		refresh()))
	gv.add_child(UI.chip("Lances em 3D na partida: " + ("LIGADOS" if st.get("lance3d", true) else "DESLIGADOS (minicampo)"), st.get("lance3d", true), func():
		st.lance3d = not st.get("lance3d", true)
		SaveManager.save_settings()
		refresh()))
	# v22.3: como a finalização 3D funciona (só aparecem com os lances 3D ligados)
	if st.get("lance3d", true):
		var cm := P3DMatchBridge.control_mode()
		var ctxt := {"deslizar": "DESLIZAR O DEDO", "toque": "TOCAR NO CANTO (simplificado)", "assistir": "SÓ ASSISTIR"}
		gv.add_child(UI.chip("Chute em 3D: " + String(ctxt[cm]), cm != "assistir", func():
			st.lance3d_ctrl = {"deslizar": "toque", "toque": "assistir", "assistir": "deslizar"}[P3DMatchBridge.control_mode()]
			SaveManager.save_settings()
			refresh()))
		# v22.4 (Fase 03): passes e dribles em 3D (por padrão só os lances importantes)
		var pmv := P3DPlayBridge.play_mode()
		var ptxt := {"importantes": "SÓ OS IMPORTANTES", "sempre": "TODOS", "nunca": "NENHUM (minicampo)"}
		gv.add_child(UI.chip("Passes e dribles em 3D: " + String(ptxt[pmv]), pmv != "nunca", func():
			st.lance3d_play = {"importantes": "sempre", "sempre": "nunca", "nunca": "importantes"}[P3DPlayBridge.play_mode()]
			SaveManager.save_settings()
			refresh()))
		gv.add_child(UI.chip("Cinemáticas do lance 3D: " + ("LIGADAS" if st.get("lance3d_cine", true) else "CURTAS (sem câmera lenta)"), st.get("lance3d_cine", true), func():
			st.lance3d_cine = not st.get("lance3d_cine", true)
			SaveManager.save_settings()
			refresh()))
		var fxv := float(st.get("lance3d_fx", 1.0))
		gv.add_child(UI.chip("Efeitos do lance 3D: " + ("NORMAIS" if fxv >= 0.99 else ("BAIXOS" if fxv > 0.01 else "DESLIGADOS")), fxv > 0.01, func():
			var cur := float(st.get("lance3d_fx", 1.0))
			st.lance3d_fx = 0.5 if cur >= 0.99 else (0.0 if cur > 0.01 else 1.0)
			SaveManager.save_settings()
			refresh()))
		var qv := String(st.get("lance3d_q", "auto"))
		gv.add_child(UI.chip("Qualidade do 3D: " + String(Lance3D.QUALITY_TXT.get(qv, "AUTOMÁTICA")), qv != "economico", func():
			st.lance3d_q = Lance3D.next_quality(String(st.get("lance3d_q", "auto")))
			SaveManager.save_settings()
			refresh()))
	gv.add_child(UI.chip("Treino individual: " + ("INTERATIVO (minigame)" if st.get("drill_play", true) else "SIMULADO"), st.get("drill_play", true), func():
		st.drill_play = not st.get("drill_play", true)
		SaveManager.save_settings()
		refresh()))
	gv.add_child(UI.chip("Desgaste de equipamentos: " + ("LIGADO (moderado)" if st.get("equip_wear", true) else "DESLIGADO"), st.get("equip_wear", true), func():
		st.equip_wear = not st.get("equip_wear", true)
		SaveManager.save_settings()
		refresh()))
	gv.add_child(UI.chip("Luzes animadas no fundo: " + ("LIGADAS" if st.get("bg_fx", true) else "DESLIGADAS (economiza bateria)"), st.get("bg_fx", true), func():
		st.bg_fx = not st.get("bg_fx", true)
		SaveManager.save_settings()
		main.toast("Vale ao reabrir o jogo", "info")
		refresh()))
	_notif_settings()
	gv.add_child(UI.button("REVER TUTORIAL DO HUGO", func():
		st.hugo_seen = {}
		st.hugo_tips = true
		SaveManager.save_settings()
		main.toast("Tutorial reativado", "ok"), "ghost", 70))
	if GameManager.has_career(): gv.add_child(UI.button("SALVAR AGORA", func():
		main.toast("Carreira salva" if GameManager.save_now() else "Falha ao salvar", "ok"), "ghost", 70))
	box.add_child(UI.small("Rumo ao Estrelato %s · Hugo Game Studio · Godot %s" % [ProjectSettings.get_setting("application/config/version"), Engine.get_version_info().string]))

# ---------- Guia do Hugo ----------
func _hugo() -> void:
	back_button("more")
	var h := UI.hbox(14)
	h.add_child(UI.portrait(Assets.hugo("explicando"), 130, UI.GOLD))
	h.add_child(UI.label("Fala! Sou o Hugo. Escolha um assunto e eu explico de novo, sem pressa.", UI.FS - 1))
	box.add_child(h)
	var cats := {}
	for t in Data.hugo:
		if not cats.has(t.cat): cats[t.cat] = []
		cats[t.cat].append(t)
	for c in cats:
		var v := UI.section(box, String(c).to_upper())
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		for t in cats[c]:
			var id: String = t.id
			var seen: bool = SaveManager.settings.hugo_seen.get(id, false)
			var b := UI.chip(t.title, seen, func(): main.hugo_tutorial(id), UI.GOLD)
			b.size_flags_horizontal = Control.SIZE_FILL
			b.custom_minimum_size.x = 200
			flow.add_child(b)
		v.add_child(flow)

# ---------- Hall da Fama ----------
func _hof() -> void:
	var s := S()
	back_button("more")
	hero_header("trofeus", "Hall da Fama", "%s · %d temporada(s)" % [s.n, s.hist.size()])
	var top := UI.card(UI.GOLD, Color("#1a1206"))
	var h := UI.hbox(14)
	h.add_child(UI.tex(Assets.hero_body(s.hero), Vector2(150, 300)))
	var v := UI.vbox(4)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p in [["JOGOS", s.gm], ["GOLS", s.g], ["ASSIST.", s["as"]], ["TÍTULOS", s.titles.size()], ["MÉDIA", "%.2f" % PlayerLogic.avg_rating(s)], ["CRAQUE DO JOGO", s.motm]]:
		var c := UI.vbox(-8)
		c.add_child(UI.disp(str(p[1]), 58, UI.GOLD))
		c.add_child(UI.label(p[0], 15, UI.MUTED, true))
		g.add_child(c)
	v.add_child(g)
	h.add_child(v)
	top.add_child(h)
	box.add_child(top)
	var tv := UI.section(box, "TÍTULOS", UI.GOLD)
	if s.titles.is_empty(): tv.add_child(UI.small("Nenhum título ainda. O primeiro está logo ali."))
	for t in s.titles:
		var r := UI.hbox(10)
		r.add_child(UI.tex(Assets.trophy(String(t.n)), Vector2(64, 80)))
		r.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		r.add_child(UI.label("%s · temporada %d · %s" % [t.n, t.seas, t.club], UI.FS - 3, UI.GOLD, true))
		tv.add_child(r)
	var hv := UI.section(box, "TEMPORADA A TEMPORADA")
	if s.hist.is_empty(): hv.add_child(UI.small("Termine a primeira temporada para ver o histórico."))
	var best := {}
	for r in s.hist:
		hv.add_child(UI.label("T%d · %s (%s) · %dº · %d J · %d G · %d A · %.2f%s" % [r.seas, r.club, Data.stage(r.stage).tag, r.pos, r.gm, r.g, r["as"], r.avg, "  CAMPEÃO" if r.champion else ""], UI.FS - 5, UI.GOLD if r.champion else UI.WHITE))
		if int(r.g) > int(best.get("g", -1)): best = r
	if not best.is_empty():
		var rv := UI.section(box, "RECORDES", UI.RED)
		rv.add_child(UI.label("Temporada mais goleadora: %d gols (T%d, %s)" % [best.g, best.seas, best.club], UI.FS - 3))
	var cv := UI.section(box, "CLUBES DA CARREIRA")
	for c in s.get("clubs", []):
		var r2 := UI.hbox(10)
		r2.add_child(UI.tex(Assets.crest(c.n), Vector2(44, 44)))
		r2.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		r2.add_child(UI.label("%s · desde a temporada %d" % [c.n, c.seas], UI.FS - 3))
		cv.add_child(r2)

# ---------- Cerimônia de fim de temporada ----------
const AWARD_ART := {"campeao": "thumb_premio", "artilheiro": "thumb_gol", "craque": "thumb_premio", "revelacao": "thumb_fala", "garcom": "thumb_assist"}

func _season() -> void:
	var s := S()
	if s.hist.is_empty():
		main.go("home")
		return
	var r: Dictionary = s.hist[-1]
	var head := UI.card(UI.GOLD, Color("#1a1206"))
	var hv := UI.vbox(6)
	hv.add_child(UI.disp("TEMPORADA %d ENCERRADA" % r.seas, 54, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var cr := UI.tex(Assets.crest(r.club), Vector2(110, 110))
	cr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(cr)
	var pv := UI.vbox(-10)
	pv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pv.add_child(UI.disp("%dº" % r.pos, 96, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	pv.add_child(UI.label(Data.stage(r.stage).n, 18, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(pv)
	hv.add_child(row)
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p in [["JOGOS", r.gm], ["GOLS", r.g], ["ASSIST.", r["as"]], ["MÉDIA", "%.2f" % float(r.avg)]]:
		var c := UI.vbox(-8)
		c.add_child(UI.disp(str(p[1]), 52, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
		var l := UI.label(p[0], 15, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		c.add_child(l)
		g.add_child(c)
	hv.add_child(g)
	hv.add_child(UI.label("OVR %d  ->  %d    ·    Objetivos %d/3" % [r.ovr0, r.get("ovr1", r.ovr0), r.objs], UI.FS - 2, UI.GREEN if int(r.get("ovr1", 0)) > int(r.ovr0) else UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	head.add_child(hv)
	box.add_child(head)
	FX.pop_in(head, 0.1, 0.8)
	var aw: Array = r.get("awards", [])
	box.add_child(UI.strip("PREMIAÇÃO", UI.GOLD))
	if aw.is_empty():
		box.add_child(UI.small("Nenhum prêmio individual desta vez. Próxima temporada é sua."))
	var k := 0
	for a in aw:
		var c := UI.card(UI.GOLD, Color("#160f05"))
		var h := UI.hbox(14)
		var im := UI.tex(Assets.trophy(a.id if a.id != "campeao" else String(a.d)), Vector2(120, 150))
		im.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		im.clip_contents = true
		h.add_child(im)
		var v := UI.vbox(2)
		v.add_child(UI.disp(a.n, 46, UI.GOLD))
		v.add_child(UI.label(a.d, UI.FS - 3, UI.WHITE))
		if a.id != "campeao": v.add_child(UI.badge("+3 REPUTAÇÃO  ·  +50 XP", UI.GREEN))
		h.add_child(v)
		c.add_child(h)
		box.add_child(c)
		FX.pop_in(c, 0.5 + 0.25 * k, 0.5)
		k += 1
	var tv := UI.section(box, "ARTILHARIA")
	var i := 1
	for t in r.get("top", []):
		var col := UI.GOLD if t.get("me", false) else (UI.RED if t.get("rival", false) else UI.WHITE)
		tv.add_child(UI.label("%dº  %s (%s)  ·  %d gols%s" % [i, t.n, t.c, t.g, "  (você)" if t.get("me", false) else ("  (rival)" if t.get("rival", false) else "")], UI.FS - 3, col, t.get("me", false)))
		i += 1
	if String(r.get("promoted", "")) != "":
		var pc := UI.section(box, "PROMOÇÃO", UI.GREEN)
		pc.add_child(UI.disp(String(r.promoted).to_upper(), 40, UI.GREEN))
	if String(r.get("board", "")) != "":
		var bs := UI.section(box, "AVALIAÇÃO DA DIRETORIA", UI.GOLD)
		var bh2 := UI.hbox(12)
		bh2.add_child(UI.portrait(Assets.npc("pres", BoardSys.mood(s)), 96, UI.GOLD))
		bh2.add_child(UI.label(String(r.board), UI.FS - 3))
		bs.add_child(bh2)
	if ContinentalSys.active(s):
		var cc := UI.section(box, "COPA CONTINENTAL", UI.BLUE)
		cc.add_child(UI.disp("CLASSIFICADO!", 44, UI.BLUE))
		cc.add_child(UI.small("Mata-mata contra os gigantes estrangeiros nas quartas-feiras das semanas 2, 5, 9 e 12."))
	if s.get("retired", false):
		if s.legacy.get("needs_farewell", false):
			var fb := UI.button("JOGO DE DESPEDIDA", func(): Farewell.play(main, s, func(): main.go("legacy")), "gold", 100)
			Motion.glow_pulse(fb, UI.GOLD)
			box.add_child(fb)
		else:
			box.add_child(UI.button("VER MEU LEGADO", func(): main.go("legacy"), "gold", 100))
	elif s.get("retire_offer", false):
		# hora de parar? o jogador decide: mais uma temporada ou a despedida
		var hc := UI.section(box, "HORA DE PARAR?", UI.GOLD)
		var hh := UI.hbox(12)
		hh.add_child(UI.portrait(Assets.hero_face(s.hero, "pensativo"), 110, UI.GOLD))
		hh.add_child(UI.label("Você tem %d anos%s. Dá para jogar mais uma temporada ou se despedir no auge, com o estádio cheio." % [int(s.age), " e o corpo começou a sentir" if int(r.get("ovr1", r.ovr0)) < int(r.ovr0) else ""], UI.FS - 2))
		hc.add_child(hh)
		var fb2 := UI.button("FAZER O JOGO DE DESPEDIDA", func(): Farewell.play(main, s, func(): main.go("legacy")), "gold", 96)
		hc.add_child(fb2)
		hc.add_child(UI.button("JOGAR MAIS UMA TEMPORADA (%d)" % s.seas, func():
			s.retire_offer = false
			GameManager.save_now()
			main.go("home"), "green", 96))
	else:
		box.add_child(UI.button("COMEÇAR A TEMPORADA %d" % s.seas, func(): main.go("home"), "green", 100))
	if r.champion or not aw.is_empty():
		AudioManager.set_context("festa")
		# v18.2: campeão da liga ganha a cena do troféu (uma vez só por temporada)
		var trophy_scene: bool = r.champion and not r.get("scene", false) and not Motion.reduced()
		if trophy_scene:
			r.scene = true
			GameManager.save_now()
		get_tree().create_timer(0.3).timeout.connect(func():
			if not is_inside_tree(): return
			# v19.3: se a tela de EVOLUÇÃO estiver aberta, espera ela fechar (antes o PREMIADO!
			# caía por cima dela e os dois ficavam empilhados)
			while is_inside_tree() and is_instance_valid(main.overlay) and main.overlay.get_node_or_null("Evolucao") != null:
				await get_tree().create_timer(0.25).timeout
			if not is_inside_tree(): return
			if trophy_scene:
				GoalScene.play_end(main.overlay, "titulo", {"trophy": "res://assets/trophies/liga.png", "name": "%s · Temporada %d" % [Data.stage(r.stage).n, r.seas],
					"cols": Data.team_colors(String(r.club)), "hero": String(s.hero)})
			else:
				FX.banner(main.overlay, "CAMPEÃO!" if r.champion else "PREMIADO!", UI.GOLD, "Temporada %d" % r.seas)
				FX.confetti(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.4), 100, [UI.GOLD, Color.WHITE, UI.RED]))

# ---------- Legado (aposentadoria) ----------
func _legacy() -> void:
	var s := S()
	if not s.has("legacy"):
		s.legacy = {"score": LegacySys.score(s), "tier": LegacySys.tier(LegacySys.score(s)), "age": int(s.age), "seas": int(s.seas)}
	var lg: Dictionary = s.legacy
	var top := UI.card(UI.GOLD, Color("#140e04"))
	var v := UI.vbox(6)
	v.add_child(UI.label("FIM DE CARREIRA", 22, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
	var body := UI.tex(Assets.hero_body(s.hero), Vector2(0, 360))
	v.add_child(body)
	v.add_child(UI.disp(String(s.n).to_upper(), 58, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	var tl := UI.disp(String(lg.tier), 72, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Color("#7a4c00"))
	v.add_child(tl)
	var sl := UI.label("Pontos de legado: 0", UI.FS, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(sl)
	FX.count(sl, 0, float(lg.score), "Pontos de legado: %d", 1.6)
	v.add_child(UI.small("%d %s · aposentado aos %d anos" % [s.hist.size(), "temporada" if s.hist.size() == 1 else "temporadas", lg.age]))
	if lg.has("farewell"):
		var fw: Dictionary = lg.farewell
		v.add_child(UI.label("Despedida: %s %d x %d Amigos%s" % [String(fw.club), int(fw.sc[0]), int(fw.sc[1]), " · gol de pênalti" if fw.scored else ""], UI.FS - 3, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
		if fw.shirt:
			var sb := UI.badge("CAMISA %d APOSENTADA PELO %s" % [int(fw.num), String(fw.club).to_upper()], UI.GOLD)
			(sb.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER   # selo longo ocupa a largura (encolher deixava uma letra por linha)
			v.add_child(sb)
	var dtrocas: int = (s.get("diff_hist", []) as Array).size()
	v.add_child(UI.label("Dificuldade: %s%s" % [Difficulty.name_of(s), (" · mudou %d vez(es)" % dtrocas) if dtrocas > 0 else ""], UI.FS - 4, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
	top.add_child(v)
	box.add_child(top)
	FX.breathe(body)
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p in [["JOGOS", s.gm], ["GOLS", s.g], ["ASSIST.", s["as"]], ["TÍTULOS", s.titles.size()], ["PRÊMIOS", s.get("awards", []).size()], ["SELEÇÃO", s.nt.gm]]:
		var c := UI.vbox(-8)
		c.add_child(UI.disp(str(p[1]), 60, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(UI.label(p[0], 15, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
		g.add_child(c)
	var gs := UI.section(box, "NÚMEROS DA CARREIRA", UI.GOLD)
	gs.add_child(g)
	var ts := UI.section(box, "GALERIA DE TÍTULOS", UI.GOLD)
	if s.titles.is_empty(): ts.add_child(UI.small("Nenhum título, mas muita história."))
	var tg := GridContainer.new()
	tg.columns = 4
	tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in s.titles:
		var tcell := UI.vbox(0)
		tcell.add_child(UI.tex(Assets.trophy(String(t.n)), Vector2(0, 110)))
		tcell.add_child(UI.label("%s\nT%d" % [t.n, t.seas], 15, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
		tg.add_child(tcell)
	ts.add_child(tg)
	var aw := UI.section(box, "PRÊMIOS INDIVIDUAIS")
	if s.get("awards", []).is_empty(): aw.add_child(UI.small("Sem prêmios individuais."))
	for a in s.get("awards", []):
		aw.add_child(UI.label("%s · T%d · %s" % [a.n, a.seas, a.club], UI.FS - 3))
	var cs := UI.section(box, "CLUBES")
	for c in s.get("clubs", []):
		var r := UI.hbox(10)
		r.add_child(UI.tex(Assets.crest(c.n), Vector2(44, 44)))
		r.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		r.add_child(UI.label(c.n, UI.FS - 3))
		cs.add_child(r)
	_after_football(s)
	box.add_child(UI.button("COMEÇAR UMA NOVA CARREIRA", func():
		GameManager.close_career()
		main.show_menu(), "green", 100))
	AudioManager.set_context("festa")
	get_tree().create_timer(0.4).timeout.connect(func():
		if is_inside_tree():
			FX.banner(main.overlay, String(lg.tier), UI.GOLD, "Obrigado por tudo, %s!" % s.nick, 1.4)
			FX.confetti(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.35), 120, [UI.GOLD, Color.WHITE, UI.RED]))

# ---------- Rede social ----------
static func _fol(n: int) -> String:
	if n >= 1000000: return "%.1fM" % (n / 1000000.0)
	if n >= 1000: return "%.1fk" % (n / 1000.0)
	return str(n)

func _social() -> void:
	var s := S()
	back_button("more")
	var top := UI.card(Color("#ff5fa2"), Color("#1a0a14"))
	var h := UI.hbox(14)
	h.add_child(UI.portrait(Assets.hero_face(s.hero, "feliz"), 120, Color("#ff5fa2")))
	var v := UI.vbox(0)
	v.add_child(UI.label("@" + String(s.nick).to_lower().replace(" ", "") + "_oficial", UI.FS - 2, UI.MUTED, true))
	var fl := UI.disp(_fol(int(s.soc.fol)), 80, Color.WHITE)
	v.add_child(fl)
	v.add_child(UI.label("seguidores · popularidade %d" % int(s.pop), UI.FS - 4, UI.MUTED))
	h.add_child(v)
	top.add_child(h)
	box.add_child(top)
	var gh: Array = s.soc.get("hist", [])
	if gh.size() >= 2:
		var gs := UI.section(box, "CRESCIMENTO")
		gs.add_child(Charts.line(gh, Color("#ff5fa2"), float(gh.min()) * 0.95, float(gh.max()) * 1.05))
	var ps := UI.section(box, "POSTAR HOJE", Color("#ff5fa2"))
	if not SocialSys.can_post(s):
		ps.add_child(UI.small("Você já postou hoje. Volte amanhã."))
	else:
		for k in SocialSys.POSTS:
			var p: Array = SocialSys.POSTS[k]
			var kk: String = k
			var eff := []
			for e in p[2]: eff.append("%s%s %s" % ["+" if float(p[2][e]) > 0 else "", str(p[2][e]).trim_suffix(".0"), UI.FX_NAME.get(e, e)])
			ps.add_child(UI.option(p[0], ", ".join(eff), func():
				var r := SocialSys.post_kind(s, kk)
				GameManager.save_now()
				GameManager.changed()
				AudioManager.sfx("notify")
				main.result(r, refresh), Color("#ff5fa2")))
	# v24.8: o que os outros perfis falam da carreira (simulado, sem gravar nada)
	var feed := SocialFeed.build(s)
	var ws := UI.section(box, "O QUE ESTÃO FALANDO", Color("#ff5fa2"))
	if feed.is_empty(): ws.add_child(UI.small("Ainda ninguém comentou. Jogue, treine e apareça!"))
	var tone_c := {"good": Color("#7ee08a"), "bad": Color("#ff6b6b"), "care": Color("#7fc8ff"), "rival": Color("#ffb347")}
	var k1 := 0
	for it in feed:
		var wc := UI.card(Color("#2a1a3a"), Color("#100a16"))
		var wv := UI.vbox(4)
		var wh := UI.hbox(8)
		var who := UI.label(String(it.who), UI.FS - 3, tone_c.get(String(it.tone), UI.WHITE), true)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wh.add_child(who)
		var wd := UI.label("dia %d" % int(it.at), 18, UI.MUTED)
		wd.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wh.add_child(wd)
		wv.add_child(wh)
		var wt := UI.label(String(it.text), UI.FS - 3)
		wt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wv.add_child(wt)
		wv.add_child(UI.label("%d curtidas" % int(it.likes), 18, Color("#ff5fa2"), true))
		for cm in it.c: wv.add_child(UI.small(cm))
		wc.add_child(wv)
		ws.add_child(wc)
		if k1 < 3: FX.slide_in(wc, 0.1 + 0.06 * k1)
		k1 += 1
	var fs := UI.section(box, "SEUS POSTS")
	if s.soc.posts.is_empty(): fs.add_child(UI.small("Nada por aqui ainda. Poste algo ou jogue bem!"))
	var k2 := 0
	for p in s.soc.posts:
		var c := UI.card(Color("#3a1a2a"), Color("#140a10"))
		var pv := UI.vbox(4)
		var hh := UI.hbox(8)
		hh.add_child(UI.tex(Assets.hero_face(s.hero, "confiante"), Vector2(44, 44)))
		hh.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		hh.add_child(UI.label(String(s.nick), UI.FS - 3, UI.WHITE, true))
		pv.add_child(hh)
		pv.add_child(UI.label(p.t, UI.FS - 3))
		pv.add_child(UI.label("%d curtidas" % int(p.l), 18, Color("#ff5fa2"), true))
		for cm in p.c: pv.add_child(UI.small(cm))
		c.add_child(pv)
		fs.add_child(c)
		if k2 < 4: FX.slide_in(c, 0.1 + 0.06 * k2)
		k2 += 1

# ---------- Departamento médico ----------
func _medical() -> void:
	var s := S()
	back_button("home")
	hero_header("medico", "Departamento médico", "Dr. Paulo e equipe")
	var inj := int(s.get("inj_days", 0))
	if inj <= 0:
		var ok := UI.section(box, "SITUAÇÃO", UI.GREEN)
		var okh := UI.hbox(10)
		var okt := UI.disp("100% LIBERADO", 56, UI.GREEN)
		okt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		okh.add_child(okt)
		var run := _med_hero(s, "correr", 120.0)   # v19.8: o herói em pixel art, correndo de novo
		if run: okh.add_child(run)
		ok.add_child(okh)
		ok.add_child(UI.small("Sem lesões. Cuidado com treinos intensos com energia baixa." + ("  ATENÇÃO: você voltou antes do tempo, o risco no próximo jogo está maior." if s.get("rush", false) else "")))
		return
	var info := MedicalSys.info(s)
	var c := UI.section(box, "DIAGNÓSTICO", UI.RED)
	var h := UI.hbox(14)
	h.add_child(UI.portrait(Assets.hero_face(s.hero, "triste"), 110, UI.RED))
	var v := UI.vbox(2)
	v.add_child(UI.disp(String(info.type).to_upper(), 44, Color.WHITE))
	v.add_child(UI.small("Causa: " + String(info.get("cause", "")) if String(info.get("cause", "")) != "" else "Em tratamento"))
	h.add_child(v)
	c.add_child(h)
	var total := maxi(int(info.get("total", inj)), inj)
	var done := total - inj
	# v19.8: o herói em pixel art numa faixa própria: caído com a mão na coxa na primeira metade da
	# recuperação; na fase final, fisioterapia (anda de um lado para o outro devagar)
	var lying := done * 2 < total
	var mh := _med_hero(s, "lesao" if lying else "andar", 150.0 if lying else 130.0)
	if mh:
		mh.custom_minimum_size = Vector2(0, 130)
		mh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mh.px = 1.7 if lying else 0.9
		if lying:
			# a maca fica num nó próprio, atrás do herói (o shader do herói não pode pintar a maca)
			var row := Control.new()
			row.custom_minimum_size = Vector2(0, 140)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.draw.connect(func(): _draw_maca(row))
			mh.custom_minimum_size = Vector2.ZERO
			mh.shadow = false
			mh.set_anchors_preset(Control.PRESET_FULL_RECT)
			row.add_child(mh)
			c.add_child(row)
		else:
			c.add_child(mh)
		mh.resized.connect(func(): _med_place(mh, lying))
	c.add_child(UI.label("Recuperação: %d de %d dias" % [done, total], UI.FS - 3, UI.GOLD, true))
	var tl := UI.hbox(3)
	for i in total:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(0, 26)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.color = UI.GREEN if i < done else Color("#3a1a20")
		tl.add_child(cell)
	c.add_child(tl)
	var ret := int(s.day) + inj
	if ret < s.cal.size(): c.add_child(UI.small("Previsão de retorno: " + CalendarSys.long_date(s, ret)))
	var tv := UI.section(box, "TRATAMENTO DE HOJE")
	if not MedicalSys.can_treat(s):
		tv.add_child(UI.small("Você já foi atendido hoje. Volte amanhã."))
	else:
		for o in MedicalSys.OPTIONS:
			if o[0] == "camara" and s.stage != "pro": continue
			var id: String = o[0]
			var ob := UI.option(o[1], o[2], func():
				var r := MedicalSys.treat(s, id)
				GameManager.save_now()
				GameManager.changed()
				main.result(r, refresh), UI.RED if id == "voltar" else UI.GREEN)
			ob.disabled = float(s.money) < float(o[3])
			tv.add_child(ob)

## v19.8: maca em pixel art: colchão branco com lençol azul-claro, travesseiro (à direita, na cabeça),
## estrutura cinza com pés, rodinhas e a cruz vermelha na lateral.
func _draw_maca(ci: CanvasItem) -> void:
	var w: float = (ci as Control).size.x
	var cx := w * 0.5
	var x0 := cx - 136.0
	var top := 104.0
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_rect(Rect2(x0 + 8, top + 30, 256, 6), Color(0, 0, 0, 0.35))                # sombra no chão
	for lx in [x0 + 20, x0 + 244]:
		ci.draw_rect(Rect2(lx, top + 14, 8, 16), Color("#6d7480"))                       # pés
		ci.draw_rect(Rect2(lx - 4, top + 28, 16, 8), Color("#2b2f36"))                   # rodinha
		ci.draw_rect(Rect2(lx, top + 30, 8, 4), Color("#4a505a"))
	ci.draw_rect(Rect2(x0, top + 8, 272, 8), Color("#9aa3ae"))                           # estrutura
	ci.draw_rect(Rect2(x0, top + 14, 272, 2), Color("#5d646e"))
	ci.draw_rect(Rect2(x0 + 4, top - 4, 264, 12), Color("#f2f4f7"))                      # colchão
	ci.draw_rect(Rect2(x0 + 4, top + 4, 264, 4), Color("#c9d3de"))
	ci.draw_rect(Rect2(x0 + 4, top - 4, 224, 8), Color("#a9d6f5"))                       # lençol
	ci.draw_rect(Rect2(x0 + 4, top + 2, 224, 2), Color("#7fb3d9"))
	ci.draw_rect(Rect2(x0 + 224, top - 12, 40, 10), Color("#ffffff"))                    # travesseiro (cabeça à direita)
	ci.draw_rect(Rect2(x0 + 224, top - 4, 40, 2), Color("#d5dce4"))
	var rc := Vector2(cx, top + 12)
	ci.draw_rect(Rect2(rc.x - 6, rc.y - 6, 12, 12), Color("#ffffff"))                     # cruz vermelha
	ci.draw_rect(Rect2(rc.x - 2, rc.y - 5, 4, 10), Color("#e0283c"))
	ci.draw_rect(Rect2(rc.x - 5, rc.y - 2, 10, 4), Color("#e0283c"))

## Posiciona o herói do médico quando a faixa ganha largura (e refaz a caminhada se ela mudar).
func _med_place(mh: HeroAnim, lying: bool) -> void:
	var w := mh.size.x
	if w <= 0.0: return
	if lying:
		mh.foot = Vector2(w * 0.5 + 62.0, 105.0)   # deitado em cima da maca, a cabeça no travesseiro
		return
	mh.speed = 0.6
	if mh.has_meta("walk"): (mh.get_meta("walk") as Tween).kill()
	mh.foot = Vector2(w * 0.25, 126.0)
	mh.flip = false
	var tw := mh.create_tween().set_loops()
	tw.tween_property(mh, "foot:x", w * 0.75, 3.2)
	tw.tween_callback(func(): mh.flip = true)
	tw.tween_property(mh, "foot:x", w * 0.25, 3.2)
	tw.tween_callback(func(): mh.flip = false)
	mh.set_meta("walk", tw)

## v19.8: herói da folha de sprites para o departamento médico (null sem a folha ou com animação reduzida).
func _med_hero(s: Dictionary, anim: String, h: float) -> HeroAnim:
	if not HeroAnim.available() or Motion.reduced(): return null
	var cols: Array = Data.team_colors(String(s.get("club", "")))
	var me := HeroAnim.make(String(s.get("hero", "M01")), cols if cols.size() >= 2 else [], anim, h * 0.8 / 112.0)
	me.custom_minimum_size = Vector2(h * 1.15, h)
	me.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	me.set_number(HeroAnim.hero_wears_ten())
	me.size_flags_vertical = Control.SIZE_SHRINK_END
	return me

# ---------- Central de Notificações (v19.0) ----------
var notif_tab := "todas"

func _notifs() -> void:
	var s := S()
	back_button("more")
	header("Central de Notificações", "%d não lida(s)" % NotifCenter.unread(s), UI.GOLD)
	# pendências reais da carreira (propostas, pontos, desafio...): sempre no topo
	var pend := NotifySys.items(s)
	if not pend.is_empty():
		var pv := UI.section(box, "PEDEM A SUA ATENÇÃO", UI.GOLD)
		for n in pend:
			var target: String = n.go
			var tab: String = n.get("tab", "")
			pv.add_child(UI.nav_row(String(n.t), "", func():
				if tab != "": main.set_meta("life_tab", tab)
				main.go(target), n.get("c", UI.GOLD), UI.go_icon(target)))
	# abas por categoria
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	for t in NotifCenter.TABS:
		var id: String = t[0]
		var cnt := NotifCenter.items(s, id).filter(func(x): return not bool(x.read)).size()
		var c := UI.chip(String(t[1]) + (" (%d)" % cnt if cnt > 0 else ""), id == notif_tab, func():
			notif_tab = id
			notif_limit = 60
			refresh(), UI.GOLD)
		# v21.8: sem quebra de linha o chip tem a largura do texto (com quebra, o HFlow o espremia
		# até sumir o texto: as abas viravam barras finas)
		c.autowrap_mode = TextServer.AUTOWRAP_OFF
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.custom_minimum_size = Vector2(0, 72)
		tabs.add_child(c)
	box.add_child(tabs)
	var act := UI.hbox(10)
	act.add_child(UI.button("MARCAR TODAS COMO LIDAS", func():
		NotifCenter.mark_all(s)
		GameManager.save_now()
		main.refresh_nav_badges()
		refresh(), "ghost", 80))
	act.add_child(UI.button("LIMPAR HISTÓRICO", func():
		main.modal("Limpar o histórico?", "Só a lista de notificações é apagada. A sua carreira, os saves e o progresso continuam intactos.", [
			{"t": "LIMPAR", "cb": func():
				NotifCenter.clear(s)
				GameManager.save_now()
				refresh()},
			{"t": "CANCELAR", "style": "ghost"}], null, {}, UI.GOLD), "ghost", 80))
	box.add_child(act)
	var list := NotifCenter.items(s, notif_tab)
	if list.is_empty():
		box.add_child(UI.label("Nada por aqui ainda. Os acontecimentos da sua carreira aparecem nesta central.", UI.FS - 3, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER))
		return
	# v21.8: separada por dia (HOJE, ONTEM, data), com avisos iguais em sequência agrupados
	var now := int(Time.get_unix_time_from_system())
	var groups := NotifCenter.grouped(list)
	var last_day := ""
	for g in groups.slice(0, notif_limit):
		var dl := NotifCenter.day_label(int(g.it.ts), now)
		if dl != last_day:
			last_day = dl
			var hl := UI.label(dl, UI.FS - 4, UI.GOLD)
			hl.add_theme_constant_override("outline_size", 0)
			box.add_child(hl)
		box.add_child(_notif_row(s, g, now))
	if groups.size() > notif_limit:
		box.add_child(UI.button("MOSTRAR MAIS (%d)" % (groups.size() - notif_limit), func():
			notif_limit += 60
			refresh(), "ghost", 80))

var notif_limit := 60

func _notif_row(s: Dictionary, g: Dictionary, now: int) -> Control:
	var it: Dictionary = g.it
	var cat := String(it.cat)
	var cinfo: Dictionary = NotifCenter.CATS.get(cat, {"n": "Carreira"})
	var unread := bool(g.unread)
	var when := "%s · Temporada %d%s" % [NotifCenter.rel_time(int(it.ts), now), int(it.seas), (" · " + CalendarSys.short_date(s, int(it.d))) if s.has("cal") else ""]
	var sub := "%s  ·  %s" % [String(cinfo.n), when]
	if int(g.n) > 1: sub += "  ·  %d avisos iguais" % int(g.n)
	var col := UI.GOLD if unread else UI.MUTED
	var ids: Array = g.ids
	var target := String(it.target)
	var row := UI.nav_row(("●  " if unread else "") + String(it.title) + ((" (%d)" % int(g.n)) if int(g.n) > 1 else ""), String(it.body) + "\n" + sub, func():
		NotifCenter.mark_ids(s, ids)
		GameManager.save_now()
		main.refresh_nav_badges()
		if target == "" or not NotifLinks.route(main, target): refresh(), col, NotifCenter.icon(cat))
	if not unread: row.modulate = Color(1, 1, 1, 0.78)
	return row

func _notif_settings() -> void:
	var n := NotifPrefs.data()
	var nv := UI.section(box, "NOTIFICAÇÕES", UI.GOLD)
	var sys_txt := "Avisos no celular: "
	if not LocalNotif.available():
		sys_txt += "indisponíveis neste aparelho (a Central dentro do jogo funciona normalmente)."
	elif LocalNotif.system_enabled():
		sys_txt += "ativados no Android."
		var pend := LocalNotif.scheduled_count()
		if pend > 0: sys_txt += " %d lembrete(s) agendado(s) para quando você estiver fora do jogo." % pend
	else:
		sys_txt += "desativados no Android."
	nv.add_child(UI.small(sys_txt))
	# v21.8: teste de verdade (aparece na barra do celular na hora)
	if LocalNotif.available() and LocalNotif.system_enabled():
		nv.add_child(UI.button("ENVIAR NOTIFICAÇÃO DE TESTE", func():
			var ok := LocalNotif.show_test("RUMO AO ESTRELATO", "Notificações funcionando! É assim que os avisos da sua carreira vão chegar.")
			NotifAnalytics.count("teste", "lembretes")
			main.toast("Notificação de teste enviada. Confira a barra do celular." if ok else "Não deu para enviar agora. Confira as permissões do Android.", "ok" if ok else "info"), "ghost", 80))
	if LocalNotif.available() and not LocalNotif.system_enabled():
		nv.add_child(UI.button("ATIVAR NOTIFICAÇÕES DO CELULAR", func():
			LocalNotif.request_permission(func(ok: bool):
				NotifPrefs.data().denied = not ok
				NotifPrefs.save()
				main.toast("Notificações ativadas!" if ok else "Tudo bem. Dá para ativar depois aqui ou nas configurações do Android.", "ok" if ok else "info")
				if is_inside_tree(): refresh()), "gold", 84))
	nv.add_child(UI.chip("Todas as notificações: " + ("LIGADAS" if bool(n.enabled) else "DESLIGADAS"), bool(n.enabled), func():
		NotifPrefs.set_enabled(not bool(n.enabled))
		if not NotifPrefs.enabled(): LocalNotif.cancel_all()
		refresh(), UI.GOLD))
	var names := {"partidas": "Partidas", "treino": "Treinamento", "carreira": "Carreira", "evolucao": "Evolução", "relacionamentos": "Relacionamentos",
		"familia": "Família", "financas": "Finanças", "comunidade": "Comunidade", "atualizacoes": "Atualizações", "retorno": "Lembretes de retorno"}
	var grid := GridContainer.new()
	grid.columns = 2
	for c in NotifPrefs.CATS:
		var cat: String = c
		var on := NotifPrefs.cat_on(cat)
		var ch := UI.chip(String(names[cat]) + (": SIM" if on else ": NÃO"), on, func():
			NotifPrefs.set_cat(cat, not bool((NotifPrefs.data().cats as Dictionary).get(cat, true)))
			refresh(), UI.GOLD)
		grid.add_child(ch)
	nv.add_child(grid)
	var qs := [[false, 22, 8, "DESLIGADO"], [true, 22, 8, "22h às 8h"], [true, 23, 7, "23h às 7h"], [true, 21, 9, "21h às 9h"]]
	var qi := 0
	for i in qs.size():
		if bool(qs[i][0]) == bool(n.quiet_on) and (not bool(n.quiet_on) or (int(qs[i][1]) == int(n.quiet_from) and int(qs[i][2]) == int(n.quiet_to))): qi = i
	nv.add_child(UI.chip("Horário silencioso: " + String(qs[qi][3]), bool(n.quiet_on), func():
		var nx: Array = qs[(qi + 1) % qs.size()]
		n.quiet_on = nx[0]
		n.quiet_from = nx[1]
		n.quiet_to = nx[2]
		NotifPrefs.save()
		refresh(), UI.GOLD))
	var fs := [[1, 3], [2, 5], [3, 7]]
	var fi := 1
	for i in fs.size():
		if int(fs[i][0]) == int(n.max_day): fi = i
	nv.add_child(UI.chip("Frequência dos lembretes: até %d por dia e %d por semana" % [int(fs[fi][0]), int(fs[fi][1])], true, func():
		var nx2: Array = fs[(fi + 1) % fs.size()]
		n.max_day = nx2[0]
		n.max_week = nx2[1]
		NotifPrefs.save()
		refresh(), UI.GOLD))
	nv.add_child(UI.chip("Privacidade na tela bloqueada: " + ("TEXTO DISCRETO" if bool(n.privacy) else "TEXTO COMPLETO"), bool(n.privacy), func():
		n.privacy = not bool(n.privacy)
		NotifPrefs.save()
		refresh(), UI.GOLD))
	nv.add_child(UI.button("PRÉVIA DA NOTIFICAÇÃO", func():
		var pv := NotifScheduler.plan(S(), int(Time.get_unix_time_from_system()))
		var t := "SEU CAMINHO CONTINUA" if pv.is_empty() else String(pv[0].title)
		var b := "Seu caminho até o estrelato continua. Que tal voltar?" if pv.is_empty() else String(pv[0].body)
		main.modal(t, b + "\n\n[color=#c9a9b0](É assim que o lembrete aparece. Ele só é enviado depois de um tempo sem jogar, fora do horário silencioso.)[/color]", [], Assets.tex("res://assets/ui/icon.png"), {}, UI.GOLD), "ghost", 80))

