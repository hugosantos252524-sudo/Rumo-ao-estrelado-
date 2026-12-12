class_name PitchView
extends Control
## Minicampo 2D desenhado em código (sem imagens).
## - Modo lance (treino, replay): meio-campo de ataque, só os jogadores do lance.
## - Modo AO VIVO (partida): campo inteiro com os 22 jogadores nas cores dos clubes, a bola
##   rodando entre eles (jogo corrido, sem gols "inventados": gols só os da narração) e uma
##   câmera que acompanha a bola. Nas decisões, os jogadores mais próximos viram os
##   protagonistas do lance e o resto do time segue posicionado em volta.
## Coordenadas do mundo: x 0..1 (largura); y 0 = linha do gol adversário (topo),
## y 1 = meio-campo, y 2 = linha do seu gol. A tela mostra uma janela de ~1 unidade (cam_y).

const GRASS_A := Color("#1d6b34")
const GRASS_B := Color("#1a6230")
const LINE := Color(1, 1, 1, 0.75)
const TOP := 64.0      # espaço acima da linha de fundo: rede, placa de LED e torcida
const MARGIN := 22.0   # laterais: placas de LED

var me := Vector2(0.5, 0.42)
var ball := Vector2(0.5, 0.45)
var mates: Array = []
var opps: Array = []
var keeper := Vector2(0.5, 0.06)
var number := 10
var flash := 0.0
var flash_col := Color.WHITE
var trail: Array = []
var labels: Array = []      # [[pos normalizada, nome], ...] usado na escalação
var lineup_mode := false
var weather := "sol"
var night := false
var _rain: CPUParticles2D
var net := 0.0    # 0..1: balanço da rede de cima (gol adversário)
var net2 := 0.0   # 0..1: balanço da rede de baixo (seu gol)

# cores dos uniformes
var home_body := Color("#c4182c")
var home_edge := Color("#0b0709")
var away_body := Color("#f2f2f2")
var away_edge := Color("#2f6fd6")
var gk_away := Color("#f5c542")
var gk_home := Color("#2ecc71")

# ---------- modo ao vivo ----------
var live := false
var free_play := false      # bola rodando sozinha (entre as decisões)
var in_scene := false       # um lance de decisão está montado
var cam_y := 0.0
var oy := 0.0               # deslocamento da cena (lances de defesa acontecem no seu campo)
var gk2 := Vector2(0.5, 1.95)
var hero_base := Vector2(0.5, 1.02)
var home_base: Array = []   # 9 jogadores de linha do seu time (sem o herói)
var away_base: Array = []   # 10 jogadores de linha do adversário
var hp: Array = []
var ap: Array = []
var hidden_h := {}
var hidden_a := {}
var _abs_h: Array = []      # índice do jogador do fundo que "virou" mates[j]
var _abs_a: Array = []      # índice do jogador do fundo que "virou" opps[j]
var share := 0.5            # posse esperada do seu time
var poss := 0               # 0 = seu time, 1 = adversário
var holder := -1             # seu time: -1 herói, -2 goleiro, 0.. linha | adversário: -2 goleiro, 0.. linha
var _hold := 0.6
var _pass_on := false
var _pass_from := Vector2.ZERO
var _pass_k := 0.0
var _pass_dur := 0.4
var _pass_owner := -1
var _pass_team := 0
var _clock := 0.0
var _cam_target := -1.0     # < 0: a câmera segue a bola
var _scene_tw: Tween
var _rng := RandomNumberGenerator.new()
var passes := 0             # quantos passes rodaram no jogo corrido (testes)
var scene_kind := ""
var _anim_tw: Tween        # animação de gol/quase-gol em andamento (só uma por vez)
# v16.1 — "partida de TV"
var zoom := 1.0              # a câmera aproxima no lance de decisão
# v21.4: zoom de transmissão no gol (foco num ponto do campo, que vem para o centro da tela)
var zoom_at := Vector2(-1, -1) # ponto focalizado (-1 = centro da tela)
var _zoom_cut := 0.0           # zoom pedido pelo lance (0 = automático)
var _zoom_rate := 3.0          # rapidez do zoom (o "soco" na rede é rápido)
var _zoom_follow := false      # o foco acompanha o artilheiro
var _focus_k := 0.0            # 0 = aproxima pelo centro · 1 = aproxima no foco
var shake := 0.0             # tremor da câmera (chute, gol)
var ball_h := 0.0            # altura da bola em px (lançamentos e chutes sobem, a sombra fica no chão)
var spin := 0.0              # giro dos gomos da bola
var roll := 0.0              # quanto a bola já rolou (em raios) — escolhe o quadro do sprite 3D
var roll_dir := -PI / 2.0    # direção do movimento da bola na tela
var _prev_h := 0.0           # altura da bola no quadro anterior (para detectar o quique)
var _land_t := 0.0           # > 0: anel do quique no gramado
var _land_p := Vector2.ZERO
var ghosts: Array = []       # "fantasmas" do drible: [posição normalizada, vida]
var _ghost_on := false
var _last_ball := Vector2(-9, -9)
static var _grass: Texture2D
static var _crowd: Texture2D
static var _flare: Texture2D
var led_goal := 0.0          # > 0: as placas de LED piscam GOOOL e a torcida pula
var celebrate := 0.0         # > 0: os companheiros correm para abraçar quem marcou
static var _glow: Texture2D
var _anim_token := 0
var _slow := 1.0             # velocidade dos lances (replay em câmera lenta = 0,4)
var replay_on := false       # mostrando o replay (selo REPLAY + faixas de cinema)
var ref := Vector2(0.62, 1.1)    # árbitro (v17.8): acompanha o lance em diagonal
var ast1 := Vector2(-0.025, 0.6) # bandeirinha da esquerda (metade de cima)
var ast2 := Vector2(1.025, 1.4)  # bandeirinha da direita (metade de baixo)
var kd := 0.0                # salto do goleiro de cima (-1 esquerda .. +1 direita; 0 = em pé)
var kd2 := 0.0               # salto do goleiro de baixo (o seu)
var _feed := ""              # jogo corrido levando a bola até o herói ("def" = atacante vem nele)
var _mv: Dictionary = {}     # v19.7: id -> [pos na tela, hora, velocidade suavizada, fase da passada, origem do campo]
var _kick_id := -999         # v19.7: quem está batendo na bola agora (pose de chute)
var _kick_until := 0.0
var _kick_from := 0.0        # v21.1: começo do gesto (preparação, contato e acompanhamento)
var _run_team := -1          # v21.1: gol narrado: quem conduz a bola até finalizar (time e índice)
var _run_idx := -99
var _run_shot := false       # já finalizou: agora corre para a bandeirinha comemorar
var _cel_at := Vector2(-1, -1)   # para onde o artilheiro corre (bandeirinha de escanteio)
var _cel_team := 0           # qual time comemora (0 = o seu, 1 = adversário)
# v21.2: cerimônia antes do apito (times alinhados no meio-campo, capitães com o árbitro)
var cer_on := false
var _cer_phase := 0          # 0 = entrada pelo túnel · 1 = alinhados · 2 = capitães no centro
var _cer_caps := [-99, -99]  # capitães no campo ao vivo (seu time: -1 herói, -2 goleiro, 0.. linha; adversário: -2 goleiro, 0.. linha)
var _hero_slot := 5
var away_form_now := "4-4-2"
# v21.7: tipos de chute, placa do artilheiro e reações
const SHOT_KINDS := ["colocado", "forte", "rasteiro", "primeira", "cabeceio"]
var shot_kind := ""          # tipo do último gol narrado (testes)
var goal_tag := ""           # nome de quem marcou (placa sobre ele durante a festa)
var goal_sub := ""           # nome de quem deu o passe
var _tag_t := 0.0
var _sad_team := -1          # time que levou o gol: mãos na cintura e passo lento
var _sad_t := 0.0
var _lament_id := -999       # quem perdeu a chance: mãos na cabeça
var _lament_t := 0.0
var _gk_joy := 0             # goleiro que fez a defesa vibra: 1 o de cima, 2 o de baixo
var _gk_joy_t := 0.0
# v21.9: tipos de defesa do goleiro no quase-gol (etapa 12 do plano da partida)
const SAVE_KINDS := ["encaixe", "espalmada", "rasteira", "trave"]
var last_save := ""          # última defesa mostrada (testes e capturas)
var saves_shown := 0
var kl := 0.0                # salto rasteiro do goleiro de cima (0 = salto normal, 1 = rente à grama)
var kl2 := 0.0               # o mesmo para o goleiro de baixo
var _gk_hold := 0            # goleiro com a bola nas mãos depois do encaixe: 1 o de cima, 2 o de baixo
var _gk_hold_t := 0.0
var _gk_sad := 0             # goleiro que levou o gol fica de mãos na cintura
var _gk_sad_t := 0.0
# v22.0: replay do lance narrado, cartões e substituições no campo (etapas 11 e 13 do plano)
var hero_off := false        # o herói está fora (substituído ou no banco): um reserva ocupa a vaga dele
var hero_gone := false       # o herói foi expulso: a vaga fica vazia
var _hero_walk := Vector2(-1, -1)   # o herói (ou o reserva) andando até a lateral
var _walk_in := false        # ao chegar na lateral, o herói entra (true) ou sai (false)
var _hero_red := false
var sent_off := {}           # adversários expulsos (índice -> true): o time joga com um a menos
var _leaving := {}           # adversário expulso andando para fora: índice -> destino
var _card_t := 0.0           # árbitro com o cartão levantado
var _card_red := false
var _card_who := -1          # id de quem levou o cartão (mãos na cabeça)
var _card_run := Vector2(-1, -1)    # o árbitro corre até o jogador
var cards_shown := 0
var _board_t := 0.0          # placa do quarto árbitro
var _board_out := ""
var _board_in := ""
var subs_shown := 0
var _last_play := {}         # último gol/defesa narrado, para o replay (tipo, lado, sorteio e posições)
var _replaying := false
var _replay_mark := false    # o lance do replay chegou ao fim (bola na rede ou nas mãos)
var _replay_skip := false
var replays_shown := 0
const REPLAY_SPEED := 0.45   # câmera lenta do replay (a partida inteira desacelera, o relógio não anda)
var _run_wait := Vector2(-1, -1)   # onde o artilheiro espera a bola (cabeceio e de primeira)
var reactions := 0           # reações mostradas (testes)

func _ready() -> void:
	if custom_minimum_size.y < 1.0: custom_minimum_size = Vector2(0, 250)   # respeita a altura pedida (escalação/replay)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	set_process(false)
	setup("shot")

## Clima visual: chuva (partículas) e noite (campo mais escuro com brilho de refletores).
func set_weather(w: String, is_night: bool) -> void:
	weather = w
	night = is_night
	if _rain: _rain.queue_free()
	_rain = null
	if w == "chuva":
		_rain = CPUParticles2D.new()
		_rain.amount = 90
		_rain.lifetime = 0.7
		_rain.preprocess = 0.7
		_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_rain.emission_rect_extents = Vector2(size.x * 0.6 + 60, 4)
		_rain.position = Vector2(size.x / 2 + 40, -10)
		_rain.direction = Vector2(-0.25, 1)
		_rain.spread = 3
		_rain.gravity = Vector2.ZERO
		_rain.initial_velocity_min = 650
		_rain.initial_velocity_max = 850
		_rain.scale_amount_min = 1.5
		_rain.scale_amount_max = 2.5
		_rain.color = Color(0.8, 0.9, 1.0, 0.45)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.8))
		g.set_color(1, Color(1, 1, 1, 0.0))
		_rain.color_ramp = g
		add_child(_rain)
	queue_redraw()

static func _cdist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()

## Uniformes: o adversário troca para a segunda cor (ou branco) se ficar parecido com o seu time
## ou com a grama; goleiros ganham uma cor que não se confunde com ninguém.
func set_colors(home_cols: Array, away_cols: Array) -> void:
	home_body = home_cols[0]
	home_edge = home_cols[1]
	if _cdist(home_body, GRASS_A) < 0.3: home_body = home_cols[1] if _cdist(home_cols[1], GRASS_A) >= 0.3 else Color("#f2f2f2")
	var ab: Color = away_cols[0]
	var ae: Color = away_cols[1]
	if _cdist(ab, home_body) < 0.3 or _cdist(ab, GRASS_A) < 0.3:
		var alt: Color = ae
		if _cdist(alt, home_body) < 0.3 or _cdist(alt, GRASS_A) < 0.3: alt = Color("#f2f2f2")
		if _cdist(alt, home_body) < 0.3: alt = Color("#1b1b1b")
		ae = ab
		ab = alt
	away_body = ab
	away_edge = ae if _cdist(ae, ab) > 0.15 else (Color("#111111") if ab.get_luminance() > 0.5 else Color.WHITE)
	var gks := [Color("#f5c542"), Color("#2ecc71"), Color("#00bcd4"), Color("#b45cff"), Color("#ff8c1a")]
	gks.sort_custom(func(a: Color, b: Color): return minf(_cdist(a, home_body), _cdist(a, away_body)) > minf(_cdist(b, home_body), _cdist(b, away_body)))
	gk_away = gks[0]
	gk_home = gks[1]
	queue_redraw()

## Formação 4-3-3 do seu time (atacando para cima). O jogador fica na posição dele.
func lineup(squad: Array, my_name: String, my_pos: String) -> void:
	lineup_mode = true
	trail.clear()
	opps = []
	var slots := {"Goleiro": [Vector2(0.5, 0.84)], "Zagueiro": [Vector2(0.36, 0.7), Vector2(0.64, 0.7)],
		"Lateral": [Vector2(0.13, 0.64), Vector2(0.87, 0.64)], "Volante": [Vector2(0.5, 0.53)],
		"Meia": [Vector2(0.28, 0.4), Vector2(0.72, 0.4)], "Atacante": [Vector2(0.5, 0.16)], "Ponta": [Vector2(0.15, 0.22), Vector2(0.85, 0.22)]}
	var mine := {"Atacante": "Atacante", "Meia": "Meia", "Volante": "Volante", "Zagueiro": "Zagueiro"}
	labels = []
	mates = []
	var taken := {}
	me = (slots[mine.get(my_pos, "Meia")] as Array)[0]
	taken[me] = true
	labels.append([me, my_name])
	var by_pos := {}
	for p in squad:
		if not by_pos.has(p.pos): by_pos[p.pos] = []
		by_pos[p.pos].append(p)
	for pos in slots:
		for spot in slots[pos]:
			if taken.has(spot): continue
			var cand: Array = by_pos.get(pos, [])
			if cand.is_empty(): continue
			cand.sort_custom(func(a, b): return int(a.ovr) > int(b.ovr))
			var p: Dictionary = cand.pop_front()
			taken[spot] = true
			if pos == "Goleiro": keeper = spot
			else: mates.append(spot)
			labels.append([spot, String(p.n).get_slice(" ", 0)])
	ball = Vector2(0.5, 0.5)
	queue_redraw()

# ======================================================================
# MODO AO VIVO
# ======================================================================

## Liga o jogo corrido: campo inteiro, seu 4-3-3 contra um 4-4-2, saída de bola do seu time.
## v21.2: away_form = formação fixa do adversário (Lineups.form_for); o padrão continua 4-4-2.
func live_start(my_pos: String, home_cols: Array, away_cols: Array, home_share: float = 0.5, away_form: String = "4-4-2") -> void:
	live = true
	cer_on = false
	_vel.clear()
	lineup_mode = false
	clip_contents = true
	set_colors(home_cols, away_cols)
	share = clampf(home_share, 0.3, 0.7)
	var slots := [Vector2(0.15, 1.62), Vector2(0.37, 1.70), Vector2(0.63, 1.70), Vector2(0.85, 1.62),
		Vector2(0.5, 1.45), Vector2(0.3, 1.28), Vector2(0.7, 1.28), Vector2(0.15, 1.08), Vector2(0.5, 1.02), Vector2(0.85, 1.08)]
	var hero_slot: int = {"Zagueiro": 1, "Volante": 4, "Meia": 5, "Atacante": 8}.get(my_pos, 5)
	hero_base = slots[hero_slot]
	_hero_slot = hero_slot
	slots.remove_at(hero_slot)
	home_base = slots
	away_form_now = away_form if Lineups.FORMS.has(away_form) else "4-4-2"
	away_base = Lineups.live_slots(away_form_now, true)
	hp = home_base.duplicate()
	ap = away_base.duplicate()
	hidden_h.clear()
	hidden_a.clear()
	sent_off.clear()
	_leaving.clear()
	hero_off = false
	hero_gone = false
	_hero_walk = Vector2(-1, -1)
	_hero_red = false
	_last_play = {}
	_abs_h.clear()
	_abs_a.clear()
	mates = []
	opps = []
	oy = 0.0
	in_scene = false
	me = hero_base
	keeper = Vector2(0.5, 0.05)
	gk2 = Vector2(0.5, 1.95)
	kickoff(0)
	cam_y = clampf(ball.y - 0.5, 0.0, cam_max())
	free_play = true
	set_process(true)

