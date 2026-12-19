class_name DayPanel
extends RefCounted
## Painel do compromisso do dia (usado em INÍCIO e TREINO).
## Mostra: evento pendente -> ações do dia -> resultado -> avançar para o próximo dia.

static func build(parent: VBoxContainer, scr: Screen) -> void:
	var s := GameManager.s
	var main: Node = scr.main
	var e := GameManager.today()
	var col: Color = CalendarSys.COLOR.get(e.t, UI.RED)
	var v := UI.section(parent, "", col)
	var head := UI.hbox(14)
	head.add_child(UI.tex(Assets.cal_icon(e.t), Vector2(64, 64)))
	var hv := UI.vbox(4)
	hv.add_child(UI.badge("HOJE · " + CalendarSys.label(e), col))
	hv.add_child(UI.label(CalendarSys.describe(s, int(s.day)), UI.FS, UI.WHITE, true))
	head.add_child(hv)
	v.add_child(head)
	if s.get("retired", false):
		v.add_child(UI.label("Carreira encerrada. Obrigado por jogar!", UI.FS, UI.GOLD, true))
		if s.get("legacy", {}).get("needs_farewell", false):
			v.add_child(UI.button("JOGO DE DESPEDIDA", func(): Farewell.play(scr.main, s, func(): scr.main.go("legacy")), "gold", 90))
		else:
			v.add_child(UI.button("VER MEU LEGADO", func(): scr.main.go("legacy"), "gold", 90))
		return
	# 1) evento narrativo pendente
	var ev := GameManager.pending_event()
	if not ev.is_empty():
		_event(v, scr, ev)
		return
	# apresentação: o presidente define a meta da temporada
	if e.get("ev", "") == "apresentacao" and s.has("board") and not e.done:
		var ph := UI.hbox(12)
		ph.add_child(UI.portrait(Assets.npc("pres", "serio"), 96, UI.GOLD))
		ph.add_child(UI.label("\"Bem-vindo à temporada %d. A diretoria espera: %s.\"" % [s.seas, String(s.board.label).to_lower()], UI.FS - 2, UI.WHITE, true))
		v.add_child(ph)
	# 2) compromisso ainda não cumprido
	if not e.done:
		if e.t == CalendarSys.PARTIDA:
			if GameManager.can_play():
				v.add_child(UI.label("Dia de jogo! Energia %d · Moral %d · Confiança do técnico %d" % [s.en, s.mor, s.coach], UI.FS - 3, UI.MUTED))
				var fp := PersonalSys.focus_pen(s)
				if fp > 0.0:
					v.add_child(UI.label("CABEÇA CHEIA: discussão com %s (−%d%% nas decisões deste jogo)." % [String(PersonalSys.arg_open(s).n), int(round(fp * 100))], UI.FS - 3, UI.RED, true))
				var gm := UI.button("IR PARA A PARTIDA", func(): main.go("match"), "green", 100)
				Motion.glow_pulse(gm, UI.GREEN)
				v.add_child(gm)
			else:
				v.add_child(UI.label("Você está %s e não pode jogar hoje." % ("lesionado (%d dias)" % s.inj_days if GameManager.injured() else "suspenso"), UI.FS - 2, UI.GOLD))
				v.add_child(UI.button("ACOMPANHAR O JOGO", func(): main.result(GameManager.skip_match(), scr.refresh)))
			return
		if e.t == CalendarSys.COLETIVA:
			_press(v, scr)
			return
		if scr.get_meta("picking", false):
			_trainer(v, scr)
			return
		if e.t != CalendarSys.EVENTO:
			v.add_child(_auto_btn(scr))
		var pc := PersonalSys.today_pc(s)
		if not pc.is_empty():
			v.add_child(UI.label("COMPROMISSO HOJE: %s. Se você não for, conta como falta." % String(pc.t), UI.FS - 3, UI.GOLD, true))
		elif not PersonalSys.arg_open(s).is_empty() and not bool(PersonalSys.arg_open(s).get("used", false)):
			v.add_child(UI.label("Discussão com %s em aberto: pode pesar no próximo jogo." % String(PersonalSys.arg_open(s).n), UI.FS - 3, UI.RED, true))
		var k := 0
		for a in GameManager.actions():
			var id: String = a.id
			var personal := id in ["compromisso", "pazes"]
			var ob := UI.option(a.t, a.get("d", ""), func(): _act(scr, id), Color("#ff5f7a") if personal else col)
			if personal: _personal_badge(ob, id)
			v.add_child(ob)
			FX.slide_in(ob, 0.05 * k)
			k += 1
		return
	# 3) concluído -> avançar
	v.add_child(UI.label("Concluído: " + String(e.get("res", "")), UI.FS - 2, UI.GREEN, true))
	var nd := int(s.day) + 1
	if nd < s.cal.size():
		var tom: Dictionary = s.cal[nd]
		var pct := (" + " + String(tom.pc.t)) if tom.has("pc") and String(tom.pc.get("res", "")) == "" else ""
		v.add_child(UI.small("Amanhã (%s): %s%s" % [CalendarSys.short_date(s, nd), CalendarSys.label(tom), pct]))
	var adv := UI.button("AVANÇAR PARA O PRÓXIMO DIA", func(): _advance(scr), "primary", 100)
	Motion.glow_pulse(adv, UI.RED)
	v.add_child(adv)
	if s.cal[mini(int(s.day) + 1, s.cal.size() - 1)].t != CalendarSys.PARTIDA:
		v.add_child(_auto_btn(scr))
	UI.when_ready(adv, func():
		var tw := adv.create_tween().set_loops()
		tw.tween_property(adv, "modulate", Color(1.18, 1.1, 1.1), 0.8)
		tw.tween_property(adv, "modulate", Color.WHITE, 0.8))

