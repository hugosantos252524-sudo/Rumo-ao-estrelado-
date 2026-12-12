extends "res://scripts/tests/soak_memory.gd"
## v23.0 (Fase 06): sonda de travamentos. Joga partidas de verdade (telas do dia a dia, partida ao
## vivo, decisões, lances 3D) e anota o tempo de cada quadro com o contexto (tela, cena 3D aberta).
## Saída: FPS médio, percentil 95, quadros acima de 33/50/100 ms e os piores quadros com o contexto.
## Só mede; não muda nada no jogo. Não toca no save do jogador (usa o espaço 3, como o soak).
##   xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/perf_probe.tscn -- rounds=3

var dts: PackedFloat32Array = PackedFloat32Array()
var spikes: Array = []          # [ms, contexto, t]
var _t_prev := 0
var _rec := false
var _t_start := 0
var _ctx_counts := {}
var _cpu := {}          # contexto curto -> [soma ms, quadros, pior ms] do tempo de processamento (CPU, sem desenho)

func _ready() -> void:
	ROUNDS = 3
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("rounds="): ROUNDS = int(String(a).substr(7))
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_size(Vector2i(720, 1280))
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.anim = "full"
	SaveManager.settings.match_speed = 1.0
	SaveManager.settings.lance3d = true
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 333})
	main.enter_career()
	await get_tree().create_timer(1.0).timeout
	_rec = true
	_t_start = Time.get_ticks_msec()
	_t_prev = Time.get_ticks_usec()
	for r in ROUNDS:
		await _round(r)
		await _settle()
	_rec = false
	_report()
	get_tree().quit()

func _ctx() -> String:
	var c := String(main.current_name) if main else "?"
	if main and main.overlay:
		for n in main.overlay.get_children():
			if n is CanvasItem and (n as CanvasItem).visible and String(n.name) != "": c += "+" + String(n.name)
	if main and main.modal_open: c += "+modal"
	return c

func _process(_dt: float) -> void:
	if not _rec: return
	var now := Time.get_ticks_usec()
	var ms := float(now - _t_prev) / 1000.0
	_t_prev = now
	dts.append(ms)
	var c := _ctx()
	_ctx_counts[c] = int(_ctx_counts.get(c, 0)) + 1
	var short := _short(c)
	var pt := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var e: Array = _cpu.get(short, [0.0, 0, 0.0])
	e[0] += pt
	e[1] += 1
	e[2] = maxf(e[2], pt)
	_cpu[short] = e
	if ms > 50.0: spikes.append([ms, c, (Time.get_ticks_msec() - _t_start) / 1000.0])

## contexto sem os nomes gerados (@PanelContainer@123): só o que importa para agrupar
func _short(c: String) -> String:
	var parts := c.split("+")
	var o: Array = []
	for p in parts:
		if p.begins_with("@"): continue
		if not o.has(p): o.append(p)
	return "+".join(o)

func _report() -> void:
	for k in _cpu:
		var e: Array = _cpu[k]
		if int(e[1]) >= 5: print("PERF cpu %-28s quadros %5d  media %6.2f ms  pior %7.2f ms" % [k, int(e[1]), float(e[0]) / float(e[1]), float(e[2])])
	var arr := Array(dts)
	arr.sort()
	var n := arr.size()
	var tot := 0.0
	for x in arr: tot += float(x)
	var c33 := 0
	var c50 := 0
	var c100 := 0
	for x in arr:
		if x > 33.4: c33 += 1
		if x > 50.0: c50 += 1
		if x > 100.0: c100 += 1
	print("PERF quadros=%d fps_medio=%.1f p50=%.1fms p95=%.1fms p99=%.1fms pior=%.1fms >33ms=%d >50ms=%d >100ms=%d" % [n, 1000.0 * n / maxf(tot, 1.0),
		arr[n / 2], arr[int(n * 0.95)], arr[int(n * 0.99)], arr[n - 1], c33, c50, c100])
	spikes.sort_custom(func(a, b): return a[0] > b[0])
	var by_ctx := {}
	for s in spikes: by_ctx[s[1]] = int(by_ctx.get(s[1], 0)) + 1
	print("PERF picos por contexto: ", by_ctx)
	for i in mini(25, spikes.size()):
		print("PERF pico %6.1f ms  t=%6.1fs  %s" % [spikes[i][0], spikes[i][2], spikes[i][1]])
