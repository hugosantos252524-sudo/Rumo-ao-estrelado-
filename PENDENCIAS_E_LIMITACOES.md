# Pendências e limitações

Atualizado em 13/12/2026 (v24.3, branches `feature/pixel3d-lab` e `migration/godot-4.7.2`).

## Decisões que dependem de você

| # | Decisão | Por que importa | Opções |
|---|---|---|---|
| D1 | **Guardar a chave de assinatura do APK** (`release.keystore`) | Ela só existe neste contêiner temporário. Sem ela, as próximas versões não instalam por cima, e desinstalar apaga os saves do aparelho. | **Sua decisão: fica aqui por enquanto.** Risco: se a sessão for encerrada, a chave se perde. Quando quiser, eu envio o arquivo para você guardar. |
| D2 | Script de preparação do ambiente na nuvem | Sem ele, cada sessão nova começa sem Godot | **Aprovado e gravado.** Falta só comprovar numa sessão nova. |
| D7 | **Login no Tripo AI** (região `ov`) | Sem login não há geração | Quando você disser "pronto", eu gero o código e você autoriza no site em até 1 minuto. A chave fica só neste ambiente (`~/.tripo`), nunca no chat nem no repositório. |
| D8 | Aprovar o resultado do piloto 3D → pixel art | Nada do 3D entra no jogo sem isso | Avaliar a folha de sprites do piloto quando ela ficar pronta |
| D3 | **Mesclar a branch do Godot 4.7.2** | Migração autorizada e testada na branch `migration/godot-4.7.2`. Android 5 e 6 deixam de ser suportados | Instalar o APK 20.4 num celular e, se estiver tudo certo, autorizar a mesclagem |
| D4 | godot-mcp via `npx` | Ganho pequeno | Liberar ou não |
| D5 | Conectar o seu computador com o celular (Remote Control) | Medir desempenho real e testar notificações nativas | Conectar quando quiser |
| D6 | Créditos do ElevenLabs | Narração e sons sob medida | Autorizar um orçamento ou continuar com sons livres |

## Limitações atuais (reais)

1. **Sem celular conectado.** FPS, memória, bateria e toque físico não foram medidos num aparelho. Os testes rodam headless e em tela virtual de 720 x 1280.
2. **Notificação nativa do Android:** entrou na v21.8 (ponte Java injetada, `NOTIFICACOES.md`), mas desde a v22.2 (correção do jogo fechando ao abrir) o APK não passa mais pelo injetor `tools/android_notify/inject.py`: as notificações nativas estão AUSENTES (conferido com `inject.py --check` em todos os APKs da 22.2 à 25.8). Os avisos dentro do jogo continuam. Para voltar, é preciso testar a ponte num aparelho de verdade antes. Depois de reiniciar o celular, os lembretes voltam a ser agendados quando o jogo for aberto.
3. **Editor gráfico do Godot:** não roda aqui. As cenas são editadas como texto ou por código.
4. **Testes do Godot rodam um de cada vez.** Dois ao mesmo tempo disputam a pasta `user://` e dão erros de leitura de JSON (visto nesta rodada).
5. **Jogadores reais:** não há banco com licença compatível. Os elencos são gerados, e os clubes são reais (CC0).
6. **CI no GitHub:** criado nesta rodada. Se o push do arquivo de workflow for recusado por falta de permissão, você pode criar o arquivo pelo site do GitHub (o conteúdo está no zip).
7. **Tripo AI:** o código de autorização expira em cerca de 1 minuto. Por isso o login precisa ser feito com você presente.
8. **Qualidade ALTA do 3D (v24.1):** não medida em celular real. No computador de testes o estádio grande fica mais lento na ALTA do que na MÉDIA. Se o aparelho não aguentar, o jogo desce sozinho para a MÉDIA e lembra disso até fechar (v24.2).
9. **Auditoria de navegação (`nav_audit`) com 7 falhas na interface HUB 2.0:** o teste foi escrito para a interface clássica, que mostra a barra de baixo em todas as telas. No HUB 2.0 as telas de módulo não têm essa barra de propósito. Na interface clássica o mesmo teste dá 0 falhas, e o teste próprio do HUB 2.0 (`hub2_nav`) também. Não é defeito do jogo; o teste antigo fica como está.
10. **Robô de toques (`monkey`) acusa "dia não avança" de vez em quando:** analisado na v24.2 com o registro de cada toque. O robô passa muitas ações em menus que não avançam o dia e, no pós-jogo, nunca escolhe "VOLTAR AO INÍCIO". Com outras sementes (11, 23, 41) dá 0 problemas. Não é travamento do jogo.
11. **Equilíbrio das missões:** o legado sobe cerca de 6% por temporada por causa das recompensas (medido na v20.2). Dá para reduzir se você quiser.

## Itens técnicos em aberto

- 93 avisos de estilo do gdlint no código antigo (nomes e linhas longas). Não bloqueiam; não vale reformatar tudo.
- Plugin `addons/rae_notify`: quando o AAR for compilado, usar o modelo Gradle do Godot 4.7 (a estrutura mudou no 4.6).
- APK com as duas arquiteturas (cerca de 92 MB no 4.7.2). Um AAB para a Play Store reduz o download por aparelho.
