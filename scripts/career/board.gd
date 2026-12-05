class_name BoardSys
extends RefCounted
## Diretoria: expectativa da temporada, confiança (0-100) e avaliação final com consequência.

static func setup(s: Dictionary) -> void:
	var t: Array = s.lg.t
	var mine := float(t[int(s.lg.ci)].s)
	var rank := 1
	for r in t:
		if float(r.s) > mine: rank += 1
	var goal: Array
	if s.stage != "pro": goal = [4, "Desenvolver o jogador e brigar pelo G-4"]
	elif rank == 1: goal = [1, "Ser campeão"]
	elif rank <= 3: goal = [3, "Terminar entre os 3 primeiros"]
	elif rank <= 5: goal = [5, "Terminar entre os 5 primeiros"]
	else: goal = [6, "Fazer uma campanha segura (6º ou melhor)"]
	var conf := float(s.get("board", {}).get("conf", 60))
	s.board = {"conf": clampf(conf, 20, 90), "target": goal[0], "label": goal[1], "rank": rank}

## Capitania: liderança no elenco + confiança do técnico + experiência.
static func check_captain(s: Dictionary) -> void:
	if s.get("captain", false) or s.stage != "pro": return
	RelationshipSys.ensure(s)
	if float(s.rel.team) >= 72 and float(s.coach) >= 65 and int(s.age) >= 21 and int(s.gm) >= 30:
		s.captain = true
		for p in s.get("squad", []): p.erase("cap")
		NewsSys.add(s, "%s é o novo capitão do %s!" % [s.n, s.club], "premio")
		GameManager.toast("VOCÊ É O NOVO CAPITÃO!", "ok")

static func after_match(s: Dictionary, sm: Dictionary) -> void:
	if not s.has("board") or sm.get("comp", "liga") != "liga": return
	var d := (2.0 if sm.w else (0.0 if sm.d else -2.0)) + (float(sm.r) - 6.0)
	s.board.conf = clampf(float(s.board.conf) + d, 0, 100)

static func mood(s: Dictionary) -> String:
	var c := float(s.get("board", {}).get("conf", 60))
	return "satisfeito" if c >= 70 else ("sorrindo" if c >= 55 else ("pensativo" if c >= 40 else "bravo"))

## Avaliação de fim de temporada. Devolve o texto do presidente.
static func evaluate(s: Dictionary, pos: int) -> String:
	if not s.has("board"): return ""
	var b: Dictionary = s.board
	var target := int(b.target)
	var t := ""
	if pos <= target:
		b.conf = clampf(float(b.conf) + 15, 0, 100)
		t = "Meta cumprida (%dº, meta: %s). A diretoria está muito satisfeita." % [pos, String(b.label).to_lower()]
		if s.stage == "pro" and int(s.sal) > 0:
			s.sal = int(int(s.sal) * 1.1)
			t += " Aumento salarial de 10%."
			NewsSys.add(s, "Diretoria do %s premia %s com aumento salarial." % [s.club, s.n], "contrato")
	elif pos - target <= 2:
		b.conf = clampf(float(b.conf) - 5, 0, 100)
		t = "Meta não cumprida por pouco (%dº). A diretoria cobra mais na próxima temporada." % pos
	else:
		b.conf = clampf(float(b.conf) - 15, 0, 100)
		t = "Campanha abaixo do esperado (%dº). A diretoria está insatisfeita." % pos
		if float(b.conf) < 30 and s.stage == "pro":
			t += " Você foi colocado na lista de transferências."
			NewsSys.add(s, "O %s coloca %s na lista de transferências." % [s.club, s.n], "mercado")
			TransferSys.gen_offers(s)
	b.last = t
	return t
