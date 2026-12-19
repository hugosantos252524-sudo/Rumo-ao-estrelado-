class_name P3DRig
extends Node3D
## PIXEL 3D GOAL LAB: jogador 3D de teste, procedural (blocos low-poly presos em articulações).
##
## Contrato para trocar o modelo depois sem reescrever o laboratório:
##  - as animações só falam com as articulações de JOINTS (rotação) e com "hips" (posição);
##  - um modelo novo (GLB com rig) precisa ter nós ou ossos com esses nomes, ou um mapa em BONE_MAP;
##  - os pontos de contato (mãos, pé do chute) são lidos de hand_l, hand_r e foot_r.
## Frente do jogador = -Z (padrão do Godot). O goleiro é girado 180 graus pelo laboratório.
## O AnimationPlayer roda em modo MANUAL: o laboratório avança o tempo (câmera lenta e "pular cena"
## ficam exatos e nada depende de Engine.time_scale).

const JOINTS := ["spine", "head", "arm_l", "fore_l", "arm_r", "fore_r", "leg_l", "shin_l", "leg_r", "shin_r"]
const BONE_MAP := {}        # para um modelo com Skeleton3D: nome da articulação -> nome do osso
const HIPS_Y := 0.93

const KIT_DEFAULT := {"shirt": Color("#c4182c"), "shorts": Color("#f2f2f2"), "socks": Color("#c4182c"),
	"boots": Color("#16161a"), "skin": Color("#d9a27a"), "hair": Color("#2b1a12"), "num": Color("#ffffff"),
	"gloves": Color("#f2f2f2"), "number": "10"}

var j := {}                  # articulação -> Node3D ("hips" incluso)
var roles := {}              # papel do material -> Array[MeshInstance3D]
var ap: AnimationPlayer
var keeper := false
var kit := {}
var hand_l: Node3D
var hand_r: Node3D
var foot_r: Node3D
var shadow: MeshInstance3D
var number_lbl: Label3D
## v22.9 (Player Creator 2.0): aparência do jogador criado no editor ({} = boneco padrão)
var look: Dictionary = {}
var face_plate: MeshInstance3D
var expr := ""
var _look_key := ""
var _face_tex: Dictionary = {}
const LOOK_ROLES := ["skin", "hair", "hair_hi", "beard", "acc", "boots", "boots2"]

static func make(k: Dictionary, is_keeper := false) -> P3DRig:
	var r := P3DRig.new()
	r.keeper = is_keeper
	r.kit = KIT_DEFAULT.duplicate()
	r.kit.merge(k, true)
	r._build()
	return r

func _part(parent: Node3D, role: String, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	if not roles.has(role): roles[role] = []
	roles[role].append(mi)
	return mi

func _joint(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	j[nm] = n
	return n

func _build() -> void:
	name = "Goleiro" if keeper else "Atacante"
	var off := PlayerLook.joint_offsets(look)
	for jn in ["hips", "spine", "head", "arm_l", "fore_l", "leg_l", "shin_l", "arm_r", "fore_r", "leg_r", "shin_r"]:
		var par: String = PlayerLook.PARENT[jn]
		_joint(self if par == "" else j[par], jn, off[jn])
	for s in ["l", "r"]:
		var hand := Node3D.new()
		hand.name = "hand_" + s
		hand.position = off["hand_" + s]
		(j["fore_" + s] as Node3D).add_child(hand)
		if s == "l": hand_l = hand
		else: hand_r = hand
	foot_r = Node3D.new()
	foot_r.name = "foot_r"
	foot_r.position = Vector3(0, -0.38, -0.12)
	(j.shin_r as Node3D).add_child(foot_r)
	_build_parts()
	number_lbl = Label3D.new()
	number_lbl.text = String(kit.get("number", "10"))
	number_lbl.pixel_size = 0.011
	number_lbl.font_size = 24
	number_lbl.outline_size = 5      # Fase 3: contorno fino na cor da camisa escurecida, número legível de longe
	number_lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	number_lbl.shaded = false
	number_lbl.double_sided = false
	number_lbl.position = Vector3(0, 0.3, 0.13)
	(j.spine as Node3D).add_child(number_lbl)
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.7)
	shadow.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0, 0, 0, BLOB_ALPHA)
	sm.albedo_texture = P3DArt.blob_tex()
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.material_override = sm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	set_kit(kit)
	_build_anims()

## Peças em blocos (as mesmas caixas que o desenho 2D usa: PlayerLook.parts).
func _build_parts() -> void:
	var nodes := j.duplicate()
	nodes["hand_l"] = hand_l
	nodes["hand_r"] = hand_r
	for p in PlayerLook.parts(look, keeper):
		_part(nodes[p[0]], String(p[1]), p[2], p[3])
	if bool(kit.get("ref", false)):
		for p in REF_PARTS: _part(nodes[p[0]], String(p[1]), p[2], p[3])
	if not look.is_empty(): _build_face()

## Fase 8: árbitro (kit com "ref": true): distintivo no peito, bolso, relógio e apito no cordão.
const REF_PARTS := [["spine", "badge", Vector3(0.07, 0.06, 0.012), Vector3(-0.1, 0.36, -0.128)],
	["spine", "shirt2", Vector3(0.08, 0.012, 0.012), Vector3(0.1, 0.32, -0.128)],
	["spine", "shirt2", Vector3(0.012, 0.16, 0.012), Vector3(-0.03, 0.36, -0.13)],
	["spine", "eyes", Vector3(0.03, 0.025, 0.03), Vector3(-0.03, 0.27, -0.14)],
	["fore_l", "eyes", Vector3(0.108, 0.04, 0.108), Vector3(0, -0.2, 0)]]

## Rosto: placa na frente da cabeça com olhos, sobrancelhas, nariz e boca (mesma imagem do 2D).
func _build_face() -> void:
	var d := PlayerLook.dims(look)
	face_plate = MeshInstance3D.new()
	face_plate.name = "Rosto"
	var qm := QuadMesh.new()
	qm.size = Vector2(float(d.hw), float(d.hh))
	face_plate.mesh = qm
	face_plate.position = Vector3(0, 0.03 + float(d.hh) * 0.5, -0.1312)
	face_plate.rotation.y = PI
	face_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(j.head as Node3D).add_child(face_plate)
	set_expr(expr if expr != "" else String(look.get("expr", "confiante")))

## Veste o boneco com a aparência do editor (ou volta ao padrão com {}). Não recarrega a cena:
## só troca as peças; articulações, animações e posição continuam.
func apply_look(lk: Dictionary) -> void:
	var nl: Dictionary = PlayerLook.sanitize(lk) if not lk.is_empty() else {}
	var key := JSON.stringify(nl, "", true)
	if key == _look_key: return
	_look_key = key
	look = nl
	for role in roles:
		for mi in roles[role]:
			if is_instance_valid(mi):
				(mi as Node).get_parent().remove_child(mi)
				(mi as Node).free()
	roles.clear()
	if face_plate and is_instance_valid(face_plate):
		face_plate.get_parent().remove_child(face_plate)
		face_plate.free()
	face_plate = null
	_face_tex.clear()
	expr = ""
	var off := PlayerLook.joint_offsets(look)
	for jn in off:
		if jn == "hips": continue      # a altura do quadril é da animação
		var n: Node3D = j.get(jn, hand_l if jn == "hand_l" else (hand_r if jn == "hand_r" else null))
		if n: n.position = off[jn]
	_build_parts()
	scale = Vector3.ONE * float(PlayerLook.dims(look).scale)
	set_kit({})

## Expressão do rosto 3D (normal, sorrindo, confiante, serio, determinado, bravo, comemorando, triste...).
func set_expr(e: String) -> void:
	if face_plate == null or look.is_empty(): return
	var ee := AvatarArt.expr_of(e)
	if ee == expr: return
	expr = ee
	if not _face_tex.has(ee):
		_face_tex[ee] = ImageTexture.create_from_image(AvatarArt.face_layer(look, ee))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _face_tex[ee]
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.disable_receive_shadows = true
	face_plate.material_override = m

## Troca as cores do uniforme (camisa, calção, meias, chuteiras, luvas, número).
func set_kit(k: Dictionary) -> void:
	var kk := k
	if k.has("look"):
		kk = k.duplicate()
		kk.erase("look")       # a aparência só entra por apply_look (companheiros não herdam)
	kit.merge(kk, true)
	var lc: Dictionary = PlayerLook.colors(look) if not look.is_empty() else {}
	for role in roles:
		var c: Color
		match role:
			"eyes": c = Color("#1a1012")
			"shirt2": c = kit.get("shirt2", kit.get("shorts", Color.WHITE))
			"gloves2": c = kit.get("gloves2", (kit.get("gloves", Color.WHITE) as Color).darkened(0.45))
			"badge": c = kit.get("badge", Color("#ffd21f"))
			"sock_band": c = PlayerLook.sock_band_color(kit.get("shirt", Color.WHITE), kit.get("shirt2", kit.get("shorts", Color.WHITE)), kit.get("socks", kit.get("shirt", Color.WHITE)))
			_: c = lc[role] if (role in LOOK_ROLES and lc.has(role)) else kit.get(role, Color.MAGENTA)
		for mi in roles[role]:
			(mi as MeshInstance3D).material_override = P3DArt.block_mat(c)
	number_lbl.modulate = kit.get("num", Color.WHITE)
	var sc: Color = kit.get("shirt", Color("#c4182c"))
	number_lbl.outline_modulate = sc.darkened(0.6) if (kit.get("num", Color.WHITE) as Color).get_luminance() > 0.5 else sc.lightened(0.5)
	number_lbl.text = String(kit.get("number", "10"))

