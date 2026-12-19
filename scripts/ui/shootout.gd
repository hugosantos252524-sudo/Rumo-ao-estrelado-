class_name Shootout
extends Control
## Disputa de pênaltis interativa (v16.5). Mata-mata empatado na Copa Nacional ou na Continental
## jogado ao vivo: 5 cobranças para cada lado e, se continuar empatado, alternadas até alguém errar.
## Você escolhe a sua ordem (1º, o mais tranquilo, ou 5º, o decisivo). Na sua vez:
##   1) toque no gol para mirar (esquerda, meio ou direita);
##   2) pare o marcador de força na zona verde (dourado = no ângulo, quase indefensável).
## Os companheiros e os adversários batem sozinhos (chance pela força dos times).
## Visual: gol visto de trás do batedor, goleiro que se joga, bola que diminui até a rede,
## torcida ao fundo e o placar das cobranças (bolinhas verdes/vermelhas).

signal tapped(at: Vector2)

const W := 640.0
const H := 380.0
const KEEPER_BASE := Vector2(0.5, 0.62)

# estado do desenho
var keeper_x := 0.5          # posição do goleiro (0..1)
var keeper_dive := 0.0       # -1 esquerda · 0 em pé · +1 direita (animado)
var keeper_up := 0.0         # salto (0..1)
var ball := Vector2(0.5, 0.95)
var ball_r := 16.0
var ball_vis := true
var aim := -1                # mira escolhida (0,1,2) para o destaque
var aim_on := false
var net_shake := 0.0
var flash := 0.0
var flash_col := Color.WHITE
var bar_on := false
var mark := 0.0
var dirx := 1.0
var speed := 1.2
var z0 := 0.4
var zone := 0.2
var bar_state := ""          # "" | play | done
var keeper_col := Color("#2ee59d")
var kit := Color("#e0283c")
var caption := ""
# v19.4: cobrador (visto de costas) e rede com profundidade
var taker_col := Color("#e0283c")
var taker_edge := Color.WHITE
var taker_num := ""
var taker_hid := 3
var taker_skin := Color("#c99066")
var taker_hair := Color("#2b1b12")
var kick_t := 0.0             # 0 parado longe · até 0,85 correndo · 1 chutando
var hit_p := Vector2(-1, -1)  # onde a bola bateu na rede (a onda sai daqui)
static var _crowd: Texture2D
static var _glow: Texture2D
# v19.8: goleiro e cobrador em pixel art (os mesmos bonecos da cena do gol), em camadas:
# fundo (este nó) > goleiro > traves e bola > cobrador > barra, legenda e flash
var _kp: HeroAnim
var _tk: HeroAnim
var _mid: Control
var _hud_l: Control
var _kp_col := Color(0, 0, 0, 0)
var taker_hero := "M01"
var taker_is_hero := false
var keeper_delay := 0.06      # v20.1: tempo de reação do goleiro (reflexo)
var weak_shot := false        # v20.1: chute fraco: o goleiro encaixa a bola (não espirra)

func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_process(true)
	if _crowd == null: _crowd = Assets.tex("res://assets/fx/crowd_strip.webp")
	if _glow == null: _glow = Assets.tex("res://assets/fx/p/flare.webp")
	if HeroAnim.available():
		_kp = HeroAnim.make("M03", [keeper_col, Color("#151515")], "frente", 1.0)
		_mid = _layer(func(): _front(_mid))
		_tk = HeroAnim.make(taker_hero, [taker_col, taker_edge], "costas", 1.0)
		_hud_l = _layer(func(): _hud(_hud_l))
		for n in [_kp, _tk]:
			var h := n as HeroAnim
			h.set_anchors_preset(Control.PRESET_FULL_RECT)
			h.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			h.set_number(false)
		_tk.shadow = false
		_kp.shadow = false
		add_child(_kp)
		move_child(_kp, _mid.get_index())
		add_child(_tk)
		move_child(_tk, _hud_l.get_index())

