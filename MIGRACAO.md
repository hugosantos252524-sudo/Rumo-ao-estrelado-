# Rumo ao Estrelato → Godot 4 · Análise, inventário e plano de migração

Origem: `rumo-ao-estrelato-v10.3.html` (um único HTML de ~10,9 MB com o código base v8.21 e 16 blocos de patch, v9.0 a v10.3).
Destino: projeto Godot 4.3 (GDScript), Android em retrato, renderizador *Compatibility* (OpenGL ES 3).

---

## 1. Análise do projeto HTML

### Como o HTML funciona
- **Estado global** `H` (carreira inteira num objeto) e `cur` (tela atual). Tudo é reconstruído com `render()`, que os patches embrulharam mais de 20 vezes.
- **Tempo semanal**: `adv()` avança uma semana. Cada semana tem 3 "slots" de treino e um jogo.
- **Save**: `localStorage` (raeS1-3, raeSafe, raeCfg) com cópia no IndexedDB (porque o WebView às vezes apagava o localStorage).
- **Sprites**: imagens em base64 dentro do HTML (PACK95/98/99/100/101/103, CAST84, LIB84), pintadas em `<canvas>` por `CAST84.paint`.
- **Sons**: sintetizados ao vivo com WebAudio.

### Problemas estruturais (por isso a migração reorganiza, em vez de copiar)
| Problema no HTML | Solução no Godot |
|---|---|
| Estado global mutável acessado de qualquer lugar; 20+ embrulhos de `render()` | `GameManager` (autoload) dono do estado; sistemas são módulos com funções puras sobre o estado |
| Tempo semanal: o jogador não vive o dia a dia | Calendário diário com 8 tipos de compromisso e um fluxo único por dia |
| Dados misturados ao código (times, falas, eventos) | `res://data/*.json` |
| Imagens base64 no HTML (10 MB, decodificação lenta) | 286 arquivos WebP em `res://assets`, carregados uma vez por `Assets` (cache) |
| localStorage instável no WebView | Arquivo JSON versionado em `user://`, escrita atômica, `.bak`, migração por versão |
| Telas empilhadas, pisca preto, paginação | 6 abas fixas, crossfade de 0,18 s sobre o mesmo fundo |
| `ch` declarado como `const` (falhas silenciosas), patches que sobrescreviam funções de outros | Código tipado e compilado; 71 testes automáticos |

---

## 2. Inventário dos sistemas (EXISTE → FUNCIONA? → MIGRAR? → COMO NO GODOT)

| Sistema | Existe | Funcionava | Migrar | Como ficou no Godot |
|---|---|---|---|---|
| Criação (5 heróis) | sim | sim (v10.3) | sim | `creation_screen.gd`: herói, nome, apelido, posição, número, pé, estilo, personalidade e prévia dos atributos. Aparência fixa |
| Atributos / OVR / potencial | sim | sim | sim, fórmula idêntica | `PlayerLogic.make_attributes`, `ovr`, `develop` |
| XP / nível / pontos | sim | sim | sim | `PlayerLogic.gain_xp`, `spend_point` |
| Habilidades + árvore por estilo | sim | parcial (árvore escondida) | sim, melhorado | Habilidades automáticas (SKN) + árvore liberável na tela JOGADOR |
| Traços (Frio, Líder…) | sim | sim | sim | Influenciam probabilidade e evolução |
| Treino (3 intensidades) | sim | sim | sim | `TrainingSys.train` (custo 10/20/32, chance 35/60/80%, lesão) |
| Treino coletivo / recuperação / fisio | sim | sim | sim | `team_training`, `recover` |
| Desafio do treinador (v10.2) | sim | sim | sim | `CoachChallenge` (21 dias, +2 no atributo) |
| Calendário | só semanal | — | **refeito** | `CalendarSys`: diário, 8 tipos, validação de conflitos |
| Partida narrativa | sim | sim | sim, fórmula idêntica | `MatchEngine`: eventos, decisões por posição, intervalo, último lance, cartões, nota |
| Liga (8 clubes, turno e returno) | sim | sim | sim | `LeagueSys` (método do círculo, Poisson) |
| Copa Nacional | sim | sim | sim | `SeasonSys.cup_*` (quartas, semi, final; pênaltis) |
| Seleção / Copa do Mundo | sim | sim | sim | `SeasonSys.call_up` nas semanas 3 e 10 |
| Base Sub-17 → Sub-20 → profissional | sim | sim | sim | promoção no fim de cada temporada |
| Rival (10 retratos) | sim | sim | sim | `RivalSys` |
| Elenco vivo / capitão | sim | sim | sim | `LeagueSys.make_squad` (17 companheiros, capitão) |
| Relacionamentos com motivo | sim | sim | sim | `RelationshipSys` (técnico, capitão, elenco, empresário, família, namorada, torcida) + histórico |
| Vida pessoal / namorada / família / casa | sim | sim | sim | `LifeSys` (ações de folga, felicidade, estresse) |
| Eventos narrativos | sim | sim | sim, dados em JSON | `EventSys` + `data/events/events.json` |
| Coletivas (pré e pós-jogo) | sim | sim | sim | dia COLETIVA + coletiva pós-jogo |
| Notícias | sim | sim | sim | `NewsSys` com categoria → imagem do jornal |
| Redes sociais | sim | sim | sim | `SocialSys` |
| Finanças / patrocínios / bens | sim | sim | sim | `FinanceSys` (semanal, extrato) |
| Transferências / negociação / renovação / empresário | sim | sim | sim | `TransferSys` (nacional e internacional) |
| Conquistas | sim | sim | sim, regras declarativas | `AchievementSys` + `achievements.json` |
| Objetivos da temporada | sim | sim | sim | `SeasonSys.make_objectives` |
| Guia do Hugo (44 tutoriais) | sim | sim | sim | `data/dialogues/hugo.json`, guia contextual na 1ª visita + "Guia do Hugo" em MAIS |
| Música por contexto + efeitos | sim (sintetizado) | sim | sim | WAV gerados + `AudioManager` com 4 barramentos e crossfade |
| Save com 3 espaços | sim | instável | **refeito** | `SaveManager` |
| Paginação / "Editar Aparência" | removidos antes | — | não | não existem |

---

## 3. Mapa de dependências

```
Data (JSON) ──► Assets (cache de texturas)
   │
   ▼
GameManager (estado `s`, RNG, fluxo do dia) ──► SaveManager (user://saves, versão, backup)
   │
   ├─ CalendarSys ──► LeagueSys ──► RivalSys
   ├─ TrainingSys ──► PlayerLogic ──► RelationshipSys, NewsSys, CoachChallenge
   ├─ MatchEngine ──► PlayerLogic, LeagueSys, SocialSys, FinanceSys
   ├─ SeasonSys (copa, seleção, fim de temporada) ──► TransferSys, AchievementSys
   ├─ LifeSys / EventSys ──► RelationshipSys
   └─ FinanceSys
AudioManager (barramentos Music / SFX / Voice / Ambient)
UI: main.gd (barra superior + 6 abas + modais) ──► telas (scenes/*) ──► DayPanel (fluxo do dia)
```

---

## 4. Plano de migração (etapas executadas)

| # | Etapa | Status | Verificação |
|---|---|---|---|
| 1 | Projeto Godot 4.3, pastas, autoloads | ✅ | importa sem erros |
| 2 | Resolução mobile 720×1280, retrato, `canvas_items` + `expand`, área segura | ✅ | capturas |
| 3 | GameManager | ✅ | testes |
| 4 | Jogador (atributos, XP, evolução) | ✅ | testes |
| 5 | Criação com 5 heróis | ✅ | testes + capturas |
| 6 | Save versionado (atômico, backup, migração) | ✅ | salvar → fechar → abrir: estado idêntico; save corrompido restaura do backup |
| 7 | Calendário diário | ✅ | 106 dias, 8 tipos, 0 conflitos |
| 8 | Treino | ✅ | testes |
| 9 | Clubes / liga / copa / seleção | ✅ | 3 temporadas simuladas |
| 10 | Partida narrativa | ✅ | decisões, intervalo, nota, rodada |
| 11 | Vida pessoal | ✅ | |
| 12 | Relacionamentos | ✅ | com motivo |
| 13 | Transferências | ✅ | proposta → negociação → transferência → calendário refeito |
| 14 | Finanças | ✅ | |
| 15 | Notícias | ✅ | |
| 16 | Conquistas | ✅ | |
| 17 | Sprites com cache (10 expressões) | ✅ | 50/50 rostos; cache sem duplicar |
| 18 | Áudio (4 barramentos) | ✅ | |
| 19 | Navegação final (6 abas, crossfade) | ✅ | todas as telas abrem |
| 20 | Otimização Android | ✅ | `low_processor_mode`, Compatibility, ETC2/ASTC, sem `_process` contínuo |
| 21 | Testar tudo | ✅ | `scripts/tests/test_runner.gd`: 71/71 |

### Fluxo do dia
`DIA → EVENTO (evento da folga, se houver) → AÇÃO (escolha) → CONSEQUÊNCIA (modal com variações) → ATUALIZAÇÃO (energia, lesão, semana, convocação, copa) → SAVE → PRÓXIMO DIA`

### Semana-padrão da temporada
| SEG | TER | QUA | QUI | SEX | SÁB | DOM |
|---|---|---|---|---|---|---|
| Recuperação | Treino | Tático / **Copa** / **Seleção** | Folga / Recuperação / Janela | Treino / Coletiva (a cada 3 semanas) | Viagem (jogo fora) / Tático | **Partida da liga** |

Pré-temporada de 7 dias (apresentação, treinos, coletiva) e um dia de encerramento (premiação, evolução, promoção, propostas).

---

## 5. Como rodar e testar

```bash
godot --path .                                                  # jogar (editor/desktop)
godot --headless --path . res://scenes/tests/test_runner.tscn   # 71 testes automáticos
xvfb-run godot --path . res://scenes/tests/screenshots.tscn     # capturas das telas
```

### Diferenças intencionais em relação ao HTML
- Tempo diário (antes semanal); lesões em dias.
- Jogo da Copa às quartas, seleção às quartas nas semanas 3 e 10, viagem no sábado antes de jogo fora.
- O estado do sorteio (RNG) é salvo: reabrir o jogo reproduz exatamente a mesma carreira.

---

## 6. Exportar para Android

- Predefinição **Android** em `export_presets.cfg`: pacote `com.hugogamestudio.rumoaoestrelato.godot` (instala ao lado da versão HTML, sem conflito), versão 11.0 (código 1100), minSdk 21, targetSdk 34, ARM 32 e 64 bits, retrato, tela cheia imersiva, ícone adaptativo, permissão só de vibração.
- No editor: *Projeto > Exportar > Android > Exportar Projeto*. Configure em *Editor > Configurações do Editor > Exportar > Android* o caminho do SDK, do Java e a keystore de release.
- Linha de comando: `godot --headless --path . --export-release "Android" build/RumoAoEstrelato-Godot.apk`
- Tamanho: cerca de 59 MB, dos quais ~13 MB são o jogo (scripts, dados, 286 sprites e sons) e o resto é o motor Godot para as duas arquiteturas.

## 7. Resultado dos testes (última execução)

`RESULTADO: 71 OK, 0 FALHAS`. Bugs que os testes encontraram e que já foram corrigidos durante o porte:
1. Números do JSON voltavam como float: `4 in [4.0]` é falso no GDScript, então a Copa e a convocação nunca aconteciam. Agora inteiros são normalizados ao carregar dados e saves.
2. O estado do gerador aleatório (64 bits) perdia precisão no JSON, então reabrir o save não reproduzia a mesma carreira. Agora ele é salvo como texto.
3. Os números à direita das barras e os avisos (toasts) quebravam linha a cada caractere. Corrigido com largura mínima e sem quebra automática.

---

## 8. Versão 11.1 (Godot)

- **Calendário mensal** no estilo da referência: grade DOM–SÁB, ícone branco por compromisso, dia de jogo em vermelho com o escudo do adversário, "Próxima" e "HOJE" com borda dourada pulsante, resultado no dia. Painel **Próxima partida** com escudos, competição, estádio, data e horário (liga 16:00, Copa 21:30, seleção 21:45). Toque no dia abre os detalhes; setas trocam o mês. Legenda com os 8 tipos.
- **Sprites novos** dos 5 heróis: corpo inteiro com fundo transparente (sem moldura), usado na criação, no jogador e no menu.
- **Animações de efeitos** (`scripts/ui/fx.gd`):
  - gol: faixa GOOOL!, confete, tremor do placar e vibração;
  - gol sofrido: lampejo vermelho;
  - cartão amarelo ou vermelho girando até o centro;
  - texto flutuante (+1 GOL, BOA!, ERROU);
  - faixa de VITÓRIA/EMPATE/DERROTA no apito final, com a nota contando até o valor;
  - faixa de NÍVEL com confete dourado;
  - faíscas nas conquistas;
  - faixa com a nova data ao avançar o dia;
  - consequências aparecendo uma a uma;
  - barras animando do valor antigo para o novo (verde ao subir, vermelho ao cair);
  - opções entrando em sequência;
  - botões que encolhem ao toque;
  - transição entre telas com deslize leve.
- **Correções:**
  - nas categorias de base o saldo ficava negativo, porque havia despesa de profissional sem salário. Agora a base tem ajuda de custo, alojamento pago pelo clube e bicho simbólico;
  - a "Torcida" aparecia como relação "Ruim" e agora mostra o nível de fama;
  - o selo de aviso da navegação foi para o canto do ícone.
- Testes: 76/76.

---

## 9. Versão 11.2 (polimento visual)

- **Tipografia profissional**: Exo 2 no texto e Teko (condensada e inclinada, estilo transmissão) em títulos, botões, placar e números, ambas com licença OFL. Antes era a fonte padrão do Godot.
- **Tema**:
  - cards com profundidade (sombra e borda superior mais forte);
  - cabeçalhos em faixa (barra vermelha, título condensado e linha que esmaece);
  - botões com degrau 3D que afunda ao tocar;
  - brilho neon na barra superior e na navegação.
- **Fundo vivo**: arte do estádio escurecida com vinheta e luzes subindo devagar. Dá para desligar em Configurações para economizar bateria.
- **Barra superior estilo TV**: nome em fonte condensada, selos de camisa e OVR, dinheiro em destaque e bateria de energia.
- **Navegação**: indicador vermelho que desliza até a aba ativa, com "soco" no ícone.
- **INÍCIO**: painel do protagonista com a arte de corpo inteiro, OVR, POT e NÍVEL em números grandes, humor e forma (notas dos últimos 5 jogos em cores).
- **Placar da partida estilo transmissão**: placar grande, minuto em pílula vermelha, barra de tempo de 0 a 90', competição e mando de campo.
- **Abertura do menu**: logo entra com brilho atravessando, os heróis entram um a um e depois os botões.
- **Correção importante**: animar a posição de itens dentro de Containers deslocava as opções para fora do card. A entrada agora usa só opacidade e escala, há uma garantia de visibilidade e foi criado um teste que verifica se algum botão fica fora do seu card.
- **Testes**: 81/81, incluindo partida jogada pela interface (decisão, resultado e fim de jogo).

---

## 10. Versão 11.3 (menu e jornal novos)

- **Menu no estilo da referência**:
  - arte principal com elenco e logo "Mobile";
  - faixa dos corredores com luz dourada correndo em loop;
  - botões grandes com ícone à esquerda e à direita: Continuar Carreira em destaque (com nome, clube e data), Nova Carreira, Carregar, Configurações e Como Jogar;
  - fileira de atalhos: Conquistas, Partida, Clube, Estatísticas e Hall da Fama (carregam a última carreira e abrem a tela);
  - rodapé com o estúdio e a versão;
  - abertura com brilho atravessando a arte e botões entrando em sequência.
- **Configurações e Como Jogar** agora abrem direto do menu, sem carreira carregada.
- **Jornal Rumo ao Estrelato** (43 artes recortadas da folha de referência):
  - banner;
  - "Manchete do dia" como capa de jornal em papel: logotipo, data, miniatura, manchete em fonte condensada e etiqueta (Destaque, Polêmica, Lesão, Convocação, Mercado, Transferências, Futuro da Estrela) que entra girando;
  - lista com ícone de papel por tipo;
  - animação de virar a página (6 quadros) ao abrir.
  - Cada notícia escolhe sozinha a arte certa pelo conteúdo: gol histórico, assistência, vitória, derrota, lesão, convocado, Europa, renovação, proposta, mercado, polêmica, treinador, fala do jogador ou prêmio.
  - Notícias de rotina (conquista, nível) não viram manchete.
- **Fim de jogo** mostra "O JORNAL DE AMANHÃ" com a manchete da partida.
- **Hall da Fama** (nova tela): números da carreira, títulos, temporada a temporada, recordes e clubes.
- **Robustez**:
  - os timers dos efeitos usam referência fraca (sem erro quando a tela fecha antes);
  - o teste tem uma trava de tempo: se algo travar, falha em vez de ficar parado.
- **Testes**: 87/87.

---

## 11. Versão 11.4 (lance animado em campo)

- **Minicampo 2D** na partida (`scripts/ui/pitch_view.gd`), desenhado em código, sem imagens:
  - gramado listrado, linhas, áreas e gol;
  - você em destaque com o número da camisa;
  - companheiros, adversários e goleiro;
  - bola com rastro.
- **Cada decisão vira um lance animado** antes do resultado:
  - chute: bola vai ao gol, ou para fora, ou o goleiro defende;
  - passe: bola chega ao companheiro e, na assistência, ele finaliza;
  - drible: você passa pelo marcador ou perde a bola;
  - desarme: você corta, ou o atacante escapa;
  - segurar a bola: troca de passes.
  - Gol pisca o campo em verde e gol sofrido, em vermelho.
- **A câmera acompanha**: com a decisão na tela, as opções ficam à vista; ao escolher, a tela sobe até o campo durante o lance e depois desce até o resultado. A narração ficou mais compacta.
- **Testes**: 88/88 (incluem o minicampo e o lance seguido do resultado).

---

## 12. Versão 11.5 (rotina, artilharia e premiação)

- **Rotina até o próximo jogo**: um botão dourado no painel do dia faz o que um profissional faria até a véspera do jogo:
  - treino coletivo (treino leve se a energia estiver baixa);
  - estudo do adversário;
  - regenerativo;
  - descanso na folga;
  - dormir na viagem;
  - resposta humilde na coletiva.
  - Ela avança dia a dia (salvando a cada dia) e para sozinha em: dia de jogo, evento narrativo, evento especial, proposta nova, desafio novo do treinador ou lesão.
  - Ao final mostra um resumo (dias, energia, dinheiro e o motivo da parada).
- **Artilharia da liga**: cada clube tem seus goleadores. Os gols de todas as partidas, inclusive as simuladas, são distribuídos entre eles; o rival marca pelos gols do clube dele. A tabela aparece no CLUBE, com você e o rival destacados. Teste garante que o total da artilharia é igual ao total de gols da tabela.
- **Cerimônia de fim de temporada**:
  - tela própria com posição, escudo, números da temporada, evolução do OVR, objetivos e promoção;
  - premiação: Campeão, Artilheiro, Craque da Temporada (média 7.4+), Revelação (até 19 anos) e Rei das Assistências (6+). Cada prêmio individual dá +3 de reputação e +50 XP e vira notícia;
  - top 3 da artilharia;
  - faixa CAMPEÃO/PREMIADO com confete e música de festa.
  - Prêmios ficam no histórico e no Hall da Fama.
- **Correção**: a rotina não fica presa num desafio do treinador já pendente; só para quando o desafio é novo.
- **Testes**: 94/94.

---

## 13. Versão 11.6 (gráficos, escalação e elenco interativo)

- **Radar de atributos** na tela JOGADOR: polígono de 9 eixos desenhado em código, que cresce ao abrir.
- **Evolução do OVR**: gráfico de linha com o OVR de cada semana (guardado no save, últimas 60 semanas).
- **Escalação 4-3-3 no pré-jogo**: minicampo com os 11 titulares (os melhores do elenco por posição), você na sua posição em destaque e aviso se começar no banco.
- **Elenco interativo**: cada companheiro tem relação própria (barra colorida). Tocar abre as opções, com uma interação por dia:
  - conversar: relação +6;
  - treinar junto: −8 de energia, relação +4 e 30% de chance de +1 no atributo da posição dele;
  - pedir conselho (veteranos e capitão): confiança e moral.
  - Com relação 80 ou mais vira **PARCEIRO** (★): +1% nas decisões da partida por parceiro (até +3%), e isso vira notícia.
- **Correção de infraestrutura**: `UI.when_ready()` substitui `ready.connect` em nós que já estavam na tela. Conectado depois do `add_child`, o sinal nunca disparava, então o brilho da arte do menu, a luz da faixa dos corredores, o pulso do botão "Avançar", o pulso do dia de hoje no calendário e o giro da etiqueta do jornal não aconteciam.
- **Testes**: 99/99.

---

## 14. Versão 11.7 (metas, negociação e acessibilidade)

- **Metas da semana** (do HTML original), toda segunda-feira, no INÍCIO, com progresso:
  - jogar uma partida;
  - treinar 2 vezes;
  - uma meta da posição: gol (atacante), assistência (meia) ou nota 6.8+ (volante/zagueiro).
  - +20 XP por meta; cumprindo todas: +€ 200 e moral +3.
- **Mesa de negociação**:
  - controle deslizante de salário (da oferta até +60%) e duração de 1 a 5 anos;
  - **chance de o clube aceitar** calculada ao vivo pelo teto secreto do clube (que sobe com reputação, empresário e proposta internacional) e pela duração ideal para a sua idade;
  - 3 rodadas de conversa: o clube aceita, faz contraproposta ou, sem paciência, mantém ("pegar ou largar") ou retira a proposta. Com acordo fechado, é só assinar.
  - Vale também para renovação.
- **Tamanho da interface** (90%, 100%, 115%, 130%) em Configurações, aplicado na hora e salvo.
- **Sons novos**: virar a página do jornal e um "whoosh" suave na troca de telas.
- **Testes**: 104/104.

---

## 15. Versão 11.8 (auditoria de bugs, balanceamento e animações profissionais)

### Auditoria automatizada pesada (`scenes/tests/stress.tscn`)
10 carreiras (2 por herói) de 12 temporadas cada, com escolhas **aleatórias** em tudo:
- treinos, eventos, decisões de partida, intervalo e coletivas;
- propostas, negociação e transferências;
- pontos de atributo, desafios do treinador, companheiros e compras.

Também salva e reabre no meio da carreira. A cada dia confere 15 invariantes:
- energia, moral, confiança, técnico, reputação e popularidade dentro de 0..100;
- atributos dentro de 20..99;
- dinheiro válido;
- calendário válido;
- clube presente na liga;
- consistência da tabela;
- conquistas sem duplicata;
- save/load idêntico.

Antes: milhares de erros e 2 tipos de problema. Depois: **12.610 dias, ~1.950 partidas, ~200 transferências: 0 erros de script, 0 problemas.**

### Bugs corrigidos
1. **Liga estrangeira com 7 clubes**: com número ímpar de times, o turno e returno quebrava (erro de índice a cada dia) depois de transferência para o exterior. A lista agora tem 8 clubes (+ Lisboa Imperial), a liga sempre é completada para número par e saves antigos são consertados ao carregar.
2. **Transferência no meio da temporada para outra liga**: a tabela nova ficava zerada na rodada atual. As rodadas já disputadas agora são simuladas (`LeagueSys.catch_up`).
3. **Calendário refeito após transferência**: na costura entre dias antigos e novos podia sobrar jogo sem recuperação no dia seguinte ou viagem sem jogo. Agora é corrigido automaticamente.

### Balanceamento (medido na auditoria)
Antes, um atacante fazia ~2,2 gols por jogo. Ajustes:
- 6 lances decisivos por jogo (eram 8);
- peso do atributo na chance de 0,009 para 0,007;
- multiplicador de finalização de 0,72 para 0,50;
- gol após drible de 28% para 16%;
- assistência após bom passe de 22% para 18%.

Agora, com o jogador no auge: atacante **~1,0** gol por jogo, meia ~0,4, volante ~0,13, zagueiro ~0,08.

### Animações e acabamento
- **Ripple**: onda saindo do ponto tocado em todos os botões.
- **Subida de nível**: tela própria com raios de luz girando, rosto do herói comemorando com mola, "NÍVEL X" grande e confete; toque para fechar.
- **Conquista**: medalha deslizando do topo com brilho atravessando e faíscas.
- **Gol seu**: a faixa GOOOL! traz o rosto do herói comemorando.
- **Modais**: entram subindo com mola e saem com fade (antes sumiam de uma vez).
- **Dinheiro na barra superior**: conta até o novo valor e dá um "soco" quando muda.
- **Herói no INÍCIO**: "respira" (animação idle sutil).
- **Testes**: 104/104 + auditoria pesada sem problemas.

---

## 16. Versão 11.9 (eventos, papel na partida e notas do time)

- **+14 eventos narrativos** (25 no total), cada um com 3 escolhas e consequências: concorrência na posição, aniversário, ação beneficente, boato de saída, briga no treino, família precisando de ajuda, gravação de comercial, susto físico, fã-clube, mudança tática, convite para a balada, entrevista exclusiva, amigo de infância e semana de clássico. Novas condições: `coach_gte` e `money_gte`.
- **Conversa pré-jogo com o técnico**, onde você escolhe o seu papel:
  - *Liberdade para atacar*: chute e drible +3%, defesa −2%, jogo mais aberto (mais gols dos dois lados); técnico −1 se a confiança dele for baixa.
  - *Seguir o plano*: sem alterações.
  - *Ajudar na marcação*: desarme e segurar a bola +4%, chute −2%, menos gols sofridos; técnico +1.
  - A escolha fica salva para os próximos jogos.
- **Notas do time**: no fim de jogo, os 11 titulares com nota, posição e barra colorida, ordenados, com ★ para o melhor e você destacado. As notas variam com o resultado, o OVR de cada um e o goleiro sem sofrer gol.
- **Testes**: 108/108 (incluem as 75 escolhas dos 25 eventos e o efeito do papel). Auditoria pesada: 0 problemas.

---

## 17. Versão 12.0 (Copa Continental, fim de carreira e veteranos)

- **Copa Continental** (`scripts/career/continental.gd`):
  - terminar em 1º ou 2º na liga profissional classifica para a temporada seguinte;
  - mata-mata das oitavas à final contra os clubes estrangeiros, às quartas-feiras das semanas 2, 5, 9 e 12, com jogo às 21:00 e recuperação no dia seguinte;
  - empate vai para os pênaltis; a eliminação libera as quartas-feiras seguintes;
  - o título conta como internacional (+8 de reputação e de popularidade) e vira notícia;
  - a classificação é do clube: quem se transfere perde a vaga.
  - Aparece no calendário, no pré-jogo, no clube e na cerimônia de fim de temporada.
- **Fim de carreira / legado** (`scripts/career/legacy.gd`):
  - aposentadoria automática aos 38, ou voluntária a partir dos 33 em MAIS → "Encerrar a carreira";
  - pontos de legado calculados com jogos, gols, assistências, títulos, prêmios, seleção, títulos internacionais e nota média;
  - cinco faixas: Carreira honesta, Bom profissional, Grande craque, Ídolo eterno e Lenda mundial;
  - tela própria com o herói, a faixa do legado com contador, números, galeria de títulos, prêmios e clubes, confete e "Começar uma nova carreira".
- **Veteranos realistas**:
  - o declínio a partir dos 31 é mais forte e inclui finalização e passe;
  - o treino rende menos depois dos 30;
  - quem tem mais de 30 ganha 1 ponto por nível em vez de 3.
  - Medido: pico de OVR 95–98 e cerca de 84–92 aos 38.
- **Auditoria pesada** agora até a aposentadoria: 10 carreiras de 23 temporadas, 23.110 dias, cerca de 3.700 partidas, cerca de 370 transferências, **0 erros e 0 problemas**. Testes: 112/112.

---

## 18. Versão 12.1 (tela de carregamento e menu animados)

- **Tela de carregamento** (`scenes/menu/loading.tscn`):
  - pré-carrega de verdade as 21 telas, as artes principais, os corpos e rostos dos heróis, os escudos, os ícones do calendário e os rostos do Hugo;
  - carrega em lotes de no máximo 6 ms por quadro, então a animação nunca trava;
  - logo "Rumo ao Estrelato Mobile" com bordas esfumaçadas, "respirando" e com brilho atravessando;
  - mascote **correndo com a bola** (5 quadros da arte de referência, ~9 fps), que **comemora** (último quadro) quando termina;
  - barra de progresso e porcentagem;
  - dicas do Hugo alternando com fade;
  - rodapé do estúdio e versão;
  - mínimo de 2,2 s de marca, seguido de passagem automática para o menu.
- **Splash do sistema** refeito com o mesmo logo na mesma posição: o Android abre o splash e a tela de carregamento continua dele sem corte.
- **Menu**:
  - arte principal com **zoom cinematográfico** lento (Ken Burns, 7 s);
  - **dois holofotes** de estádio balançando sobre a arte;
  - brilho atravessando a arte a cada ~5 s;
  - botão **Continuar Carreira** com reflexo passando e ícone pulsando;
  - ícones dos atalhos quicando em sequência na abertura;
  - ao continuar a carreira, transição com zoom na arte, fade avermelhado e "whoosh".
- **Testes**: 115/115 (abre no carregamento, chega ao menu sozinho, pré-carrega 109 texturas e 21 telas).

---

## 19. Versão 12.2 (treino animado, notificações e rede social)

- **Treino animado**: ao treinar um atributo, abre o minicampo com o exercício correspondente. Finalização mostra chutes ao gol; passe e visão, troca de passes; drible e velocidade, passar pelo marcador; marcação e força, duelos; decisão e resistência, posse. São **3 repetições**, e a última mostra o resultado real (evoluiu ou não), com apito no início e faíscas quando evolui.
- **Central de notificações**: sino na barra superior com contador; ele balança quando surge algo novo. Lista:
  - propostas;
  - desafio do treinador;
  - pontos para distribuir;
  - nova habilidade;
  - contrato acabando;
  - lesão;
  - jogo amanhã;
  - evento pendente;
  - notícias novas;
  - metas da semana pendentes (a partir de sexta);
  - fãs esperando post.
  - Cada item leva direto à tela certa.
- **Rede social** (MAIS → Rede social):
  - perfil `@apelido_oficial` com seguidores e gráfico de crescimento semanal;
  - **um post por dia**:
    - Foto do treino: popularidade +1, técnico +1;
    - Vídeo dos bastidores: popularidade +2, companheiros +2;
    - Foto com a família: popularidade +1,5, moral +2, família +3;
    - Recado para o rival: popularidade +3,5, técnico −2, rivalidade +6, com resposta do rival no feed.
  - Os seguidores ganhos crescem com a popularidade; o feed mostra curtidas e comentários.
- **Correções**:
  - emojis removidos dos comentários (a fonte do jogo não tem emoji e mostraria quadrados);
  - o fechamento do treino animado garante a remoção da camada.
- **Testes**: 121/121.

---

## 20. Versão 12.3 (diretoria, departamento médico e cabeçalhos ilustrados)

- **Diretoria** (`scripts/career/board.gd`):
  - na apresentação da temporada, o **Presidente Augusto Lobo** define a meta pela força do elenco: ser campeão, top 3, top 5 ou campanha segura; na base, desenvolver e brigar pelo G-4;
  - a confiança da diretoria (0–100) sobe e desce a cada jogo da liga, pelo resultado e pela sua nota;
  - a avaliação no fim da temporada traz consequências: meta cumprida dá +15 de confiança e **aumento salarial de 10%**; ficar muito abaixo da meta tira confiança e, se ela cair abaixo de 30, o clube coloca você **na lista de transferências**;
  - o painel aparece no CLUBE e a avaliação, na cerimônia de fim de temporada.
