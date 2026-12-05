class_name KitFigure
extends Control
## Boneco do jogador equipado (v19.2): o sprite de corpo do próprio herói, com chuteira, meias,
## munhequeiras e camisa RECOLORIDAS por shader com as cores do item equipado (ou do clube), e os
## acessórios desenhados por cima (faixa, braçadeira, fones, luvas, caneleira...). Tocar numa parte
## do corpo avisa qual espaço foi tocado (slot_tapped).

signal slot_tapped(slot: String)

const SHADER := """
shader_type canvas_item;
uniform vec4 boot1 : source_color = vec4(1.0);
uniform vec4 boot2 : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 sock1 : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform vec4 sock2 : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 shirt1 : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform vec4 shirt2 : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 wrist : source_color = vec4(1.0);
uniform float use_wrist = 0.0;
uniform float use_shirt = 0.0;

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
bool is_skin(vec3 c) { return c.r > 0.42 && c.g > c.r * 0.42 && c.g < c.r * 0.86 && c.b < c.g * 0.92; }
bool is_red(vec3 c) { return c.r > 0.22 && c.r > c.g * 1.8 && c.r > c.b * 1.6; }

// base = cor principal (partes escuras do uniforme), acc = detalhes (partes vermelhas)
vec3 kit(vec3 c, vec3 base, vec3 acc) {
	float mx = max(c.r, max(c.g, c.b));
	if (is_skin(c)) return c;
	float l = luma(c);
	if (is_red(c)) return acc * clamp(mx / 0.6, 0.45, 1.2);
	if (l > 0.55) return c;   // logotipos e listras brancas ficam
	return base * (0.5 + 0.5 * clamp((mx - 0.04) / 0.08, 0.0, 1.0));
}
// chuteira: parte clara = cor principal, vermelho = detalhe, escuro = detalhe escurecido
vec3 boot(vec3 c, vec3 main, vec3 acc) {
	float mx = max(c.r, max(c.g, c.b));
	if (is_skin(c)) return c;
	float l = luma(c);
	if (is_red(c)) return acc * clamp(mx / 0.6, 0.45, 1.2);
	if (l > 0.45) return main * clamp(l / 0.8, 0.6, 1.15);
	return acc * (0.45 + 0.4 * clamp((mx - 0.04) / 0.15, 0.0, 1.0));
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = t.rgb;
	// contorno: pixel escuro colado na transparência (a borda preta do sprite fica preta).
	// v19.6: lido aqui dentro; passar TEXTURE como argumento de função dava erro no Godot 4.3.
	bool keep = t.a < 0.05;
	if (!keep && max(c.r, max(c.g, c.b)) <= 0.1) {
		for (int i = -2; i <= 2; i += 2) {
			for (int j = -2; j <= 2; j += 2) {
				if (texture(TEXTURE, UV + vec2(float(i), float(j)) * TEXTURE_PIXEL_SIZE).a < 0.5) keep = true;
			}
		}
	}
	float y = keep ? -1.0 : UV.y;
	float x = UV.x;
	if (y > 0.885) c = boot(c, boot1.rgb, boot2.rgb);
	else if (y > 0.725) c = kit(c, sock1.rgb, sock2.rgb);
	else if (y > 0.482 && y < 0.538 && (x < 0.25 || x > 0.75)) {
		if (use_wrist > 0.5 && luma(c) > 0.5 && !is_skin(c)) c = wrist.rgb * clamp(luma(c) / 0.85, 0.6, 1.1);
	}
	else if (use_shirt > 0.5 && y > 0.225 && y < 0.67) c = kit(c, shirt1.rgb, shirt2.rgb);
	COLOR = vec4(c, t.a);   // (o COLOR de entrada já vem multiplicado pela textura)
}
"""

static var _shader: Shader

var s: Dictionary
var body: TextureRect
var overlay: Control
var _eq: Dictionary = {}   # slot -> item do catálogo (com a instância em "_x")

func _init(save: Dictionary, sz: Vector2 = Vector2(250, 548)) -> void:
	s = save
	custom_minimum_size = sz
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	body = TextureRect.new()
	body.texture = Assets.hero_body(String(s.get("hero", "M01")))
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_SCALE
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	body.material = m
	add_child(body)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_gear)
	add_child(overlay)
	update_gear()

func _pal(it: Dictionary, i: int, fb: Color) -> Color:
	var p: Array = it.get("pal", [])
	return Color(String(p[i])) if p.size() > i else fb

