# Changelog da migração: Godot 4.3 → 4.7.2

Data: 06/12/2026. Branch: `migration/godot-4.7.2`. Versão do jogo: 20.3 → **20.4**.

## Arquivos modificados

| Arquivo | Mudança | Por quê |
|---|---|---|
| `project.godot` | `config/features` "4.3" → "4.7"; versão 20.4 | Marca o projeto como 4.7 |
| `export_presets.cfg` | versão 20.4, código 2040 (o resto das opções do Android não mudou) | Nova versão instala por cima da 20.3 |
| `scripts/ui/ui_kit.gd` | novo `UI.fit_height()`, com referências fracas (`weakref`) | O 4.6+ registra erro quando um lambda adiado captura um nó já liberado |
| `scripts/ui/screens/inventory_screen.gd` | usa `UI.fit_height` no lugar do lambda repetido | Mesmo motivo |
| `scripts/equip/equip_ui.gd` | usa `UI.fit_height` no lugar do lambda repetido | Mesmo motivo |
| `scripts/ui/fx.gd` | `FX.slide_in` guarda o nó com `weakref`; novo `_slide_go()` | Mesmo motivo |
| `scripts/tests/test_runner.gd` | teste de Clubes do Mundo ignora o campo de busca interno do `OptionButton` | O `PopupMenu` do 4.7 tem um campo de busca |
| `scripts/tests/stress.gd` | comparação de save e load com tolerância de 1e-12 nos números | A leitura de JSON do motor erra na última casa (ver `TESTES_POS_MIGRACAO.md`) |
| `tools/preparar_ambiente.sh` | instala o Godot 4.7.2 e as configurações `editor_settings-4.7.tres` | Ambiente novo |
| `.github/workflows/testes.yml` | `GODOT_VERSION` 4.7.2 | CI no motor novo |
| 94 arquivos `*.gd.uid` (novos) | um ID por script, criado pelo 4.7 | Recomendação oficial: versionar junto com o script |
| 796 de 830 arquivos `*.import` | regravados no formato do 4.7, com os mesmos parâmetros e só chaves novas com o valor padrão | Reimport automático |
| `MIGRACAO_GODOT_4_7_2.md`, `COMPATIBILIDADE_GODOT_4_7_2.md`, `TESTES_POS_MIGRACAO.md`, `CHANGELOG_GODOT_4_7_2.md` | novos | Registro da migração |
| `CHANGELOG.md`, `MIGRACAO.md`, `RELATORIO_DE_TESTES.md`, `PENDENCIAS_E_LIMITACOES.md`, `README.md`, `data/studio/news.json` | seção da 20.4 | Registro da versão |

## Arquivos que não mudaram

- Nenhuma cena (`.tscn`) precisou de conversão.
- Nenhum dado de jogo (`data/*.json`), nenhuma arte e nenhum som.
- Nenhum sistema foi removido. O formato do save continua na versão 3.

## Problemas e soluções

| Problema | Causa | Solução |
|---|---|---|
| 397 erros "Lambda capture at index 0 was freed" por bateria | 4.6+: lambda adiado com nó já liberado | `weakref` (mesmo padrão já usado em `UI.when_ready`) |
| Teste "busca e filtro de país" falhava | Campo de busca novo do `PopupMenu` | Teste conta só os campos da tela |
| Stress: "save/load divergente" (8 vezes) | Leitura de JSON do motor imprecisa na 16ª/17ª casa (o 4.3 também tinha, mais vezes) | Tolerância de 1e-12 na comparação; o save continua igual |
| `--editor --quit` saía antes de importar (4.3) | Importação em segundo plano | `--headless --import` no CI (feito na v20.3) |
| Android mínimo subiu para 7.0 | Requisito do Godot 4.7 | Registrado; quem usa Android 5 ou 6 fica na v20.3 |
