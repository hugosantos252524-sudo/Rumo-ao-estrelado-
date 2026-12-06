# Testes: Evolução 2.0

Só aparece aqui o que foi executado de verdade, com o resultado obtido.

## Ambiente

| Data | Teste | Comando | Resultado |
|---|---|---|---|
| 06/12 | gdtoolkit instalado | `gdlint --version` | 4.5.0 |
| 06/12 | Análise estática | `gdlint scripts` | 1.627 avisos de estilo (1.441 de linha longa), 0 erros de sintaxe |
| 06/12 | Parse | `gdparse scripts/ui/shootout.gd` | OK |
| 06/12 | Servidor MCP de Godot | `npx @coding-solo/godot-mcp` | **Não executado**: bloqueado pela proteção de permissões da sessão |

## Jogo (versão 21.4: câmera no gol, comemorações animadas e escudos originais, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 800 OK, 0 falhas (20 verificações novas em `_v214_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.485 dias, 4.123 partidas, 317 transferências) |
| `crest_gallery` | 16 verificações OK, 0 falhas; 58 ms por escudo de 96 px |
| Capturas | 107 + 10 + 18 + 12 + 16 + 3 + 13 + 12 + 14 (`celebration_shots`) + 5 galerias de escudos |
| Erros de lambda e de script | 0 |

**Biblioteca de assets:** a pesquisa foi refeita só com termos de futebol tradicional. Itens de futebol americano e de outros esportes foram movidos para `QUARENTENA_ASSETS/` (fora da biblioteca, do APK e do GitHub). A busca no código confirmou que nada do jogo usava esses arquivos.

**Verificações novas:**
- **Câmera:**
  - O foco centraliza o lance.
  - Perto da bandeira de escanteio, o quadro não sai do campo.
  - Sequência do gol: zoom acima de 1,15 no chute e acima de 1,55 na rede, acompanha o artilheiro e volta a 1,0.
  - Uma decisão no meio do lance devolve a câmera.
  - Com animações reduzidas, não há zoom.
- **Comemoração:**
  - Os 4 estilos rodam no gramado, com 2 companheiros visíveis.
  - No salto, o herói sobe mais de 10% da tela e pousa.
  - A joelhada é animada, e o "céu" para no quadro 3.
  - Cada estilo termina sozinho.
  - A assistência usa o "céu".
  - Com animações reduzidas, nada se mexe.
- **`hold`:** congela o quadro pedido.
- **Escudos:**
  - Mais de 100 mil combinações; o mesmo ID dá o mesmo escudo.
  - 48 sementes geram 48 escudos diferentes.
  - Os cantos ficam transparentes.
  - Valores ruins são corrigidos.
  - As 5 versões saem diferentes, e os 22 emblemas também.
  - O cache funciona.

## Jogo (versão 21.3: entrada em campo em todos os jogos, desarmes e dribles, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 780 OK, 0 falhas (20 verificações novas em `_v213_tests` e nos testes da cerimônia e da partida ao vivo) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script |
| `stress` | rc=0, 0 problemas (10 carreiras, 19.960 dias, 4.023 partidas, 293 transferências) |
| Capturas | 107 telas + 10 da partida + 18 das cenas da vida + 12 da abertura + 16 da vitrine + 3 folhas de poses + 13 do polimento + 12 do pré-jogo (`lineup_shots`: túnel, fila e entrada do jogo grande) |
| Erros de lambda e de script | 0 |

**Verificações novas:**
- **Entrada em campo:**
  - Todos começam no túnel e a arbitragem sai primeiro.
  - A saída é em fila: os primeiros já estão no campo enquanto os últimos ainda saem, e o árbitro chega ao centro.
  - Pular no meio da entrada não deixa ninguém no túnel.
  - Sem entrada (jogo grande), as fases são alinhamento, capitães e apito.
  - Na partida de verdade: jogo comum com `PLAYER_ENTRANCE` e depois `TEAM_ALIGNMENT`, ninguém preso no túnel depois do apito, e a entrada fica entre as escalações e o alinhamento.
  - Jogo grande: o adversário e o árbitro entram junto, e a cena termina sozinha.
