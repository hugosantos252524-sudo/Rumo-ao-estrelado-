class_name PlayerLook
extends RefCounted
## v22.9 (Player Creator 2.0): aparência do jogador criado pelo dono da carreira.
##
## Uma única fonte de dados ("look", dentro da carreira em s.look) alimenta tudo:
##  - o boneco 3D (P3DRig.apply_look): cabelo, rosto, barba, corpo, uniforme, chuteira, acessórios;
##  - a arte 2D (AvatarArt): rosto com expressões, corpo inteiro e retrato, desenhados a partir das
##    mesmas caixas do 3D (projeção de frente), então o 2D e o 3D nunca ficam diferentes;
##  - o sprite animado das partidas 2D (HeroAnim): cor da pele e do cabelo.
## A aparência NÃO mexe em atributos esportivos (é só visual).
## Guarda só IDs estáveis, cores em texto e números: nada de nó, recurso ou caminho do computador.
## Carreiras antigas não têm s.look e continuam com o herói delas (nada muda nelas).

const ID := "PC"                       # s.hero das carreiras criadas no editor novo
const LIB := "res://data/players/creator_library.json"
const VERSION := 1
const EXPRS := ["normal", "sorrindo", "confiante", "serio", "determinado", "bravo"]
const MAX_ACC := 4

static var _lib: Dictionary = {}

static func lib() -> Dictionary:
	if _lib.is_empty() and FileAccess.file_exists(LIB):
		var j = JSON.parse_string(FileAccess.get_file_as_string(LIB))
		if j is Dictionary: _lib = j
	return _lib

## Lista de itens de uma categoria da biblioteca ("cabelos", "barbas", "rostos", ...).
static func items(cat: String) -> Array:
	var v = lib().get(cat, [])
	return v if v is Array else []

static func item(cat: String, id: String) -> Dictionary:
	for it in items(cat):
		if it is Dictionary and String(it.get("id", "")) == id: return it
	return {}

static func ids(cat: String) -> Array:
	var out: Array = []
	for it in items(cat):
		if it is Dictionary: out.append(String(it.id))
	return out

static func palette(cat: String) -> Array:
	return items(cat)

## Aparência padrão (a mesma de um jogador sem nada escolhido).
static func defaults() -> Dictionary:
	return {
		"v": VERSION,
		"hair": "H02", "hair_col": "#2b1a12", "hi": "",
		"face": "F01", "eyes": "E01", "eye_col": "#2a1a12", "brows": "B01", "mouth": "M01", "nose": "N01", "marks": "MK00", "expr": "confiante",
		"beard": "BD00", "beard_col": "",
		"skin": "#d39668",
		"body": "atletico", "alt": 0.5, "ombros": 0.5, "musc": 0.5, "pernas": 0.5,
		"kit": "classico", "kit_c1": "#c4182c", "kit_c2": "#f2f2f2", "mangas": "curta",
		"boots": "BT01", "boots_c1": "#16161a", "boots_c2": "#f2f2f2",
		"acc": [], "acc_col": "#f2f2f2",
	}

static func _color_ok(v: Variant) -> bool:
	return v is String and (v as String).begins_with("#") and Color.html_is_valid(v)

static func _pick_id(cat: String, v: Variant, fallback: String) -> String:
	var s := String(v) if v != null else ""
	return s if not item(cat, s).is_empty() else fallback

