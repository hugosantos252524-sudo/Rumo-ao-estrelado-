class_name CrestForge
extends RefCounted
## Gerador ORIGINAL de escudos (biblioteca de assets segura, v21.4).
## Tudo desenhado por código, sem nenhuma arte de terceiros e sem copiar escudo oficial:
## formatos genéricos, campos heráldicos simples, mascotes genéricos (animais em silhueta),
## símbolos, estrelas de títulos e bordas. Nunca escreve texto (nada de sigla ou nome de clube real).
##
## Combinações: 10 formatos x 11 campos x 22 emblemas x 5 bordas x 6 fileiras de estrelas
## x 2 modos de emblema x 20 paletas = 2.904.000, mais 5 versões alternativas de cada uma.
##
## Não substitui o CrestArt (escudos do Banco Mundial nas carreiras existentes): é uma biblioteca
## à parte, para clubes fictícios novos e para a ferramenta de criação de escudo.
##
## Uso:
##   var spec := CrestForge.spec_from_id("CLUBE_X")      # sempre o mesmo escudo para o mesmo ID
##   var tex := CrestForge.texture(spec, 96, "principal")  # guardado em cache
##   var img := CrestForge.render(spec, 128, "dourado")

const SHAPES := ["clássico", "redondo", "bico", "quadrado", "hexágono", "flâmula", "oval", "losango", "francês", "octógono"]
const LAYOUTS := ["liso", "listras", "faixa", "diagonal", "quartos", "listras deitadas", "chevron", "cruz", "meio a meio", "xadrez", "banda"]
const EMBLEMS := ["lobo", "águia", "leão", "touro", "cavalo", "peixe", "coruja", "raposa",
	"estrela", "bola", "coroa", "raio", "torre", "âncora", "sol", "montanha", "onda", "pinheiro", "chave", "cruz", "diamante", "estrela-guia"]
const MASCOTS := 8   # os 8 primeiros emblemas são mascotes
const BORDERS := ["simples", "dupla", "dourada", "grossa", "fina"]
const VARIANTS := ["principal", "invertido", "mono", "dourado", "simples"]
## Paletas genéricas (cor principal, cor secundária).
const PALETTES := [
	["#1f3f8f", "#ffffff"], ["#c8102e", "#ffffff"], ["#0f7a3d", "#ffffff"], ["#151515", "#ffffff"],
	["#f2c200", "#1b3d8f"], ["#b3121b", "#111111"], ["#1b4fae", "#ffd23f"], ["#6cb4e6", "#ffffff"],
	["#ef6c00", "#1a1a1a"], ["#5b2a86", "#ffffff"], ["#7a1630", "#8fd0f0"], ["#127a3a", "#ffd400"],
	["#d0202a", "#1d3e8c"], ["#1a1a1a", "#f6c900"], ["#f4f4f4", "#14823c"], ["#6d1a2a", "#e0b84a"],
	["#0e7c86", "#ffffff"], ["#5f6670", "#d9262f"], ["#e04a8a", "#1a1a1a"], ["#6a4426", "#f1e3c6"]]
const GOLD := Color(0.93, 0.74, 0.25)

static var _cache: Dictionary = {}

static func combinations() -> int:
	return SHAPES.size() * LAYOUTS.size() * EMBLEMS.size() * BORDERS.size() * 6 * 2 * PALETTES.size()

## Escudo determinístico a partir de um ID (o mesmo ID sempre dá o mesmo escudo).
static func spec_from_id(id: String) -> Dictionary:
	return spec_from_seed(id.hash())

