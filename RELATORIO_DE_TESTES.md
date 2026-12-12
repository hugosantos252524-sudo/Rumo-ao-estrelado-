# Relatório de testes

Atualizado em 06/12/2026 (v21.4, Godot 4.7.2, branch `migration/godot-4.7.2`). O histórico por versão está em `TESTES_EVOLUCAO_2.md`.

## Como a bateria roda

Tudo roda no Godot de verdade, sem editor gráfico: em modo headless, ou numa tela virtual de 720 × 1280 (xvfb) para as capturas.

| Teste | O que faz |
|---|---|
| `test_runner` | Verificações de regras, saves, migração, interface e cenas (800 na v21.4) |
| `nav_audit` | Abre todas as telas e confere que nenhuma fica vazia ou sem volta |
| `layout_audit` | Procura textos cortados e elementos fora da tela |
| `touch_audit` | Confere a área mínima de toque dos botões |
| `monkey` | Robô que toca em botões ao acaso por vários minutos |
| `stress` | 10 carreiras completas simuladas (cerca de 20 temporadas cada), com conferência de integridade todo dia |
| `screenshots` | 107 capturas de tela, revisadas a olho nas telas novas |
| `match_shots` | Capturas da partida em escanteio, acréscimos e prorrogação (v20.5) e do minigame de falta (v20.6) |
| `fk_calib` | Conversão do chute de falta com e sem o minigame, por posição e perfil de jogador (v20.6) |
| `intro_shots` | Abertura da HUGO GAME STUDIO, barra do carregamento por etapa, chute ao gol e entrada no menu (v20.9) |
| `showcase_shots` | As 6 jogadas da vitrine do herói (uma por estilo) em vários momentos e a tela de criação rolada até a vitrine (v21.0) |
| `fig_shots` | Folha de poses do boneco do campo: corrida de lado, de frente, de costas e as 3 comemorações (v21.0) |
| `polish_shots` | Gol narrado quadro a quadro (condução, chute, rede, comemoração), gol sofrido, folha do chute em três tempos e a cena do intervalo nos três placares (v21.1) |
| `lineup_shots` | Pré-jogo: escalações pelo botão da tela do jogo, abertura com mandante e visitante, revelação das escalações, mandante, visitante, times alinhados, capitães com o árbitro e a saída de bola (v21.2); entrada pelo túnel, fila e entrada do jogo grande com o adversário e o árbitro (v21.3) |
| `celebration_shots` | Gol no campo com a câmera (chute, rede, festa) e os 4 estilos de comemoração da cena do gol (v21.4) |
| `crest_gallery` | Gerador de escudos sem tela: verificações e galerias (v21.4) |
| `life_shots` | Quadro a quadro das cenas da vida pessoal: convite, compromisso, discussão, pazes e o aviso "sem foco" na partida (v20.8) |

**Regra:** os testes do Godot rodam um de cada vez. Dois ao mesmo tempo disputam a pasta `user://` e geram erros falsos de leitura de JSON.

## Resultado da v21.4 (câmera no gol, comemorações animadas e escudos originais)

| Teste | Resultado |
|---|---|
| `test_runner` | 800 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.485 dias, 4.123 partidas, 317 transferências) |
| `crest_gallery` | 16 OK, 0 falhas |
| Capturas | 107 + 10 + 18 + 12 + 16 + 3 + 13 + 12 + 14 (`celebration_shots`) + 5 galerias de escudos, sem erro de script |

## Resultado da v21.3 (entrada em campo em todos os jogos, desarmes e dribles)

| Teste | Resultado |
|---|---|
| `test_runner` | 780 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | 0 problemas (10 carreiras, 19.960 dias, 4.023 partidas) |
| Capturas | 107 + 10 + 18 + 12 + 16 + 3 + 13 + 12, sem erro de script |

## Resultado da v21.2 (confronto, escalações dos dois times e cerimônia)

| Teste | Resultado |
|---|---|
| `test_runner` | 760 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | 0 problemas (10 carreiras, 20.380 dias, 4.119 partidas) |
| Capturas | 107 + 10 + 18 + 10 + 16 + 3 + 13 + 9, sem erro de script |

## Resultado da v21.1 (conversas da segunda leva e polimento da partida)

| Teste | Resultado |
|---|---|
| `test_runner` | 720 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | 0 problemas (10 carreiras, 21.220 dias, 4.293 partidas) |
| Capturas | 107 + 10 + 18 + 12 + 16 + 3 + 13, sem erro de script |

## Resultado da v21.0 (vitrine do herói e jogadores do campo)

| Teste | Resultado |
|---|---|
| `test_runner` | 681 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | 0 problemas (10 carreiras, 19.855 dias, 4.027 partidas) |
| Capturas | 107 + 10 + 18 + 12 + 16 + 3, sem erro de script |

## Resultado da v20.9 (abertura, carregamento e brilhos)

