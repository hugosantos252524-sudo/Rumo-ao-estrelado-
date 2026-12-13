class_name LiveField
extends Control
## v23.0 GAMEPLAY AO VIVO — Fase 1 (protótipo jogável): campo inteiro, o seu jogador, a bola, a câmera
## e o movimento. Base das próximas fases (passe e chute por gesto, companheiros e adversários com IA,
## partida completa, goleiro, faltas e pênaltis, ligação com a carreira).
##
## Controle por situação, SEM joystick:
##  - segure o dedo no campo: o jogador corre até aquele ponto. Quanto mais longe o dedo, mais rápido
##    (caminha, corre, dispara). Soltou: ele freia.
##  - encostou na bola solta: ela fica no pé (condução) e vai junto na corrida;
##  - dois toques rápidos com a bola: toque longo para a frente.
##  - v24.7: com a bola, deslize o dedo rápido e solte: chute na direção do gesto. Quanto mais rápido
##    o gesto, mais forte e mais alto o chute. O goleiro defende o que chega ao alcance dele.
##  - v24.9: um marcador (ligado pela tela de Treino) persegue quem está com a bola e tenta o bote.
##    Em velocidade de disparo é mais difícil de desarmar; bola solta perto dele, ele afasta.
## A câmera acompanha o jogador, mantém a bola na tela e abre o plano quando ele dispara.
##
## Esta fase NÃO chama o MatchEngine e NÃO grava nada (nem save, nem configuração).
## Usa o mesmo estádio, a mesma bola e os mesmos jogadores 3D do laboratório (nada duplicado).

signal closed

const PROFILES := {
	"ALTO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1750, "outline": true, "particles": 1.3, "shadow_hi": true},
	"EQUILIBRADO": {"shrink": 3, "shadows": true, "fog": true, "flares": true, "crowd": 1100, "outline": true, "particles": 1.0},
	"ECONOMICO": {"shrink": 4, "shadows": false, "fog": false, "flares": false, "crowd": 380, "outline": false, "particles": 0.4},
}
const KEEPER_A := {"shirt": Color("#f08a1c"), "shorts": Color("#1c1c24"), "socks": Color("#f08a1c"), "gloves": Color("#e8ff5a"), "num": Color("#1c1c24"), "number": "1"}
const KEEPER_B := {"shirt": Color("#2fbf71"), "shorts": Color("#1c1c24"), "socks": Color("#2fbf71"), "gloves": Color("#ffffff"), "num": Color("#1c1c24"), "number": "1"}

const STEP := 1.0 / 60.0       # passo fixo da simulação
const WALK := 2.2              # m/s
const RUN := 5.6
const SPRINT := 7.6
const ACCEL := 13.0            # m/s²
const BRAKE := 20.0
const TURN := 9.0              # rad/s (virar o corpo)
const TURN_BALL := 6.0         # com a bola o giro é mais curto
const SLOW_BALL := 0.9         # com a bola corre um pouco menos
const PICK_R := 0.85           # distância para dominar a bola solta
const DRIB_AHEAD := 0.8        # bola à frente do pé na condução (fica visível na frente das pernas)
const LONG_TOUCH := 13.0       # m/s do toque longo provisório
const DOUBLE_TAP := 0.32       # s entre os dois toques
const FLICK_T := 0.32          # v24.7: gesto de chute dura no máximo isto (s)
const FLICK_PX := 70.0         # e anda pelo menos isto na tela (px)
const SHOT_MIN := 15.0         # m/s do chute mais fraco
const SHOT_MAX := 29.0         # m/s do chute mais forte
const KEEPER_REACH := 1.9      # m: alcance do goleiro para os lados
const KEEPER_TOP := 2.25       # m: altura que ele alcança
const MARK_SPEED := 5.6        # v24.9: corrida do marcador (com a bola, só o disparo deixa ele para trás)
const MARK_ACCEL := 9.0
const TACKLE_R := 1.05         # m: distância do bote
const TACKLE_COOL := 1.3       # s entre um bote e outro
const KIT_MARK := {"shirt": Color("#c8202e"), "shorts": Color("#14141c"), "socks": Color("#c8202e"), "num": Color("#ffffff"), "number": "4"}
const KIT_MARK_B := {"shirt": Color("#1f4fc8"), "shorts": Color("#f2f2f2"), "socks": Color("#1f4fc8"), "num": Color("#ffffff"), "number": "4"}
const KIT_MARK_C := {"shirt": Color("#f2f2f2"), "shorts": Color("#14141c"), "socks": Color("#f2f2f2"), "num": Color("#14141c"), "number": "4"}

