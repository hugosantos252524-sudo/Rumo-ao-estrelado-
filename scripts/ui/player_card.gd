class_name PlayerCard
extends Control
## Card colecionável do jogador (bronze, prata, ouro, elite). Toque para virar (frente: atributos;
## verso: números da carreira). Brilho holográfico passando em loop.

const W := 340.0
const H := 482.0
const TIERS := ["bronze", "prata", "ouro", "elite"]
const TIER_NAME := {"bronze": "BRONZE", "prata": "PRATA", "ouro": "OURO", "elite": "ELITE"}

var s: Dictionary
var front := true
var face: Control
var back: Control
var holo: TextureRect
var tier := "bronze"

static func tier_of(ovr: int) -> String:
	return "bronze" if ovr < 65 else ("prata" if ovr < 75 else ("ouro" if ovr < 85 else "elite"))

static func tier_index(ovr: int) -> int:
	return TIERS.find(tier_of(ovr))

func _init(state: Dictionary = {}) -> void:
	s = state

func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if s.is_empty(): s = GameManager.s
	tier = tier_of(PlayerLogic.base_ovr(s))
	var bg := TextureRect.new()
	bg.texture = Assets.tex("res://assets/cards/%s.png" % tier)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(W, H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	face = _front()
	back = _back()
	back.visible = false
	add_child(face)
	add_child(back)
	holo = TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 0.9, 1, 0.18))
	g.add_point(0.5, Color(1, 1, 1, 0.42))
	g.add_point(0.55, Color(0.8, 1, 1, 0.18))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))   # v20.9: add_point reordena os pontos
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	holo.texture = gt
	holo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	holo.stretch_mode = TextureRect.STRETCH_SCALE
	holo.size = Vector2(150, H * 1.6)
	holo.rotation = deg_to_rad(22)
	holo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holo)
	var tw := holo.create_tween().set_loops()
	tw.tween_interval(1.6)
	tw.tween_property(holo, "position", Vector2(W + 60, -120), 1.1).from(Vector2(-260, -120)).set_trans(Tween.TRANS_SINE)
	gui_input.connect(_on_input)
	# cards raros ganham o holográfico arco-íris por cima de tudo
	if tier in ["ouro", "elite"]: Motion.foil(self, 0.24 if tier == "elite" else 0.13, 14.0)

func _ink() -> Color:
	return Color.WHITE if tier == "elite" else Color("#2a1608")

