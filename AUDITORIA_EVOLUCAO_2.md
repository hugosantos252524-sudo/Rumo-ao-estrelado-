# Auditoria: Evolução 2.0

Data: 06/12/2026. Versão auditada: 20.1 (código 2010), branch `claude/projeto-v19.4`.

Esta auditoria complementa a de 06/12 (`AUDITORIA_TECNICA.md`). Lá estão a estrutura completa, os autoloads e os saves. Aqui o foco é o que o Prompt Mestre 2.0 pede.

Nenhum arquivo de jogo foi alterado para esta auditoria. Os backups ficam fora do projeto, em `/home/user/backups/`.

## 1. Versão e estrutura (conferido)

| Item | Valor |
|---|---|
| Godot | 4.3.stable.official, só GDScript, renderizador de compatibilidade |
| Código | 90 scripts (cerca de 24.600 linhas), 40 cenas |
| Autoloads | Data, Assets, SaveManager, GameManager, AudioManager |
| Dados | JSON em `data/`; banco mundial com 3.476 clubes reais (openfootball, CC0) e IDs permanentes em `id_registry.json` |
| Android | APK assinado, armeabi-v7a e arm64-v8a, cerca de 85 MB |

**Atenção:** a missão de ambiente cita "Godot 4.4 ou superior". O projeto está em 4.3. Atualizar o motor exige uma decisão sua, porque mexe em shaders, telas e no export Android e precisa revalidar tudo. Nesta auditoria nada foi atualizado.

## 2. O que o 2.0 pede e o que já existe

| Pedido do 2.0 | Situação real no jogo | Lacuna |
|---|---|---|
| **3. Equipamentos** | Já existe desde a v19.2 (`EquipSys`). | Pequena: mais itens no catálogo e a categoria "acessórios de treino" com mais variedade. Ver detalhes abaixo. |
| **4. Missões e objetivos** | Há quatro sistemas separados e simples, ver detalhes abaixo. | **Grande.** Não existe um sistema único de missões com ID permanente, pré-requisitos, prazos, estados e consequências. |
| **5. Diálogos com consequência** | Há quatro fontes, ver detalhes abaixo. | Média: conversas do treinador, do empresário e da imprensa com memória das escolhas anteriores (promessas cumpridas ou quebradas) e condições declarativas. |
| **6. Motor de partidas** | Narrativo, com escolhas. A v20.0 trouxe goleiro com atributos, rebote e cansaço. Já há clima, papel tático, ponto fraco do rival, ritmo, cartões e substituição por cansaço. | Escanteio e falta como lances próprios, impedimento como narração, acréscimos e prorrogação com cena. |
| **7. Pênaltis e faltas** | A disputa de pênaltis é interativa (v16.5) e, na v20.1, o goleiro lê a cobrança, tem tempo de reação e a força pode desviar a mira. | **Faltas: não existe minigame de cobrança de falta.** |
| **8. Vida pessoal** | Namoro (12 personagens), família, filhos, imóveis, garagem, investimentos, finanças e eventos. Tudo ligado ao calendário. | Viagens e compromissos que disputam o dia com o treino (já há base no calendário). |
| **9. Calendário central** | `CalendarSys` (`s.cal`) é a fonte única. `validate()` existe e os testes conferem datas e eventos. | Nenhuma duplicação encontrada. Prazos de missões devem usar o mesmo calendário. |
| **10. Banco de dados** | 3.476 clubes reais (openfootball, CC0), com IDs permanentes e validação. **Não há jogadores reais**: o elenco é gerado, como jogo de carreira fictício. | Jogadores reais exigiriam uma fonte com licença compatível. Não vamos inventar ninguém. |
| **11. Interface** | Auditorias automáticas de navegação, layout e toque passam (alvos de toque, cortes, sobreposição). | Telas novas (missões, diálogos) devem seguir `UI` e `ui_kit`. |
| **12. Desempenho** | `low_processor_mode` ativo e 60 fps de teto. Robô e simulação longa sem erro. | Ainda não foi medido num celular real. |
| **13. Saves** | Escrita atômica, `.bak`, migração idempotente e testes com saves antigos. | Missões novas exigem campo novo no save, com migração. |

### 3. Equipamentos: o que já existe

- 63 itens em `data/items/equipment.json`, com categorias chuteiras, caneleiras, meias, luvas, acessórios, treino e visual.
- 5 raridades: Comum, Incomum, Raro, Épico, Lendário.
- Cada item tem nome, imagem, descrição, fabricante (`brand`), preço, durabilidade, requisitos de nível, reputação e posição, slots e loja com reposição.
- Equipar e desequipar, comparação (`preview`), compra, venda (45%), reparo, desgaste por partida e por treino.
- Bloqueio por requisito e por contrato de patrocínio.
- O bônus é aplicado sobre o atributo efetivo, com teto de +6, **sem tocar no atributo-base**. Um teste confere isso.
- Persistência no save, com migração (`EquipSys.ensure`).

### 4. Missões e objetivos: o que já existe

- Metas da semana (`weekly_goals.gd`).
- Desafio do treinador (`coach_challenge.gd`).
- Expectativa da diretoria (`board.gd`).
- Conquistas (`achievements.gd`).

### 5. Diálogos: o que já existe

- Eventos narrativos com condição, escolhas e consequência (`events.gd` com `events.json`).
- Relacionamentos com motivo registrado (`relationships.gd`).
- Conversas de namoro (`love.gd` com `talks.json`).
- Falas do treinador (`dialogues/coach.json`).

## 6. Como os sistemas conversam

- O ponto central é `GameManager.s`, um dicionário único da carreira salvo pelo `SaveManager`.
- O dia avança em `GameManager.end_day()` e `_weekly()`. As partidas terminam em `finish_match()`.
- **Pontos de evento já existentes**, que as missões devem escutar em vez de criar contadores novos:
  - estatísticas da temporada em `s.stats` (gols, assistências, jogos);
  - `PlayerLogic.ch()`, que muda atributos e relações com motivo;
  - resultado da partida;
  - títulos;
  - transferências (`TransferSys`);
  - relações (`RelationshipSys`);
  - calendário.

## 7. Bugs e riscos encontrados nesta rodada

- **Corrigido na v20.0:** uma cena de fim de jogo que ainda estava saindo "roubava" o nome da cena nova.
- **Corrigido na v19.9:** o roteiro de captura mostrava o placar 3 x 1 na cena de empate (erro só do roteiro).
- **Estilo** (gdlint, agora instalado): 1.627 avisos, dos quais 1.441 são linhas longas (mais de 100 caracteres) e 119 de ordem de declarações. Só 5 avisos de argumento não usado. Nenhum erro de sintaxe. Não recomendo reformatar o projeto inteiro (risco sem ganho). Os arquivos novos seguirão o padrão.
- **Pendências da auditoria anterior:** os itens de save S1 a S6 (por exemplo, configurações sem escrita atômica e aviso de falha de save) continuam pendentes.

## 8. Testes existentes (resultado real)

- `test_runner`: 483 OK, 0 falhas (v20.1).
- Navegação, layout, toque e robô: rc=0, 0 erros.
- Stress (temporadas longas) e capturas de tela: em execução nesta rodada (v20.1).
- Não testado: aparelho Android real.
