# Player Creator 2.0 (versão 22.9)

Sistema de criação e personalização do jogador, dentro do projeto original (Godot 4.7.2, GDScript, Android, retrato).

## Fluxo da NOVA CARREIRA

Menu > NOVA CARREIRA > escolher o espaço > **CRIAÇÃO DO JOGADOR** (7 passos, sempre com o jogador em 3D no alto):

1. **IDENTIDADE**: nome, sobrenome, apelido (nome na camisa), nacionalidade (as seleções que o jogo já tem), dia e mês de nascimento (o jogador começa com 16 anos, como sempre).
2. **APARÊNCIA**, em abas:
   - CABELO: 24 estilos, 16 cores e mechas opcionais;
   - ROSTO: 6 formatos, 6 expressões, 6 tipos de olhos e 6 cores de olhos;
   - PELE: 16 tons;
   - BARBA: 7 estilos mais "sem barba", com cor própria ou a do cabelo;
   - DETALHES: 5 sobrancelhas, 4 narizes, 5 bocas e 5 marcas faciais mais "nenhuma".
3. **CORPO**: biotipo (magro, atlético, normal, forte, robusto) e controles de altura (1,65 a 2,00 m), ombros, músculos e pernas. Só visual.
4. **UNIFORME**: modelo (clássico, moderno, minimalista, listrado, personalizado com 2 cores), manga curta ou longa, 8 chuteiras com cor e detalhe, 6 acessórios com cor.
5. **POSIÇÃO**: posição principal e até 2 secundárias, pé, número, estilo, personalidade e dificuldade. Mostra os atributos iniciais calculados pelo sistema original.
6. **VISUALIZAÇÃO 3D**: 14 animações, giro com o dedo, zoom e vistas de frente, lado, costas e rosto.
7. **CONFIRMAR**: cartão com rosto, corpo 2D, resumo e botão de prévia final em 3D.

Regras do fluxo:
- VOLTAR nunca perde escolhas.
- RANDOMIZAR e RESTAURAR ficam nos passos de aparência, corpo e uniforme.
- A carreira só nasce em CONFIRMAR, e um toque duplo não cria duas carreiras.
- Enquanto a carreira não é criada, o rascunho fica só na memória e nada vai para o save.

**Os 5 protagonistas genéricos saíram da NOVA CARREIRA.** A tela antiga continua no jogo como reserva segura, em Configurações > Criador de jogador > CLÁSSICO. Os 5 heróis continuam existindo para os times, os adversários, o carregamento e as carreiras antigas.

## Arquitetura

| Arquivo | Função |
|---|---|
| `scripts/player_creator/player_look.gd` (`PlayerLook`) | Dados da aparência. Padrão, validação (`sanitize`), compatibilidade, aleatório coerente, medidas e peças do boneco |
| `scripts/player_creator/avatar_art.gd` (`AvatarArt`) | Arte 2D (rosto com 11 expressões, retrato, corpo inteiro) desenhada a partir das mesmas caixas do 3D, com cache |
| `scripts/player_creator/creator_screen.gd` | Tela do editor (7 passos, prévia 3D, toque, zoom) |
| `scenes/creation/creator.tscn` | Cena do editor |
| `data/players/creator_library.json` | Biblioteca (IDs estáveis) |
| `scripts/labs/p3d_rig.gd` (`P3DRig`) | O MESMO boneco de todas as cenas 3D: `apply_look()`, `set_expr()`, 7 animações novas |
| `scripts/ui/screens/creation_screen.gd` | `CreationScreen.start_career()`: ponto único de criação de carreira (clássica e editor) |

Os nomes sugeridos no documento (`player_creator_manager.gd`, `player_model_controller.gd` etc.) foram adaptados ao projeto:
- o boneco 3D já existia (`P3DRig`) e foi reaproveitado, em vez de criar um segundo rig;
- o dado da aparência e a validação ficam juntos em `PlayerLook`;
- a tela segue o padrão `Screen` das outras telas.

Não há modelo inteiro por combinação. O boneco é montado em blocos presos às articulações, e trocar uma peça só troca aquelas caixas: a cena, a câmera e a animação continuam.

### Biblioteca (`creator_library.json`)

Cada item tem `id`, `nome`, `cat`, `res` (geometria em blocos, quando é peça 3D), `disp` (disponibilidade) e `compat` (regras), quando se aplica. Paletas de cor controladas: pele, cabelo, olhos, uniforme, chuteira, acessório.

| Categoria | Qtd |
|---|---:|
| Cabelos | 24 |
| Cores de cabelo (também para mechas e barba) | 16 |
| Barbas e bigodes | 7 + sem barba |
| Formatos de rosto | 6 |
| Olhos / cores de olhos | 6 / 6 |
| Sobrancelhas | 5 |
| Bocas | 5 |
| Narizes | 4 |
| Marcas faciais | 5 + nenhuma |
| Expressões escolhíveis (mais 5 usadas nas cenas: comemorando, triste, surpreso, pensativo, cansado) | 6 |
| Tons de pele | 16 |
| Biotipos | 5 |
| Uniformes / mangas | 5 / 2 |
| Chuteiras / cores de chuteira | 8 / 10 |
| Acessórios / cores | 6 / 8 |
| Animações do jogador | 14 |

Só cabelo, pele, rosto, barba e olhos já dão mais de 100 milhões de combinações.