## Completa campos que faltam, troca IDs/cores inválidos pelo padrão e aplica as regras de
## compatibilidade dos acessórios. Sempre devolve um dicionário novo e válido.
static func sanitize(look: Variant) -> Dictionary:
	var d := defaults()
	var src: Dictionary = look if look is Dictionary else {}
	var o := d.duplicate(true)
	o.hair = _pick_id("cabelos", src.get("hair"), d.hair)
	o.face = _pick_id("rostos", src.get("face"), d.face)
	o.eyes = _pick_id("olhos", src.get("eyes"), d.eyes)
	o.brows = _pick_id("sobrancelhas", src.get("brows"), d.brows)
	o.mouth = _pick_id("bocas", src.get("mouth"), d.mouth)
	o.nose = _pick_id("narizes", src.get("nose"), d.nose)
	o.marks = _pick_id("marcas", src.get("marks"), d.marks)
	o.beard = _pick_id("barbas", src.get("beard"), d.beard)
	o.kit = _pick_id("uniformes", src.get("kit"), d.kit)
	o.mangas = _pick_id("mangas", src.get("mangas"), d.mangas)
	o.boots = _pick_id("chuteiras", src.get("boots"), d.boots)
	o.expr = String(src.get("expr", d.expr)) if String(src.get("expr", "")) in EXPRS else d.expr
	var bt := String(src.get("body", d.body))
	o.body = bt if not _biotype(bt).is_empty() else d.body
	for k in ["hair_col", "eye_col", "skin", "kit_c1", "kit_c2", "boots_c1", "boots_c2", "acc_col"]:
		if _color_ok(src.get(k)): o[k] = String(src[k])
	for k in ["hi", "beard_col"]:   # vazio = sem mechas / barba da cor do cabelo
		var v = src.get(k, "")
		o[k] = String(v) if _color_ok(v) else ""
	for k in ["alt", "ombros", "musc", "pernas"]:
		var v = src.get(k, d[k])
		o[k] = clampf(float(v), 0.0, 1.0) if (v is float or v is int) else float(d[k])
	var acc: Array = []
	var valid := ids("acessorios")
	if src.get("acc") is Array:
		for a in src.acc:
			var sa := String(a)
			if sa in valid and not sa in acc and acc.size() < MAX_ACC: acc.append(sa)
	o.acc = acc
	_apply_compat(o)
	return o

## Regras de compatibilidade (biblioteca: compat.nao_cabelo / nao_acessorio / nao_mangas).
## Devolve a lista de acessórios removidos (o editor avisa o jogador).
static func _apply_compat(o: Dictionary) -> Array:
	# o primeiro escolhido fica; o que vier depois e não combinar sai
	var removed: Array = []
	var all: Array = (o.acc as Array).duplicate()
	o.acc = []
	for a in all:
		if conflict(o, String(a)) == "": (o.acc as Array).append(a)
		else: removed.append(a)
	return removed

## Motivo de o acessório não combinar com o resto ("" = combina).
static func conflict(o: Dictionary, acc_id: String) -> String:
	var c: Dictionary = item("acessorios", acc_id).get("compat", {})
	if String(o.get("hair", "")) in (c.get("nao_cabelo", []) as Array):
		return "não combina com o cabelo %s" % String(item("cabelos", String(o.hair)).get("nome", ""))
	if String(o.get("mangas", "")) in (c.get("nao_mangas", []) as Array):
		return "não combina com manga longa"
	for other in (o.get("acc", []) as Array):
		if String(other) in (c.get("nao_acessorio", []) as Array):
			return "não combina com %s" % String(item("acessorios", String(other)).get("nome", ""))
		var c2: Dictionary = item("acessorios", String(other)).get("compat", {})
		if acc_id in (c2.get("nao_acessorio", []) as Array):
			return "não combina com %s" % String(item("acessorios", String(other)).get("nome", ""))
	return ""

static func _biotype(id: String) -> Dictionary:
	for b in items("biotipos"):
		if String(b.get("id", "")) == id: return b
	return {}

## Altura e peso só para exibição (não entram em nenhuma conta do jogo).
static func height_cm(look: Dictionary) -> int:
	return int(round(165.0 + float(look.get("alt", 0.5)) * 35.0))

static func weight_kg(look: Dictionary) -> int:
	var h := height_cm(look)
	var b := _biotype(String(look.get("body", "atletico")))
	return int(round(float(h) - 108.0 + float(b.get("kg", 0)) + (float(look.get("musc", 0.5)) - 0.5) * 8.0))

## Medidas do boneco (multiplicadores sobre o boneco padrão). Sem look = tudo 1 (boneco antigo).
static func dims(look: Dictionary) -> Dictionary:
	if look.is_empty():
		return {"w": 1.0, "limb": 1.0, "waist": 1.0, "sh": 1.0, "leg": 1.0, "hw": 0.26, "hh": 0.28, "scale": 1.0}
	var b := _biotype(String(look.get("body", "atletico")))
	var musc := float(look.get("musc", 0.5)) - 0.5
	var f: Array = item("rostos", String(look.get("face", "F01"))).get("res", [0.26, 0.28])
	return {
		"w": float(b.get("w", 1.0)) * (1.0 + musc * 0.1),
		"limb": float(b.get("limb", 1.0)) * (1.0 + musc * 0.16),
		"waist": float(b.get("waist", 1.0)),
		"sh": 1.0 + (float(look.get("ombros", 0.5)) - 0.5) * 0.14 + (float(b.get("w", 1.0)) - 1.0) * 0.6,
		"leg": float(b.get("limb", 1.0)) * (1.0 + (float(look.get("pernas", 0.5)) - 0.5) * 0.24),
		"hw": float(f[0]), "hh": float(f[1]),
		"scale": float(height_cm(look)) / 183.0,
	}