- **Departamento médico** (`scripts/career/medical.gd`):
  - lesões com tipo pela gravidade: contusão leve, estiramento, lesão na coxa, entorse e lesão grave no joelho;
  - registro da causa;
  - tela própria com diagnóstico, **linha do tempo** da recuperação e previsão de retorno;
  - tratamento uma vez por dia: padrão (grátis, −1 dia), fisioterapia intensiva (€ 500, −3 dias), câmara hiperbárica (€ 1.500, −5 dias, só no profissional) ou **voltar já** (técnico +2, mas 30% de risco de nova lesão, mais longa, no próximo jogo);
  - aberto pela notificação de lesão e pelo aviso no INÍCIO.
- **Cabeçalhos ilustrados** com zoom de entrada: Hall da Fama (sala de troféus), Vida pessoal (quarto, apartamento ou casa, conforme a moradia), Transferências (mercado), Finanças (contrato), Relações (vestiário) e Departamento médico.
- **Correção**: o fechamento do treino animado às vezes deixava a camada na tela. Agora ela sai da árvore na hora; o teste foi estável em 3 execuções seguidas.
- **Testes**: 127/127. Auditoria pesada (com tratamentos aleatórios e checagem da diretoria): 23.110 dias, **0 problemas**.

---

## 21. Versão 12.4 (auditoria de toque e responsividade)

Nova **auditoria de toque** (`scenes/tests/touch_audit.tscn`), com eventos de touchscreen de verdade (`InputEventScreenTouch`/`InputEventScreenDrag`) nas 18 telas.

### Problema grave encontrado e corrigido
**Arrastar a tela por cima de botões e cards não rolava (0 px em todas as telas).** No Godot, botões e painéis seguram o toque e a rolagem nativa só começa sobre áreas vazias; no celular a rolagem pareceria travada. Correção pela raiz em `screen_base.gd`:
- **rolagem por toque própria** em todas as telas, que funciona em qualquer ponto, inclusive sobre botões;
- **inércia**: ao soltar, a tela continua deslizando e desacelera suavemente, como em apps nativos;
- quando o gesto vira rolagem (zona morta de 14 px, movimento predominantemente vertical), **o botão sob o dedo é cancelado** e não dispara ao soltar; movimentos horizontais (controles deslizantes) continuam livres.

### Outras melhorias de toque
- **Proteção contra toque duplo**: um segundo toque em menos de 300 ms é ignorado em todos os botões (antes, tocar duas vezes rápido em "Avançar" podia pular 2 dias).
- **Áreas de toque mínimas**: todo botão tem pelo menos 80 px de altura (~48 dp); chips de 68 para 80 px; Voltar, "+" e setas do calendário maiores.
- **Janelas longas** (como as notificações) ganham rolagem e nunca passam da tela.

### Resultado (arquivo `auditoria-toque.txt`)
- Toque curto: navegação e opções dentro da rolagem funcionam.
- Arrastar sobre botões/cards rola em todas as 18 telas, sem acionar nada sem querer.
- 0 botões abaixo do tamanho mínimo.
- Toque duplo em "Avançar" avança só 1 dia.
- Tempo para abrir cada tela: **27 a 52 ms** (mesmo em renderização por software).
- **0 falhas.** Testes principais: 127/127.

---

## 22. Versão 12.5 (clima, capitania e gráfico por temporada)

- **Clima nas partidas**: sol, nublado, chuva (20%) e calor (de dia). Jogos de quarta (Copa e Continental) são **noturnos**.
  - Chuva: drible −3% e passe −2%.
  - Calor: o jogo cansa mais (−34 de energia em vez de −28).
  - Aparece na narração de abertura, no placar ("CHUVA · NOITE") e no **minicampo**: chuva caindo com partículas, tom azulado, campo mais escuro à noite com o brilho dos refletores nos cantos, tom quente no calor.
- **Capitania**: no profissional, com companheiros 72+, técnico 65+, 21+ anos e 30+ jogos, você vira **capitão** (notícia e aviso).
  - Braçadeira "C" na barra superior e no elenco.
  - +2,5% nos lances decisivos a partir dos 75 minutos.
  - +0,5 de relação com o elenco por semana.
  - Ao se transferir, a braçadeira fica no clube.
- **Gráfico de barras** na tela JOGADOR: gols e assistências das últimas 8 temporadas, animado.
- **Testes**: 130/130. Auditoria pesada: 23.110 dias, 0 problemas. Auditoria de toque: 0 falhas.

---

## 23. Versão 12.6 (visuais novos e animações)

### Artes novas criadas (`gen_visuals.py`, geradas e salvas como PNG)
- **30 escudos**: 8 clubes estrangeiros, o "Atlético Continental" (clube que completa a liga estrangeira), Panteras e Bravos (que antes repetiam o escudo genérico) e **19 seleções**, nas cores de cada país. Formatos de escudo variados, aro, faixa com as iniciais, estrelas e sombreamento.
- **8 troféus e prêmios**: taça da Liga (ouro), Copa Nacional e Copa Continental (prata, a continental com alças grandes), Copa do Mundo (globo dourado), chuteira de ouro (Artilheiro), bola de ouro (Craque), medalha com estrela (Revelação) e medalha de prata (Rei das Assistências). Brilho metálico, base de madeira e aura dourada.
- **4 fundos de card**: bronze, prata, ouro e elite (vermelho e preto).

### Onde aparecem
- Escudos em todo lugar (propostas, tabela, partidas, calendário), incluindo a Seleção nos jogos de seleção.
- Troféus no Hall da Fama, na galeria do legado (em grade) e nos prêmios da cerimônia.
- **Card do jogador** (tela JOGADOR):
  - frente: OVR, posição, escudo do clube, seleção, retrato, nome e os 9 atributos;
  - verso: jogos, gols, assistências, média, títulos, prêmios, seleção e seguidores;
  - **vira com um toque** (o arraste para rolar não vira);
  - **brilho holográfico** passando em loop.
- **Card evoluiu**: ao subir de categoria (OVR 65, 75 e 85), tela de revelação com raios girando, o card entrando girando com mola, confete e notícia.

### Animações novas
- **Torcida no estádio** atrás do placar da partida: arquibancada com torcedores nas cores do clube balançando, flashes de câmera e refletores. No gol, a torcida **pula** e os flashes se multiplicam.
- **Rede do gol** no minicampo, que **estufa e balança** com mola no gol.
- **Virada de dia**: folha de calendário com o dia anterior que vira para o novo dia (dia da semana, mês, número grande e compromisso), com som de papel.
- **Barra de XP** (NV) na barra superior, que anima quando você ganha XP.

### Testes
- 137/137, incluindo escudos para todos os clubes e seleções, troféus, categorias do card, virar o card e a revelação sumindo sozinha.
- Auditoria de toque sem falhas (telas abrindo em 23 a 56 ms).

---

## 24. Versão 12.7 (partida estilo TV, melhores momentos e medalhas)

- **Abertura da partida estilo transmissão**:
  - torcida animada ao fundo;
  - escudos entrando pelos lados com mola;
  - nomes dos times;
  - "VS" caindo em escala com **flash** e explosão da torcida;
  - competição, estádio, clima e período (noite);
  - o herói subindo de baixo e apito para começar;
  - cerca de 2,7 s; **toque para pular**.
- **Estatísticas da partida** (fim de jogo), em barras duplas animadas com os escudos: posse de bola, finalizações, chutes no gol, escanteios, faltas e cartões. São coerentes com o jogo: chutes no gol ≥ gols e finalizações ≥ chutes no gol; a posse depende da força dos times, do mando de campo e do seu papel.
- **Melhores momentos**: o motor registra os seus gols, assistências, lances certos e os gols dos times. No fim de jogo, o botão "Melhores momentos (N)" abre o **replay no minicampo**, lance a lance com legenda (até 6 lances; dá para fechar a qualquer momento).
- **Medalhas das 27 conquistas** (`tools_gen_badges.py`): medalhas de bronze, prata ou ouro conforme a dificuldade, com louros e um ícone por tipo (bola, assistência, hat-trick, bandeira, taça, globo, estrela de nível, OVR, moeda, torcida, camisa, campo, transferência, coroa, relógio). A tela de Conquistas virou uma **galeria** em 3 colunas: desbloqueadas coloridas e "respirando"; bloqueadas apagadas com barra de progresso. O aviso de conquista mostra a medalha.
- **Robustez**: o fim da animação de um aviso não falha mais se ele for removido antes.
- **Testes**: 143/143. Auditoria pesada: 0 problemas. Auditoria de toque: 0 falhas.

---

## 25. Versão 12.8 (correção crítica: menu principal x navegação da carreira)

**Problema.** Os 5 atalhos do menu principal (Conquistas, Partida, Clube, Estatísticas, Hall da Fama) carregavam o último save por conta própria (`GameManager.load_slot`) e abriam o módulo direto (`main.go(alvo)`). Isso criava uma segunda porta de entrada para a carreira. Além disso, `main.go()` abria qualquer módulo sempre que havia dados carregados, sem saber se o jogador tinha mesmo entrado na carreira.

**Causa raiz corrigida em `scripts/ui/main.gd` (fonte única da navegação):**
- `current_game_state`: estado explícito, atualizado só em `main.go()`. Valores: `MAIN_MENU`, `CREATING_PLAYER`, `CAREER`, `MATCH`, `TRAINING`, `CALENDAR`, `CLUB`, `PLAYER`, `LIFE`, `TRANSFERS`, `SETTINGS`, `LOADING`.
- `has_active_career`: só vira `true` em `enter_career()`, chamada pelos fluxos oficiais (CONTINUAR, CARREGAR, fim da NOVA CARREIRA). Ir ao menu principal sempre desliga e fecha a carreira salva (nenhuma carreira fica aberta "por baixo" do menu).
- `can_access_career_module()`: proteção central. `go()` recusa qualquer módulo da carreira sem carreira ativa, retorna `false` e **não troca a tela**: nada de tela vazia, preta ou parcial.
- `is_navigating`: durante a transição (0,26 s) nenhum outro `go()` é aceito. Toque duplo ou toques rápidos nunca abrem duas telas.
- A tela que sai tem os botões desativados durante o fade. Uma tela que redireciona enquanto é montada (ex.: cerimônia sem temporada) é tratada sem sobrepor telas.
- `exit_to_menu()`: saída oficial (salva, fecha a carreira e volta ao menu).

**Menu (`menu_screen.gd`).** Os 5 atalhos continuam visíveis, com o mesmo visual. O toque passa pela navegação central como qualquer pedido. No menu ele é recusado e a cena não muda: o ícone balança e um balão logo acima explica o caminho ("Clube abre dentro da carreira: toque em CONTINUAR CARREIRA"). CONTINUAR/CARREGAR entram com zoom e crossfade direto para o INÍCIO, sem quadro escuro (brilho medido quadro a quadro: sem queda a preto). Enquanto entra, o menu ignora outros toques.

**Criação (`creation_screen.gd`).** "Começar" entra pela mesma `enter_career()`, protegido contra toque duplo.

**Robustez.** `UI.when_ready` e a fila de avisos usam referência fraca: trocar de tela rápido não gera mais o erro "Lambda capture was freed".

**Testes.**
- Nova auditoria com toques reais: `scenes/tests/nav_audit.tscn`, 45 verificações.
  - Testes 1 a 5: cada atalho no menu continua no MENU PRINCIPAL. O toque chega no próprio botão, sem camada invisível por cima.
  - Teste 6: CONTINUAR (com toque duplo de propósito) entra uma única vez; depois CLUBE abre o Clube.
  - Teste 7: PARTIDA abre a Partida.
  - Teste 8: depois de voltar ao menu, os 5 atalhos de novo não abrem nada.
  - Também: toques rápidos na barra da carreira não empilham telas.
  - Auditoria do código: sem `change_scene`; uma única função de navegação; uma única linha que define a tela atual; carregar só pelo menu; criar só pela criação; entrar só pelos fluxos oficiais.
- `test_runner`: 157/157. Auditoria de toque: 0 falhas.

---

## 26. Versão 12.9 (partida ao vivo: campo inteiro com 22 jogadores)

- **Campo inteiro ao vivo** (`PitchView.live_start`):
  - o seu 4-3-3 contra um 4-4-2, com os 22 jogadores nas **cores dos clubes**;
  - as duas áreas, os dois gols com rede e o círculo central;
  - uma **câmera que acompanha a bola**.
- **Jogo corrido entre as decisões**:
  - a bola roda em passes (mais para a frente quando dá, o herói recebe com frequência) e há desarmes conforme a pressão;
  - os times sobem e descem juntos com a bola, e o mais próximo pressiona quem está com ela;
  - o jogo corrido **nunca faz gol**: no terço final o goleiro fica com a bola. Os gols vêm só da narração da partida.
- **Lances de decisão sem "teleporte"**:
  - os jogadores mais próximos de cada papel saem do fundo e **correm até as posições do lance**, e o resto do time continua posicionado em volta (sempre 22 em campo);
  - lances de defesa acontecem **no seu campo**, com o seu gol embaixo; se o adversário marca, a bola entra na **sua rede**;
  - se você escolhe outro tipo de lance, os jogadores se reposicionam antes da jogada.
- **Gols da narração** (companheiros e adversário): jogada rápida até a rede certa, a rede balança e há saída de bola no meio-campo.
- **Relógio correndo**:
  - entre os lances o minuto avança, sem pular, enquanto a bola roda; toque no campo para pular;
  - o **placar mostrado acompanha a narração** (antes o placar final do trecho aparecia antes do gol ser narrado);
  - no intervalo, a bola para no meio-campo.
- **Selo "AO VIVO"** com ponto pulsando e **barra de PRESSÃO** nas cores dos dois times. A pressão parte da força dos times, muda com os lances certos/errados e os gols, e influencia o jogo corrido.
- **Uniformes**:
  - cores cadastradas para os 8 clubes do exterior e as 19 seleções; times sem cadastro recebem uma paleta fixa derivada do nome (`Data.team_colors`);
  - o adversário troca para a segunda cor (ou branco) se ficar parecido com o seu time ou com a grama;
  - os goleiros recebem cores que não se confundem com nenhum dos times;
  - a escalação do pré-jogo usa as cores do clube.
- **Melhores momentos** no campo inteiro com as cores dos clubes; o gol sofrido aparece entrando na sua rede.
- **Correções**:
  - o minicampo ignorava a altura pedida (escalação e replay ficavam com 250 px; agora usam 420 px);
  - montar de novo a tela da partida repetia os efeitos de gols antigos.
- **Testes**:
  - `test_runner`: 165/165, com 8 novos para o ao vivo: bola rodando, 22 jogadores no lance e depois dele, cores do clube, contraste dos uniformes, relógio e placar sincronizados, relógio só para a frente, cores para todo time;
  - auditoria de toque: 0 falhas;
  - auditoria de navegação: 0 falhas.

---

## 27. Versão 13.0 (caça a bugs com robô, cards novos, texto acessível)

### Caça a bugs automática
- Novo **robô de exploração** (`scenes/tests/monkey.tscn`): joga pela interface tocando em botões aleatórios de todas as telas e modais por milhares de passos (várias temporadas) e confere invariantes a cada passo: energia, moral e confiança entre 0 e 100, dinheiro válido, atributos entre 1 e 99, calendário, telas empilhadas, camadas presas e dias que não avançam.
- Nova **auditoria de layout** (`scenes/tests/layout_audit.tscn`): nenhuma tela pode passar da largura em nenhum tamanho de texto (90%, 100% e 130%).

### Bugs corrigidos
- **Sair da partida no meio**: dava para trocar de aba com o jogo rolando. A partida ficava aberta "pela metade", o dia não avançava e, ao voltar, a decisão pendente era **pulada**. Agora, tocar outra aba durante a partida ao vivo abre uma **pausa** (continuar ou simular o resto), e uma decisão ou intervalo pendente é mostrado de novo se a tela for remontada (`MatchEngine.pending`).
- **Camada presa na frente do jogo**: sair da tela durante a abertura estilo TV ou o replay dos melhores momentos deixava a camada no overlay para sempre. Agora essas camadas somem junto com a tela, e o FECHAR do replay fecha na hora.
- **Tamanho da interface 115% e 130% cortava tudo à direita**: a opção ampliava a tela inteira e a largura útil caía de 720 para 553 px (dinheiro, aba MAIS e conteúdo cortados). Virou **Tamanho do texto**: só a fonte muda e o layout mantém a largura. Botões "chip" com texto longo agora quebram linha, e títulos grandes de cabeçalho encolhem para caber. O tema da interface é recriado quando o tamanho muda (antes ficava em cache).
- **Conquistas sobrepostas**: várias conquistas ao mesmo tempo (ex.: estreia) apareciam uma em cima da outra. Agora entram em fila, uma de cada vez.
- **Treino animado**: se a tela mudasse durante a animação, o resultado tentava atualizar uma tela já fechada (erro). Agora o resultado aparece mesmo assim, sem erro.
- **Save à prova de número inválido**: valores NaN ou infinito viravam JSON inválido e o save falhava. Agora são trocados por 0 antes de gravar, e o campo é registrado (`SaveManager.bad_numbers`). Custo: cerca de 1,3 ms por save.

### Visual
- **Cards do jogador redesenhados** (`tools_gen_cards.py`):
  - formato de escudo com entalhe no topo;
  - metal escovado com faixa de brilho e raios sutis atrás do retrato;
  - moldura dupla;
  - painel de vidro fosco atrás dos atributos (leitura fácil), divisórias na coluna da esquerda e faixa da categoria;
  - elite em preto e vermelho com detalhes dourados e brilho na borda;
  - o retrato agora tem as bordas esfumadas e se funde ao card; o verso ganhou um painel único para os números.
- **Minicampo**: os jogadores ganharam um brilho que dá volume. No treino animado, os companheiros vestem a camisa do clube e os marcadores usam colete laranja.

### Novidade
- **Velocidade da partida** (Configurações): Normal, Rápida (1,6x) e Turbo (2,5x) para a narração e o jogo corrido.

### Testes
- `test_runner`: 168/168, com testes novos para a pausa durante a partida, a decisão pendente que volta, a fila de conquistas e o tamanho do texto.
- Robô de exploração, depois das correções: 5.000 passos (4.665 toques, 4 temporadas, as 19 telas visitadas) e 3.000 passos (3 temporadas), sem nenhum erro de script e sem problemas.
- Auditoria pesada, rodando sozinha: 10 carreiras, 23.110 dias, 3.824 partidas, 0 problemas.
- Auditorias de layout (90%, 100% e 130%), toque e navegação: 0 falhas.
- Observação: cada teste usa o seu próprio espaço de save (robô no 1, layout no 2, os demais no 3), porque testes rodando ao mesmo tempo no mesmo espaço se atrapalhavam.

---

## 28. Versão 13.1 (partidas variadas, pênalti, quase-gols e correção derrota/empate)

### Bug grave corrigido
- **Toda derrota aparecia como "EMPATE"**: ao terminar a partida, o código guardava o dia na chave `d`, que é o indicador de empate. Com isso, a faixa de resultado, o fim de jogo, a manchete do jornal e a coletiva mostravam "empate" em toda derrota. O dia agora vai em `day`, e o resultado é calculado pelo placar (`_rk`), o que conserta também os saves antigos. Os resultados de liga e copa já eram gravados certos; o erro estava só na tela.

### Partidas muito mais variadas
- **21 lances por posição** (eram 9): 48 situações novas para atacante, meia, volante e zagueiro (pivô, rebote, impedimento no limite, escanteio, linha alta, transição, último homem, barreira e outras).
- **Sem repetição entre partidas**: os lances usados ficam guardados por posição (`s.dec_seen`) e não voltam nas próximas partidas enquanto houver opção (teste: 3 partidas seguidas, 18 lances diferentes).
- **Situações especiais**:
  - **pênalti** (mais comum para atacantes e meias, e para o capitão): cena própria no minicampo (bola na marca, goleiro na linha, todos fora da área, goleiro escolhendo um canto) e chance própria, de cerca de 77% para um bom batedor, nunca acima de 88%;
  - **perdendo na reta final**: o lance vira abafa (pressão total);
  - **vencendo na reta final**: segurar o resultado;
  - **gramado encharcado** em dias de chuva;
  - **duelo direto com o rival**.
- **Narração mais viva**:
  - 2 ou 3 frases de ambientação por jogo, tiradas de 16 gerais mais frases de torcida em casa ou fora;
  - **quase-gols dos dois lados** (trave, milagre do goleiro), em quantidade proporcional à força dos times. Eles aparecem no campo ao vivo (bola na trave ou nas mãos do goleiro), mexem na barra de pressão e têm ícones na narração;
  - gols e quase-gols narrados nunca brigam pela mesma bola no campo.
- **Pré-jogo**: raio-x do adversário na tabela (posição, pontos, campanha, gols) e o aviso **CONFRONTO DIRETO** quando os times estão colados na tabela.

### Testes
- `test_runner`: 174/174, com testes novos para os 21 lances, as 3 partidas sem repetição, as situações especiais, a chance do pênalti, o abafa na reta final e o resultado certo no fim de jogo.
- Auditoria pesada: 10 carreiras, 3.851 partidas, 0 problemas (artilheiro com média perto de 1 gol por jogo).
- Robô: 3.000 passos (3 temporadas), 0 problemas.
- Auditorias de layout, toque e navegação: 0 falhas.

---

## 29. Versão 14.0 (VIDA: namoro, família, patrimônio, Central Oficial, faixas e evolução)

### Sprites novos (`tools/extract_life_sprites.py`)
- Recortados das folhas enviadas, sem os nomes escritos (o jogo escreve com a própria fonte), com transparência, em WebP:
  - `assets/girls/<id>/`: 12 personagens com busto, retrato de card e as expressões normal, feliz, apaixonada e brava (a Vitória também tem ciumenta e triste);
  - `assets/life/`: etapas do relacionamento, filhos por idade e sexo, 5 imóveis, 5 carros e 4 motos, investimentos, estilos de vida e 28 ícones gerais;
  - `assets/fx/faixas/`: 26 faixas de partida (GOL!, ASSISTÊNCIA!, DESARME!, DRIBLE!, PÊNALTI!, CARTÃO AMARELO/VERMELHO!, INTERVALO!, FIM DE JOGO! e outras).
- A folha com fundo xadrez desenhado foi recortada preenchendo o fundo a partir das bordas.
- Na folha original, o 4º filho está rotulado "FILHA (JOVEM)", mas é um rapaz; no jogo ele é o filho jovem.

### Namoro (`scripts/career/love.gd`, `data/life/girls.json`, `data/life/talks.json`)
- **Personagens:** 12, com idade compatível, profissão, personalidade, programas e presentes preferidos, ciúmes, vontade de ter filhos e aniversário.
- **Abre aos 18 anos:** antes disso, a tela explica que o foco é a base.
- **Etapas:** Conhecidos → Amizade → Interesse → (pedido) Namoro → Relacionamento sério → Compromisso profundo → Noivado → Casamento.
  - Nada avança sozinho: sem pedido, o relacionamento para em 74.
- **Conversas:** 16, com escolhas cujo efeito muda conforme a personalidade (a mesma resposta agrada uma e irrita outra). Uma conversa por dia, e uma mensagem dela por semana para responder.
- **Encontros:** 8 programas, só em dia de folga; dá para marcar para a próxima folga (aparece no calendário).
  - O que ela gosta conta mais que o preço.
  - Furar um encontro marcado tem consequência.
- **Presentes:** 4; repetidos perdem efeito.
- **Pedidos:** namoro (pode pedir mais tempo), noivado (anel de 3 níveis) e casamento planejado (4 tamanhos), com data numa folga do calendário.
- **Estados do casal:** HARMONIA, ATENÇÃO, TENSÃO, CRISE e RECONCILIAÇÃO, calculados a partir do humor e da confiança dela.
  - Semanas sem atenção pesam.
  - Três semanas de crise terminam um namoro ou noivado (o casamento atravessa a crise).
  - Dá para tentar reconciliação.
- **Conflitos vindos da carreira:**
  - treino extra no dia do almoço com ela;
  - foto com fã;
  - viagem na folga;
  - jantar com os sogros;
  - aniversário esquecido;
  - mudança de país (ela vai junto, namoro à distância ou término).
- **Compatibilidade:** o par atual continua em `life.rel/gf/love`, então eventos e telas antigas continuam funcionando.

### Família, imóveis, garagem e investimentos (`scripts/career/vida.gd`, `data/life/life.json`)
- **Família:**
  - filhos nascem depois de uma decisão do casal (a gravidez dura semanas no calendário) e crescem a cada temporada (bebê, criança, adolescente, jovem);
  - cada filho tem personalidade, interesse, relação com você, educação e escola (pública, particular ou internacional);
  - harmonia familiar e árvore genealógica;
  - ações com a família, uma por dia.
- **Imóveis:**
  - 5 opções, de casa simples a mansão, com compra à vista ou financiada (entrada mínima de 20%, só para profissionais, parcela de até 45% da renda, juros semanais e quitação antecipada);
  - manutenção semanal e valor de mercado que oscila (pode cair);
  - venda com taxas;
  - o conforto da casa ajuda a recuperar energia.
- **Garagem:** 5 carros e 4 motos com marcas fictícias, manutenção e seguro, desvalorização, prestígio (rende popularidade), veículo principal e vagas.
- **Investimentos:**
  - poupança, fundos, fundos imobiliários, ações, negócios e reserva de emergência (que cobre a conta no vermelho);
  - retornos com risco real (podem perder);
  - perfil de investidor e gráfico do patrimônio.
- **Finanças:**
  - patrimônio líquido;
  - fluxo da semana, item por item;
  - estilo de vida (econômico, confortável, luxuoso, exagerado), que muda gastos, felicidade e popularidade;
  - serviços pessoais.
- **Despesas sem dobra:** aluguel, empresário e serviços continuam no fechamento antigo; casa, carro, família e estilo de vida ficaram no novo.

### Tela VIDA (`scripts/ui/screens/life_screen.gd`)
- **Uma tela, seis abas:** Relações, Família, Imóveis, Garagem, Investir e Finanças, trocando o conteúdo no mesmo container.
- **Uma fonte só:** a tela antiga de Finanças passou a abrir a aba Finanças da VIDA.
- **Integração:**
  - notificações da vida (no máximo 3, por prioridade);
  - calendário marcando encontro, casamento e aniversário;
  - folga com encontro (escolha do programa), "conhecer pessoas" e dia com a família;
  - retrato da parceira nos eventos;
  - casamento e nascimento com destaque e confete.

### Central Oficial HUGO GAME STUDIO (`scripts/core/studio.gd`, `data/studio/news.json`)
- Novidades por categoria (atualização, notícia, novo conteúdo, correção, evento, comunicado), com lido e não lido, "marcar todas como lidas" e leitura completa.
- O selo do MAIS mostra quantas novidades há.
- Acesso pelo MAIS e também pelo menu principal (não depende da carreira).
- Dados locais, sem fingir servidor; a estrutura já aceita notícias remotas no futuro.
- **Comunidade oficial:** o link fica numa constante só (`Studio.COMMUNITY_URL`). O botão abre o WhatsApp ou o navegador; se não conseguir, mostra o link para copiar.

### Partida e evolução
- **Faixas de efeito, só nos lances que importam:** início, intervalo, retorno, fim, gol, assistência, desarme, drible, cartões, pênalti, grande defesa e substituição.
- **Tela EVOLUÇÃO!:** quando o OVR sobe, mostra o OVR antigo → novo animado, os atributos que subiram, a barra e confete.
  - Não interrompe partida.
  - Na tela do jogador, vira só um "+1 OVR".

### Correções
- **Arredondamento ao salvar:** a normalização usava tolerância relativa e arredondava números grandes (ex.: dinheiro 807884,6 virava 807885). Agora só converte inteiros de verdade.
- **Janelas que fecham sozinhas** (nível, card evoluiu, evolução): o fechamento automático não falha mais se o jogador já tocou para fechar.

### Saves antigos
- A namorada antiga vira uma das personagens (pelo nome; se não bater, mantém o nome antigo).
- Abaixo dos 18 anos, o romance vira amizade, sem punição.
- Apartamento, casa e carro antigos viram imóvel e veículo de verdade. Nada é apagado.

### Testes
- `test_runner`: 205/205, com 31 novos para a vida pessoal:
  - sprites, idade mínima, contato sem namoro automático, limite de 74 sem pedido, conversa por personalidade, pedido de namoro;
  - presentes repetidos e falta de saldo, crise que termina o namoro, reconciliação, noivado, casamento no calendário;
  - planejamento familiar, nascimento, filhos crescendo;
  - imóvel sem saldo, financiamento, parcela semanal, quitação;
  - capacidade da garagem, desvalorização, investimentos que sobem e caem, perfil, patrimônio, fluxo, estilo de vida;
  - persistência no save e migração de save antigo.
- Auditoria pesada (sozinha): 10 carreiras, 23.110 dias, 0 problemas.
- Auditoria de layout (VIDA com todas as abas cheias e a Central, em 90%, 100% e 130%), toque e navegação: 0 falhas.

## 30. Versão 14.1 (vida no INÍCIO, aposentadoria, legado fora de campo)

### Cartão SUA VIDA no INÍCIO (`scripts/ui/screens/home_screen.gd`)
- Fica logo abaixo de COMO VOCÊ ESTÁ e resume a vida pessoal sem precisar abrir a VIDA:
  - quem está ao seu lado (retrato com a expressão do momento), etapa e estado do casal;
  - mensagem dela esperando resposta (abre direto a aba Relações);
  - encontro marcado, aniversário próximo, harmonia familiar, filhos e gravidez;
  - patrimônio, felicidade e estresse.
- O botão ABRIR VIDA leva à aba certa (Relações ou Família).

### Aposentadoria e depois dos gramados (`scripts/career/vida.gd`)
- `retirement_plan(s)`: custo da vida por semana (sem o salário), renda passiva estimada dos investimentos e anos de autonomia (15 semanas por ano de jogo).
  - Status: Aposentadoria garantida, Tranquila (30+ anos), Atenção (10+) ou Arriscada.
  - Acima de 60 anos de autonomia, a tela mostra "A VIDA TODA".
- `post_paths(s)` / `choose_path(s, id)`: cinco caminhos depois de parar, alguns com requisito:
  - treinador (legado de Grande Craque ou reputação 60);
  - comentarista (popularidade 45);
  - empresário (patrimônio de € 1 milhão);
  - embaixador do clube (5 títulos ou ter sido capitão);
  - vida em família (sempre).
  - A escolha fica em `legacy.path` e vira notícia.
- Em Finanças, o cartão PLANEJAMENTO DE APOSENTADORIA aparece a partir dos 27 anos.
- Na tela de legado, as seções LEGADO FORA DE CAMPO (parceira, filhos, patrimônio e renda) e DEPOIS DOS GRAMADOS.

### Regras do casamento (`scripts/career/love.gd`)
- `breakup()` não faz nada com o casal casado: eventos e crises afetam humor, felicidade e família, mas não separam.
- `move_choice()` respeita as mesmas opções da tela: uma escolha indisponível (terminar estando casado, levar junto sem relação forte) vira namoro à distância.
- O teste de estresse confere em todas as carreiras que ninguém deixa de estar casado.

### Visual e dicas
- Retratos do pai e da mãe (`assets/life/pai.webp`, `mae.webp`) na lista da família e na árvore genealógica, no lugar da foto da casa.
- Dicas do Hugo reescritas para VIDA, Relacionamento, Família, Imóveis e Finanças, e novas para Garagem, Investimentos, Aposentadoria e Central Oficial.
  - Cada aba da VIDA mostra a sua dica na primeira visita (`main.hugo_once`).
- Central Oficial: notícia da versão 14.1.

