# Auditoria da partida e plano técnico (prompt mestre da experiência de partida)

Data: 06/12/2026. Base auditada: **v21.1** (branch `migration/godot-4.7.2`, Godot 4.7.2).

O prompt pede a auditoria da v19.3. Essa versão é antiga: depois dela vieram a entrada em campo com túnel (v19.5), o goleiro com atributos e o rebote (v20.0), os pênaltis com goleiro (v20.1), a bola parada, os cartões, os acréscimos e a prorrogação (v20.5), o minigame de falta (v20.6) e o polimento de hoje (v21.1). Recriar a partir da 19.3 apagaria tudo isso, o que vai contra a regra "não apagar funcionalidades". Por isso a auditoria e o plano partem da v21.1.

Legenda: **Existe** = funciona e está testado · **Parcial** = existe, mas falta parte do que o prompt pede · **Falta** = não existe.

## 1. Como a partida funciona hoje

- `MatchEngine` (`scripts/match/match_engine.gd`) **monta a partida inteira no começo** (`_build`): a lista `ev` já tem os gols do seu time e do adversário, os quase-gols e os minutos das decisões. O relógio só avança quando a tela pede o próximo evento (`advance`). As decisões do herói (`choose`) é que podem mudar o placar.
- `MatchScreen` (`scripts/ui/screens/match_screen.gd`) puxa os eventos (`_step`), mostra a narração (`_add_line`), anima o campo (`_live_play`) e chama as cenas.
- `PitchView` (`scripts/ui/pitch_view.gd`) desenha o campo inteiro (22 jogadores, juiz e bandeirinhas) em código, com o jogo corrido (`free_play`), os lances de decisão (`setup`/`play`), o gol narrado (`goal_anim`), o quase-gol (`chance_anim`) e o replay (`replay`, câmera lenta 0,4).
- `GoalScene` (`scripts/ui/goal_scene.gd`): cenas de tela cheia (gol, momento especial, entrada em campo, lesão, vitória, derrota, empate, título, contratação).
- **Garantia que já existe:** as cenas visuais nunca decidem o resultado. O gol narrado só é mostrado depois de o motor ter decidido o gol, e o jogo corrido nunca marca (`_do_pass` devolve a bola ao goleiro no terço final). Isso atende à regra "não mostrar gol quando a simulação decidiu defesa".

## 2. Situação por seção do prompt

| Seção | Situação | O que existe (arquivo) | O que falta |
|---|---|---|---|
| 2 Apresentação do confronto | Parcial | `MatchScreen._intro`: estádio com zoom, refletores, torcida, escudos entrando, VS com clarão, competição, estádio, clima, noite, herói com contorno dourado, faixas de cinema, "toque para pular" | Rodada, mandante e visitante escritos, horário; os escudos são do banco mundial ou desenhados (`CrestArt`), nunca escudos oficiais |
| 3 Escalações | Parcial | `PitchView.lineup` mostra o **seu** time num 4-3-3 com nomes, antes do jogo (`_pre`) | Adversário, banco, números, overall, capitão, goleiro em destaque, alternar entre os times. **Ver limitação no item 3** |
| 4 Entrada em campo | Parcial | `GoalScene._entrance` + `WalkOut` (v19.5): túnel, torcida, bandeiras, luz, o herói e o time entrando. Só nos jogos grandes (estreia, finais, continental, seleção) e fora da velocidade turbo | Árbitros, o adversário entrando, alinhamento, capitães |
| 5 Cerimônia | Falta | Só o apito em `_begin` | Times alinhados, capitães, goleiros, bola no centro, árbitro, apito |
| 6 Movimentação | Parcial | Forma do time que acompanha a bola, pressão, passada pela velocidade real (v19.7), corrida inclinada (v21.0), condução com toques (v21.1), juiz na diagonal, bandeirinhas | Aceleração e desaceleração explícitas, desarmes e dribles no jogo corrido, variações de comportamento |
| 7 Chute e trajetória | Parcial | Altura com sombra no chão (`ball_h`), giro dos gomos, rastro em fita (`trail`), quique, rede balançando, trave, chute em três tempos (v21.1), falta com curva (v20.6), pênalti (v20.1) | Curva nos chutes de jogo, tipos de chute com trajetória própria (colocado, forte, rasteiro, de primeira, cabeceio, cruzamento) |
| 8 Câmera | Parcial | Câmera segue a bola, zoom 1,1 nos lances, tremor no chute e no gol, câmera no gol durante o gol narrado | Zoom na comemoração, enquadramento do goleiro nas defesas |
| 9 Comemoração | Parcial | Cena `GoalScene.play` nos gols do herói; no gol narrado (v21.1) o artilheiro corre à bandeirinha e o time abraça (cerca de 2 s) | Duração de 5 a 7 s, nome do autor e da assistência no campo, variações (joelhos, torcida), adversário cabisbaixo |
| 10 Reações | Parcial | Torcida comemora e faz "uuuh", LED "GOOOL", goleiro salta | Frustração de quem perdeu a chance, goleiro comemorando a defesa, reação do adversário |
| 11 Replay | Parcial | `PitchView.replay` (câmera lenta, selo REPLAY, faixas) após o gol do herói; "Melhores momentos" no fim (`MatchScreen._replay`, com FECHAR) | Replay depois dos gols narrados e das grandes defesas, zoom, pular com toque |
| 12 Goleiros | Parcial | Espera, posicionamento lateral, salto para os dois lados (`_dive`), luvas, goleiro em pixel art nos pênaltis | Encaixe, espalmada, defesa rasteira, levantar, reação depois do gol |
| 13 Escanteio, falta, pênalti, substituição, cartão | Parcial | Escanteio e falta como lances (v20.5), minigame de falta com barreira (v20.6), pênaltis completos (v20.1), faixa de substituição, cartões no motor | Animação da substituição e do cartão no campo (árbitro mostrando o cartão) |
| 14 Intervalo | Parcial | Cena do vestiário com prancheta (v21.1) e escolha do técnico | Estatísticas do primeiro tempo (ver item 4) |
| 15 Apito final | Parcial | Cenas de vitória, derrota, empate e título (`GoalScene.play_end`), tela final com estatísticas, nota, melhores momentos, entrevista | Melhor jogador da partida, cena de classificação e de eliminação |
| 16 Áudio | Parcial | `AudioManager` com 40+ efeitos, torcida, apito, chute, rede, "uuuh", trilhas por contexto | Som de passe distinto, controle para não empilhar o mesmo som |
| 18 Estados | Parcial | `_intro_done`, `_starting`, `running`, `pending`, `_anim_token`, camadas que somem com a tela (`_free_with_screen`) | Um controlador de etapas único (as 13 etapas do prompt) |
| 19 Android | Existe | Opção de animações reduzidas e velocidade 1x, 1,6x e 2,5x; desenho em código sem texturas novas | Medição num celular real (depende de você) |

