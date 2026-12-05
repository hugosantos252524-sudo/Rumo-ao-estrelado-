class_name Motion
extends RefCounted
## Motion design (v15): shaders de luz, transições no estilo transmissão esportiva, raios,
## linhas de velocidade, brilho holográfico, tarjas de lance e entrada em cascata.
##
## Regras:
## - O projeto roda em modo de baixo consumo (só redesenha quando algo muda). Todo efeito animado
##   por shader leva um "relógio" (Ticker) que pede redesenho enquanto ele existir.
## - Efeitos de UM tiro (gol, conquista, transição) somem sozinhos.
## - Efeitos decorativos em LOOP (brilho que varre, fundo animado, holográfico) só rodam com as
##   luzes do fundo ligadas e animações completas: desligar economiza bateria de verdade.
## - Animações reduzidas (Configurações): sem transições chamativas, sem tremor, sem cascata.

const NAMES := ["shine_box", "shine_tex", "rays", "speedlines", "stinger", "beams", "foil", "vignette", "backdrop", "portrait", "sprite_rim"]

const CODE := {
	"shine_box": """shader_type canvas_item;
render_mode blend_add;
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 16.0;
uniform float period = 3.2;
uniform float sweep = 0.85;
uniform float width = 0.14;
uniform float strength = 0.4;
uniform float offset = 0.0;
uniform float manual = -1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.78, 1.0);
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	float m = COLOR.a;
	vec2 px = UV * rect_size;
	float inside = 1.0 - smoothstep(-1.0, 0.5, rbox(px - rect_size * 0.5, rect_size * 0.5, radius));
	float t = manual >= 0.0 ? manual : mod(TIME + offset, period) / sweep;
	float slant = 0.45 * rect_size.y / max(rect_size.x, 1.0);
	float x = UV.x + (1.0 - UV.y) * slant;
	float pos = mix(-width * 2.0, 1.0 + slant + width * 2.0, t);
	float band = smoothstep(width, 0.0, abs(x - pos)) * step(t, 1.0);
	COLOR = vec4(tint.rgb, band * strength * inside * m);
}
""",
	"shine_tex": """shader_type canvas_item;
uniform float period = 3.2;
uniform float sweep = 0.9;
uniform float width = 0.13;
uniform float strength = 0.55;
uniform float offset = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.85, 1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float t = mod(TIME + offset, period) / sweep;
	float x = UV.x + (1.0 - UV.y) * 0.45;
	float pos = mix(-width * 2.0, 1.45 + width * 2.0, t);
	float band = smoothstep(width, 0.0, abs(x - pos)) * step(t, 1.0);
	c.rgb += tint.rgb * band * strength * c.a;
	COLOR = c;
}
""",
	"rays": """shader_type canvas_item;
render_mode blend_add;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float count = 12.0;
uniform float speed = 0.05;
uniform float intensity = 0.55;
uniform float softness = 3.0;
void fragment() {
	float m = COLOR.a;
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x) / 6.28318 + 0.5;
	float b1 = pow(0.5 + 0.5 * sin((a + TIME * speed) * 6.28318 * count), softness);
	float b2 = pow(0.5 + 0.5 * sin((a - TIME * speed * 0.6) * 6.28318 * count * 0.5 + 1.3), softness * 1.5);
	float fall = pow(clamp(1.0 - r, 0.0, 1.0), 1.4);
	float core = pow(clamp(1.0 - r * 2.2, 0.0, 1.0), 2.0);
	float v = ((b1 * 0.65 + b2 * 0.35) * fall + core * 0.8) * intensity;
	COLOR = vec4(tint.rgb, clamp(v, 0.0, 1.0) * m);
}
""",
	"speedlines": """shader_type canvas_item;
render_mode blend_add;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensity = 0.5;
uniform float density = 120.0;
uniform float speed = 2.2;
uniform float aspect = 1.777;
float h(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void fragment() {
	float m = COLOR.a;
	vec2 p = UV - vec2(0.5);
	p.y *= aspect;
	float r = length(p) * 2.0;
	float a = (atan(p.y, p.x) / 6.28318 + 0.5) * density;
	float id = floor(a);
	float f = fract(a);
	float on = step(0.62, h(id));
	float thin = pow(smoothstep(0.5, 0.0, abs(f - 0.5)), 6.0);
	float flow = fract(r * 0.9 - TIME * speed - h(id + 7.0));
	float seg = smoothstep(0.0, 0.25, flow) * smoothstep(0.8, 0.4, flow);
	float mask = smoothstep(0.35, 1.1, r);
	COLOR = vec4(tint.rgb, on * thin * seg * mask * intensity * m);
}
""",
	"stinger": """shader_type canvas_item;
uniform float progress = 0.0;
uniform vec4 c_main : source_color = vec4(0.09, 0.015, 0.03, 1.0);
uniform vec4 c_red : source_color = vec4(0.878, 0.157, 0.235, 1.0);
uniform vec4 c_gold : source_color = vec4(0.96, 0.77, 0.26, 1.0);
uniform float slant = 0.55;
float ease(float t) { return t < 0.5 ? 4.0 * t * t * t : 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0; }
float edge(float t, float span) { return mix(-0.3, span + 0.3, clamp(t, 0.0, 1.0)); }
void fragment() {
	float span = 1.0 + slant;
	float x = UV.x + (1.0 - UV.y) * slant;
	float f = edge(smoothstep(0.0, 1.0, clamp(progress * 2.0, 0.0, 1.0)), span);
	float b = edge(smoothstep(0.0, 1.0, clamp(progress * 2.0 - 1.0, 0.0, 1.0)), span);
	vec4 col = vec4(0.0);
	if ((x > f + 0.20 && x < f + 0.245) || (x < b - 0.20 && x > b - 0.245)) col = c_gold;
	if ((x > f + 0.17 && x < f + 0.20) || (x < b - 0.17 && x > b - 0.20)) col = vec4(1.0);
	if ((x > f && x < f + 0.17) || (x < b && x > b - 0.17)) col = c_red;
	if (x > b && x < f) {
		float stripes = step(0.5, fract(x * 16.0));
		col = vec4(mix(c_main.rgb, c_main.rgb * 1.6, stripes * 0.3), 1.0);
	}
	COLOR = col;
}
""",
	"beams": """shader_type canvas_item;
render_mode blend_add;
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.42, 1.0);
uniform float intensity = 0.14;
uniform float aspect = 1.777;
void fragment() {
	float m = COLOR.a;
	vec2 uv = vec2(UV.x, UV.y * aspect);
	float v = 0.0;
	for (int i = 0; i < 2; i++) {
		float side = float(i) * 2.0 - 1.0;
		vec2 d = uv - vec2(0.5 + side * 0.62, -0.12);
		float ang = atan(d.x, d.y);
		float sw = sin(TIME * (0.11 + float(i) * 0.04) + float(i) * 2.1) * 0.22 - side * 0.38;
		v += exp(-pow((ang - sw) / 0.11, 2.0)) * exp(-length(d) * 0.55);
	}
	v += (0.5 + 0.5 * sin(TIME * 0.35 + UV.y * 3.0)) * 0.08 * (1.0 - UV.y);
	COLOR = vec4(tint.rgb, v * intensity * m);
}
""",
	"foil": """shader_type canvas_item;
render_mode blend_add;
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 18.0;
uniform float strength = 0.16;
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
vec3 hue(float h) { return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	float m = COLOR.a;
	vec2 px = UV * rect_size;
	float inside = 1.0 - smoothstep(-1.0, 0.5, rbox(px - rect_size * 0.5, rect_size * 0.5, radius));
	float diag = UV.x * 0.8 + UV.y * 0.6;
	float bands = 0.5 + 0.5 * sin(diag * 9.0 - TIME * 1.1);
	float glint = pow(max(0.0, sin(diag * 6.28318 - TIME * 0.9)), 18.0);
	vec3 col = mix(vec3(1.0), hue(fract(diag * 1.4 - TIME * 0.12)), 0.55) * (0.25 + 0.75 * bands) * 0.8 + vec3(glint);
	COLOR = vec4(col, strength * inside * m);
}
""",
	"backdrop": """shader_type canvas_item;
// Fundo de vidro fosco atrás de janelas (v16.4): desfoca a tela em 17 amostras e escurece.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float radius = 7.0;
uniform vec4 tint : source_color = vec4(0.03, 0.01, 0.02, 0.5);
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius;
	vec3 acc = texture(screen_tex, SCREEN_UV).rgb * 0.2;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982 + 0.39;
		vec2 o = vec2(cos(a), sin(a));
		acc += texture(screen_tex, SCREEN_UV + o * px).rgb * 0.06;
		acc += texture(screen_tex, SCREEN_UV + o * px * 2.3).rgb * 0.04;
	}
	COLOR = vec4(mix(acc, tint.rgb, tint.a), COLOR.a);
}
""",
	"portrait": """shader_type canvas_item;
// Retrato (v17): recorta a arte nos cantos arredondados da moldura, brilho no alto e sombra embaixo.
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 12.0;
uniform float gloss = 0.10;
uniform float shade = 0.30;
varying vec2 lp;
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void vertex() { lp = VERTEX; }
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	vec2 n = lp / max(rect_size, vec2(1.0));
	float mask = 1.0 - smoothstep(-0.8, 0.6, rbox(lp - rect_size * 0.5, rect_size * 0.5, radius));
	c.rgb += vec3(gloss) * (1.0 - smoothstep(0.0, 0.38, n.y)) * (1.0 - n.x * 0.6);
	c.rgb *= 1.0 - shade * smoothstep(0.55, 1.0, n.y);
	COLOR = vec4(c.rgb, c.a * mask);
}
""",
	"sprite_rim": """shader_type canvas_item;
// Personagem recortado (v17): luz de recorte nas bordas de cima (o holofote) e contorno fino.
uniform vec4 rim_col : source_color = vec4(1.0, 0.92, 0.8, 1.0);
uniform vec4 line_col : source_color = vec4(0.88, 0.16, 0.24, 0.85);
uniform float rim = 0.55;
uniform float width = 2.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * width;
	float up = texture(TEXTURE, UV + vec2(0.0, -px.y * 2.0)).a;
	float lf = texture(TEXTURE, UV + vec2(-px.x * 2.0, 0.0)).a;
	float rt = texture(TEXTURE, UV + vec2(px.x * 2.0, 0.0)).a;
	float edge = c.a * clamp((1.0 - up) * 1.0 + (1.0 - min(lf, rt)) * 0.45, 0.0, 1.0);
	c.rgb = mix(c.rgb, rim_col.rgb, edge * rim);
	float o = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		o = max(o, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * px).a);
	}
	vec4 line = vec4(line_col.rgb, line_col.a * o * (1.0 - c.a));
	vec4 res = vec4(mix(line.rgb, c.rgb, c.a), max(c.a, line.a));
	COLOR = res * COLOR;
}
""",
	"vignette": """shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.88, 0.1, 0.16, 1.0);
uniform float intensity = 0.55;
uniform float pulse = 5.5;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.0, 0.8) * 2.0;
	float v = smoothstep(0.62, 1.32, length(p));
	float k = 0.72 + 0.28 * sin(TIME * pulse);
	COLOR = vec4(tint.rgb, v * intensity * k * COLOR.a);
}
""",
}

