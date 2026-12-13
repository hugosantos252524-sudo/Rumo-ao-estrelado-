class_name P3DArt
extends RefCounted
## PIXEL 3D GOAL LAB: materiais, texturas e geometria do laboratório.
##
## A cara de pixel art vem de cinco coisas juntas:
##  1. a cena 3D é desenhada num SubViewport pequeno (240x427 ou 180x320) e ampliada sem suavização;
##  2. sombreamento em degraus (DIFFUSE_TOON, sem brilho especular);
##  3. texturas minúsculas com filtragem nearest;
##  4. contorno escuro por "casca invertida" (segunda passada com grow e faces de trás);
##  5. paleta curta: o quadro final passa por PIXEL_POST, que reduz os tons por canal.
## Tudo é gerado por código. Nenhum arquivo externo, nenhuma marca, nenhum serviço pago.

const OUTLINE_COL := Color("#120a0c")

static var outline_on := true
static var _mats := {}
static var _outline: StandardMaterial3D
static var _box_outline: ShaderMaterial
static var _tex := {}

## Pós-processo do quadro (no SubViewportContainer): paleta reduzida, sem dithering.
const PIXEL_POST := """
shader_type canvas_item;
uniform float levels = 12.0;
uniform float sat = 1.1;
uniform float vignette = 0.0;   // com paleta curta, vinheta vira anéis: desligada
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	vec2 d = UV - vec2(0.5);
	c *= 1.0 - vignette * dot(d, d) * 2.2;
	c = floor(c * levels + 0.5) / levels;
	COLOR = vec4(c, 1.0);
}
"""

## Torcida: um bloco por torcedor (MultiMesh), cor por instância, pulo controlado por "excite".
const CROWD_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform float excite = 0.2;
uniform vec3 skin = vec3(0.86, 0.64, 0.48);
varying vec3 vcol;
varying vec3 vskin;
varying float ly;
void vertex() {
	vcol = COLOR.rgb;
	ly = VERTEX.y;
	// v22.7: tons de pele variados na torcida (sorteados por instância)
	float sk = INSTANCE_CUSTOM.z;
	vskin = sk < 0.3 ? skin : (sk < 0.55 ? vec3(0.62, 0.42, 0.28) : (sk < 0.8 ? vec3(0.42, 0.27, 0.17) : vec3(0.95, 0.78, 0.64)));
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float hop = max(0.0, sin(TIME * (4.0 + INSTANCE_CUSTOM.y * 5.0) + ph));
	VERTEX.y += hop * 0.24 * excite;
}
void fragment() {
	ALBEDO = ly > 0.1 ? vskin : vcol;
}
"""

## v22.7: bandeira da torcida. Cor principal na instância, secundária no INSTANCE_CUSTOM.rgb (listras),
## fase no .a. Tremula mais quando a torcida vibra.
const FLAG_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;
uniform float excite = 0.2;
varying vec3 c0;
varying vec3 c1;
void vertex() {
	c0 = COLOR.rgb;
	c1 = INSTANCE_CUSTOM.rgb;
	float u = UV.x;
	float sp = 5.0 + excite * 6.0;
	VERTEX.z += sin(TIME * sp + u * 5.0 + INSTANCE_CUSTOM.a * 6.2831) * 0.16 * u * (0.5 + excite);
	VERTEX.y += sin(TIME * sp * 0.5 + INSTANCE_CUSTOM.a * 9.0) * 0.25 * excite;
}
void fragment() {
	float band = step(0.5, fract(UV.y * 1.5));
	ALBEDO = mix(c0, c1, band * 0.85);
}
"""

static func clear() -> void:
	_mats.clear()
	_tex.clear()
	_outline = null
	_box_outline = null

static func outline_mat() -> StandardMaterial3D:
	if _outline == null:
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = OUTLINE_COL
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = 0.018
		_outline = o
	return _outline

