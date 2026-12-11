# Sistema de notificações — Rumo ao Estrelato Mobile (v19.0; nativas no APK desde a v21.8)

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

## Notificações com o jogo fechado (Android) — estado (v21.8: no APK)

Desde a v21.8 as notificações do sistema estão no APK, **sem o build Gradle**:

1. `RAENotifyBridge` (`tools/android_notify/src`) é uma classe Java sem dependência do Godot, com
   métodos estáticos que recebem a Activity. Ela usa os mesmos `NotifyReceiver` e `NotifyStore` de
   antes:
   - `AlarmManager` inexato que respeita o modo soneca (sem alarme exato);
   - 8 canais;
   - texto discreto na tela bloqueada;
   - deep link ao tocar.
2. `tools/android_notify/inject.py` transforma o APK exportado pelo Godot num APK novo:
   - compila as três classes com `javac --release 8` contra um `android.jar` (o Robolectric
     `android-all` 14, do Maven Central) e gera `classes2.dex` com o `dx` do build-tools;
   - acrescenta ao `AndroidManifest.xml` binário o `<receiver
     android:name="com.hugogamestudio.rae.notify.NotifyReceiver" android:exported="false">`;
   - regrava o zip mantendo a compressão de cada arquivo, tira a assinatura antiga, alinha e assina
     com a mesma chave. O APK de entrada não muda.
   - `inject.py --check APK` confere se um APK já tem o receptor e o `classes2.dex`.
3. A permissão `POST_NOTIFICATIONS` (Android 13+) vem do próprio export, em
   `permissions/custom_permissions`. O pedido usa `OS.request_permission` e o sinal
   `on_request_permissions_result`.
4. `LocalNotif` (GDScript) chama a ponte pelo `JavaClassWrapper` com
   `AndroidRuntime.getActivity()`. Antes de usar, ela confere `version()`. Sem a ponte (PC, testes,
   APK sem a injeção), tudo vira no-op seguro. O plugin Godot `RAENotify` continua aceito para um
   futuro build Gradle.

**Limitação:** o receptor não tem `intent-filter`. Depois de reiniciar o aparelho com o jogo
fechado, os lembretes pendentes se perdem. Eles voltam a ser agendados na próxima vez que o
jogador abrir e sair do jogo. Para rearmar no boot, seria preciso um `intent-filter` de
`BOOT_COMPLETED` e a permissão `RECEIVE_BOOT_COMPLETED`.

**O que só um aparelho de verdade confirma:**
- o pedido de permissão;
- o lembrete chegando com o jogo fechado;
- o toque abrindo o jogo no destino certo.

O botão **ENVIAR NOTIFICAÇÃO DE TESTE** (Configurações > Notificações) mostra uma na hora.

### Central dentro do jogo (v21.8)
- **Separação por dia:** HOJE, ONTEM ou a data.
- **Horário relativo:** agora, há 5 min, há 2 h.
- **Avisos iguais agrupados:** os que vêm em sequência no mesmo dia (como o salário de cada semana)
  viram uma linha com a contagem, e abrir a linha marca todos como lidos.
- **MOSTRAR MAIS:** a lista abre de 60 em 60.

O histórico guardado não muda.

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
