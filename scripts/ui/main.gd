extends Control
## Tela raiz: barra superior + área das telas + navegação única (6 abas) + camada de modais/avisos.
## Transição: crossfade entre a tela antiga e a nova sobre o MESMO fundo (nunca pisca preto).

const SCREENS := {
	"loading": "res://scenes/menu/loading.tscn", "menu": "res://scenes/menu/menu.tscn", "creation": "res://scenes/creation/creation.tscn", "creator": "res://scenes/creation/creator.tscn",
	"home": "res://scenes/career/home.tscn", "player": "res://scenes/player/player.tscn",
	"training": "res://scenes/training/training.tscn", "match": "res://scenes/match/match.tscn",
	"club": "res://scenes/club/club.tscn", "more": "res://scenes/career/more.tscn",
	"calendar": "res://scenes/calendar/calendar.tscn", "news": "res://scenes/news/news.tscn",
	"achievements": "res://scenes/achievements/achievements.tscn", "life": "res://scenes/life/life.tscn",
	"relationships": "res://scenes/relationships/relationships.tscn", "transfers": "res://scenes/transfers/transfers.tscn",
	"finances": "res://scenes/finances/finances.tscn", "settings": "res://scenes/settings/settings.tscn",
	"hugo": "res://scenes/settings/hugo.tscn", "hof": "res://scenes/achievements/hof.tscn", "season": "res://scenes/career/season.tscn", "legacy": "res://scenes/career/legacy.tscn", "social": "res://scenes/life/social.tscn", "medical": "res://scenes/career/medical.tscn",
	"studio": "res://scenes/studio/studio.tscn", "notifs": "res://scenes/notify/notifs.tscn", "world": "res://scenes/world/world.tscn",
	"inventory": "res://scenes/equip/inventory.tscn", "shop": "res://scenes/equip/shop.tscn",
	"missions": "res://scenes/career/missions.tscn",
}
const TABS := [["home", "INÍCIO", "estadio"], ["player", "JOGADOR", "medalha"], ["training", "TREINO", "chuteira"],
	["match", "PARTIDA", "bola"], ["club", "CLUBE", "escudo"], ["more", "MAIS", "engrenagem"]]
const PARENT := {"calendar": "more", "news": "more", "achievements": "more", "life": "more", "relationships": "more",
	"transfers": "club", "finances": "club", "settings": "more", "hugo": "more", "hof": "more", "social": "more", "studio": "more", "notifs": "more", "world": "more", "inventory": "player", "shop": "inventory", "missions": "more"}
const TUTORIAL := {"home": "inicio", "player": "atributos", "training": "treino", "match": "partida", "club": "clube",
	"calendar": "calendario", "news": "noticias", "life": "vida", "relationships": "relacionamentos", "transfers": "transferencias",
	"finances": "financas", "achievements": "conquistas", "creation": "criacao", "studio": "central"}

## Telas que existem FORA de uma carreira (entrada do jogo). Todo o resto é módulo da carreira.
const OUT_OF_CAREER := ["loading", "menu", "creation", "creator", "settings", "hugo", "studio"]
## Estado explícito do jogo por tela (fonte única de verdade da navegação).
const STATE_OF := {"loading": "LOADING", "menu": "MAIN_MENU", "creation": "CREATING_PLAYER", "creator": "CREATING_PLAYER", "home": "CAREER",
	"match": "MATCH", "training": "TRAINING", "calendar": "CALENDAR", "club": "CLUB", "finances": "CLUB",
	"transfers": "TRANSFERS", "player": "PLAYER", "life": "LIFE", "relationships": "LIFE", "social": "LIFE",
	"settings": "SETTINGS", "hugo": "SETTINGS", "missions": "CAREER"}
const NAV_TIME := 0.26   # duração da transição; durante ela nenhum outro go() é aceito

var root_box: VBoxContainer
## MAIN_MENU | CREATING_PLAYER | CAREER | MATCH | TRAINING | CALENDAR | CLUB | PLAYER | LIFE | TRANSFERS | SETTINGS | LOADING
var current_game_state := "LOADING"
## Só vira true pelos fluxos oficiais (CONTINUAR / CARREGAR / NOVA CARREIRA) via enter_career().
## Voltar ao menu principal sempre desliga.
var has_active_career := false
var is_navigating := false
var _nav_token := 0
var _building := false
var _redirect := ""
var top: PanelContainer
var host: Control
var nav: HBoxContainer
var overlay: Control
var current: Control = null
var current_name := ""
var _packed := {}
var _toasts: Array = []
var _toast_busy := false
var _nav_btns := {}
var modal_open := false
var nav_ind: ColorRect
var _last_tab := ""
var _last_money = null
var _last_notif := -1
var _last_xp := -1.0
## v22.5 (HUB 2.0): modo imersivo (o que aparece em volta de cada tela; origem e rolagem para o VOLTAR)
var imm: ImmersiveMode
var top_mode := "full"   # "full" (clássica), "hub" (HUB 2.0), "ctx" (módulo), "none"

## Lista de notificações; cada item leva à tela certa.
func show_notifications() -> void:
	AudioManager.sfx("click")
	# v19.0: o sino abre a Central de Notificações (pendências no topo + histórico por categoria)
	if can_access_career_module() and go("notifs"): return
	var it := NotifySys.items(GameManager.s)
	var btns := []
	for n in it:
		var target: String = n.go
		var tab: String = n.get("tab", "")
		btns.append({"t": n.t, "style": "row", "icon": UI.go_icon(target), "c": n.get("c", UI.GOLD), "cb": func():
			if tab != "": set_meta("life_tab", tab)
			go(target)})
	btns.append({"t": "FECHAR"})
	modal("NOTIFICAÇÕES", "Tudo em dia!" if it.is_empty() else "%d item(ns) pedem a sua atenção:" % it.size(), btns, Assets.tex("res://assets/icons/cal/sino.png"), {}, UI.GOLD)

## Fundo temático por tela (v16.2): cada aba tem a sua arte bem escurecida (estádio no início,
## CT no treino, sede no clube...). Ao trocar de aba as duas artes se cruzam devagar e a câmera
## faz um zoom lento contínuo (Ken Burns). Mesmo fundo por baixo de tudo: nunca pisca preto.
const BG_OF := {"home": "menu_estadio", "player": "evolucao", "training": "ct", "match": "jogo", "club": "sede",
	"more": "noticias", "calendar": "sala_treinador", "news": "noticias", "achievements": "trofeus", "hof": "trofeus",
	"life": "casa_familia", "relationships": "vestiario", "social": "cidade", "transfers": "mercado", "finances": "contrato",
	"season": "premiacoes", "legacy": "final", "medical": "medico", "creation": "vestiario", "creator": "vestiario", "studio": "coletiva",
	"menu": "menu_estadio", "loading": "menu_estadio", "settings": "sede", "hugo": "sede", "missions": "sala_treinador"}
const BG_ALPHA := 0.26
var bg_layers: Array = []   # [atual, anterior]
var bg_key := ""

func _bg_layer() -> TextureRect:
	var st := TextureRect.new()
	st.set_anchors_preset(Control.PRESET_FULL_RECT)
	st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	st.modulate = Color(0.55, 0.45, 0.5, 0.0)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(st)
	return st

