# Changelog: Evolução 2.0

Melhorias do Prompt Mestre 2.0. As fases anteriores (goleiros v20.0 e pênaltis v20.1) estão em `CHANGELOG_GITHUB_EVOLUTION.md`.

## Fases 1 e 2 (06/12/2026): auditoria, pesquisa e ambiente

- **Documentos novos:**
  - `AUDITORIA_EVOLUCAO_2.md`
  - `RELATORIO_REPOSITORIOS_GITHUB_2.md`
  - `RELATORIO_AMBIENTE_DESENVOLVIMENTO.md`
  - `RELATORIO_ECOSSISTEMA_MCP.md`
  - `ARQUITETURA_AGENTES_IA.md`
  - `PLANO_EVOLUCAO_RUMO_AO_ESTRELATO.md`
  - `RELATORIO_AUDITORIA_JOGO.md`
  - este arquivo
  - `TESTES_EVOLUCAO_2.md`
- **Ferramenta instalada neste contêiner:** gdtoolkit 4.5.0 (MIT). Testada com gdlint e gdparse.
- **Código de jogo alterado:** nenhum.
- **Recursos externos incorporados:** nenhum.
- **Descartados:**
  - gloot e o inventory-system como dependência (o sistema atual é mais completo);
  - zprofiler e godot_tracy (exigem recompilar o motor);
  - código de PK_Shootout (sem licença) e touchlines (AGPL).

## Fase 5 (06/12/2026, versão 20.3): conversas com memória

- **Conversas com 4 respostas** com o técnico, o empresário, a imprensa, a família e o elenco (16 conversas novas e 2 coletivas novas). Aparecem nas folgas, pelo mesmo caminho dos eventos de sempre.
- **Promessas ligadas às missões:** prometer abre ou assume a missão correspondente (por exemplo, "prometo melhorar nos treinos" abre a missão de treino). Quando a missão termina, a promessa fica como cumprida ou quebrada.
- **Memória com consequência:** cumprir melhora a relação com quem ouviu; quebrar piora, e a pessoa volta a cobrar. Quem já foi enganado desconfia, e as promessas novas rendem metade. O humor muda o rosto do técnico.
- **Frequência:** as conversas têm uma fatia própria do sorteio dos dias de folga (cerca de 1 em cada 5 eventos) e não se repetem logo em seguida. Na primeira medição elas quase não apareciam (1 em 50 eventos), porque disputavam com mais de 60 eventos comuns.
- **Dica em cada resposta** com o que ela promete, e seção de promessas na aba Rotina da tela de missões.
- **Save versão 3** com migração automática (campo `s.dlg`).
- **Troca de clube:** promessas ao técnico e ao elenco valem só no clube em que foram feitas.
- **Revisão de código com agentes** antes da entrega: 6 achados, todos corrigidos e cobertos por testes.
- **Recursos externos:** nenhum.
- **Código alterado:** `dialogue.gd` (novo), `conversations.json` (novo), `events.gd`, `events.json`, `missions.gd`, `missions_screen.gd`, `day_panel.gd`, `game_manager.gd`, `save_manager.gd`, `data.gd`, testes (`test_runner`, `stress`, `screenshots`).

## Fase 4 (06/12/2026, versão 20.2): missões e saves

- **Sistema único de missões (`MissionSys`)** com catálogo em JSON: 23 missões em 9 categorias (pessoal, treinador, clube, temporada, patrocinador, relacionamento, treino, partida, especial).
  - Exemplos do pedido que entraram: 10 gols na temporada, 8 assistências, titular em 5 jogos seguidos, melhorar a finalização (atributo principal da posição), ganhar a confiança do técnico, conquistar um título, cumprir uma promessa e conseguir uma transferência.
  - Estados disponível, ativa, concluída, falhou e cancelada. Aceitar, recusar e desistir, cada um com consequência definida nos dados.
  - Progresso lido dos contadores existentes; prazos no calendário central. Nenhum contador nem calendário duplicado.
- **Tela MISSÕES** (MAIS > Missões) com abas Ativas, Ofertas, Rotina e Arquivo. Metas da semana, desafio do treinador, diretoria e objetivos da temporada aparecem juntos, sem mudar o funcionamento.
- **Saves:** versão 2 com migração automática, inventário migrado no mesmo lugar, troca do arquivo conferida, aviso na tela quando o save falha e configurações com escrita atômica.
- **Recursos externos:** só o conceito de aviso de falha de save do godot-save-system (MIT), reimplementado. Registrado em `CREDITOS.md`.
- **Código alterado:** `missions.gd` (novo), `missions_screen.gd` (novo), `missions.tscn` (novo), `missions.json` (novo), `game_manager.gd`, `save_manager.gd`, `data.gd`, `main.gd`, `ui_kit.gd`, `more_screens.gd`, `home_screen.gd`, `notify.gd`, testes (`test_runner`, `stress`, `screenshots`).