## Cores derivadas do look (o boneco usa para pele, cabelo, barba, acessórios, chuteira).
static func colors(look: Dictionary) -> Dictionary:
	var hc := String(look.get("hair_col", "#2b1a12"))
	var bc := String(look.get("beard_col", ""))
	return {
		"skin": Color(String(look.get("skin", "#d39668"))), "hair": Color(hc),
		"hair_hi": Color(String(look.hi)) if String(look.get("hi", "")) != "" else Color(hc),
		"beard": Color(bc) if bc != "" else Color(hc).darkened(0.08),
		"acc": Color(String(look.get("acc_col", "#f2f2f2"))),
		"boots": Color(String(look.get("boots_c1", "#16161a"))), "boots2": Color(String(look.get("boots_c2", "#f2f2f2"))),
		"eye": Color(String(look.get("eye_col", "#2a1a12"))),
	}

## Caixas do cabelo e da barba já ajustadas ao formato do rosto (cabeça mais larga/alta).
## Cada caixa: [tamanho Vector3, posição Vector3] no espaço da articulação "head".
static func head_boxes(look: Dictionary, cat: String, id: String) -> Array:
	var d := dims(look)
	var sx := float(d.hw) / 0.26
	var dy := (0.03 + float(d.hh)) - 0.31     # topo da cabeça subiu/desceu
	var out: Array = []
	for r in (item(cat, id).get("res", []) as Array):
		var a: Array = r
		var size := Vector3(float(a[0]) * sx, float(a[1]), float(a[2]))
		var pos := Vector3(float(a[3]) * sx, float(a[4]), float(a[5]))
		if cat == "cabelos": pos.y += dy
		elif cat == "barbas": pos.y += dy * 0.2
		out.append([size, pos])
	return out

## Mechas: duas faixas finas na peça de cima do penteado (no 3D e no 2D, iguais).
static func highlight_boxes(look: Dictionary) -> Array:
	if String(look.get("hi", "")) == "": return []
	var hb := head_boxes(look, "cabelos", String(look.get("hair", "")))
	if hb.is_empty(): return []
	var s0: Vector3 = hb[0][0]
	var p0: Vector3 = hb[0][1]
	var out: Array = []
	for fx in [-0.22, 0.2]:
		out.append([Vector3(0.026, s0.y + 0.006, s0.z * 0.92), p0 + Vector3(s0.x * fx, 0.002, 0)])
	return out

## Esqueleto: articulação -> [pai, posição em relação ao pai]. Sem look = esqueleto antigo.
const PARENT := {"hips": "", "spine": "hips", "head": "spine", "arm_l": "spine", "arm_r": "spine",
	"fore_l": "arm_l", "fore_r": "arm_r", "hand_l": "fore_l", "hand_r": "fore_r",
	"leg_l": "hips", "leg_r": "hips", "shin_l": "leg_l", "shin_r": "leg_r"}
static func joint_offsets(look: Dictionary) -> Dictionary:
	var d := dims(look)
	var ax := 0.28 * float(d.sh)
	var lx := 0.11 * (1.0 if look.is_empty() else float(d.waist))
	return {"hips": Vector3(0, 0.93, 0), "spine": Vector3(0, 0.1, 0), "head": Vector3(0, 0.5, 0),
		"arm_l": Vector3(-ax, 0.42, 0), "arm_r": Vector3(ax, 0.42, 0), "fore_l": Vector3(0, -0.3, 0), "fore_r": Vector3(0, -0.3, 0),
		"hand_l": Vector3(0, -0.29, 0), "hand_r": Vector3(0, -0.29, 0), "leg_l": Vector3(-lx, -0.1, 0), "leg_r": Vector3(lx, -0.1, 0),
		"shin_l": Vector3(0, -0.42, 0), "shin_r": Vector3(0, -0.42, 0)}

