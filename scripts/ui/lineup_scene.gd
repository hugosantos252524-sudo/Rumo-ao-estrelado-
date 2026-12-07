class_name LineupScene
extends Control
## v21.2: apresentação das escalações antes do jogo (etapa LINEUP_PRESENTATION).
## Mostra um time por vez num campo tático: formação, titulares com número, posição, overall,
## capitão (braçadeira C), goleiro destacado e o herói em dourado; embaixo, o banco de reservas.
## Abas para alternar entre os dois clubes.
##   auto = true (antes do apito): revela o mandante, depois o visitante, e segue sozinho para o
##     jogo (se a pessoa tocar numa aba, espera o botão IR PARA O JOGO). PULAR encerra na hora.
##   auto = false (botão VER ESCALAÇÕES na tela do jogo): só consulta, fecha no botão.
## Com animações reduzidas os jogadores aparecem sem a revelação animada.

signal closed

const REVEAL_STEP := 0.11
const HOLD := 1.4

## d: {home: T, away: T, auto: bool}; T = {name, crest, cols, lineup, tag, mine}
static func run(host: Control, d: Dictionary) -> void:
	if not is_instance_valid(host): return
	if host.get_node_or_null("LineupScene") != null: return
	var sc := LineupScene.new()
	sc.name = "LineupScene"
	sc.data = d
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sc)
	await sc.closed
	if is_instance_valid(sc):
		if sc.get_parent(): sc.get_parent().remove_child(sc)
		sc.queue_free()

var data: Dictionary = {}
var side := "home"
var auto := false
var touched := false
var done := false
var board: Board
var head: VBoxContainer
var bench_box: VBoxContainer
var btn: Button
var tabs: Array = []