- **Movimento:**
  - Parado, o jogador acelera aos poucos e chega à velocidade máxima.
  - Freia ao chegar sem passar do ponto, inclusive correndo a toda (quem pressiona e a comemoração).
  - Quem leva drible perde o passo.
- **Duelos:**
  - Em 200 encostadas, saem desarmes (a bola muda de dono) e dribles.
  - O herói nunca perde a bola no jogo corrido.
  - No jogo corrido de verdade, o marcador chega e sai duelo, sem parar o jogo e sem cena de gol.

**Achados durante a fase:**
- **Freada linear passava do alvo.** Com a aceleração limitada, a primeira versão da freada (proporcional à distância) fazia quem pressiona e quem comemora passar do ponto. Trocada por uma freada física: a velocidade é limitada para ainda parar no alvo, e o freio é mais forte que a aceleração.
- **Artilheiro se afastava da bandeirinha.** Na comemoração, o artilheiro era empurrado para longe da bandeirinha: além do lance dele, ele também seguia o alvo "abraçar o artilheiro", que era ele mesmo. Agora só o lance move o artilheiro enquanto está ativo.
- **Teste de duelos dependia da sorte.** Ele contava desarmes em 14 s de jogo corrido, e numa rodada deu 0. Trocado por 200 encostadas controladas, mais uma conferência no jogo corrido de verdade.
- **Adversário escondido na entrada do jogo grande.** Na captura, a fila do adversário ficava escondida atrás do nosso time. As filas foram separadas: o adversário à esquerda, o árbitro no meio e o nosso time à direita. Depois disso, `lineup_shots` e `test_runner` rodaram de novo (12 capturas; 780 OK).

## Jogo (versão 21.2: confronto, escalações dos dois times e cerimônia, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 760 OK, 0 falhas (40 verificações novas em `_v212_tests` e no teste da partida ao vivo) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.380 dias, 4.119 partidas, 312 transferências) |
| Capturas | 107 telas + 10 da partida + 18 das cenas da vida + 10 da abertura + 16 da vitrine + 3 folhas de poses + 13 do polimento + 9 do pré-jogo (`lineup_shots`, nova) |
| Erros de lambda e de script | 0 |

Verificações novas: elenco fictício do adversário sempre igual para o clube e sem mexer no sorteio do jogo; 11 titulares com goleiro, 7 reservas, números únicos, um capitão, nenhum com o nome do herói; guardado na carreira; clube mais forte mantém os jogadores e sobe o overall; limite de 24 elencos; save grava e lê os elencos; save antigo sem elencos abre e ganha o elenco; 5 formações com 10 jogadores de linha nos dois campos e a mesma posição de antes no 4-4-2 e no 4-3-3; seu time com goleiro, herói na vaga dele, capitão e banco; herói no banco quando o técnico não confia; nomes repetidos com a inicial do sobrenome; cena das escalações (mandante, alternar, consulta não fecha sozinha, FECHAR, modo automático, animações reduzidas, não escreve no elenco salvo); campo ao vivo com o 3-5-2 do adversário e 22 em campo; vaga da escalação vira o jogador certo no campo; cerimônia (filas no meio-campo, capitães com o árbitro e a bola, pular com toque, saída de bola no centro); controlador de etapas (uma cena por vez, trava liberada só pela dona, trava esquecida não segura a partida, 13 etapas); na partida de verdade: abertura, escalações com o relógio parado, passagem sozinha para o visitante, cerimônia com o relógio parado, saída de bola e a ordem PRE_MATCH_INTRO, LINEUP_PRESENTATION, TEAM_ALIGNMENT, KICKOFF, LIVE_GAMEPLAY.