static var _cache := {}

## Animações reduzidas (acessibilidade / celular mais fraco).
static func reduced() -> bool:
	return String(SaveManager.settings.get("anim", "full")) == "reduced"

## Decoração em loop só com animações completas e as luzes do fundo ligadas (bateria).
static func ambient() -> bool:
	return not reduced() and bool(SaveManager.settings.get("bg_fx", true))

static func shader(name: String) -> Shader:
	if not _cache.has(name):
		var sh := Shader.new()
		sh.code = String(CODE[name])
		_cache[name] = sh
	return _cache[name]

static func mat(name: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(name)
	for k in params: m.set_shader_parameter(k, params[k])
	return m

## Pede redesenho do pai a cada quadro (o shader usa TIME e o jogo está em baixo consumo).
class Ticker extends Node:
	func _process(_d: float) -> void:
		var p := get_parent()
		if p is CanvasItem and (p as CanvasItem).is_visible_in_tree(): (p as CanvasItem).queue_redraw()

## Retângulo de efeito com shader (não recebe toque) que se redesenha sozinho.
class FxRect extends ColorRect:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		color = Color.WHITE
	func _process(_d: float) -> void:
		if is_visible_in_tree(): queue_redraw()

static func _rect(name: String, params: Dictionary = {}) -> FxRect:
	var r := FxRect.new()
	r.material = mat(name, params)
	return r

static func _auto_free(n: Node, t: float) -> void:
	var wr: WeakRef = weakref(n)
	var arm := func():
		var x: Node = wr.get_ref()
		if x and x.is_inside_tree():
			x.get_tree().create_timer(t).timeout.connect(func():
				var y: Node = wr.get_ref()
				if y: y.queue_free())
	if n.is_inside_tree(): arm.call()
	else: n.ready.connect(arm, CONNECT_ONE_SHOT)

# ------------------------------------------------------------------ brilho
## Faixa de luz que atravessa um painel/botão de tempos em tempos (máscara de cantos arredondados).
static func shine(n: Control, period: float = 3.4, strength: float = 0.38, radius: float = 16.0, tint: Color = Color(1, 0.93, 0.78)) -> void:
	if not ambient() or not is_instance_valid(n): return
	var r := _rect("shine_box", {"period": period, "strength": strength, "radius": radius, "tint": tint, "offset": randf() * period})
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.name = "Shine"
	n.add_child(r)
	var upd := func():
		if is_instance_valid(r): (r.material as ShaderMaterial).set_shader_parameter("rect_size", r.size)
	r.resized.connect(upd)
	UI.when_ready(r, upd)

## Brilho direto numa imagem (logo, escudo, card): respeita a transparência do desenho.
static func shine_tex(t: CanvasItem, period: float = 3.6, strength: float = 0.55) -> void:
	if not ambient() or not is_instance_valid(t): return
	t.material = mat("shine_tex", {"period": period, "strength": strength, "offset": randf() * period})
	var tk := Ticker.new()
	tk.name = "Tick"
	t.add_child(tk)

## Uma passada só de luz (ao aparecer um card, um resultado, uma conquista).
static func shine_once(n: Control, delay: float = 0.1, radius: float = 16.0) -> void:
	if reduced() or not is_instance_valid(n): return
	var r := _rect("shine_box", {"manual": 2.0, "strength": 0.5, "radius": radius})
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	n.add_child(r)
	var m: ShaderMaterial = r.material
	var upd := func():
		if is_instance_valid(r): m.set_shader_parameter("rect_size", r.size)
	r.resized.connect(upd)
	UI.when_ready(r, func():
		upd.call()
		var tw := r.create_tween()
		tw.tween_interval(delay)
		tw.tween_method(func(v: float): m.set_shader_parameter("manual", v), 0.0, 1.05, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(r.queue_free))
	_auto_free(r, delay + 1.6)

## Holográfico de card raro (arco-íris que desliza + reflexo).
static func foil(n: Control, strength: float = 0.2, radius: float = 18.0) -> void:
	if not ambient() or not is_instance_valid(n): return
	var r := _rect("foil", {"strength": strength, "radius": radius})
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.name = "Foil"
	n.add_child(r)
	var upd := func():
		if is_instance_valid(r): (r.material as ShaderMaterial).set_shader_parameter("rect_size", r.size)
	r.resized.connect(upd)
	UI.when_ready(r, upd)

# ------------------------------------------------------------------ luz e energia
## Raios de luz girando atrás de algo (troféu, nível, gol). dur < 0: fica até o pai sumir.
static func rays(host: Control, center: Vector2, diameter: float, col: Color = UI.GOLD, dur: float = 2.2, intensity: float = 0.55, count: float = 12.0) -> Control:
	if not is_instance_valid(host) or not host.is_inside_tree(): return null
	var r := _rect("rays", {"tint": col, "intensity": intensity * (0.6 if reduced() else 1.0), "count": count, "speed": 0.0 if reduced() else 0.05})
	r.size = Vector2(diameter, diameter)
	r.position = center - r.size / 2
	r.pivot_offset = r.size / 2
	r.modulate.a = 0.0
	r.scale = Vector2(0.6, 0.6)
	host.add_child(r)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "modulate:a", 1.0, 0.25)
	tw.tween_property(r, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if dur > 0:
		var out := r.create_tween()
		out.tween_interval(maxf(0.3, dur - 0.45))
		out.tween_property(r, "modulate:a", 0.0, 0.45)
		out.tween_callback(r.queue_free)
	return r

## Linhas de velocidade saindo do centro (lance decisivo, gol).
static func speedlines(host: Control, dur: float = 0.9, col: Color = Color.WHITE, intensity: float = 0.3) -> void:
	if reduced() or not is_instance_valid(host) or not host.is_inside_tree(): return
	var r := _rect("speedlines", {"tint": col, "intensity": intensity, "aspect": host.size.y / maxf(host.size.x, 1.0)})
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.modulate.a = 0.0
	host.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 1.0, 0.12)
	tw.tween_interval(maxf(0.1, dur - 0.4))
	tw.tween_property(r, "modulate:a", 0.0, 0.28)
	tw.tween_callback(r.queue_free)

## Vinheta vermelha pulsando (momento de tensão: último lance, pênalti). Some sozinha.
static func tension(host: Control, dur: float = 2.4, col: Color = UI.RED) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var r := _rect("vignette", {"tint": col, "intensity": 0.35 if reduced() else 0.55, "pulse": 0.0 if reduced() else 5.5})
	AudioManager.sfx("heartbeat")
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.modulate.a = 0.0
	host.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 1.0, 0.25)
	tw.tween_interval(maxf(0.2, dur - 0.7))
	tw.tween_property(r, "modulate:a", 0.0, 0.45)
	tw.tween_callback(r.queue_free)

