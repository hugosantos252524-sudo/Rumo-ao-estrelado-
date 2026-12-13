class_name LoadingStage3D
extends SubViewportContainer
## v23.1 TELA DE CARREGAMENTO 3D: o jogador blocado (o mesmo P3DRig da partida e do criador) no
## estádio à noite, numa sequência de 9 s que roda em ciclo enquanto o jogo carrega:
##   0-1 parado ao lado da bola (respira) · 1-2 olha a bola e ajeita o pé · 2-3 começa a andar
##   3-4 corrida curta · 4-5 últimas passadas e pé de apoio · 5-6 chute (a bola sai com física real)
##   6-7 acompanha o chute e recupera · 7-8 levanta a cabeça e olha o gol · 8-9 cruza os braços.
## Entre um ciclo e outro uma bola nova rola até a frente dele e o ciclo seguinte parte de onde ele
## está (sem teleporte e sem reiniciar a cena). Nada aqui decide o carregamento: a tela só chama
## step(dt) e, no fim, finish() (pose de braços cruzados pelo caminho mais curto).
## Também aquece os shaders do 3D (jogador, gramado, torcida) antes da primeira partida.

const CYCLE := 9.0
const T_WALK := 2.1       # começa a andar
const T_RUN := 3.0        # corrida curta
const T_KICK := 4.72      # começa a animação do chute (câmera lenta leve)
const KICK_K := 0.45      # velocidade da animação do chute (0,27 s / 0,45 = contato 0,6 s depois)
const T_HIT := T_KICK + P3DRig.KICK_HIT / KICK_K
const T_LOOK := 6.55
const T_CROSS := 7.95
const BALL_AHEAD := Vector3(-0.32, 0.0, 0.45)   # bola em relação ao pé de apoio no contato (chute de direita, de frente para +Z)
const START := Vector3(-3.0, 0.0, 19.0)    # de costas para o gol: o gol e a arquibancada de trás ficam no fundo
const PROFILE := {"shrink": 2, "shadows": true, "fog": true, "flares": false, "crowd": 1100, "outline": true, "particles": 0.6}
const PROFILE_LOW := {"shrink": 3, "shadows": false, "fog": false, "flares": false, "crowd": 450, "outline": false, "particles": 0.3}

var sv: SubViewport
var world: P3DWorld
var hero: P3DRig
var ball: P3DBall
var cam: Camera3D
var key_light: OmniLight3D
var rim_light: OmniLight3D
var t := 0.0              # tempo dentro do ciclo
var loops := 0            # ciclos completos
var kicks := 0
var anchor := START       # onde o ciclo atual começou
var dist := 0.0           # distância da corrida (calculada pela curva de velocidade)
var finishing := false
var low := false
## v23.2: modo vitrine do MENU PRINCIPAL (jogador parado de perto + estátua cinza ao fundo, sem chute)
var menu := false
var statue: P3DRig
var auto_step := false     # o próprio palco avança a cada quadro (o menu usa assim)

func _process(dt: float) -> void:
	if auto_step and is_visible_in_tree(): step(dt)
var _kicked := false
var _ball_live := false
var _roll_from := Vector3.ZERO
var _roll_to := Vector3.ZERO
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _anim := ""

func _ready() -> void:
	name = "Palco3D"
	stretch = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = P3DArt.PIXEL_POST
	post.shader = sh
	material = post
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	world = P3DWorld.new()
	world.atmos = {"tier": "grande", "time": "noite", "weather": "sol", "home": [Color("#c4182c"), Color("#17171c")], "away": [], "screen": "", "home_name": ""}
	sv.add_child(world)
	world.set_excite(0.45)
	cam = Camera3D.new()
	cam.fov = 27.0
	cam.near = 0.05
	cam.far = 200.0
	sv.add_child(cam)
	cam.current = true
	hero = P3DRig.make(_kit())
	hero.name = "Jogador"
	sv.add_child(hero)
	var lk := _look()
	if not lk.is_empty(): hero.apply_look(lk)
	hero.set_expr("confiante")
	_add_anims()
	# luz principal no jogador e luz de recorte atrás (o estádio já tem os refletores)
	key_light = OmniLight3D.new()
	key_light.light_color = Color("#fff1dc")
	key_light.light_energy = 1.1
	key_light.omni_range = 7.0
	key_light.shadow_enabled = false
	sv.add_child(key_light)
	rim_light = OmniLight3D.new()
	rim_light.light_color = Color("#ff5a4a")
	rim_light.light_energy = 1.4
	rim_light.omni_range = 5.0
	sv.add_child(rim_light)
	ball = P3DBall.new()
	ball.name = "Bola"
	sv.add_child(ball)
	dist = _s(CYCLE)
	set_low(low)
	if menu:
		_menu_setup()
		return
	_start_cycle(true)

