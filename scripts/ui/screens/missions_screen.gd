extends Screen
## MISSÕES (v20.2): uma tela para tudo o que o jogador está tentando cumprir.
## - Missões (MissionSys): ativas, disponíveis e histórico.
## - Rotina: metas da semana, desafio do treinador, diretoria e objetivos da temporada.
##   Esses quatro continuam nos seus sistemas; aqui só aparecem juntos (o desafio pode ser aceito daqui).

var tab := "ativas"

const CAT_COL := {"pessoal": Color("#f5c542"), "treinador": Color("#e0283c"), "clube": Color("#4aa3ff"), "temporada": Color("#3ddc7a"),
	"patrocinador": Color("#ffb347"), "relacionamento": Color("#ff5f7a"), "treino": Color("#3ddc7a"), "partida": Color("#e0283c"), "especial": Color("#c58bff"), "rival": Color("#ff7a2e")}
const CAT_ICON := {"pessoal": "selo_estrela", "treinador": "alvo", "clube": "escudo_azul", "temporada": "calendario", "patrocinador": "saco_dinheiro",
	"relacionamento": "aperto_mao", "treino": "setas_cima", "partida": "raio", "especial": "selo_coroa", "rival": "troca"}

func build() -> void:
	var s := S()
	MissionSys.ensure(s)
	if main and main.has_meta("missions_tab"):
		tab = String(main.get_meta("missions_tab"))
		main.remove_meta("missions_tab")
	back_button("more")
	var na := MissionSys.list(s, "ativa").size()
	var nd := MissionSys.list(s, "disponivel").size()
	header("MISSÕES", "%d ativa%s · %d disponíve%s" % [na, "" if na == 1 else "s", nd, "l" if nd == 1 else "is"], UI.GOLD)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 10)
	# rótulos curtos (até 8 letras): cabem numa linha a 720 px, mesmo com texto a 130%
	tabs.add_child(UI.chip("ATIVAS", tab == "ativas", func(): tab = "ativas"; refresh(), UI.GOLD))
	tabs.add_child(UI.chip("OFERTAS", tab == "disp", func(): tab = "disp"; refresh(), UI.GOLD))
	tabs.add_child(UI.chip("ROTINA", tab == "rotina", func(): tab = "rotina"; refresh(), UI.GOLD))
	tabs.add_child(UI.chip("ARQUIVO", tab == "hist", func(): tab = "hist"; refresh(), UI.GOLD))
	box.add_child(tabs)
	match tab:
		"disp": _available(s)
		"rotina": _routine(s)
		"hist": _history(s)
		_: _active(s)

func _cat_head(v: VBoxContainer, d: Dictionary, st_txt: String, st_col: Color) -> void:
	var h := UI.hbox(12)
	var ic := UI.tex(Assets.lib_icon(String(CAT_ICON.get(d.cat, "alvo"))), Vector2(56, 56))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(String(d.t), UI.FS - 1, UI.WHITE, true))
	tv.add_child(UI.small("%s · %s" % [MissionSys.CAT_NAME.get(d.cat, d.cat), st_txt], st_col))
	h.add_child(tv)
	v.add_child(h)

