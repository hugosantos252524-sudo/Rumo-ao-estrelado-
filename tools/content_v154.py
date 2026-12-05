#!/usr/bin/env python3
"""Rumo ao Estrelato v15.4 — coletivas por contexto, eventos da carreira e conversas novas.
Acrescenta sem duplicar (pode rodar de novo com segurança).

Coletiva (events.press_sets): cada conjunto tem `ctx` (todas as etiquetas precisam valer):
  pre | vitoria | empate | derrota   (momento)
  gol | rival | boato | ma_fase | lider   (situação; opcionais)
  q: pergunta ({n} = apelido, {opp} = adversário) · o: 4 respostas no formato da coletiva antiga.
"""
import json, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")

def A(t, fx, res): return {"t": t, "fx": fx, "res": res}

PRESS = [
 # ---------------- pré-jogo
 {"id": "pre_rotina", "ctx": ["pre"], "q": "\"{n}, como está a preparação para o próximo jogo?\"", "o": [
   A("\"Treinamos forte a semana inteira.\"", {"coach": 2, "conf": 1}, "O técnico gosta de ouvir isso."),
   A("\"Cada jogo é uma final para nós.\"", {"pop": 2, "mor": 1}, "A frase vira manchete no site do clube."),
   A("\"Prefiro falar dentro de campo.\"", {"conf": 2, "pop": -1}, "Os jornalistas anotam a resposta curta."),
   A("\"Vamos ver como o adversário vem.\"", {"coach": 1}, "Resposta segura, sem polêmica.")]},
 {"id": "pre_favorito", "ctx": ["pre"], "q": "\"Vocês entram como favoritos. Isso pesa?\"", "o": [
   A("\"Favoritismo não ganha jogo.\"", {"coach": 3, "rep": 1}, "Postura madura, elogiada pelos comentaristas."),
   A("\"Gosto de pressão, jogo melhor assim.\"", {"conf": 3, "pop": 1}, "A torcida adora a confiança."),
   A("\"Ninguém é favorito no futebol.\"", {"coach": 1, "mor": 1}, "Resposta de manual, mas correta."),
   A("\"Vamos golear.\"", {"pop": 3, "coach": -2, "conf": 1}, "A frase chega ao vestiário adversário. Vai ter troco.")]},
 {"id": "pre_titular", "ctx": ["pre"], "q": "\"Você acha que merece mais minutos em campo?\"", "o": [
   A("\"Quem decide é o treinador. Eu trabalho.\"", {"coach": 4}, "O técnico lê a entrevista e aprova."),
   A("\"Sim, estou pronto para jogar sempre.\"", {"conf": 3, "coach": -2}, "A resposta divide opiniões no clube."),
   A("\"Cada minuto em campo é uma chance.\"", {"coach": 2, "mor": 1}, "Equilibrado. Ninguém se incomoda."),
   A("\"Prefiro não comentar.\"", {"pop": -1}, "O silêncio levanta especulação.")]},
 {"id": "pre_torcida", "ctx": ["pre"], "q": "\"Que recado você manda para a torcida?\"", "o": [
   A("\"Lotem o estádio, a gente precisa de vocês!\"", {"pop": 3, "mor": 1}, "O clube compartilha o vídeo nas redes."),
   A("\"Vamos dar a vida em campo.\"", {"pop": 2, "coach": 1}, "Frase simples, que a torcida gosta."),
   A("\"Confiem no trabalho do grupo.\"", {"coach": 2}, "O técnico gosta da mensagem coletiva."),
   A("\"Quero ouvir meu nome no estádio.\"", {"pop": 2, "coach": -1, "conf": 1}, "Alguns acham vaidade. Outros, personalidade.")]},
 {"id": "pre_rival", "ctx": ["pre", "rival"], "q": "\"Semana de clássico. O seu rival disse que vai te anular. Responde?\"", "o": [
   A("\"Respondo em campo.\"", {"conf": 3, "pop": 2}, "A frase viraliza antes do jogo."),
   A("\"Respeito ele, mas vou jogar o meu jogo.\"", {"coach": 2, "rep": 1}, "Maturidade elogiada pela imprensa."),
   A("\"Ele fala demais.\"", {"pop": 4, "coach": -2}, "O clima esquenta para o clássico."),
   A("\"Não vou alimentar polêmica.\"", {"coach": 1}, "A pauta morre ali.")]},
 {"id": "pre_boato", "ctx": ["pre", "boato"], "q": "\"Há propostas por você. Você fica no clube?\"", "o": [
   A("\"Meu foco é o próximo jogo.\"", {"coach": 3}, "O clube agradece a postura."),
   A("\"Quem cuida disso é o meu empresário.\"", {"rep": 1}, "Resposta profissional."),
   A("\"Todo jogador sonha jogar na Europa.\"", {"pop": 2, "coach": -3}, "A torcida fica apreensiva."),
   A("\"Sou feliz aqui.\"", {"pop": 3, "mor": 1}, "A torcida faz faixa em sua homenagem.")]},
 {"id": "pre_lider", "ctx": ["pre", "lider"], "q": "\"Vocês lideram o campeonato. Já dá para pensar no título?\"", "o": [
   A("\"Ainda falta muito.\"", {"coach": 3}, "O técnico quer exatamente esse discurso."),
   A("\"Vamos ser campeões, sim.\"", {"pop": 3, "conf": 2, "coach": -1}, "A frase vira capa do jornal."),
   A("\"Jogo a jogo, como sempre.\"", {"coach": 2, "mor": 1}, "Clichê, mas o vestiário aprova."),
   A("\"Liderança é consequência do trabalho.\"", {"rep": 1, "coach": 1}, "Resposta elogiada.")]},
 {"id": "pre_ma_fase", "ctx": ["pre", "ma_fase"], "q": "\"Você vem de atuações abaixo do esperado. O que está acontecendo?\"", "o": [
   A("\"Fase passa. Estou treinando dobrado.\"", {"coach": 3, "conf": 1}, "Respostas assim recuperam a confiança do clube."),
   A("\"Não concordo com as críticas.\"", {"conf": 2, "pop": -2}, "A imprensa não gosta do tom."),
   A("\"Assumo a responsabilidade.\"", {"rep": 1, "coach": 2, "mor": -1}, "Maturidade reconhecida."),
   A("\"Preciso de mais confiança do técnico.\"", {"coach": -4, "conf": 1}, "O técnico não gosta nada da frase.")]},
 # ---------------- vitória
 {"id": "win_geral", "ctx": ["vitoria"], "q": "\"{n}, vitória importante. Como você avalia a sua atuação?\"", "o": [
   A("Elogiar o grupo e ser humilde.", {"coach": 3, "pop": 1, "mor": 1}, "A resposta é bem recebida pelo vestiário."),
   A("\"Fiz um bom jogo, mas posso mais.\"", {"coach": 2, "conf": 1}, "Ambição na medida certa."),
   A("\"Hoje eu decidi.\"", {"pop": 3, "coach": -2, "conf": 2}, "Os companheiros torcem o nariz."),
   A("Dedicar a vitória à família.", {"mor": 2, "pop": 1}, "Momento emocionante na coletiva.")]},
 {"id": "win_gol", "ctx": ["vitoria", "gol"], "q": "\"Você marcou hoje. Conta como foi o gol.\"", "o": [
   A("\"Foi treinado a semana inteira.\"", {"coach": 3, "rep": 1}, "O técnico sorri no fundo da sala."),
   A("\"Senti que ia entrar quando a bola saiu do pé.\"", {"conf": 2, "pop": 2}, "Os jornalistas adoram o detalhe."),
   A("\"O passe do companheiro foi perfeito.\"", {"coach": 2, "mor": 2}, "O vestiário inteiro aprova."),
   A("\"Gol é o que eu sei fazer.\"", {"pop": 3, "conf": 2, "coach": -1}, "Frase de artilheiro. Divide opiniões.")]},
 {"id": "win_virada", "ctx": ["vitoria"], "q": "\"O time sofreu, mas venceu. O que fez a diferença?\"", "o": [
   A("\"O espírito do grupo.\"", {"mor": 2, "coach": 2}, "Discurso de vestiário unido."),
   A("\"A torcida empurrou a gente.\"", {"pop": 3}, "A torcida se sente parte da vitória."),
   A("\"As mudanças do técnico.\"", {"coach": 4}, "O técnico agradece publicamente."),
   A("\"Precisamos melhorar muito ainda.\"", {"rep": 1, "mor": -1}, "Exigente, mas honesto.")]},
 {"id": "win_rival", "ctx": ["vitoria", "rival"], "q": "\"Vitória no clássico! Recado para o seu rival?\"", "o": [
   A("\"O placar falou por mim.\"", {"pop": 4, "conf": 2}, "A frase ecoa nas redes a noite inteira."),
   A("\"Respeito, ele é um grande jogador.\"", {"rep": 2, "coach": 1}, "Classe reconhecida até pela torcida rival."),
   A("\"Ele vai ter que me engolir.\"", {"pop": 5, "coach": -3, "rep": -1}, "Polêmica garantida até o próximo encontro."),
   A("\"O que importa são os três pontos.\"", {"coach": 2}, "Resposta segura.")]},
 {"id": "win_lider", "ctx": ["vitoria", "lider"], "q": "\"Mais uma vitória e a liderança segue. Já é favorito ao título?\"", "o": [
   A("\"Ninguém ganhou nada ainda.\"", {"coach": 3}, "Pés no chão."),
   A("\"Ninguém segura esse time.\"", {"pop": 3, "conf": 2, "coach": -1}, "A torcida canta a frase no próximo jogo."),
   A("\"O título se decide no fim.\"", {"coach": 2, "rep": 1}, "Discurso de quem já ganhou títulos."),
   A("\"Quero ser artilheiro também.\"", {"conf": 2, "coach": -2}, "Ambição individual em pauta.")]},
 {"id": "win_boato", "ctx": ["vitoria", "boato"], "q": "\"Grande jogo, com olheiros na tribuna. Foi uma vitrine?\"", "o": [
   A("\"Jogo pelo meu clube, não pela vitrine.\"", {"coach": 3, "pop": 2}, "A torcida aplaude a resposta."),
   A("\"Fico feliz se o meu trabalho chama atenção.\"", {"rep": 2}, "Profissional e sincero."),
   A("\"Quero jogar uma Copa do Mundo.\"", {"conf": 2, "pop": 1}, "Sonho declarado."),
   A("\"Não sabia dos olheiros.\"", {"pop": 1}, "Ninguém acredita, mas tudo bem.")]},
 # ---------------- empate
 {"id": "draw_geral", "ctx": ["empate"], "q": "\"Empate com gosto de quê?\"", "o": [
   A("\"Faltou caprichar no último passe.\"", {"coach": 2, "rep": 1}, "Análise precisa."),
   A("\"Ponto fora de casa é sempre bom.\"", {"coach": 1, "mor": 1}, "Discurso tranquilo."),
   A("\"Fomos melhores e merecíamos vencer.\"", {"conf": 2, "pop": 1}, "A torcida concorda."),
   A("Reclamar da arbitragem.", {"pop": 3, "coach": -3, "rep": -1}, "Rende manchete, mas incomoda o clube.")]},
 {"id": "draw_cansaco", "ctx": ["empate"], "q": "\"O time pareceu cansado. A sequência de jogos pesa?\"", "o": [
   A("\"Não é desculpa. Temos que render.\"", {"coach": 3}, "O técnico gosta do comprometimento."),
   A("\"Pesa, sim. Precisamos de descanso.\"", {"en": 5, "coach": -1}, "O departamento médico concorda."),
   A("\"Cansaço se vence com cabeça.\"", {"conf": 2, "mor": 1}, "Frase de líder."),
   A("\"Prefiro não comentar.\"", {"pop": -1}, "A imprensa nota o silêncio.")]},
 {"id": "draw_rival", "ctx": ["empate", "rival"], "q": "\"Empate no clássico. Você e seu rival se anularam?\"", "o": [
   A("\"Ninguém me anula.\"", {"pop": 3, "conf": 2, "coach": -1}, "Bravata repercute."),
   A("\"Foi um duelo bonito.\"", {"rep": 2}, "Elegante."),
   A("\"O próximo é nosso.\"", {"pop": 2, "mor": 1}, "A torcida já marca a data."),
   A("\"Faltou um pouco de mim hoje.\"", {"coach": 2, "conf": -1}, "Autocrítica rara.")]},
 # ---------------- derrota
 {"id": "loss_geral", "ctx": ["derrota"], "q": "\"{n}, derrota dura. O que faltou?\"", "o": [
   A("Assumir a responsabilidade.", {"coach": 2, "pop": 1}, "Os jornalistas valorizam sua maturidade."),
   A("\"Faltou intensidade a todos, inclusive eu.\"", {"coach": 3, "mor": -1}, "O vestiário respeita a franqueza."),
   A("Reclamar da arbitragem.", {"pop": 3, "coach": -3, "rep": -1}, "A declaração rende manchetes, mas incomoda o clube."),
   A("Falar pouco e sair.", {"pop": -1}, "A imprensa nota o silêncio.")]},
 {"id": "loss_cobranca", "ctx": ["derrota"], "q": "\"A torcida vaiou no fim. Vocês merecem a cobrança?\"", "o": [
   A("\"Merecemos. Vamos dar a resposta.\"", {"pop": 2, "coach": 2}, "A torcida aceita a autocrítica."),
   A("\"Vaia não ajuda ninguém.\"", {"pop": -3, "conf": 1}, "A frase pega muito mal."),
   A("\"Entendo, eles pagam ingresso.\"", {"pop": 2, "rep": 1}, "Respeito ao torcedor."),
   A("\"O grupo está unido.\"", {"mor": 1, "coach": 1}, "Discurso de vestiário.")]},
 {"id": "loss_ma_fase", "ctx": ["derrota", "ma_fase"], "q": "\"Mais uma atuação apagada. O seu lugar no time está ameaçado?\"", "o": [
   A("\"Vou recuperar o meu espaço treinando.\"", {"coach": 4, "conf": 1}, "A resposta convence o técnico."),
   A("\"Fase ruim acontece com todo mundo.\"", {"conf": 2, "pop": -1}, "Parte da imprensa acha pouco."),
   A("\"Estou jogando fora de posição.\"", {"coach": -4, "conf": 2}, "O técnico vê como recado. Vai cobrar."),
   A("Pedir desculpas à torcida.", {"pop": 3, "mor": -1}, "A torcida abraça o pedido.")]},
 {"id": "loss_rival", "ctx": ["derrota", "rival"], "q": "\"Derrota no clássico, e o seu rival brilhou. Como engolir?\"", "o": [
   A("\"Mérito dele. Vou dar a resposta.\"", {"rep": 2, "conf": 1}, "Atitude de campeão."),
   A("\"Ele teve sorte.\"", {"pop": 1, "rep": -2}, "Soa como dor de cotovelo."),
   A("\"Não vou falar dele.\"", {"coach": 1}, "Sem combustível para a polêmica."),
   A("\"O returno é meu.\"", {"conf": 3, "pop": 2}, "A frase é guardada pela imprensa para depois.")]},
 {"id": "loss_lider", "ctx": ["derrota", "lider"], "q": "\"Derrota na liderança. O título balança?\"", "o": [
   A("\"Seguimos na frente. Calma.\"", {"coach": 3, "mor": 1}, "Tranquilidade transmite confiança."),
   A("\"Acendeu o sinal amarelo.\"", {"coach": 2, "rep": 1}, "Honestidade elogiada."),
   A("\"Um tropeço não muda nada.\"", {"conf": 2}, "Confiança em alta."),
   A("\"Faltou vontade de alguns.\"", {"coach": -3, "mor": -2, "pop": 2}, "Racha no vestiário vira manchete.")]},
]

