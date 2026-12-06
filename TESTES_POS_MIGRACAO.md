# Testes pós-migração: Godot 4.3 → 4.7.2

Data: 06/12/2026. Branch: `migration/godot-4.7.2`. Jogo v20.4.

Todos os testes rodaram no Godot de verdade, um de cada vez, com pasta de dados (`user://`) própria para cada versão do motor. A bateria é a mesma da v20.3. Nenhum teste foi duplicado: só 2 testes foram ajustados (ver o fim deste documento).

## 1. Bateria completa: antes e depois

| Teste | Godot 4.3 (v20.3, dados limpos) | Godot 4.7.2 (antes das correções) | Godot 4.7.2 (final) |
|---|---|---|---|
| `test_runner` | 584 OK, 2 falhas (dependência de ordem, corrigida na v20.3) | 585 OK, 1 falha + 397 erros de lambda no log | **586 OK, 0 falhas** |
| `nav_audit` | rc=0 | rc=0 | **rc=0** |
| `layout_audit` | rc=0 | rc=0 | **rc=0** |
| `touch_audit` | rc=0 | rc=0 | **rc=0** |
| `monkey` (robô) | rc=0 | rc=0 | **rc=0** |
| Capturas de tela | 99 | 99 | **99, 0 erros** |
| `stress` (10 carreiras, cerca de 20 temporadas cada) | 0 problemas | 1 tipo: save/load divergente (8 vezes, na 16ª casa decimal) | **rc=0, 0 problemas** (10 carreiras, 20.380 dias, 4.202 partidas) |
| Erros de script (`SCRIPT ERROR`) | 0 | 0 | **0** |
| Erros de lambda com nó liberado | 0 | 397 | **0** |

Equilíbrio no stress final (gols por jogo, média das carreiras): Atacante 0,80, Meia 0,47, Volante 0,19, Zagueiro 0,16. Na v20.3 com o 4.3: 0,71, 0,46, 0,19 e 0,16. A diferença está dentro da variação entre rodadas; as regras das partidas não mudaram.

## 2. Saves

Cópias dos 6 saves de teste (formatos 1, 2 e 3 do save, de carreiras novas e de carreiras com mais de 100 dias) foram carregadas no 4.3 e no 4.7.2, cada motor na sua pasta. O estado inteiro carregado foi comparado campo a campo.

| Slot | Formato | Resultado |
|---|---|---|
| 1 | 3 | Idêntico |
| 2 | 3 | Idêntico (o calendário tem 1 aviso, igual nos dois motores: é do save, não do motor) |
| 4 | 3 | Idêntico |
| 6 | 1 | Idêntico, menos a hora de uma notificação criada no momento em que o save abre (1 segundo de diferença entre as duas execuções) |
| 7 | 1 | Idem |
| 9 | 1 | Idêntico |

Carreira, clube, posição, dia, missões, conversas, inventário e relações: tudo igual. Nenhuma migração de dados nova foi necessária.

### Precisão dos números no save

O stress do 4.7.2 achou 8 diferenças do tipo `95.6000000000001 → 95.6` depois de salvar e carregar. A investigação, com 200.000 números testados:

| | Godot 4.3 | Godot 4.7.2 |
|---|---|---|
| Gravação (`JSON.stringify` com precisão total) | só 15 dígitos | número exato (17 dígitos) |
| Leitura (`JSON.parse_string`) | pode errar na última casa | pode errar na última casa |
| Números que voltam diferentes após salvar e carregar | **39%** | **14%** |
| Tamanho da diferença | até 1e-13 | até 1e-14 |

Ou seja: o 4.3 já perdia essa casa, e mais vezes, mas o teste não via porque gravava e mostrava os números com os mesmos 15 dígitos. O 4.7.2 grava melhor, e o teste passou a enxergar o erro de leitura, que é do motor nas duas versões. Para o jogador não muda nada: a diferença está na 15ª casa decimal. O teste agora compara números com tolerância relativa de 1e-12 (`scripts/tests/stress.gd`).

## 3. Exportação Android

| Item | v20.3 (Godot 4.3) | v20.4 (Godot 4.7.2) |
|---|---|---|
| Assinatura | v2 + v3, certificado `b02043cd…7ee7` | **v2 + v3, mesmo certificado**: instala por cima, sem perder o save |
| Pacote | `com.hugogamestudio.rumoaoestrelato.godot` | igual |
| Versão | 20.3 (2030) | 20.4 (2040) |
| Android mínimo (minSdk) | 21 (Android 5.0) | **24 (Android 7.0)** |
| Android alvo (targetSdk) | 34 | **36** (exigência atual do Google Play) |
| Permissões | só `VIBRATE` | só `VIBRATE` |
| Arquiteturas | arm64-v8a, armeabi-v7a | iguais |
| Páginas de memória das bibliotecas | 4 KB | **16 KB** (exigência do Android 15+ e do Google Play) |
| `zipalign` | OK | OK |
| Tamanho do APK | 84,9 MB | 91,9 MB (motor maior) |
| Ferramentas, `assets_src` e testes dentro do APK | não | não |

## 4. Imagem e desempenho

- Comparei capturas das mesmas telas nos dois motores, lado a lado: início, partida, estatísticas, Clubes do Mundo e disputa de pênaltis. A pixel art, as fontes, o campo e as linhas finas da rede são iguais. As diferenças em pixels vêm do conteúdo sorteado (adversário, placar) e da fase das animações.
- Tempo da bateria `test_runner`: 173 s nos dois motores.
- Renderizador: `gl_compatibility` (OpenGL ES 3) nos dois.

## 5. Ferramentas

| Item | Resultado |
|---|---|
| Plugin `addons/rae_notify` (notificações nativas, pendente) | Carrega no editor 4.7.2 sem erros. Continua desligado e fora do APK, como no 4.3 |
| CI do GitHub | Aponta para o 4.7.2 |
| `tools/preparar_ambiente.sh` | Aponta para o 4.7.2 |

## 6. Testes ajustados

1. `test_runner`, tela Clubes do Mundo: o 4.7 pôs um campo de busca dentro do menu do `OptionButton`. O teste conta só os campos de texto da própria tela.
2. `stress`, save e load: compara números com tolerância de 1e-12 (seção 2).

## 7. Pendente

- **Celular Android de verdade:** FPS, memória, tempo de carregamento e toque físico. Este servidor não tem emulador (sem KVM) nem aparelho conectado. Recomendo instalar o APK de teste num celular antes de mesclar a branch.
- **Android 5 e 6:** o Godot 4.7 não roda neles (minSdk 24). Quem tem um aparelho desses fica na v20.3.
