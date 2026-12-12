# Catalogo de assets de futebol (Asset Hunter)

Biblioteca de avaliacao em `res://assets/library/`. **Nada daqui esta ligado a gameplay.** A pasta fica fora do APK (`exclude_filter` em `export_presets.cfg`) ate o dono aprovar cada item.

- Filtro aplicado: **somente futebol de campo** (nenhum asset de outro esporte).
- Itens: **184**, cerca de **6.9 MB**.
- Gerado em: 2026-12-12. Fonte da verdade: `catalog.json` (IDs FB-###).
- Cena de demonstracao: `res://scenes/tests/asset_library_demo.tscn` (modo automatico: `-- --auto`).
- Licencas: ver `ASSET_LICENSES.md` e a pasta `_licenses/`.

## Resumo por categoria

| Categoria | Itens | KB |
|---|---:|---:|
| Bolas (`football/balls`) | 14 | 813 |
| Goleiro (luvas) (`football/goalkeeper`) | 7 | 345 |
| Traves e redes (`football/goals`) | 2 | 90 |
| Arbitragem (`football/referee`) | 2 | 0 |
| Jogadores pixel art (Soccorpia) (`characters/soccorpia`) | 100 | 113 |
| Torcida (`stadiums/crowd`) | 39 | 24 |
| Modelos 3D de estadio e campo (`stadiums/models`) | 2 | 2462 |
| Placas de publicidade ficticias (`stadiums/boards`) | 6 | 226 |
| Tiles de estadio (`stadiums/tiles`) | 1 | 1 |
| Campo visto de cima (`stadiums/pitch`) | 1 | 111 |
| Gramado (`grass`) | 4 | 2620 |
| Sons de futebol (`audio`) | 6 | 220 |

## Bolas

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-001 | Bola classica 2D | `football/balls/ball_classic_gothicfan95.png` | 99x96 | 7.8 | gothicfan95 | CC0 1.0 | icone de bola em menus, HUD e minigames |
| FB-002 | Bola rolando (grade 8x8, quadros de 128 px) | `football/balls/ball_rolling_grid_8x8_mustitz.png` | 1024x1024 | 592.0 | Mustitz | CC0 1.0 | bola rolando suave na partida 2D |
| | | Obs.: copia identica ao arquivo do OpenGameArt; tambem distribuida no repositorio iddocohen/math-soccer | | | | | |
| FB-003 | Textura de bola preta e branca (para esfera 3D) | `football/balls/ball_texture_bw_mustitz.png` | 1024x512 | 9.6 | Mustitz | CC0 1.0 | material da bola 3D |
| FB-004 | Bola de futebol Kenney 1 (visao de cima) | `football/balls/ball_soccer_kenney_1.png` | 18x18 | 0.4 | Kenney (kenney.nl) | CC0 1.0 | bola pequena em mapa tatico ou radar |
| | | Obs.: extraida do Sports Pack (pacote misto): apenas as bolas de futebol foram aproveitadas | | | | | |
| FB-005 | Bola de futebol Kenney 2 (visao de cima) | `football/balls/ball_soccer_kenney_2.png` | 18x18 | 0.4 | Kenney (kenney.nl) | CC0 1.0 | bola pequena em mapa tatico ou radar |
| | | Obs.: extraida do Sports Pack (pacote misto): apenas as bolas de futebol foram aproveitadas | | | | | |
| FB-006 | Bola de futebol Kenney 3 (visao de cima) | `football/balls/ball_soccer_kenney_3.png` | 18x18 | 0.5 | Kenney (kenney.nl) | CC0 1.0 | bola pequena em mapa tatico ou radar |
| | | Obs.: extraida do Sports Pack (pacote misto): apenas as bolas de futebol foram aproveitadas | | | | | |
| FB-007 | Bola de futebol Kenney 4 (visao de cima) | `football/balls/ball_soccer_kenney_4.png` | 18x18 | 0.5 | Kenney (kenney.nl) | CC0 1.0 | bola pequena em mapa tatico ou radar |
| | | Obs.: extraida do Sports Pack (pacote misto): apenas as bolas de futebol foram aproveitadas | | | | | |
| FB-008 | Bola retro couro (looneybits) | `football/balls/ball_retro_couro_looneybits.png` | 219x232 | 54.8 | looneybits | CC0 1.0 | loja de bolas, selecao de bola, icones |
| FB-009 | Bola branca (looneybits) | `football/balls/ball_branca_looneybits.png` | 218x232 | 22.4 | looneybits | CC0 1.0 | loja de bolas, selecao de bola, icones |
| FB-010 | Bola classica (looneybits) | `football/balls/ball_classica_looneybits.png` | 218x230 | 27.9 | looneybits | CC0 1.0 | loja de bolas, selecao de bola, icones |
| FB-011 | Bola azul marinho (looneybits) | `football/balls/ball_azul_marinho_looneybits.png` | 200x232 | 40.1 | looneybits | CC0 1.0 | loja de bolas, selecao de bola, icones |
| FB-012 | Bola preta (looneybits) | `football/balls/ball_preta_looneybits.png` | 218x224 | 23.7 | looneybits | CC0 1.0 | loja de bolas, selecao de bola, icones |
| FB-013 | Bola vermelha (looneybits) | `football/balls/ball_vermelha_looneybits.png` | 223x224 | 33.0 | looneybits | CC0 1.0 | loja de bolas, selecao de bola, icones |
| FB-173 | Bola pixel art 16 px (Soccorpia) | `football/balls/ball_pixel_soccorpia.png` | 40x49 | 0.3 | Gamer Goon (ggstudios4) | Licenca propria do autor: uso livre e modificacao permitidos; proibido revender o pacote ou partes dele; credito opcional ("Gamer Goon") | bola da partida 2D em pixel art |

## Goleiro (luvas)

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-014 | Luvas de goleiro 01 | `football/goalkeeper/gloves_01_looneybits.png` | 256x142 | 49.8 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |
| FB-015 | Luvas de goleiro 02 | `football/goalkeeper/gloves_02_looneybits.png` | 256x143 | 55.0 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |
| FB-016 | Luvas de goleiro 04 | `football/goalkeeper/gloves_04_looneybits.png` | 256x182 | 49.5 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |
| FB-017 | Luvas de goleiro 05 | `football/goalkeeper/gloves_05_looneybits.png` | 256x180 | 54.0 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |
| FB-018 | Luvas de goleiro 06 | `football/goalkeeper/gloves_06_looneybits.png` | 256x180 | 47.2 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |
| FB-019 | Luvas de goleiro 07 | `football/goalkeeper/gloves_07_looneybits.png` | 256x240 | 45.7 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |
| FB-020 | Luvas de goleiro 08 | `football/goalkeeper/gloves_08_looneybits.png` | 256x238 | 43.4 | looneybits | CC0 1.0 | inventario do goleiro, loja de equipamentos |

## Traves e redes

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-021 | Trave com rede (vista frontal 2D) | `football/goals/goal_front_looneybits.png` | 617x241 | 34.5 | looneybits | CC0 1.0 | minigame de penaltis, telas de treino |
| FB-022 | Trave 3D com rede (145 triangulos) | `football/goals/soccer_goal_almaperdida.glb` |  | 55.0 | almaperdida | CC0 1.0 | referencia/base para a trave da partida 3D |
| | | Obs.: convertido de .blend para .glb com Blender 5.3 (bpy), scripts embutidos desativados | | | | | |

## Arbitragem

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-023 | Cartao vermelho do arbitro | `football/referee/card_red_kenney.png` | 12x12 | 0.2 | Kenney (kenney.nl) | CC0 1.0 | icone de cartao no placar e nas estatisticas |
| | | Obs.: extraido do Sports Pack (pacote misto) | | | | | |
| FB-024 | Cartao amarelo do arbitro | `football/referee/card_yellow_kenney.png` | 11x12 | 0.2 | Kenney (kenney.nl) | CC0 1.0 | icone de cartao no placar e nas estatisticas |
| | | Obs.: extraido do Sports Pack (pacote misto) | | | | | |

## Jogadores pixel art (Soccorpia)

100 folhas de animacao (quadro 100x103, personagem ocupa ~62x50). 10 jogadores mandantes e 10 visitantes, 5 animacoes cada: idle, run, kick, celebrate, defeat.

| IDs | Animacao | Arquivos | Quadros |
|---|---|---|---|
| FB-025 a FB-044 | idle | `characters/soccorpia/idle/player_{home,away}_NN_idle.png` (20) | 4 |
| FB-045 a FB-064 | run | `characters/soccorpia/run/player_{home,away}_NN_run.png` (20) | 4 |
| FB-065 a FB-084 | kick | `characters/soccorpia/kick/player_{home,away}_NN_kick.png` (20) | 9 |
| FB-085 a FB-104 | celebrate | `characters/soccorpia/celebrate/player_{home,away}_NN_celebrate.png` (20) | 11 |
| FB-105 a FB-124 | defeat | `characters/soccorpia/defeat/player_{home,away}_NN_defeat.png` (20) | 11, 12, 14 |

Autor: Gamer Goon (ggstudios4). Origem: https://ggstudios4.itch.io/soccorpia-pixel-art-asset-pack. Licenca: Licenca propria do autor: uso livre e modificacao permitidos; proibido revender o pacote ou partes dele; credito opcional ("Gamer Goon").

## Torcida

Torcedores animados em pixel art (mesmo pacote Soccorpia), camisas mandante/visitante, animacoes de comemorar (cheer) e vaiar (boo).

| IDs | Arquivos |
|---|---|
| FB-125 a FB-163 | `stadiums/crowd/crowd_{home,away}_{cheer,boo}_NN.png` (39) |

Autor: Gamer Goon (ggstudios4). Origem: https://ggstudios4.itch.io/soccorpia-pixel-art-asset-pack.

## Modelos 3D de estadio e campo

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-164 | Mini estadio low poly (campo, 2 traves, 8 arquibancadas; 7.975 triangulos) | `stadiums/models/mini_stadium_tiko479.glb` |  | 292.8 | tiko479 | CC0 1.0 | referencia de proporcao e layout de estadio pequeno |
| | | Obs.: convertido de FBX para GLB com Blender 5.3 (bpy) | | | | | |
| FB-165 | Campo com medidas oficiais e placas (19.300 triangulos) | `stadiums/models/soccer_field_almaperdida.glb` |  | 2169.3 | almaperdida | CC0 1.0 | referencia de medidas do campo; pesado para uso direto no Android |
| | | Obs.: convertido de .blend para .glb com Blender 5.3 (bpy), scripts embutidos desativados; a placa embutida "Super Soccer" foi trocada por "This Is Soccer" (letreiro lembrava logotipo de jogo comercial) | | | | | |

## Placas de publicidade ficticias

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-166 | Placa de estadio "Goal!!!" | `stadiums/boards/board_goal_almaperdida.png` | 800x180 | 33.5 | almaperdida | CC0 1.0 | placas de publicidade ficticias ao redor do campo |
| FB-167 | Placa de estadio "ILoveSoccer" | `stadiums/boards/board_ilovesoccer_almaperdida.png` | 800x180 | 75.4 | almaperdida | CC0 1.0 | placas de publicidade ficticias ao redor do campo |
| FB-168 | Placa de estadio "SoccerIsPassion" | `stadiums/boards/board_soccerispassion_almaperdida.png` | 800x180 | 44.1 | almaperdida | CC0 1.0 | placas de publicidade ficticias ao redor do campo |
| FB-169 | Placa de estadio "ThisIsSoccer" | `stadiums/boards/board_thisissoccer_almaperdida.png` | 800x180 | 25.8 | almaperdida | CC0 1.0 | placas de publicidade ficticias ao redor do campo |
| FB-170 | Placa de estadio "enjoy" | `stadiums/boards/board_enjoy_almaperdida.png` | 800x180 | 26.3 | almaperdida | CC0 1.0 | placas de publicidade ficticias ao redor do campo |
| FB-171 | Placa de estadio "now" | `stadiums/boards/board_now_almaperdida.png` | 800x180 | 20.7 | almaperdida | CC0 1.0 | placas de publicidade ficticias ao redor do campo |

## Tiles de estadio

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-172 | Tiles de arquibancada e campo 16x16 (74 tiles) | `stadiums/tiles/stadium_tiles_soccorpia.png` | 1184x16 | 1.1 | Gamer Goon (ggstudios4) | Licenca propria do autor: uso livre e modificacao permitidos; proibido revender o pacote ou partes dele; credito opcional ("Gamer Goon") | cenario 2D lateral de estadio |

## Campo visto de cima

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-174 | Campo visto de cima com arquibancada (1296x672, grade 16 px) | `stadiums/pitch/pitch_topdown_chasersgaming.png` | 1296x672 | 111.0 | chasersgaming | CC0 1.0 | mapa tatico, radar, tela de escalacao |
| | | Obs.: as placas ao redor trazem o texto OpenGameArt.org; trocar antes de usar | | | | | |

## Gramado

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-175 | Gramado listrado 0 | `grass/grass_stripes_0_looneybits.png` | 1024x484 | 24.3 | looneybits | CC0 1.0 | fundo de gramado em minigames e telas 2D |
| FB-176 | Gramado listrado 1 | `grass/grass_stripes_1_looneybits.png` | 1024x459 | 1158.0 | looneybits | CC0 1.0 | fundo de gramado em minigames e telas 2D |
| FB-177 | Gramado listrado 2 | `grass/grass_stripes_2_looneybits.png` | 1024x458 | 1296.4 | looneybits | CC0 1.0 | fundo de gramado em minigames e telas 2D |
| FB-178 | Textura de grama Grass004 (512 px, seamless) | `grass/grass004_512_ambientcg.jpg` | 512x512 | 141.3 | ambientCG (via iddocohen/math-soccer, reduzido a 512 px) | CC0 1.0 | textura repetida do gramado 3D |

## Sons de futebol

| ID | Nome | Arquivo | Dimensoes | KB | Autor | Licenca | Uso sugerido |
|---|---|---|---|---:|---|---|---|
| FB-179 | Soccer Ball Kick | `audio/kick_freesound_555042.mp3` |  | 21.0 | bittermelonheart (Freesound); recorte de iddocohen/math-soccer | CC0 1.0 | chute na bola |
| FB-180 | Referee whistle blow | `audio/whistle_freesound_218318.mp3` |  | 18.4 | SpliceSound (Freesound); recorte de iddocohen/math-soccer | CC0 1.0 | apito do arbitro |
| FB-181 | Crowd Cheer | `audio/cheer_freesound_397434.mp3` |  | 30.0 | FoolBoyMedia (Freesound); recorte de iddocohen/math-soccer | CC0 1.0 | torcida comemorando gol |
| FB-182 | Crowd Sigh In Disappointment | `audio/ohh_freesound_764324.mp3` |  | 14.7 | ShangusBurger (Freesound); recorte de iddocohen/math-soccer | CC0 1.0 | torcida lamentando chance perdida |
| FB-183 | Audience Clapping 03h | `audio/clap_freesound_606967.mp3` |  | 18.4 | Department64 (Freesound); recorte de iddocohen/math-soccer | CC0 1.0 | aplausos da arquibancada |
| FB-184 | Large Crowd Ambience | `audio/murmur_freesound_383768.mp3` |  | 117.8 | usuario apagado do Freesound (Freesound); recorte de iddocohen/math-soccer | CC0 1.0 | ambiente de torcida em loop |

## Recursos recusados ou incompativeis

| Recurso | Onde | Licenca | Motivo |
|---|---|---|---|
| Kenney Blocky Characters | kenney.nl/assets/blocky-characters | CC0 | Personagem generico, nao e de futebol. Otima referencia de estilo low-poly; so com aprovacao do dono. |
| Kenney Mini Characters / Animated Characters | kenney.nl | CC0 | Personagens genericos, sem relacao comprovada com futebol. |
| Kenney Sports Pack (demais itens) | kenney.nl/assets/sports-pack | CC0 | Mistura varios esportes. Mantidos apenas as 4 bolas de futebol e os cartoes. Bandeiras e pecas de trave ficaram de fora por duvida. |
| Kenney Mini Arena, Particle Pack, Prototype Kit | kenney.nl | CC0 | Arena romana / efeitos genericos, nao sao de futebol. |
| KayKit (Kay Lousberg) | kaylousberg.itch.io | CC0 | Tema fantasia; host bloqueado na rede desta sessao. |
| JaiGod/rpg-pixel-pack | github.com/JaiGod/rpg-pixel-pack | CC0 / MIT | RPG de fantasia, nao e futebol. |
| APS Free Football Pack | aps-games.itch.io | sem licenca clara | Sem licenca, gerado por IA, cores de selecoes reais. |
| APS Complete / ChasersGaming itch pack | itch.io | pago | Pagos: nao comprados (sem gastos sem autorizacao). |
| Football Pixel Arena / 2D Soccer / European Stadium Pack | itch.io | sem licenca | Sem licenca identificavel. |
| Red Mountain Games stadium | red-mountain-games.itch.io | - | Projeto Unreal Engine 4, incompativel. |
| miralovesart indoor soccer | miralovesart.itch.io | proibe redistribuicao | Futsal/indoor e sem permissao de redistribuir. |
| mikobrzu badges (escudos) | mikobrzu.itch.io | gratis, sem redistribuicao | Bons escudos genericos, mas a licenca proibe reempacotar. Nao colocados no repositorio publico. |
| Tyler 'football thingys' | xtylerv.itch.io | vaga | Apenas um .blend de 66 MB com licenca vaga. |
| giowy92 Soccer UI SFX | giowy92.itch.io | pagina 429 | Samples musicais genericos; licenca nao confirmada. |
| OGA football-pack / football-players / overworld | opengameart.org | varias | Futebol americano (capacete, wide receiver). |
| OGA billboards | opengameart.org | CC0 | Outdoors de rua, nao de estadio. |
| OGA football-pitch, LPC football, head-soccer, ball-with-lods | opengameart.org | CC-BY-SA | Share-alike obrigaria abrir os derivados; nao baixados. |
| Musicas silly-footy / opening theme | opengameart.org | CC-BY / OGA-BY | Musica generica, nao essencial; nao baixadas. |
| Som 'Glove Catch' | freesound.org | CC0 | Provavelmente beisebol: descartado pela regra de duvida. |
| tiddybub 'footballer with some animation' | github.com/Tiddybub/2d-assets | CC0 | So texturas, o modelo esta ausente. |
| Poly Haven football | polyhaven.com | CC0 | Download bloqueado nesta rede e estilo realista, fora da estetica. |
| Bolas parecidas com Jabulani/Brazuca (looneybits) | opengameart.org | CC0 | Removidas por lembrarem bolas comerciais registradas. |
| Luvas com tres listras / risco vermelho (looneybits) | opengameart.org | CC0 | Removidas por lembrarem marcas reais. |
| Placa 'SUPER SOCCER' do campo almaperdida | opengameart.org | CC0 | Lembra logotipo de jogo comercial: textura trocada por 'This Is Soccer'. |

## Relatorio de compatibilidade

Validado com Godot 4.7.2 estavel (renderizador GL Compatibility), mesma configuracao do jogo.

| Verificacao | Resultado |
|---|---|
| Todos os 184 itens carregam com `load()` | OK (175 texturas, 3 cenas GLB, 6 MP3) |
| IDs unicos | OK |
| Folhas de animacao com quadro 100x103 | OK (139 folhas) |
| PNGs com transparencia | OK |
| Arquivos de licenca presentes | OK |
| Nenhuma palavra de outro esporte ou marca | OK |
| Nenhum script/cena do jogo referencia `assets/library` | OK |
| `assets/library/*` fora do APK | OK (`exclude_filter`) |
| Tamanho total < 12 MB | OK (6,9 MB catalogados) |

Desempenho medido apenas em xvfb no servidor (nao aprovado em aparelho Android real):

| Modelo 3D | Triangulos | Carga | FPS (xvfb) |
|---|---:|---:|---:|
| Mini estadio (tiko479) | 7.975 | 3,0 ms | 33 |
| Campo completo (almaperdida) | 19.300 | 85,5 ms | 34 |
| Trave (almaperdida) | 145 | 21,2 ms | 47 |

Telas 2D da demonstracao: cerca de 60 FPS.

Observacoes tecnicas:
- O gramado procedural do campo almaperdida nao exporta do Blender; o GLB traz so linhas, traves e placas. Serve como referencia de layout.
- O pitch da chasersgaming tem o texto "OpenGameArt.org" nas placas; recortar antes de usar.
- Os sons sao MP3 curtos (recortes do projeto math-soccer). Para o jogo, o ideal e converter para OGG/WAV, como os outros sons.
- A textura de grama ambientCG foi reduzida para 512 px; o site esta bloqueado nesta rede e nao pode ser reconferido daqui.

## Recomendacoes de integracao (dependem de aprovacao)

1. **Sons (maior ganho, menor risco):** apito, chute, torcida, "ohh", aplausos e ambiente podem reforcar o AudioManager atual sem mexer em regra nenhuma.
2. **Bolas e cartoes 2D:** icones de HUD, notificacoes de cartao e tela de resultado.
3. **Trave 3D (145 triangulos):** candidata a substituir/realcar a trave do Lance 3D e do estadio pixel 3D; leve o bastante para Android.
4. **Torcida animada Soccorpia:** arquibancada 2D no HUB, comemoracao de gol e tela de titulo.
5. **Gramado listrado:** textura alternativa para o campo 3D (precisa de teste de desempenho em aparelho real).
6. **Jogadores Soccorpia:** usar so como referencia de animacao; nao substituem os jogadores atuais.
7. **Mini estadio e campo completo:** apenas referencia de layout/escala; pesados demais para trocar o estadio atual sem otimizacao.
8. Antes de integrar: converter audio para OGG, testar em Android real e registrar os creditos em CREDITOS.md.