## v27.2: chave (na Viewport) em que o P3DWorld diz se o refletor faz sombra real.
const SUN_META := &"p3d_sun_shadows"
## Opacidade da mancha embaixo do pé: sozinha (sem sombra real) e como contato suave (com sombra real).
const BLOB_ALPHA := 0.75
const BLOB_ALPHA_SOFT := 0.32
var _blob_soft := false

## Passada pela velocidade real do corpo (m/s): parado, andando, correndo ou em disparada.
static func gait_for(speed: float) -> String:
	if speed < 0.25: return "idle"
	if speed < 2.8: return "caminha"
	if speed < 6.6: return "corrida"
	return "sprint"

func _process(_dt: float) -> void:
	# sombra sempre no chão, embaixo do quadril (mesmo no salto do goleiro)
	if shadow and j.has("hips"):
		var soft := bool(get_viewport().get_meta(SUN_META, false))
		if soft != _blob_soft:
			_blob_soft = soft
			var sm := shadow.material_override as StandardMaterial3D
			sm.albedo_color.a = BLOB_ALPHA_SOFT if soft else BLOB_ALPHA
			shadow.mesh.size = Vector2(0.7, 0.55) if soft else Vector2(0.9, 0.7)
		var hp: Vector3 = (j.hips as Node3D).global_position
		shadow.global_position = Vector3(hp.x, 0.012, hp.z)
		shadow.global_rotation = Vector3.ZERO
		var lift := clampf(hp.y - HIPS_Y, 0.0, 1.5)
		shadow.scale = Vector3.ONE * (1.0 - lift * 0.35)

## Avança a animação (o laboratório chama com o tempo já em câmera lenta, se for o caso).
## Visual Upgrade 2.0, Fase 7: nas passadas (GAIT) o relógio da animação anda pela distância que o
## corpo percorreu, não pelo tempo: o pé de apoio fica parado no chão em qualquer velocidade
## (inclusive em câmera lenta). Parado no lugar (vitrine, menu), a passada roda no tempo normal.
func step(dt: float) -> void:
	if not ap: return
	var gp := global_position if is_inside_tree() else position
	var adv := dt
	var g: Dictionary = GAIT.get(ap.current_animation, {})
	var d := Vector2(gp.x - _gait_last.x, gp.z - _gait_last.z).length() if _gait_have else 0.0
	if dt > 0.0: _gait_speed = d / dt
	if not g.is_empty() and _gait_have and dt > 0.0:
		if d / dt > 0.25:
			adv = minf(d / float(g.v), dt * 3.0) / maxf(ap.speed_scale, 0.01)
	_gait_last = gp
	_gait_have = true
	ap.advance(adv)

## Fase 7: passadas com o pé preso ao chão. v = velocidade em que a animação foi desenhada (m/s),
## duty = fração do ciclo com o pé no chão, drop/bob = quadril mais baixo e balanço, lift = altura do pé.
const GAIT := {
	"caminha": {"v": 1.5, "duty": 0.56, "drop": 0.085, "bob": 0.012, "lift": 0.09},
	"corrida": {"v": 5.6, "duty": 0.22, "drop": 0.1, "bob": 0.03, "lift": 0.26},
	"sprint": {"v": 7.6, "duty": 0.2, "drop": 0.12, "bob": 0.03, "lift": 0.32},
	"drible": {"v": 4.2, "duty": 0.24, "drop": 0.11, "bob": 0.025, "lift": 0.18},
}
## Ponto de apoio da chuteira, no espaço da canela (meio da sola).
const SOLE := Vector3(0, -0.425, -0.05)
## Altura da sola em pé, parado (a chuteira afunda 1,5 cm na grama).
const GROUND_Y := -0.015
## Animações paradas que ficam com os pés no chão (sem flutuar); "_air" nas poses marca um salto de verdade.
const GROUNDED := ["idle", "preparo", "comemora", "lamento", "aplaude", "taca", "taca_loop", "pula", "vitoria", "alonga", "pose", "giro", "espera",
	"cruza_bracos", "aponta", "aviao", "silencio", "danca", "cabeceio"]
## Fase 9: comemorações de gol disponíveis (a cena do gol escolhe uma pelo tipo de gol).
const CELEBRATIONS := ["comemora", "joelhos", "cruza_bracos", "aponta", "vitoria", "pula", "aviao", "silencio", "danca"]

## Escolhe a comemoração pelo jeito do gol (detalhe do lance) e por um sorteio do gerador da cena.
## Só muda a animação: placar e estatísticas continuam vindo do MatchEngine.
static func pick_celebration(detail: String, r: RandomNumberGenerator) -> String:
	var roll := r.randf()
	if detail.begins_with("NO ÂNGULO") and roll < 0.6: return "aponta"
	if detail.begins_with("RASTEIRO") and roll < 0.55: return "joelhos"
	if detail.begins_with("NA TRAVE") and roll < 0.5: return "cruza_bracos"
	return String(CELEBRATIONS[r.randi() % CELEBRATIONS.size()])
var _gait_last := Vector3.ZERO
var _gait_have := false
## Última velocidade medida do corpo (m/s); a mistura entre passadas usa este valor (abaixo).
var _gait_speed := 0.0

func play(n: String, blend := 0.12) -> void:
	if ap and ap.has_animation(n) and (ap.current_animation != n or not ap.is_playing()):
		# Fase 7: numa passada o tempo da animação anda com o deslocamento (step), então a mistura
		# é convertida para durar o mesmo tempo real; sem isso, devagar, ela se esticava por segundos
		# e a passada antiga (fora de ritmo) arrastava o pé.
		var g: Dictionary = GAIT.get(n, {})
		if not g.is_empty() and _gait_speed > 0.25:
			blend *= clampf(_gait_speed / float(g.v) / maxf(ap.speed_scale, 0.01), 0.05, 3.0)
		# de uma passada para outra (caminha → corrida...), a nova começa na mesma fase do ciclo:
		# o mesmo pé no chão no mesmo ponto; misturar fases diferentes fazia o pé correr e afundar
		var u := -1.0
		if not g.is_empty() and GAIT.has(ap.current_animation) and ap.current_animation_length > 0.0:
			u = fposmod(ap.current_animation_position / ap.current_animation_length, 1.0)
		ap.play(n, blend)
		if u >= 0.0:
			ap.seek(u * ap.get_animation(n).length, false)
		if not look.is_empty(): set_expr(String(ANIM_EXPR.get(n, look.get("expr", "confiante"))))

## v22.9: o rosto do jogador criado acompanha o momento (comemora sorrindo, lamenta triste...).
const ANIM_EXPR := {"comemora": "comemorando", "pula": "comemorando", "taca": "comemorando", "taca_loop": "comemorando",
	"vitoria": "comemorando", "joelhos": "comemorando", "aviao": "comemorando", "silencio": "confiante", "danca": "sorrindo", "aponta": "comemorando", "cruza_bracos": "confiante", "aplaude": "sorrindo", "lamento": "triste", "chute": "determinado", "sprint": "determinado",
	"drible": "determinado", "passe": "determinado", "bote": "determinado", "carrinho": "determinado", "queda": "bravo",
	"preparo": "determinado", "cabeceio": "determinado", "alonga": "serio", "pose": "confiante"}

## v25.4: ponto da testa no mundo (onde a bola encontra a cabeça no cabeceio).
func head_point() -> Vector3:
	var h: Node3D = j.get("head")
	if h == null: return global_position + Vector3(0, 1.75, 0)
	return h.global_position + h.global_transform.basis.y * 0.14 - global_transform.basis.z * 0.08

func current() -> String:
	return ap.current_animation if ap else ""

## --- poses e animações ---
## Pose: articulação -> Vector3 (euler em radianos). "_y"/"_z" deslocam o quadril.
## Convenções (frente = -Z): +x numa perna/braço = balança para a frente; -x na canela = dobra o joelho;
## braço esquerdo para fora = z negativo, direito = z positivo; tronco inclinado para a frente = x negativo.

static func mirror(p: Dictionary) -> Dictionary:
	var o := {}
	for k in p:
		var nk := String(k)
		if nk.ends_with("_l"): nk = nk.left(-2) + "_r"
		elif nk.ends_with("_r"): nk = nk.left(-2) + "_l"
		var v = p[k]
		if v is Vector3: v = Vector3(v.x, -v.y, -v.z)
		o[nk] = v
	return o

const P_IDLE := {"arm_l": Vector3(0, 0, -0.14), "arm_r": Vector3(0, 0, 0.14), "fore_l": Vector3(0.2, 0, 0), "fore_r": Vector3(0.2, 0, 0)}
const P_IDLE2 := {"arm_l": Vector3(0, 0, -0.2), "arm_r": Vector3(0, 0, 0.2), "fore_l": Vector3(0.25, 0, 0), "fore_r": Vector3(0.25, 0, 0), "_y": -0.015, "spine": Vector3(-0.03, 0, 0)}
const P_PREP := {"spine": Vector3(-0.28, 0, 0), "head": Vector3(0.2, 0, 0), "arm_l": Vector3(0.2, 0, -0.55), "arm_r": Vector3(0.1, 0, 0.5),
	"fore_l": Vector3(0.5, 0, 0), "fore_r": Vector3(0.5, 0, 0), "leg_l": Vector3(0.2, 0, -0.05), "shin_l": Vector3(-0.45, 0, 0),
	"leg_r": Vector3(-0.15, 0, 0.05), "shin_r": Vector3(-0.35, 0, 0), "_y": -0.07}
const P_PREP2 := {"spine": Vector3(-0.32, 0, 0), "head": Vector3(0.24, 0, 0), "arm_l": Vector3(0.25, 0, -0.62), "arm_r": Vector3(0.12, 0, 0.56),
	"fore_l": Vector3(0.55, 0, 0), "fore_r": Vector3(0.55, 0, 0), "leg_l": Vector3(0.24, 0, -0.05), "shin_l": Vector3(-0.52, 0, 0),
	"leg_r": Vector3(-0.12, 0, 0.05), "shin_r": Vector3(-0.42, 0, 0), "_y": -0.09}