func _mission_card(s: Dictionary, e: Dictionary) -> void:
	var d := MissionSys.def(String(e.id))
	var col: Color = CAT_COL.get(d.cat, UI.GOLD)
	var c := UI.card(col.darkened(0.35))
	var v := UI.vbox(8)
	c.add_child(v)
	var on: bool = e.st == "ativa"
	_cat_head(v, d, MissionSys.ST_NAME[e.st], UI.GREEN if on else UI.GOLD)
	v.add_child(UI.label(String(d.d), UI.FS - 3, UI.MUTED))
	var pr := DialogueSys.promise_for(s, String(e.id))
	if not pr.is_empty():
		v.add_child(UI.small("Promessa feita %s: quebrar a palavra pesa na relação" % DialogueSys.WHO_TO.get(pr.who, pr.who), UI.GOLD))
	if on:
		for i in d.obj.size():
			var o: Dictionary = d.obj[i]
			var p := MissionSys.obj_progress(s, e, i)
			var n := float(o.n)
			var is_f := String(o.k) in ["avg_r", "best_r", "ss:avg"]
			var txt := ("%.1f / %.1f" % [p, n]) if is_f else ("%d / %d" % [int(p), int(n)])
			UI.stat(v, String(o.t), clampf(p, 0, n), n, UI.GREEN if p >= n else col, txt)
	else:
		var objs := []
		for o in d.obj:
			objs.append("%s: %s" % [o.t, ("%.1f" % float(o.n)) if String(o.k) in ["avg_r", "best_r", "ss:avg"] else str(int(o.n))])
		v.add_child(UI.small("Objetivo: " + "; ".join(objs), UI.WHITE))
	v.add_child(UI.small(MissionSys.deadline_text(s, e), UI.GOLD if not on or int(e.get("left", -1)) != 0 else UI.RED))
	v.add_child(UI.small("Recompensa: " + MissionSys.reward_text(d), UI.GREEN))
	var ft := MissionSys.fail_text(d)
	if ft != "": v.add_child(UI.small("Se falhar: " + ft, UI.RED))
	var bh := UI.hbox(8)
	if on:
		bh.add_child(UI.button("DESISTIR", func(): _confirm_cancel(s, String(e.id)), "ghost", 70))
	else:
		var full := MissionSys.active_count(s) >= MissionSys.MAX_ACTIVE
		var acc := UI.button("ACEITAR" if not full else "LIMITE DE %d ATIVAS" % MissionSys.MAX_ACTIVE, func():
			if MissionSys.accept(s, String(e.id)):
				GameManager.toast("Missão aceita: %s" % d.t, "ok")
				tab = "ativas"
				_commit(), "green", 70)
		acc.disabled = full
		bh.add_child(acc)
		bh.add_child(UI.button("RECUSAR", func():
			MissionSys.decline(s, String(e.id))
			_commit(), "ghost", 70))
	v.add_child(bh)
	box.add_child(c)

func _confirm_cancel(s: Dictionary, id: String) -> void:
	var d := MissionSys.def(id)
	var ct := MissionSys.fx_text(d.get("cancel", {}).get("fx", {}))
	var body := "Desistir de \"%s\"? A missão fica como cancelada no histórico." % d.t + ("\nConsequência: " + ct if ct != "" else "")
	if main and main.has_method("modal"):
		main.modal("DESISTIR DA MISSÃO", body, [{"t": "DESISTIR", "cb": func():
			MissionSys.cancel(s, id)
			_commit()}, {"t": "CONTINUAR TENTANDO", "style": "ghost"}], null, {}, UI.RED)
	else:
		MissionSys.cancel(s, id)
		_commit()

func _commit() -> void:
	GameManager.save_now()
	GameManager.changed()
	refresh()

func _empty(t: String) -> void:
	var c := UI.card()
	c.add_child(UI.label(t, UI.FS - 2, UI.MUTED))
	box.add_child(c)

func _active(s: Dictionary) -> void:
	var l := MissionSys.list(s, "ativa")
	if l.is_empty():
		_empty("Nenhuma missão ativa. Veja as disponíveis: novas ofertas chegam conforme a carreira avança.")
	for e in l: _mission_card(s, e)

func _available(s: Dictionary) -> void:
	var l := MissionSys.list(s, "disponivel")
	if l.is_empty():
		_empty("Nenhuma oferta agora. Técnico, diretoria, patrocinadores e empresário fazem propostas com o passar dos dias.")
	for e in l: _mission_card(s, e)

func _history(s: Dictionary) -> void:
	var h: Array = s.missions.hist
	if h.is_empty():
		_empty("Ainda não há missões encerradas.")
		return
	var v := UI.section(box, "ENCERRADAS", UI.GOLD)
	for it in h:
		var d := MissionSys.def(String(it.id))
		if d.is_empty(): continue
		var col := UI.GREEN if it.st == "concluida" else (UI.RED if it.st == "falhou" else UI.MUTED)
		var row := UI.vbox(2)
		row.add_child(UI.label("%s  ·  %s" % [d.t, MissionSys.ST_NAME.get(it.st, it.st)], UI.FS - 3, col, true))
		var extra := MissionSys.fx_text(it.get("fx", {}))
		if String(it.get("why", "")) != "": extra = String(it.why)
		row.add_child(UI.small("Temporada %d%s" % [int(it.seas), ("  ·  " + extra) if extra != "" else ""]))
		v.add_child(row)