## Onda de choque (anel que expande): impacto de gol, cartão, nível.
static func ring(host: Control, pos: Vector2, col: Color = UI.GOLD, size: float = 260.0, t: float = 0.55) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var r := TextureRect.new()
	r.texture = Assets.tex("res://assets/fx/p/ring.webp")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(size, size)
	r.position = pos - r.size / 2
	r.pivot_offset = r.size / 2
	r.scale = Vector2(0.15, 0.15)
	r.modulate = Color(col, 0.95)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	r.material = m
	host.add_child(r)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "scale", Vector2.ONE, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "modulate:a", 0.0, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(r.queue_free)

## Flash de lente/estrela no ponto (refletor, flash de foto, brilho de troféu).
static func flare(host: Control, pos: Vector2, col: Color = Color.WHITE, size: float = 220.0, t: float = 0.5) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var r := TextureRect.new()
	r.texture = Assets.tex("res://assets/fx/p/flare.webp")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(size, size)
	r.position = pos - r.size / 2
	r.pivot_offset = r.size / 2
	r.scale = Vector2(0.3, 0.3)
	r.modulate = Color(col, 0.0)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	r.material = m
	host.add_child(r)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "modulate:a", 1.0, t * 0.25)
	tw.tween_property(r, "scale", Vector2(1.1, 1.1), t * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "rotation", 0.5, t)
	tw.chain().tween_property(r, "modulate:a", 0.0, t * 0.6)
	tw.chain().tween_callback(r.queue_free)

