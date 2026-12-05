extends Node
## Simulação de políticas: o quanto JOGAR BEM muda o resultado da partida (profundidade das escolhas).
##   godot --headless --path . res://scenes/tests/policy_sim.tscn -- [partidas] [posição]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 300
	var posf: String = args[1] if args.size() > 1 else "Atacante"
	GameManager.muted_signals = true
	var hero: String = {"Atacante": "M01", "Meia": "M02", "Volante": "M04", "Zagueiro": "M05"}.get(posf, "M01")
	GameManager.new_career({"hero": hero, "slot": 9, "seed": 77, "diff": "normal"})
	var base: Dictionary = GameManager.s
	base.stage = "pro"
	for a in base.a: base.a[a] = 74
	base.en = 85; base.conf = 60.0; base.mor = 65.0; base.coach = 70.0
	base = base.duplicate(true)
	for pol in ["aleatorio", "seguro", "sempre_passe", "esperto"]:
		var tot := {"r": 0.0, "g": 0, "a": 0, "w": 0, "er": 0, "tk": 0}
		for k in n:
			var s: Dictionary = base.duplicate(true)
			s.day = k                  # a partida é sorteada a partir de temporada+dia: varia o dia
			s.seas = 1 + k / 100
			GameManager.s = s
			GameManager.rng.seed = 1000 + k
			var m := MatchEngine.new(s, {"t": "PARTIDA", "comp": "liga", "round": k % 7})
			var guard := 0
			while guard < 60:
				guard += 1
				var st := m.advance()
				if st.is_empty() or st.kind == "end": break
				if st.kind == "halftime": m.halftime(0); continue
				if st.kind != "decision": continue
				m.choose(_pick(pol, st.opts, m))
			var sm := m.finish()
			tot.r += float(sm.r); tot.g += int(sm.st.g); tot.a += int(sm.st.a); tot.w += 1 if sm.w else 0
			tot.er += int(sm.st.er); tot.tk += int(sm.st.tk)
		print("%-10s nota %.2f · gols %.2f · assist %.2f · vitórias %d%% · erros %.2f · desarmes %.2f" % [pol, tot.r / n, float(tot.g) / n, float(tot.a) / n, int(100.0 * tot.w / n), float(tot.er) / n, float(tot.tk) / n])
	get_tree().quit()

func _pick(pol: String, opts: Array, m: MatchEngine) -> int:
	match pol:
		"aleatorio": return GameManager.rng.randi() % opts.size()
		"sempre_passe":
			for i in opts.size(): if String(opts[i].kind) == "pass": return i
			return 0
		"seguro":
			var b := 0
			for i in opts.size(): if float(opts[i].p) > float(opts[b].p): b = i
			return b
		_:
			var b := 0
			var bv := -99.0
			for i in opts.size():
				var v := _ev(opts[i], m)
				if v > bv: bv = v; b = i
			return b

## Valor esperado aproximado de uma opção (gol = 1).
func _ev(o: Dictionary, m: MatchEngine) -> float:
	var p := float(o.p)
	match String(o.kind):
		"shot", "pen": return p
		"dribble": return p * (Difficulty.k(m.s, "drib") + 0.12)
		"pass": return p * (Difficulty.k(m.s, "assist") + 0.1)
		"def": return p * 0.15 - (1.0 - p) * 0.48
		_: return p * 0.05
