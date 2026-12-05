class_name CrestArt
extends RefCounted
## Escudos GENÉRICOS do universo do jogo para os clubes do Banco Mundial (v19.1).
## Nada de escudo oficial: cada clube ganha, pelo próprio ID, um formato (6), um desenho de campo
## (liso, listras, faixa, diagonal, quartos), um emblema (10) e duas cores — sempre os mesmos para
## o mesmo clube, diferentes entre clubes. Desenhado por código (supersample 2x) e guardado em cache.

static var _cache: Dictionary = {}

static func texture(id: String, size: int = 64) -> Texture2D:
	var key := "%s@%d" % [id, size]
	if _cache.has(key): return _cache[key]
	var a := WorldDB.assets(id)
	var cr: Dictionary = a.get("crest", {"shape": absi(id.hash()) % 6, "emblem": absi(id.hash() >> 3) % 10, "c1": "#1f4fb5", "c2": "#ffffff"})
	var tex := ImageTexture.create_from_image(render(int(cr.shape), int(cr.emblem), Color(String(cr.c1)), Color(String(cr.c2)), size))
	if _cache.size() > 160: _cache.clear()
	_cache[key] = tex
	return tex

static func cached() -> int: return _cache.size()

## Campo do escudo (coordenadas -1..1, y para baixo).
static func _inside(shape: int, u: float, v: float, k: float = 1.0) -> bool:
	u /= k
	v /= k
	match shape:
		0:   # clássico: topo reto, base arredondada em ponta suave
			if v < -0.86 or absf(u) > 0.8: return false
			if v <= 0.05: return true
			var t := (v - 0.05) / 0.88
			return t <= 1.0 and absf(u) <= 0.8 * sqrt(maxf(0.0, 1.0 - t * t)) * (1.0 - 0.25 * t)
		1:   # redondo
			return u * u + v * v <= 0.86 * 0.86
		2:   # bico (heater)
			if v < -0.86 or absf(u) > 0.8: return false
			if v <= -0.1: return true
			var t2 := (v + 0.1) / 1.0
			return t2 <= 1.0 and absf(u) <= 0.8 * (1.0 - pow(t2, 1.7))
		3:   # quadrado arredondado
			var du := maxf(absf(u) - 0.58, 0.0)
			var dv := maxf(absf(v) - 0.62, 0.0)
			return du * du + dv * dv <= 0.22 * 0.22
		4:   # hexágono
			return absf(u) <= 0.74 and absf(v) + absf(u) * 0.55 <= 0.9
		_:   # topo com recorte (flâmula)
			if absf(u) > 0.78: return false
			var top := -0.86 + 0.14 * (1.0 - absf(u) / 0.78)
			if v < top: return false
			if v <= 0.1: return true
			var t3 := (v - 0.1) / 0.84
			return t3 <= 1.0 and absf(u) <= 0.78 * (1.0 - t3)

## Desenho do campo: 0 liso, 1 listras, 2 faixa horizontal, 3 diagonal, 4 quartos.
static func _field(layout: int, u: float, v: float) -> bool:
	match layout:
		1: return int(floor((u + 1.0) / 0.32)) % 2 == 1
		2: return absf(v + 0.05) < 0.2
		3: return u + v > 0.0
		4: return (u > 0.0) != (v > 0.0)
		_: return false

static func _star(n: int, r0: float, r1: float, rot: float = -PI / 2) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n * 2:
		var r := r0 if i % 2 == 0 else r1
		var a := rot + i * PI / n
		p.append(Vector2(cos(a), sin(a)) * r)
	return p

