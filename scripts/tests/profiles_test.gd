extends Control
## Visual Upgrade 2.0, Fase 11 (v24.1): perfis BAIXA / MÉDIA / ALTA do 3D.
## Não abre carreira nem grava nada: a configuração é lida só da memória e devolvida no fim.
## Desempenho medido aqui é do computador de testes. NÃO é medição em aparelho Android.
var ok := 0
var fail := 0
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
