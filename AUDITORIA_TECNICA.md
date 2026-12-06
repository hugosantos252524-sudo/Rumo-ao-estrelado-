# Auditoria técnica: RUMO AO ESTRELATO MOBILE

Data: 06/12/2026. Versão auditada: 19.9 (código 1990).
Escopo: Fases 1 e 3 do "Prompt Mestre: Evolução Total". Nenhum arquivo de jogo foi alterado durante esta auditoria.
Backup feito antes de qualquer mudança: `backup-pre-evolucao-v19.9-20261206-0123.zip`, com 2.086 arquivos e 48,7 MB, guardado fora do projeto, em `/home/user/backups/`.

## 1. Identificação do projeto

| Item | Valor (conferido) |
|---|---|
| Motor | Godot 4.3.stable.official (`config/features = 4.3, GL Compatibility`) |
| Linguagem | Apenas GDScript. Sem C#, sem GDExtension e sem plugins nativos ativos no APK |
| Renderizador | `gl_compatibility` (desktop e mobile), `low_processor_mode = true`, `max_fps = 60` |
| Scripts | 89 arquivos `.gd`, cerca de 24.200 linhas |
| Cenas | 40 `.tscn` |
| Dados | JSON em `data/` (5,2 MB): times, banco mundial de clubes, eventos, lances, vida, itens, conquistas |
| Assets | 41 MB em `assets/` (arte, áudio, fontes, fundos, cartas, elenco) |
| APK | 81 MB, assinado, com as arquiteturas armeabi-v7a e arm64-v8a, pacote `com.hugogamestudio.rumoaoestrelato.godot` |

### Autoloads

| Autoload | Arquivo | Papel |
|---|---|---|
| Data | `scripts/core/data.gd` | Carrega e normaliza os JSON |
| Assets | `scripts/core/assets.gd` | Texturas, ícones e cache |
| SaveManager | `scripts/save/save_manager.gd` | Slots, backup, migração e configurações |
| GameManager | `scripts/core/game_manager.gd` | Estado da carreira (`s`), dia a dia, ações e partida |
| AudioManager | `scripts/audio/audio_manager.gd` | Barramentos, música com crossfade, SFX em pool, ambiente e vibração |

Os demais sistemas são módulos estáticos com `class_name`, por exemplo `MatchEngine`, `EquipSys`, `RelationshipSys`, `VidaSys` e `BoardSys`.

## 2. Situação de cada sistema

| Sistema | Situação | Onde fica |
|---|---|---|
| Criação de jogador, 5 heróis com sprites e animações | Implementado | `creation_screen.gd`, `hero_anim.gd`, `data/players/hero_anim.json` |
| Calendário, rotina diária e eventos | Implementado | `calendar/`, `career/events.gd`, `game_manager.gd` |
| Treino interativo (minigames) | Implementado | `training/`, `ui/train_drill.gd` |
| Partida narrativa com escolhas | Implementado (motor de probabilidades, não simulação física) | `match/match_engine.gd`, `ui/screens/match_screen.gd` |
| Visual de TV da partida (campo, jogadores, bola, goleiros) | Implementado; os goleiros são apenas visuais | `ui/pitch_view.gd` |
| Disputa de pênaltis interativa | Implementado | `ui/shootout.gd` |
| Cenas de gol, vitória, derrota, empate e apresentação | Implementado | `ui/goal_scene.gd` |
| Liga, copas, continental, seleção e rival | Implementado | `club/`, `career/continental.gd`, `regional.gd` |
| Transferências e contratos | Implementado | `transfer/transfers.gd`, `more_screens.gd` |
| Inventário RPG, loja e patrocínio | Implementado | `equip/`, `shop_screen.gd`, `inventory_screen.gd` |
| Vida pessoal (namoro, família, imóveis, garagem, investimentos) | Implementado | `career/vida.gd`, `relationship/`, `life_screen.gd` |
| Médico e lesões | Implementado | `career/medical.gd`, `more_screens.gd` |
| Notificações no jogo | Implementado | `notify/` |
| Notificações nativas Android (plugin) | **Parcial**: o código está pronto, mas não foi injetado no APK; depende de decisão do usuário (tarefa 38) | `NOTIFICACOES.md` |
| Diálogos | Implementado em JSON simples, sem editor nem condições declarativas | `data/dialogues/*.json`, `data/life/talks.json` |
| Aposentadoria, legado e Hall da Fama | Implementado | `career/legacy.gd` |
| Dificuldade | Implementado (Fácil, Normal, Difícil e outros) | `career/difficulty.gd` |