Achados durante a fase:
- A cena das escalações escrevia um campo auxiliar dentro do elenco salvo do adversário. Corrigido antes da bateria (a vaga vem do índice; há um teste para isso).
- O banco de reservas aparecia vazio: rótulos com quebra de linha dentro da grade ficavam com altura zero. Corrigido (sem quebra, com reticências).
- No começo da revelação, o texto era desenhado com tamanho de fonte zero (avisos no log). Agora o texto só aparece quando o círculo já tem tamanho.
- O capitão ainda não tinha chegado ao árbitro quando a verificação rodava. A fase dos capitães ficou mais longa (1,4 s) e eles andam mais depressa até o árbitro.
- A auditoria de navegação acusou uma segunda função `go` (no controlador de etapas). Renomeada para `mark`; a auditoria voltou a 0 falhas.
- Dois nomes iguais no time ("Wesley") ganharam a inicial do sobrenome. Com time de uniforme amarelo, o goleiro passa a usar verde na cena.
- `intro_shots` gerou 10 capturas em vez de 12: as capturas da barra de carregamento só são tiradas enquanto o carregamento dura, e desta vez ele terminou mais rápido (7,23 s). Nada mudou na abertura.
- Depois das correções finais, `nav_audit`, `test_runner` e `lineup_shots` rodaram de novo, um de cada vez: 0 falhas, 760 OK, 9 capturas.

## Jogo (versão 21.1: conversas da segunda leva e polimento da partida, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 720 OK, 0 falhas (39 verificações novas em `_v211_dialog_tests` e `_v211_match_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script |
| `stress` | rc=0, 0 problemas (10 carreiras, 21.220 dias, 4.293 partidas, 331 transferências) |
| Capturas | 107 telas + 10 da partida + 18 das cenas da vida + 12 da abertura + 16 da vitrine + 3 folhas de poses + 13 do polimento (`polish_shots`, nova) |
| Erros de lambda e de script | 0 |

Verificações novas: 16 conversas (4 por personagem) com 4 respostas e promessas válidas; sem emoji; condições novas e o preenchimento de clube, patrocinador e rival; promessa ao rival quebrada (calor +3, confiança cai, cobrança); promessa à diretoria cumprida (confiança +6, humor feliz); promessa à torcida quebrada (popularidade −4, torcida irritada); promessa ao patrocinador cumprida (bônus de duas semanas do maior contrato no extrato); troca de clube (diretoria e torcida recomeçam, rival e patrocinador lembram); save antigo sem os dados novos; chute em três tempos; condução; intervalo (placar, falas, cena, pular, animações reduzidas); gol narrado com artilheiro, comemoração, saída de bola, gol sofrido e lance de decisão no meio da festa.

Achados durante a fase:
- A saída da cena do intervalo chamava a animação de saída sem `await` quando o jogador pulava. Corrigido antes da bateria.
- Um quase-gol começando no meio da comemoração podia deixar o artilheiro parado na bandeirinha. Agora ele volta para a forma do time quando a festa acaba, e o quase-gol encerra o gol narrado anterior.
- Na primeira bateria, 2 verificações novas falharam por tempo (cedo demais para os companheiros chegarem; e a bola já tinha andado depois da saída de bola). O jogo estava certo; o teste foi ajustado e o `test_runner` rodou de novo sozinho.
- A trava de segurança do `test_runner` passou de 200 s para 320 s (a suíte já leva cerca de 215 s).

## Jogo (versão 21.0: vitrine do herói e jogadores do campo, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 681 OK, 0 falhas (9 verificações novas em `_v210_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script |
| `stress` | rc=0, 0 problemas (10 carreiras, 19.855 dias, 4.027 partidas) |
| Capturas | 107 telas + 10 da partida + 18 das cenas da vida + 12 da abertura + 16 da vitrine (`showcase_shots`, nova) + 3 folhas de poses (`fig_shots`, nova) |
| Erros de lambda e de script | 0 |

Verificações novas: os 3 sprites da vitrine têm o tamanho certo; a tela de criação mostra a vitrine com o herói e o estilo escolhidos e troca a jogada quando o estilo muda; as 6 jogadas completam o ciclo em menos de 7 s; poeira e efeitos não se acumulam entre ciclos; remover a vitrine no meio da jogada não deixa nós para trás; com animação reduzida o herói fica parado; a inclinação da corrida só mexe acima do quadril; a comemoração no campo tem 3 variações.