const P_RUN_A := {"_hr": Vector3(0, -0.1, 0), "spine": Vector3(-0.22, 0.18, 0), "head": Vector3(0, -0.08, 0), "leg_l": Vector3(0.85, 0, 0), "shin_l": Vector3(-0.35, 0, 0), "leg_r": Vector3(-0.6, 0, 0),
	"shin_r": Vector3(-1.2, 0, 0), "arm_l": Vector3(-0.75, 0, -0.12), "arm_r": Vector3(0.75, 0, 0.12), "fore_l": Vector3(0.9, 0, 0), "fore_r": Vector3(0.9, 0, 0), "_y": -0.02}
const P_RUN_B := {"spine": Vector3(-0.22, 0, 0), "leg_l": Vector3(0.1, 0, 0), "shin_l": Vector3(-0.2, 0, 0), "leg_r": Vector3(0.1, 0, 0),
	"shin_r": Vector3(-0.9, 0, 0), "arm_l": Vector3(0.0, 0, -0.12), "arm_r": Vector3(0.0, 0, 0.12), "fore_l": Vector3(0.9, 0, 0), "fore_r": Vector3(0.9, 0, 0), "_y": 0.05}
const P_KICK_BACK := {"spine": Vector3(0.12, 0, 0.05), "arm_l": Vector3(0.4, 0, -0.95), "arm_r": Vector3(-0.3, 0, 0.7), "fore_l": Vector3(0.3, 0, 0),
	"fore_r": Vector3(0.4, 0, 0), "leg_l": Vector3(0.15, 0, 0), "shin_l": Vector3(-0.3, 0, 0), "leg_r": Vector3(-0.75, 0, 0), "shin_r": Vector3(-1.55, 0, 0), "_y": -0.06}
const P_KICK_HIT := {"spine": Vector3(-0.2, 0, -0.05), "arm_l": Vector3(-0.4, 0, -1.05), "arm_r": Vector3(0.5, 0, 0.6), "fore_l": Vector3(0.3, 0, 0),
	"fore_r": Vector3(0.4, 0, 0), "leg_l": Vector3(0.05, 0, 0), "shin_l": Vector3(-0.25, 0, 0), "leg_r": Vector3(0.95, 0, 0), "shin_r": Vector3(-0.15, 0, 0), "_y": -0.04}
const P_KICK_FOLLOW := {"spine": Vector3(-0.1, 0, -0.08), "arm_l": Vector3(-0.6, 0, -0.9), "arm_r": Vector3(0.6, 0, 0.5), "fore_l": Vector3(0.3, 0, 0),
	"fore_r": Vector3(0.4, 0, 0), "leg_l": Vector3(-0.05, 0, 0), "shin_l": Vector3(-0.15, 0, 0), "leg_r": Vector3(1.55, 0, 0), "shin_r": Vector3(0.0, 0, 0), "_y": 0.06}
const P_CEL_UP := {"arm_l": Vector3(0, 0, -2.75), "arm_r": Vector3(0, 0, 2.75), "fore_l": Vector3(0, 0, -0.2), "fore_r": Vector3(0, 0, 0.2),
	"head": Vector3(-0.35, 0, 0), "spine": Vector3(0.12, 0, 0), "leg_l": Vector3(0.6, 0, 0), "shin_l": Vector3(-1.2, 0, 0), "leg_r": Vector3(-0.2, 0, 0), "shin_r": Vector3(-0.9, 0, 0), "_y": 0.32}
const P_PLANE_L := {"arm_l": Vector3(0, 0, -1.45), "arm_r": Vector3(0, 0, 1.45), "spine": Vector3(-0.15, 0, 0.28), "head": Vector3(-0.1, 0, -0.1),
	"leg_l": Vector3(0.5, 0, 0), "shin_l": Vector3(-0.3, 0, 0), "leg_r": Vector3(-0.4, 0, 0), "shin_r": Vector3(-0.8, 0, 0)}
const P_LAMENT := {"arm_l": Vector3(-0.5, 0, -2.3), "arm_r": Vector3(-0.5, 0, 2.3), "fore_l": Vector3(0, 0, 2.2), "fore_r": Vector3(0, 0, -2.2),
	"head": Vector3(-0.3, 0, 0), "spine": Vector3(0.08, 0, 0)}
## goleiro (frente do goleiro = -Z local dele; "esquerda" = lado -X local)
const G_WAIT := {"spine": Vector3(-0.4, 0, 0), "head": Vector3(0.3, 0, 0), "arm_l": Vector3(0.55, 0, -0.6), "arm_r": Vector3(0.55, 0, 0.6),
	"fore_l": Vector3(0.6, 0, 0), "fore_r": Vector3(0.6, 0, 0), "leg_l": Vector3(0.5, 0, -0.22), "shin_l": Vector3(-0.85, 0, 0),
	"leg_r": Vector3(0.5, 0, 0.22), "shin_r": Vector3(-0.85, 0, 0), "_y": -0.2}
const G_READY := {"spine": Vector3(-0.36, 0, 0), "head": Vector3(0.28, 0, 0), "arm_l": Vector3(0.5, 0, -0.75), "arm_r": Vector3(0.5, 0, 0.75),
	"fore_l": Vector3(0.7, 0, 0), "fore_r": Vector3(0.7, 0, 0), "leg_l": Vector3(0.45, 0, -0.25), "shin_l": Vector3(-0.75, 0, 0),
	"leg_r": Vector3(0.45, 0, 0.25), "shin_r": Vector3(-0.75, 0, 0), "_y": -0.14}
const G_DIVE_L := {"spine": Vector3(0, 0, -0.15), "head": Vector3(0, 0, -0.1), "arm_l": Vector3(0, 0, -3.05), "arm_r": Vector3(0, 0, -2.7),
	"fore_l": Vector3(0, 0, 0), "fore_r": Vector3(0, 0, -0.1), "leg_l": Vector3(0, 0, -0.1), "shin_l": Vector3(-0.2, 0, 0),
	"leg_r": Vector3(0.3, 0, 0.25), "shin_r": Vector3(-0.9, 0, 0)}
const G_LOW_L := {"spine": Vector3(-0.2, 0, -0.2), "head": Vector3(0, 0, -0.15), "arm_l": Vector3(0.4, 0, -2.6), "arm_r": Vector3(0.6, 0, -2.0),
	"fore_l": Vector3(0.2, 0, 0), "fore_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.2, 0, -0.1), "shin_l": Vector3(-0.4, 0, 0),
	"leg_r": Vector3(0.5, 0, 0.3), "shin_r": Vector3(-1.0, 0, 0)}
const G_HIGH := {"arm_l": Vector3(0.15, 0, -2.95), "arm_r": Vector3(0.15, 0, 2.95), "head": Vector3(-0.3, 0, 0), "spine": Vector3(0.1, 0, 0),
	"leg_l": Vector3(0.3, 0, -0.1), "shin_l": Vector3(-0.6, 0, 0), "leg_r": Vector3(-0.1, 0, 0.1), "shin_r": Vector3(-0.4, 0, 0), "_y": 0.0}
const G_PARRY_L := {"spine": Vector3(0, 0, -0.2), "head": Vector3(0, 0, -0.1), "arm_l": Vector3(0, 0, -3.1), "arm_r": Vector3(0.3, 0, -1.2),
	"fore_l": Vector3(0, 0, 0), "fore_r": Vector3(1.2, 0, 0), "leg_l": Vector3(0, 0, -0.15), "shin_l": Vector3(-0.2, 0, 0),
	"leg_r": Vector3(0.4, 0, 0.3), "shin_r": Vector3(-1.1, 0, 0)}
const G_BLOCK := {"spine": Vector3(-0.15, 0, 0), "arm_l": Vector3(1.2, 0, -0.25), "arm_r": Vector3(1.2, 0, 0.25), "fore_l": Vector3(0.9, 0, 0.3),
	"fore_r": Vector3(0.9, 0, -0.3), "leg_l": Vector3(0.35, 0, -0.15), "shin_l": Vector3(-0.7, 0, 0), "leg_r": Vector3(0.35, 0, 0.15), "shin_r": Vector3(-0.7, 0, 0), "_y": -0.12}
const G_FIST := {"arm_l": Vector3(0.0, 0, -2.4), "arm_r": Vector3(0.0, 0, 2.4), "fore_l": Vector3(0, 0, 1.1), "fore_r": Vector3(0, 0, -1.1),
	"head": Vector3(-0.3, 0, 0), "spine": Vector3(0.15, 0, 0), "_y": 0.12}

## defesa (Fase 04). "_hr" gira o quadril inteiro (x positivo = corpo para trás, z = de lado).
const D_LUNGE := {"spine": Vector3(-0.38, 0, 0), "head": Vector3(0.25, 0, 0), "arm_l": Vector3(-0.3, 0, -0.7), "arm_r": Vector3(0.4, 0, 0.6),
	"fore_l": Vector3(0.4, 0, 0), "fore_r": Vector3(0.4, 0, 0), "leg_l": Vector3(-0.35, 0, 0), "shin_l": Vector3(-0.7, 0, 0),
	"leg_r": Vector3(1.1, 0, 0.05), "shin_r": Vector3(-0.1, 0, 0), "_y": -0.2}
const D_SLIDE := {"_hr": Vector3(1.15, 0, 0.1), "_y": -0.6, "spine": Vector3(-0.55, 0, 0), "head": Vector3(0.35, 0, 0),
	"arm_l": Vector3(-0.7, 0, -0.6), "arm_r": Vector3(-0.4, 0, 0.9), "fore_l": Vector3(0.3, 0, 0), "fore_r": Vector3(0.3, 0, 0),
	"leg_l": Vector3(0.15, 0, -0.1), "shin_l": Vector3(-1.1, 0, 0), "leg_r": Vector3(0.35, 0, 0.05), "shin_r": Vector3(0.0, 0, 0)}
