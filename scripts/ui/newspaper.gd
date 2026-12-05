class_name Newspaper
extends RefCounted
## Jornal "Rumo ao Estrelato": capa em papel, linhas da lista e animação de virar a página.

const PAPER := Color("#f1ece3")
const INK := Color("#17110f")

static func _paper_box(radius: int = 6) -> StyleBoxFlat:
	var st := UI.sb(PAPER, Color("#c9bfae"), 2, radius, 18)
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 14
	st.shadow_offset = Vector2(4, 8)
	return st

## Capa do jornal com a manchete (notícia mais recente).
static func front(item: Dictionary, s: Dictionary) -> PanelContainer:
	var vis := NewsSys.visual(item)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _paper_box())
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(8)
	p.add_child(v)
	var mast := UI.hbox(8)
	var j := UI.disp("JORNAL", 64, INK)
	j.remove_theme_color_override("font_shadow_color")
	j.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mast.add_child(j)
	var sub := PanelContainer.new()
	sub.add_theme_stylebox_override("panel", UI.sb(Color("#c4182c"), Color.TRANSPARENT, 0, 4, 8))
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(UI.disp("RUMO AO ESTRELATO", 26, Color.WHITE))
	mast.add_child(sub)
	v.add_child(mast)
	var rule := ColorRect.new()
	rule.color = INK
	rule.custom_minimum_size = Vector2(0, 3)
	v.add_child(rule)
	var meta := UI.label("Temporada %d · %s · Edição de hoje" % [int(item.get("seas", s.seas)), CalendarSys.short_date(s, int(item.get("d", s.day))) if int(item.get("seas", s.seas)) == int(s.seas) else "arquivo"], 16, Color("#5a4c45"), true)
	v.add_child(meta)
	var img := UI.tex(Assets.tex(vis.thumb), Vector2(0, 360), false)
	img.clip_contents = true
	v.add_child(img)
	var head := UI.label(String(item.t).to_upper(), 40, INK, false)
	head.add_theme_font_override("font", UI.display())
	head.add_theme_constant_override("line_spacing", -10)
	v.add_child(head)
	var tag := UI.tex(Assets.tex(vis.tag), Vector2(190, 88))
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(tag)
	UI.when_ready(tag, func():
		tag.pivot_offset = tag.size / 2
		tag.rotation = deg_to_rad(-6)
		FX.punch(tag, 1.3))
	return p

## Linha da lista: ícone de papel, manchete e etiqueta.
static func row(item: Dictionary, s: Dictionary) -> PanelContainer:
	var vis := NewsSys.visual(item)
	var unread: bool = item.get("new", false)
	var p := PanelContainer.new()
	var st := _paper_box(8)
	if unread: st.border_color = Color("#c4182c"); st.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UI.hbox(14)
	var ic := UI.tex(Assets.tex(vis.paper), Vector2(74, 96))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var v := UI.vbox(2)
	var t := UI.label(item.t, UI.FS - 3, INK, true)
	v.add_child(t)
	var when := "Temporada %d · %s" % [int(item.seas), CalendarSys.short_date(s, int(item.d)) if int(item.seas) == int(s.seas) else "dia %d" % int(item.d)]
	v.add_child(UI.label(when + ("  ·  NOVA" if unread else ""), 16, Color("#c4182c") if unread else Color("#6a5a52"), true))
	h.add_child(v)
	p.add_child(h)
	return p

## Animação de virar a página (6 quadros da folha de arte) antes de mostrar o jornal.
static func flip_in(host: Control, target: Control) -> void:
	target.modulate.a = 0.0
	var fr := TextureRect.new()
	fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fr.size = Vector2(320, 360)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(fr)
	fr.position = Vector2(host.size.x / 2 - 160, host.size.y * 0.3)
	var tw := host.create_tween()
	AudioManager.sfx("page")
	for i in 6:
		var k := i
		tw.tween_callback(func(): fr.texture = Assets.tex("res://assets/news2/flip_%d.webp" % k))
		tw.tween_interval(0.07)
	tw.tween_property(fr, "modulate:a", 0.0, 0.12)
	tw.tween_callback(fr.queue_free)
	tw.tween_callback(func():
		if is_instance_valid(target):
			target.pivot_offset = Vector2(target.size.x / 2, 0)
			target.scale = Vector2(0.2, 1)
			var t2 := target.create_tween().set_parallel(true)
			t2.tween_property(target, "modulate:a", 1.0, 0.15)
			t2.tween_property(target, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			AudioManager.sfx("notify"))
	FX._failsafe(target, 1.6)
