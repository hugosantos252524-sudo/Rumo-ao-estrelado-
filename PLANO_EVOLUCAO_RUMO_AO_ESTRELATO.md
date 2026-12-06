# Plano de evolução: RUMO AO ESTRELATO MOBILE (2.0)

Base: `AUDITORIA_EVOLUCAO_2.md`, `RELATORIO_REPOSITORIOS_GITHUB_2.md` e `RELATORIO_AMBIENTE_DESENVOLVIMENTO.md`.

Regras de execução:

- cada fase vira uma versão pequena, testada e entregue;
- saves antigos sempre carregam;
- os IDs nunca mudam;
- o calendário continua único;
- o jogo continua narrativo, sem joystick.

## Decisões que dependem de você (antes de tudo)

| # | Decisão | Opções | Recomendação |
|---|---|---|---|
| D1 | **Guardar a chave de assinatura do APK** (hoje existe só no contêiner temporário) | a) eu envio o arquivo para você guardar; b) você guarda no seu computador e nos manda de volta numa sessão futura; c) gerar chave nova (os jogadores teriam de desinstalar o jogo, perdendo saves) | **a**: envio o arquivo `release.keystore` para você, só com sua autorização. A senha fica com você e nunca vai para o GitHub. |
| D2 | Script de preparação do ambiente (Godot 4.3, modelos de export e SDK Android em cada sessão nova) | criar ou não | Criar. Só depois de testar cada comando nesta sessão. Os downloads saem do GitHub do Godot e dos repositórios de pacotes. |
| D3 | Atualizar o Godot de 4.3 para 4.4+ | sim ou não | **Não agora.** O jogo funciona em 4.3, e a atualização exige revalidar shaders, telas e o export. Fica para uma fase própria, se você quiser. |
| D4 | Servidor MCP de Godot (`npx @coding-solo/godot-mcp`) | liberar ou não | Opcional: ganho pequeno, porque o Claude já roda o Godot direto |

## Fases (numeração do Prompt Mestre 2.0)

| Fase | Entrega | Situação |
|---|---|---|
| 1 e 2 | Auditoria, backup e pesquisa | **Concluídas** (este conjunto de documentos) |
| 3 Equipamentos | O sistema já existe completo. Proposta: mais itens no catálogo (com arte própria em pixel art, sem marcas reais), troca rápida de item na tela de partida e filtro "melhor para a minha posição" na loja. | Pequena |
| 4 Missões | **Sistema novo `MissionSys`.** Em JSON: ID permanente, categoria (pessoal, treinador, clube, temporada, patrocinador, relacionamento, treino, partida, especial), pré-requisitos, objetivos, prazo no calendário central, recompensas, consequências e estados (disponível, ativa, concluída, falhou, cancelada). Lê o progresso dos dados existentes (`s.stats`, relações, títulos, transferências). As metas da semana, o desafio do treinador e a diretoria passam a aparecer na mesma tela, sem perder o comportamento atual. Migração: campo novo `s.missions` com valor padrão. | **Prioridade 1** |
| 5 Diálogos | Conversas com memória: promessas cumpridas ou quebradas, humor e confiança. Treinador, empresário, imprensa e família, com 4 respostas e consequência real (relação, confiança e missões abertas ou fechadas). Integra-se às missões, por exemplo "prometer melhorar" abre a missão de treino. | Prioridade 2 |
| 6 Partidas | Escanteio e falta como lances próprios, impedimento narrado, acréscimos e prorrogação com cena, cartões ligados ao temperamento. Sempre com calibragem comparada à versão anterior. | Prioridade 3 |
| 7 Faltas | **Minigame de cobrança de falta** em 2D, no estilo dos pênaltis: preparação, direção, efeito (ponto de contato), força, barreira e goleiro com atributos (`KeeperSys`), mais narração. Conceitos do FreeKick (MIT). | Prioridade 3 |
| 8 Vida pessoal | Viagens e compromissos que disputam o dia com o treino no calendário único. Discussões afetam a concentração no jogo seguinte. | Prioridade 4 |
| 9 Banco e calendário | Validação automática do banco de clubes (IDs únicos, país e competição), relatório de atualização a partir da fonte CC0 e checagem de duplicação de eventos no calendário. Jogadores reais só com fonte de licença compatível; nada inventado. | Prioridade 4 |
| 10 Interface e desempenho | Telas de missões e diálogos no padrão visual atual; painel de desempenho só para testes (monitores nativos do Godot); medição num celular real com a sua ajuda. | Prioridade 5 |
| 11 Testes gerais | Bateria completa, testes no aparelho e relatório final | Ao fim de cada fase e no final |

Pendências da auditoria anterior que entram junto:

- itens de save S1, S2, S3, S4 e S6 (configurações atômicas, `SAVE_VERSION`, migração num lugar só e aviso de falha de save): entram com a Fase 4, que já mexe no save;
- notificações nativas Android (tarefa 38): continuam aguardando a sua decisão.