## Troca a arte de fundo para a da tela `name` (crossfade de 0,6 s).
func set_bg(name: String) -> void:
	var key: String = BG_OF.get(name, BG_OF.get(String(PARENT.get(name, "")), "menu_estadio"))
	if key == bg_key or bg_layers.size() < 2: return
	var first := bg_key == ""
	bg_key = key
	var cur: TextureRect = bg_layers[0]
	var nxt: TextureRect = bg_layers[1]
	bg_layers = [nxt, cur]
	nxt.texture = Assets.bg(key)
	move_child(nxt, cur.get_index())
	move_child(cur, nxt.get_index())   # a nova fica por cima da antiga
	var t := 0.0 if first or Motion.reduced() else 0.6
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(nxt, "modulate:a", BG_ALPHA, t)
	tw.tween_property(cur, "modulate:a", 0.0, t * 1.2)
	_ken_burns(nxt)

func _ken_burns(n: TextureRect) -> void:
	if n.has_meta("kb"):
		var old: Tween = n.get_meta("kb")
		if old and old.is_valid(): old.kill()
	n.pivot_offset = get_viewport_rect().size * Vector2(0.5, 0.42)
	n.scale = Vector2.ONE
	if Motion.reduced() or not SaveManager.settings.get("bg_fx", true): return
	var tw := n.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "scale", Vector2(1.09, 1.09), 26.0)
	tw.tween_property(n, "scale", Vector2.ONE, 26.0)
	n.set_meta("kb", tw)

## Bordas que esmaecem (v17.9): o conteúdo rolado some suavemente sob a barra superior e a
## navegação (em vez de um corte seco). Camada própria por cima da área das telas (fora de `host`,
## que deve ter só a tela atual), acompanhando o tamanho e a posição dela.
var _fades: Array = []
func _edge_fades() -> void:
	for top_edge in [true, false]:
		var g := Gradient.new()
		g.set_color(0, Color(0.03, 0.015, 0.02, 0.85))
		g.set_color(1, Color(0.03, 0.015, 0.02, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if top_edge else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top_edge else Vector2(0, 0)
		gt.width = 4
		gt.height = 32
		var r := TextureRect.new()
		r.texture = gt
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.name = "FadeTop" if top_edge else "FadeBottom"
		add_child(r)
		_fades.append(r)
	host.resized.connect(_place_fades)
	host.visibility_changed.connect(_place_fades)
	_place_fades.call_deferred()

func _place_fades() -> void:
	if _fades.size() < 2 or not is_instance_valid(host): return
	var at := host.global_position - global_position
	var top_r: TextureRect = _fades[0]
	var bot_r: TextureRect = _fades[1]
	var bars := top.visible
	top_r.visible = bars
	bot_r.visible = bars
	top_r.position = at
	top_r.size = Vector2(host.size.x, 26)
	bot_r.position = at + Vector2(0, host.size.y - 34)
	bot_r.size = Vector2(host.size.x, 34)

## Fundo: arte da tela bem escurecida + vinheta.
func _stadium_bg() -> void:
	bg_layers = [_bg_layer(), _bg_layer()]
	var vg := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.02, 0.01, 0.015, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.4)
	gt.fill_to = Vector2(1.15, 1.0)
	gt.width = 64
	gt.height = 128
	vg.texture = gt
	vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vg)

## Partículas de luz subindo devagar (refletores do estádio). 24 pontos: custo desprezível.
func _ambient_lights() -> void:
	if not SaveManager.settings.get("bg_fx", true): return
	var p := CPUParticles2D.new()
	p.amount = 24
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position = Vector2(360, 1320)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(380, 20)
	p.direction = Vector2(0, -1)
	p.spread = 12
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 60
	p.initial_velocity_max = 140
	# bokeh: pontos de luz desfocados (textura suave + soma de luz), não quadradinhos
	p.texture = Assets.tex("res://assets/fx/p/glow.webp")
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.2
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.3, 0.35, 0))
	g.add_point(0.3, Color(1, 0.45, 0.5, 0.55))
	g.set_color(g.get_point_count() - 1, Color(1, 0.9, 0.8, 0))   # v20.9: add_point reordena os pontos
	p.color_ramp = g
	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = am
	add_child(p)

func _ready() -> void:
	imm = ImmersiveMode.new(self)
	apply_ui_scale(false)
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var glow := TextureRect.new()
	glow.texture = _gradient()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stadium_bg()
	add_child(glow)
	Motion.stadium_beams(self)
	_ambient_lights()
	root_box = UI.vbox(0)
	root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root_box)
	top = PanelContainer.new()
	var tst := UI.sb(Color("#0f0608", 0.94), UI.RED, 0, 0, 14)
	tst.border_width_bottom = 3
	tst.shadow_color = Color(UI.RED, 0.35)
	tst.shadow_size = 12
	top.add_theme_stylebox_override("panel", tst)
	root_box.add_child(top)
	host = Control.new()
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.clip_contents = true
	root_box.add_child(host)
	var navp := PanelContainer.new()
	var nst := UI.sb(Color("#0f0608", 0.96), UI.RED, 0, 0, 6)
	nst.border_width_top = 2
	nst.shadow_color = Color(0, 0, 0, 0.6)
	nst.shadow_size = 14
	navp.add_theme_stylebox_override("panel", nst)
	root_box.add_child(navp)
	nav = UI.hbox(4)
	navp.add_child(nav)
	_build_nav()
	nav_ind = ColorRect.new()
	nav_ind.color = UI.RED
	nav_ind.size = Vector2(80, 5)
	nav_ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nav_ind)
	# halo do indicador (luz vermelha que acompanha a aba ativa)
	var halo := TextureRect.new()
	halo.texture = Assets.tex("res://assets/fx/p/glow.webp")
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	halo.offset_left = -26
	halo.offset_right = 26
	halo.offset_top = -16
	halo.offset_bottom = 16
	halo.modulate = Color(1, 0.25, 0.32, 0.8)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ham := CanvasItemMaterial.new()
	ham.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = ham
	nav_ind.add_child(halo)
	_edge_fades()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	_apply_safe_area()
	GameManager.state_changed.connect(_on_state)
	GameManager.toast_requested.connect(toast)
	GameManager.level_up.connect(_on_level)
	GameManager.life_moment.connect(_on_life_moment)
	get_tree().root.size_changed.connect(_apply_safe_area)
	if GameManager.has_career():
		enter_career()
	else:
		go("loading")
	# notificações: o plugin avisa quando o jogador toca numa notificação com o jogo aberto
	# (v22.2) com a ponte ativa o plugin é null: antes isto dava erro de script no Android
	var plg := LocalNotif.plugin()
	if plg != null and plg.has_signal("notification_opened"):
		plg.connect("notification_opened", func(t: String): NotifLinks.route(self, t))
	get_tree().create_timer(1.2).timeout.connect(_notif_return)
	# (v22.2) a abertura terminou bem depois de alguns segundos na tela: limpa a marca de inicialização
	get_tree().create_timer(6.0).timeout.connect(func(): CrashGuard.leave("boot"))
	get_tree().create_timer(2.5).timeout.connect(func():
		var n := CrashGuard.take_notice()
		if n != "": toast(n, "info"))

## Acessibilidade: tamanho do TEXTO (90% a 130%). Antes a opção ampliava a tela inteira e a
## largura útil caía de 720 para 553 px: tudo cortava do lado direito. Agora só a fonte muda;
## o layout continua com 720 px e os textos quebram linha onde precisam.
func apply_ui_scale(rebuild: bool = true) -> void:
	get_tree().root.content_scale_factor = 1.0
	var k := clampf(float(SaveManager.settings.get("ui_scale", 1.0)), 0.85, 1.3)
	UI.FS = int(round(UI.FS_BASE * k))
	if not rebuild: return
	theme = UI.theme()
	if current and current.has_method("refresh"): current.refresh()
	_build_top()

