class_name Stadium3D
extends RefCounted
## v22.7 (Fase 05): entrada em campo e cerimônia de campeão no estádio 3D, dentro da carreira.
## Só de assistir: não decide nada, não mexe no relógio nem no placar e não grava nada.
## Liga junto com "Lances em 3D" (Lance3D.enabled: desliga também com animações reduzidas).
## Se a cena não abrir (ou travar), play() devolve false e quem chama mostra a cena 2D de antes.
## A cena é carregada em segundo plano quando a partida abre e reaproveitada (entrada e cerimônia).

const SCENE := "res://scenes/labs/pixel3d_stadium_lab.tscn"
const MAX_MS := 15000

static var last_events: Array = []
static var max_ms := MAX_MS
static var fail_next := false     # testes: simula a cena sem carregar
static var built := 0             # quantas vezes a cena foi montada
static var shown := 0             # quantas cenas foram mostradas (testes)
static var _pool: Control = null

static func enabled() -> bool:
	return Lance3D.enabled()

static func preload_scene() -> void:
	if not enabled() or not ResourceLoader.exists(SCENE) or ResourceLoader.has_cached(SCENE): return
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
		_pool.name = "Estadio3D"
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
	lab.name = "Estadio3D"
	host.add_child(lab)
	_pool = lab
	return lab

static func _release(lab: Control) -> void:
	if not is_instance_valid(lab): return
	lab.visible = false
	lab.name = "Estadio3DGuardado"
	lab.process_mode = Node.PROCESS_MODE_DISABLED
	var sv: SubViewport = lab.get("sv")
	if sv: sv.render_target_update_mode = SubViewport.UPDATE_DISABLED

static func _fade_out(lab: Control, tree: SceneTree) -> void:
	var gen := int(lab.get_meta("gen", 0))
	await tree.process_frame
	if not is_instance_valid(lab) or int(lab.get_meta("gen", 0)) != gen: return
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := lab.create_tween()
	tw.tween_property(lab, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_release.bind(lab))
	lab.set_meta("fade_tw", tw)

## Mostra a entrada ("entrada" / "curta") ou a cerimônia ("cerimonia") e espera acabar (ou PULAR).
## true = a cena foi mostrada; false = não abriu (quem chama mostra a cena antiga).
static func play(host: Node, opts: Dictionary) -> bool:
	last_events = []
	if fail_next or host == null or not host.is_inside_tree() or not ResourceLoader.exists(SCENE):
		fail_next = false
		return false
	var tree := host.get_tree()
	CrashGuard.enter("lance3d")      # a mesma proteção dos lances 3D: se o app morrer aqui, o 3D desliga
	var lab := _acquire(host)
	if lab == null:
		CrashGuard.leave("lance3d")
		return false
	lab.play_match(opts)
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and lab.is_inside_tree() and String(lab.stage) != "FIM" and Time.get_ticks_msec() - t0 < max_ms:
		await tree.process_frame
	CrashGuard.leave("lance3d")
	if not is_instance_valid(lab): return false
	if String(lab.stage) != "FIM": lab.skip()
	last_events = (lab.events as Array).duplicate()
	shown += 1
	_fade_out(lab, tree)
	return true