## Qualidade baixa: sombra, neblina, brilhos e torcida reduzidos, resolução interna menor.
func set_low(v: bool) -> void:
	low = v
	var p: Dictionary = PROFILE_LOW if v else PROFILE
	stretch_shrink = int(p.shrink)
	if world and world.sun: world.apply_profile(p)
	P3DArt.set_outline(bool(p.outline))

func _kit() -> Dictionary:
	if GameManager.has_career():
		var s: Dictionary = GameManager.s
		var k := Lance3D.kit_for(Data.team_colors(String(s.get("club", ""))), int(s.get("num", 10)))
		return k
	# jogador da referência: vermelho e preto, camisa 10
	return {"shirt": Color("#b5121b"), "shorts": Color("#17171c"), "socks": Color("#17171c"), "num": Color("#ffffff"), "number": "10"}

## Visual do jogador da referência (sem carreira aberta): cabelo cacheado, listrado vermelho e preto,
## chuteira laranja. Com carreira, é o jogador criado pelo dono do save.
const REF_LOOK := {"hair": "H14", "hair_col": "#3a2216", "skin": "#d9a070", "expr": "confiante", "kit": "listrado",
	"kit_c1": "#b5121b", "kit_c2": "#17171c", "boots": "BT01", "boots_c1": "#ff6a1a", "boots_c2": "#ffffff"}

func _look() -> Dictionary:
	if GameManager.has_career():
		var lk: Variant = GameManager.s.get("look", {})
		if lk is Dictionary and not (lk as Dictionary).is_empty(): return lk
	return REF_LOOK

## Poses da abertura (somam-se à biblioteca compartilhada dos jogadores de linha, uma vez só).
func _add_anims() -> void:
	var lib: AnimationLibrary = hero.ap.get_animation_library("")
	if lib.has_animation("ld_cruza"): return
	var idle := P3DRig.P_IDLE
	var look_ball := {"spine": Vector3(-0.14, 0, 0), "head": Vector3(0.42, 0, 0), "arm_l": Vector3(0, 0, -0.16), "arm_r": Vector3(0, 0, 0.16),
		"fore_l": Vector3(0.25, 0, 0), "fore_r": Vector3(0.25, 0, 0)}
	var foot_up := look_ball.merged({"leg_r": Vector3(0.22, 0, 0), "shin_r": Vector3(-0.42, 0, 0), "_y": -0.012})
	lib.add_animation("ld_olha", hero._anim([[0.0, idle], [0.35, look_ball.merged({"_e": "out"})], [0.58, foot_up],
		[0.8, look_ball.merged({"_e": "in"})], [1.0, look_ball]], 1.0, false, "ritmo"))
	var chin_up := {"spine": Vector3(0.06, 0, 0), "head": Vector3(-0.2, 0, 0), "arm_l": Vector3(0, 0, -0.2), "arm_r": Vector3(0, 0, 0.2),
		"fore_l": Vector3(0.22, 0, 0), "fore_r": Vector3(0.22, 0, 0)}
	lib.add_animation("ld_olha_gol", hero._anim([[0.0, idle], [0.45, chin_up.merged({"_e": "out"})], [1.0, chin_up.merged({"_y": -0.01})],
		[1.4, chin_up]], 1.4, false, "ritmo"))
	var cross := {"spine": Vector3(0.05, 0, 0), "head": Vector3(-0.08, 0, 0), "arm_l": Vector3(0.62, 0, -0.08), "arm_r": Vector3(0.58, 0, 0.08),
		"fore_l": Vector3(1.05, 0, 0.95), "fore_r": Vector3(1.15, 0, -0.95)}
	var cross2 := cross.merged({"_y": -0.012, "spine": Vector3(0.03, 0, 0)})
	lib.add_animation("ld_cruza", hero._anim([[0.0, cross], [1.0, cross2], [2.0, cross]], 2.0, true, "suave"))

# ---------------------------------------------------------------- linha do tempo

## Velocidade do corpo (m/s) no instante x do ciclo: anda, corre, encurta as passadas e para no chute.
func _v(x: float) -> float:
	if x < T_WALK: return 0.0
	if x < T_RUN: return lerpf(0.3, 0.8, (x - T_WALK) / (T_RUN - T_WALK))
	if x < 4.1: return lerpf(0.8, 1.35, (x - T_RUN) / (4.1 - T_RUN))
	if x < T_KICK: return lerpf(1.35, 0.9, (x - 4.1) / (T_KICK - 4.1))
	if x < T_HIT: return lerpf(0.9, 0.0, pow((x - T_KICK) / (T_HIT - T_KICK), 0.7))
	return 0.0

## Distância percorrida até o instante x: tabela integrada uma vez (passos de 1/240 s) e interpolada.
var _tab := PackedFloat32Array()
const TAB_HZ := 240.0