const D_REACH := {"spine": Vector3(-0.2, 0, -0.2), "head": Vector3(0.1, 0, 0.1), "arm_l": Vector3(0, 0, -1.1), "arm_r": Vector3(0.2, 0, 0.5),
	"leg_l": Vector3(0.3, 0, -0.1), "shin_l": Vector3(-0.8, 0, 0), "leg_r": Vector3(0.25, 0, 0.75), "shin_r": Vector3(-0.05, 0, 0), "_y": -0.2}
const D_BLOCK := {"spine": Vector3(-0.12, 0, 0), "head": Vector3(0.2, 0, 0), "arm_l": Vector3(-0.55, 0, -0.18), "arm_r": Vector3(-0.55, 0, 0.18),
	"fore_l": Vector3(0.3, 0, 0), "fore_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.1, 0, -0.05), "shin_l": Vector3(-0.3, 0, 0),
	"leg_r": Vector3(0.55, 0, 0.3), "shin_r": Vector3(-0.2, 0, 0), "_y": -0.06}
const D_SHOULDER := {"_hr": Vector3(0, 0, 0.12), "spine": Vector3(-0.25, 0, 0.32), "head": Vector3(0.1, 0, -0.15),
	"arm_l": Vector3(0.3, 0, -0.15), "fore_l": Vector3(1.1, 0, 0), "arm_r": Vector3(0.1, 0, 0.55), "fore_r": Vector3(0.5, 0, 0),
	"leg_l": Vector3(0.45, 0, -0.2), "shin_l": Vector3(-0.6, 0, 0), "leg_r": Vector3(-0.2, 0, 0.2), "shin_r": Vector3(-0.5, 0, 0), "_y": -0.1}
const D_FALL_MID := {"_hr": Vector3(0.6, 0, 0.15), "_y": -0.35, "spine": Vector3(0.2, 0, 0), "arm_l": Vector3(-1.0, 0, -0.9), "arm_r": Vector3(-1.0, 0, 0.9),
	"leg_l": Vector3(0.7, 0, -0.1), "shin_l": Vector3(-0.5, 0, 0), "leg_r": Vector3(0.9, 0, 0.1), "shin_r": Vector3(-0.3, 0, 0)}
const D_DOWN := {"_hr": Vector3(1.45, 0, 0.1), "_y": -0.74, "spine": Vector3(0.05, 0, 0), "head": Vector3(0.2, 0, 0),
	"arm_l": Vector3(-0.2, 0, -1.3), "arm_r": Vector3(-0.2, 0, 1.3), "leg_l": Vector3(0.1, 0, -0.15), "shin_l": Vector3(-0.6, 0, 0),
	"leg_r": Vector3(0.05, 0, 0.12), "shin_r": Vector3(-0.1, 0, 0)}
const D_KNEEL := {"_hr": Vector3(0.15, 0, 0), "_y": -0.42, "spine": Vector3(-0.35, 0, 0), "arm_l": Vector3(0.6, 0, -0.3), "arm_r": Vector3(0.6, 0, 0.3),
	"leg_l": Vector3(1.4, 0, 0), "shin_l": Vector3(-1.5, 0, 0), "leg_r": Vector3(0.1, 0, 0), "shin_r": Vector3(-1.6, 0, 0)}
const D_WOBBLE := {"_hr": Vector3(0.08, 0, -0.22), "spine": Vector3(0.15, 0, -0.18), "head": Vector3(-0.15, 0, 0.1),
	"arm_l": Vector3(0.2, 0, -1.3), "arm_r": Vector3(-0.2, 0, 1.5), "fore_l": Vector3(0.2, 0, 0), "fore_r": Vector3(0.2, 0, 0),
	"leg_l": Vector3(-0.3, 0, -0.25), "shin_l": Vector3(-0.3, 0, 0), "leg_r": Vector3(0.2, 0, 0.1), "shin_r": Vector3(-0.5, 0, 0), "_y": -0.05}
## goleiro (Fase 04)
const G_SPREAD := {"spine": Vector3(-0.2, 0, 0), "head": Vector3(0.15, 0, 0), "arm_l": Vector3(0.2, 0, -1.25), "arm_r": Vector3(0.2, 0, 1.25),
	"fore_l": Vector3(0, 0, 0), "fore_r": Vector3(0, 0, 0), "leg_l": Vector3(0.35, 0, -0.5), "shin_l": Vector3(-0.5, 0, 0),
	"leg_r": Vector3(0.35, 0, 0.5), "shin_r": Vector3(-0.5, 0, 0), "_y": -0.16}
const G_FEET := {"spine": Vector3(-0.15, 0, -0.25), "arm_l": Vector3(0.3, 0, -1.2), "arm_r": Vector3(0.3, 0, 0.9),
	"leg_l": Vector3(0.3, 0, -0.15), "shin_l": Vector3(-1.0, 0, 0), "leg_r": Vector3(0.15, 0, 1.0), "shin_r": Vector3(0, 0, 0), "_y": -0.3}
const G_THROW_BACK := {"spine": Vector3(0.18, 0, 0.1), "arm_r": Vector3(-2.4, 0, 0.3), "fore_r": Vector3(0.6, 0, 0), "arm_l": Vector3(0.9, 0, -0.3),
	"leg_l": Vector3(0.45, 0, 0), "shin_l": Vector3(-0.2, 0, 0), "leg_r": Vector3(-0.3, 0, 0), "shin_r": Vector3(-0.4, 0, 0)}
const G_THROW_REL := {"spine": Vector3(-0.35, 0, -0.1), "arm_r": Vector3(1.7, 0, 0.1), "fore_r": Vector3(0.1, 0, 0), "arm_l": Vector3(-0.4, 0, -0.4),
	"leg_l": Vector3(0.5, 0, 0), "shin_l": Vector3(-0.35, 0, 0), "leg_r": Vector3(-0.45, 0, 0), "shin_r": Vector3(-0.7, 0, 0), "_y": -0.06}

## v22.7 (Fase 05): entrada em campo e cerimônia
const P_WALK_A := {"_hr": Vector3(0, -0.06, 0), "spine": Vector3(0, 0.1, 0), "head": Vector3(0, -0.04, 0), "leg_l": Vector3(0.42, 0, 0), "shin_l": Vector3(-0.12, 0, 0), "leg_r": Vector3(-0.32, 0, 0), "shin_r": Vector3(-0.32, 0, 0),
	"arm_l": Vector3(-0.32, 0, -0.12), "arm_r": Vector3(0.32, 0, 0.12), "fore_l": Vector3(0.2, 0, 0), "fore_r": Vector3(0.25, 0, 0), "_y": -0.02}
const P_WALK_B := {"leg_l": Vector3(0.04, 0, 0), "shin_l": Vector3(-0.1, 0, 0), "leg_r": Vector3(0.0, 0, 0), "shin_r": Vector3(-0.22, 0, 0),
	"arm_l": Vector3(0, 0, -0.12), "arm_r": Vector3(0, 0, 0.12), "fore_l": Vector3(0.2, 0, 0), "fore_r": Vector3(0.2, 0, 0)}
const P_CLAP_O := {"arm_l": Vector3(1.15, 0, -0.42), "arm_r": Vector3(1.15, 0, 0.42), "fore_l": Vector3(0.35, 0, 0.2), "fore_r": Vector3(0.35, 0, -0.2), "head": Vector3(-0.1, 0, 0)}
const P_CLAP_C := {"arm_l": Vector3(1.2, 0, -0.08), "arm_r": Vector3(1.2, 0, 0.08), "fore_l": Vector3(0.4, 0, 0.45), "fore_r": Vector3(0.4, 0, -0.45), "head": Vector3(-0.1, 0, 0)}
const P_TROPHY := {"arm_l": Vector3(0.2, 0, -2.88), "arm_r": Vector3(0.2, 0, 2.88), "fore_l": Vector3(0, 0, -0.42), "fore_r": Vector3(0, 0, 0.42),
	"head": Vector3(-0.32, 0, 0), "spine": Vector3(0.1, 0, 0)}
const P_TROPHY2 := {"arm_l": Vector3(0.12, 0, -2.95), "arm_r": Vector3(0.12, 0, 2.95), "fore_l": Vector3(0, 0, -0.36), "fore_r": Vector3(0, 0, 0.36),
	"head": Vector3(-0.38, 0, 0), "spine": Vector3(0.14, 0, 0), "_y": 0.05}
const P_CROUCH := {"leg_l": Vector3(0.7, 0, 0), "shin_l": Vector3(-1.2, 0, 0), "leg_r": Vector3(0.7, 0, 0), "shin_r": Vector3(-1.2, 0, 0),
	"spine": Vector3(-0.3, 0, 0), "arm_l": Vector3(0.3, 0, -0.5), "arm_r": Vector3(0.3, 0, 0.5), "_y": -0.28}
const P_JUMP := {"leg_l": Vector3(0.25, 0, 0), "shin_l": Vector3(-0.5, 0, 0), "leg_r": Vector3(0.1, 0, 0), "shin_r": Vector3(-0.6, 0, 0),
	"arm_l": Vector3(0, 0, -2.7), "arm_r": Vector3(0, 0, 2.7), "head": Vector3(-0.25, 0, 0), "_y": 0.42}