## Posse esperada do seu time (0..1): muda quem fica mais com a bola no jogo corrido.
func set_share(v: float) -> void:
	share = clampf(v, 0.3, 0.7)

## Saída de bola no meio-campo.
func kickoff(team: int) -> void:
	_end_run()
	_cut_t = 0.0
	_beaten_t = 0.0
	_duel_cd = 1.2
	_pass_on = false
	trail.clear()
	ball = Vector2(0.5, 1.0)
	poss = team
	holder = _nearest(team, ball, team == 0)
	_hold = 0.9

## Quantos jogadores aparecem no campo agora (ao vivo deve ser sempre 22).
func visible_players() -> int:
	if not live: return mates.size() + opps.size() + 2
	return (hp.size() - hidden_h.size()) + (ap.size() - hidden_a.size()) + mates.size() + opps.size() + 3

func cam_max() -> float:
	var h := size.y - TOP - MARGIN
	if h <= 1.0: return 1.0
	return maxf(0.0, 2.0 - (size.y - 2.0 * TOP) / h)

func _pos(team: int, idx: int) -> Vector2:
	if team == 0:
		if idx == -1: return me
		if idx == -2: return gk2
		return hp[idx] if idx < hp.size() else me
	if idx == -2: return keeper
	return ap[idx] if idx < ap.size() else keeper

## Jogador mais perto de p (ignora quem está fora de cena). special: inclui herói/goleiros.
func _nearest(team: int, p: Vector2, special: bool = false) -> int:
	var best := -99
	var bd := 1e9
	var lst: Array = hp if team == 0 else ap
	var hid: Dictionary = hidden_h if team == 0 else hidden_a
	for i in lst.size():
		if hid.has(i): continue
		var d := (lst[i] as Vector2).distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	if special:
		var cands := [-2] if (team == 1 or not _hero_free()) else [-1, -2]
		for c in cands:
			var d2 := _pos(team, c).distance_squared_to(p)
			if d2 < bd:
				bd = d2
				best = c
	if best == -99: best = -1 if team == 0 else -2
	return best

func _wob(i: int, team: int) -> Vector2:
	var ph := float(i) * 1.7 + (3.1 if team == 1 else 0.0)
	return Vector2(sin(_clock * 0.9 + ph) * 0.018, cos(_clock * 0.7 + ph * 1.3) * 0.014)

func _process(dt: float) -> void:
	_fx_step(dt)
	if not live:
		# fora do jogo corrido o processo só vive enquanto houver efeito (tremor, rastro, fantasmas)
		if shake <= 0.0 and ghosts.is_empty() and trail.is_empty() and not _ghost_on and led_goal <= 0.0: set_process(false)
		queue_redraw()
		return
	_clock += dt
	if cer_on:
		_cer_step(dt)
		queue_redraw()
		return
	# forma do time: desliza com a bola; quem tem a posse avança, quem não tem recua e pressiona
	var shift := (ball.y - 1.0) * 0.6
	var sx := (ball.x - 0.5) * 0.3
	var push_h := -0.1 if poss == 0 else 0.03
	var push_a := 0.1 if poss == 1 else -0.03
	var press_h := _nearest(0, ball) if poss == 1 else -99
	var press_a := _nearest(1, ball) if poss == 0 else -99
	var k := clampf(dt * 2.2, 0.0, 1.0)
	var cel_c := me
	if _run_team >= 0 and celebrate > 0.0: cel_c = _pos(_run_team, _run_idx)
	for i in hp.size():
		if hidden_h.has(i): continue
		var t: Vector2 = (home_base[i] as Vector2) + Vector2(sx, shift + push_h) + _wob(i, 0)
		if i == press_h: t = ball + Vector2(0.0, 0.05)
		if free_play and poss == 0 and holder == i and not _pass_on: t = (hp[i] as Vector2) + Vector2(0.0, -0.03)
		if free_play and poss == 0 and holder == i and not _pass_on and _cut_t > 0.0: t += _cut
		if celebrate > 0.0 and _cel_team == 0: t = cel_c + Vector2(cos(i * 0.9), sin(i * 0.9)) * (0.05 + 0.012 * (i % 3))
		if _run_owns(0, i): hp[i] = _run_move(i, hp[i] as Vector2, 0, dt)
		else: hp[i] = _steer(i, hp[i] as Vector2, _clampw(t), dt, _vmax(i, i == press_h, _cel_team == 0))
	for i in ap.size():
		if hidden_a.has(i): continue
		if _leaving.has(i):
			# v22.0: expulso: anda até a lateral e sai do campo
			ap[i] = _steer(20 + i, ap[i] as Vector2, _leaving[i], dt, 0.3)
			if (ap[i] as Vector2).distance_to(_leaving[i]) < 0.025:
				_leaving.erase(i)
				sent_off[i] = true
				hidden_a[i] = true
			continue
		var t2: Vector2 = (away_base[i] as Vector2) + Vector2(sx, shift + push_a) + _wob(i, 1)
		if i == press_a: t2 = ball + Vector2(0.0, -0.05)
		if free_play and poss == 1 and holder == i and not _pass_on: t2 = (ap[i] as Vector2) + Vector2(0.0, 0.03)
		if free_play and poss == 1 and holder == i and not _pass_on and _cut_t > 0.0: t2 += _cut
		if celebrate > 0.0 and _cel_team == 1: t2 = cel_c + Vector2(cos(i * 0.9), sin(i * 0.9)) * (0.05 + 0.012 * (i % 3))
		if _run_owns(1, i): ap[i] = _run_move(20 + i, ap[i] as Vector2, 1, dt)
		else: ap[i] = _steer(20 + i, ap[i] as Vector2, _clampw(t2), dt, _vmax(20 + i, i == press_a, _cel_team == 1))
	if not in_scene:
		var th := hero_base + Vector2(sx, shift + push_h) + _wob(11, 0)
		if free_play and poss == 0 and holder == -1 and not _pass_on:
			th = me + Vector2(0.0, -0.03)
			if _cut_t > 0.0: th += _cut
		if celebrate > 0.0 and _cel_team == 0 and _run_team == 0: th = cel_c + Vector2(0.0, 0.07)   # o herói também vai abraçar
		if hero_gone:
			pass
		elif _hero_walk.x > -0.5:
			# v22.0: substituição/expulsão: anda até a lateral (sem correr)
			me = _steer(99, me, _hero_walk, dt, 0.3)
			if me.distance_to(_hero_walk) < 0.025:
				_hero_walk = Vector2(-1, -1)
				if _hero_red: hero_gone = true
				else: hero_off = not _walk_in   # quem chega à lateral sai; o outro entra pela mesma vaga
		else:
			me = _steer(99, me, _clampw(th), dt, _vmax(99, false, _cel_team == 0))
		keeper = keeper.lerp(Vector2(0.5 + (ball.x - 0.5) * 0.35, 0.05), k)
	gk2 = gk2.lerp(Vector2(0.5 + (ball.x - 0.5) * 0.35, 1.95), k)
	# arbitragem: o juiz fica na diagonal do lance (sem atrapalhar a bola); cada bandeirinha corre
	# pela lateral acompanhando a linha da bola na sua metade do campo
	var rside := 1.0 if ball.x < 0.5 else -1.0
	if _card_run.x > -0.5: ref = _steer(77, ref, _card_run, dt, 0.7)   # v22.0: vai até quem levou o cartão
	else: ref = ref.lerp(_clampw(ball + Vector2(0.16 * rside, 0.13)), clampf(dt * 1.6, 0.0, 1.0))
	ast1 = ast1.lerp(Vector2(-0.025, clampf(ball.y, 0.1, 1.0)), clampf(dt * 2.0, 0.0, 1.0))
	ast2 = ast2.lerp(Vector2(1.025, clampf(ball.y, 1.0, 1.9)), clampf(dt * 2.0, 0.0, 1.0))
	if free_play:
		_ball_step(dt)
		_duel_step(dt)
	var tc := _cam_target if _cam_target >= 0.0 else clampf(ball.y - 0.55, 0.0, cam_max())
	cam_y = lerpf(cam_y, tc, clampf(dt * 3.0, 0.0, 1.0))
	queue_redraw()

## v21.3: movimento com aceleração e freada. Cada jogador tem velocidade própria: acelera até a
## velocidade máxima e freia ao chegar (a tempo de parar no alvo), em vez de deslizar sempre na mesma
## proporção. A passada do boneco já acompanha a velocidade real (v19.7).
const ACC := 1.5           # aceleração (unidades do campo por segundo²)
const V_RUN := 0.42        # trote da forma do time
const V_PRESS := 0.62      # quem pressiona a bola corre mais
const V_FEST := 1.1        # todo mundo corre para abraçar quem marcou
const BRAKE := 2.6         # freada (mais forte que a aceleração): perto do alvo, corre só o que dá para parar
var _vel := {}             # id -> velocidade (Vector2)

func _vmax(id: int, press: bool, fest_team: bool) -> float:
	if celebrate > 0.0 and fest_team: return V_FEST
	if _sad_t > 0.0 and _sad_of(id): return V_RUN * 0.35   # levou o gol: anda devagar
	if _beaten_id == id and _beaten_t > 0.0: return 0.1   # levou o drible: perde o passo
	return V_PRESS if press else V_RUN

## v21.7: o jogador (id do desenho) é do time que acabou de levar o gol?
func _sad_of(id: int) -> bool:
	if _sad_team == 0: return (id >= 0 and id < 20) or id == 99
	if _sad_team == 1: return id >= 20 and id < 40
	return false

func _steer(id: int, cur: Vector2, tgt: Vector2, dt: float, vmax: float) -> Vector2:
	var v: Vector2 = _vel.get(id, Vector2.ZERO)
	var to := tgt - cur
	var d := to.length()
	var fest := 3.0 if vmax >= V_FEST else 1.0
	var brake := BRAKE * fest
	var want := Vector2.ZERO
	# chegada: a maior velocidade que ainda dá para frear antes do alvo (com folga de 20%)
	if d > 0.002: want = to / d * minf(vmax, sqrt(2.0 * brake * 0.8 * d))
	var rate := ACC * fest if want.length() >= v.length() else brake
	v = v.move_toward(want, rate * dt)
	_vel[id] = v
	return cur + v * dt

## Velocidade atual de um jogador (testes e passada).
func speed_of(id: int) -> float:
	return (_vel.get(id, Vector2.ZERO) as Vector2).length()

# ---------- v21.3: duelos no jogo corrido (só visual: ninguém marca gol, nada muda no placar) ----------
var tackles := 0           # desarmes que rolaram no jogo corrido (testes)
var dribbles := 0          # dribles que rolaram no jogo corrido (testes)
var _duel_cd := 1.0        # tempo até o próximo duelo poder acontecer
var _cut := Vector2.ZERO   # drible: o dono da bola corta para o lado
var _cut_t := 0.0
var _beaten_id := -999     # quem levou o drible (fica para trás por um instante)
var _beaten_t := 0.0
var last_duel := ""        # "desarme" | "drible" | "" (testes)

## Quando o marcador chega no dono da bola, sai um duelo: desarme (a posse troca), drible (o dono
## corta para o lado e o marcador fica para trás) ou nada (o dono solta a bola logo).
## O herói não perde a bola no jogo corrido (perder a bola é coisa das decisões).
func _duel_step(dt: float) -> void:
	_duel_cd -= dt
	_cut_t = maxf(0.0, _cut_t - dt)
	_beaten_t = maxf(0.0, _beaten_t - dt)
	if _pass_on or _feed != "" or holder == -2 or celebrate > 0.0 or _run_team >= 0 or in_scene or _duel_cd > 0.0: return
	var foe := _nearest(1 - poss, ball)
	if foe < 0: return
	var hpos := _pos(poss, holder)
	var fpos := _pos(1 - poss, foe)
	if hpos.distance_to(fpos) > 0.065: return
	_duel_cd = _rng.randf_range(1.6, 2.6)
	var team_share := share if poss == 0 else 1.0 - share
	var r := _rng.randf()
	var p_tk := clampf(0.38 - (team_share - 0.5) * 0.5, 0.2, 0.55)
	if holder == -1: p_tk = 0.0
	if r < p_tk:
		# desarme: o marcador entra na bola, ela muda de dono e o desarmado cai para trás
		last_duel = "desarme"
		tackles += 1
		_beaten_id = holder + (20 if poss == 1 else 0) if holder >= 0 else 99
		_beaten_t = 0.7
		_kick_id = foe + (20 if poss == 0 else 0)
		_kick_from = _t() - 0.11
		_kick_until = _kick_from + 0.3
		poss = 1 - poss
		holder = foe
		_hold = _rng.randf_range(0.5, 0.9)
		if is_inside_tree() and size.x > 0.0:
			_puff(P(ball))
			AudioManager.sfx("kick")
	elif r < p_tk + 0.42:
		# drible: o dono da bola corta para o lado (para longe do marcador) e passa
		last_duel = "drible"
		dribbles += 1
		var side := 1.0 if hpos.x >= fpos.x else -1.0
		if hpos.x > 0.85: side = -1.0
		elif hpos.x < 0.15: side = 1.0
		_cut = Vector2(0.11 * side, -0.05 if poss == 0 else 0.05)
		_cut_t = 0.5
		_beaten_id = foe + (20 if poss == 0 else 0)
		_beaten_t = 0.8
		_hold = maxf(_hold, 0.55)
		if is_inside_tree() and size.x > 0.0: _puff(P(fpos))
	else:
		last_duel = ""
		_hold = minf(_hold, 0.2)   # apertado: solta a bola

## v21.2: índice do jogador no campo ao vivo a partir da vaga na escalação (0 = goleiro, 1..10 = vagas da formação).
func live_idx(team: int, xi_idx: int) -> int:
	if xi_idx <= 0: return -2
	var j := xi_idx - 1
	if team == 1: return j if j < ap.size() else -2
	if j == _hero_slot: return -1
	return j - (1 if j > _hero_slot else 0)

## Cerimônia antes do apito: os dois times entram em fila no meio-campo, ao lado da arbitragem, os
## capitães vão até o árbitro (com a bola), todo mundo corre para a formação e a bola vai ao centro.
## Não mexe no relógio nem no placar. skip(): devolve true para encerrar na hora.
## caps: [vaga do capitão do seu time, vaga do capitão adversário] (índices da escalação).
func ceremony(caps: Array, skip: Callable = Callable(), spd: float = 1.0, entrance: bool = true) -> void:
	if not live: return
	_end_run()
	free_play = false
	_pass_on = false
	trail.clear()
	_vel.clear()
	_cer_caps = [live_idx(0, int(caps[0])) if caps.size() > 0 else -99, live_idx(1, int(caps[1])) if caps.size() > 1 else -99]
	cer_on = true
	_cer_t = 0.0
	_cer_spd = maxf(spd, 0.5)
	_cam_target = clampf(0.5, 0.0, cam_max())
	var steps := []   # [duração, fase]
	if entrance:
		# v21.3: todo mundo começa dentro do túnel (fora da tela, na altura do meio-campo)
		for i in hp.size(): hp[i] = TUNNEL
		for i in ap.size(): ap[i] = TUNNEL
		me = TUNNEL
		gk2 = TUNNEL
		keeper = TUNNEL
		ref = TUNNEL
		ast1 = TUNNEL
		ast2 = TUNNEL
		steps.append([ENTRANCE_T, 0])
	steps.append([0.8, 1])
	steps.append([1.4, 2])
	var tk := _anim_token
	for st in steps:
		_cer_phase = int(st[1])
		cer_phase_changed.emit(_cer_phase)
		if _cer_phase == 0: AudioManager.sfx("crowd_roar")
		if _cer_phase == 2: AudioManager.sfx("ok")
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < int(float(st[0]) * 1000.0 / _cer_spd):
			if not is_inside_tree() or not cer_on or tk != _anim_token: break
			if skip.is_valid() and bool(skip.call()): break
			await get_tree().process_frame
		if not is_inside_tree() or (skip.is_valid() and bool(skip.call())): break
	cer_on = false
	_cer_phase = 0
	_cam_target = -1.0
	# quem ainda estava no túnel (pulou no meio da entrada) aparece direto na fila
	for i in hp.size(): if (hp[i] as Vector2).x < 0.0: hp[i] = home_base[i]
	for i in ap.size(): if (ap[i] as Vector2).x < 0.0: ap[i] = away_base[i]
	if me.x < 0.0: me = hero_base
	if gk2.x < 0.0: gk2 = Vector2(0.5, 1.95)
	if keeper.x < 0.0: keeper = Vector2(0.5, 0.05)
	if ref.x < 0.0: ref = Vector2(0.62, 1.1)
	if ast1.x < 0.0 or ast1.y < 0.0: ast1 = Vector2(-0.025, 0.6)
	if ast2.x < 0.5: ast2 = Vector2(1.025, 1.4)
	kickoff(0)
	free_play = true
	cer_phase_changed.emit(-1)
	if is_inside_tree(): AudioManager.sfx("whistle")