class Board extends Control:
	var team: Dictionary = {}
	var t0 := 0.0
	var instant := false
	var flared := {}
	func _process(_dt: float) -> void: queue_redraw()
	func reveal_time() -> float:
		return 0.15 + float((team.get("lineup", {}).get("xi", []) as Array).size()) * REVEAL_STEP + 0.3
	func _pt(xi: Dictionary, i: int, m: Rect2) -> Vector2:
		var slots: Array = Lineups.FORMS.get(String(team.lineup.f), Lineups.FORMS[Lineups.MY_FORM])
		var idx := clampi(int(xi.get("sl", i)), 0, slots.size())
		if idx == 0: return Vector2(m.get_center().x, m.end.y - m.size.y * 0.06)
		var sl: Array = slots[idx - 1]
		return Vector2(m.position.x + float(sl[1]) * m.size.x, m.end.y - m.size.y * (0.06 + float(sl[2]) * 0.86))
	func _draw() -> void:
		if size.x < 60.0 or size.y < 60.0: return   # ainda sem tamanho (primeiro quadro)
		var r := Rect2(Vector2.ZERO, size)
		var g0 := Color("#1d6b34")
		var g1 := Color("#1a6230")
		var n := 8
		for i in n:
			draw_rect(Rect2(0, size.y * i / n, size.x, size.y / n + 1), g0 if i % 2 == 0 else g1)
		var m := r.grow(-18)
		var ln := Color(1, 1, 1, 0.55)
		draw_rect(m, ln, false, 3.0)
		draw_line(Vector2(m.position.x, m.position.y), Vector2(m.end.x, m.position.y), ln, 3.0)
		draw_arc(Vector2(m.get_center().x, m.position.y), m.size.x * 0.14, 0, PI, 30, ln, 3.0)
		var bw := m.size.x * 0.56
		draw_rect(Rect2(m.get_center().x - bw / 2, m.end.y - m.size.y * 0.17, bw, m.size.y * 0.17), ln, false, 3.0)
		draw_rect(Rect2(m.get_center().x - bw * 0.22, m.end.y - m.size.y * 0.06, bw * 0.44, m.size.y * 0.06), ln, false, 3.0)
		if team.is_empty(): return
		var cols: Array = team.get("cols", [UI.RED, Color.BLACK])
		var body: Color = cols[0] if cols.size() > 0 else UI.RED
		var edge: Color = cols[1] if cols.size() > 1 else Color.WHITE
		var tnow := Time.get_ticks_msec() / 1000.0
		var xi: Array = team.lineup.xi
		var dup := Lineups.first_counts(xi)
		var f := UI.display()
		var fb := UI.body()
		var u := minf(size.x, size.y) * 0.052
		for i in xi.size():
			var p: Dictionary = xi[i]
			var k := 1.0 if instant else clampf((tnow - t0 - 0.15 - float(i) * REVEAL_STEP) / 0.25, 0.0, 1.0)
			if k <= 0.0: continue
			var e := 1.0 + 2.70158 * pow(k - 1.0, 3) + 1.70158 * pow(k - 1.0, 2)   # sai de trás e passa um pouco
			var c := _pt(p, i, m)
			var rr := u * e
			var hero: bool = p.get("hero", false)
			var gk := String(p.get("slot_pos", p.pos)) == "Goleiro"
			var gk_col := Color("#f5c542") if PitchView._cdist(body, Color("#f5c542")) >= 0.3 else Color("#2ecc71")   # goleiro nunca da cor do time
			var shirt := gk_col if gk else body
			var rim := edge if edge.v > 0.25 else Color.WHITE
			if hero:
				var pul := 0.5 + 0.5 * sin(tnow * 4.0)
				draw_circle(c, rr * (1.45 + 0.08 * pul), Color(1, 0.84, 0.3, 0.25 + 0.15 * pul))
				rim = UI.GOLD
			draw_circle(c + Vector2(2, 3), rr, Color(0, 0, 0, 0.35))
			draw_circle(c, rr, shirt)
			draw_arc(c, rr, 0, TAU, 32, rim, 3.0 if hero else 2.0)
			if rr < 8.0: continue   # no começo da revelação o círculo ainda é pequeno demais para texto
			var num := str(int(p.get("num", 0)))
			var fs := int(rr * 0.95)
			var nw := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var ncol := Color.BLACK if shirt.get_luminance() > 0.6 else Color.WHITE
			draw_string(f, c + Vector2(-nw / 2.0, fs * 0.36), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ncol)
			# overall no canto
			var ov := str(int(p.get("ovr", 0)))
			draw_circle(c + Vector2(rr * 0.85, -rr * 0.8), rr * 0.42, Color(0.05, 0.05, 0.07, 0.92))
			var ow := fb.get_string_size(ov, HORIZONTAL_ALIGNMENT_LEFT, -1, int(rr * 0.5)).x
			draw_string(fb, c + Vector2(rr * 0.85 - ow / 2.0, -rr * 0.8 + rr * 0.18), ov, HORIZONTAL_ALIGNMENT_LEFT, -1, int(rr * 0.5), UI.GOLD)
			# braçadeira de capitão
			if p.get("cap", false):
				var cc := c + Vector2(-rr * 0.88, -rr * 0.8)
				draw_circle(cc, rr * 0.42, UI.GOLD)
				var cw := f.get_string_size("C", HORIZONTAL_ALIGNMENT_LEFT, -1, int(rr * 0.55)).x
				draw_string(f, cc + Vector2(-cw / 2.0, rr * 0.2), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, int(rr * 0.55), Color.BLACK)
			# placa do nome
			var nm := Lineups.short(p, dup)
			var nfs := int(maxf(14.0, rr * 0.62))
			var w := fb.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
			var pp := c + Vector2(-w / 2.0, rr + nfs + 4)
			draw_rect(Rect2(pp - Vector2(6, nfs), Vector2(w + 12, nfs + 8)), Color(0.25, 0.18, 0.02, 0.88) if hero else Color(0, 0, 0, 0.62))
			draw_string(fb, pp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, UI.GOLD if hero else Color.WHITE)
			if hero and k >= 1.0 and not flared.has(i) and not instant:
				flared[i] = true
				Motion.flare(self, c, UI.GOLD, int(rr * 6), 0.45)
				Motion.ring(self, c, UI.GOLD, int(rr * 5), 0.45)

