# GitHub Research Report

Data: 06/12/2026. Projeto: RUMO AO ESTRELATO MOBILE, Godot 4.3 com GDScript e Android.

Método:

- Cada repositório foi clonado em modo somente leitura, fora do projeto, com `--depth 1` e sem baixar arquivos LFS.
- A licença foi lida no arquivo `LICENSE` do próprio repositório.
- A versão do Godot foi lida no `project.godot` ou no README.
- Nenhum arquivo foi copiado para o jogo.

## Resumo

| Repositório | Licença | Tecnologia | Compatível com o nosso projeto? | Decisão |
|---|---|---|---|---|
| crystal-cpp/CFM-1 | MIT | Godot 4.7 + C++23 GDExtension (cerca de 10 mil linhas de C++) | Não como código: precisa de biblioteca nativa compilada para Android e de Godot 4.7 | **Só conceitos**, reescritos em GDScript e creditados |
| jameshskelton/PK_Shootout | **Sem licença** (todos os direitos reservados) | Godot 4.6, GDScript | Proibido reutilizar código ou arte | **Só ideias gerais de design**, sem consultar o código ao implementar |
| brenosss/touchlines | **AGPL-3.0** | TypeScript, PixiJS e Bun | Incompatível: AGPL obrigaria publicar o código do jogo, e a linguagem é outra | **Só conceitos** |
| nathanhoad/godot_dialogue_manager | MIT | v4.2 exige Godot 4.6+; para 4.3, a v3.3.3 (a tag existe) ou a v2.x (segundo o README) | Possível com a versão antiga | **Não adotar agora**; aproveitar o conceito de condições |
| codingquests/godot-save-system | MIT (código); arte Kenney CC0 | Godot 4.7 (não testado em versões anteriores, segundo o README) | O código usa `SceneTree.scene_changed` (4.5+) | **Só conceitos**; o nosso sistema já cobre quase tudo |
| nodlag/profily | MIT (port do Graphy, MIT) | Godot 4.6+ | Não garantido em 4.3 | **Só conceito**; painel próprio em modo de teste |
| nathanhoad/godot_sound_manager | MIT | v2.6.2, Godot 4.6+ | Não garantido em 4.3 | **Não substituir** o nosso AudioManager |

## Detalhes por repositório

### 1. CFM-1 (MIT)

Simulação de partida em C++ com goleiros, impedimento, rebotes, xG e carreira.

Conceitos úteis (os números são do código deles e serão recalibrados para o nosso jogo):

- Multiplicador de cansaço `0,62 + 0,38 × stamina`.
- Atributos de goleiro (mergulho, reflexo, posicionamento, reação, chute e físico) derivados do overall.
- Posicionamento do goleiro em relação à bola e saída do gol.
- Gol condicionado à chance criada (xG) e defesa como evento próprio (`chance_saved`).
- Rebote depois de uma defesa.
- Save atômico (`.tmp.json` e depois renomear). Nós já fazemos isso.

**Uso no plano:** Fase 4. Implementação nova em GDScript, crédito em `CREDITOS.md` ("conceitos inspirados em CFM-1, MIT, crystal-cpp"). A licença MIT só exige o aviso quando há cópia de código; mesmo assim, vamos registrar a origem.

### 2. PK_Shootout (sem licença)

Disputa de pênaltis 2D:

- mira com o mouse e barra de força segurando o botão;
- força baixa deixa a bola lenta e força alta desvia a mira;
- o goleiro escolhe o canto com cerca de 0,15 s de reação e tem por volta de 40% de defesas;
- morte súbita.

Sem licença, o código e a arte não podem ser usados. Regras de pênalti e a ideia de "força ideal no meio da barra" são conceitos de design genéricos (o nosso jogo já tem barra de zona desde a v16.5).

**Uso no plano:** Fase 5. Apenas a ideia de desvio de mira com força alta e de atraso de reação do goleiro, implementada do zero em `shootout.gd`.

### 3. touchlines (AGPL-3.0)

Gerenciador de futebol em TypeScript, com árvore de decisão por jogador, posicionamento ofensivo e defensivo, impedimento, substituição pela IA e evolução do jogador. Copiar qualquer trecho obrigaria o jogo inteiro a ser AGPL.

**Uso no plano:** Fase 6. Somente a ideia de separar "decisão" de "execução" e de uma curva de evolução por idade. Nenhum código.

### 4. Dialogue Manager (MIT)

Editor de diálogos com linguagem própria (`.dialogue`), condições, variáveis e balões.

- A versão atual (4.x) exige Godot 4.6+.
- Para Godot 4.3, o README indica a v3.3.x ou a v2.x.
- A tag v3.3.3 existe no repositório, e o README a indica para Godot 4.3. Ela não foi testada no nosso projeto.

Por que não adotar agora:

- Exigiria converter todos os textos atuais, que estão em JSON, para o formato `.dialogue`.
- Acrescentaria um plugin de editor.
- O ganho é pequeno para o nosso formato de escolhas, que já funciona.

**Uso no plano:** Fase 8. Conceito de condições declarativas nos diálogos, dentro do nosso JSON.

### 5. godot-save-system (MIT)

Slots com `state.json` e `meta.json`, escrita atômica, grupo `persist`, migração por versão, sinais `save_failed`/`load_failed` e `list_slots()` do mais recente para o mais antigo.

Comparação com o nosso SaveManager: escrita atômica, migração e backup já existem. O nosso tem **backup `.bak`**, que o deles não tem. Faltam os sinais de falha com aviso na tela e a escrita atômica das configurações.

**Uso no plano:** Fase 10. Conceitos de sinal de falha e de metadados separados.

### 6. Profily (MIT)

Painel de FPS (1% low e 0,1% low), RAM e VRAM, áudio, chamadas de desenho e alertas condicionais. É um port do Graphy. Exige Godot 4.6+ e não foi testado em 4.3.

**Uso no plano:** Fase 9. Um painel simples, escrito por nós, só para testes e fora do APK de produção. Se mais tarde quiser adotar o Profily inteiro, antes é preciso testar numa cópia separada do projeto em 4.3. A licença exige manter o aviso de copyright do Graphy e do Profily.

### 7. Sound Manager (MIT)

Autoload com música, SFX, ambiente, UI e crossfade. Exige Godot 4.6+.

O nosso AudioManager já tem barramentos (Music, SFX, Voice, Ambient), crossfade de música, pool de SFX, variação de tom, ambiente por contexto e vibração.

**Uso no plano:** Fase 9. Só o conceito de limitar vozes simultâneas do mesmo som.

## Recursos externos incorporados até agora

**Nenhum.** Nenhum código, arte ou som destes repositórios entrou no projeto. Quando um conceito for usado, a origem será registrada em `CREDITOS.md` e em `CHANGELOG_GITHUB_EVOLUTION.md`.
