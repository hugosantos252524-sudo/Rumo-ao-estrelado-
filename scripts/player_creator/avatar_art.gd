class_name AvatarArt
extends RefCounted
## v22.9 (Player Creator 2.0): arte 2D do jogador criado no editor.
##
## Desenha de frente, em pixel art, as MESMAS caixas do boneco 3D (PlayerLook.parts) e o MESMO
## rosto que vai colado na cabeça 3D (face_layer). Assim o 2D e o 3D nunca ficam diferentes.
## Tudo é gerado pelo jogo (nada de arte de terceiros) e guardado em cache na memória:
## a primeira chamada desenha, as próximas devolvem a mesma textura.

const PX := 200.0                      # 2 pixels por centímetro
const CACHE_MAX := 28
const EXPR_MAP := {"": "normal", "neutro": "normal", "normal": "normal", "confiante": "confiante",
	"determinado": "determinado", "serio": "serio", "feliz": "sorrindo", "sorrindo": "sorrindo",
	"comemorando": "comemorando", "gol": "comemorando", "surpreso": "surpreso", "pensativo": "pensativo",
	"preocupado": "pensativo", "irritado": "bravo", "bravo": "bravo", "frustrado": "bravo",
	"triste": "triste", "cansado": "cansado"}
const ALL_EXPR := ["normal", "sorrindo", "confiante", "serio", "determinado", "bravo", "comemorando", "triste", "surpreso", "pensativo", "cansado"]
const DARK := Color("#1a1012")
const WHITE := Color("#f4f0ea")

static var _cache: Dictionary = {}
static var draws := 0                  # quantas artes foram desenhadas (o teste confere o cache)

static func expr_of(e: String) -> String:
	return String(EXPR_MAP.get(e, e if e in ALL_EXPR else "normal"))

static func _key(look: Dictionary, what: String, extra: String) -> String:
	return "%s|%s|%d" % [what, extra, JSON.stringify(look, "", true).hash()]

static func _cached(k: String) -> Texture2D:
	if _cache.has(k):
		var t: Texture2D = _cache[k]
		_cache.erase(k)
		_cache[k] = t
		return t
	return null

static func _store(k: String, t: Texture2D) -> Texture2D:
	_cache[k] = t
	while _cache.size() > CACHE_MAX: _cache.erase(_cache.keys()[0])
	draws += 1
	return t

static func clear_cache() -> void:
	_cache.clear()

## ---------- rosto (mesma imagem no 2D e na cabeça 3D) ----------

## Camada transparente com olhos, sobrancelhas, nariz, boca e detalhes da expressão.
## Tamanho = frente da cabeça (largura x altura do rosto escolhido) a 2 px/cm.
static func face_layer(look: Dictionary, expr: String) -> Image:
	var d := PlayerLook.dims(look)
	var W := int(round(float(d.hw) * PX))
	var H := int(round(float(d.hh) * PX))
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var e := expr_of(expr)
	var cols := PlayerLook.colors(look)
	var skin: Color = cols.skin
	var shadow := skin.darkened(0.2)
	var lip := skin.darkened(0.3).lerp(Color("#a03a3a"), 0.25)
	var brow: Color = (cols.hair as Color).darkened(0.3 if (cols.hair as Color).get_luminance() < 0.5 else 0.55)
	var cx := W / 2
	var ey := int(round(H * 0.43))
	var ex := int(round(W * 0.23))
	var by := ey - 6
	var ny := int(round(H * 0.6))
	var my := int(round(H * 0.76))
	# bochechas coradas (alegria)
	if e in ["sorrindo", "comemorando"]:
		var blush := skin.lerp(Color("#e0607a"), 0.35)
		_rect(img, cx - ex - 3, ey + 5, 4, 2, blush)
		_rect(img, cx + ex, ey + 5, 4, 2, blush)
	for side in [-1, 1]:
		_eye(img, cx + side * ex, ey, String(look.get("eyes", "E01")), e, side, cols.eye, shadow)
		_brow(img, cx + side * ex, by, String(look.get("brows", "B01")), e, side, brow, cx)
	_nose(img, cx, ny, String(look.get("nose", "N01")), shadow, skin.darkened(0.32))
	_mouth(img, cx, my, String(look.get("mouth", "M01")), e, lip, shadow)
	_marks(img, cx, ex, ey, by, my, String(look.get("marks", "MK00")), skin)
	if e == "cansado":
		_rect(img, cx + ex + 5, by - 4, 2, 3, Color("#a8dcff"))   # gota de suor
	return img

