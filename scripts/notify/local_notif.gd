class_name LocalNotif
extends RefCounted
## Ponte para as notificações do SISTEMA (Android) (v19.0; v21.8 funcionando no APK).
## Dois caminhos, nesta ordem:
##   1. "ponte": a classe Java com.hugogamestudio.rae.notify.RAENotifyBridge, que vai num
##      classes2.dex injetado no APK exportado (tools/android_notify/inject.py), chamada pelo
##      JavaClassWrapper do Godot com a Activity do AndroidRuntime. Não precisa do build Gradle.
##   2. "plugin": o plugin Godot "RAENotify" (se um dia o APK for montado com o Gradle).
## Sem nenhum dos dois (PC, testes, APK sem a injeção) tudo vira no-op seguro e o jogo segue só
## com a Central dentro do jogo.
## Canais Android: um por categoria, com importância baixa/padrão (sem som/vibração à toa).

const PLUGIN := "RAENotify"
const BRIDGE := "com.hugogamestudio.rae.notify.RAENotifyBridge"
const PERM := "android.permission.POST_NOTIFICATIONS"
const TEST_ID := 4199
const CHANNELS := [
	{"id": "partidas", "name": "Partidas", "desc": "Próximos jogos da sua carreira", "importance": 3},
	{"id": "carreira", "name": "Carreira", "desc": "Propostas, contratos, prêmios e conquistas", "importance": 3},
	{"id": "treino", "name": "Treinamento", "desc": "Treinos e evolução do jogador", "importance": 2},
	{"id": "vida", "name": "Vida pessoal", "desc": "Relacionamentos e família (texto discreto na tela bloqueada)", "importance": 2, "private": true},
	{"id": "financas", "name": "Finanças", "desc": "Salário, investimentos e patrimônio (texto discreto)", "importance": 2, "private": true},
	{"id": "comunidade", "name": "Comunidade", "desc": "Comunidade oficial da HUGO GAME STUDIO", "importance": 2},
	{"id": "novidades", "name": "Novidades", "desc": "Atualizações do Rumo ao Estrelato", "importance": 2},
	{"id": "lembretes", "name": "Lembretes", "desc": "Lembretes para continuar a sua carreira", "importance": 2},
]

static var _p: Object = null
static var _b: Object = null          # JavaClass da ponte (null = ainda não tentou ou não existe)
static var _b_tried := false
static var _channels_done := false
static var _perm_cb: Callable = Callable()
static var _perm_hooked := false

## Plugin Godot antigo (só existe num APK montado com o Gradle).
static func plugin() -> Object:
	if _p == null and Engine.has_singleton(PLUGIN): _p = Engine.get_singleton(PLUGIN)
	return _p

## Activity do Android (AndroidRuntime, Godot 4.4+). null fora do Android.
static func _activity() -> Object:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"): return null
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	return rt.getActivity() if rt != null else null

## A ponte Java injetada no APK (confere a versão para não chamar uma classe que não está lá).
static func bridge() -> Object:
	if _b_tried: return _b
	_b_tried = true
	if OS.get_name() != "Android": return null
	# v22.2: a ponte derrubou o jogo numa abertura anterior: fica só a Central dentro do jogo
	if CrashGuard.native_off(): return null
	CrashGuard.enter("notif")
	if _activity() != null:
		var jc: Object = JavaClassWrapper.wrap(BRIDGE)
		if jc != null:
			var v: Variant = jc.call("version")   # classe ausente no APK: volta null (sem travar)
			if typeof(v) == TYPE_INT and int(v) >= 1: _b = jc
	CrashGuard.leave("notif")
	return _b

## Chamada à ponte Java com a marca de etapa arriscada (v22.2): se o Android matar o app no meio
## da chamada, a próxima abertura desliga a ponte e o jogo segue com a Central dentro do jogo.
static func _bc(m: String, args: Array, def: Variant = null) -> Variant:
	var b := bridge()
	if b == null: return def
	CrashGuard.enter("notif")
	var r: Variant = b.callv(m, args)
	CrashGuard.leave("notif")
	return def if r == null or (def != null and typeof(r) != typeof(def)) else r

## Qual caminho está ativo: "ponte", "plugin" ou "" (nenhum).
static func backend() -> String:
	if bridge() != null: return "ponte"
	if plugin() != null: return "plugin"
	return ""

static func available() -> bool:
	return backend() != ""

static func sdk() -> int:
	match backend():
		"ponte": return int(_bc("sdkInt", [], 0))
		"plugin": return int(plugin().sdkInt())
	return 0

## Permissão do sistema já concedida (Android 13+) e app com notificações ligadas.
static func system_enabled() -> bool:
	match backend():
		"ponte": return bool(_bc("areEnabled", [_activity()], false))
		"plugin": return bool(plugin().areEnabled())
	return false

static func ensure_channels() -> void:
	if _channels_done or not available(): return
	match backend():
		"ponte": _channels_done = bool(_bc("createChannels", [_activity(), JSON.stringify(CHANNELS)], false))
		"plugin":
			plugin().createChannels(JSON.stringify(CHANNELS))
			_channels_done = true

## Pede a permissão (Android 13+). cb(ok) recebe se as notificações ficaram ligadas.
static func request_permission(cb: Callable = Callable()) -> void:
	if not available():
		if cb.is_valid(): cb.call(false)
		return
	ensure_channels()
	if backend() == "plugin":
		if cb.is_valid() and not plugin().is_connected("permission_result", cb):
			plugin().connect("permission_result", cb, CONNECT_ONE_SHOT)
		plugin().requestPermission()
		return
	if sdk() < 33 or system_enabled():
		# antes do Android 13 não há pedido: vale a chave do sistema
		if cb.is_valid(): cb.call(system_enabled())
		return
	_perm_cb = cb
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not _perm_hooked:
		_perm_hooked = true
		tree.on_request_permissions_result.connect(func(p: String, g: bool): LocalNotif._on_perm(p, g))
	OS.request_permission(PERM)

static func _on_perm(permission: String, granted: bool) -> void:
	if permission != PERM: return
	var cb := _perm_cb
	_perm_cb = Callable()
	if cb.is_valid(): cb.call(granted and system_enabled())

static func schedule(id: int, at_unix: int, channel: String, title: String, body: String, target: String, private_text: String = "") -> bool:
	if not available(): return false
	ensure_channels()
	match backend():
		"ponte": return bool(_bc("schedule", [_activity(), id, str(at_unix * 1000), channel, title, body, target, private_text], false))
		"plugin": return bool(plugin().schedule(id, str(at_unix * 1000), channel, title, body, target, private_text))
	return false

## Notificação de teste, na hora (botão nas Configurações). Só pela ponte.
static func show_test(title: String, body: String) -> bool:
	if backend() != "ponte" or not system_enabled(): return false
	ensure_channels()
	return bool(_bc("showNow", [_activity(), TEST_ID, "lembretes", title, body, "notifs"], false))

static func cancel_all() -> void:
	match backend():
		"ponte": _bc("cancelAll", [_activity()])
		"plugin": plugin().cancelAll()

static func scheduled_count() -> int:
	match backend():
		"ponte": return int(_bc("scheduledCount", [_activity()], 0))
		"plugin": return int(plugin().scheduledCount())
	return 0

## Destino da notificação que abriu o jogo (lê uma vez).
static func consume_target() -> String:
	match backend():
		"ponte": return String(_bc("consumeLaunchTarget", [_activity()], ""))
		"plugin": return String(plugin().consumeLaunchTarget())
	return ""
