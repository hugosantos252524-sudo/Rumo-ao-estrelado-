extends "res://scripts/ui/screens/loading_screen.gd"
## v23.1 TELA DE CARREGAMENTO 3D (THE FOOTBALL LIFE · RUMO AO ESTRELATO), em pé (9:16).
##
## Reaproveita da tela anterior (que continua no jogo e volta pelas Configurações) a abertura da
## HUGO GAME STUDIO e a lista do que precisa estar pronto antes do menu. O que muda:
##  - o jogador 3D no estádio (LoadingStage3D) no lugar do herói em pixel art;
##  - as telas do jogo carregam em segundo plano (ResourceLoader.load_threaded_request) e o resto
##    (rostos, escudos, ícones) em lotes curtos por quadro, como antes;
##  - v23.2 (pedido do dono): a sequência do jogador (9 s) toca INTEIRA, depois da abertura do
##    estúdio, e só então o menu aparece. A barra acompanha a sequência, mas nunca passa do
##    carregamento real; se carregar mais devagar, o jogador repete o ciclo até terminar.
## Se o 3D falhar ou o jogo cair aqui, a proteção contra quedas volta para a tela anterior.

const W_SCENE := 4.0                  # peso de uma tela (cena) no total do progresso
const FADE_OUT := 0.35

var stage3d: LoadingStage3D
var bar_fill: ColorRect
var bar_back: Panel
var bar_glow: ColorRect
var title_l: Label
var sub_l: Label
var loading_l: Label
var done_l: Label
var real := 0.0                       # progresso real (0..1)
var shown := 0.0                      # progresso desenhado (nunca maior que o real)
var t_done_ms := -1                   # quando o carregamento real terminou (para o teste)
var t_left_ms := -1                   # quando a tela pediu o menu
var t_seq_end_ms := -1                # quando a sequência terminou (pose final)
var threaded: Array = []              # [chave, caminho] em carregamento em segundo plano
var _thr_prog := {}                   # caminho -> progresso 0..1
var _main_total := 0.0
var _main_done := 0.0
var seq_t := 0.0                      # tempo da sequência do jogador (começa depois da abertura)
var loaded := false                   # carregamento real concluído

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	t_start = Time.get_ticks_msec()
	CrashGuard.enter("loading3d")
	_build()
	_fill_queue()
	_split_queue()
	if not Motion.reduced():
		_sting()
	_load_all()

func _exit_tree() -> void:
	CrashGuard.leave("loading3d")

# ---------------------------------------------------------------- montagem

