extends Node
func _ready() -> void:
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 444})
	var s: Dictionary = GameManager.s
	EquipSys.ensure(s)
	var t := Time.get_ticks_usec()
	var st := EquipSys.stock(s)
	var t1 := Time.get_ticks_usec()
	var a := 0; var b := 0; var c := 0; var d := 0
	for it in st:
		var x0 := Time.get_ticks_usec()
		EquipSys.block_reason(s, it)
		var x1 := Time.get_ticks_usec()
		EquipSys.preview_id(s, String(it.id))
		var x2 := Time.get_ticks_usec()
		EquipSys.stat_line(it)
		var x3 := Time.get_ticks_usec()
		var card := EquipUI.item_card(it, "x", func(): pass, "1", Color.WHITE)
		var x4 := Time.get_ticks_usec()
		card.free()
		a += x1 - x0; b += x2 - x1; c += x3 - x2; d += x4 - x3
	print("SHOP itens=%d stock=%.1fms block=%.1fms preview=%.1fms stat=%.1fms card=%.1fms" % [st.size(), (t1 - t) / 1000.0, a / 1000.0, b / 1000.0, c / 1000.0, d / 1000.0])
	var y0 := Time.get_ticks_usec()
	for i in 20: PlayerLogic.ovr(s)
	var y1 := Time.get_ticks_usec()
	for i in 20: EquipSys.bonus(s)
	var y2 := Time.get_ticks_usec()
	print("SHOP ovr=%.2fms/chamada bonus=%.2fms/chamada" % [(y1 - y0) / 20000.0, (y2 - y1) / 20000.0])
	get_tree().quit()