## 3. Saves: o que existe

O sistema de saves já é robusto:

- 3 slots em `user://saves/slot_N.json`.
- **Escrita atômica**: grava em `.tmp`, relê e valida o JSON, e só então renomeia o `.tmp` por cima do arquivo principal.
- **Backup** `.bak` da versão anterior. Ao carregar, se o principal estiver corrompido, usa o `.bak`.
- `_sanitize` remove valores que o JSON não suporta. `fix_types` devolve os inteiros ao tipo original.
- `migrate()` acrescenta campos novos sem apagar nada: dificuldade, diretoria, relacionamentos, vida pessoal e correção de ligas ímpares.
- Testes automáticos de migração de saves antigos (`test_runner.gd`, linhas 198, 903 e 1185).

### Problemas e riscos encontrados

| # | Problema | Risco | Proposta |
|---|---|---|---|
| S1 | `settings.json` é gravado direto, sem `.tmp` | Baixo: só perde preferências, nunca a carreira | Escrita atômica igual à dos slots |
| S2 | `SAVE_VERSION` continua em 1; as migrações dependem da presença de campos | Médio: funciona, mas não há histórico explícito de versão | Subir para 2 e manter as regras por presença de campo, porque são seguras e idempotentes |
| S3 | A migração do inventário (`EquipSys.ensure`) fica em `GameManager.load_slot`, fora de `migrate()` | Baixo: lógica de migração espalhada | Chamar também dentro de `migrate()`. A chamada é idempotente |
| S4 | O retorno de `DirAccess.rename_absolute` não é verificado | Baixo: no Android a troca é atômica, mas uma falha passaria em silêncio | Verificar o código de erro, manter o `.bak` e avisar o jogador |
| S5 | Não há save durante a partida: o jogo fecha no meio de um jogo e o progresso do jogo é perdido | Médio (escolha de projeto: a carreira volta ao início do dia) | Opcional: um "ponto de retomada" no intervalo, avaliado na Fase 10 |
| S6 | Falha de save só aparece no log (`push_error`) | Médio: o jogador não fica sabendo | Sinal `save_failed` com aviso na tela, conceito do godot-save-system (MIT) |

## 4. Partida e goleiros

- **Motor narrativo** (`MatchEngine`):
  - Os gols dos dois times são sorteados no início por Poisson, a partir da força dos times (`T` contra `O`), do mando e do papel tático.
  - As decisões do jogador usam `prob()`, que combina atributo, fôlego, confiança, moral, habilidades, traços, clima, papel, pressão, dificuldade, ritmo, ponto fraco e "defesa já leu".
- **Não existe uma entidade "goleiro adversário"** no motor. A qualidade dele está diluída em `O`. Nas chances do jogador, nenhum atributo de goleiro (reflexo, posicionamento, mergulho) interfere. O texto "O goleiro defende" aparece num sorteio fixo de 60% nos pênaltis perdidos.
- **Disputa de pênaltis** (`Shootout`):
  - O canto do mergulho é aleatório.
  - `hero_kick` decide pelo canto escolhido, pela força e por um sorteio.
  - `auto_chance` usa só a força dos times. O goleiro não tem atributos próprios.
- **Visual** (`PitchView`): o goleiro acompanha a bola com `lerp` (35% do deslocamento lateral). É apenas visual.

O espaço para evolução é grande e o risco é baixo: um módulo de goleiro com atributos derivados da força do adversário, ligado a `prob()`, à disputa de pênaltis e à narração. Os detalhes estão no plano, na seção 9.

## 5. Desempenho e Android