static func _act(scr: Screen, id: String) -> void:
	if id == "individual":
		scr.set_meta("picking", true)
		scr.refresh()
		return
	if id == "encontro" and LoveSys.has_partner(GameManager.s):
		# encontro na folga: escolher o programa (o que ela gosta conta mais que o preço)
		var s := GameManager.s
		var gid := LoveSys.partner_id(s)
		var btns := []
		for d in LoveSys.date_list(s, gid):
			var did: String = d.id
			var ok: bool = d.ok
			btns.append({"t": "%s · %s%s%s" % [d.n, FinanceSys.fmt(float(d.cost)), "  ♥" if d.liked else "", "" if ok else " (indisponível)"], "style": "ghost", "cb": func():
				if not ok:
					scr.main.toast("Sem saldo ou relacionamento ainda baixo para esse programa.", "info")
					return
				var r := GameManager.do_action("encontro", {"date": did})
				scr.main.result(r, func(): _after_action(scr, r))})
		btns.append({"t": "CANCELAR"})
		scr.main.modal("Encontro com %s" % LoveSys.name_of(s, gid), "Escolha o programa. ♥ = o que ela mais gosta.", btns, Assets.girl(gid, "feliz"), {}, Color("#ff5f7a"))
		return
	var r := GameManager.do_action(id)
	if r.has("season"):
		scr.main.go("season")
		return
	if r.has("scene"):   # v20.8: compromisso e pazes têm cena animada antes do resultado
		var main: Node = scr.main
		await LifeScene.run(main.overlay, String(r.scene), r.get("sd", {}))
		# a tela pode ter sido trocada durante a cena: o resultado aparece mesmo assim
		if not is_instance_valid(scr):
			if is_instance_valid(main): main.result(r)
			return
	scr.main.result(r, func(): _after_action(scr, r))

static func _after_action(scr: Screen, r: Dictionary) -> void:
	if r.has("season"):
		var rec: Dictionary = r.season
		AudioManager.set_context("festa" if rec.champion else "carreira")
	scr.refresh()

static func _advance(scr: Screen) -> void:
	var info := GameManager.end_day()
	if not info.get("ok", false): return
	if info.get("week", false):
		var f: Dictionary = info.fin
		scr.main.toast("Semana fechada: %s de saldo" % FinanceSys.fmt(float(f.sal + f.sp - f.ex)), "ok")
	scr.set_meta("picking", false)
	scr.refresh()
	scr.main.day_banner()

