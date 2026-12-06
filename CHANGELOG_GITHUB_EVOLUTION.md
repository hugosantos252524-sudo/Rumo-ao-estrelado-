# Changelog: evolução com pesquisa no GitHub

Registro de cada melhoria ligada ao "Prompt Mestre: Evolução Total". Cada entrada informa:

- a origem (interna ou um repositório externo, com a licença);
- os arquivos alterados;
- os testes executados.

## Fases 1 a 3 (06/12/2026): auditoria, pesquisa e plano

- **Backup:** `backup-pre-evolucao-v19.9-20261206-0123.zip` (2.086 arquivos).
- **Documentos novos:**
  - `AUDITORIA_TECNICA.md`
  - `GITHUB_RESEARCH_REPORT.md`
  - este arquivo
- **Código de jogo alterado:** nenhum.
- **Recursos externos incorporados:** nenhum.
- **Próximo passo:** a Fase 4 (partida e goleiros) só começa depois da aprovação do plano.

## Fase 4 (06/12/2026): partida e goleiros (versão 20.0)

- **Goleiro adversário com atributos** (reflexo, posicionamento, mergulho e saída), mostrado pelos olheiros e na narração.
  - Efeito no chute: no máximo ±4 pontos. No pênalti da partida: no máximo ±3.
  - Na média, a dificuldade fica igual.
- **Rebote**: depois de uma defesa, a bola pode sobrar e vira um lance novo logo em seguida (no máximo 1 por partida).
- **Cansaço na reta final** com a curva 0,62 + 0,38 × fôlego.
- **Correção**: uma cena de fim de jogo que ainda está saindo não rouba mais o nome da cena nova.
- **Origem**: conceitos do CFM-1 (crystal-cpp, MIT), reescritos do zero. Nenhuma linha copiada.
- **Arquivos**:
  - novo `scripts/match/keeper.gd`;
  - `scripts/match/match_engine.gd`, `scripts/ui/screens/match_screen.gd`, `scripts/ui/goal_scene.gd`;
  - `data/matches/match_events.json`;
  - testes e documentação.
- **Saves**: sem mudança; nenhum campo novo é gravado.
- **Calibragem** (simulação de estilos de jogo, 1.500 partidas por posição, v19.9 contra v20.0):

  | Posição | Estilo | Vitórias | Gols por jogo | Nota |
  |---|---|---|---|---|
  | Atacante | Esperto | 63% → 66% | 0,79 → 0,84 | 7,31 → 7,39 |
  | Atacante | Seguro | 48% → 48% | igual | igual |
  | Meia | Esperto | 59% → 60% | igual | 8,09 → 8,10 |
  | Zagueiro | Todos | igual (±1%) | igual | igual |

  O ganho pequeno do atacante que joga bem vem da segunda chance no rebote. A dificuldade calibrada foi mantida.
