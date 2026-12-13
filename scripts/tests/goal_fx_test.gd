extends Node
## Visual Upgrade 2.0, Fase 9: rede com molas e comemorações novas. Não abre carreira nem mexe em save;
## o resultado do lance continua vindo do MatchEngine (aqui só se mede a parte visual).
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	print("== REDE E COMEMORAÇÕES (Fase 9) ==")
	await _net()
	_celebrations()
	_pick()
	var src := FileAccess.get_file_as_string("res://scripts/labs/pixel3d_goal_lab.gd")
	_check("pick_celebration(result_detail, rng)" in src and "_finish(" in src, "a cena do gol escolhe a comemoração depois do resultado (não muda o resultado)")
	print("REDE E COMEMORAÇÕES: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)

func _net() -> void:
	var w := P3DWorld.new()
	add_child(w)
	await get_tree().process_frame
	var hit := Vector3(1.8, 1.2, -1.5)
	var far := Vector2(-2.8, 1.6)
	w.net_hit(hit, 0.6)
	var peak_hit := 0.0
	var t_hit := -1.0
	var t_far := -1.0
	var max_all := 0.0
	var t := 0.0
	var settled := -1.0
	while t < 4.0:
		w.step(1.0 / 60.0)
		t += 1.0 / 60.0
		var dh := w.net_disp_at(hit.x, hit.y)
		peak_hit = maxf(peak_hit, dh)
		if t_hit < 0.0 and dh > 0.05: t_hit = t
		if t_far < 0.0 and absf(w.net_disp_at(far.x, far.y)) > 0.01: t_far = t
		max_all = maxf(max_all, w.net_peak())
		if settled < 0.0 and w._net_amp <= 0.0: settled = t
	_check(peak_hit > 0.15, "rede: estufa no ponto onde a bola bateu", "%.2f m" % peak_hit)
	_check(t_hit >= 0.0 and t_far > t_hit, "rede: o movimento passa para os vizinhos (chega depois longe do toque)", "%.2f s → %.2f s" % [t_hit, t_far])
	_check(max_all < 0.9, "rede: não estica além do limite", "%.2f m" % max_all)
	_check(settled > 0.8 and settled < 3.1, "rede: balança e para sozinha (1 a 3 s)", "%.2f s" % settled)
	_check(w.net_peak() < 0.001, "rede: volta ao lugar", "%.4f m" % w.net_peak())
	_check(w.net_disp_at(-3.66, 1.0) == 0.0 and w.net_disp_at(0.0, 0.0) == 0.0, "rede: presa nas traves e no chão")
	# um segundo chute durante o balanço soma sem quebrar
	w.net_hit(hit, 0.6)
	for i in 20: w.step(1.0 / 60.0)
	w.net_hit(Vector3(-1.0, 0.5, -1.8), 0.7)
	var ok2 := true
	for i in 240:
		w.step(1.0 / 60.0)
		if is_nan(w.net_peak()) or w.net_peak() > 0.95: ok2 = false
	_check(ok2, "rede: dois toques seguidos continuam estáveis")
	w.queue_free()

func _sole(r: P3DRig, s: String) -> Vector3:
	return (r.j["shin_" + s] as Node3D).global_transform * P3DRig.SOLE

func _celebrations() -> void:
	for n in P3DRig.CELEBRATIONS:
		var r := P3DRig.make({}, false)
		add_child(r)
		_check(r.ap.has_animation(n), "comemoração \"%s\" existe" % n)
		r.play(n, 0.0)
		r.step(0.0)
		var lo := INF
		var hi := -INF
		var knee_lo := INF
		var length := r.ap.get_animation(n).length
		var t := 0.0
		while t < length:
			r.step(1.0 / 30.0)
			t += 1.0 / 30.0
			var a := minf(_sole(r, "l").y, _sole(r, "r").y)
			lo = minf(lo, a)
			hi = maxf(hi, a)
			for s in ["l", "r"]:
				knee_lo = minf(knee_lo, (r.j["shin_" + s] as Node3D).global_position.y)
		if n == "joelhos":
			_check(knee_lo > -0.06 and knee_lo < 0.09, "joelhos: o joelho encosta no gramado sem afundar", "%.3f m" % knee_lo)
			_check(lo > -0.04, "joelhos: a chuteira não afunda", "%.3f m" % lo)
		elif n in ["cruza_bracos", "aponta"]:
			_check(lo > -0.03 and hi < 0.03, "%s: os dois pés no chão" % n, "%.3f a %.3f m" % [lo, hi])
		r.free()

func _pick() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var seen := {}
	var angle := 0
	for i in 200:
		seen[P3DRig.pick_celebration("NO CANTO", r)] = true
		if P3DRig.pick_celebration("NO ÂNGULO", r) == "aponta": angle += 1
	_check(seen.size() >= 5, "as comemorações variam de gol para gol", str(seen.keys()))
	_check(angle > 110, "gol no ângulo: aponta para a torcida na maioria das vezes", "%d de 200" % angle)
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 42
	b.seed = 42
	var same := true
	for i in 30:
		if P3DRig.pick_celebration("RASTEIRO", a) != P3DRig.pick_celebration("RASTEIRO", b): same = false
	_check(same, "mesma semente, mesma comemoração (replay igual)")
