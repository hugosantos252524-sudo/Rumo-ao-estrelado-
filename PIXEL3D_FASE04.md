# FASE 04 — PIXEL 3D DEFENSE & TACTICAL SYSTEM (v22.6)

Princípio: **o motor decide, a defesa reage, o goleiro protege, o jogador participa, a carreira registra.**

## 1. Fluxo do lance defensivo

```
 Partida (match_screen)               Defesa3D / cena de defesa                MatchEngine
 ----------------------               -------------------------                -----------
 jogador toca num lance de DEFESA
 ("Dar o bote", "Dar o carrinho",
  "Antecipar o passe", "Bloquear"...)
        |
        v
 P3DDefenseBridge.can_interact() --- não (falta tática, barreira, bola aérea,
        |                          revide/reclamação, bola parada, 3D desligado,
        |                          "só assistir", modo NENHUM, lance comum no
        |                          modo SÓ OS IMPORTANTES) -----------------------> fluxo antigo (minicampo)
        | sim
        v
 Defense3D.play_live(host, opts, resolver)
        |                          cena pré-carregada (thread) e reaproveitada (pool próprio)
        |                          atacante conduzindo para o seu gol, em arrancadas
        |                          herói entre ele e o gol (temporiza, recua quando ele chega perto)
        |                          companheiro 1: zona (fecha a linha do passe)
        |                          companheiro 2: individual (no atacante que infiltra)
        |                          linha de defesa na altura do bloco (alto 24 m, médio 18 m, baixo 12,5 m)
        |                          anel do tempo do bote embaixo do atacante (verde = distância certa)
        |                          goleiro do SEU time no gol
        |                          espera a ação (gesto 4 s / botões 6 s; ou o atacante chega no herói)
        |                                  |
        |           gesto -> read_gesture() -> defense_intent(tipo, modo, precisão)
        |             até o atacante = BOTE; deslize longo = CARRINHO; na linha do passe = INTERCEPTAR;
        |             para trás = ACOMPANHAR; segurar o dedo parado = NO CORPO (ou PRESSIONAR)
        |             precisão = tempo do bote (distância do atacante na hora do gesto)
        |           botão da posição -> intent_simple()  (precisão média)
        |           sem ação -> o herói defende sozinho (intent_neutral: chance original)
        |                                  |
        |                                  v
        |                          resolver(intent)  ----------------------> choose(i, {}, intent)
        |                                                                     p base (atributos reais, contexto)
        |                                                                     + intent_mod (no máximo 6 pontos)
        |                                                                     sorteio pelo RNG da partida
        |                                                                     cartão: mesmo risco de antes x peso
        |                                                                       do tipo de entrada (foul_mult)
        |                                                                     _def_info(): resultado, goleiro,
        |                                                                       reposição e contra-ataque por hash
        |                                                                       (a sequência de sorteios não muda)
        |                                  <-------------------------------- res {ok, fx, t, defense{type, outcome,
        |                                                                            keeper, dist, chain, in3d}}
        |                          outcome_of(res) -> DESARME / CARRINHO / INTERCEPTACAO / BLOQUEIO /
        |                                             DISPUTA / PRESSAO / MARCACAO / AFASTADO / FALTA /
        |                                             COBERTURA / GOLEIRO / GOL_SOFRIDO
        |                          a cena encena o resultado já decidido
        v
 o3d = Defense3D.last_result -> narração, placar, estatística (o resultado é o do motor)
 contra-ataque: o próximo lance da partida é special.counter (chute -> Fase 02; passe/drible -> Fase 03)
```

Se a cena não abrir (falha ao carregar, tempo esgotado antes da ação), `match_screen` chama
`ms.choose(i)` como sempre: a partida segue pela simulação original.

## 2. Arquivos

