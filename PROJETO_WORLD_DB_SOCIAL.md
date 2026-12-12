# World Football Database + Football Social: auditoria e plano (Fase 1)

Especificação: "PROJETO WORLD FOOTBALL DATABASE + FOOTBALL SOCIAL" (HUGO GAME STUDIO). Este documento é a **Fase 1** dela: auditoria e planejamento. **Nenhum código foi escrito para este projeto.**

## 1. Auditoria do que já existe

| Item | Situação atual | Arquivos |
|---|---|---|
| Motor | Godot 4.7.2 estável, renderizador de compatibilidade, Android | `project.godot`, `export_presets.cfg` |
| Banco mundial de clubes (v19.1) | 3.268 clubes reais ativos em 101 países, 34 competições, 21 temporadas, 506 estádios, 4.623 associações clube × competição × temporada. Fonte OpenFootball (CC0). IDs permanentes (`BR-000001`). Atributos de jogo simulados e separados dos dados reais. Escudos e uniformes genéricos. | `data/world/*`, `scripts/world/world_db.gd`, `tools/clubdb/*` |
| Consulta | `WorldDB`: índice leve, um arquivo por país com cache dos últimos 6, busca, filtros, páginas de 20. Tela Mais > Clubes do Mundo. | `world_db.gd`, `more_screens.gd` |
| Carreira | Começa sempre no Lobos FC (universo fictício), na Sub-17. Etapas Sub-17, Sub-20 e Profissional. Propostas de clubes reais desde a v19.1: ao assinar, a liga vira a competição real do clube (`LeagueSys.make_world`). | `game_manager.gd`, `season.gd`, `league.gd`, `transfers.gd` |
| Liga | **8 clubes, 14 rodadas** (turno e returno). Tabela, rodada simulada pelo modelo de Poisson. | `scripts/club/league.gd` |
| Calendário | Calendário único (`CalendarSys`) com liga, copas, treino, vida pessoal | `scripts/calendar/calendar.gd` |
| Elencos | Seu time vem de `LeagueSys.make_squad`, com nomes fictícios. Os adversários têm um elenco fictício fixo por clube (`Lineups`). Nenhum jogador real. | `league.gd`, `lineups.gd` |
| Mercado | Propostas, negociação, contraproposta, renovação, empresário, transferência nacional e internacional | `transfers.gd` |
| Rede social | `SocialSys`, mínimo: seguidores (`s.soc.fol`), 1 post por dia, reação às atuações | `scripts/career/social.gd` (73 linhas) |
| Popularidade | `s.pop` (separada do OVR), `s.rep` | `game_manager.gd` |
| Notícias | `NewsSys`: notícias datadas com categoria e manchete | `scripts/career/news.gd` |
| Notificações | `NotifySys` e `NotifCenter` (categorias, lidas), notificações nativas | `notify.gd`, `scripts/notify/*` |
| Conversas com memória | Técnico, rival, diretor, torcida, patrocinador, com consequências por regra | `dialogue.gd`, `data/dialogues/*` |
| Patrocínios | Contratos pelo `FinanceSys` e pelo inventário (`EquipSys`) | `finance.gd`, `equip_sys.gd` |
| Save | JSON por espaço (3 espaços), escrita atômica, `.bak`, migração por versão. `SAVE_VERSION = 3`, com regras por presença de campo. | `scripts/save/save_manager.gd` |
| Partida | MatchEngine narrativo e cenas 3D. A gameplay ao vivo está na Fase 1 de 7 (`GAMEPLAY_AO_VIVO.md`). | `match_engine.gd`, `scripts/live/*` |

### Cobertura das 10 ligas pedidas (fonte CC0 já usada)

Verifiquei no OpenFootball (CC0), no GitHub, o que existe para a temporada atual:

| País | 1ª divisão | 2ª divisão | 3ª divisão |
|---|---|---|---|
| Inglaterra | Premier League ✔ | Championship ✔ | League One ✔ |
| Alemanha | Bundesliga ✔ | 2. Bundesliga ✔ | 3. Liga ✔ (2025/26, ainda não importada) |
| Itália | Serie A ✔ | Serie B ✔ | Serie C só de 2024/25 (3 grupos) |
| Espanha | La Liga ✔ | Segunda ✔ | ✘ |
| França | Ligue 1 ✔ | Ligue 2 ✔ | ✘ |
| Brasil | Série A ✔ | Série B (2025) ✔ | ✘ |
| Portugal | Primeira Liga ✔ | ✘ | ✘ |
| Holanda | Eredivisie ✔ | ✘ | ✘ |
| Argentina | Liga Profesional ✔ | ✘ | ✘ |
| Bélgica | Pro League ✔ | ✘ | ✘ |

Resumo: das **30 divisões**, cerca de **15 têm fonte livre e verificável** para a temporada atual. As outras 15 **não podem ser preenchidas sem outra fonte**: a regra é não inventar clube real.

Além disso, algumas listas da base atual estão incompletas e precisam ser reimportadas e conferidas:
- Série B com 14 clubes;
- Pro League com 15;
- Eredivisie com 17;
- Serie B com 19;
- Segunda com 21.

### Conflitos de arquitetura

1. **Tamanho das ligas.** O jogo usa ligas de 8 clubes e 14 rodadas. As ligas reais têm de 16 a 24 clubes, de 30 a 46 rodadas, playoffs e grupos (Serie C, por exemplo). É preciso um motor de competição com regras por liga. A liga de 8 fica para o universo fictício e para as carreiras antigas.
2. **Início da carreira.** Hoje é fixo (Lobos FC, Sub-17). A escolha livre entra como um caminho novo; o começo atual continua disponível.
3. **Elencos para milhares de clubes.** Gravar cerca de 15 mil jogadores no save deixaria o save pesado. A saída é gerar cada elenco de forma determinística (ID do clube + temporada) e gravar só o que muda: transferências, estatísticas e lesões.
4. **Rede social no save.** Posts, comentários e curtidas crescem sem limite. A saída:
   - guardar só o que é do usuário (posts, comentários e curtidas dele);
   - gerar o resto (comentários e curtidas da torcida) a partir de uma semente de cada post, na hora de mostrar;
   - manter um teto com paginação.
5. **Eventos duplicados.** Hoje cada sistema reage do seu jeito. Uma central de eventos com ID único (gol, transferência, título, estreia) evita post e notícia em dobro. Ela usa os eventos que já existem e não cria contador paralelo.
6. **Emojis.** A especificação traz exemplos com emoji ("QUE GOLAÇO! 🔥"). A regra do projeto é não usar emoji nos textos do jogo, porque a fonte do Android não garante o desenho. A rede social vai usar ícones próprios desenhados pelo jogo.
7. **Cores reais dos clubes.** A base guarda `official_colors: false` por decisão anterior (uniformes protegidos). Dá para registrar as cores principais como dado textual, mas os uniformes mostrados continuam genéricos.
8. **Nomes reais e uso comercial.** O alerta jurídico já registrado em `BANCO_DE_CLUBES.md` continua valendo: consultar orientação jurídica antes de publicar na loja.

## 2. Plano de integração

### Dados (`data/world/`, gerados pelas ferramentas `tools/clubdb/`)

- `competitions.json`: ganha as **regras por competição**:
  - formato (pontos corridos, grupos, playoff);
  - rodadas;
  - pontos por vitória;
  - critérios de desempate;
  - vagas de acesso, rebaixamento e playoff;
  - vagas continentais.

  Cada liga tem as suas regras, sem uma regra igual para todas.
- `seasons/<temporada>/<competição>.json`: participantes oficiais da temporada, com fonte e data da consulta.
- Fonte e data de consulta em todo registro. Lista incompleta fica marcada como **incompleta**, nunca como concluída.

### Carreira

- **Mundo real** (novo): ao criar a carreira, a tela **ESCOLHA SEU DESTINO** oferece:
  - busca e filtros por país, liga, divisão, reputação, nível e cidade;
  - favoritos;
  - ficha do clube;
  - quatro trajetórias: Direta, Base, Livre e Personalizada.

  A dificuldade se adapta ao clube escolhido: concorrência por posição, expectativa, confiança inicial do técnico.
