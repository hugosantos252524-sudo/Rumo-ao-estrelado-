# Créditos e licenças dos recursos — Rumo ao Estrelato Mobile

Todo recurso de terceiros incorporado ao jogo está listado aqui com origem, autor e licença.
Só entram recursos com licença identificável e compatível com uso comercial e redistribuição
(preferência: CC0). Nenhum sprite, escudo, uniforme ou música de jogo comercial é usado.

## Artes do estúdio (HUGO GAME STUDIO)

| Recurso | Arquivos no projeto | Origem |
|---|---|---|
| Folha de sprites do jogador (camisa 10: andar, correr, conduzir, chutar, passe, comemorar, carrinho, cabeceio, lesão) | `assets/players/anim/heroi_anim.png` (+ máscara `heroi_anim_mask.png`, gerada; v19.6: a máscara também marca o número da camisa) | Enviada pelo dono do jogo (v19.5). Recorte e máscara: `tools/hero_anim_v195.py` |
| 15 folhas de animação do jogador (cabeceio, cabeceio alto, peixinho, bicicleta, voleio, chute colocado, interceptação, carrinho, elástico, pedalada, proteção de bola, corridas de frente e de costas, arrancada, pose) | `assets/players/anim/heroi_anim2.png` (+ máscara `heroi_anim2_mask.png`, gerada) | Enviadas pelo dono do jogo (v21.5). Originais em `tools/src_v215/` (fora do APK). Recorte e máscara: `tools/hero_anim_v215.py` |
| Chuteiras (13 de 20) e caneleiras (18 de 20) | `assets/items/EQ-CHU-001..012, 014.webp`, `assets/items/EQ-CAN-001..018.webp` | Enviadas pelo dono do jogo (v19.5). Recorte: `tools/equip_art_v195.py`. As artes com marca registrada real (logotipo "swoosh" e as "três listras": 7 chuteiras e 2 caneleiras) NÃO foram usadas |
| Demais sprites, ícones, troféus, fundos | `assets/**` | Enviados pelo dono do jogo em versões anteriores |

## Sons autorais sintetizados (v22.8)

Gerados por código (síntese de ondas e ruído filtrado, sem nenhuma amostra de terceiros) pela
HUGO GAME STUDIO: `assets/audio/sfx/firework.wav` (fogos), `drum.wav` (bumbo da torcida),
`chime.wav` (marcos do carregamento), `trophy.wav` (taça erguida), `pop.wav` (confete) e
`assets/audio/ambient/chuva.ogg` (chuva em loop). Uso livre no projeto.

## Sons autorais sintetizados (v27.3)

Gerados por código em `tools/sfx_v273.py` (síntese de ondas e ruído filtrado, sem amostras de
terceiros) pela HUGO GAME STUDIO: `assets/audio/sfx/pass.wav` (toque de passe), `bounce.wav`
(quique na grama), `post.wav` (bola na trave), `card.wav` (cartão levantado) e `whistle_end.wav`
(apito final de três toques). Uso livre no projeto.

## Recursos externos (v19.5)

| Recurso | Usado como | Autor | Link original | Licença |
|---|---|---|---|---|
| 75 CC0 breaking / falling / hit sfx (`bfh1_wood_hit_01`, `bfh1_hit_02`) | `assets/audio/sfx/save.wav` (defesa do goleiro), `fall.wav` (queda no carrinho/lesão) — filtrados e convertidos | rubberduck | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | CC0 1.0 |
| Fireworks With Applause Happy People (trecho de 8 s) | `assets/audio/sfx/applause.wav` (aplausos na entrada em campo e nos títulos) | almitory | https://opengameart.org/content/fireworks-with-applause-happy-people | CC0 1.0 (o autor oferece várias licenças; usamos a CC0) |
| Basic Soccer Pack (6 dos 9 pares de luvas de goleiro) | `assets/items/EQ-LUV-001..006.webp` (ícones das luvas) | looneybits | https://opengameart.org/content/basic-soccer-pack | CC0 1.0 |

## Recursos externos (v19.6)

