extends Screen
## TREINO: desafio do treinador, treino de hoje, semana de treinos e chances de evolução.

func build() -> void:
	var s := S()
	_live_field()
	_challenge(s)
	var e := GameManager.today()
	if e.t in [CalendarSys.TREINO, CalendarSys.TATICO, CalendarSys.RECUPERACAO] or not e.done:
		DayPanel.build(box, self)
	# semana
	var wv := UI.section(box, "SEMANA DE TRABALHO")
	var w0 := int(s.day) - CalendarSys.weekday(int(s.day))
	for d in range(maxi(0, w0), mini(w0 + 7, s.cal.size())):
		var x: Dictionary = s.cal[d]
		var col: Color = CalendarSys.COLOR[x.t]
		var h := UI.hbox(10)
		h.add_child(UI.label(CalendarSys.WEEKDAYS[CalendarSys.weekday(d)], UI.FS - 4, UI.GOLD if d == int(s.day) else UI.MUTED, true))
		h.get_child(0).custom_minimum_size.x = 70
		h.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(UI.badge(CalendarSys.label(x), col))
		h.add_child(UI.label(("OK " + String(x.get("res", ""))) if x.done else "", UI.FS - 6, UI.GREEN))
		wv.add_child(h)
	# atributos e chances
	var av := UI.section(box, "SEUS ATRIBUTOS")
	# v26.6: as porcentagens de verdade (idade, nutricionista, dificuldade e item de treino entram na conta)
	var ch := "Treino individual: leve %d%%, moderado %d%%, intenso %d%% de chance de +1 (até o potencial +8)." % [
		int(TrainingSys.effective_chance(s, 1) * 100), int(TrainingSys.effective_chance(s, 2) * 100), int(TrainingSys.effective_chance(s, 3) * 100)]
	var age := int(s.get("age", 20))
	if age >= 30: ch += " Aos %d anos o corpo evolui mais devagar." % age
	av.add_child(UI.small(ch))
	var cap := TrainingSys.attr_cap(s)
	for k in Data.attr_keys():
		UI.stat(av, Data.attr_name(k), s.a[k], cap, UI.RED, "%d / %d" % [s.a[k], cap])
	var cv := UI.section(box, "TREINADOR · " + String(Data.coach.name).to_upper())
	var h2 := UI.hbox(12)
	h2.add_child(UI.portrait(Assets.npc("coach", "feliz" if float(s.coach) >= 70 else ("irritado" if float(s.coach) < 35 else "pensativo")), 100, UI.GOLD))
	var t := "Você é titular absoluto." if float(s.coach) >= 70 else ("Você briga por posição." if float(s.coach) >= 35 else "Você começa no banco. Treine e jogue bem para mudar isso.")
	var tv := UI.vbox(6)
	tv.add_child(UI.label(t, UI.FS - 2))
	UI.stat(tv, "Confiança do técnico", s.coach, 100, UI.GOLD)
	h2.add_child(tv)
	cv.add_child(h2)

func _challenge(s: Dictionary) -> void:
	var c: Dictionary = s.cc
	if c.st == "none": return
	var v := UI.section(box, "DESAFIO DO TREINADOR", UI.GOLD)
	var h := UI.hbox(12)
	h.add_child(UI.portrait(Assets.npc("coach", "determinado" if c.st == "offer" else "pensativo"), 100, UI.GOLD))
	var an := Data.attr_name(c.k).to_lower()
	if c.st == "offer":
		h.add_child(UI.label(Data.coach.challenge_offer.replace("{nick}", String(s.nick)).replace("{attr}", an), UI.FS - 2))
		v.add_child(h)
		v.add_child(UI.small("Meta: %s %d -> %d em 21 dias, treinando (pontos de nível não contam) · Recompensa: técnico +5, XP +40, moral +3" % [Data.attr_name(c.k), c.b, int(c.b) + 2]))
		var bh := UI.hbox(8)
		bh.add_child(UI.button("ACEITAR DESAFIO", func():
			CoachChallenge.accept(s)
			GameManager.toast(CoachChallenge.accept_msg(s), "coach")   # v26.2
			GameManager.save_now()
			GameManager.changed()
			refresh(), "green"))
		bh.add_child(UI.button("AGORA NÃO", func():
			CoachChallenge.refuse(s)
			GameManager.toast("Desafio recusado · Técnico −1", "info")   # v26.2
			GameManager.save_now()
			GameManager.changed()
			refresh(), "ghost"))
		v.add_child(bh)
	else:
		var g := maxi(0, int(s.a[c.k]) - int(c.b))
		var left := maxi(0, int(c.dl) - CoachChallenge.abs_day(s))
		h.add_child(UI.label("%s está de olho na sua %s. Faltam %d dias." % [Data.coach.name, an, left], UI.FS - 2))
		v.add_child(h)
		UI.stat(v, "%s: +%d de +2" % [Data.attr_name(c.k), g], g, 2, UI.GREEN, "%d/2" % g)

## v23.0 GAMEPLAY AO VIVO (Fase 1): campo inteiro em 3D para correr com a bola. Treino livre: não gasta
## o dia, não dá XP e não grava nada (a ligação com a carreira vem na Fase 6).
func _live_field() -> void:
	var v := UI.section(box, "CAMPO AO VIVO · TREINO LIVRE", UI.GOLD)
	v.add_child(UI.small("Segure o dedo no campo para correr, encoste na bola para conduzir e deslize rápido para chutar. Um marcador tenta tirar a bola de você. Treino livre: não gasta o dia nem altera a carreira."))
	v.add_child(UI.button("ENTRAR NO CAMPO", open_live_field, "gold"))

func open_live_field() -> Control:
	if not ResourceLoader.exists(LIVE_SCENE): return null
	var lf: Control = (load(LIVE_SCENE) as PackedScene).instantiate()
	main.overlay.add_child(lf)
	if lf.has_method("set_marker"): lf.call("set_marker", true)   # v24.9: treino com marcador
	return lf

const LIVE_SCENE := "res://scenes/live/live_field.tscn"
