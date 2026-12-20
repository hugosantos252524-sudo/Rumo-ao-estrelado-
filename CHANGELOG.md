# Changelog: RUMO AO ESTRELATO MOBILE

Resumo por versão. O detalhe técnico de cada versão está em `MIGRACAO.md` (uma seção numerada por versão). O registro por fase dos planos de evolução está em `CHANGELOG_EVOLUCAO_2.md` e `CHANGELOG_GITHUB_EVOLUTION.md`.

## 27.5 (20/12/2026): editar nome, apelido e camisa

Missão ULTRA MASTER, fase de carreira (identidade do jogador).

- **EDITAR NOME E NÚMERO** na tela JOGADOR, para qualquer carreira: nome completo, apelido (nome na camisa) e número de 1 a 99.
- **SALVAR pede confirmação** com o antes → depois. Nada é gravado até CONFIRMAR; VOLTAR e CANCELAR não mudam nada.
- Se um companheiro já usa a camisa escolhida, ele fica com o seu número atual (o aviso mostra isso). Nome igual ao de um companheiro é recusado. Apelido vazio vira o primeiro nome.
- **Sem sortear de novo:** as partidas, a loja da semana e os elencos dos adversários continuam usando o nome original da carreira. Trocar de nome não muda nenhum resultado.
- Estatísticas, troféus, histórico e partidas continuam os mesmos.
- **Revisão de código:** 2 achados importantes (loja e elencos ainda usavam o nome atual; limites menores que os do criador 3D), os dois corrigidos.
- **Teste novo** `rename_test` (13 verificações), visto falhando antes da correção. A carreira do slot 3 é copiada e devolvida igual no fim do teste.
- Save: mesma versão. A carreira só ganha o campo `seed_n` (nome original) na primeira troca de nome.

## 27.4 (20/12/2026): volume geral e silenciar tudo

Missão ULTRA MASTER, fase de áudio (mixagem).

- **Volume Geral** nas Configurações, acima dos volumes de Música, Efeitos, Voz e Ambiente. Ele abaixa tudo de uma vez, sem mexer nos outros.
- **SILENCIAR TUDO:** um toque cala o jogo inteiro e o botão passa a mostrar "SOM DESLIGADO · TOCAR PARA LIGAR". Ao ligar de novo, cada volume volta como estava. Fica guardado para a próxima vez que o jogo abrir.
- Cada controle mostra a porcentagem ("Efeitos · 80%").
- **Revisão de código:** nenhum achado importante.
- **Teste novo** `audio_master_test` (10 verificações), visto falhando antes da correção. As configurações do aparelho voltam ao que eram no fim do teste.
- Nada muda nos saves das carreiras (os dois ajustes novos ficam nas configurações).

## 27.3 (20/12/2026): sons novos no lance 3D e na partida

Missão ULTRA MASTER, fase de áudio. Todos os sons são autorais, feitos por código (`tools/sfx_v273.py`), sem amostras de terceiros.

- **Passe:** a bola que chega no companheiro faz um toque macio. Antes tocava o som do chute forte.
- **Quique:** o passe por cima e a bola que bate forte na grama fazem um baque abafado. Quique fraco fica mudo.
- **Trave:** a bola na trave soa como metal, com vibração no celular. Antes era um impacto genérico.
- **Cartão:** o cartão do árbitro estala quando sobe na tela.
- **Apito final:** três toques, o último longo. Ele sempre toca, mesmo com um cartão narrado logo antes.
- **Revisão de código:** 2 achados importantes, os dois corrigidos (o apito final podia ser engolido por um apito anterior; o estalo do cartão podia tocar depois de sair da tela).
- **Teste novo** `sfx_new_test` (11 verificações), visto falhando antes da correção (10 falhas).
- Só som: o MatchEngine continua decidindo tudo. Nada muda nos saves.

## 27.2 (19/12/2026): no lance 3D ninguém atravessa ninguém

Missão ULTRA MASTER, fase das animações (auditoria A1, A2 e A4).

- **Jogadores não se atravessam:** companheiros e marcadores mantêm pelo menos 0,9 m entre si. Antes, um marcador podia entrar no corpo do companheiro ou do seu jogador. O seu jogador e o goleiro não são empurrados: quem sai do caminho são os outros, em alguns quadros (sem salto).
- **Passada pela velocidade:** parado fica parado, devagar anda, rápido corre e em disparada usa o sprint. Antes, todo jogador que se mexia usava a mesma corrida, mesmo andando. Quem fica travado por outro jogador não corre mais no lugar.
- **Sem sombra dupla:** nos perfis gráficos MÉDIO e ALTO, onde o refletor já faz a sombra de verdade, a mancha escura embaixo do pé virou um contato suave. No ECONÔMICO (sem sombra do refletor) ela continua forte.
- **Revisão de código:** 5 achados importantes, todos corrigidos (correr no lugar quando dois alvos ficam perto, empurrão de um quadro só, sobra encostada no seu jogador, marca da sombra que ficava para a cena seguinte, passada pela velocidade pedida em vez da real).
- **Teste novo** `p3d_motion_test` (12 verificações), visto falhando antes da correção; sem a separação, "ninguém atravessa ninguém" falha (0,15 m).
- Só a cena 3D muda: o MatchEngine continua decidindo os lances. Nada muda nos saves.

## 27.1 (19/12/2026): cada botão do menu faz a sua função

Pedido do dono: "quando eu aperto um botão ele entra no jogo".

- **COMPETIÇÕES, MERCADO DA BOLA, FOOTBALL SOCIAL, PERSONALIZAR e o sino de Avisos** abrem direto a própria tela. Antes, eles entravam primeiro no INÍCIO da carreira e só 0,75 s depois tentavam abrir a tela pedida. Quando a entrada demorava (celular mais lento), o jogador ficava parado no INÍCIO, como se o botão só "entrasse no jogo".
- Ao abrir uma dessas telas pelo menu aparece de quem é a carreira ("Carreira de Rafa · Lobos FC").
- CONTINUAR continua entrando no INÍCIO. NOVA e CARREGAR mostram os espaços de save. Configurações, Presente e Mensagens abrem sem carregar carreira.
- **Revisão de código:** 3 achados importantes, todos corrigidos (o teste novo não deixa mais as configurações de teste no disco e guarda a cópia do save em disco; o aviso de qual carreira abriu).
- **Teste novo** `menu_buttons_test` (19 verificações) com toques de tela de verdade e um arraste em cima de um botão. Antes da correção, 5 verificações falhavam ("menu > INÍCIO > clube").
- Nada muda nos saves.

## 27.0 (19/12/2026): o gol sofrido na sua defesa faz sentido

Missão ULTRA MASTER, Fase 2 (partida). Dois problemas da auditoria (P1 e P2).

- **Defesa que falha:** antes, quando o seu desarme falhava, havia 48% de chance de um gol a mais naquele minuto, sem olhar o resto do jogo. O gol podia cair colado a outro gol ou somar com o gol do adversário que já vinha logo depois.
  - Se o adversário ia marcar nos próximos minutos, o gol do lance passa a ser esse gol: não saem dois.
  - Se houve gol (de qualquer lado) há menos de 6 minutos, ou se o seu time vai marcar logo, o time se recupera.
  - Longe de outros gols, a chance continua 48%.
- **Placar na tela remontada:** se a tela da partida era remontada com gols ainda esperando a vez na narração, o placar podia mostrar o mesmo gol duas vezes. Agora o placar só conta o gol quando ele é narrado.
- **Revisão de código:** nenhum achado importante.
- **Teste novo** `def_fail_goal_test` (13 verificações), visto falhando antes da correção.
- O MatchEngine continua decidindo tudo. Nada muda nos saves.

## 26.9 (19/12/2026): você escolhe o ritmo da leitura

Missão ULTRA MASTER, Fase 3 (narração). A auditoria mostrou que o tempo de leitura e a velocidade da partida estavam no mesmo controle e que não havia opção lenta.

- **LEITURA DA NARRAÇÃO** nas Configurações: Lenta (cada frase fica cerca de 45% mais tempo), Normal ou Rápida (25% menos). Também muda no menu de pausa da partida ("LEITURA: …").
- A **velocidade da partida** (Normal, Rápida, Turbo) continua separada. As duas se combinam, e nenhuma muda o resultado: quem decide é o MatchEngine.
- **Pausa dramática antes do gol:** a frase do gol espera um instante depois da jogada ("…a bola vai… GOL!"). Some com animações reduzidas; tocar na narração adianta. O pênalti já tinha a própria pausa (faixa PÊNALTI e tensão).
- **Revisão de código:** 1 achado importante corrigido (a pausa prometida antes do pênalti nunca disparava; ficou só no gol).
- **Teste novo** `narration_read_test` (12 verificações). Antes da implementação o teste nem rodava.
- Nada muda nos saves.

## 26.8 (19/12/2026): a bola quica de verdade

- **Quique na grama:** a bola perde 20% da velocidade horizontal a cada quique (antes quicava sem perder nada, como num piso liso).
- **Passe longo:** a bola alta desce na grama antes do companheiro, dá um pulinho e chega ao pé dele. O toque tem som de bola e um respingo de grama (some com movimento reduzido ou com os efeitos do 3D desligados).
- **Revisão de código:** 1 achado importante (o teste novo dependia da taxa de quadros), corrigido.
- **Teste novo** `ball_physics_test` (10 verificações). As verificações foram vistas falhando antes.
- O resultado continua decidido pelo MatchEngine. Nada muda nos saves.

## 26.7 (19/12/2026): a torcida joga junto

Auditoria de um agente (Explore) no som da partida narrada: nenhum som faltando, mas a torcida era um laço fixo e vários momentos não tinham som.

- **A torcida acompanha a pressão:** o seu time no ataque deixa a torcida mais alta; o adversário pressionando, mais baixa (de −10 a 0 dB, dentro do volume de Ambiente das Configurações).
- **Gol sofrido cala o estádio:** a torcida some por 2,5 s e volta aos poucos.
- **Apito nos lances narrados:** impedimento e cartões (seus, do adversário e expulsões) agora têm apito. Início, intervalo e fim continuam com o apito das próprias cenas, sem repetir.
- **Pausa de verdade:** pausar a partida pausa a torcida, e sair com a partida pausada não deixa a torcida tocando fora do estádio.
- **Sons sem empilhar:** o mesmo som duas vezes em menos de 0,25 s toca uma vez (por exemplo, "uuuh" seguidos no Turbo). Rajadas de propósito (flashes de foto, chutes, toques) continuam com todos os sons.
- **Revisão de código:** 5 achados importantes, todos corrigidos:
  - flashes de foto mudos;
  - torcida que não voltava depois de pausar logo após o gol sofrido;
  - torcida que continuava fora da partida;
  - volume antigo passando para a partida seguinte;
  - apito duplo no início e no intervalo.
- **Teste novo** `audio_match_test` (14 verificações). As verificações foram vistas falhando antes.
- O placar não muda (o MatchEngine continua decidindo). Nada muda nos saves.

## 26.6 (19/12/2026): treino com a chance de verdade

Auditoria de um agente (Explore) no treino e na evolução. Foram implementados os 4 achados que mudam só a tela; o 5º (tetos +8 e +9 diferentes) fica para decisão de balanceamento.

- **A chance mostrada é a chance sorteada:**
  - O bônus do item de treino equipado agora aparece no painel, com a linha "(+X% do seu equipamento de treino)".
  - Antes ele entrava no sorteio, mas não na tela.
  - Uma única conta (`TrainingSys.effective_chance`) serve à tela e ao sorteio, limitada a 100%.
- **Teto à vista:**
  - O atributo no teto mostra "MÁX" no botão de escolha.
  - O botão vira "TREINAR FIN (SÓ XP)", e o aviso diz que o treino só dá experiência, gasta energia e mantém o risco de lesão.
  - Antes, o botão era igual e cobrava a energia sem avisar.
- **Tela TREINO com as porcentagens reais:**
  - O texto fixo "leve 35%, moderado 60%, intenso 80%" agora vem da conta real (idade, nutricionista, dificuldade e item).
  - A partir dos 30 anos aparece o aviso de que o corpo evolui mais devagar. Aos 33 anos, o "80%" era na verdade cerca de 22%.
- **Antes → depois:** o resultado do treino com ganho mostra "Finalização: 70 → 71 (teto 95)".
- **Revisão de código** (3 achados importantes, corrigidos):
  - Chance acima de 100% na tela.
  - Chance calculada depois do desgaste do item, ou seja, diferente da mostrada.
  - Risco de lesão sumia do aviso de teto.
- **Teste novo** `training_feedback_test` (11 verificações). Contra a tela antiga, as 4 verificações de tela falharam.
- Nada muda nos saves.

## 26.5 (19/12/2026): narração no ritmo de leitura + editar a aparência na carreira

- **Narração mais lenta e legível** (pedido da missão noturna: "a narração está muito rápida"):
  - Antes cada frase ficava 0,55 s na tela, curta ou longa. Agora fica o tempo de ler: cerca de 32 letras por segundo, entre 1,3 e 3,8 s.
  - Gols, cartões e pênaltis ficam meio segundo a mais.
  - Tocar na narração adianta a frase. A velocidade da partida (Rápida, Turbo) continua dividindo o tempo. A pausa não conta.