## Uniforme do marcador: o que mais contrasta com a camisa do seu time.
static func marker_kit(hero_kit: Dictionary) -> Dictionary:
	var hc: Color = hero_kit.get("shirt", Color("#c8202e"))
	var best: Dictionary = KIT_MARK
	var bd := -1.0
	for k in [KIT_MARK, KIT_MARK_B, KIT_MARK_C]:
		var c: Color = k.shirt
		var d := Vector3(c.r - hc.r, c.g - hc.g, c.b - hc.b).length()
		if d > bd:
			bd = d
			best = k
	return best
const CAM_BACK := 12.5
const CAM_UP := 13.0

var svc: SubViewportContainer
var sv: SubViewport
var cam: Camera3D
var world: LiveWorld
var hero: P3DRig
var ball: LiveBall
var keepers: Array[P3DRig] = []
var ring: MeshInstance3D       # anel embaixo do seu jogador (achar ele rápido na tela)
var mark: MeshInstance3D       # onde o dedo está apontando no campo
var profile_name := "EQUILIBRADO"

# estado do jogador
var hero_vel := Vector3.ZERO
var facing := Vector3(0, 0, -1)
var has_ball := false
var target := Vector3.ZERO
var steering := false
var _touch_ph := 0.0
var _pick_cool := 0.0
# toque
var _use_mouse := false
var _touching := false
var _last_tap := -10.0
var _last_tap_pos := Vector2.ZERO
var _down_t := -10.0
var _down_pos := Vector2.ZERO
var _down_ball := false
var _keeper_cool := 0.0
var _shot_live := false        # v24.7: a bola em jogo saiu de um chute do jogador (o goleiro reage)
var _kick_anim := 0.0          # v24.7: tempo restante da animação de chute (a corrida não a corta)
var _clock := 0.0
var _acc := 0.0
# câmera
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _cam_extra := 0.0
# bola fora / gol (reposição provisória)
var _restart_t := -1.0
var _restart_at := Vector3.ZERO
var last_event := ""
var _closing := false
# HUD
var _hint: Label
var _banner: Label
var _speed_lbl: Label
## Medidas do protótipo (testes e relatório). Não vai para o save.
var stats := {"dist": 0.0, "touches": 0, "max_speed": 0.0, "kicks": 0, "shots": 0, "saves": 0, "goals": 0, "lost": 0, "beaten": 0, "events": {}}
# marcador (v24.9)
var marker: P3DRig
var marker_on := false
var _mark_vel := Vector3.ZERO
var _mark_cool := 0.0
var _mark_anim := 0.0
var _mrng := RandomNumberGenerator.new()   # sorteio próprio do bote (não mexe no da carreira)
var _score_lbl: Label

func _ready() -> void:
	name = "CampoAoVivo"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_use_mouse = not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false))
	_build_view()
	_build_scene()
	_build_hud()
	var q := String(SaveManager.settings.get("lance3d_q", "auto")) if SaveManager.settings is Dictionary else "auto"
	# v24.2: com ALTA, respeita a queda do ALTO já medida nesta sessão
	set_profile("ECONOMICO" if q == "economico" else (preload("res://scripts/labs/pixel3d_goal_lab.gd").maxima_profile() if q == "maxima" else "EQUILIBRADO"))
	kickoff()

func set_profile(n: String) -> void:
	if not PROFILES.has(n): return
	profile_name = n
	var p: Dictionary = PROFILES[n]
	svc.stretch_shrink = int(p.shrink)
	world.apply_profile(p)
	P3DArt.set_outline(bool(p.outline))

# ---------------------------------------------------------------- construção

func _build_view() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#060914")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	svc = SubViewportContainer.new()
	svc.name = "Pixel3D"
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = P3DArt.PIXEL_POST
	post.shader = sh
	svc.material = post
	add_child(svc)
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(sv)
	var catcher := Control.new()
	catcher.name = "Toque"
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_on_input)
	add_child(catcher)

