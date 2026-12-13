# Visual Upgrade 2.0: Fase 1 (auditoria do personagem original)

HUGO GAME STUDIO · The Football Life: Rumo ao Estrelato · Godot 4.7.2 (estável) · Android em pé (9:16)

**Situação (v24.2):** Fase 12 feita: bateria completa, robô com três sementes novas sem problemas, duas correções na troca automática de qualidade. As Fases 1 a 12 estão feitas no código. **Falta o teste em celular real** para declarar o desempenho aprovado no Android.

**v24.1:** Fase 11 feita no código (qualidade BAIXA, MÉDIA e ALTA; a ALTA tem mais torcida, partículas e sombra nítida com o mesmo pixel). **Desempenho no Android não medido em aparelho real**: falta testar num celular antes de considerar aprovado. A Fase 12 aguarda.

**v24.0:** Fase 10 feita (rastro da bola, borda escura na câmera lenta, letreiro do gol com entrada e aviso do swipe pulsando; tudo desligado com animações reduzidas).

**v23.9:** Fase 9 concluída: câmera atrás da rede no gol e faixa de TV com o autor do gol e o placar lido do MatchEngine.

**v23.8:** rede do gol com molas (estufa, a onda corre e assenta sozinha) e três comemorações novas escolhidas pelo tipo do gol.

**v23.7:** Fases 7 e 8 feitas (pé de apoio preso ao chão: deslizamento abaixo de 20% no carregamento, no campo ao vivo e no `gait_test`; comemoração sem flutuar; goleiro, árbitro e bola com mais detalhe).

**v23.6:** Fase 6 feita (luz de preenchimento suave sem sombra, cor por horário e clima; sombra só nos perfis médio e alto).

**v23.5:** Fase 5 feita (arquibancadas com escadas, mureta e parede de fundo; placas com moldura e nas laterais; refletores com lâmpadas).

**v23.4:** Fase 4 feita (gramado com ladrilho de 44 m e faixas visíveis; linhas com largura mínima na tela).

**v23.3:** Fase 3 feita (uniformes: gola, punho, faixa da meia com cor que contrasta e número com contorno). Ficou de fora da Fase 3 o "listras sem tremer" do plano: as listras continuam como estavam.

**Situação anterior (v23.2):** Fase 1 feita. Fase 2 feita em parte:
- sem a sombra do refletor no corpo;
- contorno fechado nos cantos.

Na 23.2 também entraram dois pedidos diretos do dono, fora das fases:
- a tela de carregamento toca a sequência inteira antes do menu;
- o menu principal novo da referência.

A Fase 3 (uniformes) entrou na 23.3.

Ficaram para depois desta fase as mãos, a legibilidade do rosto e o volume do cabelo H14 na frente.

As Fases 9 a 12 aguardam.

Esta fase só audita. Nenhum modelo, material, animação ou cena do jogo foi alterado por ela.

Foram criados três itens:
- a sonda `visual_audit_probe`, que fotografa e mede o personagem;
- o backup dos recursos do personagem;
- este documento.

## 1. Onde está o personagem da imagem

O jogador da imagem enviada é o **`P3DRig`** (`scripts/labs/p3d_rig.gd`) com a aparência padrão da tela de carregamento: cabelo H14, camisa listrada vermelha e preta e chuteira laranja. É o mesmo boneco de todas as cenas 3D:

| Onde aparece | Arquivo |
|---|---|
| Tela de carregamento 3D | `scripts/loading/loading_stage_3d.gd` |
| Campo ao vivo (treino) | `scripts/live/live_field.gd` |
| Lance 3D dentro da partida (gol, defesa, construção) | `scripts/match/lance_3d.gd` → `scripts/labs/pixel3d_goal_lab.gd`, `pixel3d_play_lab.gd`, `pixel3d_defense_lab.gd` |
| Entrada no estádio, árbitro e bandeirinhas | `scripts/labs/pixel3d_stadium_lab.gd` |
| Criador de jogador | `scripts/player_creator/creator_screen.gd` |

**Não existe arquivo de modelo (.glb, .obj) nem textura pintada.** O personagem é gerado por código, e a fonte única de verdade é esta:

| Parte | Onde | Como é feita |
|---|---|---|
| Malha e geometria | `PlayerLook.parts()` (`scripts/player_creator/player_look.gd`) | 37 caixas (`BoxMesh`), cerca de 444 triângulos. O desenho 2D (`AvatarArt`) usa as mesmas caixas. |
| Cabelo, barba e acessórios | `PlayerLook.head_boxes()` + `data/players/creator_library.json` | Caixas por estilo (24 cabelos, 7 barbas) |
| Rosto | `AvatarArt.face_layer()` | Imagem gerada a 2 px/cm (cerca de 48x56 px), num plano à frente da cabeça. 11 expressões. |
| Materiais | `P3DArt.mat()` (`scripts/labs/p3d_art.gd`) | `StandardMaterial3D` toon e sem brilho, um por cor e reaproveitado. No jogador de referência são 5 materiais. |
| Contorno preto | `P3DArt.outline_mat()` | Segunda passada com `grow` de 1,8 cm e faces de trás |
| Esqueleto | `P3DRig._build()` | Sem `Skeleton3D`: são 11 nós em hierarquia (quadril, tronco, cabeça, braços, antebraços, coxas, canelas) mais as mãos e o pé direito. A medida de cada nó vem de `PlayerLook.joint_offsets()`. |
| Animações | `P3DRig._make_lib()` | 26 animações do jogador de linha e 16 do goleiro. A tela de carregamento acrescenta 3 (`ld_olha`, `ld_olha_gol`, `ld_cruza`). São poses-chave interpoladas e assadas a 30 quadros por segundo, numa biblioteca compartilhada por todos os bonecos. |
| Sombra no chão | `P3DRig.shadow` | Mancha redonda sob o quadril, além da sombra do refletor |
| Luz | `P3DWorld` (`scripts/labs/p3d_world.gd`) | Um `DirectionalLight3D` (refletor ou sol) com sombra ortogonal de 4096 px. A tela de carregamento acrescenta duas luzes pontuais: a principal e a de recorte. |
| Imagem final | `P3DArt.PIXEL_POST` | O 3D é desenhado a 1/2 ou 1/3 da resolução e passa por um shader que reduz a paleta. É isso que dá o aspecto pixel art. |

## 2. Fotos da auditoria

Para gerar as fotos, rode `xvfb-run godot --path . --resolution 720x1280 res://scenes/tests/visual_audit_probe.tscn -- out=<pasta>`.

A sonda fotografa:
- o giro do jogador (frente, 3/4, lado e costas);
- o rosto;
- a coxa com e sem sombra, e com cada luz desligada;
- o jogador de dia, à tarde e à noite;
- 12 quadros de animação.

As folhas de contato desta auditoria foram enviadas junto com o relatório.

## 3. Problemas encontrados (medidos, não estimados)

### 3.1 A mancha marrom na coxa (a da imagem enviada)
- **Causa confirmada:** é a sombra do refletor caindo no próprio jogador.
  - A sonda roda a tela de carregamento de verdade e fotografa cada momento duas vezes, com a sombra do refletor ligada e desligada (`palco=1`).
  - Com a sombra ligada, a bermuda e os braços projetam manchas marrons pontilhadas na coxa, na camisa e no pescoço. Desligada, o jogador fica limpo.
  - O pontilhado vem do filtro suave da sombra, reduzido pela paleta do pixel art.
- **Correção prevista (Fase 2):** os blocos do jogador continuam projetando sombra no gramado, mas deixam de receber a sombra do refletor no próprio corpo (`disable_receive_shadows` no material dos jogadores). Vale para todas as cenas 3D, porque é o mesmo boneco.
- **Primeira hipótese, descartada:** "luz pontual". As primeiras fotos da sonda pegaram o jogador de costas (orientação trocada), e lá a luz pontual fazia uma faixa diagonal. De frente, que é como ele aparece no jogo, a faixa não aparece. A sonda já foi corrigida.

### 3.2 Contorno preto quebrado nas bordas
- O contorno é a mesma caixa crescida 1,8 cm pelas normais.
- Como cada face da caixa tem normal própria, os cantos abrem e o contorno sai em degraus, com traço duplo na borda da camisa e do braço.
- Fica bem visível na imagem enviada.
- **Correção prevista (Fase 2):** crescer pelo canto da caixa (shader que empurra cada vértice pelo sinal da posição), em vez de pela normal. A casca fica fechada.

### 3.3 Luz por horário
- De frente, com a orientação certa, o jogador fica bem iluminado de dia, à tarde e à noite (fotos `luz_*`). Não há problema grave aqui.
- O ajuste fino de cor por horário fica para a Fase 6.

### 3.4 Os pés deslizam nas passadas
- **Medida:** em `caminha` e `corrida`, o pé mais baixo (que deveria estar parado no chão) não anda para trás de forma constante em relação ao corpo.
  - Média com sinal: 0,27 m/s na caminhada e 0,83 m/s na corrida.
  - Média do valor absoluto: 1,18 e 4,27 m/s.
  - Ou seja, o pé de apoio vai e volta.