func _build() -> void:
	var vp := get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color("#07060a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	stage3d = LoadingStage3D.new()
	stage3d.low = String(SaveManager.settings.get("lance3d_q", "auto")) == "economico" or Motion.reduced()
	stage3d.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(stage3d)
	# faixas escuras em cima e embaixo: o texto fica legível sem tampar o jogador
	add_child(_shade(Rect2(0, 0, vp.x, vp.y * 0.24), true))
	add_child(_shade(Rect2(0, vp.y * 0.72, vp.x, vp.y * 0.28), false))
	# logo em texto: THE FOOTBALL LIFE / RUMO AO ESTRELATO
	var top := vp.y * 0.055 + _safe_top()
	var slash := ColorRect.new()
	slash.color = UI.RED
	slash.position = Vector2(vp.x * 0.5 - 250, top + 8)
	slash.size = Vector2(10, 104)
	slash.rotation = 0.18
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slash)
	title_l = UI.disp("THE FOOTBALL LIFE", 56, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	title_l.name = "Titulo"
	title_l.position = Vector2(0, top)
	title_l.size = Vector2(vp.x, 66)
	add_child(title_l)
	sub_l = UI.disp("RUMO AO ESTRELATO", 34, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	sub_l.name = "Subtitulo"
	sub_l.position = Vector2(0, top + 64)
	sub_l.size = Vector2(vp.x, 44)
	add_child(sub_l)
	title_l.pivot_offset = title_l.size / 2
	# carregando + barra vermelha + percentual
	var by := vp.y * 0.83
	var bw := vp.x - 160.0
	loading_l = UI.disp("Carregando...", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	loading_l.name = "Carregando"
	loading_l.position = Vector2(80, by - 58)
	loading_l.size = Vector2(bw, 46)
	add_child(loading_l)
	pct = UI.disp("0%", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	pct.name = "Percentual"
	pct.position = Vector2(80, by - 58)
	pct.size = Vector2(bw, 46)
	pct.pivot_offset = Vector2(bw, 23)
	add_child(pct)
	bar_back = Panel.new()
	bar_back.name = "Barra"
	bar_back.position = Vector2(80, by)
	bar_back.size = Vector2(bw, 26)
	bar_back.add_theme_stylebox_override("panel", UI.sb(Color("#120c10"), Color(1, 1, 1, 0.55), 2, 13, 0))
	bar_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_back.clip_contents = true
	add_child(bar_back)
	bar_fill = ColorRect.new()
	bar_fill.name = "Preenchido"
	bar_fill.color = Color("#e0182a")
	bar_fill.position = Vector2(4, 4)
	bar_fill.size = Vector2(0, 18)
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_back.add_child(bar_fill)
	bar_glow = ColorRect.new()
	bar_glow.color = Color(1, 0.55, 0.5, 0.55)
	bar_glow.position = Vector2(4, 4)
	bar_glow.size = Vector2(0, 6)
	bar_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_back.add_child(bar_glow)
	stage_l = UI.label("", 22, Color(1, 1, 1, 0.7), true, HORIZONTAL_ALIGNMENT_CENTER)
	stage_l.name = "Etapa"
	stage_l.position = Vector2(0, by + 40)
	stage_l.size = Vector2(vp.x, 30)
	stage_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_l)
	done_l = UI.disp("CARREGAMENTO CONCLUÍDO", 26, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	done_l.name = "Concluido"
	done_l.position = Vector2(0, by + 36)
	done_l.size = Vector2(vp.x, 36)
	done_l.modulate.a = 0.0
	add_child(done_l)
	var foot := UI.label("HUGO GAME STUDIO  ·  v" + String(ProjectSettings.get_setting("application/config/version", "")), 18, Color(1, 1, 1, 0.4), true, HORIZONTAL_ALIGNMENT_CENTER)
	foot.position = Vector2(0, vp.y - 56 - _safe_bottom())
	foot.size = Vector2(vp.x, 28)
	add_child(foot)

func _safe_top() -> float:
	if not is_inside_tree(): return 0.0
	var ss := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	if ws.y <= 0 or ss.size.y <= 0: return 0.0
	return clampf(float(ss.position.y) / float(ws.y) * get_viewport_rect().size.y, 0.0, 90.0)

func _safe_bottom() -> float:
	if not is_inside_tree(): return 0.0
	var ss := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	if ws.y <= 0 or ss.size.y <= 0: return 0.0
	return clampf(float(ws.y - ss.end.y) / float(ws.y) * get_viewport_rect().size.y, 0.0, 90.0)

## Degradê escuro (de cima para baixo ou de baixo para cima) atrás dos textos.
func _shade(r: Rect2, from_top: bool) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.03, 0.92 if from_top else 0.0))
	g.set_color(1, Color(0.03, 0.02, 0.03, 0.0 if from_top else 0.95))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var tr := TextureRect.new()
	tr.texture = gt
	tr.position = r.position
	tr.size = r.size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

# ---------------------------------------------------------------- carregamento real

## As telas (cenas) vão para o carregamento em segundo plano; o resto fica na fila por quadro.
func _split_queue() -> void:
	var rest: Array = []
	for it in queue:
		if it[0] == "scene" and not main._packed.has(it[1]):
			var path: String = main.SCREENS[it[1]]
			if ResourceLoader.has_cached(path):
				main._packed[it[1]] = load(path)
				continue
			var err := ResourceLoader.load_threaded_request(path, "", false)
			if err == OK:
				threaded.append([it[1], path])
				_thr_prog[path] = 0.0
			else:
				rest.append(it)
		elif it[0] != "scene":
			rest.append(it)
	queue = rest
	_main_total = float(queue.size())
	total = queue.size() + threaded.size()

func _real_progress() -> float:
	var w := _main_total + W_SCENE * float(threaded.size())
	if w <= 0.0: return 1.0
	var acc := _main_done
	for p in _thr_prog.values(): acc += W_SCENE * float(p)
	return clampf(acc / w, 0.0, 1.0)

## Um quadro de trabalho: confere as cenas em segundo plano e roda um lote curto da fila.
func _poll_threads() -> void:
	var arr := []
	for item in threaded:
		var path: String = item[1]
		if float(_thr_prog[path]) >= 1.0: continue
		var st := ResourceLoader.load_threaded_get_status(path, arr)
		match st:
			ResourceLoader.THREAD_LOAD_LOADED:
				var res := ResourceLoader.load_threaded_get(path)
				if res is PackedScene and not main._packed.has(item[0]): main._packed[item[0]] = res
				_thr_prog[path] = 1.0
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if arr.size() > 0: _thr_prog[path] = clampf(float(arr[0]), 0.0, 0.99)
			_:
				# falhou em segundo plano: a tela carrega quando for aberta (como sempre foi)
				_thr_prog[path] = 1.0

func _load_all() -> void:
	var last := Time.get_ticks_usec()
	while true:
		var t0 := Time.get_ticks_usec()
		var budget := clampi(int((t0 - last) * 0.35), 5000, 24000)
		last = t0
		_poll_threads()
		Assets.pinning = true
		while not queue.is_empty() and Time.get_ticks_usec() - t0 < budget:
			_load_one(queue.pop_front())
			done += 1
			_main_done += 1.0
		Assets.pinning = false
		real = _real_progress()
		if real >= 1.0 and queue.is_empty(): break
		await get_tree().process_frame
		if not is_inside_tree(): return
	t_done_ms = Time.get_ticks_msec()
	loaded = true

# ---------------------------------------------------------------- quadro a quadro

## A abertura do estúdio ainda cobre a tela (o palco espera por ela para não perder a sequência).
func _sting_on() -> bool:
	return is_instance_valid(sting) and not sting.has_meta("ending")

func _process(dt: float) -> void:
	if _finishing:
		if stage3d: stage3d.step(dt)
		return
	if not _sting_on():
		seq_t += minf(dt, 0.1)
		if stage3d:
			# chegou ao fim do ciclo com tudo carregado: fecha na pose (sem começar outro ciclo)
			if loaded and stage3d.t + dt >= LoadingStage3D.CYCLE - 0.02: stage3d.finish()
			stage3d.step(dt)
	# a barra acompanha a sequência e nunca passa do carregamento real
	var target := minf(real, seq_t / LoadingStage3D.CYCLE) if not loaded or seq_t < LoadingStage3D.CYCLE else 1.0
	if loaded and stage3d and stage3d.finishing: target = 1.0
	shown = minf(minf(target, real), maxf(shown, move_toward(shown, target, dt * maxf(0.6, (target - shown) * 6.0))))
	_draw_bar()
	if loaded and (stage3d == null or stage3d.finishing) and not _finishing:
		_finish()

func _draw_bar() -> void:
	if bar_back == null: return
	var w := (bar_back.size.x - 8.0) * clampf(shown, 0.0, 1.0)
	bar_fill.size.x = w
	bar_glow.size.x = w
	pct.text = "%d%%" % int(floor(shown * 100.0 + 0.0001))
	_p = shown
	_update_stage()
	for m in [25, 50, 75]:
		if shown * 100.0 >= m and not _marks.has(m):
			_marks[m] = true
			if not Motion.reduced() and pct:
				pct.scale = Vector2(1.12, 1.12)
				pct.create_tween().tween_property(pct, "scale", Vector2.ONE, 0.2)

func _set_progress(p: float) -> void:
	real = maxf(real, clampf(p, 0.0, 1.0))

# ---------------------------------------------------------------- fim

## Acabou de verdade: 100%, "carregamento concluído", o jogador fecha em braços cruzados e a tela
## some em seguida. Nenhum tempo mínimo: só a transição.
func _finish() -> void:
	if _finishing or not is_inside_tree() or main.current_name != "loading": return
	_finishing = true
	real = 1.0
	shown = 1.0
	_draw_bar()
	if is_instance_valid(sting): _end_sting(0.12)
	if stage3d: stage3d.finish()
	t_seq_end_ms = Time.get_ticks_msec()
	loading_l.text = "Pronto!"
	stage_l.visible = false
	var tw := create_tween()
	tw.tween_property(done_l, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(bar_fill, "color", Color("#ff3344"), 0.15)
	tw.tween_interval(0.7)    # a pose de braços cruzados fica um instante com o "concluído"
	tw.tween_property(self, "modulate:a", 0.0, FADE_OUT).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree() and main.current_name == "loading":
		t_left_ms = Time.get_ticks_msec()
		main.show_menu()
