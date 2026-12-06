# Relatório do ecossistema MCP e de ferramentas

Data: 06/12/2026.

Critérios:

- funciona neste ambiente (nuvem, headless, Godot 4.3);
- ganho real para o jogo;
- licença;
- manutenção;
- segurança;
- custo.

## Ranking

| # | Ferramenta | O que faz | Compatível aqui? | Decisão |
|---|---|---|---|---|
| 1 | **Godot 4.3 headless + nossa bateria de testes** (test_runner, nav, layout, touch, monkey, stress, screenshots) | Executa o jogo de verdade, valida telas e toques, simula temporadas e captura imagens | Sim, já em uso | **Manter.** É o que garante que nada quebra. |
| 2 | **GitHub** (git, gh e conector MCP) | Branches, commits, histórico, PRs e issues | Sim | **Manter.** O trabalho fica sempre fora da branch principal. |
| 3 | **gdtoolkit** (gdlint, gdparse), MIT | Análise estática de GDScript | Sim (instalado e testado nesta sessão) | **Adotar** nos arquivos novos. A configuração do projeto ficará em `gdlintrc`, só com as regras úteis. |
| 4 | **Context7** | Documentação atualizada de bibliotecas | Sim | Manter para consultas pontuais |
| 5 | **Coding-Solo/godot-mcp** (npm `@coding-solo/godot-mcp`) | Roda o projeto, captura a saída e os erros e cria cenas via MCP | Talvez: roda headless com `GODOT_PATH`. Algumas funções de cena podem exigir 4.4+ (fonte de terceiros, não confirmada) | **Pendente da sua autorização.** O teste foi bloqueado. Ganho pequeno, porque o Claude já roda o Godot direto pelo terminal. |
| 6 | **godot-dap-mcp-server** (transitionmatrix) | Pontos de parada e passo a passo pelo depurador do Godot | Não: exige o editor aberto. Projeto em desenvolvimento. | Descartado por enquanto |
| 7 | **Godot-MCP com plugin de editor** (yanhuifair e outros) | Ler e editar cenas com o editor aberto | Não: exige o editor gráfico | Descartado aqui. Útil no seu computador, com o editor. |
| 8 | **gdUnit4** | Framework de testes unitários com relatório JUnit | Sim (a v5.x lista suporte a 4.3) | Não agora: duplicaria a bateria atual, com 483 verificações. Reavaliar se a equipe crescer. |
| 9 | **zprofiler e godot_tracy** | Profilers por módulo C++ | Não: exigem recompilar o motor | Descartados |
| 10 | **ElevenLabs** (conector) | Gerar efeitos sonoros e vozes | Sim, mas gasta seus créditos | Só sob pedido seu, para sons específicos |
| 11 | **Figma e Canva** (conectores) | Arte e layout | Sim | Opcional, para artes de divulgação. O jogo usa pixel art própria. |
| 12 | **Linear e Notion** (conectores) | Planejamento de tarefas | Sim | Opcional. Hoje o planejamento fica nos arquivos `.md` do repositório. |

## Por que não instalar "tudo"

- Vários servidores MCP de Godot fazem a mesma coisa. Neste contêiner, o Claude já executa o Godot, lê os erros e roda os testes diretamente.
- Um servidor MCP só para isso acrescentaria uma camada de código de terceiros, que roda via `npx` a cada sessão, sem nova capacidade.

## Fontes consultadas

- https://github.com/Coding-Solo/godot-mcp
- https://github.com/transitionmatrix/godot-dap-mcp-server
- https://github.com/Scony/godot-gdscript-toolkit e https://pypi.org/project/gdtoolkit
- https://github.com/MikeSchulze/gdUnit4
- READMEs e licenças dos repositórios clonados (ver `RELATORIO_REPOSITORIOS_GITHUB_2.md`)