- **Editar a aparência a qualquer momento da carreira:**
  - Na tela JOGADOR, o jogador criado no criador ganha o botão EDITAR APARÊNCIA.
  - Ele abre o criador só com APARÊNCIA, CORPO, UNIFORME (nas cores do seu clube), PRÉVIA 3D e SALVAR.
  - Nome, posição, número, pé, estilo e atributos não mudam. VOLTAR sai sem salvar.
  - Os heróis clássicos têm a aparência fixa e não mostram o botão.
- **Bug corrigido** (achado na revisão de código): "simular o resto" no meio da narração deixava as frases que faltavam (e o lance 3D) continuarem por cima do fim de jogo. Com o tempo de leitura maior, essa janela ficou grande. Agora a narração para.
- **Testes:**
  - `narration_pace_test` (novo, 10 verificações). A verificação do ritmo falhou com o tempo antigo (0,59 s entre frases).
  - `creator_edit_test` (novo, 13 verificações). A verificação do botão falhou antes da implementação.
- Nada muda nos saves (a aparência já era um campo da carreira).

## 26.4 (19/12/2026): o seu jogador decide sozinho

- **Sem escolhas na partida** (pedido do dono do jogo):
  - A partida não para mais com os cartões de opção. O seu jogador escolhe a jogada sozinho e a tela mostra "▶ Fulano escolhe: ..." com a chance.
  - A escolha usa o valor esperado de cada jogada (chute vale a chance; drible e passe valem a parte que vira gol; na defesa, errar custa mais que acertar rende). Foi a política com a melhor nota no simulador de 300 partidas.
  - Os lances 3D jogáveis (finalização, construção, defesa, falta) continuam abrindo para você jogar. No modo "assistir" eles viram replay.
  - O resultado fica na tela uns 3 segundos e a partida segue sozinha. CONTINUAR adianta.
  - O intervalo também decide sozinho: cansado, poupa energia; perdendo, pede a bola; senão, segue o técnico.
  - "Simular o resto do jogo" continua disponível.
  - Nada anda por baixo de um aviso aberto nem com a partida pausada.
  - As escolhas manuais só voltam com a chave de reversão `match_choices` (sem botão, como o minicampo 2D).
- **Bug corrigido:** um convite ou discussão da vida pessoal que chegava com a virada do dia abria um aviso por cima da partida em andamento. Agora espera o apito final (e a cena de fim de jogo).
- **Revisão de código** (skill code-review, dois passes): 2 problemas importantes, corrigidos:
  - No modo automático, o campo não era preparado para o tipo de lance.
  - Um lance sem opções travava a partida no modo automático (agora sobra o "simular o resto", como no manual).
- **Testes:**
  - Teste novo `auto_lance_test` com 23 verificações. As verificações da tela falharam antes da implementação.
  - Os testes antigos que tocam nos cartões de opção rodam com a chave de reversão ligada.
- Nada muda nos saves.

## 26.3 (19/12/2026): lance 3D de defesa com mais peso

- **Lance 3D de defesa** (o mesmo trabalho da 26.2, agora na defesa):
  - A bola gira no pé do atacante enquanto ele conduz, e também no pé do seu jogador nos lances de ataque. Virar no lugar não faz a bola girar.
  - A câmera treme nas trombadas (bote, disputa, bloqueio, defesa do goleiro) e mais forte no gol sofrido. Antes, na defesa, ela nunca tremia. Com "reduzir movimento" ligado, não treme.
  - No gol sofrido, a bola cai no fundo da rede e quica.
- **Revisão de código** (skill code-review): 3 problemas importantes, todos corrigidos:
  - A bola girava quando o jogador só virava no lugar.
  - Um lance interrompido podia sacudir a câmera do lance seguinte.
  - O teste dependia da opção "reduzir movimento" salva na máquina.
- **Testes:** `play3d_feel_test` passou de 9 para 18 verificações. Todas as verificações novas foram vistas falhando antes da correção.
- Nada muda nos saves.

## 26.2 (19/12/2026): carreira mais justa e lance 3D com mais peso

Versão feita com quatro agentes do estúdio: designer de jogo, designer de UX, testador de QA e artista técnico. Cada um auditou uma área, e as propostas foram conferidas no código antes de entrar.

- **Gameplay** (designer de jogo):
  - Negociação: pedir um salário absurdo levava a contraproposta do clube direto ao teto. Agora o clube sobe até a metade do caminho.
  - Dia tático: "Bola parada" era pior que "Estudar o adversário" em tudo. Agora rende +5% (contra +4%), mas custa energia e não agrada o técnico.
  - Desafio do treinador: gastar pontos de nível cumpria o desafio na hora. Agora só a evolução no treino conta, e a tela avisa.
- **Retorno na tela** (designer de UX):
  - Treino com ganho: "+1 FIN" sobe com um anel verde e som de conquista. Sem ganho, o som é neutro, para não parecer prêmio.
  - Aceitar ou recusar o desafio do treinador agora mostra um aviso com a meta, o prazo e a mudança com o técnico.
- **Bugs** (QA):
  - As propostas feitas no fim da temporada nunca expiravam e ocupavam as 4 vagas de proposta. Agora expiram.
  - "Sair com os companheiros" e "Conhecer gente" deixavam o saldo negativo. Agora pedem o dinheiro antes e mostram o custo no cartão.
  - A fisioterapia com lesão agora mostra os € 300 no cartão.
  - Os anos de contrato não ficam mais negativos. A tela mostra "Contrato vencido: renove".
- **Lance 3D de construção** (artista técnico):
  - A bola gira enquanto rola no passe e no drible. Antes ela deslizava parada.
  - Depois do gol, a bola cai no fundo da rede e quica. Antes ficava parada no ar, na linha do gol.
  - O goleiro se arma com um pulinho de prontidão quando o atacante prepara o chute. Ele continua sem mergulhar antes do chute.
  - A câmera dá um tremor curto no chute, na trombada e no gol, mais forte no gol. Com "reduzir movimento" ligado, não treme.
- **Testes:**
  - Novo teste `career_loop_test` (16 verificações). As verificações dos problemas acima foram vistas falhando antes da correção e passando depois.
  - Novo teste `play3d_feel_test` (9 verificações) para o lance 3D. No código antigo, 4 falham.
- **Revisão de código** (skill code-review): 3 problemas importantes, todos corrigidos:
  - Pontos gastos enquanto o desafio estava só oferecido contavam depois do aceite.
  - O teste novo apagava o slot 3 guardando a cópia só na memória. Agora a cópia fica em arquivo.
  - O tremor de um lance podia passar para o lance seguinte, porque a cena 3D é reaproveitada.
- Nada muda no formato dos saves.

## 26.1 (19/12/2026): evolução com o herói e sons nas mini cenas

- **Tela de EVOLUÇÃO** (proposta do artista técnico na 26.0): o seu jogador aparece embaixo do cartão, comemora quando o geral sobe e cruza os braços. Some com "reduzir movimento" ligado.
- **Sons** (designer de som):
  - Vitória: o troféu tem som de troféu ao pousar, e os fogos alternam estouro e brilho.
  - Derrota: a torcida lamenta quando aparece DERROTA. O apito continua um só.
  - Lesão: vento quando o jogador cai.
  - Pazes: vento na entrada e sino quando os corações se juntam.
  - Evolução: som de subida antes do resultado.
- **Testes:** novo teste confere o herói na tela de EVOLUÇÃO (de frente e, depois, comemorando). As capturas de tela ganharam a EVOLUÇÃO.
- **Revisão de código** (skill code-review): 2 problemas importantes, os dois corrigidos (captura seguinte coberta pela EVOLUÇÃO; apito dobrado na derrota).
- Nada muda nos saves.

## 26.0 (19/12/2026): estúdio completo (game designer, artista técnico e roteirista)

Versão feita com três agentes do estúdio. Cada um auditou uma área, e as propostas foram conferidas no código antes de entrar.

- **Gameplay** (game designer):
  - "Poupar energia" no intervalo agora recupera fôlego para o 2º tempo (+10). Antes só valia depois do jogo, e "Pedir a bola" era sempre a melhor escolha.
  - "Segurar a bola" não esquenta mais o ritmo nem apaga a leitura da defesa. Antes, segurar e depois chutar era sempre o certo.
  - A chance mostrada em cada opção (ALTA, MÉDIA...) já inclui o bônus tático, igual ao sorteio.
- **Narração** (roteirista): os resultados dos seus lances têm 4 frases cada, sem repetir na partida: chute para fora, trave, cabeçada por cima, drible, passe, desarme, segurar e impedimento.
- **Mini cenas** (artista técnico):
  - No convite, o seu jogador chega, comemora quando o envelope aparece e cruza os braços.
  - Na discussão, ele aparece triste no lugar do retrato e vira de costas.
- **Testes:** os dois ajustes de gameplay foram vistos falhando sem a correção (219/2) e passando com ela (221/0). Novo teste confere que chute para fora nunca cita o goleiro e que toda defesa cita, porque a cena 3D lê isso.
- **Revisão de código** (skill code-review): nenhum problema importante.
- Nada muda nos saves.

## 25.9 (19/12/2026): narração coerente e pazes com o herói

- Apito final diz o resultado: vitória, virada, goleada, empate, derrota, virada sofrida ou goleada sofrida, com frases que variam. Na prorrogação empatada do mata-mata, anuncia os pênaltis.
- Defesas do goleiro adversário variam a frase (4 por estilo de goleiro, sem repetir na partida). Nenhuma diz que ele ficou com a bola, porque pode haver rebote.
- Falas que contradiziam o jogo saíram:
  - chuva começando em dia de sol;
  - gramado pesado sem chuva;
  - "falta de tempo" no começo do jogo e "mosaico do começo do jogo" no fim;
  - lembrança de gandula no estádio de fora;
  - "olé" com o time perdendo;
  - falas sobre você quando você está no banco, expulso ou substituído;
  - "pênalti no último minuto" no meio do jogo.
- Frases repetidas da torcida trocadas por frases novas.
- Começando no banco, a discussão pessoal aparece como "Do banco, você não tira da cabeça…", e não "você entra em campo".
- Indo para a prorrogação, o relógio não volta mais (90+X) e a linha traz o placar.
- Mini cena "pazes feitas": o herói animado entra andando, comemora quando o coração se junta e fica de braços cruzados ao lado do retrato.
- Testes: o teste de coerência confere o apito final, falas fora de clima ou minuto, defesas sem repetir e as regras das falas. A verificação nova do "último minuto" foi vista falhando com o texto antigo.
- A revisão de código (skill code-review) achou uma defesa que dizia "fica com a bola" seguida de "a bola sobra na área". Foi corrigida e ganhou teste.
- Nada muda nos saves nem nas chances dos lances: as frases são escolhidas por um sorteio separado.

## 25.8 (19/12/2026): Godot 4.8

- O jogo passa a usar o Godot 4.8 estável (a versão estável mais recente), no lugar do 4.7.2. Editor e modelos de exportação Android baixados do release oficial, com SHA-512 conferido.
- Nada mudou no código do jogo para a troca: a importação não teve erros e a bateria completa passou no 4.8 (1076 + 200 + 35 + 18 verificações, layout, toque e laboratório 3D sem falhas).
- GitHub (CI) e o script `tools/preparar_ambiente.sh` agora baixam o Godot 4.8.
- A branch nova é `migration/godot-4.8`. As branches antigas continuam no 4.7.2.
- Mesma chave de assinatura: instala por cima da versão anterior. Saves continuam iguais (SAVE_VERSION igual).
- Desempenho no Android ainda precisa ser conferido em aparelho real.

## 25.7 (19/12/2026): seus gols com contexto

- Os gols que saem dos seus lances (chute, drible, assistência, pênalti, falta) e o gol sofrido depois de uma falha sua agora também dizem o que significam: abre o placar, empata, vira, amplia, desconta, no fim do jogo.
- Cena de vitória com frase conforme o placar (goleada, sem sofrer gol, vitória suada), com contorno para ler sobre a torcida.
- Testes: o teste de coerência confere que todo gol de lance do atleta traz o contexto (visto falhando sem a correção: 10 gols, 0 com contexto) e que as frases de fim de jogo mudam com o placar (197 verificações).
- Revisão de código (skill code-review) achou e foram corrigidos: vitória em copa ou nos pênaltis não fala mais em "três pontos" (tem frase própria, e derrota nos pênaltis também); na prorrogação, "minutos finais" só aparece no fim dela (antes todo gol da prorrogação ganhava essa frase); a frase da vitória fica sempre abaixo do título, mesmo em tela mais baixa.
- Nada muda nos saves nem nas chances dos lances.

## 25.6 (19/12/2026): narração viva e fim de jogo