## Marcas faciais opcionais (sardas, pinta, cicatrizes, covinhas): mesma camada do 2D e do 3D.
static func _marks(img: Image, cx: int, ex: int, ey: int, by: int, my: int, t: String, skin: Color) -> void:
	var dot := skin.darkened(0.32)
	var scar := skin.lightened(0.28)
	match t:
		"MK01":
			for p in [[-ex - 2, 5], [-ex + 1, 7], [-ex + 3, 5], [ex - 2, 5], [ex + 1, 7], [ex + 3, 5], [-1, 3], [1, 4]]:
				_px(img, cx + int(p[0]), ey + int(p[1]), dot)
		"MK02":
			_rect(img, cx + ex + 2, my - 4, 2, 2, skin.darkened(0.5))
		"MK03":
			for i in 4: _px(img, cx + ex + 1 + (i % 2), by - 2 + i, scar)
		"MK04":
			_rect(img, cx + 2, my + 4, 4, 1, scar)
		"MK05":
			_px(img, cx - 7, my, dot)
			_px(img, cx + 7, my, dot)

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c)

static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var r := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0: img.fill_rect(r, c)

static func _eye(img: Image, cx: int, cy: int, t: String, e: String, side: int, iris: Color, shadow: Color) -> void:
	if e == "comemorando":           # olhos fechados de alegria (arco)
		for i in range(-2, 3): _px(img, cx + i, cy - 1, DARK)
		_px(img, cx - 3, cy, DARK)
		_px(img, cx + 3, cy, DARK)
		return
	var w := 6
	var h := 4
	match t:
		"E02": w = 7; h = 5
		"E03": h = 2
		"E04": w = 5; h = 5
		"E05": h = 3
		"E06": h = 3
	if e == "surpreso": h += 1
	var x0 := cx - w / 2
	var y0 := cy - h / 2
	_rect(img, x0, y0, w, h, WHITE)
	if t == "E04":
		for c in [[x0, y0], [x0 + w - 1, y0], [x0, y0 + h - 1], [x0 + w - 1, y0 + h - 1]]: _px(img, c[0], c[1], Color(0, 0, 0, 0))
	var iw := 3 if t in ["E02", "E04"] else 2
	var ix := cx - iw / 2 - side          # íris puxada para o lado do nariz
	if e == "pensativo": ix = cx - iw / 2 + 1
	_rect(img, ix, y0, iw, h, iris)
	_px(img, ix + (0 if side > 0 else iw - 1), y0, DARK)
	_px(img, ix + (iw - 1 if side > 0 else 0), y0 + mini(1, h - 1), Color(1, 1, 1, 0.9))
	# pálpebra de cima (mais grossa nos olhos sérios)
	_rect(img, x0 - 1 if side < 0 else x0, y0 - 1, w + 1, 1, DARK)
	if t == "E05" or e in ["determinado", "serio"]: _rect(img, x0, y0, w, 1, DARK)
	if t == "E06" or e == "cansado":
		_rect(img, x0, y0, w, maxi(1, h / 2), shadow)
		_rect(img, x0, y0 + maxi(1, h / 2) - 1, w, 1, DARK)
	if e in ["bravo", "determinado"]:
		var inner := x0 + w - 1 if side < 0 else x0
		_px(img, inner, y0, DARK)
		_px(img, inner - side, y0, DARK)
	if e == "triste":
		var outer := x0 if side < 0 else x0 + w - 1
		_px(img, outer, y0, DARK)

static func _brow(img: Image, cx: int, cy: int, t: String, e: String, side: int, c: Color, face_cx: int) -> void:
	var bw := 7
	var th := 1
	var arch := 0
	match t:
		"B02": th = 2
		"B03": arch = 1
		"B04": bw = 8; th = 2
		"B05": bw = 8; th = 2; c = c.darkened(0.25)
	var tilt := 0                     # > 0: ponta de dentro desce (bravo); < 0: sobe (triste)
	var lift := 0
	match e:
		"bravo": tilt = 2
		"determinado": tilt = 1
		"triste": tilt = -2
		"surpreso": lift = 2
		"sorrindo", "comemorando": lift = 1
		"pensativo": lift = 2 if side > 0 else 0
		"confiante": lift = 1 if side < 0 else 0
	var x0 := cx - bw / 2
	for i in bw:
		var x := x0 + i
		var dist_inner := absi(x - face_cx)
		var max_d := absi(x0 - face_cx) if absi(x0 - face_cx) > absi(x0 + bw - 1 - face_cx) else absi(x0 + bw - 1 - face_cx)
		var min_d := absi(x0 - face_cx) if absi(x0 - face_cx) < absi(x0 + bw - 1 - face_cx) else absi(x0 + bw - 1 - face_cx)
		var f := 1.0 - float(dist_inner - min_d) / float(maxi(1, max_d - min_d))   # 1 = ponta de dentro
		var dy := int(round(tilt * f)) - lift
		if arch > 0 and i > 1 and i < bw - 2: dy -= arch
		for r in th: _px(img, x, cy + dy + r, c)

