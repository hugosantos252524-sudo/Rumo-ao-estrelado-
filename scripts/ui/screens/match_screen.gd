extends Screen

## PARTIDA: pré-jogo -> partida narrativa (narração + escolhas + consequências) -> fim de jogo compacto.

func _init() -> void:
	cascade_in = false   # tem entrada própria (logo / intro da partida)

var ms: MatchEngine
var queue: Array = []
var feed: VBoxContainer
var action_box: VBoxContainer
var score_lbl: Label
var min_lbl: Label
var time_bar: ProgressBar
var pitch: PitchView
var crowd: Control
var _intro_done := false
var flow := MatchFlow.new()   # v21.2: etapa atual da partida (uma cena de cinema por vez)

## v21.2: força "de tabela" do adversário (sem o sorteio do dia e sem a dificuldade): o elenco
## fictício fixo do clube fica estável de um jogo para o outro.
func _opp_base(s: Dictionary, entry: Dictionary, opp: String) -> float:
	match String(entry.get("comp", "liga")):
		"liga":
			for t in s.get("lg", {}).get("t", []):
				if String(t.n) == opp: return float(t.s)
		"copa": return float(s.get("cup", {}).get("s", 60))
		"continental": return float(s.get("cont", {}).get("s", 60))
		"regional": return float(RegionalSys.opp(s, int(entry.get("ri", 0))).get("s", 60))
		"selecao": return float(entry.get("s", 75))
	return 60.0

## v21.2: escalações dos dois times: {home, away, mine, opp}. Seu time vem do elenco do save (na
## seleção, de um elenco fixo da seleção); o adversário, do elenco fictício fixo do clube.
func _lineups(s: Dictionary, entry: Dictionary, opp: String, home: bool) -> Dictionary:
	var comp := String(entry.get("comp", "liga"))
	var us: String = s.club if comp != "selecao" else "Seleção"
	var sq: Array = s.get("squad", [])
	if comp == "selecao":
		var ns := Lineups.opp_squad(s, "Seleção:" + String(s.get("nat", "Brasil")), 74.0)
		sq = (ns.xi as Array) + (ns.bench as Array)
	var my := Lineups.mine(s, sq, float(s.get("coach", 50)) < 35)
	var op := Lineups.opp_squad(s, opp, _opp_base(s, entry, opp))
	var mt := {"name": us, "crest": Assets.crest(us), "cols": Data.team_colors(us), "lineup": my, "mine": true, "tag": "MANDANTE" if home else "VISITANTE"}
	var ot := {"name": opp, "crest": Assets.crest(opp), "cols": Data.team_colors(opp), "lineup": op, "mine": false, "tag": "VISITANTE" if home else "MANDANTE"}
	return {"home": mt if home else ot, "away": ot if home else mt, "mine": mt, "opp": ot}

## Jogo de hoje no calendário ({} se não houver).
func _today_entry(s: Dictionary) -> Dictionary:
	var md := CalendarSys.next_match_day(s)
	if md < 0 or md != int(s.day): return {}
	return s.cal[md]

## Índice da vaga do capitão numa escalação (para a cerimônia no campo).
static func _cap_slot(l: Dictionary) -> int:
	var xi: Array = l.get("xi", [])
	for i in xi.size():
		if xi[i].get("cap", false): return int(xi[i].get("sl", i))
	return -99

