# Relatório de repositórios GitHub (2.0)

Data: 06/12/2026.

Método:

- Clone somente leitura, fora do projeto, com `--depth 1`.
- A licença foi lida no arquivo do repositório e a versão do Godot no `project.godot`.
- Nada foi copiado para o jogo.

Os repositórios já avaliados na rodada anterior (CFM-1, PK_Shootout, touchlines, Dialogue Manager, godot-save-system) estão em `GITHUB_RESEARCH_REPORT.md`. Aqui ficam só os novos e a decisão atualizada.

## Resumo

| Repositório | Licença | Godot / tecnologia | Compatível com 4.3? | Decisão |
|---|---|---|---|---|
| CodingQuests/godot-inventory-system | MIT | 4.7, recursos `.tres` | Não garantido | Só conceitos. O nosso `EquipSys` já cobre mais do que ele: durabilidade, reparo, patrocínio e requisitos por posição. |
| peter-kish/gloot | MIT | v3.0 exige 4.4+ (README); v2.4.x é a linha antiga | Não, na v3. A v2.x não foi testada em 4.3 | Não adotar. Seria trocar um sistema que funciona por uma dependência. |
| windeko/godot-quest-system | MIT declarada no README (**sem arquivo LICENSE** no repositório) | 4.6, missões em JSON | Não garantido | Conceitos: missão em JSON, passos, pré-requisito (`requires`), gatilhos, recompensas ramificadas e flags por missão |
| Rubonnek/quest-manager | MIT | **4.2.1+** (compatível com 4.3 segundo o README) | Provável | Conceitos: estados (ativa, aceita, rejeitada, concluída, falhou, cancelada) e condições por Callable. Não adotar como addon: a árvore de missões é montada em código e o nosso padrão é dados em JSON. |
| AKM-8byte/FreeKick | MIT | 4.7, **3D** (RigidBody3D, modelo de voo com efeito na bola) | Não, e é 3D | Só conceitos para o minigame de falta: direção, ponto de contato na bola (efeito), força, barreira de 1 a 5 jogadores, goleiro com três níveis e distância de 17 a 30 m |
| crystal-cpp/CFM-1 | MIT | 4.7 com C++ | Não | Já aproveitado como conceito na v20.0 (goleiro, rebote, cansaço) |
| Jameshskelton/PK_Shootout | **Sem licença** | 4.6 | — | Só a ideia geral de design (v20.1). Nenhum código ou arte. |
| brenosss/touchlines | **AGPL-3.0** | TypeScript | — | Só conceitos (separar decisão de execução) |
| nathanhoad/godot_dialogue_manager | MIT | v4 exige 4.6+; a v3.3.3 serve para 4.3 | v3.3.3 sim | Não adotar como dependência. Ver o motivo abaixo. |
| CodingQuests/godot-save-system | MIT | 4.7 | — | Conceitos (sinal de falha de save e metadados à parte). O nosso já tem escrita atômica, `.bak` e migração. |
| Zylann/zprofiler | MIT (texto no README) | **Módulo C++ do Godot 3.1+**; último commit em 2020 | Não: exige recompilar o motor | Descartado |
| AndreaCatania/godot_tracy | MIT | Módulo C++, exige recompilar o motor; último commit em 2023 | Não: exige recompilar o motor | Descartado |

### Por que não adotar o Dialogue Manager

- Exigiria converter todos os textos atuais, que estão em JSON, para o formato `.dialogue`.
- Acrescentaria um plugin de editor.
- O nosso formato já tem escolhas com consequência.
- Vale aproveitar o conceito de condições e variáveis dentro do nosso JSON.

## O que será aproveitado (como conceito, código escrito do zero)

1. **Missões** (Fase 4 do 2.0), combinando as ideias do windeko e do Rubonnek:
   - definição em JSON com ID permanente;
   - estados `disponivel`, `ativa`, `concluida`, `falhou` e `cancelada`;
   - pré-requisitos, prazo no calendário central e recompensa e consequência declarativas.
   - O progresso vem dos dados que o jogo já registra (estatísticas, relações, títulos), sem contador duplicado.
2. **Falta** (Fase 7 do 2.0), a partir das ideias do FreeKick:
   - escolha de direção, ponto de contato (efeito), força, barreira e goleiro com atributos (`KeeperSys`);
   - versão 2D, no estilo da disputa de pênaltis que já existe.
3. **Diagnóstico de desempenho**: os profilers por módulo C++ foram descartados. O plano é usar o profiler e os monitores nativos do Godot (`Performance.get_monitor`) num painel só de teste.

## Descartado e por quê

- **gloot e o inventory-system como dependência**: o sistema atual é mais completo. Trocar exigiria migrar os saves sem ganho.
- **zprofiler e godot_tracy**: exigem compilar o motor e o export Android a partir do código-fonte. Ambos estão parados há anos.
- **Qualquer código** de PK_Shootout (sem licença) e touchlines (AGPL).

## Créditos

Quando um conceito for usado, a origem entra em `CREDITOS.md` e em `CHANGELOG_EVOLUCAO_2.md`.