- Narração por texto: cada gol diz o que significa (abre o placar, empata, vira, amplia, desconta, goleada, gol no fim).
- Frases da narração não se repetem dentro da mesma partida (mais variações de construção de jogada e de gol).
- Placar lembrado aos 75', no intervalo e no intervalo da prorrogação.
- A jogada que leva ao gol nunca aparece com minuto fora de ordem; textos de "reta final" não aparecem mais no meio do segundo tempo.
- Cena de derrota: herói maior e mais visível, para no meio do campo de frente antes de sair; frase muda conforme o placar (perder por 1, sem marcar, goleada). Empate também com frase conforme o placar.
- Teste de coerência ampliado: placar das falas, ordem dos minutos e frases repetidas (193 verificações).
- Nada muda nos saves (SAVE_VERSION igual). As chances dos lances não mudaram.

## 25.5 (19/12/2026): polimento

- Disputa de pênaltis: o cobrador não cobre mais a legenda ("Empate! Vai para os pênaltis...").
- Treino de reflexo: o aviso ERROU / BOA! / PERFEITO! sobe a partir do campo e não cobre mais "Repetição 1 de 3".
- Novo teste de coerência: em 60 partidas simuladas, os melhores momentos e a narração nunca mostram mais gols que o placar (181 verificações). Também roda no GitHub.
- Nada muda nos saves (SAVE_VERSION igual).

## 25.4 (14/12/2026): cabeceio em 3D

- Cabeceio agora é jogado em 3D: o companheiro cruza da ponta, o seu jogador corre, salta e cabeceia na hora em que a bola chega. Você desliza o dedo (ou toca no canto) para escolher onde a cabeçada vai.
- No escanteio, atacar a bola na área também vira a cabeçada em 3D.
- Animação nova de cabeceio: salto de verdade, braços abertos e a cabeça batendo na bola.
- Quem decide se foi gol continua sendo o motor da partida; a cena só mostra o resultado. O gesto escolhe o canto.
- Com a chave de reversão do minicampo antigo, o cabeceio fica como antes.
- Nada muda no save. As suas carreiras continuam como estavam.

## 25.3 (14/12/2026): narração com nomes e APK mais leve

- A narração das chances agora cita os jogadores: em vez de "o atacante adversário", "o goleiro do seu time" ou "o companheiro", aparece o nome de quem está em campo (do seu elenco e do elenco do adversário).
- O gol do adversário tem autor na narração e na tarja da tela, e os dois sempre mostram o mesmo jogador.
- Na Seleção, os textos do seu lado continuam sem nomes (o elenco do clube não joga lá).
- APK mais leve: as capturas de desenvolvimento não entram mais no aplicativo (cerca de 13 MB a menos).
- Nada muda no save. As suas carreiras continuam como estavam.

## 25.2 (14/12/2026): estatísticas ao vivo na narração

- A central da narração ganhou um painel de estatísticas: finalizações dos dois times e o seu jogo (gols, assistências, passes-chave e desarmes), atualizado a cada lance.
- No intervalo, o painel mostra como foi o 1º tempo.
- Os números saem só do que foi narrado (gols, chances, os seus chutes e pênaltis, assistências), então sempre batem com o placar.
- Antes do apito, um momento curto "OS TIMES SE ALINHAM" (a partida narrada pulava o alinhamento depois da entrada em campo 3D).
- Esta versão traz junto a partida narrada da 25.1 (que não saiu em APK separado).
- Nada muda no save. As suas carreiras continuam como estavam.

## 25.1 (14/12/2026): partida narrada (sem o minicampo 2D)

- A partida agora é contada pela CENTRAL DA NARRAÇÃO: cada acontecimento vira um cartão com o minuto, o tipo (GOL, JOGADA, CHANCE, SEU LANCE, CARTÃO, ARBITRAGEM, SUBSTITUIÇÃO), o time e o texto do narrador. Os mais recentes ficam na tela (até 7).
- O minicampo 2D saiu da partida. Os lances do seu atleta continuam abrindo as cenas 3D (finalização, jogada, defesa, falta).
- Quando a bola chega ao seu atleta, a narração avisa "SUA VEZ!" antes de o lance abrir.
- O placar mostra o estado da partida: AO VIVO · 1º TEMPO, 2º TEMPO, PRORROGAÇÃO, INTERVALO, PAUSADA ou ENCERRADA.
- Pré-jogo: a escalação aparece em lista (posição, número, nome e força dos 11 titulares, e os reservas embaixo), com o seu atleta destacado.
- Toque na narração para adiantar até o próximo acontecimento.
- O minicampo 2D continua no jogo (treinos e cenas que o usam) e pode voltar na partida por uma chave interna de segurança. Nada foi apagado.
- Nada muda no save. As suas carreiras continuam como estavam.

## 25.0 (14/12/2026): partida mais justa (goleiro, gols do adversário e lances 3D)

- Goleiro: nas cenas 3D de defesa e de jogada, ele só reage depois que a bola sai do pé (tempo de reação de cerca de 0,15 s). Antes do chute ele pode se posicionar, mas não mergulha mais numa bola que ainda não foi chutada, nem "teleporta" até ela.
- Gols do adversário (e do seu time) na simulação: nunca saem colados. Há no mínimo 6 minutos entre dois gols, e nenhum cai em cima de um lance seu.
- Todo gol simulado agora vem com a jogada narrada antes (troca de passes, contra-ataque, cruzamento, escanteio...) e com um texto próprio para o gol. Nada de gol "do nada".
- Durante o seu lance (cena 3D, falta, resultado), a partida fica congelada: sem pausa com "simular o resto", sem sair pela barra de abas e sem outro lance em paralelo. O placar só muda uma vez.
- Cada acontecimento da partida tem um número único. O mesmo lance nunca é resolvido nem pontuado duas vezes, nem com toque duplo.
- Nada muda no save. As suas carreiras continuam como estavam.

## 24.9 (13/12/2026): marcador no Campo ao Vivo

- Campo ao Vivo (Treino): agora tem um marcador. Ele fecha pelo lado do gol e dá o bote quando chega perto de quem está com a bola. Parado ou devagar, é fácil perder a bola ("DESARME!"); em disparo, ele quase não acerta ("PASSOU DO MARCADOR!"). Bola solta perto dele, ele afasta para longe do gol ("AFASTOU!").
- O uniforme do marcador é sempre o que mais contrasta com a camisa do seu time.
- Placar do treino no topo: gols, chutes, defesas do goleiro e bolas perdidas.
- O texto "Protótipo · Fase 1" virou "Treino livre".
- Nada muda no save nem na carreira; o Campo ao Vivo continua sem gravar nada.

## 24.8 (13/12/2026): Football Social, o que estão falando de você

- Rede social: seção nova "O QUE ESTÃO FALANDO", com posts de outros perfis reagindo à sua carreira. O perfil oficial do seu clube comemora jogos e conquistas e manda força quando você se machuca. A imprensa (@bola_na_rede) aponta polêmicas, o @mercado_da_bola comenta propostas, o rival provoca e um companheiro de elenco elogia a sua evolução.
- Cada post tem curtidas e comentários da torcida que combinam com o assunto: força na lesão, crítica na polêmica, torcida pedindo para ficar no mercado.
- Tudo simulado e offline, com perfis fictícios. O feed é montado a partir das notícias que a carreira já guarda: nada novo vai para o save, e abrir a tela não muda seguidores nem o sorteio da carreira.
- A lista dos seus próprios posts passa a se chamar "SEUS POSTS".

## 24.7 (13/12/2026): chute por gesto no Campo ao Vivo

- Campo ao Vivo (Treino): com a bola no pé, deslize o dedo rápido e solte para chutar na direção do gesto. Gesto rápido = chute forte e alto; gesto mais lento = chute colocado. Arrastar devagar continua sendo correr, e dois toques parados continuam dando o toque longo.
- O goleiro agora defende: chute fraco ou no meio para nele ("DEFESA DO GOLEIRO!"); chute forte no canto passa. Ele só reage a chutes do jogador.
- O jogador faz a animação do chute (antes a corrida cortava o movimento).
- Nada muda no save nem na carreira; o Campo ao Vivo continua sem gravar nada.

## 24.6 (13/12/2026): carreiras mais seguras ao apagar

- Apagar carreira agora pede duas confirmações. A primeira mostra de quem é a carreira (nome, posição, clube e temporada) e explica que só aquele espaço some. A segunda pede "SIM, APAGAR". Um toque sem querer não apaga mais nada.
- Substituir carreira (começar uma nova num espaço ocupado) mostra o nome e o clube da carreira que vai sair.
- A lista de espaços mostra a posição e a data e hora do último salvamento de cada carreira.
- Teste novo (`slots_test`): cria duas carreiras, apaga uma pelo menu e confere que a outra continua idêntica, byte a byte, no mesmo dia.
- Nada muda no formato do save. A data mostrada já era gravada em todos os saves.

## 24.5 (13/12/2026): comemorações novas e câmeras mais bonitas

- Três comemorações novas no gol do lance 3D: aviãozinho (braços abertos, inclinando de um lado para o outro), pedir silêncio (dedo na frente da boca) e dancinha. Agora são 9 comemorações sorteadas.
- Comemoração do gol: a câmera ficou mais afastada. O jogador aparece inteiro e o letreiro "GOL!" não cobre mais o rosto (antes a câmera ficava colada no corpo e cortava os braços).
- Preparação do chute: o giro da câmera ficou mais aberto e o jogador não sai mais pela borda da tela em nenhum momento do giro.
- Menu: o título da novidade em destaque termina em "…" quando é comprido (antes era cortado no meio da palavra).
- Treino: o card do Campo ao Vivo não fala mais em "protótipo".
- Nada muda no save. Carreira, partidas e regras não mudam.

## 24.4 (13/12/2026): chutes e impedimento que fazem sentido no lance 3D

- Chutes no lance 3D: um gesto bem feito (deslize na direção do gol) agora quase sempre leva a bola no alvo. Quando não vira gol, o mais comum passa a ser a defesa do goleiro, e não a bola para fora. Antes, mesmo com o gesto certo, cerca de 4 em cada 10 chutes iam para fora; agora são cerca de 2 em 10. Gesto torto continua errando mais. A chance de gol não mudou.
- Impedimento: a bandeira passa a subir na hora do chute, com apito, e a tela mostra "A BANDEIRA SUBIU ANTES DO CHUTE". Antes a bola podia ir para fora e só depois aparecer "impedido", o que não fazia sentido. Impedimento nos chutes também ficou cerca de 40% mais raro.
- Câmeras do lance: na preparação e na hora de deslizar o dedo, o atacante aparece inteiro (antes ficava cortado na borda). No chute para fora, a câmera fica atrás do atacante e mostra a bola passando ao lado do gol (antes mostrava só grama).
- Ritmo: depois de um lance sem gol (defesa, fora, trave, impedimento), a partida volta cerca de 1 segundo mais rápido. O gol mantém o tempo da comemoração.
- Primeiro chute mais suave: os efeitos de imagem do chute são preparados antes da bola sair, para evitar uma travadinha no primeiro chute.
- Testes novos: lógica dos chutes (6 verificações em 960 partidas simuladas) e impedimento no lance 3D.
- Nada muda no save. Carreiras e regras da carreira não mudam.

## 24.3 (13/12/2026): Central Oficial mais rápida

- A Central Oficial (novidades da HUGO GAME STUDIO) abre em cerca de metade do tempo: as primeiras notícias aparecem na hora e o resto entra em seguida, sem travar a tela. Antes a lista inteira (mais de 80 notícias) era montada de uma vez, e a tela ficava um pouco mais lenta a cada atualização.
- Correção: notícias publicadas no mesmo dia podiam aparecer fora de ordem. Agora a mais nova vem sempre primeiro.
- Teste novo da Central (ordem das notícias e montagem da lista).
- Nada muda no save. Carreira, partidas e regras não mudam.

## 24.2 (13/12/2026): Visual Upgrade 2.0, Fase 12 (bateria completa e correções)

- Correção: com a qualidade ALTA, se o celular não aguentava, cada lance novo voltava para a ALTA e engasgava de novo. Agora, depois da primeira queda, os próximos lances da mesma sessão já começam na MÉDIA. Vale para o lance do gol, para os passes e dribles e para o campo ao vivo. Ao fechar o jogo, a ALTA volta a ser tentada.
- Correção: a medição de quadros por segundo do lance não era zerada entre um lance e outro e contava o carregamento da cena. Um engasgo normal de abertura podia baixar a qualidade sem o aparelho ser fraco. Agora cada lance mede do zero e ignora o primeiro segundo.
- Robô de toques rodado com três sementes novas (4.500 ações): nenhum problema e nenhum travamento de "dia não avança".
- Bateria completa refeita.
- Nada disso vai para o save. Carreira, saves, partidas e regras não mudam.
- **Desempenho no Android continua não medido em aparelho real.**

## 24.1 (13/12/2026): Visual Upgrade 2.0, Fase 11 (qualidade do 3D em três níveis)