## Relê o que está equipado e atualiza cores e acessórios.
func update_gear() -> void:
	_eq.clear()
	if s.has("inv"):
		for sl in EquipSys.SLOTS:
			var x := EquipSys.inst(s, EquipSys.equipped_uid(s, sl))
			if not x.is_empty():
				var it: Dictionary = EquipSys.item(String(x.id)).duplicate()
				it["_x"] = x
				_eq[sl] = it
	var tc: Array = Data.team_colors(String(s.get("club", ""))) if s.has("club") else [Color("#c41e3a"), Color("#111111")]
	var c1: Color = tc[0] if tc.size() > 0 else Color("#c41e3a")
	var c2: Color = tc[1] if tc.size() > 1 else Color("#111111")
		# sem item visual: o uniforme do próprio sprite; meias seguem o clube
	var sh1 := c2 if c2.get_luminance() < c1.get_luminance() else c1
	var sh2 := c1 if sh1 == c2 else c2
	var m: ShaderMaterial = body.material
	m.set_shader_parameter("use_shirt", 1.0 if _eq.has("visual") else 0.0)
	if _eq.has("visual"):
		sh1 = _pal(_eq.visual, 0, c1)
		sh2 = _pal(_eq.visual, 1, c2)
	m.set_shader_parameter("shirt1", sh1)
	m.set_shader_parameter("shirt2", sh2)
	var sk: Dictionary = _eq.get("socks", {})
	m.set_shader_parameter("sock1", _pal(sk, 0, sh1) if not sk.is_empty() else sh1)
	m.set_shader_parameter("sock2", _pal(sk, 1, sh2) if not sk.is_empty() else sh2)
	var bt: Dictionary = _eq.get("boots", {})
	m.set_shader_parameter("boot1", _pal(bt, 0, Color.WHITE) if not bt.is_empty() else Color("#e8e8e8"))
	m.set_shader_parameter("boot2", _pal(bt, 1, Color("#c41e3a")) if not bt.is_empty() else Color("#555555"))
	var wr := Color.WHITE
	var use_wr := 0.0
	for sl in ["acc1", "acc2"]:
		if _eq.has(sl) and String(_eq[sl].get("art", "")) == "wrist":
			wr = _pal(_eq[sl], 0, Color.WHITE)
			use_wr = 1.0
	m.set_shader_parameter("wrist", wr)
	m.set_shader_parameter("use_wrist", use_wr)
	if overlay: overlay.queue_redraw()

func has_part(art: String) -> Dictionary:
	for sl in ["acc1", "acc2"]:
		if _eq.has(sl) and String(_eq[sl].get("art", "")) == art: return _eq[sl]
	return {}

func _P(fx: float, fy: float) -> Vector2:
	return Vector2(fx * size.x, fy * size.y)

func _R(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(_P(x0, y0), _P(x1, y1) - _P(x0, y0))

func _box(r: Rect2, fill: Color, edge: Color = Color(0.03, 0.02, 0.03), w: float = 2.5) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.border_color = edge
	st.set_border_width_all(int(w))
	st.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.35))
	st.anti_aliasing = true
	overlay.draw_style_box(st, r)