static func spec_from_seed(seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pal: Array = PALETTES[rng.randi() % PALETTES.size()]
	var stars := 0
	var r := rng.randf()
	if r > 0.62: stars = 1 + rng.randi() % 3
	if r > 0.93: stars = 4 + rng.randi() % 2
	return {"shape": rng.randi() % SHAPES.size(), "layout": rng.randi() % LAYOUTS.size(), "emblem": rng.randi() % EMBLEMS.size(),
		"border": rng.randi() % BORDERS.size(), "stars": stars, "badge": 0 if rng.randf() < 0.55 else 1,
		"c1": pal[0], "c2": pal[1], "c3": GOLD.to_html(false)}

## Corrige um spec vindo de fora (save, ferramenta de criação): índices no intervalo, cores válidas.
static func sanitize(spec: Dictionary) -> Dictionary:
	var out := spec_from_seed(0)
	for k in ["shape", "layout", "emblem", "border", "stars", "badge"]:
		if spec.has(k): out[k] = int(spec[k])
	out.shape = clampi(out.shape, 0, SHAPES.size() - 1)
	out.layout = clampi(out.layout, 0, LAYOUTS.size() - 1)
	out.emblem = clampi(out.emblem, 0, EMBLEMS.size() - 1)
	out.border = clampi(out.border, 0, BORDERS.size() - 1)
	out.stars = clampi(out.stars, 0, 5)
	out.badge = clampi(out.badge, 0, 1)
	for k in ["c1", "c2", "c3"]:
		if spec.has(k) and Color.html_is_valid(String(spec[k])): out[k] = String(spec[k])
	return out

static func describe(spec: Dictionary) -> String:
	var s := sanitize(spec)
	var t := "Escudo %s, campo %s, %s %s, borda %s" % [SHAPES[s.shape], LAYOUTS[s.layout], "mascote" if s.emblem < MASCOTS else "símbolo", EMBLEMS[s.emblem], BORDERS[s.border]]
	if s.stars > 0: t += ", %d estrela%s" % [s.stars, "" if s.stars == 1 else "s"]
	return t

static func texture(spec: Dictionary, size: int = 96, variant: String = "principal") -> Texture2D:
	var s := sanitize(spec)
	var key := "%s|%d|%s" % [str(s), size, variant]
	if _cache.has(key): return _cache[key]
	var tex := ImageTexture.create_from_image(render(s, size, variant))
	if _cache.size() > 120: _cache.clear()
	_cache[key] = tex
	return tex

static func cached() -> int: return _cache.size()

# --------------------------------------------------------------------------------------------
# Formatos (coordenadas -1..1, y para baixo). k < 1 encolhe (usado para a borda).

static func _inside(shape: int, u: float, v: float, k: float = 1.0) -> bool:
	if shape <= 5: return CrestArt._inside(shape, u, v, k)
	u /= k
	v /= k
	match shape:
		6:   # oval vertical
			return u * u / (0.72 * 0.72) + v * v / (0.9 * 0.9) <= 1.0
		7:   # losango de cantos suaves
			return absf(u) / 0.82 + absf(v) / 0.92 <= 1.0 and absf(u) < 0.7 and absf(v) < 0.86
		8:   # francês: topo com ombros, lados retos e ponta central
			if absf(u) > 0.8 or v < -0.86: return false
			if v < -0.7 and absf(u) > 0.66 and (absf(u) - 0.66) > (v + 0.86) * 0.9: return false
			if v <= 0.3: return true
			var t := (v - 0.3) / 0.62
			return t <= 1.0 and absf(u) <= 0.8 * (1.0 - t * t * 0.55) - t * 0.25
		_:   # octógono
			return absf(u) <= 0.78 and absf(v) <= 0.86 and absf(u) + absf(v) <= 1.25
	return false

## Desenho do campo: true = cor secundária.
static func _field(layout: int, u: float, v: float) -> bool:
	match layout:
		1: return int(floor((u + 1.0) / 0.32)) % 2 == 1
		2: return absf(v + 0.05) < 0.2
		3: return u + v > 0.0
		4: return (u > 0.0) != (v > 0.0)
		5: return int(floor((v + 1.0) / 0.3)) % 2 == 1
		6: return absf(v - 0.05 - absf(u) * 0.75) < 0.13
		7: return absf(u) < 0.13 or absf(v + 0.02) < 0.13
		8: return u > 0.0
		9: return (int(floor((u + 1.0) / 0.4)) + int(floor((v + 1.0) / 0.4))) % 2 == 1
		10: return absf(u - v) < 0.22
		_: return false

# --------------------------------------------------------------------------------------------
# Emblemas: lista de [polígono, camada]. Camada 0 = cor do emblema, 1 = cor de contraste
# (olhos, furos), 2 = cor de destaque (dourado). Desenhados em ordem: os últimos ficam por cima.

static func _circle(c: Vector2, r: float, n: int = 22) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

static func _rect(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])

static func _star(n: int, r0: float, r1: float, rot: float = -PI / 2, c := Vector2.ZERO) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n * 2:
		var r := r0 if i % 2 == 0 else r1
		var a := rot + i * PI / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

