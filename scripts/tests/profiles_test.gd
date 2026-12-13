extends Control
## Visual Upgrade 2.0, Fase 11 (v24.1): perfis BAIXA / MÉDIA / ALTA do 3D.
## Não abre carreira nem grava nada: a configuração é lida só da memória e devolvida no fim.
## Desempenho medido aqui é do computador de testes. NÃO é medição em aparelho Android.
var ok := 0
var fail := 0
const GL := preload("res://scripts/labs/pixel3d_goal_lab.gd")
const SCRIPTS := ["res://scripts/labs/pixel3d_goal_lab.gd", "res://scripts/labs/pixel3d_play_lab.gd",
	"res://scripts/labs/pixel3d_stadium_lab.gd", "res://scripts/live/live_field.gd"]

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t0 := Time.get_ticks_msec()
	var safety := get_tree().create_timer(150.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		get_tree().quit(2))
	print("== PERFIS DO 3D (Fase 11) ==")
	_tables()
	_setting()
	await _goal_lab()
	await _fallback()
	await _stadium()
	print("PERFIS: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)

func _tables() -> void:
	for path in SCRIPTS:
		var sc: Script = load(String(path))
		var P: Dictionary = sc.get_script_constant_map().get("PROFILES", {})
		var nm: String = String(path).get_file()
		_check(P.has("ALTO") and P.has("EQUILIBRADO") and P.has("ECONOMICO"), nm + ": três perfis (ALTO, EQUILIBRADO, ECONOMICO)")
		if not P.has("ALTO"): continue
		var A: Dictionary = P.ALTO
		var E: Dictionary = P.EQUILIBRADO
		var B: Dictionary = P.ECONOMICO
		_check(int(A.shrink) == int(E.shrink), nm + ": ALTO mantém o mesmo tamanho de pixel (estilo igual)", "%d" % int(A.shrink))
		_check(int(A.crowd) > int(E.crowd) and float(A.particles) > float(E.particles), nm + ": ALTO tem mais torcida e partículas", "%d/%d" % [int(A.crowd), int(E.crowd)])
		_check(bool(A.shadows) and bool(A.get("shadow_hi", false)) and not bool(E.get("shadow_hi", false)), nm + ": só o ALTO usa a sombra em 2 faixas")
		_check(int(B.shrink) == 4 and not bool(B.shadows) and int(B.crowd) < int(E.crowd), nm + ": ECONÔMICO continua leve (pixel maior, sem sombra, menos torcida)")
		var src := FileAccess.get_file_as_string(String(path))
		_check('"maxima"' in src and '"ALTO"' in src, nm + ": a configuração ALTA abre o perfil ALTO")

func _setting() -> void:
	var seen := {}
	var q := "auto"
	for i in 4:
		seen[q] = true
		q = Lance3D.next_quality(q)
	_check(q == "auto" and seen.size() == 4, "o botão percorre AUTOMÁTICA → BAIXA → MÉDIA → ALTA e volta", str(seen.keys()))
	for v in ["auto", "economico", "alta", "maxima"]:
		_check(Lance3D.QUALITY_TXT.has(v), "nome na tela para \"%s\"" % v, String(Lance3D.QUALITY_TXT.get(v, "")))
	_check(Lance3D.next_quality("valor_estranho") == "auto", "valor desconhecido volta para AUTOMÁTICA (configuração antiga não quebra)")

func _fps(secs: float) -> float:
	var n := 0
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		n += 1
	return n / maxf(t, 0.001)

func _goal_lab() -> void:
	var lab: Control = (load(Lance3D.SCENE) as PackedScene).instantiate()
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.seed_value = 3
	add_child(lab)
	await get_tree().process_frame
	lab.play_match({"outcome": "GOL", "quality": "maxima", "cine": true})
	var t := 0.0
	while lab.stage != "C" and t < 12.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_check(lab.profile_name == "ALTO", "lance do gol: configuração ALTA usa o perfil ALTO", lab.profile_name)
	_check(lab.world.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "ALTO: sombra em 2 faixas")
	var crowd_alto: int = lab.world.crowd.multimesh.visible_instance_count if lab.world.crowd else 0
	var f_alto: float = await _fps(2.5)
	lab.set_profile("EQUILIBRADO")
	await get_tree().process_frame
	_check(lab.world.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "MÉDIA: sombra como antes")
	var crowd_med: int = lab.world.crowd.multimesh.visible_instance_count if lab.world.crowd else 0
	var f_med: float = await _fps(2.5)
	_check(crowd_alto >= crowd_med, "ALTO mostra pelo menos a mesma torcida", "%d ≥ %d (total %d)" % [crowd_alto, crowd_med, int(lab.world.crowd_total)])
	lab.set_profile("ECONOMICO")
	await get_tree().process_frame
	_check(not lab.world.sun.shadow_enabled, "BAIXA: sem sombra")
	print("  DESEMPENHO (computador de testes, não medido em aparelho): ALTO %.1f q/s · MÉDIA %.1f q/s" % [f_alto, f_med])
	lab.queue_free()
	await get_tree().process_frame

## v24.2 (Fase 12): a queda do ALTO vale para a sessão inteira (antes cada lance voltava ao ALTO).
func _fallback() -> void:
	var keep_auto: String = GL.auto_profile
	GL.auto_profile = ""
	GL.alto_cap = false
	_check(GL.maxima_profile() == "ALTO", "sessão nova: ALTA começa no perfil ALTO")
	var lab: Control = (load(Lance3D.SCENE) as PackedScene).instantiate()
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.seed_value = 5
	add_child(lab)
	await get_tree().process_frame
	lab._fps_hist = [5.0, 5.0, 5.0, 5.0] as Array[float]
	lab.play_match({"outcome": "GOL", "quality": "maxima", "cine": true})
	_check(lab._fps_hist.is_empty() and lab._fps_skip == lab.FPS_WARMUP, "cada lance mede do zero e ignora o primeiro segundo (carregamento)")
	await get_tree().process_frame
	# simula um aparelho lento: média de quadros abaixo de 28 por segundo
	var slow: Array[float] = [12.0, 12.0, 12.0]
	lab._fps_hist = slow
	lab.fps_avg = 12.0
	var t := 0.0
	while lab.profile_name == "ALTO" and t < 3.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_check(lab.profile_name == "EQUILIBRADO", "aparelho lento: o ALTO desce para MÉDIA", lab.profile_name)
	_check(GL.alto_cap and GL.auto_profile == "", "a queda fica lembrada só nesta sessão, sem marcar o aparelho como fraco")
	lab.queue_free()
	await get_tree().process_frame
	var lab2: Control = (load(Lance3D.SCENE) as PackedScene).instantiate()
	lab2.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab2.seed_value = 6
	add_child(lab2)
	await get_tree().process_frame
	lab2.play_match({"outcome": "DEFESA", "quality": "maxima", "cine": true})
	await get_tree().process_frame
	_check(lab2.profile_name == "EQUILIBRADO", "próximo lance já começa em MÉDIA (não engasga de novo)", lab2.profile_name)
	lab2.queue_free()
	await get_tree().process_frame
	var play_src := FileAccess.get_file_as_string("res://scripts/labs/pixel3d_play_lab.gd")
	var live_src := FileAccess.get_file_as_string("res://scripts/live/live_field.gd")
	_check("maxima_profile()" in play_src and "maxima_profile()" in live_src, "passes/dribles e campo ao vivo seguem a mesma queda")
	GL.auto_profile = "ECONOMICO"
	_check(GL.maxima_profile() == "ECONOMICO", "aparelho já marcado como fraco: ALTA também fica leve")
	GL.auto_profile = keep_auto
	GL.alto_cap = false
	var save_src := FileAccess.get_file_as_string("res://scripts/save/save_manager.gd")
	_check(not ("alto_cap" in save_src), "nada disso vai para o save")

func _stadium() -> void:
	var st: Control = (load("res://scenes/labs/pixel3d_stadium_lab.tscn") as PackedScene).instantiate()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(st)
	await get_tree().process_frame
	st.play_match({"mode": "curta", "quality": "maxima", "atmos": {"tier": "grande"}})
	await get_tree().process_frame
	_check(st.profile_name == "ALTO", "estádio: configuração ALTA usa o perfil ALTO", st.profile_name)
	var c_alto: int = st.world.crowd.multimesh.visible_instance_count if st.world.crowd else 0
	var f_alto: float = await _fps(2.5)
	st.set_profile("EQUILIBRADO")
	var c_med: int = st.world.crowd.multimesh.visible_instance_count if st.world.crowd else 0
	var f_med: float = await _fps(2.5)
	_check(c_alto > c_med, "estádio grande: ALTO enche mais a arquibancada", "%d > %d (lugares %d)" % [c_alto, c_med, int(st.world.crowd_total)])
	print("  ESTÁDIO (computador de testes, não medido em aparelho): ALTO %.1f q/s · MÉDIA %.1f q/s" % [f_alto, f_med])
	st.queue_free()
	await get_tree().process_frame