| Arquivo | O que faz |
|---|---|
| `scripts/match/pixel3d_defense_bridge.gd` (`P3DDefenseBridge`) | Tipos de ação, botões por posição, gesto -> tipo, tempo do bote, intenção, ajuste da chance, peso no risco de cartão, bloco do time, goleiro do seu time, nome do resultado. Funções puras. |
| `scripts/match/defense_3d.gd` (`Defense3D`) | Pool e contrato da cena (o mesmo do `Play3D`): pré-carga, `play_live`, uma resolução só, falha/tempo esgotado, CrashGuard. |
| `scripts/labs/pixel3d_defense_lab.gd` (`P3DDefenseLab`) + `scenes/labs/pixel3d_defense_lab.tscn` | A cena: estende a da Fase 03 (mesmo campo, jogadores, bola, câmera, PULAR). IA defensiva, anel do tempo, linha do bloco, gestos e a encenação de cada resultado. |
| `scripts/labs/p3d_rig.gd` | Rotação do quadril nas animações (`"_hr"`) e as animações novas. |
| `scripts/match/match_engine.gd` | `def_intent`, `foul_mult` no risco de cartão, `r.defense`, `_def_info()`. |
| `data/matches/match_events.json` | `special.counter`: três lances de contra-ataque. |
| `scripts/ui/screens/match_screen.gd` | Ramo `def3d` no `_choose`, pré-carga e descarte da cena, guarda no `_finish` (nunca registra o fim duas vezes). |
| `scripts/ui/immersive_mode_manager.gd` | `Defesa3D` na lista de atividades (o VOLTAR do Android não troca a tela no meio do lance). |
| `scripts/tests/p3d_def_shots.gd` + `scenes/tests/p3d_def_shots.tscn` | Galeria de resultados + partida de verdade. |
| `scripts/tests/test_runner.gd` (`_v226_tests`) | Ponte, motor, estatísticas, cena com resolvedor falso, rig, saves. |

## 3. Ações defensivas e atributos (nenhum atributo novo)

| Ação | Gesto | Atributo que pesa | Peso no risco de cartão (quando o lance dá errado) |
|---|---|---|---|
| DESARME (bote) | deslize curto até o atacante | Marcação | 1,0 (x1,2 se atrasado) |
| CARRINHO | deslize longo | Marcação | 1,7 (x1,2 se atrasado) |
| INTERCEPTAR | até a linha do passe | Decisão | 0,5 |
| BLOQUEAR | gesto no atacante (lance de bloqueio) | Força | 0,5 |
| NO CORPO | segurar o dedo | Força | 1,25 |
| PRESSIONAR | segurar (sem NO CORPO) | Resistência | 0,6 |
| ACOMPANHAR | puxar para o próprio gol | Velocidade | 0,6 |
| AFASTAR | gesto no atacante (lance de afastar) | Força | 0,8 |

Botões por posição: Atacante/Meia: PRESSIONAR, DESARME, INTERCEPTAR, ACOMPANHAR. Volante: DESARME,
CARRINHO, INTERCEPTAR, NO CORPO, PRESSIONAR. Zagueiro: DESARME, CARRINHO, INTERCEPTAR, BLOQUEAR, NO CORPO.
O lance que o motor ofereceu vem sempre primeiro. Gesto de uma ação que a posição não tem vira o lance oferecido.

O cartão continua sendo o do sistema disciplinar original (`0.22 x temperamento`, vermelho direto
`0.012 x temperamento`, segundo amarelo, terceiro amarelo = suspensão). A Fase 04 só multiplica esse
risco pelo peso do tipo de entrada; sem a cena 3D o peso é 1,0 e a partida é a mesma da 22.5.

## 4. Goleiro

O goleiro do seu time vem do `KeeperSys.of(clube, força do time)` (o mesmo sistema do goleiro
adversário): reflexo, posicionamento, saída e mergulho. A ação na cena (`keeper_action`) é escolhida
pelos atributos com um resumo do lance (hash), sem sorteio:
saída do gol (corre até o atacante e abre o corpo), defesa alta, rasteira, mergulho no canto, defesa com
os pés e espalmada. Antes do chute ele anda até a bissetriz do ângulo (sem teleporte: o teste mede o
deslocamento por quadro). Reposição: com as mãos (lançamento) ou com os pés (tiro longo); espalmada e
defesa com os pés não têm reposição (a bola não ficou com ele).

