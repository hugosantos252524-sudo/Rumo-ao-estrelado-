#!/usr/bin/env python3
"""Rumo ao Estrelato v15.3 — mais conteúdo de partida (lances, narração, chances, especiais).
Acrescenta ao data/matches/match_events.json sem duplicar (pode rodar de novo com segurança).

Formato de opção: [texto, tipo, atributo, chance base]
  tipos: shot (0,16–0,36) · dribble (0,30–0,42) · pass (0,44–0,62) · def (0,42–0,58) · hold (0,75–0,88)
  atributos: fin dri pas vis dec vel for res mar
"""
import json, os

P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "matches", "match_events.json")

NEW_DECISIONS = {
"Atacante": [
 ["Escanteio fechado: a bola vem na altura da sua cabeça, no primeiro pau.", [["Cabecear para o gol", "shot", "for", 0.26], ["Desviar de leve para trás", "shot", "dec", 0.24], ["Ajeitar de cabeça para quem chega", "pass", "vis", 0.5], ["Deixar passar e proteger", "hold", "dec", 0.82]]],
 ["Contra-ataque: você recebe no meio-campo com espaço na frente.", [["Arrancar em velocidade", "dribble", "vel", 0.4], ["Lançar o ponta na corrida", "pass", "vis", 0.52], ["Conduzir e chamar a marcação", "hold", "dec", 0.8], ["Arriscar de longe", "shot", "fin", 0.16]]],
 ["Rebote do goleiro: a bola espirra na pequena área.", [["Empurrar para a rede", "shot", "fin", 0.34], ["Ajeitar e bater no canto", "shot", "dec", 0.3], ["Tocar para trás", "pass", "pas", 0.5], ["Proteger até o time chegar", "hold", "for", 0.78]]],
 ["Você recebe de costas para o gol com o zagueiro colado.", [["Girar em cima dele", "dribble", "dri", 0.34], ["Fazer o pivô e devolver", "pass", "pas", 0.6], ["Segurar e cavar a falta", "hold", "for", 0.8], ["Chutar de virada", "shot", "fin", 0.18]]],
 ["Lançamento longo nas costas da defesa, a bola quica uma vez.", [["Bater de primeira, de voleio", "shot", "fin", 0.2], ["Dominar e partir para o goleiro", "dribble", "vel", 0.36], ["Cabecear para o meio", "pass", "vis", 0.44], ["Matar no peito e esperar", "hold", "dec", 0.8]]],
 ["Falta frontal, perto da meia-lua. O capitão deixa você bater.", [["Bater por cima da barreira", "shot", "fin", 0.22], ["Bater forte no canto do goleiro", "shot", "for", 0.2], ["Rolar para o chute de quem vem de trás", "pass", "pas", 0.5], ["Levantar na área", "pass", "vis", 0.46]]],
 ["Cruzamento rasteiro da direita, você chega antes do zagueiro.", [["Dar um toquinho para dentro", "shot", "fin", 0.32], ["Dar o calcanhar", "shot", "dri", 0.2], ["Deixar passar para o companheiro", "pass", "dec", 0.48], ["Dominar e proteger", "hold", "dec", 0.78]]],
 ["Você pressiona a saída de bola e o zagueiro vacila.", [["Roubar e finalizar", "shot", "fin", 0.26], ["Roubar e driblar o goleiro", "dribble", "dri", 0.32], ["Roubar e servir o companheiro", "pass", "pas", 0.5], ["Só travar e recuperar a posse", "hold", "vel", 0.8]]],
 ["Tabela rápida com o meia na entrada da área.", [["Devolver de primeira e infiltrar", "pass", "pas", 0.52], ["Chutar na saída da tabela", "shot", "fin", 0.26], ["Cortar para o pé bom", "dribble", "dri", 0.36], ["Recuar e reorganizar", "hold", "dec", 0.82]]],
 ["Um contra um com o último zagueiro, campo aberto.", [["Pedalada e arranque", "dribble", "dri", 0.38], ["Chutar antes do bote", "shot", "fin", 0.22], ["Esperar o apoio e tocar", "pass", "pas", 0.5], ["Segurar e cavar a falta", "hold", "for", 0.78]]],
 ["Cobrança de lateral longa na área, a bola cai no meio da confusão.", [["Bater de bate-pronto", "shot", "fin", 0.22], ["Cabecear para baixo", "shot", "for", 0.24], ["Escorar para o lado", "pass", "dec", 0.46], ["Disputar e segurar", "hold", "for", 0.78]]],
 ["Seu time troca passes e o goleiro adversário sai mal do gol.", [["Chutar por cobertura", "shot", "fin", 0.28], ["Driblar o goleiro adiantado", "dribble", "dri", 0.34], ["Tocar para o gol vazio do companheiro", "pass", "vis", 0.52], ["Esperar a defesa errar de novo", "hold", "dec", 0.8]]],
 ["Bola espirrada na intermediária, você e o volante dividem.", [["Ganhar no corpo e avançar", "dribble", "for", 0.36], ["Tocar de primeira para o ponta", "pass", "pas", 0.54], ["Chutar de longe de primeira", "shot", "fin", 0.16], ["Proteger e girar", "hold", "for", 0.8]]],
 ["Você corta da esquerda para o meio, de frente para a área.", [["Bater colocado no ângulo", "shot", "fin", 0.24], ["Passar por mais um", "dribble", "dri", 0.34], ["Enfiar entre os zagueiros", "pass", "vis", 0.5], ["Abrir o jogo", "hold", "pas", 0.84]]],
 ["O goleiro rival repõe curto e a bola fica viva perto de você.", [["Antecipar e chutar", "shot", "vel", 0.26], ["Antecipar e driblar", "dribble", "dri", 0.32], ["Antecipar e rolar para o lado", "pass", "pas", 0.48], ["Pressionar sem fazer falta", "hold", "res", 0.82]]],
 ["Você recebe no bico da área, marcado por dois.", [["Chutar de trivela", "shot", "fin", 0.18], ["Driblar os dois na linha de fundo", "dribble", "dri", 0.3], ["Cruzar para o segundo pau", "pass", "vis", 0.46], ["Segurar e esperar o lateral", "hold", "dec", 0.82]]],
 ["Contra-ataque três contra dois e a bola está com você.", [["Finalizar sozinho", "shot", "fin", 0.24], ["Atrair e servir quem está livre", "pass", "vis", 0.56], ["Driblar o último homem", "dribble", "dri", 0.34], ["Diminuir o ritmo e organizar", "hold", "dec", 0.8]]],
 ["Bola alçada na área, o goleiro sai do gol e você chega junto.", [["Tocar de cabeça antes dele", "shot", "vel", 0.24], ["Disputar e ficar com a sobra", "shot", "for", 0.2], ["Escorar para trás", "pass", "dec", 0.44], ["Não arriscar a falta no goleiro", "hold", "dec", 0.86]]],
 ["Você puxa a marcação e abre espaço; a bola volta para você livre.", [["Bater de primeira, rasteiro", "shot", "fin", 0.3], ["Ajeitar e escolher o canto", "shot", "dec", 0.28], ["Dar a assistência para quem infiltrou", "pass", "pas", 0.5], ["Segurar a posse", "hold", "dec", 0.84]]],
],
"Meia": [
 ["Você recebe entre as linhas, de frente para a defesa.", [["Enfiar a bola para o atacante", "pass", "vis", 0.5], ["Arriscar de fora da área", "shot", "fin", 0.18], ["Partir para cima no drible", "dribble", "dri", 0.36], ["Girar o jogo para o lado", "hold", "pas", 0.84]]],
 ["Escanteio a favor: o técnico pede para você cobrar.", [["Cobrança fechada no primeiro pau", "pass", "vis", 0.48], ["Cobrança curta e tabela", "pass", "pas", 0.58], ["Bola na marca do pênalti", "pass", "for", 0.46], ["Olímpico, direto para o gol", "shot", "fin", 0.08]]],
 ["Contra-ataque puxado por você pelo meio.", [["Lançar o ponta em profundidade", "pass", "vis", 0.52], ["Conduzir até a área", "dribble", "vel", 0.36], ["Chutar da intermediária", "shot", "fin", 0.16], ["Esperar o time chegar", "hold", "dec", 0.82]]],
 ["Falta na lateral da área, ângulo ruim para o chute.", [["Cruzar na cabeça do zagueiro", "pass", "vis", 0.48], ["Bater direto, surpreendendo", "shot", "fin", 0.16], ["Rolar curto para o cruzamento", "pass", "pas", 0.56], ["Trabalhar a bola", "hold", "dec", 0.84]]],
 ["O volante rival pressiona alto e você recebe colado nele.", [["Dar o chapéu e sair jogando", "dribble", "dri", 0.32], ["Tocar de primeira para trás", "pass", "pas", 0.6], ["Girar e lançar", "pass", "vis", 0.44], ["Proteger e sofrer a falta", "hold", "for", 0.8]]],
 ["A bola sobra na entrada da área depois de um corte da defesa.", [["Chutar de primeira", "shot", "fin", 0.24], ["Dominar e bater colocado", "shot", "dec", 0.22], ["Enfiar para o atacante", "pass", "vis", 0.48], ["Recomeçar a jogada", "hold", "pas", 0.84]]],
 ["Seu atacante faz a diagonal e pede a bola nas costas do lateral.", [["Lançamento de três dedos", "pass", "vis", 0.5], ["Passe rasteiro por dentro", "pass", "pas", 0.52], ["Ignorar e chutar", "shot", "fin", 0.16], ["Segurar e esperar outra opção", "hold", "dec", 0.82]]],
 ["Tabela com o lateral pela esquerda, você chega à linha de fundo.", [["Cruzamento rasteiro para trás", "pass", "pas", 0.52], ["Cruzar alto no segundo pau", "pass", "vis", 0.46], ["Invadir a área driblando", "dribble", "dri", 0.32], ["Chutar cruzado", "shot", "fin", 0.18]]],
 ["Jogo truncado: o técnico pede mais calma na posse.", [["Ditar o ritmo com passes curtos", "hold", "pas", 0.86], ["Inverter o jogo de uma vez", "pass", "vis", 0.5], ["Acelerar no drible", "dribble", "dri", 0.34], ["Arriscar de longe", "shot", "fin", 0.14]]],
 ["Você rouba a bola no meio-campo e o adversário está desarrumado.", [["Lançar de primeira", "pass", "vis", 0.5], ["Conduzir em velocidade", "dribble", "vel", 0.38], ["Tocar e infiltrar", "pass", "pas", 0.56], ["Segurar e organizar", "hold", "dec", 0.82]]],
 ["Bola longa do goleiro: você ganha a segunda bola.", [["Ajeitar para o atacante", "pass", "pas", 0.54], ["Avançar com a bola", "dribble", "dri", 0.34], ["Chutar de longe", "shot", "fin", 0.14], ["Proteger e esperar", "hold", "for", 0.8]]],
 ["Cobrança de falta de longe, a uns 30 metros.", [["Bater com efeito no ângulo", "shot", "fin", 0.14], ["Levantar na área", "pass", "vis", 0.46], ["Jogada ensaiada rasteira", "pass", "pas", 0.52], ["Tocar curto e manter a posse", "hold", "dec", 0.86]]],
 ["Seu time está atrás e o adversário recua todo o time.", [["Procurar o passe entre as linhas", "pass", "vis", 0.46], ["Chutar de fora para mudar o jogo", "shot", "fin", 0.18], ["Puxar a marcação no drible", "dribble", "dri", 0.34], ["Abrir para o lateral cruzar", "hold", "pas", 0.82]]],
 ["Você recebe na meia-lua e o goleiro está adiantado.", [["Tentar a cobertura", "shot", "fin", 0.2], ["Bater rasteiro e forte", "shot", "for", 0.22], ["Servir o atacante na pequena área", "pass", "vis", 0.5], ["Recuar a bola", "hold", "dec", 0.84]]],
 ["O ponta adversário sobe e deixa um buraco nas costas.", [["Lançar o lateral nesse espaço", "pass", "vis", 0.5], ["Avançar por ali você mesmo", "dribble", "vel", 0.36], ["Tocar curto e girar o jogo", "pass", "pas", 0.58], ["Manter a posição", "hold", "dec", 0.84]]],
 ["Você divide uma bola aérea no meio-campo com o volante rival.", [["Cabecear para o atacante", "pass", "for", 0.46], ["Matar no peito e sair jogando", "dribble", "dri", 0.32], ["Afastar para frente", "hold", "for", 0.8], ["Escorar para o companheiro", "pass", "pas", 0.52]]],
 ["Lance de transição: dois adversários voltam correndo.", [["Passe de primeira no espaço vazio", "pass", "vis", 0.48], ["Arrancar pelo meio", "dribble", "vel", 0.36], ["Chutar antes de eles voltarem", "shot", "fin", 0.18], ["Esperar a linha subir", "hold", "dec", 0.82]]],
 ["Seu atacante foi derrubado e o juiz deixa seguir: vantagem!", [["Aproveitar e finalizar", "shot", "fin", 0.24], ["Enfiar para o ponta", "pass", "vis", 0.48], ["Driblar o zagueiro que voltou", "dribble", "dri", 0.32], ["Parar e cobrar a falta", "hold", "dec", 0.86]]],
 ["A torcida pede ousadia: a bola chega para você na intermediária.", [["Lençol no marcador", "dribble", "dri", 0.3], ["Lançamento de 40 metros", "pass", "vis", 0.44], ["Bomba de longe", "shot", "for", 0.14], ["Jogar simples", "hold", "pas", 0.88]]],
],
"Volante": [
 ["O meia rival recebe livre na entrada da sua área.", [["Dar o bote", "def", "mar", 0.5], ["Fechar o ângulo do chute", "def", "dec", 0.54], ["Fazer a falta tática", "def", "for", 0.6], ["Esperar a cobertura", "hold", "dec", 0.8]]],
 ["Você recupera a bola e vê o atacante se desmarcando.", [["Lançamento longo para ele", "pass", "vis", 0.46], ["Tocar curto e sair jogando", "pass", "pas", 0.6], ["Avançar com a bola", "dribble", "dri", 0.32], ["Segurar a posse", "hold", "dec", 0.86]]],
 ["Contra-ataque adversário: você é o único entre o meia e a área.", [["Correr de costas e retardar", "def", "res", 0.52], ["Dar o carrinho", "def", "mar", 0.44], ["Falta tática no meio-campo", "def", "for", 0.6], ["Chamar a linha de defesa", "hold", "dec", 0.78]]],
 ["Escanteio contra: você marca o cabeceador mais alto deles.", [["Ganhar no corpo", "def", "for", 0.5], ["Antecipar e cortar", "def", "dec", 0.48], ["Marcar por zona", "def", "mar", 0.52], ["Segurar a camisa (arriscado)", "hold", "for", 0.76]]],
 ["A bola sobra para você na intermediária ofensiva.", [["Chutar de longe", "shot", "fin", 0.14], ["Abrir para o ponta", "pass", "pas", 0.58], ["Enfiar para o atacante", "pass", "vis", 0.46], ["Recomeçar a jogada", "hold", "dec", 0.86]]],
 ["O adversário troca passes rápidos pelo meio.", [["Pressionar quem tem a bola", "def", "res", 0.5], ["Interceptar a linha de passe", "def", "dec", 0.52], ["Fechar o espaço central", "def", "mar", 0.54], ["Recuar e proteger a área", "hold", "dec", 0.82]]],
 ["Seu zagueiro sobe para o ataque e você fica na cobertura.", [["Fechar a posição dele", "hold", "dec", 0.84], ["Pressionar a saída deles", "def", "res", 0.48], ["Dar o primeiro combate", "def", "mar", 0.5], ["Antecipar o lançamento", "def", "vel", 0.46]]],
 ["Bola dividida no círculo central, chão molhado.", [["Entrar firme na bola", "def", "for", 0.5], ["Esperar e antecipar", "def", "dec", 0.52], ["Tocar de primeira", "pass", "pas", 0.54], ["Proteger e girar", "hold", "for", 0.8]]],
 ["O camisa 10 deles tenta o drible em cima de você.", [["Não cair na finta", "def", "dec", 0.52], ["Dar o bote seco", "def", "mar", 0.48], ["Empurrar para a lateral", "def", "vel", 0.54], ["Fazer a falta", "hold", "for", 0.78]]],
 ["Falta a favor no meio-campo, a defesa deles está desarrumada.", [["Cobrar rápido", "pass", "pas", 0.58], ["Lançar na área", "pass", "vis", 0.46], ["Tocar curto e organizar", "hold", "dec", 0.86], ["Bater de longe", "shot", "for", 0.12]]],
 ["Você é pressionado por dois na saída de bola.", [["Driblar e sair", "dribble", "dri", 0.3], ["Tocar de primeira para o zagueiro", "pass", "pas", 0.6], ["Inverter o jogo", "pass", "vis", 0.44], ["Proteger e sofrer falta", "hold", "for", 0.78]]],
 ["O atacante rival recua para buscar o jogo e arrasta você.", [["Acompanhar até o meio", "def", "mar", 0.5], ["Passar a marcação e guardar posição", "hold", "dec", 0.84], ["Antecipar o passe para ele", "def", "vel", 0.46], ["Encostar e incomodar", "def", "res", 0.52]]],
 ["Seu time perde a bola no ataque: transição defensiva.", [["Fazer a falta na hora", "def", "for", 0.58], ["Recuperar correndo", "def", "res", 0.5], ["Cercar sem dar o bote", "def", "dec", 0.54], ["Correr para a área", "hold", "vel", 0.8]]],
 ["A bola chega na sua frente dentro da área adversária, no rebote.", [["Bater de primeira", "shot", "fin", 0.22], ["Dominar e tocar para o lado", "pass", "pas", 0.52], ["Bater colocado", "shot", "dec", 0.2], ["Proteger para o time voltar", "hold", "for", 0.8]]],
 ["Lançamento longo adversário em direção ao seu ponta-esquerda.", [["Cobrir o lado", "def", "vel", 0.5], ["Cabecear para longe", "def", "for", 0.52], ["Ler a jogada e interceptar", "def", "dec", 0.5], ["Recompor o meio", "hold", "dec", 0.84]]],
 ["O jogo pede calma: vocês estão ganhando por um gol.", [["Girar a posse com paciência", "hold", "pas", 0.88], ["Lançar para matar o jogo", "pass", "vis", 0.42], ["Avançar e prender a bola", "dribble", "dri", 0.32], ["Chutar de longe", "shot", "fin", 0.12]]],
 ["O meia rival faz a tabela e infiltra na sua área.", [["Acompanhar a infiltração", "def", "mar", 0.5], ["Cortar o passe de volta", "def", "dec", 0.52], ["Chegar no carrinho", "def", "for", 0.44], ["Avisar o zagueiro", "hold", "dec", 0.8]]],
 ["Você recebe livre no meio e o lateral pede a bola na frente.", [["Lançar o lateral na corrida", "pass", "vis", 0.5], ["Tocar curto e aproximar", "pass", "pas", 0.6], ["Conduzir até a intermediária", "dribble", "dri", 0.34], ["Segurar e esperar", "hold", "dec", 0.86]]],
 ["Fim de jogo, o adversário cruza tudo na área.", [["Afastar de cabeça", "def", "for", 0.54], ["Marcar a sobra na entrada da área", "def", "dec", 0.52], ["Bloquear o cruzamento", "def", "vel", 0.48], ["Recuar para ajudar a zaga", "hold", "dec", 0.82]]],
],
"Zagueiro": [
 ["Cruzamento na sua área, o centroavante deles sobe com você.", [["Cabecear para longe", "def", "for", 0.54], ["Antecipar o centroavante", "def", "dec", 0.5], ["Marcar no corpo", "def", "mar", 0.52], ["Deixar o goleiro sair", "hold", "dec", 0.78]]],
 ["Escanteio a favor: você sobe para cabecear.", [["Cabecear firme para o gol", "shot", "for", 0.2], ["Desviar no primeiro pau", "shot", "dec", 0.16], ["Escorar para o meio", "pass", "vis", 0.42], ["Atrapalhar o goleiro", "hold", "for", 0.8]]],
 ["O atacante rival recebe de costas, encostado em você.", [["Não deixar girar", "def", "mar", 0.54], ["Antecipar o passe", "def", "dec", 0.48], ["Dar o bote por trás (perigoso)", "def", "for", 0.4], ["Esperar a cobertura do volante", "hold", "dec", 0.82]]],
 ["Saída de bola pressionada: o atacante vem em cima de você.", [["Driblar o atacante", "dribble", "dri", 0.28], ["Tocar curto para o volante", "pass", "pas", 0.58], ["Chutão para frente", "hold", "for", 0.86], ["Devolver para o goleiro", "pass", "dec", 0.6]]],
 ["Linha de impedimento: o lançamento vai sair.", [["Subir a linha", "def", "dec", 0.5], ["Acompanhar o atacante", "def", "vel", 0.48], ["Recuar e cobrir", "hold", "dec", 0.8], ["Pressionar quem vai lançar", "def", "res", 0.46]]],
 ["Dois contra um: você é o último homem.", [["Retardar e esperar ajuda", "def", "dec", 0.52], ["Atacar quem tem a bola", "def", "mar", 0.46], ["Fechar a linha de passe", "def", "vel", 0.48], ["Falta tática (cartão certo)", "hold", "for", 0.76]]],
 ["Bola longa nas costas: você e o ponta deles correm juntos.", [["Ganhar na corrida", "def", "vel", 0.48], ["Afastar de carrinho", "def", "mar", 0.46], ["Proteger para o goleiro sair", "hold", "for", 0.8], ["Tocar de cabeça para o goleiro", "pass", "dec", 0.5]]],
 ["Você recebe livre no campo de defesa, o meio está congestionado.", [["Lançamento longo para o atacante", "pass", "vis", 0.42], ["Conduzir até o meio-campo", "dribble", "dri", 0.32], ["Tocar para o lateral", "pass", "pas", 0.6], ["Girar para o outro zagueiro", "hold", "dec", 0.88]]],
 ["Falta perigosa contra: o juiz manda formar a barreira.", [["Organizar a barreira", "def", "dec", 0.52], ["Pular na hora certa", "def", "for", 0.5], ["Marcar o rebote", "def", "mar", 0.5], ["Avisar o goleiro do canto", "hold", "dec", 0.82]]],
 ["O centroavante deles tenta o drible na entrada da área.", [["Esperar e tirar a bola", "def", "dec", 0.5], ["Dar o carrinho", "def", "mar", 0.44], ["Empurrar para fora", "def", "vel", 0.5], ["Manter a distância", "hold", "dec", 0.8]]],
 ["Bola parada ofensiva: falta na lateral, você na área.", [["Atacar a bola no primeiro pau", "shot", "for", 0.18], ["Fazer o bloqueio para o companheiro", "pass", "dec", 0.48], ["Cabecear para o meio", "pass", "vis", 0.42], ["Ficar de olho no contra-ataque", "hold", "dec", 0.86]]],
 ["Rebote na sua área, a bola sobra quicando.", [["Afastar de primeira", "def", "for", 0.56], ["Dominar e sair jogando", "dribble", "dri", 0.3], ["Tocar para o goleiro", "pass", "pas", 0.56], ["Proteger até o goleiro pegar", "hold", "for", 0.8]]],
 ["O lateral deles cruza rasteiro para trás.", [["Cortar o cruzamento", "def", "dec", 0.5], ["Marcar quem chega de trás", "def", "mar", 0.5], ["Bloquear com o corpo", "def", "for", 0.52], ["Fechar o primeiro pau", "hold", "dec", 0.8]]],
 ["Contra-ataque adversário pelo seu lado, o lateral ficou no ataque.", [["Sair na cobertura", "def", "vel", 0.48], ["Fazer a falta longe da área", "def", "for", 0.58], ["Fechar o meio e esperar", "hold", "dec", 0.8], ["Dar o bote no portador", "def", "mar", 0.46]]],
 ["Fim de jogo, seu time ganhando: o adversário lança tudo na área.", [["Ganhar pelo alto", "def", "for", 0.54], ["Afastar para a lateral", "def", "dec", 0.52], ["Marcar o centroavante colado", "def", "mar", 0.52], ["Segurar a bola no canto", "hold", "for", 0.82]]],
 ["Você tem espaço e o meio-campo pede a bola.", [["Passe vertical entre as linhas", "pass", "vis", 0.44], ["Tocar seguro para o volante", "pass", "pas", 0.62], ["Avançar com a bola", "dribble", "dri", 0.32], ["Girar a bola atrás", "hold", "dec", 0.88]]],
 ["Atacante veloz recebe aberto e parte para cima de você.", [["Acompanhar sem dar o bote", "def", "vel", 0.5], ["Dar o bote na hora certa", "def", "mar", 0.46], ["Empurrar para a linha de fundo", "def", "dec", 0.52], ["Fazer a falta", "hold", "for", 0.78]]],
 ["Escanteio contra, marcação individual no camisa 9.", [["Ganhar no corpo", "def", "for", 0.52], ["Antecipar o cabeceio", "def", "dec", 0.48], ["Marcar de frente", "def", "mar", 0.5], ["Fechar o primeiro pau", "hold", "dec", 0.8]]],
 ["Bola na área adversária, você ficou por lá depois do escanteio.", [["Bater de primeira", "shot", "fin", 0.16], ["Ajeitar de cabeça para o atacante", "pass", "vis", 0.44], ["Proteger e esperar", "hold", "for", 0.8], ["Voltar correndo para a defesa", "hold", "dec", 0.86]]],
],
}

