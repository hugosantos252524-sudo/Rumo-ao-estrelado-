class_name ImmersiveMode
extends RefCounted
## HUB 2.0 (v22.5): modo imersivo. Decide, para cada tela, o que fica à mostra em volta dela:
## - "hub": o INÍCIO (HUB). Cabeçalho do jogador em cima e a navegação principal embaixo.
## - "contexto": módulos (jogador, treino, clube, vida, calendário...). A navegação de baixo some;
##   em cima fica uma barra compacta com VOLTAR, o nome do módulo e o essencial do jogador.
## - "partida": jogo ao vivo. Nada da interface geral: o placar de transmissão é da própria partida.
## - "classico": a interface anterior (barra completa + navegação em todas as telas).
##
## Não é uma segunda navegação: quem troca de tela continua sendo main.go(). Este objeto só guarda
## a origem (para o VOLTAR), a rolagem de cada tela e as regras de visibilidade. A interface
## anterior continua inteira e volta em Configurações > Interface > CLÁSSICA.

## Camadas de atividade em andamento (minigames e lances): enquanto uma delas está aberta,
## o VOLTAR do Android não troca a tela de baixo (a atividade não pode ser abandonada sem querer).
const ACTIVITY_LAYERS := ["TrainDrill", "FreeKick", "Shootout", "Lance3D", "Jogada3D", "Defesa3D", "Estadio3D", "LineupScene", "HalftimeScene", "CampoAoVivo"]

## Título e subtítulo da barra de contexto de cada módulo.
const TITLES := {
	"player": ["JOGADOR", "Atributos e evolução"], "training": ["TREINAMENTO", "Evolução do jogador"],
	"match": ["PARTIDA", "Próximo jogo"], "club": ["CLUBE", "Elenco, tabela e diretoria"],
	"more": ["MAIS", "Todos os módulos"], "calendar": ["CALENDÁRIO", "Temporada"],
	"news": ["NOTÍCIAS", "O que falam de você"], "achievements": ["CONQUISTAS", "Sua coleção"],
	"life": ["VIDA PESSOAL", "Fora de campo"], "relationships": ["RELAÇÕES", "Vestiário e diretoria"],
	"transfers": ["TRANSFERÊNCIAS", "Mercado"], "finances": ["FINANÇAS", "Contrato e patrimônio"],
	"settings": ["CONFIGURAÇÕES", ""], "hugo": ["HUGO", "Ajuda"], "hof": ["HALL DA FAMA", "Sua história"],
	"season": ["TEMPORADA", "Balanço"], "legacy": ["LEGADO", "Sua história"], "social": ["REDES SOCIAIS", "Torcida"],
	"medical": ["DEPARTAMENTO MÉDICO", "Recuperação"], "studio": ["CENTRAL OFICIAL", "HUGO GAME STUDIO"],
	"notifs": ["NOTIFICAÇÕES", "Central"], "world": ["CLUBES DO MUNDO", "Banco de clubes"],
	"inventory": ["INVENTÁRIO", "Equipamentos"], "shop": ["LOJA", "Equipamentos"], "missions": ["MISSÕES", "Objetivos"],
}

const NO_BARS := ["menu", "creation", "loading"]

var main: Node
## Origem de cada tela aberta (pilha). VOLTAR leva à última; voltar ao HUB limpa tudo.
var stack: Array = []
## Rolagem guardada por tela (restaurada ao voltar).
var scroll_mem := {}
var profile := ""

func _init(m: Node) -> void:
	main = m

## Interface nova ligada? (padrão: HUB 2.0; "classico" volta à interface anterior)
static func enabled() -> bool:
	return String(SaveManager.settings.get("ui_hub", "hub2")) != "classico"

## Perfil de uma tela: "nenhum" (fora da carreira), "classico", "hub", "contexto" ou "partida".
func profile_of(name: String, bars: bool) -> String:
	if not bars: return "nenhum"
	if not enabled(): return "classico"
	if name == "home": return "hub"
	if name == "match" and GameManager.match_session != null: return "partida"
	return "contexto"

