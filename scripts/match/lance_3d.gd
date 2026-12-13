class_name Lance3D
extends RefCounted
## v22.1: a finalização do herói em 3D com visual pixel, dentro da partida da carreira.
## v22.3 (Fase 02): a finalização ficou INTERATIVA (play_live). A cena abre antes do resultado,
## o gesto do jogador vira uma intenção (P3DMatchBridge), o MatchEngine resolve o lance com ela
## (uma vez só) e a cena mostra exatamente o que o motor decidiu. A animação nunca decide.
## Se a cena falhar ou demorar antes do chute, quem chama resolve pelo caminho antigo.
##
## play() continua existindo: é o modo "só assistir" (v22.1), em que o resultado já veio pronto.
## Nada é gravado. Desliga em animações reduzidas, no Turbo e na opção "Lances em 3D".
## Desempenho: a cena é carregada em segundo plano quando a partida abre (preload_scene) e
## reaproveitada entre os lances da mesma partida (não é montada de novo a cada chute).

const SCENE := "res://scenes/labs/pixel3d_goal_lab.tscn"
const MAX_MS := 20000

static var last_result := ""      # o que a cena mostrou por último (testes)
static var max_ms := MAX_MS       # tempo máximo de um lance (os testes diminuem para testar o limite)
static var fail_next := false     # testes: simula a cena 3D sem carregar
static var built := 0             # quantas vezes a cena foi montada (testes de reaproveitamento)
static var _pool: Control = null

static func enabled() -> bool:
	return bool(SaveManager.settings.get("lance3d", true)) and not Motion.reduced()

## Que cena mostrar para o lance já resolvido. "" = este lance não tem cena 3D.
## Cabeçada de escanteio, falta (tem minigame próprio) e impedimento ficam no minicampo.
static func outcome_of(kind: String, res: Dictionary) -> String:
	if res.is_empty() or bool(res.get("off", false)): return ""
	if String(res.get("sp", "")) in ["escanteio", "falta"]: return ""
	var fx := String(res.get("fx", ""))
	if kind == "dribble": return "GOL" if fx == "gol" else ""
	if kind != "shot" and kind != "pen": return ""
	if fx == "gol": return "GOL"
	if fx != "chute": return ""
	if bool(res.get("post", false)): return "TRAVE"     # v22.3
	if res.has("saved"): return "DEFESA" if bool(res.saved) else "ERRO"
	# sem gol: o texto da narração diz se foi o goleiro ou se a bola saiu
	return "DEFESA" if "goleiro" in String(res.get("t", "")).to_lower() else "ERRO"

## Uniforme do herói a partir das cores do clube (sem escudo, sem marca).
static func kit_for(cols: Array, number: int) -> Dictionary:
	var c0: Color = cols[0] if cols.size() > 0 else Color("#c4182c")
	var c1: Color = cols[1] if cols.size() > 1 else Color("#f2f2f2")
	if c0.get_luminance() > 0.8 and c1.get_luminance() > 0.8: c1 = Color("#14204a")
	return {"shirt": c0, "shorts": c1, "socks": c0, "num": Color("#14204a") if c0.get_luminance() > 0.6 else Color.WHITE, "number": str(number)}

## Opções das Configurações que a cena usa (controle, cinemáticas, efeitos, qualidade).
## v24.1 (Fase 11): qualidade do 3D em quatro níveis. Os valores guardados continuam os mesmos
## ("auto", "economico", "alta") e ganham "maxima"; o antigo "alta" passa a se chamar MÉDIA.
const QUALITY_CYCLE := {"auto": "economico", "economico": "alta", "alta": "maxima", "maxima": "auto"}
const QUALITY_TXT := {"auto": "AUTOMÁTICA", "economico": "BAIXA (aparelho fraco)", "alta": "MÉDIA", "maxima": "ALTA (aparelho forte)"}

static func next_quality(q: String) -> String:
	return String(QUALITY_CYCLE.get(q, "auto"))

static func settings_opts() -> Dictionary:
	var st: Dictionary = SaveManager.settings
	return {"ctrl": P3DMatchBridge.control_mode(), "cine": bool(st.get("lance3d_cine", true)),
		"fx": float(st.get("lance3d_fx", 1.0)), "quality": String(st.get("lance3d_q", "auto"))}

## v22.3: começa a carregar a cena em segundo plano (quando a partida abre). Não trava a tela.
static func preload_scene() -> void:
	if not enabled() or not ResourceLoader.exists(SCENE) or ResourceLoader.has_cached(SCENE): return
	if ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(SCENE)

## v22.3: solta a cena guardada (fim da partida). A próxima partida monta de novo.
static func dispose() -> void:
	if is_instance_valid(_pool): _pool.queue_free()
	_pool = null

static func _packed() -> PackedScene:
	var st := ResourceLoader.load_threaded_get_status(SCENE)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return ResourceLoader.load_threaded_get(SCENE) as PackedScene
	return load(SCENE) as PackedScene