func _build_tab() -> void:
	var n := int(CYCLE * TAB_HZ) + 2
	_tab.resize(n)
	var acc := 0.0
	_tab[0] = 0.0
	for i in range(1, n):
		var u := (float(i) - 0.5) / TAB_HZ
		acc += _v(u) / TAB_HZ
		_tab[i] = acc

func _s(x: float) -> float:
	if _tab.is_empty(): _build_tab()
	var f := clampf(x, 0.0, CYCLE) * TAB_HZ
	var i := mini(int(f), _tab.size() - 2)
	return lerpf(_tab[i], _tab[i + 1], f - float(i))

const FWD := Vector3(0, 0, 1)

func _start_cycle(first: bool) -> void:
	t = 0.0
	_kicked = false
	_ball_live = false
	hero.position = anchor
	hero.rotation = Vector3(0, PI, 0)    # o boneco olha para -Z; aqui ele corre para +Z (para a câmera)
	_play("idle", 0.0 if first else 0.5)
	var spot := anchor + FWD * dist + BALL_AHEAD + Vector3(0, P3DBall.R, 0)
	if first:
		ball.place(spot)
		_roll_from = spot
		_roll_to = spot
		_cam_pos = _cam_goal_pos()
		_cam_look = _cam_goal_look()
		cam.global_position = _cam_pos
		cam.look_at(_cam_look, Vector3.UP)

func _play(n: String, blend := 0.2) -> void:
	if _anim == n: return
	_anim = n
	hero.play(n, blend)

## Avança o palco (chamado pela tela a cada quadro com o dt real).
func step(dt: float) -> void:
	dt = minf(dt, 0.1)
	t += dt
	if menu:
		_menu_step(dt)
		return
	if finishing:
		_play("ld_cruza", 0.35)
	elif t < 1.0:
		_play("idle")
	elif t < T_WALK:
		_play("ld_olha", 0.25)
	elif t < T_RUN + 0.2:
		_play("caminha", 0.18)
	elif t < T_KICK:
		_play("corrida", 0.12)    # mesma fase da caminhada (P3DRig.play): mistura curta basta
	elif t < T_LOOK:
		_play("chute", 0.12)
	elif t < T_CROSS:
		_play("ld_olha_gol", 0.35)
	else:
		_play("ld_cruza", 0.45)
	# animação: o passo das pernas acompanha a velocidade do corpo (pé não desliza)
	var v := 0.0 if finishing else _v(t)
	var k := 1.0
	# Fase 7: nas passadas (caminha/corrida) o P3DRig usa o deslocamento do corpo e o pé fica preso
	# ao chão, então recebe o dt real (um dt escalado distorcia a velocidade medida e esticava a
	# mistura entre caminhada e corrida). Parado no lugar, o fator ainda acalma o ritmo.
	if _anim == "caminha": k = 1.0 if v > 0.25 else 0.35
	elif _anim == "corrida": k = 1.0 if v > 0.25 else 0.32
	elif _anim == "chute": k = KICK_K
	hero.step(dt * k)
	if not finishing:
		hero.position = anchor + FWD * minf(_s(t), dist)
		if not _kicked and t >= T_HIT:
			_kick()
	_step_ball(dt)
	if t >= CYCLE and not finishing:
		loops += 1
		anchor = hero.position
		if anchor.z > 40.0: anchor = START    # longe demais do gol do fundo: recomeça no lugar de origem
		_start_cycle(false)
	# luzes acompanham o jogador
	key_light.position = hero.position + Vector3(2.4, 2.6, -1.6)
	rim_light.position = hero.position + Vector3(-1.6, 2.2, 1.8)
	world.step(dt)
	_camera(dt)

func _kick() -> void:
	_kicked = true
	kicks += 1
	_ball_live = true
	# a bola sai com física de verdade (gravidade, efeito, quique e atrito da P3DBall)
	ball.kick(Vector3(-4.2, 3.0, 16.5), 0.5)
	AudioManager.sfx("kick")

func _step_ball(dt: float) -> void:
	if _ball_live:
		ball.step(dt)
		# saiu do quadro e longe: some e espera o próximo ciclo (o estádio não precisa da bola)
		if ball.position.z > hero.position.z + 18.0 or ball.position.y < -1.0:
			_ball_live = false
			ball.visible = false
	# a próxima bola rola até a frente do jogador enquanto ele cruza os braços
	if t >= T_CROSS and not finishing:
		var next_spot := hero.position + FWD * dist + BALL_AHEAD + Vector3(0, P3DBall.R, 0)
		if _roll_to != next_spot:
			_roll_to = next_spot
			_roll_from = next_spot + Vector3(-3.4, 0, -1.6)
			_ball_live = false
			ball.place(_roll_from)
			ball.visible = true
		var u := clampf((t - T_CROSS) / (CYCLE - T_CROSS - 0.05), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 2.6)      # rola e freia
		var prev := ball.position
		ball.position = _roll_from.lerp(_roll_to, e)
		var mv := ball.position - prev
		if ball.mesh and mv.length() > 0.0001:
			ball.mesh.rotate(Vector3.UP.cross(mv).normalized(), mv.length() / P3DBall.R)

