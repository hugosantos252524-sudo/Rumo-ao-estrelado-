# Arquitetura técnica

Versão 20.3. Godot 4.3, só GDScript, renderizador de compatibilidade, tela retrato 720 x 1280.

## 1. Princípios

1. **Um estado só.** Toda a carreira está no dicionário `GameManager.s`, salvo inteiro pelo `SaveManager`. Nada fica espalhado em nós de cena.
2. **Um calendário só.** `CalendarSys` (`s.cal`) define o que acontece em cada dia. Prazos de missões, eventos e partidas usam esse calendário.
3. **Regras em módulos estáticos.** Cada sistema é uma `class_name` com funções estáticas que recebem `s`, como `MissionSys.check(s)`. Isso facilita testar sem interface.
4. **Dados em JSON.** Conteúdo (eventos, conversas, missões, itens, clubes) fica em `data/`, com IDs permanentes.
5. **Contadores existentes são a fonte de verdade.** Sistema novo lê o que já existe; não cria contador paralelo.
6. **Migração por presença de campo.** Save antigo ganha os campos novos com valor padrão em `SaveManager.migrate()`. Nada antigo é alterado.

## 2. Autoloads

| Autoload | Papel |
|---|---|
| `Data` | Carrega os JSON de `data/` (eventos, conversas, missões, clubes, itens) |
| `Assets` | Carrega texturas: retratos, NPCs, escudos, ícones |
| `SaveManager` | Slots, escrita atômica (`.tmp`, conferência, troca), `.bak`, migração (`SAVE_VERSION` = 3), configurações |
| `GameManager` | Dono do estado `s` e do fluxo do dia: ações, eventos, partidas, fim de temporada |
| `AudioManager` | Música, torcida e efeitos |

## 3. Fluxo de um dia

```
Tela INÍCIO -> GameManager.today() (dia do CalendarSys)
  TREINO / TÁTICO / FOLGA / COLETIVA -> do_action() -> módulo (TrainingSys, EventSys...)
                                         -> MissionSys.check(s)
  PARTIDA -> start_match() -> MatchEngine (lances com escolhas) -> finish_match()
                                         -> MissionSys.after_match(s, nota)
  Evento pendente (nas folgas) -> resolve_event(i) -> EventSys.apply()
                                         -> DialogueSys.after_choice() (promessas)
-> end_day() -> _after_day() -> MissionSys.daily(s) (prazos) -> próximo dia
Fim da temporada -> MissionSys.before_season_end -> SeasonSys.end_season -> after_season_end
```

## 4. Módulos por área (`scripts/`)

| Pasta | Módulos |
|---|---|
| `core/` | data, assets, game_manager, studio |
| `calendar/` | calendar |
| `career/` | missions, dialogue, events, season, board, coach_challenge, weekly_goals, achievements, legacy, life, love, vida, finance, medical, news, notify, social, continental, regional, difficulty |
| `match/` | match_engine, keeper |
| `player/`, `training/`, `transfer/`, `relationship/`, `club/` | regras do jogador, treino, transferências, relações, liga e rival |
| `equip/` | equip_sys, equip_ui, kit_figure |
| `notify/` | central de avisos e notificação local (plugin Android pendente) |
| `save/` | save_manager |
| `ui/` | main (roteamento de telas), ui_kit, day_panel, telas em `ui/screens/`, efeitos (fx, motion), cenas de gol e partida de TV |
| `tests/` | test_runner, nav_audit, layout_audit, touch_audit, monkey, stress, screenshots, laboratórios |

## 5. Conversas com memória (v20.3)

- As conversas ficam em `data/dialogues/conversations.json` e entram em `Data.events.random`: mesmo fluxo, mesmas condições e o mesmo painel do dia dos eventos de sempre.
- `EventSys.roll` dá prioridade às conversas de retorno (75%) e uma fatia fixa às demais (35%). Uma conversa não se repete enquanto estiver entre os últimos 10 eventos.
- Uma resposta com `promise` chama `DialogueSys.promise`, que abre a missão. A missão é a fonte de verdade do progresso.
- Quando a missão termina, `MissionSys._finish` chama `DialogueSys.on_mission_end`, que marca a promessa como cumprida, quebrada ou anulada e atualiza a memória da pessoa.
- Promessas ao técnico e ao elenco valem só no clube em que foram feitas (`sync_club`).
- Save: `s.dlg = {v, seq, prom, mem}`.

## 6. Missões (v20.2)

- `MissionSys` com `data/missions/missions.json`. Save: `s.missions = {v, on, hist, ended, gap}`.
- A missão guarda só a linha de base de cada objetivo e lê o progresso dos contadores do jogo.

## 7. Testes

Ver `RELATORIO_DE_TESTES.md`. Todos os testes rodam o jogo de verdade (headless) e terminam com código 1 se algo falhar, o que permite rodá-los no CI do GitHub.

## 8. Build Android

- `export_presets.cfg` (preset "Android"): arm64-v8a e armeabi-v7a, assinatura de release.
- A senha da chave fica só na cópia local, nunca no repositório (os campos são apagados antes do commit).
- Export: `godot --headless --path . --export-release "Android" build/RumoAoEstrelato-Godot.apk`. Conferência com `apksigner verify` e `aapt dump badging`.