## A cena pronta em `host`: reaproveita a da partida (se houver) ou monta uma nova.
static func _acquire(host: Node) -> Control:
	if is_instance_valid(_pool) and not _pool.is_queued_for_deletion():
		# um lance logo depois do outro: cancela o sumiço do anterior (senão ele esconderia este)
		var old_tw: Variant = _pool.get_meta("fade_tw") if _pool.has_meta("fade_tw") else null
		if old_tw is Tween and (old_tw as Tween).is_valid(): (old_tw as Tween).kill()
		_pool.remove_meta("fade_tw")
		if _pool.get_parent() != host:
			if _pool.get_parent(): _pool.get_parent().remove_child(_pool)
			host.add_child(_pool)
		_pool.set_meta("gen", int(_pool.get_meta("gen", 0)) + 1)
		_pool.name = "Lance3D"
		_pool.visible = true
		_pool.modulate.a = 1.0
		_pool.mouse_filter = Control.MOUSE_FILTER_PASS
		_pool.process_mode = Node.PROCESS_MODE_INHERIT
		(_pool.get("sv") as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
		host.move_child(_pool, -1)
		return _pool
	var ps := _packed()
	if ps == null: return null
	var lab: Control = ps.instantiate()
	if lab == null: return null
	built += 1
	lab.name = "Lance3D"
	host.add_child(lab)
	_pool = lab
	return lab

## Esconde a cena até o próximo lance (parada: sem processar e sem desenhar).
static func _release(lab: Control) -> void:
	if not is_instance_valid(lab): return
	lab.visible = false
	lab.name = "Lance3DGuardado"
	lab.process_mode = Node.PROCESS_MODE_DISABLED
	var sv: SubViewport = lab.get("sv")
	if sv: sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for p in lab.get("_sfx_pool"): (p as AudioStreamPlayer).stop()

## Espera a cena terminar (ou o tempo limite). Devolve a cena se ela ainda existe.
static func _wait_end(lab: Control, tree: SceneTree) -> Control:
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and lab.is_inside_tree() and String(lab.stage) != "FIM" and Time.get_ticks_msec() - t0 < max_ms:
		await tree.process_frame
	return lab if is_instance_valid(lab) else null

## Pausa curta no quadro final e some suavemente (a cena fica guardada para o próximo lance).
static func _fade_out(lab: Control, tree: SceneTree) -> void:
	var t1 := Time.get_ticks_msec()
	var gen := int(lab.get_meta("gen", 0))
	while is_instance_valid(lab) and Time.get_ticks_msec() - t1 < 250: await tree.process_frame
	if not is_instance_valid(lab) or int(lab.get_meta("gen", 0)) != gen: return   # já começou outro lance
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := lab.create_tween()
	tw.tween_property(lab, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_release.bind(lab))
	lab.set_meta("fade_tw", tw)

## v22.1: toca a cena por cima da partida e devolve o resultado mostrado (resultado já decidido).
## Não depende da tela da partida continuar viva: se ela for remontada no meio, a cena termina sozinha.
static func play(host: Node, opts: Dictionary) -> String:
	last_result = ""
	if host == null or not host.is_inside_tree() or not ResourceLoader.exists(SCENE): return ""
	var tree := host.get_tree()
	CrashGuard.enter("lance3d")   # v22.2: se o app morrer aqui, a próxima abertura desliga o 3D
	var lab := _acquire(host)
	if lab == null:
		CrashGuard.leave("lance3d")
		return ""
	var o2 := opts.duplicate()
	o2.erase("resolve")
	lab.play_match(o2)
	lab = await _wait_end(lab, tree)
	CrashGuard.leave("lance3d")
	if lab == null: return ""
	last_result = String(lab.result)
	_fade_out(lab, tree)
	return last_result

## v22.3: o lance interativo. `resolve` = Callable(intent) -> Dictionary (o MatchEngine.choose).
## Devolve {resolved, res, result, failed, intent}:
##  - resolved: o motor resolveu o lance (uma vez só, mesmo que a cena peça de novo);
##  - failed: a cena não abriu ou passou do tempo ANTES do chute -> quem chama resolve sem a cena.
static func play_live(host: Node, opts: Dictionary, resolve: Callable) -> Dictionary:
	last_result = ""
	var box := {"done": false, "res": {}, "intent": {}}
	var out := {"resolved": false, "res": {}, "result": "", "failed": false, "intent": {}}
	if fail_next or host == null or not host.is_inside_tree() or not ResourceLoader.exists(SCENE):
		fail_next = false
		out.failed = true
		return out
	var tree := host.get_tree()
	var once := func(intent: Dictionary) -> Dictionary:
		if bool(box.done): return box.res
		box.done = true
		box.intent = intent
		box.res = resolve.call(intent)
		return box.res
	CrashGuard.enter("lance3d")
	var lab := _acquire(host)
	if lab == null:
		CrashGuard.leave("lance3d")
		out.failed = true
		return out
	var o2 := opts.duplicate()
	o2.resolve = once
	lab.play_match(o2)
	lab = await _wait_end(lab, tree)
	CrashGuard.leave("lance3d")
	var was_done := bool(box.done)
	box.done = true          # daqui para frente a cena não chama mais o motor (nunca resolve duas vezes)
	out.resolved = was_done
	out.res = box.res
	out.intent = box.intent
	if lab == null:
		out.failed = not out.resolved
		return out
	if String(lab.stage) != "FIM":
		# passou do tempo: se o chute já foi resolvido, a cena só termina; se não, a partida resolve sem ela
		if out.resolved: lab.skip()
		else: out.failed = true
	last_result = String(lab.result)
	out.result = last_result
	_fade_out(lab, tree)
	return out
