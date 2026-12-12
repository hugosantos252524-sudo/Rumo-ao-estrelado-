# PIXEL 3D GOAL LAB (Prompt Mestre 01: Pixel 3D Revolution)

Este é um laboratório independente e jogável: uma finalização de futebol em 3D com visual de pixel art. Ele serve para avaliar o caminho visual das próximas fases.

**Desde a versão 22.1 a cena também roda DENTRO da partida** (modo partida, `Lance3D`), como descrito em `OPERACAO_RECUPERACAO.md`. Aberto sozinho, o laboratório continua isolado da carreira:
- Não lê nem grava saves.
- Não chama o `MatchEngine` nem o `GameManager`.
- Não altera `Engine.time_scale`.
- Não aparece em nenhum menu do jogo.
- O resultado (GOL, DEFESA ou ERRO) vale só para o protótipo.

## Como abrir

```bash
# editor: abrir scenes/labs/pixel3d_goal_lab.tscn e apertar F6 (rodar cena)
godot --path . res://scenes/labs/pixel3d_goal_lab.tscn      # janela
godot --path . res://scenes/tests/pixel3d_lab_test.tscn     # bateria automática (precisa de tela; no servidor use xvfb-run)
```

A bateria grava as capturas e as medições em `user://shots_p3d/`, nos arquivos `*.png` e `medidas.json`.

Uma cópia das capturas desta entrega fica em `assets_src/pixel3d_lab/`:
- `capturas/`: 18 imagens, em metade do tamanho;
- `comparacao_tempo_real_x_sprites.png`;
- `medidas.json`.

A pasta `assets_src/` fica fora do APK.

## Arquivos

Todos os arquivos são novos. Nenhum arquivo existente do jogo foi alterado.

| Arquivo | Função |
|---|---|
| `scenes/labs/pixel3d_goal_lab.tscn` | Cena do laboratório: um `Control` em tela cheia. |
| `scripts/labs/pixel3d_goal_lab.gd` | Orquestra o lance: etapas A–F, câmera cinematográfica, swipe, goleiro, efeitos, áudio, botões, perfis e modo dev. |
| `scripts/labs/p3d_world.gd` | Campo (grama em pixel, linhas, área, marca do pênalti, gol com traves e rede dinâmica), estádio (arquibancadas, torres de luz, placas sem marcas reais) e torcida em `MultiMesh`. |
| `scripts/labs/p3d_rig.gd` | Jogador 3D procedural de baixo polígono com uniforme configurável e `AnimationPlayer`. Atacante: parado, preparo, corrida, chute, comemoração, lamento. Goleiro: espera, preparo, mergulho esq./dir., rasteira esq./dir., alta, espalmada esq./dir., bloqueio, comemoração. |
| `scripts/labs/p3d_ball.gd` | Bola com física própria e passo fixo: gravidade, efeito, quique e atrito na grama. Colide com as mãos e o corpo do goleiro, as traves, o travessão e a rede (fundo, laterais e teto). |
| `scripts/labs/p3d_shot.gd` | Funções puras do chute. Lê o gesto: direção vira canto, altura vira subida, comprimento e velocidade viram força, curva do traço vira efeito. Também faz a trajetória analítica e a previsão. |
| `scripts/labs/p3d_art.gd` | Arte compartilhada: materiais toon com paleta limitada e contorno, texturas geradas (grama, bola, sombra), shader de pós-processamento pixel (posterização) e shader da torcida. |
| `scripts/tests/pixel3d_lab_test.gd` e `.tscn` | Bateria do laboratório: 45 verificações, 18 capturas e medições de FPS. |
| `PIXEL3D_LAB.md` | Este documento. |
| `assets_src/pixel3d_lab/` | Capturas, comparação e medições (fora do APK). |

## Arquitetura

```
Control (pixel3d_goal_lab.gd)
├─ SubViewportContainer  stretch, stretch_shrink 3 (equilibrado) ou 4 (econômico), filtro NEAREST,
│  │                     material canvas_item com o shader PIXEL_POST (12 níveis por canal)
│  └─ SubViewport (own_world_3d)  renderiza 240x426 ou 180x320 e é ampliado sem suavização
│     ├─ P3DWorld   ambiente, luz, campo, gol, rede, estádio, torcida
│     ├─ P3DRig     atacante (camisa 10, uniforme trocável)
│     ├─ P3DRig     goleiro (uniforme laranja)
│     ├─ P3DBall
│     ├─ mira (toro), pontos da trajetória (MultiMesh), partículas (CPUParticles3D)
│     └─ Camera3D   enquadramentos: orbit, swipe (ATRÁS/TV/BAIXA), chase, goal_side, keeper, miss, celebrate
├─ HUD: título, etapa, dev (FPS, resolução, chamadas de desenho), faixa do resultado, barra de força
└─ painel de botões (2 linhas x 4): INICIAR, REINICIAR, PULAR CENA, UNIFORME, CÂMERA, REDUZIDAS, PERFIL, DEV
```