- Configurações → "Qualidade do 3D" agora tem AUTOMÁTICA, BAIXA, MÉDIA e ALTA.
  - BAIXA é a antiga ECONÔMICA (pixel maior, sem sombra, menos torcida).
  - MÉDIA é a antiga ALTA (mesmo visual de antes). Quem tinha escolhido ALTA continua com o mesmo visual, agora com o nome MÉDIA.
  - ALTA é nova, para celular forte: mesmo tamanho de pixel (o estilo não muda), até 60% mais torcida, 30% mais partículas e sombra mais nítida perto da câmera.
- AUTOMÁTICA continua igual: começa na MÉDIA e cai para a BAIXA se o aparelho não aguenta.
- No lance do gol, se a ALTA ficar abaixo de 28 quadros/s, a cena desce sozinha para a MÉDIA.
- **Desempenho no Android não medido em aparelho real.** No computador de testes (sem placa de vídeo), o estádio grande ficou com 26 quadros/s na ALTA e 32 na MÉDIA; o lance do gol, 40 e 38.
- Carreira, saves, partidas e regras não mudam.

## 24.0 (13/12/2026): Visual Upgrade 2.0, Fase 10 (interface e efeitos discretos)

- Rastro da bola: uma fita fina e clara atrás da bola nos chutes rápidos (acima de 50 km/h), que some em poucos quadros quando a bola para. Desligado no perfil ECONÔMICO.
- Câmera lenta com a borda da imagem escurecendo de leve, na medida exata da lentidão; volta ao normal junto com a velocidade.
- O letreiro "GOL!" (e "DEFESA!", "ERROU!"…) entra crescendo e assenta no tamanho normal.
- O aviso "DESLIZE O DEDO…" pulsa devagar enquanto espera o chute.
- Com "animações reduzidas" ligado, nada disso aparece (só o letreiro, sem crescer).
- Carreira, saves, partidas e regras não mudam.

## 23.9 (13/12/2026): Visual Upgrade 2.0, Fase 9 (câmera e faixa do gol)

- Câmera atrás da rede: no gol, depois da vista lateral, a câmera passa para trás do gol, na linha da bola, e mostra a rede balançando com o goleiro batido no chão e o atacante ao fundo. Com "animações reduzidas" ligado, o corte não acontece.
- Faixa de TV do gol na partida: nome (ou apelido) do jogador, o minuto e o placar atualizado (ex.: "GOL DE RAFA · 11'" / "LOBOS FC 1 x 0 LEÕES FC"), na ordem mandante x visitante.
  - O placar é lido do MatchEngine na hora: a cena nunca soma gol por conta própria.
  - Gol de companheiro com passe seu aparece como "GOL! PASSE DE …".
  - Defesa, erro e impedimento não mostram a faixa.
- Carreira, saves, partidas e regras não mudam.

## 23.8 (13/12/2026): Visual Upgrade 2.0, Fase 9 (rede e comemorações)

**Rede do gol com molas**
- A rede agora é uma malha de molas (18 × 7 pontos): a bola estufa a rede no ponto onde entrou, a onda corre até os cantos e volta, e a rede para sozinha em 1 a 3 segundos.
  - Medido: estufa 37 cm no ponto do chute; a onda chega ao canto oposto em 0,6 s; a rede assenta em 2,4 s.
  - As traves e o chão seguram a rede (não se mexem); dois gols seguidos não fazem a rede explodir.

**Comemorações novas**
- Deslizar de joelhos: o jogador corre, cai de joelhos e desliza com os braços para cima.
- Braços cruzados olhando para a torcida.
- Apontar para a arquibancada com o braço esticado.
- A comemoração é escolhida pelo tipo do gol (sem mudar quem decide o gol: continua sendo o MatchEngine):
  - gol no ângulo → aponta para a torcida (60%);
  - gol rasteiro → deslize de joelhos (55%);
  - bola na trave e dentro → braços cruzados (50%);
  - o resto sorteia entre as 6 comemorações.

- Joelho no gramado e sola sem afundar; nas poses em pé os dois pés ficam no chão.
- O estilo em blocos e o personagem continuam os mesmos. Carreira, saves, partidas e regras não mudam.

## 23.7 (13/12/2026): Visual Upgrade 2.0, Fases 7 e 8 (passadas, goleiro, árbitro e bola)

**Fase 7: passadas e comemoração**
- O pé de apoio fica preso ao gramado na caminhada, corrida, sprint e drible. O ritmo das pernas passa a vir da distância que o corpo andou, e as pernas foram refeitas com cálculo de alcance (IK): o pé vai para trás no chão na mesma velocidade em que o corpo vai para frente.
  - Deslizamento medido: caminhada 98% → 6%; corrida 81% → 9–10%; sprint 23–42% → 11%; drible 9–10%; goleiro correndo 9%.
  - Campo ao vivo: 12% andando e 9% em sprint. Tela de carregamento: 19%.
- A corrida agora toca o chão (antes o pé mais baixo ficava 3 cm no ar).
- Troca caminhada ↔ corrida ↔ sprint sem o pé "correr": a nova passada começa na mesma fase do ciclo, e a mistura dura o mesmo tempo real em qualquer velocidade.
- Saída e pouso do pé com curva suave: o pé sai do chão ainda indo para trás e pousa já acompanhando o chão.
- Em câmera lenta o pé continua preso; parado no lugar, a corrida roda no tempo normal.
- Comemoração, pulos, lamento, aplauso, taça e espera: os pés ficam no chão. Só sai do chão nos pulos de verdade (até 20–30 cm). Antes a comemoração ficava até 42 cm no ar mais da metade do tempo, e o pulo afundava 17 cm no gramado.

**Fase 8: goleiro, árbitro e bola**
- Bola com gomos pretos arredondados de bola de futebol (textura 64 × 32, sem marca) e esfera mais redonda (16 × 10 faces, era 10 × 6).
- Goleiro: luva maior (palma larga) com punho em outra cor, cotoveleira e faixa no peito.
- Árbitro: distintivo amarelo no peito, bolso, apito no cordão e relógio no pulso; continua sem número.

- O estilo em blocos e o personagem continuam os mesmos. Carreira, saves, partidas e regras não mudam.

## 23.6 (13/12/2026): Visual Upgrade 2.0, Fase 6 (luz)

- Luz de preenchimento suave em todas as cenas 3D com estádio (carregamento, menu, lance da partida, estádio e campo ao vivo). Ela vem do lado oposto ao refletor, é fraca e não faz sombra, então o lado escuro dos jogadores e da arquibancada deixa de virar uma mancha preta.
- A cor muda com o horário do jogo:
  - noite: azul frio;
  - dia: azul-céu claro;
  - tarde: lilás, contra o refletor laranja.
- Com céu nublado ou chuva o preenchimento fica um pouco mais forte e acinzentado; no calor puxa para o quente.
- Sombra só nos perfis médio e alto (EQUILIBRADO); o ECONÔMICO continua sem sombra. Agora isso é conferido nos testes para os quatro campos 3D.
- Desempenho: o preenchimento é uma luz direcional sem sombra (custo muito baixo). Ainda falta medir em aparelho Android real.

## 23.5 (13/12/2026): Visual Upgrade 2.0, Fase 5 (estádios)

- Arquibancadas com profundidade, nos 4 portes (pequeno, médio, grande e final):
  - escadas de acesso a cada 12 m (corredores mais claros, sem torcedor em cima);
  - fileiras de trás um pouco mais escuras;
  - mureta na frente com faixa na cor do clube da casa e parede no fundo, para não ficar um vazio atrás da última fileira.
- Placas: moldura escura contínua, filete claro no alto de cada placa e placas também nas laterais (médio, grande e final). As placas continuam só com o estúdio e o jogo, sem marcas reais.
- Refletores: cada painel virou uma moldura escura com lâmpadas separadas, e o brilho em volta ficou menor, então dá para ver o refletor.
- A torcida fica um pouco menor por causa das escadas; a ordem pequeno < médio < grande continua.

## 23.4 (13/12/2026): Visual Upgrade 2.0, Fase 4 (gramado e linhas)

- Linhas do campo não se quebram mais de longe. Antes, a linha da grande área e a de fundo viravam um tracejado quando ficavam mais finas que um pixel. Agora cada linha tem pelo menos cerca de 1,5 px na tela; de perto continua com a largura real (12 cm).
- Gramado com ladrilho de 44 m (antes repetia a cada 11 m), ruído mais baixo para as faixas de corte aparecerem e manchas suaves que quebram a repetição. O bloco de pixel continua do mesmo tamanho (estilo mantido).
- Vale para todas as cenas 3D com campo: carregamento, menu, lance da partida, estádio e campo ao vivo.
- Na primeira abertura depois da atualização, o shader novo das linhas é compilado uma vez (cerca de 1 s a mais só nessa vez).

## 23.3 (13/12/2026): Visual Upgrade 2.0, Fase 3 (uniformes)

- Acabamento do uniforme em todos os jogadores 3D (você, companheiros, adversários e goleiros):
  - gola e punho da manga curta na segunda cor do uniforme;
  - faixa no alto da meia. A cor é escolhida para aparecer: se a meia já é da segunda cor, a faixa usa a cor da camisa;
  - número da camisa com contorno fino (camisa escurecida, ou clareada quando o número é escuro).
- Os estilos que já tinham gola ou punho próprios (clássico, personalizado, moderno, manga longa) não ganham outro por cima. O goleiro (manga longa) não ganha punho.
- O desenho 2D do jogador usa as mesmas peças, então mostra o mesmo acabamento.
- Rosto, cabelo, proporções, cores e animações não mudaram. Saves não mudam.

## 23.2 (13/12/2026): Visual Upgrade 2.0, Fase 2, carregamento completo e menu novo

- Acabou a mancha marrom pontilhada na coxa, na camisa e no pescoço do jogador 3D.
  - Era a sombra do refletor caindo no próprio corpo (bermuda e braços).
  - Agora os blocos do jogador não recebem essa sombra no corpo, mas continuam projetando sombra no gramado.
- Contorno preto fechado nos cantos. O contorno antigo crescia cada face pela própria normal, e os cantos abriam (traço em degraus ou duplo). O novo empurra cada vértice pelo canto da caixa e fica um pouco mais fino (1,3 cm).
- Vale para todas as cenas 3D (carregamento, lance da partida, estádio, campo ao vivo e criador), porque o boneco é o mesmo.
- O personagem, as proporções, as cores e as animações não mudaram.
- Teste: `loading3d_test` com 4 checagens novas (37 no total). A sonda `visual_audit_probe` ganhou o modo `palco=1`, que fotografa a tela rodando com e sem a sombra.
- Sem mudança de save nem de `SAVE_VERSION`.

### Tela de carregamento: a sequência agora toca inteira (pedido do dono)
- Problema no aparelho: o carregamento real terminava em cerca de 1,5 s e, nesse tempo, a abertura "HUGO GAME STUDIO apresenta" ficava por cima do estádio. Dava para ver só o escudo do estúdio, um piscar do estádio e o menu. O jogador nunca chegava a chutar.
- Agora o palco só começa depois da abertura do estúdio, e a sequência de 9 s toca até o fim: parado com a bola, corrida, chute, olhar para o gol e braços cruzados. Só então o menu aparece.
- A barra acompanha a sequência, mas nunca passa do carregamento real. Se o carregamento demorar mais, o jogador repete o ciclo até terminar.
- A câmera ficou mais perto (8 m em vez de 11 m), e o jogador aparece maior.
- O teste `loading3d_test` troca a checagem "sem espera depois do fim" (regra antiga) por: a sequência toca até o fim, o chute acontece, termina de braços cruzados e o menu vem logo depois da pose final.

### Menu principal novo (referência enviada pelo dono)
- Jogador 3D de perto no estádio à noite, com a estátua cinza dele ao fundo. É o mesmo boneco da partida e do criador; com carreira salva, é o jogador criado.
- Barra de cima com o logo THE FOOTBALL LIFE / RUMO AO ESTRELATO e quatro botões: presente, mensagens (Central Oficial, com o número de novidades), avisos e configurações.
- Botões grandes: CONTINUAR CARREIRA (quando há save), NOVA CARREIRA, CARREGAR CARREIRA, COMPETIÇÕES, MERCADO DA BOLA, FOOTBALL SOCIAL e PERSONALIZAR.
- Carrossel DESTAQUES DA TEMPORADA com as três últimas novidades da Central Oficial. Troca sozinho a cada 5 s e tem setas.
- COMPETIÇÕES, MERCADO, SOCIAL, PERSONALIZAR e avisos ficam dentro da carreira. O menu entra pela porta oficial (a última carreira salva) e abre o módulo. Sem carreira salva, o menu explica o caminho e não abre nada.
- Ícones desenhados em vetor pelo próprio jogo, sem imagens nem marcas de terceiros. O símbolo de marca esportiva da imagem de referência não foi copiado.
- O menu anterior continua no jogo: Configurações > Interface > Menu principal > ANTERIOR. Se o jogo cair no menu novo, a proteção contra quedas volta sozinha para o anterior.
- Testes:
  - novo `menu3d_test`;
  - `nav_audit`, `hub2_nav` e o bloco de interface do `test_runner` conferem os atalhos do menu anterior e por isso pedem esse menu de forma explícita;
  - o tempo de espera pelo menu subiu para caber a sequência completa da abertura.