## Abertura estilo transmissão: escudos entram pelos lados, VS com flash, competição/estádio/clima,
## herói surgindo. Toque para pular.
func _intro() -> void:
	_intro_done = true
	var s := S()
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(layer)
	_free_with_screen(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.01, 0.02, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	# v18.0: abertura de transmissão: estádio ao fundo com zoom lento e refletores varrendo
	var vp0: Vector2 = main.size
	var stad := UI.tex(Assets.bg("jogo" if not ms.night else "menu_estadio"), vp0, true)
	stad.set_anchors_preset(Control.PRESET_FULL_RECT)
	stad.modulate = Color(0.5, 0.42, 0.46, 0.0)
	stad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(stad)
	stad.pivot_offset = vp0 / 2.0
	var stw := stad.create_tween().set_parallel(true)
	stw.tween_property(stad, "modulate:a", 1.0, 0.5)
	stw.tween_property(stad, "scale", Vector2(1.12, 1.12), 3.4).from(Vector2(1.0, 1.0)).set_trans(Tween.TRANS_SINE)
	Motion.stadium_beams(layer)
	AudioManager.sfx("riser")
	var crowd2 := FX.Crowd.new()
	crowd2.set_anchors_preset(Control.PRESET_FULL_RECT)
	crowd2.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(crowd2)
	var vp: Vector2 = main.size
	var mine: String = s.club if ms.comp != "selecao" else "Seleção"
	# v21.2: o mandante fica à esquerda (como numa transmissão), com MANDANTE e VISITANTE escritos
	var home_n: String = mine if ms.home else String(ms.opp)
	var away_n: String = String(ms.opp) if ms.home else mine
	var lc := UI.tex(Assets.crest(home_n), Vector2(240, 240))
	lc.size = Vector2(240, 240)
	lc.position = Vector2(-260, vp.y * 0.22)
	layer.add_child(lc)
	var rc := UI.tex(Assets.crest(away_n), Vector2(240, 240))
	rc.size = Vector2(240, 240)
	rc.position = Vector2(vp.x + 20, vp.y * 0.22)
	layer.add_child(rc)
	var ln := UI.disp(home_n.to_upper(), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	ln.size = Vector2(300, 50)
	ln.position = Vector2(40 - 30, vp.y * 0.22 + 250)
	ln.modulate.a = 0
	layer.add_child(ln)
	var rn := UI.disp(away_n.to_upper(), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	rn.size = Vector2(300, 50)
	rn.position = Vector2(vp.x - 300 - 10, vp.y * 0.22 + 250)
	rn.modulate.a = 0
	layer.add_child(rn)
	for side_tag in [[ln, "MANDANTE"], [rn, "VISITANTE"]]:
		var tl := UI.label(String(side_tag[1]), 18, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		tl.size = Vector2(300, 24)
		tl.position = Vector2(0, 46)
		(side_tag[0] as Control).add_child(tl)
	var vs := UI.disp("VS", 130, UI.RED, HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE)
	vs.size = Vector2(240, 150)
	vs.position = Vector2(vp.x / 2 - 120, vp.y * 0.22 + 40)
	vs.pivot_offset = Vector2(120, 75)
	vs.scale = Vector2(3, 3)
	vs.modulate.a = 0
	layer.add_child(vs)
	var comp: String = Data.stage(s.stage).n if ms.comp == "liga" else ("Copa Nacional" if ms.comp == "copa" else ("Copa Continental" if ms.comp == "continental" else (RegionalSys.NAME if ms.comp == "regional" else "Seleção")))
	var wname := {"sol": "Sol", "nublado": "Nublado", "chuva": "Chuva", "calor": "Calor"}
	var rod := (" · RODADA %d" % (ms.round_idx + 1)) if ms.comp == "liga" and ms.round_idx >= 0 else ""
	var info := UI.label("%s%s\n%s · %s · %s%s" % [comp.to_upper(), rod, Data.league_team(s.club if ms.home else ms.opp).get("estadio", "Estádio"), ms.kick, wname.get(ms.weather, ""), " · Noite" if ms.night else ""], 26, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	info.size = Vector2(vp.x - 40, 90)
	info.position = Vector2(20, vp.y * 0.22 + 345)
	info.modulate.a = 0
	layer.add_child(info)
	var hero := UI.tex(Assets.hero_body(s.hero), Vector2(260, 540))
	hero.size = Vector2(260, 540)
	hero.position = Vector2(vp.x / 2 - 130, vp.y + 20)
	layer.add_child(hero)
	Motion.sprite_rim(hero, UI.GOLD, 0.7)
	# faixas de cinema + selo de transmissão
	for top_b in [true, false]:
		var lb := ColorRect.new()
		lb.color = Color.BLACK
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.size = Vector2(vp.x, vp.y * 0.07)
		lb.position = Vector2(0, -lb.size.y if top_b else vp.y)
		layer.add_child(lb)
		lb.create_tween().tween_property(lb, "position:y", 0.0 if top_b else vp.y - lb.size.y, 0.3).set_trans(Tween.TRANS_CUBIC)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", UI.sb(UI.RED, Color.TRANSPARENT, 0, 6, 10))
	tag.add_child(UI.disp("AO VIVO  ·  TRANSMISSÃO OFICIAL", 26, Color.WHITE))
	tag.position = Vector2(-420, vp.y * 0.07 + 14)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tag)
	tag.create_tween().tween_property(tag, "position:x", 20.0, 0.35).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var skip := UI.label("toque para pular", 18, Color(1, 1, 1, 0.5), false, HORIZONTAL_ALIGNMENT_CENTER)
	skip.size = Vector2(vp.x, 30)
	skip.position = Vector2(0, vp.y - 60)
	layer.add_child(skip)
	var skipped := [false]
	bg.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed: skipped[0] = true)
	crowd2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AudioManager.sfx("whoosh")
	var tw := layer.create_tween().set_parallel(true)
	tw.tween_property(lc, "position:x", 40.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(rc, "position:x", vp.x - 280.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ln, "modulate:a", 1.0, 0.3).set_delay(0.4)
	tw.tween_property(rn, "modulate:a", 1.0, 0.3).set_delay(0.4)
	tw.tween_property(vs, "scale", Vector2.ONE, 0.3).set_delay(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(vs, "modulate:a", 1.0, 0.15).set_delay(0.5)
	var vsc := Vector2(vp.x / 2, vp.y * 0.22 + 115)
	tw.tween_callback(func():
		FX.flash(layer, Color.WHITE, 0.5, 0.35)
		Motion.rays(layer, vsc, vp.x * 1.4, UI.RED.lightened(0.25), -1.0, 0.5, 16.0)
		Motion.flare(layer, vsc, Color.WHITE, 520, 0.6)
		Motion.ring(layer, vsc, UI.GOLD, 640, 0.6)
		Motion.speedlines(layer, 1.1, Color.WHITE, 0.28)
		vs.move_to_front()
		crowd2.cheer()
		FX.shake(layer, 8.0, 0.3)
		AudioManager.sfx("impact")
		AudioManager.sfx("horn")).set_delay(0.62)
	Motion.shine_tex(lc, 2.2, 0.6)
	Motion.shine_tex(rc, 2.2, 0.6)
	tw.tween_property(info, "modulate:a", 1.0, 0.3).set_delay(0.8)
	tw.tween_property(hero, "position:y", vp.y * 0.22 + 430.0, 0.55).set_delay(0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3300 and not skipped[0] and is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree(): return
	AudioManager.sfx("whistle")
	var out := layer.create_tween()
	out.tween_property(layer, "modulate:a", 0.0, 0.25)
	await out.finished
	if is_instance_valid(layer):
		if layer.get_parent(): layer.get_parent().remove_child(layer)
		layer.queue_free()
## v21.2: tudo antes do apito, uma cena por vez: abertura do confronto > escalações dos dois times >
## entrada em campo (jogos grandes) > cerimônia no meio-campo > saída de bola. Nenhuma cena mexe
## no relógio ou no placar (o motor só anda no primeiro _step, depois disto).
## Turbo: só a abertura (que já pula com um toque). Animações reduzidas: escalações sem animação,
## sem entrada nem cerimônia.
func _pre_kickoff() -> void:
	var s := S()
	if flow.begin("PRE_MATCH_INTRO"):
		await _intro()
		flow.end("PRE_MATCH_INTRO")
	if not is_inside_tree(): return
	var turbo := _spd() >= 2.0
	var entry := _today_entry(s)
	if not turbo and not entry.is_empty() and flow.begin("LINEUP_PRESENTATION"):
		var d := _lineups(s, entry, String(ms.opp), ms.home)
		d.auto = true
		_lineup_data = d
		await LineupScene.run(main.overlay, d)
		flow.end("LINEUP_PRESENTATION")
		if not is_inside_tree(): return
	var big := _big_match()
	var entered := false
	# v22.7 (Fase 05): entrada em campo no estádio 3D (porte, céu, clima e torcida do jogo, os mesmos
	# dos lances). Jogo grande: completa (túnel inflável e alinhamento); jogo comum: curta (plano geral
	# e alinhamento). Se a cena não abrir, segue a entrada de antes (cinema 2D / minicampo).
	if Stadium3D.enabled() and not turbo and flow.begin("PLAYER_ENTRANCE"):
		entered = await Stadium3D.play(main.overlay, _stadium_opts("entrada" if not big.is_empty() else "curta"))
		flow.end("PLAYER_ENTRANCE")
		if not is_inside_tree(): return
	if not entered and not big.is_empty() and HeroAnim.available() and not Motion.reduced() and not turbo and flow.begin("PLAYER_ENTRANCE"):
		var mine: String = s.club if String(big.comp) != "selecao" else "Seleção"
		await GoalScene.play_entrance(main.overlay, String(s.hero), Data.team_colors(mine), String(big.title), "%s x %s" % [mine, big.opp], Data.team_colors(String(big.opp)))
		flow.end("PLAYER_ENTRANCE")
		entered = true
		if not is_inside_tree(): return
	# v21.3: entrada em campo em todos os jogos. Jogo comum: versão curta no próprio campo (arbitragem
	# e os dois times saem do túnel em fila). Jogo grande: a cena de cinema acima já foi a entrada,
	# então o campo começa direto do alinhamento.
	var walked := entered
	var cine := "TEAM_ALIGNMENT" if walked else "PLAYER_ENTRANCE"
	if is_instance_valid(pitch) and pitch.live and not Motion.reduced() and not turbo and flow.begin(cine):
		_scroll_to_pitch()
		_skip_live = false
		var caps := [-99, -99]
		if not _lineup_data.is_empty():
			caps = [_cap_slot(_lineup_data.mine.lineup), _cap_slot(_lineup_data.opp.lineup)]
		var on_phase := func(ph: int) -> void:
			if ph == 1 and flow.current_cine() == "PLAYER_ENTRANCE":
				flow.end("PLAYER_ENTRANCE")
				flow.begin("TEAM_ALIGNMENT")
		pitch.cer_phase_changed.connect(on_phase)
		await pitch.ceremony(caps, func() -> bool: return _skip_live, _spd(), not walked)
		if is_instance_valid(pitch) and pitch.cer_phase_changed.is_connected(on_phase):
			pitch.cer_phase_changed.disconnect(on_phase)
		_skip_live = false
		flow.end("PLAYER_ENTRANCE")
		flow.end("TEAM_ALIGNMENT")
		if not is_inside_tree(): return
	elif not legacy_pitch() and not Motion.reduced() and not turbo and flow.begin("TEAM_ALIGNMENT"):
		# v25.1: sem minicampo, o alinhamento é um momento curto antes do apito (a cena 3D da
		# entrada termina de sair enquanto isso). Toque na narração pula.
		var us_n: String = String(s.club) if ms.comp != "selecao" else "Seleção"
		FX.banner(self, "OS TIMES SE ALINHAM", UI.GOLD, "%s x %s" % [us_n, String(ms.opp)], 0.8)
		_skip_live = false
		var t_al := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t_al < 900 and not _skip_live:
			await get_tree().process_frame
			if not is_inside_tree(): return
		_skip_live = false
		flow.end("TEAM_ALIGNMENT")
	flow.mark("KICKOFF")

var _lineup_data: Dictionary = {}

## Camadas que a partida põe por cima de tudo (abertura, replay) somem junto com a tela:
## trocar de tela no meio da animação nunca deixa uma camada presa na frente do jogo.
func _free_with_screen(layer: Control) -> void:
	var wl: WeakRef = weakref(layer)
	tree_exiting.connect(func():
		var l: Control = wl.get_ref()
		if l:
			if l.get_parent(): l.get_parent().remove_child(l)
			l.queue_free(), CONNECT_ONE_SHOT)

var running := false
var show_details := false
var speed := 0.55
# relógio/placar mostrados (avançam com a narração, não pulam para o fim do trecho)
var _shown_min := 0
var _shown_sc := [0, 0]
var _clock_tw: Tween
var _skip_live := false
var _live_hint: Label
# barra de PRESSÃO (quem está por cima no jogo agora)
var _mom := 0.5
var _mom_base := 0.5
var _mom_bar: Control

func build() -> void:
	var s := S()
	# v22.5: a partida ao vivo é imersiva (sem as barras gerais); antes e depois, barra de contexto
	if main and main.has_method("relayout"): main.relayout.call_deferred()
	_unpin_board()
	if GameManager.match_session:
		Lance3D.preload_scene()   # v22.3: a cena 3D carrega em segundo plano enquanto o jogo começa
		Play3D.preload_scene()    # v22.4: e a da construção de jogadas (passe e drible)
		Defense3D.preload_scene()  # v22.6: e a da defesa
		Stadium3D.preload_scene()  # v22.7: e a do estádio (entrada em campo e cerimônia)
		_live()
		return
	var e := GameManager.today()
	if e.t == CalendarSys.PARTIDA and e.done and s.has("last_match") and int(s.last_match.get("day", s.last_match.get("d", -1))) == int(s.day):
		_end_view(s.last_match)
		return
	_pre(s, e)

# ---------- pré-jogo ----------
func _pre(s: Dictionary, e: Dictionary) -> void:
	var md := CalendarSys.next_match_day(s)
	var today_match: bool = e.t == CalendarSys.PARTIDA and not e.done
	if md < 0:
		header("PARTIDA", "Sem jogos restantes nesta temporada.")
	else:
		var me: Dictionary = s.cal[md]
		var v := UI.section(box, "PRÓXIMO JOGO" if not today_match else "HOJE TEM JOGO!", UI.RED)
		var opp := _opp_name(s, me)
		var home := true if me.get("comp", "liga") != "liga" else LeagueSys.is_home(s, int(me.round))
		var row := UI.hbox(10)
		row.add_child(_team(s.club if me.get("comp", "") != "selecao" else "Seleção", Assets.crest(s.club if me.get("comp", "") != "selecao" else "Seleção")))
		row.add_child(UI.label("x", UI.FS + 16, UI.RED, true, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(_team(opp, Assets.crest(opp)))
		v.add_child(row)
		v.add_child(UI.label(CalendarSys.describe(s, md), UI.FS - 2, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.small("%s · %s · %s" % [CalendarSys.date_str(s, md), "em casa" if home else "fora de casa", Data.league_team(s.club).get("estadio", "") if home else Data.league_team(opp).get("estadio", "estádio adversário")]))
		if me.get("comp", "liga") == "liga" and s.has("lg"):
			# raio-x do adversário na tabela: posição, pontos e campanha
			var tb: Array = LeagueSys.table(s)
			for pi in tb.size():
				if tb[pi].n == opp:
					var r: Dictionary = tb[pi]
					var my_pos := LeagueSys.position(s)
					var info := "%s: %dº lugar · %d pts · %dV %dE %dD · %d gols pró, %d contra" % [opp, pi + 1, int(r.p), int(r.w), int(r.e), int(r.l), int(r.gf), int(r.ga)]
					var tag := "  ·  CONFRONTO DIRETO" if absi(pi + 1 - my_pos) <= 1 and int(r.j) > 0 else ""
					v.add_child(UI.label(info + tag, UI.FS - 5, UI.MUTED if tag == "" else UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER))
					break
		if RivalSys.is_rival_team(s, opp):
			v.add_child(UI.badge("CLÁSSICO PESSOAL: %s joga lá" % s.rv.n, UI.GOLD))
		if today_match and GameManager.can_play():
			if legacy_pitch():
				v.add_child(UI.label("ESCALAÇÃO · 4-3-3", UI.FS - 4, UI.GOLD, true))
				var lp := PitchView.new()
				lp.number = int(s.num)
				lp.custom_minimum_size.y = 420
				lp.clip_contents = true   # v19.7: placas e torcida não passam da borda do cartão
				v.add_child(lp)
				var my_team: String = s.club if me.get("comp", "") != "selecao" else "Seleção"
				UI.when_ready(lp, func():
					lp.set_colors(Data.team_colors(my_team), Data.team_colors(opp))
					lp.lineup(s.get("squad", []), String(s.nick), String(s.pos)))
			else:
				v.add_child(_lineup_list(_lineups(s, me, opp, home).mine.lineup))
			if float(s.coach) < 35:
				v.add_child(UI.badge("VOCÊ COMEÇA NO BANCO (técnico %d)" % int(s.coach), UI.GOLD))
			if not opp.begins_with("A definir"):
				var me_e: Dictionary = me
				var opp_e := opp
				v.add_child(UI.button("VER ESCALAÇÕES DOS DOIS TIMES", func():
					var d := _lineups(S(), me_e, opp_e, home)
					d.auto = false
					LineupScene.run(main.overlay, d), "ghost", 72))
			# conversa pré-jogo com o técnico
			var ch := UI.hbox(12)
			ch.add_child(UI.portrait(Assets.npc("coach", "determinado"), 86, UI.GOLD))
			ch.add_child(UI.label("\"Qual vai ser o seu papel hoje?\"", UI.FS - 1, UI.WHITE, true))
			v.add_child(ch)
			var role: String = s.get("match_role", "plano")
			var roles := [["ataque", "Liberdade p/ atacar", "Chute e drible +3% · defesa −2% · jogo mais aberto"],
				["plano", "Seguir o plano", "Sem alterações"],
				["marcacao", "Ajudar na marcação", "Desarme +4% · chute −2% · menos gols sofridos · técnico +1"]]
			var rh := UI.hbox(8)
			for rr in roles:
				var rid: String = rr[0]
				rh.add_child(UI.chip(rr[1], role == rid, func():
					s.match_role = rid
					GameManager.save_now()
					refresh(), UI.GOLD))
			v.add_child(rh)
			for rr in roles:
				if rr[0] == role: v.add_child(UI.small(rr[2]))
		if today_match:
			if GameManager.can_play():
				var tip := "Titular" if float(s.coach) >= 35 else "Começa no banco (confiança do técnico baixa)"
				v.add_child(UI.small("%s · Energia %d · Bônus tático +%d%%" % [tip, s.en, int(float(s.get("tb", 0)) * 100)]))
				var ib := UI.button("INICIAR PARTIDA", _begin, "green", 104)
				Motion.glow_pulse(ib, UI.GREEN)
				Motion.shine(ib, 2.8, 0.35, 16.0)
				v.add_child(ib)
				v.add_child(UI.button("SIMULAR (decisões automáticas)", _quick_sim, "ghost", 72))
			else:
				v.add_child(UI.label("Você não pode jogar hoje (%s)." % ("lesão" if GameManager.injured() else "suspensão"), UI.FS - 2, UI.GOLD))
				v.add_child(UI.button("ACOMPANHAR O JOGO", func(): main.result(GameManager.skip_match(), refresh)))
		else:
			v.add_child(UI.small("Faltam %d dia(s). Treine e chegue inteiro." % (md - int(s.day))))
	_table_card(s, 4)
	if s.has("last_match"):
		var lm: Dictionary = s.last_match
		var lv := UI.section(box, "ÚLTIMO JOGO")
		lv.add_child(UI.label("%s %d x %d %s · nota %.1f" % [s.club, lm.sc[0], lm.sc[1], lm.opp, lm.r], UI.FS - 2))

## v25.1: escalação em lista (titulares por setor, número, posição e força; reservas embaixo).
const POS_SHORT := {"Goleiro": "GOL", "Zagueiro": "ZAG", "Lateral": "LAT", "Volante": "VOL", "Meia": "MEI", "Ponta": "PON", "Atacante": "ATA"}
func _lineup_list(lu: Dictionary) -> Control:
	var v := UI.vbox(4)
	v.name = "EscalacaoLista"
	v.add_child(UI.label("ESCALAÇÃO · %s" % String(lu.get("f", "4-3-3")), UI.FS - 4, UI.GOLD, true))
	v.add_child(UI.small("TITULARES"))
	for p in (lu.get("xi", []) as Array):
		v.add_child(_lineup_row(p))
	var bench: Array = lu.get("bench", [])
	if not bench.is_empty():
		v.add_child(UI.small("RESERVAS"))
		var names: Array = []
		for p in bench:
			names.append("%d %s (%s)" % [int(p.get("num", 0)), String(p.get("n", "")).get_slice(" ", 0), String(POS_SHORT.get(String(p.get("pos", "")), String(p.get("pos", "")).left(3).to_upper()))])
		v.add_child(UI.label(" · ".join(names), UI.FS - 6, UI.MUTED, true))
	return v

func _lineup_row(p: Dictionary) -> Control:
	var hero := bool(p.get("hero", false))
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UI.sb(Color("#2a2210") if hero else Color(1, 1, 1, 0.04), UI.GOLD if hero else Color.TRANSPARENT, 2 if hero else 0, 8, 4))
	var h := UI.hbox(10)
	var pos := String(p.get("slot_pos", p.get("pos", "")))
	var pl := UI.label(String(POS_SHORT.get(pos, pos.left(3).to_upper())), 15, UI.GOLD if hero else UI.MUTED, true)
	pl.custom_minimum_size.x = 52
	pl.autowrap_mode = TextServer.AUTOWRAP_OFF
	pl.size_flags_horizontal = Control.SIZE_FILL
	h.add_child(pl)
	var nl := UI.label(str(int(p.get("num", 0))), 18, UI.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	nl.custom_minimum_size.x = 40
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.size_flags_horizontal = Control.SIZE_FILL
	h.add_child(nl)
	var nm := String(p.get("n", "")) + ("  (C)" if p.get("cap", false) else "")
	var name_l := UI.label(nm, UI.FS - 4, UI.GOLD if hero else UI.WHITE, hero)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name_l)
	if hero:   # selo fora do nome: nunca é cortado pelas reticências
		var you := UI.label("VOCÊ", 13, Color("#1a1204"), true, HORIZONTAL_ALIGNMENT_CENTER)
		you.name = "SeloVoce"
		you.autowrap_mode = TextServer.AUTOWRAP_OFF
		var yp := PanelContainer.new()
		yp.add_theme_stylebox_override("panel", UI.sb(UI.GOLD, Color.TRANSPARENT, 0, 6, 3))
		yp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		yp.add_child(you)
		h.add_child(yp)
	var ol := UI.label(str(int(p.get("ovr", 0))), 16, UI.GREEN if int(p.get("ovr", 0)) >= 70 else UI.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ol.custom_minimum_size.x = 40
	ol.size_flags_horizontal = Control.SIZE_FILL
	ol.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(ol)
	row.add_child(h)
	return row

func _opp_name(s: Dictionary, me: Dictionary) -> String:
	match me.get("comp", "liga"):
		"liga": return s.lg.t[LeagueSys.opponent_index(s, int(me.round))].n
		"copa": return String(s.cup.opp) if String(s.cup.opp) != "" else "A definir (sorteio)"
		"continental": return String(s.cont.opp) if String(s.cont.opp) != "" else "A definir (sorteio)"
		"regional": return String(RegionalSys.opp(s, int(me.get("ri", 0))).n)
	return me.get("opp", "?")

func _team(n: String, crest: Texture2D) -> VBoxContainer:
	var v := UI.vbox(4)
	v.add_child(UI.tex(crest, Vector2(0, 110)))
	v.add_child(UI.label(n, UI.FS - 2, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	return v

func _table_card(s: Dictionary, n: int) -> void:
	var tv := UI.section(box, "TABELA · " + LeagueSys.title(s))
	var tb := LeagueSys.table(s)
	for i in mini(tb.size(), n if n > 0 else 99):
		var r: Dictionary = tb[i]
		var me: bool = r.n == s.club
		tv.add_child(UI.label("%d. %s   %d pts  (%dJ %dV %dE %dD  %d:%d)" % [i + 1, r.n, r.p, r.j, r.w, r.e, r.l, r.gf, r.ga], UI.FS - 4, UI.GOLD if me else UI.WHITE, me))

func _quick_sim() -> void:
	GameManager.start_match()
	GameManager.match_session.simulate_rest()
	_simulated = true
	_finish()

var _starting := false
func _begin() -> void:
	if _starting or GameManager.match_session != null: return
	_starting = true
	flow.reset()
	# v21.2: a entrada em campo dos jogos grandes agora vem depois da abertura e das escalações
	# (ordem da transmissão: confronto > escalações > entrada > cerimônia > apito), em _pre_kickoff
	# stinger de transmissão: as faixas cobrem a tela e a partida abre por baixo delas
	# referência fraca: se a tela for liberada antes do meio do stinger, o callback não toca nela
	var me: WeakRef = weakref(self)
	var mn: Node = main
	Motion.stinger(main.overlay, func():
		var scr = me.get_ref()
		if scr == null: return
		scr._starting = false
		# só abre a partida se esta ainda for a tela atual (nada de partida rodando por baixo de outra)
		if not scr.is_inside_tree() or scr.is_queued_for_deletion() or not is_instance_valid(mn) or mn.current != scr: return
		GameManager.start_match()
		scr._whistle()
		scr.refresh())

## v19.5: o jogo de hoje merece entrada em campo? Devolve {title, opp, comp} ou {} se for um jogo comum.
func _big_match() -> Dictionary:
	var s := S()
	var md := CalendarSys.next_match_day(s)
	if md < 0 or md != int(s.day): return {}
	var me: Dictionary = s.cal[md]
	var comp := String(me.get("comp", "liga"))
	var desc := CalendarSys.describe(s, md)
	var opp := _opp_name(s, me)
	var title := ""
	if desc.ends_with("· Final"): title = "FINAL!"
	elif int(s.get("gm", 1)) == 0: title = "ESTREIA!"
	elif comp == "selecao": title = "SELEÇÃO!"
	elif comp == "continental": title = "NOITE CONTINENTAL"
	if title == "": return {}
	return {"title": title, "opp": opp, "comp": comp}


## Placar grande da interface clássica (até a v22.4).
func _board_classic(s: Dictionary) -> void:
	var sc := UI.card(UI.RED, Color("#0c0507"))
	crowd = FX.Crowd.new()
	sc.add_child(crowd)
	var sv := UI.vbox(4)
	var sh := UI.hbox(8)
	sh.add_child(_side(s.club if ms.comp != "selecao" else "Seleção", Assets.crest(s.club if ms.comp != "selecao" else "Seleção")))
	var mid := UI.vbox(-6)
	score_lbl = UI.disp("%d - %d" % [ms.sc[0], ms.sc[1]], 96, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER, UI.RED)
	mid.add_child(score_lbl)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UI.glow(UI.sb(UI.RED, Color("#ff8a96"), 1, 10, 8), UI.RED, 8))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_et_on = ms.et
	GoalScene.extra_time = _et_on
	min_lbl = UI.disp(MatchEngine.mlabel({"m": ms.minute, "mt": ms.minute_txt}) + "'", 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	pill.add_child(min_lbl)
	mid.add_child(pill)
	mid.add_child(_make_state_lbl())
	sh.add_child(mid)
	sh.add_child(_side(ms.opp, Assets.crest(ms.opp)))
	sv.add_child(sh)
	time_bar = UI.bar(ms.minute, 120 if _et_on else 90, UI.RED, 6)
	sv.add_child(time_bar)
	_mom_bar = _pressure_bar(s)
	sv.add_child(_mom_bar)
	var comp: String = Data.stage(s.stage).n if ms.comp == "liga" else ("Copa Nacional" if ms.comp == "copa" else ("Copa Continental" if ms.comp == "continental" else (RegionalSys.NAME if ms.comp == "regional" else "Seleção")))
	var wname := {"sol": "SOL", "nublado": "NUBLADO", "chuva": "CHUVA", "calor": "CALOR"}
	sv.add_child(UI.label(comp.to_upper() + ("  ·  CASA" if ms.home else "  ·  FORA") + "  ·  " + String(wname.get(ms.weather, "")) + ("  ·  NOITE" if ms.night else ""), 16, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
	sc.add_child(sv)
	box.add_child(sc)

# ======================================================================= HUB 2.0 (v22.5)
var _feed_card: Control
var paused := false

## Altura do campo: 330 px na clássica; no HUB 2.0 o campo cresce com a tela (sem as barras gerais).
func _pitch_h() -> int:
	if not ImmersiveMode.enabled(): return 330
	return int(clampf(get_viewport_rect().size.y * 0.42, 420.0, 680.0))

## Placar de transmissão: competição e rodada, escudos e siglas, placar, período e relógio, pausa.
func _board_hub2(s: Dictionary) -> void:
	var us: String = s.club if ms.comp != "selecao" else "Seleção"
	var sc := HubKit.card(UI.RED, 10)
	crowd = FX.Crowd.new()
	crowd.modulate.a = 0.55
	sc.add_child(crowd)
	var sv := UI.vbox(4)
	var top := UI.hbox(8)
	var comp: String = Data.stage(s.stage).n if ms.comp == "liga" else ("Copa Nacional" if ms.comp == "copa" else ("Copa Continental" if ms.comp == "continental" else (RegionalSys.NAME if ms.comp == "regional" else "Seleção")))
	var e := GameManager.today()
	var rd := ("  |  RODADA %d" % (int(e.round) + 1)) if ms.comp == "liga" and e.has("round") else ""
	var wname := {"sol": "SOL", "nublado": "NUBLADO", "chuva": "CHUVA", "calor": "CALOR"}
	var cl := UI.label(comp.to_upper() + rd + "  ·  " + ("CASA" if ms.home else "FORA") + "  ·  " + String(wname.get(ms.weather, "")) + ("  ·  NOITE" if ms.night else ""), 15, UI.GOLD, true)
	cl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cl.clip_text = true
	cl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(cl)
	var pb := Button.new()
	pb.name = "BtnPausa"
	pb.focus_mode = Control.FOCUS_NONE
	pb.text = "II"
	pb.tooltip_text = "Pausa"
	pb.custom_minimum_size = Vector2(80, 72)
	pb.add_theme_font_override("font", UI.display())
	pb.add_theme_font_size_override("font_size", 30)
	pb.add_theme_stylebox_override("normal", UI.sb(Color("#1a0c11"), Color("#5a1620"), 2, 16, 4))
	pb.add_theme_stylebox_override("hover", UI.sb(Color("#24101a"), UI.RED, 2, 16, 4))
	pb.add_theme_stylebox_override("pressed", UI.sb(Color("#24101a"), UI.RED, 2, 16, 4))
	UI.press_fx(pb)
	pb.pressed.connect(func():
		if not UI.tap_ok(): return
		AudioManager.sfx("click")
		pause_menu())
	top.add_child(pb)
	sv.add_child(top)
	var sh := UI.hbox(6)
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_child(_short_side(us, true))
	var mid := UI.vbox(-4)
	mid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	score_lbl = UI.disp("%d - %d" % [ms.sc[0], ms.sc[1]], 72, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER, UI.RED)
	score_lbl.custom_minimum_size.x = 190
	mid.add_child(score_lbl)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UI.glow(UI.sb(UI.RED, Color("#ff8a96"), 1, 10, 6), UI.RED, 6))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_et_on = ms.et
	GoalScene.extra_time = _et_on
	min_lbl = UI.disp(MatchEngine.mlabel({"m": ms.minute, "mt": ms.minute_txt}) + "'", 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	pill.add_child(min_lbl)
	mid.add_child(pill)
	mid.add_child(_make_state_lbl())
	sh.add_child(mid)
	sh.add_child(_short_side(ms.opp, false))
	sv.add_child(sh)
	time_bar = UI.bar(ms.minute, 120 if _et_on else 90, UI.RED, 5)
	sv.add_child(time_bar)
	_mom_bar = _pressure_bar(s)
	sv.add_child(_mom_bar)
	sc.add_child(sv)
	_pin_board(sc)

## v22.5: o placar fica preso no topo da tela, fora da rolagem (nunca sai de vista durante o jogo).
var _board_node: Control
func _pin_board(sc: Control) -> void:
	_board_node = sc
	sc.name = "PlacarFixo"
	sc.anchor_right = 1.0
	sc.offset_left = 22
	sc.offset_right = -22
	sc.offset_top = 10
	add_child(sc)
	var margin := get_child(0) as MarginContainer
	UI.when_ready(sc, func():
		if is_instance_valid(margin) and is_instance_valid(sc) and sc == _board_node:
			margin.add_theme_constant_override("margin_top", int(sc.size.y) + 20))

func _unpin_board() -> void:
	if _board_node and is_instance_valid(_board_node): _board_node.queue_free()
	_board_node = null
	var margin := get_child(0) as MarginContainer
	if margin: margin.add_theme_constant_override("margin_top", 14)

## Escudo + sigla de 3 letras (placar compacto).
func _short_side(n: String, left: bool) -> HBoxContainer:
	var h := UI.hbox(6)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_END if left else BoxContainer.ALIGNMENT_BEGIN
	var cr := UI.tex(Assets.crest(n), Vector2(64, 64))
	cr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UI.disp(HubKit.short3(n), 36, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.tooltip_text = n
	if left:
		h.add_child(l)
		h.add_child(cr)
	else:
		h.add_child(cr)
		h.add_child(l)
	return h

## Cartão do jogador no canto do campo: rosto, número, apelido, posição e fôlego na partida.
var _hero_fol: ProgressBar
func _hero_card(s: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.name = "CartaoJogador"
	p.add_theme_stylebox_override("panel", UI.sb(Color(0.05, 0.02, 0.03, 0.82), Color(UI.RED, 0.7), 2, 14, 6))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UI.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := UI.portrait(Assets.hero_face(s.hero, "determinado"), 52, UI.RED)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(f)
	var v := UI.vbox(0)
	v.custom_minimum_size.x = 118
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nl := UI.disp("%d %s" % [int(s.num), String(s.nick).to_upper()], 22, UI.WHITE)
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nl)
	var pl := UI.label(String(s.pos).to_upper().left(3), 13, UI.GOLD, true)
	pl.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(pl)
	_hero_fol = UI.bar(float(ms.fol), 100, HubKit.energy_color(int(ms.fol)), 7)
	v.add_child(_hero_fol)
	h.add_child(v)
	p.add_child(h)
	# preso ao canto inferior direito do campo (âncoras: acompanha o tamanho do campo)
	var ms0 := p.get_combined_minimum_size()
	p.anchor_left = 1.0
	p.anchor_top = 1.0
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -ms0.x - 10
	p.offset_top = -ms0.y - 10
	p.offset_right = -10
	p.offset_bottom = -10
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return p

func _update_hero_card() -> void:
	if _hero_fol and is_instance_valid(_hero_fol) and ms:
		_hero_fol.value = float(ms.fol)
		_hero_fol.add_theme_stylebox_override("fill", UI.bar_fill(HubKit.energy_color(int(ms.fol)), 7))

## Estado C (lance decisivo): no HUB 2.0 a narração e a barra de pressão recolhem enquanto você decide.
func _focus_ui(on: bool) -> void:
	if not ImmersiveMode.enabled(): return
	for n in ([_feed_card, _mom_bar] if legacy_pitch() else [_mom_bar]):
		if n and is_instance_valid(n): n.visible = not on
	if not on: _update_hero_card()

const READ_NAME := {"lenta": "LENTA", "normal": "NORMAL", "rapida": "RÁPIDA"}
const READ_NEXT := {"normal": "lenta", "lenta": "rapida", "rapida": "normal"}

## Estado H (pausa): o relógio, o minicampo e a narração param até CONTINUAR. Abre pelo botão II
## do placar ou pelo VOLTAR do Android. Sair = simular o resto (a partida nunca fica pela metade).
func pause_menu() -> void:
	if GameManager.match_session == null or main == null or main.modal_open: return
	if _lance_open: return   # v25.0: no meio do seu lance não há pausa (o lance termina primeiro)
	_set_paused(true)
	var spd := _spd()
	var sname := "NORMAL" if spd < 1.3 else ("RÁPIDA" if spd < 2.0 else "TURBO")
	var l3d: bool = SaveManager.settings.get("lance3d", true)
	main.modal("PARTIDA PAUSADA", "%s %d x %d %s\n%s' · o jogo espera você." % [S().club, int(ms.sc[0]), int(ms.sc[1]), ms.opp, MatchEngine.mlabel({"m": ms.minute, "mt": ms.minute_txt})], [
		{"t": "CONTINUAR"},
		{"t": "VELOCIDADE: " + sname, "style": "ghost", "cb": func():
			SaveManager.settings.match_speed = 1.6 if spd < 1.3 else (2.5 if spd < 2.0 else 1.0)
			SaveManager.save_settings()
			_reopen_pause.call_deferred()},
		{"t": "LEITURA: " + READ_NAME.get(String(SaveManager.settings.get("narr_read", "normal")), "NORMAL"), "style": "ghost", "cb": func():
			SaveManager.settings.narr_read = READ_NEXT.get(String(SaveManager.settings.get("narr_read", "normal")), "lenta")
			SaveManager.save_settings()
			_reopen_pause.call_deferred()},
		{"t": "LANCES 3D: " + ("LIGADOS" if l3d else "DESLIGADOS"), "style": "ghost", "cb": func():
			SaveManager.settings.lance3d = not l3d
			SaveManager.save_settings()
			_reopen_pause.call_deferred()},
		{"t": "SIMULAR O RESTO E SAIR", "style": "ghost", "cb": func():
			_set_paused(false)
			sim_rest_and_finish()}],
		Assets.npc("ref", "apito"), {}, UI.GOLD)
	# fecha por qualquer caminho (botão, VOLTAR do Android): o jogo continua de onde parou
	while is_inside_tree() and main.modal_open:
		await get_tree().process_frame
	if not _reopening: _set_paused(false)

var _reopening := false
func _reopen_pause() -> void:
	_reopening = true
	await get_tree().process_frame
	_reopening = false
	if is_inside_tree(): pause_menu()

func _set_paused(on: bool) -> void:
	paused = on
	AudioManager.ambient_pause(on)   # v26.7: a torcida pausa junto
	_refresh_state()
	if _clock_tw and _clock_tw.is_valid():
		if on: _clock_tw.pause()
		else: _clock_tw.play()
	if is_instance_valid(pitch):
		pitch.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

## Espera enquanto a partida está pausada.
func _while_paused() -> void:
	while paused and is_inside_tree():
		await get_tree().process_frame

# ---------- partida ao vivo ----------
func _live() -> void:
	ms = GameManager.match_session
	var s := S()
	_shown_min = int(ms.minute)
	_shown_sc = shown_score(ms.sc, queue, _inflight_goal)   # v27.0: gols ainda na fila não contam duas vezes
	_mom_base = clampf(0.5 + (float(ms.T) - float(ms.O)) * 0.012, 0.3, 0.7)
	if _mom_bar == null: _mom = _mom_base
	# v22.5: HUB 2.0: placar de transmissão compacto (a partida ocupa a tela); CLÁSSICA: o de antes
	if ImmersiveMode.enabled(): _board_hub2(s)
	else: _board_classic(s)
	if not legacy_pitch():
		_narration_card(s)
	else:
		_legacy_pitch_card(s)
	action_box = UI.vbox(10)
	box.add_child(action_box)
	if not ms.line.is_connected(_on_line):
		ms.line.connect(_on_line)
	_live_kick()

## v25.1: o minicampo 2D antigo (só com a chave de reversão "match_pitch2d").
func _legacy_pitch_card(s: Dictionary) -> void:
	var pc := UI.card(Color("#2f7a45"), Color("#0e1a12"))
	var pwrap := Control.new()
	pwrap.custom_minimum_size = Vector2(0, _pitch_h())
	pwrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch = PitchView.new()
	pitch.number = int(s.num)
	pitch.set_anchors_preset(Control.PRESET_FULL_RECT)
	pwrap.add_child(pitch)
	pwrap.add_child(_live_badge())
	_live_hint = UI.label("toque no campo para pular", 15, Color(1, 1, 1, 0.75), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_live_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_live_hint.position = Vector2(-260, -34)
	_live_hint.size = Vector2(250, 24)
	_live_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live_hint.modulate.a = 0.0
	pwrap.add_child(_live_hint)
	if ImmersiveMode.enabled(): pwrap.add_child(_hero_card(s))
	pc.add_child(pwrap)
	pc.gui_input.connect(func(ev: InputEvent):
		# toque curto no campo pula o jogo corrido (arrastar para rolar não conta)
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed: pc.set_meta("down", ev.position)
			elif ev.position.distance_to(pc.get_meta("down", Vector2(-999, -999))) < 20: _skip_live = true)
	box.add_child(pc)
	var pv_ref := pitch
	var us_name: String = s.club if ms.comp != "selecao" else "Seleção"
	UI.when_ready(pitch, func():
		pv_ref.set_weather(ms.weather, ms.night)
		pv_ref.live_start(String(s.pos), Data.team_colors(us_name), Data.team_colors(ms.opp), _mom, Lineups.form_for(String(ms.opp)))
		if ms.i > 0: pv_ref.kickoff(1 if randf() < 0.5 else 0))
	var fc := UI.card(Color("#3a1a20"), Color("#0e0709"))
	fc.custom_minimum_size.y = 150
	_feed_card = fc
	feed = UI.vbox(8)
	fc.add_child(feed)
	box.add_child(fc)
	for it in ms.narr.slice(-6):
		_add_line(it, false)

## v25.1: CENTRAL DA NARRAÇÃO. A partida é contada em cartões cronológicos (minuto, time, tipo
## do acontecimento e texto); os lances do seu atleta abrem a cena 3D. Sem minicampo 2D.
func _narration_card(s: Dictionary) -> void:
	var nc := UI.card(Color("#33405e"), Color("#0b0f18"))
	nc.name = "CentralNarracao"
	var nv := UI.vbox(8)
	var hdr := UI.hbox(10)
	var lb := _live_badge()
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(lb)
	var tl := UI.disp("CENTRAL DA NARRAÇÃO", 24, UI.WHITE)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tl.clip_text = true
	hdr.add_child(tl)
	nv.add_child(hdr)
	_stats_lbl = UI.label("", 15, Color(1, 1, 1, 0.82), true)
	_stats_lbl.name = "PainelEstatisticas"
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(_stats_lbl)
	_refresh_stats()
	if ImmersiveMode.enabled():
		var hw := Control.new()
		hw.custom_minimum_size = Vector2(0, 78)
		hw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hw.add_child(_hero_card(s))
		nv.add_child(hw)
	_feed_card = nc
	feed = UI.vbox(6)
	feed.name = "Narracao"
	nv.add_child(feed)
	_live_hint = UI.label("toque na narração para adiantar", 15, Color(1, 1, 1, 0.7), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_live_hint.modulate.a = 0.0
	_live_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nv.add_child(_live_hint)
	nc.add_child(nv)
	nc.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed: nc.set_meta("down", ev.position)
			elif ev.position.distance_to(nc.get_meta("down", Vector2(-999, -999))) < 20: _skip_live = true)
	box.add_child(nc)
	for it in ms.narr.slice(-FEED_MAX):
		_add_line(it, false)

## v25.2: estatísticas ao vivo tiradas só da narração (não mexem no motor nem no save).
## Finalizações: gols e chances narrados de cada lado + os seus chutes (e pênaltis).
static func live_stats(narr: Array) -> Dictionary:
	var sh := [0, 0]
	var gl := [0, 0]
	var cards := [0, 0]
	for it in narr:
		if it.has("goal"):
			sh[int(it.goal)] += 1
			gl[int(it.goal)] += 1
		elif it.has("chance"):
			sh[int(it.chance)] += 1
		elif it.get("player", false):
			var pfx := String(it.get("fx", ""))
			if String(it.get("kind", "")) in ["shot", "pen"] or pfx == "assist": sh[0] += 1   # assistência: o companheiro finaliza
			if pfx == "gol" or pfx == "assist": gl[0] += 1
			if "adversário marca" in String(it.get("t", "")):   # erro seu vira gol do adversário
				sh[1] += 1
				gl[1] += 1
			if String(it.get("fx", "")) == "amarelo": cards[0] += 1
		elif it.get("opp_red", false) or String(it.get("fx", "")) == "vermelho":
			cards[1] += 1
	return {"sh": sh, "gl": gl, "cards": cards}

var _stats_lbl: Label
func stats_text() -> String:
	if ms == null: return ""
	var ls := live_stats(ms.narr)
	var st: Dictionary = ms.st
	return "FINALIZAÇÕES %d x %d   ·   SEU JOGO: %d G · %d A · %d PASSES-CHAVE · %d DESARMES" % [int(ls.sh[0]), int(ls.sh[1]), int(st.get("g", 0)), int(st.get("a", 0)), int(st.get("kp", 0)), int(st.get("tk", 0))]

func _refresh_stats() -> void:
	if _stats_lbl and is_instance_valid(_stats_lbl): _stats_lbl.text = stats_text()

## Partida montada: abertura (primeira vez), lance pendente (tela remontada) ou próximo passo.
func _live_kick() -> void:
	if not running:
		if ms.i == 0 and not _intro_done:
			running = true
			await _pre_kickoff()
			running = false
			if not is_inside_tree(): return
			FX.faixa(self, "inicio", size.y * 0.3, 0.8)
			# olheiros: o ponto fraco do adversário neste jogo
			_add_line({"m": 0, "t": "Olheiros: o ponto fraco do %s hoje é %s." % [ms.opp, WEAK_TXT.get(ms.weak, "o meio-campo")], "fx": ""})
			if not ms.gk.is_empty():
				_add_line({"m": 0, "t": "Goleiro: reflexo %d · posicionamento %d · mergulho %d · saída %d." % [ms.gk.ref, ms.gk.pos, ms.gk.mer, ms.gk.sai], "fx": ""})
		# tela remontada com uma decisão/intervalo esperando resposta: mostra de novo (não pula)
		if not ms.pending.is_empty():
			if ms.pending.kind == "decision": _decision(ms.pending)
			elif ms.pending.kind == "halftime": _halftime(ms.pending)
			return
		_step()

func _side(n: String, t: Texture2D) -> VBoxContainer:
	var v := UI.vbox(2)
	v.custom_minimum_size.x = 150
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(UI.tex(t, Vector2(0, 92)))
	v.add_child(UI.disp(n.to_upper().left(12), 30, UI.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	return v

func _update_board() -> void:
	if score_lbl == null or not is_instance_valid(score_lbl): return
	var txt := "%d - %d" % [_shown_sc[0], _shown_sc[1]]
	if score_lbl.text == txt: return
	if _board_txt != "" and score_lbl.is_inside_tree():
		# gol: o placar "vira" com a cor de quem marcou
		var mine := int(txt.get_slice(" - ", 0)) > int(_board_txt.get_slice(" - ", 0))
		Motion.flip(score_lbl, txt, UI.GREEN if mine else Color("#ff6a78"))
	else:
		score_lbl.text = txt
	_board_txt = txt
var _board_txt := ""

## Placar mostrado = placar real (depois de um lance seu ou ao montar a tela).
func _sync_score() -> void:
	_shown_sc = shown_score(ms.sc, queue, _inflight_goal)
	_update_board()

## v27.0: gol tirado da fila e esperando a pausa dramática (-1 = nenhum). Ainda não está no placar.
var _inflight_goal := -1

## v27.0: placar a mostrar = placar do motor menos os gols que ainda vão ser narrados (na fila ou
## esperando a pausa). Antes, remontar a tela no meio da fila mostrava esses gols duas vezes:
## o placar já vinha do motor e cada gol somava de novo ao ser narrado.
static func shown_score(sc: Array, pending: Array, inflight := -1) -> Array:
	var out := [int(sc[0]), int(sc[1])]
	var gs: Array = [inflight]
	for it in pending: gs.append(int((it as Dictionary).get("goal", -1)))
	for g in gs:
		if g == 0 or g == 1: out[g] = maxi(0, out[g] - 1)
	return out

## Relógio correndo até o minuto m (o ponteiro avança, não pula).
func _tick_to(m: int, dur: float = 0.4) -> void:
	if min_lbl == null or not is_instance_valid(min_lbl): return
	m = clampi(m, 0, 120 if _et_on else 99)
	if m <= _shown_min:
		_set_min(maxi(m, _shown_min))
		return
	if _clock_tw and _clock_tw.is_valid(): _clock_tw.kill()
	_clock_tw = create_tween()
	_clock_tw.tween_method(func(v: float): _set_min(int(v)), float(_shown_min), float(m), maxf(0.05, dur))

## v20.5: minuto como o jogador lê na TV: "90+3" nos acréscimos; 91 a 120 na prorrogação.
var _et_on := false
func _mlab(m: int) -> String:
	GoalScene.extra_time = _et_on
	return GoalScene.mtxt(m)

## Rótulo de um item da narração (usa o "mt" do motor quando existe).
func _ilab(it: Dictionary) -> String:
	return String(it.mt) if it.has("mt") else _mlab(int(it.get("m", _shown_min)))

## v25.1: estado da partida no placar: AO VIVO · 1º/2º TEMPO, PRORROGAÇÃO, INTERVALO, PAUSADA, ENCERRADA.
var _state_lbl: Label
var _state_force := ""
func _make_state_lbl() -> Label:
	_state_lbl = UI.label("", 15, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_state_lbl.name = "EstadoPartida"
	_state_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_refresh_state()
	return _state_lbl

func state_text() -> String:
	if ms == null or ms.finished or _state_force == "ENCERRADA": return "ENCERRADA"
	if paused: return "PAUSADA"
	if _state_force != "": return _state_force
	if _et_on or ms.et: return "AO VIVO · PRORROGAÇÃO"
	return "AO VIVO · " + ("2º TEMPO" if ms.ht_done or _shown_min > 45 else "1º TEMPO")

func _refresh_state() -> void:
	if _state_lbl and is_instance_valid(_state_lbl): _state_lbl.text = state_text()

func _set_min(m: int) -> void:
	_shown_min = m
	_refresh_state()
	if min_lbl and is_instance_valid(min_lbl): min_lbl.text = _mlab(m) + "'"
	if time_bar and is_instance_valid(time_bar): time_bar.value = float(m)

## Jogo corrido entre os lances: o relógio corre até o próximo minuto importante enquanto a bola
## roda no minicampo. Toque no campo para pular.
func _live_play(to_m: int, kind: String = "") -> void:
	var delta := to_m - _shown_min
	if not legacy_pitch() and delta > 0:
		await _narrated_play(to_m, delta, kind)
		return
	if delta <= 0 or not is_instance_valid(pitch) or not pitch.live:
		_tick_to(to_m, 0.2)
		return
	# v17.5: o jogo rola mais (antes 0,9 a 2,3 s) e, se vem uma decisão, termina com a bola no seu pé
	var dur := clampf(delta * 0.22, 3.2, 6.5) / _spd()
	if kind != "": _bench_check(to_m, true)   # v22.0: lance seu: o herói tem que estar em campo
	_skip_live = false
	_scroll_to_pitch()
	if _live_hint and is_instance_valid(_live_hint):
		_live_hint.create_tween().tween_property(_live_hint, "modulate:a", 1.0, 0.25)
	_tick_to(to_m, dur)
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < dur and not _skip_live:
		await get_tree().process_frame
		if not is_inside_tree(): return
		if paused:
			var tp := Time.get_ticks_msec()
			await _while_paused()
			if not is_inside_tree(): return
			t0 += Time.get_ticks_msec() - tp   # o tempo parado não conta
		_mom = lerpf(_mom, _mom_base, 0.01)
		_refresh_pressure()
	if kind != "" and is_instance_valid(pitch) and not _skip_live:
		pitch.feed_hero(kind)
		var t1 := Time.get_ticks_msec()
		while not pitch.fed() and (Time.get_ticks_msec() - t1) / 1000.0 < 4.5 / _spd() and not _skip_live:
			await get_tree().process_frame
			if not is_inside_tree() or not is_instance_valid(pitch): return
		if pitch.fed():
			# a bola chegou: destaque no herói (ou no atacante que vem em você) e meio segundo para ler o lance
			var at: Vector2 = pitch.P(pitch.me) if kind != "def" else pitch.P(pitch.ball)
			Motion.ring(pitch, at, UI.GOLD if kind != "def" else UI.RED, 120, 0.5)
			AudioManager.sfx("click")
			await get_tree().create_timer(0.55 / _spd()).timeout
			if not is_inside_tree(): return
	if _clock_tw and _clock_tw.is_valid(): _clock_tw.kill()
	_set_min(to_m)
	if _live_hint and is_instance_valid(_live_hint):
		_live_hint.create_tween().tween_property(_live_hint, "modulate:a", 0.0, 0.2)

## v25.1: jogo corrido narrado: o relógio corre até o próximo acontecimento (toque na narração
## adianta). Se o próximo lance é seu, a narração destaca: chegou a sua vez de entrar no lance.
func _narrated_play(to_m: int, delta: int, kind: String) -> void:
	if kind != "": _bench_check(to_m, true)
	_skip_live = false
	var dur := clampf(delta * 0.07, 0.45, 2.0) / _spd()
	if _live_hint and is_instance_valid(_live_hint):
		_live_hint.create_tween().tween_property(_live_hint, "modulate:a", 1.0, 0.25)
	_tick_to(to_m, dur)
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < dur and not _skip_live:
		await get_tree().process_frame
		if not is_inside_tree(): return
		if paused:
			var tp := Time.get_ticks_msec()
			await _while_paused()
			if not is_inside_tree(): return
			t0 += Time.get_ticks_msec() - tp
		_mom = lerpf(_mom, _mom_base, 0.01)
		_refresh_pressure()
	if _clock_tw and _clock_tw.is_valid(): _clock_tw.kill()
	_set_min(to_m)
	if _live_hint and is_instance_valid(_live_hint):
		_live_hint.create_tween().tween_property(_live_hint, "modulate:a", 0.0, 0.2)
	if kind != "" and not _skip_live:
		# a bola chega ao seu atleta: destaque antes de o lance abrir
		AudioManager.sfx("click")
		FX.banner(self, "SUA VEZ!", UI.GOLD if kind != "def" else UI.RED, "%s entra no lance" % String(S().get("nick", "Você")), 0.7)
		await get_tree().create_timer(0.6 / _spd()).timeout

func _scroll_to_pitch() -> void:
	if is_instance_valid(scroll) and is_instance_valid(pitch):
		var pt := int(pitch.get_parent().get_parent().position.y - 10)
		create_tween().tween_property(scroll, "scroll_vertical", maxi(0, pt), 0.3).set_trans(Tween.TRANS_CUBIC)

## Selo "AO VIVO" com ponto pulsando no canto do campo.
func _live_badge() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color(0, 0, 0, 0.55), Color.TRANSPARENT, 0, 10, 6))
	p.position = Vector2(12, 8)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UI.hbox(6)
	var dot := ColorRect.new()
	dot.color = Color("#ff2a3d")
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(dot)
	h.add_child(UI.disp("AO VIVO", 22, Color.WHITE))
	p.add_child(h)
	UI.when_ready(p, func(): p.reset_size())
	var tw := dot.create_tween().set_loops()
	tw.tween_property(dot, "modulate:a", 0.25, 0.6)
	tw.tween_property(dot, "modulate:a", 1.0, 0.6)
	return p

## Barra de PRESSÃO: quem está por cima agora (cores dos dois times; muda com os lances e gols).
func _pressure_bar(s: Dictionary) -> Control:
	var us_name: String = s.club if ms.comp != "selecao" else "Seleção"
	var hc: Color = Data.team_colors(us_name)[0]
	var ac: Color = Data.team_colors(ms.opp)[0]
	if PitchView._cdist(hc, ac) < 0.3: ac = Data.team_colors(ms.opp)[1]
	if PitchView._cdist(hc, ac) < 0.3: ac = Color("#f2f2f2")
	var v := UI.vbox(2)
	var lh := UI.hbox(6)
	var l1 := UI.label("PRESSÃO", 14, UI.MUTED, true)
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lh.add_child(l1)
	var pl := UI.label("", 14, UI.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	pl.name = "Lbl"
	lh.add_child(pl)
	v.add_child(lh)
	var bg := ColorRect.new()
	bg.color = ac.darkened(0.15)
	bg.custom_minimum_size = Vector2(0, 10)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = hc
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	var mid := ColorRect.new()
	mid.name = "Mid"
	mid.color = Color(1, 1, 1, 0.8)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(mid)
	v.add_child(bg)
	v.set_meta("bg", bg)
	UI.when_ready(bg, func(): _refresh_pressure())
	bg.resized.connect(func(): _refresh_pressure())
	return v

func _refresh_pressure() -> void:
	if _mom_bar == null or not is_instance_valid(_mom_bar): return
	var bg: Control = _mom_bar.get_meta("bg")
	var fill: ColorRect = bg.get_node("Fill")
	var mid: ColorRect = bg.get_node("Mid")
	fill.position = Vector2.ZERO
	fill.size = Vector2(bg.size.x * _mom, bg.size.y)
	mid.position = Vector2(bg.size.x * 0.5 - 1, -2)
	mid.size = Vector2(2, bg.size.y + 4)
	var lbl: Label = _mom_bar.find_child("Lbl", true, false)
	if lbl:
		lbl.text = "seu time por cima" if _mom > 0.56 else ("adversário por cima" if _mom < 0.44 else "jogo equilibrado")
	if is_instance_valid(pitch) and pitch.live: pitch.set_share(_mom)

## Muda a pressão (lance certo/errado, gol a favor/contra) com animação suave.
func _push_mom(d: float) -> void:
	var target := clampf(_mom + d, 0.18, 0.82)
	AudioManager.crowd_level(target)   # v26.7: a torcida sobe quando o seu time pressiona
	create_tween().tween_method(func(v: float):
		_mom = v
		_refresh_pressure(), _mom, target, 0.5).set_trans(Tween.TRANS_CUBIC)

func _on_line(item: Dictionary) -> void:
	queue.append(item)

func _add_line(it: Dictionary, animate: bool = true) -> void:
	if feed == null or not is_instance_valid(feed): return
	_refresh_stats()
	var col := UI.WHITE
	if it.get("goal", -1) == 0: col = UI.GREEN
	elif it.get("goal", -1) == 1: col = UI.RED
	var fx: String = it.get("fx", "")
	var h: Control
	if legacy_pitch():
		var hb := UI.hbox(10)
		if fx != "" and ResourceLoader.exists("res://assets/fx/%s.webp" % fx):
			hb.add_child(UI.tex(Assets.fx(fx), Vector2(48, 48)))
		hb.add_child(UI.label("%s'  %s" % [_ilab(it), it.t], UI.FS - 3, col, it.has("goal")))
		h = hb
	else:
		h = _line_card(it)
	feed.add_child(h)
	while feed.get_child_count() > (3 if legacy_pitch() else FEED_MAX):
		var c := feed.get_child(0)
		feed.remove_child(c)
		c.queue_free()
	if not animate: return
	h.modulate.a = 0
	create_tween().tween_property(h, "modulate:a", 1.0, 0.2)
	if fx == "prorrogacao" and not _et_on:
		# v20.5: o relógio volta para 90 e passa a contar até 120
		_et_on = true
		GoalScene.extra_time = true
		if _clock_tw and _clock_tw.is_valid(): _clock_tw.kill()
		if time_bar and is_instance_valid(time_bar): time_bar.max_value = 120
		_set_min(90)
		FX.faixa(self, "tempo_extra", size.y * 0.3, 1.1)
		AudioManager.sfx("whistle")
	elif fx == "acrescimos":
		FX.faixa(self, "acrescimos", size.y * 0.3, 0.9, 0.9)
	elif (fx == "apito" and "impedimento" in String(it.t)) or fx in ["amarelo", "vermelho"] or it.get("opp_red", false):
		# v26.7: impedimento e cartões narrados têm apito. Início, intervalo e fim já apitam nas
		# próprias cenas (cerimônia, vestiário, fim de jogo): a frase não apita de novo.
		_whistle()
	elif fx == "cabeca":
		# v20.8: discussão em aberto pesa no jogo: faixa azul-tempestade, rosto triste e nuvem com chuva
		var pen := int(round(float(ms.focus) * 100)) if ms else 5
		FX.banner(self, "SEM FOCO", Color("#4a5a8a"), "Cabeça cheia: −%d%% nas decisões" % pen, 1.1, Assets.hero_face(String(S().hero), "triste"))
		AudioManager.sfx("heartbeat")
		_storm_cloud()
	_tick_to(int(it.get("m", _shown_min)), speed * 0.8 / _spd())
	if it.has("chance") and is_instance_valid(pitch):
		# quase-gol narrado: a jogada aparece no campo (trave/defesa) e mexe na pressão
		var cs := int(it.chance)
		var shown0 := pitch.saves_shown
		pitch.chance_anim(cs)
		if pitch.saves_shown > shown0: it["_save"] = pitch.last_save   # para o replay da grande defesa
		AudioManager.sfx("ooh")   # quase-gol: a torcida inteira faz "uuuh"
		if cs == 1 and "goleiro" in String(it.t): FX.faixa(self, "grande_defesa", size.y * 0.3, 0.9, 0.9)
		_push_mom(0.04 if cs == 0 else -0.04)
		if cs == 0 and is_instance_valid(crowd): crowd.cheer()
	elif "substituído" in String(it.t) or "entra no segundo tempo" in String(it.t):
		if "entra no segundo tempo" in String(it.t):
			# v22.0: um reserva joga na vaga do herói até o intervalo
			_hero_benched = true
			if is_instance_valid(pitch) and pitch.live: pitch.bench_hero()
		else:
			FX.faixa(self, "substituicao", size.y * 0.3, 0.9, 0.9)
			if is_instance_valid(pitch) and pitch.live: pitch.sub_anim(false, str(int(S().num)), _sub_num())
	elif it.get("opp_red", false) and is_instance_valid(pitch) and pitch.live:
		pitch.card_anim(1, true)   # v22.0: o árbitro mostra o vermelho no campo e o expulso sai
	_bench_check(int(it.get("m", 0)))
	var g := int(it.get("goal", -1))
	var gn: Array = ["", "", ""]
	if g == 0 or g == 1:
		_shown_sc[g] += 1
		_update_board()
		gn = _goal_names(g, it)
		if is_instance_valid(pitch): pitch.goal_anim(g, String(gn[0]), String(gn[1]), String(gn[2]))
		_push_mom(0.08 if g == 0 else -0.08)
	if g == 0:
		_goal_fx("GOOOL!", String(it.t).get_slice("!", 1).strip_edges().get_slice(".", 0), false, false, int(it.get("m", -1)))
	elif g == 1:
		AudioManager.sfx("bad")
		AudioManager.duck_crowd()   # v26.7: gol sofrido cala a torcida por uns segundos
		FX.flash(self, UI.RED, 0.28)
		FX.shake(score_lbl.get_parent().get_parent(), 10)
		_lt("GOL · %s'" % _ilab(it), String(ms.opp) + ((" · " + String(gn[1])) if String(gn[1]) != "" else ""), UI.RED, Assets.crest(ms.opp), 1.5)

## v25.1: tipo, time e cor de um acontecimento narrado. side: 0 = seu time, 1 = adversário, -1 = neutro.
func line_kind(it: Dictionary) -> Dictionary:
	var fx := String(it.get("fx", ""))
	var us: String = String(S().club) if ms == null or ms.comp != "selecao" else "Seleção"
	var opp := String(ms.opp) if ms else ""
	if it.has("goal"):
		var g := int(it.goal)
		return {"tag": "GOL", "side": g, "team": us if g == 0 else opp}
	if it.has("build"):
		var b := int(it.build)
		return {"tag": "JOGADA", "side": b, "team": us if b == 0 else opp}
	if it.has("chance"):
		var c := int(it.chance)
		return {"tag": "CHANCE", "side": c, "team": us if c == 0 else opp}
	if it.get("player", false) or String(it.get("t", "")).contains(" → "):
		return {"tag": "SEU LANCE", "side": 0, "team": String(S().get("nick", ""))}
	if it.get("opp_red", false) or fx == "vermelho": return {"tag": "CARTÃO", "side": 1, "team": opp}
	if fx == "amarelo": return {"tag": "CARTÃO", "side": 0, "team": us}
	if fx == "apito" or fx == "acrescimos" or fx == "prorrogacao": return {"tag": "ARBITRAGEM", "side": -1, "team": ""}
	if "substitu" in String(it.get("t", "")): return {"tag": "SUBSTITUIÇÃO", "side": 0, "team": us}
	return {"tag": "NARRAÇÃO", "side": -1, "team": ""}

## v25.1: cartão de um acontecimento: faixa na cor do time, minuto, tipo e o texto da narração.
func _line_card(it: Dictionary) -> Control:
	var k := line_kind(it)
	var side := int(k.side)
	var cols_us: Array = Data.team_colors(String(S().club) if ms == null or ms.comp != "selecao" else "Seleção")
	var bar := UI.GOLD if String(k.tag) == "SEU LANCE" else (Color(cols_us[0]) if side == 0 else (UI.RED if side == 1 else Color("#5b6680")))
	if side == 0 and String(k.tag) != "SEU LANCE" and Color(cols_us[0]).get_luminance() < 0.12: bar = UI.GREEN   # camisa escura: faixa verde
	var goal := String(k.tag) == "GOL"
	var p := PanelContainer.new()
	p.name = "Lance"
	p.set_meta("tag", String(k.tag))
	p.set_meta("side", side)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := Color("#1d2a1f") if goal and side == 0 else (Color("#2a1418") if goal else Color(0.07, 0.08, 0.12, 0.9))
	p.add_theme_stylebox_override("panel", UI.sb(bg, Color(bar, 0.55 if goal else 0.0), 2 if goal else 0, 10, 6))
	var h := UI.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip := ColorRect.new()
	strip.color = bar
	strip.custom_minimum_size = Vector2(6, 0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(strip)
	var ml := UI.disp(_ilab(it) + "'", 26, UI.WHITE if not goal else bar.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	ml.custom_minimum_size.x = 74
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ml.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(ml)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := String(k.tag) + ((" · " + String(k.team).to_upper()) if String(k.team) != "" else "")
	var tl := UI.label(tag, 14, bar.lightened(0.25), true)
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(tl)
	var txt := String(it.get("t", ""))
	v.add_child(UI.label(txt, UI.FS - 4, UI.WHITE if not goal else Color.WHITE, goal))
	h.add_child(v)
	var fx := String(it.get("fx", ""))
	if fx != "" and ResourceLoader.exists("res://assets/fx/%s.webp" % fx):
		var ic := UI.tex(Assets.fx(fx), Vector2(44, 44))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	p.add_child(h)
	return p

## v21.7: tipo de chute, autor e passe do gol narrado, só para o desenho. Escolhidos por um número
## tirado do minuto e do texto do lance (não usa o sorteio do motor, então nenhum resultado muda).
## Seu time: o autor vem da narração ("Fulano marca") e o passe de outro titular; adversário: dois
## nomes do elenco fictício fixo do clube.
func _goal_names(g: int, it: Dictionary) -> Array:
	var hsh := absi(hash("%d|%s|%d" % [int(it.get("m", 0)), String(it.get("t", "")), g]))
	var kinds: Array = PitchView.SHOT_KINDS
	var kind := String(kinds[hsh % kinds.size()])
	var who := ""
	var ast := ""
	var xi: Array = []
	if _lineup_data.is_empty() and ms != null:
		var entry := _today_entry(S())
		if not entry.is_empty(): _lineup_data = _lineups(S(), entry, String(ms.opp), ms.home)
	if not _lineup_data.is_empty():
		xi = (_lineup_data.mine if g == 0 else _lineup_data.opp).lineup.get("xi", [])
	var names: Array = []
	for p in xi:
		if String(p.get("pos", "")) == "Goleiro" or p.get("hero", false): continue
		names.append(Lineups.short(p))
	if g == 0:
		var txt := String(it.get("t", ""))
		if String(it.get("who", "")) != "": who = String(it.who)   # v25.0: o motor diz quem marcou
		elif " marca" in txt: who = txt.get_slice("!", 1).strip_edges().get_slice(" marca", 0)
	elif String(it.get("who", "")) != "":
		who = String(it.who)   # v25.3: o mesmo autor que a narração citou
	elif not names.is_empty():
		who = String(names[hsh % names.size()])
	names.erase(who)
	for nm in names.duplicate():   # a narração usa o nome completo; a lista, o curto
		if who != "" and who.begins_with(String(nm).get_slice(" ", 0)) and String(nm).get_slice(" ", 0) != "": names.erase(nm)
	if not names.is_empty() and (hsh / 7) % 4 != 0:   # um em cada quatro gols sai sem passe (jogada individual)
		ast = String(names[(hsh / 3) % names.size()])
	if ast == "" and kind == "cabeceio" and not names.is_empty(): ast = String(names[0])   # cabeceio sempre tem cruzamento
	return [kind, who, ast]

## Vitória: flashes dos fotógrafos à beira do campo (clarões + som de câmera).
func _photo_flashes() -> void:
	var host: Control = main.overlay
	for k in 5:
		var at := Vector2(randf_range(60, host.size.x - 60), randf_range(host.size.y * 0.55, host.size.y * 0.85))
		host.get_tree().create_timer(0.35 + k * 0.22 + randf() * 0.1).timeout.connect(func():
			if not is_instance_valid(host): return
			Motion.flare(host, at, Color.WHITE, 180, 0.35)
			AudioManager.sfx("shutter"))

## Tarja de lance (estilo transmissão) na altura do campo: não cobre o resultado do lance.
func _lt(title: String, sub: String, col: Color, icon: Texture2D, hold: float) -> void:
	Motion.lower_third(self, title, sub, col, icon, hold, size.y * 0.4)

## Comemoração: faixa GOOOL!, confete, tremor do placar e soco no número.
var _scene_done := false   # a cena do gol já passou: o efeito do resultado fica mais discreto
var _play_finish := false  # v22.4: o jogador tocou em FINALIZAR na jogada armada (3D)
var _auto_finish := false  # v22.4: o próximo lance (a chance armada) abre direto a finalização 3D

func _goal_fx(t: String, sub: String = "", mine: bool = false, net_fx: bool = true, minute: int = -1) -> void:
	if mine and _scene_done:
		# depois da cinemática: só confete, anel no placar e a tarja do minuto (sem repetir a faixa)
		_scene_done = false
		var tc0: Array = Data.team_colors(S().club if ms == null or ms.comp != "selecao" else "Seleção")
		FX.confetti(self, Vector2(size.x / 2, size.y * 0.42), 60, [tc0[0], tc0[1], UI.GOLD, Color.WHITE])
		if score_lbl and score_lbl.is_inside_tree():
			Motion.ring(self, score_lbl.global_position - global_position + score_lbl.size / 2, UI.GREEN, 360)
		var mm0: int = minute if minute >= 0 else (_shown_min if _shown_min > 0 else (int(ms.minute) if ms else 0))
		_lt("GOL · %s'" % _mlab(mm0), sub, UI.GREEN, Assets.icon("bola"), 1.7)
		return
	AudioManager.sfx("goal")
	if is_instance_valid(crowd): crowd.cheer()
	if net_fx and is_instance_valid(pitch) and not pitch.live: pitch.net_hit()
	AudioManager.sfx("net")
	FX.flash(self, UI.GREEN, 0.22)
	Motion.speedlines(self, 1.0)
	FX.banner(self, t, UI.RED, sub, 0.9, Assets.hero_face(S().hero, "comemorando") if mine else null)
	var tc: Array = Data.team_colors(S().club if ms == null or ms.comp != "selecao" else "Seleção")
	FX.confetti(self, Vector2(size.x / 2, size.y * 0.42), 90, [tc[0], tc[1], UI.GOLD, Color.WHITE])
	if score_lbl:
		FX.shake(score_lbl.get_parent().get_parent(), 12)
		if score_lbl.is_inside_tree():
			Motion.ring(self, score_lbl.global_position - global_position + score_lbl.size / 2, UI.GREEN, 360)
	# v19.7: o minuto do próprio lance (antes era o do relógio, que podia estar atrasado: "GOL · 1'" num gol aos 3')
	var mm: int = minute if minute >= 0 else (_shown_min if _shown_min > 0 else (int(ms.minute) if ms else 0))
	# a tarja entra quando a faixa GOOOL! sai (as duas juntas se sobrepunham no meio da tela)
	var lt_sub: String = sub if sub != "" else String(S().club)
	var mtx: String = _mlab(mm)
	var me: WeakRef = weakref(self)
	get_tree().create_timer(1.35).timeout.connect(func():
		var scr = me.get_ref()
		if scr and scr.is_inside_tree() and GameManager.match_session != null:
			scr._lt("GOL · %s'" % mtx, lt_sub, UI.GREEN, Assets.icon("bola"), 1.7))

func _flash(c: Color) -> void:
	var r := ColorRect.new()
	r.color = Color(c, 0.25)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.5)
	tw.tween_callback(r.queue_free)

func _step() -> void:
	if running: return   # um avanço por vez (toque duplo / botão antigo não pulam lance)
	if not is_instance_valid(action_box) or not is_inside_tree():
		# a tela foi reconstruída entre o botão aparecer e o toque: remonta e reexibe o lance pendente
		if is_inside_tree(): refresh()
		return
	running = true
	UI.clear(action_box)
	_focus_ui(false)
	if paused: await _while_paused()
	if not is_inside_tree() or not is_instance_valid(action_box): return
	if flow.stage in ["", "KICKOFF", "MATCH_RESUME"]: flow.mark("LIVE_GAMEPLAY")
	var r := ms.advance()
	await _drain()
	if not is_inside_tree() or _simulated: return   # v26.5: "simular o resto" durante a narração encerra aqui
	var dk := ""
	if r.kind == "decision" and r.opts.size() > 0:
		dk = "def" if String(r.opts[0].kind) == "def" else "ataque"
	await _live_play(int(r.get("m", 90)), dk)
	if not is_inside_tree() or _simulated: return
	_sync_score()
	running = false
	if not is_instance_valid(action_box) and r.kind != "end":
		# a tela foi remontada durante a animação do lance (ex.: aviso "partida em andamento"):
		# o build() novo já mostra o lance pendente na caixa nova, sem desenhar na caixa antiga
		refresh()
		return
	match r.kind:
		"decision": _decision(r)
		"halftime": _halftime(r)
		"end": _finish()

## Velocidade da partida (Configurações): Normal 1x, Rápida 1,6x, Turbo 2,5x.
func _spd() -> float:
	return clampf(float(SaveManager.settings.get("match_speed", 1.0)), 1.0, 3.0)

func _drain() -> void:
	while not queue.is_empty():
		if _simulated: return   # v26.5: a partida já foi simulada até o fim
		if paused:
			await _while_paused()
			if not is_inside_tree(): return
		var it: Dictionary = queue.pop_front()
		var sus := suspense_secs(it) / _spd()
		if sus > 0.0 and not Motion.reduced():
			_inflight_goal = int(it.get("goal", -1))
			await _hold(sus)   # v26.9: pausa dramática antes da grande notícia
			_inflight_goal = -1
			if not is_inside_tree() or _simulated: return
		_add_line(it)
		await _read_wait(it)
		if not is_inside_tree(): return
		if _replay_wanted(it):
			await _narrated_replay()
			if not is_inside_tree(): return

## v26.5: tempo de leitura de uma frase da narração (na velocidade Normal). Antes era 0,55 s para
## qualquer frase, curta ou longa, e não dava para ler. ~32 letras por segundo, entre 1,3 e 3,8 s;
## gols, cartões, pênaltis e os seus lances ficam meio segundo a mais.
const READ_MIN := 1.3
const READ_MAX := 3.8
const READ_CPS := 32.0
static func read_time(it: Dictionary) -> float:
	var sec := clampf(0.9 + String(it.get("t", "")).length() / READ_CPS, READ_MIN, READ_MAX)
	if it.has("goal") or bool(it.get("player", false)) or String(it.get("fx", "")) in ["gol", "assist", "vermelho", "amarelo", "penalti"]:
		sec += 0.5
	return sec

## v26.9: leitura da narração (Configurações): LENTA, NORMAL ou RÁPIDA. Muda só o tempo que cada
## frase fica na tela; a velocidade da partida (match_speed) e os resultados não mudam.
const READ_MULT := {"lenta": 1.45, "normal": 1.0, "rapida": 0.75}
static func read_mult() -> float:
	return float(READ_MULT.get(String(SaveManager.settings.get("narr_read", "normal")), 1.0))

## Segundos que a frase fica na tela: leitura x opção de leitura ÷ velocidade da partida.
static func wait_secs(it: Dictionary, spd: float) -> float:
	return read_time(it) * read_mult() / maxf(spd, 0.1)

## v26.9: pausa dramática antes do gol narrado ("A bola vai... GOL!"): a frase anterior já passou e
## a grande notícia espera um instante (também na leitura e na velocidade escolhidas). O pênalti é
## um lance do atleta e já tem a própria pausa (faixa PÊNALTI e tensão em _auto_decision).
const SUSPENSE := 0.6
static func suspense_secs(it: Dictionary) -> float:
	return SUSPENSE * read_mult() if it.has("goal") else 0.0

## Espera o tempo de leitura da frase (leitura escolhida ÷ velocidade da partida). Tocar na
## narração (_skip_live) adianta; o tempo pausado não conta.
func _read_wait(it: Dictionary) -> void:
	var dur := wait_secs(it, _spd())
	_skip_live = false
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < dur and not _skip_live and not _simulated:
		await get_tree().process_frame
		if not is_inside_tree(): return
		if paused:
			var tp := Time.get_ticks_msec()
			await _while_paused()
			if not is_inside_tree(): return
			t0 += Time.get_ticks_msec() - tp
	_skip_live = false

## v26.9: espera curta que respeita a pausa, o toque na narração e o "simular o resto".
func _hold(secs: float) -> void:
	_skip_live = false
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < secs and not _skip_live and not _simulated:
		await get_tree().process_frame
		if not is_inside_tree(): return
		if paused:
			var tp := Time.get_ticks_msec()
			await _while_paused()
			if not is_inside_tree(): return
			t0 += Time.get_ticks_msec() - tp
	_skip_live = false

## v26.7: apito da narração. Dois apitos em menos de 2,5 s viram um (ex.: impedimento seguido de
## cartão no mesmo lance).
var _whistle_ms := -99999
## v27.3: o fim de jogo usa o apito de três toques (o último longo).
const END_WHISTLE := "whistle_end"
func _whistle(n := "whistle") -> void:
	var now := Time.get_ticks_msec()
	# o apito final sempre toca (um cartão narrado logo antes não pode engolir o fim de jogo)
	if n != END_WHISTLE and now - _whistle_ms < 2500: return
	_whistle_ms = now
	AudioManager.sfx(n)

## v22.0: replay depois dos gols narrados (dos dois times) e de até duas grandes defesas por partida
## (espalmada ou rasteira). Não no Turbo nem com animações reduzidas. O relógio fica parado.
var _save_replays := 0
func _replay_wanted(it: Dictionary) -> bool:
	if Motion.reduced() or _spd() >= 2.0 or not is_instance_valid(pitch) or not pitch.live: return false
	var g := int(it.get("goal", -1))
	if g == 0 or g == 1: return true
	if String(it.get("_save", "")) in ["espalmada", "rasteira"] and _save_replays < 2:
		_save_replays += 1
		return true
	return false

func _narrated_replay() -> void:
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(pitch) and pitch.anim_busy() and Time.get_ticks_msec() - t0 < 9000:
		await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(pitch): return
	if not flow.begin("REPLAY"): return
	# sem await direto no campo: se a tela for remontada no meio, o campo antigo some e o
	# replay acaba aqui (a sequência da partida segue, sem ficar presa esperando)
	var pv := pitch
	pv.live_replay()
	var t1 := Time.get_ticks_msec()
	await get_tree().process_frame
	while is_inside_tree() and is_instance_valid(pv) and pv.is_inside_tree() and pv._replaying and Time.get_ticks_msec() - t1 < 12000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if not is_inside_tree(): return
	flow.end("REPLAY")
	flow.mark("MATCH_RESUME")

## v22.0: número de quem entra no lugar do herói (primeiro reserva do banco), para a placa.
func _sub_num() -> String:
	if _lineup_data.is_empty() and ms != null:
		var entry := _today_entry(S())
		if not entry.is_empty(): _lineup_data = _lineups(S(), entry, String(ms.opp), ms.home)
	if not _lineup_data.is_empty():
		for p in _lineup_data.mine.lineup.get("bench", []):
			if not p.get("hero", false): return str(int(p.get("num", 12)))
	return "12"

## v22.0: começou no banco: entra no segundo tempo (placa e caminhada), ou na hora se vier um lance seu.
var _hero_benched := false
func _bench_check(m: int, now: bool = false) -> void:
	if not _hero_benched or not is_instance_valid(pitch) or not pitch.live: return
	if now:
		_hero_benched = false
		pitch.hero_on_now()
	elif m >= 46:
		_hero_benched = false
		pitch.sub_anim(true, _sub_num(), str(int(S().num)))
		FX.faixa(self, "substituicao", size.y * 0.3, 0.9, 0.9)

func _exit_tree() -> void:
	AudioManager.ambient_pause(false)   # v26.7: sair com a partida pausada não deixa a torcida presa
	Engine.time_scale = 1.0   # v22.0: um replay interrompido não deixa o jogo em câmera lenta
	Lance3D.dispose()         # v22.3: solta a cena 3D guardada para os lances desta partida
	Play3D.dispose()          # v22.4: idem para a construção de jogadas
	Defense3D.dispose()       # v22.6: idem para a defesa
	Stadium3D.dispose()       # v22.7: idem para o estádio

const WEAK_TXT := {"shot": "o goleiro (chutes rendem mais)", "dribble": "a zaga lenta (dribles rendem mais)",
	"pass": "a marcação no meio (passes rendem mais)", "def": "o ataque previsível (desarmes rendem mais)"}

## Ritmo, fôlego e barra da jogada especial (v16): o estado do jogador NESTA partida.
func _status_row() -> Control:
	var h := UI.hbox(10)
	var rv: int = ms.rhythm
	var rtxt := "RITMO " + ("+%d" % rv if rv > 0 else str(rv))
	var rc: Color = UI.GREEN if rv > 0 else (UI.RED if rv < 0 else UI.MUTED)
	var rb := UI.badge(("EM CHAMAS · " if rv >= 3 else "") + rtxt, rc)
	h.add_child(rb)
	var fv := UI.vbox(2)
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_child(UI.label("FÔLEGO %d" % int(ms.fol), 15, UI.MUTED, true))
	fv.add_child(UI.bar(ms.fol, 100, UI.GREEN if ms.fol >= 50 else (UI.GOLD if ms.fol >= 30 else UI.RED), 8))
	h.add_child(fv)
	var sv := UI.vbox(2)
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_child(UI.label("ESPECIAL" + (" PRONTA!" if ms.special >= 100 and not ms.special_used else (" USADA" if ms.special_used else " %d%%" % int(ms.special))), 15, UI.GOLD, true))
	sv.add_child(UI.bar(100.0 if ms.special_used else ms.special, 100, UI.GOLD, 8))
	h.add_child(sv)
	return h

## v20.5: título da decisão nas bolas paradas e na provocação.
const SP_TITLE := {"escanteio": "ESCANTEIO", "falta": "FALTA PERIGOSA", "provocacao": "PROVOCAÇÃO"}
const KIND_ICON := {"shot": "chute", "dribble": "drible", "pass": "assist", "def": "defesa", "pen": "penalti", "hold": "falta"}

## Card de decisão (v16.1): ícone do tipo de jogada, título, atributo + etiquetas e, à direita,
## a chance em % com uma barrinha na cor da faixa (verde alta, dourada média, vermelha baixa).
func _opt_card(o: Dictionary, cb: Callable, col: Color) -> Button:
	var b := UI.button("", cb, "ghost", 104)
	b.add_theme_stylebox_override("normal", UI.sb(Color("#160b0e") if not o.get("special", false) else Color("#2a1f08"), col.darkened(0.25), 2, 16, 18))
	var h := UI.hbox(12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	h.offset_left = 14; h.offset_right = -16; h.offset_top = 10; h.offset_bottom = -10
	var icn := String(KIND_ICON.get(String(o.kind), "falta"))
	var ic := UI.tex(Assets.tex("res://assets/fx/p/star.webp") if o.get("special", false) else Assets.fx(icn), Vector2(64, 64))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if o.get("special", false): ic.modulate = UI.GOLD
	h.add_child(ic)
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var tl := UI.label(String(o.t), UI.FS, UI.GOLD if o.get("special", false) else Color.WHITE, true)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	var tags: Array = o.get("tags", [])
	var sub := UI.label(Data.attr_name(o.attr) + ("  ·  " + "  ·  ".join(tags) if tags.size() > 0 else ""), UI.FS - 6, UI.MUTED)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sub)
	h.add_child(v)
	var cv := UI.vbox(4)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.custom_minimum_size.x = 92
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	var pl := UI.disp("%d%%" % int(round(float(o.p) * 100)), 34, col, HORIZONTAL_ALIGNMENT_RIGHT)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(pl)
	var bar := UI.bar(float(o.p) * 100.0, 100, col, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(bar)
	var ll := UI.label(String(o.label), 13, col, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(ll)
	h.add_child(cv)
	b.add_child(h)
	b.custom_minimum_size.y = 110
	return b

func _decision(r: Dictionary) -> void:
	if not is_instance_valid(action_box): return
	if pitch and r.opts.size() > 0: pitch.setup(r.opts[0].kind)
	if not manual_choices():
		_auto_decision(r)
		return
	var s := S()
	var c := UI.section(action_box, "%s' · %s%s" % [_ilab(r), SP_TITLE.get(String(r.get("sp", "")), "SUA DECISÃO" if legacy_pitch() else "SUA VEZ NO LANCE"), " · ÚLTIMO LANCE!" if r.get("last", false) else ""], UI.GOLD)
	FX.pop_in(c.get_parent(), 0.0, 0.9)
	var spk := String(r.get("sp", ""))
	if spk == "escanteio" or spk == "falta":
		FX.faixa(self, spk, size.y * 0.3, 0.9, 0.9)
	if r.opts.size() > 0 and String(r.opts[0].kind) == "pen":
		FX.faixa(self, "penalti", size.y * 0.3, 1.0)
		Motion.tension(self, 2.6)
	if r.get("last", false):
		FX.banner(self, "ÚLTIMO LANCE", UI.GOLD, "", 0.5)
		Motion.tension(self, 2.4, UI.GOLD)
	var h := UI.hbox(12)
	h.add_child(UI.portrait(Assets.hero_face(s.hero, "determinado"), 96, UI.GOLD))
	h.add_child(UI.label(r.t, UI.FS, UI.WHITE, true))
	c.add_child(h)
	c.add_child(_status_row())
	main.hugo_once("jogadas", "match")   # explica ritmo, fôlego, leitura da defesa, ponto fraco e especial
	for i in r.opts.size():
		var o: Dictionary = r.opts[i]
		var n: int = i
		var col: Color = UI.GREEN if o.label == "ALTA" else (UI.GOLD if o.label == "MÉDIA" else UI.RED)
		var ob := _opt_card(o, func(): _choose(n), UI.GOLD if o.get("special", false) else col)
		if o.get("special", false):
			Motion.glow_pulse(ob, UI.GOLD)
			Motion.shine(ob, 2.4, 0.4, 18.0)
		c.add_child(ob)
		FX.slide_in(ob, 0.07 * i)
	_focus_actions()
	_focus_ui(true)
	if _auto_finish:
		# v22.4: a chance que a jogada armou: o chute abre sozinho (a finalização da Fase 02)
		_auto_finish = false
		if bool(ms.cur.get("chain", false)):
			for k in r.opts.size():
				if String(r.opts[k].kind) == "shot":
					_choose.call_deferred(k)
					break
	action_box.add_child(UI.button("SIMULAR O RESTO DO JOGO", func():
		ms.simulate_rest()
		_simulated = true
		_finish(), "ghost", 64))

## v26.4: lance sem escolha. O atleta decide sozinho (MatchEngine.auto_pick), a tela narra a
## decisão por um instante e o lance segue pelo mesmo caminho de antes (_choose): finalização,
## construção e defesa em 3D continuam interativas; o resultado continua vindo do MatchEngine.
var _auto_tok := 0
const AUTO_READ := 1.7     # segundos para ler a decisão do atleta (na velocidade Normal)
const AUTO_RESULT := 3.2   # segundos com o resultado na tela antes de a partida seguir sozinha

## Sem escolha, nada anda por baixo de um aviso aberto (modal) nem com a partida pausada.
func _auto_hold() -> void:
	while is_inside_tree() and (paused or bool(main.modal_open)):
		if paused: await _while_paused()
		else: await get_tree().create_timer(0.2).timeout

func _auto_decision(r: Dictionary) -> void:
	var s := S()
	_auto_tok += 1
	var tok := _auto_tok
	var c := UI.section(action_box, "%s' · %s%s" % [_ilab(r), SP_TITLE.get(String(r.get("sp", "")), "SUA VEZ NO LANCE"), " · ÚLTIMO LANCE!" if r.get("last", false) else ""], UI.GOLD)
	FX.pop_in(c.get_parent(), 0.0, 0.9)
	var spk := String(r.get("sp", ""))
	if spk == "escanteio" or spk == "falta":
		FX.faixa(self, spk, size.y * 0.3, 0.9, 0.9)
	if r.opts.size() > 0 and String(r.opts[0].kind) == "pen":
		FX.faixa(self, "penalti", size.y * 0.3, 1.0)
		Motion.tension(self, 2.6)
	if r.get("last", false):
		FX.banner(self, "ÚLTIMO LANCE", UI.GOLD, "", 0.5)
		Motion.tension(self, 2.4, UI.GOLD)
	var h := UI.hbox(12)
	h.add_child(UI.portrait(Assets.hero_face(s.hero, "determinado"), 96, UI.GOLD))
	h.add_child(UI.label(r.t, UI.FS, UI.WHITE, true))
	c.add_child(h)
	c.add_child(_status_row())
	var k: int = ms.auto_pick(r)
	var fast := false
	if _auto_finish:
		# v22.4: a chance que a jogada armada criou: o chute abre sozinho, sem esperar
		_auto_finish = false
		if bool(ms.cur.get("chain", false)):
			for j in r.opts.size():
				if String(r.opts[j].kind) == "shot":
					k = j
					fast = true
					break
	if r.opts.is_empty():
		# lance sem opção (não deveria vir do motor): como no modo manual, sobra o "simular o resto"
		action_box.add_child(UI.button("SIMULAR O RESTO DO JOGO", func():
			ms.simulate_rest()
			_simulated = true
			_finish(), "ghost", 64))
		return
	var o: Dictionary = r.opts[k]
	var special: bool = o.get("special", false)
	var nick := String(s.get("nick", "")) if String(s.get("nick", "")) != "" else String(s.get("n", "Você"))
	var pick := UI.label("▶ %s escolhe: %s" % [nick, String(o.t)], UI.FS, UI.GOLD if special else UI.GREEN, true)
	pick.name = "EscolhaAuto"
	c.add_child(pick)
	c.add_child(UI.small("Chance %s · o lance é dele: acompanhe%s." % [String(o.get("label", "")), " e jogue em 3D quando a bola chegar" if P3DMatchBridge.control_mode() != "assistir" else ""]))
	if special and not Motion.reduced():
		var tw := pick.create_tween().set_loops(3)
		tw.tween_property(pick, "modulate", Color(1.35, 1.25, 0.8), 0.35)
		tw.tween_property(pick, "modulate", Color.WHITE, 0.35)
	FX.slide_in(pick, 0.1)
	_focus_actions()
	_focus_ui(true)
	action_box.add_child(UI.button("SIMULAR O RESTO DO JOGO", func():
		ms.simulate_rest()
		_simulated = true
		_finish(), "ghost", 64))
	await get_tree().create_timer((0.25 if fast else AUTO_READ * read_mult()) / _spd()).timeout
	await _auto_hold()
	# a partida pode ter sido simulada, a tela remontada (outro _auto_decision) ou o lance já aberto
	if tok != _auto_tok or not is_inside_tree() or _simulated or _lance_open: return
	if not is_same(ms.pending, r): return
	await _choose(k)

## v22.1: dados do lance 3D (uniforme do clube, número e cor de pele do herói, minuto e jogada).
func _lance3d_opts(kind: String, outcome: String, res: Dictionary) -> Dictionary:
	var s := S()
	var kit := Lance3D.kit_for(Data.team_colors(s.club if ms.comp != "selecao" else "Seleção"), int(s.get("num", 10)))
	var hc: Dictionary = HeroAnim.meta().get("heroes", {}).get(String(s.get("hero", "")), {})
	if String(hc.get("skin", "")) != "": kit.skin = Color(String(hc.skin))
	if String(hc.get("hair", "")) != "": kit.hair = Color(String(hc.hair))
	if PlayerLook.is_custom(s):   # v22.9: o jogador criado entra em campo com a aparência dele
		kit.look = s.look
		kit.skin = Color(String(s.look.get("skin", "#d39668")))
		kit.hair = Color(String(s.look.get("hair_col", "#2b1a12")))
	return {"outcome": outcome, "kind": "pen" if kind == "pen" else "shot", "kit": kit,
		"caption": "%s' · %s" % [str(res.get("mt", ms.minute)), String(res.get("choice", "")).to_upper()],
		"atmos": P3DAtmosphere.of(ms, s),   # v22.7 (Fase 05): estádio, horário, clima e torcida do jogo
		# v23.9 (Fase 9): faixa do gol. O placar é lido do motor na hora (já com o gol que ele decidiu).
		"scorer": String(s.get("nick", "")) if String(s.get("nick", "")) != "" else String(s.get("n", "")),
		"minute": str(res.get("mt", ms.minute)),
		"assist": String(res.get("fx", "")) == "assist",   # gol de um companheiro com passe seu
		"score_fn": _score_now}

## v23.9: placar atual na ordem mandante x visitante, para a faixa do gol.
func _score_now() -> Array:
	if ms == null: return []
	var us: String = S().club if ms.comp != "selecao" else "Seleção"
	return [us, int(ms.sc[0]), int(ms.sc[1]), String(ms.opp)] if ms.home else [String(ms.opp), int(ms.sc[1]), int(ms.sc[0]), us]

## v25.0: enquanto um lance seu está sendo resolvido (cena 3D, falta, resultado), a partida fica
## congelada: sem pausa com "simular o resto", sem relógio andando e sem outro lance em paralelo.
var _lance_open := false

## v25.1: a partida é narrada (central de narração + lances 3D). O minicampo 2D só volta com a
## chave de reversão "match_pitch2d" das configurações (sem botão: é a volta segura, se precisar).
static func legacy_pitch() -> bool:
	return bool(SaveManager.settings.get("match_pitch2d", false))

## v26.4: a partida não para para o jogador decidir: o atleta escolhe sozinho (MatchEngine.auto_pick)
## e o lance é narrado e mostrado em 3D. As escolhas manuais só voltam com a chave de reversão
## "match_choices" das configurações (sem botão, como o minicampo 2D).
static func manual_choices() -> bool:
	return bool(SaveManager.settings.get("match_choices", false))

const FEED_MAX := 7

func _choose(i: int) -> void:
	if _lance_open: return     # toque duplo / chamada repetida: o lance já está em andamento
	_lance_open = true
	await _choose_inner(i)
	_lance_open = false

func _choose_inner(i: int) -> void:
	var s := S()
	var kind: String = "hold"
	var is_sp_opt := false
	var opt_txt := ""
	if ms.cur.has("dec"):
		var spo := ms.special_opt()
		if i >= (ms.cur.dec[1] as Array).size() and not spo.is_empty():
			kind = String(spo[1])   # jogada especial do estilo
			is_sp_opt = true
		else:
			var oo: Array = ms.cur.dec[1][clampi(i, 0, (ms.cur.dec[1] as Array).size() - 1)]
			kind = "pen" if (oo.size() > 4 and String(oo[4]) == "pen") else String(oo[1])
			opt_txt = String(oo[0])
	if opt_txt == "" and is_sp_opt: opt_txt = String(ms.special_opt()[0])
	var sp_before: float = ms.special
	var res: Dictionary
	# v20.6: chute direto numa falta perigosa vira o minigame (mira, efeito, força, barreira e goleiro)
	var fk_game := kind == "shot" and not is_sp_opt and String(ms.cur.get("sp", "")) == "falta"
	# v22.3 (Fase 02): finalização interativa em 3D. O gesto vira intenção, o MatchEngine resolve
	# com ela (uma vez) e a cena mostra o resultado. Se a cena falhar antes do chute, resolve sem ela.
	var live3d := P3DMatchBridge.can_interact(ms, i) if (not fk_game and _spd() < 2.0) else {}
	# v22.4 (Fase 03): passe e drible viram construção de jogada em 3D (só os lances importantes,
	# por padrão: o jogador não precisa controlar todo passe). Mesmo contrato da finalização.
	var play3d := P3DPlayBridge.can_interact(ms, i) if (not fk_game and _spd() < 2.0 and not bool(live3d.get("ok", false))) else {}
	# v22.6 (Fase 04): lance de defesa vira defesa em 3D (marcação, bote, carrinho, interceptação,
	# bloqueio, disputa e goleiro). Mesmo contrato; se a cena falhar, o lance segue pela simulação.
	var def3d := P3DDefenseBridge.can_interact(ms, i) if (not fk_game and _spd() < 2.0 and not bool(live3d.get("ok", false)) and not bool(play3d.get("ok", false))) else {}
	var live_shown := false
	var play_shown := false
	var def_shown := false
	_play_finish = false
	if fk_game:
		UI.clear(action_box)
		var fsetup := FreeKickSys.setup(String(ms.cur.dec[0]), ms.gk, GameManager.rng)
		var msr: MatchEngine = ms
		res = await FreeKick.play(main, s, fsetup, ms.gk, String(ms.opp), opt_txt, func(j: Dictionary) -> Dictionary: return msr.choose(i, j))
		if not is_inside_tree(): return
		# a partida foi simulada enquanto a falta estava aberta: não há mais lance para mostrar
		if res.is_empty():
			refresh()
			return
	elif bool(live3d.get("ok", false)):
		UI.clear(action_box)
		var msr3: MatchEngine = ms
		var o3 := _lance3d_opts(kind, "", {"mt": ms.minute_txt, "choice": opt_txt})
		o3.merge(Lance3D.settings_opts(), true)
		o3.types = live3d.types
		o3.type = String(live3d.base) if String(live3d.base) in (live3d.types as Array) else String((live3d.types as Array)[0])
		var r3: Dictionary = await Lance3D.play_live(main.overlay, o3, func(it: Dictionary) -> Dictionary: return msr3.choose(i, {}, it))
		if bool(r3.resolved):
			res = r3.res
			live_shown = String(r3.result) != ""
		else:
			res = ms.choose(i)      # a cena 3D não abriu (ou demorou): o lance segue como antes
		if not is_inside_tree(): return
		if res.is_empty():
			refresh()
			return
	elif bool(play3d.get("ok", false)):
		UI.clear(action_box)
		var msr4: MatchEngine = ms
		var o4 := _lance3d_opts(kind, "", {"mt": ms.minute_txt, "choice": opt_txt})
		o4.merge(Lance3D.settings_opts(), true)
		o4.kind = String(play3d.kind)
		o4.types = play3d.types
		o4.type = String(play3d.base)
		o4.foe_kit = _foe_kit(o4.kit)
		# sem ação do jogador a cena manda intenção vazia: vira intenção neutra (sem ajuste de chance),
		# para o motor saber que a jogada aconteceu na cena 3D
		var kind4 := String(play3d.kind)
		var r4: Dictionary = await Play3D.play_live(main.overlay, o4, func(it: Dictionary) -> Dictionary:
			return msr4.choose(i, {}, it if not it.is_empty() else P3DPlayBridge.intent_neutral(kind4)))
		if bool(r4.resolved):
			res = r4.res
			live_shown = String(r4.result) != ""
			play_shown = live_shown
			_play_finish = bool(r4.get("finish", false)) and bool((res.get("play", {}) as Dictionary).get("chain", false))
		else:
			res = ms.choose(i)      # a cena 3D não abriu (ou demorou): o lance segue como antes
		if not is_inside_tree(): return
		if res.is_empty():
			refresh()
			return
	elif bool(def3d.get("ok", false)):
		UI.clear(action_box)
		var msr5: MatchEngine = ms
		var o5 := _lance3d_opts(kind, "", {"mt": ms.minute_txt, "choice": opt_txt})
		o5.merge(Lance3D.settings_opts(), true)
		o5.types = def3d.types
		o5.base = String(def3d.base)
		o5.block = String(def3d.block)
		o5.pos = String(s.get("pos", "Volante"))
		o5.foe_kit = _foe_kit(o5.kit)
		# sem ação do jogador: intenção neutra (sem ajuste de chance), para o motor saber que foi na cena 3D
		var r5: Dictionary = await Defense3D.play_live(main.overlay, o5, func(it: Dictionary) -> Dictionary:
			return msr5.choose(i, {}, it if not it.is_empty() else P3DDefenseBridge.intent_neutral()))
		if bool(r5.resolved):
			res = r5.res
			live_shown = String(r5.result) != ""
			def_shown = live_shown
		else:
			res = ms.choose(i)      # a cena 3D não abriu (ou demorou): o lance segue como antes
		if not is_inside_tree(): return
		if res.is_empty():
			refresh()
			return
	else:
		res = ms.choose(i)
	# v16: retorno do ritmo e da jogada especial
	if res.get("special", false):
		Motion.burst(self, Vector2(size.x / 2, size.y * 0.45), UI.GOLD, 24)
		AudioManager.sfx("sparkle")
	elif ms.special >= 100.0 and sp_before < 100.0 and not ms.special_used:
		main.toast("JOGADA ESPECIAL PRONTA! Aparece no próximo lance que combina com o seu estilo.", "ok")
	if res.ok and int(res.get("rhythm", 0)) >= 3:
		FX.float_text(self, "EM CHAMAS!", Vector2(size.x / 2, size.y * 0.5), UI.GOLD, 40)
	UI.clear(action_box)
	# o lance aparece (cena 3D ou, só na reversão, minicampo) antes do resultado
	if true:
		var waiting := UI.label("%s..." % res.choice, UI.FS, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		action_box.add_child(waiting)
		if is_instance_valid(scroll) and is_instance_valid(pitch):
			var pt := int(pitch.get_parent().position.y - 10)
			create_tween().tween_property(scroll, "scroll_vertical", maxi(0, pt), 0.25).set_trans(Tween.TRANS_CUBIC)
		var sc_for: bool = res.fx == "gol" or res.fx == "assist"
		var sc_ag: bool = "adversário marca" in res.t
		# v22.1: sua finalização em 3D (visual pixel). O resultado já veio do MatchEngine; a cena só mostra.
		var o3d := ""
		if live_shown: o3d = Defense3D.last_result if def_shown else (Play3D.last_result if play_shown else Lance3D.last_result)   # v22.3/v22.4/v22.6: já mostrado na cena 3D interativa
		elif not fk_game and Lance3D.enabled() and _spd() < 2.0: o3d = Lance3D.outcome_of(kind, res)
		if live_shown:
			if sc_for:
				if is_instance_valid(crowd): crowd.cheer()
				flow.begin("GOAL_CELEBRATION")
				flow.end("GOAL_CELEBRATION")
		elif not fk_game:   # a falta já foi mostrada no minigame
			if o3d != "":
				if is_instance_valid(pitch): pitch.play(kind, res.ok, sc_for, sc_ag)   # (reversão) o minicampo segue por baixo
				if sc_for:
					if is_instance_valid(crowd): crowd.cheer()
					flow.begin("GOAL_CELEBRATION")
				await Lance3D.play(main.overlay, _lance3d_opts(kind, o3d, res))
				if sc_for: flow.end("GOAL_CELEBRATION")
			elif is_instance_valid(pitch):
				await pitch.play(kind, res.ok, sc_for, sc_ag)
			if not is_inside_tree(): return
		# seu gol ou assistência: cena do gol (cinemática) e replay em câmera lenta
		# (não no Turbo nem com animações reduzidas; com o lance 3D, a comemoração já foi nele)
		_scene_done = o3d != "" and sc_for
		if o3d != "":
			pass
		elif sc_for and not Motion.reduced() and _spd() < 2.0:
			var tc: Array = Data.team_colors(s.club if ms.comp != "selecao" else "Seleção")
			var who := ("%s MARCA!" % String(s.nick).to_upper()) if res.fx == "gol" else ("ASSISTÊNCIA DE %s" % String(s.nick).to_upper())
			if is_instance_valid(crowd): crowd.cheer()
			flow.begin("GOAL_CELEBRATION")
			await GoalScene.play(main.overlay, String(s.hero), int(res.get("m", ms.minute)), "GOOOL!", who, tc, "assist" if res.fx == "assist" else "gol")
			flow.end("GOAL_CELEBRATION")
			_scene_done = true
			if not is_inside_tree(): return
		# v19.3: desarme ou drible certo vira cena curta (no máximo 2 por partida, para não cansar)
		elif res.ok and String(res.fx) in ["defesa", "drible"] and not Motion.reduced() and _spd() < 2.0 and ms.moments < 2:
			ms.moments += 1
			var tcm: Array = Data.team_colors(s.club if ms.comp != "selecao" else "Seleção")
			await GoalScene.play_moment(main.overlay, "desarme" if res.fx == "defesa" else "drible", String(s.hero), int(res.get("m", ms.minute)), String(s.nick), tcm)
			if not is_inside_tree(): return
		if sc_for and o3d == "" and is_instance_valid(pitch) and not Motion.reduced() and _spd() < 2.0:
			await get_tree().create_timer(0.5).timeout
			if not is_inside_tree() or not is_instance_valid(pitch): return
			flow.begin("REPLAY")
			await pitch.replay(kind, true, true)
			flow.end("REPLAY")
			if not is_inside_tree(): return
		if sc_for: flow.mark("MATCH_RESUME")
		if not is_instance_valid(action_box):
			# tela remontada durante o lance: o resultado já está na narração; segue o jogo na tela nova
			refresh()
			return
		if is_instance_valid(pitch): pitch.resume("gol" if sc_for else ("sofreu" if sc_ag else ""))
		_push_mom(0.1 if sc_for else (-0.1 if sc_ag else (0.04 if res.ok else -0.04)))
		UI.clear(action_box)
	var c := UI.section(action_box, "RESULTADO DO LANCE", UI.GREEN if res.ok else UI.RED)
	FX.pop_in(c.get_parent(), 0.0, 0.85)
	var h := UI.hbox(12)
	var face := UI.portrait(Assets.hero_face(s.hero, res.expr), 110, UI.GREEN if res.ok else UI.RED)
	h.add_child(face)
	var tv := UI.vbox(6)
	tv.add_child(UI.label(res.t, UI.FS, UI.GREEN if res.ok else UI.WHITE, true))
	tv.add_child(UI.small(res.why))
	h.add_child(tv)
	c.add_child(h)
	if res.fx != "" and ResourceLoader.exists("res://assets/fx/%s.webp" % res.fx):
		c.add_child(UI.tex(Assets.fx(res.fx), Vector2(0, 90)))
	face.scale = Vector2(0.8, 0.8)
	face.pivot_offset = Vector2(55, 63)
	create_tween().tween_property(face, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fpos := Vector2(size.x / 2, size.y * 0.55)
	# faixa do lance (só nos que importam: gol, assistência, desarme, drible, cartões)
	var fk := ""
	match res.fx:
		"gol": fk = "gol"
		"assist": fk = "assistencia"
		"amarelo": fk = "cartao_amarelo"
		"vermelho": fk = "cartao_vermelho"
		"defesa": fk = "desarme" if res.ok else ""
		"drible": fk = "drible" if res.ok else ""
	if res.get("off", false): fk = "impedimento"
	if fk != "": FX.faixa(self, fk, size.y * 0.16, 1.1, 1.1 if fk in ["gol", "assistencia"] else 0.95)
	if res.fx == "gol":
		_goal_fx("GOOOL!", "%s marca!" % String(s.nick).to_upper(), true)
		FX.float_text(self, "+1 GOL", fpos, UI.GREEN, 42)
	elif res.fx == "assist":
		_goal_fx("GOOOL!", "Assistência de %s" % s.nick, true)
		FX.float_text(self, "+1 ASSISTÊNCIA", fpos, UI.GREEN, 38)
	elif res.fx == "amarelo" or res.fx == "vermelho":
		FX.card(self, res.fx == "vermelho")
		FX.shake(self, 8)
		AudioManager.sfx("whistle")
		var red: bool = res.fx == "vermelho"
		if is_instance_valid(pitch) and pitch.live: pitch.card_anim(0, red, -1)   # v22.0: o árbitro mostra o cartão no campo
		_lt(("CARTÃO VERMELHO · %s'" if red else "CARTÃO AMARELO · %s'") % _ilab(res), String(s.nick), UI.RED if red else UI.GOLD, Assets.fx(res.fx), 1.5)
	elif res.ok:
		AudioManager.sfx("ok")
		FX.sparkle(self, fpos, UI.GREEN)
		Motion.ring(self, fpos, UI.GREEN, 220, 0.45)
		FX.float_text(self, "BOA!", fpos, UI.GREEN)
		if res.fx in ["drible", "defesa"]:
			_lt(("DRIBLE · %s'" if res.fx == "drible" else "DESARME · %s'") % _ilab(res), String(s.nick), UI.GREEN, Assets.fx(res.fx), 1.3)
	else:
		AudioManager.sfx("bad")
		FX.float_text(self, "ERROU", fpos, Color("#ff6a78"))
	_sync_score()
	_add_line({"m": res.m, "t": res.choice + ": " + res.t, "fx": res.fx})
	var cont := UI.button("CONTINUAR", _step)
	c.add_child(cont)
	_focus_actions()
	if not manual_choices() and not _play_finish:
		_auto_continue(cont)
	if _play_finish:
		# v22.4: FINALIZAR na jogada armada: segue direto para a chance e abre a finalização 3D
		_play_finish = false
		_auto_finish = true
		_step.call_deferred()

## v26.4: sem escolhas, o resultado fica na tela um tempo para ser lido e a partida segue sozinha
## (CONTINUAR adianta). Se o botão sumiu (tocado, tela remontada, partida simulada), não faz nada.
func _auto_continue(btn: Button) -> void:
	_auto_tok += 1
	var tok := _auto_tok
	await get_tree().create_timer(AUTO_RESULT / _spd()).timeout
	await _auto_hold()
	if tok != _auto_tok or not is_instance_valid(btn) or not btn.is_inside_tree() or btn.is_queued_for_deletion(): return
	if running or _lance_open or _simulated or not is_inside_tree(): return
	_step()

## v22.4: uniforme dos marcadores na construção 3D (cores do adversário; sem escudo, sem marca).
## v22.7 (Fase 05): dados da entrada em campo / cerimônia no estádio 3D (a mesma atmosfera dos lances:
## clima, noite e horário do MatchEngine; porte pela competição e fase).
func _stadium_opts(mode: String) -> Dictionary:
	var s := S()
	var o := _lance3d_opts("shot", "", {"mt": ms.minute_txt})
	var a: Dictionary = o.get("atmos", {})
	var home_name := String(a.get("home_name", ""))
	var est := String(Data.league_team(home_name).get("estadio", ""))
	if est == "": est = "Estádio · " + home_name
	var comp: String = Data.stage(s.stage).n if ms.comp == "liga" else ("Copa Nacional" if ms.comp == "copa" else ("Copa Continental" if ms.comp == "continental" else (RegionalSys.NAME if ms.comp == "regional" else "Seleção")))
	if P3DAtmosphere.is_final(ms.comp, s): comp += " · Final"
	var us: String = s.club if ms.comp != "selecao" else "Seleção"
	o.mode = mode
	o.foe_kit = _foe_kit(o.kit)
	o.title = est.to_upper()
	o.sub = "%s · %s · %s · %s" % [comp.to_upper(), ms.kick, P3DAtmosphere.TIME_TXT.get(String(a.get("time", "")), ""), P3DAtmosphere.WEATHER_TXT.get(String(a.get("weather", "")), "")]
	o.teams = "%s x %s" % [us.to_upper(), String(ms.opp).to_upper()]
	o.banner_sub = String(P3DAtmosphere.TIER_TXT.get(String(a.get("tier", "")), ""))
	return o

func _foe_kit(mine: Dictionary) -> Dictionary:
	var k := Lance3D.kit_for(Data.team_colors(String(ms.opp)), 4)
	var a: Color = k.shirt
	var b: Color = mine.get("shirt", Color.RED)
	if Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.35:
		k = {"shirt": Color("#f2f2f2"), "shorts": Color("#1d2a5c"), "socks": Color("#f2f2f2"), "num": Color("#1d2a5c")}
	return k

## Rola a tela até a área de ação (decisão/resultado ficam sempre à vista).
func _focus_actions() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(action_box):
		var target := int(action_box.position.y + action_box.size.y - scroll.size.y + 40)
		create_tween().tween_property(scroll, "scroll_vertical", maxi(0, target), 0.35).set_trans(Tween.TRANS_CUBIC)

## Pausa (saída pela navegação): simula o resto e mostra o fim de jogo.
func sim_rest_and_finish() -> void:
	if GameManager.match_session == null: return
	if _lance_open:   # v25.0: nunca simula por cima de um lance aberto (o placar mudaria duas vezes)
		if main: main.toast("Termine o lance primeiro.", "info")
		return
	GameManager.match_session.simulate_rest()
	_simulated = true
	_finish()

var _ht_scene_done := false   # a cena do intervalo roda uma vez por partida

func _halftime(r: Dictionary) -> void:
	if not is_instance_valid(action_box): return
	if is_instance_valid(pitch) and pitch.live: pitch.pause_at_center()
	# v21.1: cena do vestiário com a prancheta tática (pula com um toque; não roda com
	# animações reduzidas). A escolha do intervalo continua igual logo depois.
	var msh: MatchEngine = GameManager.match_session
	flow.mark("HALF_TIME")
	_state_force = "INTERVALO"
	_refresh_state()
	if msh != null and not _ht_scene_done:
		_ht_scene_done = true
		flow.begin("HALF_TIME")
		await HalftimeScene.run(main.overlay, {"sc": [int(msh.sc[0]), int(msh.sc[1])], "club": String(S().club), "opp": String(msh.opp)})
		flow.end("HALF_TIME")
		if not is_instance_valid(action_box) or not is_inside_tree(): return
	FX.faixa(self, "intervalo", size.y * 0.3, 0.9)
	var c := UI.section(action_box, "INTERVALO", UI.BLUE)
	var h := UI.hbox(12)
	h.add_child(UI.portrait(Assets.npc("coach", "determinado"), 96, UI.BLUE))
	h.add_child(UI.label(r.t, UI.FS - 1))
	c.add_child(h)
	var hts := UI.label("1º TEMPO · " + stats_text(), 15, Color(1, 1, 1, 0.8), true)
	hts.name = "EstatisticasIntervalo"
	c.add_child(hts)
	if not manual_choices():
		# v26.4: o intervalo também não espera toque: o atleta decide (MatchEngine.auto_halftime)
		var k: int = ms.auto_halftime()
		var hp := UI.label("▶ No vestiário: %s" % String(r.opts[k][0]), UI.FS, UI.GREEN, true)
		hp.name = "EscolhaAuto"
		c.add_child(hp)
		_focus_actions()
		_auto_tok += 1
		var tok := _auto_tok
		await get_tree().create_timer(AUTO_RESULT / _spd()).timeout
		await _auto_hold()
		if tok != _auto_tok or not is_inside_tree() or not is_instance_valid(action_box) or _simulated: return
		if not is_same(ms.pending, r): return
		_ht_pick(k)
		return
	for i in r.opts.size():
		var n: int = i
		c.add_child(UI.option(r.opts[i][0], "", func(): _ht_pick(n), UI.BLUE))
	_focus_actions()

## Escolha do intervalo (toque, ou o atleta sozinho na v26.4): vale uma vez só.
func _ht_pick(n: int) -> void:
	if ms.ht_done: return
	var t := ms.halftime(n)
	flow.mark("SECOND_HALF")
	_state_force = ""
	_refresh_state()
	_add_line({"m": 46, "t": t})
	if is_instance_valid(pitch) and pitch.live:
		pitch.kickoff(1)
		pitch.free_play = true
	FX.faixa(self, "retorno", size.y * 0.3, 0.7)
	_step()

var _simulated := false   # "simular o resto": empate no mata-mata vai para o sorteio, sem disputa

func _finish() -> void:
	if GameManager.match_session == null: return     # v22.6: fim de jogo já registrado (nunca registra duas vezes)
	var s := S()
	for lt in get_children():
		if lt.has_meta("lower_third"): lt.queue_free()   # fim de jogo: tarjas de lance saem de cena
	FX.faixa(main.overlay, "fim", main.size.y * 0.16, 1.0)
	flow.mark("FULL_TIME")
	_state_force = "ENCERRADA"
	_refresh_state()
	var narr: Array = []
	for it in GameManager.match_session.narr:
		narr.append("%s' %s" % [MatchEngine.mlabel(it), it.t])
	# mata-mata empatado e jogado até o fim: disputa de pênaltis ao vivo (v16.5)
	var pen := {}
	var msx: MatchEngine = GameManager.match_session
	if msx.comp in ["copa", "continental"] and msx.sc[0] == msx.sc[1] and not _simulated:
		running = true
		pen = await Shootout.run(main, s, msx.opp, msx.T, msx.O)
		running = false
		if GameManager.match_session == null: return
	var sm := GameManager.finish_match(pen)
	sm.day = int(s.day)   # (antes ia em "d", que é o indicador de EMPATE: toda derrota virava "empate")
	sm.narr = narr.slice(-40)
	sm.press = false
	s.last_match = sm
	GameManager.save_now()
	AudioManager.set_context("festa" if sm.w else "carreira")
	_whistle(END_WHISTLE)   # v27.3: apito final de três toques (a frase narrada do fim não apita)
	if sm.lvl_up: main.toast("SUBIU DE NÍVEL! Distribua seus pontos", "level")
	var rk := _rk(sm)
	# v18.2: cenas de fim de jogo (só em partida jogada; não no Turbo nem com animações reduzidas)
	var scene_ok: bool = not _simulated and not Motion.reduced() and _spd() < 2.0
	var my_team: String = s.club if sm.get("comp", "liga") != "selecao" else "Seleção"
	var ed := {"club": my_team, "opp": sm.opp, "sc": sm.sc, "hero": String(s.hero), "cols": Data.team_colors(my_team),
		"comp": String(sm.get("comp", "liga")), "pen": not pen.is_empty()}   # v25.7: frase certa em mata-mata e pênaltis
	# v19.9: empate também tem cena (menos quando foi para os pênaltis: aí a disputa já foi a cena)
	if scene_ok and (rk in ["w", "l"] or (rk == "d" and pen.is_empty())):
		running = true
		await GoalScene.play_end(main.overlay, {"w": "vitoria", "l": "derrota"}.get(rk, "empate"), ed)
		var cup_txt := String(sm.get("cup", ""))
		if "CAMPEÃO" in cup_txt.to_upper():
			var comp_s := String(sm.get("comp", "liga"))
			ed.trophy = {"copa": "res://assets/trophies/copa_nacional.png", "continental": "res://assets/trophies/copa_continental.png"}.get(comp_s, "res://assets/trophies/liga.png")
			ed.name = {"copa": "Copa Nacional", "continental": "Copa Continental", "regional": RegionalSys.NAME}.get(comp_s, "Título")
			# v22.7 (Fase 05): a taça levantada no estádio 3D da final; se não abrir, a cena 2D de antes
			var cer3d := false
			if Stadium3D.enabled():
				var oc := _stadium_opts("cerimonia")
				oc.cup = String(ed.name).to_upper()
				oc.sub = "%s %d x %d %s" % [my_team, int(sm.sc[0]), int(sm.sc[1]), String(sm.opp)]
				cer3d = await Stadium3D.play(main.overlay, oc)
				if not is_inside_tree(): return
			if not cer3d: await GoalScene.play_end(main.overlay, "titulo", ed)
		running = false
		if not is_inside_tree(): return
	# v19.5: lesão no jogo vira cena (o herói cai segurando a perna) antes do resumo
	if scene_ok and int(sm.get("inj", 0)) > 0 and HeroAnim.available():
		running = true
		await GoalScene.play_injury(main.overlay, String(s.hero), int(sm.inj), Data.team_colors(my_team))
		running = false
		if not is_inside_tree(): return
	flow.mark("MATCH_RESULT")
	refresh()
	get_tree().create_timer(2.5).timeout.connect(func(): if is_instance_valid(main) and main.current_name == "match": main.maybe_ask_notifications())
	var res := "VITÓRIA!" if rk == "w" else ("EMPATE" if rk == "d" else "DERROTA")
	if not (scene_ok and rk in ["w", "l"]):
		FX.banner(main.overlay, res, UI.GREEN if rk == "w" else (UI.GOLD if rk == "d" else UI.RED), "%s %d x %d %s" % [s.club, sm.sc[0], sm.sc[1], sm.opp], 0.8)
	if sm.w:
		FX.confetti(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.4), 90)
		_photo_flashes()
		Motion.burst(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.42), UI.GOLD, 24)

# ---------- fim de jogo (compacto) ----------
func _end_view(sm: Dictionary) -> void:
	var s := S()
	var rk := _rk(sm)
	var res := "VITÓRIA" if rk == "w" else ("EMPATE" if rk == "d" else "DERROTA")
	var col := UI.GREEN if rk == "w" else (UI.GOLD if rk == "d" else UI.RED)
	var v := UI.section(box, "", col)
	v.add_child(UI.label(res, UI.FS + 14, col, true, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(10)
	row.add_child(_team(s.club if sm.comp != "selecao" else "Seleção", Assets.crest(s.club if sm.comp != "selecao" else "Seleção")))
	row.add_child(UI.label("%d x %d" % [sm.sc[0], sm.sc[1]], UI.FS + 20, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_team(sm.opp, Assets.crest(sm.opp)))
	v.add_child(row)
	var rh := UI.hbox(14)
	rh.add_child(UI.portrait(Assets.hero_face(s.hero, "comemorando" if float(sm.r) >= 7.5 else ("feliz" if float(sm.r) >= 6.5 else ("pensativo" if float(sm.r) >= 5.5 else "triste"))), 120, col))
	var rv := UI.vbox(4)
	var nl := UI.label("NOTA 0.0", UI.FS + 12, UI.GOLD, true)
	rv.add_child(nl)
	FX.count(nl, 0.0, float(sm.r), "NOTA %.1f", 0.9)
	rv.add_child(UI.label(sm.lb, UI.FS - 2, UI.WHITE, true))
	rv.add_child(UI.small("Gols %d · Assistências %d · Passes-chave %d · Desarmes %d · Erros %d" % [sm.st.g, sm.st.a, sm.st.kp, sm.st.tk, sm.st.er]))
	rv.add_child(UI.label("+%d XP" % sm.x, UI.FS - 2, UI.BLUE, true))
	rh.add_child(rv)
	v.add_child(rh)
	FX.pop_in(rh, 0.25)
	if sm.has("cup"): v.add_child(UI.badge(sm.cup, UI.GOLD))
	if int(sm.inj) > 0: v.add_child(UI.badge("LESÃO: %d dias fora" % sm.inj, UI.RED))
	if float(s.pop) >= 8 and not sm.get("press", false):
		box.add_child(UI.button("COLETIVA PÓS-JOGO", func(): _post_press(sm), "gold"))
	if sm.has("highlights") and not sm.highlights.is_empty():
		box.add_child(UI.button("MELHORES MOMENTOS (%d)" % sm.highlights.size(), func(): _replay(sm.highlights), "gold", 92))
	if sm.has("stats"):
		var stv := UI.section(box, "ESTATÍSTICAS DA PARTIDA")
		var hdr := UI.hbox(8)
		hdr.add_child(UI.tex(Assets.crest(s.club if sm.comp != "selecao" else "Seleção"), Vector2(44, 44)))
		hdr.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		hdr.add_child(UI.label("", 10))
		var oc := UI.tex(Assets.crest(sm.opp), Vector2(44, 44))
		oc.size_flags_horizontal = Control.SIZE_SHRINK_END
		hdr.add_child(oc)
		stv.add_child(hdr)
		var si := 0
		for k in sm.stats:
			var vals: Array = sm.stats[k]
			stv.add_child(_stat_row(k, int(vals[0]), int(vals[1]), k == "Posse de bola", si))
			si += 1
	if sm.has("team"):
		var ttv := UI.section(box, "NOTAS DO TIME")
		var t_best := float(sm.team[0].r)
		for t in sm.team:
			var mine: bool = t.get("me", false)
			var trow := UI.hbox(10)
			var t_nl := UI.label(("%s%s" % ["★ " if float(t.r) >= t_best else "", t.n]), UI.FS - 4, UI.GOLD if mine else UI.WHITE, mine)
			t_nl.custom_minimum_size.x = 230
			t_nl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			trow.add_child(t_nl)
			var t_pl := UI.label(String(t.pos).left(3).to_upper(), 16, UI.MUTED, true)
			t_pl.custom_minimum_size.x = 50
			t_pl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			trow.add_child(t_pl)
			var t_rv := float(t.r)
			trow.add_child(UI.bar(t_rv, 10, UI.GREEN if t_rv >= 7 else (UI.GOLD if t_rv >= 6 else UI.RED), 12))
			var t_rl := UI.disp("%.1f" % t_rv, 30, UI.GOLD if mine else UI.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
			t_rl.size_flags_horizontal = Control.SIZE_SHRINK_END
			trow.add_child(t_rl)
			ttv.add_child(trow)
	var det := UI.button("OCULTAR DETALHES" if show_details else "VER DETALHES DA PARTIDA", func():
		show_details = not show_details
		refresh(), "ghost", 72)
	box.add_child(det)
	if show_details:
		var dv := UI.section(box, "LANCE A LANCE")
		for l in sm.get("narr", []):
			dv.add_child(UI.label(l, UI.FS - 5, UI.MUTED))
	box.add_child(UI.button("VOLTAR AO INÍCIO", func(): main.go("home"), "primary"))
	var head := _match_headline(sm)
	if not head.is_empty():
		box.add_child(UI.strip("O JORNAL DE AMANHÃ"))
		box.add_child(Newspaper.front(head, s))
	_table_card(s, 0)

## Manchete da partida: a notícia mais recente gerada por ela, ou uma manchete do resultado.
## Resultado pelo placar ("w" vitória, "d" empate, "l" derrota) — não depende de chaves que
## possam ter sido sobrescritas (saves antigos guardavam o dia em "d").
static func _rk(sm: Dictionary) -> String:
	var sc: Array = sm.get("sc", [0, 0])
	if int(sc[0]) > int(sc[1]): return "w"
	if int(sc[0]) == int(sc[1]): return "d"
	return "l"

func _match_headline(sm: Dictionary) -> Dictionary:
	var s := S()
	for n in s.news.slice(0, 6):
		if int(n.d) == int(s.day) and int(n.seas) == int(s.seas) and not NewsSys.is_routine(n):
			return n
	var rk := _rk(sm)
	var t := ("%s VENCE O %s E %s FAZ A DIFERENÇA" % [s.club, sm.opp, s.nick]) if rk == "w" else (("EMPATE CONTRA O %s" % sm.opp) if rk == "d" else ("%s PERDE PARA O %s" % [s.club, sm.opp]))
	return {"t": t, "cat": "derrota" if rk == "l" else "partida", "d": int(s.day), "seas": int(s.seas)}

## Linha de estatística estilo TV: valor | barra dupla | valor (anima ao aparecer).
func _stat_row(name: String, a: int, b: int, pct: bool, idx: int) -> Control:
	var v := UI.vbox(2)
	var h := UI.hbox(6)
	var la := UI.disp(("%d%%" % a) if pct else str(a), 32, Color.WHITE)
	la.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	la.custom_minimum_size.x = 70
	h.add_child(la)
	h.add_child(UI.label(name, UI.FS - 4, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER))
	var lb := UI.disp(("%d%%" % b) if pct else str(b), 32, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	lb.size_flags_horizontal = Control.SIZE_SHRINK_END
	lb.custom_minimum_size.x = 70
	h.add_child(lb)
	v.add_child(h)
	var bars := UI.hbox(4)
	var tot := maxf(1.0, float(a + b))
	var ba := UI.bar(0, 100, UI.RED, 10)
	ba.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	var bb := UI.bar(0, 100, Color("#c9a9b0"), 10)
	bars.add_child(ba)
	bars.add_child(bb)
	v.add_child(bars)
	UI.when_ready(ba, func():
		var tw := ba.create_tween().set_parallel(true)
		tw.tween_property(ba, "value", 100.0 * a / tot, 0.6).set_delay(0.08 * idx).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(bb, "value", 100.0 * b / tot, 0.6).set_delay(0.08 * idx).set_trans(Tween.TRANS_CUBIC))
	return v

## Replay dos melhores momentos no minicampo, um a um, com legenda.
func _replay(hl: Array) -> void:
	var s := S()
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.overlay.add_child(layer)
	_free_with_screen(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var c := UI.card(UI.GOLD, Color("#0c1a10"))
	c.custom_minimum_size = Vector2(660, 0)
	var v := UI.vbox(10)
	c.add_child(v)
	var title := UI.disp("MELHORES MOMENTOS", 46, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(title)
	var pv := PitchView.new()
	pv.number = int(s.num)
	pv.custom_minimum_size.y = 420
	pv.clip_contents = true   # v19.7: a torcida não cobre o título MELHORES MOMENTOS
	v.add_child(pv)
	var cap := UI.label("", UI.FS, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(cap)
	var cnt := UI.label("", 18, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(cnt)
	var stop := [false]
	var wl: WeakRef = weakref(layer)
	v.add_child(UI.button("FECHAR", func():
		stop[0] = true
		var l: Control = wl.get_ref()
		if l:
			if l.get_parent(): l.get_parent().remove_child(l)
			l.queue_free(), "ghost", 80))
	center.add_child(c)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(pv): return
	# campo inteiro com as cores dos clubes (sem jogo corrido: só os lances)
	var lm: Dictionary = s.get("last_match", {})
	var us_name: String = s.club if String(lm.get("comp", "liga")) != "selecao" else "Seleção"
	pv.live_start(String(s.pos), Data.team_colors(us_name), Data.team_colors(String(lm.get("opp", ""))), 0.5)
	pv.free_play = false
	for i in hl.size():
		if stop[0] or not is_instance_valid(pv): break
		var h: Dictionary = hl[i]
		cap.text = "%s'  %s" % [MatchEngine.mlabel(h), h.t]
		cnt.text = "Lance %d de %d" % [i + 1, hl.size()]
		var conc: bool = h.get("conceded", false)
		await pv.play("def" if conc else String(h.kind), false if conc else bool(h.ok), bool(h.scored) and not conc, conc)
		if not is_inside_tree() or not is_instance_valid(pv): return
		if h.scored: AudioManager.sfx("goal")
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 600 and not stop[0] and is_inside_tree(): await get_tree().process_frame
	if is_instance_valid(layer) and not layer.is_queued_for_deletion():
		if layer.get_parent(): layer.get_parent().remove_child(layer)
		layer.queue_free()

func _post_press(sm: Dictionary) -> void:
	var s := S()
	var rk := _rk(sm)
	var res := "vitória" if rk == "w" else ("empate" if rk == "d" else "derrota")
	var ps := EventSys.press_set(s, res)
	var btns := []
	var opts: Array = ps.o
	for i in opts.size():
		var n: int = i
		btns.append({"t": opts[i].t, "style": "ghost", "cb": func():
			sm.press = true
			var r := EventSys.press_answer(s, n, res)
			GameManager.save_now()
			GameManager.changed()
			main.result(r, refresh)})
	main.modal("COLETIVA PÓS-JOGO", String(ps.q), btns, Assets.npc("press", "curiosa"), {}, UI.GOLD)

## v20.8: nuvenzinha de chuva (sprite novo) que passa por cima do placar quando a cabeça está cheia.
func _storm_cloud() -> void:
	if Motion.reduced(): return
	var cl := TextureRect.new()
	cl.texture = LifeScene.sprite("nuvem")
	cl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cl.size = Vector2(190, 111)
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.position = Vector2(-160, size.y * 0.16)
	add_child(cl)
	for i in 6:
		var dr := TextureRect.new()
		dr.texture = LifeScene.sprite("gota")
		dr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dr.size = Vector2(34, 34)
		dr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(dr)
		dr.position = Vector2(20 + i * 26, 85)
		var dt := dr.create_tween().set_loops()
		dt.tween_interval(i * 0.09)
		dt.tween_property(dr, "position:y", 190.0, 0.45).from(85.0)
		dt.parallel().tween_property(dr, "modulate:a", 0.0, 0.45).from(1.0)
	var tw := cl.create_tween()
	tw.tween_property(cl, "position:x", size.x + 20, 4.0)
	tw.tween_callback(cl.queue_free)