func _draw_gear() -> void:
	var ink := Color(0.03, 0.02, 0.03)
	# caneleira: v19.6 usa a própria arte do item (uma placa em pé) por cima da meia, com uma
	# sombra leve; itens sem arte continuam com a placa desenhada
	if _eq.has("shin"):
		var a := _pal(_eq.shin, 0, Color.WHITE)
		var b := _pal(_eq.shin, 1, Color.BLACK)
		var tex := EquipSys.icon(String(_eq.shin.id))
		var src := Rect2(26, 2, 140, 188)   # recorte útil dos ícones 192x192 das caneleiras
		for r in [_R(0.2, 0.765, 0.36, 0.872), _R(0.64, 0.765, 0.8, 0.872)]:
			if tex != null and tex.get_width() == 192 and String(_eq.shin.get("img", "")) != "":
				var rr: Rect2 = r
				overlay.draw_texture_rect_region(tex, Rect2(rr.position + Vector2(2, 3), rr.size), src, Color(0, 0, 0, 0.35))
				overlay.draw_texture_rect_region(tex, rr, src)
			else:
				_box(r, Color(a, 0.92), ink, 3)
				overlay.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.2, r.size.y * 0.42), Vector2(r.size.x * 0.6, r.size.y * 0.16)), b)
				overlay.draw_line(r.position + Vector2(r.size.x * 0.22, 5), r.position + Vector2(r.size.x * 0.22, r.size.y - 6), Color(1, 1, 1, 0.45), 2.0, true)
	# faixa de cabelo
	var hb := has_part("headband")
	if not hb.is_empty():
		var r := _R(0.31, 0.083, 0.69, 0.106)
		_box(r, _pal(hb, 0, Color.WHITE), ink, 3)
		overlay.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.4), Vector2(r.size.x, r.size.y * 0.2)), _pal(hb, 1, Color.RED))
	# protetor bucal
	var mo := has_part("mouth")
	if not mo.is_empty():
		_box(_R(0.455, 0.181, 0.545, 0.191), _pal(mo, 0, Color.SKY_BLUE), ink, 2)
	# fones no pescoço
	var ph := has_part("phones")
	if not ph.is_empty():
		var c := _pal(ph, 0, Color.BLACK)
		overlay.draw_arc(_P(0.5, 0.215), size.x * 0.16, PI * 0.05, PI * 0.95, 24, ink, 9.0, true)
		overlay.draw_arc(_P(0.5, 0.215), size.x * 0.16, PI * 0.05, PI * 0.95, 24, c, 5.0, true)
		for fx in [0.335, 0.665]:
			_box(Rect2(_P(fx, 0.222) - Vector2(13, 13), Vector2(26, 26)), c, ink, 3)
			overlay.draw_circle(_P(fx, 0.222), 5.0, _pal(ph, 1, Color.GOLD))
	# braçadeira de capitão (braço esquerdo do jogador = direita da tela)
	var ar := has_part("armband")
	if not ar.is_empty():
		var r := _R(0.775, 0.33, 0.885, 0.357)
		_box(r, _pal(ar, 0, Color.GOLD), ink, 3)
		var f := UI.bold()
		overlay.draw_string(f, Vector2(r.get_center().x - 6, r.end.y - 2), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r.size.y * 1.05), ink)
	# relógio (pulso direito da tela, acima da munhequeira)
	var wa := has_part("watch")
	if not wa.is_empty():
		var r := _R(0.80, 0.462, 0.92, 0.486)
		_box(r, _pal(wa, 0, Color.DIM_GRAY), ink, 3)
		overlay.draw_circle(r.get_center(), r.size.y * 0.32, _pal(wa, 1, Color.CYAN))
	# luvas: de goleiro (grandes) ou térmicas de linha, sobre os punhos
	var gl: Dictionary = _eq.get("gloves", {})
	var fg := has_part("fieldglove")
	if not gl.is_empty() or not fg.is_empty():
		var g := gl if not gl.is_empty() else fg
		var big := not gl.is_empty()
		var pad := 0.022 if big else 0.0
		for r in [_R(0.075 - pad, 0.535 - pad * 0.5, 0.225 + pad, 0.598 + pad * 0.4), _R(0.775 - pad, 0.535 - pad * 0.5, 0.925 + pad, 0.598 + pad * 0.4)]:
			_box(r, _pal(g, 0, Color.BLACK), ink, 3)
			overlay.draw_rect(Rect2(r.position + Vector2(4, r.size.y * 0.62), Vector2(r.size.x - 8, r.size.y * 0.2)), _pal(g, 1, Color.WHITE))
	# garrafa na mão
	var gb := has_part("garrafa")
	if not gb.is_empty():
		var r := _R(0.885, 0.50, 0.975, 0.63)
		_box(r, _pal(gb, 0, Color.YELLOW), ink, 3)
		overlay.draw_rect(Rect2(r.position + Vector2(3, r.size.y * 0.35), Vector2(r.size.x - 6, r.size.y * 0.25)), _pal(gb, 1, Color.BLACK))
		_box(Rect2(r.position + Vector2(r.size.x * 0.25, -10), Vector2(r.size.x * 0.5, 12)), Color(0.15, 0.15, 0.15), ink, 2)
	# equipamento de treino: v19.6 num selo no canto de cima (antes ficava solto em cima do pé)
	if _eq.has("training"):
		var t := EquipSys.icon(String(_eq.training.id))
		if t:
			var d := size.x * 0.24
			var r := Rect2(Vector2(size.x - d - 6, 6), Vector2(d, d))
			_box(r, Color(0.06, 0.07, 0.1, 0.82), Color(1, 0.82, 0.3, 0.9), 2)
			overlay.draw_texture_rect(t, r.grow(-4), false)

## Toque numa parte do corpo -> espaço correspondente.
func slot_at(p: Vector2) -> String:
	var fx := p.x / maxf(1.0, size.x)
	var fy := p.y / maxf(1.0, size.y)
	if _eq.has("training") and p.x > size.x * 0.74 and p.y < size.x * 0.26 + 8: return "training"
	if fy > 0.88: return "boots"
	if fy > 0.72: return "socks" if absf(fx - 0.5) > 0.12 else "shin"
	if fy < 0.23: return "acc1"
	if fy > 0.46 and fy < 0.62 and absf(fx - 0.5) > 0.3: return "gloves" if String(s.get("pos", "")) == "Goleiro" else "acc2"
	if fy < 0.48: return "visual"
	return "shin"

var _down := Vector2(-1, -1)
## Toque curto (sem arrastar) seleciona; arrastar continua rolando a tela.
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed: _down = ev.position
		elif _down.x >= 0 and ev.position.distance_to(_down) < 18.0:
			_down = Vector2(-1, -1)
			if UI.tap_ok(): slot_tapped.emit(slot_at(ev.position))