- **Universo fictício** (atual): continua igual. As carreiras salvas continuam no universo delas.
- Motor de competição: a liga do jogador usa os participantes reais e as rodadas completas. As outras ligas do mundo são simuladas por rodada, de forma leve, guardando só as tabelas.
- Fim de temporada: acesso e rebaixamento por regulamento, nova temporada criada e histórico preservado. Um clube não pode estar em duas divisões ao mesmo tempo.

### Jogadores fictícios

`PlayerGen` gera os elencos:
- nomes originais por nacionalidade, com listas próprias;
- posições, idade, altura, peso, pé, OVR e potencial pelo nível do clube;
- contrato, valor e salário.

Os elencos são determinísticos (ID do clube + temporada). O save guarda só as diferenças.

### Football Social (app dentro do jogo)

- Telas próprias em `scenes/social/`: INÍCIO, BUSCAR, PUBLICAR, NOTIFICAÇÕES e PERFIL, mais mensagens.
- O feed é paginado. Os posts nascem dos eventos da carreira, publicados por você, companheiros, adversários, clubes, jornalistas e torcedores.
- Curtidas, comentários e seguidores com regra: o crescimento depende da popularidade, do clube, do desempenho, dos títulos, das transferências e da mídia.
- O editor de publicação usa imagens geradas pelo jogo.
- As mensagens privadas reaproveitam as conversas com memória que já existem (empresário, técnico, jornalista, patrocinador, companheiros). Nenhuma mensagem muda atributo ou contrato sem regra.
- As notificações reaproveitam a central atual.

### Popularidade, torcida, imprensa e patrocínios

- **Popularidade:** usa o `s.pop` que já existe. Os níveis (Desconhecido, Promessa, Revelação, Conhecido, Estrela, Ídolo, Superestrela) são calculados a partir dele, sem campo novo.
- **Torcida:** o perfil da torcida de cada clube sai do atributo simulado `torcida` e não vai para o save.
- **Notícias:** o `NewsSys` ganha categorias e modelos de texto com dados reais da simulação.
- **Patrocínios:** ampliam o sistema atual com metas e histórico.

### Central de eventos (`CareerEvents`)

- Cada evento tem um ID único e é registrado uma vez.
- Quem reage ao evento: notícias, rede social, popularidade, patrocínios e missões.
- Os eventos são ligados nos pontos que já existem: fim da partida, transferência aceita, título e estreia.

### Save

- Campos novos só nas carreiras do Mundo real (regra por presença de campo).
- Orçamento de tamanho do save com teto e paginação. O tamanho vai ser medido em cada fase.
- Salvamento automático, `.bak` e verificação de integridade, que já existem.
- Teste de migração com saves antigos em todas as fases.
- `SAVE_VERSION` só sobe se uma migração for realmente necessária, e com teste.

### Offline

Tudo local. Nenhuma chamada de rede no jogo.

## 3. Fases (da especificação) e estado

| Fase | Conteúdo | Estado |
|---|---|---|
| 1 | Auditoria e plano | **Feita (este documento)** |
| 2 | Estrutura do World Football Database (regras por competição, temporadas, motor de competição, acesso e rebaixamento) | **Motor feito e testado (v23.1, seção 5); ainda fora da carreira** |
| 3 | 10 países × 3 divisões | Depende da decisão sobre fontes (seção 4) |
| 4 | Escolha livre do clube e trajetórias | — |
| 5 | Jogadores fictícios e elencos | — |
| 6 | Interface do Football Social | — |
| 7 | Perfis, posts, curtidas, comentários e seguidores | — |
| 8 | Torcida, jornalistas, notícias e notificações | — |
| 9 | Popularidade, transferências e patrocínios integrados | — |
| 10 | Salvamento, otimização, testes e bugs | — |

## 4. Decisões que dependem do dono