func _build_scene() -> void:
	world = LiveWorld.new()
	sv.add_child(world)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.05
	cam.far = 240.0
	sv.add_child(cam)
	cam.current = true
	hero = P3DRig.make(_hero_kit())
	hero.name = "Heroi"
	sv.add_child(hero)
	var lk := _hero_look()
	if not lk.is_empty(): hero.apply_look(lk)
	for k in [[KEEPER_A, 0.9, PI], [KEEPER_B, LiveWorld.LEN - 0.9, 0.0]]:
		var g := P3DRig.make(k[0], true)
		g.position = Vector3(0, 0, float(k[1]))
		g.rotation.y = float(k[2])
		sv.add_child(g)
		keepers.append(g)
	marker = P3DRig.make(marker_kit(_hero_kit()))
	marker.name = "Marcador"
	marker.visible = false
	sv.add_child(marker)
	_mrng.seed = 2490
	ring = _ring(0.62, 0.78, Color("#ffd21f"), 0.95)
	sv.add_child(ring)
	mark = _ring(0.28, 0.4, Color(1, 1, 1), 0.7)
	mark.visible = false
	sv.add_child(mark)
	ball = LiveBall.new()
	ball.name = "Bola"
	sv.add_child(ball)
	ball.event.connect(_on_ball_event)

## Anel achatado no chão (sem sombra, sem luz).
func _ring(r0: float, r1: float, c: Color, a: float) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = r0
	tm.outer_radius = r1
	tm.rings = 24
	tm.ring_segments = 4
	var m := MeshInstance3D.new()
	m.mesh = tm
	m.scale = Vector3(1, 0.05, 1)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(c, a)
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

## Uniforme e rosto do jogador criado (só leitura da carreira, se houver uma aberta).
func _hero_kit() -> Dictionary:
	if GameManager.has_career():
		var s: Dictionary = GameManager.s
		return Lance3D.kit_for(Data.team_colors(String(s.get("club", ""))), int(s.get("num", 10)))
	return {"number": "10"}

func _hero_look() -> Dictionary:
	if GameManager.has_career():
		var lk: Variant = GameManager.s.get("look", {})
		if lk is Dictionary: return lk
	return {}

func _build_hud() -> void:
	var band := ColorRect.new()
	band.color = Color(0.02, 0.03, 0.08, 0.55)
	band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = 150
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 28
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(UI.label("CAMPO AO VIVO", 34, UI.GOLD, true))
	tv.add_child(UI.label("Treino livre", 20, UI.MUTED))
	top.add_child(tv)
	var bt := UI.button("SAIR", close, "ghost", 72)
	bt.custom_minimum_size.x = 150
	top.add_child(bt)
	_score_lbl = UI.label("", 20, UI.WHITE, true)
	_score_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_score_lbl.offset_left = 24
	_score_lbl.offset_right = 560
	_score_lbl.offset_top = 112
	_score_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	add_child(_score_lbl)
	_speed_lbl = UI.label("", 22, UI.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_speed_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_speed_lbl.offset_left = -180
	_speed_lbl.offset_right = -28
	_speed_lbl.offset_top = 112
	_speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_speed_lbl)
	_banner = UI.label("", 64, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -340
	_banner.offset_right = 340
	_banner.offset_top = -200
	_banner.offset_bottom = -110
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)
	_hint = UI.label("Segure o dedo no campo para correr até lá.\nCom a bola: deslize rápido para chutar · dois toques: toque longo.", 22, UI.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_left = 24
	_hint.offset_right = -24
	_hint.offset_top = -150
	_hint.offset_bottom = -40
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_hint.add_theme_constant_override("shadow_offset_x", 2)
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_hint)

# ---------------------------------------------------------------- partida (protótipo)

## Bola no centro, jogador logo atrás, virado para o gol de ataque (z = 0).
func kickoff() -> void:
	ball.place(Vector3(0, LiveBall.R, LiveWorld.LEN * 0.5))
	hero.position = Vector3(0.6, 0, LiveWorld.LEN * 0.5 + 1.4)
	hero_vel = Vector3.ZERO
	facing = Vector3(0, 0, -1)
	hero.rotation.y = 0.0
	has_ball = false
	_shot_live = false
	steering = false
	_restart_t = -1.0
	_place_marker()
	hero.play("idle", 0.0)
	_snap_camera()

