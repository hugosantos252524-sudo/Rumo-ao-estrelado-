# FASE 03 — PIXEL 3D GAMEPLAY EVOLUTION (v22.4)

Princípio: **o motor simula, o jogador participa, os companheiros se movimentam, a câmera apresenta, a carreira registra.**

## 1. Fluxo da jogada

```
 Partida (match_screen)               Jogada3D / cena de construção           MatchEngine
 ----------------------               -----------------------------           -----------
 jogador toca em PASSE ou DRIBLE
        |
        v
 P3DPlayBridge.can_interact() --- não (chute -> Fase 02; falta, escanteio,
        |                          3D desligado, "só assistir", modo NENHUM,
        |                          lance comum no modo SÓ OS IMPORTANTES) ---> fluxo antigo (minicampo)
        | sim
        v
 Play3D.play_live(host, opts, resolver)
        |                          cena pré-carregada (thread) e reaproveitada (pool)
        |                          herói com a bola, 2 companheiros, 3 marcadores, goleiro
        |                          companheiros: apoio, infiltração, amplitude, desmarque
        |                          marcadores: pressão, marcação, linha de passe
        |                          espera a ação (gesto 4 s / botões 6 s)
        |                                  |
        |           gesto -> read_gesture() -> pass_intent / dribble_intent
        |           (destino, companheiro, trajetória pontilhada, anti-gesto duplo)
        |           botão de contexto -> intent_simple()  (PASSE, PASSE LONGO, DRIBLE, PROTEGER BOLA...)
        |           sem ação -> o herói decide sozinho (intenção neutra: chance original)
        |                                  |
        |                                  v
        |                          resolver(intent)  ----------------------> choose(i, {}, intent)
        |                                                                     p base (atributos reais, contexto)
        |                                                                     + intent_mod (no máximo 6 pontos)
        |                                                                     sorteio pelo RNG da partida
        |                                                                     disputa e jogada armada por hash
        |                                                                     (a sequência de sorteios não muda)
        |                                  <-------------------------------- res {ok, fx, play{type, dispute, chain, mate}}
        |                          outcome_of(res) -> PASSE / ASSISTENCIA / CHANCE / INTERCEPTADO /
        |                                             DESARME / DUELO / DRIBLE / PROTEGIDA / GOL / IMPEDIMENTO
        |                          a cena encena o resultado já decidido
        |                          CHANCE: aparece FINALIZAR
        v
 resultado volta (uma única vez) -> placar, narração, estatísticas (assistência em st.a), carreira
        |
        | jogada armada (chain): o motor colocou a próxima jogada da partida = chance na área
        v
 FINALIZAR -> a partida segue direto para a chance -> CHUTAR abre a finalização 3D da Fase 02
 falhou / tempo esgotado antes da ação -> ms.choose(i) (simulação original)
```

## 2. O que foi feito

| Item | Onde |
|---|---|
| Ponte partida ↔ jogada 3D: tipos de passe e drible, botões de contexto, gesto → intenção, modificador, disputa, resultado | `scripts/match/pixel3d_play_bridge.gd` (novo) |
| `choose(idx, fk, intent)` aceita intenção de passe e drible; `_play_info()` (tipo, disputa, jogada armada, companheiro) | `scripts/match/match_engine.gd` |
| Jogada armada: banco de decisões "buildup" (chance na entrada da área) | `data/matches/match_events.json` |
| Cena de construção: companheiros e marcadores com IA simples, indicador de destino, trajetória, anti-gesto duplo, encenação de cada resultado, FINALIZAR | `scripts/labs/pixel3d_play_lab.gd` + `scenes/labs/pixel3d_play_lab.tscn` (novos) |
| Jogada ao vivo: pool, pré-carregamento, chamada única, tempo esgotado | `scripts/match/play_3d.gd` (novo) |
| A partida abre a jogada 3D e cai na simulação original se algo falhar; FINALIZAR abre a Fase 02 | `scripts/ui/screens/match_screen.gd` |
| Configurações: passes e dribles em 3D | `scripts/ui/screens/more_screens.gd` |

### Tipos de passe (atributo real usado)
| Tipo | Botão | Atributo |
|---|---|---|
| Curto | PASSE | Passe |
| Longo | PASSE LONGO | Visão |
| Em profundidade | EM PROFUNDIDADE | Visão |
| De primeira | DE PRIMEIRA | Decisão |

### Tipos de drible
Drible curto (Drible), corte para a esquerda e para a direita (Drible), mudança de direção (Velocidade), PROTEGER BOLA (Força) e finta (Decisão). Nenhum atributo novo.

### Disputas
Desarme, interceptação, duelo físico, proteção de bola e impedimento. Quem decide é o motor; a cena só mostra quem chegou primeiro.

### Gesto
- Passe: arraste da bola até o companheiro (ou para o espaço). Distância, rapidez e bola no espaço definem o tipo; a precisão é o quanto o destino ficou perto do companheiro.
- Drible: arraste para o lado (corte), para trás (proteger), zigue-zague (finta) ou toque curto.
- Só o primeiro gesto válido vale. Gesto curto demais é ignorado e a cena espera outro.

### Quando a jogada abre em 3D (Configurações › Passes e dribles em 3D)
- **SÓ OS IMPORTANTES** (padrão): jogada especial, lance com chance de chute, último lance, rebote ou fim de jogo apertado (75' em diante, diferença de até 1 gol). O jogador não controla todo passe.
- **TODOS**: todo passe e drible.
- **NENHUM**: tudo no minicampo, como antes.

## 3. Garantias
- A animação nunca decide: a cena recebe o resultado pronto do motor.
- O resolvedor é chamado uma vez por jogada; assistência e gol contam uma vez, nas estatísticas que já existem.
- A intenção muda a chance em no máximo 6 pontos percentuais; a chance final fica entre 3% e 96%.
- Disputa, jogada armada e companheiro saem de um hash do estado da partida: a sequência de sorteios do motor não muda.
- Jogada armada só em jogada feita na cena 3D, no máximo 2 por partida. No minicampo, com o 3D desligado ou na simulação, a partida é exatamente a de antes.
- Nada da cena 3D é salvo. `SAVE_VERSION` não mudou. Nenhum campo novo no save.
- Se o 3D falhar, travar ou passar do tempo, a partida segue pela simulação original.

## 4. Desempenho
- A cena é carregada em segundo plano ao abrir a partida e reaproveitada em todas as jogadas.
- Entre as jogadas fica escondida, sem processar e com o SubViewport parado.
- Ao sair da partida é liberada (`Play3D.dispose()`).
- Desempenho em aparelho real ainda **não** foi medido.

## 5. Testes
- `test_runner`: bloco "Fase 03" (ponte, gesto, modificador, motor, disputas, assistência, jogada armada, cena, anti-gesto duplo, pool, falha, tempo esgotado, saves).
- `fase03_runner`: só o bloco da Fase 03 (iteração rápida).
- `p3d_play_shots` (xvfb): partida de verdade com passe por gesto, drible por botão, jogada armada → FINALIZAR → finalização 3D da Fase 02, modo NENHUM e Configurações, com capturas.
