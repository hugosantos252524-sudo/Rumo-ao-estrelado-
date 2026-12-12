# FASE 05 — PIXEL 3D ESTÁDIOS, TORCIDA, CLIMA E GRANDE FINAL (v22.7)

Princípio: **a partida já sabe onde, quando e com que tempo vai ser jogada; o estádio 3D só mostra.**
Nada é sorteado de novo, nada vai para o save, a animação não decide nada.

## 1. De onde vem cada coisa

| O que a cena mostra | De onde vem (sistema que já existia) |
|---|---|
| Clima (sol, nublado, chuva, calor) | `MatchEngine.weather` (sorteado pelo motor no início do jogo, como sempre) |
| Noite | `MatchEngine.night` (pontapé a partir das 20:00) |
| Dia / tarde | `MatchEngine.kick` (horário do `CalendarSys.kickoff`): antes das 17h = dia, depois = tarde |
| Porte do estádio | competição (`ms.comp`) + categoria (`s.stage`) + fase da copa (`s.cup.st`) / continental (`s.cont.st`) |
| Cores da torcida e das bandeiras | `Data.team_colors` do mandante e do visitante |
| Nome do estádio | campo `estadio` dos 8 times fictícios da liga (`Data.league_team`) |
| Placar compacto e telão | `ms.sc`, `ms.minute_txt`, tempo de jogo |

Tudo é montado em `P3DAtmosphere.of(ms, s)` (scripts/match/pixel3d_atmosphere.gd), que só lê.

## 2. Portes de estádio

| Porte | Quando | O que tem |
|---|---|---|
| **pequeno** | base (sub-17 / sub-20) na liga, torneio regional | 3 fileiras atrás do gol, arquibancada de um lado só, cobertura de zinco, alambrado, árvores, 4 postes baixos, 60% de lotação, 6 bandeiras |
| **médio** | liga profissional; copa até as quartas | o estádio de antes (6 fileiras, dois lados, 4 torres de luz), 16 bandeiras |
| **grande** | liga com time da casa forte (força ≥ 72), copa a partir da semifinal, continental, seleção | dois anéis, cobertura com refletores, faixa azul, telão com o placar, 26 bandeiras |
| **final** | última fase da copa / continental | o grande com faixa vermelha, letreiros FINAL, 40 bandeiras (algumas douradas), fogos de artifício |

Torcida: o lado da casa nas cores do mandante; o setor do visitante (atrás do gol, à direita) nas
cores do visitante. Quatro tons de pele. Torcida e bandeiras vibram juntas com o lance.

Placas de publicidade e telão: só "HUGO GAME STUDIO" / "RUMO AO ESTRELATO" e o placar. Nenhuma
marca, escudo, uniforme ou estádio real.

## 3. Horário e clima

- **Dia**: céu claro, refletores apagados.
- **Tarde**: céu alaranjado, refletores acesos.
- **Noite**: o fundo escuro de antes (sem atmosfera, a cena fica exatamente como na v22.6).
- **Nublado**: céu cinza, sombras fracas.
- **Chuva**: céu cinza, gramado molhado (mais escuro e azulado), chuva em partículas que acompanha a câmera.
- **Calor**: luz mais quente e forte.

## 4. Entrada em campo e cerimônia (cena nova: `scenes/labs/pixel3d_stadium_lab.tscn`)

```
 _pre_kickoff (match_screen)
   abertura > escalações >
   [Lances em 3D ligado e velocidade normal]
       Stadium3D.play(entrada | curta) ---- false (não abriu / travou) ----> entrada antiga (cinema 2D nos jogos grandes)
       |  jogo grande: plano geral (nome do estádio, competição, horário, clima)
       |               > túnel inflável vermelho, árbitro e os dois times em fila
       |               > alinhamento de frente para a câmera, torcida em pé, faixa "TIME x TIME"
       |  jogo comum:  plano geral > alinhamento (4 s)
       v
   minicampo começa do alinhamento (TEAM_ALIGNMENT) > apito (KICKOFF)

 _finish (título conquistado)
   Stadium3D.play(cerimonia) ---- false ----> cena antiga do título (GoalScene "titulo")
       plano geral do estádio da final > o herói caminha até o pódio e ergue a taça
       > arco CAMPEÃO, confete, fogos, faixa "CAMPEÃO!" com o nome da taça
```

- PULAR (ou tocar na tela) termina a cena na hora.
- O relógio da partida fica parado durante a entrada (etapa PLAYER_ENTRANCE da transmissão).
- A cena é carregada em segundo plano quando a partida abre e reaproveitada (montada uma vez só).
- Mesma proteção contra queda dos lances 3D (`CrashGuard "lance3d"`): se o aparelho fechar o jogo
  dentro da cena, na próxima abertura o 3D desliga sozinho.
- Desligar "Lances em 3D" (ou animações reduzidas) volta tudo para as cenas de antes. Nenhuma opção nova.
- Perfil ECONÔMICO: torcida menor, chuva com menos gotas, menos confete, sem brilho dos refletores.

## 5. O que NÃO mudou

- MatchEngine, calendário, save, SAVE_VERSION, contadores: intactos. Nenhum campo novo no save.
- A entrada antiga (cinema 2D e minicampo) e a cena antiga do título continuam no código como reserva.
- Os lances 3D (Fases 01 a 04) só ganharam o estádio, o céu, o clima e o placar compacto da partida.

## 6. Arquivos

| Arquivo | O quê |
|---|---|
| scripts/match/pixel3d_atmosphere.gd (novo) | porte, horário, clima, cores, placar compacto a partir da partida |
| scripts/match/stadium_3d.gd (novo) | carrega, mostra e guarda a cena do estádio; play() devolve false se não abrir |
| scripts/labs/pixel3d_stadium_lab.gd + .tscn (novos) | entrada (túnel inflável, alinhamento) e cerimônia (pódio, taça, confete, fogos) |
| scripts/labs/p3d_world.gd | estádio por porte, torcida com cores dos times, bandeiras, céu, chuva, fogos |
| scripts/labs/p3d_art.gd | tons de pele da torcida, shader das bandeiras |
| scripts/labs/p3d_rig.gd | animações novas: caminhar, aplaudir, erguer a taça, pular |
| scripts/labs/pixel3d_goal_lab.gd, pixel3d_play_lab.gd | aplicam a atmosfera e mostram o placar compacto |
| scripts/ui/screens/match_screen.gd | passa a atmosfera para as cenas; entrada e cerimônia 3D com reserva |
| scripts/ui/immersive_mode_manager.gd | "Estadio3D" conta como atividade |
| scripts/tests/p3d_atmos_shots.gd, p3d_stadium_shots.gd (novos) | testes com capturas |

## 7. Testes

- `p3d_atmos_shots`: os 4 portes, 3 horários e 4 climas; chuva só com chuva; refletores; telão;
  fogos só na final; placar compacto; mesma atmosfera não remonta; perfil econômico; partida de
  verdade usa o clima e o horário do motor; nada novo no save.
- `p3d_stadium_shots`: entrada completa, curta, PULAR, cerimônia (taça erguida, confete, CAMPEÃO);
  na carreira: entrada antes do apito sem o relógio andar, ordem escalações > entrada > alinhamento >
  apito, cena montada uma vez, cerimônia no estádio da final, reserva quando a cena não abre.
- `test_runner` (_v227_tests): regras de porte, horário, final, sigla, placar, reserva.

Desempenho medido só no xvfb (computador, sem placa de vídeo). **Não está aprovado em Android**:
precisa ser testado num aparelho real (principalmente grande estádio + chuva e a cerimônia).