## 23.1 (12/12/2026): tela de carregamento 3D

- Tela de carregamento nova em 3D (`scenes/loading/loading_screen_3d.tscn`), Fases 2 a 5 do plano em `CARREGAMENTO_E_GOL.md`.
  - Retrato 9:16 com áreas seguras: THE FOOTBALL LIFE e RUMO AO ESTRELATO no topo, o jogador 3D no meio, "Carregando...", a barra vermelha e o percentual embaixo.
  - O jogador é o da carreira salva (mesmo `P3DRig` e mesma aparência das outras cenas 3D). Sem carreira, entra o jogador padrão de camisa listrada vermelha e preta.
  - Animação de 9 s em loop: parado ao lado da bola, olha e ajeita o pé, começa a andar, corre, planta o pé de apoio, chuta, acompanha o chute, olha para o gol e cruza os braços. A bola é a `P3DBall` de verdade; a próxima bola rola até o pé antes do loop seguinte.
  - O ritmo das passadas acompanha a velocidade do corpo. Limitação medida: o pé de apoio ainda desliza, porque as animações de caminhada e corrida não prendem o pé no chão. A correção (refazer as passadas) entra na Fase 7 do Visual Upgrade 2.0.
  - Carregamento real: as telas são carregadas em segundo plano com `ResourceLoader.load_threaded_request` e o percentual vem de `load_threaded_get_status`. O resto (artes, rostos, escudos) continua em lotes por quadro. A barra nunca passa do real e nunca volta.
  - Sem tempo mínimo: acabou, mostra CARREGAMENTO CONCLUÍDO e troca de tela em cerca de 0,4 a 0,5 s (o fade).
  - Estádio leve: `P3DWorld` à noite com torcida em shader, viewport reduzido. No modo ECONÔMICO (ou com movimento reduzido) usa o perfil baixo, sem sombra e com menos torcida.
- A tela anterior continua no jogo: Configurações > Interface > Tela de carregamento: ANTERIOR.
- Se o jogo fechar durante a tela 3D, a próxima abertura volta sozinha para a tela anterior (`CrashGuard`, etapa `loading3d`).
- Teste novo: `loading3d_test` (33 checagens). `test_runner`, `loading_shots` e `intro_shots` agora fixam a tela anterior, que é a que eles verificam.
- Sem mudança de save nem de `SAVE_VERSION`. A escolha da tela fica nas configurações (`settings.loading`), não na carreira.

## 23.0 (12/12/2026): gameplay ao vivo (Fase 1) e menos travamentos

- Gameplay ao vivo, Fase 1 (de 7, plano em `GAMEPLAY_AO_VIVO.md`). Partida jogável em 3D no campo inteiro: Treino > CAMPO AO VIVO. É um treino livre: não gasta o dia nem grava nada.
  - `LiveWorld`: campo de 105 x 68 m com os dois gols e o estádio completo.
  - `LiveBall`: quique, atrito, traves, rede, linha de gol, lateral e condução.
  - `LiveField`: movimento por toque, sem joystick. Segurar o dedo no campo faz o jogador caminhar, correr ou disparar até lá.
  - Domínio e condução da bola.
  - Câmera que segue o jogador e mantém a bola na tela.
  - Reposição provisória: gol, lateral e tiro de meta.
  - O VOLTAR do Android fecha o campo.
  - Teste: `live_field_test` (53 checagens).
- Travamentos:
  - A loja e as conquistas montam as listas aos poucos com `Screen.lazy_list()`: os primeiros itens saem na hora e o resto entra nos quadros seguintes. Abrir a loja caiu de 119 ms para 36 ms e as conquistas de cerca de 100 ms para 45 ms (medido sem desenho).
  - `refresh()` cancela uma montagem antiga e volta para a mesma altura da rolagem.
- Rede 2D: fica estufada 0,1 s antes de balançar. Antes, num aparelho lento, a bola podia entrar sem a rede estufar.
- Novas sondas de desempenho: `perf_probe`, `screen_cost` e `shop_probe`.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.9 (12/12/2026): Player Creator 2.0

- NOVA CARREIRA abre o editor novo (`scenes/creation/creator.tscn`, `scripts/player_creator/creator_screen.gd`) em 7 passos: identidade, aparência (cabelo, rosto, pele, barba, detalhes), corpo, uniforme, posição, visualização 3D e confirmação. A tela dos 5 heróis continua como reserva (Configurações > Criador de jogador > CLÁSSICO).
- `PlayerLook` (`scripts/player_creator/player_look.gd`): dados da aparência (`s.look`), validação com IDs estáveis, regras de compatibilidade dos acessórios, aparência aleatória coerente, medidas do boneco.
- `data/players/creator_library.json`: 24 cabelos, 7 barbas, 6 rostos, 6 olhos, 5 sobrancelhas, 5 bocas, 4 narizes, 6 marcas faciais, 6 expressões, 16 tons de pele, 16 cores de cabelo, 5 biotipos, 5 uniformes, 2 mangas, 8 chuteiras, 6 acessórios. Tudo em blocos gerados pelo jogo.
- `AvatarArt`: rosto (11 expressões), retrato e corpo inteiro em pixel art desenhados das mesmas caixas do 3D, com cache.
- `P3DRig.apply_look()` / `set_expr()`: o mesmo boneco de todas as cenas 3D veste a aparência sem recarregar; rosto 3D com expressão por animação; 7 animações novas (arrancada, giro, passe, drible, vitória, alongamento, pose).
- Integração: `Assets.hero_face/body/portrait`, `HeroAnim` (pele e cabelo no sprite 2D das partidas e do treino), finalização, construção de jogada e entrada no estádio em 3D; uniforme sempre do clube atual.
- `CreationScreen.start_career()`: ponto único de criação de carreira (tela clássica e editor).
- Testes: `creator_shots` (cena nova).
- Animações 3D mais naturais (todas as cenas): cada animação é amostrada numa curva a 30 quadros/s em vez de ir em linha reta entre poses. Ciclos (corrida, arrancada, caminhada, drible, respiração) passam pelas poses sem parar; ações (chute, passe, mergulho, queda, comemoração) têm aceleração própria por pose; antebraços e cabeça acompanham com leve atraso; quadril e tronco giram na corrida, na caminhada, no chute e no passe; o chute ganhou a volta do pé ao chão; a derrota termina de cabeça baixa; parado respira e olha para o lado. `KICK_HIT` e todas as poses-chave continuam iguais. A biblioteca de animações é montada uma vez e compartilhada por todos os bonecos (antes, uma por boneco). Teste visual: `anim_strip` (cena nova).
- Save: `s.look`, `s.pos2`, `s.nasc` só nas carreiras do editor (regra por presença de campo). Sem mudança de `SAVE_VERSION`.

## 22.8 (12/12/2026): carregamento novo, sons e acabamento

- Tela de carregamento: etapas escritas, marcos de 25/50/75% (sininho e faíscas), reflexo correndo na barra, flashes de câmera no fundo, poeira do herói, cartão da dica entrando com elástico, torcida no gol final.
- Sons autorais sintetizados: `firework`, `drum`, `chime`, `trophy`, `pop` e `ambient/chuva.ogg`.
- `AudioManager.keep_rain()`: chuva ambiente das cenas 3D com fade; some sozinha quando a cena para de pedir.
- `AudioManager.sfx()` e o canal da cena de chute: com todos os canais ocupados, corta o som que já tocou mais (antes cortava sempre o primeiro).
- `P3DWorld`: flashes de câmera na arquibancada (partículas nascendo nos lugares da torcida) quando a torcida se empolga; som dos fogos.
- Entrada em campo e cerimônia: torcida, bumbo, apito, fanfarra, taça, confete, aplausos.
- Testes: `loading_shots` e bloco v22.8 no `test_runner`.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.7 (12/12/2026): Fase 05, estádios, torcida, clima e grande final em 3D

- `P3DAtmosphere` (`scripts/match/pixel3d_atmosphere.gd`): porte do estádio (pequeno, médio, grande, final) pela competição, categoria e fase; horário (dia, tarde, noite) por `ms.kick` / `ms.night`; clima de `ms.weather`; cores de `Data.team_colors`; placar compacto. Só lê; nada sorteado, nada gravado.
- `P3DWorld`: estádio por porte (arquibancadas, coberturas, telão, placas só do estúdio), torcida com as cores dos dois times e tons de pele, bandeiras (shader), céu procedural de dia e de tarde, nublado, calor, chuva em partículas e gramado molhado, fogos na final. Sem atmosfera: o estádio de antes.
- Cenas de chute, jogada e defesa recebem `atmos` em `_lance3d_opts()` e mostram o placar compacto.
- Cena nova `pixel3d_stadium_lab` + `Stadium3D` (pool próprio, `play()` devolve false se não abrir): entrada em campo (plano geral, túnel inflável, alinhamento) em `_pre_kickoff` e cerimônia de campeão (pódio, taça, confete, fogos) em `_finish`. Reserva: entrada 2D e cena antiga do título.
- `P3DRig`: caminhar, aplaudir, erguer a taça, pular.
- Testes: `p3d_atmos_shots`, `p3d_stadium_shots` e bloco v22.7 no `test_runner`.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.6 (12/12/2026): Fase 04, defesa em 3D

- `P3DDefenseBridge` (`scripts/match/pixel3d_defense_bridge.gd`): tipo da ação defensiva pelo lance que o motor já oferecia (bote, carrinho, interceptação, bloqueio, corpo, pressão, acompanhar, afastar), botões por posição, gesto -> tipo, tempo do bote, intenção (ajuste de ±6 pontos com os atributos reais), peso do tipo de entrada no risco de cartão que o motor já tinha, bloco defensivo, goleiro do seu time (KeeperSys) e nome do resultado.
- `MatchEngine.choose()`: a intenção "def" ajusta a chance do lance de defesa; `r.defense` descreve o que aconteceu (resultado, ação do goleiro, reposição, contra-ataque) por hash, sem novo sorteio. Contra-ataque só na cena 3D, no mesmo limite por partida das jogadas armadas (`chain_used`).
- `special.counter` em `match_events.json`: três lances de contra-ataque (chute, passe, drible, segurar).
- Cena `pixel3d_defense_lab` (estende a da Fase 03) e `Defense3D` (pool próprio, mesmo contrato do `Play3D`): atacante conduzindo, herói temporizando, marcação por zona e individual, linha do bloco, anel do tempo do bote, gestos, botões e a apresentação de cada resultado.
- `P3DRig`: rotação do quadril nas animações; novas animações bote, carrinho, interceptação, bloqueio, ombro, queda, levantar, desequilíbrio; goleiro: saída, pés, lançamento, tiro e corrida.
- `match_screen`: ramo `def3d` depois do `play3d`; se a cena falhar, o lance segue por `ms.choose(i)`.
- Testes: `p3d_def_shots` (galeria de resultados + partida de verdade) e bloco v22.6 no `test_runner`.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.5 (12/12/2026): HUB 2.0, experiência imersiva

- `ImmersiveMode` (`scripts/ui/immersive_mode_manager.gd`): decide o que aparece em volta de cada tela (HUB, módulo, partida ou clássica), guarda a origem para o VOLTAR e a rolagem de cada tela, bloqueia o VOLTAR durante minigames e lances 3D e aplica a tela cheia do Android (opcional). Não é uma segunda navegação: `main.go()` continua sendo a única porta.
- `HubKit` (`scripts/ui/hub_kit.gd`): cartões, títulos de seção, pílulas, caixa de OVR, energia, botão de voltar, atalhos com arte, escudo com nome e sigla de placar.
- INÍCIO (HUB 2.0): data e temporada, próximo compromisso (escudos, competição, data, horário, mando e estádio), o painel do dia de sempre, notícias e eventos lado a lado, resumo da carreira, atalhos 3 x 2, vida, metas e objetivos. Só dados do save.
- Módulos: a navegação de baixo some; em cima, barra de contexto com VOLTAR, título do módulo, rosto, OVR e energia. Um só VOLTAR (o da tela some no HUB 2.0).
- Partida: placar de transmissão compacto com pausa, campo maior (42% da altura), cartão do jogador no campo, lance decisivo com a interface reduzida, pausa que para relógio, minicampo e narração.
- VOLTAR do Android: volta para a origem; na partida abre a pausa; durante minigame ou lance 3D não troca a tela.
- Configurações > Interface: HUB 2.0 (padrão) ou CLÁSSICA (a interface anterior, inteira). Barras do Android: sempre ocultas (padrão, como antes) ou só nas atividades.
- Testes: `hub2_shots` (HUB, módulos, VOLTAR, rolagem, partida, pausa, 3D, clássica, resoluções, save) e bloco v22.5 no `test_runner`.
- Sem mudança de save nem de `SAVE_VERSION`; preferências novas só em `settings` (`ui_hub`, `android_fs`).

## 22.4 (12/12/2026): Fase 03, construção de jogadas em 3D