NEW = {
 "flavor": [
  "O narrador lembra que você era gandula neste estádio quando criança.",
  "Bandeirões tremulam atrás do gol.", "Um sinalizador acende na arquibancada e o juiz para o jogo por um instante.",
  "O goleiro adversário reclama de uma luz de laser na arquibancada.", "O auxiliar levanta a bandeira e anula um lance.",
  "A câmera mostra a sua família na tribuna.", "O técnico adversário pede calma ao time.",
  "O capitão bate palmas e cobra intensidade.", "O vento muda a direção da bola nos lançamentos.",
  "O jogo fica truncado, muita disputa no meio-campo.", "O juiz para o jogo para atendimento médico.",
  "A torcida faz a ola na arquibancada.", "Olheiros de clubes europeus anotam algo na prancheta.",
  "O comentarista elogia a sua movimentação sem a bola.", "O banco de reservas se levanta num lance de perigo.",
  "A bola sai pela linha lateral e o jogo esfria por alguns segundos.", "Um torcedor invade o campo e é retirado pelos seguranças.",
  "O VAR revisa um lance e a torcida prende a respiração.", "Os dois times trocam passes sem objetivo.",
  "O gramado está pesado e o jogo fica mais lento.", "Um grito de 'olé' ecoa a cada passe do seu time.",
  "A transmissão mostra o placar de outro jogo que interessa na tabela.", "O preparador físico chama dois reservas para aquecer.",
  "Fotógrafos se posicionam atrás do gol esperando o lance.",
 ],
 "flavor_home": [
  "Mosaico gigante da torcida no começo do jogo.", "A bateria da organizada não para um segundo.",
  "Casa cheia: ingressos esgotados para este jogo.", "Os torcedores cantam o seu nome antes de cada escanteio.",
  "O estádio vira um caldeirão a cada ataque do seu time.",
 ],
 "flavor_away": [
  "Moedas são jogadas perto da bandeirinha de escanteio.", "A torcida adversária canta provocações a cada toque seu.",
  "O gramado do visitante é mais curto e a bola corre rápido.", "Um pequeno grupo de torcedores do seu time faz barulho no setor visitante.",
  "O vestiário visitante estava sem água quente: o time entrou irritado.",
 ],
 "chances_for": [
  "O goleiro adversário faz um milagre no chute de fora da área.", "A cabeçada do zagueiro do seu time passa rente ao travessão.",
  "Gol anulado! O auxiliar marca impedimento por centímetros.", "O chute desvia na zaga e sai em escanteio.",
  "Contra-ataque rápido, mas o último passe sai forte demais.", "O ponta tenta de cavadinha e a bola passa por cima.",
  "Bola na trave de novo! A torcida não acredita.", "O goleiro rival sai bem e abafa o atacante do seu time.",
 ],
 "chances_against": [
  "O goleiro do seu time salva com a ponta dos dedos.", "O atacante deles cabeceia sozinho, mas para fora.",
  "Gol deles anulado pelo VAR por impedimento.", "O zagueiro do seu time tira em cima da linha!",
  "Chute de longe deles, a bola passa assobiando perto da trave.", "Bola na trave do seu gol e a torcida suspira de alívio.",
  "O ponta adversário invade a área e chuta cruzado, para fora.", "O goleiro do seu time defende em dois tempos.",
 ],
 "social_good": [
  "Que jogador! Fica no clube pra sempre.", "Esse é o futuro da seleção.", "Melhor promessa da base dos últimos anos.",
  "Assisti duas vezes o lance. Absurdo.", "Camisa vendida! Já comprei a minha.", "Joga demais, que visão de jogo.",
 ],
 "social_bad": [
  "Sumiu no jogo de hoje.", "Precisa treinar mais finalização.", "Tá devendo, cadê aquele jogador?",
  "O técnico tem que sacar ele.", "Muita marra e pouco futebol hoje.", "Calma, jovem, ainda vai acertar.",
 ],
}