- **Na tela de carregamento**, o `loading3d_test` mede o deslizamento: cerca de 100% do caminho andado.
  - Mudar o ritmo da passada não resolve (110% com o ritmo antigo, 102% com o ajustado).
- **No campo ao vivo**, a referência de velocidade (`live_field.gd`: caminha 1,8, corrida 5,6, sprint 7,6 m/s) não bate com a passada da animação. Por isso o deslizamento se soma.
- **Correção prevista (Fase 7):**
  - refazer as poses de `caminha`, `corrida` e `sprint` com fase de apoio (o pé de apoio recua em linha reta na velocidade do corpo);
  - medir a velocidade natural de cada uma;
  - usar essa velocidade no campo ao vivo e no carregamento.
  - O teste passa a exigir deslizamento abaixo de 20%.

### 3.5 Outros pontos vistos nas fotos

| Ponto | Foto | Fase |
|---|---|---|
| Em `comemora`, os dois pés saem do chão sem pulo: o quadril não desce quando as pernas dobram. | `anim_comemora_030` | 7 |
| Mãos são cubos lisos, sem separação do antebraço. | giro | 2 |
| Rosto em placa de cerca de 48x56 px: os olhos ficam com 2 a 3 px e somem de longe. A sobrancelha e o olho se juntam num traço de três linhas, como na imagem enviada. | `rosto_noite` | 2 |
| O cabelo "Cacheado" (H14) parece liso de frente: os blocos de volume ficam atrás. | giro | 2 |
| Bola: esfera de 10 segmentos com textura de 16x8 px. | todas | 8 |
| Grama: textura de 32x32 px com duas faixas, que se repete de perto. | todas | 4 |
| O árbitro é o mesmo boneco com outro uniforme (só no estádio). O goleiro tem 16 animações próprias. | n/a | 8 |

### 3.6 O que está bom e não deve mudar
- A proporção, a cabeça quadrada, o cabelo em blocos, o uniforme com número e a paleta reduzida.
- Tudo por código: o mesmo boneco veste qualquer aparência do criador e qualquer uniforme de clube sem arquivo novo.
- O custo é baixo: 37 caixas e 5 materiais por jogador, com biblioteca de animação compartilhada.

## 4. Backup

Os arquivos do personagem e de quem o usa foram copiados para `backups/visual_upgrade_2_fase1/`, com somas SHA-256 em `SHA256SUMS.txt`:
- rig, arte, mundo, bola, laboratórios, `PlayerLook`, `AvatarArt`, criador e biblioteca;
- campo ao vivo, carregamento, `Lance3D` e `HeroAnim`.

A pasta tem `.gdignore`: o Godot não lê nem exporta essas cópias, então elas não entram no APK e não duplicam classes.

## 5. Plano das próximas fases (aguarda aprovação)

| Fase | O que muda | Como será validado |
|---|---|---|
| 2 | Personagem: sem a mancha da sombra no corpo, contorno contínuo, mãos, rosto mais legível e cabelo com volume na frente, sempre nas mesmas caixas. | Fotos antes e depois com a mesma câmera. O teste confere 37±N peças e a mesma altura e proporção. |
| 3 | Uniforme: gola, punho, número mais nítido e listras sem tremer. | Fotos. Os uniformes de todos os clubes continuam gerados. |
| 4 | Gramado: textura maior com variação, faixas de corte e linhas mais limpas. | Fotos. O custo por quadro é medido. |
| 5 | Estádios: profundidade das arquibancadas, placas e refletores. | Fotos dos 4 portes. |
| 6 | Luz: cor por horário e preenchimento suave. Sombra só nos perfis médio e alto. | Fotos dia/tarde/noite, perfis baixo/médio/alto. |
| 7 | Passadas com pé preso ao chão, comemoração sem flutuar, transições. | Deslizamento abaixo de 20% no `loading3d_test` e numa sonda nova do campo ao vivo. |
| 8 | Goleiro, árbitro e bola (modelo e textura). | Fotos e testes dos laboratórios. |
| 9 | Câmera e apresentação do gol (junto com as Fases 6 a 10 de `CARREGAMENTO_E_GOL.md`). | Testes do lance. O MatchEngine continua decidindo o gol. |
| 10 | Interface e efeitos discretos. | Auditorias de layout e de toque. |
| 11 | Perfis baixo/médio/alto no Android. | Medição em aparelho real (pendente: não há aparelho aqui). |
| 12 | Bateria completa e correções. | Todos os testes. |

O que não muda em nenhuma fase:
- carreira, saves e `SAVE_VERSION`;
- clubes, competições, calendário e Football Social;
- regras da partida.