- `P3DPlayBridge` (`scripts/match/pixel3d_play_bridge.gd`): tipos de passe (curto, longo, em profundidade, de primeira) e de drible (curto, corte, mudança de direção, proteger, finta), botões de contexto, gesto em intenção, modificador limitado a 6 pontos, disputas e tradução do resultado.
- `MatchEngine.choose(idx, fk, intent)` aceita intenção de passe e drible. `_play_info()` informa tipo, disputa (desarme, interceptação, duelo, proteção, impedimento), jogada armada e companheiro, tudo por hash do estado: a sequência do RNG não muda.
- Jogada armada: só em jogada feita na cena 3D (no minicampo e na simulação a partida é a de antes), no máximo 2 por partida; a próxima jogada vira uma chance na área (banco "buildup") e FINALIZAR abre a finalização 3D da Fase 02.
- Cena de construção (`pixel3d_play_lab`): companheiros com apoio, infiltração, amplitude e desmarque; marcadores com pressão e linha de passe; indicador de destino, trajetória e anti-gesto duplo.
- `Play3D.play_live()`: mesmo contrato do `Lance3D` (pool, pré-carregamento, chamada única, tempo esgotado, simulação original se falhar).
- Assistências contam em `st.a` (campo que já existia). Nenhum contador novo.
- Configurações: passes e dribles em 3D (só os importantes / todos / nenhum).
- Correção: reabrir a cena 3D deixava um erro no log (`fade_tw`).
- Testes: bloco Fase 03 no `test_runner`, `fase03_runner` e a bateria `p3d_play_shots` numa partida real.
- Relatório: `PIXEL3D_FASE03.md`, com o diagrama do fluxo.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.3 (12/12/2026): Fase 02, finalização 3D interativa

- `P3DMatchBridge` (`scripts/match/pixel3d_match_bridge.gd`): tipos de chute, gesto em intenção, modificador limitado a ±8 pontos e tradução do resultado (GOL, DEFESA, TRAVE, ERRO, IMPEDIMENTO).
- `MatchEngine.choose(idx, fk, intent)`: o motor continua decidindo; a intenção só ajusta a chance. A trave é decidida por um hash do estado, sem mexer na sequência do RNG.
- `Lance3D.play_live()`: a cena espera o gesto, chama o motor uma única vez e mostra o resultado. Cena pré-carregada em thread e reaproveitada na partida inteira. Se falhar ou passar do tempo, a partida segue pela simulação original.
- Laboratório 3D: TRAVE, IMPEDIMENTO, rebote espalmado, botões de tipo de chute e do modo simplificado.
- Configurações: controle do chute 3D, cinemáticas, efeitos e qualidade.
- Testes: bloco Fase 02 no `test_runner` e a bateria `p3d_live_shots` numa partida real. `lance3d_shots` roda no modo "só assistir".
- Relatório: `PIXEL3D_FASE02.md`, com o diagrama do fluxo.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.2 (12/12/2026): estabilidade no celular (jogo fechando ao abrir)

- APK sem a ponte Java injetada (classes2.dex + receptor). Era a principal diferença em relação ao APK de teste 3D, que abria no aparelho. As notificações seguem na Central dentro do jogo; as do sistema voltam depois de testadas num aparelho real.
- `CrashGuard` (`scripts/core/crash_guard.gd`): marca as etapas arriscadas (abertura, ponte Java, lance 3D) em `user://crash_guard.json`. Se o app morrer no meio, a próxima abertura desliga só aquele recurso e avisa o jogador. Pausa e saída normal apagam as marcas. Fica fora dos saves.
- `main.gd`: corrigido o erro de script no `_ready` do Android (`plugin()` era null com a ponte ativa).
- `Assets.trim()`: o cache de texturas crescia a sessão inteira; agora, ao trocar de tela, solta as texturas que nenhuma tela usa.
- `UI.option()`: o rótulo de descrição vazio era criado e nunca entrava na tela (3 nós perdidos por intervalo de jogo); agora só nasce quando há descrição.
- `LocalNotif`: toda chamada à ponte passa por `_bc()`, que marca a etapa e devolve um valor padrão em caso de falha.
- Testes novos: bloco v22.2 no `test_runner`, a sessão longa `soak_memory` e a auditoria `vram_audit`.
- Sem mudança de save nem de `SAVE_VERSION`.

## 22.1 (12/12/2026): finalizações em 3D dentro da partida (Operação Recuperação)

- O trabalho do Pixel 3D Goal Lab entrou **no jogo**:
  - nos chutes, pênaltis e dribles que terminam em gol do herói, a finalização aparece em 3D com visual pixel, por cima da partida;
  - o `MatchEngine` decide antes, e a cena só mostra GOL, DEFESA ou ERRO;
  - o dedo escolhe o canto e a altura;
  - sem gesto em 3,5 s, o herói chuta sozinho;
  - PULAR termina na hora.
- A cena usa o uniforme do clube, o número da camisa e a cor de pele e de cabelo do herói.
- Fica fora no impedimento, na cabeçada de escanteio, na falta (que tem o minigame), no Turbo, com animações reduzidas e com a opção nova **Lances em 3D na partida** desligada.
- Num aparelho fraco, a cena passa sozinha para o perfil econômico.
- Sem mudança de save, de `SAVE_VERSION` ou de resultado.
- Detalhes em `OPERACAO_RECUPERACAO.md`.

## 22.0 (12/12/2026): replay, cartões e substituições no campo

Etapas 11 e 13 do plano da partida (`AUDITORIA_PARTIDA.md`).

- **Replay:**
  - depois dos gols narrados dos dois times e de até duas grandes defesas (espalmada ou rasteira) por partida;
  - mesmas posições e mesmo sorteio do lance original, em câmera lenta, com o selo REPLAY;
  - toque no campo pula;
  - o relógio da partida não anda e o placar não muda;
  - desligado no Turbo e com animações reduzidas.
- **Cartões no campo:**
  - o árbitro corre até o jogador e levanta o cartão (amarelo ou vermelho);
  - o expulso anda até a lateral e sai, e o time joga com um a menos;
  - vale para o adversário expulso, para o cartão do herói e para a expulsão do herói.
- **Substituição:**
  - o quarto árbitro levanta a placa (sai em vermelho, entra em verde);
  - quem sai caminha para a lateral e ninguém passa a bola para ele;
  - se o herói começa no banco, um reserva joga na vaga dele até ele entrar (no segundo tempo, ou na hora se vier um lance dele).
- **Testes:**
  - bloco v22.0 no `test_runner`;
  - cena `replay_card_shots`, com 8 capturas e 23 verificações.

## 21.9 (11/12/2026): defesas do goleiro

Etapa 12 do plano da partida (`AUDITORIA_PARTIDA.md`).

- **Quase-gol no jogo corrido com quatro desfechos:**
  - encaixe: segura no peito e repõe com um chutão;
  - espalmada: salto no canto, a bola sai pela linha de fundo;
  - defesa rasteira: mergulho rente à grama, a bola rebate na área;
  - trave.
  - A bola vai buscar as luvas a cada quadro, então sempre encontra a mão, em qualquer tela.
- **Goleiro:**
  - o corpo voa de lado no salto (antes só girava no lugar);
  - pose nova de encaixe (bola no peito);
  - levanta depois do salto;
  - vibra com a defesa;
  - fica de mãos na cintura quando leva o gol.
- **Câmera** fecha no goleiro durante a defesa (sem zoom com animações reduzidas).
- **Lance de decisão:** quando o goleiro pega o seu chute, metade das vezes ele espalma para fora.
- **Testes:**
  - bloco v21.9 no `test_runner` (12 verificações);
  - cena `save_shots`, com 13 capturas e 37 verificações.

## 21.8 (11/12/2026): notificações no celular e central mais organizada

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Notificações do sistema no APK, sem o build Gradle:**
  - classe `RAENotifyBridge`, chamada pelo `JavaClassWrapper`;
  - `classes2.dex` e receptor do alarme injetados no APK exportado por `tools/android_notify/inject.py`, que alinha e assina de novo com a mesma chave;
  - permissão `POST_NOTIFICATIONS` no export;
  - pedido com `OS.request_permission`.
  - Os lembretes de retorno (24 h, 3 dias, 7 dias, com o estado real da carreira) agora chegam com o jogo fechado.
- **Configurações > Notificações:** mostra quantos lembretes estão agendados e tem o botão ENVIAR NOTIFICAÇÃO DE TESTE.
- **Central de Notificações:**
  - separação por dia (HOJE, ONTEM, data);
  - horário relativo (agora, há 5 min, há 2 h);
  - avisos iguais em sequência agrupados numa linha com a contagem (abrir marca todos como lidos);
  - botão MOSTRAR MAIS.
  - O histórico guardado não muda.
- **Correção:** as abas da Central (Todas, Carreira, Partidas...) apareciam como barras finas sem texto. A quebra de linha automática do botão deixava a largura mínima em zero dentro da linha de abas. Os chips de divisão em Clubes do Mundo tinham o mesmo risco e foram corrigidos juntos.
- **Testes:** cena nova `notif_shots`, que captura a Central agrupada, as configurações de notificação e os chips de Clubes do Mundo. Bloco v21.8 no `test_runner` (8 verificações). O teste antigo da condução do artilheiro passou a fixar um chute com condução: depois da v21.7, o cabeceio e o chute de primeira esperam a bola na área.

## 21.7 (07/12/2026): tipos de chute, autor do gol e reações no campo

Godot 4.7.2, branch `migration/godot-4.7.2`. Etapas 7, 9 e 10 do plano da partida (`AUDITORIA_PARTIDA.md`).

- **Tipos de chute no gol narrado** (`PitchView.goal_anim`), cada um com trajetória própria (`_fly`: altura, curva lateral e altura de chegada):
  - colocado: curva para o canto oposto;
  - forte: reto, rápido e no alto da rede, com mais tremor;
  - rasteiro: a bola não sai do chão;
  - de primeira: passe de um companheiro e chute sem dominar;
  - cabeceio: a bola vai à ponta, sobe no cruzamento e o atacante cabeceia.
- **Autor e passe:** placa sobre o artilheiro durante a festa ("RAFAEL / Passe: Diego"). Nos gols do adversário, o nome também aparece na tarja. O autor do seu time vem da narração; o passe e os gols do adversário usam o elenco fictício fixo (`Lineups`).
- **Reações:** quem leva o gol fica de mãos na cintura e anda devagar; no quase-gol, quem finalizou leva as mãos à cabeça e o goleiro vibra depois da defesa. Poses novas em `FigArt` (7 e 8).
- **Quase-gol:** o atacante mais perto conduz a bola até a finalização.
- O tipo de chute e os nomes saem de um número tirado do minuto e do texto do lance, sem usar o sorteio do motor: nenhum resultado muda e os saves ficam iguais.
- Testes: bloco v21.7 no `test_runner` (14 verificações) e a cena de capturas `scenes/tests/shot_kinds_shots.tscn`.

## 21.6 (07/12/2026): cores das animações novas do herói corrigidas

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Novo classificador de cores** em `tools/hero_anim_v215.py` (`classify_hd`). Ele refaz a máscara do atlas `heroi_anim2`.
  - Cabelo e uniforme têm o mesmo matiz vermelho. Eles se separam pela relação verde/vermelho e pelo sinal de verde−azul, e o cabelo ainda precisa ser uma região no alto do corpo encostada na pele.
  - A bola é achada antes (disco branco com manchas escuras) e fica de fora.
  - A borda preta do contorno não junta o cabelo com a manga.
  - Sombras alaranjadas e rosadas da camisa e da chuteira não viram cabelo nem uniforme.
- **Dicas manuais de cabeça** (`HEADS`): 13 quadros em que o cabelo ruivo se confunde com o uniforme.
- **Cortes dos duelos:** a divisa entre quadros cai no vale de pixels vazios mais próximo, não numa reta fixa.
- **Resultado:** o cabelo mantém a cor do jogador; a pele escura fica uniforme; as chuteiras brancas e a bola não mudam de cor; a faixa na testa (interceptar) e os ombros vermelhos (elástico e proteger) sumiram.
- Nenhuma regra do jogo mudou e os saves ficam como estavam.

## 21.5 (06/12/2026): animações novas do herói, histórias com ramos e menos travamentos

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **15 folhas de animação enviadas pelo usuário** viraram o segundo atlas do herói (`heroi_anim2.png`, 108 quadros, 15 animações): cabeceio, cabeceio alto, peixinho, bicicleta, voleio, chute colocado, interceptação, carrinho, elástico, pedalada, proteção de bola, corrida de frente, corrida de costas, arrancada e a pose de corpo inteiro.
  - Ferramenta `tools/hero_anim_v215.py`: tira o fundo preto ou branco, corta legendas e números, tira a grama, separa os 8 quadros por folha com a mesma linha do chão, deixa de fora o quadro do gol com goleiro e gera a máscara de cores.
  - As folhas originais ficam em `tools/src_v215/` (fora do APK).
