# Gameplay ao vivo: transformação da partida

Objetivo do dono: uma partida de futebol mobile **jogável de verdade**, com o jogador controlado por toque. A ideia das mecânicas vem de jogos mobile como Mini Soccer Star. O jogo mantém identidade própria e a carreira continua sendo a mais profunda.

Nada de nome, arte, interface ou som de outro jogo. Tudo é gerado pelo próprio projeto.

## Decisões do dono

| Tema | Decisão |
|---|---|
| Quem decide o gol | No **modo interativo** decide o campo: a bola entrou ou não entrou. O MatchEngine continua dono do placar, do relógio e do registro, e recebe cada evento **uma vez**. O **modo clássico**, a partida narrativa atual, continua igual e serve de reserva. |
| Movimento | Movimento **por situação, sem joystick fixo**: segure o dedo no campo e o jogador corre até lá. Um joystick virtual pode entrar depois como opção nas configurações, se o dono pedir. |
| Nome do app | Continua o atual até o dono confirmar a troca para "The Football Life: Rumo ao Estrelato". |

Essas decisões seguiram as recomendações do plano, aprovadas com "Continua".

## O que foi aproveitado

| Peça | Arquivo | Uso na partida ao vivo |
|---|---|---|
| Estádio 3D (gol com rede, torcida em uma malha, clima, noite) | `scripts/labs/p3d_world.gd` | `LiveWorld` herda e completa o campo inteiro |
| Jogador 3D com animações pré-calculadas e compartilhadas | `scripts/labs/p3d_rig.gd` | O mesmo boneco para todos os jogadores |
| Bola (malha, sombra, rotação, física do gol) | `scripts/labs/p3d_ball.gd` | `LiveBall` herda e estende para o campo inteiro |
| Chute por gesto | `scripts/labs/p3d_shot.gd` | Fase 2 |
| Regras de goleiro e falta | `scripts/match/keeper.gd`, `scripts/match/freekick.gd` | Fase 4 |
| Carreira, save, calendário, nota, técnico | `scripts/career`, `scripts/core`, `scripts/save` | Fase 6, sem campos novos no save |
| Partida narrativa | `scripts/match/match_engine.gd`, `scripts/ui/screens/match_screen.gd` | Continua como modo clássico e como reserva |

## As 7 fases

| Fase | Conteúdo | Estado |
|---|---|---|
| 1 | Campo, jogador, bola, câmera e movimento | **Pronta (v23.0)** |
| 2 | Passe e chute por gesto, física da bola no campo inteiro | A fazer |
| 3 | Companheiros e adversários com IA | A fazer |
| 4 | Partida completa, goleiro, faltas e pênaltis, modo goleiro | A fazer |
| 5 | Animações, sons, interface e apresentação | A fazer |
| 6 | Ligação com a carreira, treinos jogáveis e avaliação | A fazer |
| 7 | Otimização, testes e correção de bugs | A fazer |

Cada fase termina com a bateria completa de testes, um teste novo, o APK e a aprovação do dono.

## Fase 1: o que existe agora

Para entrar: **Treino > CAMPO AO VIVO > ENTRAR NO CAMPO**. É um treino livre: não gasta o dia, não dá XP e não grava nada.

### Arquivos

- `scripts/live/live_world.gd` (`LiveWorld`)
  - Campo de 105 x 68 m com as linhas completas: as duas áreas, as meias-luas, o meio-campo, o círculo central e os escanteios.
  - O segundo gol fica em z = 105.
  - A outra metade do estádio é uma cópia girada da primeira: as mesmas malhas, sem recalcular nada.
- `scripts/live/live_ball.gd` (`LiveBall`). A bola tem:
  - gravidade e efeito no ar, que somem depois do primeiro quique;
  - quique com perda de energia;
  - atrito ao rolar, com uma parte proporcional e outra constante;
  - traves, travessões e rede dos dois gols;
  - linha de gol, que separa gol de saída pela linha de fundo;
  - lateral;
  - condução, com a bola presa ao pé de quem tem a posse.
- `scripts/live/live_field.gd` (`LiveField`). A cena reúne:
  - simulação em passo fixo de 1/60 s;
  - controle por toque;
  - câmera;
  - reposição provisória (gol, lateral, tiro de meta);
  - avisos na tela;
  - o perfil de qualidade (ECONÔMICO ou EQUILIBRADO), escolhido pela configuração "Lances em 3D".
- `scenes/live/live_field.tscn`: a cena.
- `scripts/ui/screens/training_screen.gd`: a entrada nova no Treino.
- `scripts/ui/immersive_mode_manager.gd`: o VOLTAR do Android fecha o campo e não troca a tela de baixo.

### Controles

- **Segurar o dedo no campo:** o jogador corre até aquele ponto. A velocidade depende da distância do dedo:
  - perto: caminha;
  - médio: corre;
  - longe: dispara.
- **Soltar o dedo:** o jogador freia.
- **Encostar na bola solta:** ela fica no pé (condução). Com a bola, ele corre um pouco menos e faz curvas mais abertas.
- **Dois toques rápidos com a bola:** toque longo para a frente. É provisório: a Fase 2 troca por passe e chute por gesto.
- **Segundo dedo:** é ignorado.
- **Anel amarelo:** marca o seu jogador.
- **Marcador branco:** mostra o destino do dedo.

### Câmera

- Fica atrás e acima do jogador, olhando para o gol de ataque, e mostra o campo à frente.
- Na arrancada, o plano abre.
- Com a bola solta longe, a câmera calcula quanto precisa recuar para o jogador e a bola caberem na tela juntos.
- Abre rápido para nada sair da tela e fecha devagar para não ficar "respirando".

### Testes

`scenes/tests/live_field_test.tscn` faz 53 checagens:
- estrutura;
- movimento (caminhar, correr, disparar, frear, virar o corpo, não sair do campo);
- domínio e condução;
- toque longo e atrito;
- gol nos dois lados, rede e trave;
- lateral e tiro de meta;
- câmera mostrando jogador e bola em 420 quadros de corrida, com a bola longe e no canto do campo;
- toques de verdade (tocar, arrastar, soltar, dois toques, segundo dedo);
- custo da simulação;
- nada gravado em `user://`.

Pode rodar sem tela (`--headless`) ou sob xvfb com `-- shots out=<pasta>` para salvar capturas.

### Medidas

As medidas são do computador de testes. **Ainda não foram feitas em aparelho real.**
- Simulação: cerca de 0,02 ms por passo para o jogador, a bola e os dois goleiros.
- Montagem da cena: 64 a 90 ms sem desenho.

### Limites conhecidos da Fase 1

- Ainda não há companheiros nem adversários (Fase 3). Os goleiros só acompanham a bola de lado (Fase 3/4).
- A rede do segundo gol usa a mesma malha da primeira: quando uma estufa, a outra estufa junto. Isso vai ser separado na Fase 2, quando os dois gols passam a ser alvo de chute.
- Ainda não há passe nem chute por gesto (Fase 2).
- Nada vai para a carreira (Fase 6).