NEW_SPECIAL = {
 "penalty": [
  ["Pênalti no último minuto! O goleiro deles é especialista em defender pênaltis.", [["Bater rasteiro no canto", "shot", "fin", 0.6, "pen"], ["Esperar o goleiro cair", "shot", "dec", 0.58, "pen"], ["Bater no alto, com força", "shot", "for", 0.52, "pen"], ["Paradinha", "shot", "dri", 0.46, "pen"]]],
  ["O juiz marca pênalti depois de revisar no VAR. A bola é sua.", [["Bater forte no canto", "shot", "fin", 0.62, "pen"], ["Deslocar com calma", "shot", "dec", 0.6, "pen"], ["Cavadinha", "shot", "dri", 0.42, "pen"], ["Bater no meio", "shot", "for", 0.55, "pen"]]],
 ],
 "late_losing": [
  ["Último ataque e o goleiro de vocês sobe para a área. A bola chega até você.", [["Chutar de primeira", "shot", "fin", 0.18], ["Cruzar para o goleiro cabecear", "pass", "vis", 0.44], ["Driblar e tentar o chute", "dribble", "dri", 0.36], ["Tocar curto e manter a pressão", "pass", "pas", 0.52]]],
  ["A torcida empurra, o tempo acaba: você recebe na intermediária.", [["Bomba de longe", "shot", "for", 0.14], ["Lançamento na área", "pass", "vis", 0.44], ["Partir para cima", "dribble", "vel", 0.36], ["Tocar para o lado e insistir", "pass", "pas", 0.54]]],
 ],
 "late_winning": [
  ["Vocês ganham e o adversário pressiona com tudo. A bola sobra no seu pé.", [["Prender a bola no ataque", "hold", "for", 0.84], ["Contra-ataque para matar o jogo", "dribble", "vel", 0.36], ["Tocar e girar", "pass", "pas", 0.68], ["Chutão para longe", "hold", "dec", 0.86]]],
  ["Faltam dois minutos. O técnico pede para segurar o resultado.", [["Cair pela ponta e ganhar tempo", "hold", "dec", 0.86], ["Buscar o terceiro gol", "shot", "fin", 0.16], ["Tocar curto entre os zagueiros", "pass", "pas", 0.7], ["Cavar a falta", "hold", "for", 0.8]]],
 ],
 "rain": [
  ["A chuva aperta e a bola espirra de um jeito estranho na sua frente.", [["Chutar de primeira, rasteiro", "shot", "fin", 0.18], ["Dominar com segurança", "hold", "dec", 0.84], ["Tocar de primeira", "pass", "pas", 0.48], ["Arriscar o drible no molhado", "dribble", "dri", 0.28]]],
  ["Campo pesado: o passe do companheiro morre na metade do caminho.", [["Correr e chegar antes", "dribble", "vel", 0.34], ["Disputar no corpo", "hold", "for", 0.8], ["Lançar de primeira", "pass", "vis", 0.42], ["Chutar de longe aproveitando o quique", "shot", "fin", 0.14]]],
 ],
 "rival": [
  ["{rival} provoca você antes de uma cobrança de falta.", [["Responder com futebol: pedir a bola", "pass", "pas", 0.56], ["Ignorar e manter o foco", "hold", "dec", 0.86], ["Encarar no próximo lance", "dribble", "dri", 0.34], ["Discutir com ele (arriscado)", "def", "for", 0.42]]],
  ["Lance dividido com {rival}: a bola fica no meio de vocês dois.", [["Entrar firme", "def", "for", 0.5], ["Antecipar com inteligência", "def", "dec", 0.52], ["Tocar antes do choque", "pass", "pas", 0.56], ["Puxar para o drible", "dribble", "dri", 0.34]]],
 ],
}