signal cer_phase_changed(phase: int)   # 0 entrada · 1 alinhados · 2 capitães · -1 fim
const TUNNEL := Vector2(-0.12, 1.0)   # boca do túnel: lateral esquerda, na linha do meio-campo
const ENTRANCE_T := 2.7
const V_WALK := 0.8
var _cer_t := 0.0
var _cer_spd := 1.0

## Alvos da cerimônia (quadro a quadro). Fase 0: entrada em fila pelo túnel, a arbitragem na
## frente e os dois times lado a lado, um par por vez. Fases 1 e 2: alinhados; capitães no centro.
func _cer_step(dt: float) -> void:
	_cer_t += dt * _cer_spd
	var k := clampf(dt * 2.6, 0.0, 1.0)
	var hid: Array = [-2]
	for i in hp.size(): hid.append(i)
	hid.insert(mini(_hero_slot + 1, hid.size()), -1)
	for j in hid.size():
		var id: int = hid[j]
		var t := Vector2(0.08 + 0.84 * float(j) / float(maxi(1, hid.size() - 1)), 1.1)
		var cur: Vector2 = me if id == -1 else (gk2 if id == -2 else hp[id])
		var nxt := _cer_move(cur, t, j, dt, k, _cer_phase >= 2 and id == int(_cer_caps[0]), Vector2(0.46, 1.035))
		if id == -1: me = nxt
		elif id == -2: gk2 = nxt
		elif not hidden_h.has(id): hp[id] = nxt
	var aid: Array = [-2]
	for i in ap.size(): aid.append(i)
	for j in aid.size():
		var id2: int = aid[j]
		var t2 := Vector2(0.08 + 0.84 * float(j) / float(maxi(1, aid.size() - 1)), 0.9)
		var cur2: Vector2 = keeper if id2 == -2 else ap[id2]
		var nxt2 := _cer_move(cur2, t2, j, dt, k, _cer_phase >= 2 and id2 == int(_cer_caps[1]), Vector2(0.54, 0.965))
		if id2 == -2: keeper = nxt2
		elif not hidden_a.has(id2): ap[id2] = nxt2
	# arbitragem: sai primeiro do túnel, o árbitro com a bola
	if _cer_phase == 0:
		ref = ref.move_toward(Vector2(0.5, 1.0), V_WALK * dt * _cer_spd)
		if _cer_t > 0.08: ast1 = ast1.move_toward(Vector2(0.41, 1.0), V_WALK * dt * _cer_spd)
		if _cer_t > 0.16: ast2 = ast2.move_toward(Vector2(0.59, 1.0), V_WALK * dt * _cer_spd)
	else:
		ref = ref.lerp(Vector2(0.5, 1.0), k)
		ast1 = ast1.lerp(Vector2(0.41, 1.0), k)
		ast2 = ast2.lerp(Vector2(0.59, 1.0), k)
	ball = ref + Vector2(0.018, 0.012)
	ball_h = 0.0
	var tc := _cam_target if _cam_target >= 0.0 else clampf(0.5, 0.0, cam_max())
	cam_y = lerpf(cam_y, tc, clampf(dt * 3.0, 0.0, 1.0))

## Um passo da cerimônia para um jogador (o j-ésimo da fila do time).
func _cer_move(cur: Vector2, row: Vector2, j: int, dt: float, k: float, cap: bool, cap_at: Vector2) -> Vector2:
	if _cer_phase == 0:
		if _cer_t < 0.35 + float(j) * 0.1: return TUNNEL   # ainda no túnel, esperando a vez
		return cur.move_toward(row, V_WALK * dt * _cer_spd)
	if cap: return cur.lerp(cap_at, clampf(dt * 5.0, 0.0, 1.0))   # o capitão vai até o árbitro
	return cur.lerp(row, k)

## v21.1: o artilheiro do gol narrado cola na bola enquanto conduz (atrás dela, do lado do
## próprio campo); depois do chute corre até a bandeirinha de escanteio para comemorar.
func _run_follow(cur: Vector2, team: int, dt: float) -> Vector2:
	if not _run_shot:
		var behind := Vector2(-0.008, 0.026) if team == 0 else Vector2(0.008, -0.026)
		# v21.7: no cabeceio e no chute de primeira ele espera a bola na área, não corre atrás dela
		if _run_wait.x >= 0.0 and ball.distance_to(_run_wait) > 0.05:
			return _clampw(cur.move_toward(_run_wait + behind, dt * 0.6))
		return _clampw(cur.lerp(ball + behind, clampf(dt * 14.0, 0.0, 1.0)))
	if _cel_at.x < 0.0 or celebrate <= 0.0: return cur   # acabou a festa: volta para a forma do time
	return _clampw(cur.move_toward(_cel_at, dt * 0.42))

## v21.3: enquanto o lance do artilheiro está ativo (conduzindo ou correndo para a bandeirinha),
## só o _run_follow move ele. Antes passava também pelo alvo do abraço (ele mesmo), o que o
## empurrava para longe da bandeirinha com a corrida da comemoração.
func _run_owns(team: int, i: int) -> bool:
	if _run_team != team or i != _run_idx: return false
	return not _run_shot or (_cel_at.x >= 0.0 and celebrate > 0.0)

## Move o artilheiro pelo lance e guarda a velocidade dele (a freada continua de onde parou).
func _run_move(id: int, cur: Vector2, team: int, dt: float) -> Vector2:
	var nxt := _run_follow(cur, team, dt)
	if dt > 0.0: _vel[id] = (nxt - cur) / dt
	return nxt

## Fim do gol narrado (ou um lance interrompeu): todo mundo volta ao normal.
func _end_run() -> void:
	_run_team = -1
	_run_wait = Vector2(-1, -1)
	_run_idx = -99
	_run_shot = false
	_cel_at = Vector2(-1, -1)
	if _cel_team != 0: celebrate = 0.0
	_cel_team = 0
	goal_cam("")

## v21.1: condução de verdade: cada toque empurra a bola um pouco à frente e o jogador alcança.
## Devolve 0..1 (0 = colada no pé, 1 = no ponto mais longe do toque). O goleiro segura na mão.
func dribble_reach(holder_idx: int, clock: float) -> float:
	if holder_idx == -2: return 0.0
	var tch := fmod(clock * 2.1 + float(holder_idx + 3) * 0.37, 1.0)
	return tch / 0.16 if tch < 0.16 else 1.0 - (tch - 0.16) / 0.84

func _clampw(v: Vector2) -> Vector2:
	return Vector2(clampf(v.x, 0.04, 0.96), clampf(v.y, 0.04, 1.96))

func _ball_step(dt: float) -> void:
	if _pass_on:
		_pass_k += dt / _pass_dur
		var to := _pos(_pass_team, _pass_owner)
		var e := clampf(_pass_k, 0.0, 1.0)
		ball = _pass_from.lerp(to, 1.0 - pow(1.0 - e, 2.0))
		ball_h = sin(e * PI) * (26.0 if _pass_from.distance_to(to) > 0.35 else 6.0)
		if _pass_k >= 1.0:
			ball_h = 0.0
			_pass_on = false
			poss = _pass_team
			holder = _pass_owner
			_hold = _rng.randf_range(0.75, 1.5) if _feed == "" else _rng.randf_range(0.45, 0.8)
		return
	ball_h = 0.0
	var hold := _pos(poss, holder)
	var reach := dribble_reach(holder, _clock)
	var off := Vector2(0.012, -0.016 - 0.02 * reach)
	ball = hold + (off if poss == 0 else -off)
	if _feed != "" and fed(): return   # a bola chegou: fica com quem tem que estar (o lance vai começar)
	_hold -= dt
	if _hold <= 0.0: _do_pass()

## Próximo passe do jogo corrido. No terço final o goleiro fica com a bola: o jogo corrido
## nunca faz gol (os gols vêm só da narração da partida).
func _do_pass() -> void:
	var from := _pos(poss, holder)
	if _feed != "" and _feed_pass(from): return
	if (poss == 0 and from.y < 0.34) or (poss == 1 and from.y > 1.66):
		_start_pass(1 - poss, -2)
		return
	var cands := []
	var lst: Array = hp if poss == 0 else ap
	var idxs: Array = range(lst.size())
	if poss == 0 and _hero_free(): idxs.append(-1)
	if (poss == 0 and from.y > 1.45) or (poss == 1 and from.y < 0.55): idxs.append(-2)
	var tot := 0.0
	var hid_now: Dictionary = hidden_h if poss == 0 else hidden_a
	for i in idxs:
		if i == holder or (i >= 0 and hid_now.has(i)): continue
		var p := _pos(poss, i)
		var d := from.distance_to(p)
		if d > 0.75 or d < 0.05: continue
		var prog := (from.y - p.y) if poss == 0 else (p.y - from.y)
		var w := maxf(0.15, 1.0 + clampf(prog, -0.3, 0.5) * 4.0)
		if i == -1: w *= 1.6
		if i == -2: w *= 0.4
		cands.append([i, w])
		tot += w
	if cands.is_empty():
		_start_pass(poss, _nearest(poss, from + Vector2(0, -0.2 if poss == 0 else 0.2), poss == 0))
		return
	var r := _rng.randf() * tot
	var pick: int = cands[0][0]
	for c in cands:
		r -= float(c[1])
		if r <= 0.0:
			pick = int(c[0])
			break
	var team_share := share if poss == 0 else 1.0 - share
	if _rng.randf() < 0.1 + (0.5 - team_share) * 0.3:
		var mid := from.lerp(_pos(poss, pick), 0.55)
		_start_pass(1 - poss, _nearest(1 - poss, mid))
		return
	_start_pass(poss, pick)

## v17.5: o jogo corrido termina com a bola no lugar do lance. Ataque: o time trabalha a bola
## até o herói (passe de um companheiro perto dele, ou lançamento). Defesa ("def"): o adversário
## recupera e a bola vai para o atacante mais perto de você.
func feed_hero(kind: String) -> void:
	if not live: return
	_feed = kind if kind != "" else "ataque"
	_hold = minf(_hold, 0.5)

func fed() -> bool:
	if _feed == "": return true
	if _pass_on: return false
	if _feed == "def":
		return poss == 1 and holder >= 0 and _pos(1, holder).distance_to(me) < 0.32
	return poss == 0 and holder == -1

func _feed_pass(from: Vector2) -> bool:
	if _feed == "def":
		if poss == 0:
			# perde a bola: um adversário intercepta perto de onde ela está
			_start_pass(1, _nearest(1, from))
			return true
		var tgt := _nearest(1, me)
		if holder == tgt: return false
		_start_pass(1, tgt)
		return true
	if poss == 1:
		# o seu time recupera a bola (desarme do companheiro mais perto)
		_start_pass(0, _nearest(0, from))
		return true
	if holder == -1: return false
	# se estiver longe, toca primeiro para um companheiro mais perto de você
	if from.distance_to(me) > 0.6:
		var best := -1
		var bd := from.distance_to(me)
		for i in hp.size():
			if hidden_h.has(i) or i == holder: continue
			var q: Vector2 = hp[i]
			if q.distance_to(me) < bd - 0.15 and from.distance_to(q) < 0.6:
				bd = q.distance_to(me)
				best = i
		if best >= 0:
			_start_pass(0, best)
			return true
	_start_pass(0, -1)
	return true

func _start_pass(team: int, idx: int) -> void:
	if team == 0 and idx == -1 and not _hero_free(): idx = _nearest(0, ball)   # v22.0: quem sai não recebe
	_pass_on = true
	_pass_from = ball
	_pass_team = team
	_pass_owner = idx
	_pass_k = 0.0
	_pass_dur = clampf(ball.distance_to(_pos(team, idx)) * 1.35, 0.4, 1.1)   # v17.5: passes mais calmos
	passes += 1
	# v19.7: quem passa faz o gesto de chute e levanta um tufo de grama
	if holder != -2:
		_kick_id = 99 if (poss == 0 and holder == -1) else (holder + (20 if poss == 1 else 0))
		_kick_from = _t() - 0.11   # a bola sai no contato (40% do gesto): a preparação já passou
		_kick_until = _kick_from + 0.3
	if is_inside_tree() and size.x > 0.0: _puff(P(ball))

## Lance de decisão no ao vivo: os jogadores mais próximos de cada papel viram os protagonistas
## (sem duplicar ninguém: eles saem do "fundo"). anim: corre até as posições do lance.
func _absorb(anim: bool, dur: float = 0.45) -> void:
	var sc_me := me
	var sc_ball := ball
	var sc_m: Array = mates.duplicate()
	var sc_o: Array = opps.duplicate()
	var from_m := []
	var from_o := []
	_abs_h.clear()
	_abs_a.clear()
	for m in sc_m:
		var i := _nearest(0, m)
		if i < 0:
			_abs_h.append(-1)
			from_m.append(m)
			continue
		hidden_h[i] = true
		_abs_h.append(i)
		from_m.append(hp[i])
	for o in sc_o:
		var j := _nearest(1, o)
		if j < 0:
			_abs_a.append(-1)
			from_o.append(o)
			continue
		hidden_a[j] = true
		_abs_a.append(j)
		from_o.append(ap[j])
	if not anim: return
	var me0: Vector2 = _cur_me
	var ball0: Vector2 = _cur_ball
	# começa de onde cada um estava no jogo corrido (sem "teleporte" no primeiro quadro)
	me = me0
	ball = ball0
	for a in sc_m.size(): mates[a] = from_m[a]
	for b in sc_o.size(): opps[b] = from_o[b]
	_scene_tw = create_tween()
	_scene_tw.tween_method(func(t: float):
		var e := 1.0 - pow(1.0 - t, 3.0)
		me = me0.lerp(sc_me, e)
		ball = ball0.lerp(sc_ball, e)
		for a in sc_m.size(): mates[a] = (from_m[a] as Vector2).lerp(sc_m[a], e)
		for b in sc_o.size(): opps[b] = (from_o[b] as Vector2).lerp(sc_o[b], e)
		queue_redraw(), 0.0, 1.0, dur)

var _cur_me := Vector2.ZERO
var _cur_ball := Vector2.ZERO

## Devolve os protagonistas do lance ao "fundo" (na posição em que terminaram).
func _unabsorb() -> void:
	for a in _abs_h.size():
		var i: int = _abs_h[a]
		if i >= 0 and i < hp.size():
			if a < mates.size(): hp[i] = mates[a]
			hidden_h.erase(i)
	for b in _abs_a.size():
		var j: int = _abs_a[b]
		if j >= 0 and j < ap.size():
			if b < opps.size(): ap[j] = opps[b]
			hidden_a.erase(j)
	_abs_h.clear()
	_abs_a.clear()
	hidden_h.clear()
	hidden_a.clear()
	for j in sent_off: hidden_a[j] = true   # v22.0: o expulso não volta

## Depois do lance volta o jogo corrido. mode: "" segue de onde parou (fica com a bola quem
## estiver mais perto), "gol" = saída do adversário, "sofreu" = saída do seu time.
func resume(mode: String = "") -> void:
	if not live: return
	if _scene_tw and _scene_tw.is_valid(): _scene_tw.kill()
	_unabsorb()
	if mode != "gol" and mode != "sofreu": _end_run()
	mates = []
	opps = []
	oy = 0.0
	in_scene = false
	_cam_target = -1.0
	trail.clear()
	if mode == "gol": kickoff(1)
	elif mode == "sofreu": kickoff(0)
	else:
		var nh := _nearest(0, ball, true)
		var na := _nearest(1, ball, true)
		if _pos(0, nh).distance_squared_to(ball) <= _pos(1, na).distance_squared_to(ball):
			poss = 0
			holder = nh
		else:
			poss = 1
			holder = na
		_hold = 0.7
	free_play = true