## Posição de cada articulação em pé, parado (para o desenho 2D de frente).
static func rest_positions(look: Dictionary) -> Dictionary:
	var off := joint_offsets(look)
	var out := {}
	for jn in ["hips", "spine", "head", "arm_l", "arm_r", "fore_l", "fore_r", "hand_l", "hand_r", "leg_l", "leg_r", "shin_l", "shin_r"]:
		var p: String = PARENT[jn]
		out[jn] = (out[p] if p != "" else Vector3.ZERO) + (off[jn] as Vector3)
	return out

## Peças do corpo: [articulação, papel do material, tamanho, posição]. Sem look, devolve
## exatamente o boneco antigo (os laboratórios e testes continuam iguais).
static func parts(look: Dictionary, keeper: bool) -> Array:
	var d := dims(look)
	var custom := not look.is_empty()
	var w := float(d.w)
	var l := float(d.limb)
	var lg := float(d.leg)
	var P: Array = []
	P.append(["hips", "shorts", Vector3(0.4 * float(d.waist), 0.24, 0.25), Vector3(0, -0.03, 0)])
	P.append(["spine", "shirt", Vector3(0.36 * float(d.waist), 0.2, 0.22), Vector3(0, 0.08, 0)])
	P.append(["spine", "shirt", Vector3(0.44 * w, 0.3, 0.25), Vector3(0, 0.3, 0)])
	P.append(["head", "skin", Vector3(0.12, 0.08, 0.12), Vector3.ZERO])
	var hh := float(d.hh)
	P.append(["head", "skin", Vector3(float(d.hw), hh, 0.26), Vector3(0, 0.03 + hh * 0.5, 0)])
	if not custom:
		P.append(["head", "hair", Vector3(0.28, 0.09, 0.28), Vector3(0, 0.33, 0.01)])
		P.append(["head", "hair", Vector3(0.28, 0.16, 0.06), Vector3(0, 0.24, 0.12)])
		P.append(["head", "eyes", Vector3(0.05, 0.04, 0.02), Vector3(-0.06, 0.19, -0.13)])
		P.append(["head", "eyes", Vector3(0.05, 0.04, 0.02), Vector3(0.06, 0.19, -0.13)])
	else:
		for sx in [-1.0, 1.0]:   # orelhas
			P.append(["head", "skin", Vector3(0.03, 0.06, 0.05), Vector3(sx * (float(d.hw) * 0.5 + 0.012), 0.03 + hh * 0.52, 0.01)])
		for b in head_boxes(look, "cabelos", String(look.hair)): P.append(["head", "hair", b[0], b[1]])
		for b in highlight_boxes(look): P.append(["head", "hair_hi", b[0], b[1]])
		for b in head_boxes(look, "barbas", String(look.beard)): P.append(["head", "beard", b[0], b[1]])
	var acc: Array = look.get("acc", []) if custom else []
	var long_sleeve := custom and String(look.get("mangas", "curta")) == "longa"
	for side in ["l", "r"]:
		P.append(["arm_" + side, "shirt", Vector3(0.14 * l, 0.2, 0.14 * l), Vector3(0, -0.08, 0)])
		var up_role := "shirt" if (keeper or long_sleeve) else ("acc" if "mangas" in acc else "skin")
		P.append(["arm_" + side, up_role, Vector3(0.11 * l, 0.12, 0.11 * l), Vector3(0, -0.23, 0)])
		P.append(["fore_" + side, up_role, Vector3(0.1 * l, 0.24, 0.1 * l), Vector3(0, -0.11, 0)])
		var hs := 0.14 if keeper else 0.1
		var hand_role := "gloves" if keeper else ("acc" if "luvas" in acc else "skin")
		if keeper:
			# Fase 8: luva de goleiro maior (palma larga) com punho em outra cor e cotoveleira
			P.append(["hand_" + side, hand_role, Vector3(0.155, 0.17, 0.13), Vector3(0, -0.01, 0)])
			P.append(["fore_" + side, "gloves2", Vector3(0.118 * l, 0.06, 0.118 * l), Vector3(0, -0.2, 0)])
			P.append(["fore_" + side, "shirt2", Vector3(0.112 * l, 0.06, 0.112 * l), Vector3(0, -0.02, 0)])
		else:
			P.append(["hand_" + side, hand_role, Vector3(hs, hs, hs), Vector3.ZERO])
		if "munhequeira" in acc and not keeper:
			P.append(["fore_" + side, "acc", Vector3(0.112 * l, 0.06, 0.112 * l), Vector3(0, -0.2, 0)])
		P.append(["leg_" + side, "skin", Vector3(0.15 * lg, 0.36, 0.16 * lg), Vector3(0, -0.22, 0)])
		if "meias" in acc:
			P.append(["leg_" + side, "socks", Vector3(0.156 * lg, 0.1, 0.166 * lg), Vector3(0, -0.36, 0)])
		P.append(["shin_" + side, "socks", Vector3(0.14 * lg, 0.34, 0.14 * lg), Vector3(0, -0.18, 0)])
		if "tornozeleira" in acc:
			P.append(["shin_" + side, "acc", Vector3(0.148 * lg, 0.04, 0.148 * lg), Vector3(0, -0.3, 0)])
		P.append(["shin_" + side, "boots", Vector3(0.14, 0.09, 0.27), Vector3(0, -0.38, -0.05)])
		if custom: _boot_design(P, side, String(look.get("boots", "BT01")))
		if custom: _kit_sleeve(P, side, String(look.get("kit", "classico")), l, long_sleeve)
	_kit_trim(P, look, keeper, l, lg, long_sleeve)
	if keeper: P.append(["spine", "shirt2", Vector3(0.446 * w, 0.05, 0.254), Vector3(0, 0.36, 0)])   # Fase 8: faixa no peito do goleiro
	if custom:
		_kit_design(P, String(look.get("kit", "classico")), w, float(d.waist))
		if "faixa" in acc:
			P.append(["head", "acc", Vector3(float(d.hw) + 0.024, 0.034, 0.284), Vector3(0, 0.03 + hh - 0.035, 0)])
	return P