func close() -> void:
	if is_queued_for_deletion(): return
	if _closing: return
	_closing = true
	closed.emit()
	# adiado: o VOLTAR do Android chega aqui e no main no mesmo instante; assim o main ainda vê a
	# camada aberta e não troca a tela de baixo
	queue_free.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree(): close()

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_acc += dt
	var n := 0
	while _acc >= STEP and n < 6:
		_sim(STEP)
		_acc -= STEP
		n += 1
	if n == 6: _acc = 0.0
	_camera(dt)
	_speed_lbl.text = "%.1f m/s" % Vector3(hero_vel.x, 0, hero_vel.z).length()
	if _score_lbl and (int(stats.shots) > 0 or marker_on):
		_score_lbl.text = "Gols %d · Chutes %d · Defesas %d%s" % [int(stats.goals), int(stats.shots), int(stats.saves), (" · Perdeu %d" % int(stats.lost)) if marker_on else ""]

## Um passo fixo da simulação (também usado pelos testes, sem depender do quadro).
func _sim(dt: float) -> void:
	_clock += dt
	_pick_cool = maxf(0.0, _pick_cool - dt)
	_move_hero(dt)
	if has_ball:
		_touch_ph += dt * (1.0 + Vector3(hero_vel.x, 0, hero_vel.z).length() * 0.35)
		var push := DRIB_AHEAD + 0.22 * maxf(0.0, sin(_touch_ph * 6.0)) * clampf(hero_vel.length() / RUN, 0.0, 1.0)
		ball.dribble_to(hero.position + facing * push, dt)
	else:
		ball.step(dt)
		_try_pick()
	_keepers(dt)
	if marker_on: _marker(dt)
	hero.step(dt)
	for g in keepers: g.step(dt)
	if marker_on: marker.step(dt)
	world.step(dt)
	ring.position = Vector3(hero.position.x, 0.03, hero.position.z)
	mark.visible = steering and Vector2(target.x - hero.position.x, target.z - hero.position.z).length() > 0.6
	if mark.visible: mark.position = Vector3(target.x, 0.03, target.z)
	if _restart_t >= 0.0:
		_restart_t -= dt
		if _restart_t < 0.0: _do_restart()

func _move_hero(dt: float) -> void:
	var p := hero.position
	var want := Vector3.ZERO
	if steering:
		var to := Vector3(target.x - p.x, 0, target.z - p.z)
		var d := to.length()
		if d > 0.35:
			var sp := WALK if d < 2.5 else (RUN if d < 9.0 else SPRINT)
			if has_ball: sp *= SLOW_BALL
			want = to / d * minf(sp, d * 3.0)
	var hv := Vector3(hero_vel.x, 0, hero_vel.z)
	var dv := want - hv
	var a := ACCEL if want.length() >= hv.length() else BRAKE
	if dv.length() > a * dt: dv = dv.normalized() * a * dt
	hv += dv
	# virar o corpo: com velocidade, para onde corre; parado, continua como estava
	if hv.length() > 0.3:
		var ang := facing.signed_angle_to(hv.normalized(), Vector3.UP)
		var tr := (TURN_BALL if has_ball else TURN) * dt
		facing = facing.rotated(Vector3.UP, clampf(ang, -tr, tr)).normalized()
		# com a bola, a corrida acompanha o corpo (curva de verdade, sem mudar de direção na hora)
		if has_ball: hv = facing * hv.length() * maxf(0.35, cos(ang))
	hero_vel = hv
	p += hv * dt
	p.x = clampf(p.x, -LiveWorld.HW - 3.0, LiveWorld.HW + 3.0)
	p.z = clampf(p.z, -3.0, LiveWorld.LEN + 3.0)
	stats.dist = float(stats.dist) + hv.length() * dt
	stats.max_speed = maxf(float(stats.max_speed), hv.length())
	hero.position = p
	hero.rotation.y = atan2(-facing.x, -facing.z)
	var sp2 := hv.length()
	var anim := "idle" if sp2 < 0.3 else ("caminha" if sp2 < 3.2 else ("corrida" if sp2 < 6.6 else "sprint"))
	_kick_anim = maxf(0.0, _kick_anim - dt)
	if _kick_anim <= 0.0: hero.play(anim, 0.15)
	# Fase 7: o ritmo da passada vem do deslocamento do corpo (P3DRig.step), com o pé preso ao chão
	if hero.ap: hero.ap.speed_scale = 1.0