Para expandir, basta acrescentar itens com IDs novos no JSON (nunca reutilizar um ID). Tudo é geometria gerada pelo jogo: nenhum arquivo de terceiros e nenhuma marca.

Regras de compatibilidade dos acessórios: a faixa não combina com black power, pompadour nem cacheado; o manguito não combina com manga longa; meias altas e tornozeleira não vão juntas. O primeiro escolhido fica, e o editor avisa o motivo.

### Salvamento

Fica dentro da carreira existente (`GameManager.s`), só nas carreiras criadas no editor:
- `s.hero = "PC"`;
- `s.look`: cabelo, cor, mechas, rosto, olhos, sobrancelhas, boca, nariz, marcas, expressão, barba, pele, biotipo, altura, ombros, músculos, pernas, uniforme, cores, mangas, chuteira, cores, acessórios e cor;
- `s.pos2` (posições secundárias);
- `s.nasc` (dia e mês).

Nome, apelido, nacionalidade, posição, número, pé, estilo e personalidade usam os campos que já existiam (`n`, `nick`, `nat`, `pos`, `num`, `pe`, `sty`, `pers`). Altura e peso são calculados do look, só para exibir.

- Só IDs, textos de cor e números: nada de nós 3D, recursos ou caminhos do computador.
- `SaveManager.migrate()` passa `s.look` por `PlayerLook.sanitize` ao carregar (ID desconhecido ou cor inválida voltam ao padrão, sem travar).
- Carreiras antigas não ganham nenhum campo novo.
- **`SAVE_VERSION` continua 3** (regra por presença de campo, como nas versões anteriores).

### Integração 2D e 3D

Uma única fonte (`s.look`) alimenta tudo:
- **3D**: finalização (Lance 3D), construção de jogada, defesa e entrada no estádio usam `P3DRig.apply_look()`. Os companheiros vestem o uniforme mas não copiam pele nem cabelo. O rosto 3D muda com a animação (comemora sorrindo, lamenta triste, chuta determinado).
- **2D**: `Assets.hero_face/hero_body/hero_portrait` desenham o jogador criado; isso cobre o início, o HUB, o cartão do jogador, eventos, cenas de gol, a despedida e as notificações. O sprite animado (`HeroAnim`) das partidas 2D, do treino, dos pênaltis e das comemorações usa a pele e o cabelo do editor.
- **Uniforme**: sempre as cores do clube atual. Ao trocar de clube, muda o uniforme e a aparência fica. O modelo escolhido (listrado, moderno...) vale só para o jogador; os uniformes oficiais dos clubes não mudam.
- A aparência nunca muda atributo nem dá vantagem.

## Animações (acabamento)

As 14 animações da prévia e as de todas as cenas 3D usam o mesmo `P3DRig`. Desde a revisão de animação da 22.9:

- **Curvas em vez de linhas retas**: cada animação é gravada a 30 quadros por segundo a partir das poses. Ciclos ("suave") passam pelas poses sem parar; ações ("ritmo") têm aceleração própria em cada pose (`_e`: `in`, `out`, `snap`, `lin`, padrão `io`), sem passar do ponto.
- **Acompanhamento**: antebraços (0,05 s) e cabeça (0,04 s) seguem o corpo com atraso.
- **Giro de quadril e tronco** na corrida, arrancada, caminhada, drible, chute e passe; o chute tem volta do pé ao chão; o giro acelera e freia; a derrota termina de cabeça baixa; parado respira e olha para o lado.
- **Troca de animação** na prévia do editor com mistura de 0,25 s.
- **Biblioteca compartilhada**: montada uma vez por tipo (linha/goleiro) e reutilizada por todos os bonecos.
- `KICK_HIT` (contato do pé com a bola) e as poses-chave não mudaram: as cenas que lançam a bola nesse instante continuam iguais.
- Conferência visual: `scenes/tests/anim_strip.tscn` grava cada animação quadro a quadro em `user://anim_strip`.

## Testes

`scenes/tests/creator_shots.tscn` (resultados em `RELATORIO_DE_TESTES.md` e no relatório da versão). Cobre:
- nova carreira e remoção dos 5 genéricos;
- cada opção de cada categoria aplicada no boneco;
- mechas, barba, listras, as 6 expressões e os 16 tons de pele (iguais em todas as partes);
- atualização sem recarregar a cena;
- regras de acessórios, biotipos e altura;
- uniforme personalizado, girar com o dedo, zoom no rosto;
- 60 aparências aleatórias coerentes, restaurar, 14 animações no mesmo esqueleto;
- voltar sem perder nada e confirmar com toque duplo;
- carreira criada, identidade, atributos do sistema original;
- salvar e carregar sem nós nem caminhos;
- arte 2D com cache e sprite das partidas e do treino;
- troca de clube;
- finalização, construção e estádio em 3D;
- carreira antiga intacta, save com aparência inválida, `SAVE_VERSION`;
- criador clássico de reserva;
- nada fora da tela em cada passo.

## Limitações conhecidas

- As posições seguem as 4 do jogo (Atacante, Meia, Volante, Zagueiro). Goleiro, laterais e pontas não existem no motor; criá-las exigiria mudar o motor de partida e o banco de atributos.
- As cenas 2D antigas desenhadas à mão (o vídeo da abertura e as artes fixas de alguns eventos com os 5 heróis) continuam com a arte delas. O jogador criado aparece nos retratos, corpos e sprites que o jogo monta a partir do herói da carreira.
- Desempenho medido só no servidor (xvfb). Não está aprovado em aparelho Android real.