- Já otimizado:
  - `low_processor_mode`, que só redesenha quando algo muda;
  - limite de 60 fps;
  - renderizador de compatibilidade;
  - shaders por nó.
- Testes de robô (monkey) e de stress (temporadas completas) rodam sem erros de script.
- **Não medido em aparelho real**: FPS, memória e aquecimento. Só há testes em headless e no xvfb. Uma medição no aparelho é recomendada; os detalhes estão na seção 9.
- O APK tem 81 MB porque leva duas arquiteturas. Gerar APKs separados por ABI, ou um AAB para a Play Store, reduziria o download. O AAB exige o "gradle build" com o modelo Android instalado.
- **Pendente de verificação**: a Play Store exige um target SDK recente para apps novos e atualizações. O preset atual deixa `min_sdk` e `target_sdk` vazios, o que usa o padrão do modelo do Godot 4.3. Esses campos só têm efeito com o gradle build. Isso precisa ser conferido antes de uma publicação na loja. Não é um problema para instalar o APK direto.
- `pitch_view.gd` tem 1.451 linhas e 20 pontos de `queue_redraw`. Ele só redesenha durante os lances, o que é aceitável. Fica como candidato para medir com perfil.

## 6. Qualidade do código

- Apenas 1 TODO/FIXME no código (em `game_manager.gd`).
- Duplicações:
  - a migração está dividida entre `SaveManager.migrate` e `GameManager.load_slot` (item S3);
  - os textos de diálogo estão em três lugares: `dialogues/coach.json`, `dialogues/hugo.json` e `life/talks.json`.
- Arquivos grandes, candidatos a dividir no futuro (sem urgência): `pitch_view.gd` (1.451 linhas), `match_screen.gd` (1.252) e `more_screens.gd` (1.053).
- Pontos de integração estáveis:
  - `MatchEngine.prob()` e `choose()`;
  - `Shootout.hero_kick()` e `auto_chance()`;
  - `SaveManager.migrate()`;
  - `GameManager.do_action()`;
  - `AudioManager.sfx()` e `set_context()`.

## 7. Testes existentes (resultado real do v19.9)

| Teste | Resultado |
|---|---|
| `test_runner` | 457 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0 |
| `monkey` | rc=0 |
| `stress` | em execução no momento desta auditoria (no v19.8: 0 problemas) |
| Screenshots | 95 telas esperadas (resultado do v19.9 pendente) |

Não testado: aparelho Android real (desempenho, toque físico, notificações nativas).

## 8. Diagnóstico resumido

O jogo é completo e estável. A estrutura de saves já tem os recursos que os repositórios pesquisados oferecem: escrita atômica, backup e migração. As maiores oportunidades reais são:

1. **Goleiro com atributos próprios** no motor narrativo e na disputa de pênaltis (maior ganho de jogabilidade).
2. **Rebote e segunda bola** depois de uma defesa (variedade de lances).
3. **Curva de cansaço** mais realista, que pesa no fim do jogo.
4. **Pênalti**: deriva da mira com força alta e tempo de reação do goleiro (mais habilidade, menos sorte).
5. **Saves**: settings atômico, `SAVE_VERSION` 2, aviso visível de falha de save e migração centralizada.
6. **Ferramenta de desempenho** só para desenvolvimento (contador de FPS e memória fora do APK de produção).
7. **Medição em aparelho real** e APK menor.

## 9. Plano de integração (Fases 4 a 11)

Regras do plano:

- Cada fase é pequena, testada e versionada.
- Nenhum ID existente é trocado.
- Todo campo novo do save tem valor padrão e migração idempotente.
- Nenhum código de repositório com licença incompatível é copiado.

