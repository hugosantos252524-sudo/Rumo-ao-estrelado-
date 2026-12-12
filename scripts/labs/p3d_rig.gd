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
	var hips := _joint(self, "hips", Vector3(0, HIPS_Y, 0))
	_part(hips, "shorts", Vector3(0.4, 0.24, 0.25), Vector3(0, -0.03, 0))
	var spine := _joint(hips, "spine", Vector3(0, 0.1, 0))
	_part(spine, "shirt", Vector3(0.36, 0.2, 0.22), Vector3(0, 0.08, 0))       # cintura
	_part(spine, "shirt", Vector3(0.44, 0.3, 0.25), Vector3(0, 0.3, 0))        # peito
	var head := _joint(spine, "head", Vector3(0, 0.5, 0))
	_part(head, "skin", Vector3(0.12, 0.08, 0.12), Vector3(0, 0.0, 0))          # pescoço
	_part(head, "skin", Vector3(0.26, 0.28, 0.26), Vector3(0, 0.17, 0))         # cabeça
	_part(head, "hair", Vector3(0.28, 0.09, 0.28), Vector3(0, 0.33, 0.01))      # topo do cabelo
	_part(head, "hair", Vector3(0.28, 0.16, 0.06), Vector3(0, 0.24, 0.12))      # nuca
	_part(head, "eyes", Vector3(0.05, 0.04, 0.02), Vector3(-0.06, 0.19, -0.13))
	_part(head, "eyes", Vector3(0.05, 0.04, 0.02), Vector3(0.06, 0.19, -0.13))
	for side in [["l", -1.0], ["r", 1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		var arm := _joint(spine, "arm_" + s, Vector3(0.28 * x, 0.42, 0))
		_part(arm, "shirt", Vector3(0.14, 0.2, 0.14), Vector3(0, -0.08, 0))     # manga
		_part(arm, "shirt" if keeper else "skin", Vector3(0.11, 0.12, 0.11), Vector3(0, -0.23, 0))
		var fore := _joint(arm, "fore_" + s, Vector3(0, -0.3, 0))
		_part(fore, "shirt" if keeper else "skin", Vector3(0.1, 0.24, 0.1), Vector3(0, -0.11, 0))
		var hand := Node3D.new()
		hand.name = "hand_" + s
		hand.position = Vector3(0, -0.29, 0)
		fore.add_child(hand)
		var hs := 0.14 if keeper else 0.1
		_part(hand, "gloves" if keeper else "skin", Vector3(hs, hs, hs), Vector3.ZERO)
		if s == "l": hand_l = hand
		else: hand_r = hand
		var leg := _joint(hips, "leg_" + s, Vector3(0.11 * x, -0.1, 0))
		_part(leg, "skin", Vector3(0.15, 0.36, 0.16), Vector3(0, -0.22, 0))
		var shin := _joint(leg, "shin_" + s, Vector3(0, -0.42, 0))
		_part(shin, "socks", Vector3(0.14, 0.34, 0.14), Vector3(0, -0.18, 0))
		_part(shin, "boots", Vector3(0.14, 0.09, 0.27), Vector3(0, -0.38, -0.05))
		if s == "r":
			foot_r = Node3D.new()
			foot_r.name = "foot_r"
			foot_r.position = Vector3(0, -0.38, -0.12)
			shin.add_child(foot_r)
	number_lbl = Label3D.new()
	number_lbl.text = String(kit.get("number", "10"))
	number_lbl.pixel_size = 0.011
	number_lbl.font_size = 24
	number_lbl.outline_size = 0
	number_lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	number_lbl.shaded = false
	number_lbl.double_sided = false
	number_lbl.position = Vector3(0, 0.3, 0.13)
	spine.add_child(number_lbl)
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.7)
	shadow.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0, 0, 0, 0.75)
	sm.albedo_texture = P3DArt.blob_tex()
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.material_override = sm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	set_kit(kit)
	_build_anims()

## Troca as cores do uniforme (camisa, calção, meias, chuteiras, luvas, número).
func set_kit(k: Dictionary) -> void:
	kit.merge(k, true)
	for role in roles:
		var c: Color
		match role:
			"eyes": c = Color("#1a1012")
			_: c = kit.get(role, Color.MAGENTA)
		for mi in roles[role]:
			(mi as MeshInstance3D).material_override = P3DArt.mat(c, true)
	number_lbl.modulate = kit.get("num", Color.WHITE)
	number_lbl.text = String(kit.get("number", "10"))

func _process(_dt: float) -> void:
	# sombra sempre no chão, embaixo do quadril (mesmo no salto do goleiro)
	if shadow and j.has("hips"):
		var hp: Vector3 = (j.hips as Node3D).global_position
		shadow.global_position = Vector3(hp.x, 0.012, hp.z)
		shadow.global_rotation = Vector3.ZERO
		var lift := clampf(hp.y - HIPS_Y, 0.0, 1.5)
		shadow.scale = Vector3.ONE * (1.0 - lift * 0.35)

