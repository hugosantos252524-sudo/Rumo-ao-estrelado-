# Operação Recuperação: RUMO AO ESTRELATO + Pixel 3D (v22.1)

## 1. Diagnóstico

O projeto original **não foi substituído e não foi perdido**. A Fase 3D (Prompt Mestre 01) pedia um "laboratório independente", e ele foi feito assim:

- **Dentro do projeto original**, como uma cena separada (`scenes/labs/pixel3d_goal_lab.tscn`). Nenhum menu levava até ela, e a partida continuava com o minicampo 2D.
- Para medir o desempenho no celular, foi montada uma **cópia pequena** só do laboratório (`labapk`, com 9 scripts, 2 fontes e os sons) e gerado um APK separado (`com.hugogamestudio.pixel3dlab`).

Esse APK separado foi o "jogo novo" que apareceu. O erro foi de entrega: o 3D ficou fora da partida, e o APK de teste parecia outro jogo. A correção desta versão (22.1) é ligar o 3D **dentro** da partida da carreira.

## 2. Projetos encontrados (auditoria de 12/12/2026)

| | Caminho | Identidade confirmada | Estado |
|---|---|---|---|
| **A. Original: cópia de trabalho** | `/home/user/mig472` | `config/name="Rumo ao Estrelato"`, versão 22.0, `run/main_scene="res://scenes/main/main.tscn"`; tem `GameManager`, `SaveManager`, `MatchEngine`, `match_screen`, `PitchView`, `GoalScene`, `KeeperSys`, `AudioManager` e o banco de clubes | Base oficial (Godot 4.7.2) |
| **A. Original: repositório Git** | `/home/user/rumo-ao-estrelado-` | Mesmo conteúdo, com histórico | Branches `migration/godot-4.7.2` (6c72416, v22.0), `feature/pixel3d-lab` (e331d9e) e `claude/projeto-v19.4`. Antes desta etapa a cópia de trabalho estava limpa (`git status` vazio) |
| **B. Projeto novo** | `labapk` na pasta temporária da sessão (fora do jogo) | `config/name="Pixel 3D Goal Lab"`, `main_scene` = laboratório | Cópia só do laboratório; nenhum arquivo é exclusivo dele, todos vieram do original |
| C. Projetos antigos (não são a base) | `/home/user/RumoAoEstrelatoGodot`, `/home/user/fase6` | Versão 20.3 com o Godot 4.3 | Cópias de fases anteriores, preservadas |

### Backups (todos verificados)

| Arquivo em `/home/user/backups/` | Conteúdo | Verificação |
|---|---|---|
| `rumo_v22.0_pre_pixel3d_20261212_0102.tar.gz` | Original antes de qualquer trabalho 3D | Extraído; 2.577 arquivos, contagem igual à do original |
| `rumo_v22.0_pre_pixel3d_20261212_0102.bundle` | Git completo antes do 3D | `git bundle verify` OK |
| `rumo_original_mig472_20261212_recup.tar.gz` | Original no início da recuperação | 2.812 entradas; sha256 em `SHA256_20261212_recup.txt` |
| `pixel3dlab_projeto_separado_20261212_recup.tar.gz` | Projeto novo (laboratório separado) | sha256 registrado |
| `rumo_repo_20261212_recup.bundle` | Git completo no início da recuperação | `git bundle verify` OK |

Durante toda a operação, nenhum arquivo foi apagado e nenhum comando destrutivo foi usado (`reset --hard`, `clean`).

## 3. Recursos 3D recuperados

| Recurso | Arquivo | Classificação | Uso no jogo |
|---|---|---|---|
| Campo, linhas, gol, rede, estádio, torcida, luz noturna | `scripts/labs/p3d_world.gd` | A. Compatível | Usado como está. A placa "PIXEL 3D" virou "HUGO GAME STUDIO" |
| Jogador e goleiro 3D com animações | `scripts/labs/p3d_rig.gd` | A. Compatível | Usado. Recebe as cores do clube, o número da camisa e a cor de pele e de cabelo do herói |
| Bola com física e colisões | `scripts/labs/p3d_ball.gd` | A. Compatível | Usado |
| Swipe (direção, altura, força) | `scripts/labs/p3d_shot.gd` | B. Compatível após adaptação | Na partida, o dedo escolhe o canto e a altura; o resultado vem do `MatchEngine` |
| Materiais, contorno, pós-processamento pixel, shaders | `scripts/labs/p3d_art.gd` | A. Compatível | Usado |
| Orquestrador (etapas, câmera, efeitos, áudio) | `scripts/labs/pixel3d_goal_lab.gd` | B. Compatível após adaptação | Ganhou o **modo partida** (`play_match`): o resultado vem imposto, a interface do laboratório fica escondida e sobra só PULAR |
| Sons | `assets/audio/sfx/*.wav` (já eram do jogo) | E. Duplicado em nada | A cena usa os sons do jogo; a torcida de fundo do laboratório desliga dentro da partida |
| Botões do laboratório, perfil, modo dev | `pixel3d_goal_lab.gd` | D. Só para laboratório | Continuam no laboratório e ficam escondidos na partida |
| Comparação 3D x sprites, capturas, medidas | `assets_src/pixel3d_lab/` | A. Documentação | Fora do APK |