static func _nose(img: Image, cx: int, cy: int, t: String, shadow: Color, dark: Color) -> void:
	match t:
		"N01":
			_rect(img, cx - 1, cy, 3, 1, shadow)
		"N02":
			_rect(img, cx + 1, cy - 3, 1, 3, shadow)
			_rect(img, cx - 2, cy, 5, 1, shadow)
			_px(img, cx - 2, cy, dark)
			_px(img, cx + 2, cy, dark)
		"N03":
			_rect(img, cx - 3, cy, 7, 1, shadow)
			_rect(img, cx + 1, cy - 2, 1, 2, shadow)
			_px(img, cx - 3, cy, dark)
			_px(img, cx + 3, cy, dark)
		"N04":
			_rect(img, cx + 1, cy - 5, 1, 5, shadow)
			_rect(img, cx - 1, cy, 4, 1, shadow)

static func _mouth(img: Image, cx: int, cy: int, t: String, e: String, lip: Color, shadow: Color) -> void:
	var mw := 10
	match t:
		"M02": mw = 14
		"M03": mw = 7
		"M05": mw = 9
	var x0 := cx - mw / 2
	var line := lip if t != "M05" else shadow.darkened(0.1)
	match e:
		"comemorando":
			_rect(img, x0, cy - 2, mw, 5, DARK)
			_rect(img, x0 + 1, cy - 2, mw - 2, 1, WHITE)
			_rect(img, x0 + 2, cy + 2, mw - 4, 1, lip.lightened(0.1))
			_px(img, x0, cy - 2, Color(0, 0, 0, 0))
			_px(img, x0 + mw - 1, cy - 2, Color(0, 0, 0, 0))
			return
		"surpreso":
			_rect(img, cx - 2, cy - 2, 4, 5, DARK)
			_px(img, cx - 2, cy - 2, Color(0, 0, 0, 0))
			_px(img, cx + 1, cy - 2, Color(0, 0, 0, 0))
			return
		"cansado":
			_rect(img, cx - 3, cy, 6, 2, DARK.lightened(0.15))
			return
		"sorrindo":
			_rect(img, x0 + 1, cy, mw - 2, 1, line)
			_px(img, x0, cy - 1, line)
			_px(img, x0 + mw - 1, cy - 1, line)
			_rect(img, x0 + 2, cy + 1, mw - 4, 1, shadow)
		"confiante":
			_rect(img, x0, cy, mw - 1, 1, line)
			_px(img, x0 + mw - 1, cy - 1, line)
		"bravo", "triste":
			_rect(img, x0 + 1, cy, mw - 2, 1, line.darkened(0.15))
			_px(img, x0, cy + 1, line)
			_px(img, x0 + mw - 1, cy + 1, line)
			if e == "triste":
				_px(img, x0 - 1, cy + 2, shadow)
				_px(img, x0 + mw, cy + 2, shadow)
		"pensativo":
			_rect(img, cx - 1, cy, 6, 1, line)
			_px(img, cx - 2, cy + 1, line)
		"serio", "determinado":
			_rect(img, x0 + 1, cy, mw - 2, 1, line.darkened(0.2))
			_rect(img, x0 + 2, cy + 1, mw - 4, 1, shadow)
		_:
			_rect(img, x0, cy, mw, 1, line)
	if t == "M04" and not e in ["sorrindo"]:
		_rect(img, x0 + 2, cy + 1, mw - 4, 1, lip.lightened(0.08))

## ---------- desenho do corpo (caixas de frente) ----------