- **Cena do gol:** o lance usa a animação nova conforme o tipo de gol (cabeça: cabeceio, cabeceio alto ou peixinho; chute: colocado, voleio ou bicicleta). No quadro do contato entram o som, o clarão, o anel e o tranco da tela, com um instante de câmera lenta.
- **Desarme e drible:** carrinho e interceptação; elástico, pedalada e proteção de bola. O marcador de branco já vem na arte.
- **Uniforme:** nas animações novas, o vermelho vira a cor principal do clube. O preto continua preto, porque a pintura da arte tem muito contraste e ficava manchada.
- **Histórias com ramos:** 8 histórias em capítulos (24 eventos). A escolha do começo marca a carreira e decide o capítulo seguinte; a história fecha e não repete. Saves antigos começam sem marcas e recebem as histórias normalmente.
- **Travamentos:** o atlas novo (5 MB) carrega na fila da tela de abertura, não no meio da partida.
- Nenhum resultado muda por causa das animações: o motor da partida decide o lance antes da cena.

## 21.4 (06/12/2026): câmera no gol, comemorações animadas e biblioteca de assets segura

Godot 4.7.2, branch `migration/godot-4.7.2`. Etapa 8 e parte da 9 do prompt mestre da partida, mais o prompt da biblioteca de assets.

- **Câmera no gol (gol narrado no campo):**
  - Zoom de 1,4× no chute, centrado no lance.
  - Corte rápido para 1,75× quando a bola estufa a rede.
  - Depois, 1,5× acompanhando o artilheiro na comemoração, e a câmera volta ao normal.
  - O enquadramento nunca mostra fora do campo: a câmera para nas laterais e na faixa da arquibancada.
  - Com animações reduzidas, não há zoom. Uma decisão que aparece no meio do lance devolve a câmera.
- **Comemorações animadas na cena do gol:**
  - O seu jogador comemora no gramado, animado a partir da folha de sprites do estúdio. São 4 estilos:
    - joelhada deslizando, com poeira;
    - salto com soco no ar, com agachada, pouso, poeira e tremor;
    - aviãozinho inclinando, com linhas de velocidade;
    - dedo para o céu, com raios e confete dourado (usado nas assistências).
  - Dois companheiros entram correndo para o abraço e pulam junto.
  - Com animações reduzidas, a cena antiga, parada, continua.
- **Boneco do herói:** o sprite pode subir (salto) com a sombra ficando no chão, achatar e esticar no pouso, e congelar num quadro (`hold`).
- **Biblioteca de assets segura (`ASSET_LIBRARY/`):**
  - Só futebol tradicional. A pesquisa foi refeita com termos de futebol de campo e com verificação visual das imagens de demonstração. Os 57 arquivos de futebol americano e de outros esportes foram para `QUARENTENA_ASSETS/`, fora do jogo, do APK e do GitHub.
  - Auditoria de licenças com cada fonte conferida na página de origem e as evidências guardadas.
  - Cinco pacotes CC0 guardados com as licenças originais. Duas bolas parecidas com modelos de marca foram apagadas da cópia.
  - A pasta fica fora do APK (`.gdignore`).
  - Nenhum recurso externo novo entrou no jogo.
- **Gerador original de escudos (`CrestForge`):** 10 formatos, 11 campos, 8 mascotes e 14 símbolos, 5 bordas, até 5 estrelas, 20 paletas e 5 versões. São 2,9 milhões de combinações, sem texto e sem copiar escudo real. Os escudos das carreiras existentes não mudaram.
- Testes: `_v214_tests` (20 verificações novas), `celebration_shots` (14 capturas) e `crest_gallery` (verificações do gerador e as galerias).

## 21.3 (06/12/2026): entrada em campo em todos os jogos, desarmes e dribles

Godot 4.7.2, branch `migration/godot-4.7.2`. Etapas 4 e 6 do prompt mestre da partida.

- **Entrada em campo em todos os jogos:**
  - Nos jogos comuns, a versão curta acontece no próprio campo. Todo mundo começa no túnel (na lateral, na altura do meio-campo). A arbitragem sai primeiro, com o árbitro levando a bola. Depois saem os dois times lado a lado, um par por vez, até a fila no meio-campo.
  - Em seguida vêm o alinhamento, os capitães com o árbitro e o apito (como na 21.2).
  - Pular no meio da entrada coloca quem ainda estava no túnel direto no lugar.
- **Jogos grandes:** a cena de cinema da entrada agora mostra, ao fundo, a fila do adversário com o uniforme dele e o árbitro na frente. Como a entrada já aconteceu nela, o campo começa direto do alinhamento.
- **Movimento com aceleração e freada:**
  - Cada jogador de linha tem velocidade própria: acelera até o máximo e freia ao chegar, sem passar do ponto.
  - Quem pressiona a bola corre mais. Na comemoração, todo mundo arranca para abraçar quem marcou.
  - Os goleiros seguem o movimento antigo.
- **Desarmes e dribles no jogo corrido:** quando o marcador chega no dono da bola, sai um de três desfechos.
  - **Desarme:** a bola muda de dono, com o gesto do carrinho, a poeira e o som.
  - **Drible:** o dono corta para o lado, e o marcador perde o passo por um instante.
  - **Passe rápido:** o dono solta a bola logo.
  - A chance de desarme segue o domínio do jogo.
  - Os duelos são só visuais: o placar continua sendo do motor da partida. Você não perde a bola fora das decisões.
- Etapas da partida: nos jogos comuns, a entrada fica registrada como `PLAYER_ENTRANCE`, e o alinhamento como `TEAM_ALIGNMENT`.
- Testes: `_v213_tests` mais trechos novos nos testes da cerimônia e da partida ao vivo. A captura `lineup_shots` ganhou o túnel, a fila e a entrada do jogo grande.

## 21.2 (06/12/2026): confronto, escalações dos dois times e cerimônia

Godot 4.7.2, branch `migration/godot-4.7.2`. Etapas 2, 3 e 5 do prompt mestre da partida.

- **Abertura do confronto:** o mandante fica à esquerda e o visitante à direita, com MANDANTE e VISITANTE escritos. Além da competição, do estádio, do clima e da noite, mostra a rodada (liga) e o horário do jogo (o mesmo do calendário).
- **Escalações dos dois times (cena nova):** campo tático desenhado em código com os 11 titulares de cada time: número, nome, overall, braçadeira de capitão, goleiro em amarelo e você com contorno dourado. A revelação é um jogador por vez, com você por último e um brilho. Embaixo, o banco com 7 reservas (número, nome, posição e overall). Abas para alternar entre os clubes.
  - Antes do apito: mandante, depois visitante, e segue sozinha para o jogo. Tocar numa aba faz esperar o botão IR PARA O JOGO. PULAR encerra na hora.
  - Na tela do jogo: botão VER ESCALAÇÕES DOS DOIS TIMES, só para consulta.
  - Técnico sem confiança (você começa no banco): você aparece no banco.
- **Elenco do adversário (decisão do produtor):** o banco de clubes não tem jogadores. Cada clube recebe um elenco fictício fixo (18 jogadores) com o mesmo gerador de nomes do seu elenco e uma formação fixa (4-4-2, 4-3-3, 4-2-3-1, 3-5-2 ou 4-1-4-1). Fica guardado na carreira e é sempre o mesmo; se o clube ficar mais forte ou mais fraco, os mesmos jogadores mudam de overall. A carreira guarda os 24 mais recentes. O sorteio tem semente própria e não mexe nos resultados.
- **Formação do adversário no campo ao vivo:** o time adversário joga na formação dele (antes era sempre 4-4-2).
- **Cerimônia antes do apito:** os dois times em fila no meio-campo com o árbitro e os bandeirinhas, a bola com o árbitro, os capitães (braçadeira C) vão até ele, todos correm para as posições, a bola vai ao centro e o juiz apita. Um toque no campo pula.
- **Entrada em campo** dos jogos grandes passou para depois das escalações, na ordem da transmissão.
- **Controlador de etapas da partida (`MatchFlow`):** registra as 13 etapas (abertura, escalações, entrada, alinhamento, saída de bola, jogo, comemoração, replay, retomada, intervalo, segundo tempo, apito final e resultado) e impede duas cenas de cinema ao mesmo tempo. Não mexe no relógio nem no placar.
- Velocidade Turbo: só a abertura. Animações reduzidas: escalações sem animação, sem entrada e sem cerimônia.
- Testes: `_v212_tests` e trechos novos no teste da partida ao vivo; cena de captura `lineup_shots`.

## 21.1 (06/12/2026): conversas da segunda leva e polimento da partida

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Conversas com memória, segunda leva (Fase 9):** 16 conversas novas, 4 para cada personagem, no mesmo fluxo de eventos e missões da v20.3:
  - **Rival:** provoca, cobra e comemora (2 missões novas na categoria Rival: gols e assistências).
  - **Diretoria:** reunião de metas, lembrete, cobrança e elogio. A promessa mexe na mesma confiança da diretoria usada na avaliação da temporada (+6 cumprida, −8 quebrada).
  - **Torcida:** faixa da arquibancada, lembrete, cobrança e festa (popularidade e moral).
  - **Patrocinador:** reunião, lembrete, cobrança e comemoração. Promessa cumprida paga um bônus de duas semanas do maior contrato, lançado no extrato.
  - Diretoria e torcida são do clube: na transferência, as promessas abertas viram anuladas e a memória recomeça. O rival e o patrocinador lembram pela carreira toda.
  - Condições novas nos eventos: tem rival, calor da rivalidade, tem patrocinador, profissional e confiança da diretoria. Textos podem citar o clube e a marca do maior patrocinador.
- **Gol narrado com artilheiro:** o jogador mais perto do lance conduz a bola, prepara o chute e finaliza (som do chute e tufo de grama). Depois corre para a bandeirinha de escanteio e os companheiros, com o herói, vão abraçar. No gol sofrido, o atacante adversário finaliza e o time dele comemora.
- **Condução de verdade:** no jogo corrido, quem tem a bola dá um toque para a frente e alcança a bola, em vez de levá-la grudada no pé. O goleiro segura com a mão.
- **Chute em três tempos:** preparação (pé atrás e alto), contato embaixo da bola e acompanhamento, com os braços abertos para equilibrar. Vale para os passes do jogo corrido, o chute do artilheiro e o chute e o pênalti do herói. De perfil, chuta com a perna do lado da corrida.
- **Cena nova do intervalo:** vestiário, o técnico entra e desenha a jogada na prancheta (X do seu time, O do adversário, setas tracejadas e a bola de giz percorrendo o caminho). A fala, a expressão do técnico e a jogada mudam conforme o placar: na frente, empatado ou atrás. Um toque pula; com animações reduzidas, não aparece. A escolha do intervalo continua igual.
- Testes: `_v211_dialog_tests`, `_v211_match_tests` e a cena de captura `polish_shots` (gol quadro a quadro, gol sofrido, folha do chute e intervalo nos três placares).

## 21.0 (06/12/2026): vitrine do herói na criação e jogadores do campo

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Vitrine do herói (tela de criação):** abaixo da ficha, um campinho de treino em pixel art mostra o herói escolhido (com a pele e o cabelo dele) fazendo a jogada do estilo, em ciclo:
  - Finalizador: conduz e chuta no gol (rede, clarão, brilhos) e comemora.
  - Velocista: arrancada com poeira, freia com um anel dourado e cruza os braços.
  - Armador: conduz e lança a bola na argola de treino.
  - Driblador: zigue-zague entre três cones e comemora.
  - Defensor: a bola vem rolando e ele chega de carrinho.
  - Físico: cruzamento do alto, cabeceio no gol e joelhada.
  Trocar o estilo, o herói ou a camisa refaz a vitrine (com a camisa 10, aparece o 10 dourado). O som só toca no primeiro ciclo. Com animações reduzidas, o herói fica parado de braços cruzados.
- **Jogadores do campo (FigArt):** de perfil, o tronco e a cabeça inclinam na direção da corrida (mais quanto mais rápido), os ombros ficam juntos, o braço de trás passa por trás do tronco, os braços balançam com o cotovelo dobrado, a passada abre mais e o calcanhar de trás sobe. Vale para a partida, os pênaltis, a falta e a cena do gol, que usam o mesmo boneco.
- **Comemoração variada no campo:** braços para cima, aviãozinho (braços abertos) e soco no ar, conforme o jogador.
- **Sprites novos em pixel art** (`assets/fx/showcase/`, gerados por `tools/showcase_fx_v210.py`): cone de treino, argola de treino e poeira.
- Testes: `_v210_tests`, cenas `showcase_shots` (as 6 jogadas quadro a quadro e a tela de criação) e `fig_shots` (folha de poses do boneco).