NEW_LAST_PLAY = [
 ["Acréscimos estourando: a bola cai na sua frente dentro da área.", [["Chutar no canto", "shot", "fin", 0.3], ["Driblar o goleiro", "dribble", "dri", 0.32], ["Rolar para quem chega", "pass", "pas", 0.5], ["Proteger e sofrer o pênalti", "hold", "for", 0.78]]],
 ["Última falta do jogo, perto da área. O estádio em silêncio.", [["Bater direto no ângulo", "shot", "fin", 0.2], ["Cruzar para a cabeçada", "pass", "vis", 0.46], ["Jogada ensaiada", "pass", "pas", 0.52], ["Bater forte por baixo da barreira", "shot", "for", 0.18]]],
 ["Contra-ataque no último segundo, você de frente para o gol.", [["Bater cruzado", "shot", "fin", 0.32], ["Tocar por cobertura", "shot", "dri", 0.24], ["Esperar o companheiro", "pass", "pas", 0.52], ["Segurar no canto até o apito", "hold", "dec", 0.86]]],
 ["A última bola do jogo vem alta na área. É agora ou nunca.", [["Voleio", "shot", "fin", 0.2], ["Cabeceio firme", "shot", "for", 0.24], ["Escorar para o companheiro", "pass", "vis", 0.44], ["Dominar e girar", "dribble", "dri", 0.3]]],
]

