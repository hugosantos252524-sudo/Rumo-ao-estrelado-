# Tela de carregamento 3D e gol cinematográfico: Fase 1 (auditoria e plano)

HUGO GAME STUDIO · The Football Life: Rumo ao Estrelato · Godot 4.7.2 (estável) · Android em pé (9:16)

Este documento começou como auditoria e plano (Fase 1).

**Atualização (v23.2), por decisão do dono:** a sequência de 9 s agora toca inteira antes do menu. Antes, a tela saía assim que o carregamento real acabava (cerca de 1,5 s), e no aparelho só aparecia a abertura do estúdio. A barra continua nunca passando do carregamento real. Teste: `loading3d_test`, 40 checagens.

**Situação (v23.1):** Fases 2 a 5 feitas: tela 3D, animação de 9 s, carregamento real e estádio leve. Teste: `loading3d_test`, 33 checagens. As Fases 6 a 10 (gol cinematográfico) aguardam aprovação. Diferenças em relação ao plano:
- **Sem braçadeira de capitão.** O `P3DRig` não tem esse acessório ainda.
- **Tela anterior como reserva.** A tela anterior segue disponível em Configurações > Interface e é usada automaticamente se o jogo fechar durante a 3D.
- **Desempenho no Android ainda não medido.** Falta medir num aparelho real.
- **Os pés ainda deslizam.** O `loading3d_test` mede o deslizamento e ele fica perto de 100% do caminho: nas animações `caminha` e `corrida` o pé de apoio não fica parado em relação ao corpo. Mudar o ritmo não resolve (medido: 110% com o ritmo antigo e 102% com o ajustado). A correção é refazer as passadas com o pé preso ao chão, na Fase 7 do Visual Upgrade 2.0 (`VISUAL_UPGRADE_2.md`).

## 1. O que já existe

| Item pedido | Onde está | Situação |
|---|---|---|
| Versão do Godot | `project.godot` | 4.7.2 estável, renderizador gl_compatibility (o mais leve no Android) |
| Personagem 3D blocado (o mesmo estilo das imagens) | `scripts/labs/p3d_rig.gd` (`P3DRig`) | Pronto. Cabeça e cabelo geométricos, rosto com expressões, uniforme com número, chuteiras, visual do jogador criado (`s.look`). |
| Animações do personagem | `P3DRig` | 35 animações: idle, caminha, corrida, sprint, preparo, chute, comemora, pula, vitoria, aplaude, pose, lamento, entre outras. Falta "braços cruzados" (cena 9) e "olhar para o gol" (cena 8). |
| Estádio 3D | `scripts/labs/p3d_world.gd` (`P3DWorld`) | Pronto. Gramado, gol com rede, 4 portes de estádio, torcida em shader, refletores, clima, fogos. Tem perfis EQUILIBRADO e ECONÔMICO. |
| Física da bola | `scripts/labs/p3d_ball.gd` (`P3DBall`) | Pronto. Gravidade, efeito, quique, atrito, traves, rede com fundo inclinado. É a mesma bola do lance da partida. |
| Rede | `P3DWorld.net_hit` / `_draw_net` | Deforma com mola amortecida em torno do ponto de impacto e dura 1,4 s. A força usada é só a intensidade: a direção da bola é ignorada e a deformação empurra só para trás. |
| Gol na partida | `scripts/match/lance_3d.gd` (`Lance3D.play_live`) + `pixel3d_goal_lab.gd` | Pronto. Aproximação, preparação, chute por deslize, câmera seguindo a bola, resultado e comemoração. O MatchEngine resolve o lance uma vez só e a animação nunca decide. Se a cena falhar, a partida continua pela simulação. |
| Placar, estatísticas e nota | `MatchEngine` | Pronto e já protegido contra gol registrado duas vezes. |
| Football Social | `scripts/career/social.gd` | Já existe: post, seguidores e comentários fictícios. Hoje o post é manual (um por dia); ainda não há post automático após gol importante. |
| Sons | `assets/audio/sfx` | kick, net, goal, crowd_roar, applause, ooh, horn e outros, todos já usados. |
| Tela de carregamento | `scripts/ui/screens/loading_screen.gd` (cena `loading`) | Existe, mas em 2D: herói em pixel art conduzindo a bola sobre uma barra de grama. |
| Carregamento assíncrono | `Stadium3D`, `Defense3D`, `Lance3D` | Já usam `ResourceLoader.load_threaded_request`. A tela de carregamento não usa. |