func _routine(s: Dictionary) -> void:
	_promises(s)
	# metas da semana (WeeklyGoals)
	if s.has("wg"):
		var wv := UI.section(box, "METAS DA SEMANA", UI.GREEN)
		for g in s.wg.goals:
			var pr: int = mini(WeeklyGoals.progress(s, g), WeeklyGoals.target(g))
			UI.stat(wv, String(g.t), pr, WeeklyGoals.target(g), UI.GREEN, "%d/%d" % [pr, WeeklyGoals.target(g)])
		wv.add_child(UI.small("+20 XP por meta · todas: +€ 200 e moral +3" + ("  ·  BÔNUS GARANTIDO!" if s.wg.bonus else "")))
	# desafio do treinador (CoachChallenge)
	var c: Dictionary = CoachChallenge.S(s)
	var cv := UI.section(box, "DESAFIO DO TREINADOR", UI.RED)
	match String(c.st):
		"offer":
			cv.add_child(UI.label("Evoluir %s de %d para %d em 21 dias." % [Data.attr_name(c.k), int(c.b), int(c.b) + 2], UI.FS - 3))
			var bh := UI.hbox(8)
			bh.add_child(UI.button("ACEITAR", func():
				CoachChallenge.accept(s)
				GameManager.toast(CoachChallenge.accept_msg(s), "coach")   # v26.2
				_commit(), "green", 70))
			bh.add_child(UI.button("AGORA NÃO", func():
				CoachChallenge.refuse(s)
				GameManager.toast("Desafio recusado · Técnico −1", "info")   # v26.2
				_commit(), "ghost", 70))
			cv.add_child(bh)
		"on":
			var g2 := maxi(0, int(s.a[c.k]) - int(c.b))
			UI.stat(cv, "%s (faltam %d dias)" % [Data.attr_name(c.k), maxi(0, int(c.dl) - CoachChallenge.abs_day(s))], g2, 2, UI.RED, "%d/2" % g2)
			cv.add_child(UI.small("Vale o que você evoluir treinando; pontos de nível não contam."))   # v26.2
		_:
			cv.add_child(UI.small("Sem desafio no momento. Cumpridos: %d · não cumpridos: %d" % [int(c.done), int(c.fail)]))
	# diretoria (BoardSys)
	if s.has("board"):
		var bv := UI.section(box, "DIRETORIA", UI.BLUE)
		bv.add_child(UI.label("Meta da temporada: %s" % s.board.label, UI.FS - 3))
		UI.stat(bv, "Confiança da diretoria", float(s.board.conf), 100, UI.BLUE)
	# objetivos da temporada (SeasonSys)
	if s.has("objectives"):
		var ov := UI.section(box, "OBJETIVOS DA TEMPORADA", UI.GOLD)
		for o in s.objectives:
			var done := SeasonSys.objective_done(s, o)
			var val := SeasonSys.objective_value(s, o)
			var txt := "%.2f" % val if o.k == "avg" else str(int(val))
			ov.add_child(UI.label(("[OK] " if done else "[  ] ") + String(o.t) + "  (" + txt + ")", UI.FS - 3, UI.GREEN if done else UI.WHITE))

## Promessas (DialogueSys): abertas e quantas vezes você cumpriu ou quebrou a palavra com cada um.
func _promises(s: Dictionary) -> void:
	DialogueSys.ensure(s)
	var pv := UI.section(box, "PROMESSAS", UI.GOLD)
	var op := DialogueSys.open_promises(s)
	if op.is_empty():
		pv.add_child(UI.small("Nenhuma promessa em aberto. Nas conversas, prometer abre uma missão; cumprir ou quebrar muda a próxima conversa."))
	for p in op:
		var e: Dictionary = s.missions.on.get(p.m, {})
		pv.add_child(UI.label("%s: %s" % [DialogueSys.cap_first(String(DialogueSys.WHO_TO.get(p.who, p.who))), p.t], UI.FS - 3, UI.WHITE, true))
		if not e.is_empty(): pv.add_child(UI.small(MissionSys.deadline_text(s, e), UI.GOLD))
	var rows := []
	for who in DialogueSys.WHO:
		var m := DialogueSys.peek(s, who)
		if m.is_empty() or int(m.get("kept", 0)) + int(m.get("broken", 0)) == 0: continue
		rows.append("%s: %d cumprida(s), %d quebrada(s)%s" % [DialogueSys.cap_first(String(DialogueSys.WHO[who])), int(m.kept), int(m.broken), " · duvida de você" if DialogueSys.doubt(s, who) else ""])
	for r in rows:
		pv.add_child(UI.small(r, UI.MUTED))