## v25.4: cabeceio de verdade (salto com os braços abertos, o corpo arma para trás e a cabeça bate na bola)
const P_HEAD_UP := {"leg_l": Vector3(0.55, 0, 0), "shin_l": Vector3(-1.05, 0, 0), "leg_r": Vector3(0.15, 0, 0), "shin_r": Vector3(-0.7, 0, 0),
	"arm_l": Vector3(0.2, 0, -1.25), "arm_r": Vector3(0.2, 0, 1.25), "fore_l": Vector3(0.3, 0, 0), "fore_r": Vector3(0.3, 0, 0),
	"spine": Vector3(0.22, 0, 0), "head": Vector3(-0.4, 0, 0)}
const P_HEAD_HIT := {"leg_l": Vector3(0.35, 0, 0), "shin_l": Vector3(-0.8, 0, 0), "leg_r": Vector3(-0.1, 0, 0), "shin_r": Vector3(-0.5, 0, 0),
	"arm_l": Vector3(0.5, 0, -1.0), "arm_r": Vector3(0.5, 0, 1.0), "fore_l": Vector3(0.6, 0, 0), "fore_r": Vector3(0.6, 0, 0),
	"spine": Vector3(-0.42, 0, 0), "head": Vector3(0.42, 0, 0)}

## v22.9: poses das animações novas do jogador criado (mesmo esqueleto de todas as outras)
const P_SPRINT_A := {"_hr": Vector3(0, -0.13, 0), "spine": Vector3(-0.42, 0.24, 0), "head": Vector3(0.3, -0.11, 0), "leg_l": Vector3(1.15, 0, 0), "shin_l": Vector3(-0.6, 0, 0),
	"leg_r": Vector3(-0.75, 0, 0), "shin_r": Vector3(-0.9, 0, 0), "arm_l": Vector3(-0.9, 0, -0.1), "arm_r": Vector3(1.0, 0, 0.1),
	"fore_l": Vector3(0.9, 0, 0), "fore_r": Vector3(1.3, 0, 0), "_y": -0.04}
const P_RUN_B2 := {"spine": Vector3(-0.4, 0, 0), "head": Vector3(0.28, 0, 0), "leg_l": Vector3(0.2, 0, 0), "shin_l": Vector3(-0.3, 0, 0),
	"leg_r": Vector3(0.15, 0, 0), "shin_r": Vector3(-1.4, 0, 0), "arm_l": Vector3(0, 0, -0.1), "arm_r": Vector3(0, 0, 0.1),
	"fore_l": Vector3(1.0, 0, 0), "fore_r": Vector3(1.0, 0, 0), "_y": 0.03}
const P_TURN := {"leg_l": Vector3(0.35, 0, 0), "shin_l": Vector3(-0.4, 0, 0), "leg_r": Vector3(-0.2, 0, 0), "arm_l": Vector3(0, 0, -0.5),
	"arm_r": Vector3(0, 0, 0.5), "spine": Vector3(-0.1, 0, 0.08)}
const P_PASS_BACK := {"leg_r": Vector3(-0.55, 0.0, 0), "shin_r": Vector3(-0.6, 0, 0), "spine": Vector3(0.05, 0, 0.05), "arm_l": Vector3(0.2, 0, -0.6), "arm_r": Vector3(-0.2, 0, 0.4)}
const P_PASS_HIT := {"leg_r": Vector3(0.55, -0.6, 0), "shin_r": Vector3(-0.15, 0, 0), "spine": Vector3(-0.12, 0, -0.05), "arm_l": Vector3(-0.2, 0, -0.7),
	"arm_r": Vector3(0.3, 0, 0.45), "head": Vector3(0.25, 0, 0)}
const P_PASS_FOLLOW := {"leg_r": Vector3(0.75, -0.5, 0), "shin_r": Vector3(-0.1, 0, 0), "spine": Vector3(-0.08, 0, -0.05), "arm_l": Vector3(-0.2, 0, -0.55), "arm_r": Vector3(0.2, 0, 0.35)}
const P_DRIB_A := {"_hr": Vector3(0, -0.08, 0), "spine": Vector3(-0.3, 0.1, 0.12), "head": Vector3(0.3, 0, 0), "leg_l": Vector3(0.5, 0, 0), "shin_l": Vector3(-0.5, 0, 0),
	"leg_r": Vector3(-0.3, 0, 0.2), "shin_r": Vector3(-0.7, 0, 0), "arm_l": Vector3(0.3, 0, -0.75), "arm_r": Vector3(-0.2, 0, 0.6), "_y": -0.06}
const P_DRIB_B := {"spine": Vector3(-0.3, 0, -0.04), "head": Vector3(0.3, 0, 0), "leg_l": Vector3(0.05, 0, 0), "shin_l": Vector3(-0.3, 0, 0),
	"leg_r": Vector3(0.35, -0.3, 0), "shin_r": Vector3(-0.35, 0, 0), "arm_l": Vector3(0, 0, -0.6), "arm_r": Vector3(0, 0, 0.6), "_y": -0.04}
const P_FIST_UP := {"arm_r": Vector3(0.25, 0, 2.9), "fore_r": Vector3(0, 0, 0.7), "arm_l": Vector3(0.6, 0, -0.35), "fore_l": Vector3(1.5, 0, 0),
	"head": Vector3(-0.28, 0, 0), "spine": Vector3(0.08, 0, -0.06)}
const P_FIST_MID := {"arm_r": Vector3(0.2, 0, 2.2), "fore_r": Vector3(0, 0, 1.4), "arm_l": Vector3(0.7, 0, -0.35), "fore_l": Vector3(1.6, 0, 0),
	"head": Vector3(-0.1, 0, 0), "spine": Vector3(0.0, 0, -0.04), "_y": -0.04}
const P_STRETCH_UP := {"arm_l": Vector3(0, 0, -2.95), "arm_r": Vector3(0, 0, 2.95), "fore_l": Vector3(0, 0, -0.1), "fore_r": Vector3(0, 0, 0.1), "head": Vector3(-0.2, 0, 0), "_y": 0.02}
const P_STRETCH_SIDE := {"arm_l": Vector3(0, 0, -2.8), "arm_r": Vector3(0, 0, 1.2), "fore_l": Vector3(0, 0, -0.4), "spine": Vector3(0, 0, -0.35), "head": Vector3(0, 0, -0.15),
	"leg_l": Vector3(0, 0, -0.08), "leg_r": Vector3(0, 0, 0.08)}
const P_STRETCH_QUAD := {"leg_l": Vector3(-0.15, 0, 0), "shin_l": Vector3(-2.4, 0, 0), "arm_l": Vector3(-0.9, 0, -0.2), "fore_l": Vector3(-0.6, 0, 0),
	"arm_r": Vector3(0, 0, 1.1), "spine": Vector3(-0.05, 0, 0.06)}
const P_POSE := {"arm_l": Vector3(0.62, 0.35, -0.18), "fore_l": Vector3(1.7, 0, 0.55), "arm_r": Vector3(0.55, -0.35, 0.18), "fore_r": Vector3(1.75, 0, -0.55),
	"leg_l": Vector3(0, 0, -0.12), "leg_r": Vector3(0, 0, 0.12), "head": Vector3(-0.08, 0, 0), "spine": Vector3(0.04, 0, 0)}
const P_POSE2 := {"arm_l": Vector3(0.62, 0.35, -0.18), "fore_l": Vector3(1.7, 0, 0.55), "arm_r": Vector3(0.55, -0.35, 0.18), "fore_r": Vector3(1.75, 0, -0.55),
	"leg_l": Vector3(0, 0, -0.12), "leg_r": Vector3(0, 0, 0.12), "head": Vector3(-0.12, 0.12, 0), "spine": Vector3(0.06, 0, 0), "_y": 0.01}

## v22.9 (animações): pé do chute voltando ao chão e derrota que termina de cabeça baixa
const P_KICK_LAND := {"spine": Vector3(-0.12, 0.08, 0), "arm_l": Vector3(-0.2, 0, -0.6), "arm_r": Vector3(0.2, 0, 0.4),
	"fore_l": Vector3(0.3, 0, 0), "fore_r": Vector3(0.4, 0, 0), "leg_l": Vector3(-0.15, 0, 0), "shin_l": Vector3(-0.25, 0, 0),
	"leg_r": Vector3(0.35, 0, 0), "shin_r": Vector3(-0.35, 0, 0), "_y": -0.05}
## Fase 9 (Visual Upgrade 2.0): comemorações novas. Joelhos: desliza de joelhos com os braços abertos;
## braços cruzados (peito estufado); apontar para a torcida.
const P_KNEE_SLIDE := {"_y": -0.38, "_hr": Vector3(-0.05, 0, 0), "spine": Vector3(0.32, 0, 0), "head": Vector3(-0.3, 0, 0),
	"arm_l": Vector3(0.15, 0, -2.3), "arm_r": Vector3(0.15, 0, 2.3), "fore_l": Vector3(0, 0, -0.25), "fore_r": Vector3(0, 0, 0.25),
	"leg_l": Vector3(0.08, 0, -0.06), "shin_l": Vector3(-1.95, 0, 0), "leg_r": Vector3(0.08, 0, 0.06), "shin_r": Vector3(-1.95, 0, 0)}
const P_KNEE_SLIDE2 := {"_y": -0.38, "_hr": Vector3(-0.05, 0, 0), "spine": Vector3(0.4, 0, 0), "head": Vector3(-0.4, 0, 0),
	"arm_l": Vector3(0.1, 0, -2.6), "arm_r": Vector3(0.1, 0, 2.6), "fore_l": Vector3(0, 0, -0.15), "fore_r": Vector3(0, 0, 0.15),
	"leg_l": Vector3(0.08, 0, -0.06), "shin_l": Vector3(-1.95, 0, 0), "leg_r": Vector3(0.08, 0, 0.06), "shin_r": Vector3(-1.95, 0, 0)}