### Correções encontradas pelo robô
- **Central Oficial:** títulos longos de notícia (ex.: "CORREÇÃO: DERROTA APARECIA COMO EMPATE") usavam a fonte de destaque sem quebra de linha e alargavam a tela em até 199 px, cortando o texto e o botão VOLTAR PARA AS NOVIDADES. O título agora quebra linha.
- **CLUBE com texto em 130%:** o selo "COPA NACIONAL: vivo · próxima fase Quartas de final" não quebrava linha (672 px) e empurrava a tela inteira 12–60 px para fora da borda, cortando a lista do elenco e o botão FINANÇAS (aparecia a partir da 3ª temporada, com as copas vivas).
  - Correção no componente `UI.badge`: selos curtos continuam compactos; com mais de 22 letras, o selo ocupa a largura disponível e quebra linha.
  - A auditoria de layout agora monta esse cenário (copa nacional e continental vivas).
- **Auditoria de toque:** considerava "visível" um botão escondido atrás da barra de navegação inferior e começava o arrasto em cima da barra (falha falsa nas Configurações com texto em 130%). Agora só usa botões dentro da área rolável.
- **Auditoria de layout cega:** o contêiner de telas (`host`) recorta tudo (para a transição deslizante), e a auditoria tratava qualquer conteúdo dentro de um pai que recorta como "recortado de propósito" — ou seja, nunca acusava estouro dentro das telas.
  - Agora só valem recortes intencionais dentro da própria tela; a rolagem vertical não conta.
  - A auditoria também abre a tela de legado e cada notícia da Central.
  - Conferido: com a correção do título desfeita, ela acusa as 3 notícias; com a correção, 0 falhas.

### Testes
- `test_runner`: +9 verificações:
  - casamento não termina por crise nem por mudança de clube;
  - plano de aposentadoria (menos dinheiro = menos anos);
  - caminhos bloqueados não podem ser escolhidos e a escolha fica salva;
  - retratos dos pais e dicas novas existem.

## 31. Versão 15.0 (motion design: shaders, transições de transmissão e comemorações)

### Módulo novo `scripts/ui/motion.gd` (classe `Motion`)
- **8 shaders de tela** (o projeto tinha um só):
  - `shine_box`: faixa de luz que atravessa um painel, com máscara de cantos arredondados;
  - `shine_tex`: brilho direto numa imagem (logo, escudo), respeitando a transparência;
  - `rays`: raios de luz girando;
  - `speedlines`: linhas de velocidade saindo do centro;
  - `stinger`: transição com faixas da marca na diagonal;
  - `beams`: refletores de estádio no fundo;
  - `foil`: reflexo holográfico de card;
  - `vignette`: borda pulsando em momentos de tensão.
- **Funções:** `shine`, `shine_tex`, `shine_once`, `foil`, `rays`, `speedlines`, `tension`, `ring` (onda de impacto), `flare` (clarão de lente), `burst` (estrelas), `stinger`, `stadium_beams`, `cascade`, `glow_pulse`, `flip` (placar que vira) e `lower_third` (tarja de lance).
- **Baixo consumo:** o projeto só redesenha quando algo muda (`low_processor_mode`). Por isso:
  - cada efeito de shader leva um "relógio" (`Ticker`/`FxRect`) que pede redesenho enquanto ele existe;
  - efeitos de um tiro somem sozinhos;
  - decoração em loop (brilho periódico, refletores, holográfico) só roda com as luzes do fundo ligadas e as animações completas.
- **Animações reduzidas** (`settings.anim = "reduced"`, nova opção em Configurações), para acessibilidade e celulares mais fracos:
  - sem tremor de tela, linhas de velocidade, cascata ou brilho em loop;
  - lampejos com 40% da força;
  - stinger vira um escurecer e clarear simples;
  - raios ficam parados.

### Partículas com textura (`assets/fx/p/`, geradas por código)
- Confete com dobra sombreada, estrela de 4 pontas, brilho suave (bokeh), faísca, anel de impacto e clarão de lente.
- Confete, faíscas e as luzes do fundo deixaram de ser quadradinhos; as estrelas e luzes somam luz (modo aditivo).

### Interface
- **Transições com direção:**
  - ir para uma aba à direita (ou abrir uma tela "filha") entra pela direita;
  - voltar entra pela esquerda (`main._nav_dir`).
- **Movimento ao montar as telas:**
  - as seções entram em cascata só na primeira montagem da tela (o `refresh` depois de uma ação não pisca);
  - as abas da VIDA também entram em cascata;
  - as barras enchem do zero na primeira montagem (`UI.intro_anim`).
- **Barra inferior e topo:**
  - o ícone da aba escolhida dá um pulo;
  - o valor ganho ou gasto sobe ao lado do saldo (com estrelas acima de € 5.000).
- **Botões, modais e avisos:**
  - o botão principal "respira" (sombra colorida pulsando): AVANÇAR, IR PARA A PARTIDA, INICIAR PARTIDA, COMEÇAR CARREIRA e o primeiro botão do menu;
  - botões dourados ganham reflexo periódico;
  - modais e avisos recebem uma passada de luz ao abrir.

### Partida (grafismo de transmissão)
- **INICIAR PARTIDA:** stinger cobre a tela e a partida abre por baixo dele.
- **Abertura:** raios atrás do VS, clarão, onda de impacto, linhas de velocidade e escudos com brilho.
- **Placar:** vira número a número, na cor de quem marcou.
- **Gol:** linhas de velocidade, onda no placar, confete nas cores do clube e tarja "GOL · min".
- **Gol sofrido:** tarja vermelha com o escudo do adversário.
- **Tarjas dos seus lances:** cartões, drible e desarme.
  - A tarja fica na altura do campo, para não cobrir o resultado do lance.
  - Uma tarja nova substitui a anterior.
  - No fim do jogo, as tarjas saem de cena.
- **Tensão:** pênalti e último lance com a borda da tela pulsando.
- **Vitória:** estrelas douradas.

### Comemorações
- A faixa grande (GOOOL!, VITÓRIA...) ganha raios girando e uma passada de luz.
- Nível, card que evoluiu e evolução ganham raios de shader.
- Nível, card e conquista ganham onda de impacto, clarão e estrelas.
- O card que evolui ganha reflexo holográfico.

### Testes
- **`test_runner`, +10 verificações:**
  - configuração de animações;
  - os 8 shaders;
  - direção das transições;
  - o stinger bloqueia toques e troca a tela no meio da passagem;
  - os efeitos de um tiro somem sozinhos;
  - a tarja nova substitui a anterior;
  - o modo reduzido;
  - as barras enchem só na primeira montagem.
- **`motion_lab` (cena nova):** dispara e fotografa cada efeito em `user://motionlab`, confere que tudo some sozinho e que o modo reduzido funciona. Erros de compilação de shader aparecem como "SHADER ERROR" na saída.

### Correção encontrada pelo robô durante a 15.0
- **Partida por baixo de outra tela:** com o stinger, a partida passou a começar cerca de 0,3 s depois do toque em INICIAR PARTIDA. Se a tela mudasse nesse intervalo (o robô dispara botões direto; no celular, o botão Voltar), a partida abria por baixo da outra tela.
  - Agora, no meio do stinger, a partida só começa se a tela da partida ainda for a atual.
  - O botão Voltar fica bloqueado durante o stinger.
  - O callback do stinger usa referência fraca à tela: se a tela foi liberada antes do meio da passagem, ele não faz nada. Antes, isso dava erro de script e deixava a flag de início presa, e a partida daquele dia não começava mais.
- **Robô, detecção de vazamento:** em vez de contar camadas no overlay (efeitos passageiros novos davam alarme falso), agora acusa um nó que fica no overlay por 80 passos seguidos.
- **Tela torta depois de um tremor:** `FX.shake` guardava a posição "de descanso" no momento em que começava. Se o tremor começasse enquanto a tela ainda deslizava para entrar, a tela ficava deslocada (o robô viu a PARTIDA 32 px para a esquerda).
  - Agora uma tela inteira sempre descansa em (0, 0).
  - `main.go` também recoloca a tela no lugar ao fim da transição.
- **Gol:** a tarja "GOL · min" entrava junto com a faixa GOOOL! e as duas se sobrepunham no meio da tela. Agora a tarja entra 1,35 s depois, quando a faixa sai, e só se a partida ainda estiver em andamento.

## 32. Versão 15.1 (som: trilhas, torcida e efeitos novos)

### `tools/compose_audio.py` (tudo sintetizado por código, sem amostras de terceiros)
- **Motor de síntese:**
  - bateria: bumbo, caixa, palma, chimbal, prato e tons;
  - percussão de samba: surdo, tamborim, agogô e ganzá;
  - baixo, pad e metais com filtro que abre e fecha;
  - pluck/cavaquinho, piano elétrico FM, sino FM, lead com vibrato e cordas;
  - reverb por convolução e "sidechain" (a mixagem abaixa no bumbo).
- **5 trilhas (OGG Vorbis estéreo 44,1 kHz, 60–74 s, de ~0,9 a 1,1 MB):**

  | Trilha | Estilo | Tom e andamento | Estrutura |
  |---|---|---|---|
  | `menu` | hino épico | lá menor, 118 BPM | introdução de cordas, verso e refrão com metais dobrando a melodia |
  | `carreira` | pop | ré maior, 104 BPM | riff e sino |
  | `partida` | tensão | mi menor, 128 BPM | ostinato de baixo, metais em staccato, sino na subida |
  | `conversa` | lo-fi | fá maior, 84 BPM | sétimas no piano elétrico e chiado de vinil |
  | `festa` | samba | sol maior, 124 BPM | bateria de escola, cavaquinho e metais |

- **Loop perfeito:** a cauda do reverb e das notas é somada de volta ao começo. Medido: emenda sem salto, exceto o próprio bumbo do compasso 1.
- **Torcida (`ambient/torcida.ogg`, 40 s):**
  - murmúrio com ondas;
  - três trechos de palmas ritmadas (14 pessoas fora de tempo);
  - dois cantos de coro em vogais.
- **21 efeitos (WAV mono 44,1 kHz):**
  - os 10 antigos refeitos;
  - 11 novos: `stinger`, `flip`, `cash`, `ooh`, `net`, `fanfare`, `heartbeat`, `shutter`, `message`, `impact`, `sparkle`.
- **Qualidade:**
  - o ataque do bumbo foi suavizado;
  - toda nota termina com micro-fade, sem corte seco;
  - nada satura (0% de amostras acima de 0,98).

### `AudioManager`
- Música e ambiente aceitam OGG (com `loop = true`) e WAV como reserva. Os WAV antigos de música foram removidos (APK mais leve).
- 8 canais de efeito.
- Clique, página, virada, câmera, rede e moeda variam o tom em ±5%.

### Onde os sons novos tocam
- **Transições e placar:**
  - stinger de transmissão → `stinger`;
  - placar virando → `flip`.
- **Partida:**
  - quase-gol → `ooh` da torcida;
  - gol → `net` (rede) além da explosão;
  - pênalti e último lance → `heartbeat`;
  - vitória → 5 flashes de fotógrafo (clarão de lente + `shutter`).
- **Comemorações:**
  - faixa grande (GOOOL!, VITÓRIA...) → `impact`;
  - conquista → `fanfare`;
  - card que evolui → `sparkle`.
- **Vida:**
  - dinheiro recebido a partir de € 1.000 → `cash`;
  - mensagem nova dela → `message` (uma vez por mensagem, não a cada redesenho do INÍCIO).

### Testes
- **`test_runner`, +4 verificações:**
  - os 21 efeitos carregam;
  - as 5 trilhas são OGG com loop e 55 s ou mais;
  - a torcida tem 40 s;
  - volume zero silencia o barramento (e volta).
- O teste das barras deixou de depender da opção de animações salva (o robô às vezes deixa "Reduzidas").

## 33. Versão 15.2 (níveis de dificuldade calibrados)

### Diagnóstico
- No teste de estresse (10 carreiras completas, **jogadas escolhidas ao acaso**), toda carreira terminava parecida:
  - aposentadoria aos 38;
  - OVR entre 86 e 93;
  - 9 de 10 como Lenda Mundial ou Ídolo Eterno;
  - atacante com 1,06–1,11 gol por jogo; zagueiro com 0,17.
- Faltavam desafio e variedade.

### `scripts/career/difficulty.gd` (classe `Difficulty`)

| Chave | O que ajusta | Fácil | Normal | Difícil | Lenda |
|---|---|---|---|---|---|
| `shot` | multiplicador de chance de gol no chute (era 0,5 fixo) | 0,50 | 0,30 | 0,22 | 0,17 |
| `cap` | teto de qualquer jogada | 0,94 | 0,90 | 0,86 | 0,82 |
| `drib` | drible certo que vira gol | 0,16 | 0,09 | 0,07 | 0,05 |
| `opp` | força extra dos adversários (menos na seleção) | +0 | +2 | +4 | +6 |
| `train` | ganho no treino individual | ×1,00 | ×0,85 | ×0,75 | ×0,65 |
| `aging` | atributos perdidos por temporada a partir dos 31 | +0 | +2 | +3 | +4 |
| `inj` | risco de lesão (jogo e treino) | ×1,00 | ×1,15 | ×1,30 | ×1,50 |
| `legacy` | pontuação de legado | ×1,00 | ×1,00 | ×1,10 | ×1,20 |

- **Aplicada em:**
  - `MatchEngine.prob` (teto e chute), drible-gol, força do adversário e lesão em partida;
  - `TrainingSys.gain_chance` e `injury_chance`;
  - `PlayerLogic.develop` (envelhecimento);
  - `LegacySys.score`.
- **Escolha e troca:**
  - escolhida na criação do jogador (padrão Normal, com a dica do Hugo);
  - trocada em Configurações › DIFICULDADE DA CARREIRA, com confirmação; a troca fica em `diff_hist` e aparece no legado.
- **Migração:** save sem `diff` vira **Fácil**, idêntico ao equilíbrio anterior (confirmado: a simulação no Fácil reproduz exatamente os números da 15.1).

### Calibração (estresse jogando ao acaso, 10 carreiras por nível)

| Nível | Atacante | Meia | Volante | Zagueiro | Legado |
|---|---|---|---|---|---|
| Fácil | 1,08 | 0,62 | 0,20 | 0,18 | 4 Lendas, 5 Ídolos, 1 Grande Craque |
| Normal | 0,71 | 0,41 | 0,14 | 0,12 | 5 Ídolos, 5 Grandes Craques |
| Difícil | 0,57 | 0,34 | 0,15 | 0,12 | 6 Ídolos, 4 Grandes Craques |
| Lenda | 0,45 | 0,29 | 0,12 | 0,09 | 3 Ídolos, 7 Grandes Craques (títulos de 2 a 15) |

Os números de ataque a zagueiro são gols por jogo. Quem escolhe bem as jogadas faz mais.

### Testes e correções
- **`stress.gd`:**
  - recebe `-- <dificuldade> <slot>` e imprime posição, gols por jogo e a distribuição de legado;
  - antes recarregava sempre o slot 3: com várias simulações em paralelo, uma carregava o save da outra (alarme falso de "save divergente").
- **Educação dos filhos:** arredondada a 0,01 a cada atualização, para não acumular resíduo de ponto flutuante entre salvar e carregar.
- **`test_runner`, +6 verificações:**
  - carreira nova começa no Normal;
  - save antigo vira Fácil;
  - a chance de gol da mesma jogada cai a cada nível (0,47 → 0,27 → 0,19 → 0,14);
  - o legado vale mais na Lenda;
  - a troca de nível fica registrada;
  - o treino rende menos na Lenda.
- **Partida, botão CONTINUAR antigo:** se a tela da partida fosse reconstruída entre o botão aparecer e o toque, `_step` limpava uma área de ações que já não existia (erro de script achado pelo robô).
  - Agora a tela se remonta e reexibe o lance pendente.
  - Um segundo toque durante o avanço é ignorado.
- **Robô mais humano:** depois de 80 ações sem o dia andar, ele tende a voltar ao INÍCIO. O alarme de 160 ações ficou só para bloqueio de verdade; antes disparava quando ele passeava pelo Guia do Hugo e pelo CLUBE.

## 34. Versão 15.3 (partidas muito mais variadas)

### Por quê
- Uma carreira tem cerca de 380 partidas, com várias decisões em cada.
- O banco tinha 21 situações por posição, 16 frases de narração, 4 quase-gols de cada lado e **um único** "último lance": o jogador revia os mesmos lances dezenas de vezes.

### `tools/content_v153.py` (acrescenta sem duplicar; pode rodar de novo)

| Banco | Antes | Agora |
|---|---|---|
| Decisões por posição (Atacante, Meia, Volante, Zagueiro) | 21 | 40 (+76 situações) |
| Narração de clima | 16 | 40 |
| Ambiente de casa | 3 | 8 |
| Ambiente de fora | 3 | 8 |
| Quase-gols a favor | 4 | 12 |
| Quase-gols contra | 4 | 12 |
| Último lance | 1 | 5 |
| Pênalti | 1 | 3 |
| Abafa (perdendo no fim) | 2 | 4 |
| Segurar o placar (ganhando no fim) | 2 | 4 |
| Chuva | 1 | 3 |
| Rival | 1 | 3 |
| Comentários bons nas redes | 4 | 10 |
| Comentários ruins nas redes | 3 | 9 |

- **Situações novas:** escanteio (atacando e defendendo), falta frontal e lateral, cabeceio, rebote, pivô de costas, lançamento nas costas, pressão na saída de bola, tabela, um contra um, contra-ataque 3×2, transição defensiva, linha de impedimento, barreira, bola parada ofensiva do zagueiro.
- **Opções** seguem as faixas de chance existentes:
  - chute 0,08–0,36;
  - drible 0,28–0,42;
  - passe 0,42–0,62;
  - defesa 0,40–0,60;
  - segurar 0,76–0,88.
- **Variedade:** o motor já evita repetir lances recentes (`dec_seen`), então o banco maior entra direto na rotação.

### Motor
- `last_play` passou a ser uma lista: o último lance é sorteado. O formato antigo (uma jogada só) continua aceito.

### Testes
- **`test_runner`, +5 verificações:**
  - 40 situações por posição;
  - tamanhos mínimos da narração e dos quase-gols;
  - 5 últimos lances;
  - toda opção com tipo, atributo e chance válidos;
  - o último lance varia de jogo para jogo (5 diferentes em 40 jogos de copa).

## 35. Versão 15.4 (coletivas por contexto, eventos e conversas novas)

### Coletiva de imprensa
- **Antes:** sempre as mesmas 2 perguntas e as mesmas 4 respostas, no pré-jogo e no pós-jogo, a carreira inteira.
- **Agora:** `events.press_sets` com 28 conjuntos (`tools/content_v154.py` + 6 genéricos acrescentados depois que o teste de variedade apontou pouca variação).
  - Cada conjunto tem `ctx`, pergunta e 4 respostas no formato antigo (`fx`/`res`).
  - O momento é uma destas etiquetas: `pre`, `vitoria`, `empate`, `derrota`.
  - A situação é opcional:
    - `gol`: você marcou na última partida;
    - `rival`: o último adversário (ou o próximo da liga, no pré-jogo) é o time do rival;
    - `boato`: há propostas;
    - `ma_fase`: média das 3 últimas notas abaixo de 6;
    - `lider`: 1º lugar a partir da 3ª rodada.
- **`EventSys.press_tags` / `press_set`:**
  - quando há situação especial, ela aparece em 60% dos dias;
  - a escolha é estável no mesmo dia, então a pergunta da tela e a resposta aplicada são do mesmo conjunto;
  - sem conjuntos, cai no formato antigo.
- `press_answer(s, i, res)`; as duas telas (dia de coletiva e pós-jogo) usam `press_set`.

### Eventos da carreira (`events.random`, de 29 para 49)
- **Novos:** visita à base, podcast, companheiro lesionado, chuteira com o seu nome, treino extra de madrugada, polêmica de arbitragem, família no estádio, vídeo viral, conversa com o capitão, folga na praia, elogio do rival, nutricionista, festa de famoso, torcedor no hospital, clube de infância, nova função tática, rumor de seleção, jogo de fantasia, DJ do vestiário, cabeça cheia.
- Usam só as condições e os efeitos que o motor já conhece; alguns mexem em dinheiro (`money`), com registro no extrato.

### Conversas (`talks`, de 16 para 28)
- **Namoro (5):** maratona de série, foto do casal, dia ruim no trabalho dela, viagem dos sonhos, amigos dela.
- **Casamento (3):** rotina de jogos, reforma da sala, aniversário de casamento.
- **Depois da vitória e da derrota:** uma conversa para cada.
- **Contato:** 2 conversas novas.
- Efeitos por personalidade como nas antigas; textos sem emoji (a fonte não tem).

### Testes
- **`test_runner`, +4 verificações:**
  - a coletiva varia por dia e resultado (16 perguntas diferentes em 30 dias × 4 momentos);
  - a coletiva reconhece o contexto;
  - a resposta vem do mesmo conjunto mostrado;
  - 49 eventos e 28 conversas, só com efeitos válidos.

## 36. Versão 15.5 (hora de parar e jogo de despedida)

### Fim de carreira
- **Antes:** o botão ENCERRAR A CARREIRA (33+) cortava direto para o legado, e aos 38 a carreira acabava sozinha. No estresse, **toda** carreira terminava aos 38 com 23 temporadas.
- **`LegacySys.should_offer_retirement(s, rec)`** (no fim de cada temporada):
  - a partir dos 34, se o OVR caiu na temporada;
  - a partir dos 36, sempre.
  - O resultado fica em `s.retire_offer`, e a cerimônia da temporada mostra **HORA DE PARAR?** com duas opções: FAZER O JOGO DE DESPEDIDA ou JOGAR MAIS UMA TEMPORADA.
- **Aos 38:** `retire` + `legacy.needs_farewell`. O painel do dia e a cerimônia mostram JOGO DE DESPEDIDA antes do legado.
- **`Farewell.play(main, s, done)`** (`scripts/ui/farewell.gd`): sequência no estádio, com refletores, raios, stinger, confete e flashes:
  1. entrada (torcida proporcional à popularidade);
  2. família em campo (parceira e filhos, ou os pais na tribuna);
  3. homenagem do técnico (fala conforme o nível de legado);
  4. mensagem do rival (ou do capitão);
  5. o último pênalti da carreira: canto 85%, cavadinha 70%, meio 80%, ou deixar o garoto da base bater;
  6. o estádio canta o seu nome, e a camisa é aposentada se o legado for Ídolo Eterno ou Lenda Mundial;
  7. OBRIGADO.
- **Registro:**
  - `LegacySys.finish_farewell` grava `legacy.farewell` (placar, gol, camisa) e duas notícias;
  - a tela de legado mostra o placar da despedida e o selo da camisa aposentada.

### Correção de interface encontrada na captura
- O selo longo "CAMISA X APOSENTADA PELO …" ficou com uma letra por linha: um selo que quebra linha, dentro de um contêiner que encolhe, tem largura quase zero.
  - Correção no componente: selo longo com largura mínima de 240 px.
  - A **auditoria de layout** ganhou a checagem "texto em coluna" (rótulo que quebra linha, com 8+ letras e menos de 48 px de largura) e monta um legado com despedida. Conferido: com o defeito de volta, ela acusa nas 3 escalas.

### Testes
- **`test_runner`, +8 verificações:**
  - a pergunta não aparece aos 33;
  - aos 34, só com queda de OVR;
  - aos 36, sempre;
  - a despedida completa é jogada tocando cada passo;
  - a carreira encerrada fica no legado;
  - o ídolo tem a camisa aposentada;
  - a despedida vira notícia;
  - a camada some no fim.
- **`stress.gd`:** aceita a despedida em 35% das ofertas, para medir carreiras de duração variada.

## 37. Versão 16.0 (jogabilidade: jogadas com estratégia)

### Diagnóstico: `scripts/tests/policy_sim.gd` (ferramenta nova)
- **Como mede:** joga N partidas com o mesmo jogador (atributos 74, Normal) usando 4 estilos de decisão:
  - aleatório;
  - "seguro" (sempre a maior chance);
  - "sempre passa";
  - "esperto" (chance × valor do lance).
- **Uso:** `godot --headless --path . res://scenes/tests/policy_sim.tscn -- 800 Meia`.
- **Cuidado:** a partida é sorteada a partir de temporada + dia. Sem variar o dia, todas as partidas saem iguais (a primeira medição deu números falsos por isso).
- **v15.5, 800 partidas:** "esperto" e "sempre passa" davam o **mesmo** resultado; o atacante tinha 0,17 gol e 1,03 assistência por jogo.
  - Causa: na 15.2 o chute ficou mais difícil por dificuldade, mas a assistência continuou em 18% fixo.
  - Resultado: passar era a melhor jogada em quase todo lance (estratégia dominante).

### Mecânicas novas (`MatchEngine`)
- **Assistência por dificuldade** (`Difficulty.assist`): Fácil 0,18 · Normal 0,09 · Difícil 0,07 · Lenda 0,055.
- **Ajustes aplicados depois do teto da dificuldade** (antes, numa jogada já no teto, não mudavam nada):

  | Mecânica | Efeito | Regra |
  |---|---|---|
  | Ritmo (`rhythm`, −2..3) | +3% por nível | acerto +1; erro esfria (vai a ≤0 e −1) |
  | Ponto fraco (`weak`) | +8% num tipo de jogada | sorteado por jogo, conforme a posição |
  | Defesa já leu (`_reps`) | −6% por repetição | mesmo tipo de jogada nas 2 últimas |

  - O ponto fraco aparece na narração ("Olheiros: …") e nas opções (etiqueta PONTO FRACO); a repetição aparece como DEFESA JÁ LEU.
  - O zagueiro não sorteia "chute" como ponto fraco (os gols dele tinham subido para 0,23 por jogo).
- **Fôlego dentro da partida** (`fol`, começa na energia):
  - custo por lance: chute 3, drible 7, passe 2, desarme 6, segurar 1 (×1,3 no calor);
  - substitui a energia no cálculo da chance.
- **Jogada especial:**
  - cada acerto (exceto segurar) enche 34 da barra;
  - cheia, aparece como 5ª opção nos lances compatíveis com o estilo: chance do lance +18 pontos (até 92%), +12% de virar gol/assistência no drible e no passe;
  - uma por jogo.

| Estilo | Jogada especial | Tipo |
|---|---|---|
| Finalizador | Finalização de craque | chute |
| Driblador | Elástico e arrancada | drible |
| Armador | Passe de trivela no espaço | passe |
| Velocista | Arrancada fulminante | drible |
| Defensor | Desarme cirúrgico | desarme |
| Físico | Ganhar no corpo e finalizar | chute |

### Interface da partida
- Linha de estado acima das opções: RITMO (EM CHAMAS no máximo), barra de FÔLEGO e barra ESPECIAL.
- Etiquetas nas opções; a jogada especial vem dourada, pulsando e com brilho.
- Aviso "JOGADA ESPECIAL PRONTA", "EM CHAMAS!" ao chegar no ritmo máximo e estrelas ao usar a especial.
- Dica nova do Hugo `jogadas`, mostrada uma vez na primeira decisão.

### Resultado (Normal, 800 partidas)

| Posição | Estilo | Nota | Gols | Assist. |
|---|---|---|---|---|
| Atacante | aleatório | 6,84 | 0,51 | 0,14 |
| Atacante | sempre passa | 6,92 | 0,12 | 0,57 |
| Atacante | **esperto** | **7,30** | 0,81 | 0,23 |
| Meia | aleatório | 7,23 | 0,33 | 0,27 |
| Meia | sempre passa | 7,95 | 0,10 | 0,62 |
| Meia | **esperto** | **8,07** | 0,29 | 0,57 |
| Zagueiro | aleatório | 7,91 | 0,14 | 0,11 |
| Zagueiro | **esperto** | **8,13** | 0,26 | 0,27 |

- O esperto agora mistura as jogadas e supera o "sempre passa" em todas as posições.
- Jogar bem rende de +0,2 a +0,8 de nota sobre jogar ao acaso.

### Testes
- **`test_runner`, +8 verificações:**
  - repetição −12%, ritmo +9%;
  - ponto fraco;
  - fôlego baixo;
  - especial do Finalizador (0,20 → 0,38);
  - especial só em lance compatível;
  - especial uma vez por jogo;
  - fôlego gasto por lance;
  - assistência por dificuldade.
- **Dois testes antigos frágeis corrigidos:**
  - "abafa" aceitava só 2 dos 4 textos;
  - a partida ao vivo esperava a 1ª decisão por um tempo fixo; agora espera até ela aparecer.

## 38. Versão 16.1 (partida com cara de TV)

### Minicampo (`scripts/ui/pitch_view.gd`)
- **Gramado:** textura `assets/fx/pitch_grass.webp`, gerada por PIL, com o campo inteiro de y 0..2:
  - 16 faixas de corte alinhadas às listras antigas, manchas de tom, granulação e fios de grama;
  - desgaste de terra na pequena área, na marca do pênalti e no círculo central;
  - borda mais escura.
  - O jogo corrido desenha o campo inteiro e o lance desenha a metade de cima (`draw_texture_rect_region`).
  - Tom ajustado por clima/noite; as listras desenhadas à mão saíram.
- **Ambiente:**
  - nublado: 3 sombras de nuvem passando devagar;
  - noite: 4 poças de luz quente dos refletores (textura de brilho);
  - chuva e calor: véu de cor mais leve que antes.
- **Câmera:**
  - `zoom` aproxima até 1,1 no lance de decisão do jogo corrido;
  - `shake` treme no chute (5), no quase-gol (4) e no gol (9).
  - Tudo é aplicado em `P()`, então linhas, jogadores e bola acompanham.
- **Jogadores** (`_player`):
  - corpo visto de cima (braços, ombros e cabeça com rosto) girado para a bola;
  - braços balançando na corrida;
  - uma sombra de dia e quatro bem fracas à noite;
  - herói com anel dourado pulsando e o número numa plaquinha abaixo, para não cobrir o corpo.
- **Bola** (`_draw_ball`):
  - sombra no chão;
  - `ball_h` (altura) nos lançamentos (passe longo até 26 px), chutes e cruzamentos (`_arc`);
  - gomos girando conforme a distância percorrida (`spin`);
  - rastro em fita que afina para trás.
- **Efeitos nos lances:**
  - drible certo deixa "fantasmas" do herói;
  - desarme levanta poeira (`_dust`);
  - defesa do goleiro gera um anel dourado;
  - gol (do lance ou narrado): `_goal_burst` com anel, estrelas, tremor e 4 flashes de fotógrafos atrás do gol.
- **`_fx_step`** roda também fora do jogo corrido (replay, treino, lances) e desliga o processamento quando não há efeito ativo (baixo consumo).

### Estádio em volta do campo
- Mais espaço em volta do campo: `TOP` de 30 para 64 e `MARGIN` de 10 para 22.
- **Torcida** atrás do gol (`assets/fx/crowd_strip.webp`, faixa repetível gerada por PIL em tons de cinza):
  - tingida com a cor do seu time;
  - pula no gol;
  - à noite, flashes de celular piscando e o clarão dos refletores nos cantos.
- **Placas de LED** atrás dos gols, com texto correndo ("HUGO GAME STUDIO · RUMO AO ESTRELATO"), e faixas laterais com blocos de cor correndo.
- No gol, as placas piscam **GOOOL!** em dourado por 2,4 s (`led_goal`).
- **Bandeirinhas de escanteio** tremulando nos 4 cantos.
- **Gol com volume:** rede preenchida (mais clara quando estufa), traves com sombra no gramado e brilho.
- **Comemoração:** no gol do seu time, os companheiros correm para abraçar quem marcou (`celebrate`, 1,8 s).
- **Chuva:** respingos (anéis que abrem e somem) espalhados pelo gramado.
- **`pitch_lab` (cena nova):** monta o jogo corrido de dia, à noite, na chuva e no nublado, dispara um gol e fotografa em `user://pitchlab`.

### Cards de decisão (`match_screen._opt_card`)
- Ícone do tipo de jogada (chute, drible, passe, desarme, pênalti, segurar; estrela dourada na especial).
- Título e atributo + etiquetas da v16.
- À direita, a chance em % com barrinha e faixa (ALTA/MÉDIA/BAIXA) na cor correspondente.