## Contorno dos blocos dos jogadores (Visual Upgrade 2.0). O `grow` empurra cada face da caixa pela
## própria normal, e as faces se separam nos cantos: o contorno saía em degraus e com traço duplo.
## Aqui cada vértice anda para fora pelo canto (sinal da posição no centro da caixa), e a casca
## continua fechada. Só serve para caixas centradas na origem (BoxMesh), que é o caso dos jogadores.
const BOX_OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
uniform vec4 col : source_color = vec4(0.07, 0.04, 0.05, 1.0);
uniform float width = 0.013;
void vertex() {
	VERTEX += sign(VERTEX) * width;
}
void fragment() {
	ALBEDO = col.rgb;
}
"""

static func box_outline_mat() -> ShaderMaterial:
	if _box_outline == null:
		var sh := Shader.new()
		sh.code = BOX_OUTLINE_SHADER
		_box_outline = ShaderMaterial.new()
		_box_outline.shader = sh
		_box_outline.set_shader_parameter("col", OUTLINE_COL)
	return _box_outline

## Material dos blocos dos jogadores: toon, contorno fechado nos cantos e sem receber a sombra do
## refletor no próprio corpo (a sombra suave da bermuda e dos braços virava manchas marrons
## pontilhadas na coxa, na camisa e no pescoço). A sombra no gramado continua.
static func block_mat(c: Color) -> StandardMaterial3D:
	var key := "blk|" + c.to_html()
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.disable_receive_shadows = true
	m.set_meta("outlined", true)
	m.set_meta("box", true)
	if outline_on: m.next_pass = box_outline_mat()
	_mats[key] = m
	return m

## Um material por combinação (cor, contorno, sem luz): reaproveitado por todas as peças iguais.
static func mat(c: Color, outlined := false, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), outlined, unshaded]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.set_meta("outlined", outlined)
	if outlined and outline_on: m.next_pass = outline_mat()
	_mats[key] = m
	return m

static func tex_mat(key: String, tex: Texture2D, uv_scale: Vector3, unshaded := false) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = uv_scale
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m

## Material da geometria agrupada (cor por vértice): estádio, linhas, placas.
static func vcol_mat(unshaded := false) -> StandardMaterial3D:
	var key := "vcol|%s" % unshaded
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m

## Liga/desliga o contorno de todos os materiais que pediram contorno (perfil econômico desliga).
static func set_outline(on: bool) -> void:
	outline_on = on
	for k in _mats:
		var m: Material = _mats[k]
		if m is StandardMaterial3D and bool(m.get_meta("outlined", false)):
			var box := bool(m.get_meta("box", false))
			(m as StandardMaterial3D).next_pass = (box_outline_mat() if box else outline_mat()) if on else null

## --- texturas (todas minúsculas, nearest) ---

## Gramado (Visual Upgrade 2.0, Fase 4): ladrilho de 128 px = GRASS_TILE_M metros (o pixel
## continua com 0,34 m, o mesmo bloco de antes). Oito faixas de corte de 5,5 m (clara/escura),
## ruído por pixel mais baixo para as faixas aparecerem e manchas suaves de 11 m que quebram a
## repetição. As manchas usam uma grade periódica, então o ladrilho emenda sem costura.
const GRASS_TILE_M := 44.0

static func grass_tex() -> Texture2D:
	if _tex.has("grass"): return _tex.grass
	const N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 4471
	var a := Color("#2f7d32")
	var b := Color("#286d2c")
	# manchas: grade 4x4 de valores aleatórios, interpolada (suave) e periódica
	const G := 4
	var grid: Array = []
	for i in G * G: grid.append(r.randf_range(-1.0, 1.0))
	for y in N:
		for x in N:
			var gx := float(x) / N * G
			var gy := float(y) / N * G
			var x0 := int(gx) % G
			var y0 := int(gy) % G
			var fx := smoothstep(0.0, 1.0, gx - floorf(gx))
			var fy := smoothstep(0.0, 1.0, gy - floorf(gy))
			var v00: float = grid[y0 * G + x0]
			var v10: float = grid[y0 * G + (x0 + 1) % G]
			var v01: float = grid[((y0 + 1) % G) * G + x0]
			var v11: float = grid[((y0 + 1) % G) * G + (x0 + 1) % G]
			var patch := lerpf(lerpf(v00, v10, fx), lerpf(v01, v11, fx), fy) * 0.028
			var base := a if (y / 16) % 2 == 0 else b
			var n := r.randf_range(-0.02, 0.02) + patch
			if r.randf() < 0.035: n += 0.035
			img.set_pixel(x, y, Color(base.r + n * 0.6, base.g + n, base.b + n * 0.5))
	img.generate_mipmaps()
	_tex.grass = ImageTexture.create_from_image(img)
	return _tex.grass

## Escala de UV do gramado para um plano de w x h metros.
static func grass_uv(w: float, h: float) -> Vector3:
	return Vector3(w / GRASS_TILE_M, h / GRASS_TILE_M, 1)

## Bola (Visual Upgrade 2.0, Fase 8): branca com 12 gomos pretos nos vértices de um icosaedro
## (o desenho clássico, sem marca) e costura cinza em volta; mapa equiretangular 64x32.
const BALL_TEX_W := 64
const BALL_TEX_H := 32
static func ball_tex() -> Texture2D:
	if _tex.has("ball"): return _tex.ball
	var img := Image.create(BALL_TEX_W, BALL_TEX_H, false, Image.FORMAT_RGB8)
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var verts: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-phi, phi]:
			verts.append(Vector3(0, a, b).normalized())
			verts.append(Vector3(a, b, 0).normalized())
			verts.append(Vector3(b, 0, a).normalized())
	for y in BALL_TEX_H:
		var lat := PI * ((y + 0.5) / BALL_TEX_H) - PI * 0.5
		for x in BALL_TEX_W:
			var lon := TAU * (x + 0.5) / BALL_TEX_W
			var d := Vector3(cos(lat) * cos(lon), -sin(lat), cos(lat) * sin(lon))
			var best := 9.0
			for v in verts: best = minf(best, d.angle_to(v))
			var c := Color("#f4f4f0")
			if best < 0.31: c = Color("#151515")
			elif best < 0.37: c = Color("#b9bab4")
			img.set_pixel(x, y, c)
	_tex.ball = ImageTexture.create_from_image(img)
	return _tex.ball

## Mancha redonda com borda dura (sombra embaixo dos jogadores e brilho dos refletores).
static func blob_tex(soft := false) -> Texture2D:
	var key := "blob%s" % soft
	if _tex.has(key): return _tex[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
			var a := 0.0
			if soft: a = clampf(1.0 - d, 0.0, 1.0)
			else: a = 0.55 if d < 0.8 else (0.3 if d < 1.0 else 0.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]

## --- geometria agrupada (uma chamada de desenho para muitas caixas) ---

## out: direção "para fora" da face (a normal é virada para ela; a malha não depende da ordem dos vértices).
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out := Vector3.UP) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(out) < 0.0: n = -n
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)

static func box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for i in p.size(): p[i] = xf * p[i]
	var top := col.lightened(0.08)
	var side := col.darkened(0.12)
	var bs := xf.basis
	quad(st, p[3], p[2], p[6], p[7], top, bs.y)        # cima
	quad(st, p[0], p[4], p[5], p[1], side, -bs.y)      # baixo
	quad(st, p[4], p[7], p[6], p[5], col, bs.z)        # +z
	quad(st, p[1], p[2], p[3], p[0], col, -bs.z)       # -z
	quad(st, p[5], p[6], p[2], p[1], side, bs.x)       # +x
	quad(st, p[0], p[3], p[7], p[4], side, -bs.x)      # -x

## Faixa no chão (linhas do campo), de p0 a p1, com largura w.
## Fase 4: cada vértice guarda no UV o seu deslocamento lateral (x, z) a partir do eixo da
## linha. O material das linhas (line_mat) usa isso para nunca deixar a linha mais fina que
## ~1,5 px na tela: de perto ela tem a largura real; de longe não se quebra em tracejado.
static func ground_line(st: SurfaceTool, p0: Vector3, p1: Vector3, w: float, col: Color, y := 0.015) -> void:
	var dir := (p1 - p0)
	dir.y = 0.0
	if dir.length() < 0.001: return
	var side := Vector3(-dir.z, 0, dir.x).normalized() * (w * 0.5)
	var c0 := Vector3(p0.x, y, p0.z)
	var c1 := Vector3(p1.x, y, p1.z)
	var vs := [[c0, -1.0], [c0, 1.0], [c1, 1.0], [c0, -1.0], [c1, 1.0], [c1, -1.0]]
	for v in vs:
		var off: Vector3 = side * float(v[1])
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(off.x, off.z))
		st.add_vertex((v[0] as Vector3) + off)

const LINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float min_half_px = 0.75;
uniform float max_grow = 6.0;
void vertex() {
	vec3 off = vec3(UV.x, 0.0, UV.y);
	vec3 c = VERTEX - off;
	vec4 pc = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(c, 1.0));
	vec4 pe = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(c + off, 1.0));
	float k = 1.0;
	if (pc.w > 0.01 && pe.w > 0.01) {
		vec2 d = (pe.xy / pe.w - pc.xy / pc.w) * 0.5 * VIEWPORT_SIZE;
		k = clamp(min_half_px / max(length(d), 0.0001), 1.0, max_grow);
	}
	VERTEX = c + off * k;
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""

## Material das linhas do campo (sem luz, cor por vértice, largura mínima na tela).
static func line_mat() -> ShaderMaterial:
	if _mats.has("lines"): return _mats["lines"]
	var sh := Shader.new()
	sh.code = LINE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("min_half_px", 0.75)
	m.set_shader_parameter("max_grow", 6.0)
	_mats["lines"] = m
	return m

static func ground_arc(st: SurfaceTool, center: Vector3, radius: float, a0: float, a1: float, w: float, col: Color, segs := 16) -> void:
	for i in segs:
		var t0 := lerpf(a0, a1, float(i) / segs)
		var t1 := lerpf(a0, a1, float(i + 1) / segs)
		ground_line(st, center + Vector3(cos(t0), 0, sin(t0)) * radius, center + Vector3(cos(t1), 0, sin(t1)) * radius, w, col)

static func commit(st: SurfaceTool) -> ArrayMesh:
	return st.commit()
