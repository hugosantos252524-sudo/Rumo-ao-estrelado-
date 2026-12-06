# Testes: Evolução 2.0

Só aparece aqui o que foi executado de verdade, com o resultado obtido.

## Ambiente

| Data | Teste | Comando | Resultado |
|---|---|---|---|
| 06/12 | gdtoolkit instalado | `gdlint --version` | 4.5.0 |
| 06/12 | Análise estática | `gdlint scripts` | 1.627 avisos de estilo (1.441 de linha longa), 0 erros de sintaxe |
| 06/12 | Parse | `gdparse scripts/ui/shootout.gd` | OK |
| 06/12 | Servidor MCP de Godot | `npx @coding-solo/godot-mcp` | **Não executado**: bloqueado pela proteção de permissões da sessão |

## Jogo (versão 20.1)

| Teste | Resultado |
|---|---|
| `test_runner` | 483 OK, 0 falhas |
| `nav_audit`, `layout_audit`, `touch_audit` | rc=0, 0 erros de script |
| `monkey` (robô) | rc=0, 0 erros |
| `stress` (temporadas simuladas) | rc=0, 0 erros |
| Capturas de tela | 95 telas geradas, 0 erros |
| Export do APK | assinado e verificado (`apksigner`): versionCode 2010, versão 20.1 |

## Itens obrigatórios do Prompt 2.0 (seção 14) e onde já são cobertos

| Item | Coberto hoje por |
|---|---|
| Criar, carregar, salvar e migrar carreira antiga | `test_runner` (gameplay, saves e migrações das v14, v15.2 e v19.2) |
| Equipar, desequipar, comprar e aplicar bônus | `test_runner` (`_equip_tests`) |
| Concluir e falhar missão | **Ainda não existe.** Entra com a Fase 4. |
| Consequência de diálogo | Parcial: eventos e relações. Completo na Fase 5. |
| Avançar calendário e simular partida | `test_runner`, `stress` e `policy_sim` |
| Executar pênaltis | `test_runner` (disputa inteira jogada por robô e `_v201_tests`) |
| Abrir e fechar telas e voltar ao menu | `nav_audit` e `monkey` |
| **Executar no Android** | **Pendente**: precisa de um aparelho (não há celular conectado ao contêiner) |
