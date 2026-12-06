# Compatibilidade: Godot 4.3 → 4.7.2

Data: 06/12/2026. Branch: `migration/godot-4.7.2`.

Fontes: os guias oficiais de migração do Godot ("Upgrading from 4.3 to 4.4", "4.4 to 4.5", "4.5 to 4.6" e "4.6 to 4.7"), lidos no código-fonte da documentação (repositório `godotengine/godot-docs`), e as notas das versões 4.6 e 4.7 em godotengine.org. Cada mudança foi conferida contra o código do jogo com busca nos arquivos e com a bateria de testes executada no 4.7.2.

## Por que 4.7.2

- É a versão estável mais nova (4.7 saiu em junho de 2026; 4.7.2 é a segunda correção, com 57 consertos).
- Não existe 4.8 estável. Versões beta e RC não entram em produção, como você pediu.
- Também testei a 4.6.3 antes da sua decisão: o resultado foi igual, com as mesmas 2 correções necessárias.

## Mudanças incompatíveis e efeito no jogo

| Versão | Mudança | Usamos? | Efeito | Ação |
|---|---|---|---|---|
| 4.4 | `FileAccess.store_*` passa a retornar `bool` | Sim (saves) | Nenhum: o GDScript continua compatível | Nenhuma |
| 4.4 | `@export_file` grava `uid://` | Não | — | — |
| 4.4 | Arquivos `.uid` ao lado de cada script | Sim | 94 arquivos `.uid` novos | Versionados no git (recomendação oficial) |
| 4.4 | `Curve` limita os valores ao intervalo | Não | — | — |
| 4.4 | Sensores do Android desligados por padrão | Não usamos sensores | Nenhum | — |
| 4.5 | `Resource.duplicate(true)` não copia recursos externos | Só `Dictionary.duplicate(true)` (não muda) | Nenhum | — |
| 4.5 | GLTF com tipos de 64 bits | Só a ferramenta do pipeline 3D | Nenhum para GDScript | — |
| 4.5 | `RichTextLabel.add_image` com parâmetros novos | Não usamos `add_image` | — | — |
| 4.6 | `AnimationPlayer.current_animation` vira `StringName` | Não usamos `AnimationPlayer` no jogo | — | — |
| 4.6 | Formato `.tscn` (IDs únicos de nó, sem `load_steps`) | Sim | Compatível nos dois sentidos; o 4.7 lê as cenas atuais sem conversão | As cenas são regravadas quando editadas |
| 4.6 | Clique não mostra mais o contorno de foco | Botões com `FOCUS_NONE` | Nenhum | — |
| 4.6 | Glow com padrões novos | Não usamos `Environment` | — | — |
| 4.6 | Estrutura do projeto Android (build Gradle) | Usamos o modelo pronto, sem Gradle | Nenhum | — |
| 4.6+ | **Lambda que captura um nó já liberado: aviso e `null`** | Sim | 397 erros no log (sem efeito visível) | **Corrigido** com referências fracas (ver abaixo) |
| 4.7 | `PopupMenu` com campo de busca interno | `OptionButton` em Clubes do Mundo | Nenhum para o jogador; um teste contava esse campo | **Teste ajustado** |
| 4.7 | Linhas com antialiasing sem a "pluma" extra | `draw_polyline(..., true)` na rede dos pênaltis | Linhas finas um pouco mais finas | Conferido nas capturas |
| 4.7 | Método que herda retorno tipado precisa de `return` | Não ocorre | Nenhum erro de análise nos 80 scripts | — |
| 4.7 | ID de dispositivo do mouse e do teclado | Não comparamos `InputEvent.device` | — | — |
| 4.7 | `AudioStreamPlayer.area_mask` padrão 0 | Não usamos `Area2D` | — | — |
| 4.7 | Animação: `length` em `double`, `BlendSpace` com modo novo | Não usamos `AnimationTree` | — | — |
| 4.4+ | Android mínimo API 24, alvo API 36, bibliotecas com páginas de 16 KB | Sim (export) | Android 5 e 6 deixam de ser suportados | Registrado |
| 4.7 | `JSON.stringify(..., full_precision)` grava o número exato (o 4.3 gravava 15 dígitos) | Sim (saves) | A leitura do motor erra na última casa nas duas versões; o 4.7 erra menos | Teste de stress com tolerância 1e-12 |
| 4.6 | Estrutura do build Gradle do Android | Plugin `rae_notify` (desligado) | Nenhum hoje; quando o AAR for compilado, usar o modelo Gradle do 4.7 | Registrado em pendências |

## O que não muda

- **Renderização:** continua o `gl_compatibility` (OpenGL ES 3), o mais compatível com celulares antigos. As mudanças de renderização do 4.6 e do 4.7 (glow, HDR, escala de viewport) são do 3D ou do renderizador Mobile.
- **Pixel art:** o filtro "nearest" é da configuração do projeto e dos nós, e não mudou. O reimport das 830 imagens e áudios manteve todos os parâmetros que já existiam. O 4.7 só acrescentou parâmetros novos com o valor padrão (por exemplo, `channel_remap` nas texturas).
- **Saves:** são JSON escritos com `FileAccess`. O formato não depende da versão do motor. Os saves antigos (versões 1, 2 e 3 do save) são lidos e migrados pelo mesmo código.
- **Plugins:** só `addons/rae_notify`, plugin de editor do aviso nativo (pendente). Está desligado e não vai no APK. Testei com ele ligado num projeto separado no editor 4.7.2: carregou sem erro. Nenhuma GDExtension.
- **Autoloads:** os mesmos 5 (`Data`, `Assets`, `SaveManager`, `GameManager`, `AudioManager`), sem mudança.

## Correções feitas no código

1. **Lambdas adiados com nós liberados.**
   - O ajuste de altura dos botões de lista e a animação de entrada das listas rodam um quadro depois, com `call_deferred`.
   - Se a tela é trocada nesse meio-tempo, os nós capturados já foram liberados. O 4.3 passava o objeto morto em silêncio, e `is_instance_valid` o descartava. O 4.6+ registra um erro e passa `null`.
   - O comportamento era o mesmo, mas o log enchia de erros (397 por execução da bateria).
   - Correção: `UI.fit_height` (novo, usado em 4 lugares que tinham o mesmo código repetido) e `FX.slide_in` passaram a guardar referências fracas (`weakref`), o mesmo padrão que `UI.when_ready` e `FX._failsafe` já usavam.
2. **Teste da tela Clubes do Mundo.** Agora conta só os campos de texto da própria tela, ignorando o campo de busca interno do menu do `OptionButton`.

## Achado que não é do motor

Com dados limpos (primeira execução), o Godot 4.3 e o 4.6 falhavam nas mesmas 2 verificações do pedido de notificações. A causa era a dica do Hugo, que abria antes. O teste foi corrigido já na v20.3, porque o CI do GitHub sempre roda com dados limpos.