## 3. Limitação: escalação do adversário

- O **seu** elenco existe no save (`s.squad`, 17 jogadores criados pelo jogo em `LeagueSys.make_squad`, com nome, posição, número, overall, idade e capitão).
- O **adversário não tem elenco em lugar nenhum**: o banco mundial de clubes (`data/world`, 3.476 clubes reais, fontes CC0) só tem nome, país, cidade, estádio e liga, sem jogadores. O motor usa apenas a força do adversário (`O`) e o goleiro (`KeeperSys`).
- Também não há formação por clube: o campo usa 4-3-3 para o seu time e 4-4-2 para o adversário.
- Usar jogadores reais exigiria uma fonte com licença e uso de nomes de pessoas reais, que este projeto evita.
- **Decisão do produtor (06/12/2026): elenco fictício fixo.** Cada clube recebe um elenco fictício (18 jogadores) criado pelo mesmo gerador de nomes do seu elenco, com formação fixa, guardado na carreira (`s.opp_sq`) e sempre o mesmo. Nenhum jogador real. Implementado na v21.2 (`Lineups`).

## 4. Limitação: estatísticas no intervalo

`MatchEngine.match_stats` sorteia posse, finalizações e faltas no fim do jogo. Para mostrar estatísticas no intervalo sem que elas mudem no fim, é preciso acumulá-las durante a partida (a partir dos eventos que já existem: gols, quase-gols, decisões, cartões e impedimentos) e o fim passa a usar os mesmos números. Isso não muda resultado nem save.

## 5. Plano por versões

Cada versão passa pela bateria completa (testes um de cada vez), gera APK assinado, imagem de prévia e zip, e é enviada ao GitHub com o relatório.

| Versão | Etapas do prompt | Conteúdo |
|---|---|---|
| 21.2 (entregue) | 2, 3 e 5 | Controlador de etapas da partida (`MatchFlow`); abertura com rodada, mandante e visitante; escalações dos dois times no campo tático (titulares, banco, números, overall, capitão, goleiro, alternar entre os clubes); cerimônia antes do apito (times alinhados, capitães, árbitro, bola no centro). Pular e animações reduzidas respeitados |
| 21.3 (entregue) | 4 e 6 | Entrada em campo dos dois times com árbitros em todos os jogos (versão curta nos jogos comuns); movimentação com aceleração e desaceleração, desarmes e dribles no jogo corrido |
| 21.4 (entregue) | 8 e parte da 9 | Câmera com zoom no chute, na rede e acompanhando o artilheiro (sem sair do campo); comemorações animadas na cena do gol (joelhada, salto, aviãozinho, céu) com companheiros |
| 21.7 (entregue) | 7, 9 e 10 | Tipos de chute com trajetória própria no gol narrado (colocado com curva, forte, rasteiro, de primeira e cabeceio depois de cruzamento); placa com o autor e o passe; reações (quem levou o gol de mãos na cintura, quem perdeu a chance com as mãos na cabeça, goleiro vibrando na defesa). As versões 21.5 e 21.6 foram usadas nas animações novas do herói |
| 21.9 (entregue) | 12 | Goleiro com encaixe, espalmada, defesa rasteira, levantar e reação; câmera fechando nele na defesa |
| 22.0 (entregue) | 11 e 13 | Replay depois dos gols narrados e das grandes defesas (pula com toque, não mexe no relógio); substituição e cartão animados no campo, com o árbitro mostrando o cartão e a placa do quarto árbitro |
| 21.7 | 14 e 15 | Estatísticas acumuladas (intervalo e fim com os mesmos números), melhor jogador da partida, cenas de classificação e eliminação |
| 21.8 | 16, 19 e 20 | Áudio (passe, controle de repetição), desempenho e a rodada final de testes de todas as etapas |

## 6. Regras que valem para todas as versões

- Nada de escudos, uniformes ou nomes protegidos: escudos desenhados pelo `CrestArt` ou do banco mundial já usado.
- Nenhuma cena muda resultado, relógio ou placar: as cenas só mostram o que o `MatchEngine` já decidiu.
- O save não muda de formato sem migração testada; carreiras antigas continuam abrindo.
- Animações reduzidas e velocidade da partida são respeitadas em todas as cenas novas.