### Simulação

O lance avança em passos fixos de 1/120 s:
- a bola, o goleiro e as animações (`AnimationPlayer` em modo manual) andam juntos;
- a câmera lenta do gol é local (`time_k = 0.3`);
- PULAR CENA roda a mesma simulação de uma vez, por isso o resultado é idêntico ao do lance assistido.

O teste confirma isso: DEFESA nos dois casos, em cerca de 60 ms.

### Swipe

- O ponto final do dedo é projetado no plano do gol (raio da câmera até z = 0). Assim, a mira fica onde o dedo apontou, em qualquer câmera.
- O comprimento e a velocidade do gesto definem a força (13 a 31 m/s). Força acima de 86% sobe a bola.
- A curvatura do traço define o efeito.
- Gestos para baixo ou curtos demais são recusados, e a tela explica o motivo.
- Toque e mouse funcionam pelo mesmo caminho, porque o projeto já emula toque a partir do mouse.

### Goleiro

- Prevê onde a bola cruza a linha usando a mesma fórmula do chute.
- Reage depois de um tempo de reação sorteado.
- Escolhe a animação pela altura e pelo lado: rasteira, mergulho, alta, bloqueio ou espalmada.
- Se alcança a bola, decide entre encaixar e espalmar. Se não alcança, a bola passa.

### Perfis

| | EQUILIBRADO | ECONÔMICO |
|---|---|---|
| Resolução interna | 240x426 (1/3) | 180x320 (1/4) |
| Sombras, névoa, brilho dos refletores | sim | não |
| Torcedores visíveis | 1400 | 450 |
| Contorno dos modelos | sim | não |
| Partículas | 100% | 40% |

Animações reduzidas usam a configuração do jogo (`SaveManager.settings`, somente leitura) e podem ser trocadas no botão. No modo reduzido, a apresentação fica curta e não há câmera lenta, tremor de câmera nem confete.

## Áudio

O laboratório só reaproveita sons que já existem no projeto, todos CC0 e listados em `CREDITOS.md`:
- `assets/audio/sfx/`: kick, whoosh, save, impact, net, goal, crowd_roar, applause, ooh, whistle;
- `assets/audio/ambient/torcida.ogg`.

Nenhum som novo foi baixado.

## Medições

Feitas em um servidor sem placa de vídeo: xvfb com Mesa llvmpipe, renderização por software, 720x1280.

| Perfil | FPS médio | Pior quadro | Chamadas de desenho | Resolução |
|---|---|---|---|---|
| EQUILIBRADO | 48.9 | 29.4 ms | 129 | 240x426 |
| ECONÔMICO | 60.0 (limite) | 18.7 ms | 57 | 180x320 |

**Esses números não valem como aprovação em Android.** O desempenho em celular só pode ser confirmado em um aparelho real.

## 3D em tempo real x 3D convertido em pixel art

| | 3D em tempo real com visual pixel (este laboratório) | 3D renderizado e convertido em sprites (`tools/pixel_pipeline`) |
|---|---|---|
| Câmera | Livre e cinematográfica: segue a bola, vira, aproxima | Fixa nos ângulos renderizados (ex.: 0°, 45°, 90°) |
| Animação | Mistura de poses, qualquer ângulo, sem custo de memória por quadro | Cada ângulo × animação × quadro vira um PNG; a folha cresce rápido |
| Fidelidade ao estilo atual | Boa de longe; de perto parece "voxel/low-poly" | Muito alta: usa a paleta do herói e contorno de 1 px, igual aos sprites atuais |
| Física e reação | Reais: bola, rede e goleiro reagem à trajetória | Precisa ser falsificada em 2D |
| Custo em celular | GPU todo quadro; precisa do perfil econômico e de teste em aparelho | Quase nenhum: desenhar sprites |
| Produção | Código e modelos procedurais; sem créditos | Exige modelo, render, revisão e aprovação de cada folha |
| Encaixe no jogo atual | Cena separada (lance especial) | Entra direto no `PitchView` e na `GoalScene` atuais |

## Limitações conhecidas

- Os modelos são procedurais e feitos de caixas: não há malha esculpida nem rosto detalhado.
- A rede é desenhada com linhas (`ImmediateMesh`) e deforma por "estufamento". Não há simulação de pano.
- A torcida pula em conjunto pelo shader; não há torcedores individuais animados.
- Só há um lance: o pênalti de dentro da área, com chute de pé direito.
- Os parâmetros do goleiro (tempo de reação, alcance) são fixos e não usam os atributos da carreira.
- O FPS foi medido sem GPU. Falta o teste em aparelho Android.
- O laboratório não entra no menu do jogo. Isso é proposital, até a aprovação do proprietário.