EVENTS = [
 {"id": "base_visita", "sp": "team", "nm": "Visita à base", "ex": "feliz", "cond": {"gm_gte": 30}, "t": "Os garotos da base pedem para tirar foto com você depois do treino.", "o": [
   A("Tirar foto e dar conselhos.", {"pop": 2, "mor": 2}, "Um dos meninos chora de emoção. Você lembra de quando era você."),
   A("Organizar um treino com eles.", {"coach": 2, "mor": 2, "en": -5}, "O diretor da base agradece pessoalmente."),
   A("Dizer que está com pressa.", {"pop": -1}, "Os garotos saem cabisbaixos.")]},
 {"id": "podcast", "sp": "press", "nm": "Convite para podcast", "ex": "surpreso", "cond": {"pop_gte": 30}, "t": "Um podcast famoso convida você para uma entrevista de duas horas.", "o": [
   A("Aceitar e falar da carreira.", {"pop": 4, "en": -5}, "O episódio passa de um milhão de visualizações."),
   A("Aceitar, mas evitar polêmicas.", {"pop": 2, "rep": 1}, "Entrevista leve e simpática."),
   A("Recusar para focar nos treinos.", {"coach": 2}, "O técnico gosta da prioridade.")]},
 {"id": "lesao_companheiro", "sp": "team", "nm": "Companheiro lesionado", "ex": "pensativo", "cond": {"gm_gte": 10}, "t": "Um companheiro sofre lesão grave e vai ficar meses fora.", "o": [
   A("Visitar ele no hospital.", {"mor": 1, "coach": 1}, "Ele agradece muito. O grupo fica mais unido."),
   A("Dedicar o próximo gol a ele.", {"pop": 2, "conf": 1}, "A torcida abraça a ideia."),
   A("Mandar só uma mensagem.", {}, "Ele responde com um emoji.")]},
 {"id": "patrocinio_chuteira", "sp": "agent", "nm": "Chuteira exclusiva", "ex": "confiante", "cond": {"rep_gte": 35}, "t": "Uma marca esportiva quer lançar uma chuteira com o seu nome.", "o": [
   {"t": "Aceitar o contrato.", "fx": {"pop": 3}, "money": 8000, "res": "Sua chuteira esgota em uma semana."},
   A("Pedir para a renda ir para um projeto social.", {"pop": 4, "rep": 2}, "A imprensa elogia o gesto."),
   A("Recusar: quer escolher a própria chuteira.", {"conf": 1}, "Você segue com a chuteira de sempre.")]},
 {"id": "treino_extra_madrugada", "sp": "coach", "nm": "Treino extra", "ex": "determinado", "cond": {"coach_lt": 70}, "t": "Você chega cedo e encontra o CT vazio. Dá para treinar sozinho.", "o": [
   A("Treinar finalização por uma hora.", {"coach": 3, "en": -8, "conf": 2}, "O preparador físico vê e conta para o técnico."),
   A("Fazer trabalho de prevenção.", {"en": 3, "coach": 1}, "Corpo agradece."),
   A("Voltar para casa e dormir mais.", {"en": 6}, "Descanso também é treino.")]},
 {"id": "arbitro_polemica", "sp": "press", "nm": "Polêmica com a arbitragem", "ex": "irritado", "cond": {"gm_gte": 15}, "t": "Um lance seu é anulado e a imprensa debate a semana inteira.", "o": [
   A("Deixar o assunto morrer.", {"coach": 2}, "Em três dias ninguém mais fala disso."),
   A("Postar o vídeo do lance nas redes.", {"pop": 3, "rep": -1}, "A federação não gosta."),
   A("Pedir para o clube se posicionar.", {"rep": 1}, "O clube publica uma nota oficial.")]},
 {"id": "mae_jogo", "sp": "family", "nm": "Família no estádio", "ex": "feliz", "cond": {"gm_gte": 5}, "t": "Sua família vem de longe para assistir ao próximo jogo.", "o": [
   A("Conseguir os melhores lugares.", {"mor": 3}, "Eles mandam fotos da arquibancada."),
   A("Levar todos ao vestiário depois.", {"mor": 4, "en": -3}, "Seu pai tira foto com o capitão."),
   A("Pedir para virem outro dia: precisa de foco.", {"conf": 1, "mor": -2}, "Eles entendem, mas ficam tristes.")]},
 {"id": "video_viral", "sp": "fans", "nm": "Vídeo viral", "ex": "surpreso", "cond": {"pop_gte": 20}, "t": "Um vídeo seu brincando no aquecimento viraliza.", "o": [
   A("Entrar na brincadeira e repostar.", {"pop": 4}, "Milhões de visualizações."),
   A("Pedir desculpas pela distração.", {"coach": 2, "pop": -1}, "O técnico nem tinha se importado."),
   A("Ignorar.", {"pop": 1}, "O vídeo segue rodando sozinho.")]},
 {"id": "capitao_conversa", "sp": "captain", "nm": "Conversa com o capitão", "ex": "pensativo", "cond": {"gm_gte": 20}, "t": "O capitão chama você para conversar sobre liderança no vestiário.", "o": [
   A("Ouvir e pedir conselhos.", {"mor": 2, "coach": 2}, "Ele divide histórias de 15 anos de carreira."),
   A("Dizer que quer ser capitão um dia.", {"conf": 3}, "Ele sorri: \"Então começa a falar mais.\""),
   A("Mudar de assunto.", {}, "Ele percebe e encerra a conversa.")]},
 {"id": "folga_praia", "sp": "npc", "nm": "Folga na praia", "ex": "feliz", "cond": {"money_gte": 3000}, "t": "Amigos convidam para um fim de semana na praia na folga.", "o": [
   {"t": "Ir e descansar de verdade.", "fx": {"mor": 4, "en": 6}, "money": -1500, "res": "Você volta renovado."},
   A("Ir, mas manter a dieta.", {"mor": 2, "en": 4}, "Equilíbrio perfeito."),
   A("Ficar e treinar.", {"coach": 2, "mor": -1}, "Os amigos mandam fotos do mar.")]},
 {"id": "rival_elogio", "sp": "rival", "nm": "Elogio do rival", "ex": "surpreso", "cond": {"rep_gte": 25}, "t": "Seu rival te elogia numa entrevista: \"É o melhor da nova geração.\"", "o": [
   A("Retribuir o elogio.", {"rep": 2, "pop": 1}, "A imprensa chama de \"rivalidade saudável\"."),
   A("Agradecer, mas provocar de leve.", {"pop": 3}, "Os torcedores adoram."),
   A("Não comentar.", {"conf": 1}, "Ninguém entende o silêncio.")]},
 {"id": "dieta", "sp": "coach", "nm": "Nutricionista do clube", "ex": "pensativo", "cond": {"gm_gte": 10}, "t": "A nutricionista sugere uma dieta nova para ganhar explosão.", "o": [
   A("Seguir à risca.", {"en": 4, "coach": 1, "mor": -1}, "Em duas semanas você sente a diferença."),
   A("Seguir só durante a semana.", {"en": 2}, "Metade do efeito, metade do sofrimento."),
   A("Dispensar: você come bem.", {"mor": 1}, "Ela anota algo na prancheta.")]},
 {"id": "convite_festa", "sp": "npc", "nm": "Festa de famoso", "ex": "surpreso", "cond": {"pop_gte": 40}, "t": "Um cantor famoso te convida para a festa de aniversário dele, na véspera de jogo.", "o": [
   A("Ir e voltar cedo.", {"pop": 2, "en": -6}, "Fotos com o cantor viralizam."),
   A("Mandar um vídeo de parabéns.", {"pop": 1}, "Ele mostra o vídeo no telão da festa."),
   A("Recusar: é véspera de jogo.", {"coach": 3}, "O técnico fica sabendo e gosta.")]},
 {"id": "torcedor_doente", "sp": "fans", "nm": "Pedido especial", "ex": "pensativo", "cond": {"pop_gte": 15}, "t": "A mãe de um torcedor que está internado pede um vídeo seu para ele.", "o": [
   A("Gravar o vídeo e visitar o hospital.", {"pop": 4, "mor": 3, "en": -3}, "A história emociona o país."),
   A("Gravar o vídeo.", {"pop": 2, "mor": 2}, "O menino assiste vinte vezes."),
   A("Mandar uma camisa autografada.", {"pop": 1}, "A camisa fica pendurada no quarto dele.")]},
 {"id": "clube_infancia", "sp": "family", "nm": "Clube de infância", "ex": "feliz", "cond": {"rep_gte": 30}, "t": "O clube do seu bairro, onde você começou, precisa reformar o campo.", "o": [
   {"t": "Pagar a reforma.", "fx": {"pop": 3, "mor": 3}, "money": -5000, "res": "O campo ganha o seu nome."},
   A("Fazer uma campanha nas redes.", {"pop": 2, "rep": 1}, "A meta é batida em dois dias."),
   A("Prometer ajudar depois.", {}, "Eles agradecem e esperam.")]},
 {"id": "tatica_nova", "sp": "coach", "nm": "Nova função tática", "ex": "pensativo", "cond": {"coach_gte": 40}, "t": "O técnico quer testar você numa função diferente no próximo jogo.", "o": [
   A("Aceitar o desafio.", {"coach": 4, "conf": -1}, "Ele gosta da disposição."),
   A("Pedir para estudar vídeos antes.", {"coach": 2, "conf": 1}, "Ele manda os vídeos na mesma hora."),
   A("Dizer que rende mais na sua posição.", {"conf": 2, "coach": -2}, "Ele aceita, mas fica de olho.")]},
 {"id": "selecao_rumor", "sp": "press", "nm": "Rumor de seleção", "ex": "surpreso", "cond": {"rep_gte": 40}, "t": "Um jornalista diz que o técnico da seleção esteve no seu último jogo.", "o": [
   A("Manter os pés no chão.", {"coach": 2, "conf": 1}, "Postura de quem sabe esperar."),
   A("Dizer que é o maior sonho da sua vida.", {"pop": 3, "conf": 2}, "A torcida faz campanha nas redes."),
   A("Pedir para não criarem expectativa.", {"mor": 1}, "A imprensa respeita.")]},
 {"id": "cartola", "sp": "agent", "nm": "Jogo de fantasia", "ex": "feliz", "cond": {"pop_gte": 25}, "t": "Você é o jogador mais escalado da rodada no jogo de fantasia do país.", "o": [
   A("Brincar nas redes: \"Pode escalar!\"", {"pop": 3, "conf": 1}, "Vira meme do bem."),
   A("Agradecer a confiança.", {"pop": 1}, "Simples e simpático."),
   A("Ignorar: pressão desnecessária.", {"conf": 1}, "Você foca no jogo.")]},
 {"id": "vestiario_musica", "sp": "team", "nm": "DJ do vestiário", "ex": "feliz", "cond": {"gm_gte": 8}, "t": "Os companheiros querem que você escolha as músicas do vestiário.", "o": [
   A("Aceitar e caprichar na playlist.", {"mor": 3}, "O vestiário vira festa antes do jogo."),
   A("Deixar o capitão escolher.", {"coach": 1}, "Ele coloca só música antiga. Todo mundo ri."),
   A("Pedir silêncio antes do jogo.", {"conf": 2, "mor": -1}, "Alguns estranham, outros respeitam.")]},
 {"id": "cansaco_mental", "sp": "family", "nm": "Cabeça cheia", "ex": "pensativo", "cond": {"gm_gte": 40}, "t": "A rotina de jogos, viagens e cobrança começa a pesar na sua cabeça.", "o": [
   A("Conversar com o psicólogo do clube.", {"mor": 4, "conf": 2}, "Uma conversa muda a sua semana."),
   A("Passar um dia com a família.", {"mor": 3, "en": 4}, "Desligar faz bem."),
   A("Guardar para si e seguir.", {"mor": -2, "conf": -1}, "O peso continua lá.")]},
]

