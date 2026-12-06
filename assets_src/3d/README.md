# assets_src/3d: cache de modelos 3D e da pixel art derivada

Esta pasta não entra no APK (`assets_src/*` está no filtro de exclusão do export) e o Godot do jogo não a importa (`assets_src/.gdignore`).

Uma pasta por recurso, com um nome permanente que nunca é reaproveitado:

```
assets_src/3d/<id>/
  meta.json   origem, id da tarefa no Tripo, créditos gastos, prompt, situação
  source/     modelo original (GLB) e versões com rig e animação
  renders/    quadros renderizados (render.gd)
  pixel/      sheet.png, sheet.json e revisao.png (pixelize.py)
```

Situação no `meta.json`: `teste`, `rascunho`, `revisado` ou `aprovado`. Só um recurso `aprovado`, com a sua autorização, pode ser copiado para `assets/` e usado no jogo. Um recurso aprovado nunca é gerado de novo: o pipeline renderiza a partir do `source/` guardado.