## Estrelinhas com textura saindo de um ponto (versão com brilho da faísca).
static func burst(host: Control, pos: Vector2, col: Color = UI.GOLD, amount: int = 18) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var p := CPUParticles2D.new()
	p.texture = Assets.tex("res://assets/fx/p/star.webp")
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(6, amount / (2 if reduced() else 1))
	p.lifetime = 0.9
	p.position = pos
	p.spread = 180
	p.initial_velocity_min = 160
	p.initial_velocity_max = 420
	p.gravity = Vector2(0, 120)
	p.damping_min = 160
	p.damping_max = 260
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.42
	p.angle_min = 0
	p.angle_max = 90
	p.color = col
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	host.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

# ------------------------------------------------------------------ transições
## "Stinger" de transmissão: faixas da marca cruzam a tela na diagonal; no meio (tela coberta)
## roda `on_cover` (trocar de tela, abrir a partida). Bloqueia toques enquanto dura (~0,7 s).
static func stinger(host: Control, on_cover: Callable = Callable(), logo: bool = true, dur: float = 0.8) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		if on_cover.is_valid(): on_cover.call()
		return
	if reduced():
		# versão calma: escurece, troca e clareia
		var d := ColorRect.new()
		d.color = Color(0.04, 0.01, 0.015, 0.0)
		d.set_anchors_preset(Control.PRESET_FULL_RECT)
		host.add_child(d)
		var tr := d.create_tween()
		tr.tween_property(d, "color:a", 1.0, 0.14)
		tr.tween_callback(func():
			if on_cover.is_valid(): on_cover.call())
		tr.tween_property(d, "color:a", 0.0, 0.18)
		tr.tween_callback(d.queue_free)
		return
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.name = "Stinger"
	host.add_child(layer)
	var r := _rect("stinger", {"progress": 0.0, "slant": 0.55 * host.size.y / maxf(host.size.x, 1.0) * 0.5})
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(r)
	var lg: TextureRect = null
	if logo:
		lg = UI.tex(Assets.tex("res://assets/ui/logo_mobile.png"), Vector2(420, 180))
		lg.size = Vector2(420, 180)
		lg.position = host.size / 2 - lg.size / 2
		lg.pivot_offset = lg.size / 2
		lg.modulate.a = 0.0
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(lg)
	var m: ShaderMaterial = r.material
	AudioManager.sfx("stinger")
	var tw := layer.create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("progress", v), 0.0, 0.5, dur * 0.5)
	tw.tween_callback(func():
		if on_cover.is_valid(): on_cover.call()
		if lg:
			lg.scale = Vector2(0.8, 0.8)
			var tl := lg.create_tween().set_parallel(true)
			tl.tween_property(lg, "modulate:a", 1.0, 0.08)
			tl.tween_property(lg, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tl.chain().tween_property(lg, "modulate:a", 0.0, 0.14))
	tw.tween_interval(0.16 if logo else 0.04)
	tw.tween_method(func(v: float): m.set_shader_parameter("progress", v), 0.5, 1.0, dur * 0.5)
	tw.tween_callback(layer.queue_free)

## Fundo animado: dois refletores de estádio varrendo devagar + névoa que respira.
static func stadium_beams(host: Control) -> void:
	if not ambient() or not is_instance_valid(host): return
	var r := _rect("beams", {"aspect": 1280.0 / 720.0})
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.name = "Beams"
	host.add_child(r)
	UI.when_ready(r, func():
		if is_instance_valid(r): (r.material as ShaderMaterial).set_shader_parameter("aspect", r.size.y / maxf(r.size.x, 1.0)))

# ------------------------------------------------------------------ interface
## Entrada em cascata das seções da tela (só na primeira montagem: refresh não pisca).
static func cascade(box: Control, max_items: int = 8, step: float = 0.045) -> void:
	if reduced() or not is_instance_valid(box): return
	var i := 0
	for c in box.get_children():
		if i >= max_items: break
		if not (c is Control) or not (c as Control).visible: continue
		var n: Control = c
		if n.modulate.a < 0.99 or n.scale != Vector2.ONE: continue   # já tem animação própria
		n.modulate.a = 0.0
		var d := step * i
		UI.when_ready(n, func():
			if not is_instance_valid(n): return
			n.pivot_offset = Vector2(n.size.x / 2, 0)
			n.scale = Vector2(0.97, 0.94)
			var tw := n.create_tween().set_parallel(true)
			tw.tween_property(n, "modulate:a", 1.0, 0.2).set_delay(d)
			tw.tween_property(n, "scale", Vector2.ONE, 0.32).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		FX._failsafe(n, d + 0.9)
		i += 1

## Botão principal "respirando": a sombra colorida pulsa (chama para a ação sem piscar o texto).
static func glow_pulse(b: Button, col: Color = UI.RED) -> void:
	if not is_instance_valid(b): return
	var base: StyleBox = b.get_theme_stylebox("normal")
	var st: StyleBoxFlat
	if base is GlassBox:
		st = (base as GlassBox).flat.duplicate()
		st.shadow_color = Color(col, 0.55)
		st.shadow_size = 10
		b.add_theme_stylebox_override("normal", GlassBox.make(st, (base as GlassBox).gloss))
	elif base is StyleBoxFlat:
		st = (base as StyleBoxFlat).duplicate()
		st.shadow_color = Color(col, 0.55)
		st.shadow_size = 10
		b.add_theme_stylebox_override("normal", st)
	else:
		return
	if reduced(): return
	var tw := b.create_tween().set_loops()
	tw.tween_method(func(v: float):
		st.shadow_size = int(6 + 12 * v)
		st.shadow_color = Color(col, 0.25 + 0.45 * v), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v: float):
		st.shadow_size = int(6 + 12 * v)
		st.shadow_color = Color(col, 0.25 + 0.45 * v), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Número que "vira" (placar): some para cima e o novo entra de baixo, com flash de cor.
static func flip(l: Label, new_text: String, col: Color = UI.GOLD) -> void:
	if not is_instance_valid(l): return
	if reduced() or not l.is_inside_tree():
		l.text = new_text
		return
	l.pivot_offset = l.size / 2
	AudioManager.sfx("flip")
	var base := l.get_theme_color("font_color")
	var tw := l.create_tween()
	tw.tween_property(l, "scale:y", 0.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		l.text = new_text
		l.add_theme_color_override("font_color", col))
	tw.tween_property(l, "scale", Vector2(1.25, 1.25), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_callback(func(): l.add_theme_color_override("font_color", base))

## Tarja de lance no estilo transmissão (canto inferior): ícone + título + linha de detalhe.
## Entra deslizando, segura e sai. Uma por vez: a nova empurra a anterior.
static func lower_third(host: Control, title: String, sub: String = "", col: Color = UI.RED, icon: Texture2D = null, hold: float = 1.8, y: float = -1.0) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	for old in host.get_children():
		if old.has_meta("lower_third"): old.queue_free()
	var w := minf(host.size.x - 40.0, 600.0)
	var layer := Control.new()
	layer.name = "LowerThird"
	layer.set_meta("lower_third", true)   # (o nome pode ganhar sufixo se a anterior ainda estiver saindo)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.size = Vector2(w, 104)
	layer.position = Vector2(-w - 30, (host.size.y * 0.66) if y < 0 else y)
	host.add_child(layer)
	var bar := Panel.new()
	var st := UI.sb(Color(0.05, 0.015, 0.025, 0.94), col, 0, 0, 0)
	st.border_width_left = 10
	st.corner_radius_top_right = 26
	st.corner_radius_bottom_right = 26
	st.shadow_color = Color(col, 0.35)
	st.shadow_size = 12
	bar.add_theme_stylebox_override("panel", st)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size = layer.size
	layer.add_child(bar)
	var acc := ColorRect.new()
	acc.color = col
	acc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acc.size = Vector2(0, 5)
	acc.position = Vector2(10, layer.size.y - 5)
	layer.add_child(acc)
	var x := 26.0
	if icon:
		var ic := UI.tex(icon, Vector2(72, 72))
		ic.size = Vector2(72, 72)
		ic.position = Vector2(22, 16)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(ic)
		x = 108.0
	var t := UI.disp(title.to_upper(), 40, Color.WHITE)
	t.position = Vector2(x, 8)
	t.size = Vector2(w - x - 20, 50)
	t.clip_text = true
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(t)
	if sub != "":
		var s := UI.label(sub, UI.FS - 6, Color(col.lightened(0.45), 1.0), true)
		s.autowrap_mode = TextServer.AUTOWRAP_OFF
		s.clip_text = true
		s.position = Vector2(x, 60)
		s.size = Vector2(w - x - 20, 32)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(s)
	shine_once(bar, 0.22, 0.0)
	var tw := layer.create_tween()
	tw.tween_property(layer, "position:x", 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(acc, "size:x", layer.size.x - 36, 0.5).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(layer, "position:x", -w - 30, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(layer.queue_free)

## Fundo fosco (desfocado e escurecido) para janelas e camadas por cima da tela.
static func backdrop(host: Control, darkness: float = 0.5) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.WHITE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.material = mat("backdrop", {"tint": Color(0.03, 0.01, 0.02, darkness), "radius": 3.5 if reduced() else 7.0})
	host.add_child(r)
	return r

## Arte de retrato recortada nos cantos da moldura, com brilho e sombra (v17).
static func portrait_fx(r: TextureRect, radius: float = 12.0) -> void:
	var m := mat("portrait", {"radius": radius})
	r.material = m
	var upd := func():
		if is_instance_valid(r): m.set_shader_parameter("rect_size", r.size)
	r.resized.connect(upd)
	UI.when_ready(r, upd)

## Luz de recorte + contorno no corpo do personagem (v17).
static func sprite_rim(r: CanvasItem, line: Color = UI.RED, rim_amount: float = 0.55) -> void:
	r.material = mat("sprite_rim", {"line_col": Color(line, 0.85), "rim": rim_amount, "width": 2.0})

