# Sistema de notificações — Rumo ao Estrelato Mobile (v19.0)

## Auditoria da arquitetura (o que foi encontrado)
- Jogo **Godot 4.3** nativo (GDScript), exportado para Android pelos *templates pré-compilados*
  (`gradle_build/use_gradle_build=false`). Não é WebView, Capacitor nem Android nativo.
- **Não há backend nem contas**: a carreira fica salva no aparelho (`user://`).
- O **tempo da carreira só anda quando o jogador joga** (os dias do jogo passam por ações). Com o
  jogo fechado nenhuma partida acontece e a energia não recupera. Por isso as notificações com o
  jogo fechado são **lembretes de retorno com o estado real da carreira**, nunca avisos falsos
  ("sua partida começou", "energia recuperada").

## Arquitetura
| Módulo | Arquivo | Papel |
|---|---|---|
| NotificationManager / History | `scripts/notify/notif_center.gd` (`NotifCenter`) | Histórico por carreira (`s.ntf`), categorias, abas, lido/não lido, deduplicação, limpar |
| NotificationPreferences | `scripts/notify/notif_prefs.gd` (`NotifPrefs`) | Interruptor geral, categorias, horário silencioso, frequência, privacidade (globais) |
| NotificationScheduler | `scripts/notify/notif_scheduler.gd` (`NotifScheduler`) | Lembretes de 24 h / 3 dias / 7 dias, fora do silêncio, com limite por dia/semana |
| LocalNotificationService | `scripts/notify/local_notif.gd` (`LocalNotif`) + `tools/android_notify/` | Ponte para o plugin Android `RAENotify` (canais, permissão, agendar, cancelar) |
| PushNotificationService | `scripts/notify/push_notif.gd` (`PushNotif`) | Preparado; depende de Firebase + backend (abaixo) |
| NotificationDeepLinks | `scripts/notify/notif_links.gd` (`NotifLinks`) | Destino → tela; sem carreira aberta o destino espera o CONTINUAR do menu (entrada oficial) e abre logo depois; destino inválido → central |
| NotificationAnalytics | `scripts/notify/notif_analytics.gd` (`NotifAnalytics`) | Contadores agregados e locais (criadas, agendadas, abertas, por categoria) |

Telas: Central de Notificações (`scenes/notify/notifs.tscn`, sino no cabeçalho), Configurações →
Notificações, e a apresentação "FIQUE POR DENTRO DA SUA CARREIRA!" (depois da 1ª partida, uma vez).

## Eventos reais que geram notificação na Central
Todas as notícias do jogo (partidas, propostas, contratos, prêmios, conquistas, lesões, mídia),
nível novo, salário da semana, momentos da vida (casamento, nascimento) e publicações novas da
HUGO GAME STUDIO. Nada é inventado: tudo vem de um registro salvo na carreira.

## Notificações com o jogo fechado (Android) — estado
O código nativo está pronto (`tools/android_notify/src`): `AlarmManager` inexato que respeita o modo
soneca (não pede alarme exato), `BroadcastReceiver`, rearmar depois de reiniciar o aparelho,
8 canais (Partidas, Carreira, Treinamento, Vida pessoal, Finanças, Comunidade, Novidades,
Lembretes) com importância baixa/padrão, `POST_NOTIFICATIONS` no Android 13+, texto discreto na
tela bloqueada e deep link ao tocar.

**Falta incluir o plugin no APK.** Dois caminhos:
1. **Oficial (recomendado):** num computador com Android Studio/Gradle e acesso a `maven.google.com`:
   `gradle -p tools/android_notify/lib assembleRelease`, copiar o AAR para
   `addons/rae_notify/bin/rae_notify-release.aar`, ativar o plugin "RAE Notificações" em
   Projeto → Configurações → Plugins, ligar **Use Gradle Build** no preset Android
   (Projeto → Instalar modelo de build Android) e exportar.
2. **Injeção no APK atual** (apktool + dex já compilado): preparado, mas o passo de decompilar o
   APK foi bloqueado pelas permissões do ambiente onde o jogo é montado. Precisa de autorização.

Sem o plugin, tudo funciona dentro do jogo (Central, preferências, deep links) e as chamadas ao
Android viram no-op seguro.

## Push remoto (Firebase Cloud Messaging) — o que falta
1. Projeto no Firebase Console com o app Android `com.hugogamestudio.rumoaoestrelato.godot`.
2. Arquivo `google-services.json` (fica no build Gradle; é público, não é segredo).
3. Plugin Android `RAEPush` com `com.google.firebase:firebase-messaging` (precisa do Gradle e do
   repositório do Google): obter/atualizar token (`onNewToken`), receber em primeiro e segundo
   plano (`FirebaseMessagingService`), abrir com deep link (mesmo extra `rae_target`).
4. **Backend seguro** (não existe hoje): guarda os tokens e envia com o Firebase Admin SDK.
   A chave de serviço **nunca** vai para o APK. Registro sugerido:
   `{"userId", "deviceId", "fcmToken", "platform": "android", "enabled", "lastUpdated"}`.
   Como o jogo não tem contas, o `userId` exigiria um login (ou um ID anônimo do Firebase Auth).
5. Eventos centralizados no backend com `eventId` (deduplicação/idempotência), expiração, registro
   de envio e remoção de tokens inválidos. LGPD: coletar só o token e o ID do aparelho.

## Privacidade
Vida pessoal e finanças usam o canal "privado": na tela bloqueada aparece só um texto discreto.
Métricas ficam no aparelho (nenhum dado sai do jogo).