# ---------- treino individual: escolher atributo + intensidade ----------
static func _trainer(v: VBoxContainer, scr: Screen) -> void:
	var s := GameManager.s
	var k: String = scr.get_meta("tk", "fin")
	var ints: int = scr.get_meta("ti", 2)
	v.add_child(UI.label("Qual atributo treinar?", UI.FS - 2, UI.GOLD, true))
	var keys: Array = Data.attr_keys()
	for row in 3:
		var h := UI.hbox(8)
		for j in 3:
			var kk: String = keys[row * 3 + j]
			var at_cap: bool = int(s.a[kk]) >= TrainingSys.attr_cap(s)   # v26.6: teto à vista antes de escolher
			h.add_child(UI.chip("%s %d%s" % [Data.attr_short(kk), s.a[kk], " MÁX" if at_cap else ""], kk == k, func():
				scr.set_meta("tk", kk)
				scr.refresh()))
		v.add_child(h)
	v.add_child(UI.label("Intensidade", UI.FS - 2, UI.GOLD, true))
	var ih := UI.hbox(8)
	for i in 3:
		var n: int = i + 1
		ih.add_child(UI.chip("%s (-%d)" % [TrainingSys.INT_NAME[i], TrainingSys.COST[i]], n == ints, func():
			scr.set_meta("ti", n)
			scr.refresh()))
	v.add_child(ih)
	# v26.6: a chance mostrada é a do sorteio (com o bônus do item de treino equipado)
	var cap := TrainingSys.attr_cap(s)
	var eb := EquipSys.train_bonus(s)
	var info := "Chance de evoluir: %d%% · Risco de lesão: %d%%" % [int(TrainingSys.effective_chance(s, ints) * 100), int(TrainingSys.injury_chance(s, ints) * 100)]
	if eb > 0.0: info += "\n(+%d%% do seu equipamento de treino)" % int(round(eb * 100))
	if SaveManager.settings.get("drill_play", true):
		info += "\nMinigame de %s: 3/3 leva a chance a %d%% · 0/3 cai para %d%%" % [TrainDrill.KIND_NAME[TrainingSys.drill_kind(k)], int(TrainingSys.effective_chance(s, ints, 3) * 100), int(TrainingSys.effective_chance(s, ints, 0) * 100)]
	var maxed := int(s.a[k]) >= cap
	if maxed: info = "%s já está no teto (%d = potencial + 8). Treinar agora só dá experiência (XP), gasta energia e tem %d%% de risco de lesão." % [Data.attr_name(k), cap, int(TrainingSys.injury_chance(s, ints) * 100)]
	v.add_child(UI.small(info))
	var h2 := UI.hbox(10)
	h2.add_child(UI.button("TREINAR %s%s" % [Data.attr_short(k), " (SÓ XP)" if maxed else ""], func():
		scr.set_meta("picking", false)
		var mn: Node = scr.main
		var wscr: WeakRef = weakref(scr)
		# treino interativo (v16.3): o minigame vem antes; a nota muda a chance de evoluir
		var play: bool = bool(SaveManager.settings.get("drill_play", true)) and int(s.en) >= int(TrainingSys.COST[ints - 1]) and not GameManager.today().done
		var score := -1
		if play: score = await TrainDrill.run(mn, k, ints)
		var r := GameManager.do_action("individual", {"k": k, "ints": ints, "score": score})
		if r.get("blocked", false):
			var sb: Screen = wscr.get_ref()
			mn.result(r, sb.refresh if sb else Callable())
			return
		if score < 0: await drill(mn, k, not r.get("gain", {}).is_empty())
		# v26.2: ganho soa como conquista e mostra "+1 FIN"; sem ganho, som neutro (não parece prêmio)
		mark_train_result(r)
		# a tela pode ter mudado durante a animação: o resultado aparece mesmo assim, sem erro
		var sc2: Screen = wscr.get_ref()
		if sc2 and sc2.is_inside_tree(): mn.result(r, sc2.refresh)
		elif is_instance_valid(mn): mn.result(r), "green"))
	h2.add_child(UI.button("VOLTAR", func():
		scr.set_meta("picking", false)
		scr.refresh(), "ghost"))
	v.add_child(h2)

# ---------- coletiva ----------
static func _press(v: VBoxContainer, scr: Screen) -> void:
	var s := GameManager.s
	var ps := EventSys.press_set(s, "")
	var h := UI.hbox(14)
	h.add_child(UI.portrait(Assets.npc("press", "curiosa"), 110, UI.GOLD))
	var tv := UI.vbox(6)
	tv.add_child(UI.label("Clara Mendes · Jornal Esportivo", UI.FS - 4, UI.MUTED, true))
	tv.add_child(UI.label(String(ps.q), UI.FS - 1, UI.WHITE))
	h.add_child(tv)
	v.add_child(h)
	var opts: Array = ps.o
	for i in opts.size():
		var n: int = i
		v.add_child(UI.option(opts[i].t, DialogueSys.option_hint(s, opts[i]), func():
			var r := GameManager.do_action("coletiva", {"i": n})
			scr.main.result(r, scr.refresh), UI.GOLD))