static func _boot_design(P: Array, side: String, id: String) -> void:
	var j := "shin_" + side
	match id:
		"BT02": P.append([j, "boots2", Vector3(0.146, 0.03, 0.16), Vector3(0, -0.37, -0.05)])
		"BT03": P.append([j, "boots2", Vector3(0.144, 0.092, 0.07), Vector3(0, -0.38, -0.155)])
		"BT04": P.append([j, "boots", Vector3(0.148, 0.08, 0.15), Vector3(0, -0.3, 0.0)])
		"BT05": P.append([j, "boots2", Vector3(0.144, 0.092, 0.13), Vector3(0, -0.38, 0.02)])
		"BT06": P.append([j, "boots2", Vector3(0.146, 0.025, 0.274), Vector3(0, -0.415, -0.05)])
		"BT07":
			P.append([j, "boots2", Vector3(0.146, 0.025, 0.06), Vector3(0, -0.36, -0.1)])
			P.append([j, "boots2", Vector3(0.146, 0.025, 0.06), Vector3(0, -0.385, -0.06)])
		"BT08": P.append([j, "boots2", Vector3(0.146, 0.012, 0.25), Vector3(0, -0.34, -0.05)])

## Visual Upgrade 2.0, Fase 3: acabamento do uniforme em todos os jogadores (companheiros e
## adversários também): gola, punho da manga curta e faixa no alto da meia, na segunda cor do
## uniforme. Os estilos que já têm gola ou punho próprios não ganham outro por cima.
## A faixa da meia tem papel próprio ("sock_band"): a cor é escolhida na hora de pintar
## (sock_band_color), para não sumir quando a meia já é da segunda cor.
static func _kit_trim(P: Array, look: Dictionary, keeper: bool, l: float, lg: float, long_sleeve: bool) -> void:
	var custom := not look.is_empty()
	var style := String(look.get("kit", "classico")) if custom else ""
	if not custom or style in ["listrado", "moderno"]:
		P.append(["spine", "shirt2", Vector3(0.15, 0.03, 0.256), Vector3(0, 0.436, 0)])
	var own_cuff := custom and (long_sleeve or style in ["classico", "personalizado", "moderno"])
	for side in ["l", "r"]:
		if not keeper and not own_cuff:
			P.append(["arm_" + side, "shirt2", Vector3(0.146 * l, 0.03, 0.146 * l), Vector3(0, -0.168, 0)])
		P.append(["shin_" + side, "sock_band", Vector3(0.146 * lg, 0.028, 0.146 * lg), Vector3(0, -0.03, 0)])

