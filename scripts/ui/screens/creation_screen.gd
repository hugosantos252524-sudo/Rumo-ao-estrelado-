class_name CreationScreen
extends Screen
## v22.9: tela clássica (reserva). A NOVA CARREIRA abre o editor novo (creator_screen.gd); esta volta
## por Configurações > Criador de jogador > CLÁSSICO. As duas criam a carreira por start_career().
## Criação: só os 5 heróis pré-selecionados. Aparência é fixa (sem editor de aparência).
## Uma única tela com rolagem (sem paginação 1/3, 2/3).

var hero := "M01"
var nome := ""
var apelido := ""
var pos := "Atacante"
var num := 9
var pe := "Destro"
var sty := "Finalizador"
var pers := "competitivo"
var diff := "normal"

func _ready() -> void:
	_pick(hero, false)
	super._ready()

func _pick(id: String, rebuild: bool = true) -> void:
	var h := Data.hero(id)
	hero = id
	nome = h.nome
	apelido = h.apelido
	pos = h.posicao
	num = int(h.numero)
	pe = h.pe
	sty = h.estilo
	pers = h.personalidade
	if rebuild: refresh()

func build() -> void:
	header("CRIE SEU JOGADOR", "Escolha um dos 5 heróis. A aparência é a do herói.")
	# carrossel de heróis
	var row := UI.hbox(8)
	for h in Data.hero_list():
		var sel: bool = h.id == hero
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 170)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", UI.sb(Color("#2a1117") if sel else Color("#160b0e"), UI.GOLD if sel else Color("#5a1620"), 3 if sel else 2, 14, 4))
		var v := UI.vbox(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(UI.tex(Assets.hero_face(h.id, "confiante" if sel else "neutro"), Vector2(0, 124), true))
		v.add_child(UI.label(String(h.apelido).to_upper(), UI.FS - 6, UI.GOLD if sel else UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
		b.add_child(v)
		var id: String = h.id
		b.pressed.connect(func():
			if not UI.tap_ok(): return
			AudioManager.sfx("click")
			_pick(id))
		row.add_child(b)
	box.add_child(row)
	# destaque do herói
	var h := Data.hero(hero)
	var hl := UI.hbox(16)
	hl.add_child(HeroStage.new(Assets.hero_body(hero), Vector2(230, 470), UI.GOLD))
	var info := UI.vbox(10)
	info.add_child(UI.title(String(h.apelido).to_upper(), UI.GOLD))
	info.add_child(UI.label(h.perfil, UI.FS - 2))
	info.add_child(UI.small("Visual: " + String(h.aparencia)))
	var a := PlayerLogic.make_attributes(sty, pos, 16, pe)
	var tmp := {"a": a, "pos": pos}
	info.add_child(UI.label("OVR inicial: %d" % PlayerLogic.ovr(tmp), UI.FS + 2, UI.WHITE, true))
	for k in Data.attr_keys():
		UI.stat(info, Data.attr_name(k), a[k], 99, UI.RED)
	hl.add_child(info)
	box.add_child(hl)
	# v21.0: vitrine em pixel art com a jogada do estilo escolhido
	box.add_child(HeroShowcase.new(hero, sty, num == 10))
	# nome / apelido
	var dv := UI.section(box, "IDENTIDADE")
	dv.add_child(UI.small("Nome completo"))
	var le := LineEdit.new()
	le.text = nome
	le.max_length = 24
	le.custom_minimum_size.y = 76
	le.text_changed.connect(func(t): nome = t)
	dv.add_child(le)
	dv.add_child(UI.small("Apelido (nome na camisa)"))
	var le2 := LineEdit.new()
	le2.text = apelido
	le2.max_length = 12
	le2.custom_minimum_size.y = 76
	le2.text_changed.connect(func(t): apelido = t)
	dv.add_child(le2)
	# posição / número / pé
	var pv := UI.section(box, "POSIÇÃO E NÚMERO")
	pv.add_child(_chips(Data.positions(), pos, func(v):
		pos = v
		num = int(Data.attributes.numbers.get(v, num))
		refresh()))
	var nr := UI.hbox(10)
	nr.add_child(UI.button("-", func(): num = clampi(num - 1, 1, 99); refresh(), "ghost", 68))
	nr.add_child(UI.label("CAMISA %d" % num, UI.FS + 4, UI.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
	nr.add_child(UI.button("+", func(): num = clampi(num + 1, 1, 99); refresh(), "ghost", 68))
	pv.add_child(nr)
	pv.add_child(UI.small("Pé preferido"))
	pv.add_child(_chips(Data.attributes.feet, pe, func(v): pe = v; refresh()))
	# estilo
	var sv := UI.section(box, "ESTILO DE JOGO")
	var styles: Array = Data.attributes.styles.keys()
	sv.add_child(_chips(styles.slice(0, 3), sty, func(v): sty = v; refresh()))
	sv.add_child(_chips(styles.slice(3), sty, func(v): sty = v; refresh()))
	sv.add_child(UI.small(Data.attributes.style_desc.get(sty, "")))
	# personalidade
	var ps := UI.section(box, "PERSONALIDADE")
	var pk: Array = Data.attributes.personalities.keys()
	var pn := func(k): return Data.attributes.personalities[k].n
	ps.add_child(_chips(pk.slice(0, 3), pers, func(v): pers = v; refresh(), pn))
	ps.add_child(_chips(pk.slice(3), pers, func(v): pers = v; refresh(), pn))
	ps.add_child(UI.small(Data.attributes.personalities[pers].desc))
	# dificuldade
	var dfs := UI.section(box, "DIFICULDADE", UI.GOLD)
	var dn := func(k): return Difficulty.LEVELS[k].n
	dfs.add_child(_chips(Difficulty.ORDER, diff, func(v): diff = v; refresh(), dn))
	dfs.add_child(UI.small(String(Difficulty.LEVELS[diff].d) + ("  (Recomendado)" if diff == "normal" else "")))
	var cb := UI.button("COMEÇAR CARREIRA", _start, "green", 100)
	Motion.glow_pulse(cb, UI.GREEN)
	box.add_child(cb)
	box.add_child(UI.button("VOLTAR", func(): main.go("menu"), "ghost", 72))

func _chips(opts: Array, cur: String, cb: Callable, name_fn: Callable = Callable()) -> HBoxContainer:
	var h := UI.hbox(8)
	for o in opts:
		var v: String = o
		h.add_child(UI.chip(name_fn.call(v) if name_fn.is_valid() else v, v == cur, func(): cb.call(v)))
	return h

var _started := false

func _start() -> void:
	if _started or main.is_navigating: return   # toque duplo não cria duas carreiras
	_started = true
	if not start_career(main, {"hero": hero, "nome": nome.strip_edges() if nome.strip_edges() != "" else Data.hero(hero).nome,
		"apelido": apelido.strip_edges() if apelido.strip_edges() != "" else Data.hero(hero).apelido,
		"pos": pos, "num": num, "pe": pe, "estilo": sty, "pers": pers, "diff": diff}): _started = false

## Ponto ÚNICO de criação de carreira (tela clássica e editor novo). Apaga o espaço escolhido,
## cria a carreira e entra nela. Devolve false se não conseguiu entrar.
static func start_career(m: Node, opts: Dictionary) -> bool:
	var slot := int(m.get_meta("new_slot", 1))
	SaveManager.delete_slot(slot)
	var o := opts.duplicate(true)
	o.slot = slot
	GameManager.new_career(o)
	AudioManager.sfx("level")
	return m.enter_career()
