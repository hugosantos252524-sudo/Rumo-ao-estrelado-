# FASE 02 — PIXEL 3D MATCH INTEGRATION (v22.3)

Princípio: **o jogador decide a intenção, o MatchEngine decide o resultado, a cena 3D só mostra.**

## 1. Fluxo do lance

```
 Partida (match_screen)            Lance3D / laboratório 3D            MatchEngine
 ----------------------            ------------------------            -----------
 jogador toca na opção de chute
        |
        v
 P3DMatchBridge.can_interact() --- não (cabeceio, falta, escanteio,
        |                          3D desligado, "só assistir") ----> fluxo antigo (minicampo / v22.1)
        | sim
        v
 Lance3D.play_live(host, opts, resolver)
        |                          cena já pré-carregada (thread) e reaproveitada (pool)
        |                          câmera + herói com a bola
        |                          espera o gesto (deslizar 3,5 s / tocar 6 s)
        |                                  |
        |                     gesto -> intent_from_swipe()  /  canto -> intent_simple()
        |                     sem gesto -> o herói chuta sozinho (intent vazio)
        |                                  |
        |                                  v
        |                          resolver(intent)  ------------------> choose(i, {}, intent)
        |                                                                 p base (atributos, contexto)
        |                                                                 + intent_mod (±8 pontos no máximo)
        |                                                                 sorteio pelo RNG da partida
        |                                                                 trave (hash determinístico)
        |                                                                 rebote (_try_rebound)
        |                                  <------------------------------ res {gol, saved, post, ...}
        |                          outcome_of(res) -> GOL / DEFESA / TRAVE / ERRO / IMPEDIMENTO
        |                          a cena encena o resultado já decidido
        |                          (defesa com rebote: espalma e avisa "A BOLA SOBRA NA ÁREA")
        v
 resultado volta (uma única vez) -> placar, narração, estatísticas, destaques, carreira
 falhou / tempo esgotado antes do chute -> ms.choose(i) (simulação original)
```

## 2. O que foi feito

| Item | Onde |
|---|---|
| Ponte partida ↔ 3D (tipos de chute, gesto → intenção, modificador, resultado) | `scripts/match/pixel3d_match_bridge.gd` (novo) |
| `choose(idx, fk, intent)` com modificador limitado; trave decidida pelo motor sem consumir o RNG | `scripts/match/match_engine.gd` |
| Lance ao vivo, pool da cena, pré-carregamento em thread, proteção contra chamada dupla e tempo esgotado | `scripts/match/lance_3d.gd` |
| Encenação forçada pelo resultado do motor, TRAVE, IMPEDIMENTO, rebote, controles na tela | `scripts/labs/pixel3d_goal_lab.gd` |
| Partida chama o lance ao vivo e cai na simulação original se algo falhar | `scripts/ui/screens/match_screen.gd` |
| Configurações | `scripts/ui/screens/more_screens.gd` |

### Tipos de chute
Colocado, forte, rasteiro, por cobertura, voleio, de primeira (cabeceio continua no minicampo). Cada tipo usa um atributo real do jogador (fin, for, dec) — nenhum atributo novo.

### Resultados
GOL, DEFESA (com rebote quando o motor gera o rebote), ERRO (para fora), TRAVE e IMPEDIMENTO.

### Modo simplificado e configurações
Em *Mais › Configurações*, com o lance 3D ligado:
- **Chute em 3D:** deslizar o dedo · tocar no canto (simplificado: três botões) · só assistir (comportamento da v22.1).
- **Cinemáticas do lance 3D** (câmera lenta e comemoração longa).
- **Efeitos do lance 3D** (100% / 50% / desligados).
- **Qualidade do 3D** (automática / alta / econômica).

## 3. Garantias
- O gol é registrado uma vez: o resolvedor só pode ser chamado uma vez por lance.
- A animação nunca decide: a cena recebe o resultado pronto do motor.
- A intenção do jogador muda a chance em no máximo 8 pontos percentuais; a chance final fica entre 3% e 96%.
- A trave usa um hash do estado da partida, então a sequência de sorteios do motor não muda.
- Nada da cena 3D é salvo. `SAVE_VERSION` não mudou. Nenhum campo novo no save.
- Se o 3D falhar, travar ou passar do tempo, a partida segue pela simulação original.

## 4. Desempenho
- A cena é carregada em segundo plano ao abrir a partida e reaproveitada em todos os lances (não recarrega).
- Entre os lances fica escondida, sem processar e com o SubViewport parado.
- Ao sair da partida é liberada (`Lance3D.dispose()`).
- Desempenho em aparelho real ainda **não** foi medido.

## 5. Testes
- `test_runner`: bloco "Fase 02" (ponte, motor, modificador, trave, rebote, uma única resolução, fallback, cena some, configurações).
- `p3d_live_shots` (xvfb, partida real): gesto com mouse → gol contado uma vez; resultado igual ao do motor; modo tocar no canto; trave; 3D desligado → minicampo; estatísticas; tela de configurações.
- `lance3d_shots` roda no modo "só assistir" para preservar a bateria da v22.1.