Achados durante a fase:
- Na primeira versão da corrida de lado, os dois braços eram desenhados por cima do tronco e pareciam cruzados no peito. Agora o braço do lado de lá vai atrás do tronco, mais escuro, e os ombros ficam juntos de perfil.
- O primeiro ciclo da vitrine calculava o percurso antes de o contêiner dar a largura de verdade ao painel. Agora espera um quadro. A bateria foi reiniciada do zero depois dessa correção.
- O tempo da abertura até o menu, com tela virtual, ficou igual ao da v20.9 (7,6 s com renderização por software).

## Jogo (versão 20.9: abertura, carregamento e brilhos, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 672 OK, 0 falhas (7 verificações novas) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.485 dias, 4.143 partidas) |
| Capturas | 107 telas + 10 da partida + 18 quadros das cenas da vida + 12 quadros da abertura (`intro_shots`, nova) |
| Erros de lambda e de script | 0 |

Verificações novas: a abertura da HUGO GAME STUDIO aparece no carregamento; o herói conduz a bola na barra; o carregamento chega ao menu sozinho (com a abertura, cerca de 3,3 s sem placa de vídeo); os 4 sprites novos têm o tamanho certo; o brilho do menu some nas duas pontas; nenhum script volta a pintar a cor final no ponto errado do gradiente; a barra não volta para trás; nenhum texto em `data/` tem emoji.

Achados durante a fase:
- **Brilhos com faixa branca dura** (defeito antigo, visto na faixa dos corredores do menu): o Godot reordena os pontos do gradiente ao acrescentar um ponto, e `set_color(1, ...)` pintava o ponto do meio. A ponta final ficava branca e opaca. Confirmado num script do próprio Godot (antes: 0 → 0 → 1; depois: 0 → 0,45 → 0) e corrigido em 5 arquivos.
- Com renderização por software (xvfb), a primeira versão do carregamento andava a 6 ms de carga por quadro e demorava. O lote agora acompanha o tempo do quadro.
- 5 falas do Hugo ainda tinham emoji. Removidos.
- Os roteiros de captura passaram a esperar o menu de verdade: a instabilidade de `match_shots` vista na v20.8 (5 de 10 telas numa rodada) não se repetiu.

## Jogo (versão 20.8: cenas e sprites da vida pessoal, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 665 OK, 0 falhas (15 verificações novas em `_v208_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0, 0 erros de script (depois da correção abaixo) |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.800 dias, 4.229 partidas) |
| Capturas | 107 telas (4 novas: as cenas do convite, do compromisso, da discussão e das pazes) + 10 da partida (`match_shots`) + 18 quadros das cenas (`life_shots`, nova) |
| Erros de lambda e de script | 0 |

Vida pessoal no stress: 1.174 compromissos chegaram ao dia; o robô foi a 316 e faltou a 858. Houve 667 discussões, e 620 de 4.229 partidas (14,7%) começaram com a cabeça cheia. Gols por jogo: Atacante 0,68 e 0,67, Meia 0,39 a 0,54, Volante 0,18 e 0,17, Zagueiro 0,19 e 0,16. A v20.8 não mexe no motor da partida (só no visual), então a diferença para a v20.7 é a variação normal entre rodadas.

Verificações principais de `_v208_tests`: os 8 sprites novos carregam com o tamanho certo; as metades do coração partido encaixam no coração inteiro; ir ao compromisso e fazer as pazes devolvem a cena com título, herói e cores do clube; a discussão e o convite viram momento com cena (com a queda no próximo jogo e a data); faltar e brigar no fim do dia mostra a cena da discussão na tela, que termina sozinha; cada uma das 4 cenas roda sozinha (uma segunda não se empilha) e dura entre 1,5 e 6 segundos; trocar de tela durante a cena não quebra nada e o resultado aparece; com animações reduzidas não há cena; a narração da discussão na partida leva o efeito "sem foco".

Achados durante a fase:
- Aspas escapadas de um jeito que o GDScript não aceita deixaram o arquivo de testes sem compilar na primeira rodada. Corrigido.
- O robô achou um erro real: se a tela mudasse durante a cena "VOCÊ FOI!", o painel do dia já tinha sido liberado quando a cena acabava. Agora o resultado aparece mesmo assim, e um teste novo cobre o caso.
- Uma rodada de `match_shots` ficou no menu e salvou só 5 de 10 telas; as duas rodadas seguintes, sem mudança no roteiro, salvaram as 10. Fica anotado como instabilidade do roteiro de captura, não do jogo.
- O aviso "Nodes with non-equal opposite anchors" do Godot aparece nas cenas, como já aparecia nas cenas de gol (mesma base, `GoalScene._base`). Não muda nada na tela.