func _try_pick() -> void:
	if not ball.flying: _shot_live = false
	if _pick_cool > 0.0 or _restart_t >= 0.0 or ball.scored or ball.out_kind != "": return
	if ball.position.y > 0.6: return
	var d := Vector2(ball.position.x - hero.position.x, ball.position.z - hero.position.z).length()
	if d < PICK_R:
		has_ball = true
		ball.carrier = hero
		ball.flying = false
		_touch_ph = 0.0
		stats.touches = int(stats.touches) + 1

## Toque longo provisório (a Fase 2 troca por passe e chute por gesto).
func long_touch() -> void:
	if not has_ball: return
	has_ball = false
	_pick_cool = 0.45
	var v := facing * LONG_TOUCH + Vector3(0, 2.4, 0)
	ball.kick(v + Vector3(hero_vel.x, 0, hero_vel.z) * 0.4, 0.0)
	stats.kicks = int(stats.kicks) + 1

## v24.7: chute por gesto. `dir` é a direção no chão; `power` vai de 0 (toque colocado) a 1 (bomba).
## A física da bola decide se entra, bate na trave, vai para fora ou para no goleiro.
func flick_shot(dir: Vector3, power: float) -> void:
	if not has_ball: return
	dir = Vector3(dir.x, 0, dir.z)
	if dir.length() < 0.01: dir = facing
	dir = dir.normalized()
	power = clampf(power, 0.0, 1.0)
	has_ball = false
	_pick_cool = 0.5
	var sp := lerpf(SHOT_MIN, SHOT_MAX, power)
	var lift := lerpf(1.2, 5.2, power * power)
	ball.kick(dir * sp + Vector3(0, lift, 0) + Vector3(hero_vel.x, 0, hero_vel.z) * 0.25, 0.0)
	facing = dir
	hero.rotation.y = atan2(-facing.x, -facing.z)
	hero.play("chute", 0.05)
	_kick_anim = 0.45
	stats.kicks = int(stats.kicks) + 1
	stats.shots = int(stats.shots) + 1
	_shot_live = true

## v24.9: liga ou desliga o marcador (a tela de Treino liga; os testes antigos rodam sem ele).
func set_marker(on: bool) -> void:
	marker_on = on
	marker.visible = on
	_place_marker()

func _place_marker() -> void:
	if marker == null: return
	_mark_vel = Vector3.ZERO
	_mark_cool = 0.8
	marker.position = Vector3(hero.position.x * 0.5, 0, maxf(6.0, hero.position.z - 9.0))
	marker.rotation.y = PI
	marker.play("idle", 0.0)