## Cor da faixa da meia: a segunda cor do uniforme, ou a da camisa quando a segunda é
## parecida demais com a meia.
static func sock_band_color(shirt: Color, shirt2: Color, socks: Color) -> Color:
	var d2 := absf(shirt2.get_luminance() - socks.get_luminance()) + Vector3(shirt2.r - socks.r, shirt2.g - socks.g, shirt2.b - socks.b).length()
	var d1 := absf(shirt.get_luminance() - socks.get_luminance()) + Vector3(shirt.r - socks.r, shirt.g - socks.g, shirt.b - socks.b).length()
	return shirt2 if d2 >= 0.35 or d2 >= d1 else shirt

static func _kit_sleeve(P: Array, side: String, style: String, l: float, long_sleeve: bool) -> void:
	if long_sleeve:
		P.append(["fore_" + side, "shirt2", Vector3(0.106 * l, 0.03, 0.106 * l), Vector3(0, -0.215, 0)])
		return
	if style in ["classico", "personalizado", "moderno"]:
		P.append(["arm_" + side, "shirt2", Vector3(0.146 * l, 0.035, 0.146 * l), Vector3(0, -0.165, 0)])

static func _kit_design(P: Array, style: String, w: float, waist: float) -> void:
	match style:
		"classico", "personalizado":
			P.append(["spine", "shirt2", Vector3(0.13, 0.045, 0.256), Vector3(0, 0.432, 0)])
		"moderno":
			P.append(["spine", "shirt2", Vector3(0.05, 0.3, 0.254), Vector3(-0.2 * w, 0.3, 0)])
			P.append(["spine", "shirt2", Vector3(0.05, 0.3, 0.254), Vector3(0.2 * w, 0.3, 0)])
			P.append(["hips", "shirt2", Vector3(0.405 * waist, 0.03, 0.254), Vector3(0, -0.14, 0)])
		"minimalista":
			P.append(["spine", "shirt2", Vector3(0.18, 0.025, 0.254), Vector3(0, 0.44, 0)])
		"listrado":
			for x in [-0.14, 0.0, 0.14]:
				P.append(["spine", "shirt2", Vector3(0.05, 0.3, 0.254), Vector3(x * w, 0.3, 0)])
				P.append(["spine", "shirt2", Vector3(0.05, 0.2, 0.224), Vector3(x * waist * 0.9, 0.08, 0)])

## Cores do uniforme no editor: estilo personalizado usa as cores escolhidas; os outros usam
## as cores do clube (dentro da carreira o uniforme sempre segue o clube).
static func preview_kit(look: Dictionary, club_cols: Array, number: int) -> Dictionary:
	var cols: Array = club_cols
	if String(look.get("kit", "")) == "personalizado" or cols.size() < 2:
		cols = [Color(String(look.get("kit_c1", "#c4182c"))), Color(String(look.get("kit_c2", "#f2f2f2")))]
	var k := Lance3D.kit_for(cols, number)
	k.shirt2 = k.shorts
	return k