## 5. Animações novas (P3DRig)

Jogador: `bote`, `carrinho` (corpo deitado, quadril girado), `intercepta`, `bloqueio`, `ombro`,
`queda`, `levanta`, `desequilibrio`. Goleiro: `saida`, `pes`, `lancamento`, `tiro`, `corrida`.
A trilha de rotação do quadril é identidade quando a pose não a usa: as animações antigas ficam iguais.

## 6. Coletivo

- Bloco: `marcacao` ou vencendo depois dos 70' = baixo; `ataque` ou perdendo depois dos 60' = alto;
  senão médio (os planos de jogo que já existiam).
- Marcação individual (companheiro no atacante que infiltra, lado do gol), por zona (na linha do passe),
  cobertura (o companheiro mais perto chega quando o herói é batido), distância mínima de 1,5 m entre
  os defensores, ninguém corre atrás da bola à toa.
- Transição: bola recuperada na cena 3D pode virar contra-ataque (28% das recuperações), no mesmo
  limite por partida das jogadas armadas da Fase 03 (`chain_used`, `CHAIN_MAX = 2`). O próximo lance é
  um `special.counter` (chutar -> finalização 3D da Fase 02; passe/drible -> construção da Fase 03).

## 7. Estatística e save

Desarme = `st.tk`, erro = `st.er`, gol sofrido = placar, cartão = `st.yc` / `s.yc` / `s.susp`: os
mesmos campos de antes, uma vez cada. Nada da cena vai para o save. `SAVE_VERSION` não mudou.
O modo da defesa 3D usa `settings.lance3d_play` (o mesmo das jogadas da Fase 03).

## 8. Desempenho

A cena tem os mesmos 7 jogadores + bola da Fase 03 (nenhuma malha, textura ou luz nova), uma linha de
22 pontos e um anel. Perfil ECONÔMICO automático em aparelho fraco (o mesmo da Fase 03). No xvfb com
renderização por software: cerca de 22 quadros/s na defesa (a medição de verdade precisa de aparelho
Android real).

## 9. Testes (v22.6, executados em sequência, sem compartilhar user://)

| Bateria | Resultado |
|---|---|
| importação | 0 erros de script |
| test_runner (1046 testes, ~49 novos da Fase 04) | 1045 OK, 1 falha conhecida do ambiente (chute forte x colocado com o contêiner a ~40 fps; igual ao v22.5, teste antigo não alterado) |
| p3d_def_shots (galeria de 17 lances + carreira real Volante, seed 2260) | FASE04: 0 falha(s) |
| p3d_live_shots / p3d_play_shots / lance3d_shots | FASE02 0, FASE03 0, LANCE3D 0 |
| hub2_nav / hub2_shots | 0 / 0 |
| pixel3d_lab_test | 45 verificações, 0 falha(s) |
| replay, save, chutes, partida, comemoração, animações HD | sem erros de script |
| layout_audit / touch_audit | 0 / 0 |
| nav_audit (HUB 2.0) | 7 falhas conhecidas (a auditoria antiga toca a barra de baixo, que o HUB 2.0 esconde); na interface clássica: 0 |
| soak_memory | 0 falha(s) |
| robô (1500 passos) | sem erros de script; avisos "dia não avança há 160 ações" são do passeio aleatório (já apareciam em versões antigas) |

Distribuição em 400 lances defensivos simulados: desarme 53, interceptação 55, disputa 51, carrinho 51,
falta 44, cobertura 19, goleiro 46, gol sofrido 81. Contra-ataque em 73 de 400 (com o limite por partida).