## O marcador: com a bola no seu pé, vem pelo lado do gol e tenta o bote; bola solta perto dele,
## ele afasta para longe do gol; sem lance, guarda posição entre a bola e o gol.
func _marker(dt: float) -> void:
	_mark_cool = maxf(0.0, _mark_cool - dt)
	_mark_anim = maxf(0.0, _mark_anim - dt)
	var mp := marker.position
	var aim: Vector3
	var free_ball := not has_ball and ball.carrier == null and not ball.scored and ball.out_kind == "" and _restart_t < 0.0
	if has_ball:
		# fecha pelo lado do gol: mira um pouco à frente da bola
		aim = ball.position + Vector3(0, 0, -0.45)
	elif free_ball and ball.position.y < 0.7 and Vector2(ball.position.x - mp.x, ball.position.z - mp.z).length() < 9.0:
		aim = ball.position
	else:
		aim = Vector3(ball.position.x * 0.6, 0, clampf(ball.position.z - 7.0, 5.0, LiveWorld.LEN - 5.0))
	var to := Vector3(aim.x - mp.x, 0, aim.z - mp.z)
	var d := to.length()
	var want := Vector3.ZERO
	if d > 0.15: want = to / d * minf(MARK_SPEED, d * 2.5)
	var dv := want - _mark_vel
	if dv.length() > MARK_ACCEL * dt: dv = dv.normalized() * MARK_ACCEL * dt
	_mark_vel += dv
	mp += _mark_vel * dt
	mp.x = clampf(mp.x, -LiveWorld.HW, LiveWorld.HW)
	mp.z = clampf(mp.z, 1.5, LiveWorld.LEN - 1.5)
	marker.position = mp
	if _mark_vel.length() > 0.3: marker.rotation.y = atan2(-_mark_vel.x, -_mark_vel.z)
	elif d > 0.1: marker.rotation.y = atan2(-to.x, -to.z)
	if _mark_anim <= 0.0:
		var sp := _mark_vel.length()
		marker.play("idle" if sp < 0.3 else ("caminha" if sp < 3.2 else "corrida"), 0.15)
	var bd := Vector2(ball.position.x - mp.x, ball.position.z - mp.z).length()
	if has_ball and bd < TACKLE_R and _mark_cool <= 0.0:
		tackle_try()
	elif free_ball and bd < 0.8 and ball.position.y < 0.7 and _mark_cool <= 0.0:
		# afasta: chuta para longe do gol dele
		_mark_cool = TACKLE_COOL
		_shot_live = false
		ball.kick(Vector3(_mrng.randf_range(-6.0, 6.0), 4.0, 16.0), 0.0)
		marker.play("chute", 0.05)
		_mark_anim = 0.45
		_on_ball_event("clear", ball.position)

## Bote do marcador. Em disparo a chance cai bastante; parado ou devagar, é fácil perder a bola.
func tackle_try(force := -1.0) -> bool:
	_mark_cool = TACKLE_COOL
	marker.play("bote", 0.05)
	_mark_anim = 0.6
	var sp := Vector3(hero_vel.x, 0, hero_vel.z).length()
	var chance := 0.72 if sp < RUN else (0.42 if sp < SPRINT * 0.85 else 0.22)
	var roll := force if force >= 0.0 else _mrng.randf()
	if roll < chance:
		has_ball = false
		_pick_cool = 0.9
		var side := signf(_mrng.randf() - 0.5)
		ball.kick(Vector3(side * 5.0, 1.0, 7.0), 0.0)
		stats.lost = int(stats.lost) + 1
		_on_ball_event("tackle", ball.position)
		return true
	stats.beaten = int(stats.beaten) + 1
	_on_ball_event("beaten", ball.position)
	return false

## Goleiros: acompanham a bola de lado e, quando o chute chega ao alcance, seguram a bola.
func _keepers(dt: float) -> void:
	_keeper_cool = maxf(0.0, _keeper_cool - dt)
	for i in keepers.size():
		var g: P3DRig = keepers[i]
		var gz := g.position.z
		var gx := clampf(ball.position.x * 0.25, -2.4, 2.4)
		g.position.x = move_toward(g.position.x, gx, 3.0 * dt)
		var bp := ball.position
		var near_line := absf(bp.z - gz) < 0.9
		var coming := _shot_live and ball.flying and ball.carrier == null and not ball.scored and ball.out_kind == ""
		# chute forte encurta o alcance: no canto e com força ele não chega
		var reach := KEEPER_REACH * lerpf(1.0, 0.5, clampf((ball.vel.length() - SHOT_MIN) / (SHOT_MAX - SHOT_MIN), 0.0, 1.0))
		if coming and near_line and _keeper_cool <= 0.0 and absf(bp.x - g.position.x) < reach and bp.y < KEEPER_TOP:
			# segurou: a bola para na frente dele e volta a rolar devagar para o campo
			var out := 1.0 if i == 0 else -1.0
			ball.place(Vector3(g.position.x, LiveBall.R, gz + out * 1.6))
			ball.kick(Vector3(0, 1.5, out * 7.0), 0.0)
			_keeper_cool = 1.0
			_shot_live = false
			stats.saves = int(stats.saves) + 1
			_on_ball_event("save", bp)
			g.play("alta" if bp.y > 1.3 else "bloqueio", 0.05)
		elif _keeper_cool <= 0.0:
			g.play("espera")