| Recurso | Usado como | Autor | Link original | Licença |
|---|---|---|---|---|
| Fireworks Effect Spritesheet (30 quadros) | `assets/fx/firework_sheet.webp` (fogos animados na cena de título): convertido para branco, para tingir com as cores do clube, e reduzido para 128 px por quadro | jellyfizh | https://opengameart.org/content/fireworks-effect-spritesheet | CC0 1.0 |

## Biblioteca de assets segura (v21.4)

Nenhum recurso externo novo entrou no APK nesta versão.

A pasta `ASSET_LIBRARY/` tem um arquivo `.gdignore`, então o Godot não importa nem exporta nada dela. Ela guarda pacotes CC0 conferidos na fonte, para uso futuro: Sports Pack (Kenney), Basic Soccer Pack e Billboards (looneybits), Ball Collection (hayashi19) e Soccer Ball Animation (Mustitz). Junto ficam os arquivos de licença originais e as evidências de cada página.

A auditoria completa, com os itens aprovados, condicionais, rejeitados e pendentes, está em `ASSET_LIBRARY/AUDITORIA_LICENCAS.md`.

Os escudos gerados pelo `CrestForge` (`scripts/world/crest_forge.gd`) são criação do jogo, feitos 100% por código.

## Conceitos de outros projetos (v20.0)

Nenhum código, arte ou som foi copiado: só ideias, reimplementadas do zero em GDScript.

| Projeto | Conceito usado | Onde | Autor | Link | Licença |
|---|---|---|---|---|---|
| CFM-1 | Goleiro com atributos derivados da força do time; defesa como evento próprio; rebote depois da defesa; curva de cansaço 0,62 + 0,38 × fôlego | `scripts/match/keeper.gd`, `scripts/match/match_engine.gd` | crystal-cpp | https://github.com/crystal-cpp/CFM-1 | MIT |
| godot-save-system | Avisar o jogador quando o save falha (antes ficava só no log) | `scripts/save/save_manager.gd` (`last_error`), `scripts/core/game_manager.gd` (`_warn_save_failed`) | CodingQuests | https://github.com/CodingQuests/godot-save-system | MIT |

## Fontes

Exo 2 e Teko — SIL Open Font License 1.1 (Google Fonts). Ver `assets/fonts/LICENCA.txt`.

## Avaliados e NÃO incorporados

| Recurso | Motivo |
|---|---|
| Kenney — Sports Pack (CC0) | Bonecos vistos de cima, minúsculos e de estilo diferente do jogo |
| looneybits — Billboards (CC0) | Outdoors brancos realistas; o estádio já tem placas de LED próprias |
| Crowd Shouting/Speaking Ambience (CC0) | Soa como protesto, não como torcida de estádio |
| OoOoOoOoOo (CC0) | Já existe `ooh.wav` no jogo (duplicado) |
| qubodup — Punch (CC0) | Som de soco; para a defesa do goleiro o impacto do pacote do rubberduck combinou melhor |
| Basic Soccer Pack — bolas, gol e 3 pares de luvas (CC0) | O jogo já tem bola e gol próprios; os 3 pares restantes repetiam cores |
| Chuteiras e caneleiras enviadas com logotipo de marca real (7 chuteiras, 2 caneleiras) | Marca registrada de terceiros ("swoosh" e "três listras"): não podem ir para a loja do jogo |
| jellyfizh — Confetti Effect Spritesheet (CC0) | O jogo já tem confete próprio; a folha tem 4096x4096 px (pesaria no APK) |
| Football Player Overworld Sprite Sheet (CC0) | Boneco visto de cima, cinza e pequeno: não combina com a folha do herói |
| Pacote de torcida "stadium fans" (itch.io) | Licença não informada na página |
| Pacotes pagos de futebol (itch.io) | Pagos / licença incompatível com redistribuição |
| Dialogue Manager 2 (MIT, Godot Asset Library) | O jogo já tem sistema de diálogos próprio; seria dependência desnecessária |
| Plugins de partículas (UniParticles3D, BurstParticles2D) | 3D/duplicados: o jogo já tem a biblioteca de partículas e shaders da v15 |
| kenney.nl (site) | O site recusa acesso automatizado (HTTP 403); pacotes do Kenney foram buscados pelo OpenGameArt |
| itch.io / Google Play | itch.io exige navegador/login para baixar; a Play Store não distribui recursos de jogo |