# ---------- evento ----------
static func _event(v: VBoxContainer, scr: Screen, ev: Dictionary) -> void:
	var s := GameManager.s
	var h := UI.hbox(14)
	h.add_child(UI.portrait(speaker_img(s, ev), 120, UI.GOLD))
	var tv := UI.vbox(6)
	tv.add_child(UI.badge(String(ev.nm).to_upper(), UI.GOLD))
	tv.add_child(UI.label(DialogueSys.text(s, ev), UI.FS - 1, UI.WHITE))
	h.add_child(tv)
	v.add_child(h)
	for i in ev.o.size():
		var n: int = i
		v.add_child(UI.option(EventSys.fill(s, ev.o[i].t), DialogueSys.option_hint(s, ev.o[i]), func():
			var r := GameManager.resolve_event(n)
			scr.main.result(r, scr.refresh), UI.GOLD))

const GF_IMG := {"Larissa": "F01", "Isabela": "F02", "Camila": "F03", "Beatriz": "F04", "Amanda": "F05", "Julia": "F06", "Bianca": "F07"}

static func speaker_img(s: Dictionary, ev: Dictionary) -> Texture2D:
	var dex := DialogueSys.expr(s, ev)   # v20.3: humor conforme a memória das promessas
	match ev.get("sp", ""):
		"coach": return Assets.npc("coach", dex)
		"agent": return Assets.npc("agent", dex if ev.get("dlg", false) and dex != "neutro" else "sorrindo")
		"press": return Assets.npc("press", dex if ev.get("dlg", false) and dex != "neutro" else "curiosa")
		"captain": return Assets.npc("cap", dex if ev.get("dlg", false) and dex != "neutro" else "determinado")
		"gf", "npc":
			# personagens do namoro: retrato com a expressão do momento
			if s.has("love"):
				var gid := LoveSys.partner_id(s)
				if gid == "":
					for gg in Data.girls:
						if String(gg.n) == String(s.life.get("gf", "")): gid = String(gg.id)
				if gid != "": return Assets.girl(gid, LoveSys.expr(s, gid))
			var g: String = s.life.get("gf", "")
			if GF_IMG.has(g): return Assets.cast_img(GF_IMG[g])
			return Assets.cast_img("F01")
		"rival": return Assets.rival_img(int(s.get("rv", {}).get("id", 0)))
		"board": return Assets.npc("pres", dex if ev.get("dlg", false) and dex != "neutro" else BoardSys.mood(s))   # v21.1
		"sponsor": return Assets.bg("contrato")
		"family": return Assets.bg("casa_familia")
		"team": return Assets.bg("vestiario")
		"fans": return Assets.bg("jogo")
	return Assets.hero_face(s.hero, ev.get("ex", "neutro"))

## Botão da rotina automática.
static func _auto_btn(scr: Screen) -> Button:
	var md := CalendarSys.next_match_day(GameManager.s)
	var t := "ROTINA ATÉ O PRÓXIMO JOGO" + (" (%d dias)" % (md - int(GameManager.s.day)) if md > int(GameManager.s.day) else "")
	return UI.button(t, func(): _auto(scr), "gold", 76)

static func _auto(scr: Screen) -> void:
	var sm := GameManager.auto_until_match()
	scr.set_meta("picking", false)
	scr.refresh()
	scr.main.day_banner()
	var txt := "[b]%d dia(s)[/b] de rotina profissional: treinos coletivos, tático, recuperação e descanso.\n\n%s" % [sm.days, sm.stop]
	scr.main.modal("ROTINA CONCLUÍDA", txt, [], Assets.hero_face(GameManager.s.hero, "confiante"), sm.fx, UI.GOLD)

# ---------- treino animado no minicampo ----------
const DRILL := {"fin": ["shot", "FINALIZAÇÃO"], "pas": ["pass", "PASSE"], "vis": ["pass", "VISÃO DE JOGO"], "dri": ["dribble", "DRIBLE"],
	"vel": ["dribble", "VELOCIDADE"], "mar": ["def", "MARCAÇÃO"], "for": ["def", "FORÇA"], "dec": ["hold", "LEITURA TÁTICA"], "res": ["hold", "RESISTÊNCIA"]}