func _on_ball_event(kind: String, at: Vector3) -> void:
	last_event = kind
	var ev: Dictionary = stats.events
	ev[kind] = int(ev.get(kind, 0)) + 1
	match kind:
		"goal_a", "goal_b":
			if kind == "goal_a":
				stats.goals = int(stats.goals) + 1
				world.net_hit(at, 1.0)
				world.set_excite(1.0)
			_show_banner("GOL!" if kind == "goal_a" else "GOL CONTRA!")
			_schedule_restart(Vector3(0, LiveBall.R, LiveWorld.LEN * 0.5), 2.2)
		"tackle":
			_show_banner("DESARME!")
		"beaten":
			_show_banner("PASSOU DO MARCADOR!")
		"clear":
			_show_banner("AFASTOU!")
		"save":
			_show_banner("DEFESA DO GOLEIRO!")
			world.set_excite(0.6)
			_restart_t = -1.0
		"lateral":
			_show_banner("LATERAL")
			_schedule_restart(Vector3(signf(at.x) * (LiveWorld.HW - 1.0), LiveBall.R, clampf(at.z, 1.0, LiveWorld.LEN - 1.0)), 1.2)
		"fundo_a", "fundo_b":
			_show_banner("TIRO DE META" if kind == "fundo_a" else "ESCANTEIO CONTRA")
			var z := 5.5 if kind == "fundo_a" else LiveWorld.LEN - 5.5
			_schedule_restart(Vector3(clampf(at.x, -8.0, 8.0), LiveBall.R, z), 1.2)

func _schedule_restart(p: Vector3, t: float) -> void:
	_restart_at = p
	_restart_t = t

func _do_restart() -> void:
	_banner.visible = false
	world.set_excite(0.2)
	if _restart_at.z == LiveWorld.LEN * 0.5 and absf(_restart_at.x) < 0.01:
		kickoff()
		return
	ball.place(_restart_at)
	_shot_live = false
	has_ball = false
	_pick_cool = 0.0

func _show_banner(t: String) -> void:
	_banner.text = t
	_banner.visible = true
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- câmera

## Foco entre o jogador e a bola (puxado para o jogador), câmera atrás e acima, olhando para o ataque.
## Disparando, abre o plano (sobe e recua) para mostrar o espaço à frente.
func _cam_target() -> Array:
	var hp := hero.position
	var bp := Vector3(ball.position.x, 0, ball.position.z)
	var gap := Vector2(bp.x - hp.x, bp.z - hp.z).length()
	# bola solta: o foco puxa para ela tanto mais quanto mais longe ela estiver (até o meio do caminho)
	var w := 0.0 if has_ball else clampf(0.3 + (gap - 6.0) / 40.0, 0.3, 0.5)
	var f := hp.lerp(bp, w)
	f.x = clampf(f.x, -LiveWorld.HW + 6.0, LiveWorld.HW - 6.0)
	f.z = clampf(f.z, 4.0, LiveWorld.LEN + 2.0)
	var sp := Vector3(hero_vel.x, 0, hero_vel.z).length()
	_cam_extra = lerpf(_cam_extra, clampf((sp - RUN) / (SPRINT - RUN), 0.0, 1.0), 0.04)
	# abre o plano: na arrancada (ver o espaço à frente) e, com a bola solta longe, até caberem os dois
	var open := _cam_extra * 3.0
	var pose := _cam_pose(f, open)
	if not has_ball and gap > 3.0:
		var keep := cam.global_transform
		while open < 30.0:
			cam.global_transform = Transform3D(Basis.looking_at(pose[1] - pose[0], Vector3.UP), pose[0])
			if on_screen(hp + Vector3(0, 1.6, 0), 0.08) and on_screen(hp, 0.08) and on_screen(bp, 0.08): break
			open += 1.5
			pose = _cam_pose(f, open)
		cam.global_transform = keep
	return pose

func _cam_pose(f: Vector3, open: float) -> Array:
	var look := f + Vector3(0, 0, -6.5 + minf(open, 10.0) * 0.3)
	var pos := f + Vector3(0, CAM_UP + open, CAM_BACK + open * 0.8)
	return [pos, look]

func _snap_camera() -> void:
	var t := _cam_target()
	_cam_pos = t[0]
	_cam_look = t[1]
	cam.position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)

