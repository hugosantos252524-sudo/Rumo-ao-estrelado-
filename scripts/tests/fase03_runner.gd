extends "res://scripts/tests/test_runner.gd"
## Roda só o bloco da Fase 03 (v22.4) do test_runner, para iterar rápido.
##   godot --headless --path . res://scenes/tests/fase03_runner.tscn
## A bateria completa continua sendo o test_runner.

func _ready() -> void:
	get_tree().create_timer(300).timeout.connect(func():
		_p("TEMPO ESGOTADO: teste travou")
		get_tree().quit(2))
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 20000: await get_tree().process_frame
	_p("== Fase 03 (v22.4)")
	await _v224_tests(main)
	_p("RESULTADO: %d OK, %d FALHAS (%.1fs)" % [passes, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(0 if fails == 0 else 1)