static func _pv(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, a.size(), 2): p.append(Vector2(a[i], a[i + 1]))
	return p

static func _mirror(p: PackedVector2Array) -> PackedVector2Array:
	var q := PackedVector2Array()
	for i in range(p.size() - 1, -1, -1): q.append(Vector2(-p[i].x, p[i].y))
	return q

static func _wave(y0: float, th: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 13:
		var x := -0.3 + 0.6 * i / 12.0
		var y := y0 + sin(x * 16.0) * 0.045
		top.append(Vector2(x, y - th * 0.5))
		bot.append(Vector2(x, y + th * 0.5))
	bot.reverse()
	top.append_array(bot)
	return top

static func emblem_layers(e: int) -> Array:
	match e:
		0:   # lobo
			return [[_pv([-0.26, -0.31, -0.11, -0.14, 0.11, -0.14, 0.26, -0.31, 0.24, -0.02, 0.31, 0.07, 0.14, 0.12, 0.06, 0.3, -0.06, 0.3, -0.14, 0.12, -0.31, 0.07, -0.24, -0.02]), 0],
				[_pv([-0.16, -0.04, -0.05, 0.0, -0.13, 0.03]), 1], [_pv([0.16, -0.04, 0.05, 0.0, 0.13, 0.03]), 1],
				[_pv([-0.04, 0.2, 0.04, 0.2, 0.0, 0.25]), 1]]
		1:   # águia de asas abertas
			var half := _pv([0.0, -0.31, 0.05, -0.25, 0.04, -0.16, 0.12, -0.14, 0.33, -0.25, 0.28, -0.12, 0.33, -0.1, 0.26, 0.0, 0.3, 0.03, 0.18, 0.08, 0.08, 0.06, 0.11, 0.29, 0.0, 0.22])
			var body := PackedVector2Array(half)
			var left := _mirror(half)
			for i in range(1, left.size() - 1): body.append(left[i])
			return [[body, 0], [_pv([0.04, -0.25, 0.12, -0.22, 0.04, -0.2]), 2], [_circle(Vector2(0.0, -0.25), 0.014, 8), 1]]
		2:   # leão (juba, rosto, olhos, focinho)
			return [[_star(14, 0.33, 0.25, -PI / 2, Vector2(0, 0.01)), 0], [_circle(Vector2(0, 0.03), 0.175), 1],
				[_circle(Vector2(-0.065, -0.01), 0.026, 10), 0], [_circle(Vector2(0.065, -0.01), 0.026, 10), 0],
				[_pv([-0.05, 0.07, 0.05, 0.07, 0.0, 0.13]), 0], [_pv([-0.07, 0.15, 0.0, 0.13, 0.07, 0.15, 0.0, 0.17]), 0]]
		3:   # touro
			return [[_pv([-0.34, -0.3, -0.2, -0.2, -0.1, -0.16, 0.1, -0.16, 0.2, -0.2, 0.34, -0.3, 0.28, -0.12, 0.16, -0.06, 0.15, 0.1, 0.1, 0.27, -0.1, 0.27, -0.15, 0.1, -0.16, -0.06, -0.28, -0.12]), 0],
				[_pv([-0.34, -0.3, -0.24, -0.2, -0.29, -0.15]), 2], [_pv([0.34, -0.3, 0.24, -0.2, 0.29, -0.15]), 2],
				[_circle(Vector2(-0.08, 0.0), 0.026, 10), 1], [_circle(Vector2(0.08, 0.0), 0.026, 10), 1],
				[_circle(Vector2(-0.05, 0.2), 0.02, 8), 1], [_circle(Vector2(0.05, 0.2), 0.02, 8), 1]]
		4:   # cavalo de perfil
			return [[_pv([-0.12, -0.33, -0.04, -0.22, 0.1, -0.16, 0.24, 0.02, 0.31, 0.12, 0.27, 0.2, 0.14, 0.19, 0.03, 0.09, -0.01, 0.3, -0.22, 0.3, -0.2, 0.06, -0.17, -0.14, -0.15, -0.22]), 0],
				[_pv([-0.15, -0.2, -0.27, -0.02, -0.25, 0.29, -0.21, 0.29, -0.19, 0.04, -0.12, -0.14]), 2],
				[_circle(Vector2(0.06, -0.07), 0.025, 10), 1], [_circle(Vector2(0.25, 0.13), 0.015, 8), 1]]
		5:   # peixe
			return [[_pv([0.31, 0.0, 0.2, -0.12, 0.04, -0.16, -0.12, -0.1, -0.2, -0.02, -0.33, -0.17, -0.28, 0.0, -0.33, 0.17, -0.2, 0.02, -0.12, 0.1, 0.04, 0.16, 0.2, 0.12]), 0],
				[_circle(Vector2(0.18, -0.03), 0.03, 10), 1], [_pv([0.06, -0.1, 0.09, -0.1, 0.07, 0.1, 0.04, 0.1]), 1],
				[_pv([-0.02, -0.15, 0.08, -0.25, 0.1, -0.15]), 2]]
		6:   # coruja
			return [[_pv([-0.22, -0.31, -0.12, -0.2, 0.12, -0.2, 0.22, -0.31, 0.22, -0.05, 0.25, 0.12, 0.16, 0.29, -0.16, 0.29, -0.25, 0.12, -0.22, -0.05]), 0],
				[_circle(Vector2(-0.09, -0.07), 0.075), 1], [_circle(Vector2(0.09, -0.07), 0.075), 1],
				[_circle(Vector2(-0.09, -0.07), 0.032, 12), 0], [_circle(Vector2(0.09, -0.07), 0.032, 12), 0],
				[_pv([-0.035, 0.0, 0.035, 0.0, 0.0, 0.08]), 2], [_pv([-0.12, 0.14, 0.0, 0.18, 0.12, 0.14, 0.0, 0.22]), 1]]
		7:   # raposa
			return [[_pv([-0.31, -0.31, -0.1, -0.12, 0.1, -0.12, 0.31, -0.31, 0.26, 0.0, 0.14, 0.1, 0.0, 0.3, -0.14, 0.1, -0.26, 0.0]), 0],
				[_pv([-0.25, 0.01, -0.08, 0.08, 0.0, 0.11, 0.08, 0.08, 0.25, 0.01, 0.14, 0.11, 0.0, 0.29, -0.14, 0.11]), 1],
				[_pv([-0.15, -0.02, -0.05, 0.02, -0.12, 0.04]), 1], [_pv([0.15, -0.02, 0.05, 0.02, 0.12, 0.04]), 1],
				[_circle(Vector2(0, 0.26), 0.03, 10), 0]]
		8: return [[_star(5, 0.31, 0.13), 0]]
		9:   # bola
			var lay := [[_circle(Vector2.ZERO, 0.29), 0], [_circle(Vector2.ZERO, 0.255), 1], [_star(5, 0.085, 0.085, -PI / 2), 0]]
			for i in 5:
				var a := -PI / 2 + i * TAU / 5
				lay.append([_star(5, 0.065, 0.065, a + PI, Vector2(cos(a), sin(a)) * 0.215), 0])
			return lay
		10: return [[_pv([-0.3, 0.2, -0.3, -0.22, -0.15, -0.04, 0.0, -0.28, 0.15, -0.04, 0.3, -0.22, 0.3, 0.2]), 0], [_rect(Vector2(-0.3, 0.13), Vector2(0.3, 0.2)), 2],
				[_circle(Vector2(0, 0.04), 0.035, 10), 2]]
		11: return [[_pv([0.06, -0.32, -0.18, 0.04, -0.01, 0.04, -0.08, 0.32, 0.18, -0.06, 0.01, -0.06]), 0]]
		12: return [[_pv([-0.24, 0.28, -0.24, -0.16, -0.24, -0.3, -0.12, -0.3, -0.12, -0.2, -0.04, -0.2, -0.04, -0.3, 0.04, -0.3, 0.04, -0.2, 0.12, -0.2, 0.12, -0.3, 0.24, -0.3, 0.24, 0.28]), 0],
				[_pv([-0.07, 0.28, -0.07, 0.12, 0.0, 0.05, 0.07, 0.12, 0.07, 0.28]), 1]]
		13:  # âncora
			return [[_rect(Vector2(-0.032, -0.19), Vector2(0.032, 0.25)), 0], [_rect(Vector2(-0.15, -0.14), Vector2(0.15, -0.085)), 0],
				[_pv([-0.27, 0.05, -0.2, 0.03, -0.14, 0.15, 0.0, 0.21, 0.14, 0.15, 0.2, 0.03, 0.27, 0.05, 0.19, 0.24, 0.0, 0.32, -0.19, 0.24]), 0],
				[_circle(Vector2(0, -0.245), 0.07, 16), 0], [_circle(Vector2(0, -0.245), 0.032, 12), 1]]
		14: return [[_star(12, 0.31, 0.18), 0], [_circle(Vector2.ZERO, 0.15), 2]]
		15: return [[_pv([-0.32, 0.24, -0.12, -0.14, -0.02, 0.02, 0.1, -0.27, 0.32, 0.24]), 0], [_pv([0.1, -0.27, 0.03, -0.13, 0.08, -0.15, 0.12, -0.11, 0.17, -0.14]), 1],
				[_pv([-0.12, -0.14, -0.17, -0.04, -0.12, -0.07, -0.08, -0.04]), 1]]
		16: return [[_wave(-0.1, 0.085), 0], [_wave(0.08, 0.085), 0], [_wave(0.24, 0.06), 2]]
		17: return [[_pv([0.0, -0.32, 0.14, -0.12, 0.07, -0.12, 0.2, 0.04, 0.11, 0.04, 0.26, 0.2, -0.26, 0.2, -0.11, 0.04, -0.2, 0.04, -0.07, -0.12, -0.14, -0.12]), 0],
				[_rect(Vector2(-0.045, 0.2), Vector2(0.045, 0.31)), 2]]
		18:  # chave
			return [[_circle(Vector2(-0.17, 0.0), 0.11, 16), 0], [_circle(Vector2(-0.17, 0.0), 0.048, 12), 1], [_rect(Vector2(-0.08, -0.03), Vector2(0.31, 0.03)), 0],
				[_rect(Vector2(0.17, 0.03), Vector2(0.21, 0.12)), 0], [_rect(Vector2(0.25, 0.03), Vector2(0.29, 0.09)), 0]]
		19: return [[_pv([-0.07, -0.31, 0.07, -0.31, 0.07, -0.07, 0.31, -0.07, 0.31, 0.07, 0.07, 0.07, 0.07, 0.31, -0.07, 0.31, -0.07, 0.07, -0.31, 0.07, -0.31, -0.07, -0.07, -0.07]), 0]]
		20: return [[_pv([0, -0.32, 0.25, 0, 0, 0.32, -0.25, 0]), 0], [_pv([0, -0.17, 0.12, 0, 0, 0.17, -0.12, 0]), 2]]
		_: return [[_star(4, 0.33, 0.1, 0.0), 0], [_star(4, 0.17, 0.05, PI / 4), 2]]
	return []

# --------------------------------------------------------------------------------------------

## Cores finais de uma versão do escudo.
static func _palette(s: Dictionary, variant: String) -> Dictionary:
	var c1 := Color(String(s.c1))
	var c2 := Color(String(s.c2))
	var c3 := Color(String(s.c3))
	var border: int = s.border
	match variant:
		"invertido":
			var t := c1
			c1 = c2
			c2 = t
		"mono":
			var base := c1 if c1.s > 0.15 or c1.get_luminance() < 0.6 else c2
			c1 = base
			c2 = base.lightened(0.55)
			c3 = base.lightened(0.8)
		"dourado":
			c3 = GOLD
			border = 2
	var rim := Color(0.07, 0.06, 0.08) if c1.get_luminance() > 0.35 else Color(0.86, 0.72, 0.32)
	if border == 2 or variant == "dourado": rim = GOLD.darkened(0.12)
	if variant == "mono": rim = c1.darkened(0.55)
	var badge := c2 if absf(c2.get_luminance() - c1.get_luminance()) > 0.2 else Color.WHITE
	var emb := c1 if absf(c1.get_luminance() - badge.get_luminance()) > 0.25 else Color(0.08, 0.08, 0.1)
	var contrast := badge if absf(badge.get_luminance() - emb.get_luminance()) > 0.3 else (Color.WHITE if emb.get_luminance() < 0.5 else Color(0.08, 0.08, 0.1))
	var acc := c3
	if absf(acc.get_luminance() - emb.get_luminance()) < 0.12: acc = contrast
	return {"c1": c1, "c2": c2, "rim": rim, "badge": badge, "emb": emb, "contrast": contrast, "acc": acc, "border": border}

static func render(spec: Dictionary, size: int = 96, variant: String = "principal") -> Image:
	var s := sanitize(spec)
	if not variant in VARIANTS: variant = "principal"
	if variant == "simples":
		s.layout = 0
		s.stars = 0
		s.border = 0
	var pal := _palette(s, variant)
	var shape: int = s.shape
	var layout: int = s.layout
	var stars: int = s.stars
	var free_emb: bool = s.badge == 1
	var layers := emblem_layers(s.emblem)
	var lay_col := [pal.emb, pal.contrast, pal.acc]
	# escudo menor e mais baixo quando há estrelas por cima
	var sk := 0.84 if stars > 0 else 1.0
	var sy := 0.15 if stars > 0 else 0.0
	var star_polys: Array = []
	for i in stars:
		var x := (i - (stars - 1) * 0.5) * 0.2
		star_polys.append(_star(5, 0.085, 0.036, -PI / 2, Vector2(x, -0.87 + absf(x) * 0.12)))
	var bw: float = [0.87, 0.9, 0.86, 0.8, 0.93][int(pal.border)]
	var emb_scale := 1.45 if free_emb else 1.0
	var emb_r := 0.36 * emb_scale
	var light := Vector2(-0.5, -0.7).normalized()
	var ss := 2 if size >= 48 else 3
	var n := size * ss
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in n:
		var v0 := (y + 0.5) / n * 2.0 - 1.0
		for x in n:
			var u0 := (x + 0.5) / n * 2.0 - 1.0
			if stars > 0 and v0 < -0.74:
				var sp := Vector2(u0, v0)
				for poly in star_polys:
					if Geometry2D.is_point_in_polygon(sp, poly):
						img.set_pixel(x, y, (pal.acc as Color).lightened(maxf(0.0, -0.9 - v0) * 2.0))
						break
				continue
			var u := u0 / sk
			var v := (v0 - sy) / sk
			if not _inside(shape, u, v): continue
			var col: Color
			if not _inside(shape, u, v, bw):
				col = pal.rim
			elif pal.border == 1 and not _inside(shape, u, v, bw - 0.035):
				col = pal.c2 if absf((pal.c2 as Color).get_luminance() - (pal.rim as Color).get_luminance()) > 0.2 else Color.WHITE
			elif pal.border == 1 and not _inside(shape, u, v, bw - 0.07):
				col = pal.rim
			else:
				col = pal.c2 if _field(layout, u, v) else pal.c1
				var bu := u
				var bv := v + 0.02
				var d2 := bu * bu + bv * bv
				if not free_emb and d2 <= 0.38 * 0.38:
					col = pal.badge if d2 < 0.34 * 0.34 else pal.rim
				if d2 <= emb_r * emb_r:
					var pt := Vector2(bu, bv) / emb_scale
					var hit := -1
					for k in range(layers.size() - 1, -1, -1):
						if Geometry2D.is_point_in_polygon(pt, layers[k][0]):
							hit = int(layers[k][1])
							break
					if hit >= 0:
						col = lay_col[hit]
					elif free_emb:
						# contorno do emblema livre para ele se destacar de listras e quartos
						for o in [Vector2(0.022, 0), Vector2(-0.022, 0), Vector2(0, 0.022), Vector2(0, -0.022)]:
							if Geometry2D.is_point_in_polygon(pt + o / emb_scale, layers[0][0]):
								col = pal.rim
								break
				# volume: luz de cima à esquerda, sombra embaixo e perto da borda
				col = col.lightened(maxf(0.0, Vector2(u, v).dot(light)) * 0.12).darkened(maxf(0.0, v) * 0.12)
				if not _inside(shape, u, v, bw - 0.05): col = col.darkened(0.12)
			img.set_pixel(x, y, col)
	img.resize(size, size, Image.INTERPOLATE_BILINEAR)
	return img

## Folha com vários escudos lado a lado (galeria, criação de clube, testes).
static func sheet(specs: Array, cell: int = 96, cols: int = 8, variant: String = "principal") -> Image:
	var rows := int(ceil(specs.size() / float(cols)))
	var out := Image.create(cols * cell, maxi(1, rows) * cell, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for i in specs.size():
		var im := render(specs[i], cell, variant)
		out.blend_rect(im, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, floori(i / float(cols)) * cell))
	return out
