class_name HeroAnim
extends Control
## v19.5: o herói ANIMADO, quadro a quadro, a partir da folha de sprites enviada pelo usuário
## (camisa 10: andar, correr, conduzir, chutar, passe, comemorar, carrinho, cabeceio, lesão).
## A folha foi recortada por tools/hero_anim_v195.py em um atlas + uma máscara de materiais
## (uniforme principal, uniforme secundário, pele, cabelo). O shader troca as cores mantendo o
## sombreado original: o uniforme vira o do clube e pele/cabelo viram os do herói escolhido.
## Os quadros olham para a direita; flip = true espelha. O ponto dos pés é a base-centro do
## controle (ou `foot`, se definido).

signal finished(anim: String)

const META := "res://data/players/hero_anim.json"
const TEX := "res://assets/players/anim/heroi_anim.png"
const MASK := "res://assets/players/anim/heroi_anim_mask.png"
## v21.5: segundo atlas, com as 15 folhas de animação enviadas pelo usuário (cabeceio, peixinho,
## bicicleta, voleio, chute colocado, interceptação, carrinho, elástico, pedalada, proteção de
## bola, corridas de frente/costas, arrancada e a pose). Os quadros dele têm um 7o número (1).
const TEX2 := "res://assets/players/anim/heroi_anim2.png"
const MASK2 := "res://assets/players/anim/heroi_anim2_mask.png"

const SHADER := """
shader_type canvas_item;
uniform sampler2D mask_tex : filter_nearest;
uniform vec4 kit1 : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 kit2 : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform vec4 skin : source_color = vec4(0.85, 0.5, 0.26, 1.0);
uniform vec4 hair : source_color = vec4(0.28, 0.16, 0.12, 1.0);
uniform vec4 ref1 : source_color = vec4(0.53, 0.04, 0.02, 1.0);
uniform vec4 ref2 : source_color = vec4(0.14, 0.09, 0.08, 1.0);
uniform vec4 refs : source_color = vec4(0.85, 0.5, 0.26, 1.0);
uniform vec4 refh : source_color = vec4(0.28, 0.16, 0.12, 1.0);
uniform float use_kit = 1.0;
uniform float use_skin = 0.0;
uniform float use_hair = 0.0;
uniform float flash = 0.0;
uniform float show_num = 0.0;
uniform float soft = 0.0;      // v21.5: arte pintada (atlas novo): menos contraste na troca de cor
varying vec4 vcol;

void vertex() { vcol = COLOR; }

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
// mantém o claro/escuro do pixel original em volta do tom médio da classe
vec3 tone(vec3 src, vec3 ref, vec3 target) {
	float k = pow(clamp(luma(src) / max(luma(ref), 0.02), 0.0, 4.0), 0.8);
	k = mix(k, 0.55 + 0.45 * k, soft);
	k = mix(k, clamp(k, 0.6, 1.35), soft);
	vec3 c = target * clamp(k, 0.22, 2.1);
	// alvo muito escuro: os realces viram cinza em vez de sumir
	c += vec3(max(k - 1.0, 0.0) * 0.12 * (1.0 - luma(target)));
	return clamp(c, 0.0, 1.0);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float m = texture(mask_tex, UV).r;
	vec3 c = t.rgb;
	if (m > 0.05 && m <= 0.12) {
		// v19.6: número dourado da camisa. A folha veio com o "10" desenhado; quem não veste
		// a 10 (companheiros, adversários, herói com outro número) fica com a camisa lisa.
		if (show_num < 0.5) {
			vec3 base = use_kit > 0.5 ? kit1.rgb : ref1.rgb;
			c = base * (0.82 + 0.22 * clamp(luma(t.rgb) / 0.6, 0.0, 1.0));
		}
	}
	else if (m > 0.12 && m < 0.37) { if (use_kit > 0.5) c = tone(c, ref1.rgb, kit1.rgb); }
	else if (m >= 0.37 && m < 0.62) { if (use_kit > 0.5 && soft < 0.5) c = tone(c, ref2.rgb, kit2.rgb); }
	else if (m >= 0.62 && m < 0.87) { if (use_skin > 0.5) c = tone(c, refs.rgb, skin.rgb); }
	else if (m >= 0.87) { if (use_hair > 0.5) c = tone(c, refh.rgb, hair.rgb); }
	c = mix(c, vec3(1.0), flash);
	COLOR = vec4(c, t.a) * vcol;
}
"""

static var _meta: Dictionary = {}
static var _tex: Texture2D
static var _mask: Texture2D
static var _shader: Shader
static var _tex2: Texture2D
static var _mask2: Texture2D

var anim := "frente"
var t := 0.0
var speed := 1.0
var playing := true
var flip := false
var px := 3.0                  # pixels de tela por pixel da folha
var foot := Vector2(-1, -1)     # ponto dos pés (local); padrão = base-centro do controle
var shadow := true
var rot := 0.0                 # v19.6: giro em volta dos pés (mergulho do goleiro)
var lift := 0.0                # v21.4: altura do corpo acima do chão (salto), em px de tela; a sombra fica no chão
var squash := Vector2.ONE      # v21.4: amassa/estica o corpo (decolagem e aterrissagem do salto)
var _ended := false
var _atlas := 0                 # atlas da máscara ligada no material agora