func _lbl(t: String, sz: int, pos: Vector2, w: float, col: Color, display: bool = true, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", UI.display() if display else UI.bold())
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.position = pos
	l.size = Vector2(w, sz * 1.2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _front() -> Control:
	var c := Control.new()
	c.size = Vector2(W, H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := _ink()
	c.add_child(_lbl(str(PlayerLogic.base_ovr(s)), 78, Vector2(28, 30), 90, ink))
	c.add_child(_lbl(_pos_ab(), 30, Vector2(28, 108), 90, ink))
	var cr := UI.tex(Assets.crest(s.club), Vector2(56, 56))
	cr.position = Vector2(45, 150)
	cr.size = Vector2(56, 56)
	c.add_child(cr)
	var fl := UI.tex(Assets.crest(String(s.get("nat", "Brasil"))), Vector2(50, 50))
	fl.position = Vector2(48, 212)
	fl.size = Vector2(50, 50)
	c.add_child(fl)
	var ft := TextureRect.new()
	ft.texture = Assets.hero_portrait(s.hero)
	ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ft.position = Vector2(112, 34)
	ft.size = Vector2(208, 214)
	ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ft.material = _portrait_fade()
	c.add_child(ft)
	var nm := _lbl(String(s.nick).to_upper(), 46, Vector2(0, 248), W, ink)
	nm.add_theme_constant_override("outline_size", 6)
	nm.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.25) if tier != "elite" else Color(0, 0, 0, 0.5))
	c.add_child(nm)
	var keys: Array = Data.attr_keys()
	for i in keys.size():
		var col := i % 3
		var row := i / 3
		var x := 40.0 + col * 92
		var y := 312.0 + row * 37
		c.add_child(_lbl("%d %s" % [int(s.a[keys[i]]), Data.attr_short(keys[i])], 28, Vector2(x, y), 92, ink, true, HORIZONTAL_ALIGNMENT_LEFT))
	c.add_child(_lbl(TIER_NAME[tier], 15, Vector2(0, 438), W, Color(ink, 0.85), false))
	return c

## Retrato com as bordas esfumadas (sem "quadrado colado" no card).
static var _fade_mat: ShaderMaterial
static func _portrait_fade() -> ShaderMaterial:
	if _fade_mat: return _fade_mat
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float a = smoothstep(1.0, 0.72, UV.y) * smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x) * smoothstep(0.0, 0.06, UV.y);
	COLOR = vec4(c.rgb, c.a * a) * COLOR;
}"""
	_fade_mat = ShaderMaterial.new()
	_fade_mat.shader = sh
	return _fade_mat

func _pos_ab() -> String:
	return {"Atacante": "ATA", "Meia": "MEI", "Volante": "VOL", "Zagueiro": "ZAG"}.get(String(s.pos), "MEI")

func _back() -> Control:
	var c := Control.new()
	c.size = Vector2(W, H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := _ink()
	c.add_child(_lbl("CARREIRA", 44, Vector2(0, 34), W, ink))
	# painel único atrás dos números (mesmo vidro fosco da frente)
	var plate := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0.42) if tier == "elite" else Color(1, 1, 1, 0.34)
	st.border_color = Color("#f5c542", 0.65) if tier == "elite" else Color(1, 1, 1, 0.7)
	st.set_border_width_all(2)
	st.set_corner_radius_all(16)
	plate.add_theme_stylebox_override("panel", st)
	plate.position = Vector2(24, 92)
	plate.size = Vector2(W - 48, 338)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(plate)
	var rows := [["JOGOS", s.gm], ["GOLS", s.g], ["ASSISTÊNCIAS", s["as"]], ["MÉDIA", "%.2f" % PlayerLogic.avg_rating(s)],
		["TÍTULOS", s.titles.size()], ["PRÊMIOS", s.get("awards", []).size()], ["SELEÇÃO", s.nt.gm], ["SEGUIDORES", _fol(int(s.soc.fol))]]
	for i in rows.size():
		var y := 102.0 + i * 40
		c.add_child(_lbl(String(rows[i][0]), 26, Vector2(44, y), 170, ink, true, HORIZONTAL_ALIGNMENT_LEFT))
		c.add_child(_lbl(str(rows[i][1]), 30, Vector2(W - 44 - 110, y), 110, ink, true, HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(_lbl("%s · %d anos" % [s.club, s.age], 15, Vector2(0, 438), W, Color(ink, 0.85), false))
	return c

static func _fol(n: int) -> String:
	if n >= 1000000: return "%.1fM" % (n / 1000000.0)
	if n >= 1000: return "%.1fk" % (n / 1000.0)
	return str(n)

var _down := Vector2(-999, -999)

func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_down = ev.position
		else:
			_untilt()
			if ev.position.distance_to(_down) < 16 and UI.tap_ok():
				flip()
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) and _down.x > -999:
		_tilt(ev.position)

## Inclinar com o dedo (v16.2): o card gira um pouco e o reflexo holográfico segue o toque.
func _tilt(at: Vector2) -> void:
	if Motion.reduced(): return
	pivot_offset = Vector2(W / 2, H / 2)
	rotation_degrees = clampf((at.x - _down.x) / 28.0, -6.0, 6.0)
	var k := clampf(at.x / W, 0.0, 1.0)
	if is_instance_valid(holo): holo.position = Vector2(lerpf(-200.0, W - 20.0, k), -120)

func _untilt() -> void:
	if is_equal_approx(rotation, 0.0): return
	var tw := create_tween()
	tw.tween_property(self, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Vira o card (meia-volta no eixo vertical).
func flip() -> void:
	AudioManager.sfx("page")
	pivot_offset = Vector2(W / 2, H / 2)
	var tw := create_tween()
	tw.tween_property(self, "scale:x", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		front = not front
		face.visible = front
		back.visible = not front)
	tw.tween_property(self, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