## Jogo (versão 20.7: vida pessoal, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 650 OK, 0 falhas (22 verificações novas em `_v207_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0 |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.275 dias, 4.133 partidas) |
| Capturas | 103 telas (4 novas: compromisso no dia, aviso no INÍCIO, calendário e detalhe do dia) + 10 da cena `match_shots` |
| Erros de lambda e de script | 0 |

Vida pessoal no stress (o robô escolhe as opções do dia ao acaso): 1.107 compromissos chegaram ao dia; ele foi a 284 e faltou a 823. Houve 602 discussões, e 570 de 4.133 partidas (13,8%) começaram com a cabeça cheia. Gols por jogo: Atacante 0,69 e 0,73 (v20.6: 0,71 e 0,75), Meia 0,39 a 0,52 (0,44 a 0,54), Volante 0,16 e 0,19 (0,18 e 0,21), Zagueiro 0,14 e 0,17 (0,17 e 0,23). A queda pequena é o efeito esperado da discussão sobre um robô que falta a três de cada quatro compromissos. Quem vai ou faz as pazes antes do jogo não perde nada.

Verificações principais de `_v207_tests`: catálogo válido; save antigo sem o campo novo; convite num dia permitido dos próximos 7, um por vez, com calendário válido e notificação; convite mantido quando o calendário é refeito numa transferência e ausente na temporada nova; ir às bodas num dia de treino (família +, € −200, energia −7, técnico −2); faltar ao jantar (humor dela cai; discussão em 62% de 200 tentativas, chance de 60%); penalidade de 5% (Frio 2,5%, Temperamental 6,5%); motor com −5 pontos em todas as decisões e aviso na narração; fazer as pazes numa folga; encontro furado vira discussão; rotina automática para no dia do compromisso; save e carga.

Achados durante a fase:
- O primeiro rascunho guardava os dados em `s.pers`, que já é a personalidade do jogador: a tela JOGADOR deu erro no teste de navegação. O campo virou `s.pessoal`, e o stress agora confere a cada dia que a personalidade continua intacta.
- Uma temporada nova copiava convites da anterior pelo número do dia. Corrigido e testado.
- Lesionado também pode ir a um compromisso (sem a falta anotada pelo técnico).

## Jogo (versão 20.6: cobrança de falta, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 628 OK, 0 falhas (22 verificações novas em `_v206_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0 |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.275 dias, 4.115 partidas) |
| Capturas | 99 telas + 10 da cena `match_shots` (6 novas: decisão, mira, efeito, força, voo e resultado da falta) |
| Erros de lambda e de script | 0 |

Calibragem no motor (`scripts/tests/fk_calib.gd`, 3 repetições de cada falta com chute direto em 600 partidas por posição). Conversão do chute de falta:

| Posição | v20.5 (sem minigame) | Sem tocar | Ao acaso | Médio | Bom | Craque |
|---|---|---|---|---|---|---|
| Atacante | 16,4% | 14,1% | 13,7% | 15,7% | 20,4% | 24,0% |
| Meia | 15,0% | 13,0% | 12,7% | 13,5% | 19,5% | 21,8% |
| Volante | 12,1% | 10,9% | 10,6% | 14,0% | 17,4% | 19,3% |
| Zagueiro | 11,8% | 9,3% | 10,3% | 13,2% | 13,7% | 18,1% |

Perfis: "médio" mira num canto ao acaso e acerta a força 60% das vezes; "bom" usa o efeito para contornar a barreira e acerta 75%; "craque", 90%. Na primeira rodada o jogador médio convertia 1,8 ponto a menos que na v20.5. Por isso entrou uma base de +2 pontos para toda cobrança com força na zona.