func _ready() -> void:
	auto = bool(data.get("auto", false))
	var vp := get_viewport_rect().size
	if is_equal_approx(anchor_left, anchor_right): size = vp  # ancorado em tela cheia, o pai já define o tamanho
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var st := UI.tex(Assets.bg("jogo"), vp, true)
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.modulate = Color(0.32, 0.26, 0.3, 0.9)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(st)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.position = Vector2(24, 24)
	col.size = Vector2(vp.x - 48, vp.y - 48)
	add_child(col)
	var title := UI.disp("ESCALAÇÕES", 54, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Color.BLACK)
	col.add_child(title)
	var th := UI.hbox(10)
	for sd in ["home", "away"]:
		var t: Dictionary = data.get(sd, {})
		var b := UI.chip("%s · %s" % [String(t.get("tag", "")), String(t.get("name", ""))], sd == side, _tab.bind(sd), UI.GOLD)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		th.add_child(b)
		tabs.append(b)
	col.add_child(th)
	head = UI.vbox(2)
	col.add_child(head)
	board = Board.new()
	board.custom_minimum_size = Vector2(0, vp.y * 0.47)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.instant = Motion.reduced()
	col.add_child(board)
	var bc := UI.card(Color("#3a1a20"), Color("#0e0709"))
	bench_box = UI.vbox(2)
	bc.add_child(bench_box)
	col.add_child(bc)
	btn = UI.button("PULAR" if auto else "FECHAR", _close, "gold" if not auto else "ghost", 80)
	col.add_child(btn)
	_show("home")
	if auto: _auto()

func _tab(sd: String) -> void:
	touched = true
	btn.text = "IR PARA O JOGO" if auto else "FECHAR"
	_show(sd)

func _show(sd: String) -> void:
	side = sd
	var t: Dictionary = data.get(sd, {})
	for i in tabs.size():
		var on := (i == 0) == (sd == "home")
		tabs[i].modulate = Color.WHITE if on else Color(1, 1, 1, 0.55)
		tabs[i].button_pressed = on
	UI.clear(head)
	var hr := UI.hbox(14)
	hr.add_child(UI.tex(t.get("crest"), Vector2(96, 96)))
	var hv := UI.vbox(0)
	hv.add_child(UI.disp(String(t.get("name", "")).to_upper(), 36, Color.WHITE))
	var l: Dictionary = t.get("lineup", {})
	hv.add_child(UI.label("%s  ·  FORMAÇÃO %s" % [String(t.get("tag", "")), String(l.get("f", ""))], 22, UI.GOLD, true))
	var cap := Lineups.captain(l)
	var gk := Lineups.keeper(l)
	hv.add_child(UI.label("Capitão: %s  ·  Goleiro: %s" % [String(cap.get("n", "-")), String(gk.get("n", "-"))], 18, UI.MUTED))
	hr.add_child(hv)
	head.add_child(hr)
	board.team = t
	board.t0 = Time.get_ticks_msec() / 1000.0
	board.flared = {}
	UI.clear(bench_box)
	bench_box.add_child(UI.label("BANCO DE RESERVAS", 20, UI.GOLD, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	for p in l.get("bench", []):
		var hero: bool = p.get("hero", false)
		var txt := "%2d  %s  ·  %s  %d" % [int(p.get("num", 0)), Lineups.short(p) if hero else String(p.n), Lineups.ABBR.get(String(p.pos), String(p.pos)), int(p.get("ovr", 0))]
		var lb := UI.label(txt, 17, UI.GOLD if hero else Color.WHITE)
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF   # na grade, quebra de linha deixava a linha com altura zero
		lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lb.custom_minimum_size = Vector2(300, 24)
		lb.clip_text = true
		grid.add_child(lb)
	bench_box.add_child(grid)
	if (l.get("bench", []) as Array).is_empty(): bench_box.add_child(UI.small("Sem reservas relacionados."))
	if not board.instant: AudioManager.sfx("whoosh")

func _auto() -> void:
	# mandante, depois visitante; segue sozinho se ninguém mexer
	if not await _hold(board.reveal_time() + HOLD): return
	if touched: return
	_show("away")
	if not await _hold(board.reveal_time() + HOLD): return
	if touched: return
	_close()

func _hold(t: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(t * 1000.0):
		if done or not is_inside_tree(): return false
		await get_tree().process_frame
	return not done

func _close() -> void:
	if done: return
	done = true
	closed.emit()
