# Changelog: RUMO AO ESTRELATO MOBILE

Resumo por versão. O detalhe técnico de cada versão está em `MIGRACAO.md` (uma seção numerada por versão). O registro por fase dos planos de evolução está em `CHANGELOG_EVOLUCAO_2.md` e `CHANGELOG_GITHUB_EVOLUTION.md`.

## 20.4 (06/12/2026): Godot 4.7.2

Branch `migration/godot-4.7.2`. A branch principal continua na 20.3 com o Godot 4.3.

- Motor: Godot 4.3 → **4.7.2 stable**. Nenhum sistema removido; o formato do save não muda (versão 3).
- Android: mínimo 7.0 (era 5.0), alvo API 36 (era 34), bibliotecas com páginas de 16 KB. Mesma chave de assinatura: instala por cima, sem perder o save.
- Correções para o motor novo: lambdas adiados com nó liberado (`UI.fit_height`, `FX.slide_in`) e dois testes ajustados.
- Saves dos formatos 1, 2 e 3 carregados nos dois motores e comparados campo a campo: iguais.
- Detalhes: `MIGRACAO_GODOT_4_7_2.md`, `COMPATIBILIDADE_GODOT_4_7_2.md`, `TESTES_POS_MIGRACAO.md`, `CHANGELOG_GODOT_4_7_2.md`.

## 20.3 (06/12/2026): conversas com memória

**Jogo**

- 16 conversas com 4 respostas: técnico, empresário, imprensa, família e elenco. Mais 2 coletivas com promessa.
- Promessas abrem missões. Cumprir melhora a relação; quebrar piora, e a pessoa volta a cobrar.
- Desconfiança: promessas novas rendem metade do ganho. O humor muda o rosto do técnico.
- Promessas ao técnico e ao elenco valem só no clube em que foram feitas.
- Com o limite de missões ativas cheio, a resposta não promete e o painel explica por quê.
- Dica em cada resposta e seção de promessas na aba Rotina da tela de missões.
- Save versão 3, com migração automática.

**Infraestrutura (Prompt Mestre "Autonomia Total")**

- CI no GitHub (`.github/workflows/testes.yml`): bateria headless a cada push e simulação longa semanal.
- `gdlintrc` ajustado ao projeto. Os módulos novos têm 0 avisos.
- Revisão de código com agentes antes da entrega: 6 achados, todos corrigidos.
- Script de preparação do ambiente gravado no ambiente da nuvem (com a sua aprovação).
- Pipeline 3D → pixel art (`tools/pixel_pipeline/`) e cache de recursos 3D (`assets_src/3d/`). Testado sem custo. Nada muda no jogo.
- `tripo-cli` 0.11.5 instalado, região `ov`. O login está pendente.
- Documentos novos:
  - `AUDITORIA_PROJETO.md`
  - `FERRAMENTAS_E_INTEGRACOES.md`
  - `ARQUITETURA_TECNICA.md`
  - `PLANO_DE_DESENVOLVIMENTO.md`
  - `CHANGELOG.md`
  - `RELATORIO_DE_TESTES.md`
  - `PENDENCIAS_E_LIMITACOES.md`

## 20.2: missões e saves mais seguros

- `MissionSys`: 23 missões em 9 categorias, aceitar, recusar e desistir, prazos no calendário único.
- Tela MISSÕES com as abas Ativas, Ofertas, Rotina e Arquivo.
- Save versão 2. Escrita conferida, aviso de falha de save, configurações com escrita atômica.

## 20.1: pênaltis com goleiro

O goleiro lê a cobrança e tem tempo de reação; a força pode desviar a mira.

## 20.0: goleiros, rebote e cansaço

- Goleiro com atributos (`KeeperSys`).
- Rebote como lance próprio.
- Cansaço que pesa nas decisões.

## 19.x

- Notificações no jogo (19.0).
- Banco mundial de 3.476 clubes reais, CC0 (19.1).
- Inventário e equipamentos (19.2).
- Gráficos e cenas (19.3).
- Pênaltis e cartão (19.4).
- Herói animado e entrada em campo (19.5).
- Sprites corrigidos (19.6).
- Partida mais fluida (19.7).
- Pixel art de pênaltis, treino e médico (19.8).
- Cenas de empate e apresentação no clube (19.9).

Versões anteriores: `MIGRACAO.md`, seções 1 a 51.