## Mostra 3 repetições do exercício do atributo; a última reflete se houve evolução.
static func drill(main: Node, k: String, gained: bool) -> void:
	var d: Array = DRILL.get(k, ["hold", "TREINO"])
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var c := UI.card(UI.GREEN, Color("#0c1a10"))
	c.custom_minimum_size = Vector2(660, 0)
	var v := UI.vbox(10)
	c.add_child(v)
	v.add_child(UI.disp("TREINO DE " + String(d[1]), 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	var pv := PitchView.new()
	pv.number = int(GameManager.s.num)
	pv.custom_minimum_size.y = 380
	pv.clip_contents = true   # v19.7: a torcida desenhada acima do campo cobria o título "TREINO DE ..."
	# treino no CT: companheiros com a camisa do clube, marcadores de colete laranja
	pv.set_colors(Data.team_colors(String(GameManager.s.club)), [Color("#ff9a1f"), Color("#3a2200")])
	v.add_child(pv)
	var hero := TrainDrill.hero_inset(pv, 300.0)   # v19.8: o herói faz o exercício no canto
	var rep := UI.label("Repetição 1 de 3", UI.FS - 2, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(rep)
	center.add_child(c)
	layer.modulate.a = 0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.2)
	AudioManager.sfx("whistle")
	await main.get_tree().process_frame
	for i in 3:
		if not is_instance_valid(pv): return
		rep.text = "Repetição %d de 3" % (i + 1)
		var ok := (i < 2 and GameManager.rng.randf() < 0.6) or (i == 2 and gained)
		TrainDrill.hero_rep(hero, k, (2 if (i == 2 and gained) else 1) if ok else 0)
		await pv.play(d[0], ok, ok and d[0] in ["shot", "pass"] and i == 2)
	if gained:
		FX.sparkle(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.45), UI.GREEN)
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, 0.18)
	await main.get_tree().create_timer(0.2).timeout
	if is_instance_valid(layer):
		if layer.get_parent(): layer.get_parent().remove_child(layer)
		layer.queue_free()

## v20.8: a opção da vida pessoal ganha ícone (o do compromisso ou o coração) e brilho pulsando.
static func _personal_badge(ob: Button, id: String) -> void:
	var tex: Texture2D
	if id == "compromisso":
		tex = Assets.life_icon(String(PersonalSys.item(String(PersonalSys.today_pc(GameManager.s).get("id", ""))).get("ic", "ic_calendario")))
	else:
		tex = LifeScene.sprite("coracao")
	var ic := TextureRect.new()
	ic.texture = tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if id == "pazes": ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 0)
	ic.custom_minimum_size = Vector2(56, 56)
	ic.offset_left = -76
	ic.offset_right = -20
	ic.offset_top = -28
	ic.offset_bottom = 28
	ob.add_child(ic)
	# o texto não passa por baixo do ícone
	for c in ob.get_children():
		if c is VBoxContainer: (c as VBoxContainer).offset_right = -90
	Motion.glow_pulse(ob, Color("#ff5f7a"))
	FX.breathe(ic, 0.06, 1.2)

## v26.2: marca o resultado do treino individual para a tela: com ganho, som de conquista e "+1 FIN"
## subindo; sem ganho, som neutro ("page"), para não soar como prêmio. Não mexe no save.
static func mark_train_result(r: Dictionary) -> void:
	if r.get("blocked", false): return
	var gk: Array = (r.get("gain", {}) as Dictionary).keys()
	r["sfx"] = "level" if not gk.is_empty() else "page"
	if not gk.is_empty(): r["pop"] = "+%d %s" % [int(r.gain[gk[0]]), Data.attr_short(String(gk[0]))]
	# v26.6: antes → depois e o teto (o treino já somou o ganho no save)
	var s := GameManager.s
	if not gk.is_empty() and s.has("a") and s.has("pot") and (s.a as Dictionary).has(gk[0]):
		var now := int(s.a[gk[0]])
		var line := "%s: %d → %d (teto %d)" % [Data.attr_name(String(gk[0])), now - int(r.gain[gk[0]]), now, TrainingSys.attr_cap(s)]
		r["text"] = (String(r.text) + "\n" + line) if r.has("text") else line