## O que aparece em volta da tela: {"top": "full"/"hub"/"ctx"/"none", "nav": bool, "profile": p}.
func layout(name: String, bars: bool) -> Dictionary:
	var p := profile_of(name, bars)
	match p:
		"classico": return {"top": "full", "nav": true, "profile": p}
		"hub": return {"top": "hub", "nav": true, "profile": p}
		"contexto": return {"top": "ctx", "nav": false, "profile": p}
	return {"top": "none", "nav": false, "profile": p}

## Registra a troca de tela (chamado por main.go antes de trocar). Guarda a rolagem da tela que sai
## e a origem da que entra. Devolve a rolagem a restaurar na tela nova (-1 = começar do topo).
func on_go(from: String, to: String, old_screen: Node) -> int:
	if old_screen != null and is_instance_valid(old_screen) and old_screen.get("scroll") != null and from != "":
		var sc: ScrollContainer = old_screen.get("scroll")
		if is_instance_valid(sc): scroll_mem[from] = sc.scroll_vertical
	if to in NO_BARS or not main.can_access_career_module():
		stack.clear()
		scroll_mem.clear()
		return -1
	var returning := false
	if to == "home":
		returning = not stack.is_empty() or from != "home"
		stack.clear()
	else:
		var i := stack.find(to)
		if i >= 0:
			stack.resize(i)   # voltou para uma tela que já estava no caminho
			returning = true
		elif from != "" and from != to and not from in NO_BARS:
			stack.append(from)
			if stack.size() > 16: stack.pop_front()
	if returning and scroll_mem.has(to): return int(scroll_mem[to])
	return -1

## Para onde o VOLTAR leva a partir desta tela.
func back_target(name: String) -> String:
	if not stack.is_empty(): return String(stack.back())
	var scr: Node = main.get("current")
	if scr != null and is_instance_valid(scr) and scr.has_meta("back_to"):
		return String(scr.get_meta("back_to"))
	return String(main.PARENT.get(name, "home"))

## Uma atividade (minigame, lance 3D, cena de escalação/intervalo) está aberta por cima da tela?
func activity_open() -> bool:
	var ov: Control = main.get("overlay")
	if ov == null: return false
	for c in ov.get_children():
		if not (c is CanvasItem) or c.is_queued_for_deletion() or not (c as CanvasItem).visible: continue
		for n in ACTIVITY_LAYERS:
			if String(c.name).begins_with(n) and not String(c.name).ends_with("Guardado") and not String(c.name).ends_with("Guardada"):
				return true
	return false

## Restaura a rolagem da tela nova depois que o conteúdo foi montado.
static func restore_scroll(scr: Node, y: int) -> void:
	if y <= 0 or scr == null or scr.get("scroll") == null: return
	var t := scr.get_tree()
	if t == null: return
	await t.process_frame
	await t.process_frame
	if not is_instance_valid(scr): return
	var sc: ScrollContainer = scr.get("scroll")
	if is_instance_valid(sc): sc.scroll_vertical = y

# ---------------------------------------------------------------- tela cheia do Android
## Barras do sistema Android (status e navegação). "sempre": ocultas o tempo todo (como antes, o
## padrão). "atividades": visíveis no HUB e nos menus, ocultas nas atividades (módulos e partida).
## Isto é a tela cheia do SISTEMA (DisplayServer), não só esconder peças da interface do jogo.
static func android_bars_mode() -> String:
	var m := String(SaveManager.settings.get("android_fs", "sempre"))
	return m if m in ["sempre", "atividades"] else "sempre"

## Aplica a tela cheia do sistema para o perfil atual. Só no Android, e só quando muda.
## Devolve o modo de janela pedido (útil nos testes: fora do Android nada é aplicado).
static func system_bars_for(p: String) -> int:
	if android_bars_mode() == "sempre": return DisplayServer.WINDOW_MODE_FULLSCREEN
	return DisplayServer.WINDOW_MODE_FULLSCREEN if p in ["contexto", "partida"] else DisplayServer.WINDOW_MODE_WINDOWED

static var _applied := -1
static func apply_system_bars(p: String) -> int:
	var want := system_bars_for(p)
	if OS.get_name() != "Android": return want
	if want == _applied: return want
	_applied = want
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	return want
