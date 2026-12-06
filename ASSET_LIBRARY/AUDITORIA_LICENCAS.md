# Auditoria de licenças da biblioteca de assets

Feita em 06/12/2026 (v21.4). Cada linha foi conferida na página de origem, ou no arquivo de licença que vem dentro do pacote. O trecho de cada página está guardado em `SOURCES/evidencias/`.

Quando uma licença não pôde ser lida, a linha está marcada **PENDENTE**. Nenhuma licença foi deduzida de resultado de busca, de comentário de terceiros ou de memória.

## Categorias

- **A: aprovado.** CC0, domínio público ou licença comercial explícita. Pode entrar no jogo, desde que o conteúdo também esteja limpo (sem marca, escudo ou imagem protegida).
- **B: condicional.** CC BY ou CC BY-SA. Só entra com crédito no jogo e, no caso de SA, com a arte derivada publicada sob a mesma licença. Precisa de aprovação antes de integrar.
- **C: rejeitado.** NC, ND quando é preciso modificar, sem licença, licença incompatível, procedência não comprovada, marca ou desenho de terceiros, material de FIFA, eFootball ou FM.

## 1. Pesquisados nesta versão

| Nome | Categoria | Autor | Repositório / site | Link | Licença | Uso comercial | Modificação | Incorporar em jogo | Atribuição | Restrições | Resultado |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Sports Pack (só a parte de futebol: 150 arquivos) | Jogadores vistos de cima (sem capacete), bolas de futebol, cartões, bandeiras, linhas, traves e redes | Kenney | OpenGameArt (enviado pelo próprio Kenney) e kenney.nl | https://opengameart.org/content/sports-pack-350 | CC0 1.0 (`License.txt` no pacote) | Sim | Sim | Sim | Não obrigatória | Nenhuma | **A**. Guardado em `PLAYERS/kenney_sports_pack` e não integrado (estilo diferente do jogo). O pacote é multiesportivo: bola oval, capacetes, basquete, boliche, golfe, hóquei, tênis, vôlei, tacos, raquetes, boxe e as cestas foram para a quarentena (`QUARENTENA_ASSETS/`) |
| Basic Soccer Pack | Luvas, bolas, gol, gramado, bandeira de escanteio | looneybits | OpenGameArt | https://opengameart.org/content/basic-soccer-pack | CC0 | Sim | Sim | Sim | Não obrigatória | Duas bolas lembram modelos de Copa de uma marca real e foram apagadas da cópia. O letreiro "Super Goalkeeper" é o nome do jogo do autor e não deve ser usado | **A, com ressalva**. Guardado em `GOALKEEPERS/looneybits_basic_soccer_pack`. 6 pares de luvas estão no jogo desde a v19.5 |
| Billboards | Placas de publicidade em branco | looneybits | OpenGameArt | https://opengameart.org/content/billboards | CC0 | Sim | Sim | Sim | Não obrigatória | Nenhuma (placas vazias) | **A**. Guardado em `STADIUMS/looneybits_billboards` |
| Ball Collection | Bolas (só as 2 de futebol foram guardadas) | hayashi19 | OpenGameArt | https://opengameart.org/content/ball-collection | CC0 (`LICENCE.txt` no pacote) | Sim | Sim | Sim | Não obrigatória | Nenhuma | **A**. Guardado em `BALLS/hayashi19_ball_collection` |
| Soccer Ball Animation Sprites and 3D Texture | Bola girando, quadro a quadro | Mustitz | OpenGameArt; gerador em github.com/mustitz/ballgen | https://opengameart.org/content/soccer-ball-animation-sprites-and-3d-texture | CC0 (arte); MIT (gerador, não usado) | Sim | Sim | Sim | Não obrigatória | Nenhuma | **A**. Guardado em `BALLS/mustitz_soccer_ball_animation` |
| Soccer Ball | Bola | gothicfan95 | OpenGameArt | https://opengameart.org/content/soccer-ball | CC0 | Sim | Sim | Sim | Não obrigatória | Nenhuma | **A**. Não baixado: o jogo já tem bola própria |
| Paper football | Jogo de mesa de papel | bonecandy | OpenGameArt | https://opengameart.org/content/paper-football | CC0 | Sim | Sim | Sim | Não obrigatória | Não é futebol tradicional | **REJEITADO: fora do tema**. Não baixado |
| football players / robot football player / Football Pack ("Wide Receiver") | **Futebol americano**: capacetes, bola oval, traves em H | looneybits | OpenGameArt | https://opengameart.org/content/football-players e https://opengameart.org/content/football-pack | CC0 | Sim | Sim | Sim | Não obrigatória | Não é futebol tradicional | **REJEITADO: fora do tema**. Tinha sido baixado por engano na pesquisa; está na `QUARENTENA_ASSETS/`, fora da biblioteca, do APK e do GitHub |
| Poly Haven (todo o acervo) | Texturas, HDRIs e modelos 3D | Poly Haven | polyhaven.com | https://polyhaven.com/license | CC0 ("Our assets are all licensed as CC0") | Sim | Sim | Sim | Não obrigatória | Nenhuma | **A**. Nada baixado: o jogo é 2D. Fica como fonte de texturas (gramado, concreto) para versões futuras |
| Crowd Cheer | Som de torcida | FoolBoyMedia | Freesound | https://freesound.org/s/397434/ | CC0 (página: "Creative Commons 0") | Sim | Sim | Sim | Não obrigatória | Download exige conta no Freesound | **A, download PENDENTE**. Não baixado |
| Crowd Cheer.wav | Som de torcida | conta apagada (deleted_user_2104797) | Freesound | https://freesound.org/s/324892/ | CC0 | Sim | Sim | Sim | Não obrigatória | Autor sem conta ativa: não dá para confirmar quem gravou | **PENDENTE** (procedência) |
| Superpowers Asset Packs | Pacotes 2D e 3D (sem futebol) | Sparklin Labs / Pixel-boy | GitHub | https://github.com/sparklinlabs/superpowers-asset-packs | CC0 (`LICENSE.txt` e README: "even commercial ones") | Sim | Sim | Sim | Não obrigatória | Nenhuma | **A**. Só referência: não tem nada de futebol |
| Football Player Overworld Sprite Sheet | Jogador visto de cima | josepharaoh99 (quem enviou) | OpenGameArt | https://opengameart.org/content/football-player-overworld-sprite-sheet | CC0 declarado | ? | ? | ? | ? | Quem enviou escreveu "I DID NOT MAKE THIS!!", dizendo que é dos Superpowers Asset Packs, mas o repositório oficial não tem esse sprite | **PENDENTE**: procedência não comprovada |
| Football/Soccer Assets | Campo e jogadores em pixel art | Chasersgaming | OpenGameArt e itch.io | https://opengameart.org/content/footballsoccer-assets e https://chasersgaming.itch.io/asset-pack-football-soccer | Conflito: CC0 no OpenGameArt; no itch.io o autor responde "CC-BY-SA or CC-BY-4.0, and credit me" | Sim (pelas duas versões) | Sim | Sim | Exigida pela versão do itch.io | O próprio autor diz que a licença está confusa | **PENDENTE**. Se for usar, valem as regras mais restritivas (B: crédito e SA) |
| Crowd_cheering_football_01.wav | Som de torcida | wanna73 | Freesound | https://freesound.org/s/20784/ | CC BY 3.0 | Sim | Sim | Sim | **Obrigatória** | Download exige conta | **B** |
| Football-crowd-Cheer+Jeers.wav | Som de torcida | paulw2k | Freesound | https://freesound.org/s/196463/ | CC BY 4.0 | Sim | Sim | Sim | **Obrigatória** | Download exige conta | **B** |
| Metallic Football | Bola 3D renderizada | brightretro | OpenGameArt | https://opengameart.org/content/metallic-football | CC BY 3.0 | Sim | Sim | Sim | **Obrigatória** | Nenhuma | **B** |
| Sport players | Personagens de handebol | Deevad | OpenGameArt | https://opengameart.org/content/sport-players | CC BY 3.0 | Sim | Sim | Sim | **Obrigatória** | Nenhuma | **B** |
| American Football Assets | Futebol americano | BananaCat | OpenGameArt | https://opengameart.org/content/american-football-assets | CC BY 3.0 | Sim | Sim | Sim | **Obrigatória** | Futebol americano | **REJEITADO: fora do tema** |
| Football Bully | Personagem e efeito de soco | bcsilva | OpenGameArt | https://opengameart.org/content/football-bully | CC BY 4.0 | Sim | Sim | Sim | **Obrigatória** | A descrição aponta para um trabalho do autor para um cliente ("(C) bcsilva 2011") | **B, não recomendado** |
| Football Pitch | Campo de futebol | Amon | OpenGameArt | https://opengameart.org/content/football-pitch | CC BY-SA 3.0 | Sim | Sim | Sim | **Obrigatória** | Arte derivada precisa sair sob a mesma licença | **B** |
| Football sprite (based on LPC set) | Jogador em pixel art | asalinasci | OpenGameArt | https://opengameart.org/content/football-sprite-based-on-lpc-set | CC BY-SA 3.0 | Sim | Sim | Sim | **Obrigatória** (incluindo os autores do LPC) | Share-alike | **B** |
| Zombie Soccer assets | Jogadores zumbis (Spine) | Thois | OpenGameArt | https://opengameart.org/content/zombie-soccer-assets | CC BY-SA 3.0 | Sim | Sim | Sim | **Obrigatória** | Share-alike | **B** |
| Head Soccer (football) | Jogadores "cabeçudos" | itwist | OpenGameArt | https://opengameart.org/content/head-soccer-football | CC BY-SA 4.0 | Sim | Sim | Sim | Obrigatória | O nome e o estilo são de um jogo comercial conhecido, e o autor diz ter 13 anos | **C**: risco de imitação de jogo comercial |
| Duck Punt Sprites | Sprites de futebol americano | Technopeasant | OpenGameArt | https://opengameart.org/content/duck-punt-sprites | GPL 3.0 / GPL 2.0 | Sim | Sim | Exige o mesmo regime GPL | Obrigatória | Futebol americano, e GPL é incompatível com APK fechado | **C** |
| Armoria | Gerador de brasões | Azgaar | GitHub | https://github.com/azgaar/armoria | Código MIT (README); os desenhos detalhados vêm do WappenWiki, só para uso não comercial | Código: sim. Desenhos: não | — | — | — | Os brasões gerados usam os desenhos não comerciais | **C** para escudos gerados. Por isso o jogo tem gerador próprio (`CrestForge`) |
| Pacotes de futebol no itch.io (Letta, Pablo Gamedev, Kraupin, Freestorm, "5x5 indoor") e torcida de Gregor Quendel | Jogadores, campos, sons | vários | itch.io | (páginas dos autores) | Não lida | ? | ? | ? | ? | As páginas não puderam ser abertas por esta sessão | **PENDENTE**. Nada baixado |