| Fase | Entrega | Origem | Arquivos | Impacto no save | Testes novos |
|---|---|---|---|---|---|
| 4 Partida e goleiros | Novo módulo `KeeperSys` com reflexo, posicionamento, mergulho e saída do gol, derivados da força do adversário por semente fixa do clube (dado fictício e determinístico, nada inventado sobre clubes reais). Os atributos entram em `prob()` como um ajuste pequeno (no máximo ±4 pontos) e alteram o texto da narração: "goleiro de reflexos rápidos". | Conceito do CFM-1 (MIT), reescrito do zero | Novo `scripts/match/keeper.gd`; `match_engine.gd` | Nenhum: calculado na hora | Atributos determinísticos, faixas válidas, efeito pequeno, partidas completas sem erro |
| 4 | Rebote: uma defesa do goleiro pode gerar um lance curto de "segunda bola" (máximo de 1 por partida) | Conceito do CFM-1 | `match_engine.gd`, `data/matches/match_events.json` (textos novos em PT) | Nenhum | Taxa máxima por jogo e placar consistente |
| 4 | Curva de cansaço `0,62 + 0,38 × fôlego` aplicada às chances da reta final | Conceito do CFM-1 | `match_engine.gd` | Nenhum | Curva monotônica e calibração da dificuldade preservada (`policy_sim`) |
| 5 Pênaltis e animação | Goleiro da disputa usa `KeeperSys`: tempo de reação e chance de adivinhar o canto. Força alta demais desvia a mira. A animação do goleiro mostra o atraso da reação. | Ideia de design genérica (o PK_Shootout não tem licença: apenas a ideia, nenhum código ou arte) | `shootout.gd` | Nenhum | `hero_kick` e `auto_chance` continuam dentro das faixas e a taxa média de conversão fica em 70–80% |
| 6 Carreira | Revisão da curva de evolução por idade e do pico de desempenho | Conceito do touchlines (AGPL: só a ideia, código nenhum) | `player_logic.gd` | Nenhum campo novo | Simulação de 20 temporadas (`stress`) com distribuição de OVR semelhante à atual |
| 7 Inventário | Auditoria de equilíbrio e desgaste (sem recurso externo) | Interno | `equip_sys.gd` | Só se houver campo novo, com valor padrão | Testes atuais mais desgaste |
| 8 Vida pessoal | Avaliar condições declarativas nos diálogos (ex.: "só aparece se namorando"). O Dialogue Manager **não** é recomendado como dependência; ver o relatório GitHub. | Conceito do Dialogue Manager (MIT) | `data/life/talks.json` e o leitor de diálogos | Nenhum | Diálogos válidos e chaves existentes |
| 9 UI, áudio e desempenho | Painel de FPS e memória **só em modo de teste**, escrito por nós e inspirado no Profily (MIT). O AudioManager atual continua; ganha apenas o limite de vozes simultâneas por som. | Conceitos do Profily e do Sound Manager (MIT) | Novo `scripts/tests/perf_overlay.gd`; `audio_manager.gd` | Nenhum | O painel não entra no build de produção; o pool de SFX é respeitado |
| 10 Saves | Itens S1 a S4 e S6 da seção 3; S5 (retomada no intervalo) só com aprovação | Conceitos do godot-save-system (MIT) | `save_manager.gd`, `game_manager.gd` | `SAVE_VERSION` 2, retrocompatível | Carregar saves v1 reais de 19.x; save corrompido usa o `.bak`; o aviso de falha aparece |
| 11 Testes e entrega | Bateria completa, screenshots, APK, relatório; atualizar `CREDITOS.md` com a origem de cada conceito usado | Todas | Documentação | Nenhum | Tudo |

### Fora do plano por decisão técnica

- **Nenhum código do CFM-1**: é C++ GDExtension e exigiria compilar biblioteca nativa para Android e Godot 4.7.
- **Nenhum código do touchlines**: AGPL-3.0, que obrigaria abrir todo o jogo. Além disso, é TypeScript.
- **Nenhum arquivo do PK_Shootout**: não tem licença, então todos os direitos são reservados.
- **Sem trocar o AudioManager** pelo Sound Manager: o atual já tem barramentos, crossfade, pool, ambiente e vibração. Trocá-lo não traria ganho e quebraria chamadas em dezenas de telas.
- **Sem migrar de Godot 4.3 para 4.6/4.7** só para usar addons: o risco é alto, porque exigiria revalidar todas as telas, shaders e o export Android.