## Gera uma aparência aleatória coerente (pele, cabelo e olhos combinando, jogador de 16 anos).
static func random(rng: RandomNumberGenerator) -> Dictionary:
	var L := lib()
	var o := defaults()
	var skins: Array = L.get("peles", ["#d39668"])
	var si := rng.randi_range(0, skins.size() - 1)
	o.skin = String(skins[si])
	var dark := float(si) / float(maxi(1, skins.size() - 1))      # 0 = clara, 1 = escura
	var hcols: Array = L.get("cores_cabelo", ["#2b1a12"])
	# naturais por tom de pele; cores fortes (azul, vermelho, verde, rosa) são raras
	var nat_dark := [0, 1, 2]
	var nat_all := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
	var pool: Array = nat_dark if dark > 0.55 else nat_all
	var hi_idx: int = int(pool[rng.randi_range(0, pool.size() - 1)])
	if rng.randf() < 0.05: hi_idx = rng.randi_range(12, mini(15, hcols.size() - 1))
	o.hair_col = String(hcols[clampi(hi_idx, 0, hcols.size() - 1)])
	o.hi = String(hcols[rng.randi_range(6, mini(15, hcols.size() - 1))]) if rng.randf() < 0.12 else ""
	var hairs := ids("cabelos")
	o.hair = String(hairs[rng.randi_range(0, hairs.size() - 1)])
	if o.hair == "H16" and rng.randf() < 0.7: o.hair = "H01"   # careca é raro aos 16
	if o.hair == "H16": o.hi = ""
	o.face = _rnd_id(rng, "rostos")
	o.eyes = _rnd_id(rng, "olhos")
	o.brows = _rnd_id(rng, "sobrancelhas")
	o.mouth = _rnd_id(rng, "bocas")
	o.nose = _rnd_id(rng, "narizes")
	o.marks = "MK00" if rng.randf() < 0.7 else _rnd_id(rng, "marcas")
	var ecols: Array = L.get("cores_olhos", ["#2a1a12"])
	o.eye_col = String(ecols[rng.randi_range(0, 1)] if (dark > 0.4 or rng.randf() < 0.6) else ecols[rng.randi_range(2, ecols.size() - 1)])
	o.expr = String(EXPRS[rng.randi_range(0, EXPRS.size() - 1)])
	o.beard = "BD00" if rng.randf() < 0.65 else _rnd_id(rng, "barbas")
	o.beard_col = ""
	var bt := rng.randf()
	o.body = "atletico" if bt < 0.45 else ("magro" if bt < 0.65 else ("normal" if bt < 0.85 else ("forte" if bt < 0.95 else "robusto")))
	o.alt = clampf(0.5 + rng.randfn(0.0, 0.18), 0.0, 1.0)
	o.ombros = clampf(0.5 + rng.randfn(0.0, 0.15), 0.0, 1.0)
	o.musc = clampf(0.5 + rng.randfn(0.0, 0.15), 0.0, 1.0)
	o.pernas = clampf(0.5 + rng.randfn(0.0, 0.15), 0.0, 1.0)
	var kits := ["classico", "moderno", "minimalista", "listrado"]
	o.kit = String(kits[rng.randi_range(0, kits.size() - 1)])
	o.mangas = "longa" if rng.randf() < 0.15 else "curta"
	o.boots = _rnd_id(rng, "chuteiras")
	var bc: Array = L.get("cores_chuteira", ["#16161a"])
	o.boots_c1 = String(bc[rng.randi_range(0, bc.size() - 1)])
	o.boots_c2 = String(bc[rng.randi_range(0, bc.size() - 1)])
	var ac: Array = L.get("cores_acessorio", ["#f2f2f2"])
	o.acc_col = String(ac[rng.randi_range(0, ac.size() - 1)])
	var acc_ids := ids("acessorios")
	var n := rng.randi_range(0, 2)
	for _i in n:
		var a := String(acc_ids[rng.randi_range(0, acc_ids.size() - 1)])
		if not a in o.acc and conflict(o, a) == "": (o.acc as Array).append(a)
	return sanitize(o)

static func _rnd_id(rng: RandomNumberGenerator, cat: String) -> String:
	var a := ids(cat)
	return String(a[rng.randi_range(0, a.size() - 1)]) if not a.is_empty() else ""

## Aparência aproximada de um herói antigo (M01..M05), usada só como ponto de partida do editor.
static func from_hero(hero_id: String) -> Dictionary:
	var o := defaults()
	var hc: Dictionary = HeroAnim.meta().get("heroes", {}).get(hero_id, {})
	var ref: Dictionary = HeroAnim.meta().get("ref", {})
	o.skin = String(hc.get("skin", "")) if String(hc.get("skin", "")) != "" else String(ref.get("skin", o.skin))
	o.hair_col = String(hc.get("hair", "")) if String(hc.get("hair", "")) != "" else String(ref.get("hair", o.hair_col))
	o.hair = {"M01": "H14", "M02": "H12", "M03": "H03", "M04": "H18", "M05": "H06"}.get(hero_id, "H02")
	return sanitize(o)

## A carreira usa o editor novo?
static func is_custom(s: Dictionary) -> bool:
	return String(s.get("hero", "")) == ID and s.get("look") is Dictionary

## Look da carreira atual ({} se for um herói antigo).
static func of_career() -> Dictionary:
	if not GameManager.has_career(): return {}
	var s: Dictionary = GameManager.s
	return s.look if is_custom(s) else {}

## Cores de pele e cabelo para o sprite 2D animado (HeroAnim) de quem usa o editor novo.
static func anim_colors(look: Dictionary) -> Dictionary:
	if look.is_empty(): return {}
	return {"skin": String(look.get("skin", "")), "hair": String(look.get("hair_col", ""))}

## Resumo curto para a tela final do editor e para o relatório.
static func summary(look: Dictionary) -> String:
	return "%s · %s · %d cm · %d kg" % [String(item("cabelos", String(look.get("hair", ""))).get("nome", "")),
		String(_biotype(String(look.get("body", ""))).get("nome", "")), height_cm(look), weight_kg(look)]