## 1b. Correção (06/12/2026): só futebol tradicional

A pesquisa foi refeita só com termos de futebol tradicional (soccer / association football): "soccer player", "soccer character", "soccer animation", "soccer goalkeeper", "soccer referee", "soccer stadium", "soccer pitch", "soccer ball", "soccer uniform", "soccer kit", "association football" e "football soccer". Isso foi feito no OpenGameArt e nas tags `soccer` e `football-soccer` do itch.io.

Antes de qualquer download, cada pacote passou por três checagens: as **imagens de demonstração** foram conferidas (futebol 11 contra 11, bola redonda, gol com rede, sem capacete nem bola oval), a licença foi lida na página e o uso comercial foi confirmado.

**O repositório do jogo no GitHub é público.** Pacotes cuja licença proíbe redistribuir os arquivos podem ser usados dentro do jogo, mas **não podem ser guardados no repositório**. Por isso não foram baixados: o download fica manual, numa pasta fora do GitHub, e só a arte usada vai para o APK.

| Nome | Categoria | Autor | Site | Link | Licença (texto da página) | Uso comercial | Modificação | Incorporar em jogo | Atribuição | Restrições | Prévia conferida | Resultado |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Soccorpia Pixel Art Asset Pack | Jogadores 16x16 (parado, correndo, chute, vitória, derrota), torcida (comemorando, vaiando), estádio, bola, gols | ggstudios (Gamer Goon) | itch.io | https://ggstudios4.itch.io/soccorpia-pixel-art-asset-pack | "can be modified... Attribution is not necessary... You may not resell" | Sim | Sim | Sim | Não obrigatória | Não revender | Futebol tradicional | **A (uso no jogo)**. Não guardar no repositório público. Pixel art 16x16, estilo diferente do jogo |
| 18 Team Badges (Original 32x32) + 7 Templates | Escudos originais em pixel art | mikobrzu | itch.io | https://mikobrzu.itch.io/team-badges-original-pixel-art | "can be used in free and commercial projects... may not repackage, redistribute or resell" | Sim | Sim | Sim | Não obrigatória | Não redistribuir | Escudos originais, sem clube real | **A (uso no jogo)**. Não guardar no repositório. O jogo já tem o `CrestForge` |
| 5x5 indoor soccer - asset pack | Jogadores, bola, quadra, interface | miralovesart | itch.io | https://miralovesart.itch.io/5x5-indoor-soccer-asset-pack | "can be used in any commercial or non-commercial project... can't be resold or redistributed" | Sim | Sim | Sim | Não obrigatória | Não redistribuir | Futebol (versão de salão) | **A (uso no jogo)**. Não guardar no repositório |
| Retro Football Kit, Free Sampler | Jogadores, goleiro, bola, campo, HUD (11 imagens) | Leckie Pixel Studio | itch.io | https://leckie1989.itch.io/kit-retro-football-free-sample | "use in commercial and non-commercial games; do not resell or redistribute the files" | Sim | Sim | Sim | Não obrigatória | Não redistribuir | Futebol tradicional | **A (uso no jogo)**. Não guardar no repositório |
| Free Football Player Portraits (12 rostos x 4 expressões) | Retratos de jogadores inventados, com 3 uniformes genéricos | ancoesat | itch.io | https://ancoesat.itch.io/free-football-player-portraits | "use them in commercial and non-commercial games and apps, edited or not. Do not resell or re-share the files, and do not use them for AI training" | Sim | Sim | Sim | Não obrigatória | Não redistribuir; não usar para treino de IA | Jogadores inventados, uniformes genéricos | **A (uso no jogo)**. Não guardar no repositório. Estilo 3D diferente do jogo |
| 2D Soccer (tileset 32x32) | Campo e um sprite de jogador | DavideVitali | itch.io | https://davidevitali.itch.io/2d-soccer | Página sem licença | ? | ? | ? | ? | — | Campo de futebol | **PENDENTE** (sem licença) |
| Football Pixel Arena | 7 campos vistos de cima | Yiğit Oğuzhanoğlu | itch.io | https://luscard.itch.io/footballpixelarena2 | Página sem licença | ? | ? | ? | ? | — | Campo de futebol | **PENDENTE** (sem licença) |
| Football Asset Pack | Estádio 3D (bancos, redes, torcida, placas) | Tyler | itch.io | https://xtylerv.itch.io/football-asset-pack | Página sem licença; o autor cita jogos comerciais como inspiração | ? | ? | ? | ? | — | Futebol tradicional (3D) | **PENDENTE** (sem licença) |
| Soccer UI SFX Pack (Free Lite) | Sons de interface | Giowy92 | itch.io | https://giowy92.itch.io/soccer-ui-sfx-pack-free-lite | Página sem licença | ? | ? | ? | ? | — | — | **PENDENTE** (sem licença) |
| European Stadium Pack | 16 estádios 3D | torftorf1 | itch.io | https://torftorf1.itch.io/european-stadium-pack | Página sem licença | ? | ? | ? | ? | As prévias reproduzem estádios reais conhecidos | Réplicas de estádios reais | **C** (sem licença e réplica de imóvel real) |
| Free 2D Arcade Soccer Avatars | Jogadores com as cores de seleções reais | APS Games | itch.io | https://aps-games.itch.io/free-2d-arcade-soccer-starter-kit | Página sem licença; seleções reais | ? | ? | ? | ? | — | Futebol | **C** (sem licença; seleções reais) |
| Pixel art sports equipment pack (520+) | Equipamento de vários esportes | Coffee Beans Studio | itch.io | https://coffee-beans-studio.itch.io/pixel-art-sports-equipment-pack-520-items | Página sem licença | ? | ? | ? | ? | — | **Multiesportivo, com futebol americano** | **REJEITADO** (fora do tema e sem licença) |
| Soccer Field / Soccer Goal / Bench Soccer | Campo, gol e banco **3D** | tiko479 / almaPerdida | OpenGameArt | https://opengameart.org/content/soccergoal | CC0 | Sim | Sim | Sim | Não obrigatória | 3D: precisaria ser renderizado em 2D | Futebol tradicional | **A**. Não baixado (o jogo é 2D) |
| Opening theme for soccer video games | Música de abertura | ISAo | OpenGameArt | https://opengameart.org/content/opening-theme-for-soccer-video-games | OGA-BY 3.0 | Sim | Sim | Sim | **Obrigatória** | — | — | **B** |
| Announcer voice pack: sports (female) | Narração | WinterWalrus | OpenGameArt | https://opengameart.org/content/announcer-voice-pack-sports-female | CC BY 4.0 | Sim | Sim | Sim | **Obrigatória** | — | — | **B** |
| Football/Soccer pitch map (tabletop) | Mapa de campo | MiniModele | OpenGameArt | https://opengameart.org/content/football-soccer-pitch-map-for-virtual-tabletop | CC BY 3.0 | Sim | Sim | Sim | **Obrigatória** | — | Campo de futebol | **B** |