## Gol da narração (de um companheiro ou do adversário). v21.1: tem artilheiro de verdade: o
## jogador mais perto do lance conduz a bola com toques, prepara e finaliza (som do chute), e
## depois corre até a bandeirinha de escanteio com o time em volta; no gol sofrido quem comemora
## é o adversário.
## v21.7: cada gol tem um tipo de chute com trajetória própria (SHOT_KINDS): colocado (com curva,
## no canto), forte (reto, rápido, no alto da rede), rasteiro (sem tirar a bola do chão), de primeira
## (passe e chute sem dominar) e cabeceio (cruzamento alto da ponta). who/ast: nome de quem marcou e
## de quem deu o passe, numa placa sobre o artilheiro durante a festa. Quem levou o gol fica
## cabisbaixo. Nada disso mexe no placar: o gol já foi decidido pelo motor.
func goal_anim(side: int, kind: String = "", who: String = "", ast: String = "") -> void:
	if not live:
		net_hit()
		return
	if _scene_tw and _scene_tw.is_valid(): _scene_tw.kill()
	_unabsorb()
	_end_run()
	mates = []
	opps = []
	in_scene = false
	free_play = false
	_pass_on = false
	if not kind in SHOT_KINDS: kind = SHOT_KINDS[_rng.randi() % SHOT_KINDS.size()]
	shot_kind = kind
	goal_tag = who
	goal_sub = ast
	_tag_t = 0.0
	if not _replaying: _last_play = {"t": "gol", "side": side, "kind": kind, "who": who, "ast": ast, "rng": _rng.state, "snap": _snap()}
	var top := side == 0
	var fy := 1.0 if top else -1.0   # para onde o ataque vai (y diminui atacando para cima)
	var start := Vector2(0.32 + _rng.randf() * 0.36, 0.24 if top else 1.76)
	var gx := 0.45 + _rng.randf() * 0.1
	if kind == "colocado": gx = 0.43 if start.x > 0.5 else 0.57   # no canto oposto ao lado de onde chuta
	if kind == "cabeceio" or kind == "primeira": start = Vector2(0.42 + _rng.randf() * 0.16, 0.15 if top else 1.85)
	var goal := Vector2(gx, -0.01 if top else 2.01)
	var carry := start + Vector2((0.5 - start.x) * 0.25, 0.22 * fy)   # de onde ele arranca conduzindo
	var wing := Vector2(0.07 if _rng.randf() < 0.5 else 0.93, 0.14 if top else 1.86)   # ponta do cruzamento
	var passer_at := start + Vector2(0.22 if start.x < 0.5 else -0.22, 0.13 * fy)       # quem toca para o chute de primeira
	_cam_target = 0.0 if top else cam_max()
	_run_team = side
	_run_idx = _nearest(side, carry if kind in ["colocado", "forte", "rasteiro"] else start)
	if _run_idx < 0: _run_team = -1
	if kind == "cabeceio" or kind == "primeira": _run_wait = start
	if _anim_tw and _anim_tw.is_valid(): _anim_tw.kill()
	_anim_token += 1
	var tok := _anim_token
	var tw := create_tween()
	_anim_tw = tw
	var cine := not Motion.reduced()
	var sl := 1.0 if cine else 0.75   # sem câmera lenta nas animações reduzidas
	var from_h := 0.0
	match kind:
		"cabeceio":
			# a bola vai até a ponta, sobe no cruzamento e chega alta na área
			_tw_vec(tw, "ball", ball, wing, 0.5, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			_arc(tw, 8.0, 0.5)
			tw.tween_interval(0.08)
			tw.tween_callback(func(): AudioManager.sfx("kick"))
			_fly(tw, wing, start, 0.7 * sl, 42.0, 0.0, 0.0, 24.0, Tween.EASE_OUT)
			from_h = 24.0
		"primeira":
			# passe rasteiro de um companheiro e o chute sem dominar
			_tw_vec(tw, "ball", ball, passer_at, 0.5, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			_arc(tw, 6.0, 0.5)
			tw.tween_callback(func(): AudioManager.sfx("kick"))
			_fly(tw, passer_at, start, 0.32 * sl, 2.0, 0.0, 0.0, 0.0, Tween.EASE_OUT)
		_:
			_tw_vec(tw, "ball", ball, carry, 0.45, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			_arc(tw, 10.0, 0.45)
			_tw_vec(tw, "ball", carry, start, 0.6, Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	# preparação do chute: o pé vai atrás um instante antes do contato (no cabeceio, só o salto)
	tw.tween_callback(func(): _wind_up(side))
	tw.tween_interval(0.14 if kind != "primeira" else 0.05)
	tw.tween_callback(func(): _strike(side, kind))
	# v21.4: câmera lenta no chute, com a câmera aproximando da boca do gol
	if cine:
		tw.tween_callback(func(): goal_cam("chute", Vector2(goal.x, 0.08 if top else 1.92)))
	match kind:
		"colocado": _fly(tw, start, goal, 0.62 * sl, 16.0, 0.07 * (1.0 if goal.x > start.x else -1.0) * fy, from_h, 6.0)
		"forte": _fly(tw, start, goal, 0.3 * sl, 6.0, 0.0, from_h, 15.0)
		"rasteiro": _fly(tw, start, goal, 0.5 * sl, 0.0, 0.015, from_h, 0.0)
		"cabeceio": _fly(tw, start, goal, 0.4 * sl, 5.0, 0.0, from_h, 4.0)
		_: _fly(tw, start, goal, 0.38 * sl, 9.0, 0.0, from_h, 8.0)
	var gside := signf(goal.x - 0.5) if absf(goal.x - 0.5) > 0.01 else 1.0
	tw.parallel().tween_callback(func(): _dive(top, gside * (0.85 if _rng.randf() < 0.6 else -0.85), 0.28)).set_delay(0.1)
	await tw.finished
	if not is_inside_tree() or tok != _anim_token: return
	ball_h = 0.0
	if top: net_hit()
	else: net2_hit()
	_goal_burst(top, UI.GOLD if top else UI.RED)
	_flash(UI.GREEN if top else UI.RED)
	if _replaying:
		_replay_mark = true   # no replay o lance termina na rede (sem a festa de novo)
		return
	# quem levou o gol fica de mãos na cintura, devagar, enquanto o outro time comemora
	_sad_team = 1 - side
	_sad_t = 2.8
	_gk_sad = 1 if top else 2   # v21.9: o goleiro vencido levanta e fica de mãos na cintura
	_gk_sad_t = 2.8
	reactions += 1
	if _run_team >= 0:
		var sp := _pos(_run_team, _run_idx)
		_cel_at = Vector2(0.06 if sp.x < 0.5 else 0.94, 0.07 if top else 1.93)
		_cel_team = side
		celebrate = 2.4
		if goal_tag != "": _tag_t = 2.6
	if cine:
		goal_cam("rede", Vector2(goal.x, 0.03 if top else 1.97))
		get_tree().create_timer(0.4).timeout.connect(func():
			if is_inside_tree() and tok == _anim_token and _run_team >= 0: goal_cam("festa", _pos(_run_team, _run_idx)))
	await get_tree().create_timer(2.2 if cine else 1.7).timeout
	if not is_inside_tree() or in_scene or tok != _anim_token: return
	goal_cam("")
	_cam_target = -1.0
	kickoff(1 if top else 0)
	free_play = true

## v21.7: voo da bola de from até to. peak: altura no meio do caminho (px); bend: curva lateral
## (unidades do campo, máxima no meio); from_h/end_h: altura no começo e no fim (cabeceio, bola na
## parte de cima da rede). Usa a mesma sombra no chão de sempre (ball_h).
func _fly(tw: Tween, from: Vector2, to: Vector2, dur: float, peak: float, bend: float, from_h: float = 0.0, end_h: float = 0.0, ease := Tween.EASE_IN) -> void:
	var d := to - from
	var nrm := Vector2(-d.y, d.x).normalized() if d.length() > 0.0001 else Vector2.ZERO
	tw.tween_method(func(k: float):
		ball = from + d * k + nrm * bend * sin(k * PI)
		ball_h = from_h * (1.0 - k) + end_h * k + sin(k * PI) * peak
		queue_redraw(), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(ease)

## v21.4: câmera de transmissão no gol. "chute": aproxima da boca do gol (câmera lenta);
## "rede": soco de zoom na rede estufando; "festa": acompanha o artilheiro até a bandeirinha;
## "": volta ao normal. Não mexe em nada do jogo, só no desenho.
func goal_cam(mode: String, at: Vector2 = Vector2(-1, -1)) -> void:
	_zoom_follow = false
	match mode:
		"chute":
			zoom_at = at
			_zoom_cut = 1.4
			_zoom_rate = 4.0
		"rede":
			zoom_at = at
			_zoom_cut = 1.75
			_zoom_rate = 10.0
		"festa":
			zoom_at = at
			_zoom_cut = 1.5
			_zoom_rate = 2.5
			_zoom_follow = true
		_:
			_zoom_cut = 0.0
			_zoom_rate = 3.0

## Preparação do chute do gol narrado (perna atrás).
func _wind_up(side: int) -> void:
	if _run_team < 0: return
	_kick_id = _run_idx + (20 if side == 1 else 0)
	_kick_from = _t()
	_kick_until = _kick_from + 0.45

## Contato: som, tufo de grama e tremor; a partir daqui o artilheiro solta a bola.
## v21.7: o chute forte treme mais; o cabeceio não levanta grama.
func _strike(side: int, kind: String = "") -> void:
	_run_shot = true
	shake = maxf(shake, 7.0 if kind == "forte" else (2.0 if kind == "cabeceio" else 3.0))
	if kind == "cabeceio":
		AudioManager.sfx("kick")
		return
	AudioManager.sfx("kick")
	if is_inside_tree() and size.x > 0.0: _puff(P(ball))

## Quase-gol narrado: a jogada chega perto da área e termina na trave ou nas mãos do goleiro.
## Quase-gol no jogo corrido. v21.9: o goleiro defende de jeitos diferentes (`save`, vazio = sorteio):
## encaixe (segura no peito e repõe com um chutão), espalmada (salto no canto, a bola sai pela linha
## de fundo), rasteira (mergulho rente à grama, a bola rebate para a área) ou trave. A câmera fecha no
## goleiro durante a defesa (menos com animações reduzidas). Só mostra: o lance já foi decidido.
func chance_anim(side: int, save: String = "") -> void:
	if not live or in_scene: return
	if not _replaying and (_card_run.x > -0.5 or _card_t > 0.0): return   # o árbitro está mostrando um cartão
	if _anim_tw and _anim_tw.is_valid(): return   # um gol/quase-gol já está sendo mostrado
	if _scene_tw and _scene_tw.is_valid(): _scene_tw.kill()
	_end_run()
	free_play = false
	_pass_on = false
	var top := side == 0
	var kind := save if save in SAVE_KINDS else ""
	if kind == "":
		var r := _rng.randf()
		kind = "trave" if r < 0.22 else ("encaixe" if r < 0.5 else ("espalmada" if r < 0.78 else "rasteira"))
	if not _replaying:
		last_save = kind
		saves_shown += 1
		_last_play = {"t": "defesa", "side": side, "kind": kind, "rng": _rng.state, "snap": _snap()}
	var cine := not Motion.reduced()
	var fy := 1.0 if top else -1.0          # para dentro do campo, visto do gol
	var gy := 0.0 if top else 2.0           # linha do gol
	var start := Vector2(0.3 + _rng.randf() * 0.4, 0.26 if top else 1.74)
	var cs := 1.0 if _rng.randf() < 0.5 else -1.0
	var px := 0.5 + cs * 0.08
	_cam_target = 0.0 if top else cam_max()
	# v21.7: o atacante mais perto conduz a bola até a finalização (como no gol narrado)
	_run_team = side
	_run_idx = _nearest(side, start)
	if _run_idx < 0: _run_team = -1
	_anim_token += 1
	var tok := _anim_token
	var tw := create_tween()
	_anim_tw = tw
	_tw_vec(tw, "ball", ball, start, 0.7, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	tw.tween_callback(func(): _wind_up(side))
	tw.tween_interval(0.12)
	tw.tween_callback(func(): _strike(side, "rasteiro" if kind == "rasteira" else ""))
	if cine: tw.tween_callback(func(): goal_cam("chute", Vector2(0.5, 0.08 if top else 1.92)))
	if kind == "trave":
		var end := Vector2(px, gy)
		_tw_vec(tw, "ball", start, end, 0.32, Tween.TRANS_SINE, Tween.EASE_IN)
		_arc(tw, 12.0, 0.32)
		tw.tween_callback(func(): shake = 4.0)
		# bate na trave e volta para a área
		_tw_vec(tw, "ball", end, end + Vector2((0.5 - px) * 0.6, 0.12 * fy), 0.3, Tween.TRANS_QUAD, Tween.EASE_OUT)
	else:
		var dur := 0.36
		var peak := 9.0
		var end_h := 10.0
		match kind:
			"espalmada":
				peak = 14.0
				end_h = 16.0
				tw.parallel().tween_callback(func(): _dive(top, cs * 0.95, 0.22, 0.85)).set_delay(0.06)
			"rasteira":
				peak = 0.0
				end_h = 0.0
				dur = 0.4
				tw.parallel().tween_callback(func(): _dive(top, cs * 0.9, 0.24, 0.85, 1.0)).set_delay(0.06)
		# a bola vai buscar as luvas (ou o peito, no encaixe) onde elas estiverem a cada quadro
		var p0 := start
		var k_end := kind
		tw.tween_method(func(k: float):
			var e := glove_point(top) if k_end != "encaixe" else (keeper if top else gk2) + Vector2(0.0, 0.012 * fy)
			ball = p0.lerp(e, k)
			ball_h = sin(k * PI) * peak + end_h * k
			trail.append(ball)
			if trail.size() > 8: trail.pop_front()
			queue_redraw(), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			shake = 4.0
			AudioManager.sfx("save")
			Motion.ring(self, P(ball) - Vector2(0, ball_h * zoom), Color.WHITE, 70, 0.3))
		match kind:
			"encaixe":
				tw.tween_callback(func():
					_gk_hold = 1 if top else 2
					_gk_hold_t = 1.25)
			"espalmada":
				# a ponta dos dedos desvia: a bola passa por fora da trave e sai pela linha de fundo
				tw.tween_method(func(k: float):
					var e0 := glove_point(top)
					ball = e0.lerp(Vector2(0.5 + cs * 0.16, gy - 0.03 * fy), k)
					ball_h = 16.0 + sin(k * PI) * 14.0 - 12.0 * k
					queue_redraw(), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			"rasteira":
				# rebate no corpo e volta para a área
				tw.tween_method(func(k: float):
					var e1 := glove_point(top)
					ball = e1.lerp(e1 + Vector2(-cs * 0.03, 0.11 * fy), k)
					ball_h = 0.0
					queue_redraw(), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	if not _chance_alive(tok): return
	if kind != "encaixe": ball_h = 0.0
	_flash(Color.WHITE if kind == "trave" else (UI.GOLD if top else UI.BLUE))
	if _replaying:
		_replay_mark = true
		return
	# v21.7: quem finalizou leva as mãos à cabeça; na defesa, o goleiro vibra
	var shooter := _run_idx if _run_team == side else _nearest(side, start)
	if shooter >= 0:
		_lament_id = shooter + (20 if side == 1 else 0)
		_lament_t = 1.8
		reactions += 1
	_end_run()   # o finalizador volta para a forma do time (de mãos na cabeça)
	if kind != "trave":
		# vibra com a defesa (no encaixe, os braços sobem depois da reposição: segurar vem antes)
		_gk_joy = 1 if top else 2
		_gk_joy_t = 1.8 if kind != "encaixe" else 2.4
	var def_team := 1 if top else 0
	if kind == "encaixe":
		# segura a bola alguns instantes (câmera ainda nele) e repõe com um chutão para o meio-campo
		if cine: goal_cam("chute", Vector2(0.5, 0.08 if top else 1.92))
		await get_tree().create_timer(1.0).timeout
		if not _chance_alive(tok): return
		_gk_hold = 0
		_gk_hold_t = 0.0
		goal_cam("")
		var from := ball
		var land := Vector2(0.35 + _rng.randf() * 0.3, 0.7 if top else 1.3)
		AudioManager.sfx("kick")
		var pt := create_tween()
		_anim_tw = pt
		_tw_vec(pt, "ball", from, land, 0.9, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_arc(pt, 46.0, 0.9)
		await pt.finished
		if not _chance_alive(tok): return
		ball_h = 0.0
		_cam_target = -1.0
		poss = def_team
		holder = _nearest(def_team, land)
		_hold = 0.4
		free_play = true
		return
	await get_tree().create_timer(0.3).timeout
	if not _chance_alive(tok): return
	goal_cam("")
	_cam_target = -1.0
	# quem defende fica com a bola (goleiro) ou a zaga afasta o rebote
	poss = def_team
	if kind == "rasteira":
		holder = _nearest(def_team, ball)
	else:
		holder = -2
	_hold = 0.6
	free_play = true

## v21.9: o quase-gol continua valendo? Se a tela trocou para um lance de decisão, solta a câmera.
func _chance_alive(tok: int) -> bool:
	if not is_inside_tree() or tok != _anim_token: return false
	if in_scene:
		_gk_hold = 0
		_gk_hold_t = 0.0
		goal_cam("")
		return false
	return true

# ======================================================================
# LANCES (decisões, treino e replay)
# ======================================================================

## Intervalo: a bola para no meio-campo e os times se ajeitam.
func pause_at_center() -> void:
	if not live: return
	free_play = false
	_pass_on = false
	trail.clear()
	var tw := create_tween()
	_tw_vec(tw, "ball", ball, Vector2(0.5, 1.0), 0.5, Tween.TRANS_SINE, Tween.EASE_IN_OUT)

## Posiciona os jogadores conforme o tipo de lance. snap: no ao vivo, sem a corrida até as posições.
func setup(kind: String, snap: bool = false, dur: float = 0.45) -> void:
	_end_run()
	scene_kind = kind
	kd = 0.0
	kd2 = 0.0
	_feed = ""
	lineup_mode = false
	trail.clear()
	flash = 0.0
	if live:
		if _scene_tw and _scene_tw.is_valid(): _scene_tw.kill()
		if _anim_tw and _anim_tw.is_valid(): _anim_tw.kill()
		_anim_token += 1
		_unabsorb()
		_cur_me = me
		_cur_ball = ball
	var o := 1.0 if live and kind == "def" else 0.0
	oy = o
	var d := Vector2(0, o)
	match kind:
		"def":
			me = Vector2(0.5, 0.78) + d
			ball = Vector2(0.52, 0.62) + d
			opps = [Vector2(0.52, 0.6) + d, Vector2(0.25, 0.55) + d, Vector2(0.78, 0.58) + d]
			mates = [Vector2(0.3, 0.82) + d, Vector2(0.7, 0.84) + d]
		"pass":
			me = Vector2(0.38, 0.4)
			ball = me + Vector2(0.02, 0.03)
			mates = [Vector2(0.68, 0.22), Vector2(0.2, 0.55)]
			opps = [Vector2(0.52, 0.3), Vector2(0.45, 0.18), Vector2(0.75, 0.32)]
		"dribble":
			me = Vector2(0.5, 0.48)
			ball = me + Vector2(0.02, 0.03)
			opps = [Vector2(0.5, 0.36), Vector2(0.32, 0.22), Vector2(0.7, 0.24)]
			mates = [Vector2(0.22, 0.4), Vector2(0.8, 0.45)]
		"pen":
			# pênalti: bola na marca, goleiro na linha, todo mundo fora da área
			me = Vector2(0.46, 0.23)
			ball = Vector2(0.5, 0.14)
			mates = [Vector2(0.3, 0.26), Vector2(0.66, 0.27)]
			opps = [Vector2(0.38, 0.27), Vector2(0.58, 0.26), Vector2(0.75, 0.25)]
		"hold":
			me = Vector2(0.5, 0.55)
			ball = me + Vector2(0.02, 0.03)
			opps = [Vector2(0.5, 0.44), Vector2(0.35, 0.5)]
			mates = [Vector2(0.25, 0.65), Vector2(0.75, 0.62), Vector2(0.5, 0.75)]
		_:
			me = Vector2(0.48, 0.3)
			ball = me + Vector2(0.02, 0.03)
			opps = [Vector2(0.4, 0.2), Vector2(0.6, 0.18)]
			mates = [Vector2(0.75, 0.35), Vector2(0.25, 0.4)]
	if not live or kind != "def":
		keeper = Vector2(0.5, 0.03 if kind == "pen" else 0.06)
	if live:
		free_play = false
		_pass_on = false
		in_scene = true
		_cam_target = cam_max() if kind == "def" else 0.0
		_absorb(not snap, dur)
		if snap: cam_y = _cam_target
	queue_redraw()

## A rede de cima estufa e balança (gol do seu time).
func net_hit() -> void:
	# v22.9: a rede fica estufada um instante (0,1 s) antes de balançar; antes o pico durava um
	# quadro só e, num aparelho lento, a bola entrava sem a rede estufar.
	net = 1.0
	queue_redraw()
	var tw := create_tween()
	tw.tween_interval(0.1)
	tw.tween_method(func(x: float):
		net = x
		queue_redraw(), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## A rede de baixo (seu gol) balança: gol do adversário no ao vivo.
func net2_hit() -> void:
	# v22.9: a rede fica estufada um instante (0,1 s) antes de balançar; antes o pico durava um
	# quadro só e, num aparelho lento, a bola entrava sem a rede estufar.
	net2 = 1.0
	queue_redraw()
	var tw := create_tween()
	tw.tween_interval(0.1)
	tw.tween_method(func(x: float):
		net2 = x
		queue_redraw(), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Posição na tela sem zoom nem tremor (só a rolagem da câmera).
const STAND_H := 100.0   # v21.4: altura da arquibancada desenhada atrás de cada gol (px, sem zoom)
func _raw(v: Vector2) -> Vector2:
	return Vector2(MARGIN + v.x * (size.x - 2 * MARGIN), TOP + (v.y - cam_y) * (size.y - TOP - MARGIN))

func P(v: Vector2) -> Vector2:
	var raw := _raw(v)
	if zoom != 1.0:
		# v21.4: com foco, o ponto focalizado vem para o centro da tela (suave, por _focus_k)
		var c := size / 2
		var piv := c
		if _focus_k > 0.0 and zoom_at.x > -0.5:
			var off := _raw(zoom_at) - c
			off = Vector2(clampf(off.x, -size.x * 0.4, size.x * 0.4), clampf(off.y, -size.y * 0.4, size.y * 0.4))
			piv = c + off * _focus_k
			# a câmera aproximada não sai do campo pelas laterais nem passa da arquibancada
			var hx := c.x / zoom
			var lo := MARGIN + hx
			var hi := size.x - MARGIN - hx
			piv.x = clampf(piv.x, lo, hi) if lo <= hi else c.x
			var hy := c.y / zoom
			var top_y := _raw(Vector2(0, 0)).y - STAND_H + hy
			var bot_y := _raw(Vector2(0, 2)).y + STAND_H - hy
			if top_y <= bot_y: piv.y = clampf(piv.y, top_y, bot_y)
		raw = c + (raw - piv) * zoom
	if shake > 0.0:
		var t := _t()
		raw += Vector2(sin(t * 61.0), cos(t * 53.0)) * shake
	return raw

func _t() -> float: return Time.get_ticks_msec() / 1000.0

## Efeitos que vivem quadro a quadro (também fora do jogo corrido: replay, treino, lances).
func _fx_step(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 26.0)
	led_goal = maxf(0.0, led_goal - dt)
	celebrate = maxf(0.0, celebrate - dt)
	_tag_t = maxf(0.0, _tag_t - dt)
	_sad_t = maxf(0.0, _sad_t - dt)
	_lament_t = maxf(0.0, _lament_t - dt)
	_gk_joy_t = maxf(0.0, _gk_joy_t - dt)
	_gk_sad_t = maxf(0.0, _gk_sad_t - dt)
	_card_t = maxf(0.0, _card_t - dt)
	_board_t = maxf(0.0, _board_t - dt)
	if _gk_hold_t > 0.0:
		_gk_hold_t = maxf(0.0, _gk_hold_t - dt)
		var top_h := _gk_hold == 1
		ball = (keeper if top_h else gk2) + Vector2(0.0, 0.012 if top_h else -0.012)   # bola junto ao peito
		ball_h = 10.0
		if _gk_hold_t <= 0.0: _gk_hold = 0
	var zt := 1.1 if (live and in_scene) else 1.0
	if _zoom_cut > 0.0: zt = _zoom_cut
	zoom = lerpf(zoom, zt, clampf(dt * _zoom_rate, 0.0, 1.0))
	if absf(zoom - zt) < 0.002: zoom = zt
	# v21.4: o foco segue o artilheiro na comemoração; sem pedido de zoom, volta ao centro
	if _zoom_follow and _run_team >= 0 and _run_idx != -99:
		zoom_at = zoom_at.lerp(_pos(_run_team, _run_idx), clampf(dt * 4.0, 0.0, 1.0))
	_focus_k = move_toward(_focus_k, 1.0 if _zoom_cut > 0.0 else 0.0, dt * (2.5 if _zoom_cut > 0.0 else 1.6))
	if _focus_k <= 0.0 and _zoom_cut <= 0.0: zoom_at = Vector2(-1, -1)
	# rastro da bola (fita) e giro dos gomos
	if _last_ball.x > -1.0:
		var mv := ball.distance_to(_last_ball)
		spin += mv * 60.0
		# rolagem do sprite: distância na tela dividida pelo raio da bola
		var dpx := P(ball) - P(_last_ball)
		if dpx.length() > 0.3:
			roll += dpx.length() / maxf(8.0 * zoom, 1.0)
			roll_dir = lerp_angle(roll_dir, dpx.angle(), 0.5)
		if mv > 0.004:
			trail.append(ball)
			if trail.size() > 9: trail.pop_front()
		elif trail.size() > 0: trail.pop_front()
	_last_ball = ball
	# quique: a bola desceu de um lançamento/cruzamento e tocou o gramado
	if _prev_h > 5.0 and ball_h <= 0.5:
		_land_t = 1.0
		_land_p = ball
	_prev_h = ball_h
	_land_t = maxf(0.0, _land_t - dt * 2.6)
	if _ghost_on: ghosts.append([me, 1.0])
	for g in ghosts: g[1] = float(g[1]) - dt * 3.2
	ghosts = ghosts.filter(func(g): return float(g[1]) > 0.0)

# ======================================================================
# DESENHO
# ======================================================================

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _grass == null: _grass = Assets.tex("res://assets/fx/pitch_grass.webp")
	if _glow == null: _glow = Assets.tex("res://assets/fx/p/glow.webp")
	draw_rect(r, Color("#0b1410") if not night else Color("#06090a"))
	_draw_stadium(live and not lineup_mode)
	# gramado com textura (faixas de corte, granulação e desgaste nas áreas)
	var gm := Color(0.62, 0.68, 0.74) if night else (Color(0.86, 0.9, 0.95) if weather == "chuva" else (Color(0.92, 0.94, 0.92) if weather == "nublado" else Color.WHITE))
	var full := live and not lineup_mode
	var a0 := P(Vector2(0, 0))
	var a1 := P(Vector2(1, 2.0 if full else 1.0))
	var pad := Vector2(MARGIN, 0) * zoom
	if _grass:
		var src := Rect2(0, 0, _grass.get_width(), _grass.get_height() * (1.0 if full else 0.5))
		draw_texture_rect_region(_grass, Rect2(a0 - pad, a1 - a0 + pad * 2), src, gm)
	if full: _draw_full_pitch()
	else: _draw_half_pitch()
	_draw_side_boards(full)
	# sombras de nuvens passando (tempo nublado) e refletores (noite)
	var tn := _t()
	if weather == "nublado" and _glow:
		for i in 3:
			var cx := fposmod(tn * 0.025 + i * 0.41, 1.6) - 0.3
			var cy := fposmod(i * 0.37 + 0.2, 1.0)
			var rr := size.x * (0.55 + 0.15 * i)
			draw_texture_rect(_glow, Rect2(Vector2(cx * size.x, cy * size.y) - Vector2(rr, rr * 0.6), Vector2(rr * 2, rr * 1.2)), false, Color(0, 0, 0, 0.16))
	if night and _glow:
		for corner in [Vector2(0, 0), Vector2(size.x, 0), Vector2(0, size.y), Vector2(size.x, size.y)]:
			var R := size.x * 0.55
			draw_texture_rect(_glow, Rect2(corner - Vector2(R, R), Vector2(R, R) * 2), false, Color(1, 0.93, 0.75, 0.2))
	if weather == "chuva":
		draw_rect(r, Color(0.3, 0.4, 0.55, 0.14))
		var bk := floorf(tn * 5.0)
		for k in 18:
			var hx := fposmod(sin((k + bk * 31.0) * 12.9898) * 43758.5453, 1.0)
			var hy := fposmod(sin((k + bk * 17.0) * 78.233) * 12345.678, 1.0)
			var ph := fposmod(tn * 5.0 + k * 0.13, 1.0)
			draw_arc(Vector2(hx * size.x, TOP + hy * (size.y - TOP)), 2.0 + 7.0 * ph, 0, TAU, 12, Color(0.85, 0.92, 1.0, 0.35 * (1.0 - ph)), 1.0)
	elif weather == "calor":
		draw_rect(r, Color(1.0, 0.75, 0.3, 0.07))
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(flash_col, flash * 0.35))
	# rastro da bola em fita (afina e some para trás)
	for i in range(1, trail.size()):
		var kf := float(i) / float(trail.size())
		draw_line(P(trail[i - 1]) - Vector2(0, ball_h * kf), P(trail[i]) - Vector2(0, ball_h * kf), Color(1, 1, 1, 0.08 + 0.32 * kf), (2.0 + 7.0 * kf) * zoom)
	# fantasmas do drible
	for g in ghosts:
		var gp := P(g[0])
		draw_circle(gp, 15.0 * zoom, Color(home_body.lightened(0.3), 0.22 * float(g[1])))
	if lineup_mode:
		_qon = true
		_keeper_draw(P(keeper), gk_home, 0.0, false, 13.0)
		for mi in mates.size(): _player(P(mates[mi]), home_body, home_edge, "", false, 0.0, mi)
		_player(P(me), home_body.lightened(0.12), Color.WHITE, str(number), true, 0.0, 99)
		_flush_figs()
		var f := UI.body()
		for lb in labels:
			var t: String = lb[1]
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var pp := P(lb[0]) + Vector2(-w / 2, 36)
			var hero: bool = lb == labels[0]
			# placa de nome arredondada (a sua em dourado)
			var pl := StyleBoxFlat.new()
			pl.bg_color = Color(0.25, 0.18, 0.02, 0.85) if hero else Color(0, 0, 0, 0.6)
			pl.border_color = UI.GOLD if hero else Color(1, 1, 1, 0.18)
			pl.set_border_width_all(2 if hero else 1)
			pl.set_corner_radius_all(9)
			pl.anti_aliasing = true
			draw_style_box(pl, Rect2(pp - Vector2(7, 17), Vector2(w + 14, 24)))
			draw_string(f, pp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.GOLD if hero else Color.WHITE)
		return
	_qon = true
	if live:
		for i in hp.size():
			if not hidden_h.has(i): _player(P(hp[i]), home_body, home_edge, "", false, 11.0, i)
		for i in ap.size():
			if not hidden_a.has(i): _player(P(ap[i]), away_body, away_edge, "", false, 11.0, 20 + i)
		_keeper_draw(P(gk2), gk_home, kd2, false, 11.0)
		_referee(P(ref), false)
		_referee(P(ast1), true, -1.0)
		_referee(P(ast2), true, 1.0)
	for oi in opps.size(): _player(P(opps[oi]), away_body, away_edge, "", false, 0.0, 20 + (int(_abs_a[oi]) if oi < _abs_a.size() and int(_abs_a[oi]) >= 0 else 9 + oi))
	_keeper_draw(P(keeper), gk_away, kd, true, 11.0 if live else 13.0)
	for mi in mates.size(): _player(P(mates[mi]), home_body, home_edge, "", false, 0.0, int(_abs_h[mi]) if mi < _abs_h.size() and int(_abs_h[mi]) >= 0 else 11 + mi)
	if hero_gone and live: pass   # expulso: a vaga fica vazia
	elif hero_off and live: _player(P(me), home_body, home_edge, "", false, 11.0, 99)   # o reserva na vaga
	else: _player(P(me), home_body.lightened(0.12), Color.WHITE, str(number), true, 0.0, 99)
	_flush_figs()
	_draw_ball()
	if _board_t > 0.0 and live: _draw_board()
	if _tag_t > 0.0: _draw_tag()
	if cer_on: _draw_cer()
	if replay_on: _draw_replay()

## v22.0: placa do quarto árbitro na lateral (meio-campo): número que sai em vermelho, que entra em verde.
func _draw_board() -> void:
	var a := clampf(_board_t / 0.3, 0.0, 1.0) * clampf((3.2 - _board_t) / 0.25, 0.0, 1.0)
	var base := P(Vector2(0.0, 1.0))
	base.x = maxf(base.x, 8.0)
	var w := 92.0 * clampf(zoom, 0.9, 1.4)
	var h := w * 0.9
	var rc := Rect2(base + Vector2(4.0, -h - 26.0 * zoom), Vector2(w, h))
	draw_line(rc.position + Vector2(w * 0.5, h), base + Vector2(w * 0.5 + 4.0, 0), Color(0.75, 0.75, 0.75, a), 4.0)
	draw_rect(rc.grow(3.0), Color(0, 0, 0, 0.6 * a))
	draw_rect(rc, Color(0.08, 0.08, 0.09, a))
	var f := UI.display()
	var fs := int(h * 0.36)
	draw_string(f, rc.position + Vector2(0, h * 0.44), _board_out, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(1.0, 0.25, 0.3, a))
	draw_string(f, rc.position + Vector2(0, h * 0.9), _board_in, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0.3, 1.0, 0.45, a))
	draw_line(rc.position + Vector2(6, h * 0.52), rc.position + Vector2(w - 6, h * 0.52), Color(1, 1, 1, 0.15 * a), 1.0)

## v21.7: placa com o nome de quem marcou (e de quem deu o passe) sobre o artilheiro.
func _draw_tag() -> void:
	if _run_team < 0 or _run_idx == -99 or goal_tag == "": return
	var a := clampf(_tag_t / 0.4, 0.0, 1.0) * clampf((2.6 - _tag_t) / 0.25, 0.0, 1.0)
	var p := P(_pos(_run_team, _run_idx)) + Vector2(0, -58.0 * zoom)
	var f := UI.display()
	var fb := UI.body()
	var fs := int(clampf(20.0 * zoom, 16.0, 30.0))
	var fs2 := int(fs * 0.68)
	var t1 := goal_tag.to_upper()
	var t2 := ("Passe: %s" % goal_sub) if goal_sub != "" else ""
	var w := maxf(f.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, fb.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x)
	var h := float(fs) + (float(fs2) + 6.0 if t2 != "" else 0.0) + 12.0
	p.x = clampf(p.x, w / 2.0 + 10.0, size.x - w / 2.0 - 10.0)
	var rc := Rect2(p - Vector2(w / 2.0 + 10.0, h), Vector2(w + 20.0, h))
	if rc.position.y < P(Vector2(0, 0)).y + 4.0 or rc.position.y < 4.0:
		rc.position.y = p.y + 82.0 * zoom   # festa perto da linha de fundo de cima: a placa vai para baixo dele
	rc.position.y = clampf(rc.position.y, 4.0, size.y - rc.size.y - 4.0)
	var col := home_body if _run_team == 0 else away_body
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, 0.82 * a)
	sb.border_color = Color(UI.GOLD if _run_team == 0 else col.lightened(0.2), a)
	sb.border_width_left = 5
	sb.set_corner_radius_all(6)
	sb.anti_aliasing = true
	draw_style_box(sb, rc)
	draw_string(f, Vector2(rc.position.x + 12.0, rc.position.y + 6.0 + fs * 0.85), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
	if t2 != "":
		draw_string(fb, Vector2(rc.position.x + 12.0, rc.end.y - 8.0), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(0.85, 0.88, 0.92, a))

## v21.2: braçadeira "C" sobre os capitães durante a cerimônia.
func _draw_cer() -> void:
	var f := UI.display()
	for tm in 2:
		var id := int(_cer_caps[tm])
		if id == -99: continue
		var c := P(_pos(tm, id)) + Vector2(0, -34.0 * zoom)
		draw_circle(c, 11.0 * zoom, UI.GOLD)
		draw_arc(c, 11.0 * zoom, 0, TAU, 20, Color.BLACK, 2.0)
		var w := f.get_string_size("C", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * zoom)).x
		draw_string(f, c + Vector2(-w / 2.0, 5.0 * zoom), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * zoom), Color.BLACK)

## Estádio em volta do campo: torcida (tingida com as cores do seu time, pula no gol; à noite,
## flashes de celular), placas de LED atrás dos gols e nas laterais, refletores à noite.
func _draw_stadium(full: bool) -> void:
	if _crowd == null: _crowd = Assets.tex("res://assets/fx/crowd_strip.webp")
	if _flare == null: _flare = Assets.tex("res://assets/fx/p/flare.webp")
	var tn := _t()
	var gl := P(Vector2(0, 0)).y
	var x0 := P(Vector2(0, 0)).x - 16.0 * zoom
	var x1 := P(Vector2(1, 0)).x + 16.0 * zoom
	var jump := absf(sin(tn * 13.0)) * -5.0 if led_goal > 0.0 else 0.0
	var tint := home_body.lerp(Color.WHITE, 0.45)
	if night: tint = tint.darkened(0.35)
	var cr := Rect2(Vector2(0, gl - 38.0 - 70.0 + jump), Vector2(size.x, 70.0))
	if cr.end.y > 0.0 and _crowd:
		draw_texture_rect(_crowd, cr, true, tint)
		if night:
			var bk := floorf(tn * 3.0)
			for k in 10:
				var hx := fposmod(sin((k + bk * 13.0) * 12.9898) * 43758.5453, 1.0)
				var hy := fposmod(sin((k + bk * 7.0) * 78.233) * 12345.678, 1.0)
				draw_circle(cr.position + Vector2(hx * cr.size.x, hy * cr.size.y), 1.6, Color(1, 1, 1, 0.8))
		if night and _flare:
			for fx in [18.0, size.x - 18.0]:
				draw_texture_rect(_flare, Rect2(Vector2(fx, cr.position.y + 6.0) - Vector2(40, 40), Vector2(80, 80)), false, Color(1, 0.95, 0.8, 0.55 + 0.1 * sin(tn * 2.0)))
	_led(Rect2(Vector2(x0, gl - 36.0), Vector2(x1 - x0, 12.0)), tn)
	if full:
		var gb := P(Vector2(0, 2)).y
		if gb + 24.0 < size.y: _led(Rect2(Vector2(x0, gb + 24.0), Vector2(x1 - x0, 12.0)), tn + 2.3)

## Placas laterais: faixas verticais com blocos de cor correndo (desenhadas por cima do gramado).
func _draw_side_boards(full: bool) -> void:
	var tn := _t()
	var gl := P(Vector2(0, 0)).y
	var ly0 := maxf(gl, 0.0)
	var ly1 := minf(P(Vector2(0, 2.0 if full else 1.0)).y, size.y)
	if ly1 > ly0:
		for sx in [P(Vector2(0, 0)).x - 15.0 * zoom, P(Vector2(1, 0)).x + 9.0 * zoom]:
			draw_rect(Rect2(Vector2(sx, ly0), Vector2(6.0 * zoom, ly1 - ly0)), Color("#07070c"))
			var seg := 46.0
			var off := fposmod(tn * 40.0, seg * 3.0)
			var y := ly0 - off
			var k := 0
			while y < ly1:
				var c: Color = [UI.GOLD, home_body.lightened(0.2), Color.WHITE][k % 3]
				if led_goal > 0.0: c = UI.GOLD if int(tn * 8.0) % 2 == 0 else Color.WHITE
				var ya := maxf(y + 4.0, ly0)
				var yb := minf(y + seg - 4.0, ly1)
				if yb > ya: draw_rect(Rect2(Vector2(sx + 1.5 * zoom, ya), Vector2(3.0 * zoom, yb - ya)), Color(c, 0.85))
				y += seg
				k += 1


## Placa de LED com texto correndo (pisca GOOOL! no gol).
func _led(rc: Rect2, tn: float) -> void:
	if rc.end.y < 0.0 or rc.position.y > size.y: return
	draw_rect(rc, Color("#07070c"))
	var f := UI.display()
	var fs := int(13 * zoom)
	if led_goal > 0.0:
		var on := int(tn * 8.0) % 2 == 0
		draw_rect(rc, Color(UI.GOLD, 0.9 if on else 0.35))
		var gw := f.get_string_size("GOOOL!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 30.0
		var gx := rc.position.x + 6.0
		while gx < rc.end.x - gw * 0.5:
			draw_string(f, Vector2(gx, rc.end.y - 1.5), "GOOOL!", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#140a02") if on else UI.GOLD)
			gx += gw
		return
	var msg := "HUGO GAME STUDIO    RUMO AO ESTRELATO    "
	var w := f.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := rc.position.x - fposmod(tn * 55.0, w)
	var k := 0
	while x < rc.end.x:
		if x + w > rc.position.x:
			draw_string(f, Vector2(x, rc.end.y - 1.5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, [UI.GOLD, Color.WHITE, Color("#ff5a6c")][k % 3])
		x += w
		k += 1
	draw_rect(rc, Color(1, 1, 1, 0.18), false, 1.0)

## Bandeirinha de escanteio tremulando.
func _corner_flag(at: Vector2, left: bool) -> void:
	var tn := _t()
	var top := at + Vector2(0, -16.0 * zoom)
	draw_line(at, top, Color(1, 1, 1, 0.9), 1.6)
	var wv := sin(tn * 7.0 + at.x * 0.1) * 3.0
	var dir := 1.0 if left else -1.0
	draw_colored_polygon(PackedVector2Array([top, top + Vector2(dir * 11.0 * zoom, 3.0 + wv * 0.5), top + Vector2(0, 7.0 * zoom)]), UI.GOLD)

## Bola: sombra no chão, altura nos lançamentos/chutes, gomos girando e brilho.
func _draw_ball() -> void:
	# v18.1: bola 3D realista (BallArt): sombra que se afasta quando ela sobe e rolagem de verdade
	var gp := P(ball)
	if _land_t > 0.0:
		var lp := P(_land_p)
		var k := 1.0 - _land_t
		_ellipse(lp, (8.0 + 22.0 * k) * zoom, (5.0 + 12.0 * k) * zoom, 0.0, Color(1, 1, 1, 0.22 * _land_t))
		_ellipse(lp, (6.0 + 16.0 * k) * zoom, (3.5 + 9.0 * k) * zoom, 0.0, Color(0.1, 0.35, 0.15, 0.25 * _land_t))
	var hk := clampf(ball_h / 80.0, 0.0, 0.6)
	var br := 8.5 * zoom * (1.0 + hk * 0.55)
	BallArt.shadow(self, gp, 8.5 * zoom, ball_h * zoom)
	var bc := gp - Vector2(0, ball_h * zoom)
	BallArt.draw(self, bc, br, roll, roll_dir)

## Elipse girada (ombros dos jogadores, sombras).
func _ellipse(c: Vector2, rx: float, ry: float, ang: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(ang))
	draw_colored_polygon(pts, col)

## Meio-campo de ataque (modo lance/escalação).
func _draw_half_pitch() -> void:
	var a := P(Vector2(0, 0))
	var b := P(Vector2(1, 1))
	draw_rect(Rect2(a, b - a), LINE, false, 3)
	draw_line(P(Vector2(0, 1.0)), P(Vector2(1, 1.0)), LINE, 3)
	_draw_box(false)
	draw_arc(P(Vector2(0.5, 1.0)), size.x * 0.14, PI, TAU, 32, LINE, 3)
	_draw_goal(false, net)
	_corner_flag(P(Vector2(0, 0)), true)
	_corner_flag(P(Vector2(1, 0)), false)

## Campo inteiro (ao vivo): listras, linhas, as duas áreas, círculo central e os dois gols.
func _draw_full_pitch() -> void:
	var a := P(Vector2(0, 0))
	var b := P(Vector2(1, 2))
	draw_rect(Rect2(a, b - a), LINE, false, 3)
	draw_line(P(Vector2(0, 1.0)), P(Vector2(1, 1.0)), LINE, 3)
	draw_arc(P(Vector2(0.5, 1.0)), size.x * 0.14, 0, TAU, 48, LINE, 3)
	draw_circle(P(Vector2(0.5, 1.0)), 4, LINE)
	_draw_box(false)
	_draw_box(true)
	_draw_goal(false, net)
	_draw_goal(true, net2)
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 2), Vector2(1, 2)]:
		_corner_flag(P(c), c.x < 0.5)

## Grande área, pequena área, meia-lua e marca do pênalti (bottom = seu gol, embaixo).
func _draw_box(bottom: bool) -> void:
	if not bottom:
		draw_rect(Rect2(P(Vector2(0.22, 0)), P(Vector2(0.78, 0.2)) - P(Vector2(0.22, 0))), LINE, false, 3)
		draw_rect(Rect2(P(Vector2(0.38, 0)), P(Vector2(0.62, 0.08)) - P(Vector2(0.38, 0))), LINE, false, 3)
		draw_arc(P(Vector2(0.5, 0.2)), size.x * 0.1, deg_to_rad(20), deg_to_rad(160), 24, LINE, 3)
		draw_circle(P(Vector2(0.5, 0.14)), 3, LINE)
	else:
		draw_rect(Rect2(P(Vector2(0.22, 1.8)), P(Vector2(0.78, 2.0)) - P(Vector2(0.22, 1.8))), LINE, false, 3)
		draw_rect(Rect2(P(Vector2(0.38, 1.92)), P(Vector2(0.62, 2.0)) - P(Vector2(0.38, 1.92))), LINE, false, 3)
		draw_arc(P(Vector2(0.5, 1.8)), size.x * 0.1, deg_to_rad(200), deg_to_rad(340), 24, LINE, 3)
		draw_circle(P(Vector2(0.5, 1.86)), 3, LINE)

## Trave + rede (estufa com "bulge" quando sai gol).
func _draw_goal(bottom: bool, bulge_k: float) -> void:
	var gy := 2.0 if bottom else 0.0
	var dir := 1.0 if bottom else -1.0
	var nl := P(Vector2(0.42, gy))
	var nr := P(Vector2(0.58, gy))
	var depth := 22.0
	var pts := []
	for i in 13:
		var u := float(i) / 12.0
		var bulge := sin(u * PI) * bulge_k * 16.0
		pts.append(Vector2(lerpf(nl.x, nr.x, u), nl.y + dir * (depth + bulge)))
	# volume da rede: fundo levemente preenchido (fica mais claro quando estufa no gol)
	var poly := PackedVector2Array([nl, nr])
	for i in range(12, -1, -1): poly.append(pts[i])
	draw_colored_polygon(poly, Color(1, 1, 1, 0.06 + 0.1 * bulge_k))
	for i in 13:
		var p: Vector2 = pts[i]
		draw_line(Vector2(p.x, nl.y), p, Color(1, 1, 1, 0.35), 1.5)
	for k in 4:
		var f := float(k) / 3.0
		var line := PackedVector2Array()
		for p in pts: line.append(Vector2(p.x, lerpf(nl.y, p.y, f)))
		draw_polyline(line, Color(1, 1, 1, 0.35), 1.5)
	var g0 := nl + Vector2(0, -8 if not bottom else 0)
	var g1 := nr + Vector2(0, 0 if not bottom else 8)
	# traves com sombra no gramado e brilho (dá volume)
	draw_rect(Rect2(g0 + Vector2(3, 4), g1 - g0), Color(0, 0, 0, 0.35), false, 4)
	draw_rect(Rect2(g0, g1 - g0), Color(1, 1, 1, 0.95), false, 4)
	draw_line(g0 + Vector2(1, 1), Vector2(g1.x - 1, g0.y + 1), Color(1, 1, 1, 0.5), 1.0)

## v21.0: comemoração variada no campo: braços para cima, aviãozinho e soco no ar.
const CEL_ARMS := [1, 5, 6, 1, 6]
const SKINS := [Color("#f1c7a5"), Color("#d9a47a"), Color("#b97a50"), Color("#8a5636"), Color("#5e3a24")]
const HAIRS := [Color("#1d140e"), Color("#3b2414"), Color("#6b4220"), Color("#d8b25a"), Color("#111111"), Color("#8c2f1c")]

## v19.3: jogadores em pé (mini figuras em 3/4) desenhados por profundidade: quem está mais
## embaixo na tela fica na frente. Enquanto _qon está ligado, _player/_keeper_draw/_referee só
## enfileiram; _flush_figs() desenha tudo em ordem de y.
var _q: Array = []
var _qon := false

func _flush_figs() -> void:
	_qon = false
	_q.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for e in _q: (e[1] as Callable).call()
	_q.clear()

## Jogador em pé (v19.3, substitui a vista de cima "besouro"): pés no ponto p, sombra no gramado,
## pernas na passada (balançam de lado quando corre na horizontal, sobem e descem quando corre
## para frente), calção, camisa com o padrão do clube e luz lateral, braços em oposição às pernas,
## cabeça virada para a bola (rosto quando ela está embaixo, nuca quando está em cima) e cabelo
## próprio de cada um. O herói tem anel dourado no chão, seta acima da cabeça e número nas costas.
func _player(p: Vector2, body: Color, edge: Color, label: String, hero: bool = false, rad_override: float = 0.0, id: int = -1) -> void:
	if _qon:
		_q.append([p.y + (0.5 if hero else 0.0), func(): _player_now(p, body, edge, label, hero, rad_override, id)])
		return
	_player_now(p, body, edge, label, hero, rad_override, id)

func _player_now(p: Vector2, body: Color, edge: Color, label: String, hero: bool, rad_override: float, id: int) -> void:
	if p.y < -20 or p.y > size.y + 70: return
	var u := (16.0 if hero else (rad_override if rad_override > 0.0 else 13.0)) * zoom * 1.1
	var t := _t()
	var jump := 0.0
	var mine := (id >= 0 and id < 20) or id == 99
	if celebrate > 0.0 and ((mine and _cel_team == 0) or (id >= 20 and id < 40 and _cel_team == 1)):
		jump = absf(sin(t * 9.0 + float(id) * 1.3)) * minf(1.0, celebrate)
	var bp := P(ball) - Vector2(0, ball_h * zoom)
	var to := bp - p
	var fx := clampf(to.x / maxf(30.0 * zoom, absf(to.y) + 1.0), -1.0, 1.0)
	var back := to.y < -6.0 * zoom
	var ph := t * 10.0 + p.x * 0.05 + p.y * 0.031 + float(maxi(id, 0)) * 0.7
	var run := 1.0 if live else 0.55
	# v19.7: passada pela velocidade de verdade (no campo, descontando a câmera): parado quase não
	# mexe as pernas, quem dispara corre com passada larga e rápida. A fase anda com a distância.
	if live and id >= 0:
		var o := P(Vector2.ZERO)
		var st: Array = _mv.get(id, [])
		if st.is_empty(): st = [p, t, 0.0, float(id) * 1.3, o]
		var dtp: float = t - float(st[1])
		if dtp > 0.0:
			if dtp < 0.3:
				var v: float = ((p - (st[0] as Vector2)) - (o - (st[4] as Vector2))).length() / dtp / maxf(u, 1.0)
				st[2] = lerpf(float(st[2]), minf(v, 12.0), clampf(dtp * 7.0, 0.0, 1.0))
			st[3] = float(st[3]) + dtp * 10.0 * clampf(float(st[2]) / 3.5, 0.22, 1.45)
		st[0] = p
		st[1] = t
		st[4] = o
		_mv[id] = st
		ph = float(st[3])
		run = clampf(float(st[2]) / 2.6, 0.14, 1.15)
	if jump > 0.0: run = 0.25
	var pose: int = int(CEL_ARMS[hid0(id, body, edge) % CEL_ARMS.size()]) if jump > 0.0 else 0
	if jump <= 0.0 and _sad_t > 0.0 and _sad_of(id):
		pose = 8   # mãos na cintura
		run = minf(run, 0.3)
	if _lament_t > 0.0 and id == _lament_id: pose = 7   # mãos na cabeça
	if id == 77 and _card_t > 0.0:
		pose = 6   # v22.0: o árbitro levanta o cartão
		run = 0.14
	var kicking := id == _kick_id and t < _kick_until
	var kp := clampf((t - _kick_from) / maxf(_kick_until - _kick_from, 0.01), 0.0, 1.0) if kicking else -1.0
	var hid := absi(id) if id >= 0 else int(absf(body.h * 97.0 + edge.v * 31.0))
	var skin: Color = SKINS[(hid * 7 + 3) % SKINS.size()]
	var hair: Color = HAIRS[(hid * 5 + 1) % HAIRS.size()]
	if hero:
		skin = Color("#c99066")
		hair = Color("#2b1b12")
	elif id == 77 or id == 78:
		hair = Color("#8a8a8a")
	var sock := edge if edge.v < 0.85 else body.darkened(0.3)
	var shorts := Color("#141414") if body.v > 0.5 else Color("#f2f2f2")
	if id == 77 or id == 78: shorts = Color("#111111")
	var lift := jump * 0.85
	_fig_shadow(p, u, lift)
	if hero:
		var pul := 0.5 + 0.5 * sin(t * 4.0)
		_ellipse(p, u * 1.15, u * 0.46, 0.0, Color(1, 0.85, 0.3, 0.16 + 0.1 * pul))
		_ring(p, u * 1.15, u * 0.46, Color(1, 0.85, 0.3, 0.95), 2.0)
	draw_set_transform(p - Vector2(0, lift * u), 0.0, Vector2(u, u))
	_fig(body, edge, shorts, sock, skin, hair, hid, fx, back, ph, run, _kit_pattern(body, edge), pose, false, kicking, kp)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if hero:
		var f := UI.display()
		if back:
			var ns := int(maxf(10.0, u * 0.62))
			var nw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
			draw_string(f, p + Vector2(-nw / 2.0, -u * (1.42 + lift)), label, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, edge if edge.v < 0.9 else Color.WHITE)
		var bob := sin(t * 5.0) * 3.0 * zoom
		var mk := p + Vector2(0, -u * (3.35 + lift) + bob)
		draw_colored_polygon(PackedVector2Array([mk + Vector2(-0.3 * u, -0.34 * u), mk + Vector2(0.3 * u, -0.34 * u), mk]), Color(0, 0, 0, 0.45))
		draw_colored_polygon(PackedVector2Array([mk + Vector2(-0.24 * u, -0.38 * u), mk + Vector2(0.24 * u, -0.38 * u), mk + Vector2(0, -0.06 * u)]), UI.GOLD)
	if label != "":
		var f := UI.display()
		var fs := int(22 * zoom)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		var pc := p + Vector2(0, u * 0.5 + 14.0 * zoom)
		draw_rect(Rect2(pc - Vector2(w / 2 + 6, 12 * zoom), Vector2(w + 12, 22 * zoom)), Color(0, 0, 0, 0.6))
		draw_string(f, pc + Vector2(-w / 2, 7 * zoom), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.GOLD if hero else Color.WHITE)

## Sombra no gramado (noite: quatro fracas, uma por refletor). Encolhe quando ele está no ar.
func hid0(id: int, body: Color, edge: Color) -> int:
	return absi(id) if id >= 0 else int(absf(body.h * 97.0 + edge.v * 31.0))

func _fig_shadow(p: Vector2, u: float, lift: float) -> void:
	var k := 1.0 - 0.3 * clampf(lift, 0.0, 1.0)
	if night:
		for d in [Vector2(-5, -3), Vector2(5, -3), Vector2(-5, 4), Vector2(5, 4)]:
			_ellipse(p + d * zoom, u * 0.7 * k, u * 0.26 * k, 0.0, Color(0, 0, 0, 0.13))
	else:
		_ellipse(p + Vector2(u * 0.35, u * 0.1), u * 0.95 * k, u * 0.3 * k, -0.12, Color(0, 0, 0, 0.16))
		_ellipse(p + Vector2(u * 0.12, 0), u * 0.6 * k, u * 0.22 * k, 0.0, Color(0, 0, 0, 0.3))

func _ring(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w)

## Corpo do jogador: desenhado por FigArt (v19.4, compartilhado com pênaltis e cena do gol).
func _fig(body: Color, edge: Color, shorts: Color, sock: Color, skin: Color, hair: Color, hid: int, fx: float, back: bool, ph: float, run: float, pat: int, arms: int, gloves: bool = false, kick: bool = false, kp: float = -1.0) -> void:
	FigArt.fig(self, body, edge, shorts, sock, skin, hair, hid, fx, back, ph, run, pat, arms, gloves, kick, kp)

## Árbitro e bandeirinhas (v17.8; em pé na v19.3): uniforme preto com detalhe amarelo, cabelo
## grisalho; o bandeirinha segura a bandeira (vermelha e amarela) do lado de fora da linha.
func _referee(p: Vector2, assistant: bool, side: float = 1.0) -> void:
	if _qon:
		_q.append([p.y, func(): _referee_now(p, assistant, side)])
		return
	_referee_now(p, assistant, side)

func _referee_now(p: Vector2, assistant: bool, side: float) -> void:
	if p.y < -20 or p.y > size.y + 70: return
	var r := 9.5 if assistant else 10.5
	_player_now(p, Color("#161616"), Color("#f5c542"), "", false, r, 77 if not assistant else 78)
	if not assistant and _card_t > 0.0:
		# v22.0: o cartão na mão levantada (mão esquerda da pose 6), com um brilho quando aparece
		var uc := r * zoom * 1.1
		var hand_c := p + Vector2(-0.5, -3.05) * uc
		var cw := uc * 0.5
		var ch := uc * 0.72
		var rc := Rect2(hand_c + Vector2(-cw * 0.5, -ch * 0.95), Vector2(cw, ch))
		var pop := clampf((1.7 - _card_t) / 0.18, 0.0, 1.0)
		if pop < 1.0: draw_circle(rc.get_center(), uc * (0.6 + 1.4 * pop), Color(1, 1, 1, 0.35 * (1.0 - pop)))
		draw_rect(rc.grow(1.5), Color(0, 0, 0, 0.55))
		draw_rect(rc, Color("#e0283c") if _card_red else Color("#ffd21f"))
		draw_rect(Rect2(rc.position, Vector2(cw, ch * 0.22)), Color(1, 1, 1, 0.22))
	if assistant:
		var u := r * zoom
		var hand := p + Vector2(side * u * 0.62, -u * 1.45)
		var tip := hand + Vector2(side * u * 0.25, -u * 1.6)
		draw_line(hand, tip, Color("#d8d8d8"), 2.0 * zoom)
		var fl := PackedVector2Array([tip, tip + Vector2(side * u * 0.95, u * 0.12), tip + Vector2(side * u * 0.9, u * 0.62), tip + Vector2(0, u * 0.62)])
		draw_colored_polygon(fl, Color("#ffd400"))
		draw_colored_polygon(PackedVector2Array([fl[0], fl[1], (fl[1] + fl[2]) / 2.0, (fl[0] + fl[3]) / 2.0]), Color("#e0283c"))

## Goleiro em pé (v19.3): base de espera com as pernas abertas e luvas à frente, passinhos de lado;
## no salto o corpo inteiro tomba para o lado da bola, sobe do chão com os braços esticados acima
## da cabeça e deixa rastro. dive: -1..+1. top: goleiro do gol de cima (de frente para a câmera).
func _keeper_draw(p: Vector2, body: Color, dive: float, top: bool, r0: float) -> void:
	if _qon:
		_q.append([p.y, func(): _keeper_now(p, body, dive, top, r0)])
		return
	_keeper_now(p, body, dive, top, r0)

func _keeper_now(p: Vector2, body: Color, dive: float, top: bool, r0: float) -> void:
	if p.y < -40 or p.y > size.y + 70: return
	var u := r0 * zoom * 1.05
	var t := _t()
	var ad := clampf(absf(dive), 0.0, 1.0)
	var sg := signf(dive) if ad > 0.01 else 0.0
	var low := clampf(kl if top else kl2, 0.0, 1.0)
	p += Vector2(sin(t * 6.5 + p.x * 0.05) * 2.0 * zoom * (1.0 - ad), 0.0)
	var c := p + Vector2(sg * u * DIVE_TRAVEL * ad, 0)   # v21.9: o corpo voa de lado, não só gira
	if ad > 0.3:
		for i in 3:
			var k := float(i + 1)
			_ellipse(c + Vector2(sg * u * (0.9 - 0.5 * k) * ad, -u * 0.7 * ad), u * (1.2 + 0.4 * ad), u * 0.45, 0.0, Color(body, 0.10 * (4.0 - k) * ad))
	_ellipse(c + Vector2(sg * u * 1.2 * ad + u * 0.2, u * 0.05), u * (0.8 + 1.3 * ad), u * 0.3, 0.0, Color(0, 0, 0, 0.28 - 0.08 * ad))
	draw_set_transform(c - Vector2(0, u * 0.75 * ad * (1.0 - 0.8 * low)), sg * ad * PI * (0.47 + 0.05 * low), Vector2(u, u))
	_fig(body, body.lightened(0.3), Color("#1a1a1a"), body.darkened(0.3), Color("#c99066"), Color("#2b1b12"), 5, 0.0, not top, t * 6.5, 0.25 * (1.0 - ad), 3, _keeper_arms(top, ad), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const DIVE_TRAVEL := 1.4     # quanto o corpo do goleiro se desloca no salto (em unidades do boneco)
const DIVE_REACH := 2.3      # alcance das luvas além do corpo, com os braços esticados

## v21.9: pose dos braços do goleiro: voando, encaixando a bola, vibrando, ou de mãos na cintura.
func _keeper_arms(top: bool, ad: float) -> int:
	var k := 1 if top else 2
	if ad >= 0.15: return 3
	if _gk_hold == k and _gk_hold_t > 0.0: return 9
	if _gk_joy_t > 0.0 and _gk_joy == k: return 1
	if _gk_sad_t > 0.0 and _gk_sad == k: return 8
	return 2

## v21.9: onde estão as luvas do goleiro agora (unidades do campo). A bola do quase-gol vai buscar
## esse ponto a cada quadro, então sempre encontra a mão, em qualquer tamanho de tela.
func glove_point(top: bool) -> Vector2:
	var gk: Vector2 = keeper if top else gk2
	var dv: float = kd if top else kd2
	var ad := clampf(absf(dv), 0.0, 1.0)
	if ad < 0.01: return gk + Vector2(0.0, 0.012 if top else -0.012)
	var w := P(Vector2(1.0, 0.0)).x - P(Vector2(0.0, 0.0)).x
	if w <= 1.0: return gk
	var u := 11.0 * zoom * 1.05
	return gk + Vector2(signf(dv) * u * (DIVE_TRAVEL + DIVE_REACH) * ad / w, 0.0)

# ======================================================================
# v22.0: CARTÕES, SUBSTITUIÇÕES E REPLAY DO LANCE NARRADO
# ======================================================================

## Cartão no campo: o jogo para, o árbitro corre até o jogador e levanta o cartão; quem levou leva
## as mãos à cabeça. No vermelho o jogador sai pela lateral (o adversário fica com um a menos; o herói
## deixa a vaga vazia). team 0: idx -1 = herói; team 1: idx fora da faixa = o mais perto da bola.
## Só mostra: quem decide o cartão é o MatchEngine.
func card_anim(team: int, red: bool, idx: int = -99) -> void:
	if not live: return
	if team == 1 and (idx < 0 or idx >= ap.size() or hidden_a.has(idx)): idx = _nearest(1, ball)
	if team == 0 and (idx < -1 or idx >= hp.size()): idx = -1
	if team == 0 and idx == -1 and (hero_off or hero_gone): return
	var at := _pos(team, idx)
	cards_shown += 1
	_card_red = red
	_card_who = (99 if idx == -1 else idx) if team == 0 else 20 + idx
	_card_run = _clampw(at + Vector2(0.07 if at.x < 0.5 else -0.07, 0.035))
	_card_t = 0.0
	var resume_after := free_play
	free_play = false
	_pass_on = false
	AudioManager.sfx("whistle")
	var t0 := Time.get_ticks_msec()
	while is_inside_tree() and ref.distance_to(_card_run) > 0.03 and Time.get_ticks_msec() - t0 < 1500:
		await get_tree().process_frame
	if not is_inside_tree(): return
	_card_t = 1.7
	_lament_id = _card_who
	_lament_t = 1.9
	reactions += 1
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree(): return
	_card_run = Vector2(-1, -1)
	if red: _send_off(team, idx)
	if resume_after and not (_anim_tw and _anim_tw.is_valid()) and not in_scene: free_play = true

func _send_off(team: int, idx: int) -> void:
	var side_x := -0.06 if _pos(team, idx).x < 0.5 else 1.06
	if team == 1:
		_leaving[idx] = Vector2(side_x, (ap[idx] as Vector2).y)
		if poss == 1 and holder == idx:
			holder = _nearest(1, ball)
	elif idx == -1:
		_hero_red = true
		_walk_in = false
		_hero_walk = Vector2(side_x, me.y)
		_hero_handoff()
	else:
		hidden_h[idx] = true

## Substituição: o quarto árbitro levanta a placa (sai em vermelho, entra em verde) e quem sai anda
## até a lateral; quem entra ocupa a mesma vaga. hero_in: o herói entra (estava no banco) ou sai.
func sub_anim(hero_in: bool, out_num: String, in_num: String) -> void:
	if not live or hero_gone: return
	subs_shown += 1
	_board_t = 3.2
	_board_out = out_num
	_board_in = in_num
	_walk_in = hero_in
	_hero_walk = Vector2(-0.05, clampf(me.y, 0.35, 1.65))
	_hero_handoff()

## O herói (ou o reserva na vaga dele) pode receber a bola? Não enquanto anda para a lateral nem expulso.
func _hero_free() -> bool:
	return not hero_gone and _hero_walk.x < -0.5

## Quem sai de campo larga a bola: ela fica com o companheiro mais perto (também um passe a caminho).
func _hero_handoff() -> void:
	if poss == 0 and holder == -1: holder = _nearest(0, ball)
	if _pass_on and _pass_team == 0 and _pass_owner == -1: _pass_owner = _nearest(0, ball)

## Começa no banco: um reserva joga na vaga do herói até ele entrar.
func bench_hero() -> void:
	hero_off = true
	_hero_walk = Vector2(-1, -1)

## O herói tem que estar em campo para um lance de decisão: entra na hora, se ainda estiver fora.
func hero_on_now() -> void:
	if hero_gone: return
	hero_off = false
	_hero_walk = Vector2(-1, -1)

## Algum lance/cena ainda está rodando no campo?
func anim_busy() -> bool:
	return (_anim_tw != null and _anim_tw.is_valid() and _anim_tw.is_running()) or celebrate > 0.0 or not free_play or _gk_hold_t > 0.0 or _card_t > 0.0 or _card_run.x > -0.5

func _snap() -> Dictionary:
	return {"hp": hp.duplicate(), "ap": ap.duplicate(), "me": me, "ball": ball, "keeper": keeper, "gk2": gk2,
		"ref": ref, "cam": cam_y, "poss": poss, "holder": holder}

func _restore(sn: Dictionary) -> void:
	if sn.is_empty(): return
	var h0: Array = sn.hp
	var a0: Array = sn.ap
	if h0.size() == hp.size(): hp = h0.duplicate()
	if a0.size() == ap.size(): ap = a0.duplicate()
	if not hero_gone: me = sn.me
	ball = sn.ball
	keeper = sn.keeper
	gk2 = sn.gk2
	ref = sn.ref
	cam_y = float(sn.cam)
	poss = int(sn.poss)
	holder = int(sn.holder)
	if poss == 0 and holder == -1 and hero_gone: holder = _nearest(0, ball)
	ball_h = 0.0
	trail.clear()

## Replay do último gol (ou grande defesa) narrado: as mesmas posições e o mesmo sorteio, em câmera
## lenta, com o selo REPLAY. Toque no campo pula. O relógio da partida não anda (a tela da partida
## espera o replay acabar) e nada muda no placar. Devolve false se não havia o que repetir.
func live_replay() -> bool:
	if not live or _last_play.is_empty() or in_scene or _replaying: return false
	var now := _snap()
	_replaying = true
	replay_on = true
	_replay_mark = false
	_replay_skip = false
	replays_shown += 1
	if _anim_tw and _anim_tw.is_valid(): _anim_tw.kill()
	_anim_token += 1
	_reset_reactions()
	_restore(_last_play.snap)
	_rng.state = int(_last_play.rng)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Engine.time_scale = REPLAY_SPEED
	_flash(Color.WHITE)
	set_process(true)
	if String(_last_play.t) == "gol":
		goal_anim(int(_last_play.side), String(_last_play.kind), String(_last_play.get("who", "")), String(_last_play.get("ast", "")))
	else:
		chance_anim(int(_last_play.side), String(_last_play.kind))
	var t0 := Time.get_ticks_msec()
	while is_inside_tree() and not _replay_mark and not _replay_skip and Time.get_ticks_msec() - t0 < 9000:
		await get_tree().process_frame
	if is_inside_tree() and _replay_mark and not _replay_skip:
		var t1 := Time.get_ticks_msec()
		while is_inside_tree() and not _replay_skip and Time.get_ticks_msec() - t1 < 700:
			await get_tree().process_frame
	_end_replay(now)
	return true

func skip_replay() -> void:
	if _replaying: _replay_skip = true

func _end_replay(now: Dictionary) -> void:
	Engine.time_scale = 1.0
	if _anim_tw and _anim_tw.is_valid(): _anim_tw.kill()
	_anim_token += 1
	_replaying = false
	replay_on = false
	_replay_mark = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not is_inside_tree(): return
	_reset_reactions()
	_restore(now)
	_cam_target = -1.0
	free_play = true
	queue_redraw()

func _reset_reactions() -> void:
	_end_run()
	goal_cam("")
	celebrate = 0.0
	_tag_t = 0.0
	_sad_t = 0.0
	_lament_t = 0.0
	_gk_joy_t = 0.0
	_gk_sad_t = 0.0
	_gk_hold = 0
	_gk_hold_t = 0.0
	kd = 0.0
	kd2 = 0.0
	kl = 0.0
	kl2 = 0.0
	led_goal = 0.0
	ball_h = 0.0

func _gui_input(e: InputEvent) -> void:
	if not _replaying: return
	if (e is InputEventMouseButton and (e as InputEventMouseButton).pressed) or (e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed):
		_replay_skip = true
		accept_event()

func _exit_tree() -> void:
	if _replaying: Engine.time_scale = 1.0   # nunca deixa o jogo em câmera lenta

## Replay do gol em câmera lenta (v17.6): o lance roda de novo a 40% da velocidade, com selo
## REPLAY, faixas de cinema e um leve tom de TV. Devolve quando termina (use com await).
func replay(kind: String, ok: bool, scored: bool, conceded: bool = false) -> void:
	replay_on = true
	_slow = 0.4
	_flash(Color.WHITE)
	queue_redraw()
	await play(kind, ok, scored, conceded)
	_slow = 1.0
	replay_on = false
	queue_redraw()

func _draw_replay() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.05, 0.06, 0.12, 0.14))
	var bh := size.y * 0.07
	draw_rect(Rect2(0, 0, size.x, bh), Color(0, 0, 0, 0.85))
	draw_rect(Rect2(0, size.y - bh, size.x, bh), Color(0, 0, 0, 0.85))
	var f := UI.display()
	var tag := Rect2(14, bh * 0.5 - 15, 132, 30)
	var st := StyleBoxFlat.new()
	st.bg_color = UI.RED
	st.set_corner_radius_all(6)
	draw_style_box(st, tag)
	if fmod(_t(), 1.0) < 0.6: draw_circle(tag.position + Vector2(17, 15), 6.0, Color.WHITE)
	draw_string(f, tag.position + Vector2(30, 24), "REPLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	draw_string(f, Vector2(0, size.y - bh * 0.5 + 9), "CÂMERA LENTA", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 22, Color(1, 1, 1, 0.75))
	if _replaying: draw_string(f, Vector2(16, size.y - bh * 0.5 + 9), "TOQUE PARA PULAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.55 + 0.25 * sin(_t() * 4.0)))

## Padrão da camisa (0 lisa · 1 listras · 2 faixa diagonal · 3 faixa no peito), fixo por uniforme.
func _kit_pattern(body: Color, edge: Color) -> int:
	return int(absf(body.r * 13.0 + body.g * 7.0 + body.b * 5.0 + edge.r * 3.0 + edge.b * 11.0) * 10.0) % 4

## Salto do goleiro: vai até `side` (-1..1), fica no chão um instante e levanta.
func _dive(top: bool, side: float, t_in: float = 0.22, hold: float = 0.7, low: float = 0.0) -> void:
	var prop := "kd" if top else "kd2"
	set("kl" if top else "kl2", low)   # v21.9: defesa rasteira (corpo rente à grama)
	var tw := create_tween()
	tw.set_speed_scale(_slow)
	tw.tween_property(self, prop, clampf(side, -1.0, 1.0), t_in).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, prop, 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): set("kl" if top else "kl2", 0.0))   # levantou

# ======================================================================
# ANIMAÇÃO DOS LANCES
# ======================================================================
func _tw_vec(tw: Tween, prop: String, from: Vector2, to: Vector2, t: float, trans := Tween.TRANS_QUAD, ease := Tween.EASE_OUT) -> void:
	tw.tween_method(func(v: Vector2):
		set(prop, v)
		if prop == "ball":
			trail.append(v)
			if trail.size() > 8: trail.pop_front()
		queue_redraw(), from, to, t).set_trans(trans).set_ease(ease)

func _flash(col: Color) -> void:
	flash_col = col
	var tw := create_tween()
	tw.tween_method(func(v: float):
		flash = v
		queue_redraw(), 1.0, 0.0, 0.6)

## Anima o lance. Devolve quando termina (use com await).
## Arco da bola (sobe e desce) em paralelo ao movimento: lançamento, chute, cruzamento.
func _arc(tw: Tween, peak: float, dur: float) -> void:
	tw.parallel().tween_method(func(k: float):
		ball_h = sin(k * PI) * peak
		queue_redraw(), 0.0, 1.0, dur)

## Poeira no carrinho/desarme.
func _dust(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = Assets.tex("res://assets/fx/p/glow.webp")
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 14
	p.lifetime = 0.7
	p.position = at
	p.spread = 180
	p.gravity = Vector2(0, -20)
	p.initial_velocity_min = 30
	p.initial_velocity_max = 90
	p.damping_min = 60
	p.damping_max = 120
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	p.color = Color(0.62, 0.5, 0.33, 0.55)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

## v19.7: tufo de grama no toque na bola (passe, domínio): pequeno e rápido.
func _puff(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = Assets.tex("res://assets/fx/p/glow.webp")
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 6
	p.lifetime = 0.4
	p.position = at
	p.direction = Vector2(0, -1)
	p.spread = 70
	p.gravity = Vector2(0, 160)
	p.initial_velocity_min = 25
	p.initial_velocity_max = 60
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.11
	p.color = Color(0.55, 0.78, 0.4, 0.7) if weather != "chuva" else Color(0.75, 0.85, 1.0, 0.7)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

## Gol: a rede explode em brilho, a câmera treme e os fotógrafos disparam atrás do gol.
func _goal_burst(top: bool, col: Color = UI.GOLD) -> void:
	if top:
		led_goal = 2.4
		if live: celebrate = 1.8
	var gp := P(Vector2(0.5, 0.0 if top else 2.0))
	gp.y = clampf(gp.y, 10.0, size.y - 10.0)
	shake = 9.0
	set_process(true)
	Motion.ring(self, gp, col, 170, 0.5)
	Motion.burst(self, gp, col, 16)
	for k in 4:
		var fx := randf_range(0.1, 0.9) * size.x
		var wr: WeakRef = weakref(self)
		get_tree().create_timer(0.08 + k * 0.12).timeout.connect(func():
			var me_node: Control = wr.get_ref()
			if me_node and me_node.is_inside_tree(): Motion.flare(me_node, Vector2(fx, 6.0 if top else me_node.size.y - 6.0), Color.WHITE, 90, 0.3))

func play(kind: String, ok: bool, scored: bool, conceded: bool = false) -> void:
	set_process(true)   # rastro, fantasmas e tremor também nos lances fora do jogo corrido
	if live and in_scene and scene_kind != kind:
		# a opção escolhida é outro tipo de lance: os jogadores correm para as novas posições
		setup(kind, false, 0.3)
		await get_tree().create_timer(0.32).timeout
		if not is_inside_tree(): return
		if _scene_tw and _scene_tw.is_valid(): _scene_tw.kill()
	setup(kind, true)
	await get_tree().process_frame
	var d := Vector2(0, oy)
	var tw := create_tween()
	tw.set_speed_scale(_slow)
	if kind in ["shot", "pen", "pass", "dribble"]:
		AudioManager.sfx("kick")   # som do chute na bola (v18.1)
	if kind == "shot" or kind == "pen":
		# v21.1: o herói faz o chute em três tempos; o contato cai quando a bola sai do pé
		_kick_id = 99
		_kick_from = _t()
		_kick_until = _kick_from + 0.45 / maxf(_slow, 0.1)
	match kind:
		"shot":
			var target := Vector2(0.44 + randf() * 0.12, -0.01) if ok else Vector2(0.3 if randf() < 0.5 else 0.7, -0.02)
			if not ok and randf() < 0.5: target = keeper + Vector2(0, 0.02)
			_tw_vec(tw, "me", me, me + Vector2(0.01, -0.03), 0.18)
			tw.tween_callback(func(): shake = 5.0)
			_tw_vec(tw, "ball", me + Vector2(0.01, -0.02), target, 0.45, Tween.TRANS_SINE, Tween.EASE_IN)
			_arc(tw, 16.0 if ok else 10.0, 0.45)
			# o goleiro salta: no gol, chega atrasado (ou vai no canto errado); na defesa, espalma
			var kside := signf(target.x - keeper.x) if absf(target.x - keeper.x) > 0.01 else (1.0 if randf() < 0.5 else -1.0)
			if ok and randf() < 0.35: kside = -kside
			tw.parallel().tween_callback(func(): _dive(true, kside * (0.75 if ok else 1.0), 0.3 if ok else 0.24)).set_delay(0.18)
			if not ok and target.distance_to(keeper) < 0.1:
				tw.parallel().tween_method(func(v: Vector2):
					keeper = v
					queue_redraw(), keeper, target, 0.4)
				tw.tween_callback(func():
					Motion.ring(self, P(keeper), UI.GOLD, 110, 0.4)
					AudioManager.sfx("save"))
				# v21.9: metade das vezes o goleiro espalma e a bola sai pela linha de fundo
				if randf() < 0.5:
					_tw_vec(tw, "ball", target, Vector2(0.5 + kside * 0.16, -0.035), 0.36, Tween.TRANS_QUAD, Tween.EASE_OUT)
					_arc(tw, 14.0, 0.36)
		"pen":
			# corrida, chute e o goleiro escolhendo um canto (o certo se defender)
			var side := -1.0 if randf() < 0.5 else 1.0
			var target := Vector2(0.5 + side * 0.06, -0.01)
			if not ok and randf() < 0.4: target = Vector2(0.5 + side * 0.1, -0.03)   # para fora
			var dive := keeper + Vector2((side if not ok else -side) * 0.07, 0.0)
			_tw_vec(tw, "me", me, ball + Vector2(-0.015, 0.03), 0.35, Tween.TRANS_SINE, Tween.EASE_IN)
			_tw_vec(tw, "ball", ball, target if (ok or target.y < -0.02) else dive + Vector2(0, 0.015), 0.32, Tween.TRANS_SINE, Tween.EASE_IN)
			tw.parallel().tween_method(func(v: Vector2):
				keeper = v
				queue_redraw(), keeper, dive, 0.3)
			tw.parallel().tween_callback(func(): _dive(true, (side if not ok else -side), 0.26, 0.9))
		"pass":
			var mate: Vector2 = mates[0]
			var dest := mate if ok else (opps[0] as Vector2)
			_tw_vec(tw, "ball", ball, dest, 0.45, Tween.TRANS_SINE)
			_arc(tw, 18.0 if ball.distance_to(dest) > 0.3 else 6.0, 0.45)
			if ok and scored:
				tw.tween_interval(0.08)
				_tw_vec(tw, "ball", dest, Vector2(0.47 + randf() * 0.06, -0.01), 0.38, Tween.TRANS_SINE, Tween.EASE_IN)
				_arc(tw, 12.0, 0.38)
		"dribble":
			var o0: Vector2 = opps[0]
			_ghost_on = ok
			_tw_vec(tw, "me", me, o0 + Vector2(-0.14, 0.02), 0.25)
			tw.parallel().tween_method(func(v: Vector2):
				ball = v + Vector2(0.02, -0.02)
				queue_redraw(), me, o0 + Vector2(-0.14, 0.02), 0.25)
			if ok:
				_tw_vec(tw, "me", o0 + Vector2(-0.14, 0.02), o0 + Vector2(0.08, -0.12), 0.3)
				tw.parallel().tween_method(func(v: Vector2):
					ball = v + Vector2(0.02, -0.02)
					queue_redraw(), o0 + Vector2(-0.14, 0.02), o0 + Vector2(0.08, -0.12), 0.3)
				if scored:
					_tw_vec(tw, "ball", o0 + Vector2(0.1, -0.14), Vector2(0.53, -0.01), 0.35, Tween.TRANS_SINE, Tween.EASE_IN)
			else:
				_tw_vec(tw, "ball", ball, o0 + Vector2(0.0, 0.03), 0.2)
		"def":
			var att: Vector2 = opps[0]
			if ok:
				_tw_vec(tw, "me", me, att + Vector2(0.0, 0.05), 0.35)
				tw.tween_callback(func(): _dust(P(me)))
				_tw_vec(tw, "ball", ball, mates[0], 0.35, Tween.TRANS_SINE)
			else:
				tw.tween_method(func(v: Vector2):
					opps[0] = v
					ball = v + Vector2(0.02, 0.03)
					queue_redraw(), att, Vector2(0.55, 0.9) + d, 0.5)
				_tw_vec(tw, "me", me, Vector2(0.4, 0.82) + d, 0.3)
				if conceded and live:
					# o atacante finaliza no SEU gol (campo inteiro: rede de baixo)
					_tw_vec(tw, "ball", Vector2(0.57, 0.93) + d, Vector2(0.44 + randf() * 0.12, 2.01), 0.3, Tween.TRANS_SINE, Tween.EASE_IN)
					var s2 := 1.0 if randf() < 0.5 else -1.0
					tw.parallel().tween_method(func(v: Vector2):
						gk2 = v
						queue_redraw(), gk2, gk2 + Vector2(0.12 * s2, 0.0), 0.3)
					tw.parallel().tween_callback(func(): _dive(false, s2, 0.24))
		_:
			_tw_vec(tw, "ball", ball, mates[0], 0.3, Tween.TRANS_SINE)
			_tw_vec(tw, "ball", mates[0], mates[1] if ok else (opps[0] as Vector2), 0.3, Tween.TRANS_SINE)
	await tw.finished
	_ghost_on = false
	ball_h = 0.0
	if not is_inside_tree(): return
	if scored:
		_flash(UI.GREEN)
		net_hit()
		_goal_burst(true, UI.GOLD)
	elif conceded:
		_flash(UI.RED)
		if live:
			net2_hit()
			_goal_burst(false, UI.RED)
	await get_tree().create_timer(0.25).timeout