func _camera(dt: float) -> void:
	var t := _cam_target()
	var k := 1.0 - exp(-4.0 * dt)
	# abrir o plano é rápido (nada sai da tela); fechar é devagar (sem "respiração" da câmera)
	if (t[0] as Vector3).y > _cam_pos.y + 0.2: k = 1.0 - exp(-9.0 * dt)
	_cam_pos = _cam_pos.lerp(t[0], k)
	_cam_look = _cam_look.lerp(t[1], k)
	cam.position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)

## O ponto está dentro da tela? (teste: jogador e bola sempre visíveis)
func on_screen(p: Vector3, margin := 0.04) -> bool:
	if cam.is_position_behind(p): return false
	var s := cam.unproject_position(p)
	var vp := Vector2(sv.size)
	return s.x > vp.x * margin and s.x < vp.x * (1.0 - margin) and s.y > vp.y * margin and s.y < vp.y * (1.0 - margin)

# ---------------------------------------------------------------- toque

## Ponto do chão (y = 0) embaixo de um ponto da tela.
func ground_at(screen: Vector2) -> Variant:
	var vp := sv.size
	var sp := Vector2(screen.x / maxf(size.x, 1.0) * vp.x, screen.y / maxf(size.y, 1.0) * vp.y)
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	if absf(d.y) < 0.001: return null
	var t := -o.y / d.y
	if t < 0.0: return null
	return o + d * t

func _on_input(ev: InputEvent) -> void:
	var pos := Vector2.ZERO
	var kd := ""
	if ev is InputEventScreenTouch:
		if (ev as InputEventScreenTouch).index != 0: return
		pos = (ev as InputEventScreenTouch).position
		kd = "down" if (ev as InputEventScreenTouch).pressed else "up"
	elif ev is InputEventScreenDrag:
		if (ev as InputEventScreenDrag).index != 0: return
		pos = (ev as InputEventScreenDrag).position
		kd = "move"
	elif _use_mouse and ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (ev as InputEventMouseButton).position
		kd = "down" if (ev as InputEventMouseButton).pressed else "up"
	elif _use_mouse and ev is InputEventMouseMotion and _touching:
		pos = (ev as InputEventMouseMotion).position
		kd = "move"
	else:
		return
	accept_event()
	match kd:
		"down":
			_touching = true
			_down_t = _clock
			_down_pos = pos
			_down_ball = has_ball
			if has_ball and _clock - _last_tap < DOUBLE_TAP and pos.distance_to(_last_tap_pos) < 90.0:
				long_touch()
				_last_tap = -10.0
			else:
				_last_tap = _clock
				_last_tap_pos = pos
			press_at(pos)
		"move":
			if _touching: press_at(pos)
		"up":
			_touching = false
			release()
			if _down_ball and has_ball and _clock - _down_t <= FLICK_T and pos.distance_to(_down_pos) >= FLICK_PX:
				flick_from_screen(_down_pos, pos, maxf(_clock - _down_t, 0.04))

## v24.7: gesto na tela vira chute. A direção é a do dedo projetada no gramado; a força vem da
## velocidade do gesto (px/s, relativo à altura da tela).
func flick_from_screen(a: Vector2, b: Vector2, dur: float) -> void:
	var ga: Variant = ground_at(a)
	var gb: Variant = ground_at(b)
	var dir := facing
	if ga != null and gb != null: dir = (gb as Vector3) - (ga as Vector3)
	var px_s := b.distance_to(a) / dur / maxf(size.y, 1.0)
	flick_shot(dir, inverse_lerp(0.6, 3.2, px_s))

## Dedo no campo (posição na tela): o jogador corre até o ponto do chão embaixo dele.
func press_at(screen: Vector2) -> void:
	var g: Variant = ground_at(screen)
	if g == null: return
	press_world(g as Vector3)

func press_world(p: Vector3) -> void:
	target = Vector3(p.x, 0, p.z)
	steering = true
	if _hint.visible and _clock > 0.5:
		var tw := create_tween()
		tw.tween_property(_hint, "modulate:a", 0.0, 0.6)
		tw.tween_callback(func(): _hint.visible = false)

func release() -> void:
	steering = false