TALKS = [
 {"id": "serie_juntos", "when": "dating", "t": "Bora maratonar aquela série hoje à noite?", "o": [
   {"t": "Topar e pedir uma pizza", "fx": {"mood": 4, "aff": 2}, "p": {"divertida": {"mood": 2}, "carinhosa": {"mood": 2}}, "r": "Vocês terminam três episódios abraçados no sofá."},
   {"t": "Só um episódio, amanhã tem treino", "fx": {"mood": 1, "trust": 1}, "p": {"esportista": {"mood": 3}, "festeira": {"mood": -2}}, "r": "Ela entende. \"Mas sábado é maratona.\""},
   {"t": "Propor sair para jantar em vez disso", "fx": {"mood": 3, "lvl": 1}, "p": {"vaidosa": {"mood": 3}, "timida": {"mood": -1}}, "r": "Ela se arruma em dez minutos."},
   {"t": "Dizer que está cansado demais", "fx": {"mood": -3}, "p": {"madura": {"mood": 2}}, "r": "\"Tudo bem... descansa.\""}]},
 {"id": "foto_casal", "when": "dating", "t": "Posso postar uma foto nossa? Ninguém sabe que a gente está junto ainda.", "o": [
   {"t": "Claro, posta!", "fx": {"mood": 5, "trust": 3, "aff": 2}, "p": {"vaidosa": {"mood": 3}, "romantica": {"mood": 3}, "timida": {"mood": -2}}, "r": "A foto ganha milhares de curtidas em minutos."},
   {"t": "Prefiro manter discreto por enquanto", "fx": {"trust": -1}, "p": {"independente": {"mood": 2}, "timida": {"mood": 3}, "vaidosa": {"mood": -4}}, "r": "\"Tá bom... mas um dia eu posto.\""},
   {"t": "Vamos postar juntos, um vídeo", "fx": {"mood": 4, "lvl": 1}, "p": {"divertida": {"mood": 3}, "artistica": {"mood": 3}}, "r": "O vídeo fica lindo e divertido."},
   {"t": "Mudar de assunto", "fx": {"mood": -4, "trust": -3, "jealous": 3}, "r": "Ela percebe o desvio. Silêncio no chat."}]},
 {"id": "trabalho_dela", "when": "dating", "t": "Tive um dia horrível no trabalho hoje...", "o": [
   {"t": "Ligar e ouvir com calma", "fx": {"mood": 5, "trust": 3}, "p": {"carinhosa": {"mood": 2}, "intelectual": {"mood": 2}}, "r": "Vocês conversam por uma hora. Ela termina rindo."},
   {"t": "Mandar entregar o doce preferido dela", "fx": {"mood": 4, "aff": 2}, "p": {"romantica": {"mood": 3}}, "r": "\"Como você sabia?!\""},
   {"t": "Dar conselhos práticos", "fx": {"mood": 2, "trust": 2}, "p": {"madura": {"mood": 3}, "competitiva": {"mood": 2}, "carinhosa": {"mood": -1}}, "r": "Ela agradece. \"Vou tentar amanhã.\""},
   {"t": "\"O meu também foi puxado\"", "fx": {"mood": -3}, "r": "\"Não é uma competição...\""}]},
 {"id": "viagem_sonho", "when": "dating", "min": 50, "t": "Se a gente pudesse viajar para qualquer lugar nas férias, para onde iria?", "o": [
   {"t": "Paris, clichê romântico", "fx": {"mood": 4, "aff": 2}, "p": {"romantica": {"mood": 4}, "artistica": {"mood": 2}}, "r": "Ela já manda fotos de cafés franceses."},
   {"t": "Uma praia deserta", "fx": {"mood": 3, "lvl": 1}, "p": {"timida": {"mood": 3}, "festeira": {"mood": -2}}, "r": "\"Só nós dois e o mar.\""},
   {"t": "Ver um jogo da Copa juntos", "fx": {"mood": 2}, "p": {"esportista": {"mood": 4}, "vaidosa": {"mood": -2}}, "r": "Ela ri: \"Nem nas férias você para.\""},
   {"t": "Visitar a família dela", "fx": {"mood": 4, "trust": 3}, "p": {"familia": {"mood": 4}}, "r": "Ela fica emocionada com a lembrança."}]},
 {"id": "amigos_dela", "when": "dating", "min": 40, "t": "Meus amigos querem te conhecer. Sábado vai ter churrasco.", "o": [
   {"t": "Ir e ser simpático com todos", "fx": {"mood": 5, "trust": 3, "lvl": 1}, "p": {"festeira": {"mood": 3}, "divertida": {"mood": 2}}, "r": "Os amigos dela viram seus fãs."},
   {"t": "Ir, mas sair cedo (jogo domingo)", "fx": {"mood": 2, "trust": 1}, "p": {"esportista": {"mood": 2}}, "r": "Ela entende o compromisso."},
   {"t": "Pedir para remarcar", "fx": {"mood": -2}, "p": {"madura": {"mood": 1}}, "r": "\"Eles vão achar que você é metido.\""},
   {"t": "Levar um presente para o anfitrião", "fx": {"mood": 4, "aff": 2}, "p": {"carinhosa": {"mood": 2}, "vaidosa": {"mood": 2}}, "r": "Gesto lembrado por meses."}]},
 {"id": "casados_rotina", "when": "married", "t": "A gente quase não se vê com essa agenda de jogos...", "o": [
   {"t": "Reservar todo domingo para vocês", "fx": {"mood": 5, "trust": 3}, "p": {"familia": {"mood": 3}, "romantica": {"mood": 2}}, "r": "Domingo vira o dia sagrado da casa."},
   {"t": "Levar ela na próxima viagem do time", "fx": {"mood": 4, "aff": 2}, "p": {"independente": {"mood": 2}}, "r": "Ela adora conhecer a cidade."},
   {"t": "Explicar que é a fase da carreira", "fx": {"mood": 1, "trust": 1}, "p": {"madura": {"mood": 3}, "carinhosa": {"mood": -2}}, "r": "\"Eu sei... só sinto falta.\""},
   {"t": "Prometer e esquecer", "fx": {"mood": -5, "trust": -4}, "r": "Ela lembra da promessa no mês seguinte."}]},
 {"id": "casados_casa", "when": "married", "t": "Que tal a gente reformar a sala? Eu tenho umas ideias.", "o": [
   {"t": "Deixar ela decidir tudo", "fx": {"mood": 4, "trust": 2}, "p": {"artistica": {"mood": 4}, "independente": {"mood": 3}}, "r": "A sala fica linda."},
   {"t": "Escolher juntos no fim de semana", "fx": {"mood": 3, "aff": 2}, "p": {"familia": {"mood": 2}, "carinhosa": {"mood": 2}}, "r": "Vocês discutem cores e riem muito."},
   {"t": "Dizer que gosta da sala como está", "fx": {"mood": -2}, "p": {"madura": {"mood": 1}}, "r": "\"Você nunca quer mudar nada.\""},
   {"t": "Contratar um decorador famoso", "fx": {"mood": 3}, "p": {"vaidosa": {"mood": 4}, "timida": {"mood": -1}}, "r": "A revista pede para fotografar a casa."}]},
 {"id": "casados_aniversario", "when": "married", "min": 60, "t": "Você lembra que dia é sexta-feira?", "o": [
   {"t": "\"Nosso aniversário de casamento. Já reservei o jantar.\"", "fx": {"mood": 6, "trust": 4, "aff": 3}, "p": {"romantica": {"mood": 3}}, "r": "Ela manda um áudio emocionada."},
   {"t": "\"Claro! Tem surpresa.\" (e correr para planejar)", "fx": {"mood": 3, "trust": 1}, "r": "Você consegue organizar a tempo. Por pouco."},
   {"t": "\"Dia de treino?\"", "fx": {"mood": -6, "trust": -4}, "p": {"esportista": {"mood": 1}}, "r": "Silêncio absoluto do outro lado."},
   {"t": "Mandar flores no trabalho dela", "fx": {"mood": 5, "aff": 2}, "p": {"vaidosa": {"mood": 2}, "timida": {"mood": -1}}, "r": "As colegas dela ficam encantadas."}]},
 {"id": "vitoria_comemorar", "when": "after_win", "t": "VOCÊ FOI DEMAIS HOJE! Vamos comemorar?", "o": [
   {"t": "Jantar só vocês dois", "fx": {"mood": 5, "aff": 2}, "p": {"romantica": {"mood": 3}}, "r": "Noite perfeita."},
   {"t": "Chamar os amigos para casa", "fx": {"mood": 3, "lvl": 1}, "p": {"festeira": {"mood": 4}, "timida": {"mood": -2}}, "r": "A casa fica cheia de alegria."},
   {"t": "Descansar: o corpo pede", "fx": {"mood": 1}, "p": {"esportista": {"mood": 3}, "festeira": {"mood": -3}}, "r": "Ela faz um chá e vocês assistem aos melhores momentos."},
   {"t": "Agradecer o apoio dela na arquibancada", "fx": {"mood": 4, "trust": 3}, "p": {"carinhosa": {"mood": 3}}, "r": "\"Eu gritei tanto que perdi a voz.\""}]},
 {"id": "derrota_apoio", "when": "after_loss", "t": "Vi o jogo. Quer conversar ou prefere ficar quieto?", "o": [
   {"t": "Desabafar com ela", "fx": {"mood": 3, "trust": 4}, "p": {"carinhosa": {"mood": 3}, "madura": {"mood": 2}}, "r": "Ela escuta tudo sem interromper."},
   {"t": "Pedir só um abraço", "fx": {"mood": 4, "aff": 3}, "p": {"romantica": {"mood": 2}}, "r": "O abraço resolve mais que qualquer palavra."},
   {"t": "Ficar quieto o resto da noite", "fx": {"mood": -1, "trust": 1}, "p": {"independente": {"mood": 2}, "carinhosa": {"mood": -2}}, "r": "Ela respeita o seu tempo."},
   {"t": "Descontar o mau humor nela", "fx": {"mood": -6, "trust": -4}, "r": "Ela vai dormir sem dizer boa noite."}]},
 {"id": "conhecer_4", "when": "contact", "t": "Oi! Vi que você curtiu minha foto... 😄 Tudo bem?", "o": [
   {"t": "Puxar conversa sobre a foto", "fx": {"mood": 3, "lvl": 2}, "p": {"vaidosa": {"mood": 3}, "artistica": {"mood": 2}}, "r": "Vocês conversam até tarde."},
   {"t": "Mandar um elogio direto", "fx": {"mood": 2, "lvl": 1}, "p": {"romantica": {"mood": 2}, "independente": {"mood": -2}}, "r": "\"Hahaha, direto ao ponto.\""},
   {"t": "Fazer uma piada", "fx": {"mood": 3, "lvl": 1}, "p": {"divertida": {"mood": 4}, "madura": {"mood": -1}}, "r": "Ela manda muitos risos."},
   {"t": "Responder só \"tudo\"", "fx": {"mood": -2}, "r": "A conversa morre ali."}]},
 {"id": "conhecer_5", "when": "contact", "t": "Você vai jogar no fim de semana? Meu irmão é seu fã.", "o": [
   {"t": "Mandar ingressos para os dois", "fx": {"mood": 4, "lvl": 2, "trust": 2}, "p": {"familia": {"mood": 4}}, "r": "Ela manda foto dos dois na arquibancada."},
   {"t": "Prometer um autógrafo para ele", "fx": {"mood": 3, "lvl": 1}, "p": {"carinhosa": {"mood": 2}}, "r": "\"Ele vai surtar!\""},
   {"t": "\"Só ele é meu fã?\"", "fx": {"mood": 2, "lvl": 1}, "p": {"divertida": {"mood": 3}, "timida": {"mood": -2}}, "r": "Ela manda um emoji envergonhado."},
   {"t": "\"Vou sim.\"", "fx": {"mood": -1}, "r": "Ela esperava um pouco mais de conversa."}]},
]
# (emojis evitados nos textos visíveis do jogo: a fonte não tem emoji)
for t in TALKS:
    t["t"] = t["t"].replace(" 😄", "")

def main():
    ev = json.load(open(os.path.join(ROOT, "events", "events.json"), encoding="utf-8"))
    ps = ev.setdefault("press_sets", [])
    have = {x["id"] for x in ps}
    n = 0
    for p in PRESS:
        assert len(p["o"]) == 4, p["id"]
        if p["id"] not in have: ps.append(p); n += 1
    have = {x["id"] for x in ev["random"]}
    for e in EVENTS:
        if e["id"] not in have: ev["random"].append(e); n += 1
    json.dump(ev, open(os.path.join(ROOT, "events", "events.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    tk = json.load(open(os.path.join(ROOT, "life", "talks.json"), encoding="utf-8"))
    have = {x["id"] for x in tk["talks"]}
    for t in TALKS:
        if t["id"] not in have: tk["talks"].append(t); n += 1
    json.dump(tk, open(os.path.join(ROOT, "life", "talks.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("acrescentados:", n, "| coletivas:", len(ps), "| eventos:", len(ev["random"]), "| conversas:", len(tk["talks"]))

if __name__ == "__main__":
    main()