| Teste | Resultado |
|---|---|
| `test_runner` | 672 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | rc=0, 0 problemas |
| Capturas | 107 + 10 da partida + 18 das cenas da vida + 12 da abertura (`intro_shots`) |

Detalhes e achados: `TESTES_EVOLUCAO_2.md`.

## Resultado da v20.8 (cenas e sprites da vida pessoal)

| Teste | Resultado |
|---|---|
| `test_runner` | 665 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | rc=0, 0 problemas |
| Capturas | 107 + 10 da partida (`match_shots`) + 18 quadros das cenas (`life_shots`) |

Detalhes e achados: `TESTES_EVOLUCAO_2.md`.

## Resultado da v20.7 (Fase 8: vida pessoal)

| Teste | Resultado |
|---|---|
| `test_runner` | 650 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | rc=0, 0 problemas |
| Capturas | 103 + 10 da partida (`match_shots`) |

Números da vida pessoal no stress: `TESTES_EVOLUCAO_2.md`.

## Resultado da v20.6 (Fase 7: cobrança de falta)

| Teste | Resultado |
|---|---|
| `test_runner` | 628 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | rc=0, 0 problemas |
| Capturas | 99 + 10 da partida (`match_shots`) |

Calibragem da falta: `TESTES_EVOLUCAO_2.md`.

## Resultado da v20.5 (Fase 6: partidas)

| Teste | Resultado |
|---|---|
| `test_runner` | 606 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit`, `monkey` | rc=0 |
| `stress` | rc=0, 0 problemas |
| Capturas | 99 + 4 da partida (`match_shots`) |

Calibragem dos gols: `TESTES_EVOLUCAO_2.md`.

## Resultado da v20.4 (Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 586 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` | rc=0 |
| `stress` | 1ª rodada: save/load divergente na 16ª casa decimal (leitura de JSON do motor). Comparação com tolerância e nova rodada: **rc=0, 0 problemas** |
| Capturas | 99 telas, 0 erros, conferidas lado a lado com o 4.3 |
| Saves do 4.3 abertos no 4.7.2 | iguais campo a campo |
| Erros de lambda e de script | 0 |

Comparação completa antes e depois: `TESTES_POS_MIGRACAO.md`.

## Resultado da v20.3

| Teste | Resultado |
|---|---|
| `test_runner` | 586 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0, 0 falhas |
| `monkey` | rc=0, 0 erros |
| `stress` | 1ª rodada: 1 tipo de problema (missões ativas acima do limite, 45 vezes). Corrigido (`DialogueSys.limit_full`) e rodado de novo: **rc=0, 0 problemas** |
| Capturas | 99 telas, 0 erros |
| Revisão de código com agentes | 6 achados, todos corrigidos |

## Equilíbrio (stress, 10 carreiras no Normal)

| Medida | v20.2 | v20.3 |
|---|---|---|
| Gols por jogo (Ata / Mei / Vol / Zag) | 0,74 / 0,49 / 0,17 / 0,16 | 0,71 / 0,46 / 0,19 / 0,16 |
| Faixas de legado | variadas | 4 Ídolo Eterno, 1 Lenda Mundial, 5 Grande Craque |
| Missões cumpridas por carreira | 148 a 200 | 134 a 202 |
| Promessas | não existia | cumpridas, quebradas e anuladas em todas as carreiras |

As partidas não mudaram. As diferenças estão dentro da variação aleatória entre rodadas.

## Achados desta rodada

1. **Conversas raras demais:** 1 em 50 dias antes do ajuste. Agora têm fatia fixa no sorteio (35%) e uma pausa até se repetirem.
2. **Limite de missões:** uma promessa podia abrir uma missão acima do limite de ativas. Corrigido.
3. **Importação no CI:** `godot --editor --quit` no Godot 4.3 pode sair antes de importar tudo, e aí os testes falham por recursos ausentes. O workflow agora usa `godot --headless --import`.
4. **Dependência de ordem nos testes:** com dados limpos (primeira execução, como no CI), a dica do Hugo da tela inicial abre antes do pedido de notificações, e 2 verificações falham. Detalhes em `TESTES_EVOLUCAO_2.md`.

## Pendente

- Executar num celular Android real (FPS, memória, bateria, toque físico). Depende de um aparelho conectado.

## Versão 21.5

| Teste | Resultado |
|---|---|
| `test_runner` | 814 OK, 0 FALHAS |
| `hd_anim_shots` | 17 verificações OK, 0 falhas, 14 capturas (folhas de contato, 6 gols e 5 lances) |
| `celebration_shots` | 14 capturas |
| `stress` (10 carreiras completas) | 20.170 dias, 4.083 partidas, 304 transferências, 0 problemas |
| Navegação, layout, toque, robô, partidas e abertura | todos rc=0, 0 erros de script, layout com 0 falhas |
| Aviso de âncora (`size` em controle de tela cheia) | corrigido em `goal_scene.gd` e `lineup_scene.gd`; 0 avisos em `match_shots` |


