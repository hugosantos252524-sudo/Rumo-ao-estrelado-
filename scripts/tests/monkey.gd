extends Node
## "Robô" de exploração: joga pela interface tocando em botões aleatórios de cada tela
## (incluindo modais), por muitos dias, e confere invariantes a cada passo. Erros de script
## aparecem na saída com o passo/tela/botão logo antes (procure por "SCRIPT ERROR").
##   godot --headless --path . res://scenes/tests/monkey.tscn -- [passos] [semente]

const BLOCK := ["ENTRAR NA COMUNIDADE", "SALVAR E VOLTAR AO MENU", "ENCERRAR A CARREIRA", "ENCERRAR CARREIRA", "COMEÇAR UMA NOVA CARREIRA",
	"SAIR", "APAGAR", "Apagar", "VOLTAR AO MENU"]
var main: Node
var rng := RandomNumberGenerator.new()
var problems: Array = []
var screens_seen := {}
var buttons_hit := 0
var steps := 1500
var _seen := {}   # nós do overlay -> passo em que apareceram
## Ações seguidas sem o dia andar. Depois de 80, o robô age como gente que quer seguir a carreira
## (volta ao INÍCIO com frequência); passar de 160 aí sim é bloqueio de verdade.
var stall := 0

func prob(t: String) -> void:
	if problems.size() < 60: problems.append(t)
	print("  PROBLEMA: ", t)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: steps = int(args[0])
	rng.seed = int(args[1]) if args.size() > 1 else 7
	Engine.time_scale = 3.0
	await get_tree().process_frame
	SaveManager.settings.hugo_tips = rng.randf() < 0.5
	SaveManager.delete_slot(1)
	GameManager.new_career({"hero": ["M01", "M02", "M03", "M04", "M05"][rng.randi() % 5], "slot": 1, "seed": rng.randi() % 1000})
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var t0 := Time.get_ticks_msec()
	var last_day := int(GameManager.s.day)
	for i in steps:
		await _step(i)
		_check(i)
		if GameManager.has_career():
			if int(GameManager.s.day) == last_day: stall += 1
			else:
				stall = 0
				last_day = int(GameManager.s.day)
			if stall > 160:
				prob("passo %d: dia %d não avança há 160 ações (tela %s)" % [i, last_day, main.current_name])
				stall = 0
				_force_progress()
		if GameManager.s.get("retired", false):
			print("  (aposentou no passo %d)" % i)
			break
	var s: Dictionary = GameManager.s
	print("\nROBÔ: %d passos, %d toques, %.0fs, dia %d, temporada %d, telas: %s" % [steps, buttons_hit, (Time.get_ticks_msec() - t0) / 1000.0, int(s.get("day", 0)), int(s.get("seas", 0)), str(screens_seen.keys())])
	print("ROBÔ: %d problema(s)" % problems.size())
	SaveManager.delete_slot(1)
	get_tree().quit(1 if problems.size() > 0 else 0)

func _visible_buttons(root: Node) -> Array:
	var vr := get_viewport().get_visible_rect()
	var out := []
	for b in root.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled: continue
		if b.mouse_filter == Control.MOUSE_FILTER_IGNORE: continue
		var r: Rect2 = b.get_global_rect()
		if r.size.x < 4 or r.size.y < 4: continue
		if r.position.x < -4 or r.end.x > vr.size.x + 4:
			prob("botão fora da tela na horizontal: '%s' em %s (%s)" % [_txt(b), main.current_name, str(r)])
		var t := _txt(b)
		var blocked := false
		for k in BLOCK:
			if t.begins_with(k): blocked = true
		if blocked: continue
		out.append(b)
	return out

func _txt(b: BaseButton) -> String:
	var t: String = String(b.get("text")) if b.get("text") != null else ""
	if t == "":
		for l in b.find_children("*", "Label", true, false):
			t += String(l.text) + " "
	return t.strip_edges().left(60)

