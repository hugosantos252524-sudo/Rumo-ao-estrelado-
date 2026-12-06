# Pipeline 3D → pixel art

Projeto Godot auxiliar. Não vai no APK (`tools/*` está no filtro de exclusão do export), e o Godot do jogo não o importa, porque a pasta tem o seu próprio `project.godot`.

Objetivo: transformar um modelo 3D (do Tripo AI ou de outra fonte com licença) em folhas de sprites em pixel art, no mesmo formato e com a mesma paleta das artes do jogo. **A pixel art continua sendo a prioridade.** Nenhum sprite 2D do jogo é trocado automaticamente: um resultado só entra no jogo depois de revisado e aprovado por você.

## Arquivos

| Arquivo | Função |
|---|---|
| `make_test_model.gd` / `.tscn` | Cria um jogador de teste por código (articulações e animações "idle" e "chute") e exporta em GLB. Serve para testar o pipeline sem gastar créditos. |
| `render.gd` / `.tscn` | Abre um GLB em tempo de execução e renderiza quadros PNG com câmera ortográfica, luz e tamanho fixos, em vários ângulos. Grava um `render.json` com os parâmetros. |
| `pixelize.py` | Converte os quadros em pixel art: recorte comum, redução para a altura alvo, paleta limitada tirada de `heroi_anim.png` mais as cores do uniforme, sem dithering, alfa sem meio-termo e contorno de 1 px. Gera `sheet.png`, `sheet.json` e `frames/`. |

## Uso

O render precisa de tela. No servidor, use `xvfb-run`; em modo headless os modelos saem vazios.

```bash
cd tools/pixel_pipeline

# 1. modelo de teste (opcional; sem custo)
xvfb-run -a godot --path . res://make_test_model.tscn -- out=/tmp/pp/teste.glb

# 2. renderizar uma animação em 3 ângulos, 8 quadros cada
xvfb-run -a godot --path . -- model=/tmp/pp/teste.glb out=/tmp/pp/renders anim=chute \
    frames=8 angles=0,45,90 size=256 elev=20 light=-45

# 3. pixel art com a paleta do herói
python3 pixelize.py --src /tmp/pp/renders --out /tmp/pp/pixel --height 126 --colors 48 \
    --palette-from ../../assets/players/anim/heroi_anim.png
```

`sheet.json` usa o formato de `data/players/hero_anim.json`: cada quadro é `[x, y, w, h, âncora_x, âncora_y]`, com uma animação por ângulo. Também guarda os parâmetros do render e o `sha1` dos quadros de origem, para refazer o resultado igual.

## As 10 etapas

1. **Gerar** o modelo base (Tripo `make --for anim`), com estimativa de custo antes (`--dry-run`).
2. **Revisar** o modelo: proporção, mãos e pés, nada de marca ou escudo.
3. **Textura**: cores lisas do uniforme, sem detalhes que somem em 126 px.
4. **Rig e animação**: idle, andar, correr, chute, passe, drible, comemoração, cabeceio e defesa do goleiro.
5. **Pose e câmera**: ângulos e elevação fixos, iguais para todas as animações.
6. **Render** com resolução controlada (`render.gd`).
7. **Pixel art** com paleta limitada (`pixelize.py`).
8. **Revisão manual** quadro a quadro, com retoque à mão se for preciso.
9. **Folha de sprites** e importação no Godot (mesmo formato do herói animado).
10. **Teste no Android**: tamanho, leitura na tela e memória.

## Regras de custo

- Antes de cada geração, rodo `--dry-run --json` e mostro a estimativa.
- Nada de geração em massa sem a sua aprovação. O piloto autorizado é de até cerca de 400 créditos.
- Um recurso aprovado nunca é gerado de novo: tudo é refeito a partir do GLB guardado em `assets_src/3d/<id>/source/`.
- `tripo redo` cobra na hora, então só uso com a sua autorização.
- Código de saída 4 (créditos insuficientes): paro e aviso. Código 7 (rede): não reenvio, para não pagar duas vezes.

## Resultado do teste (06/12/2026)

Com o modelo de teste, foram 24 quadros (chute, 3 ângulos × 8 quadros) numa folha de 784×378 px, com quadros de 98×126 px. As cores ficaram estáveis em todos os quadros: calção branco e camisa vermelha, sem trocar de tom entre um quadro e outro. Resultado em `assets_src/3d/teste_procedural/pixel/`.
