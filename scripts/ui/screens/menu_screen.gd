extends Screen

## Menu inicial (referência "Rumo ao Estrelato Mobile"): arte principal com elenco e logo,
## faixa do corredor com brilho, botões grandes com ícones, atalhos e rodapé do estúdio.

func _init() -> void:
	cascade_in = false   # tem entrada própria (logo / intro da partida)

var mode := ""   # "" | "new" | "load"
var _intro_done := false
var _art: Control
var _entering := false   # entrando na carreira: o menu não aceita mais nenhum toque
var _short_icons: Array = []
var _hint: Control

## Holofote de estádio: cone de luz que balança devagar a partir de um canto.
class Spotlight extends Control:
	var right := false
	var ang := 0.0
	func _ready() -> void:
		var tw := create_tween().set_loops()
		var a0 := -0.25 if right else 0.25
		tw.tween_method(func(v: float):
			ang = v
			queue_redraw(), a0, -a0 * 0.6, 3.2 + (0.7 if right else 0.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(func(v: float):
			ang = v
			queue_redraw(), -a0 * 0.6, a0, 3.2 + (0.7 if right else 0.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	func _draw() -> void:
		var o := Vector2(size.x * (0.93 if right else 0.07), -10)
		var dir := Vector2(-0.55 if right else 0.55, 1).normalized().rotated(ang)
		var L := size.y * 1.25
		var perp := Vector2(-dir.y, dir.x)
		var tip := o + dir * L
		var pts := PackedVector2Array([o, tip + perp * L * 0.22, tip - perp * L * 0.22])
		var cols := PackedColorArray([Color(1, 0.95, 0.85, 0.22), Color(1, 0.9, 0.8, 0.0), Color(1, 0.9, 0.8, 0.0)])
		draw_polygon(pts, cols)

func build() -> void:
	box.add_theme_constant_override("separation", 14)
	# arte principal num "quadro" que recorta: zoom lento (Ken Burns) + holofotes + brilho periódico
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(0, 392)
	frame.clip_contents = true
	box.add_child(frame)
	var art := UI.tex(Assets.tex("res://assets/menu/key_art.webp"), Vector2.ZERO, true)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_child(art)
	for side in [0, 1]:
		var sp := Spotlight.new()
		sp.right = side == 1
		sp.set_anchors_preset(Control.PRESET_FULL_RECT)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(sp)
	UI.when_ready(frame, func():
		art.pivot_offset = frame.size / 2
		var kb := art.create_tween().set_loops()
		kb.tween_property(art, "scale", Vector2(1.07, 1.07), 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		kb.tween_property(art, "scale", Vector2.ONE, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_shine(frame, -1))
	_art = art
	if not _intro_done:
		frame.modulate.a = 0
		frame.create_tween().tween_property(frame, "modulate:a", 1.0, 0.5)
	var strip := UI.tex(Assets.tex("res://assets/menu/faixa_corrida.webp"), Vector2(0, 104), true)
	strip.clip_contents = true
	box.add_child(strip)
	UI.when_ready(strip, func(): _run_glow(strip))
	match mode:
		"new": _slots(true)
		"load": _slots(false)
		_: _main_buttons()
	_shortcuts()
	_footer()
	_intro_done = true

# ---------- botões principais ----------
func _menu_btn(text: String, left: String, right: String, cb: Callable, primary: bool = false, sub: String = "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 104 if sub == "" else 120)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := UI.sb(Color("#c4182c") if primary else Color("#160a0d"), Color("#ff7080") if primary else Color("#d0283c"), 3, 26, 0)
	UI.glow(st, UI.RED, 16 if primary else 9, 0.45 if primary else 0.3)
	b.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate()
	hv.bg_color = st.bg_color.lightened(0.08)
	b.add_theme_stylebox_override("hover", hv)
	var pr: StyleBoxFlat = st.duplicate()
	pr.bg_color = st.bg_color.darkened(0.3)
	b.add_theme_stylebox_override("pressed", pr)
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 34
	h.offset_right = -30
	h.add_theme_constant_override("separation", 22)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var li := UI.tex(Assets.tex("res://assets/menu/b_%s.png" % left), Vector2(58, 58))
	li.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(li)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", -8)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.disp(text, 50, Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(l)
	if sub != "":
		var sl := UI.label(sub, 18, Color(1, 0.9, 0.92, 0.85))
		sl.autowrap_mode = TextServer.AUTOWRAP_OFF
		sl.clip_text = true
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(sl)
	h.add_child(tv)
	var ri := UI.tex(Assets.tex("res://assets/menu/b_%s.png" % right), Vector2(66, 66))
	ri.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not primary: ri.modulate = Color(1, 1, 1, 0.55)
	h.add_child(ri)
	b.add_child(h)
	UI.press_fx(b)
	b.pressed.connect(func():
		if _entering or main.is_navigating or not UI.tap_ok(): return
		AudioManager.sfx("click")
		cb.call())
	if primary:
		b.clip_contents = true
		UI.when_ready(b, func(): _shine_btn(b))
		UI.when_ready(li, func():
			li.pivot_offset = li.size / 2
			var pt := li.create_tween().set_loops()
			pt.tween_property(li, "scale", Vector2(1.15, 1.15), 0.5).set_trans(Tween.TRANS_SINE)
			pt.tween_property(li, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
			pt.tween_interval(1.2))
	return b

func _shine_btn(b: Control) -> void:
	var r := TextureRect.new()
	r.texture = _grad(Color.WHITE, 0.35)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(110, b.size.y * 1.6)
	r.rotation = deg_to_rad(20)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	var tw := r.create_tween().set_loops()
	tw.tween_interval(2.4)
	tw.tween_property(r, "position", Vector2(b.size.x + 40, -30), 0.8).from(Vector2(-180, -30)).set_trans(Tween.TRANS_SINE)

func _main_buttons() -> void:
	var last := _last_slot()
	var items := []
	if last > 0:
		var meta := SaveManager.slot_meta(last)
		items.append(_menu_btn("CONTINUAR CARREIRA", "play", "coroa", _load.bind(last), true, "%s · %s · %s" % [meta.n, meta.club, meta.date]))
	items.append(_menu_btn("NOVA CARREIRA", "estrela", "ficha", func(): mode = "new"; refresh(), last <= 0))
	if SaveManager.any_save():
		items.append(_menu_btn("CARREGAR CARREIRA", "livro", "ficha", func(): mode = "load"; refresh()))
	items.append(_menu_btn("CONFIGURAÇÕES", "engrenagem", "engrenagem", func(): main.go("settings")))
	items.append(_menu_btn("COMO JOGAR", "ajuda", "livro", func(): main.go("hugo")))
	var k := 0
	for b in items:
		box.add_child(b)
		if not _intro_done: FX.slide_in(b, 0.35 + 0.08 * k)
		if k == 0: Motion.glow_pulse(b, UI.RED)   # o caminho principal "respira"
		k += 1

func _last_slot() -> int:
	var last := int(SaveManager.settings.last_slot)
	if last > 0 and SaveManager.has_slot(last): return last
	for i in range(1, SaveManager.SLOTS + 1):
		if SaveManager.has_slot(i): return i
	return 0

## Faixa de atalhos do menu principal: identidade visual/informativa da tela de entrada.
## NÃO é uma porta para dentro da carreira: o toque pede a tela à navegação central (main.go),
## que recusa módulos da carreira enquanto o estado é MAIN_MENU. A cena não muda; o ícone
## só balança e o jogo indica o caminho oficial (CONTINUAR / CARREGAR / NOVA CARREIRA).
const SHORTCUTS := [["trofeu", "achievements", "Conquistas"], ["bola", "match", "Partida"], ["escudo", "club", "Clube"], ["grafico", "player", "Estatísticas"], ["estrela", "hof", "Hall da Fama"]]

func _shortcuts() -> void:
	_short_icons.clear()
	var row := UI.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "Atalhos"
	for i in SHORTCUTS.size():
		var it: Array = SHORTCUTS[i]
		var b := Button.new()
		b.name = "Atalho_" + String(it[1])
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 104)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sic := UI.tex(Assets.tex("res://assets/menu/ic_%s.webp" % it[0]), Vector2(0, 62))
		v.add_child(sic)
		_short_icons.append(sic)
		if not _intro_done:
			var dly := 1.1 + 0.09 * i
			UI.when_ready(sic, func():
				sic.pivot_offset = sic.size / 2
				var bt := sic.create_tween()
				bt.tween_interval(dly)
				bt.tween_property(sic, "scale", Vector2(1.3, 1.3), 0.15)
				bt.tween_property(sic, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))
		var l := UI.label(it[2], 15, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		UI.press_fx(b)
		b.pressed.connect(_on_shortcut.bind(i))
		row.add_child(b)
		if i < SHORTCUTS.size() - 1:
			var sep := ColorRect.new()
			sep.color = Color(UI.RED, 0.7)
			sep.custom_minimum_size = Vector2(2, 60)
			sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sep)
	box.add_child(row)

## Toque num atalho do menu. Passa pela navegação central como qualquer outro pedido; no menu
## principal não existe carreira ativa, então o pedido é recusado e a cena continua a mesma.
func _on_shortcut(i: int) -> void:
	if _entering or not UI.tap_ok(): return
	var target: String = SHORTCUTS[i][1]
	if main.go(target): return
	AudioManager.sfx("click")
	var sic: Control = _short_icons[i] if i < _short_icons.size() else null
	if sic and is_instance_valid(sic):
		# balanço por rotação (não mexe na posição que o container controla)
		sic.pivot_offset = sic.size / 2
		var tw := sic.create_tween()
		for a in [-9.0, 7.0, -4.0, 0.0]:
			tw.tween_property(sic, "rotation_degrees", a, 0.07)
	_show_hint(i)

## Balão de dica logo acima do atalho tocado (onde está o dedo; sempre visível, não mexe no layout
## e não fica para trás quando a tela muda, porque pertence ao próprio menu).
func _show_hint(i: int) -> void:
	if _hint and is_instance_valid(_hint): _hint.queue_free()
	var btn: Control = _short_icons[i].get_parent().get_parent() if i < _short_icons.size() else null
	if btn == null: return
	var how := "toque em CONTINUAR CARREIRA" if _last_slot() > 0 else "comece uma NOVA CARREIRA"
	var p := PanelContainer.new()
	p.name = "DicaAtalhos"
	p.add_theme_stylebox_override("panel", UI.glow(UI.sb(Color("#1a0c10", 0.97), UI.GOLD, 2, 16, 14), UI.GOLD, 8, 0.35))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label("%s abre dentro da carreira:\n%s" % [String(SHORTCUTS[i][2]), how], 19, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	add_child(p)
	_hint = p
	p.reset_size()
	var r := btn.get_global_rect()
	var gx := clampf(r.get_center().x - p.size.x / 2, 16.0, get_viewport_rect().size.x - p.size.x - 16.0)
	var gy := maxf(16.0, r.position.y - p.size.y - 6.0)
	p.global_position = Vector2(gx, gy)
	p.pivot_offset = Vector2(clampf(r.get_center().x - gx, 0, p.size.x), p.size.y)
	p.modulate.a = 0.0
	p.scale = Vector2(0.85, 0.85)
	var tw := p.create_tween()
	tw.set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.16)
	tw.tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(2.2)
	tw.chain().tween_property(p, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(p.queue_free)

func _footer() -> void:
	# Central Oficial (fora da carreira: novidades e comunidade)
	var su := Studio.unread()
	var cb := UI.button("CENTRAL OFICIAL" + (" · %d NOVA%s" % [su, "S" if su > 1 else ""] if su > 0 else ""), func():
		if _entering or main.is_navigating: return
		main.set_meta("studio_open", "")
		main.go("studio"), "gold" if su > 0 else "ghost", 80)
	cb.name = "CentralOficial"
	box.add_child(cb)
	if su > 0: UI.when_ready(cb, func(): FX.breathe(cb, 0.02, 1.2))
	var line := ColorRect.new()
	line.color = Color(UI.RED, 0.6)
	line.custom_minimum_size = Vector2(0, 2)
	box.add_child(line)
	var f := UI.hbox(10)
	var t := UI.disp("HUGO GAME STUDIO  //", 34, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(t)
	var ver := PanelContainer.new()
	ver.add_theme_stylebox_override("panel", UI.glow(UI.sb(Color("#160a0d"), UI.RED, 2, 14, 12), UI.RED, 6))
	ver.add_child(UI.disp("v" + String(ProjectSettings.get_setting("application/config/version", "11")), 30, Color.WHITE))
	f.add_child(ver)
	box.add_child(f)

# ---------- espaços de save ----------
func _slots(new_game: bool) -> void:
	box.add_child(UI.strip("ESCOLHA O ESPAÇO" if new_game else "CARREGAR CARREIRA"))
	for i in range(1, SaveManager.SLOTS + 1):
		var meta := SaveManager.slot_meta(i)
		var n := i
		if meta.is_empty():
			if new_game:
				box.add_child(UI.option("ESPAÇO %d · vazio" % i, "Começar aqui", func(): _start(n)))
			continue
		var d := "%s · OVR %d · %s · Temporada %d\n%s" % [meta.n, meta.ovr, meta.club, meta.seas, meta.date]
		# v24.6: posição e quando foi o último salvamento
		var extra := []
		if String(meta.get("pos", "")) != "": extra.append(String(meta.pos))
		var sv := SaveManager.slot_saved_at(i)
		if sv != "": extra.append("salvo em " + sv)
		if not extra.is_empty(): d += "\n" + " · ".join(extra)
		var row := UI.hbox(10)
		row.add_child(UI.option("ESPAÇO %d" % i, d, _confirm_overwrite.bind(n) if new_game else _load.bind(n)))
		row.add_child(UI.tex(Assets.slot_face(meta), Vector2(90, 104)))
		box.add_child(row)
		if not new_game:
			box.add_child(UI.button("Apagar espaço %d" % i, func(): _confirm_delete(n), "ghost", 64))
	box.add_child(UI.button("VOLTAR", func(): mode = ""; refresh(), "ghost"))

func _start(slot: int) -> void:
	main.set_meta("new_slot", slot)
	if main.has_meta("creator_edit"): main.remove_meta("creator_edit")   # v26.5: nova carreira nunca abre no modo edição
	# v22.9: NOVA CARREIRA abre o editor do Player Creator 2.0 (o clássico fica nas Configurações)
	main.go("creation" if String(SaveManager.settings.get("creator", "editor")) == "classico" else "creator")

func _confirm_overwrite(slot: int) -> void:
	main.modal("Substituir carreira?", "O espaço %d tem a carreira de:\n%s\n\nEla será apagada quando a nova carreira começar. As outras carreiras não mudam." % [slot, SaveManager.slot_label(slot)], [
		{"t": "SUBSTITUIR", "cb": func(): _start(slot)}, {"t": "CANCELAR", "style": "ghost"}])

## v24.6: apagar pede duas confirmações e mostra de quem é a carreira (nome, clube e temporada).
## Só os arquivos deste espaço são apagados; as outras carreiras e as configurações não mudam.
func _confirm_delete(slot: int) -> void:
	main.modal("Apagar carreira?", "Espaço %d:\n%s\n\nA carreira, o save e a cópia de segurança deste espaço serão apagados para sempre. As outras carreiras não mudam." % [slot, SaveManager.slot_label(slot)], [
		{"t": "CANCELAR", "style": "ghost"}, {"t": "CONTINUAR", "cb": func(): _confirm_delete2(slot)}])

func _confirm_delete2(slot: int) -> void:
	main.modal("Tem certeza?", "Apagar para sempre a carreira de %s?\nIsso não pode ser desfeito." % String(SaveManager.slot_meta(slot).get("n", "")), [
		{"t": "CANCELAR", "style": "ghost"}, {"t": "SIM, APAGAR", "cb": _delete.bind(slot)}])

func _delete(slot: int) -> void:
	SaveManager.delete_slot(slot)
	refresh()

## CONTINUAR / CARREGAR: entrada oficial na carreira (carrega o save e pede main.enter_career()).
func _load(slot: int, target := "home") -> void:
	if _entering or main.is_navigating: return
	if not GameManager.load_slot(slot):
		main.toast("Não foi possível abrir o espaço %d." % slot)
		return
	_entering = true
	AudioManager.sfx("whoosh")
	if is_instance_valid(_art):
		# começa a sair (zoom + meio fade); o resto do fade é o crossfade com o INÍCIO, sem quadro vazio
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_art, "scale", Vector2(1.16, 1.16), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(self, "modulate", Color(1.25, 0.85, 0.85, 0.55), 0.22)
		await tw.finished
	if not is_inside_tree(): return
	if not main.enter_career(target):
		_entering = false
		modulate = Color.WHITE

# ---------- efeitos ----------
static func _grad(c: Color, a: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(c, 0))
	g.add_point(0.5, Color(c, a))
	g.set_color(g.get_point_count() - 1, Color(c, 0))   # v20.9: add_point reordena os pontos
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	return gt

## Brilho atravessando a arte (abertura).
func _shine(n: Control, loops: int) -> void:
	var r := TextureRect.new()
	r.texture = _grad(Color.WHITE, 0.45)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(160, n.size.y * 1.4)
	r.rotation = deg_to_rad(14)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_child(r)
	var tw := r.create_tween().set_loops() if loops < 0 else r.create_tween().set_loops(loops)
	tw.tween_interval(0.5 if loops > 0 else 4.0)
	tw.tween_property(r, "position", Vector2(n.size.x + 80, -60), 1.0).from(Vector2(-260, -60)).set_trans(Tween.TRANS_SINE)
	if loops > 0: tw.finished.connect(r.queue_free)

## Luz dourada correndo pela faixa dos corredores, em loop.
func _run_glow(strip: Control) -> void:
	var r := TextureRect.new()
	r.texture = _grad(Color(1, 0.85, 0.4), 0.35)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(150, strip.size.y)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(r)
	var tw := r.create_tween().set_loops()
	tw.tween_property(r, "position:x", strip.size.x, 2.6).from(-150.0)
	tw.tween_interval(0.8)