## Versão 21.6

| Teste | Resultado |
|---|---|
| `test_runner` | 814 OK, 0 falhas (275 s) |
| `hd_anim_shots` | 17 OK, 0 falhas, 14 capturas; vermelho forte no carrinho: 307 no original, 114 com o uniforme azul |
| `celebration_shots` | sem erro de script |
| Navegação, layout, toque, robô, partidas e abertura | rc=0, sem erro de script; layout com 0 falhas |


## Versão 21.7

| Teste | Resultado |
|---|---|
| `test_runner` | 828 OK, 0 falhas (310 s), com 14 verificações novas (tipos de chute, placa, reações, animações reduzidas) |
| `shot_kinds_shots` | 13 capturas (voo e festa de cada chute, cruzamento, gol sofrido e quase-gol) |
| Navegação, layout, toque, robô, partidas, abertura, comemorações e animações HD | ver o relatório da entrega |


## Versão 21.8

| Teste | Resultado |
|---|---|
| `test_runner` | 836 OK, 0 falhas (309 s), com 8 verificações novas (ponte ausente no PC, central agrupada por dia e por aviso igual, horário relativo) |
| APK injetado | `aapt` e `aapt2` leem o manifesto com o receptor; `classes2.dex` presente; mesmo certificado; alinhamento OK; `inject.py --check` OK |
| Navegação, layout, toque e robô | ver o relatório da entrega |
| `notif_shots` (capturas) | Central agrupada por dia, com "(3)" e "3 avisos iguais"; abas legíveis depois da correção; configurações de notificação; chips de Clubes do Mundo |
| Aparelho real | pendente (permissão, lembrete com o jogo fechado, toque abrindo o destino) |


## Versão 21.9

| Teste | Resultado |
|---|---|
| `test_runner` | 848 OK, 0 falhas, com 12 verificações novas (desfechos, poses, bola nas luvas, encaixe segura, rasteira rente à grama, câmera e animações reduzidas, retorno do jogo corrido) |
| `save_shots` | 13 capturas e 37 verificações, 0 falhas (encaixe, espalmada e rasteira nos dois gols, mais o goleiro vencido) |
| Demais suítes | ver o relatório da entrega |


## Versão 22.0

| Teste | Resultado |
|---|---|
| `test_runner` | 862 OK, 0 falhas, com 14 verificações novas (replay gravado, câmera lenta e volta ao normal, toque pula, cartões amarelo e vermelho, expulso sai, substituição com placa, reserva na vaga, herói volta para o lance, herói expulso, ninguém passa para o expulso) |
| `replay_card_shots` | 8 capturas e 23 verificações, 0 falhas |
| Demais suítes | `save_shots`, `shot_kinds_shots`, `match_shots`, `celebration_shots`, `hd_anim_shots`, `nav_audit`, `layout_audit` (0 falhas), `touch_audit` e `monkey`: todas sem erro de script |
| Correções durante os testes | tela remontada no meio de um replay não fica mais presa; `nav_audit` espera o menu até 8 s em vez de 3,6 s fixos (a abertura leva ~4 s com renderização por software, também na v21.9) |


## Versão 22.1 (Operação Recuperação: finalizações em 3D dentro da partida)

| Teste | Resultado |
|---|---|
| `test_runner` | 876 OK, 0 falhas: as 862 da 22.0 e mais 14 verificações do lance 3D (mapeamento do resultado do `MatchEngine`, liga e desliga, 36 lances com o resultado sempre igual ao decidido, swipe escolhendo o canto, PULAR, a cena sai da tela, nada gravado) |
| `lance3d_shots` | O jogo de verdade, com 13 capturas e 0 falhas: menu principal, nova carreira, calendário, partida, CHUTAR abre o 3D, swipe por toque, gol contado antes da cena, chute sem gol (ERRO ou DEFESA) com o placar sem mudar, impedimento no minicampo, a partida continua, opção desligada e fim de jogo na carreira |
| `pixel3d_lab_test` | 45 verificações e 18 capturas, 0 falhas (o laboratório continua funcionando) |
| Demais suítes | `replay_card_shots`, `save_shots`, `shot_kinds_shots`, `match_shots`, `celebration_shots`, `hd_anim_shots`, `nav_audit` (0 falhas), `layout_audit` (0 falhas), `touch_audit` (0 falhas) e `monkey`: todas sem erro de script |
| Observação | As configurações do ambiente de teste (`settings.json`) tinham ficado com animações reduzidas e velocidade 1,6, deixadas pelo robô `monkey`. Isso derrubava 12 verificações de cenas do herói. Elas voltaram ao padrão antes da bateria. Não é defeito do jogo |
| Desempenho | Medido só por software, sem placa de vídeo. Falta medir num aparelho Android real |