### Testes
- **`test_runner`, +2 verificações:**
  - a câmera aproxima no lance e o gramado tem textura;
  - depois do lance não ficam fantasmas presos e a bola volta ao chão.

## 39. Versão 16.2 (acabamento visual da interface)

- **`GlassBox`** (`scripts/ui/glass_box.gd`): StyleBox em GDScript que desenha o `StyleBoxFlat` de
  sempre e, por cima, um degradê por vértice que desce do topo (respeitando os cantos arredondados)
  e um fio de luz na borda de cima, tingidos com a cor da borda. Usado em `UI.card`, no painel
  padrão do tema, nos botões (primário, fantasma, dourado, verde), em `UI.option` e na aba ativa.
  `GlassBox.make(flat, força)`; o `changed` do flat é repassado (sombra pulsando redesenha).
  `Motion.glow_pulse` reconhece GlassBox (duplica o flat de dentro).
- **Fundo temático por tela** (`main.gd`: `BG_OF`, `set_bg`, `_ken_burns`): duas camadas que se
  cruzam em 0,6 s; zoom lento em loop só com animações completas e luzes do fundo ligadas.
- **`HeroStage`** (`scripts/ui/hero_stage.gd`): corpo do herói sob holofote (cone aditivo, brilho
  oval no chão, poeira de luz, respiração). INÍCIO e JOGADOR. OVR/POT/NÍVEL com `FX.count`.
- **Barras** com `UI.bar_fill` (borda de cima clara misturada = reflexo).
- **Classificação**: `club_screen._table_row` (zebra, zona G-4/rebaixamento, sua linha dourada).
- **Card**: inclinação com o dedo (`_tilt`/`_untilt`) e `Motion.foil` em ouro/elite.
- **Escalação**: placas de nome arredondadas no `pitch_view` (modo lineup).

## 40. Versão 16.3 (treino interativo)

- **`TrainDrill`** (`scripts/ui/train_drill.gd`): minigame de toque em 3 repetições. Tipos por
  atributo em `TrainingSys.DRILL_KIND`: `precisao` (marcador na barra), `ritmo` (anel fechando
  sobre o cone) e `reflexo` (tocar no companheiro que acende). `TrainDrill.run(main, k, ints)`
  devolve a nota 0..3, ou -1 se o jogador tocou em PULAR. A camada (`Layer`, nome `TrainDrill`)
  manda todo toque para o jogo; só o botão PULAR recebe toque direto.
- **Regras** (`scripts/training/training.gd`): `SCORE_MULT` = [0,7, 0,95, 1,15, 1,35] sobre
  `gain_chance`; nota 3 = +5 XP (`PERFECT_XP`) e técnico +1. `drill_zone` = 0,2 × (atributo) ×
  `ZONE_DIFF` (fácil 1,3 · normal 1 · difícil 0,85 · lenda 0,72) × intensidade (1,15/1/0,85).
  `record_drill` guarda `s.drill = {n, perf, streak, best, by}` (saves antigos: criado na 1ª vez).
- `GameManager.do_action("individual", {k, ints, score})`; sem `score` = -1 (vida/rotina
  automática continuam simuladas).
- **Configuração** `drill_play` (padrão ligado): Configurações > Jogo > Treino individual.
- **Conquistas**: `treino_perfeito` (drill_perf ≥ 1), `rato_de_ct` (≥ 10), `sequencia_de_ouro`
  (drill_best ≥ 5). Medalhas geradas por `tools/badges_v163.py` (reaproveita o aro das originais).
- Testes: `_drill_tests` no test_runner (lógica dos 3 jogos, nota → chance, XP, conquistas,
  sessão completa jogada por bot e PULAR). Capturas 35b/35c/35d no screenshots.

## 41. Versão 16.4 (acabamento profissional)

- **Vidro fosco** (`Motion.backdrop`, shader `backdrop` = 9º shader): desfoque de 17 amostras da
  tela + escurecimento. Usado como fundo dos modais.
- **Modal** (`main.modal`): faixa de título (`_modal_band`: GlassBox com borda esquerda na cor do
  assunto), sombra colorida, divisor antes dos botões. Botão com `"style": "row"` vira `UI.nav_row`
  (`icon`, `c`, `d`). A central de notificações usa linhas com ícone por destino (`UI.go_icon`).
- **Cabeçalho de tela** (`Screen.header(t, sub, col)`): barra vertical em degradê, título em fonte
  de destaque, subtítulo e linha em degradê. **VOLTAR**: pílula de vidro com seta (`UI.Chev`).
- **`UI.nav_row`**: ícone em quadrado tingido + título/descrição + seta. Menu MAIS e avisos do INÍCIO.
  `nav_row` e `UI.option` crescem com o texto quebrado (altura recalculada no `resized`).
- **Sliders**: bolinha gerada em `UI.grabber()` (Image 44×44), dourada ao arrastar.

## 42. Versão 16.5 (disputa de pênaltis)

- **`Shootout`** (`scripts/ui/shootout.gd`): disputa ao vivo quando um jogo de `copa` ou
  `continental` termina empatado e não foi simulado (`match_screen._simulated`). Camada `Shootout`
  (vidro fosco) com placar de bolinhas, visão do gol (torcida, rede que balança, goleiro que se
  joga, bola que diminui), escolha da ordem (1º ou 5º), mira por toque e barra de força.
- Regras puras e testadas: `decided` (5 cobranças + alternadas), `hero_kick` (mira, força 0/1/2,
  lado do goleiro, sorteio), `auto_chance` (55–88% pela força T×O do `MatchEngine`), `kick_zone`
  (finalização, confiança, dificuldade; o 5º × 0,85).
- `GameManager.finish_match(pen)` → `SeasonSys.cup_result(..., pen)` / `ContinentalSys.result(..., pen)`.
  Sem `pen` = sorteio antigo. `SeasonSys.pen_text` gera o texto "(5 x 4)" e as consequências
  (decisivo convertido: pop +4, moral +5, conf +4 e notícia; cobrança perdida: moral −4, conf −3).
  Contadores `s.pens` / `s.pens_won`. Resultado do dia ganha "(pên. 5 x 4)".

## 43. Versão 17.0 (personagens em alta definição)

- **Super-resolução**: Real-ESRGAN anime (RRDBNet 6 blocos, x4), convertido do `.pth` oficial para
  ONNX por `tools/sr_build.py` (lê o pickle do PyTorch sem precisar do torch) e rodado com
  onnxruntime em `tools/sr_run.py` (blocos de 160 px com sobreposição; alpha também passa pelo
  modelo). `tools/sr_batch.py` define o tamanho final por pasta (rostos 384 px, retratos 420,
  corpos limpos em 1x, fundos 1080, ícones 192, faixas 3x...). Modelo e originais ficam fora do
  projeto. Para refazer: baixar `RealESRGAN_x4plus_anime_6B.pth` (releases do Real-ESRGAN),
  `python3 tools/sr_build.py anime6b.pth anime6b.onnx` e `python3 tools/sr_batch.py anime6b.onnx backup/`.
- Toda textura é desenhada com tamanho fixo (TextureRect com EXPAND_IGNORE_SIZE), então a
  resolução maior não muda o layout. Exceção tratada: `FX.faixa` usa `FAIXA_SCALE = 3`.
- **Shaders novos** (11 no total): `portrait` (recorte arredondado + brilho + sombra, em
  `UI.portrait` via `Motion.portrait_fx`) e `sprite_rim` (luz de recorte + contorno, em `HeroStage`).
- `HeroStage` também na criação; balanço do peso (rotação ±0,6°). Texto dos modais com
  `visible_ratio` animado (~90 letras/s).

## 44. Versão 17.5 (goleiros e jogo corrido até a bola chegar)

- **Ritmo**: `match_screen._live_play(to_m, kind)` dura `clamp(Δmin × 0,22, 3,2, 6,5) / velocidade`
  (antes 0,9–2,3 s). `PitchView`: passe `clamp(dist × 1,35, 0,4, 1,1)` s, posse 0,75–1,5 s.
- **Bola até o herói**: `PitchView.feed_hero(kind)` / `fed()` / `_feed_pass()`. Ataque: o time
  recupera, toca para um companheiro mais perto do herói e entrega para ele (holder −1); com a bola
  no pé, ninguém toca mais até a decisão. Defesa (`"def"`): o adversário recupera e passa para o
  atacante mais perto do herói. A tela espera até 4,5 s, mostra um anel (dourado/vermelho) e meio
  segundo depois abre a decisão. `setup()` zera `_feed`.
- **Goleiro do campo**: `_keeper_draw(p, cor, salto, top, raio)` (luvas, base balançando, salto com
  corpo esticado, pernas atrás e rastro). Salto por `kd`/`kd2` via `_dive(top, lado)`: chute,
  pênalti, gol sofrido no lance de defesa, gol e quase-gol narrados.
