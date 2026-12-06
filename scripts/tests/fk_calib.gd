extends SceneTree
## v20.6: calibragem do minigame de falta no motor de verdade.
## Uso: godot --headless --path . -s res://scripts/tests/fk_calib.gd
## Para cada posição, acha faltas com chute direto e compara a conversão:
## sem minigame (simular/robôs, igual à v20.5) e com cinco perfis de jogador.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gm = root.get_node("GameManager")
	var fks = load("res://scripts/match/freekick.gd")
	var mecls = load("res://scripts/match/match_engine.gd")
	var r := RandomNumberGenerator.new()
	r.seed = 2060
	gm.new_career({"hero": "M01", "slot": 9, "seed": 2060})
	var base: Dictionary = gm.s.duplicate(true)
	for pos in ["Atacante", "Meia", "Volante", "Zagueiro"]:
		var cases := []
		for j in 600:
			var sj: Dictionary = base.duplicate(true)
			sj.pos = pos
			sj.day = int(sj.day) + j
			var m = mecls.new(sj, {"t": "PARTIDA", "comp": "liga", "round": 1 + j % 9})
			for e in m.ev:
				if String(e.get("sp", "")) == "falta":
					for q in (e.dec[1] as Array).size():
						if String(e.dec[1][q][1]) == "shot": cases.append([sj, e, q, m.gk])
		var line := "%-9s faltas com chute: %4d |" % [pos, cases.size()]
		for prof in ["sem", "sem_toque", "acaso", "medio", "bom", "craque"]:
			var goals := 0
			var n := 0
			for c in cases:
				for rep in 3:
					var m2 = mecls.new((c[0] as Dictionary).duplicate(true), {"t": "PARTIDA", "comp": "liga", "round": 1})
					m2.gk = c[3]
					m2.rng.seed = 7000 + n
					m2.cur = (c[1] as Dictionary).duplicate(true)
					var j: Dictionary = {}
					if prof != "sem":
						var f: Dictionary = fks.setup(String(c[1].dec[0]), c[3], r)
						j = _play(fks, f, prof, r)
					var res: Dictionary = m2.choose(int(c[2]), j)
					if res.ok: goals += 1
					n += 1
			line += " %s %.1f%%" % [prof, 100.0 * goals / maxf(1.0, n)]
		print(line)
	gm.s = {}
	quit()

## Perfis: sem_toque (o tempo acaba em tudo), acaso (toques aleatórios), medio (mira num canto,
## efeito ao acaso, força 60% na zona), bom (contorna a barreira, 75% na zona), craque (90%).
func _play(fks, f: Dictionary, prof: String, r: RandomNumberGenerator) -> Dictionary:
	if prof == "sem_toque": return fks.judge(f, Vector2(0.5, 0.5), 0.0, 0, 1)
	if prof == "acaso": return fks.judge(f, Vector2(r.randf(), r.randf()), r.randf_range(-1, 1), [-1, 0, 0, 1][r.randi() % 4], r.randi() % 3)
	var skill: float = {"medio": 0.6, "bom": 0.75, "craque": 0.9}[prof]
	var u := r.randf()
	var side := 0
	var hit := 2 if u < skill * 0.35 else 1
	if u >= skill:
		hit = 0
		side = -1 if r.randf() < 0.5 else 1
	if prof == "medio":
		return fks.judge(f, Vector2([0.08, 0.92][r.randi() % 2], [0.25, 0.75][r.randi() % 2]), r.randf_range(-1, 1), side, hit)
	var ax := 0.08 if float(f.kx) > 0.5 else 0.92
	var cv := 0.6
	for q in 21:
		var cc := -1.0 + q * 0.1
		var mx: float = fks.mid_x(f, Vector2(ax, 0.25), cc)
		if mx < float(f.w0) or mx > float(f.w1):
			cv = cc
			break
	return fks.judge(f, Vector2(ax, 0.25), cv + r.randf_range(-0.15, 0.15), side, hit)