Simular o resto, o robô e o stress não usam o minigame. A falta deles é sorteada como na v20.5, e um teste confirma que o resultado é idêntico com a mesma semente. Gols por jogo no stress: Atacante 0,71 e 0,75, Meia 0,44 a 0,54, Volante 0,18 e 0,21, Zagueiro 0,17 e 0,23.

Achados durante a bateria:
- Numa rodada, o teste antigo "stinger troca a tela no meio da passagem" mediu 0,10 s, quando o normal fica entre 0,35 e 0,37 s. Foi um travamento de quadro no início da medição: o código não mudou, e na rodada seguinte o teste passou. Fica registrado como teste sensível ao tempo.
- Se a partida for simulada (pela aba) enquanto a falta está aberta, o motor devolve um lance vazio. A tela agora só se atualiza nesse caso, sem erro.

## Jogo (versão 20.5: partidas, Godot 4.7.2)

| Teste | Resultado |
|---|---|
| `test_runner` | 606 OK, 0 falhas (20 verificações novas em `_v205_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` (robô) | rc=0 |
| `stress` | rc=0, 0 problemas (10 carreiras, 20.695 dias, 4.194 partidas) |
| Capturas | 99 telas + 4 da cena nova `match_shots` (escanteio, acréscimos, prorrogação) |
| Erros de lambda e de script | 0 |

Calibragem: o mesmo robô (sempre a opção mais provável) jogou partidas com o motor da v20.3 e com o da v20.5, com as mesmas carreiras.

| Posição | Gols por jogo (v20.3 → v20.5) | Placar médio do time |
|---|---|---|
| Atacante (2 × 5.000 partidas) | 0,163 → 0,156 e 0,156 → 0,149 (−4%); assistências +10% | igual (1,45 x 1,20) |
| Meia (1.500) | 0,094 → 0,109 | igual |
| Volante (1.500) | 0,049 → 0,060 | igual |
| Zagueiro (1.500) | 0,026 → 0,037 | igual |

Parte dos lances de chute do atacante virou escanteio ou falta. Meias, volantes e zagueiros ganharam chances nas bolas paradas. No stress (robô que escolhe ao acaso): Atacante 0,63 e 0,70, Meia 0,40 a 0,53, Volante 0,19 e 0,22, Zagueiro 0,18 e 0,19.

Achado: o teste de rebote usava a mesma data nas 120 partidas, e por isso a mesma semente. Qualquer mudança na ordem dos sorteios zerava o resultado. Agora cada partida tem um dia diferente (52 rebotes em 120).

## Jogo (versão 20.1)

| Teste | Resultado |
|---|---|
| `test_runner` | 483 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0, 0 erros de script |
| `monkey` (robô) | rc=0, 0 erros |
| `stress` (temporadas simuladas) | rc=0, 0 erros |
| Capturas de tela | 95 telas geradas, 0 erros |
| Export do APK | assinado e verificado (`apksigner`): versionCode 2010, versão 20.1 |

## Itens obrigatórios do Prompt 2.0 (seção 14) e onde já são cobertos

| Item | Coberto hoje por |
|---|---|
| Criar, carregar, salvar e migrar carreira antiga | `test_runner` (gameplay, saves e migrações das v14, v15.2 e v19.2) |
| Equipar, desequipar, comprar e aplicar bônus | `test_runner` (`_equip_tests`) |
| Concluir e falhar missão | `test_runner` (`_v202_tests`) e `stress` (robô aceita, recusa e desiste) |
| Consequência de diálogo | Parcial: eventos e relações. Completo na Fase 5. |
| Avançar calendário e simular partida | `test_runner`, `stress` e `policy_sim` |
| Executar pênaltis | `test_runner` (disputa inteira jogada por robô e `_v201_tests`) |
| Abrir e fechar telas e voltar ao menu | `nav_audit` e `monkey` |
| **Executar no Android** | **Pendente**: precisa de um aparelho (não há celular conectado ao contêiner) |

## Jogo (versão 20.2: missões e saves)

| Teste | Resultado |
|---|---|
| `test_runner` | 538 OK, 0 falhas (55 verificações novas em `_v202_tests`) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0, 0 falhas. Rodados de novo com a tela de missões incluída nas listas de layout e toque |
| `monkey` (robô) | rc=0, 0 erros |
| `stress` (10 carreiras, 21.325 dias, 4.419 partidas) | rc=0, 0 problemas. O robô aceitou, recusou e desistiu de missões; a integridade foi conferida todo dia |
| Capturas de tela | 98 telas (3 novas da tela de missões), 0 erros |
| `gdparse` dos scripts novos | OK |

O que `_v202_tests` cobre:

- catálogo: IDs únicos, 9 categorias, modos de objetivo válidos e textos sem emoji;
- carreira nova nasce com save versão 2 e com as missões automáticas;
- progresso lido dos contadores existentes (`season_stats`, treinos, jogos, nota, sequência de titular);
- concluir (recompensa aplicada), falhar por prazo (com e sem consequência), desistir (com consequência), recusar (respeita o intervalo);
- pré-requisitos de posição, categoria e patrocinador;
- limite de ofertas e de ativas;
- troca de clube cancela a missão do técnico sem penalidade;
- fim de temporada: a missão não cumprida falha e a de temporada reabre na temporada seguinte;
- persistência no save; migração de save v1 (em memória e gravado no disco) sem alterar nada do que existia, e migração idempotente;
- configurações com escrita atômica (S1); falha de save detectada (S4), aviso na tela (S6) e save anterior íntegro.

Efeito no equilíbrio (stress, 10 carreiras no Normal, comparado com a v20.1):

| Medida | v20.1 | v20.2 |
|---|---|---|
| Gols por jogo (Ata / Mei / Vol / Zag) | 0,75 / 0,45 / 0,20 / 0,15 | 0,74 / 0,49 / 0,17 / 0,16 |
| Legado médio | 1.837 | 2.032 |
| Legado por temporada | 90 | 95 |
| Missões cumpridas por carreira | não existia | 148 a 200 (cerca de 8 por temporada) |

As partidas não mudaram. O legado subiu cerca de 6% por temporada por causa das recompensas das missões (XP, dinheiro e reputação). Isso está dentro do esperado para um sistema de recompensas novo, mas com 10 carreiras a variação aleatória também é grande.

Pendente: executar no Android (precisa de um aparelho).

## Jogo (versão 20.3: conversas com memória)

| Teste | Resultado |
|---|---|
| `test_runner` | 586 OK, 0 falhas (`_v203_tests`: conversas, promessas, memória, desconfiança, troca de clube, limite de missões) |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0, 0 falhas |
| `monkey` (robô) | rc=0, 0 erros |
| `stress` (10 carreiras) | 1ª rodada: 45 casos de missões ativas acima do limite, por promessas. Corrigido com `DialogueSys.limit_full`. 2ª rodada: rc=0, 0 problemas |
| Capturas de tela | 99 telas (nova: `30b_conversa_promessa`), 0 erros |
| Revisão de código com agentes | 6 achados corrigidos |

O que `_v203_tests` cobre:

- catálogo de conversas válido e sem emoji;
- uma promessa abre a missão e cumprir, quebrar ou anular muda a relação;
- desconfiança reduz pela metade os ganhos, inclusive o +1;
- conversa de retorno, lembrete de prazo e desistência;
- troca de clube anula as promessas ao técnico e ao elenco sem penalidade e reinicia a memória deles;
- artigos certos ("à imprensa", "ao técnico");
- promessa impossível ou com o limite de missões cheio avisa no painel;
- frequência das conversas no sorteio e pausa entre repetições;
- save v3 com migração de saves antigos.

Equilíbrio: gols por jogo Ata 0,71, Mei 0,46, Vol 0,19, Zag 0,16 (v20.2: 0,74 / 0,49 / 0,17 / 0,16). A diferença está dentro da variação entre rodadas.

**Dependência de ordem achada nesta rodada:** com dados limpos, a dica do Hugo da tela inicial abria antes do pedido de notificações, e 2 verificações falhavam ("AGORA NÃO fica registrado" e "o jogo não insiste"). No contêiner de desenvolvimento a dica já tinha sido vista, então o problema não aparecia. O teste agora desliga as dicas durante essa verificação e restaura a configuração depois.