## 2. Problemas da tela de carregamento atual (contra as regras novas)

1. **Espera artificial.** `MIN_TIME = 2.1 s`: se o carregamento acaba antes, a barra é esticada até 2,1 s. Isso vai contra a regra "não criar atrasos artificiais".
2. **Barra parcialmente simulada.** O real vai até 90%; os últimos 10% são uma animação de tempo fixo.
3. **Carregamento na thread principal**, em lotes por quadro. Não trava porque os lotes são pequenos, mas o pedido é usar o carregamento em segundo plano onde couber.
4. **Personagem 2D**, diferente do jogador 3D das imagens de referência.
5. **Chute final de 0,6 s mais 0,3 s** antes de ir ao menu. É curto, mas também é espera depois do fim.

## 3. Plano técnico

Os nomes de arquivos seguem a arquitetura existente: as cenas ficam em `scenes/loading` e `scripts/loading`, e o gol reaproveita `Lance3D`, `P3DWorld` e `P3DBall` em vez de criar uma segunda partida.

### Fase 2: tela nova (`scenes/loading/loading_screen_3d.tscn`)
- Retrato 9:16 com áreas seguras:
  - logo THE FOOTBALL LIFE e subtítulo RUMO AO ESTRELATO no topo;
  - jogador 3D no centro;
  - "Carregando..." e a barra vermelha com o percentual embaixo.
  - Interface preta, vermelha e amarela, sem enfeite demais.
- **A tela antiga fica guardada.** Uma opção em Configurações volta para ela, como foi feito no HUB 2.0.
- **Personagem:** jogador da carreira salva se existir; senão o jogador padrão da referência (vermelho e preto, 10, braçadeira amarela). Sempre o mesmo `P3DRig`, então rosto, cabelo e uniforme não mudam entre as telas.

### Fase 3: animação de 9 s
- Uma `Animation` nova no `P3DRig`, com as 9 cenas do roteiro:
  - respiração, olhar para a bola, ajeitar os pés, corrida curta, apoio, chute, acompanhamento, olhar para o gol e braços cruzados.
  - Cada movimento terá antecipação, ação e recuperação.
- **Pés sem deslizar:** o deslocamento do corpo segue a passada da corrida; cada pé fica parado enquanto está no chão.
- **A bola é a P3DBall de verdade:** o chute dá velocidade a ela e ela sai do quadro.
- **Loop sem salto:** depois da pose final, volta ao começo por mistura de poses (sem reiniciar a cena). A bola reaparece parada ao lado do pé fora do quadro.
- Se o carregamento acabar no meio, a animação fecha pelo caminho mais curto (pose de braços cruzados) e a tela sai.

### Fase 4: carregamento real
- O carregamento passa para `ResourceLoader.load_threaded_request` nas cenas e texturas grandes:
  - o percentual vem de `load_threaded_get_status` (progresso de cada recurso, ponderado pelo peso).
  - O que precisa de thread principal continua em lotes por quadro: rostos gerados, escudos, cache do calendário.
- **Nenhum tempo mínimo.** Se acabar em 2 s, sai em cerca de 2 s mais a transição (cerca de 0,3 s).
- **Barra:** pode ir suavizando, mas nunca passa do real e nunca segura o 100%. Ao terminar, mostra "Carregamento concluído" e faz o fade.
- **Teste:** compara o percentual mostrado com o contador real em cada quadro e mede o tempo entre o fim real e a troca de tela.

### Fase 5: estádio leve para o carregamento
- Reaproveita a geometria do `P3DWorld` no perfil ECONÔMICO:
  - um trecho de gramado, a arquibancada com torcida em shader e refletores;
  - sem chuva, sem fogos, sem a outra metade do campo.
- **Luz:** principal no jogador, recorte atrás e ambiente; sombra só no perfil alto.
- **Viewport reduzido** (como o resto do 3D, `shrink` 3 ou 4) para ficar leve no celular.
- **Shaders aquecidos aqui.** O estádio e o jogador compilam os shaders durante o carregamento, o que também tira o soluço da primeira partida 3D.

### Fase 6: controlador do gol (`scripts/match/goal_cinematic.gd`)
O gol já passa pelo `Lance3D` com a autoridade do MatchEngine. O controlador novo organiza a sequência das etapas 1 a 8 do pedido em cima do lance existente:
- **Identificador único.** Cada gol ganha `id = partida:minuto:sequência`; o mesmo id não dispara duas vezes.
- **Disparo só com gol confirmado.** Bola na rede sem gol confirmado (impedimento, por exemplo) não dispara.
- **Faixa do marcador** com o nome, a assistência (quando houver) e o placar atualizado, com o placar lido do motor.