func _step(i: int) -> void:
	var guard := 0
	while main.is_navigating and guard < 60:
		await get_tree().process_frame
		guard += 1
	UI._last_tap_ms = -100000
	screens_seen[main.current_name] = true
	if stall > 80 and not main.modal_open and main.current_name != "home" and main.current_name != "match" and rng.randf() < 0.3:
		main.go("home")
		await get_tree().create_timer(0.3).timeout
		return
	var pool: Array = []
	if main.modal_open and main._modal_layer and is_instance_valid(main._modal_layer):
		pool = _visible_buttons(main._modal_layer)
		if pool.is_empty():
			prob("passo %d: modal aberto sem botões (tela %s)" % [i, main.current_name])
			main.close_modal()
			return
	else:
		var ov: Array = main.overlay.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)
		if ov.size() > 0 and rng.randf() < 0.8:
			pool = ov
		else:
			pool = _visible_buttons(main.current) if main.current else []
			if main.nav.is_visible_in_tree() and rng.randf() < 0.18:
				pool = _visible_buttons(main.nav)
	if pool.is_empty():
		# telas que só rolam: tenta o próximo dia pelo INÍCIO
		main.go("home")
		await get_tree().create_timer(0.1).timeout
		return
	# preferência por avançar o jogo quando houver
	var b: BaseButton = pool[rng.randi() % pool.size()]
	for c in pool:
		var t := _txt(c)
		if (t.begins_with("AVANÇAR") or t.begins_with("CONTINUAR") or t.begins_with("INICIAR PARTIDA") or t.begins_with("IR PARA A PARTIDA")) and rng.randf() < 0.45:
			b = c
			break
	if i % 50 == 0: print("passo %d · dia %d · %s · '%s'" % [i, int(GameManager.s.get("day", 0)), main.current_name, _txt(b)])
	print_verbose("passo %d %s '%s'" % [i, main.current_name, _txt(b)])
	b.pressed.emit()
	buttons_hit += 1
	await get_tree().create_timer(rng.randf_range(0.05, 0.4)).timeout

func _check(i: int) -> void:
	if main.current == null or not is_instance_valid(main.current):
		prob("passo %d: nenhuma tela ativa" % i)
		main.go("home")
		return
	if main.host.get_child_count() > 2:
		prob("passo %d: %d telas empilhadas (%s)" % [i, main.host.get_child_count(), main.current_name])
	# vazamento = algo que FICA no overlay. Efeitos passageiros (ondas, clarões, valores que sobem)
	# entram e saem a cada lance; o que conta é um nó continuar lá por muitos passos seguidos.
	var alive := {}
	for c in main.overlay.get_children():
		if c is CPUParticles2D or c.is_queued_for_deletion() or c == main._modal_layer: continue
		var id: int = c.get_instance_id()
		alive[id] = true
		if not _seen.has(id): _seen[id] = i
		elif i - int(_seen[id]) == 80:
			prob("passo %d: '%s' (%s, %d filhos) está no overlay há 80 passos (vazamento?)" % [i, c.name, c.get_class(), c.get_child_count()])
	for id in _seen.keys():
		if not alive.has(id): _seen.erase(id)
	if not GameManager.has_career(): return
	var s: Dictionary = GameManager.s
	for k in ["en", "mor", "conf"]:
		var v := float(s.get(k, 50))
		if is_nan(v) or v < -0.01 or v > 100.01: prob("passo %d: %s fora de 0..100 (%s)" % [i, k, str(v)])
	if is_nan(float(s.money)) or is_inf(float(s.money)): prob("passo %d: dinheiro inválido" % i)
	if int(s.day) >= s.cal.size() + 1: prob("passo %d: dia %d além do calendário %d" % [i, s.day, s.cal.size()])
	for a in s.a:
		var av := float(s.a[a])
		if av < 1 or av > 99.01: prob("passo %d: atributo %s = %s" % [i, a, str(av)])
	if main.current_name != "match" and GameManager.match_session != null and not main.current_name in ["match"]:
		# partida aberta fora da tela da partida
		prob("passo %d: partida em andamento com a tela %s aberta" % [i, main.current_name])

## Se o robô ficar preso num dia, resolve pelo jeito oficial (rotina automática) e segue.
func _force_progress() -> void:
	if main.modal_open: main.close_modal()
	if GameManager.match_session:
		GameManager.match_session.simulate_rest()
		GameManager.finish_match()
	GameManager.auto_day()
	main.go("home")
