class_name Defense3D
extends RefCounted
## v22.6 (Fase 04): a defesa em 3D (marcação, desarme, carrinho, interceptação, bloqueio, disputa
## física e goleiro) dentro da partida da carreira. Cópia do contrato do Play3D (Fase 03), com a
## própria cena e o próprio pool. Mesmo contrato do Lance3D (Fase 02): a cena abre antes do resultado, a intenção do jogador vai
## UMA vez para o MatchEngine e a cena mostra o que o motor decidiu. Se a cena falhar ou demorar
## antes da ação, quem chama resolve pelo caminho antigo (ms.choose).
## A cena é carregada em segundo plano quando a partida abre e reaproveitada entre as jogadas.
## Nada é gravado.

const SCENE := "res://scenes/labs/pixel3d_defense_lab.tscn"
const MAX_MS := 20000

static var last_result := ""
static var max_ms := MAX_MS
static var fail_next := false     # testes: simula a cena sem carregar
static var built := 0             # quantas vezes a cena foi montada (testes de reaproveitamento)
static var _pool: Control = null

static func preload_scene() -> void:
	if not Lance3D.enabled() or P3DPlayBridge.play_mode() == "nunca": return
	if not ResourceLoader.exists(SCENE) or ResourceLoader.has_cached(SCENE): return
	if ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(SCENE)

static func dispose() -> void:
	if is_instance_valid(_pool): _pool.queue_free()
	_pool = null

static func _packed() -> PackedScene:
	var st := ResourceLoader.load_threaded_get_status(SCENE)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return ResourceLoader.load_threaded_get(SCENE) as PackedScene
	return load(SCENE) as PackedScene

static func _acquire(host: Node) -> Control:
	if is_instance_valid(_pool) and not _pool.is_queued_for_deletion():
		var old_tw: Variant = _pool.get_meta("fade_tw") if _pool.has_meta("fade_tw") else null
		if old_tw is Tween and (old_tw as Tween).is_valid(): (old_tw as Tween).kill()
		_pool.remove_meta("fade_tw")
		if _pool.get_parent() != host:
			if _pool.get_parent(): _pool.get_parent().remove_child(_pool)
			host.add_child(_pool)
		_pool.set_meta("gen", int(_pool.get_meta("gen", 0)) + 1)
		_pool.name = "Defesa3D"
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
	lab.name = "Defesa3D"
	host.add_child(lab)
	_pool = lab
	return lab

static func _release(lab: Control) -> void:
	if not is_instance_valid(lab): return
	lab.visible = false
	lab.name = "Defesa3DGuardada"
	lab.process_mode = Node.PROCESS_MODE_DISABLED
	var sv: SubViewport = lab.get("sv")
	if sv: sv.render_target_update_mode = SubViewport.UPDATE_DISABLED

static func _fade_out(lab: Control, tree: SceneTree) -> void:
	var t1 := Time.get_ticks_msec()
	var gen := int(lab.get_meta("gen", 0))
	while is_instance_valid(lab) and Time.get_ticks_msec() - t1 < 200: await tree.process_frame
	if not is_instance_valid(lab) or int(lab.get_meta("gen", 0)) != gen: return
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := lab.create_tween()
	tw.tween_property(lab, "modulate:a", 0.0, 0.2)
	tw.tween_callback(_release.bind(lab))
	lab.set_meta("fade_tw", tw)

## A defesa interativa. `resolve` = Callable(intent) -> Dictionary (o MatchEngine.choose).
## Devolve {resolved, res, result, failed, intent, finish} (finish fica sempre false na defesa).
static func play_live(host: Node, opts: Dictionary, resolve: Callable) -> Dictionary:
	last_result = ""
	var box := {"done": false, "res": {}, "intent": {}}
	var out := {"resolved": false, "res": {}, "result": "", "failed": false, "intent": {}, "finish": false}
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
	CrashGuard.enter("lance3d")      # a mesma proteção do lance 3D: se o app morrer aqui, o 3D desliga
	var lab := _acquire(host)
	if lab == null:
		CrashGuard.leave("lance3d")
		out.failed = true
		return out
	var o2 := opts.duplicate()
	o2.resolve = once
	lab.play_match(o2)
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and lab.is_inside_tree() and String(lab.stage) != "FIM" and Time.get_ticks_msec() - t0 < max_ms:
		await tree.process_frame
	CrashGuard.leave("lance3d")
	var was_done := bool(box.done)
	box.done = true            # nunca resolve duas vezes
	out.resolved = was_done
	out.res = box.res
	out.intent = box.intent
	if not is_instance_valid(lab):
		out.failed = not out.resolved
		return out
	if String(lab.stage) != "FIM":
		if out.resolved: lab.call("_end")
		else: out.failed = true
	last_result = String(lab.result)
	out.result = last_result
	out.finish = bool(lab.finish_now)
	_fade_out(lab, tree)
	return out