### Fase 7: rede
- A rede vira uma malha de pontos com mola e amortecimento:
  - o impacto empurra na direção da bola, com força pela velocidade e massa da bola;
  - o movimento passa para os vizinhos;
  - a oscilação dura 1,5 a 2 s e para sozinha.
- A bola continua presa pelo `_net` da `P3DBall`, que já existe: ela não atravessa a rede e pode dar um pequeno rebote.
- **Custo:** 19 × 8 pontos no fundo, mais teto e laterais (menos de 300 pontos), só enquanto oscila. Mesh de linhas, sem SoftBody3D, que é pesado e instável no Android.

### Fase 8: câmera, som e efeitos
- **Estados de câmera:** NORMAL, CHUTE, TRAJETÓRIA, IMPACTO, COMEMORAÇÃO e RETORNO, com transições suavizadas. O enquadramento "bola sempre visível" usa a mesma busca do Campo ao Vivo.
- **Sons de carregamento:** torcida distante baixa e o toque na bola no chute.
- **Sons de gol:** chute, rede, explosão da torcida e apito, sem repetir som do mesmo tipo no mesmo quadro (o `AudioManager` já limita).
- Volume pelas opções que já existem.

### Fase 9: comemorações e carreira
- **Comemorações:** biblioteca com as animações que já existem (comemora, pula, vitoria, aplaude) mais as novas:
  - braços cruzados, apontar para a torcida, apontar para o escudo e deslizar de joelhos.
- A escolha é pelo tipo de gol e pela personalidade, e o jogador sempre volta ao jogo depois.
- **Gol importante gera post automático no Football Social:** usa o `Social` existente, sem gastar o post do dia do jogador, e segue as regras de popularidade que já existem.
- **Estatísticas** (gols na partida, na temporada e na carreira, assistências, nota) continuam vindo só do MatchEngine. Nada novo no save.

### Fase 10: otimização, bateria completa e APK

O desempenho no Android só pode ser declarado aprovado depois de testado em aparelho real; nos testes daqui fica marcado "não medido em aparelho".

## 4. Qualidade gráfica

O jogo já tem dois perfis 3D (EQUILIBRADO e ECONÔMICO) e o ajuste de 3D nas Configurações. Proposta:
- passar para três (BAIXA, MÉDIA, ALTA) controlando sombra, partículas, torcida, neblina e resolução interna;
- a tela de carregamento e o gol respeitarem a escolha.

Isso reaproveita o `PROFILES` existente, sem um segundo sistema de configuração.

## 5. Cuidados com as imagens de referência

- **Imagens 1 e 2** (jogador blocado no estádio): servem de referência de estilo. O jogador será montado com o `P3DRig` do próprio jogo, sem copiar a imagem.
- **Imagens 3, 5 e 6** (Football Social e escolha de clube): mostram escudos reais (São Paulo, Flamengo, Palmeiras, Corinthians, Santos, Grêmio, Internacional, Atlético-MG, Cruzeiro, Fluminense) e o escudo da CBF. Pela regra do projeto ("não utilizar escudos sem autorização"), o jogo continua usando os escudos fictícios gerados (`crest_forge`) com o nome real do clube. Uma imagem oficial só entra com licença.
- **O nome "THE FOOTBALL LIFE" com o subtítulo "RUMO AO ESTRELATO"** aparece em todas as referências e no pedido, então será o logo da tela de carregamento. O nome do aplicativo no celular continua "Rumo ao Estrelato" até confirmação, porque trocar o nome do app é outra decisão.

## 6. Testes previstos (os 30 do pedido)

Um teste novo `loading3d_test` cobre os itens 1 a 10 (abertura, personagem, estádio, animação, barra real, sem espera artificial, loop, sem congelamento, memória, transição).

Os itens 11 a 22 (o gol) ficam com `goal_cinematic_test`, mais os testes do lance 3D que já existem:
- disparo só com gol válido e física real;
- rede deformando no ponto e voltando;
- goleiro, torcida, comemoração e volta da câmera;
- placar e estatísticas uma vez só, com id único.

Os itens 23 a 30 (Android) usam as auditorias de layout, toque e memória (soak) que já existem, com captura em 720×1280 e 1080×2400. O desempenho real fica pendente de aparelho.