- **Goleiro da disputa** (`Shootout._keeper`): esqueleto girado até 80°, ginga, luvas neon, queda.
- Laboratório: `scenes/tests/keeper_lab.tscn` (fotos em user://keeperlab).

## 45. Versão 17.6 (replay em câmera lenta)

- `PitchView.replay(kind, ok, scored)`: roda `play()` de novo com `_slow = 0.4` (aplicado com
  `set_speed_scale` no tween do lance e no `_dive` do goleiro) e `replay_on` (desenha
  `_draw_replay`: selo REPLAY, faixas de cinema, tom de TV, "CÂMERA LENTA").
- `match_screen._choose`: depois do seu gol/assistência (`sc_for`), meio segundo e o replay;
  pulado com animações reduzidas ou velocidade ≥ 2 (Turbo).

## 46. Versão 17.7 (jogadores redesenhados)

- `PitchView._player(..., id)`: pernas com passada (`stride`), calção, gola, mangas na cor do
  detalhe, luz nos ombros, sombra em duas camadas. Pele e cabelo por `id` estável (`SKINS`,
  `HAIRS`): linha do seu time = índice em `hp`, adversários = 20 + índice em `ap`, protagonistas
  do lance herdam o id do jogador que absorveram (`_abs_h`/`_abs_a`), herói = 99.

## 47. Versão 17.8 (arbitragem em campo)

- `PitchView`: `ref` (diagonal da bola, lado oposto ao da bola), `ast1` (lateral esquerda,
  metade de cima) e `ast2` (lateral direita, metade de baixo), atualizados no `_process` do jogo
  corrido e desenhados por `_referee()` (reusa `_player` com ids 77/78 e cabelo grisalho; o
  bandeirinha leva a bandeira). Só no modo ao vivo; não contam em `visible_players()`.

## 48. Versão 17.9 (auditoria e acabamento)

- **Auditoria**: stress (10 carreiras, ~20 mil dias, ~3,3 mil partidas): 0 problemas rodando
  sozinho. Atenção: os testes usam slots fixos (stress = 3, runner/robô = 1); rodar dois ao
  mesmo tempo mistura os saves e gera falsos "save/load divergente", "casamento terminou" e
  "Save: verificação falhou". Rode as baterias em sequência.
- **`UI.plural(t)`**: aplicado em `UI.label`, `UI.rich` e `UI.button`; troca "palavra(s|ns|es)"
  pelo singular/plural conforme o último número antes da palavra (número com ponto de milhar
  não conta como 1). Testado no runner.
- **Avisos** (`main._next_toast`): ícone por tipo (`TOAST_ICON`), borda esquerda grossa, sombra
  colorida, barra de tempo (scale.x 1→0) e saída subindo.
- **Bordas que esmaecem**: `main._edge_fades/_place_fades` (camada própria sobre `host`,
  que continua só com a tela atual).
- **Seções**: a linha em degradê de `UI.strip` cresce (scale.x 0→1) ao aparecer.

## 49. Versão 18.0 (cena do gol, abertura de TV, Torneio Regional, sons)

- **`GoalScene`** (`scripts/ui/goal_scene.gd`): cinemática de ~3 s (NetShot desenhado → estádio +
  corpo do herói + close comemorando + GOOOL! + tarja → corte diagonal). `await GoalScene.play(host,
  hero, minuto, título, sub, cores)`. Em `match_screen._choose`, depois do `pitch.play` quando é
  gol/assistência sua (pula no Turbo e com animações reduzidas); `_scene_done` deixa o `_goal_fx`
  seguinte discreto (sem repetir a faixa).
- **Abertura** (`match_screen._intro`): estádio com zoom, `Motion.stadium_beams`, faixas de
  cinema, selo AO VIVO, `riser` → `impact` + `horn` no choque dos escudos, herói com `sprite_rim`.
- **`RegionalSys`** (`scripts/career/regional.gd`): 5 jogos (quartas das semanas 1, 6, 7, 13, 14),
  `comp: "regional"` com `ri`. Na semana 7 a janela fica na quinta (evento depois de jogo é válido).
  Ligado em calendário (build/kickoff/opponent/describe), `MatchEngine`, `finish_match`,
  `skip_match`, telas (nome da competição, adversário, selo no CLUBE). 10+ pontos = título.
- **Sons** (`tools/sfx_v180.py`): `kick`, `crowd_roar`, `horn`, `impact` (nova versão), `riser`.

## 50. Versão 18.1 (bola realista)

- `tools/ball_v181.py`: renderiza em numpy a bola de 32 gomos (pentágonos nos vértices do
  icosaedro, hexágonos nos centros das faces, costuras pela diferença entre os dois gomos mais
  próximos). `assets/fx/ball_sheet.png` = 24 quadros 96×96 rolando no eixo X (só cor);
  `assets/fx/ball_shade.png` = luz fixa (lambert + especular + borda).
- `BallArt.draw(ci, centro, raio, roll, dir)` gira o quadro para a direção do movimento e põe a
  luz por cima sem girar; `BallArt.shadow(...)` faz a sombra que se afasta com a altura.
- `PitchView`: `roll` (distância na tela / raio) e `roll_dir`; anel do quique (`_land_t`) quando a
  bola desce; som `kick` nos lances do herói. Também na `GoalScene`, no `Shootout` e no `TrainDrill`.

## 51. Versão 18.2 (cenas de vitória, derrota e título; jogadores)

- `GoalScene.play_end(host, kind, d)`: `"vitoria"` (escudo + raios, placar com impacto,
  VITÓRIA!, rosto comemorando, confete), `"derrota"` (vestiário com chuva, rosto triste) e
  `"titulo"` (troféu sobe, fogos com `Motion.burst`, CAMPEÃO!, nome). Reusa `_letterbox`,
  `_wait` (toque pula) e `_out` (corte diagonal).
- `match_screen._finish`: em partida jogada (não simulada, sem Turbo/reduzido) a cena de vitória
  ou derrota substitui a faixa; se `sm.cup` tem "CAMPEÃO", em seguida a cena do título.
- `PitchView._player`: padrão da camisa por uniforme (`_kit_pattern`: lisa/listras/faixa
  diagonal/faixa no peito), penteado por id (curto/cacheado/raspado/topete), pulo na comemoração.
- Temporada: a cerimônia mostra a cena do troféu da liga (uma vez: `hist[-1].scene = true`).
- Correção: `LegacySys._titles_pts` aceita títulos como texto (saves antigos) ou dicionário.
- Testes do runner esperam a cena do gol/replay e a cena de fim de jogo antes de checar o resultado.

## 52. Versão 19.0 (sistema de notificações + artes)

- Módulos em `scripts/notify/`: `NotifCenter` (histórico por carreira em `s.ntf`, 11 categorias,
  9 abas, deduplicação por chave, máx. 150 itens, limpar não toca na carreira), `NotifPrefs`
  (globais em `settings.notif`), `NotifScheduler` (lembretes 24h/3d/7d com estado real, silêncio,
  2/dia e 5/semana), `LocalNotif` (ponte para o singleton Android `RAENotify`; no-op sem ele),
  `PushNotif` (FCM preparado, inativo), `NotifLinks` (deep links "tela:aba"), `NotifAnalytics`.
- Ganchos: `NewsSys.add` -> `NotifCenter.from_news`; `GameManager.emit_level_up` e `_weekly`
  (salário); `main._on_life_moment`; novidades do estúdio em `main.sync_studio_notifs`.
- `main.gd`: sino -> `go("notifs")`; pausa/fechar -> `NotifScheduler.commit`; retomar ->
  `_notif_return`; `maybe_ask_notifications` (uma vez, depois da 1ª partida jogada).
- Plugin nativo em `tools/android_notify/` (Java + Gradle) e `addons/rae_notify/` (exportação).
  Ainda NÃO está no APK: ver `NOTIFICACOES.md`.
- Artes: `tools/slice_art_v190.py` recorta as folhas em `assets/art/{cat,awards,life,parents}`;
  troféus artilheiro/revelacao/craque, pai/mãe e ícones v19_* da tela Vida substituídos.
- 26 testes novos no runner (silêncio, limites, dedup, notícias, limpar, deep links, telas, pedido).

## 53. Versão 19.1 (Banco Mundial de Clubes)

- `tools/clubdb/import_clubs.py`: importa OpenFootball clubs + football.json (CC0) -> `data/world/`
  (`countries`, `competitions`, `seasons`, `club_competitions`, `stadiums`, `clubs/<PAÍS>.json` com
  clubes + apelidos + simulados + visual, `index.json` para busca, `meta.json`, `IMPORT_REPORT.md`).
  IDs permanentes em `id_registry.json` (ref externa -> ID; reimportar só acrescenta).
  Correções validadas em `overrides.json` via `tools/clubdb/admin.py` (exige fonte; `--replace`).
- `WorldDB` (`scripts/world/world_db.gd`): índice sob demanda, cache LRU de 6 países, busca
  paginada, `league_for(id)`, `offer_pool`, `id_for_team(nome)` (só liga/clube/propostas/continental
  da carreira: nada de associação por nome solto). `CrestArt`: escudo genérico pelo ID.
- Integração: propostas com `wid`; `TransferSys.accept` grava `s.club_wid` e monta
  `LeagueSys.make_world` (lg.w = nome -> ID, lg.wname); `ContinentalSys.draw` com rival real do
  mesmo continente; `Assets.crest`/`Data.team_colors` resolvem clubes reais pelo ID.
- Tela `world` (Mais > Clubes do Mundo). Saves antigos não mudam (campos novos são opcionais).
- Export: `data/*/*/*.json` incluído; `id_registry.json` e `overrides.json` ficam fora do APK.

## 54. Versão 19.2 (Inventário e equipamentos)

- Catálogo `data/items/equipment.json` (48 itens, IDs permanentes `EQ-XXX-000`), gerado por
  `tools/items_v192.py` junto com as imagens `assets/items/<ID>.webp` (arte do jogo, sem marcas reais).
- `EquipSys` (`scripts/equip/equip_sys.gd`): inventário no save em `s.inv` = `{items:[{uid,id,cond,src,d,seas}],
  eq:{espaço:uid}, hist, seq, rewards, alfa_until, v}`. Fonte única do bônus: `EquipSys.bonus(s)` (12
  atributos de equipamento convertidos para os 9 do jogo por `MAP`, limite `CAP_ATTR` = 6). O bônus
  nunca é gravado em `s.a`.
- `PlayerLogic.ovr(s)` = OVR com itens; `base_ovr(s)` = sem itens (usado em evolução, valor de mercado,
  propostas, prêmios, conquistas e histórico de OVR); `attr(s, k)` = atributo efetivo (partida, pênaltis,
  zona do minigame de treino).
- Partida: desgaste e `injury_mult` (proteção). Treino: `injury_mult`, `train_bonus`, desgaste.
  Patrocínio (`FinanceSys._check_sponsors`) -> `EquipSys.on_sponsor` (exclusivo entregue uma vez).
- Migração: `EquipSys.ensure` em `new_career` e `load_slot`; save sem `inv` ganha a Chuteira de Base
  (sem bônus). Configuração global `settings.equip_wear` (desgaste, padrão ligado).
- Telas `inventory` (pai `player`) e `shop` (pai `inventory`), `KitFigure` (sprite do herói recolorido
  por shader + acessórios), `EquipUI` (cards, ficha, comparação). Deep links `inventory` e `shop`.

## 55. Versão 19.3 (Gráficos, animações e cenas)

- `PitchView`: jogadores em pé (`_player_now` + `_fig`, desenhados com `draw_set_transform` na escala
  `u`), sombra no gramado, passada, camisa com `_kit_pattern`, cabeça voltada para a bola (frente/costas),
  número nas costas do herói. Goleiro em pé (`_keeper_now`; salto = corpo girado até ~85°). Árbitros via
  `_referee_now`. Desenho por profundidade: com `_qon` ligado as chamadas entram em `_q` e `_flush_figs()`
  ordena por y.
- `GoalScene`: `NetShot` refeito (estádio, gol com profundidade, ondulação da rede, respingos; a bola só
  sai depois de 3 quadros desenhados, para não pular durante o carregamento). `play(..., mode)` aceita
  `"assist"` (prancheta `TeleShot` + título ASSISTÊNCIA!); plano 2 virou `_stage()`. Nova
  `play_moment(host, "desarme"|"drible", ...)` (`BallFly`), chamada na partida no máximo 2 vezes por
  jogo (`MatchEngine.moments`), fora do Turbo e das animações reduzidas.
- Vitória: tarja "CLUBE x ADVERSÁRIO", rosto dentro da área útil. Título: fundo do estádio + pedestal.
- Troféus `assets/trophies/*.png` reconstruídos por `tools/trophies_v193.py` (recorte por alfa, brilho no
  quadro inteiro).
- Cerimônia: o banner PREMIADO!/CAMPEÃO! espera a camada `Evolucao` fechar. Modal do companheiro usa o
  escudo do clube.
- Saves não mudam (o único campo novo, `moments`, é da partida em memória).


## 56. Versão 19.4 (Pênaltis, goleiro da cena do gol e cartão)

- Novo módulo `FigArt` (`scripts/ui/fig_art.gd`): o jogador em pé que era `PitchView._fig` virou função
  estática `FigArt.fig(ci, ...)` desenhando em qualquer `CanvasItem` (braços: 0 corrida, 1 comemoração,
  2 goleiro pronto, 3 goleiro voando, 4 braços abertos no chute; `kick` = perna de chute). `PitchView`
  só delega.
- `Shootout`: desenho refeito (estádio noturno, gramado em perspectiva, gol com rede em grade que ondula
  no ponto do gol, goleiro `FigArt` com luvas que tomba até ~82°, batedor de costas com corrida
  `kick_t` e chute). `set_taker(cores, número, cabelo, herói)` chamado em `run()` para cada cobrança.
- `GoalScene.NetShot`: goleiro adversário (`kd`, -1 = voou para a esquerda) que se joga logo após o chute,
  girando em volta do centro do corpo e sempre dentro do gol.
- `FX.card`: classe `RefCard` (braço do árbitro, cartão arredondado com sombra, brilho e balanço).
  Correção: não definir `size` depois de `set_anchors_preset(FULL_RECT)` antes de entrar na árvore
  (dobrava o tamanho e o cartão saía da tela).
- Saves não mudam.


## 57. Versão 19.5 (Herói animado, entrada em campo, lesão, equipamentos e créditos)

- **Folha de sprites do herói** (enviada pelo dono do jogo) recortada por `tools/hero_anim_v195.py` em
  `assets/players/anim/heroi_anim.png` (atlas 1024x816, 75 quadros) + `heroi_anim_mask.png` (máscara de
  materiais, sem perda: R = 0 manter, 64 uniforme 1, 128 uniforme 2, 192 pele, 255 cabelo) e
  `data/players/hero_anim.json` (quadros `[x, y, w, h, âncora_x, âncora_y]`, animações com fps/loop,
  posição da bola por quadro em `balls`, cores de pele/cabelo de cada herói em `heroes`, tons de
  referência em `ref`). Âncora: x no centro da cabeça, y na linha de base da fileira (sem tremer).
  As poses de frente/costas foram desenhadas maiores: `k` na animação iguala a escala.
- **`HeroAnim`** (`scripts/ui/hero_anim.gd`): `HeroAnim.make(hero_id, cores, anim, escala)`, `play()`,
  `finished(anim)`, `frame_index()`, `set_kit()`, `set_flash()`. Shader de troca de paleta que mantém o
  sombreado original (`alvo * (luma/luma_ref)^0.8`). Animações: frente, costas, andar, correr, conduzir,
  chutar, passe, comemorar, joelhada, bracos, carrinho, carrinho2, cabeceio, lesao.
- `GoalScene`: plano 0 novo `_shot()` (o herói corre e chuta; a bola sai no quadro 8 do chute);
  `play_moment` usa `_moment_anim` (desarme com carrinho, drible conduzindo) quando a folha existe, senão
  o desenho antigo (`_moment_static`). Novas `play_entrance(host, herói, cores, título, sub)` (classe
  `WalkOut`: refletores, flashes, bandeiras e faixa nas cores do clube, gramado, túnel; fila de 5
  jogadores que chegam juntos, o herói cruza os braços) e `play_injury(host, herói, dias, cores)`.
- `match_screen`: `_big_match()` decide a entrada em campo (final, estreia `s.gm == 0`, Seleção, Copa
  Continental) antes do stinger de `_begin()`; lesão (`sm.inj > 0`) vira cena no fim do jogo. As duas
  só com `scene_ok` (fora do Turbo, das animações reduzidas e da simulação) e um toque pula.
- Sons novos (CC0): `save.wav` (defesa nos pênaltis), `fall.wav` (carrinho e lesão), `applause.wav`
  (entrada em campo e título). Hápticos de `save` e `fall`.
- **Equipamentos**: `tools/equip_art_v195.py` recorta as chuteiras e caneleiras enviadas e as luvas do
  Basic Soccer Pack (CC0) em ícones 192x192. Artes com marca registrada real ficam de fora (tabelas
  `*_SKIPPED`). EQ-CHU-013 mantém a arte anterior. Paletas (`pal`) acompanham as artes novas. Itens novos
  (IDs novos, nenhum ID antigo mudou): EQ-CAN-007..018 e EQ-LUV-004..006 (63 itens no catálogo).
- `CREDITOS.md`: origem, autor, link e licença de cada recurso externo + lista do que foi avaliado e
  recusado (e por quê).
- Saves não mudam (nenhum campo novo; itens antigos continuam válidos).

## 58. Versão 19.6 (Sprites corrigidos, goleiro pixel art, cabeceio, passe e comemorações)

- **Número da camisa** como classe nova da máscara do herói: R = 24 (0,094). `tools/hero_anim_v195.py`
  detecta o núcleo dourado (matiz 33–62°, saturação > 0,8, perto do uniforme), cresce para a borda
  alaranjada e o contorno escuro (até 2 px) e só aceita manchas cercadas de uniforme (não pega bola,
  pele nem reflexo). O atlas não mudou; só a máscara e `ref` no JSON.
- `HeroAnim`: shader trata `0,05 < m <= 0,12` como número; `show_num` (padrão 0) pinta o número com o
  tom do uniforme principal. `set_number(bool)`; `hero_wears_ten()` lê `GameManager.s.num` (sem carreira:
  mostra). Novo `rot` (giro em volta dos pés). Herói usa o número só se veste a 10; companheiros,
  adversários e o goleiro nunca.
- `GoalScene.NetShot`: o goleiro é um `HeroAnim` filho ("frente" em pé; mergulho = quadro 1 de
  "comemorar", parado e girado `kd * 78°`). Bola, traves, respingos e flash foram para `_front(ci)`,
  desenhados numa camada filha por cima do goleiro. Sem a folha, volta o desenho vetorial antigo.
- `_shot(..., kind)`: "chute" (como antes), "cabeceio" (cruzamento sincronizado com o relógio do lance;
  a bola da folha no quadro 6_7 assume no quadro da cabeçada, a bola sai no quadro 3 e o quadro 4, que
  redesenha a bola, é pulado) e "passe" (assistência, rasteiro, antes da prancheta). `_shot_kind`
  fixa o lance (testes); vazio sorteia 30 % de cabeceio. `BallFly` ganhou `arc`, `shadow`, `shrink`.
- `_celebrate()`: o herói entra correndo e comemora na vitória (comemorar) e no título (joelhada, com
  "CAMPEÃO!" e o nome um pouco mais altos). Classe `Firework`: fogos animados (folha CC0 de jellyfizh,
  `assets/fx/firework_sheet.webp`, 6x5 quadros, branco para tingir) na cena de título.
- `KitFigure`: caneleira desenhada com a arte do próprio item (recorte 26,2–166,190 do ícone 192);
  equipamento de treino num selo no canto de cima, que abre o espaço "training" ao toque. Shader:
  contorno lido dentro do `fragment()` (passar `TEXTURE` para função dava erro no Godot 4.3).
- Testes: `_v196_tests` (máscara, número, goleiro, cabeceio, vitória, selo). Tempo-limite do runner 200 s.
- Saves não mudam.

## 59. Versão 19.7 (Partida mais fluida, chute com pose e acabamento de telas)

- `PitchView`: cada jogador (`_mv[id]`) guarda posição na tela, velocidade suavizada e fase da passada.
  A passada avança com a velocidade real (compensando a câmera) e a amplitude da corrida acompanha:
  parado mal mexe, em disparada abre o passo. Antes todos corriam no mesmo ritmo, parados ou não.
- Quem toca a bola (`_kick_id`, herói = 99, visitante = índice + 20) faz a pose de chute por 0,22 s
  (`FigArt.fig(..., kick)`), e o toque levanta um tufo de grama (`_puff`, gotas azuladas na chuva).
- `DayPanel` e as miniaturas do campo na escalação e nos lances: `clip_contents`, a torcida do estádio
  não cobre mais o título do treino nem vaza para fora do quadro.
- `_goal_fx(..., minute)`: o aviso de gol de companheiro mostra o minuto do evento, não o relógio da tela.
- Saves não mudam.

## 60. Versão 19.8 (Pênaltis, derrota, treino e médico em pixel art)

- `Shootout`: com a folha de sprites, goleiro e cobrador são `HeroAnim` (nós filhos), em camadas:
  fundo e rede (o próprio nó) > goleiro > `_mid` (traves e bola, `_front(ci)`) > cobrador > `_hud_l`
  (barra de força, legenda, flash, `_hud(ci)`). Sem a folha, o desenho vetorial antigo continua.
- Goleiro: "frente" em pé; no salto, quadro 1 de "comemorar" parado e girado `keeper_dive * 80°`; a cor
  do uniforme acompanha `keeper_col` (`set_kit` só quando muda).
- Cobrador: quadro "costas" com o rosto do herói (`GameManager.s.hero`) ou de um dos rostos da folha
  (pelo `hid`); corrida com quique e ginga, chute inclinado sobre a bola. Não espelha (o número das
  costas inverteria). Número só para o herói que veste a 10; o rótulo de texto saiu (fica na camisa).
- `GoalScene._defeat`: o herói atravessa o gramado andando devagar, na chuva e com luz fria; placar,
  "DERROTA" e a frase sobem um pouco para abrir espaço. Sem a folha ou com animações reduzidas, igual antes.
- Treino (`TrainDrill.hero_inset/hero_rep`, usado no minigame e no treino simulado do `DayPanel`): o herói
  em pixel art no canto de baixo do campo faz o movimento do atributo (`HERO_MOVE`: chutar, passe,
  conduzir, correr, carrinho, braços) a cada acerto; no perfeito ainda comemora; no erro fica em pé e balança.
- Departamento médico (`_med_hero`): liberado, o herói corre ao lado de "100% LIBERADO"; lesionado, na
  primeira metade da recuperação ele está deitado ("lesao", último quadro) numa maca desenhada em pixel art
  (`_draw_maca`, nó próprio atrás do herói, porque o shader do herói pintaria a maca); na segunda metade,
  faz fisioterapia andando de um lado para o outro (`_med_place`, refeito quando a faixa muda de largura).
- Testes: `_v198_tests` (bonecos dos pênaltis, mergulho, cobrança completa, derrota com o herói andando,
  herói do treino e movimentos de todos os atributos).
- Saves não mudam.

## 61. Versão 19.9 (Cenas de empate, apresentação no clube novo e subida de nível)

- `GoalScene.play_end` ganhou dois tipos:
  - "empate" (`_draw_end`): luz fria, os dois escudos entrando pelas laterais, placar e "EMPATE" prateado;
    o herói entra andando e para nos quadros "bracos". Em `MatchScreen` só aparece em empate sem pênaltis
    (com pênaltis, a disputa já foi a cena).
  - "apresentacao" (`_signing`): depois de assinar com clube novo (não na renovação), fundo da sala de
    transferências, escudo novo com raios, "APRESENTADO!", nome do clube, anos de contrato, flashes dos
    fotógrafos e o herói no uniforme novo, que anda até o centro, para de frente e ergue os braços.
  - `_end_hero()` cria o herói dessas cenas (número pela camisa `d.num`, quando vem).
- `FX.level_up`: o herói em pixel art ("LevelHero") comemora embaixo do nível, repetindo.
- Capturas novas: 37g_cena_empate, 37h_cena_apresentacao. Testes: `_v199_tests`.
- Saves não mudam.

## 62. Versão 20.0 (Fase 4 do plano de evolução: goleiros, rebote e cansaço)

- Novo módulo `KeeperSys` (`scripts/match/keeper.gd`). O goleiro adversário tem quatro atributos:
  reflexo (`ref`), posicionamento (`pos`), mergulho (`mer`) e saída do gol (`sai`).
  - Os atributos são fictícios e determinísticos: força do adversário mais uma variação fixa de ±8 pelo nome do clube.
  - Na média, o goleiro tem a mesma força do time; o teste confere média próxima de 0.
- `MatchEngine`:
  - `gk` é criado em `_init`. A narração apresenta o goleiro no minuto 3 e a tela de partida mostra os números do goleiro junto com os olheiros.
  - `prob()`: em chutes, `KeeperSys.shot_mod` dá no máximo ±4 pontos; no pênalti da partida, `pen_mod` dá no máximo ±3.
  - Cansaço na reta final (minuto 70 ou mais): `-(1 - (0,62 + 0,38 × fôlego)) × 0,08`.
  - Chute perdido: `is_save` decide entre defesa do goleiro (texto conforme o ponto forte dele) e bola para fora.
  - Depois de uma defesa, `_try_rebound()` insere um lance de rebote logo em seguida (`special.rebound` em `match_events.json`, 4 lances novos). Limite de 1 por partida e nunca depois do minuto 88.
  - O resultado de `choose()` ganhou `rebound`.
- `GoalScene.play_end`: uma cena anterior que ainda está saindo é renomeada, para a cena nova manter o nome "EndScene".
- Conceitos inspirados em CFM-1 (crystal-cpp, MIT); código escrito do zero. Registrado em `CREDITOS.md` e em `CHANGELOG_GITHUB_EVOLUTION.md`.
- Testes: `_v200_tests` (15 verificações, incluindo 120 partidas com robô finalizador).
- Saves não mudam: o goleiro é calculado na hora, e nenhum campo novo é gravado.

## 63. Versão 20.1 (Fase 5 do plano de evolução: pênaltis com goleiro)

- `Shootout` ganhou funções puras novas:
  - `keeper_read(gk)`: leitura do goleiro de -0,1 a +0,1, com média zero.
  - `keeper_pick(gk, aim, r1, r2)`: canto do mergulho. Com o goleiro neutro, reproduz o sorteio da v16.5 (43% no canto chutado, 14% de ficar no meio).
  - `reaction_delay(gk)`: de 0,02 s a 0,14 s, pelo reflexo.
  - `bar_side()`: marcador fraco, na zona ou forte demais.
  - `strong_drift()`: força um pouco demais desvia a mira (no canto, trave ou fora; no meio, abre para um canto). Muito forte: por cima.
- `Shootout.run`:
  - goleiros dos dois lados (`KeeperSys.of`);
  - `pen_mod` na chance automática (no máximo ±3 pontos);
  - descrição do goleiro na sua vez;
  - textos novos: "O goleiro leu a cobrança", "Chute fraco: o goleiro encaixa", "Força demais...";
  - o goleiro do seu time decide os textos das defesas contra o adversário.
- `animate()`: atraso de reação do goleiro (`keeper_delay`) e chute fraco encaixado nas luvas (`weak_shot`).
- Testes: `_v201_tests` (11 verificações, incluindo conversão média igual à antiga em 12.000 cobranças).
- Saves não mudam.

## 64. Versão 20.2 (Fase 4 do Prompt Mestre 2.0: missões e saves)

- **`MissionSys`** (`scripts/career/missions.gd`), novo, com o catálogo em `data/missions/missions.json` (23 missões, 9 categorias).
  - Cada missão tem ID permanente, título, descrição, categoria, pré-requisitos (`req`), objetivos (`obj`), prazo (`dl`: dias ou "season"), recompensa (`rw`), consequência de falha (`fail`), consequência de desistência (`cancel`) e regra de repetição (`rep`).
  - Estados: `disponivel`, `ativa`, `concluida`, `falhou`, `cancelada`.
  - Tipos de entrada: `auto` (abre sozinha, ex.: artilheiro da temporada), `offer` (oferta que o jogador aceita ou recusa) e `event` (aberta por um acontecimento, ex.: a promessa da apresentação).
  - **O progresso é lido dos contadores que já existem** (`g`, `as`, `gm`, `starts`, `trc`, `motm`, `hat`, `transfers`, `titles`, `nt.call`, `season_stats`, atributos, `coach`, relações, confiança da diretoria, popularidade). A missão guarda só a linha de base de cada objetivo. A sequência de titular sai de `gm` e `starts`; a nota média, de `rs` e `gm`. Nenhum contador novo foi criado.
  - Prazos em dias são descontados na virada de dia do calendário central (`end_day`). Não existe segundo calendário.
  - Limites: 4 ativas (as automáticas não contam), 2 ofertas, uma oferta nova a cada 4 dias no máximo, ofertas valem 10 dias. A escolha da oferta usa `hash(id + dia)`, sem tocar no sorteio do jogo.
  - Mudar de clube cancela, sem penalidade, as missões do técnico e do clube.
- **Ganchos no `GameManager`:** `new_career` (abre as automáticas), `finish_match` (`after_match` com a nota), ações do dia e eventos (`check`), `end_day` (`daily`), fim de temporada (`before_season_end` e `after_season_end`), discurso "Quero ser titular e artilheiro" (abre `pes_promessa`).
- **Tela MISSÕES** (`scenes/career/missions.tscn`, `scripts/ui/screens/missions_screen.gd`), em MAIS > Missões, com as abas Ativas, Ofertas, Rotina e Arquivo. A aba Rotina mostra metas da semana, desafio do treinador (com aceitar e recusar), diretoria e objetivos da temporada, lidos dos sistemas de sempre, que não mudaram. Avisos novos no INÍCIO e na central de avisos quando há oferta.
- **Saves (itens S1 a S4 e S6 da auditoria):**
  - `SAVE_VERSION` = 2. Campo novo `s.missions` = `{"v", "on", "hist", "ended", "gap"}`, criado vazio em `migrate()` para saves antigos. As regras continuam por presença de campo (idempotentes).
  - `EquipSys.ensure` passou para dentro de `migrate()` (S3).
  - `save_slot` confere o retorno da troca do arquivo e guarda `last_error` (S4). O `.bak` é mantido.
  - Falha de save mostra um aviso na tela, no máximo a cada 20 s (S6).
  - `settings.json` com escrita atômica: `.tmp`, conferência e troca (S1).
- Testes: `_v202_tests`. O robô do `stress` passou a aceitar, recusar e desistir de missões e confere a integridade a cada dia.

## 65. Versão 20.3 (Fase 5 do Prompt Mestre 2.0: conversas com memória)

- **`DialogueSys`** (`scripts/career/dialogue.gd`), novo, com as conversas em `data/dialogues/conversations.json` (16 conversas, 4 respostas cada).
  - As conversas usam o caminho de eventos que já existia: entram em `Data.events.random`, aparecem como evento pendente nas folgas e são resolvidas por `GameManager.resolve_event` e `EventSys.apply`. Não existe um segundo sistema de eventos nem um segundo calendário.
  - Personagens: técnico, empresário, imprensa, família e elenco (pelo capitão).
  - Campos novos nas conversas: `dlg`, `mem` (`who` e `need`: `open`, `due`, `broken` ou `kept`), `need_m` (missão exigida), `tv` (texto alternativo quando a pessoa desconfia ou confia), `follow` (conversa de retorno). Campos novos nas respostas: `promise` (`who`, `m`, `t`), `close` (encerra uma missão), `give_up` (desiste da promessa).
- **Promessas viram missões.** Uma resposta com `promise` abre a missão como ativa, aceita a oferta se ela já estava disponível ou se liga a uma missão que já estava ativa. Exemplo: "Prometo melhorar nos treinos" abre `tre_principal`. A missão é a fonte de verdade do progresso; a promessa só guarda quem ouviu.
- **Memória:** quando a missão termina, `MissionSys._finish` chama `DialogueSys.on_mission_end`.
  - concluída: promessa cumprida;
  - falhou, ou desistência do jogador: promessa quebrada;
  - cancelada pelo jogo (troca de clube) ou encerrada de comum acordo numa conversa (`close`): promessa anulada, sem efeito.
  - Cumprir ou quebrar mexe na relação com quem ouviu (técnico +3/-4; empresário, família e elenco +3/-4, capitão +2/-2; imprensa: popularidade +2/-3 e reputação +1/-1) e gera notícia.
- **Troca de clube:** as promessas ao técnico e ao elenco valem só no clube em que foram feitas (campo `club` na promessa e na memória). Depois de uma transferência elas ficam anuladas, sem efeito, e a memória do técnico e do elenco recomeça (`DialogueSys.sync_club`). A missão continua, só sem a promessa.
- **Revisão de código** (ferramenta `code-review`, com agentes revisores): 6 achados corrigidos antes da entrega (promessa ao técnico que sobrevivia à transferência, artigo errado em "à imprensa" e "à família", promessa sem missão possível agora avisa, desconfiança reduz também ganhos de +1, duas promessas encerradas no mesmo dia, teste com versão fixa).
- **Humor e confiança:** quem tem mais promessas quebradas do que cumpridas desconfia. As respostas que prometem rendem metade do efeito positivo, e o texto da conversa muda. O humor (`mood`) vem da última promessa nos últimos 60 dias ou, sem ela, da relação; muda a expressão do técnico no painel do dia.
- **Sorteio:** conversas de retorno (`follow`) têm prioridade de 75% (`EventSys.FOLLOW_SHARE`); as outras conversas têm uma fatia fixa de 35% sempre que alguma pode acontecer (`EventSys.DLG_SHARE`), para não se perderem entre os mais de 60 eventos comuns. Uma conversa não se repete enquanto estiver entre os últimos 10 eventos. Há lembrete quando faltam até 7 dias para o prazo, com a opção de desistir.
- **Imprensa:** dois conjuntos novos de coletiva (`pre_promessa` e `der_promessa`, total 30) com uma resposta que promete em público.
- **Painel do dia:** cada resposta mostra uma dica do que ela promete ou encerra.
- **Tela MISSÕES, aba Rotina:** seção de promessas abertas e de cumpridas e quebradas por pessoa.
- **Saves:** `SAVE_VERSION` = 3. Campo novo `s.dlg` = `{"v", "seq", "prom", "mem"}`, criado vazio em `migrate()` para saves antigos. Nada do que existia muda. No máximo 30 promessas guardadas (as encerradas mais antigas saem primeiro).
- **Limite de missões:** uma promessa nunca abre uma oferta acima do limite de missões ativas (`MissionSys.MAX_ACTIVE`). Com o limite cheio, a resposta não promete e o painel explica por quê (`DialogueSys.limit_full`). Achado pela simulação longa (`stress`).
- Testes: `_v203_tests`. O robô do `stress` responde às conversas ao acaso e confere todo dia que cada promessa aberta tem uma missão ativa.

## 66. Versão 20.4 (migração para o Godot 4.7.2)

- Branch `migration/godot-4.7.2`, criada da v20.3 (tag `backup/v20.3-godot4.3`). A branch principal não muda.
- `config/features` "4.7". 94 arquivos `.uid` novos (um por script) e 796 `.import` regravados com os mesmos parâmetros.
- `UI.fit_height()` (novo) e `FX.slide_in` usam `weakref`: no 4.6+, um lambda adiado que captura um nó liberado gera erro no log.
- Testes: Clubes do Mundo ignora o campo de busca interno do `PopupMenu` (4.7); o `stress` compara números do save com tolerância de 1e-12, porque a leitura de JSON do motor erra na última casa (o 4.3 também, com mais frequência).
- Android: minSdk 24, targetSdk 36, páginas de 16 KB. Mesmo certificado de assinatura.
- CI e `tools/preparar_ambiente.sh` com o 4.7.2.
- Registro completo: `MIGRACAO_GODOT_4_7_2.md`, `COMPATIBILIDADE_GODOT_4_7_2.md`, `TESTES_POS_MIGRACAO.md`, `CHANGELOG_GODOT_4_7_2.md`.

## 67. Versão 20.5 (Fase 6 do Prompt Mestre 2.0: partidas)

- `MatchEngine`:
  - novos campos: `add1`, `add2`, `et`, `opp_red`, `minute_txt`, `st.off`;
  - todo item da narração e toda decisão levam `mt` (minuto para mostrar: "45+2", "90+3", "105"); `MatchEngine.mlabel(it)` devolve esse rótulo e aceita os itens antigos sem `mt`;
  - bola parada: os lances `special.corner` e `special.freekick` (`data/matches/match_events.json`) substituem um lance comum do meio do jogo e marcam `sp` ("escanteio" ou "falta");
  - provocação: `special.provoke`, com o 5º campo da opção "revide" ou "reclama"; revidar é do tipo `def`, mas nunca dá gol ao adversário;
  - impedimento: `_offside_ch()` por posição em chutes e passes errados (fora da bola parada) e 5% dos gols anulados nos dois lados (λ dos gols ×1,05);
  - acréscimos: intervalo "45+X", placa aos 90 (`fx` "acrescimos"), último lance em 90+1 até 90+`add2` (antes era 88 a 90); apito final em 90+`add2`;
  - prorrogação: `_start_extra_time()` só em copa ou continental empatadas; 2 × 15 com gols de λ 0,32 e 0,3 (ajustados pela força), troca de lado aos 105, um lance de `special.extra_time` entre 98 e 117, fôlego −8; fim aos 120 e depois os pênaltis, como antes;
  - cartões: `temper_mult()` multiplica o risco (revide 45%, reclamação errada 50%, desarme errado 22%) e o vermelho direto (revide 6%, desarme errado 1,2%; suspensão de 2 jogos, técnico −5 e notícia);
  - adversário expulso (6%): força −5 a partir do minuto;
  - estatísticas: cartões incluem os vermelhos; nova linha "Impedimentos".
- Tela da partida: relógio e linhas com `mt`; o relógio vai até 120 na prorrogação; faixas `acrescimos`, `tempo_extra`, `escanteio`, `falta` e `impedimento` (arte que já existia em `assets/fx/faixas/`); título da decisão por tipo de lance. `GoalScene.mtxt()` mostra o minuto dos acréscimos na cena do gol.
- Testes: `_v205_tests` (20 verificações). O teste antigo de rebote passou a variar o dia de cada partida: com a mesma data, as 120 partidas usavam a mesma semente. Cena nova `scenes/tests/match_shots.tscn` (capturas de escanteio, acréscimos e prorrogação).
- O save não muda: os campos novos ficam só na partida em andamento.

## 68. Versão 20.6 (Fase 7 do Prompt Mestre 2.0: cobrança de falta)

- `FreeKickSys` (`scripts/match/freekick.gd`, novo), só com funções puras:
  - `setup(texto, goleiro, rng)` monta a falta: lado pelo texto do lance ("lateral" ou "frontal"; senão sorteado), barreira de 5 (meio) ou 3 (lateral) no lado do gol mais perto da bola, goleiro do outro lado, barreira que pula (40%) e alcance do goleiro;
  - `reach(gk)`: 0,15 + (mergulho − 60) × 0,003 + (posicionamento − 60) × 0,0015, entre 0,08 e 0,24;
  - `judge(fk, mira, efeito, lado da força, acerto)` devolve `mod` (−0,15 a +0,09), `risk` ("barreira", "fora", "defesa" ou vazio), `route` e `angle`. A bola passa no plano da barreira em `(s + mira.x) / 2 + efeito × 0,3`.
- `FreeKick` (`scripts/ui/freekick.gd`, novo) herda de `Shootout`: estádio, gol, goleiro, cobrador e barra de força. Acrescenta a barreira, a mira livre, a barra de efeito com a curva prevista e o voo em curva (Bézier). `FreeKick.play()` chama o motor uma única vez, mesmo se a tela fechar no meio.
- `MatchEngine.choose(idx, fk = {})`: com o resultado do minigame, só o chute direto da falta recebe o `mod` e o `risk`. Sem ele (simular, robôs, stress, testes antigos), os sorteios e os textos são os da v20.5. O resultado ganha `fk` ({route, miss, angle, mod, used}). Novos `_fk_goal_text()` e `_fk_why()`.
- Tela da partida: `_choose()` abre o minigame quando o lance é de falta e a opção é um chute comum (não a jogada especial). Não repete a animação do minicampo depois.
- Calibragem no motor (`scripts/tests/fk_calib.gd`): conversão do chute de falta do Atacante: v20.5 16,4%; com o minigame, sem tocar 14,1%, ao acaso 13,7%, médio 15,7%, bom 20,4%, craque 24,0%. Por isso entrou a base de +0,02 (`FreeKickSys.BASE`).
- O save não muda: a falta só existe durante a partida.

## 69. Versão 20.7 (Fase 8 do Prompt Mestre 2.0: vida pessoal)

- `PersonalSys` (`scripts/career/personal.gd`, novo):
  - `weekly_invite(s)`: 45% por semana. Coloca `pc = {id, t, who, res}` num dia dos próximos 7 cujo tipo esteja em `days` do compromisso. Um convite aberto por vez. Notificação "CONVITE: ...".
  - `option(s)` / `attend(s)`: a opção "Ir: ..." e os efeitos (dinheiro, energia 2 + km/60, técnico −2 ou −1 em dia de treino ou tático, salvo lesionado).
  - `close_day(s, e)`: no fim do dia, convite sem resposta vira `res = "faltou"`, aplica `miss` e, com a chance `arg`, abre uma discussão.
  - `start_arg`, `weekly`, `make_up`: discussão `{who, n, why, sev, day, used}`, crise/tensão do namoro e família abaixo de 30 abrem discussão; esfria em 10 dias.
  - `focus_pen(s)`: 0,03 (leve) ou 0,05 (séria), ×0,5 Frio, ×1,3 Temperamental; zero depois de `mark_used`.
- Ganchos em sistemas existentes (sem contador novo):
  - `GameManager.actions()` agora chama `_day_actions()` e acrescenta "Ir: ..." (2ª opção) e "fazer as pazes" (folga e recuperação). `do_action`: `compromisso` e `pazes`. `end_day()` fecha o convite do dia antes de avançar; `_weekly()` chama `PersonalSys.weekly` e `weekly_invite`; `auto_until_match` para no dia de um compromisso.
  - `LoveSys.daily`: encontro furado e aniversário esquecido abrem discussão séria.
  - `MatchEngine`: `focus` descontado de `tb` (todas as decisões), linha de narração aos 2 minutos, `mark_used` no `finish()`.
  - `CalendarSys.build(s, from_day > 0)`: um convite futuro continua no dia refeito (transferência) se o tipo do dia ainda permitir. Temporada nova começa sem convites.
- Interface: `DayPanel` (aviso do compromisso, "CABEÇA CHEIA" no dia de jogo, "Amanhã: ... + compromisso"), calendário (ícone e texto no detalhe pelo `_personal()` que já existia) e INÍCIO (próximo compromisso e discussão aberta).
- Dados: `data/life/commitments.json` (10 compromissos), carregado em `Data.life.commitments`.
- Save: só ganha `s.pessoal` e o campo `pc` em dias do calendário. O primeiro rascunho usava `s.pers`, que é a personalidade do jogador; o teste de tela pegou o conflito antes da entrega. O stress agora confere que a personalidade continua texto.

## 70. Versão 20.8 (cenas e sprites da vida pessoal)

- `LifeScene` (`scripts/ui/life_scene.gd`, novo) herda de `GoalScene` e reaproveita `_base`, `_big_text`, `_wait` e `_out`. Entrada: `LifeScene.run(host, kind, d)` com `kind` = convite, foi, discussao ou pazes e `d` = {title, sub, who, gid, hero, cols}. Não roda com `Motion.reduced()` nem se outra `LifeScene` estiver na tela.
- O nome `play` não pôde ser usado: `GoalScene.play` é estático com outra assinatura e o Godot recusa a sobrescrita.
- `PersonalSys`: `attend` e `make_up` devolvem `scene` e `sd`; novos `scene_data`, `arg_moment`, `invite_moment` e `last_invite` (estático, preenchido no fechamento da semana).
- `GameManager.end_day()`: compara a discussão antes e depois do dia. Se abriu uma (falta, encontro furado, aniversário esquecido, crise, família), emite `life_moment` com a cena. Na virada da semana, emite o do convite. Antes, só a falta ao compromisso avisava a tela.
- `main._on_life_moment`: com `scene`, toca a cena e mostra o resultado (sem a notificação genérica "momento em família", porque convite e discussão já mandam a deles). `DayPanel._act`: cena antes do resultado de "compromisso" e "pazes".
- `MatchEngine`: a linha da discussão aos 2 minutos ganha `fx: "cabeca"`; `match_screen._add_line` mostra a faixa e chama `_storm_cloud()`.
- Sprites: `tools/life_fx_v208.py` (grade de caracteres → PNG 8x). As metades do coração saem da mesma grade, cortadas por uma fenda em zigue-zague, e encaixam pixel a pixel.
- Save: nada muda.
- `DayPanel._act` guarda `main` antes da cena: se a tela foi trocada durante a cena, o resultado aparece sem o retorno de atualização (achado pelo robô). `last_invite` é limpo depois de virar momento.

## 117. Versão 25.5 (polimento)

- `scripts/ui/shootout.gd`: espaço `EspacoCobrador` (0,1 x a altura do campo + 6 px) entre o campo e a legenda; o cobrador começa com os pés em 1,1 x a altura e cobria o texto.
- `scripts/ui/train_drill.gd`: o aviso do resultado nasce 30 px abaixo do centro do campo (antes 40 px acima e 70 px à esquerda) e não cobre mais "Repetição N de 3".
- Novo `scenes/tests/match_consistency_test.tscn`: 60 partidas simuladas no slot 3 (restaurado no fim); confere melhores momentos e narração contra o placar. 181 OK. Adicionado ao workflow do GitHub.
- Investigado: numa captura antiga, os melhores momentos mostravam um gol num 0 x 0. Não reproduzido (motor e tela coerentes nas duas verificações); o teste novo fica de guarda.
- Sem mudança de save.

## 116. Versão 25.4 (cabeceio em 3D)

- `pixel3d_match_bridge.gd` (`can_interact`): cabeceio e a finalização do escanteio deixam de ser recusados; no escanteio, opções de chute viram `cabeceio`. Na reversão (`match_pitch2d`) o cabeceio continua fora do 3D.
- `pixel3d_goal_lab.gd`: modo `header` (tipo `cabeceio`). `_place_for` põe a cabeçada dentro da área e o cruzamento numa ponta (`cross_from`); fase nova `cross` (`_cross_step`): a bola voa em curva até a cabeça em `CROSS_TIME`, o herói corre e começa o salto `HEAD_HIT` segundos antes; a cabeçada sai de `shooter.head_point()` com velocidade menor e sem efeito. Resultado continua imposto pelo MatchEngine (`_resolve` uma vez).
- `p3d_rig.gd`: animação `cabeceio` (poses `P_HEAD_UP`, `P_HEAD_HIT`, com `_air`, em `GROUNDED`), `HEAD_HIT` e `head_point()`.
- Testes: `header3d_test` novo; `test_runner` troca a verificação "cabeceio fica no minicampo" pela regra nova (cabeçada 3D), mantendo a antiga na chave de reversão, e cobre o escanteio.
- Save: nada muda (SAVE_VERSION igual).

## 115. Versão 25.3 (nomes na narração)

- `match_engine.gd`: `_named(t, side)` troca termos genéricos das chances (`NAME_US`, `NAME_OPP`) por nomes do elenco certo (`_pick_name(role)`, papéis em `ROLE_POS`). Seu elenco: `s.squad` (não na Seleção). Adversário: só o elenco já guardado em `s.opp_sq[opp]` (`_opp_xi()`): nada é criado no save. Só usa `nrng`. Gol do adversário: `GOAL_OPP_N` com `{w}` quando há autor; `who` do item da narração.
- `match_screen.gd` (`_goal_names`): no gol do adversário, a tarja usa o `who` da narração.
- `export_presets.cfg`: `build/*` no `exclude_filter` (capturas de desenvolvimento saíam dentro do APK). Assinatura e versão não mudam.
- `narrated_match_test`: 3 verificações novas (nomes na narração, sorteio intacto, sem elenco guardado o texto antigo e nada no save).
- Save: nada muda (SAVE_VERSION igual).

## 114. Versão 25.2 (estatísticas ao vivo)

- `match_screen.gd`: `live_stats(narr)` (estática) conta finalizações, gols e cartões de cada lado a partir dos itens da narração (`goal`, `chance`, itens do jogador por `kind`/`fx`, "adversário marca", expulsão do adversário). `stats_text()` junta isso com `ms.st` (G, A, passes-chave, desarmes). Nó `PainelEstatisticas` na central da narração, atualizado em `_add_line()`; `EstatisticasIntervalo` no painel do intervalo.
- `match_engine.gd`: o item da narração do lance do jogador guarda `kind` (shot, pass, dribble, def, hold, pen). A sessão da partida não é gravada no save.
- `narrated_match_test`: 3 verificações novas (contagem com narração montada, painel na tela, gols narrados = placar).
- `_pre_kickoff()`: sem minicampo, etapa `TEAM_ALIGNMENT` com o aviso "OS TIMES SE ALINHAM" (0,9 s, pula com toque; não no Turbo nem com animações reduzidas). Antes o apito vinha colado na entrada 3D (o `p3d_stadium_shots` acusou a etapa faltando e a cena ainda saindo).
- Save: nada muda (SAVE_VERSION igual).

## 113. Versão 25.1 (partida narrada)

- `match_screen.gd`: `legacy_pitch()` (estática) lê `SaveManager.settings.match_pitch2d` (padrão `false`, sem botão: chave de reversão). Com ela desligada, `_live()` monta `_narration_card()` (nó `CentralNarracao`, feed `Narracao` com até `FEED_MAX` = 7 cartões `_line_card()`) no lugar de `_legacy_pitch_card()` (o minicampo de antes, intacto). `_live_kick()` concentra o início/retomada da partida.
- `line_kind(it)`: tipo, lado e time de cada item da narração (GOL, JOGADA, CHANCE, SEU LANCE, CARTÃO, ARBITRAGEM, SUBSTITUIÇÃO, NARRAÇÃO); o cartão guarda `tag` e `side` como meta.
- `_live_play()` sem minicampo chama `_narrated_play()`: o relógio corre até o próximo acontecimento (pula com toque, respeita a pausa) e, no lance do jogador, mostra o aviso "SUA VEZ!".
- Estado no placar: `_make_state_lbl()` (nó `EstadoPartida`), `state_text()`, `_refresh_state()` em `_set_min()` e `_set_paused()`; INTERVALO e ENCERRADA forçados no intervalo e no fim.
- Pré-jogo: `_lineup_list()` (nó `EscalacaoLista`) com os dados de `Lineups.mine()` no lugar do `PitchView` de escalação.
- `_choose_inner()`: o resultado do lance não depende mais do minicampo (todas as chamadas a `pitch` protegidas por `is_instance_valid`).
- Testes: `narrated_match_test` (novo, carreira de teste no slot 3, save restaurado). O bloco da partida no `test_runner` roda com a chave de reversão ligada (valida o minicampo antigo). Em `hub2_shots`, as verificações "campo ampliado" e "narração recolhe no lance" valem só na reversão; na partida narrada verificam a central na tela e a barra de pressão recolhida.
- `PitchView` continua no projeto (treino, replay, pênaltis, falta, escalação animada e laboratório usam).
- Save: nada muda (SAVE_VERSION igual; `match_pitch2d` é configuração, não save de carreira, e não é gravada por padrão).

## 112. Versão 25.0 (consistência da partida)

- `pixel3d_play_lab.gd`: `_shot_with_keeper(to, dur, anim, gk_to, id)` lança a bola primeiro (tween sem await) e só depois de `GK_REACT` (0,15 s; no máximo 45% do voo) toca a animação do goleiro e o desloca durante o resto do voo. `gk_reacts` guarda o atraso medido (ms) para os testes. Usado nos chutes de ASSISTENCIA e GOL da construção e no GOLEIRO e GOL_SOFRIDO da defesa (`pixel3d_defense_lab.gd`). O voo da bola na defesa passou de 0,32 s para 0,42 s.
- `match_engine.gd`: IDs únicos (`next_id`, `_new_id()`) em todos os acontecimentos, inclusive prorrogação, rebote e jogada que vira chance. `resolved` + checagem em `choose()` = idempotência (o mesmo ID devolve `{}`). `r.id` no resultado.
- `_space_goals()`: desloca, sem sorteio, os gols simulados para o minuto livre mais próximo (`GOAL_GAP` 6 min entre gols; 2 min longe de um lance do jogador). `_goal_story()` narra a jogada antes (item com `build`) e o gol (item com `who`), com `nrng` próprio (frases não mexem nos sorteios do jogo).
- `event_info()`: estado estruturado do lance pendente (id, tipo, minuto, jogador, equipe, posse, interações, jogável, estado).
- `match_screen.gd`: `_choose()` virou um invólucro com `_lance_open` (sem reentrada); `pause_menu()` e `sim_rest_and_finish()` não agem com lance aberto; `_goal_names` usa `who` do motor. `main.gd` (`live_match_lock`): com lance aberto, as abas não abrem o aviso de sair.
- `test_runner`: bloco "Consistência da partida (v25.0)" com 5 verificações e 1 verificação nova do tempo de reação do goleiro.
- Save: nada muda (SAVE_VERSION igual).

## 111. Versão 24.9 (Campo ao Vivo: marcador)

- `live_field.gd`: `marker` (P3DRig) com `set_marker(on)`, `_marker(dt)` e `tackle_try(force)`. Velocidade `MARK_SPEED` 5,6 m/s; bote a `TACKLE_R` 1,05 m, intervalo `TACKLE_COOL` 1,3 s; chance de 72% (devagar), 42% (correndo) ou 22% (disparo). Sorteio próprio (`_mrng`), sem tocar no da carreira. Eventos `tackle`, `beaten`, `clear`; contadores `goals`, `lost`, `beaten`.
- `marker_kit(hero_kit)`: escolhe entre vermelho, azul e branco o que mais contrasta com a camisa do jogador.
- O marcador fica desligado por padrão; `training_screen.gd` (`open_live_field`) liga. Assim as verificações antigas do `live_field_test` rodam como antes.
- `live_field_test`: 12 verificações novas (76 no total).
- Save: nada muda.

## 110. Versão 24.8 (Football Social: feed dos outros perfis)

- `scripts/career/social_feed.gd` (`SocialFeed`): `build(s)` monta até 8 posts a partir de `s.news` (categoria → autor: clube, imprensa, mercado, torcida, rival, companheiro de `s.squad`). Cada notícia usa um `RandomNumberGenerator` próprio com semente no texto e no dia; `GameManager.rng` não é tocado e o resultado é estável. `handle()` gera perfis sem acento e sem espaço.
- `more_screens.gd` (`_social`): seção "O QUE ESTÃO FALANDO" com cor por tom (elogio, crítica, cuidado, rivalidade); "FEED" virou "SEUS POSTS".
- `scripts/tests/social_feed_test.gd`: 15 verificações (sorteio da carreira intacto, feed estável, autores por categoria, comentários distintos e coerentes, tela, nada novo no save). Entrou na bateria.
- Save: nada muda (`SAVE_VERSION` 3).

## 109. Versão 24.7 (Campo ao Vivo: chute por gesto e goleiro)

- `live_field.gd`: `flick_shot(dir, power)` (15 a 29 m/s, elevação 1,2 a 5,2 m/s) e `flick_from_screen(a, b, dur)`; o gesto conta como chute se durar até `FLICK_T` (0,32 s) e andar pelo menos `FLICK_PX` (70 px). A força vem da velocidade do dedo relativa à altura da tela.
- Goleiros: `_keepers` segura a bola quando um chute do jogador (`_shot_live`) chega à linha dentro do alcance (`KEEPER_REACH` 1,9 m, menor com chute forte, até 2,25 m de altura); evento `save`, contador `stats.saves`.
- `_kick_anim`: a animação "chute" não é trocada pela corrida por 0,45 s.
- `live_field_test`: 9 verificações novas (dois toques parados, arrastar devagar, gesto rápido, força pelo gesto, defesa, gol no canto, chute torto para fora). As 55 antigas não mudaram.
- Save: nada muda.

## 108. Versão 24.6 (gerenciador de carreiras)

- `save_manager.gd`: `slot_saved_at(slot)` (lê o `saved_at` que o arquivo já grava, no fuso do aparelho) e `slot_label(slot)` ("Nome (Pos) · Clube · Temporada N"). Só leitura; `SAVE_VERSION` continua 3.
- `menu_screen.gd` (vale também para `menu3d_screen.gd`, que herda dele): `_confirm_delete` → `_confirm_delete2` → `_delete`; `_confirm_overwrite` mostra o rótulo. `delete_slot` continua apagando só `slot_N.json`, `.bak` e `.tmp` do espaço escolhido.
- `scripts/tests/slots_test.gd` + `scenes/tests/slots_test.tscn`: guarda os saves existentes, cria carreiras nos espaços 1 e 2, apaga o 1 pelo fluxo do menu (cancelar, continuar, confirmar) e confere o espaço 2 byte a byte; devolve os saves no fim. Entrou na bateria.
- O robô (`monkey`) já evitava botões "APAGAR".

## 107. Versão 24.5 (comemorações novas e câmeras)

- `p3d_rig.gd`: animações `aviao`, `silencio` e `danca` (poses `P_PLANE_SOFT`, `P_SHH`, `P_SHH2`, `P_DANCE_A`), incluídas em `CELEBRATIONS`, `GROUNDED` e `ANIM_EXPR`. `goal_fx_test` passa a verificar os pés no chão das 9 comemorações (24 verificações).
- `pixel3d_goal_lab.gd`: câmera `celebrate` com raio 6,2, altura +0,95 m e mira em 1,35 m (antes raio 4,2, colada no corpo); `orbit` com raio 8,0 e campo de visão 44°.
- `menu3d_screen.gd`: título do carrossel com `OVERRUN_TRIM_ELLIPSIS`. `training_screen.gd`: texto do Campo ao Vivo sem "protótipo".
- A animação continua sem decidir nada: o resultado vem do MatchEngine.
- Save: nada muda.

## 106. Versão 24.4 (chutes, impedimento, câmeras e ritmo do lance 3D)

- `MatchEngine.choose()` (ramo do chute que não vira gol): com intenção vinda do gesto, o sorteio de defesa é multiplicado por `SAVE_ROLL_ON_TARGET` (0,55, gesto no alvo) ou `SAVE_ROLL_OFF_TARGET` (1,3, gesto torto). O impedimento no chute usa `OFFSIDE_SHOT_K` (0,6). A probabilidade de gol e o número de sorteios não mudam (as sementes antigas dão o mesmo placar quando o lance vira gol).
- Medição (160 partidas por caso, Atacante, gesto bom): antes 17% gol, 28% defesa, 35% fora, 7% trave, 12% impedimento; depois 17% gol, 55% defesa, 19% fora, 3% trave, 7% impedimento.
- `pixel3d_goal_lab.gd`: impedimento forçado mira no gol e é marcado 0,12 s depois do chute (`_call_offside`), com apito e o texto "A BANDEIRA SUBIU ANTES DO CHUTE". A animação continua sem decidir nada: o resultado vem do MatchEngine.
- Câmeras: `orbit` com raio 7,6 e centro puxado para o atacante; `swipe` (modo 0) mais afastada; `miss` atrás do ponto do chute, olhando para o gol.
- Ritmo: na partida, lance sem gol espera 0,9 s (antes 1,3 s) e 1,5 s no quadro final (antes 2,2 s).
- Aquecimento dos efeitos (`FX_WARM_FRAMES` = 3): vinheta e rastro são desenhados transparentes antes do chute para compilar os shaders (renderizador de compatibilidade compila no primeiro desenho).
- Testes: `shot_logic_test` novo (6 verificações); `goal_cine_test` ganhou o cenário de impedimento e a verificação do aquecimento.
- Save: nada muda.

## 105. Versão 24.3 (Central Oficial mais rápida)

- `Studio.items()` (`scripts/core/studio.gd`): ordena por data e desempata pela posição em `news.json` (a mais nova vem antes). `sort_custom` não é estável, e notícias do mesmo dia podiam sair fora de ordem.
- `studio_screen.gd`: a lista usa `lazy_list()` (v23.0): 8 linhas na hora e 6 por quadro. Na auditoria de toque, a Central caiu de cerca de 218 ms para 105 ms para abrir (computador de testes).
- Teste novo `studio_test` (7 verificações), incluído na bateria.
- Save: nada muda.

## 104. Versão 24.2 (Visual Upgrade 2.0, Fase 12: bateria completa e correções)

- `pixel3d_goal_lab.gd`: `static var alto_cap` (só na memória) é ligado quando o `ALTO` cai para `EQUILIBRADO`. `static func maxima_profile()` devolve `ECONOMICO` se `auto_profile` já marcou aparelho fraco, `EQUILIBRADO` se `alto_cap`, senão `ALTO`. Usado por `play_match` do lance do gol, `pixel3d_play_lab.gd` (e o de defesa, que herda) e `live_field.gd` para a configuração `maxima`.
- `pixel3d_goal_lab.gd`: `play_match` zera `_fps_hist`, `_fps_frames` e `_fps_time` e ignora as `FPS_WARMUP` (2) primeiras amostras de 0,5 s. Antes a média carregava amostras de antes do lance e do carregamento.
- `profiles_test`: 37 → 45 verificações (queda simulada com média de 12 q/s, lembrança da queda no lance seguinte, mesmo caminho nos outros cenários, aparelho fraco, nada no save, medição zerada a cada lance).
- Robô (`monkey`) com sementes 11, 23 e 41, 1.500 passos cada: 0 problemas.
- Save: nada muda.

## 103. Versão 24.1 (Visual Upgrade 2.0, Fase 11: perfis BAIXA / MÉDIA / ALTA)

- `PROFILES` de `pixel3d_goal_lab.gd`, `pixel3d_play_lab.gd` (e `pixel3d_defense_lab.gd`, que herda), `pixel3d_stadium_lab.gd` e `live_field.gd` ganham `ALTO`: `shrink` 3 (igual ao EQUILIBRADO), sombra, neblina, brilho, contorno, `crowd` 2200 (lance do gol) ou 1750, `particles` 1,3 e `shadow_hi`.
- `P3DWorld.apply_profile()`: com `shadow_hi`, o sol usa `SHADOW_PARALLEL_2_SPLITS` e alcance de 48 m; sem, `SHADOW_ORTHOGONAL` e 36 m (como antes).
- Configuração `lance3d_q`: os valores guardados continuam (`auto`, `economico`, `alta`) e ganham `maxima` → perfil `ALTO`. `Lance3D.QUALITY_CYCLE`, `QUALITY_TXT` e `next_quality()` centralizam o ciclo e os nomes (BAIXA, MÉDIA, ALTA); valor desconhecido volta para `auto`. `more_screens.gd` usa os dois.
- `pixel3d_goal_lab.gd`: na partida, `ALTO` com média abaixo de 28 q/s desce para `EQUILIBRADO` (sem marcar `auto_profile`). O botão de perfil do laboratório percorre ALTO → EQUILIBRADO → ECONÔMICO.
- Teste novo `profiles_test` (37 verificações: tabelas dos quatro scripts, mesmo pixel no ALTO, ECONÔMICO inalterado, ciclo e nomes da configuração, sombra em 2 faixas só no ALTO, torcida maior no estádio grande). Imprime quadros/s do computador de testes, marcados "não medido em aparelho".
- Save: nada muda (a configuração fica em `settings.json`, só ganha um valor novo no campo que já existia).

## 102. Versão 24.0 (Visual Upgrade 2.0, Fase 10: interface e efeitos discretos)

- `pixel3d_goal_lab.gd`: `_update_fx_ui(delta)` roda depois de `_update_camera` em `_process`.
  - Rastro: `RastroDaBola` (`MeshInstance3D` com `ImmediateMesh`, `top_level`, sem sombra, material sem luz e com transparência), faixa de triângulos virada para a câmera com os últimos `TRAIL_N` (12) pontos da bola, largura até 0,7·R e alfa 0,38·a². Liga com `ball.flying`, velocidade acima de `TRAIL_MIN_SPEED` (14 m/s), fora do `reduced` e do ECONOMICO; desliga tirando 2 pontos por quadro. `trail_count` exposto para os testes.
  - Vinheta: `VinhetaCameraLenta` (`ColorRect` com shader de canvas, logo acima do `SubViewportContainer` e abaixo dos textos). `vignette_k = clamp((1 − time_k)/0,6)·0,5`, zero com `reduced`.
  - Aviso do swipe: alfa `0,8 + 0,2·sin(3,4·t)` na etapa C (1 com `reduced`).
  - `_show_banner()`: na primeira vez, o letreiro entra de 1,35× para 1× (TRANS_BACK, 0,32 s) com fade de 0,18 s; com `reduced`, só o fade.
- `goal_cine_test` ganha 8 verificações (rastro aparece e some, letreiro assenta, vinheta segue a fórmula, sem vinheta depois do lance, aviso pulsa, movimento reduzido sem nada disso, ECONÔMICO sem rastro). Com `CINE_OUT`, salva também `rastro.png`.
- Save: nada muda.

## 101. Versão 23.9 (Visual Upgrade 2.0, Fase 9: câmera e faixa do gol)

- `pixel3d_goal_lab.gd`: enquadramento `net_back` (atrás do fundo da rede, na linha de `_goal_at`, olhando para o campo; FOV 52 para caber no retrato). Na etapa E, com gol, `cine` e sem `reduced`: 0,5 s em `goal_side` e 0,8 s em `net_back` (a etapa continua com 1,3 s). `_goal_at` guarda onde a bola cruzou a linha; `shot_log` registra os enquadramentos.
- Faixa `FaixaDoGol` (`PanelContainer`, âncora 0,66 da altura, entra deslizando): `_show_strip()` chamada por `_show_banner()`. Lê `opts.scorer`, `opts.minute`, `opts.assist` e `opts.score_fn` (Callable → [mandante, gols, gols, visitante]); `play_match()` zera os dados a cada lance (a cena é reaproveitada). `strip_text` exposto para os testes.
- `match_screen._lance3d_opts()`: passa `scorer` (`nick` ou `n`), `minute`, `assist` (`res.fx == "assist"`) e `score_fn = _score_now` (lê `ms.sc` e `ms.home`).
- Teste novo `goal_cine_test` (19 verificações: sequência da câmera, câmera atrás da rede com o gol no quadro, faixa com autor/minuto/placar, defesa sem faixa, assistência, cena reaproveitada, movimento reduzido, a cena não altera placar). Com `CINE_OUT` salva a foto `rede_atras.png`.
- Save: nada muda.

## 100. Versão 23.8 (Visual Upgrade 2.0, Fase 9: rede e comemorações)

- `P3DWorld`: a rede vira uma malha de molas (`NET_NU` 18 × `NET_NV` 7, onda com `NET_C2` 45, mola de volta `NET_K` 18, amortecimento `NET_DAMP` 3,2, passo fixo `NET_SUB` 1/120 s). `_net_d`/`_net_v` guardam deslocamento e velocidade; `_net_sim(dt)` roda em `step()`.
  - Bordas presas: traves (i = 0 e i = NU) e chão (k = 0); o travessão fica livre. Deslocamento limitado a −0,25…0,9 m.
  - `net_hit()` soma um impulso gaussiano no ponto do gol; `net_disp_at(x, y)` (bilinear) e `net_peak()` são públicos. `_bulge()` usa `net_disp_at`.
  - Assenta quando a energia fica abaixo de 0,006 depois de 0,5 s; trava de segurança zera tudo em 3 s.
- `P3DRig`: poses `P_KNEE_SLIDE(2)`, `P_ARMS_CROSS(2)`, `P_POINT(2)`; animações `joelhos` (2,3 s), `cruza_bracos` (2,1 s) e `aponta` (2,3 s); as duas últimas entram em `GROUNDED`. `CELEBRATIONS` e `pick_celebration(detail, rng)` (ângulo → aponta, rasteiro → joelhos, trave → cruza_bracos, senão sorteio).
- `pixel3d_goal_lab.gd`: `celebration` escolhida em `_celebrate` depois do resultado; `joelhos` desliza com ease-out por 1,3 s. `pixel3d_play_lab.gd`: o autor do gol usa `pick_celebration` (joelhos vira `comemora`, porque ali ele está parado).
- Teste novo `goal_fx_test` (rede: pico, propagação, limite, assentamento, bordas presas, dois chutes; comemorações: existem, joelho no chão sem afundar, pés no chão, variedade, escolha por tipo, mesma semente = mesmo resultado, escolha depois do resultado). Ferramenta de foto `cel_shots`.
- Save: nada muda.

## 99. Versão 23.7 (Visual Upgrade 2.0, Fases 7 e 8)

- `P3DRig.step(dt)`: nas animações de `GAIT` (caminha, corrida, sprint, drible), avança `distância do corpo / GAIT.v` (no máximo 3·dt, dividido por `speed_scale`); abaixo de 0,25 m/s usa o dt (corre no lugar). `_gait_speed` guarda a última velocidade medida.
- `P3DRig.play()`: de passada para passada, a nova começa na mesma fração do ciclo (`seek`), e a mistura é convertida pela razão velocidade/`GAIT.v` para durar o mesmo tempo real.
- Animações das passadas assadas a 90 quadros/s com `_gait_overrides()`: IK de 2 ossos (`leg_ik`), trajeto do pé `_foot_path()` (apoio linear de −r a r; voo em Hermite `r·(8s³ − 12s² + 2s + 1)` com tangentes iguais ao apoio; altura `lift·sin(πs)`) e quadril baixo o bastante para as duas pernas alcançarem o chão.
- `GROUNDED` (idle, preparo, comemora, lamento, aplaude, taca, taca_loop, pula, vitoria, alonga, pose, giro, espera): `_ground_overrides()` põe a sola mais baixa em `GROUND_Y` (−0,015) e soma `_air` das poses (pulos de verdade).
- `SOLE` (meio da sola no espaço da canela) e `GROUND_Y` públicos; os testes usam os dois.
- `LiveField`: a passada não é mais acelerada por conta própria (`speed_scale = 1`). `LoadingStage3D`: passadas recebem o dt real (k só parado no lugar e no chute); misturas 0,18 / 0,12 s.
- Fase 8: `P3DArt.ball_tex()` 64×32 (12 pentágonos nos vértices do icosaedro, costura cinza); `P3DBall` esfera 16×10; `PlayerLook.parts()` do goleiro com luva 0,155×0,17×0,13, punho `gloves2` e cotoveleira `shirt2`, faixa no peito; `P3DRig.set_kit` papéis `gloves2` (luva escurecida 0,45) e `badge` (#ffd21f); `REF_PARTS` quando `kit.ref` (distintivo, bolso, cordão, apito, relógio); `REF_KIT` com `shirt2`, `badge` e `ref`.
- Testes novos: `gait_test` (deslizamento < 20% nas passadas, câmera lenta, goleiro, pés no chão nas animações paradas, comemoração, pulos, mistura em tempo real e as checagens da Fase 8). `loading3d_test` vira verificação ("pé de apoio desliza menos de 20%", pé no chão = até 8 mm, o mesmo critério do `gait_test`). `live_field_test` mede andando e em sprint no campo ao vivo.
- Ferramentas de foto: `gait_shots` (`GAIT_OUT`) e `kit_shots` (`KIT_OUT`).
- Save: nada muda.

## 98. Versão 23.6 (Visual Upgrade 2.0, Fase 6: luz)

- `P3DWorld`: novo `fill: DirectionalLight3D` ("Preenchimento"), criado em `_build_env()` logo depois do sol: `shadow_enabled = false`, `light_specular = 0`.
- Cor e força por horário em `FILL_COLORS` / `FILL_ENERGY` (noite `#7286c8` 0,30; dia `#bcd4ff` 0,22; tarde `#9a8ad8` 0,32). Em `_apply_sky()`:
  - nublado ×1,3 e chuva ×1,35, com a cor puxada para cinza;
  - calor puxa para `#ffe6c0`;
  - a rotação acompanha o sol: `y = sol.y + PI`, inclinação −34°.
- `apply_profile()`: a sombra continua vindo de `p.shadows` (EQUILIBRADO liga, ECONOMICO desliga); o preenchimento nunca faz sombra.
- Testes: `p3d_atmos_shots` ganha as checagens da Fase 6:
  - o preenchimento não faz sombra e é mais fraco que o sol;
  - frio à noite e claro de dia;
  - frio contra o sol quente à tarde;
  - vem do lado oposto;
  - a sombra segue o perfil;
  - no ECONÔMICO não há sombra;
  - os `PROFILES` dos quatro campos 3D só têm sombra fora do ECONOMICO.
- Save: nada muda.

## 97. Versão 23.5 (Visual Upgrade 2.0, Fase 5: estádios)

- `P3DWorld._stand_back()` e `_stand_side()`:
  - degrau `i` escurece `0,035 * i`;
  - escadas a cada `AISLE` (12 m) a partir do meio da arquibancada (`_in_aisle()` tira os lugares da torcida nelas);
  - mureta da frente (`#151821`) com filete na cor `_accent()` (primeira cor de `atmos.home`) e parede de fundo.
- Placas: moldura contínua atrás, filete claro em cima e, fora do pequeno, placas nas laterais (x = ±35,6, de z = 3 a 34).
- Refletores: a moldura vai na malha das arquibancadas; as lâmpadas (`Refletores`) são uma grade de caixas por painel (`cols = long / 0,8`, `rows = altura / 0,65`). Brilho: `pixel_size` 0,9 → 0,6 (pequeno 0,6 → 0,42).
- Tudo continua em duas malhas (arquibancadas e refletores); só sobem os vértices.
- Testes: `p3d_atmos_shots` +3 checagens da Fase 5 (lâmpadas separadas, ninguém nas escadas, mureta na cor da casa).
- Save: nada muda.

## 96. Versão 23.4 (Visual Upgrade 2.0, Fase 4: gramado e linhas)

- `P3DArt.grass_tex()`: 128x128 px = `GRASS_TILE_M` (44 m); o pixel continua com 0,34 m. Faixas de 16 px (5,5 m), ruído por pixel ±0,02 (era ±0,035), manchas de uma grade periódica 4x4 interpolada (sem costura). `P3DArt.grass_uv(w, h)` dá a escala de UV; `P3DWorld` e `LiveWorld` usam.
- `P3DArt.ground_line()` grava no UV de cada vértice o deslocamento lateral (x, z). `P3DArt.line_mat()` (ShaderMaterial, sem luz, cor por vértice) mede no vertex shader quantos pixels meia largura ocupa e alarga a linha até `min_half_px` (0,75 px; no máximo 6x). As linhas de `P3DWorld` e `LiveWorld` usam esse material no lugar de `vcol_mat(true)`.
- Custo: textura de 49 KB, geração em ~9 ms; o vertex shader das linhas é trivial. Primeira compilação do shader ~1 s (depois fica no cache). Medido nos testes: estádio grande com chuva 43,3 quadros/s e entrada 47,4 (na 23.3: 42,0 a 45,5 e 43,8).
- Testes: `loading3d_test` +4 checagens da Fase 4 (50 no total).
- Save: nada muda.

## 95. Versão 23.3 (Visual Upgrade 2.0, Fase 3: uniformes)

- `PlayerLook._kit_trim()` (em `parts()`, para todo jogador): gola (`spine`, `shirt2`) quando o estilo não tem gola própria; punho (`arm_*`, `shirt2`) fora do goleiro e dos estilos com punho próprio (`classico`, `personalizado`, `moderno` ou manga longa); faixa da meia (`shin_*`).
- A faixa da meia tem papel próprio, `sock_band`. A cor sai de `PlayerLook.sock_band_color(camisa, segunda cor, meia)`: a segunda cor, ou a da camisa quando a segunda é parecida demais com a meia (no uniforme listrado do herói, meia e segunda cor são pretas e a faixa seria invisível).
  - `P3DRig.set_kit()` e `AvatarArt._role_colors()` pintam o papel novo.
- `P3DRig`: `number_lbl.outline_size = 5` e `outline_modulate` = camisa escurecida (número claro) ou clareada (número escuro).
- Custo: até 5 blocos a mais por jogador (caixas simples com o mesmo material de bloco).
- Testes: `loading3d_test` ganhou 6 checagens da Fase 3 (46 no total).
- Save: nada muda. `SAVE_VERSION` continua o mesmo.

## 94. Versão 23.2 (Visual Upgrade 2.0, Fase 2 + carregamento completo + menu novo)

- `P3DArt.block_mat(c)`: material dos blocos dos jogadores.
  - Toon, com `disable_receive_shadows`, para o corpo não receber a sombra do refletor.
  - Contorno `box_outline_mat()`: shader que faz `VERTEX += sign(VERTEX) * width`, com casca fechada nos cantos. Só serve para caixas centradas na origem.
  - `set_outline()` alterna entre os dois contornos pelo meta `box`.
  - `P3DArt.mat()` não mudou: traves e bola continuam com o contorno antigo.
- `P3DRig.set_kit()` usa `block_mat`. A placa do rosto também tem `disable_receive_shadows`.
- Testes: `loading3d_test` (+4). `visual_audit_probe` com `palco=1`.
- Save: nada muda.

### 94.1 Carregamento completo (decisão do dono, substitui a regra "sem tempo mínimo" da 23.1)
- `loading_screen_3d.gd`:
  - `seq_t` conta o tempo da sequência, e só depois que a abertura do estúdio sai (`_sting_on()`);
  - o fim do carregamento real marca `loaded`, sem sair na hora;
  - quando `loaded` e o ciclo do palco chega a 9 s, chama `stage3d.finish()`; em seguida `_finish()` mostra 100% e "concluído", espera 0,7 s na pose e troca para o menu;
  - a barra desenha `min(real, seq_t / 9)` e nunca passa do real.
- `LoadingStage3D`: `CAM_DIST` 11 → 8 e `CAM_H` 2,0 → 1,7.
- `loading3d_test`: em vez de "sem espera depois do fim", confere sequência ≥ 8,9 s, chute, pose `ld_cruza` e troca menos de 1,4 s depois da pose (40 checagens).

### 94.2 Menu principal novo
- `scenes/menu/menu_3d.tscn` + `scripts/ui/screens/menu3d_screen.gd`.
  - Herda `menu_screen.gd`, de onde vêm os espaços, `_load`, `_start` e as confirmações.
  - Fundo: `LoadingStage3D` com `menu = true` (modo vitrine).
    - `_menu_setup()` posiciona o jogador, cria a estátua (`P3DRig` cinza, escala 3,4) e a câmera fixa com balanço leve.
    - `auto_step` faz o palco avançar no próprio `_process`, porque o `_process` da `Screen` é da inércia da rolagem.
  - `_career_go(alvo)`: entra pelo mesmo fluxo oficial do CONTINUAR (`_load` herdado: carrega o save e chama `main.enter_career()`) e, 0,75 s depois no INÍCIO, faz `main.go(alvo)`. Não chama `load_slot` nem `enter_career` por conta própria (regra do `nav_audit`).
    - Alvos: COMPETIÇÕES → `club` (classificação); MERCADO → `transfers`; SOCIAL → `social`; PERSONALIZAR → `inventory`; sino → `notifs`.
    - Sem save, só mostra um aviso.
  - Presente e carta abrem a Central Oficial.
  - O carrossel usa as 3 novidades de versão mais alta de `Studio.items()` e um `Timer` de 1 s.
- `scripts/ui/menu_icon.gd` (`MenuIcon`): ícones vetoriais desenhados em `_draw`.
- `main.menu_scene()`: configuração `menu` ("novo" é o padrão, "classico" o anterior). `go("menu")` recarrega a cena pela escolha.
- `CrashGuard`: etapa `menu3d`. Se o jogo cair, grava `menu = "classico"`.
- Configurações > Interface: chips NOVO / ANTERIOR.
- Testes:
  - `menu3d_test` (novo, 48 checagens);
  - `nav_audit`, `hub2_nav` e o bloco Interface do `test_runner` fixam `menu = "classico"`, porque verificam os atalhos do menu anterior;
  - o `test_runner` mantém `menu = "classico"` até o fim e devolve a escolha antiga antes do RESULTADO. Com o menu 3D por baixo (renderização por software nos testes), duas checagens que medem quadros do campo 2D falhavam por lentidão (câmera no chute, bola nas luvas). Com o menu anterior por baixo, as duas passam (prova: execução `menuclassico_test_runner`). As checagens não mudaram;
  - os tempos de espera pelo menu subiram para 16 s (abertura completa).
- Save: nada muda. `menu` e `loading` são configurações, fora dos saves.

## 93. Versão 23.1 (tela de carregamento 3D)

- `scripts/loading/loading_stage_3d.gd` (`LoadingStage3D`): SubViewport próprio com `P3DWorld` (porte grande, noite), `P3DRig` e `P3DBall`. Três animações novas na biblioteca compartilhada do rig: `ld_olha`, `ld_olha_gol` e `ld_cruza` (braços cruzados).
  - O roteiro de 9 s é dirigido por tempo (`step(dt)`), não por timer. A posição vem da integral de uma curva de velocidade tabelada a 240 Hz, e a mesma curva dá a velocidade da passada.
  - O chute dispara no quadro de contato do `chute` (`KICK_HIT`).
  - `finish()` leva à pose de braços cruzados sem andar mais. `set_low()` troca para o perfil econômico.
- `scripts/loading/loading_screen_3d.gd` herda a tela anterior (`loading_screen.gd`) e reaproveita a fila de carregamento dela (`_fill_queue`).
  - As cenas vão para `load_threaded_request`, e o progresso pondera os itens da fila com o progresso das threads.
  - `_set_progress` só sobe o valor real. A barra segue o real sem passar dele.
  - Não existe tempo mínimo.
- `main.loading_scene()` escolhe a tela pela configuração `loading` ("3d" é o padrão, "classico" a anterior). Se o arquivo 3D faltar, cai na anterior.
- `CrashGuard`: etapa `loading3d`. Se o jogo fechou nela, a próxima abertura grava `loading = "classico"` e avisa.
- Configurações > Interface: chips 3D / ANTERIOR.
- Testes: `loading3d_test` (novo). `test_runner`, `loading_shots` e `intro_shots` fixam `loading = "classico"` no bloco que verifica a tela anterior; o `test_runner` confere também que a 3D é a padrão.
- Save: nada muda. `SAVE_VERSION` continua 3.

## 92. Versão 23.0 (gameplay ao vivo, Fase 1, e menos travamentos)

- Começa a transformação da partida em jogo de verdade, com plano em 7 fases (`GAMEPLAY_AO_VIVO.md`). Fase 1: `scripts/live/` com `LiveWorld`, `LiveBall` e `LiveField` em `scenes/live/live_field.tscn`.
  - Entrada pelo Treino (CAMPO AO VIVO). É um treino livre e não grava nada.
  - Aproveita o estádio, os bonecos e a bola dos laboratórios 3D, por herança. Nada foi copiado.
  - Movimento por toque, sem joystick. A câmera calcula o enquadramento para o jogador e a bola caberem juntos.
  - O MatchEngine e a partida narrativa não mudaram.
- `Screen.lazy_list()`: a loja e as conquistas montam as listas aos poucos, sem travar a abertura da tela.
- `PitchView.net_hit/net2_hit`: a rede segura o estufamento por 0,1 s.
- Testes: `live_field_test` (novo). Sondas: `perf_probe`, `screen_cost`, `shop_probe`.
- Save: nada muda. `SAVE_VERSION` continua 3.

## 91. Versão 22.9 (Player Creator 2.0)

- Novo: `scripts/player_creator/player_look.gd` (`PlayerLook`), `avatar_art.gd` (`AvatarArt`), `creator_screen.gd`; `scenes/creation/creator.tscn`; `data/players/creator_library.json`.
- `main.gd`: rota `creator` (fora da carreira, estado `CREATING_PLAYER`, fundo `vestiario`).
- `menu_screen.gd`: NOVA CARREIRA vai para `creator` (ou `creation` com `settings.creator == "classico"`); rosto do espaço por `Assets.slot_face(meta)`.
- `creation_screen.gd`: `class_name CreationScreen`, `static start_career(main, opts)`.
- `game_manager.gd`: `s.hero = "PC"` quando `opts.look`; `s.look`, `s.pos2`, `s.nasc`; `s.nat` validada em `national_colors`.
- `save_manager.gd`: `meta_of()` leva `look`; `migrate()` passa `s.look` por `PlayerLook.sanitize` nas carreiras `PC`.
- `assets.gd`, `hero_anim.gd`, `match_screen.gd`, `season.gd` (seleção nunca enfrenta a própria nacionalidade), labs 3D (`apply_look`), `more_screens.gd` (escolha do criador).
- `p3d_rig.gd`: esqueleto e peças vêm de `PlayerLook.joint_offsets/parts` (sem look = boneco antigo idêntico), `apply_look`, `set_expr`, `ANIM_EXPR`, 7 animações.
- Nenhum campo novo em carreiras antigas; `SAVE_VERSION` continua 3.

## 90. Versão 22.8 (carregamento, sons e acabamento)

- `AudioManager`: SFX novos; `_rain` (segundo player no barramento Ambient), `keep_rain()`, `rain_playing()`, `_process` com fade; escolha de canal pelo maior `get_playback_position()`.
- `P3DWorld.step()`: `AudioManager.keep_rain()` com a chuva visível; `cam_flashes.emitting = excite > 0.55` (com perfil que permite brilho).
- `loading_screen.gd`: `stage_l`, `_update_stage()`, `_milestone()`, `_process()` (reflexo, flashes, poeira).
- Nada novo no save.

## 89. Versão 22.7 (Fase 05: estádios, torcida, clima e grande final)

- `match_screen._lance3d_opts()`: chave nova `atmos = P3DAtmosphere.of(ms, s)`; os laboratórios chamam `world.set_atmosphere()` (remonta o estádio só se porte ou cores mudarem).
- `match_screen._pre_kickoff()`: com `Stadium3D.enabled()` e velocidade normal, `Stadium3D.play(overlay, _stadium_opts("entrada" | "curta"))` dentro da etapa PLAYER_ENTRANCE; `entered` true pula o cinema 2D e o minicampo começa do alinhamento.
- `match_screen._finish()`: título → `Stadium3D.play(overlay, _stadium_opts("cerimonia"))`; se false, `GoalScene.play_end("titulo")` como antes.
- `ImmersiveModeManager.ACTIVITY_LAYERS` inclui "Estadio3D".
- Nada novo no save.

## 88. Versão 22.6 (Fase 04: defesa em 3D)

- `match_screen._choose()`: `def3d := P3DDefenseBridge.can_interact(ms, i)` (só se não for falta, chute 3D nem jogada 3D); abre `Defense3D.play_live(overlay, opts, resolve)`; `resolve` chama `ms.choose(i, {}, intent)` uma vez (intenção vazia vira `intent_neutral()`). `o3d = Defense3D.last_result` quando a defesa foi mostrada.
- `MatchEngine.choose()`: `def_intent` (kind "def", sem tag nem bola parada) → `imod = P3DDefenseBridge.intent_mod()`; `card_ch = minf(0.22 * tm * foul_mult, 0.6)` e `direct_red` com o mesmo peso (1.0 sem intenção: igual à 22.5; o número de sorteios não muda); `r.defense = _def_info()`.
- `_def_info()`: hash do estado → resultado, goleiro (`KeeperSys.of(clube, T)` → `keeper_action`), reposição; contra-ataque insere `special.counter` em `ev` (só na cena 3D, `chain_used < CHAIN_MAX`).
- `P3DRig._anim()`: trilha de rotação do quadril ("_hr", identidade quando ausente).
- Nada novo no save; o modo da defesa 3D usa `settings.lance3d_play` (o mesmo das jogadas).

## 87. Versão 22.5 (HUB 2.0: experiência imersiva)

- `main.go()` chama `imm.on_go(de, para, tela_antiga)` (guarda rolagem e origem) e `imm.layout(tela, barras)` → `{top: full/hub/ctx/none, nav, profile}` → `_apply_layout()`. `relayout()` refaz o layout quando a tela muda de estado (partida começa/termina).
- `_build_top()` tem três formas: clássica (a de antes), `_build_hub_top()` e `_build_ctx_top()`. Sino, saldo e XP viraram funções reaproveitadas pelas três.
- `_back()`: atividade aberta → nada; partida ao vivo → `pause_menu()`; HUB 2.0 → `imm.back_target()` (pilha de origem → destino da tela via `back_to` → `PARENT` → HUB); clássica → regra antiga.
- `Screen.back_button(to)`: guarda `back_to`; no HUB 2.0 não desenha o botão (o VOLTAR fica na barra de contexto).
- `match_screen`: `_board_hub2()` / `_board_classic()`, `_pitch_h()`, `_hero_card()`, `_focus_ui()`, `pause_menu()` + `paused` (relógio, minicampo, narração e próximo lance esperam).
- `settings.ui_hub` ("hub2"/"classico") e `settings.android_fs` ("sempre"/"atividades"): preferências, não save.

## 86. Versão 22.4 (Fase 03: construção de jogadas em 3D)

- Fluxo: `match_screen._choose` → `P3DPlayBridge.can_interact` → `Play3D.play_live(host, opts, resolver)` → gesto ou botão → `resolver(intent)` → `MatchEngine.choose(i, {}, intent)` → a cena mostra `outcome_of(res)`.
- `res.play = {kind, type, dispute, chain, mate}` vive só durante a partida.
- Jogada armada: `_play_info` insere em `ev` uma decisão do banco `special.buildup` (no máximo `CHAIN_MAX` = 2 por partida, contador `chain_used` só da sessão).
- FINALIZAR: `_play_finish` → `_auto_finish` → a próxima decisão abre o chute 3D (Fase 02).
- Nova chave em `settings` (preferência, não save): `lance3d_play` ("importantes" / "sempre" / "nunca").

## 85. Versão 22.3 (Fase 02: finalização 3D interativa)

- Fluxo: `match_screen._choose` → `P3DMatchBridge.can_interact` → `Lance3D.play_live(host, opts, resolver)` → gesto → `resolver(intent)` → `MatchEngine.choose(i, {}, intent)` → a cena mostra `outcome_of(res)`.
- O resolvedor é embrulhado para rodar uma única vez; depois do lance ele não chama mais o motor.
- Sem gesto até o tempo acabar, o herói chuta sozinho (intenção vazia: chance original).
- Novas chaves em `settings` (preferências, não save): `lance3d_ctrl`, `lance3d_cine`, `lance3d_fx`, `lance3d_q`.
- Nada da cena 3D vai para o save; `res.intent`, `res.saved` e `res.post` vivem só durante a partida.

## 84. Versão 22.2 (estabilidade no celular)

- `CrashGuard`:
  - `start(settings)`, chamado no `SaveManager._ready`;
  - `enter/leave(stage)`, com as etapas "boot", "notif" e "lance3d";
  - `clear()`, chamado na pausa e no `_exit_tree`;
  - `native_off()` e `take_notice()`;
  - desligado nas cenas de teste.
- `Assets.trim()`: chamado 0,6 s depois de cada `main.go()`, só acima de 90 texturas, e solta as mais antigas sem dono até 60.
- O APK da 22.2 não passa por `tools/android_notify/inject.py`.

## 83. Versão 22.1 (finalizações em 3D dentro da partida)

- `scripts/match/lance_3d.gd` (`Lance3D`):
  - `enabled()`;
  - `outcome_of(kind, res)`: transforma o lance já resolvido em GOL, DEFESA, ERRO ou "" (sem cena);
  - `kit_for()`;
  - `play(host, opts)`: abre a cena por cima, acompanha até FIM com limite de 20 s, devolve o resultado e some sozinha.
- `pixel3d_goal_lab.gd`:
  - novo modo partida, com `play_match`, `forced`, `forced_shot()`, `_forced_from_aim()`, `_run_match()` e `_match_fast()`;
  - na partida, o goleiro não toca a bola em GOL e ERRO e tem contato garantido em DEFESA, e o "goal" vira defesa em cima da linha se for preciso;
  - os pontos da bola e do atacante viraram variáveis (pênalti ou jogada dentro da área);
  - `auto_profile` cai para o perfil econômico abaixo de 26 FPS.
- `match_screen._choose()`: com o 3D, o minicampo toca por baixo sem esperar, a cena 3D toca por cima, e a `GoalScene` e o replay 2D desse lance ficam de fora (a comemoração já foi no 3D). `_lance3d_opts()` monta os dados da cena.
- `more_screens`: chip "Lances em 3D na partida" (`settings.lance3d`, padrão ligado).
- Testes: bloco v22.1 no `test_runner` e a cena `lance3d_shots`.

## 82. Versão 22.0 (replay, cartões e substituições no campo)

- `PitchView`:
  - replay: `live_replay()`, `skip_replay()`, `_snap()/_restore()`, `_last_play` (tipo, lado, jogada, sorteio e posições), `REPLAY_SPEED`, `replays_shown`; `goal_anim`/`chance_anim` gravam o lance e, no replay, marcam o fim sem repetir comemoração nem contagem;
  - cartões: `card_anim(team, red, idx)`, `_send_off()`, `sent_off`, `_leaving`, `cards_shown`; árbitro com pose 6 e o cartão desenhado na mão;
  - substituição: `sub_anim(hero_in, out, in)`, `bench_hero()`, `hero_on_now()`, `_hero_free()`, `_hero_handoff()`, `hero_off`, `hero_gone`, `subs_shown`; placa do quarto árbitro em `_draw_board()`;
  - `anim_busy()`; `_exit_tree` devolve `Engine.time_scale = 1`.
- `match_screen`:
  - `_replay_wanted()`, `_narrated_replay()` (etapa `REPLAY` do `MatchFlow`), depois de cada linha narrada;
  - `_sub_num()`, `_bench_check()`; cartão do lance de decisão e expulsão adversária ligados ao campo.
- Cena de captura `scenes/tests/replay_card_shots.tscn`.
- Sem mudança de save nem de resultado: o `MatchEngine` continua decidindo tudo.

## 81. Versão 21.9 (defesas do goleiro)

- `PitchView`:
  - `SAVE_KINDS`, `chance_anim(side, save = "")`, `glove_point(top)`, `_keeper_arms()`, `_chance_alive()`;
  - estado `kl/kl2` (salto rasteiro), `_gk_hold/_gk_hold_t` (bola nas mãos), `_gk_sad/_gk_sad_t`, `last_save`, `saves_shown`;
  - `_dive(..., low)`;
  - constantes `DIVE_TRAVEL` e `DIVE_REACH`.
- `FigArt`: pose de braços 9 (encaixe).
- Cena de captura `scenes/tests/save_shots.tscn`.
- Sem mudança de save nem de resultado: o `MatchEngine` continua decidindo o lance.

## 80. Versão 21.8 (notificações no celular)

- `tools/android_notify/src/.../RAENotifyBridge.java` (nova, sem Godot); `NotifyReceiver` e `NotifyStore` usam `NotifyStore.TAG`.
- `tools/android_notify/inject.py`: compila, gera `classes2.dex` (`dx`), ajusta o manifesto binário (o pool de strings é reescrito e o `<receiver>` entra antes do fim de `<application>`), regrava o zip, alinha e assina. A senha vem de `RAE_KS_PASS`.
- `LocalNotif`: `backend()` ("ponte", "plugin" ou ""), `bridge()`, `show_test()`; pedido de permissão pelo `OS.request_permission`.
- `export_presets.cfg`: `permissions/custom_permissions` com `android.permission.POST_NOTIFICATIONS`.
- `NotifCenter`: `grouped()`, `mark_ids()`, `day_label()`, `rel_time()`. A tela da central usa `notif_limit`.
- Abas da Central e chips de divisão em `world_screen` (`_flow_chip`) passaram a usar `autowrap_mode = AUTOWRAP_OFF` dentro de `HFlowContainer`.
- Cena de captura `scenes/tests/notif_shots.tscn`.
- Entrega: depois do export, rodar o injetor e entregar o APK injetado (`inject.py --check` confere).

## 79. Versão 21.7 (tipos de chute, autor do gol e reações)

- `PitchView`: `SHOT_KINDS`, `goal_anim(side, kind = "", who = "", ast = "")` (os argumentos novos são opcionais, as chamadas antigas continuam valendo), `_fly()`, `_draw_tag()`, `_sad_of()`; estados `_tag_t`, `_sad_team`/`_sad_t`, `_lament_id`/`_lament_t`, `_gk_joy`/`_gk_joy_t`; `_strike(side, kind)`. O `chance_anim` usa o artilheiro (`_run_team`/`_run_idx`) e o solta no fim.
- `FigArt.fig`: `arms` 7 (mãos na cabeça) e 8 (mãos na cintura).
- `MatchScreen._goal_names(g, it)`: tipo de chute, autor e passe por hash (não consome o sorteio do motor).
- Testes: `_v217_tests` no `test_runner`; trava de tempo do `test_runner` subiu de 420 s para 600 s.

## 78. Versão 21.6 (cores das animações novas)

- `tools/hero_anim_v215.py`: `classify_hd(px, band_px, head)` substitui a classificação por cor pura; `HEADS` guarda os centros de cabeça manuais; em `frame_cells`, o corte duro procura o vale da coluna (±70 px). Ele regenera `assets/players/anim/heroi_anim2.png`, `heroi_anim2_mask.png` e as entradas HD de `data/players/hero_anim.json`.
- Classes da máscara inalteradas (0 manter, 64 uniforme 1, 128 uniforme 2, 192 pele, 255 cabelo). Nenhum código do jogo mudou.

## 77. Versão 21.5 (animações novas do herói, histórias com ramos e menos travamentos)

- `HeroAnim`: segundo atlas (`TEX2`, `MASK2`); o 7o número do quadro diz o atlas. `_bind_atlas` troca a máscara, os tons de referência (`ref_hd`) e liga `soft` no shader (menos contraste, preto do uniforme mantido). Novos: `warm_hd()`, `hd_ready()`, `hit_time()`, `contact_point()`. Animações com `"hd": true`, `"hit"` (quadro do contato) e `"contact"` (ponto do contato, fração do quadro).
- `GoalScene`: `SHOT_HD`, `MOMENT_HD`, `pick_hd()`, `_shot_hd()`, `_moment_hd()`; `_shot_anim` e `_moment_anim_name` fixam a animação nos testes. Sem o atlas novo, as cenas antigas continuam.
- `LoadingScreen`: item `"hd"` na fila de carregamento (pré-carrega o atlas novo).
- `EventSys`: condições `flag:x` e `noflag:x`; escolhas com `flag` e `unflag` (gravadas em `s.flags`, que nasce vazio em saves antigos); `CHAIN_SHARE` dá prioridade ao capítulo seguinte. `tools/events_v215.py` gera as 24 entradas `h215_*` em `data/events/events.json`.
- Testes: `scenes/tests/hd_anim_shots.tscn` (17 verificações e 14 capturas) e o bloco v21.5 no `test_runner`.

## 76. Versão 21.4 (câmera no gol, comemorações animadas e biblioteca de assets segura)

- `QUARENTENA_ASSETS/` (com `.gdignore` e regra no `.gitignore`): 57 arquivos de futebol americano e de outros esportes separados da biblioteca. Nenhum script, cena ou dado usa esses arquivos. Só o README da pasta vai para o repositório.
- `PitchView` (câmera):
  - Campos novos: `zoom_at`, `_zoom_cut`, `_zoom_rate`, `_zoom_follow`, `_focus_k`, e a constante `STAND_H` = 100.
  - Com `zoom != 1`, `P()` usa um pivô entre o centro e `_raw(zoom_at)`, misturado por `_focus_k`. O pivô fica limitado às laterais (`MARGIN`) e à faixa da arquibancada (`STAND_H`), para o quadro nunca mostrar fora do campo.
  - `_raw()` dá a posição sem zoom.
  - `goal_cam(modo, ponto)`: "chute" (1,4, velocidade 4), "rede" (1,75, corte com velocidade 10), "festa" (1,5, velocidade 2,5, seguindo o artilheiro), e "" devolve a câmera.
  - `goal_anim` só usa a câmera com `cine = not Motion.reduced()`: chute em 0,46 s, rede, festa 0,4 s depois, comemoração de 2,4 s, espera de 2,2 s (1,7 s sem cinema). `_end_run()` devolve a câmera.
- `HeroAnim`: `lift` (altura do corpo, com a sombra no chão encolhendo), `squash` (escala do corpo) e `hold(anim, quadro)` (congela um quadro).
- `GoalScene._stage`:
  - Com `anim_cel = HeroAnim.available() and not Motion.reduced()`, desenha `Turf` (gramado com faixas e linha lateral em `CEL_GY` = 0,68) e chama `_cel_anim(stage, hero, c0, c1, vp, estilo)`.
  - Estilos em `CEL_STYLES`: joelhada, salto, aviao e ceu. O estilo vem do título (assistência é "ceu"), ou de `_force_style` nos testes.
  - Nó do herói: `Comemora`. Companheiros: `Companheiro1/2`, espelhados, escurecidos e escondidos até 1,05 + 0,12·k s.
  - A cena dura `CEL_T` = 2,7 s. Sem `anim_cel`, a cena antiga continua igual.
- Novo `CrestForge` (`scripts/world/crest_forge.gd`): `spec_from_id`, `spec_from_seed`, `sanitize`, `describe`, `render(spec, tamanho, versão)`, `texture` (com cache), `sheet`, `combinations` = 2.904.000 e `emblem_layers` (camadas: emblema, contraste, destaque). Os formatos 0 a 5 reutilizam `CrestArt._inside`. O `CrestArt` não mudou.
- `ASSET_LIBRARY/` com `.gdignore` (fora do APK): auditoria, licenças, evidências, pendências e pacotes CC0.
- Testes novos:
  - `scenes/tests/celebration_shots.tscn`: gol no campo em 6 tempos e os 4 estilos de comemoração;
  - `scenes/tests/crest_gallery.tscn`: sem tela; salva as galerias em `user://crest_gallery`.
- Save: nada muda.

## 75. Versão 21.3 (entrada em campo em todos os jogos, desarmes e dribles)

- `PitchView.ceremony(caps, skip, spd, entrance := true)`:
  - Com `entrance`, todos os jogadores, os goleiros e a arbitragem começam em `TUNNEL` (-0,12; 1,0) e a fase 0 dura `ENTRANCE_T` = 2,7 s.
  - Depois vêm as fases 1 (alinhados, 0,8 s) e 2 (capitães, 1,4 s).
  - O sinal novo `cer_phase_changed(fase)` emite 0, 1, 2 e, no fim, -1.
  - Ao terminar (ou ao pular), quem ainda tem x < 0 vai para a posição base.
  - `_cer_step` usa o novo `_cer_move`. Na fase 0, o j-ésimo da fila sai em 0,35 + 0,1·j s e anda a `V_WALK` = 0,8 até a fila. A arbitragem sai antes: árbitro, depois os bandeirinhas em 0,08 s e 0,16 s.
- `PitchView` (movimento):
  - Os jogadores de linha dos dois times e o herói passam por `_steer(id, cur, alvo, dt, vmax)`. A velocidade (`_vel`) vai `move_toward` a velocidade desejada, com aceleração `ACC` = 1,5 e freada `BRAKE` = 2,6 (as duas ×3 na comemoração). A velocidade desejada é `min(vmax, √(2·freada·0,8·d))`: a maior que ainda para no alvo, então ninguém passa do ponto.
  - `_vmax` escolhe entre `V_RUN` 0,42, `V_PRESS` 0,62, `V_FEST` 1,1 e 0,1 para quem levou drible. `speed_of(id)` devolve a velocidade atual.
  - Os goleiros continuam com `lerp`.
- `PitchView._duel_step` (chamado depois de `_ball_step` no jogo corrido):
  - Dispara quando o adversário mais próximo fica a até 0,065 do dono da bola, com intervalo de 1,6 a 2,6 s.
  - Desarme com probabilidade `clamp(0,38 - (domínio - 0,5)·0,5; 0,2; 0,55)`, zero quando o dono da bola é o herói. Troca `poss` e `holder`, faz o gesto do chute, a poeira e o som `kick`.
  - Drible com probabilidade 0,42: `_cut` de 0,11 para o lado por 0,5 s, e `_beaten` por 0,8 s. Caso contrário, encurta o `_hold`.
  - Contadores `tackles` e `dribbles` e o campo `last_duel` existem para os testes. Usa o `_rng` visual do campo e não toca no `MatchEngine`.
- `GoalScene.play_entrance(..., opp_cols := [])`: com as cores do adversário, desenha uma fila ao fundo (escala 0,72 e mais escura) com o árbitro (`Arbitro`) na frente e quatro adversários (`Adv1`..`Adv4`). Os adversários param à esquerda, o árbitro no meio e o seu time na metade direita (espaçamento 0,10 em vez de 0,16; o adversário a cada 0,09 a partir de 0,37). Guarda `back_file` = 5 em meta.
- `MatchScreen._pre_kickoff`:
  - Os jogos grandes passam as cores do adversário para a entrada e marcam `entered`. Com `entered`, a cerimônia roda sem entrada e como `TEAM_ALIGNMENT`.
  - Nos jogos comuns, a cerimônia começa como `PLAYER_ENTRANCE` e troca para `TEAM_ALIGNMENT` na fase 1, pelo sinal.
- Save: nada muda.

## 74. Versão 21.2 (confronto, escalações dos dois times e cerimônia)

- Novo `Lineups` (`scripts/match/lineups.gd`): `FORMS` (5 formações em `[posição, x, profundidade]`, na ordem das vagas do campo ao vivo), `form_for(club)` (formação fixa por hash do nome), `live_slots(f, away)`, `opp_squad(s, club, base)` (elenco fictício fixo em `s.opp_sq`, criado por `_make` com `RandomNumberGenerator` próprio de semente `hash("sq:clube:nome do herói")`, sem tocar no `GameManager.rng`; reescala o overall quando a força muda 4 ou mais; guarda no máximo `CACHE_MAX` = 24 pelo campo `at`), `mine(s, sq, benched)` (seu 4-3-3 com o herói na vaga `HERO_SLOT`, ou no banco), `captain`, `keeper`, `short`. Cada titular de `mine` leva `sl` (vaga) e `slot_pos`.
- Nova `LineupScene` (`scripts/ui/lineup_scene.gd`): `run(host, {home, away, auto})`, classe interna `Board` (campo tático desenhado em código; revelação de 0,11 s por jogador; `instant` com animações reduzidas), abas, banco em grade, `_auto` (mandante, visitante e fecha), `_close`. Não escreve nada nos elencos salvos.
- Novo `MatchFlow` (`scripts/match/match_flow.gd`): `STAGES` (13), `CINEMATIC`, `mark`, `begin`/`end` (trava de cena com `CINE_TIMEOUT_MS` = 30 s), `busy`, `reset`, `follows`. Vive no `MatchScreen` (`flow`), não no save.
- `MatchEngine`: campo `kick` (horário de `CalendarSys.kickoff`); `night` passa a ler dele.
- `PitchView.live_start` ganha `away_form` (padrão 4-4-2, as mesmas posições de antes) e guarda `_hero_slot` e `away_form_now`. Novos `live_idx(team, vaga)`, `ceremony(caps, skip, spd)` (fases: alinhados 1,3 s, capitães 1,4 s; depois `kickoff(0)` e apito), `_cer_step` (alvos quadro a quadro, com o `_process` desviando enquanto `cer_on`) e `_draw_cer` (braçadeira C).
- `MatchScreen`: `_pre_kickoff` (abertura > escalações > entrada nos jogos grandes > cerimônia > KICKOFF), chamado no lugar de `_intro` no começo do `_live`. A entrada em campo saiu do `_begin`. `_lineups`, `_opp_base` (força de tabela, sem o sorteio do dia nem a dificuldade), `_today_entry`, `_cap_slot`. `_intro` com o mandante à esquerda, MANDANTE/VISITANTE, rodada e horário. Botão VER ESCALAÇÕES DOS DOIS TIMES no pré-jogo (não aparece com adversário a definir). Etapas registradas no `_step`, gol do herói, replay, intervalo, segundo tempo, apito final e resultado.
- Save: campo novo opcional `opp_sq` (dicionário clube → elenco). Saves antigos sem ele abrem normalmente e o ganham no primeiro jogo; nenhum campo antigo muda.

## 73. Versão 21.1 (conversas da segunda leva e polimento da partida)

- `DialogueSys`: `WHO`, `WHO_TO` e `SP_WHO` ganham `rival`, `board`, `fans` e `sponsor`; `CLUB_WHO` passa a ser `coach`, `team`, `board` e `fans`. `on_mission_end` trata os quatro: rival (`_rival_end`: `rv.heat` +6 ou +3, confiança e popularidade, manchete própria), diretoria (`board.conf` ±, o mesmo número do `BoardSys`), torcida (`pop`, moral) e patrocinador (`_sponsor_end`: bônus de 2× o `weekly` do maior contrato em `s.money` e no `ledger`). `mood` lê a confiança da diretoria, a popularidade e o calor da rivalidade.
- `EventSys._ok`: chaves novas `rv`, `heat_gte`, `sp`, `pro`, `board_lt`, `board_gte`. `fill` troca `{clube}` e `{patro}` (`EventSys.sponsor_name`).
- `MissionSys.eligible`: `req.rival` exige rival. Categoria nova `rival` (cor e ícone na tela de missões). Duas missões novas em `data/missions/missions.json` (`riv_resposta`, `riv_assist`), por objetivos que já existiam (gols e assistências), sem contador novo.
- `data/dialogues/conversations.json`: 16 conversas novas (32 no total).
- `DayPanel.speaker_img`: diretoria usa o retrato do presidente (`Assets.npc("pres", ...)`) com a expressão da conversa ou o humor do `BoardSys`; patrocinador usa o fundo `contrato`.
- `PitchView`: gol narrado com artilheiro (`_run_team`, `_run_idx`, `_run_shot`, `_run_follow`), comemoração em volta dele (`_cel_at`, `_cel_team`; o herói também vai) e `_end_run` em `kickoff`, `setup` e `resume`. `_wind_up` e `_strike` marcam o gesto e tocam `kick`. Condução: `dribble_reach(holder, clock)` empurra a bola de 0,016 a 0,036 à frente do pé. Gesto do chute com início (`_kick_from`) e progresso `kp` passado ao `FigArt`.
- `FigArt.fig` ganha `kp` (padrão −1 mantém a pose antiga para os outros usos). `FigArt.kick_foot(kp)` interpola os quadros-chave `KICK_KEYS`.
- Nova `HalftimeScene` (`scripts/ui/halftime_scene.gd`, estende `GoalScene`), com a prancheta como classe interna `Board` (desenho em código). `match_screen._halftime` chama a cena uma vez por partida (`_ht_scene_done`) antes das opções.
- Save: nada muda de formato. Saves antigos sem `dlg`, `rv`, `board` ou `sp` só deixam as conversas novas de fora.

## 72. Versão 21.0 (vitrine do herói e jogadores do campo)

- Nova `HeroShowcase` (`scripts/ui/hero_showcase.gd`): `Control` com o campinho (classe interna `Pitch`, desenho em código), o herói `HeroAnim` (`px` 1.0, pés em `foot = (0,0)`) e os objetos de treino do estilo. Cada ciclo é um único tween do próprio nó (`_tw`), recriado no fim por `call_deferred`; se a tela for trocada, o tween morre junto com o nó. A bola é um `TextureRect` (`bola_px`) que só aparece fora dos quadros que já a desenham (conduzir, e os quadros de contato de `chutar`, `passe`, `cabeceio` e `carrinho`). Os pontos de contato foram medidos na folha: chute (41,-21) no quadro 8, passe (63,-44) no quadro 6, cabeceio (19,-87) do quadro 2 ao 5, carrinho (70,-19) no quadro 2.
- `creation_screen.gd`: `box.add_child(HeroShowcase.new(hero, sty, num == 10))` logo abaixo da ficha do herói.
- `FigArt.fig`: nova inclinação `ln` (cisalhamento acima do quadril, `FigArt.lean`), só com `arms == 0`, de perfil e fora do chute. De perfil os ombros vão para ±0,14 e o braço do lado de lá é desenhado antes do tronco, mais escuro (`FigArt.arm`). Novos valores de `arms`: 5 (aviãozinho) e 6 (soco no ar). Passada de perfil com mais alcance e calcanhar de trás subindo.
- `pitch_view.gd`: na comemoração, `CEL_ARMS[hid % 5]` escolhe 1, 5 ou 6.
- Save: nada muda.

## 71. Versão 20.9 (abertura do estúdio e carregamento)

- `loading_screen.gd` reescrito. A fila de pré-carregamento (`_fill_queue`, `_load_one`) é a mesma, sem os quadros `corrida_*` (não são mais usados aqui; continuam no projeto). O lote por quadro vai de 6 a 30 ms, 40% do tempo do último quadro.
- Abertura: nó `Abertura` por cima de tudo, fechado por tween do próprio nó (não sobra timer chamando a tela depois de liberada). `_end_sting` também roda se o carregamento terminar antes.
- Barra: classe interna `Track` (desenho em código). Herói: `HeroAnim.make(id, [], "conduzir", 0.95)`; no fim, `chutar` e `comemorar`. `_p` só cresce.
- Tempo até o menu, sem placa de vídeo (headless): cerca de 3,3 s. O teste "carregamento leva ao menu" passou de 3,4 s para 4,2 s de espera.
- Gradientes: `Gradient.add_point` reordena os pontos, então `set_color(1, ...)` depois dele pintava o ponto do meio. Trocado por `set_color(g.get_point_count() - 1, ...)` em `menu_screen`, `main`, `hero_stage`, `fx` e `player_card`. Um teste varre os scripts para o padrão não voltar.
- Roteiros de captura (`screenshots`, `match_shots`, `life_shots`, `intro_shots`) esperam `current_name == "menu"` em vez de 3,5 s fixos.
- Save: nada muda.

## 118. Versão 25.6 (narração viva e fim de jogo)

- `scripts/match/match_engine.gd`: `GOAL_CTX` + `goal_context()` (contexto do gol pelo placar e pelo minuto), `_pick_txt()` (sem repetir frase na partida; usa só `nrng`, então os resultados não mudam), `STATUS_TXT` + `status_line()` (evento de placar aos 75'), placar no intervalo e no intervalo da prorrogação, minuto da construção da jogada nunca antes da última fala (`_last_m`). Listas BUILD/GOAL ampliadas.
- `data/matches/match_events.json`: textos de reta final sem minuto implícito.
- `scripts/ui/goal_scene.gd`: `_defeat` usa `_end_hero` (herói maior, para de frente no centro); `defeat_quote()` e `draw_quote()` escolhem a frase pelo placar.
- Testes: `match_consistency_test` ampliado (placar nas falas, ordem, repetição, `goal_context`); nova captura `end_scene_frames` (quadros das cenas de fim em `user://shots_fim`).
- Bateria: test_runner 1076/0 (uma 1ª rodada teve 1 falha de tempo real no zoom da câmera, 1,14 contra 1,15, código não alterado; repetida sozinha: 0 falhas), match_consistency 193/0, narrated_match 35/0, header3d 18/0, layout 0, toque 0.

## 119. Versão 25.7 (seus gols com contexto)

- `scripts/match/match_engine.gd`: `choose()` guarda o placar antes do lance (`sc0`) e, se o lance mudou o placar, acrescenta `player_goal_ctx()` ao texto (mesmo `GOAL_CTX` e `_pick_txt` da 25.6; só `nrng`, sem sorteio novo de resultado).
- `scripts/ui/goal_scene.gd`: `_victory` mostra `victory_quote()` (frase pelo placar, com contorno).
- `scripts/tests/match_consistency_test.gd`: `_has_ctx()`, verificação dos gols de lance do atleta e das frases de fim de jogo.- Revisão (skill `code-review`): `goal_context(..., in_et)` usa 115' como "fim" na prorrogação (acréscimos 90+X continuam valendo como fim); `victory_quote(a, b, pts, pen)` e `defeat_quote(a, b, pen)` recebem `comp`/`pen` de `match_screen.gd` (dicionário `ed`); linha da vitória em `maxf(0.592 vp, 0.49 vp + 150)`.

## 120. Versão 25.8 (Godot 4.8)

- Motor: 4.7.2 → 4.8 stable (`4.8.stable.official.6b1d9928d`). Editor e `Godot_v4.8-stable_export_templates.tpz` do release oficial (SHA-512 conferidos com `SHA512-SUMS.txt`); instalados só os modelos Android em `export_templates/4.8.stable`.
- Migração testada antes numa cópia isolada (`/home/user/mig48`); `mig472` ficou no 4.7.2 como referência.
- `project.godot`: `config/features` "4.8". `.github/workflows/testes.yml`: `GODOT_VERSION` 4.8. `tools/preparar_ambiente.sh`: `GV=4.8` e versão curta com `cut -d. -f1,2` (o `${GV%.*}` antigo daria "4" com uma versão de dois números). `project.yaml`, `CLAUDE.md` e `docs/engine-reference/godot/VERSION.md` atualizados.
- Notas oficiais lidas (godotengine.org/releases/4.8): nada que afete o jogo; o guia de migração em docs.godotengine.org não abriu neste ambiente (host bloqueado).
- Bateria no 4.8: test_runner 1076/0, match_consistency 200/0, narrated_match 35/0, header3d 18/0, layout 0, toque 0, pixel3d_lab 45/0. No 4.7.2 a mesma árvore teve uma falha de tempo real ("tempo esgotado antes da ação", defesa 3D) em duas rodadas; no 4.8 passou.- Export Android no 4.8: o editor pede `build-tools/36.1.0` e `platforms/android-36` no SDK. Neste ambiente o SDK é local (sem acesso ao dl.google.com): os mesmos programas do sistema (`/usr/lib/android-sdk/build-tools/debian`) que já assinavam as versões anteriores foram ligados como 36.1.0, e `android-36` aponta para a plataforma local. O export sem Gradle não compila Java. Conferido: manifesto (`aapt dump badging`), permissões e lista de arquivos do APK iguais aos da 25.7, fora a versão; mesma assinatura; alinhado. Num computador com o SDK oficial, instalar esses dois pacotes pelo SDK Manager.
- Notificações nativas: continuam fora do APK desde a 22.2 (decisão daquela versão). `PENDENCIAS_E_LIMITACOES.md` dizia o contrário e foi corrigido.


## 121. Versão 25.9 (narração coerente e pazes com o herói)

- `scripts/match/keeper.gd`
  - `SAVE_TXT`: 4 frases por ponto forte do goleiro. A 1ª de cada lista é a antiga.
  - `save_lines(k)`: devolve a lista do goleiro (`{}` usa "pos").
  - `save_text(k)`: continua devolvendo a frase clássica (usada em `shootout.gd`).
  - Nenhuma frase diz que o goleiro ficou com a bola ou mandou para escanteio: depois pode vir `_try_rebound()` ("A bola sobra na área!").
- `scripts/match/match_engine.gd`
  - `_save_txt()` substitui as 3 chamadas a `KeeperSys.save_text(gk)`. Escolhe com `_pick_txt("save", ...)`, só `nrng`.
  - `FINAL_TXT` e `final_key(a, b, we_trailed, they_trailed, pens)`, usados por `_final_txt()`: complemento do "Fim de jogo." e do "Fim da prorrogação.".
  - `flavor_rule()` e `flavor_fits()`: filtram o pool de falas pelo clima e pelo mando antes do sorteio. O número de chamadas a `rng` não muda, só qual frase sai. O minuto é limitado por `min`/`max` com `clampi`, sem sorteio novo.
  - `line_fits()` (estática) e `_line_fits()`: na hora de narrar, descartam falas `me` (expulso; no banco antes do 46'; substituído depois do 70') e `lead` (placar sem vantagem).
  - O cansaço e a substituição ganharam `me`.
  - No banco, o texto da discussão (`fx` "cabeca") é reescrito.
  - `_start_extra_time`: a linha "Fim do tempo normal" ganhou o placar e `mt` "90+add2".
- `data/matches/match_events.json`
  - Chave nova `flavor_rules`: `has`, `weather`, `home`, `min`, `max`, `me`, `lead`.
  - 3 falas duplicadas em `flavor` e 1 entre `flavor`/`flavor_home` trocadas por frases novas.
  - Pênalti especial sem "no último minuto" (ele cai entre 16' e 67').
- `scripts/ui/life_scene.gd`
  - `_hero_walk_in()`: o herói animado entra andando. Usado em `_went`, sem mudança visual.
  - Usado também em `_makeup`, com escala 0,17 da altura e pé a 70,5%: "comemorar" e depois "bracos", ao lado do retrato. Evidência: `production/qa/evidence/v25.9_pazes_feitas.png`.
- `scripts/tests/match_consistency_test.gd` verifica:
  - apito final com o resultado certo;
  - falas fora de clima ou minuto, incluindo "último minuto" antes dos 85' (vista falhando com o texto antigo: 211/2);
  - defesas sem repetir (direto no motor: 4 seguidas = 4 frases);
  - frases de defesa sem posse de bola;
  - `final_key`, `flavor_fits` e `line_fits`.
- Revisão (skill `code-review`, medium): 1 achado (defesa "encaixa/fica com a bola" seguida de rebote), corrigido.
- Save: nada muda (SAVE_VERSION igual).

## 122. Versão 26.0 (agentes do estúdio: gameplay, mini cenas, frases)

Três agentes rodaram em paralelo, só lendo o código: game-designer, technical-artist + ux-designer e writer. Os achados foram conferidos no código antes de entrar.

- `scripts/match/match_engine.gd`
  - `halftime()` "poupar": `fol += HT_REST_FOL` (10). Antes, `s.en += 8` não chegava ao `fol`, que é copiado do `s.en` só no `_init`.
  - `next_rhythm(r, ok, kind)` (estática): "hold" mantém o ritmo no acerto. `recent` não recebe "hold", então segurar não empurra a jogada repetida para fora da janela de `_reps`.
  - `shown_prob(p) = clampf(p + tb, 0.03, 0.97)` é usado nas opções (inclusive a especial) e no sorteio de `choose()`. A etiqueta mostra a chance real.
  - `_res_txt(key, fallback)` cobre os 12 resultados fixos do `choose()`. Lê de `match_events.json` "result_txt", com `_pick_txt` e só `nrng`.
- `data/matches/match_events.json` "result_txt"
  - 12 listas de 4 frases, feitas pelo agente writer. A 1ª de cada lista é a antiga.
  - A variante de impedimento sem "goleiro".
  - Motivo: `Lance3D.outcome_of` e `P3DMatchBridge.outcome_of` usam "goleiro" no texto como último recurso para decidir DEFESA ou ERRO.
- `scripts/ui/life_scene.gd`
  - `_invite`: o herói entra (escala 0,17, pé a 93,5%), fica de frente, faz "comemorar" quando o envelope aparece e termina em "bracos".
  - `_argument`: `_sad_hero()` (frente, azulado, balanço leve, "costas" aos 1,4 s) no lugar do retrato triste. O retrato continua como reserva sem a folha de animação.
  - Evidências: `production/qa/evidence/v26.0_convite.png` e `v26.0_discussao.png`.
- `scripts/tests/match_consistency_test.gd`: `_v26_engine_checks()` cobre:
  - intervalo;
  - `shown_prob`;
  - `next_rhythm`;
  - listas `result_txt`;
  - a regra de "goleiro" no texto;
  - variação de `_res_txt`.
  - Sem as duas correções de gameplay: 219/2. Com elas: 221/0.
- Revisão (skill `code-review`, medium): sem achados importantes.
- Proposta do agente que ficou para depois: herói na tela de EVOLUÇÃO (`FX.evolution`).
- Save: nada muda.

## 123. Versão 26.1 (herói na EVOLUÇÃO, sons das mini cenas)

- `scripts/ui/fx.gd`
  - `_evo_hero(layer, vp, s)`: HeroAnim "EvoHero" de frente (escala 0,16, pé a 93%), com a carreira `s` que a tela recebe. Não aparece sem a folha de animação, com `Motion.reduced` ou com `s` vazio.
  - `evolution()`: "riser" aos 0,25 s. No resultado, o herói faz "comemorar" e depois "bracos".
- `scripts/ui/goal_scene.gd`
  - Troféu pousa com "trophy" (antes "impact"). Fogos alternam "firework" e "sparkle".
  - `_defeat`: "ooh" aos 0,6 s, junto do título. Sem apito próprio, porque `match_screen.gd` já apita antes de `play_end`.
  - `_injury`: "whoosh" aos 0,8 s.
- `scripts/ui/life_scene.gd` `_makeup`: "whoosh" na entrada e "chime" (antes "ok") quando os corações se juntam.
- `scripts/tests/test_runner.gd`: confere o "EvoHero" com uma carreira de teste local, sem salvar nada. Primeiro ele está em "frente"; depois passa a "comemorar" ou "bracos", que só começa aos 1,35 s, então o teste espera até 2,5 s.
  - Visto falhando antes da correção: `evolution()` recebia `GameManager.s` vazio e quebrava em `s.hero`; a espera fixa de 1,3 s era curta demais.
- `scripts/tests/screenshots.gd`: captura "27b_evolucao" e libera a camada "Evolucao" antes de "28_conquista".
- Evidência: `production/qa/evidence/v26.1_evolucao.png`.
- Revisão (skill `code-review`, medium): 2 achados importantes, os dois corrigidos (captura poluída; apito dobrado na derrota).
- Save: nada muda.

## 124. Versão 26.2 (ciclo da carreira: designer de jogo, UX e QA; lance 3D: artista técnico)

Quatro agentes rodaram, só lendo o código, só lendo o código. Cada achado foi conferido no código antes de entrar.

- `scripts/transfer/transfers.gd`
  - `propose`: contraproposta `mini(mx, (sal + mini(ask, mx)) / 2)`. Antes `(sal + ask) / 2` passava do teto com qualquer pedido acima de 1,3×, e o clube ia direto ao máximo.
  - `rebase_offers(s, d_end)`: na virada, as propostas da temporada que acabou (e as da diretoria, geradas por `BoardSys.evaluate` com o dia ainda no fim) passam a contar o prazo na temporada nova.
  - `expire`: só fica a proposta da temporada atual dentro do prazo. A cláusula `seas != s.seas` mantinha propostas para sempre.
- `scripts/career/season.gd`
  - `end_season` guarda `d_end` antes de `setup()` e chama `rebase_offers`.
  - `next_contract_years(cy) = maxi(0, cy - 1)`.
- `scripts/training/training.gd`
  - `tactical("bola_parada")`: `tb` 0,05 e −5 de energia, sem técnico. O texto não promete mais "chances em bola parada", que nada lia.
  - `recover("fisio")` com lesão: `fx = {"money": -300}`.
- `scripts/player/player_logic.gd` `spend_point`: ponto no atributo do desafio em andamento soma 1 em `cc.b`.
- `scripts/career/life.gd` folga "amigos" (€ 120) e "conhecer" (€ 60): bloqueiam sem saldo e põem `money` no `fx`.
- Interface:
  - `scripts/ui/main.gd` `result()`: aceita `r.sfx` (troca o som) e `r.pop` (texto que sobe, com `Motion.ring` sem movimento reduzido).
  - `scripts/ui/day_panel.gd` `mark_train_result(r)`: com ganho, "level" e "+1 FIN"; sem ganho, "page".
  - `CoachChallenge.accept_msg(s)` e avisos ao aceitar e recusar em `training_screen.gd` e `missions_screen.gd`. As duas telas também avisam que pontos de nível não contam.
  - `club_screen.gd` e `more_screens.gd` mostram "Contrato vencido: renove" com `cy` 0.
- Testes:
  - `scripts/tests/career_loop_test.gd` + `scenes/tests/career_loop_test.tscn`: 15 verificações, usando o slot 3 guardado e restaurado. Antes das correções: 5 OK, 10 falhas. Depois: 15/0.
  - `test_runner.gd`: confere o "+1 FIN" na tela. O teste esvazia `GameManager.s` durante a chamada, porque sem carreira o resultado não procura o rosto do herói.
- Lance 3D (`scripts/labs/pixel3d_play_lab.gd`):
  - `roll_ball(d)`: gira `ball.mesh` em torno de `UP × direção`, no ângulo `|d| / R`. É chamado em `_ball_travel` e em `ball_into_net`.
  - `ball_into_net(goal_pt, id)`: depois de `net_hit`, a bola vai até `(x·0,9; R; −NET_DEPTH_BOTTOM + 0,3)` em 0,35 s, caindo em `u²`, e quica 0,15 em 0,24 s. Respeita `_seq` (lance trocado) e `_k` (PULAR).
  - `keeper_set()`: toca "preparo" antes de `_kick_anim` no GOL e na ASSISTENCIA. A reação ao chute continua presa a `GK_REACT`.
  - `shake` e `bump(a)`: `_cam_step` soma um deslocamento aleatório × `shake` depois do `look_at`, e o tremor decai com `exp(-dt·9)`. Valores: chute 0,06, trombada 0,18, gol 0,3. Não treme com `reduced` nem com `fx_k` 0. `play_match` zera o tremor, porque a cena é reaproveitada e, escondida, para de processar.
  - Partículas de poeira e câmera lenta no gol ficaram de fora (custo de draw call no Android).
  - `scripts/tests/play3d_feel_test.gd` + `.tscn`: 9 verificações, com gol de drible respondido por um resolvedor de teste. No laboratório antigo: 4 falhas.
- Revisão de código: 3 achados importantes, os 3 corrigidos:
  - `CoachChallenge.accept` refaz `c.b` com o valor de hoje;
  - o slot 3 é guardado em arquivo (`user://career_loop_slot3*.keep`);
  - `play_match` zera o `shake`.
- Ficou para depois:
  - o resumo da semana disputando atenção com a virada do dia;
  - o que fazer quando o contrato vence (decisão de design);
  - suspensão que só conta sem lesão;
  - poeira no chute, câmera lenta no gol e quique no passe alto (3D).
- Save: formato igual, sem mudar o SAVE_VERSION. Propostas antigas presas em saves velhos somem na próxima expiração diária.

## 125. Versão 26.3 (lance 3D de defesa com o mesmo peso do ataque)

`P3DDefenseLab` herda de `pixel3d_play_lab.gd`, mas reescreve `_cam_step`. Por isso o tremor da 26.2 nunca aparecia na defesa: `bump` era chamado no chute, mas o tremor não era aplicado nem decaía.

- `scripts/labs/pixel3d_play_lab.gd`
  - `_apply_shake(dt)`: o tremor saiu de `_cam_step` para uma função própria, que a câmera da defesa também chama.
  - Bola no pé: em `_process`, a bola gira com o deslocamento de quem conduz desde o quadro anterior (`_carry_from` e `_carry_prev`). Virar no lugar (`_face`) e trocar de dono não giram a bola.
  - `bump(amount, id)`: ignora o pedido de um lance antigo (`id != _seq`). A cena é reaproveitada, e uma corrotina antiga acordava do `_wait` e sacudia a câmera do lance novo.
- `scripts/labs/pixel3d_defense_lab.gd`
  - `_cam_step` chama `_apply_shake`.
  - `bump(0.18, id)` depois de cada trombada (`sfx("impact")`, 7 lugares).
  - Gol sofrido: `ball_into_net(gp2, id)` e `bump(0.3, id)` depois de `net_hit`.
- `scripts/tests/play3d_feel_test.gd`: 18 verificações (eram 9).
  - Antes da implementação, as 5 verificações de defesa falharam: a bola não girava, o tremor ficava em 0,06 e não passava, a bola parava na linha e a trombada não sacudia.
  - A revisão de código achou 3 problemas importantes; os 3 foram corrigidos, e as 2 verificações novas falharam antes da correção: giro no lugar 3,63 rad, tremor herdado 0,06.
  - O teste força `reduced = false`, para não depender da configuração da máquina.
- Save: igual, sem mudar o SAVE_VERSION.

## 126. Versão 26.4 (o jogador decide sozinho; avisos da vida pessoal esperam a partida)

- `scripts/match/match_engine.gd`
  - `auto_value(o)`: valor esperado de uma opção (a política "esperto" do `policy_sim.gd`, que deu a melhor nota em 300 jogos: atacante 7,31 contra 6,43 do "seguro"; volante 8,07 contra 6,87).
  - `auto_pick(r)`: índice de maior valor; empate fica com a primeira opção. Não usa o `rng`, então o sorteio da partida não muda.
  - `auto_halftime()`: fôlego abaixo de 55 → poupar (2); perdendo → pedir a bola (0); senão → técnico (1).
  - `simulate_rest()` continua igual (a opção mais provável).
- `scripts/ui/screens/match_screen.gd`
  - `manual_choices()`: chave de reversão `match_choices` (padrão desligada).
  - `_decision(r)`: prepara o campo e, sem a chave, chama `_auto_decision(r)`.
  - `_auto_decision(r)`: mostra a narração do lance, o estado do jogador e a linha `EscolhaAuto`. Espera `AUTO_READ` (1,7 s ÷ velocidade) e chama `_choose(k)` pelo mesmo caminho de antes, então finalização, construção, defesa 3D e falta continuam interativas. Depois de uma jogada armada, o chute abre logo.
  - Guardas: ficha (`_auto_tok`) contra tela remontada; `_simulated`; `_lance_open`; `is_same(ms.pending, r)`; `_auto_hold()` espera pausa e aviso aberto (`main.modal_open`).
  - `_auto_continue(btn)`: o resultado fica `AUTO_RESULT` (3,2 s ÷ velocidade) e chama `_step()` só se o CONTINUAR ainda estiver na tela.
  - Intervalo: `_ht_pick(n)` (vale uma vez, `ms.ht_done`); no automático, escolhe `ms.auto_halftime()` depois de `AUTO_RESULT`.
- `scripts/ui/main.gd`: `_on_life_moment` chama `_wait_match_over()` antes da cena, antes do aviso e antes do confete. Ela espera enquanto há partida na tela (`match_session`) ou cena de fim de jogo (`EndScene`).
- Testes:
  - `auto_lance_test` (novo, 23 verificações; slot 3 com backup em arquivo).
  - Antes da tela nova, 5 verificações falharam. As 2 verificações de aviso também foram vistas falhando: o lance andava por baixo do aviso, e o momento da vida pessoal abria por cima da partida.
  - `narrated_match_test`, `test_runner` e as capturas que tocam nos cartões ligam `match_choices` (o modo manual que eles testam). As verificações não mudaram.
- Revisão de código (dois passes): `pitch.setup` subiu para antes do desvio automático; lance sem opções mostra o "simular o resto".
- Bateria: 9 testes em sequência, 0 falhas na primeira rodada. Na segunda (com a espera dos avisos), o `test_runner` teve 1 falha intermitente que o log filtrado não identificou; rodado sozinho logo depois, 1079 OK e 0 falhas. O script da bateria agora guarda o log completo de cada teste.
- Save: igual, sem mudar o SAVE_VERSION. A chave nova fica nas configurações, não no save da carreira.

## 127. Versão 26.5 (narração no ritmo de leitura; editar a aparência na carreira)

- `scripts/ui/screens/match_screen.gd`
  - `read_time(it)` (estática): `clamp(0,9 + letras / 32, 1,3, 3,8)` segundos, +0,5 s para gol, assistência, cartão e pênalti (`goal`, `player`, `fx`).
  - `_read_wait(it)`: espera `read_time / _spd()`; `_skip_live` (toque na narração) adianta; o tempo pausado não conta; para se a partida foi simulada.
  - `_drain()` usa `_read_wait(it)` no lugar do tempo fixo `speed / _spd()` (0,55 s). A variável `speed` continua no avanço do relógio.
  - `_step()` e `_drain()` param quando `_simulated` (revisão de código: "simular o resto" no meio da narração).
- `scripts/player_creator/creator_screen.gd`: modo edição (`edit`), ligado pela meta `creator_edit` do `main` quando a carreira é do criador (`PlayerLook.is_custom`).
  - `EDIT_STEPS = [1, 2, 3, 5, 6]`; `_load_career()` lê `s.look`, nome, apelido, posição e número.
  - Não grava rascunho. O uniforme usa as cores do clube.
  - O último passo é SALVAR APARÊNCIA → `_save_edit()`: `s.look = PlayerLook.sanitize(look)`, `save_now()`, aviso e volta para JOGADOR. VOLTAR no primeiro passo sai sem salvar.
- `scripts/ui/screens/player_screen.gd`: botão `BtnEditarAparencia` só para carreira do criador.
- `scripts/ui/main.gd`: voltar (Android) no criador em edição limpa a meta e vai para JOGADOR. `menu_screen.gd` limpa a meta ao começar carreira nova.
- Testes novos (slot 3 com backup em arquivo):
  - `narration_pace_test`: 10 verificações. A do ritmo foi vista falhando com o tempo antigo (0,59 s entre frases).
  - `creator_edit_test`: 13 verificações. A do botão foi vista falhando na 26.4.
  - Na primeira rodada, o `creator_edit_test` falhou por tocar mais rápido que o `UI.tap_ok` aceita (300 ms). Era um problema do teste, não do jogo.
- Save: igual, sem mudar o SAVE_VERSION.

## 128. Versão 26.6 (treino: chance real, teto e antes → depois)

- Origem: auditoria de leitura de um subagente (Explore) sobre treino e evolução, com 5 achados. Os achados 1 a 4 foram implementados. O 5º ficou pendente por ser balanceamento: `spend_point` usa `pot+9` e o treino usa `pot+8`.
- `scripts/training/training.gd`:
  - `effective_chance(s, ints, score)` = `min(1, gain_chance_scored × (1 + EquipSys.train_bonus))`.
  - `attr_cap(s)` = `min(99, pot + 8)`.
  - `train()` calcula a chance antes de `EquipSys.wear` (a chance sorteada é a mostrada). O sorteio usa a mesma conta de antes; o limite em 1,0 não muda o resultado, porque `R() < 1`.
- `scripts/ui/day_panel.gd`:
  - `_trainer`: chips com "MÁX", chance com `effective_chance` e linha do bônus do equipamento.
  - No teto: botão "TREINAR X (SÓ XP)" e aviso com XP, energia e risco de lesão.
  - `mark_train_result`: acrescenta "Atributo: a → b (teto c)" ao texto quando há ganho. `pop` e `sfx` não mudam.
- `scripts/ui/screens/training_screen.gd`: frase das chances montada com `effective_chance(1..3)`, nota de idade a partir dos 30 anos e barras com `attr_cap`.
- Revisão de código: chance limitada a 100%, chance calculada antes do desgaste e risco de lesão no aviso de teto.
- Teste `training_feedback_test` (slot 3 com backup): 11 verificações. As 4 de tela falharam contra a versão anterior.
- Save: igual.

## 129. Versão 26.7 (som da partida narrada)

- Origem: auditoria de leitura de um subagente (Explore). Os 14 sons usados na partida existem na lista `SFX` e em disco. A torcida (`_amb`) era um laço com volume fixo.
- `scripts/audio/audio_manager.gd`:
  - `sfx()` ignora o mesmo nome repetido em menos de 250 ms. Ficam de fora os nomes em `SFX_REPEAT` e em `VARY`.
  - `sfx_log` guarda os últimos 40 nomes (para testes; não vai para o save).
  - `crowd_level(pressão)`: volume da torcida de −10 a 0 dB.
  - `duck_crowd(db, s)`: a torcida cala depois de um gol sofrido.
  - `ambient_pause(on)`: pausa a torcida junto com a partida.
  - `set_context` mata o tween e zera a "calada" a cada troca. Também para a torcida mesmo quando ela está pausada.
- `scripts/ui/screens/match_screen.gd`:
  - `_push_mom` chama `crowd_level`. O gol sofrido chama `duck_crowd`. `_set_paused` e `_exit_tree` chamam `ambient_pause`.
  - `_whistle()` (no máximo um apito a cada 2,5 s) toca no impedimento narrado e nos cartões. Início, intervalo e fim não apitam pela frase, porque cerimônia, vestiário e fim de jogo já apitam.
- Revisão de código: 5 achados importantes corrigidos (detalhe no CHANGELOG).
- Teste `audio_match_test`: 14 verificações. 8 falharam antes da implementação. As 5 novas da revisão falharam contra a primeira versão.
- Save: igual.

## 130. Versão 26.8 (física da bola no 3D)

- `scripts/labs/p3d_ball.gd`: `GRASS_BOUNCE_KEEP := 0.8` aplicado a `vel.x` e `vel.z` no quique (`vel.y < -1.2`).
- `scripts/labs/pixel3d_play_lab.gd`:
  - `_lob_height(u, h)` (estática): arco até `LOB_LAND` (0,78 do caminho) e pulinho de `LOB_HOP` (0,2 da altura) até o fim.
  - `_ball_travel` usa a curva e, no passe longo, ao passar de `LOB_LAND`: `lob_landings += 1`, `sfx("kick")` e `_grass_puff` (CPUParticles3D curto, sem efeito com `reduced` ou `fx_k = 0`).
- Teste `ball_physics_test`: 10 verificações (quique, passe longo, curva e resultado). Contra o código antigo falha.
- Bateria: ball_physics, pixel3d_lab (45/0), play3d_feel (18/0), header3d (18/0), goal_cine (33/0), auto_lance (23/0), narrated_match (35/0);
  test_runner 1078/1 em duas rodadas, com a falha em verificações de tempo diferentes (tempo-limite de 400 ms da defesa; "zoom chute" 1,14 < 1,10 já conhecida), fora do código mudado.
- Save: igual.

## 131. Versão 26.9 (leitura da narração separada da velocidade)

- `scripts/ui/screens/match_screen.gd`:
  - `READ_MULT` {lenta 1,45; normal 1,0; rapida 0,75} e `read_mult()` (chave `narr_read` em SaveManager.settings; valor inválido = normal).
  - `wait_secs(it, spd)` = `read_time(it) × read_mult() ÷ spd`, usado por `_read_wait`. `AUTO_READ` também multiplica por `read_mult()`.
  - `suspense_secs(it)`: 0,6 s × `read_mult()` antes de frases com `goal` (só gols narrados). `_drain` espera com `_hold` (respeita pausa, toque e "simular o resto"); sem pausa com `Motion.reduced()`.
  - Menu de pausa: botão "LEITURA: LENTA/NORMAL/RÁPIDA" (`READ_NAME`, `READ_NEXT`).
- `scripts/ui/screens/more_screens.gd`: seção "LEITURA DA NARRAÇÃO" com chips Lenta/Normal/Rápida; o texto de "VELOCIDADE DA PARTIDA" passou a falar do relógio.
- Teste `narration_read_test` (12 verificações).
- Save: igual (a escolha fica nas configurações, como a velocidade).


## 132. Versão 27.0 (gol sofrido da defesa que falha + placar na tela remontada)

- `scripts/match/match_engine.gd`: `_def_fail_goal()` substitui o sorteio fixo `R() < 0.48` no ramo de defesa falha de `choose()`.
  - Gol (`scored` ou `conceded` nos `highlights`) a menos de `GOAL_GAP` minutos: sem gol.
  - Próximo evento de gol em `ev[i..]` dentro de `GOAL_GAP` minutos: se é do adversário, sai da fila (`ev.remove_at`) e vira o gol do lance; se é nosso, sem gol.
  - Senão, o sorteio de 48% de antes.
  - O texto continua com "adversário marca" (os testes e as estatísticas ao vivo usam essa frase).
- `scripts/ui/screens/match_screen.gd`: `static func shown_score(sc, pending, inflight)` = placar do motor menos os gols ainda na fila (`queue`) e o gol que espera a pausa dramática (`_inflight_goal`). Usado em `_live()` e `_sync_score()`.
- Teste `def_fail_goal_test` (13 verificações; slot 3 restaurado no fim).
- Save: igual.

## 133. Versão 27.1 (botões do menu abrem direto a própria tela)

- `scripts/ui/main.gd`: `enter_career(target := "home")`. A entrada oficial na carreira termina na tela pedida (precisa ser um módulo da carreira; senão, o INÍCIO).
- `scripts/ui/screens/menu_screen.gd`: `_load(slot, target := "home")` repassa o destino para `enter_career`.
- `scripts/ui/screens/menu3d_screen.gd`: `_career_go` chama `_load(last, target)` e mostra "Carreira de <nome> · <clube>". Saiu o temporizador de 0,75 s que abria o módulo depois do INÍCIO (se a entrada demorava, o módulo não abria).
- Teste `menu_buttons_test` (19 verificações): toques de tela (`InputEventScreenTouch`) em cada botão do menu, anota as telas visitadas e confere que nenhum módulo passa pelo INÍCIO; arraste sobre CONTINUAR não entra no jogo. Slot 3 com cópia em disco; configurações restauradas e gravadas no fim. `shots=DIR` salva as telas.
- Evidência: `production/qa/evidence/v27.1_menu_botoes_destinos.png`.
- Save: igual.

## 134. Versão 27.2 (separação entre jogadores, passada pela velocidade, sem sombra dupla)

- `scripts/labs/p3d_rig.gd`: `static func gait_for(speed)` (idle < 0,25 m/s, caminha < 2,8, corrida < 6,6, senão sprint). A mancha de sombra lê `SUN_META` na Viewport: com sombra real, alfa `BLOB_ALPHA_SOFT` 0,32 e tamanho 0,7×0,55; sem, `BLOB_ALPHA` 0,75 e 0,9×0,7.
- `scripts/labs/p3d_world.gd`: `_share_sun_shadows()` grava `sun.shadow_enabled` na Viewport no `_ready` e em `apply_profile`; `_exit_tree` remove a marca.
- `scripts/labs/pixel3d_play_lab.gd`: `_move_toward` escolhe a passada pelo passo real; `const MIN_SEP := 0.9`, `PUSH_SPEED := 8.0`; depois de `_ai_step`, `_separate(dt)` (2 passes entre pares da IA, metade da sobreposição para cada um, limitado a `PUSH_SPEED*dt`; herói e goleiro fixos, com passe final sem limite contra eles) e `_gait_from_motion` (passada pelo deslocamento do quadro depois da separação).
- Teste `p3d_motion_test` (12 verificações): limites de `gait_for`, passada em `_move_toward`, separação depois de 3 quadros com dois marcadores sobrepostos (um no companheiro, um no herói), herói parado, travado fica `idle`, alfa da mancha com perfil EQUILIBRADO e ECONOMICO.
- Save: igual.

## 135. Versão 27.3 (sons de passe, quique, trave, cartão e apito final)

- `tools/sfx_v273.py` gera `assets/audio/sfx/pass.wav`, `bounce.wav`, `post.wav`, `card.wav` e `whistle_end.wav` (determinístico; tem a própria cópia de `save()`, porque importar `sfx_v180.py` roda aquele script e regrava os sons dele).
- `scripts/audio/audio_manager.gd`: os cinco nomes em `SFX`; `pass` e `bounce` em `VARY` e `SFX_REPEAT`; vibração para `post`.
- `scripts/labs/pixel3d_play_lab.gd`: `_ball_travel(..., arrive_sfx := "pass")`; o chute ao gol passa `"kick"` (como antes); o pouso do passe longo toca `bounce`.
- `scripts/labs/pixel3d_goal_lab.gd`: carrega `post` e `bounce`; evento `post` toca `post` (antes `impact`); evento `ground` toca `bounce` quando a bola chega a mais de 2,5 m/s (volume pela velocidade).
- `scripts/ui/fx.gd`: `FX.card` toca `card` no tween do próprio cartão, depois da subida.
- `scripts/ui/screens/match_screen.gd`: `const END_WHISTLE := "whistle_end"`; `_whistle(n := "whistle")`; o apito final não passa pelo filtro de 2,5 s.
- Teste `sfx_new_test` (11 verificações). Créditos em `CREDITOS.md`.
- Save: igual.

## 136. Versão 27.4 (volume geral e silenciar tudo)

- `scripts/save/save_manager.gd`: configurações novas `master` (1.0) e `mute_all` (false). Configurações antigas sem elas ficam com o padrão.
- `scripts/audio/audio_manager.gd`: `apply_volumes()` aplica `master` no barramento Master e o cala com `master` em 0 ou `mute_all`; `set_mute_all(on)` grava e aplica. `set_volume("master", v)` funciona como as outras categorias.
- `scripts/ui/screens/more_screens.gd` (Configurações): botão SILENCIAR TUDO / SOM DESLIGADO · TOCAR PARA LIGAR; controle Geral; porcentagem em cada controle, atualizada ao arrastar.
- Teste `audio_master_test` (10 verificações); guarda e restaura as chaves de configuração que toca. Evidência: `production/qa/evidence/v27.4_config_audio.png`.
- Save: igual (só configurações).

## 137. Versão 27.5 (editar nome, apelido e camisa)

- `scripts/player/player_logic.gd`: `seed_name(s)` devolve `s.seed_n` (nome original) ou `s.n`; `rename(s, nome, apelido, num)` valida (nome 2–35, apelido até 16, camisa 1–99, nome diferente dos companheiros), grava `seed_n` na primeira troca, troca a camisa com o companheiro que a usava e devolve "" ou o motivo da recusa.
- `scripts/match/match_engine.gd` (semente da partida), `scripts/equip/equip_sys.gd` (`stock`, loja da semana) e `scripts/match/lineups.gd` (elenco do adversário): a semente usa `PlayerLogic.seed_name(s)`. Sem troca de nome, a semente é a mesma de antes.
- `scripts/ui/screens/player_screen.gd`: botão EDITAR NOME E NÚMERO (`BtnEditarNome`), editor com nome, apelido, camisa −/+, SALVAR e CANCELAR; SALVAR valida numa cópia e abre `main.modal` (CONFIRMAR / VOLTAR). O texto do aviso escapa `[` (BBCode).
- Teste `rename_test` (13 verificações). Evidências: `production/qa/evidence/v27.5_editor.png`, `v27.5_confirmar.png`, `v27.5_editar_nome.png`.
- Save: igual (`SAVE_VERSION` sem mudança; `seed_n` é opcional).