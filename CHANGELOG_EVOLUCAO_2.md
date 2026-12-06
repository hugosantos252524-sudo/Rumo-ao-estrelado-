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