Recursos que **não existem** com licença limpa nas fontes consultadas: animações completas de jogador de futebol tradicional no estilo do jogo (cabeceio, desarme, defesa do goleiro, lesão, entrada em campo), árbitros, túnel, vestiário e modelos de uniforme. Esses continuam sendo feitos pelo próprio jogo: a folha de sprites do estúdio, os bonecos e o árbitro desenhados por código, as camisas pintadas com as cores do clube e as cenas de túnel e vestiário das versões 19.5 a 21.4.

## 2. Recursos externos que já estavam no jogo

| Nome | Categoria | Autor | Link | Licença | Atribuição | Resultado |
|---|---|---|---|---|---|---|
| 75 CC0 breaking / falling / hit sfx | Áudio | rubberduck | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | CC0 (conferida de novo hoje) | Não obrigatória | **A**, integrado desde a v19.5 |
| Fireworks With Applause Happy People | Áudio | Almitory | https://opengameart.org/content/fireworks-with-applause-happy-people | Várias licenças à escolha, entre elas CC0 (conferida hoje). O jogo usa a CC0 | Não obrigatória | **A**, integrado desde a v19.5 |
| Basic Soccer Pack (6 luvas) | Equipamento | looneybits | https://opengameart.org/content/basic-soccer-pack | CC0 | Não obrigatória | **A**, integrado desde a v19.5 |
| Fireworks Effect Spritesheet | Efeito | jellyfizh | https://opengameart.org/content/fireworks-effect-spritesheet | CC0 (conferida hoje) | Não obrigatória | **A**, integrado desde a v19.6 |
| Exo 2 e Teko | Fontes | Google Fonts | `assets/fonts/LICENCA.txt` | SIL OFL 1.1 | Aviso da licença | **A**, integrado |