func _gradient() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.06, 0.12, 0.28))
	g.set_color(1, Color(0, 0, 0, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(1.1, 0.75)
	t.width = 64
	t.height = 128
	return t

## Respeita o entalhe/câmera e a barra de gestos do Android.
func _apply_safe_area() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0 or OS.get_name() != "Android": return
	var k := get_viewport_rect().size.y / float(win.y)
	root_box.offset_top = safe.position.y * k
	root_box.offset_bottom = -maxf(0, (win.y - safe.end.y) * k)

func _build_nav() -> void:
	for t in TABS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 112)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", UI.sb(Color(0, 0, 0, 0), Color.TRANSPARENT, 0, 12, 2))
		b.add_theme_stylebox_override("hover", UI.sb(Color(1, 1, 1, 0.04), Color.TRANSPARENT, 0, 12, 2))
		b.add_theme_stylebox_override("pressed", UI.sb(Color(1, 1, 1, 0.08), Color.TRANSPARENT, 0, 12, 2))
		var v := UI.vbox(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UI.tex(Assets.icon(t[2]), Vector2(0, 52))
		v.add_child(ic)
		var l := UI.label(t[1], 17, UI.MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		var dot := UI.badge("!", UI.GOLD)
		dot.visible = false
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.position = Vector2(-44, 6)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		b.add_child(dot)
		var id: String = t[0]
		b.pressed.connect(func():
			if not UI.tap_ok(): return
			AudioManager.sfx("click")
			go(id))
		nav.add_child(b)
		_nav_btns[id] = {"b": b, "l": l, "ic": ic, "dot": dot}

func _style_nav() -> void:
	var tab: String = current_name if _nav_btns.has(current_name) else String(PARENT.get(current_name, ""))
	if tab != _last_tab:
		_last_tab = tab
		_move_ind(tab)
		if _nav_btns.has(tab) and not Motion.reduced():
			var ic: Control = _nav_btns[tab].ic
			UI.when_ready(ic, func(): FX.punch(ic, 1.28, 0.42))
	for id in _nav_btns:
		var n: Dictionary = _nav_btns[id]
		var on: bool = id == tab
		n.l.add_theme_color_override("font_color", UI.RED if on else UI.MUTED)
		n.ic.modulate = Color.WHITE if on else Color(1, 1, 1, 0.55)
		n.b.add_theme_stylebox_override("normal", _nav_sel() if on else UI.sb(Color(0, 0, 0, 0), Color.TRANSPARENT, 0, 12, 2))
	if can_access_career_module():
		var s := GameManager.s
		_nav_btns.more.dot.visible = NewsSys.unread(s) > 0 or Studio.unread() > 0
		# novidades da Central Oficial: o selo do MAIS mostra quantas
		var su := Studio.unread()
		var dl: Label = _nav_btns.more.dot.get_child(0) if _nav_btns.more.dot.get_child_count() > 0 else null
		if dl: dl.text = str(su) if su > 0 else "!"
		_nav_btns.club.dot.visible = s.offers.size() > 0
		_nav_btns.match.dot.visible = GameManager.today().t == "PARTIDA" and not GameManager.today().done
		_nav_btns.training.dot.visible = s.cc.st == "offer"

## Atualiza os selos da navegação (ex.: depois de ler uma notícia da Central Oficial).
func refresh_nav_badges() -> void:
	if can_access_career_module(): _style_nav()

func _move_ind(tab: String) -> void:
	if not _nav_btns.has(tab) or nav_ind == null or not nav.get_parent().visible:
		if nav_ind: nav_ind.visible = false
		return
	nav_ind.visible = true
	var b: Button = _nav_btns[tab].b
	await get_tree().process_frame
	if not is_instance_valid(b): return
	var gp := b.global_position - global_position
	var target := Vector2(gp.x + b.size.x * 0.2, gp.y - 2)
	if nav_ind.position == Vector2.ZERO: nav_ind.position = target
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(nav_ind, "position", target, 0.3)
	tw.parallel().tween_property(nav_ind, "size:x", b.size.x * 0.6, 0.3)
	FX.punch(_nav_btns[tab].ic, 1.25)

## Aba ativa: pílula de vidro avermelhada com brilho (v16.2).
func _nav_sel() -> StyleBox:
	var g := UI.sb(Color(0.88, 0.16, 0.24, 0.16), Color(UI.RED, 0.55), 1, 16, 2)
	g.shadow_color = Color(UI.RED, 0.28)
	g.shadow_size = 10
	return GlassBox.make(g, 0.14)

# ---------- barra superior ----------
func _build_top() -> void:
	UI.clear(top)
	if not can_access_career_module(): return
	# v22.5 (HUB 2.0): barra do HUB (cabeçalho do jogador) ou barra compacta de contexto dos módulos
	if top_mode == "hub":
		_build_hub_top()
		return
	if top_mode == "ctx":
		_build_ctx_top()
		return
	var s := GameManager.s
	var h := UI.hbox(12)
	top.add_child(h)
	var face := UI.portrait(Assets.hero_face(s.hero, PlayerLogic.mood(s)), 84, UI.RED)
	face.gui_input.connect(_on_face_input)
	h.add_child(face)
	var v := UI.vbox(0)
	var nm := UI.hbox(8)
	nm.add_child(UI.disp(String(s.nick).to_upper(), 40, UI.WHITE))
	nm.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nm.add_child(UI.badge("#%d" % s.num, UI.RED))
	if s.get("captain", false): nm.add_child(UI.badge("C", UI.GOLD))
	nm.add_child(UI.badge("OVR %d" % PlayerLogic.ovr(s), UI.GOLD))
	v.add_child(nm)
	v.add_child(_club_row(s))
	v.add_child(UI.label(CalendarSys.date_str(s).to_upper(), UI.FS - 7, UI.GOLD, true))
	v.add_child(_xp_row(s))
	h.add_child(v)
	h.add_child(_bell_btn(s))
	var r := UI.vbox(4)
	r.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.custom_minimum_size.x = 170
	r.add_child(_money_lbl(s, 36))
	var eh := UI.hbox(6)
	eh.add_child(UI.tex(Assets.lib_icon("bateria"), Vector2(26, 26)))
	eh.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eh.add_child(UI.label("%d" % s.en, UI.FS - 6, UI.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT))
	r.add_child(eh)
	r.add_child(UI.bar(float(s.en), 100, UI.GREEN if int(s.en) >= 50 else (UI.GOLD if int(s.en) >= 30 else UI.RED), 10))
	h.add_child(r)

## Escudo + "clube · categoria" (corta com "..." se faltar espaço: a barra nunca cresce).
func _club_row(s: Dictionary, txt: String = "") -> HBoxContainer:
	var cl := UI.hbox(8)
	cl.add_child(UI.tex(Assets.crest(s.club), Vector2(28, 28)))
	cl.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var clt := UI.label(txt if txt != "" else "%s · %s" % [s.club, Data.stage(s.stage).tag], UI.FS - 7, UI.MUTED)
	clt.autowrap_mode = TextServer.AUTOWRAP_OFF
	clt.clip_text = true
	clt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	clt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clt.custom_minimum_size.x = 0
	cl.add_child(clt)
	return cl

## Nível + barra de XP (anima quando o XP sobe).
func _xp_row(s: Dictionary) -> HBoxContainer:
	var xr := UI.hbox(6)
	var xl := UI.label("NV %d" % int(s.lvl), 14, UI.BLUE, true)
	xl.autowrap_mode = TextServer.AUTOWRAP_OFF
	xl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	xr.add_child(xl)
	var xb := UI.bar(float(s.xp), float(int(s.lvl) * 100), UI.BLUE, 6)
	xb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xr.add_child(xb)
	var xp_now := float(s.xp) + float(s.lvl) * 1000.0
	if _last_xp >= 0 and xp_now > _last_xp and int(s.lvl) * 1000 <= int(_last_xp):
		var old := float(_last_xp) - float(s.lvl) * 1000.0
		xb.value = old
		UI.when_ready(xb, func(): xb.create_tween().tween_property(xb, "value", float(s.xp), 0.6).set_trans(Tween.TRANS_CUBIC))
	_last_xp = xp_now
	return xr

## Sino da central de notificações (com o número de pendências).
func _bell_btn(s: Dictionary) -> Button:
	var nitems := NotifySys.items(s)
	var badge_n := nitems.size() + NotifCenter.unread(s)   # pendências + notificações não lidas
	var bell := Button.new()
	bell.flat = true
	bell.focus_mode = Control.FOCUS_NONE
	bell.custom_minimum_size = Vector2(72, 72)
	bell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bi := UI.tex(Assets.tex("res://assets/icons/cal/sino.png"), Vector2(52, 52))
	bi.size = Vector2(52, 52)
	bi.position = Vector2(10, 10)
	bell.add_child(bi)
	if badge_n > 0:
		var cnt := UI.badge(str(badge_n) if badge_n < 100 else "99+", UI.RED)
		cnt.position = Vector2(42, 0)
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bell.add_child(cnt)
		if badge_n != _last_notif:
			UI.when_ready(bi, func():
				bi.pivot_offset = Vector2(28, 6)
				var tw := bi.create_tween()
				for a in [18, -16, 12, -8, 0]:
					tw.tween_property(bi, "rotation_degrees", float(a), 0.07))
	_last_notif = badge_n
	UI.press_fx(bell)
	bell.pressed.connect(func(): show_notifications())
	return bell

## Saldo (anima a diferença quando o dinheiro muda).
func _money_lbl(s: Dictionary, fsize: int) -> Label:
	var money := UI.disp(FinanceSys.fmt(float(s.money)), fsize, UI.GREEN if float(s.money) >= 0 else UI.RED, HORIZONTAL_ALIGNMENT_RIGHT)
	var m_new := float(s.money)
	if _last_money != null and absf(float(_last_money) - m_new) >= 1.0:
		var m_old := float(_last_money)
		var tw := money.create_tween()
		tw.tween_method(func(x: float): money.text = FinanceSys.fmt(x), m_old, m_new, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var delta := m_new - m_old
		UI.when_ready(money, func():
			FX.punch(money, 1.15)
			# o valor que entrou/saiu sobe junto do saldo
			var at := money.global_position - global_position + Vector2(money.size.x - 120, money.size.y + 6)
			FX.float_text(overlay, ("+" if delta > 0 else "−") + FinanceSys.fmt(absf(delta)), at, UI.GREEN if delta > 0 else Color("#ff6a78"), 24)
			if delta >= 1000: AudioManager.sfx("cash")
			if delta >= 5000: Motion.burst(overlay, at + Vector2(60, 0), UI.GOLD, 10))
	_last_money = m_new
	return money

## HUB 2.0: cabeçalho do jogador no INÍCIO (avatar, nome, número, posição, idade, clube, OVR,
## energia, saldo e notificações). Dados reais do save; toque no rosto abre o JOGADOR.
func _build_hub_top() -> void:
	var s := GameManager.s
	var h := UI.hbox(10)
	top.add_child(h)
	var face := UI.portrait(Assets.hero_face(s.hero, PlayerLogic.mood(s)), 92, UI.RED)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.gui_input.connect(_on_face_input)
	h.add_child(face)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := UI.hbox(6)
	var nl := UI.disp(String(s.nick).to_upper(), 36, UI.WHITE)
	nl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.add_child(nl)
	nm.add_child(UI.badge("#%d" % s.num, UI.RED))
	if s.get("captain", false): nm.add_child(UI.badge("C", UI.GOLD))
	v.add_child(nm)
	var pl := UI.label("%s · %d ANOS" % [String(s.pos).to_upper(), int(s.age)], UI.FS - 8, UI.GOLD, true)
	pl.autowrap_mode = TextServer.AUTOWRAP_OFF
	pl.clip_text = true
	pl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(pl)
	v.add_child(_club_row(s))
	v.add_child(_xp_row(s))
	h.add_child(v)
	h.add_child(HubKit.ovr_box(PlayerLogic.ovr(s), 80))
	var r := UI.vbox(2)
	r.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.custom_minimum_size.x = 150
	var mr := UI.hbox(0)
	mr.add_child(_bell_btn(s))
	var ml := _money_lbl(s, 30)
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mr.add_child(ml)
	r.add_child(mr)
	r.add_child(HubKit.energy(int(s.en), 150))
	h.add_child(r)

## HUB 2.0: barra compacta dos módulos (VOLTAR discreto, nome do módulo e o essencial do jogador).
func _build_ctx_top() -> void:
	var s := GameManager.s
	var h := UI.hbox(12)
	top.add_child(h)
	h.add_child(HubKit.back_pill(func(): _back()))
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t: Array = ImmersiveMode.TITLES.get(current_name, [current_name.to_upper(), ""])
	var tl := UI.disp(String(t[0]), 34, UI.WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(tl)
	var sub := CalendarSys.date_str(s).to_upper()
	if String(t[1]) != "": sub = String(t[1]).to_upper() + "  ·  " + sub
	var sl := UI.label(sub, 15, UI.GOLD, true)
	sl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sl.clip_text = true
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(sl)
	h.add_child(v)
	var face := UI.portrait(Assets.hero_face(s.hero, PlayerLogic.mood(s)), 64, UI.RED)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.gui_input.connect(_on_face_input)
	h.add_child(face)
	var r := UI.vbox(4)
	r.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.custom_minimum_size.x = 118
	var ob := UI.badge("OVR %d" % PlayerLogic.ovr(s), UI.GOLD)
	ob.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.add_child(ob)
	r.add_child(HubKit.energy(int(s.en), 118))
	h.add_child(r)

## Casamento e nascimento: momento especial com confete (depois do que estiver na tela).
func _on_life_moment(r: Dictionary) -> void:
	# v26.4: com a partida rolando (ou na cena de fim de jogo), o momento espera: nada abre por cima
	await _wait_match_over()
	# v20.8: convite, discussão e afins têm cena própria (e já mandaram a notificação deles)
	if r.has("scene"):
		await get_tree().create_timer(0.4).timeout
		await _wait_match_over()
		if not can_access_career_module(): return
		await LifeScene.run(overlay, String(r.scene), r.get("sd", {}))
		await _wait_match_over()   # a cena começou antes do jogo: o aviso dela espera o apito final
		if not can_access_career_module(): return
		result(r)
		return
	if GameManager.has_career():
		NotifCenter.push(GameManager.s, "familia", "MOMENTO EM FAMÍLIA!", String(r.get("title", "Um momento especial na sua vida pessoal.")), "life:familia",
			"life:%d:%d:%s" % [int(GameManager.s.seas), int(GameManager.s.day), String(r.get("title", "")).left(30)], true)
	await get_tree().create_timer(0.6).timeout
	await _wait_match_over()
	if not can_access_career_module(): return
	FX.confetti(overlay, Vector2(size.x / 2, size.y * 0.35), 90, [UI.GOLD, Color("#ff5f7a"), Color.WHITE])
	AudioManager.sfx("level")
	result(r)

## v26.4: espera a partida em andamento acabar (e a cena de fim de jogo sumir).
func _wait_match_over() -> void:
	while is_inside_tree() and ((current_name == "match" and GameManager.match_session != null) or overlay.get_node_or_null("EndScene") != null):
		await get_tree().create_timer(0.5).timeout

func _on_level(l: int) -> void:
	if current_name == "match" and GameManager.match_session: return
	AudioManager.sfx("level")
	FX.level_up(overlay, Assets.hero_face(GameManager.s.hero, "comemorando"), l)

## Virada de dia: faixa com a nova data.
func day_banner() -> void:
	if not GameManager.has_career(): return
	var s := GameManager.s
	var e := GameManager.today()
	FX.day_flip(overlay, s, maxi(0, int(s.day) - 1), int(s.day), CalendarSys.label(e), CalendarSys.COLOR.get(e.t, UI.RED))

func _on_face_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		go("player")

func _check_card_tier() -> bool:
	if not GameManager.has_career(): return false
	var s := GameManager.s
	var ti := PlayerCard.tier_index(PlayerLogic.base_ovr(s))
	if not s.has("card_tier"):
		s.card_tier = ti
	elif ti > int(s.card_tier):
		s.card_tier = ti
		if current_name != "match" or GameManager.match_session == null:
			FX.card_reveal(overlay, s)
			NewsSys.add(s, "%s ganha card %s!" % [s.n, PlayerCard.TIER_NAME[PlayerCard.TIERS[ti]]], "premio")
			return true
	elif ti < int(s.card_tier):
		s.card_tier = ti
	return false

## EVOLUÇÃO! quando o OVR sobe (atributos que subiram desde a última vez). Não interrompe partida;
## na tela do jogador (distribuindo pontos) vira só um "+1 OVR" discreto.
func _check_evolution(card_shown: bool) -> void:
	if not can_access_career_module(): return
	var s := GameManager.s
	var o := PlayerLogic.base_ovr(s)
	if not s.has("ovr_seen"):
		s.ovr_seen = o
		s.attr_seen = (s.a as Dictionary).duplicate()
		return
	if o == int(s.ovr_seen): return
	var old := int(s.ovr_seen)
	var d := {}
	for k in s.a:
		var dv := int(s.a[k]) - int((s.attr_seen as Dictionary).get(k, s.a[k]))
		if dv > 0: d[k] = dv
	s.ovr_seen = o
	s.attr_seen = (s.a as Dictionary).duplicate()
	if o < old or card_shown: return
	if current_name == "match" and GameManager.match_session: return
	if current_name == "player":
		FX.float_text(overlay, "+%d OVR" % (o - old), Vector2(size.x / 2, size.y * 0.3), UI.GREEN, 46)
		return
	FX.evolution(overlay, s, old, o, d)

func _on_state() -> void:
	_check_evolution(_check_card_tier())
	_build_top()
	_style_nav()

# ---------- navegação (ÚNICA porta de entrada para qualquer tela) ----------
## A carreira só fica acessível depois de entrar por um fluxo oficial.
func can_access_career_module() -> bool:
	return has_active_career and GameManager.has_career()

static func is_career_module(name: String) -> bool:
	return SCREENS.has(name) and not name in OUT_OF_CAREER

## Entrada oficial na carreira (CONTINUAR, CARREGAR ou fim da criação). Os dados já devem estar
## carregados em GameManager. Chamadas repetidas (toque duplo) são ignoradas.
## v27.1: `target` = tela da carreira onde a entrada termina (o INÍCIO por padrão). Os botões do menu
## que levam a um módulo (COMPETIÇÕES, MERCADO, SOCIAL, PERSONALIZAR, Avisos) entram direto nele, em
## vez de passar pelo INÍCIO e só depois tentar abrir o módulo (o jogador ficava preso no INÍCIO).
func enter_career(target := "home") -> bool:
	if not GameManager.has_career(): return false
	if has_active_career and is_career_module(current_name): return false
	if is_navigating: return false
	if not is_career_module(target): target = "home"
	has_active_career = true
	if go(target):
		# v19.0: aviso tocado com o jogo fechado -> abre o destino depois da entrada oficial
		if has_meta("notif_pending"):
			var t := String(get_meta("notif_pending"))
			remove_meta("notif_pending")
			get_tree().create_timer(0.6).timeout.connect(func(): if is_instance_valid(self) and GameManager.has_career(): NotifLinks.route(self, t))
		return true
	has_active_career = false
	return false

## Saída oficial: salva, fecha a carreira e volta ao menu principal.
func exit_to_menu() -> void:
	is_navigating = false   # sair para o menu tem prioridade sobre uma transição em andamento
	go("menu")

## Troca de tela. Retorna false (e NÃO troca nada) quando o pedido é recusado:
## - outra transição em andamento (toque duplo / toques rápidos);
## - módulo da carreira pedido sem carreira ativa (ex.: atalhos do menu principal).
const LOADING_3D := "res://scenes/loading/loading_screen_3d.tscn"

## v23.1: qual tela de carregamento abrir ("3d" = a nova; "classico" = a de antes).
func loading_scene() -> String:
	var st: Variant = SaveManager.settings
	var mode := String(st.get("loading", "3d")) if st is Dictionary else "3d"
	if mode == "classico" or not ResourceLoader.exists(LOADING_3D): return SCREENS["loading"]
	return LOADING_3D

const MENU_3D := "res://scenes/menu/menu_3d.tscn"

## v23.2: qual menu principal abrir ("novo" = o da referência com o jogador 3D; "classico" = o de antes).
func menu_scene() -> String:
	var st: Variant = SaveManager.settings
	var mode := String(st.get("menu", "novo")) if st is Dictionary else "novo"
	if mode == "classico" or not ResourceLoader.exists(MENU_3D): return SCREENS["menu"]
	return MENU_3D

func go(name: String) -> bool:
	if not SCREENS.has(name): return false
	if _building:
		# a tela que está sendo montada pediu outra (ex.: cerimônia sem temporada): redireciona
		_redirect = name
		return true
	if is_navigating: return false
	if live_match_lock(name): return false
	# v22.2: depois que a tela anterior sair, solta as texturas que ninguém mais usa
	# (não ao sair do carregamento: ali tudo acabou de ser pré-carregado para as próximas telas)
	if not current_name in ["", "loading"]: get_tree().create_timer(0.6).timeout.connect(Assets.trim)
	if name == "menu":
		# o menu principal é a tela de entrada: nenhuma carreira fica aberta "por baixo" dele
		has_active_career = false
		if GameManager.has_career(): GameManager.close_career()
	if is_career_module(name) and not can_access_career_module():
		if current != null and is_instance_valid(current): return false
		name = "menu"
	var bars := not name in ["menu", "creation", "creator", "loading"] and can_access_career_module()
	if name == "loading":
		# v23.1: tela de carregamento 3D (a anterior volta pelas Configurações ou depois de uma queda)
		_packed[name] = load(loading_scene())
	elif name == "menu":
		_packed[name] = load(menu_scene())
	elif not _packed.has(name):
		_packed[name] = load(SCREENS[name])
	var scr: Control = _packed[name].instantiate()
	scr.set("main", self)
	scr.modulate.a = 0.0
	_building = true
	_redirect = ""
	host.add_child(scr)
	_building = false
	if _redirect != "" and _redirect != name:
		var r := _redirect
		_redirect = ""
		host.remove_child(scr)
		scr.queue_free()
		return go(r)
	_redirect = ""
	is_navigating = true
	_nav_token += 1
	var token := _nav_token
	get_tree().create_timer(NAV_TIME, true).timeout.connect(func():
		if token == _nav_token: is_navigating = false)
	# v22.5: o modo imersivo decide o que fica em volta da tela (na CLÁSSICA: tudo, como antes)
	var restore_y := imm.on_go(current_name, name, current)
	var lay := imm.layout(name, bars)
	_apply_layout(lay)
	# direção pela ordem das abas: ir para a direita entra pela direita; voltar entra pela esquerda
	var dir := _nav_dir(current_name, name)
	scr.position.x = (12.0 if Motion.reduced() else 56.0) * dir
	var old := current
	if old and is_instance_valid(old): AudioManager.sfx("whoosh")
	current = scr
	current_name = name
	current_game_state = STATE_OF.get(name, "CAREER")
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# crossfade: a nova entra enquanto a antiga sai (o brilho nunca cai = sem piscar escuro)
	tw.tween_property(scr, "modulate:a", 1.0, 0.2)
	tw.tween_property(scr, "position:x", 0.0, 0.24).set_trans(Tween.TRANS_CUBIC)
	# garante a tela no lugar ao fim da transição (independente de outros efeitos)
	var sw: WeakRef = weakref(scr)
	get_tree().create_timer(0.27).timeout.connect(func():
		var x: Control = sw.get_ref()
		if x and x == current: x.position = Vector2.ZERO)
	if old and is_instance_valid(old):
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_block_input(old)
		tw.tween_property(old, "modulate:a", 0.0, 0.16)
		tw.tween_property(old, "position:x", (-12.0 if Motion.reduced() else -56.0) * dir, 0.2)
		tw.chain().tween_callback(old.queue_free)
	if bars: _on_state()
	ImmersiveMode.restore_scroll(scr, restore_y)
	set_bg(name)
	AudioManager.set_context("menu" if not bars else ("partida" if name == "match" and GameManager.match_session else "carreira"))
	_maybe_hugo(name)
	return true

## v22.5: mostra/esconde a barra de cima e a navegação conforme o modo imersivo (com fade ao surgir)
## e aplica a tela cheia do sistema no Android (só se a opção pedir).
func _apply_layout(lay: Dictionary) -> void:
	var navp: Control = nav.get_parent()
	var tshow: bool = String(lay.top) != "none"
	var nshow: bool = bool(lay.nav)
	var appear := [tshow and not top.visible, nshow and not navp.visible]
	top_mode = String(lay.top)
	top.visible = tshow
	navp.visible = nshow
	if nav_ind: nav_ind.visible = nshow
	_place_fades.call_deferred()
	for i in 2:
		if appear[i]:
			# as barras surgem com a tela, sem "pular" na frente dela
			var bar: Control = [top, navp][i]
			bar.modulate.a = 0.0
			bar.create_tween().tween_property(bar, "modulate:a", 1.0, 0.2)
	imm.profile = String(lay.profile)
	ImmersiveMode.apply_system_bars(imm.profile)

## v22.5: a tela atual mudou de estado (ex.: a partida começou ou acabou): refaz o que fica em volta.
func relayout() -> void:
	if current_name == "" or imm == null: return
	var bars := not current_name in ImmersiveMode.NO_BARS and can_access_career_module()
	var lay := imm.layout(current_name, bars)
	if String(lay.top) == top_mode and bool(lay.nav) == nav.get_parent().visible: return
	_apply_layout(lay)
	if bars: _on_state()

## +1: a tela nova vem da direita (aba à direita ou tela "filha"); -1: vem da esquerda (voltar).
func _nav_dir(from: String, to: String) -> float:
	var order: Array = TABS.map(func(t): return String(t[0]))
	var rf: String = from if from in order else String(PARENT.get(from, ""))
	var rt: String = to if to in order else String(PARENT.get(to, ""))
	var a := order.find(rf)
	var b := order.find(rt)
	if a >= 0 and b >= 0 and a != b: return 1.0 if b > a else -1.0
	if a >= 0 and a == b: return -1.0 if to == rt else 1.0
	return 1.0

## Partida ao vivo em andamento: não se sai dela no meio (o jogo não pode ficar "pela metade").
## Tocar outra aba abre uma pausa: continuar jogando ou simular o resto da partida.
func live_match_lock(name: String) -> bool:
	if GameManager.match_session == null or current_name != "match" or name == "match": return false
	if current and bool(current.get("_lance_open")): return true   # v25.0: lance em andamento: nada de sair
	if not modal_open:
		modal("Partida em andamento", "O jogo ainda não acabou. Termine a partida ou simule o resto para sair.", [
			{"t": "CONTINUAR A PARTIDA"},
			{"t": "SIMULAR O RESTO", "style": "ghost", "cb": func():
				if current and current.has_method("sim_rest_and_finish"): current.sim_rest_and_finish()}],
			Assets.npc("ref", "apito"), {}, UI.GOLD)
	return true

## A tela que está saindo não recebe mais nenhum toque (nem seus botões) durante o fade.
func _block_input(n: Node) -> void:
	n.set_process_input(false)
	if n is BaseButton: (n as BaseButton).disabled = true
	for c in n.get_children(): _block_input(c)

func show_menu() -> void:
	exit_to_menu()

func refresh_current() -> void:
	if current and current.has_method("refresh"):
		current.refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		# saiu do jogo: agenda os lembretes de retorno (com o estado real da carreira)
		if GameManager.has_career(): NotifScheduler.commit(GameManager.s)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_notif_return()

## Voltou ao jogo: cancela os lembretes pendentes e abre o destino da notificação tocada.
func _notif_return() -> void:
	NotifScheduler.on_return()
	if GameManager.has_career(): sync_studio_notifs()
	var t := LocalNotif.consume_target()
	if t != "": NotifLinks.route(self, t)

## Novidades oficiais ainda não lidas entram na central (uma vez por publicação).
func sync_studio_notifs() -> void:
	for it in Studio.items():
		if not Studio.is_read(String(it.id)):
			NotifCenter.push(GameManager.s, "atualizacoes", "HUGO GAME STUDIO", String(it.get("title", "Novidade no Rumo ao Estrelato")), "studio", "studio:" + String(it.id))

## Apresentação com contexto antes de pedir a permissão (uma vez; "agora não" é respeitado).
func maybe_ask_notifications() -> void:
	var n := NotifPrefs.data()
	if bool(n.asked) or bool(n.denied) or modal_open: return
	n.asked = true
	NotifPrefs.save()
	modal("FIQUE POR DENTRO DA SUA CARREIRA!", "Receba avisos sobre partidas, eventos, evolução e novidades do Rumo ao Estrelato.\n\n[color=#c9a9b0]Você escolhe as categorias e o horário silencioso em Configurações > Notificações.[/color]", [
		{"t": "ATIVAR NOTIFICAÇÕES", "style": "gold", "cb": func():
			NotifPrefs.set_enabled(true)
			if LocalNotif.available():
				LocalNotif.request_permission(func(ok: bool):
					NotifPrefs.data().denied = not ok
					NotifPrefs.save()
					toast("Notificações ativadas!" if ok else "Tudo bem. Dá para ativar depois em Configurações.", "ok" if ok else "info"))
			else:
				toast("Avisos ativados na Central do jogo.", "ok")},
		{"t": "AGORA NÃO", "style": "ghost", "cb": func():
			NotifPrefs.data().denied = true
			NotifPrefs.save()}], Assets.tex("res://assets/icons/cal/sino.png"), {}, UI.GOLD)

func _back() -> void:
	# transição de transmissão em andamento: a tela de baixo está trocando, nada de voltar agora
	if overlay.get_children().any(func(c): return c.name.begins_with("Stinger") and not c.is_queued_for_deletion()): return
	if modal_open:
		close_modal()
		return
	# v22.5: minigame, lance 3D ou cena da partida aberta por cima: o VOLTAR não troca a tela de baixo
	if imm and imm.activity_open(): return
	if current_name == "match" and GameManager.match_session:
		# HUB 2.0: o VOLTAR do Android na partida abre a pausa (continuar, configurações, sair)
		if ImmersiveMode.enabled() and current and current.has_method("pause_menu"): current.pause_menu()
		return
	if ImmersiveMode.enabled() and can_access_career_module() and current_name != "home" and SCREENS.has(current_name) and not current_name in ImmersiveMode.NO_BARS:
		# HUB 2.0: volta para a tela de origem (ou para o HUB)
		go(imm.back_target(current_name))
		return
	if not can_access_career_module() and current_name != "menu": go("menu")
	elif PARENT.has(current_name): go(PARENT[current_name])
	elif current_name in ["player", "training", "match", "club", "more"]: go("home")
	elif current_name == "creator" and bool(get_meta("creator_edit", false)):
		remove_meta("creator_edit")   # v26.5: voltar da edição de aparência volta para JOGADOR, sem salvar
		go("player")
	elif current_name in ["creation", "creator"]: go("menu")
	elif current_name == "home":
		modal("Sair do jogo?", "Sua carreira está salva automaticamente.", [
			{"t": "SAIR", "cb": _quit},
			{"t": "CONTINUAR JOGANDO", "style": "ghost"}])

func _quit() -> void:
	GameManager.save_now()
	get_tree().quit()

# ---------- modais ----------
var _modal_layer: Control

## buttons: [{t, cb, style}] — qualquer botão fecha o modal antes de chamar cb.
func modal(title: String, body: String, buttons: Array = [], img: Texture2D = null, fx: Dictionary = {}, accent: Color = UI.RED) -> void:
	close_modal()
	modal_open = true
	_modal_layer = Control.new()
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(_modal_layer)
	# vidro fosco: a tela por trás fica desfocada e escura (v16.4)
	Motion.backdrop(_modal_layer, 0.55)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(center)
	var c := UI.card(accent, Color("#150a0d"))
	var cst: GlassBox = c.get_theme_stylebox("panel")
	cst.flat.shadow_color = Color(accent, 0.35)
	cst.flat.shadow_size = 24
	cst.flat.shadow_offset = Vector2(0, 8)
	c.custom_minimum_size = Vector2(640, 0)
	center.add_child(c)
	var msc := ScrollContainer.new()
	msc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c.add_child(msc)
	var v := UI.vbox(14)
	v.custom_minimum_size.x = 600
	msc.add_child(v)
	UI.when_ready(v, func():
		msc.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, get_viewport_rect().size.y * 0.8))
	# faixa de título: degradê da cor do tema, barra de destaque e título em fonte de destaque
	v.add_child(_modal_band(title, accent))
	var h := UI.hbox(16)
	if img: h.add_child(UI.portrait(img, 120, accent))
	var tv := UI.vbox(8)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bl := UI.rich(body, UI.FS - 1)
	tv.add_child(bl)
	h.add_child(tv)
	v.add_child(h)
	# o texto "é falado": aparece em sequência, como diálogo de jogo (rápido: ~90 letras/s)
	if not Motion.reduced() and body.length() > 12:
		bl.visible_ratio = 0.0
		var tt := clampf(body.length() / 90.0, 0.25, 1.2)
		bl.create_tween().tween_property(bl, "visible_ratio", 1.0, tt).set_delay(0.12)
	if not fx.is_empty():
		var row := UI.fx_row(fx)
		v.add_child(row)
		var k := 0
		for chip in row.get_children():
			FX.pop_in(chip, 0.18 + 0.09 * k)
			k += 1
	if buttons.is_empty(): buttons = [{"t": "CONTINUAR"}]
	var div := ColorRect.new()
	div.color = Color(1, 1, 1, 0.08)
	div.custom_minimum_size = Vector2(0, 2)
	v.add_child(div)
	for b in buttons:
		var cb: Callable = b.get("cb", Callable())
		var press := func():
			close_modal()
			if cb.is_valid():
				cb.call()
		if b.get("style", "") == "row":
			v.add_child(UI.nav_row(b.t, b.get("d", ""), press, b.get("c", UI.GOLD), b.get("icon", null)))
		else:
			v.add_child(UI.button(b.t, press, b.get("style", "primary")))
	_modal_layer.modulate.a = 0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_modal_layer, "modulate:a", 1.0, 0.15)
	Motion.shine_once(c, 0.18, 18.0)
	UI.when_ready(c, func():
		c.pivot_offset = c.size / 2
		c.scale = Vector2(0.92, 0.92)
		var y0 := c.position.y
		c.position.y = y0 + 60
		var t2 := c.create_tween().set_parallel(true)
		t2.tween_property(c, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t2.tween_property(c, "position:y", y0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))

func _modal_band(title: String, accent: Color) -> Control:
	var band := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(accent, 0.16)
	st.border_color = accent
	st.border_width_left = 6
	st.set_corner_radius_all(10)
	st.content_margin_left = 18
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 4
	band.add_theme_stylebox_override("panel", GlassBox.make(st, 0.14))
	var tl := UI.disp(title, 40, UI.WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	band.add_child(tl)
	return band

func close_modal() -> void:
	if _modal_layer and is_instance_valid(_modal_layer):
		var ml := _modal_layer
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c in ml.get_children():
			if c is Control: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := ml.create_tween()
		tw.tween_property(ml, "modulate:a", 0.0, 0.12)
		tw.tween_callback(ml.queue_free)
	_modal_layer = null
	modal_open = false

## Mostra o resultado de uma ação: título, texto, rosto do jogador e consequências.
func result(r: Dictionary, then: Callable = Callable()) -> void:
	if r.is_empty(): return
	var s := GameManager.s
	var img: Texture2D = Assets.hero_face(s.hero, r.get("expr", "neutro")) if GameManager.has_career() else null
	if String(r.get("girl", "")) != "":
		# resultado com ela: a expressão dela conta a história
		var ex: String = {"comemorando": "apaixonada", "feliz": "feliz", "triste": "triste", "pensativo": "normal"}.get(String(r.get("expr", "")), "normal")
		img = Assets.girl(String(r.girl), ex)
	elif String(r.get("icon", "")) != "":
		img = Assets.life_icon(String(r.icon))
	var btn := {"t": "CONTINUAR", "cb": then} if then.is_valid() else {"t": "CONTINUAR"}
	modal(r.get("title", ""), r.get("text", ""), [btn], img, r.get("fx", {}), UI.GOLD if r.get("blocked", false) else UI.RED)
	AudioManager.sfx(String(r.get("sfx", "bad" if r.get("blocked", false) else "ok")))   # v26.2: a tela que chama pode trocar o som (treino: ganho x sem ganho)
	if r.has("pop"): _result_pop(String(r.pop))

## v26.2: "+1 FIN" sobe do centro do resultado do treino, com um anel verde (sem o anel com movimento reduzido)
func _result_pop(t: String) -> void:
	var c := Vector2(overlay.size.x / 2, overlay.size.y * 0.42)
	get_tree().create_timer(0.15).timeout.connect(func():
		if not is_instance_valid(overlay): return
		FX.float_text(overlay, t, c, UI.GREEN, 46)
		if not Motion.reduced(): Motion.ring(overlay, c, UI.GREEN, 240, 0.5))

# ---------- avisos (toasts) ----------
func toast(t: String, kind: String = "info") -> void:
	if kind == "ach" and t.begins_with("CONQUISTA: "):
		# várias conquistas de uma vez (ex.: estreia) entram em fila, uma de cada vez
		_ach_queue.append(t.trim_prefix("CONQUISTA: "))
		if not _ach_busy: _next_ach()
		return
	if kind == "level": return   # a tela de nível já celebra
	if _toasts.size() >= 3: _toasts.pop_front()
	_toasts.append([t, kind])
	if not _toast_busy: _next_toast()

var _ach_queue: Array = []
var _ach_busy := false

func _next_ach() -> void:
	if _ach_queue.is_empty():
		_ach_busy = false
		return
	_ach_busy = true
	var nm: String = _ach_queue.pop_front()
	var hold := 2.0 if _ach_queue.is_empty() else 1.3
	AudioManager.sfx("level")
	FX.achievement(overlay, nm, hold)
	get_tree().create_timer(0.45 + hold + 0.32).timeout.connect(_next_ach)

const TOAST_ICON := {"level": "setas_cima", "ach": "selo_taca", "ok": "selo_estrela", "proposta": "troca",
	"coach": "alvo", "info": "jornal1", "notify": "jornal1"}

## Aviso (v17.9): ícone do tipo num quadrado colorido, barra de destaque à esquerda, texto e uma
## barra de tempo que esvazia enquanto o aviso está na tela. Entra de cima com mola e sai subindo.
func _next_toast() -> void:
	if _toasts.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var it: Array = _toasts.pop_front()
	var col: Color = {"level": UI.GOLD, "ach": UI.GOLD, "ok": UI.GREEN, "proposta": UI.BLUE, "coach": UI.GOLD}.get(it[1], UI.RED)
	var p := UI.card(col, Color("#1a0c10"))
	var pst: GlassBox = p.get_theme_stylebox("panel")
	pst.flat.border_width_left = 8
	pst.flat.shadow_color = Color(col, 0.35)
	pst.flat.shadow_size = 16
	p.custom_minimum_size = Vector2(660, 0)
	var v := UI.vbox(8)
	var h := UI.hbox(14)
	var ib := PanelContainer.new()
	ib.add_theme_stylebox_override("panel", UI.sb(Color(col, 0.18), Color(col, 0.6), 1, 12, 6))
	ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib.add_child(UI.tex(Assets.lib_icon(String(TOAST_ICON.get(it[1], "raio"))), Vector2(44, 44)))
	h.add_child(ib)
	var tl := UI.label(it[0], UI.FS - 2, UI.WHITE, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.custom_minimum_size.x = 520
	h.add_child(tl)
	v.add_child(h)
	var tbar := ColorRect.new()
	tbar.color = Color(col, 0.85)
	tbar.custom_minimum_size = Vector2(0, 4)
	v.add_child(tbar)
	p.add_child(v)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in p.find_children("*", "Control", true, false): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(p)
	p.reset_size()
	p.position = Vector2(30, -140)
	AudioManager.sfx("notify" if it[1] != "level" else "level")
	var tw := create_tween()
	tw.tween_property(p, "position:y", 150.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.punch(ib, 1.25, 0.35)
	Motion.shine_once(p, 0.2, 18.0)
	if it[1] in ["ach", "level", "ok"]:
		tw.tween_callback(func(): FX.sparkle(overlay, Vector2(size.x / 2, 190), col))
	# barra de tempo esvaziando (da direita para a esquerda)
	var wt: WeakRef = weakref(tbar)
	tw.tween_method(func(k: float):
		var b: ColorRect = wt.get_ref()
		if b: b.scale.x = k, 1.0, 0.0, 1.8)
	# referência fraca: se o aviso for removido antes (troca de tela/limpeza), a fila continua sem erro
	var wr: WeakRef = weakref(p)
	tw.tween_method(func(a: float):
		var n: Control = wr.get_ref()
		if n:
			n.modulate.a = a
			n.position.y = 150.0 - (1.0 - a) * 40.0, 1.0, 0.0, 0.25)
	tw.tween_callback(func():
		var n: Control = wr.get_ref()
		if n: n.queue_free()
		_next_toast())

# ---------- Hugo (guia contextual) ----------
func _maybe_hugo(name: String) -> void:
	var st: Dictionary = SaveManager.settings
	if not st.hugo_tips or not TUTORIAL.has(name): return
	var id: String = TUTORIAL[name]
	if st.hugo_seen.get(id, false): return
	if name != "creation" and is_career_module(name) and not can_access_career_module(): return
	await get_tree().create_timer(0.35).timeout
	if current_name != name or modal_open: return
	hugo_tutorial(id)

## Dica contextual de uma parte da tela (ex.: aba da VIDA). Mostra uma vez só, se as dicas estiverem ligadas.
func hugo_once(id: String, screen: String) -> void:
	var st: Dictionary = SaveManager.settings
	if not st.hugo_tips or st.hugo_seen.get(id, false) or Data.hugo_tutorial(id).is_empty(): return
	await get_tree().create_timer(0.35).timeout
	if current_name != screen or modal_open or is_navigating: return
	hugo_tutorial(id)

func hugo_tutorial(id: String, page: int = 0) -> void:
	var t := Data.hugo_tutorial(id)
	if t.is_empty(): return
	var nick: String = String(GameManager.s.get("nick", "craque")) if GameManager.has_career() else "craque"
	var pages: Array = t.pages
	var txt := String(pages[page]).replace("{n}", nick)
	var last := page >= pages.size() - 1
	var btns := []
	if last:
		btns.append({"t": "ENTENDI!", "cb": func(): _hugo_done(id)})
	else:
		btns.append({"t": "PRÓXIMO (%d/%d)" % [page + 1, pages.size()], "cb": func(): hugo_tutorial(id, page + 1)})
		btns.append({"t": "PULAR", "style": "ghost", "cb": func(): _hugo_done(id)})
	modal("HUGO · " + String(t.title).to_upper(), txt, btns, Assets.hugo(t.get("expr", "feliz")), {}, UI.GOLD)

func _hugo_done(id: String) -> void:
	SaveManager.settings.hugo_seen[id] = true
	SaveManager.save_settings()
