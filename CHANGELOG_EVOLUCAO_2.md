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

## Fase 4 (06/12/2026, versão 20.2): missões e saves

- **Sistema único de missões (`MissionSys`)** com catálogo em JSON: 23 missões em 9 categorias (pessoal, treinador, clube, temporada, patrocinador, relacionamento, treino, partida, especial).
  - Exemplos do pedido que entraram: 10 gols na temporada, 8 assistências, titular em 5 jogos seguidos, melhorar a finalização (atributo principal da posição), ganhar a confiança do técnico, conquistar um título, cumprir uma promessa e conseguir uma transferência.
  - Estados disponível, ativa, concluída, falhou e cancelada. Aceitar, recusar e desistir, cada um com consequência definida nos dados.
  - Progresso lido dos contadores existentes; prazos no calendário central. Nenhum contador nem calendário duplicado.
- **Tela MISSÕES** (MAIS > Missões) com abas Ativas, Ofertas, Rotina e Arquivo. Metas da semana, desafio do treinador, diretoria e objetivos da temporada aparecem juntos, sem mudar o funcionamento.
- **Saves:** versão 2 com migração automática, inventário migrado no mesmo lugar, troca do arquivo conferida, aviso na tela quando o save falha e configurações com escrita atômica.
- **Recursos externos:** só o conceito de aviso de falha de save do godot-save-system (MIT), reimplementado. Registrado em `CREDITOS.md`.
- **Código alterado:** `missions.gd` (novo), `missions_screen.gd` (novo), `missions.tscn` (novo), `missions.json` (novo), `game_manager.gd`, `save_manager.gd`, `data.gd`, `main.gd`, `ui_kit.gd`, `more_screens.gd`, `home_screen.gd`, `notify.gd`, testes (`test_runner`, `stress`, `screenshots`).
