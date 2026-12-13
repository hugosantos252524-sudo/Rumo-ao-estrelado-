class_name CrashGuard
extends RefCounted
## v22.2: proteção contra o jogo fechar sozinho no celular.
##
## Antes de uma etapa arriscada (abertura do jogo, ponte Java das notificações, lance 3D) o jogo
## grava uma marca em user://crash_guard.json e apaga a marca quando a etapa termina. Se o Android
## matar o app no meio (fechou sozinho), a marca continua lá na próxima abertura, e o jogo desliga
## o recurso que estava rodando:
##   "notif"   -> desliga a ponte das notificações do sistema (fica a Central dentro do jogo)
##   "lance3d" -> desliga os lances em 3D (volta o minicampo; dá para religar em Configurações)
##   "loading3d" -> v23.1: volta para a tela de carregamento anterior
##   "menu3d"  -> v23.2: volta para o menu principal anterior
##   "boot"    -> modo seguro: animações reduzidas, sem efeitos de fundo e sem lances 3D
## Sair do jogo, ir para o fundo (pausa) ou fechar normalmente apaga as marcas: só uma morte de
## verdade deixa a marca. Não é dado de carreira: fica fora dos saves e não muda SAVE_VERSION.
## Uma versão nova do jogo dá outra chance à ponte das notificações.

const FILE := "user://crash_guard.json"

static var _d: Dictionary = {}
static var _loaded := false
static var _off := false
static var _args_checked := false
static var _notice := ""

static func _default() -> Dictionary:
	return {"stages": [], "native_off": false, "crashes": 0, "boot_fails": 0, "ver": "", "last": []}

static func _load() -> void:
	if _loaded: return
	_loaded = true
	_d = _default()
	if FileAccess.file_exists(FILE):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if v is Dictionary:
			for k in v: _d[k] = v[k]
	if not (_d.stages is Array): _d.stages = []

static func _write() -> void:
	if _off: return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(_d))
	f.flush()
	f.close()

## Chamado uma vez na abertura (SaveManager, depois de ler as configurações).
static func start(settings: Dictionary) -> void:
	# baterias de teste abrem cenas próprias e são encerradas à força: não contam como queda
	if not _args_checked:
		_args_checked = true
		for a in OS.get_cmdline_args():
			if String(a).begins_with("res://scenes/tests/"):
				_off = true
	_load()
	if _off: return
	var ver := String(ProjectSettings.get_setting("application/config/version", ""))
	if String(_d.ver) != ver:
		_d.ver = ver
		_d.native_off = false   # versão nova: a ponte ganha outra chance
		_d.boot_fails = 0
	var prev: Array = _d.stages.duplicate()
	if not prev.is_empty():
		_d.crashes = int(_d.crashes) + 1
		_d.last = prev
		var what: Array = []
		if prev.has("notif"):
			_d.native_off = true
			what.append("as notificações do sistema foram desligadas")
		if prev.has("lance3d"):
			settings.lance3d = false
			what.append("os lances em 3D foram desligados (dá para religar em Configurações)")
		if prev.has("loading3d"):
			settings.loading = "classico"
			what.append("a tela de carregamento 3D foi trocada pela anterior (dá para religar em Configurações)")
		if prev.has("menu3d"):
			settings.menu = "classico"
			what.append("o menu principal novo foi trocado pelo anterior (dá para religar em Configurações)")
		if prev.has("boot") and what.is_empty():
			_d.boot_fails = int(_d.boot_fails) + 1
			settings.anim = "reduced"
			settings.bg_fx = false
			settings.lance3d = false
			what.append("o jogo entrou no modo leve (animações reduzidas e sem lances 3D)")
		_notice = "O jogo fechou sozinho da última vez. Para evitar de novo, " + ", ".join(what) + "."
	_d.stages = ["boot"]
	_write()

static func enter(stage: String) -> void:
	_load()
	if _off or _d.stages.has(stage): return
	_d.stages.append(stage)
	_write()

static func leave(stage: String) -> void:
	_load()
	if _off or not _d.stages.has(stage): return
	_d.stages.erase(stage)
	_write()

## Pausa, saída normal ou fechamento pelo jogador: nada caiu.
static func clear() -> void:
	_load()
	if _off or _d.stages.is_empty(): return
	_d.stages = []
	_write()

static func native_off() -> bool:
	_load()
	return bool(_d.native_off)

static func crashes() -> int:
	_load()
	return int(_d.crashes)

## Aviso para mostrar uma vez depois de uma queda ("" = nada).
static func take_notice() -> String:
	var n := _notice
	_notice = ""
	return n