## 20.9 (06/12/2026): abertura do estúdio, carregamento novo e brilhos consertados

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Abertura da HUGO GAME STUDIO:** fundo preto, raios vermelhos, o emblema do estúdio (pixel art nova) entra com clarão e brilhos de 4 pontas, o nome do estúdio se abre letra por letra e aparece "apresenta". Toque pula. Com animações reduzidas, não aparece.
- **Logo do jogo com impacto:** quando a cortina abre, o logo cai de 150% para o tamanho normal, com som de impacto, anel dourado e tremor; depois "respira" com brilho.
- **Carregamento novo:** a barra de progresso virou um gramado listrado com linha de cal e frente dourada. Um dos 5 heróis (sorteado) conduz a bola por ele com a animação de sprite; aos 100%, chuta, a bola entra no gol de pixel art do fim da barra (som de rede, clarão, brilhos) e ele comemora. Saiu o quadro com o mascote recortado.
- O pré-carregamento continua por baixo de tudo, agora com lote proporcional ao tempo do quadro (em aparelho lento carrega mais por quadro em vez de esticar a espera) e barra que nunca volta.
- **Brilhos consertados:** um defeito antigo fazia os brilhos terminarem numa faixa branca dura (o Godot reordena os pontos do gradiente ao acrescentar um ponto, e a cor final caía no ponto do meio). Afetava o brilho da arte do menu, a luz da faixa dos corredores, as partículas de fundo, o palco do herói, as cartas e um efeito do `FX`. Agora somem suaves nas duas pontas.
- **Textos sem emoji:** 5 falas do Hugo ainda tinham emoji (uma aparecia nas dicas do carregamento). Removidos, e um teste confere todos os textos em `data/`.
- **Sprites novos em pixel art** (`assets/fx/intro/`, gerados por `tools/intro_fx_v209.py`): emblema do estúdio, gol de lado, bola e brilho.
- Testes: `_v209_tests`, verificações da abertura e do herói no carregamento, cena `intro_shots` (capturas por etapa). Os roteiros de captura esperam o menu de verdade em vez de um tempo fixo.

## 20.8 (06/12/2026): cenas e sprites da vida pessoal

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Sprites novos em pixel art** (`assets/fx/life/`, gerados por `tools/life_fx_v208.py`, desenhados à mão em grade e ampliados 8x sem suavização): coração, as duas metades do coração partido (encaixam de volta), gota de chuva, nuvem de tempestade, raio, envelope de convite e celular.
- **Cenas animadas (`LifeScene`)**, no estilo das cenas de gol e de lesão, com letterbox, zoom lento no fundo, som e toque para pular:
  - **Convite:** no quarto, o celular sobe e vibra duas vezes, o envelope salta da tela com raios dourados, e o nome do compromisso e a data entram em faixas.
  - **Você foi:** o herói chega andando (animação de sprite) ao lugar do compromisso (namorada, casa da família ou bairro) e cruza os braços; quem convidou aparece feliz num quadro que pulsa; corações sobem (namoro) ou cai confete (família e amigos).
  - **Discussão:** noite de chuva na cidade, a nuvem desce, o raio cai com clarão e tremor, e o coração se parte ao meio. Os dois rostos (ela brava ou a mãe, você triste) e a queda no próximo jogo aparecem embaixo.
  - **Pazes feitas:** as duas metades voltam girando e se encaixam com clarão, raios cor-de-rosa e corações subindo.
- **Partida:** com discussão em aberto, o lance narrado aos 2 minutos mostra a faixa **SEM FOCO** ("Cabeça cheia: −X% nas decisões") com o rosto triste do herói, batimento cardíaco e uma nuvem de chuva passando pelo placar.
- **Dia e calendário:** a opção "Ir: ..." e a de fazer as pazes ganham borda rosa com brilho pulsando e o ícone do compromisso (ou o coração). O ícone do compromisso futuro "respira" no calendário.
- Uma cena por vez; com animações reduzidas (Configurações) as cenas não rodam.
- Correção achada pelo robô: trocar de tela durante a cena "VOCÊ FOI!" dava erro no fim da cena (o painel do dia já não existia). Agora o resultado aparece normalmente.
- Testes: `_v208_tests` e a cena `life_shots` (capturas quadro a quadro das quatro cenas e da faixa SEM FOCO).

## 20.7 (06/12/2026): vida pessoal (Fase 8)

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Convites no calendário único:** no fechamento da semana, um convite pode chegar (45%) para um dia de treino, tático ou folga dos próximos 7 dias. São 10 compromissos (`data/life/commitments.json`): jantar com os pais dela, praia com a parceira, formatura dela, aniversário da mãe, bodas dos pais, casamento do primo, visita à avó no hospital, apresentação na escola do filho, aniversário do amigo de infância e evento beneficente. Os da parceira só chegam para quem namora; o do filho, só para quem tem filhos. O convite fica no próprio dia (campo `pc`), com ícone no calendário, aviso no INÍCIO e notificação.
- **No dia:** "Ir: ..." aparece como segunda opção e substitui a atividade. Viagens gastam energia (2 + km/60), alguns compromissos custam dinheiro, e num dia de treino ou tático o técnico anota a falta (−2, ou −1 com confiança 70+). Os efeitos passam pelos sistemas que já existiam: `LoveSys` (humor, nível, confiança dela), `RelationshipSys` (família, com registro no histórico) e a vida (felicidade, estresse).
- **Faltar:** se o dia termina sem você ir, quem convidou fica chateado e, com a chance do compromisso (0% a 75%), vira discussão.
- **Discussões:** também nascem de eventos que já existiam: encontro furado e aniversário dela esquecido (sérias), semanas de crise ou tensão no namoro e família distante (relação abaixo de 30). Uma discussão aberta por vez. Ela aumenta o estresse e, no **próximo jogo**, tira 3% (leve) ou 5% (séria) de todas as decisões. Frio sente metade; Temperamental, 30% a mais. A narração avisa no começo do jogo, e o painel do dia mostra "CABEÇA CHEIA". Depois de um jogo o peso passa.
- **Fazer as pazes:** numa folga ou num dia de recuperação, "Conversar e fazer as pazes" resolve a discussão. Ir a um compromisso de quem está brigado com você também resolve. Discussão esquecida esfria sozinha em 10 dias.
- A rotina automática para no dia de um compromisso para você decidir.
- **Saves:** o campo novo é `s.pessoal` (criado na hora em saves antigos). O nome `pers` já era a personalidade do jogador e ficou intocado.
- Testes: verificações novas em `_v207_tests`, 4 capturas novas e números de vida pessoal no stress.

## 20.6 (06/12/2026): cobrança de falta (Fase 7)

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Minigame de falta:** na falta perigosa, escolher um chute direto abre a cobrança em três toques: **mira** (qualquer ponto do gol), **efeito** (a linha mostra a curva da bola) e **força** (a mesma barra dos pênaltis, com o centro dourado).
- **Barreira:** 5 jogadores na falta frontal e 3 na lateral, nas cores do adversário. Ela fecha o lado do gol mais perto da bola. Em 40% das cobranças ela pula: a rasteira passa por baixo e a bola alta bate nela.
- **Goleiro (`KeeperSys`):** fica do lado sem barreira. O alcance dele cresce com o mergulho e o posicionamento. Sem força perfeita, ele chega mais longe.
- **Resultado:** o minigame não decide sozinho. Ele soma de −15 a +9 pontos à chance normal do chute e diz como a bola se perde (barreira, fora ou defesa). A narração segue o caminho da bola: contornou a barreira, passou por cima ou passou por baixo.
- **Calibragem:** o jogador médio converte quase o mesmo que na v20.5, e uma cobrança bem batida converte de 3 a 6 pontos a mais. Simular o resto do jogo, o robô e o stress continuam com a falta da v20.5.
- Testes: verificações novas em `_v206_tests`, cena `match_shots` com 6 capturas da falta e o script `scripts/tests/fk_calib.gd`.

## 20.5 (06/12/2026): partidas mais completas (Fase 6)

Godot 4.7.2, branch `migration/godot-4.7.2`.

- **Bola parada:** escanteio (35% das partidas) e falta perigosa como lances próprios, com título na decisão ("ESCANTEIO", "FALTA PERIGOSA"), faixa na tela e textos próprios de gol e de erro. Meias e atacantes batem mais faltas.
- **Impedimento:** a bandeira sobe em chutes e passes errados (Atacante 18%, Meia 8%, Volante 3%, Zagueiro 2%), e 5% dos gols do jogo são anulados (dos dois lados; a média de gols sobe 5% para compensar). Estatística "Impedimentos" no fim do jogo.
- **Acréscimos:** "45+X" no intervalo, placa do quarto árbitro aos 90 e último lance entre 90+1 e 90+placa. O relógio mostra "90+3'".
- **Prorrogação:** mata-mata empatado tem 2 tempos de 15 minutos antes dos pênaltis, com gols mais raros, fôlego menor e um lance decisivo para o jogador (se ainda estiver em campo).
- **Temperamento e cartões:** o marcador pode provocar (40% para Temperamental, 10% para os outros, +25% no clássico pessoal). Revidar ou reclamar arrisca cartão. O risco segue os traços e a moral: Temperamental até ×1,8, Disciplinado ×0,6, Frio ×0,8. Vermelho direto suspende por 2 jogos.
- **Adversário com um a menos** em cerca de 6% das partidas: a força dele cai 5 pontos.
- Cena de gol e tarjas mostram o minuto dos acréscimos.
- Testes: 20 verificações novas (`_v205_tests`) e a cena `match_shots` de capturas da partida.

## 20.4 (06/12/2026): Godot 4.7.2

Branch `migration/godot-4.7.2`. A branch principal continua na 20.3 com o Godot 4.3.

- Motor: Godot 4.3 → **4.7.2 stable**. Nenhum sistema removido; o formato do save não muda (versão 3).
- Android: mínimo 7.0 (era 5.0), alvo API 36 (era 34), bibliotecas com páginas de 16 KB. Mesma chave de assinatura: instala por cima, sem perder o save.
- Correções para o motor novo: lambdas adiados com nó liberado (`UI.fit_height`, `FX.slide_in`) e dois testes ajustados.
- Saves dos formatos 1, 2 e 3 carregados nos dois motores e comparados campo a campo: iguais.
- Detalhes: `MIGRACAO_GODOT_4_7_2.md`, `COMPATIBILIDADE_GODOT_4_7_2.md`, `TESTES_POS_MIGRACAO.md`, `CHANGELOG_GODOT_4_7_2.md`.

## 20.3 (06/12/2026): conversas com memória

**Jogo**

- 16 conversas com 4 respostas: técnico, empresário, imprensa, família e elenco. Mais 2 coletivas com promessa.
- Promessas abrem missões. Cumprir melhora a relação; quebrar piora, e a pessoa volta a cobrar.
- Desconfiança: promessas novas rendem metade do ganho. O humor muda o rosto do técnico.
- Promessas ao técnico e ao elenco valem só no clube em que foram feitas.
- Com o limite de missões ativas cheio, a resposta não promete e o painel explica por quê.
- Dica em cada resposta e seção de promessas na aba Rotina da tela de missões.
- Save versão 3, com migração automática.

**Infraestrutura (Prompt Mestre "Autonomia Total")**

- CI no GitHub (`.github/workflows/testes.yml`): bateria headless a cada push e simulação longa semanal.
- `gdlintrc` ajustado ao projeto. Os módulos novos têm 0 avisos.
- Revisão de código com agentes antes da entrega: 6 achados, todos corrigidos.
- Script de preparação do ambiente gravado no ambiente da nuvem (com a sua aprovação).
- Pipeline 3D → pixel art (`tools/pixel_pipeline/`) e cache de recursos 3D (`assets_src/3d/`). Testado sem custo. Nada muda no jogo.
- `tripo-cli` 0.11.5 instalado, região `ov`. O login está pendente.
- Documentos novos:
  - `AUDITORIA_PROJETO.md`
  - `FERRAMENTAS_E_INTEGRACOES.md`
  - `ARQUITETURA_TECNICA.md`
  - `PLANO_DE_DESENVOLVIMENTO.md`
  - `CHANGELOG.md`
  - `RELATORIO_DE_TESTES.md`
  - `PENDENCIAS_E_LIMITACOES.md`

## 20.2: missões e saves mais seguros

- `MissionSys`: 23 missões em 9 categorias, aceitar, recusar e desistir, prazos no calendário único.
- Tela MISSÕES com as abas Ativas, Ofertas, Rotina e Arquivo.
- Save versão 2. Escrita conferida, aviso de falha de save, configurações com escrita atômica.

## 20.1: pênaltis com goleiro

O goleiro lê a cobrança e tem tempo de reação; a força pode desviar a mira.

## 20.0: goleiros, rebote e cansaço

- Goleiro com atributos (`KeeperSys`).
- Rebote como lance próprio.
- Cansaço que pesa nas decisões.

## 19.x

- Notificações no jogo (19.0).
- Banco mundial de 3.476 clubes reais, CC0 (19.1).
- Inventário e equipamentos (19.2).
- Gráficos e cenas (19.3).
- Pênaltis e cartão (19.4).
- Herói animado e entrada em campo (19.5).
- Sprites corrigidos (19.6).
- Partida mais fluida (19.7).
- Pixel art de pênaltis, treino e médico (19.8).
- Cenas de empate e apresentação no clube (19.9).

Versões anteriores: `MIGRACAO.md`, seções 1 a 51.