Nenhum recurso precisou ser descartado (classe C).

## 4. Como o 3D funciona dentro da partida

1. A partida original continua igual: abertura, escalações, jogo corrido, narração e decisões.
2. O jogador escolhe uma decisão de **chute**, **pênalti** ou **drible que termina em gol**.
3. O **MatchEngine decide** o lance com o mesmo `ms.choose()` de antes. Placar e estatísticas já são atualizados nessa hora.
4. Em seguida a finalização aparece em 3D, por cima da partida:
   - aproximação e preparação;
   - **"DESLIZE O DEDO PARA CHUTAR"**: o dedo escolhe o canto e a altura. Sem gesto em 3,5 s, o herói chuta sozinho;
   - a bola sai e termina exatamente no resultado decidido: **GOL**, **DEFESA** (encaixe, espalmada ou corpo) ou **ERRO** (para fora ou por cima).
5. Depois vem a comemoração do herói ou a do goleiro. **PULAR** termina na hora.
6. A partida volta com o quadro "RESULTADO DO LANCE" e continua.

**Regra absoluta:** a animação não decide nada. Se a física levaria a outro resultado, a cena força o decidido (por exemplo, numa defesa decidida o goleiro tira em cima da linha). Nada é gravado pela cena.

### Quando o 3D não aparece

Nesses casos fica o minicampo original:
- impedimento;
- cabeçada de escanteio;
- falta (que tem o minigame próprio);
- passe;
- desarme;
- velocidade Turbo;
- animações reduzidas;
- opção **Configurações > Lances em 3D na partida: DESLIGADOS**.

Se o 3D falhar, o fluxo original segue: há um limite de 20 s, e a tela da partida não depende da cena 3D continuar viva.

Em aparelho fraco (média abaixo de 26 FPS), a cena passa sozinha para o perfil econômico até o jogo ser fechado.

## 5. Arquivos

### Integrados (novos no jogo)

- `scripts/match/lance_3d.gd` (`Lance3D`): liga a partida à cena 3D.
- `scripts/tests/lance3d_shots.gd` e `scenes/tests/lance3d_shots.tscn`: o jogo de verdade, do menu à carreira, à partida, ao chute 3D e ao fim de jogo, com 13 capturas.

### Modificados

- `scripts/ui/screens/match_screen.gd`: `_lance3d_opts()` e o desvio para o 3D em `_choose()`.
- `scripts/ui/screens/more_screens.gd`: opção "Lances em 3D na partida".
- `scripts/labs/pixel3d_goal_lab.gd`: modo partida.
- `scripts/labs/p3d_world.gd`: texto de uma placa.
- `scripts/tests/test_runner.gd`: bloco v22.1, com 14 verificações.

### Preservados (não mudaram)

- `GameManager`, `SaveManager` e o formato dos saves (`SAVE_VERSION` continua 3).
- `MatchEngine`, `KeeperSys`, `PitchView`, `GoalScene` e `AudioManager`.
- Banco de clubes e jogadores, calendário, missões, diálogos, vida pessoal, transferências, contratos, conquistas e `export_presets.cfg` (fora o número da versão).

A opção nova fica em `user://settings.json` (configurações, não carreira). Ela usa um valor padrão e não exige migração.

## 6. Abrir o projeto correto

- Godot 4.7.2: abra a pasta do repositório (`/home/user/rumo-ao-estrelado-` ou o seu clone), branch `migration/godot-4.7.2`, e aperte F5. O jogo abre pela `scenes/main/main.tscn`.
- O laboratório continua disponível para a equipe em `scenes/labs/pixel3d_goal_lab.tscn` (F6).
- No celular, use o APK do jogo, `RumoAoEstrelato-Godot-v22.1.apk`. O `Pixel3DLab-0.1-lab.apk` era só um teste de desempenho e pode ser desinstalado.
