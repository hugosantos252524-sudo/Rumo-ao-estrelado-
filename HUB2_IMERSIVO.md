# HUB 2.0: experiência imersiva (v22.5)

Relatório da implementação do HUB 2.0 no projeto original (Godot 4.7.2, branch `migration/godot-4.7.2`).
Nada foi recriado: a navegação continua passando por `main.go()`, as telas antigas continuam inteiras
e a interface anterior volta em **Configurações > Interface > CLÁSSICA**.

## 1. Auditoria (antes de mudar)

| Peça | Onde | Como estava |
|---|---|---|
| Cena principal | `scenes/main/main.tscn` + `scripts/ui/main.gd` | `root_box` com a barra de cima (`top`), a área das telas (`host`) e a navegação de 6 abas; `overlay` por cima |
| Navegação | `main.go(nome)` | Porta única. Cria a tela de novo a cada troca, com transição cruzada. `live_match_lock` impede sair da partida ao vivo |
| VOLTAR do Android | `main._back()` | `PARENT` → aba → INÍCIO; na partida ao vivo não fazia nada |
| Barra de cima | `main._build_top()` | Rosto, apelido, número, OVR, clube, data, nível, sino, saldo e energia, em **todas** as telas da carreira |
| Barra de baixo | `main._build_nav()` | 6 abas em **todas** as telas da carreira (inclusive na partida) |
| Telas | `Screen` (`screen_base.gd`) | Rolagem própria por toque; `back_button()` desenhava um VOLTAR dentro da tela em 13 telas |
| INÍCIO | `home_screen.gd` | Banner do herói, painel do dia (`DayPanel`), próximos dias, status, vida, avisos, metas, objetivos e notícias |
| Partida | `match_screen.gd` | Placar grande (escudos de 92 px, placar de 96 px), campo de 330 px, narração, decisões |
| Android | `export_presets.cfg` | `screen/immersive_mode=true` (barras do sistema sempre ocultas); `_apply_safe_area()` respeita entalhe e barra de gestos |

Problemas encontrados: com as duas barras fixas, a partida ficava com 330 px de campo numa tela de 1280;
o VOLTAR do Android durante um minigame ou lance 3D trocava a tela de baixo; a rolagem do INÍCIO voltava
ao topo sempre que se voltava de um módulo; a partida não tinha pausa.

## 2. Fluxo da navegação

```
 HUB (INÍCIO)  ── cabeçalho do jogador + navegação de 6 abas
   │ atalho / aba / aviso / notificação  ──>  main.go(tela)
   │                                            │ imm.on_go(): guarda a rolagem e a origem
   │                                            │ imm.layout(): o que fica em volta
   v                                            v
 MÓDULO (jogador, treino, clube, vida, calendário, mais...)
   barra de contexto: [<]  TÍTULO / subtítulo · data   [rosto] OVR · energia
   sem navegação de baixo
   │ [<] ou VOLTAR do Android  ──>  imm.back_target(): origem → destino da tela → PARENT → HUB
   v
 HUB de novo, na mesma rolagem

 PARTIDA
   antes do apito: barra de contexto (dá para voltar)
   ao vivo: nenhuma barra geral (perfil "partida")
     placar de transmissão PRESO NO TOPO (fora da rolagem; nunca sai de vista)
                           [competição · rodada · mando · clima   II]
                           [SIG (escudo)  0 - 0  (escudo) SIG ]  [minuto]
     campo grande (42% da altura) + cartão do jogador no canto
     lance decisivo: narração e pressão recolhem; ficam o lance e as opções
     finalização / jogada 3D: camada própria; VOLTAR do Android não troca a tela
     II ou VOLTAR do Android: PAUSA (continuar, velocidade, lances 3D, simular o resto e sair)
   fim de jogo: barra de contexto volta; [<] leva ao HUB
```

Estados da partida pedidos e onde estão:

| Estado | Como aparece |
|---|---|
| A. Início | Abertura que já existia (confronto, escalações, entrada, cerimônia, apito), sem barras gerais |
| B. Em andamento | Placar compacto preso no topo (`_pin_board`, fora da rolagem), campo grande, narração |
| C. Lance decisivo | `_focus_ui(true)`: narração e barra de pressão recolhem |
| D. Finalização 3D | `Lance3D` / `Play3D` por cima de tudo, sem barras do HUB |
| E. Gol | Cenas de gol que já existiam; o placar "vira" no placar compacto |
| F. Intervalo | Cena do vestiário que já existia |
| G. Final | Cenas de fim de jogo; depois, barra de contexto com VOLTAR |
| H. Pausa | `pause_menu()`: relógio, minicampo, narração e próximo lance esperam |

## 3. Arquivos

Criados:
- `scripts/ui/immersive_mode_manager.gd` (`ImmersiveMode`): perfis (hub, contexto, partida, clássica), pilha de origem, rolagem por tela, atividade em andamento, tela cheia do Android.
- `scripts/ui/hub_kit.gd` (`HubKit`): design system do HUB.
- `scripts/tests/hub2_shots.gd` + `scenes/tests/hub2_shots.tscn`: bateria com capturas.
- `HUB2_IMERSIVO.md` (este relatório).

Alterados:
- `scripts/ui/main.gd`: `imm`, `_apply_layout()`, `relayout()`, `_build_hub_top()`, `_build_ctx_top()`, `_back()`; sino, saldo e XP viraram funções reaproveitadas.
- `scripts/ui/screen_base.gd`: `back_button()` guarda o destino; no HUB 2.0 o botão fica só na barra de contexto.
- `scripts/ui/screens/home_screen.gd`: `_hub2()`; o INÍCIO anterior virou `_classic()`, sem mudar o conteúdo.
- `scripts/ui/screens/match_screen.gd`: placar compacto, campo maior, cartão do jogador, estado C, pausa. O placar anterior virou `_board_classic()`.
- `scripts/ui/screens/more_screens.gd`: Configurações > Interface.
- `scripts/tests/test_runner.gd`: bloco v22.5 (somente acrescentado).

Não mudou: saves, `SAVE_VERSION`, IDs, calendário, estatísticas, contratos, bancos de jogadores e clubes, MatchEngine, minigames.
Preferências novas ficam em `settings.json`: `ui_hub` ("hub2" / "classico") e `android_fs` ("sempre" / "atividades").

## 4. Design system (`HubKit`)

| Peça | Uso |
|---|---|
| `card(cor)` | Cartão escuro com borda fina, brilho da cor e vidro |
| `head(título, ícone, cor, ação)` | Título de seção com "VER TUDO >" opcional |
| `link()` | Link discreto com seta (72 px de toque) |
| `stat_cell()` | Número grande + legenda |
| `pill()` | Data, horário, mando, estádio |
| `ovr_box()` | Caixa dourada do OVR |
| `energy()` | Bateria, porcentagem e barra (verde / dourado / vermelho) |
| `back_pill()` | VOLTAR discreto (80 x 80) |
| `tile()` | Atalho com arte do módulo, ícone, título, subtítulo e selo |
| `crest_name()`, `short3()` | Escudo com nome; sigla de 3 letras para o placar |

Cores, fontes, botões e animações de toque são os do `UI` (vermelho #e0283c, preto #0b0709, dourado #f5c542).
Toque mínimo de 72 px em tudo que é novo.

## 5. Android: tela cheia de verdade

Tela cheia do Android é a do sistema (`DisplayServer.window_set_mode`), não esconder peças do Godot.
- Padrão **SEMPRE OCULTAS**: igual a antes (o APK já sai com `immersive_mode=true`); nada é chamado.
- **SÓ OCULTAS NAS ATIVIDADES**: no HUB e nos menus as barras do sistema aparecem (`WINDOW_MODE_WINDOWED`); nos módulos e na partida somem (`WINDOW_MODE_FULLSCREEN`). Só troca quando muda, e só no Android.
- A área segura (entalhe, barra de gestos) continua no `_apply_safe_area()`, que roda a cada mudança de tamanho.
- **Não testado em aparelho**: a troca de barras do sistema só existe no Android; aqui foi verificada a regra, não o efeito.

## 6. Reversão segura

Configurações > Interface > **CLÁSSICA** devolve a interface anterior inteira (barra completa e navegação em todas as telas,
INÍCIO anterior, placar grande, VOLTAR dentro das telas). Não precisa reiniciar. Nenhuma tela antiga foi apagada.