def main():
    d = json.load(open(P, encoding="utf-8"))
    added = 0
    for pos, lst in NEW_DECISIONS.items():
        have = {x[0] for x in d["decisions"][pos]}
        for dec in lst:
            assert len(dec[1]) == 4 and all(len(o) == 4 for o in dec[1]), dec[0]
            if dec[0] not in have: d["decisions"][pos].append(dec); added += 1
    for k, lst in NEW.items():
        have = set(d[k])
        for t in lst:
            if t not in have: d[k].append(t); added += 1
    for k, lst in NEW_SPECIAL.items():
        have = {x[0] for x in d["special"][k]}
        for dec in lst:
            if dec[0] not in have: d["special"][k].append(dec); added += 1
    # "last_play" é uma lista de decisões (a original é uma só, no formato [texto, opções])
    lp = d["last_play"]
    if lp and isinstance(lp[0], str):
        d["last_play"] = [lp]   # vira lista de jogadas (o motor foi ajustado para sortear)
    have = {x[0] for x in d["last_play"]}
    for dec in NEW_LAST_PLAY:
        if dec[0] not in have: d["last_play"].append(dec); added += 1
    json.dump(d, open(P, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("acrescentados:", added)
    for pos in d["decisions"]: print(pos, len(d["decisions"][pos]))
    for k in ["flavor", "flavor_home", "flavor_away", "chances_for", "chances_against", "social_good", "social_bad", "last_play"]: print(k, len(d[k]))
    print({k: len(v) for k, v in d["special"].items()})

if __name__ == "__main__":
    main()
