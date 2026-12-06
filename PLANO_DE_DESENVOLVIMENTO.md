# Plano de desenvolvimento

Atualizado em 06/12/2026, depois da v20.6. Complementa `PLANO_EVOLUCAO_RUMO_AO_ESTRELATO.md`, que tem a numeração de fases do Prompt Mestre 2.0.

Cada etapa entrega uma versão com:

- testes completos;
- saves preservados (migração retrocompatível);
- APK assinado, prévia e zip;
- commit na branch de trabalho;
- relatório.

## Etapa A: infraestrutura (Prompt Mestre "Autonomia Total")

| # | Item | Situação |
|---|---|---|
| A1 | CI no GitHub: bateria headless a cada push e simulação longa semanal | **Feito nesta rodada** (`.github/workflows/testes.yml`). A primeira execução depende do push ser aceito. |
| A2 | Análise estática configurada (`gdlintrc`), módulos novos sem aviso | **Feito** |
| A3 | Revisão de código com agentes antes de cada entrega | **Feito na v20.3** (6 achados corrigidos). Passa a ser rotina. |
| A4 | Script de preparação do ambiente (Godot 4.3, modelos de export, Java, assinador, configurações do editor, `tripo-cli`) | **Feito.** `tools/preparar_ambiente.sh` testado (instalação completa em 43 s numa pasta vazia; segunda execução em 0,05 s, sem mudar nada) e gravado no ambiente com a sua aprovação. Vai ser comprovado na próxima sessão nova. |
| A5 | Guarda da chave de assinatura | Por decisão sua, fica neste ambiente por enquanto (ver pendências) |
| A7 | Pipeline 3D → pixel art (`tools/pixel_pipeline/`) e cache `assets_src/3d/` | **Feito e testado** sem custo, com um modelo próprio |
| A8 | Piloto do Tripo AI: 1 jogador base, rig e 1 animação (chute) em pixel art, até cerca de 400 créditos | **Aguardando o login** na conta Tripo. Nada muda no jogo até você aprovar o resultado. |
| A6 | Medição num celular real via seu computador (`adb`: FPS, memória, CPU, bateria) | **Depende de você** (conectar o computador com o celular) |

## Etapa B: jogo (ordem do plano 2.0)

| Fase | Entrega | Situação |
|---|---|---|
| 4 Missões | `MissionSys` | Concluída (v20.2) |
| 5 Diálogos | `DialogueSys`: conversas com memória e promessas | Concluída (v20.3) |
| 6 Partidas | Escanteio e falta como lances próprios, impedimento narrado, acréscimos e prorrogação com cena, cartões ligados ao temperamento. Calibragem comparada com a versão anterior. | Concluída (v20.5, Godot 4.7.2) |
| 7 Faltas | Minigame de cobrança de falta: direção, efeito, força, barreira e goleiro com atributos (`KeeperSys`). Usa o lance de falta da v20.5 | Concluída (v20.6, Godot 4.7.2) |
| 8 Vida pessoal | Compromissos pessoais (10, com viagem e custo) no próprio dia do calendário; faltar e brigas viram discussão, que tira de 3% a 5% das decisões do jogo seguinte | Concluída (v20.7, Godot 4.7.2) |
| 8b Cenas da vida | Cenas animadas do convite, do compromisso, da discussão e das pazes, com 8 sprites novos em pixel art; aviso "sem foco" na partida | Concluída (v20.8, Godot 4.7.2) |
| 8c Abertura | Abertura da HUGO GAME STUDIO, logo com impacto, carregamento com o herói conduzindo a bola até o gol; brilhos consertados | Concluída (v20.9, Godot 4.7.2) |
| 8d Vitrine e campo | Vitrine do herói na criação (uma jogada por estilo); jogadores do campo com corrida inclinada e comemorações variadas | Concluída (v21.0, Godot 4.7.2) |
| 9 Conversas, segunda leva | Rival, diretoria, torcida e patrocinador com memória (16 conversas, 2 missões do rival) | Concluída (v21.1, Godot 4.7.2) |
| 9b Polimento da partida | Gol narrado com artilheiro e comemoração na bandeirinha, condução com toques, chute em três tempos, cena do intervalo no vestiário | Concluída (v21.1, Godot 4.7.2) |
| P1 Confronto e escalações | Abertura com mandante, visitante, rodada e horário; escalações dos dois times (elenco fictício fixo do adversário); cerimônia antes do apito; controlador de etapas `MatchFlow` (prompt mestre da partida, etapas 2, 3 e 5) | Concluída (v21.2, Godot 4.7.2) |
| P1 Entrada e jogo corrido | Entrada em campo pelo túnel em todos os jogos (arbitragem e os dois times); adversário e árbitro na entrada dos jogos grandes; movimento com aceleração e freada; desarmes e dribles visuais no jogo corrido (prompt mestre da partida, etapas 4 e 6) | Concluída (v21.3, Godot 4.7.2) |
| P1 Câmera e comemorações | Câmera com zoom no chute, na rede e no artilheiro; comemorações animadas na cena do gol (4 estilos, companheiros); biblioteca de assets segura e gerador original de escudos (prompt mestre da partida, etapa 8 e parte da 9) | Concluída (v21.4, Godot 4.7.2) |
| 3 Equipamentos | Mais itens com arte própria e filtro "melhor para a minha posição" | Pequena, entra junto com outra fase |
| 10 Interface e desempenho | Medição num celular real; AAB para a Play Store (APK menor por aparelho) | Depende de A6 |

## Etapa C: apresentação (quando você autorizar os créditos)

- Animações novas do herói (passe, drible, cabeceio, defesa do goleiro) pelo pipeline 3D → pixel art, se o piloto do Tripo for aprovado.

- Narração e sons de estádio sob medida com o ElevenLabs.
- Artes de divulgação e ícone da loja com Canva ou Figma.
- Cada recurso gerado fica guardado no projeto, para nunca ser gerado de novo, e é registrado em `CREDITOS.md`.

## Regras que valem para todas as etapas

- Não recriar o jogo; não apagar progresso, carreiras, saves ou recursos.
- Nenhum contador nem calendário duplicado; usar os eventos que já existem.
- Sem marcas, escudos ou imagens protegidas sem autorização. Sem clubes ou jogadores inventados para completar quantidades.
- Nada direto na branch principal. Nenhuma chave ou senha no repositório ou no APK.
- Não declarar como testado o que não foi executado.