1. **Fonte das cerca de 15 divisões sem dado livre.** As três opções:
   - liberar o acesso do ambiente ao Wikidata (`www.wikidata.org` e `query.wikidata.org`, licença CC0) para importar com fonte registrada;
   - o dono enviar as listas oficiais;
   - deixar essas divisões marcadas como "a cadastrar".

   Clube real não é inventado em nenhum caso.
2. **Ordem dos trabalhos.** Há dois programas em andamento: a gameplay ao vivo (Fases 2 a 7) e este (Fases 2 a 10). Recomendação: alternar uma fase de cada, começando pela Fase 2 deste projeto, que não depende de fonte externa.
3. **Duração da temporada no Mundo real.** Recomendação: a liga completa (por exemplo, 38 rodadas na Premier League), com os jogos dos outros clubes simulados. A temporada fica mais longa que a atual, de 14 rodadas.
4. **Nome do app:** "The Football Life: Rumo ao Estrelato"? Continua pendente.

## 5. Fase 2 (v23.1): motor de competições

Feito sem tocar na carreira nem no save. A liga atual (`LeagueSys`, 8 clubes, 14 rodadas) continua igual. O motor novo só passa a valer quando a Fase 4 ligar a carreira a ele.

- **`data/world/rules.json`**: regras de 16 competições de 8 países. Cada uma tem:
  - número de clubes, turno e returno, pontos por vitória e empate;
  - critérios de desempate na ordem da liga. Na Espanha e na Itália o confronto direto vem antes do saldo; na Inglaterra, depois.
  - acesso e rebaixamento diretos, playoff de acesso, e playoff entre divisões (16º x 3º na Alemanha, França e Portugal).

  Todas estão marcadas `verified: false`: o resumo foi feito de conhecimento geral e ainda não foi conferido com o regulamento oficial da temporada. Argentina e Bélgica, que têm zonas e playoffs por grupo, ficam sem regra. O motor recusa competição sem regra em vez de inventar uma. A lista `pending` guarda as divisões que faltam.
- **`scripts/world/competition_sys.gd`** (`CompetitionSys`):
  - tabela de jogos pelo método do círculo, com folga quando o número de clubes é ímpar;
  - rodadas simuladas com sorteio próprio por semente: a mesma semente dá o mesmo resultado, e o sorteio da carreira não é afetado;
  - aceita placares decididos fora, como o jogo do clube do jogador, que nunca é simulado por cima;
  - classificação com minitabela de confronto direto entre os empatados;
  - fim de temporada (campeão, acesso, rebaixamento, playoffs);
  - avanço da pirâmide de um país, conferindo que nenhum clube fica em duas divisões, nenhum some e nenhum é inventado, além do histórico das temporadas.
- **Teste `competition_test`**: 841 verificações, 0 falhas. Cobre:
  - a tabela de jogos para 5, 18, 20 e 24 clubes;
  - as recusas (quantidade errada, clube repetido, competição sem regra);
  - o determinismo e o peso da força;
  - o desempate da Espanha contra o da Inglaterra;
  - 5 temporadas seguidas da pirâmide inglesa real (92 clubes, 20 trocas por ano);
  - o playoff alemão;
  - a cobertura dos dados e que nada é gravado em `user://`.

  Uma temporada de 38 rodadas leva cerca de 4 ms. Cinco temporadas das 4 divisões inglesas levam cerca de 100 ms.

Cobertura de 2025/26 conferida pelo motor:

| Divisão | Clubes no banco | Situação |
|---|---|---|
| Inglaterra 1 a 4 | 20, 24, 24, 24 | completas |
| Alemanha 1 e 2 | 18, 18 | completas |
| Espanha 1 e 2 | 20, 21 de 22 | 2ª incompleta |
| Itália 1 e 2 | 20, 19 de 20 | 2ª incompleta |
| França 1 e 2 | 18, 18 | completas |
| Brasil 1 e 2 (2025) | 20, 14 de 20 | 2ª incompleta |
| Portugal 1 | 18 | completa |
| Holanda 1 | 17 de 18 | incompleta |

Uma liga incompleta não é completada com clube inventado. Ela só entra na carreira quando a lista for fechada por fonte registrada (decisão 1 da seção 4).
