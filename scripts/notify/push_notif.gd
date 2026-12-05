class_name PushNotif
extends RefCounted
## Push remoto (Firebase Cloud Messaging) — PREPARADO, NÃO ATIVO (v19.0).
## O jogo é local (sem contas nem servidor) e o ambiente de build não alcança o repositório Maven
## do Google, onde ficam as bibliotecas do Firebase. Ver NOTIFICACOES.md, seção "Push remoto".
## Quando existir um plugin "RAEPush" no APK (com firebase-messaging), este módulo passa a:
##  - obter/atualizar o token FCM e repassar ao backend (registro abaixo);
##  - remover o token ao desativar as notificações;
##  - tratar a notificação aberta (destino = deep link, igual às locais).
## Registro esperado no backend (nunca guardar chave de servidor no APK):
##   {"userId", "deviceId", "fcmToken", "platform": "android", "enabled", "lastUpdated"}

const PLUGIN := "RAEPush"

static func available() -> bool:
	return Engine.has_singleton(PLUGIN)

static func status() -> String:
	return "ativo" if available() else "indisponível (precisa de Firebase + backend: ver NOTIFICACOES.md)"