static func _emblem_poly(e: int) -> Array:
	match e:
		0: return [_star(5, 0.3, 0.13)]
		1: return [_star(6, 0.26, 0.26, 0.0)]   # bola (hexágono preenchido + miolo)
		2: return [PackedVector2Array([Vector2(-0.07, -0.3), Vector2(0.07, -0.3), Vector2(0.07, -0.07), Vector2(0.3, -0.07), Vector2(0.3, 0.07),
				Vector2(0.07, 0.07), Vector2(0.07, 0.3), Vector2(-0.07, 0.3), Vector2(-0.07, 0.07), Vector2(-0.3, 0.07), Vector2(-0.3, -0.07), Vector2(-0.07, -0.07)])]
		3: return [PackedVector2Array([Vector2(0, -0.32), Vector2(0.24, 0), Vector2(0, 0.32), Vector2(-0.24, 0)])]
		4: return [PackedVector2Array([Vector2(-0.3, -0.05), Vector2(0, -0.28), Vector2(0.3, -0.05), Vector2(0.3, 0.1), Vector2(0, -0.12), Vector2(-0.3, 0.1)]),
				PackedVector2Array([Vector2(-0.3, 0.12), Vector2(0, -0.1), Vector2(0.3, 0.12), Vector2(0.3, 0.27), Vector2(0, 0.06), Vector2(-0.3, 0.27)])]
		5: return [PackedVector2Array([Vector2(-0.3, 0.2), Vector2(-0.3, -0.22), Vector2(-0.15, -0.04), Vector2(0, -0.28), Vector2(0.15, -0.04), Vector2(0.3, -0.22), Vector2(0.3, 0.2)])]   # coroa
		6: return [PackedVector2Array([Vector2(0.06, -0.32), Vector2(-0.18, 0.04), Vector2(-0.01, 0.04), Vector2(-0.08, 0.32), Vector2(0.18, -0.06), Vector2(0.01, -0.06)])]   # raio
		7: return [PackedVector2Array([Vector2(-0.24, 0.28), Vector2(-0.24, -0.16), Vector2(-0.24, -0.3), Vector2(-0.12, -0.3), Vector2(-0.12, -0.2), Vector2(-0.04, -0.2),
				Vector2(-0.04, -0.3), Vector2(0.04, -0.3), Vector2(0.04, -0.2), Vector2(0.12, -0.2), Vector2(0.12, -0.3), Vector2(0.24, -0.3), Vector2(0.24, 0.28)])]   # torre
		8: return [PackedVector2Array([Vector2(0, -0.3), Vector2(0.28, 0.24), Vector2(-0.28, 0.24)])]   # triângulo
		_: return [_star(4, 0.32, 0.1, 0.0)]   # estrela-guia
	return []

static func render(shape: int, emblem: int, c1: Color, c2: Color, size: int = 64) -> Image:
	var n := size * 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var layout := (shape + emblem) % 5
	var rim := Color(0.07, 0.06, 0.07) if c1.get_luminance() > 0.35 else Color(0.85, 0.7, 0.3)
	var badge := c2 if absf(c2.get_luminance() - c1.get_luminance()) > 0.2 else Color.WHITE
	var emb_col := c1 if absf(c1.get_luminance() - badge.get_luminance()) > 0.25 else Color(0.08, 0.08, 0.1)
	var polys := _emblem_poly(emblem)
	var light := Vector2(-0.5, -0.7).normalized()
	for y in n:
		var v := (y + 0.5) / n * 2.0 - 1.0
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			if not _inside(shape, u, v): continue
			var col: Color
			if not _inside(shape, u, v, 0.87):
				col = rim
			else:
				col = c2 if _field(layout, u, v) else c1
				var bu := u
				var bv := v + 0.02
				if bu * bu + bv * bv <= 0.38 * 0.38:
					col = badge
					if bu * bu + bv * bv >= 0.34 * 0.34:
						col = rim
					else:
						var pt := Vector2(bu, bv)
						for poly in polys:
							if Geometry2D.is_point_in_polygon(pt, poly):
								col = emb_col
								break
						if emblem == 1 and pt.length() < 0.1: col = badge
				# brilho suave de cima para baixo (volume)
				col = col.lightened(maxf(0.0, Vector2(u, v).dot(light)) * 0.12).darkened(maxf(0.0, v) * 0.12)
			img.set_pixel(x, y, col)
	img.resize(size, size, Image.INTERPOLATE_BILINEAR)
	return img