## Avança a animação (o laboratório chama com o tempo já em câmera lenta, se for o caso).
func step(dt: float) -> void:
	if ap: ap.advance(dt)

func play(n: String, blend := 0.12) -> void:
	if ap and ap.has_animation(n) and (ap.current_animation != n or not ap.is_playing()):
		ap.play(n, blend)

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
const P_RUN_A := {"spine": Vector3(-0.22, 0, 0), "leg_l": Vector3(0.85, 0, 0), "shin_l": Vector3(-0.35, 0, 0), "leg_r": Vector3(-0.6, 0, 0),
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
const P_WALK_A := {"leg_l": Vector3(0.42, 0, 0), "shin_l": Vector3(-0.12, 0, 0), "leg_r": Vector3(-0.32, 0, 0), "shin_r": Vector3(-0.32, 0, 0),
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

func _pose_rot(p: Dictionary, jn: String) -> Quaternion:
	return Quaternion.from_euler(p.get(jn, Vector3.ZERO))

func _anim(keys: Array, length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for jn in JOINTS:
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, get_path_to(j[jn]))
		for k in keys: a.rotation_track_insert_key(tr, float(k[0]), _pose_rot(k[1], jn))
	# rotação do quadril ("_hr"): identidade quando ausente; permite deitar o corpo (carrinho, queda)
	var th := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(th, get_path_to(j.hips))
	for k in keys: a.rotation_track_insert_key(th, float(k[0]), Quaternion.from_euler((k[1] as Dictionary).get("_hr", Vector3.ZERO)))
	var tp := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tp, get_path_to(j.hips))
	for k in keys:
		var p: Dictionary = k[1]
		a.position_track_insert_key(tp, float(k[0]), Vector3(0, HIPS_Y + float(p.get("_y", 0.0)), float(p.get("_z", 0.0))))
	return a

func _build_anims() -> void:
	ap = AnimationPlayer.new()
	ap.name = "Anim"
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(ap)
	ap.root_node = ap.get_path_to(self)
	var lib := AnimationLibrary.new()
	if keeper:
		lib.add_animation("espera", _anim([[0.0, G_WAIT], [0.8, G_READY], [1.6, G_WAIT]], 1.6, true))
		lib.add_animation("preparo", _anim([[0.0, G_READY], [0.16, G_WAIT], [0.32, G_READY]], 0.32, true))
		lib.add_animation("mergulho_esq", _anim([[0.0, G_READY], [0.22, G_DIVE_L], [0.9, G_DIVE_L]], 0.9, false))
		lib.add_animation("mergulho_dir", _anim([[0.0, G_READY], [0.22, mirror(G_DIVE_L)], [0.9, mirror(G_DIVE_L)]], 0.9, false))
		lib.add_animation("rasteira_esq", _anim([[0.0, G_READY], [0.2, G_LOW_L], [0.9, G_LOW_L]], 0.9, false))
		lib.add_animation("rasteira_dir", _anim([[0.0, G_READY], [0.2, mirror(G_LOW_L)], [0.9, mirror(G_LOW_L)]], 0.9, false))
		lib.add_animation("alta", _anim([[0.0, G_READY], [0.22, G_HIGH], [0.9, G_HIGH]], 0.9, false))
		lib.add_animation("espalmada_esq", _anim([[0.0, G_READY], [0.2, G_PARRY_L], [0.9, G_PARRY_L]], 0.9, false))
		lib.add_animation("espalmada_dir", _anim([[0.0, G_READY], [0.2, mirror(G_PARRY_L)], [0.9, mirror(G_PARRY_L)]], 0.9, false))
		lib.add_animation("bloqueio", _anim([[0.0, G_READY], [0.18, G_BLOCK], [0.9, G_BLOCK]], 0.9, false))
		lib.add_animation("comemora", _anim([[0.0, G_READY], [0.3, G_FIST], [0.6, G_READY], [0.9, G_FIST], [1.2, G_READY]], 1.2, true))
		lib.add_animation("saida", _anim([[0.0, G_READY], [0.14, P_RUN_A], [0.28, mirror(P_RUN_B)], [0.42, mirror(P_RUN_A)], [0.6, G_SPREAD], [1.0, G_SPREAD]], 1.0, false))
		lib.add_animation("pes", _anim([[0.0, G_READY], [0.16, G_FEET], [0.9, G_FEET]], 0.9, false))
		lib.add_animation("lancamento", _anim([[0.0, G_READY], [0.25, G_THROW_BACK], [0.42, G_THROW_REL], [0.8, G_READY]], 0.8, false))
		lib.add_animation("tiro", _anim([[0.0, P_RUN_B], [0.14, P_KICK_BACK], [KICK_HIT, P_KICK_HIT], [0.42, P_KICK_FOLLOW], [0.8, P_IDLE]], 0.8, false))
		lib.add_animation("corrida", _anim([[0.0, P_RUN_A], [0.15, P_RUN_B], [0.3, mirror(P_RUN_A)], [0.45, mirror(P_RUN_B)], [0.6, P_RUN_A]], 0.6, true))
	else:
		lib.add_animation("idle", _anim([[0.0, P_IDLE], [0.9, P_IDLE2], [1.8, P_IDLE]], 1.8, true))
		lib.add_animation("preparo", _anim([[0.0, P_PREP], [0.5, P_PREP2], [1.0, P_PREP]], 1.0, true))
		lib.add_animation("corrida", _anim([[0.0, P_RUN_A], [0.15, P_RUN_B], [0.3, mirror(P_RUN_A)], [0.45, mirror(P_RUN_B)], [0.6, P_RUN_A]], 0.6, true))
		lib.add_animation("chute", _anim([[0.0, P_RUN_B], [0.14, P_KICK_BACK], [KICK_HIT, P_KICK_HIT], [0.42, P_KICK_FOLLOW], [0.8, P_IDLE]], 0.8, false))
		lib.add_animation("comemora", _anim([[0.0, P_IDLE], [0.25, P_CEL_UP], [0.55, P_IDLE], [0.85, P_PLANE_L], [1.35, mirror(P_PLANE_L)],
			[1.85, P_PLANE_L], [2.2, P_CEL_UP], [2.6, P_IDLE]], 2.6, true))
		lib.add_animation("lamento", _anim([[0.0, P_IDLE], [0.35, P_LAMENT], [1.6, P_LAMENT]], 1.6, false))
		# defesa (Fase 04)
		lib.add_animation("bote", _anim([[0.0, P_PREP], [0.16, D_LUNGE], [0.5, D_LUNGE], [0.8, P_PREP]], 0.8, false))
		lib.add_animation("carrinho", _anim([[0.0, P_RUN_B], [0.12, D_FALL_MID], [0.26, D_SLIDE], [0.9, D_SLIDE]], 0.9, false))
		lib.add_animation("intercepta", _anim([[0.0, P_PREP], [0.18, D_REACH], [0.55, D_REACH], [0.8, P_PREP]], 0.8, false))
		lib.add_animation("bloqueio", _anim([[0.0, P_PREP], [0.14, D_BLOCK], [0.7, D_BLOCK]], 0.7, false))
		lib.add_animation("ombro", _anim([[0.0, P_PREP], [0.16, D_SHOULDER], [0.4, D_SHOULDER], [0.7, P_PREP]], 0.7, false))
		lib.add_animation("queda", _anim([[0.0, D_WOBBLE], [0.18, D_FALL_MID], [0.36, D_DOWN], [1.2, D_DOWN]], 1.2, false))
		lib.add_animation("levanta", _anim([[0.0, D_DOWN], [0.35, D_KNEEL], [0.7, P_PREP], [0.9, P_IDLE]], 0.9, false))
		lib.add_animation("caminha", _anim([[0.0, P_WALK_A], [0.28, P_WALK_B], [0.56, mirror(P_WALK_A)], [0.84, mirror(P_WALK_B)], [1.12, P_WALK_A]], 1.12, true))
		lib.add_animation("aplaude", _anim([[0.0, P_CLAP_O], [0.14, P_CLAP_C], [0.28, P_CLAP_O]], 0.28, true))
		lib.add_animation("taca", _anim([[0.0, P_IDLE], [0.3, P_CROUCH], [0.6, P_TROPHY], [1.0, P_TROPHY2], [1.4, P_TROPHY], [1.8, P_TROPHY2]], 1.8, false))
		lib.add_animation("taca_loop", _anim([[0.0, P_TROPHY], [0.4, P_TROPHY2], [0.8, P_TROPHY]], 0.8, true))
		lib.add_animation("pula", _anim([[0.0, P_CROUCH], [0.2, P_JUMP], [0.42, P_CEL_UP], [0.6, P_CROUCH]], 0.6, true))
		lib.add_animation("desequilibrio", _anim([[0.0, P_RUN_B], [0.15, D_WOBBLE], [0.35, mirror(D_WOBBLE)], [0.55, D_WOBBLE], [0.85, P_PREP]], 0.85, false))
	ap.add_animation_library("", lib)
	ap.play("espera" if keeper else "idle")
	ap.advance(0.0)

## Momento em que o pé encontra a bola dentro da animação "chute".
const KICK_HIT := 0.27
