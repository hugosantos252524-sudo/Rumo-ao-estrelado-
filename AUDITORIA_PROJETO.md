# Auditoria do projeto: RUMO AO ESTRELATO MOBILE

Data: 06/12/2026. Versão auditada: **20.3** (código 2030), branch `claude/projeto-v19.4`.

Este é o documento de entrada da auditoria. Os detalhes históricos continuam em:

- `AUDITORIA_TECNICA.md`: estrutura completa, autoloads e saves;
- `AUDITORIA_EVOLUCAO_2.md`: o que o Prompt Mestre 2.0 pediu e o que já existia;
- `RELATORIO_AUDITORIA_JOGO.md`: auditoria anterior.

Tudo abaixo foi conferido com comandos nesta sessão.

## 1. Números do projeto

| Item | Valor |
|---|---|
| Motor | Godot 4.3.stable, só GDScript, renderizador de compatibilidade (mobile) |
| Código | 93 scripts (cerca de 25.900 linhas), 41 cenas |
| Dados | 130 arquivos JSON em `data/` (5,2 MB); banco mundial com 3.476 clubes reais (openfootball, CC0) |
| Arte e áudio | `assets/` com 41 MB (áudio 8,5 MB, jogadores 3 MB, arte 3 MB, namoradas 2,9 MB, escudos 2,6 MB, fundos 2,4 MB) |
| Autoloads | Data, Assets, SaveManager, GameManager, AudioManager |
| Android | APK assinado, armeabi-v7a e arm64-v8a, cerca de 85 MB |
| Repositório | GitHub, **público**, branch de trabalho `claude/projeto-v19.4` |

## 2. Sistemas existentes (todos funcionando e cobertos por testes)

| Área | Sistemas |
|---|---|
| Carreira | Calendário único (`CalendarSys`), temporada, liga, copa, continental, regional, diretoria, desafio do treinador, metas da semana, conquistas, legado, aposentadoria e despedida, dificuldade (4 níveis), notícias, social |
| Partida | Motor narrativo com escolhas (`MatchEngine`), goleiro com atributos (`KeeperSys`), rebote, cansaço, clima, papel tático, cartões, substituição, pênaltis interativos, cena de gol, partida de TV |
| Jogador | Atributos, OVR, evolução, treino interativo (minigames), lesões e departamento médico, transferências e contratos |
| Missões (v20.2) | `MissionSys`: 23 missões, 9 categorias, estados, prazos no calendário único, recompensas e consequências |
| Conversas (v20.3) | `DialogueSys`: 16 conversas com 4 respostas, promessas ligadas às missões, memória de promessas cumpridas e quebradas, humor e confiança |
| Vida pessoal | Namoro (12 personagens), casamento, filhos, pais, família, imóveis, garagem, investimentos, finanças e patrimônio |
| Equipamentos | `EquipSys`: 63 itens, 5 raridades, loja, desgaste, reparo, patrocínio |
| Avisos | Central de avisos no jogo; notificação nativa do Android com código pronto, mas não injetada no APK (ver pendências) |
| Comunidade | Central Oficial HUGO GAME STUDIO, notícias do estúdio |

## 3. Sistemas duplicados

Nenhum encontrado. As missões leem os contadores que já existiam; as conversas usam o mesmo fluxo de eventos; há um só calendário. Isso é conferido por testes (`_v202_tests` e `_v203_tests`).

## 4. Bugs encontrados nesta rodada

Todos foram corrigidos antes da entrega da v20.3.

| Onde | Problema | Como foi achado |
|---|---|---|
| `events.gd` | As conversas quase nunca apareciam (1 em 50 eventos), porque disputavam o sorteio com mais de 60 eventos comuns | Diagnóstico com carreiras simuladas (o `stress` mostrou 0 a 2 promessas por carreira) |
| `dialogue.gd` | Promessa feita ao técnico sobrevivia à transferência, e o técnico novo punia ou premiava | Revisão de código com agentes (`code-review`) |
| `dialogue.gd`, `missions_screen.gd` | "ao imprensa" e "ao família" em vez de "à imprensa" e "à família" | Revisão de código |
| `events.json` (coletivas) | Resposta de promessa sem missão possível não avisava o jogador | Revisão de código |
| `dialogue.gd` | A desconfiança não reduzia ganhos de +1 (`roundf(0,5) = 1`) | Revisão de código |
| `dialogue.gd` | Duas promessas encerradas no mesmo dia se sobrescreviam na memória | Revisão de código |
| `test_runner.gd` | Teste com versão de save fixa | Revisão de código |

Observação: rodar dois testes do Godot ao mesmo tempo causa erros de leitura de JSON, porque os dois usam a mesma pasta `user://`. Não é bug do jogo, mas os testes devem rodar um de cada vez. Isso foi registrado no `RELATORIO_DE_TESTES.md`.

## 5. Qualidade do código (análise estática)

`gdlint` (gdtoolkit 4.5, MIT), com a configuração do projeto (`gdlintrc`):

| Medida | Antes | Agora |
|---|---|---|
| Avisos com a configuração padrão | 1.770 (1.577 de linha longa) | — |
| Avisos com a configuração do projeto | — | 93 (37 linhas muito longas, 40 nomes fora do padrão, 6 argumentos sem uso) |
| Módulos novos (missões, conversas, tela de missões) | — | **0 avisos**; verificado também no CI |

Não recomendo reformatar o projeto inteiro: seria um risco sem ganho para o jogador.

## 6. Riscos de infraestrutura (os mais importantes)

1. **O ambiente de desenvolvimento é temporário.**
   - O Godot está na pasta temporária da sessão.
   - Os modelos de export e as configurações do editor foram instalados à mão.
   - O ambiente na nuvem **não tem script de preparação**.
   - Uma sessão nova começa sem Godot. Proposta: script de preparação (ver `PLANO_DE_DESENVOLVIMENTO.md`).
2. **A chave de assinatura do APK só existe neste contêiner.**
   - Se for perdida, as próximas versões não instalam por cima, e desinstalar apaga os saves do aparelho.
   - É a decisão mais urgente que depende de você.
3. **Sem aparelho Android conectado.** Desempenho, toque físico, bateria e notificações nativas não foram medidos num celular real.
4. **Sem testes automáticos fora do contêiner.**
   - Antes desta rodada, os testes só rodavam aqui.
   - Agora há CI no GitHub (`.github/workflows/testes.yml`). A primeira execução depende de o push com o arquivo de workflow ser aceito.

## 7. Oportunidades de evolução (em ordem de valor)

1. Partidas: escanteio e falta como lances próprios, impedimento, acréscimos e prorrogação com cena (Fase 6 do plano).
2. Minigame de cobrança de falta (Fase 7).
3. Vida pessoal disputando o dia com o treino: viagens e compromissos (Fase 8).
4. Mais conversas e mais pessoas com memória: rival, diretor, torcida e patrocinador. Hoje são 16 conversas.
5. Medição de desempenho num celular real (Fase 10).
6. APK menor: hoje o APK leva as duas arquiteturas (cerca de 85 MB); um AAB para a Play Store separaria por aparelho.