static func meta() -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists(META):
		var j = JSON.parse_string(FileAccess.get_file_as_string(META))
		if j is Dictionary: _meta = j
	return _meta

static func available() -> bool:
	return not meta().is_empty() and ResourceLoader.exists(TEX) and ResourceLoader.exists(MASK)

static func has_anim(n: String) -> bool:
	var a: Dictionary = meta().get("anims", {}).get(n, {})
	if a.is_empty(): return false
	return not bool(a.get("hd", false)) or ResourceLoader.exists(TEX2)

## v21.5: as animações das folhas novas estão no jogo?
static func hd_ready() -> bool:
	return available() and has_anim("colocado") and has_anim("elastico")

## Instante (s, velocidade 1) do contato com a bola, ou -1.
static func hit_time(n: String) -> float:
	var a: Dictionary = meta().get("anims", {}).get(n, {})
	if not a.has("hit"): return -1.0
	return (float(a.hit) + 0.35) / float(a.fps)

## Duração (s) de uma animação sem loop, na velocidade 1.
static func length_of(n: String) -> float:
	var a: Dictionary = meta().get("anims", {}).get(n, {})
	if a.is_empty(): return 0.0
	return float((a.frames as Array).size()) / float(a.fps)

## Cria o herói animado já com as cores do herói e do uniforme (cols = [principal, secundária]).
static func make(hero_id: String, cols: Array = [], anim_name: String = "frente", scale_px: float = 3.0) -> HeroAnim:
	var h := HeroAnim.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.px = scale_px
	h.setup(hero_id, cols)
	h.play(anim_name)
	return h

func setup(hero_id: String, cols: Array = []) -> void:
	if not available(): return
	if _tex == null:
		_tex = load(TEX)
		_mask = load(MASK)
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	_atlas = -1
	_bind_atlas(0, mat)
	set_kit(cols, mat)
	var hc: Dictionary = _meta.get("heroes", {}).get(hero_id, {})
	if hero_id == PlayerLook.ID: hc = PlayerLook.anim_colors(PlayerLook.of_career())   # v22.9: pele e cabelo do editor
	var sk := String(hc.get("skin", ""))
	var hr := String(hc.get("hair", ""))
	mat.set_shader_parameter("use_skin", 1.0 if sk != "" else 0.0)
	mat.set_shader_parameter("use_hair", 1.0 if hr != "" else 0.0)
	if sk != "": mat.set_shader_parameter("skin", Color(sk))
	if hr != "": mat.set_shader_parameter("hair", Color(hr))
	material = mat

## v21.5: carrega o atlas novo (5 MB). A tela de carregamento chama isto na fila dela, para a
## primeira cena de gol não travar; se ainda não carregou, o primeiro quadro novo carrega.
static func warm_hd() -> void:
	if _tex2 == null and ResourceLoader.exists(TEX2) and ResourceLoader.exists(MASK2):
		_tex2 = load(TEX2)
		_mask2 = load(MASK2)

## Liga a máscara e os tons de referência do atlas (0 = folha da v19.5, 1 = folhas da v21.5).
func _bind_atlas(i: int, mat: ShaderMaterial = null) -> void:
	var m: ShaderMaterial = mat if mat != null else material as ShaderMaterial
	if m == null or i == _atlas: return
	_atlas = i
	m.set_shader_parameter("mask_tex", _mask2 if i == 1 and _mask2 != null else _mask)
	m.set_shader_parameter("soft", 1.0 if i == 1 else 0.0)
	var ref: Dictionary = _meta.get("ref_hd" if i == 1 else "ref", {})
	m.set_shader_parameter("ref1", Color(String(ref.get("kit1", "#880b06"))))
	m.set_shader_parameter("ref2", Color(String(ref.get("kit2", "#231715"))))
	m.set_shader_parameter("refs", Color(String(ref.get("skin", "#d88142"))))
	m.set_shader_parameter("refh", Color(String(ref.get("hair", "#472820"))))

## v21.5: onde fica (no controle) o contato com a bola da animação atual, no quadro do contato.
func contact_point() -> Vector2:
	var a: Dictionary = meta().get("anims", {}).get(anim, {})
	var p := foot if foot.x >= 0.0 else Vector2(size.x * 0.5, size.y)
	if not a.has("hit"): return p
	var f: Array = meta().get("frames", {}).get(String((a.frames as Array)[int(a.hit)]), [])
	if f.size() < 6: return p
	var c: Array = a.get("contact", [0.8, 0.9])
	var s := px * float(a.get("k", 1.0))
	var loc := Vector2(float(f[2]) * float(c[0]) - float(f[4]), float(f[3]) * float(c[1]) - float(f[5]))
	return p - Vector2(0, lift) + Vector2(loc.x * (-s if flip else s), loc.y * s)