# ---------------------------------------------------------------- câmera

## Câmera de três quartos à frente do jogador, um pouco abaixo da cabeça (o jogador fica grande e o
## fundo mostra a arquibancada). Segue o meio do caminho entre ele e a bola, com atraso suave.
const CAM_H := 1.7           # altura da câmera
const CAM_DIST := 8.0        # distância (na horizontal) do ponto de foco (v23.2: mais perto, jogador maior)
const CAM_PITCH := 6.0       # graus para baixo: o horizonte (arquibancada) fica no terço de cima
const CAM_SIDE := Vector3(0.17, 0.0, 0.985)    # de frente, um pouco de lado (rosto e camisa visíveis)

func _focus() -> Vector3:
	var f := hero.position.lerp(anchor + FWD * dist + BALL_AHEAD, 0.3)
	f.y = 0.0
	return f

func _cam_goal_pos() -> Vector3:
	return _focus() + CAM_SIDE.normalized() * CAM_DIST + Vector3(0, CAM_H, 0)

func _cam_goal_look() -> Vector3:
	return _cam_goal_pos() - CAM_SIDE.normalized() * 10.0 - Vector3(0, 10.0 * tan(deg_to_rad(CAM_PITCH)), 0)

func _camera(dt: float) -> void:
	var k := 1.0 - exp(-2.2 * dt)
	_cam_pos = _cam_pos.lerp(_cam_goal_pos(), k)
	_cam_look = _cam_look.lerp(_cam_goal_look(), k)
	cam.global_position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)

## O carregamento terminou: fecha na pose de braços cruzados (sem esperar o ciclo acabar).
func finish() -> void:
	finishing = true

## Para o teste: posição do jogador e da bola na tela (0..1) e se estão visíveis.
func on_screen(p: Vector3, margin := 0.0) -> bool:
	if cam.is_position_behind(p): return false
	var s := cam.unproject_position(p)
	var vs := Vector2(sv.size)
	return s.x >= vs.x * margin and s.x <= vs.x * (1.0 - margin) and s.y >= vs.y * margin and s.y <= vs.y * (1.0 - margin)

# ---------------------------------------------------------------- vitrine do menu (v23.2)

const MENU_POS := Vector3(9.0, 0.0, 12.0)    # fora da linha do gol: atrás dele só arquibancada

## O jogador de frente, de perto (rosto e camisa), e a estátua cinza dele ao fundo, à esquerda.
func _menu_setup() -> void:
	hero.position = MENU_POS
	hero.rotation = Vector3(0, PI - 0.22, 0)
	_play("idle", 0.0)
	ball.visible = false
	statue = P3DRig.make({"shirt": Color("#6e6e74"), "shorts": Color("#5a5a60"), "socks": Color("#5a5a60"), "num": Color("#8a8a90"), "number": ""})
	statue.name = "Estatua"
	sv.add_child(statue)
	var lk := _look().duplicate()
	lk.merge({"skin": "#86868c", "hair_col": "#5e5e64", "kit_c1": "#76767c", "kit_c2": "#5a5a60", "boots_c1": "#6a6a70", "boots_c2": "#7a7a80"}, true)
	statue.apply_look(lk)
	statue.set_expr("confiante")
	statue.position = MENU_POS + Vector3(-1.7, -3.3, -9.0)
	statue.scale = Vector3.ONE * 3.4
	statue.rotation = Vector3(0, PI + 0.3, 0)
	statue.play("idle", 0.0)
	statue.step(0.0)
	statue.set_process(false)
	cam.fov = 30.0
	_menu_cam(0.0)

func _menu_cam(x: float) -> void:
	# respiração lenta da câmera (sem cortes): sobe e desce poucos centímetros e gira de leve
	var sway := sin(x * 0.35) * 0.18
	# enquadra do peito para cima no terço de cima da tela (os botões ficam embaixo)
	cam.global_position = MENU_POS + Vector3(-0.1 + sway, 1.25, 5.2)
	cam.look_at(MENU_POS + Vector3(-0.32, 0.8, 0.0), Vector3.UP)

func _menu_step(dt: float) -> void:
	hero.step(dt)
	key_light.position = hero.position + Vector3(1.6, 2.3, 2.0)
	rim_light.position = hero.position + Vector3(-1.4, 2.4, -1.2)
	world.step(dt)
	_menu_cam(t)