## 3. Auditoria do projeto atual

| Grupo | Onde | Origem | Situação |
|---|---|---|---|
| Arte do estúdio (herói, personagens, vida, notícias, menus, troféus, itens) | `assets/**`, cerca de 750 arquivos (webp, png) | Enviada pelo dono do jogo | Própria. Não foi auditada imagem por imagem: o dono garante a autoria. As artes enviadas com marca de terceiros foram recusadas na v19.5 |
| Bonecos do campo, gramado, estádio, efeitos, escudos do Banco Mundial | Desenhados por código (`pitch_view.gd`, `goal_scene.gd`, `crest_art.gd`, shaders) | Originais | **A** |
| 30 escudos de times (`assets/teams/crests`) | Geométricos, com iniciais | Próprios do jogo | Desenhos genéricos, mas **6 nomes lembram clubes reais**: `amsterda_ajax` (sigla "AA"; "Ajax" é marca registrada), `bavaro_munchen`, `londres_city`, `milano_rosso`, `real_castela` e `paris_lumi_re`. Risco de marca: ver PENDÊNCIAS |
| Seleções (`sel_*`) | Cores da bandeira e código do país | Próprios | Sem escudo de federação: **A** |
| Banco Mundial de Clubes | 3.268 nomes reais de clubes (dados do openfootball, CC0) | Dados abertos | A licença dos dados é CC0, mas **nome de clube pode ser marca registrada**. Ver `BANCO_DE_CLUBES.md` e PENDÊNCIAS |
| Sons e trilhas | `assets/audio` (34 arquivos) | Do estúdio, mais os CC0 listados acima | **A** |

## 4. Pendências jurídicas

1. **Nomes de clubes reais** (Banco Mundial, 3.268 clubes) e **6 escudos com nome parecido com clube real**: o mais seguro para a Google Play é trocar por nomes fictícios, ou obter licença. Trocar nomes mexe em IDs guardados nos saves, por isso nada foi alterado sem autorização. O caminho que não apaga carreiras é uma tabela de "nome de exibição" por cima do ID antigo.
2. Freesound: o download de qualquer som exige conta. Os sons CC0 (397434) e CC BY (20784, 196463) só podem entrar se alguém baixar manualmente.
3. itch.io: só a página do Chasersgaming pôde ser lida. Os outros pacotes continuam PENDENTES.
4. Chasersgaming: licença em conflito. Só usar com crédito e share-alike, ou depois de o autor confirmar a CC0 por escrito.
5. Esta auditoria não é parecer jurídico. Antes de publicar na Play Store, vale uma revisão por advogado de propriedade intelectual, principalmente dos nomes de clubes.