## v24.4+: mais comemorações. Aviãozinho: braços abertos, inclinando de um lado para o outro;
## silêncio: dedo na frente da boca pedindo silêncio à torcida adversária; dança: quadril e braços no ritmo.
const P_PLANE_SOFT := {"arm_l": Vector3(0.05, 0, -1.5), "arm_r": Vector3(0.05, 0, 1.5), "fore_l": Vector3(0, 0, -0.08), "fore_r": Vector3(0, 0, 0.08),
	"spine": Vector3(-0.12, 0, 0.2), "head": Vector3(-0.12, 0, -0.08), "leg_l": Vector3(0, 0, -0.06), "leg_r": Vector3(0, 0, 0.06)}
const P_SHH := {"spine": Vector3(-0.06, 0, 0), "head": Vector3(-0.05, 0, 0), "arm_r": Vector3(1.0, 0, -0.6), "fore_r": Vector3(2.2, 0, -0.25),
	"arm_l": Vector3(-0.15, 0, -0.32), "fore_l": Vector3(0.25, 0, 0), "leg_l": Vector3(0, 0, -0.1), "leg_r": Vector3(0, 0, 0.1)}
const P_SHH2 := {"spine": Vector3(-0.06, -0.22, 0), "head": Vector3(-0.05, -0.28, 0), "arm_r": Vector3(1.0, 0, -0.6), "fore_r": Vector3(2.2, 0, -0.25),
	"arm_l": Vector3(-0.15, 0, -0.32), "fore_l": Vector3(0.25, 0, 0), "leg_l": Vector3(0, 0, -0.1), "leg_r": Vector3(0, 0, 0.1)}
const P_DANCE_A := {"_hr": Vector3(0, 0.25, 0.06), "spine": Vector3(0, -0.2, -0.1), "head": Vector3(0, -0.1, 0.12), "arm_l": Vector3(1.0, 0, -0.5), "fore_l": Vector3(1.4, 0, 0),
	"arm_r": Vector3(-0.3, 0, 0.6), "fore_r": Vector3(1.2, 0, 0), "leg_l": Vector3(0.25, 0, -0.08), "shin_l": Vector3(-0.45, 0, 0), "leg_r": Vector3(0, 0, 0.12), "_y": -0.03}
const P_ARMS_CROSS := {"spine": Vector3(0.08, 0, 0), "head": Vector3(-0.12, 0, 0), "arm_l": Vector3(0.6, 0, 0.32), "arm_r": Vector3(0.6, 0, -0.32),
	"fore_l": Vector3(1.6, 0, 0.9), "fore_r": Vector3(1.6, 0, -0.9), "leg_l": Vector3(0, 0, -0.08), "leg_r": Vector3(0, 0, 0.08)}
const P_ARMS_CROSS2 := {"spine": Vector3(0.1, 0, 0), "head": Vector3(-0.16, 0.18, 0), "arm_l": Vector3(0.6, 0, 0.32), "arm_r": Vector3(0.6, 0, -0.32),
	"fore_l": Vector3(1.6, 0, 0.9), "fore_r": Vector3(1.6, 0, -0.9), "leg_l": Vector3(0, 0, -0.08), "leg_r": Vector3(0, 0, 0.08), "_y": 0.01}
const P_POINT := {"spine": Vector3(0.06, 0.12, 0), "head": Vector3(-0.28, 0.1, 0), "arm_r": Vector3(2.35, 0, 0.12), "fore_r": Vector3(0.05, 0, 0),
	"arm_l": Vector3(0.1, 0, -0.35), "fore_l": Vector3(0.3, 0, 0)}
const P_POINT2 := {"spine": Vector3(0.06, -0.12, 0), "head": Vector3(-0.28, -0.12, 0), "arm_r": Vector3(2.35, 0, 0.45), "fore_r": Vector3(0.05, 0, 0),
	"arm_l": Vector3(0.1, 0, -0.4), "fore_l": Vector3(0.3, 0, 0)}
const P_LAMENT2 := {"arm_l": Vector3(-0.6, 0, -2.2), "arm_r": Vector3(-0.6, 0, 2.2), "fore_l": Vector3(0, 0, 2.3), "fore_r": Vector3(0, 0, -2.3),
	"head": Vector3(0.38, 0, 0), "spine": Vector3(-0.18, 0, 0), "leg_l": Vector3(0.15, 0, 0), "shin_l": Vector3(-0.3, 0, 0),
	"leg_r": Vector3(0.15, 0, 0), "shin_r": Vector3(-0.3, 0, 0), "_y": -0.04}

## v22.9 (animações): em vez de ir em linha reta de uma pose para a outra (movimento de robô que para em
## toda pose), cada animação é amostrada numa curva e gravada a 30 quadros por segundo:
##  - "suave": curva que passa por todas as poses sem parar (ciclos: corrida, caminhada, drible, respiração);
##  - "ritmo": cada pose chega com a sua aceleração ("_e" na pose: "in" acelera, "out" freia, "snap" estala,
##    "lin" constante; padrão "io"), sem passar do ponto (chute, mergulho, queda, comemoração...);
##  - antebraços e cabeça acompanham o corpo com um leve atraso (follow-through).
## As poses e os instantes-chave (KICK_HIT) continuam iguais. A biblioteca é montada uma vez por tipo
## (linha/goleiro) e compartilhada por todos os bonecos, então ficou mais leve do que antes.
const BAKE_FPS := 30.0
const LAG := {"fore_l": 0.05, "fore_r": 0.05, "head": 0.04}
static var _libs := {}

static func _chan(p: Dictionary, c: String) -> Vector3:
	if c == "_p": return Vector3(0.0, float(p.get("_y", 0.0)), float(p.get("_z", 0.0)))
	if c == "_air": return Vector3(float(p.get("_air", 0.0)), 0.0, 0.0)
	return p.get(c, Vector3.ZERO)

static func _ease(e: String, u: float) -> float:
	match e:
		"lin": return u
		"in": return u * u
		"out": return 1.0 - (1.0 - u) * (1.0 - u)
		"snap": return 1.0 - pow(1.0 - u, 3.0)
	return u * u * (3.0 - 2.0 * u)

## Valor do canal c (articulação, "_hr" ou "_p") no instante t da animação.
static func _sample(keys: Array, length: float, loop: bool, smooth: bool, c: String, t: float) -> Vector3:
	var n := keys.size()
	if n == 1: return _chan(keys[0][1], c)
	if loop: t = fposmod(t, length)
	else: t = clampf(t, 0.0, float(keys[n - 1][0]))
	var i := 0
	while i < n - 2 and t > float(keys[i + 1][0]): i += 1
	var t1 := float(keys[i][0])
	var t2 := float(keys[i + 1][0])
	var h := maxf(t2 - t1, 0.0001)
	var u := clampf((t - t1) / h, 0.0, 1.0)
	var p1 := _chan(keys[i][1], c)
	var p2 := _chan(keys[i + 1][1], c)
	if not smooth:
		return p1.lerp(p2, _ease(String((keys[i + 1][1] as Dictionary).get("_e", "io")), u))
	# Hermite com tangentes de Catmull-Rom que respeitam a duração de cada trecho
	var p0 := p1
	var t0 := t1 - h
	var p3 := p2
	var t3 := t2 + h
	if i > 0:
		p0 = _chan(keys[i - 1][1], c)
		t0 = float(keys[i - 1][0])
	elif loop and n > 2:
		p0 = _chan(keys[n - 2][1], c)
		t0 = float(keys[n - 2][0]) - length
	if i + 2 < n:
		p3 = _chan(keys[i + 2][1], c)
		t3 = float(keys[i + 2][0])
	elif loop and n > 2:
		p3 = _chan(keys[1][1], c)
		t3 = float(keys[1][0]) + length
	var m1 := (p2 - p0) / maxf(t2 - t0, 0.0001) * h
	var m2 := (p3 - p1) / maxf(t3 - t1, 0.0001) * h
	var u2 := u * u
	var u3 := u2 * u
	return p1 * (2.0 * u3 - 3.0 * u2 + 1.0) + m1 * (u3 - 2.0 * u2 + u) + p2 * (-2.0 * u3 + 3.0 * u2) + m2 * (u3 - u2)

func _anim(keys: Array, length: float, loop: bool, mode := "", name_hint := "") -> Animation:
	var smooth := (mode == "suave") if mode != "" else loop
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	# instantes gravados: as poses exatas (KICK_HIT incluso) + 30 quadros por segundo entre elas
	var tt: Array[float] = []
	for k in keys:
		var kt := float(k[0])
		if kt <= length + 0.0001 and not tt.has(kt): tt.append(kt)
	# Fase 7: passadas gravadas a 90 quadros por segundo (o pé de apoio não oscila entre dois quadros)
	var fps := BAKE_FPS * (3.0 if GAIT.has(name_hint) else 1.0)
	var steps := int(ceil(length * fps))
	for s in steps + 1:
		var st := minf(float(s) / fps, length)
		var near := false
		for kt in tt:
			if absf(kt - st) < 0.008:
				near = true
				break
		if not near: tt.append(st)
	tt.sort()
	# Fase 7: pernas e altura do quadril recalculadas (passada com pé preso ou pés no chão)
	var over := {}
	var g: Dictionary = GAIT.get(name_hint, {})
	if not g.is_empty(): over = _gait_overrides(keys, length, g, tt)
	elif name_hint in GROUNDED: over = _ground_overrides(keys, length, loop, smooth, tt)
	for jn in JOINTS:
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, get_path_to(j[jn]))
		var lag := float(LAG.get(jn, 0.0))
		for x in tt:
			var e: Vector3 = (over[x] as Dictionary).get(jn, _sample(keys, length, loop, smooth, jn, x - lag)) if over.has(x) else _sample(keys, length, loop, smooth, jn, x - lag)
			a.rotation_track_insert_key(tr, x, Quaternion.from_euler(e))
	# rotação do quadril ("_hr"): identidade quando ausente; permite deitar o corpo (carrinho, queda) e girar
	var th := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(th, get_path_to(j.hips))
	for x in tt: a.rotation_track_insert_key(th, x, Quaternion.from_euler(_sample(keys, length, loop, smooth, "_hr", x)))
	var tp := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tp, get_path_to(j.hips))
	for x in tt:
		var pp: Vector3 = (over[x] as Dictionary).get("_p", _sample(keys, length, loop, smooth, "_p", x)) if over.has(x) else _sample(keys, length, loop, smooth, "_p", x)
		a.position_track_insert_key(tp, x, Vector3(0, HIPS_Y, 0) + pp)
	return a