func _layer(cb: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(cb)
	add_child(c)
	return c

func _process(dt: float) -> void:
	if net_shake > 0.0: net_shake = maxf(0.0, net_shake - dt * 2.0)
	if flash > 0.0: flash = maxf(0.0, flash - dt * 2.2)
	if bar_state == "play":
		mark += dirx * speed * dt
		if mark >= 1.0: mark = 1.0; dirx = -1.0
		elif mark <= 0.0: mark = 0.0; dirx = 1.0
	queue_redraw()
	if _mid:
		_mid.queue_redraw()
		_hud_l.queue_redraw()

# ------------------------------------------------------------------ regras (puras, testáveis)
## A disputa já está decidida? ga/gb gols, ta/tb cobranças batidas (5 + alternadas).
static func decided(ga: int, gb: int, ta: int, tb: int, n: int = 5) -> bool:
	if ta <= n and tb <= n:
		# nas 5 primeiras: acaba quando um lado não alcança mais o outro
		if ga + (n - ta) < gb or gb + (n - tb) < ga: return true
		if ta < n or tb < n: return false
	# alternadas: só depois de os dois baterem a mesma quantidade
	return ta == tb and ga != gb

## Resultado da sua cobrança. aim 0 esq · 1 meio · 2 dir; hit 0 errou a força · 1 ok · 2 no ângulo;
## dive = lado do goleiro; roll = sorteio 0..1.
static func hero_kick(aim_i: int, hit: int, dive: int, roll: float) -> bool:
	if hit <= 0: return false
	if aim_i == 1:
		# meio: se o goleiro ficar, ele pega; se pular, a bola ainda pode bater na perna (meia força)
		if dive == 1: return roll > 0.9
		return hit == 2 or roll > 0.15
	if dive != aim_i: return true
	return roll > (0.3 if hit == 2 else 0.68)             # goleiro foi no canto: ângulo quase sempre entra

## Chance de conversão de quem bate sozinho (força do time contra o goleiro rival).
static func auto_chance(team_s: float, opp_s: float) -> float:
	return clampf(0.74 + (team_s - opp_s) * 0.006, 0.55, 0.88)

## Tamanho da zona verde da sua cobrança: finalização e confiança ajudam; ser o 5º pesa.
static func kick_zone(s: Dictionary, decisive: bool) -> float:
	var z := 0.17 + (float(PlayerLogic.attr(s, "fin")) - 60.0) / 300.0 + (float(s.get("conf", 50)) - 50.0) / 600.0
	z *= float(TrainingSys.ZONE_DIFF.get(Difficulty.id_of(s), 1.0))
	if decisive: z *= 0.85
	return clampf(z, 0.08, 0.3)

# ------------------------------------------------------------------ goleiro e força (v20.1, Fase 5)
## Chance de o goleiro ir no canto certo, antes da leitura dele: os valores antigos
## (sorteio da v16.5) eram 43% no canto chutado e 14% de ficar quando a bola vai no meio.
const SAME_CORNER := 0.43
const STAY_MIDDLE := 0.14

## Leitura do goleiro: posicionamento e reflexo ACIMA da força do próprio time leem mais a cobrança.
## Na média é zero (os atributos variam em torno da força do time), então a conversão média não muda.
static func keeper_read(gk: Dictionary) -> float:
	if gk.is_empty(): return 0.0
	var d := (float(gk.pos) - float(gk.base)) * 0.6 + (float(gk.ref) - float(gk.base)) * 0.4
	return clampf(d * 0.012, -0.1, 0.1)

## Para onde o goleiro pula (0 esq · 1 fica · 2 dir) numa cobrança mirada em aim_i.
## r1 decide se ele acerta o lado; r2 escolhe entre os outros dois.
static func keeper_pick(gk: Dictionary, aim_i: int, r1: float, r2: float) -> int:
	var rd := keeper_read(gk)
	if aim_i == 1:
		if r1 < clampf(STAY_MIDDLE + rd * 0.5, 0.05, 0.25): return 1
		return 0 if r2 < 0.5 else 2
	if r1 < clampf(SAME_CORNER + rd, 0.3, 0.56): return aim_i
	# errou o lado: na maioria das vezes vai no outro canto, às vezes fica no meio
	if r2 < 0.754: return 2 - aim_i
	return 1

## Tempo de reação do goleiro (segundos antes de sair do lugar): reflexo bom sai antes.
static func reaction_delay(gk: Dictionary) -> float:
	if gk.is_empty(): return 0.06
	return clampf(0.06 + (70.0 - float(gk.ref)) * 0.002, 0.02, 0.14)

## Onde o marcador parou em relação à zona verde: -1 fraco (antes), 0 na zona, +1 forte demais (depois).
static func bar_side(mark: float, z0_: float, zone_: float) -> int:
	if mark < z0_: return -1
	if mark > z0_ + zone_: return 1
	return 0

## Força um pouco demais (passou da zona por até meia zona): a mira desvia para fora.
## No canto, a bola sai pela linha de fundo ou explode na trave; no meio, ela abre para um canto
## e vira uma cobrança comum (hit 1). Muito forte: por cima do gol. r 0..1.
## Retorna {aim, hit, miss, post, over}.
static func strong_drift(aim_i: int, over_by: float, zone_: float, r: float) -> Dictionary:
	if over_by > zone_ * 0.5: return {"aim": aim_i, "hit": 0, "miss": true, "post": false, "over": true}
	if aim_i == 1: return {"aim": 0 if r < 0.5 else 2, "hit": 1, "miss": false, "post": false, "over": false}
	return {"aim": aim_i, "hit": 0, "miss": true, "post": r < 0.4, "over": false}

# ------------------------------------------------------------------ toque
func tap(local: Vector2) -> void:
	if aim_on:
		var gx0 := _goal_rect().position.x
		var gw := _goal_rect().size.x
		var fx := (local.x - gx0) / gw
		aim = 0 if fx < 0.36 else (2 if fx > 0.64 else 1)
		aim_on = false
		tapped.emit(local)
	elif bar_state == "play":
		bar_state = "done"
		tapped.emit(local)

func bar_result() -> int:
	var c := z0 + zone / 2.0
	if absf(mark - c) <= zone * 0.5 * 0.35: return 2
	if mark >= z0 and mark <= z0 + zone: return 1
	return 0

# ------------------------------------------------------------------ desenho
func _goal_rect() -> Rect2:
	return Rect2(size.x * 0.18, size.y * 0.24, size.x * 0.64, size.y * 0.42)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#060a12")
	bg.set_corner_radius_all(18)
	bg.anti_aliasing = true
	draw_style_box(bg, r)
	var tn := Time.get_ticks_msec() / 1000.0
	var f := UI.bold()
	# v19.4: estádio à noite: torcida na cor do time, flashes, refletores e placa de LED que corre
	var ch := size.y * 0.2
	for i in 5:
		draw_rect(Rect2(10, 8 + i * ch * 0.2, size.x - 20, ch * 0.2 + 1), Color(kit.darkened(0.75), 0.25 + 0.12 * i))
	if _crowd:
		draw_texture_rect(_crowd, Rect2(10, 8 + ch * 0.18, size.x - 20, ch * 0.82), true, kit.lerp(Color.WHITE, 0.45).darkened(0.15))
	var bk := floorf(tn * 7.0)
	for k in 12:
		var hx := fposmod(sin((k + bk * 13.0) * 12.9898) * 43758.5453, 1.0)
		var hy := fposmod(sin((k + bk * 7.0) * 78.233) * 12345.678, 1.0)
		draw_circle(Vector2(14 + hx * (size.x - 28), 8 + ch * (0.25 + 0.7 * hy)), 1.5 + 1.5 * hy, Color(1, 1, 0.92, 0.85))
	if _glow:
		for x in [size.x * 0.12, size.x * 0.88]:
			draw_texture_rect(_glow, Rect2(Vector2(x, 10) - Vector2(70, 60), Vector2(140, 120)), false, Color(1, 0.95, 0.8, 0.45))
	var led := Rect2(10, ch + 8, size.x - 20, 14)
	draw_rect(led, Color("#0b0b0b"))
	var seg := (size.x - 20) / 5.0
	var shf := fmod(tn * 70.0, seg * 2.0)
	for i in 8:
		var x0 := 10.0 - seg * 2.0 + i * seg + shf
		var xa := maxf(x0 + 2, 10.0)
		var xb := minf(x0 + seg - 2, size.x - 10)
		if xb > xa: draw_rect(Rect2(xa, led.position.y + 2, xb - xa, 10), Color(kit, 0.85) if i % 2 == 0 else Color(UI.GOLD, 0.85))
	draw_string(f, Vector2(10, ch + 19), "HUGO GAME STUDIO  ·  RUMO AO ESTRELATO  ·  HUGO GAME STUDIO", HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 11, Color(0, 0, 0, 0.75))
	# gramado em perspectiva (faixas que crescem para perto)
	var gy := ch + 22.0
	for i in 10:
		var a0 := float(i) / 10.0
		var a1 := float(i + 1) / 10.0
		var y0 := gy + (size.y - gy) * a0 * a0
		var y1 := gy + (size.y - gy) * a1 * a1
		draw_rect(Rect2(10, y0, size.x - 20, y1 - y0 + 1), Color("#22843f") if i % 2 == 0 else Color("#1b7035"))
	draw_rect(Rect2(10, gy, size.x - 20, 10), Color(0, 0, 0, 0.22))
	# grande área e marca do pênalti
	var g := _goal_rect()
	var base_y := g.end.y
	draw_polyline(PackedVector2Array([Vector2(40, size.y - 10), Vector2(g.position.x - 70, base_y + 10), Vector2(g.end.x + 70, base_y + 10), Vector2(size.x - 40, size.y - 10)]), Color(1, 1, 1, 0.6), 3.0)
	draw_line(Vector2(g.position.x - 30, base_y), Vector2(g.end.x + 30, base_y), Color(1, 1, 1, 0.7), 3.0)
	draw_circle(Vector2(size.x / 2, size.y * 0.95), 4.0, Color(1, 1, 1, 0.8))
	# gol com profundidade: fundo, laterais e teto; a rede ondula em volta de onde a bola bateu
	var B0 := g.position + Vector2(g.size.x * 0.06, g.size.y * 0.1)
	var B1 := Vector2(g.end.x - g.size.x * 0.06, g.end.y - g.size.y * 0.12)
	draw_colored_polygon(PackedVector2Array([Vector2(g.position.x, base_y), Vector2(g.end.x, base_y), B1, Vector2(B0.x, B1.y)]), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(B0, B1 - B0), Color(1, 1, 1, 0.05))
	var nc := Color(1, 1, 1, 0.3)
	for i in 17:
		var pts := PackedVector2Array()
		for j in 9: pts.append(_np(B0, B1, float(i) / 16.0, float(j) / 8.0))
		draw_polyline(pts, nc, 1.0, true)
	for j in 9:
		var pts2 := PackedVector2Array()
		for i in 17: pts2.append(_np(B0, B1, float(i) / 16.0, float(j) / 8.0))
		draw_polyline(pts2, nc, 1.0, true)
	var ns := Color(1, 1, 1, 0.2)
	for k in 6:
		var fk := float(k) / 5.0
		draw_line(Vector2(g.position.x, lerpf(g.position.y, base_y, fk)), Vector2(B0.x, lerpf(B0.y, B1.y, fk)), ns, 1.0)
		draw_line(Vector2(g.end.x, lerpf(g.position.y, base_y, fk)), Vector2(B1.x, lerpf(B0.y, B1.y, fk)), ns, 1.0)
	for k in 9:
		var fk := float(k) / 8.0
		draw_line(Vector2(lerpf(g.position.x, g.end.x, fk), g.position.y), Vector2(lerpf(B0.x, B1.x, fk), B0.y), ns, 1.0)
	draw_polyline(PackedVector2Array([Vector2(B0.x, B1.y), B0, Vector2(B1.x, B0.y), B1]), Color(0.7, 0.7, 0.74, 0.6), 2.5, true)
	# mira: três zonas do gol
	if aim_on or aim >= 0:
		for k in 3:
			var zr := Rect2(g.position.x + g.size.x * [0.0, 0.36, 0.64][k], g.position.y, g.size.x * [0.36, 0.28, 0.36][k], g.size.y)
			if aim_on:
				var pulse := 0.10 + 0.06 * sin(Time.get_ticks_msec() * 0.006 + k)
				draw_rect(zr.grow(-4), Color(UI.GOLD, pulse))
				draw_rect(zr.grow(-4), Color(UI.GOLD, 0.5), false, 2.0)
			elif k == aim:
				draw_rect(zr.grow(-4), Color(UI.GOLD, 0.14))
	# goleiro (de frente, se jogando)
	_keeper(g)
	if _kp == null:
		_front(self)
		_taker(self)
		_hud(self)

## Traves da frente e bola: por cima do goleiro.
func _front(ci: CanvasItem) -> void:
	var g := _goal_rect()
	var base_y := g.end.y
	var pl := PackedVector2Array([Vector2(g.position.x, base_y), g.position, Vector2(g.end.x, g.position.y), Vector2(g.end.x, base_y)])
	ci.draw_polyline(pl, Color(0, 0, 0, 0.35), 12.0, true)
	ci.draw_polyline(pl, Color("#f2f2f2"), 8.0, true)
	ci.draw_line(g.position + Vector2(2, 4), Vector2(g.position.x + 2, base_y), Color(0.7, 0.7, 0.74), 2.5)
	ci.draw_line(Vector2(g.end.x + 2, g.position.y + 4), Vector2(g.end.x + 2, base_y), Color(0.7, 0.7, 0.74), 2.5)
	# bola (sombra + bola que diminui)
	if ball_vis:
		var bp := Vector2(ball.x * size.x, ball.y * size.y)
		BallArt.shadow(ci, Vector2(bp.x, maxf(bp.y, size.y * 0.66)) + Vector2(0, ball_r * 0.5), ball_r, maxf(0.0, size.y * 0.66 - bp.y) * 0.3)
		BallArt.draw(ci, bp, ball_r, (0.95 - ball.y) * 14.0, -PI / 2.0 + (ball.x - 0.5) * 1.2)
	if _tk: _taker(ci)

## Número do cobrador, barra de força, legenda e flash: por cima de tudo.
func _hud(ci: CanvasItem) -> void:
	var f := UI.bold()
	if taker_num != "" and _tk == null:   # com o boneco pixel art, o número já está na camisa
		var u := size.y * 0.105
		var p := _taker_pos()
		var fs := int(maxf(10.0, u * 0.6))
		var fnt := UI.display()
		var w := fnt.get_string_size(taker_num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(fnt, p + Vector2(-w / 2.0, -u * 1.42), taker_num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, taker_edge if taker_edge.v < 0.9 else Color.WHITE)
	if bar_state != "":
		var x0 := 50.0
		var w := size.x - 100.0
		var y := size.y - 34.0
		var tr := StyleBoxFlat.new()
		tr.bg_color = Color(0, 0, 0, 0.65)
		tr.set_corner_radius_all(12)
		ci.draw_style_box(tr, Rect2(x0, y - 13, w, 26))
		var zb := StyleBoxFlat.new()
		zb.bg_color = Color("#3ddc7a", 0.8)
		zb.set_corner_radius_all(8)
		ci.draw_style_box(zb, Rect2(x0 + z0 * w, y - 13, zone * w, 26))
		var core := zone * 0.35
		ci.draw_rect(Rect2(x0 + (z0 + zone / 2.0 - core / 2.0) * w, y - 13, core * w, 26), Color("#f5c542", 0.95))
		var mx := x0 + mark * w
		ci.draw_rect(Rect2(mx - 4, y - 22, 8, 44), Color.WHITE)
		ci.draw_string(f, Vector2(x0, y - 20), "FORÇA", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))
	if caption != "":
		ci.draw_string(UI.display(), Vector2(0, size.y * 0.2 + 48), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Color.WHITE)
	if flash > 0.0:
		var fb := StyleBoxFlat.new()
		fb.set_corner_radius_all(18)
		fb.anti_aliasing = true
		fb.bg_color = Color(flash_col, 0.25 * flash)
		ci.draw_style_box(fb, Rect2(Vector2.ZERO, size))

## Ponto da rede do fundo; depois do gol (net_shake > 0) ondula em anéis a partir de hit_p.
func _np(B0: Vector2, B1: Vector2, u: float, v: float) -> Vector2:
	var p := Vector2(lerpf(B0.x, B1.x, u), lerpf(B0.y, B1.y, v))
	if net_shake <= 0.0 or hit_p.x < 0.0: return p
	var d := p.distance_to(hit_p) / ((B1.x - B0.x) * 0.5)
	var k := maxf(0.0, 1.0 - d * d) * net_shake
	var rip := sin(d * 12.0 - (1.0 - net_shake) * 18.0) * net_shake * maxf(0.0, 1.0 - d) * 5.0
	return p.lerp(hit_p, k * 0.25) + Vector2(0, -k * 8.0 + rip)

## Onde estão os pés do cobrador: corre da esquerda até a bola.
func _taker_pos() -> Vector2:
	var bx := size.x * 0.5
	var run := clampf(kick_t / 0.85, 0.0, 1.0)
	return Vector2(bx - size.x * 0.21, size.y * 1.1).lerp(Vector2(bx - size.x * 0.075, size.y * 1.0), run)

## Cobrador (v19.4): visto de costas, corre da esquerda até a bola e chuta (perna lançada).
## v19.8: com a folha de sprites, é o boneco pixel art de costas; a passada ginga de lado com um
## quique, e no chute ele se inclina e avança sobre a bola.
func _taker(ci: CanvasItem) -> void:
	var u := size.y * 0.105
	var p := _taker_pos()
	var kicking := kick_t >= 0.85
	FigArt.ellipse(ci, p + Vector2(u * 0.2, 0), u * 0.8, u * 0.24, 0.0, Color(0, 0, 0, 0.3))
	if _tk:
		var running := kick_t > 0.0 and not kicking
		var step := kick_t * 16.0
		_tk.px = size.y * 0.4 / 112.0
		# ginga de um lado para o outro a cada passo (sem espelhar: o número das costas não inverte)
		_tk.rot = 0.16 if kicking else (0.09 * sin(step) if running else 0.0)
		var bob := absf(sin(step)) * u * 0.18 if running else 0.0
		_tk.foot = p + Vector2(u * 0.35 if kicking else 0.0, -bob - (u * 0.12 if kicking else 0.0))
		return
	ci.draw_set_transform(p, 0.06 if kicking else 0.0, Vector2(u, u))
	FigArt.fig(ci, taker_col, taker_edge, Color("#141414") if taker_col.v > 0.5 else Color("#f2f2f2"), taker_edge if taker_edge.v < 0.85 else taker_col.darkened(0.3),
		taker_skin, taker_hair, taker_hid, 0.25, true, kick_t * 16.0, 1.0 if (kick_t > 0.0 and not kicking) else 0.0, 0, 4 if kicking else 0, false, kicking)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Goleiro (v19.4: o mesmo boneco do campo): base de espera com luvas à frente e ginga; no salto o
## corpo tomba até ~82° para o lado da bola, sobe do chão e deixa rastro.
func _keeper(g: Rect2) -> void:
	var u := g.size.y * 0.27
	var cx := g.position.x + g.size.x * keeper_x
	var fy := g.end.y - g.size.y * 0.03
	var lean := clampf(keeper_dive, -1.0, 1.0)
	var al := absf(lean)
	var t := Time.get_ticks_msec() / 1000.0
	var sway := sin(t * 5.0) * u * 0.12 * (1.0 - al)
	if al > 0.3:
		for i in 3:
			var k := float(i + 1)
			FigArt.ellipse(self, Vector2(cx - lean * u * 0.45 * k, fy - u * (1.0 + keeper_up)), u * 1.2, u * 0.45, 0.0, Color(keeper_col, 0.1 * (4.0 - k) * al))
	FigArt.ellipse(self, Vector2(cx + lean * u * 1.1 + sway, fy + 2), u * (0.8 + 1.0 * al), u * 0.22, 0.0, Color(0, 0, 0, 0.32 - 0.1 * keeper_up))
	if _kp:
		# v19.8: boneco pixel art; no salto, o quadro de braços esticados (comemorar 1) tomba para o lado
		if _kp_col != keeper_col:
			_kp_col = keeper_col
			_kp.set_kit([keeper_col, Color("#151515")])
		var kp := g.size.y * 0.8 / 112.0
		var rot := lean * deg_to_rad(80.0)
		var dive := al > 0.15
		if dive and _kp.anim != "comemorar":
			_kp.play("comemorar")
			_kp.speed = 0.0
			_kp.t = 1.5 / 8.0
		elif not dive and _kp.anim != "frente":
			_kp.play("frente")
			_kp.speed = 1.0
		_kp.px = kp
		_kp.rot = rot
		var half := 112.0 * kp * float(HeroAnim.meta().anims[_kp.anim].get("k", 1.0)) * 0.5
		var c := Vector2(cx + sway + lean * u * 0.6, fy - keeper_up * u * 0.9 - half - al * u * 0.2)
		_kp.foot = c + Vector2(0, half).rotated(rot)
		return
	draw_set_transform(Vector2(cx + sway, fy - keeper_up * u * 0.9 - al * u * 0.35), lean * deg_to_rad(82.0), Vector2(u, u))
	FigArt.fig(self, keeper_col, keeper_col.lightened(0.35), Color("#151515"), keeper_col.darkened(0.3), Color("#c98a5e"), Color("#2a1810"), 1, 0.0, false, t * 5.0, 0.2 * (1.0 - al), 3, 3 if al > 0.15 else 2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Quem vai bater: cores do time, número nas costas (só o seu) e um rosto/cabelo estável.
func set_taker(cols: Array, num: String, hid: int, hero: bool) -> void:
	taker_col = cols[0] if cols.size() > 0 else UI.RED
	taker_edge = cols[1] if cols.size() > 1 else Color.WHITE
	taker_num = num
	taker_hid = hid
	taker_skin = Color("#c99066") if hero else PitchView.SKINS[(hid * 7 + 3) % PitchView.SKINS.size()]
	taker_hair = Color("#2b1b12") if hero else PitchView.HAIRS[(hid * 5 + 1) % PitchView.HAIRS.size()]
	kick_t = 0.0
	# v19.8: o boneco pixel art do cobrador: o seu herói ou um dos rostos da folha
	taker_is_hero = hero
	var hs: Array = HeroAnim.meta().get("heroes", {}).keys() if HeroAnim.available() else []
	if hero:
		var gm = get_node_or_null("/root/GameManager")
		taker_hero = String(gm.s.get("hero", "M01")) if gm != null and gm.s is Dictionary else "M01"
	elif not hs.is_empty():
		taker_hero = String(hs[hid % hs.size()])
	if _tk:
		_tk.setup(taker_hero, [taker_col, taker_edge])
		_tk.set_number(hero and HeroAnim.hero_wears_ten())
		_tk.play("costas")

# ------------------------------------------------------------------ animação de uma cobrança
## Anima a cobrança: bola até a zona alvo, goleiro se joga para `dive`. scored decide o fim.
func animate(target: int, dive: int, scored: bool, wide: bool) -> void:
	var g := _goal_rect()
	var tx: float = (g.position.x + g.size.x * [0.17, 0.5, 0.83][clampi(target, 0, 2)]) / size.x
	var ty := (g.position.y + g.size.y * (0.35 if scored else 0.55)) / size.y
	if wide:
		tx = (g.position.x + g.size.x * [-0.08, 0.5, 1.08][clampi(target, 0, 2)]) / size.x
		ty = (g.position.y - 18.0) / size.y   # por cima / para fora
	ball = Vector2(0.5, 0.95)
	ball_r = 16.0
	ball_vis = true
	keeper_x = 0.5
	keeper_dive = 0.0
	keeper_up = 0.0
	hit_p = Vector2(-1, -1)
	# v19.4: corrida do cobrador até a bola e o chute
	kick_t = 0.0
	var tk := create_tween()
	tk.tween_property(self, "kick_t", 0.85, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tk.tween_property(self, "kick_t", 1.0, 0.05)
	await tk.finished
	if not is_inside_tree(): return
	AudioManager.sfx("kick")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "ball", Vector2(tx, ty), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "ball_r", 8.0, 0.42)
	var kd: float = [-1.0, 0.0, 1.0][clampi(dive, 0, 2)]
	var kdl := keeper_delay
	tw.tween_property(self, "keeper_dive", kd, 0.3).set_delay(kdl).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "keeper_x", 0.5 + kd * 0.3, 0.3).set_delay(kdl).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "keeper_up", 1.0 if dive == 1 else 0.6, 0.18).set_delay(kdl)
	# depois do voo ele cai no gramado (no meio, só pula e volta)
	tw.tween_property(self, "keeper_up", 0.0, 0.3).set_delay(0.24 + kdl).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree(): return
	if scored:
		hit_p = Vector2(ball.x * size.x, ball.y * size.y)
		net_shake = 1.0
		flash = 1.0
		flash_col = UI.GREEN
	elif not wide:
		# defendeu: a bola espirra de volta (chute fraco: o goleiro encaixa, a bola some nas luvas)
		AudioManager.sfx("save")
		var t2 := create_tween()
		if weak_shot:
			t2.tween_property(self, "ball", Vector2(0.5 + (keeper_x - 0.5), ball.y + 0.02), 0.2)
			t2.tween_property(self, "ball_r", 6.0, 0.2)
		else:
			t2.tween_property(self, "ball", Vector2(ball.x + (0.12 if ball.x < 0.5 else -0.12), 0.8), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flash = 1.0
		flash_col = UI.RED
	else:
		flash = 1.0
		flash_col = UI.RED
	await get_tree().create_timer(0.55).timeout

# ------------------------------------------------------------------ sessão completa
class Layer extends Control:
	var view: Shootout
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(view):
			view.tap(view.get_global_transform().affine_inverse() * (get_global_transform() * ev.position))
			accept_event()

static func _ignore_mouse(n: Node) -> void:
	if n is Control and not (n is Button): (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in n.get_children(): _ignore_mouse(ch)

## Espera um toque na visão (ou o tempo acabar). Devolve true se tocou.
static func _wait_tap(v: Shootout, timeout: float) -> bool:
	var got := [false]
	var cb := func(_p): got[0] = true
	v.tapped.connect(cb, CONNECT_ONE_SHOT)
	var t0 := Time.get_ticks_msec()
	while not got[0] and Time.get_ticks_msec() - t0 < int(timeout * 1000.0):
		await v.get_tree().process_frame
		if not is_instance_valid(v): return false
	if v.tapped.is_connected(cb): v.tapped.disconnect(cb)
	return got[0]

## Roda a disputa. Devolve {"won", "ga", "gb", "hero": "gol"/"perdeu"/"", "decisive": bool}.
static func run(main: Node, s: Dictionary, opp: String, team_s: float, opp_s: float) -> Dictionary:
	var rng := GameManager.rng
	var layer := Layer.new()
	layer.name = "Shootout"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	main.overlay.add_child(layer)
	Motion.backdrop(layer, 0.7)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var c := UI.card(UI.GOLD, Color("#100a06"))
	c.custom_minimum_size = Vector2(684, 0)
	var v := UI.vbox(8)
	c.add_child(v)
	var club := String(s.club)
	v.add_child(UI.disp("DISPUTA DE PÊNALTIS", 46, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	# placar das cobranças
	var rows := []
	for side in 2:
		var h := UI.hbox(8)
		var crest := UI.tex(Assets.crest(club if side == 0 else opp), Vector2(40, 40))
		crest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(crest)
		var nm := UI.label((club if side == 0 else opp).to_upper(), UI.FS - 5, UI.WHITE, true)
		nm.custom_minimum_size.x = 170
		nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		nm.clip_text = true
		h.add_child(nm)
		var dots := UI.hbox(6)
		dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(dots)
		var sc := UI.disp("0", 40, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		sc.size_flags_horizontal = Control.SIZE_SHRINK_END
		h.add_child(sc)
		v.add_child(h)
		rows.append({"dots": dots, "sc": sc})
	var view := Shootout.new()
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var kc: Array = Data.team_colors(club)
	view.kit = kc[0]
	v.add_child(view)
	# v25.5: o cobrador começa abaixo da borda do campo (pés em 1,1 x a altura): reserva esse espaço
	# para o corpo dele não cobrir a legenda da disputa.
	var feet_gap := Control.new()
	feet_gap.name = "EspacoCobrador"
	feet_gap.custom_minimum_size.y = Shootout.H * 0.1 + 6.0
	feet_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(feet_gap)
	var info := UI.label("", UI.FS - 2, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	info.name = "LegendaPenaltis"
	info.custom_minimum_size.y = 64
	v.add_child(info)
	var choice := UI.hbox(10)
	v.add_child(choice)
	center.add_child(c)
	layer.view = view
	layer.modulate.a = 0.0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.25)
	AudioManager.sfx("whistle")
	# ordem: 1º ou 5º
	info.text = "Empate! Vai para os pênaltis. Em que ordem você bate?"
	var pick := [-1]
	choice.add_child(UI.button("SER O 1º", func(): pick[0] = 0, "ghost", 84))
	choice.add_child(UI.button("SER O 5º (DECISIVO)", func(): pick[0] = 4, "gold", 84))
	for b in choice.get_children(): (b as Button).add_theme_font_size_override("font_size", UI.FS + 1)
	_ignore_mouse(c)
	var t0 := Time.get_ticks_msec()
	while pick[0] < 0 and Time.get_ticks_msec() - t0 < 12000:
		await main.get_tree().process_frame
		if not is_instance_valid(layer): return {"won": rng.randf() < 0.5, "ga": 0, "gb": 0, "hero": "", "decisive": false}
	var my_turn: int = 0 if pick[0] < 0 else pick[0]
	UI.clear(choice)
	choice.visible = false
	var mates: Array = (s.get("squad", []) as Array).filter(func(p): return String(p.pos) != "Goleiro" and String(p.n) != String(s.n))
	mates.sort_custom(func(a, b): return int(a.ovr) > int(b.ovr))
	var ga := 0
	var gb := 0
	var ta := 0
	var tb := 0
	var hero_res := ""
	var hero_decisive := false
	# v20.1: os dois goleiros têm atributos (KeeperSys): leitura, reação e o efeito na conversão
	var gk_opp := KeeperSys.of(opp, opp_s)
	var gk_us := KeeperSys.of(club, team_s)
	var pa := clampf(auto_chance(team_s, opp_s) + KeeperSys.pen_mod(gk_opp), 0.5, 0.9)
	var pb := clampf(auto_chance(opp_s, team_s) + KeeperSys.pen_mod(gk_us), 0.5, 0.9)
	var mi := 0
	while not decided(ga, gb, ta, tb) and ta < 12:
		# --- nossa cobrança
		var scored := false
		if ta == my_turn:
			var decisive := ta >= 4
			hero_decisive = decisive
			view.set_taker(kc, str(s.get("num", 10)), 99, true)
			info.text = "SUA VEZ! No gol, %s. Toque no gol para mirar." % KeeperSys.describe(gk_opp)
			AudioManager.sfx("whistle")
			view.caption = ""
			view.aim = -1
			view.aim_on = true
			if not await _wait_tap(view, 9.0):
				view.aim = 1
				view.aim_on = false
			if not is_instance_valid(view): break
			info.text = "Agora a FORÇA: pare na zona verde (dourado = no ângulo)."
			view.zone = kick_zone(s, decisive)
			view.z0 = rng.randf_range(0.1, 0.9 - view.zone)
			view.speed = 1.25 if not decisive else 1.45
			view.mark = 0.0
			view.bar_state = "play"
			if not await _wait_tap(view, 7.0): view.bar_state = "done"
			if not is_instance_valid(view): break
			var hit := view.bar_result() if view.mark > 0.0 else 0
			view.bar_state = ""
			# v20.1: força demais desvia a mira; força de menos é chute fraco (o goleiro encaixa)
			var side := bar_side(view.mark, view.z0, view.zone) if view.mark > 0.0 else -1
			var drift := {}
			if hit == 0 and side == 1:
				drift = strong_drift(view.aim, view.mark - (view.z0 + view.zone), view.zone, rng.randf())
				view.aim = int(drift.aim)
				hit = int(drift.hit)
			var dive := keeper_pick(gk_opp, view.aim, rng.randf(), rng.randf())
			var read := dive == view.aim
			scored = hero_kick(view.aim, hit, dive, rng.randf())
			var wide := hit == 0 and side == 1
			view.weak_shot = hit == 0 and side == -1
			if view.weak_shot: dive = view.aim   # fraco: ele tem tempo de ir na bola
			view.keeper_delay = reaction_delay(gk_opp)
			await view.animate(view.aim, dive, scored, wide)
			view.weak_shot = false
			hero_res = "gol" if scored else "perdeu"
			if scored: info.text = "GOOOL! No ângulo!" if hit == 2 else ("GOOOL! A bola abriu, mas entrou!" if not drift.is_empty() else "GOOOL! Você converte!")
			elif not drift.is_empty(): info.text = "Força demais: por cima do gol!" if drift.over else ("Força demais: explode na trave!" if drift.post else "Força demais: a bola abre e sai!")
			elif side == -1 and hit == 0: info.text = "Chute fraco: o goleiro encaixa."
			else: info.text = "O goleiro leu a cobrança e defende!" if read else "O goleiro defende!"
			if scored:
				AudioManager.sfx("goal")
				Motion.burst(main.overlay, view.get_global_transform() * (view.size * Vector2(0.5, 0.4)) - main.overlay.get_global_transform().origin, UI.GOLD, 16)
			else:
				AudioManager.sfx("ooh")
			view.aim = -1
		else:
			var taker: String = String(mates[mi % maxi(mates.size(), 1)].n).get_slice(" ", 0) if mates.size() > 0 else "Companheiro"
			mi += 1
			view.set_taker(kc, "", mi + 3, false)
			info.text = "%s vai para a bola..." % taker
			await main.get_tree().create_timer(0.5).timeout
			if not is_instance_valid(view): break
			scored = rng.randf() < pa
			var tgt := rng.randi_range(0, 2)
			var dv := rng.randi_range(0, 2)
			if not scored and dv == tgt and rng.randf() < 0.5: dv = tgt
			var wide := not scored and rng.randf() < 0.35
			if not scored and not wide: dv = tgt
			view.keeper_delay = reaction_delay(gk_opp)
			await view.animate(tgt, dv, scored, wide)
			info.text = ("%s marca!" % taker) if scored else ("%s perde!" % taker)
			AudioManager.sfx("goal" if scored else "ooh")
		ta += 1
		if scored: ga += 1
		_dot(rows[0].dots, scored)
		(rows[0].sc as Label).text = str(ga)
		if decided(ga, gb, ta, tb): break
		await main.get_tree().create_timer(0.45).timeout
		if not is_instance_valid(view): break
		# --- cobrança deles
		view.set_taker(Data.team_colors(opp), "", tb + 31, false)
		info.text = "%s vai para a bola..." % opp
		await main.get_tree().create_timer(0.4).timeout
		if not is_instance_valid(view): break
		var sb := rng.randf() < pb
		var tg2 := rng.randi_range(0, 2)
		var wide2 := not sb and rng.randf() < 0.35
		var dv2 := tg2 if (not sb and not wide2) else rng.randi_range(0, 2)
		view.keeper_col = Color("#ffcc33")
		view.keeper_delay = reaction_delay(gk_us)
		await view.animate(tg2, dv2, sb, wide2)
		view.keeper_col = Color("#2ee59d")
		tb += 1
		if sb: gb += 1
		info.text = ("%s marca." % opp) if sb else (("%s PERDE! " % opp) + KeeperSys.save_text(gk_us) if not wide2 else "%s PERDE! Pra fora!" % opp)
		AudioManager.sfx("ooh" if sb else "goal")
		_dot(rows[1].dots, sb)
		(rows[1].sc as Label).text = str(gb)
		await main.get_tree().create_timer(0.45).timeout
		if not is_instance_valid(view): break
	if ga == gb: ga += 1   # segurança (não deveria acontecer): nunca termina empatado
	var won := ga > gb
	if is_instance_valid(info):
		info.text = ("CLASSIFICADO NOS PÊNALTIS! %d x %d" % [ga, gb]) if won else ("Eliminado nos pênaltis. %d x %d" % [ga, gb])
		if won:
			FX.confetti(main.overlay, Vector2(main.size.x / 2, main.size.y * 0.35), 90)
			AudioManager.sfx("fanfare")
		await main.get_tree().create_timer(1.8).timeout
	if is_instance_valid(layer):
		var tw := layer.create_tween()
		tw.tween_property(layer, "modulate:a", 0.0, 0.25)
		tw.tween_callback(layer.queue_free)
	return {"won": won, "ga": ga, "gb": gb, "hero": hero_res, "decisive": hero_decisive}

static func _dot(box: HBoxContainer, ok: bool) -> void:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = UI.GREEN if ok else UI.RED
	st.set_corner_radius_all(14)
	st.content_margin_left = 13
	st.content_margin_right = 13
	st.content_margin_top = 13
	st.content_margin_bottom = 13
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(p)
	FX.pop_in(p, 0.0, 0.3)