static func _role_colors(look: Dictionary, kit: Dictionary) -> Dictionary:
	var c := PlayerLook.colors(look)
	var k := kit
	var shirt: Color = k.get("shirt", Color("#c4182c"))
	var shorts: Color = k.get("shorts", Color("#f2f2f2"))
	return {"skin": c.skin, "hair": c.hair, "hair_hi": c.hair_hi, "beard": c.beard, "acc": c.acc,
		"boots": c.boots, "boots2": c.boots2, "shirt": shirt, "shirt2": k.get("shirt2", shorts), "shorts": shorts,
		"socks": k.get("socks", shirt), "gloves": k.get("gloves", Color("#f2f2f2")), "eyes": DARK,
		"sock_band": PlayerLook.sock_band_color(shirt, k.get("shirt2", shorts), k.get("socks", shirt))}

## Desenha as peças (projeção de frente). area = retângulo do mundo (metros) que vira a imagem.
## Devolve a imagem e onde ficou a frente da cabeça (para colar o rosto).
static func _paint(look: Dictionary, kit: Dictionary, area: Rect2, W: int, H: int, bg: Variant, expr: String, outline_white: bool) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	if bg is Color: img.fill(bg)
	else: img.fill(Color(0, 0, 0, 0))
	var rest := PlayerLook.rest_positions(look)
	var cols := _role_colors(look, kit)
	var sc := float(PlayerLook.dims(look).scale)
	var boxes: Array = []
	var i := 0
	var head_rect := Rect2i()
	for p in PlayerLook.parts(look, false):
		var c3: Vector3 = (rest[p[0]] as Vector3) + (p[3] as Vector3)
		var s3: Vector3 = p[2]
		c3 *= sc
		s3 *= sc
		var x0 := int(round((c3.x - s3.x * 0.5 - area.position.x) * PX))
		var x1 := int(round((c3.x + s3.x * 0.5 - area.position.x) * PX))
		var y0 := int(round((area.position.y + area.size.y - (c3.y + s3.y * 0.5)) * PX))
		var y1 := int(round((area.position.y + area.size.y - (c3.y - s3.y * 0.5)) * PX))
		var r := Rect2i(x0, y0, maxi(1, x1 - x0), maxi(1, y1 - y0))
		boxes.append([c3.z - s3.z * 0.5, i, r, String(p[1])])
		if p[0] == "head" and p[1] == "skin" and s3.y > 0.2: head_rect = r
		i += 1
	boxes.sort_custom(func(a, b): return a[0] > b[0] if not is_equal_approx(a[0], b[0]) else a[1] < b[1])
	# contorno: primeiro todas as caixas um pouco maiores (branco e escuro), depois as caixas de verdade
	if outline_white:
		for b in boxes: _rect(img, b[2].position.x - 3, b[2].position.y - 3, b[2].size.x + 6, b[2].size.y + 6, Color("#f4f0ea"))
	for b in boxes: _rect(img, b[2].position.x - 1, b[2].position.y - 1, b[2].size.x + 2, b[2].size.y + 2, DARK)
	var face_done := false
	for b in boxes:
		var role: String = b[3]
		var c: Color = cols.get(role, Color.MAGENTA)
		var r: Rect2i = b[2]
		_shade_box(img, r, c)
		if r == head_rect and not face_done:
			face_done = true
			var fl := face_layer(look, expr)
			if sc != 1.0 or fl.get_width() != r.size.x or fl.get_height() != r.size.y:
				fl.resize(r.size.x, r.size.y, Image.INTERPOLATE_NEAREST)
			img.blend_rect(fl, Rect2i(0, 0, fl.get_width(), fl.get_height()), r.position)
	return img

## Caixa com luz de cima/esquerda e sombra embaixo/direita (aspecto de bloco).
static func _shade_box(img: Image, r: Rect2i, c: Color) -> void:
	_rect(img, r.position.x, r.position.y, r.size.x, r.size.y, c)
	if r.size.x < 3 or r.size.y < 3: return
	_rect(img, r.position.x, r.position.y, r.size.x, 1, c.lightened(0.16))
	_rect(img, r.position.x, r.position.y + 1, 1, r.size.y - 1, c.lightened(0.07))
	_rect(img, r.position.x + r.size.x - 2, r.position.y + 1, 2, r.size.y - 1, c.darkened(0.14))
	_rect(img, r.position.x, r.position.y + r.size.y - 1, r.size.x, 1, c.darkened(0.22))

static func _bg(img: Image, top: Color, bottom: Color) -> void:
	var H := img.get_height()
	var W := img.get_width()
	for y in H:
		var t := float(y) / float(maxi(1, H - 1))
		img.fill_rect(Rect2i(0, y, W, 1), top.lerp(bottom, t))
	# faixas diagonais discretas (estilo das artes do jogo)
	for k in 3:
		var x0 := int(W * (0.55 + k * 0.16))
		for y in H:
			var xx := x0 - y / 2
			_rect(img, xx, y, 3, 1, Color(1, 1, 1, 0.035))