## Troca o uniforme (cores do clube). Sem cores, fica o vermelho e preto original da folha.
func set_kit(cols: Array, mat: ShaderMaterial = null) -> void:
	var m: ShaderMaterial = mat if mat != null else material as ShaderMaterial
	if m == null: return
	if cols.size() >= 2:
		var c0: Color = cols[0]
		var c1: Color = cols[1]
		# uniforme de uma cor só (ou quase): o secundário escurece para os calções não sumirem
		if absf(c0.get_luminance() - c1.get_luminance()) < 0.06 and absf(c0.h - c1.h) < 0.05: c1 = c0.darkened(0.55)
		m.set_shader_parameter("kit1", c0)
		m.set_shader_parameter("kit2", c1)
		m.set_shader_parameter("use_kit", 1.0)
	else:
		m.set_shader_parameter("use_kit", 0.0)

## v19.6: mostra o "10" dourado da folha (só faz sentido para quem veste a camisa 10).
func set_number(show: bool) -> void:
	if material is ShaderMaterial: (material as ShaderMaterial).set_shader_parameter("show_num", 1.0 if show else 0.0)

## O herói da carreira veste a 10? (sem carreira carregada, mostra: é a arte original)
static func hero_wears_ten() -> bool:
	var gm = Engine.get_main_loop().root.get_node_or_null("GameManager") if Engine.get_main_loop() is SceneTree else null
	if gm == null or (gm.s as Dictionary).is_empty(): return true
	return int(gm.s.get("num", 10)) == 10

func set_flash(v: float) -> void:
	if material is ShaderMaterial: (material as ShaderMaterial).set_shader_parameter("flash", v)

func play(n: String, restart: bool = true) -> void:
	if not has_anim(n): return
	if restart or n != anim:
		t = 0.0
	anim = n
	_ended = false
	playing = true
	queue_redraw()

## v21.4: congela um quadro de uma animação (pose de comemoração). Continua redesenhando, então
## dá para mover os pés, girar e pular com tweens enquanto a pose fica parada.
func hold(n: String, idx: int) -> void:
	if not has_anim(n): return
	var a: Dictionary = meta().get("anims", {}).get(n, {})
	play(n)
	speed = 0.0
	t = (float(clampi(idx, 0, (a.frames as Array).size() - 1)) + 0.25) / float(a.fps)
	queue_redraw()

func frame_key() -> String:
	var a: Dictionary = meta().get("anims", {}).get(anim, {})
	if a.is_empty(): return ""
	var fr: Array = a.frames
	var i := int(floor(t * float(a.fps)))
	if bool(a.loop): i = posmod(i, fr.size())
	else: i = clampi(i, 0, fr.size() - 1)
	return String(fr[i])

## Índice do quadro atual (para sincronizar efeitos, ex.: a bola sai no quadro do chute).
func frame_index() -> int:
	var a: Dictionary = meta().get("anims", {}).get(anim, {})
	if a.is_empty(): return 0
	var i := int(floor(t * float(a.fps)))
	return posmod(i, (a.frames as Array).size()) if bool(a.loop) else mini(i, (a.frames as Array).size() - 1)

func _process(d: float) -> void:
	if not playing: return
	t += d * speed
	var a: Dictionary = meta().get("anims", {}).get(anim, {})
	if not a.is_empty() and not bool(a.loop) and not _ended and t * float(a.fps) >= float((a.frames as Array).size()):
		_ended = true
		finished.emit(anim)
	queue_redraw()

func _draw() -> void:
	if _tex == null: return
	var fk := frame_key()
	var f: Array = meta().get("frames", {}).get(fk, [])
	if f.size() < 6: return
	var at := int(f[6]) if f.size() > 6 else 0
	if at == 1 and _tex2 == null: warm_hd()
	if at == 1 and _tex2 == null: return
	var tex: Texture2D = _tex2 if at == 1 else _tex
	_bind_atlas(at)
	var p := foot if foot.x >= 0.0 else Vector2(size.x * 0.5, size.y)
	# "k": a linha de frente/costas foi desenhada maior na folha; iguala ao tamanho das outras poses
	var s := px * float(meta().get("anims", {}).get(anim, {}).get("k", 1.0))
	var w := float(f[2])
	var h := float(f[3])
	var anc := Vector2(float(f[4]), float(f[5]))
	if shadow:
		# no salto a sombra fica no chão, menor e mais clara
		var lk := clampf(1.0 - lift / maxf(h * s, 1.0), 0.35, 1.0)
		var sw := w * s * 0.42 * lk
		draw_set_transform(p, 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, sw, Color(0, 0, 0, 0.28 * lk))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(p - Vector2(0, lift), rot, Vector2((-s if flip else s) * squash.x, s * squash.y))
	draw_texture_rect_region(tex, Rect2(-anc, Vector2(w, h)), Rect2(float(f[0]), float(f[1]), w, h))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