## --- Fase 7: pés no chão ---
static func _leg_off() -> Dictionary:
	return PlayerLook.joint_offsets({})

## Sola de cada pé (espaço do jogador) para um quadril e ângulos de perna dados.
static func sole_pos(off: Dictionary, hp: Vector3, hr: Vector3, side: String, leg: Vector3, shin: Vector3) -> Vector3:
	var hb := Basis.from_euler(hr)
	var lj: Vector3 = hp + hb * (off["leg_" + side] as Vector3)
	var lb := hb * Basis.from_euler(leg)
	var kn: Vector3 = lj + lb * (off["shin_" + side] as Vector3)
	return kn + (lb * Basis.from_euler(shin)) * SOLE

## Perna em dois segmentos (coxa e canela+chuteira) que leva a sola até o alvo; devolve [coxa, canela].
static func leg_ik(off: Dictionary, hp: Vector3, hr: Vector3, side: String, target: Vector3) -> Array:
	var hb := Basis.from_euler(hr)
	var lj: Vector3 = hp + hb * (off["leg_" + side] as Vector3)
	var t := hb.inverse() * (target - lj)
	var l1 := absf((off["shin_" + side] as Vector3).y)
	var l2 := Vector2(SOLE.y, SOLE.z).length()
	var dl := atan2(-SOLE.z, -SOLE.y)
	var d := clampf(Vector2(t.y, t.z).length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.999)
	var th := atan2(-t.z, -t.y)
	var gk := -acos(clampf((d * d - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
	var a := th - atan2(l2 * sin(gk), l1 + l2 * cos(gk))
	return [Vector3(a, 0, 0), Vector3(gk - dl, 0, 0)]

## Alvo da sola no ciclo do próprio pé (u = 0: o pé toca o chão lá na frente).
static func _foot_path(u: float, g: Dictionary, length: float) -> Vector2:
	var duty := float(g.duty)
	var r := float(g.v) * duty * length * 0.5
	if u < duty:
		return Vector2(lerpf(-r, r, u / duty), GROUND_Y)
	var s := (u - duty) / (1.0 - duty)
	# curva de Hermite com o pé ainda indo para trás ao sair do chão e já indo para trás ao pousar
	# (sem o instante em que o pé "anda junto" com o corpo rente à grama); passa 9% do passo atrás
	return Vector2(r * (((8.0 * s - 12.0) * s + 2.0) * s + 1.0), GROUND_Y + float(g.lift) * sin(PI * s))

func _gait_overrides(keys: Array, length: float, g: Dictionary, tt: Array) -> Dictionary:
	var off := _leg_off()
	var reach := (absf((off.shin_l as Vector3).y) + Vector2(SOLE.y, SOLE.z).length()) * 0.985
	var duty := float(g.duty)
	var out := {}
	for x in tt:
		var u := fposmod(x / length, 1.0)
		var feet := {"l": _foot_path(u, g, length), "r": _foot_path(fposmod(u + 0.5, 1.0), g, length)}
		var y := -float(g.drop) - float(g.bob) * cos(TAU * 2.0 * (u - duty * 0.5))
		# quadril baixo o bastante para as duas pernas alcançarem o chão
		for sd in feet:
			var f: Vector2 = feet[sd]
			var lj_y := HIPS_Y + (off["leg_" + sd] as Vector3).y
			var dz2 := f.x * f.x
			if dz2 < reach * reach: y = minf(y, f.y + sqrt(reach * reach - dz2) - lj_y)
		var hr := _sample(keys, length, true, true, "_hr", x)
		var hp := Vector3(0, HIPS_Y + y, 0)
		var o := {"_p": Vector3(0, y, 0)}
		for sd in feet:
			var f: Vector2 = feet[sd]
			var ik := leg_ik(off, hp, hr, sd, Vector3((off["leg_" + sd] as Vector3).x, f.y, f.x))
			o["leg_" + sd] = ik[0]
			o["shin_" + sd] = ik[1]
		out[x] = o
	return out

func _ground_overrides(keys: Array, length: float, loop: bool, smooth: bool, tt: Array) -> Dictionary:
	var off := _leg_off()
	var out := {}
	for x in tt:
		var p := _sample(keys, length, loop, smooth, "_p", x)
		var hr := _sample(keys, length, loop, smooth, "_hr", x)
		var hp := Vector3(0, HIPS_Y + p.y, p.z)
		var lo := INF
		for sd in ["l", "r"]:
			var sp := sole_pos(off, hp, hr, sd, _sample(keys, length, loop, smooth, "leg_" + sd, x), _sample(keys, length, loop, smooth, "shin_" + sd, x))
			lo = minf(lo, sp.y)
		var air := maxf(0.0, _sample(keys, length, loop, smooth, "_air", x).x)
		out[x] = {"_p": Vector3(0, p.y + (GROUND_Y - lo) + air, p.z)}
	return out


func _build_anims() -> void:
	ap = AnimationPlayer.new()
	ap.name = "Anim"
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(ap)
	ap.root_node = ap.get_path_to(self)
	var lib_key := "goleiro" if keeper else "linha"
	var lib: AnimationLibrary = _libs.get(lib_key)
	if lib == null:
		lib = _make_lib()
		_libs[lib_key] = lib
	ap.add_animation_library("", lib)
	ap.play("espera" if keeper else "idle")
	ap.advance(0.0)

func _add(lib: AnimationLibrary, n: String, keys: Array, length: float, loop: bool, mode := "") -> void:
	lib.add_animation(n, _anim(keys, length, loop, mode, n))

func _make_lib() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var kick := [[0.0, P_RUN_B], [0.14, P_KICK_BACK.merged({"_hr": Vector3(0, -0.2, 0), "_e": "out"})],
		[KICK_HIT, P_KICK_HIT.merged({"_hr": Vector3(0, 0.1, 0), "_e": "in"})],
		[0.42, P_KICK_FOLLOW.merged({"_hr": Vector3(0, 0.22, 0), "_e": "out"})], [0.6, P_KICK_LAND], [0.8, P_IDLE]]
	if keeper:
		_add(lib, "espera", [[0.0, G_WAIT], [0.8, G_READY], [1.6, G_WAIT]], 1.6, true)
		_add(lib, "preparo", [[0.0, G_READY], [0.16, G_WAIT], [0.32, G_READY]], 0.32, true)
		_add(lib, "mergulho_esq", [[0.0, G_READY], [0.22, G_DIVE_L.merged({"_e": "out"})], [0.9, G_DIVE_L]], 0.9, false)
		_add(lib, "mergulho_dir", [[0.0, G_READY], [0.22, mirror(G_DIVE_L).merged({"_e": "out"})], [0.9, mirror(G_DIVE_L)]], 0.9, false)
		_add(lib, "rasteira_esq", [[0.0, G_READY], [0.2, G_LOW_L.merged({"_e": "out"})], [0.9, G_LOW_L]], 0.9, false)
		_add(lib, "rasteira_dir", [[0.0, G_READY], [0.2, mirror(G_LOW_L).merged({"_e": "out"})], [0.9, mirror(G_LOW_L)]], 0.9, false)
		_add(lib, "alta", [[0.0, G_READY], [0.22, G_HIGH.merged({"_e": "out"})], [0.9, G_HIGH]], 0.9, false)
		_add(lib, "espalmada_esq", [[0.0, G_READY], [0.2, G_PARRY_L.merged({"_e": "snap"})], [0.9, G_PARRY_L]], 0.9, false)
		_add(lib, "espalmada_dir", [[0.0, G_READY], [0.2, mirror(G_PARRY_L).merged({"_e": "snap"})], [0.9, mirror(G_PARRY_L)]], 0.9, false)
		_add(lib, "bloqueio", [[0.0, G_READY], [0.18, G_BLOCK.merged({"_e": "snap"})], [0.9, G_BLOCK]], 0.9, false)
		_add(lib, "comemora", [[0.0, G_READY], [0.3, G_FIST.merged({"_e": "out", "_air": 0.1})], [0.6, G_READY], [0.9, G_FIST.merged({"_e": "out", "_air": 0.1})], [1.2, G_READY]], 1.2, true, "ritmo")
		_add(lib, "saida", [[0.0, G_READY], [0.14, P_RUN_A.merged({"_e": "in"})], [0.28, mirror(P_RUN_B).merged({"_e": "lin"})], [0.42, mirror(P_RUN_A).merged({"_e": "lin"})], [0.6, G_SPREAD.merged({"_e": "out"})], [1.0, G_SPREAD]], 1.0, false)
		_add(lib, "pes", [[0.0, G_READY], [0.16, G_FEET.merged({"_e": "out"})], [0.9, G_FEET]], 0.9, false)
		_add(lib, "lancamento", [[0.0, G_READY], [0.25, G_THROW_BACK.merged({"_e": "out"})], [0.42, G_THROW_REL.merged({"_e": "snap"})], [0.8, G_READY]], 0.8, false)
		_add(lib, "tiro", kick, 0.8, false)
		_add(lib, "corrida", [[0.0, P_RUN_A], [0.15, P_RUN_B], [0.3, mirror(P_RUN_A)], [0.45, mirror(P_RUN_B)], [0.6, P_RUN_A]], 0.6, true)
	else:
		_add(lib, "idle", [[0.0, P_IDLE], [0.9, P_IDLE2], [1.8, P_IDLE], [2.7, P_IDLE2.merged({"head": Vector3(-0.02, 0.22, 0)})], [3.6, P_IDLE]], 3.6, true)
		_add(lib, "preparo", [[0.0, P_PREP], [0.5, P_PREP2], [1.0, P_PREP]], 1.0, true)
		_add(lib, "corrida", [[0.0, P_RUN_A], [0.15, P_RUN_B], [0.3, mirror(P_RUN_A)], [0.45, mirror(P_RUN_B)], [0.6, P_RUN_A]], 0.6, true)
		_add(lib, "chute", kick, 0.8, false)
		_add(lib, "comemora", [[0.0, P_IDLE], [0.25, P_CEL_UP.merged({"_e": "out", "_air": 0.2})], [0.55, P_IDLE.merged({"_e": "in"})], [0.85, P_PLANE_L], [1.35, mirror(P_PLANE_L)],
			[1.85, P_PLANE_L], [2.2, P_CEL_UP.merged({"_e": "out", "_air": 0.2})], [2.6, P_IDLE.merged({"_e": "in"})]], 2.6, true, "ritmo")
		_add(lib, "lamento", [[0.0, P_IDLE], [0.4, P_LAMENT], [0.9, P_LAMENT], [1.6, P_LAMENT2]], 1.6, false)
		# defesa (Fase 04)
		_add(lib, "bote", [[0.0, P_PREP], [0.16, D_LUNGE.merged({"_e": "snap"})], [0.5, D_LUNGE], [0.8, P_PREP]], 0.8, false)
		_add(lib, "carrinho", [[0.0, P_RUN_B], [0.12, D_FALL_MID.merged({"_e": "in"})], [0.26, D_SLIDE.merged({"_e": "out"})], [0.9, D_SLIDE]], 0.9, false)
		_add(lib, "intercepta", [[0.0, P_PREP], [0.18, D_REACH.merged({"_e": "snap"})], [0.55, D_REACH], [0.8, P_PREP]], 0.8, false)
		_add(lib, "bloqueio", [[0.0, P_PREP], [0.14, D_BLOCK.merged({"_e": "snap"})], [0.7, D_BLOCK]], 0.7, false)
		_add(lib, "ombro", [[0.0, P_PREP], [0.16, D_SHOULDER.merged({"_e": "snap"})], [0.4, D_SHOULDER], [0.7, P_PREP]], 0.7, false)
		_add(lib, "queda", [[0.0, D_WOBBLE], [0.18, D_FALL_MID.merged({"_e": "in"})], [0.36, D_DOWN.merged({"_e": "in"})], [1.2, D_DOWN]], 1.2, false)
		_add(lib, "levanta", [[0.0, D_DOWN], [0.35, D_KNEEL], [0.7, P_PREP], [0.9, P_IDLE]], 0.9, false)
		_add(lib, "caminha", [[0.0, P_WALK_A], [0.21, P_WALK_B], [0.42, mirror(P_WALK_A)], [0.63, mirror(P_WALK_B)], [0.84, P_WALK_A]], 0.84, true)
		_add(lib, "aplaude", [[0.0, P_CLAP_O], [0.14, P_CLAP_C], [0.28, P_CLAP_O]], 0.28, true)
		_add(lib, "taca", [[0.0, P_IDLE], [0.3, P_CROUCH], [0.6, P_TROPHY.merged({"_e": "out"})], [1.0, P_TROPHY2], [1.4, P_TROPHY], [1.8, P_TROPHY2]], 1.8, false)
		_add(lib, "taca_loop", [[0.0, P_TROPHY], [0.4, P_TROPHY2], [0.8, P_TROPHY]], 0.8, true)
		_add(lib, "pula", [[0.0, P_CROUCH], [0.2, P_JUMP.merged({"_e": "out", "_air": 0.3})], [0.42, P_CEL_UP.merged({"_air": 0.22})], [0.6, P_CROUCH.merged({"_e": "in"})]], 0.6, true, "ritmo")
		_add(lib, "cabeceio", [[0.0, P_CROUCH], [0.16, P_HEAD_UP.merged({"_e": "out", "_air": 0.4})], [HEAD_HIT, P_HEAD_HIT.merged({"_e": "snap", "_air": 0.48})],
			[0.56, P_HEAD_HIT.merged({"_air": 0.2})], [0.78, P_CROUCH.merged({"_e": "in"})], [0.95, P_IDLE]], 0.95, false)
		# v22.9 (Player Creator 2.0): arrancada, giro, passe, drible, vitória, alongamento e pose
		_add(lib, "sprint", [[0.0, P_SPRINT_A], [0.12, P_RUN_B2], [0.24, mirror(P_SPRINT_A)], [0.36, mirror(P_RUN_B2)], [0.48, P_SPRINT_A]], 0.48, true)
		_add(lib, "giro", [[0.0, P_IDLE], [0.3, P_TURN.merged({"_hr": Vector3(0, 2.094, 0), "_e": "in"})],
			[0.45, mirror(P_TURN).merged({"_hr": Vector3(0, 4.189, 0), "_e": "lin"})], [0.75, P_IDLE.merged({"_hr": Vector3(0, 6.283, 0), "_e": "out"})],
			[1.2, P_IDLE.merged({"_hr": Vector3(0, 6.283, 0)})]], 1.2, true, "ritmo")
		_add(lib, "passe", [[0.0, P_IDLE], [0.16, P_PASS_BACK.merged({"_hr": Vector3(0, -0.12, 0), "_e": "out"})], [0.3, P_PASS_HIT.merged({"_hr": Vector3(0, 0.08, 0), "_e": "in"})], [0.5, P_PASS_FOLLOW.merged({"_hr": Vector3(0, 0.12, 0), "_e": "out"})], [0.9, P_IDLE]], 0.9, false)
		_add(lib, "drible", [[0.0, P_DRIB_A], [0.18, P_DRIB_B], [0.36, mirror(P_DRIB_A)], [0.54, mirror(P_DRIB_B)], [0.72, P_DRIB_A]], 0.72, true)
		_add(lib, "vitoria", [[0.0, P_IDLE], [0.2, P_FIST_UP.merged({"_e": "snap"})], [0.45, P_FIST_MID], [0.7, P_FIST_UP.merged({"_e": "snap"})], [0.95, P_FIST_MID], [1.2, P_FIST_UP.merged({"_e": "snap"})]], 1.2, true, "ritmo")
		_add(lib, "alonga", [[0.0, P_IDLE], [0.5, P_STRETCH_UP], [1.2, P_STRETCH_UP], [1.6, P_STRETCH_SIDE], [2.2, P_STRETCH_SIDE],
			[2.6, mirror(P_STRETCH_SIDE)], [3.2, mirror(P_STRETCH_SIDE)], [3.6, P_STRETCH_QUAD], [4.3, P_STRETCH_QUAD], [4.8, P_IDLE]], 4.8, true, "ritmo")
		_add(lib, "pose", [[0.0, P_POSE], [1.1, P_POSE2], [2.2, P_POSE]], 2.2, true)
		# Fase 9: comemorações novas (os joelhos ficam no gramado: a pose já põe o joelho no chão)
		_add(lib, "joelhos", [[0.0, P_RUN_B], [0.1, P_RUN_B.merged({"leg_l": Vector3(0.35, 0, 0), "shin_l": Vector3(-1.3, 0, 0), "leg_r": Vector3(0.3, 0, 0), "shin_r": Vector3(-1.3, 0, 0), "_y": -0.1})], [0.22, P_KNEE_SLIDE.merged({"_e": "out"})], [0.9, P_KNEE_SLIDE2], [1.6, P_KNEE_SLIDE], [2.3, P_KNEE_SLIDE2]], 2.3, false)
		_add(lib, "cruza_bracos", [[0.0, P_IDLE], [0.3, P_ARMS_CROSS.merged({"_e": "out"})], [1.2, P_ARMS_CROSS2], [2.1, P_ARMS_CROSS]], 2.1, false)
		_add(lib, "aviao", [[0.0, P_IDLE], [0.3, P_PLANE_SOFT.merged({"_e": "out"})], [1.0, mirror(P_PLANE_SOFT)], [1.7, P_PLANE_SOFT], [2.4, mirror(P_PLANE_SOFT)]], 2.4, false)
		_add(lib, "silencio", [[0.0, P_IDLE], [0.25, P_SHH.merged({"_e": "out"})], [1.0, P_SHH2], [1.7, mirror(P_SHH2).merged({"arm_r": P_SHH.arm_r, "fore_r": P_SHH.fore_r, "arm_l": P_SHH.arm_l, "fore_l": P_SHH.fore_l})], [2.3, P_SHH]], 2.3, false)
		_add(lib, "danca", [[0.0, P_DANCE_A], [0.3, mirror(P_DANCE_A)], [0.6, P_DANCE_A]], 0.6, true, "ritmo")
		_add(lib, "aponta", [[0.0, P_IDLE], [0.22, P_POINT.merged({"_e": "snap"})], [0.9, P_POINT2], [1.6, P_POINT], [2.3, P_POINT2]], 2.3, false)
		_add(lib, "desequilibrio", [[0.0, P_RUN_B], [0.15, D_WOBBLE], [0.35, mirror(D_WOBBLE)], [0.55, D_WOBBLE], [0.85, P_PREP]], 0.85, false)
	return lib

## Momento em que o pé encontra a bola dentro da animação "chute".
const KICK_HIT := 0.27
## v25.4: momento em que a testa encontra a bola dentro da animação "cabeceio" (no alto do salto).
const HEAD_HIT := 0.32