static func _up(img: Image, k: int) -> ImageTexture:
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

## Rosto (busto) com a expressão pedida. Proporção das artes antigas (315 x 378).
static func face(look: Dictionary, expr: String = "normal", kit: Dictionary = {}) -> Texture2D:
	var e := expr_of(expr)
	var k := _key(look, "face", e + str(kit.get("shirt", "")))
	var t := _cached(k)
	if t: return t
	return _store(k, _up(_face_img(look, e, kit), 4))

## Miniatura pequena (sem ampliar e sem cache): botões do editor.
static func icon(look: Dictionary) -> Texture2D:
	return ImageTexture.create_from_image(_face_img(look, String(look.get("expr", "confiante")), {}))

static func _face_img(look: Dictionary, e: String, kit: Dictionary) -> Image:
	var rest := PlayerLook.rest_positions(look)
	var sc := float(PlayerLook.dims(look).scale)
	var hc: Vector3 = ((rest.head as Vector3) + Vector3(0, 0.23, 0)) * sc   # inclui cabelos altos
	var area := Rect2(hc.x - 0.2, hc.y - 0.31, 0.4, 0.48)
	var img := Image.create(80, 96, false, Image.FORMAT_RGBA8)
	_bg(img, Color("#3a0d14"), Color("#12070a"))
	var fig := _paint(look, _kit_or_default(kit, look), area, 80, 96, null, e, false)
	img.blend_rect(fig, Rect2i(0, 0, 80, 96), Vector2i.ZERO)
	return img

## Retrato largo (cartão do jogador). Proporção da arte antiga (428 x 392).
static func portrait(look: Dictionary, kit: Dictionary = {}) -> Texture2D:
	var k := _key(look, "ret", str(kit.get("shirt", "")))
	var t := _cached(k)
	if t: return t
	var rest := PlayerLook.rest_positions(look)
	var sc := float(PlayerLook.dims(look).scale)
	var hc: Vector3 = ((rest.head as Vector3) + Vector3(0, 0.22, 0)) * sc
	var area := Rect2(hc.x - 0.275, hc.y - 0.33, 0.55, 0.5)
	var img := Image.create(110, 100, false, Image.FORMAT_RGBA8)
	_bg(img, Color("#4a1018"), Color("#14080b"))
	var fig := _paint(look, _kit_or_default(kit, look), area, 110, 100, null, String(look.get("expr", "confiante")), false)
	img.blend_rect(fig, Rect2i(0, 0, 110, 100), Vector2i.ZERO)
	return _store(k, _up(img, 4))

## Corpo inteiro de frente, fundo transparente com contorno (como o corpo.webp antigo).
static func body(look: Dictionary, kit: Dictionary = {}) -> Texture2D:
	var k := _key(look, "corpo", str(kit.get("shirt", "")) + str(kit.get("shorts", "")))
	var t := _cached(k)
	if t: return t
	var sc := float(PlayerLook.dims(look).scale)
	var hgt := 2.0 * sc + 0.06
	var area := Rect2(-0.42, -0.03, 0.84, hgt)
	var W := int(round(area.size.x * PX))
	var H := int(round(area.size.y * PX))
	var img := _paint(look, _kit_or_default(kit, look), area, W, H, null, String(look.get("expr", "confiante")), true)
	img = _trim_top(img)
	return _store(k, _up(img, 2))

## Corta o espaço vazio acima da cabeça (o corpo fica encostado em cima, como a arte antiga).
static func _trim_top(img: Image) -> Image:
	var used := img.get_used_rect()
	if used.size.y <= 0: return img
	var y0 := maxi(0, used.position.y - 2)
	return img.get_region(Rect2i(0, y0, img.get_width(), img.get_height() - y0))

static func _kit_or_default(kit: Dictionary, look: Dictionary) -> Dictionary:
	if not kit.is_empty(): return kit
	return PlayerLook.preview_kit(look, _club_cols(), 10)

static func _club_cols() -> Array:
	if GameManager.has_career():
		return Data.team_colors(String(GameManager.s.get("club", "")))
	return []

## Uniforme do clube atual da carreira (o 2D segue o clube, como o 3D).
static func career_kit(look: Dictionary) -> Dictionary:
	var num := int(GameManager.s.get("num", 10)) if GameManager.has_career() else 10
	return PlayerLook.preview_kit(look, _club_cols(), num)
