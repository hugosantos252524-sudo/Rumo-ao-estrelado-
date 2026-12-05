class_name LocalNotif
extends RefCounted
## Ponte para as notificações do SISTEMA (Android) (v19.0). Usa o plugin nativo "RAENotify"
## (tools/android_notify) quando ele está no APK; sem o plugin (PC, testes ou APK sem o plugin)
## tudo vira no-op seguro e o jogo segue só com a Central dentro do jogo.
## Canais Android: um por categoria, com importância baixa/padrão (sem som/vibração à toa).

const PLUGIN := "RAENotify"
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
static var _channels_done := false

static func plugin() -> Object:
	if _p == null and Engine.has_singleton(PLUGIN): _p = Engine.get_singleton(PLUGIN)
	return _p

static func available() -> bool:
	return plugin() != null

static func sdk() -> int:
	return int(plugin().sdkInt()) if available() else 0

## Permissão do sistema já concedida (Android 13+) e app com notificações ligadas.
static func system_enabled() -> bool:
	return bool(plugin().areEnabled()) if available() else false

static func ensure_channels() -> void:
	if _channels_done or not available(): return
	plugin().createChannels(JSON.stringify(CHANNELS))
	_channels_done = true

static func request_permission(cb: Callable = Callable()) -> void:
	if not available():
		if cb.is_valid(): cb.call(false)
		return
	ensure_channels()
	if cb.is_valid() and not plugin().is_connected("permission_result", cb):
		plugin().connect("permission_result", cb, CONNECT_ONE_SHOT)
	plugin().requestPermission()

static func schedule(id: int, at_unix: int, channel: String, title: String, body: String, target: String, private_text: String = "") -> bool:
	if not available(): return false
	ensure_channels()
	return bool(plugin().schedule(id, str(at_unix * 1000), channel, title, body, target, private_text))

static func cancel_all() -> void:
	if available(): plugin().cancelAll()

static func scheduled_count() -> int:
	return int(plugin().scheduledCount()) if available() else 0

## Destino da notificação que abriu o jogo (lê uma vez).
static func consume_target() -> String:
	return String(plugin().consumeLaunchTarget()) if available() else ""
