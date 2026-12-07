"""v21.5: acrescenta 8 histórias com ramos (24 eventos) em data/events/events.json.
Cada história: um começo com 3 escolhas; a escolha marca a carreira (flag) e decide qual
capítulo aparece depois. O capítulo final fecha a história (flag *_fim). Rodar de novo
substitui as histórias (ids com prefixo "h215_")."""
import json, sys

def ev(i, sp, nm, ex, cond, t, opts):
    return {"id": "h215_" + i, "sp": sp, "nm": nm, "ex": ex, "cond": cond, "t": t, "o": opts}

def o(t, res, fx=None, **kw):
    d = {"t": t, "fx": fx or {}, "res": res}
    d.update(kw)
    return d

def start(key, branches):
    c = {"noflag:%s_fim" % key: 1}
    for b in branches: c["noflag:" + b] = 1
    return c

def step(key, flag):
    return {"flag:" + flag: 1, "noflag:%s_fim" % key: 1}

def fim(key, flag):
    return {"flag": key + "_fim", "unflag": flag}

E = []
# 1. companheiro lesionado
k = "beto"; br = ["beto_amigo", "beto_rival"]
E.append(ev("beto1", "team", "Companheiro lesionado", "pensativo", dict(start(k, br + ["beto_fim"]), gm_gte=3),
    "Beto, seu companheiro de posição, rompeu o ligamento do tornozelo no treino. Ele vai ficar semanas fora e está abatido no vestiário.",
    [o("Visitar o Beto na fisioterapia e levar um lanche.", "Ele dá risada pela primeira vez no dia. \"Volto logo, e você segura a vaga por nós dois.\"", {"mor": 2}, life={"team": 5}, flag="beto_amigo"),
     o("Focar em aproveitar a chance de titular.", "Você treina dobrado. O treinador repara; o grupo também repara que você nem perguntou do Beto.", {"coach": 3}, life={"team": -3}, flag="beto_rival"),
     o("Mandar uma mensagem rápida e seguir a rotina.", "Ele responde com um joinha. A vida segue.", {}, flag="beto_fim")]))
E.append(ev("beto2a", "team", "A volta do Beto", "feliz", step(k, "beto_amigo"),
    "Beto voltou a treinar. Depois do treino ele te chama: \"Fica mais meia hora? Quero te mostrar como eu bato cruzado.\"",
    [o("Ficar e treinar finalização com ele.", "Meia hora vira uma hora. No fim, você acerta o canto cinco vezes seguidas.", {"en": -6, "mor": 2}, attr={"fin": 1}, life={"team": 3}, **fim(k, "beto_amigo")),
     o("Agradecer e ir descansar.", "\"Fica para a próxima\", ele diz, sem se importar.", {"en": 4}, **fim(k, "beto_amigo"))]))
E.append(ev("beto2b", "team", "Clima frio no vestiário", "irritado", step(k, "beto_rival"),
    "Beto voltou e mal te cumprimenta. No vestiário, comentam que você \"comemorou\" a lesão dele.",
    [o("Chamar o Beto para conversar a sós.", "A conversa é dura, mas termina num aperto de mão.", {"mor": 2}, life={"team": 4, "captain": 2}, **fim(k, "beto_rival")),
     o("Responder dentro de campo, nos treinos.", "Você joga duro. A vaga continua sua, mas o clima não melhora.", {"conf": 3}, life={"team": -2}, **fim(k, "beto_rival")),
     o("Reclamar com o treinador.", "Ele não gosta de fofoca de vestiário e deixa isso claro.", {"coach": -3}, life={"team": -5}, **fim(k, "beto_rival"))]))
# 2. documentário
k = "doc"; br = ["doc_on", "doc_treino"]
E.append(ev("doc1", "agent", "Proposta de documentário", "surpreso", dict(start(k, br), pop_gte=30),
    "Uma produtora quer acompanhar sua rotina por um mês para uma série sobre jovens jogadores. Seu empresário acha uma boa vitrine.",
    [o("Aceitar tudo: casa, família e clube.", "As câmeras chegam na segunda-feira, às seis da manhã.", {"pop": 4}, money=3000, flag="doc_on"),
     o("Só treinos e jogos, sem a vida pessoal.", "A produtora aceita, meio a contragosto.", {"pop": 2}, money=1200, flag="doc_treino"),
     o("Recusar: o foco é o futebol.", "Seu empresário suspira, mas respeita.", {"mor": 1}, life={"agent": -2}, flag="doc_fim")]))
E.append(ev("doc2a", "press", "A cena da discussão", "pensativo", step(k, "doc_on"),
    "A equipe filmou uma discussão sua com a família na cozinha. A diretora diz que é \"o melhor momento da série\".",
    [o("Pedir para cortar a cena.", "Ela corta, contrariada. Em casa, todos agradecem.", {"pop": -1}, life={"family": 4}, **fim(k, "doc_on")),
     o("Deixar a cena ir ao ar.", "O episódio bomba nas redes. Em casa, o clima pesa por dias.", {"pop": 8}, life={"family": -6, "stress": 8}, **fim(k, "doc_on"))]))
E.append(ev("doc2b", "fans", "Treino extra viraliza", "feliz", step(k, "doc_treino"),
    "Um trecho da série mostra você treinando sozinho debaixo de chuva. O vídeo passou de um milhão de visualizações.",
    [o("Agradecer nas redes.", "A mensagem simples rende ainda mais carinho da torcida.", {"pop": 5, "mor": 2}, **fim(k, "doc_treino")),
     o("Fazer uma aula aberta para crianças do bairro.", "Cinquenta crianças aparecem. Você sai exausto e feliz.", {"rep": 4, "en": -8}, life={"happy": 6}, **fim(k, "doc_treino"))]))
# 3. torcedor mirim
k = "kid"; br = ["kid_promessa", "kid_visita"]
E.append(ev("kid1", "fans", "Pedido de um torcedor mirim", "pensativo", dict(start(k, br), pop_gte=15),
    "A mãe de um menino de 9 anos internado escreve: ele é seu fã e pergunta se você pode mandar um recado.",
    [o("Gravar um vídeo prometendo um gol para ele.", "O vídeo chega no hospital. A mãe manda uma foto dele sorrindo.", {"conf": 2, "mor": 2}, flag="kid_promessa"),
     o("Ir visitar o menino no hospital.", "Você passa a tarde no hospital e sai de lá diferente.", {"en": -5, "pop": 3}, life={"happy": 8}, flag="kid_visita"),
     o("Mandar uma camisa autografada.", "Ele dorme abraçado com a camisa, conta a mãe.", {"pop": 1}, flag="kid_fim")]))
E.append(ev("kid2a", "fans", "A promessa do gol", "determinado", step(k, "kid_promessa"),
    "A mãe do menino escreve de novo: ele assistiu todos os seus jogos no hospital e ainda espera o gol prometido.",
    [o("Ir até o hospital levar a chuteira do último jogo.", "Gol ou não, ele grita seu nome pelo corredor.", {"pop": 4, "en": -4}, life={"happy": 10}, **fim(k, "kid_promessa")),
     o("Prometer publicamente dedicar o próximo gol.", "A torcida abraça a causa e canta o nome do menino na arquibancada.", {"pop": 6, "conf": 3}, **fim(k, "kid_promessa"))]))
E.append(ev("kid2b", "fans", "Faixa na arquibancada", "feliz", step(k, "kid_visita"),
    "O menino teve alta e foi ao estádio com uma faixa: \"Obrigado por me visitar\". As câmeras da TV mostram.",
    [o("Comemorar com ele no alambrado depois do jogo.", "A foto de vocês dois vira capa do site do clube.", {"pop": 5, "mor": 5}, **fim(k, "kid_visita")),
     o("Levar ele ao vestiário para conhecer o elenco.", "Os companheiros fazem festa. Até o treinador sorri.", {"mor": 3}, life={"team": 3, "happy": 8}, **fim(k, "kid_visita"))]))
# 4. o veterano
k = "vet"; br = ["vet_treino", "vet_depois"]
E.append(ev("vet1", "captain", "Convite do veterano", "determinado", dict(start(k, br), gm_gte=2),
    "O jogador mais velho do elenco te chama: \"Treino às seis da manhã, antes de todo mundo. Quer aprender ou não?\"",
    [o("Topar na hora.", "Às 5h50 ele já está no campo, esperando.", {"en": -4, "coach": 1}, life={"captain": 4}, flag="vet_treino"),
     o("Pedir para começar depois da sequência de jogos.", "\"O tempo passa rápido, garoto\", ele avisa.", {}, life={"captain": 1}, flag="vet_depois"),
     o("Agradecer e recusar.", "Ele dá de ombros e volta para o vestiário.", {"en": 2}, life={"captain": -2}, flag="vet_fim")]))
E.append(ev("vet2a", "captain", "A lição do veterano", "confiante", step(k, "vet_treino"),
    "Depois de semanas de madrugada, o veterano diz que é hora de escolher uma coisa para dominar de verdade.",
    [o("Finalização: bater cruzado sem olhar para o gol.", "Ele te faz chutar até as pernas tremerem.", {"en": -5}, attr={"fin": 1}, **fim(k, "vet_treino")),
     o("Posicionamento: chegar antes da bola.", "\"Quem pensa primeiro corre menos\", ele repete.", {"en": -3}, attr={"dec": 1}, **fim(k, "vet_treino")),
     o("Visão de jogo: levantar a cabeça.", "Ele cobre seus olhos e manda você descrever o campo.", {"en": -3}, attr={"vis": 1}, **fim(k, "vet_treino"))]))
E.append(ev("vet2b", "captain", "A despedida do veterano", "pensativo", step(k, "vet_depois"),
    "O veterano anuncia que vai pendurar as chuteiras no fim do mês. Ele te procura: \"E aquele treino, ficou para quando?\"",
    [o("Pedir desculpas e treinar com ele na última semana.", "Uma semana basta para ele te passar o que sabe.", {"mor": 3, "en": -4}, attr={"dec": 1}, life={"captain": 3}, **fim(k, "vet_depois")),
     o("Organizar uma homenagem com o elenco.", "O vestiário inteiro aplaude. Ele chora e finge que é suor.", {"mor": 4}, life={"team": 5, "captain": 5}, **fim(k, "vet_depois"))]))
# 5. bar do amigo
k = "bar"; br = ["bar_inv", "bar_emp"]
E.append(ev("bar1", "npc", "O bar do amigo", "surpreso", dict(start(k, br), money_gte=5000),
    "Seu amigo de infância quer abrir uma lanchonete perto do estádio e pede ajuda para começar.",
    [o("Virar sócio e investir.", "Vocês assinam o contrato num guardanapo e depois no cartório.", {"mor": 2}, money=-3000, flag="bar_inv"),
     o("Emprestar uma parte.", "Ele promete devolver com juros.", {}, money=-1000, flag="bar_emp"),
     o("Recusar com sinceridade.", "Ele entende, mas fica um silêncio estranho.", {"mor": -1}, flag="bar_fim")]))
E.append(ev("bar2a", "npc", "Casa cheia", "feliz", step(k, "bar_inv"),
    "A lanchonete lota em dia de jogo. Seu amigo quer fazer uma noite de inauguração oficial com você.",
    [o("Ir à inauguração e tirar fotos com a torcida.", "A fila dá a volta no quarteirão.", {"pop": 3}, money=4000, life={"happy": 6}, **fim(k, "bar_inv")),
     o("Pegar sua parte e ficar em casa descansando.", "Seu amigo manda a sua parte e uma foto da casa cheia.", {"en": 4}, money=4000, **fim(k, "bar_inv"))]))
E.append(ev("bar2b", "npc", "Dívida paga", "feliz", step(k, "bar_emp"),
    "Seu amigo aparece com um envelope: o empréstimo e mais um pouco. \"Sem você eu não teria começado.\"",
    [o("Aceitar com os juros.", "Negócio é negócio, e amizade também.", {"mor": 2}, money=1300, **fim(k, "bar_emp")),
     o("Aceitar só o empréstimo, sem juros.", "Ele insiste, você insiste mais. Ele te abraça.", {"mor": 3}, money=1000, life={"happy": 4}, **fim(k, "bar_emp"))]))
# 6. provocação do rival
k = "prov"; br = ["prov_campo", "prov_rede"]
E.append(ev("prov1", "rival", "Provocação nas redes", "irritado", start(k, br) | {"rv": 1},
    "{rival} publicou um vídeo imitando sua comemoração, com a legenda \"aproveita enquanto dura\".",
    [o("Responder só dentro de campo.", "Você salva o vídeo na galeria. Para lembrar.", {"conf": 2}, flag="prov_campo"),
     o("Responder com outro vídeo, rindo.", "A internet adora. A diretoria, nem tanto.", {"pop": 3}, life={"rival_heat": 10}, flag="prov_rede"),
     o("Ignorar.", "O vídeo some da timeline em dois dias.", {"mor": 1}, flag="prov_fim")]))
E.append(ev("prov2a", "press", "O clássico se aproxima", "determinado", step(k, "prov_campo"),
    "Na coletiva antes do confronto, um repórter mostra o vídeo de {rival} e pergunta se você viu.",
    [o("\"Vi. Domingo a gente conversa no campo.\"", "A frase vira manchete. O clássico ganha mais um capítulo.", {"conf": 4, "pop": 3}, life={"rival_heat": 5}, **fim(k, "prov_campo")),
     o("\"Respeito ele. O foco é o meu time.\"", "Os jornalistas elogiam a maturidade.", {"rep": 3, "coach": 2}, **fim(k, "prov_campo"))]))
E.append(ev("prov2b", "coach", "Advertência da diretoria", "irritado", step(k, "prov_rede"),
    "A diretoria recebeu reclamação da federação pela troca de provocações. O treinador te chama.",
    [o("Pedir desculpas publicamente.", "A poeira baixa. {rival} fica sem resposta.", {"rep": 3, "coach": 2}, life={"rival_heat": -10}, **fim(k, "prov_rede")),
     o("Dizer que foi só brincadeira e manter.", "A torcida ama, o treinador não.", {"pop": 5, "coach": -4}, life={"rival_heat": 10}, **fim(k, "prov_rede"))]))
# 7. escola do bairro
k = "esc"; br = ["esc_sim", "esc_video"]
E.append(ev("esc1", "family", "Convite da antiga escola", "feliz", dict(start(k, br), rep_gte=10),
    "Sua antiga escola quer que você fale com os alunos sobre sonho, estudo e futebol.",
    [o("Ir pessoalmente.", "A diretora chora quando você entra no pátio.", {"mor": 3}, life={"happy": 5, "family": 2}, flag="esc_sim"),
     o("Mandar um vídeo.", "O vídeo passa no telão da quadra.", {"pop": 1}, flag="esc_video"),
     o("Recusar por causa da agenda.", "Eles entendem. Fica para outro ano.", {}, flag="esc_fim")]))
E.append(ev("esc2a", "npc", "O aluno tímido", "pensativo", step(k, "esc_sim"),
    "No fim da palestra, um menino tímido pergunta, quase sem voz, se alguém como ele pode virar jogador.",
    [o("Dar a ele sua chuteira de jogo.", "Ele sai segurando a chuteira como um troféu.", {"pop": 3}, money=-300, life={"happy": 8}, **fim(k, "esc_sim")),
     o("Indicar o menino para a peneira da base.", "Seu empresário anota o nome dele.", {"rep": 2}, life={"agent": 2, "happy": 5}, **fim(k, "esc_sim"))]))
E.append(ev("esc2b", "family", "A quadra com seu nome", "surpreso", step(k, "esc_video"),
    "A escola quer reformar a quadra e dar o seu nome a ela. Pedem ajuda para a reforma.",
    [o("Pagar a reforma.", "Na inauguração, a quadra nova brilha.", {"rep": 4, "pop": 3}, money=-2500, life={"family": 4}, **fim(k, "esc_video")),
     o("Fazer uma campanha com a torcida.", "Em uma semana, a torcida junta o dinheiro.", {"pop": 4}, **fim(k, "esc_video"))]))
# 8. dieta
k = "die"; br = ["die_sim", "die_meio"]
E.append(ev("die1", "coach", "Plano da nutricionista", "determinado", dict(start(k, br), gm_gte=5),
    "A nutricionista do clube monta um plano rígido para você: sem doce, sem refrigerante e cinco refeições por dia.",
    [o("Seguir à risca.", "A primeira semana é a mais difícil da sua vida.", {"coach": 2, "mor": -1}, flag="die_sim"),
     o("Seguir durante a semana e relaxar no domingo.", "Ela acha razoável.", {}, flag="die_meio"),
     o("Ignorar o plano.", "Ela anota alguma coisa na prancheta.", {"coach": -2}, flag="die_fim")]))
E.append(ev("die2a", "coach", "Mais leve em campo", "confiante", step(k, "die_sim"),
    "Duas semanas depois, os testes físicos mostram você mais rápido. A nutricionista pergunta se quer manter.",
    [o("Manter o plano.", "Você corre como nunca e sente falta de brigadeiro.", {"en": 6}, attr={"vel": 1}, life={"happy": -3}, **fim(k, "die_sim")),
     o("Afrouxar um pouco.", "Você mantém o ganho e recupera o bom humor.", {"en": 3}, life={"happy": 5}, **fim(k, "die_sim"))]))
E.append(ev("die2b", "coach", "Resultado dos exames", "pensativo", step(k, "die_meio"),
    "Os exames vieram bons, mas a nutricionista diz que dá para melhorar a recuperação depois dos jogos.",
    [o("Aceitar o reforço na recuperação.", "Você dorme melhor e acorda mais inteiro.", {"en": 5}, attr={"res": 1}, **fim(k, "die_meio")),
     o("Deixar como está.", "\"Você que sabe\", ela diz.", {"mor": 1}, **fim(k, "die_meio"))]))

p = sys.argv[1]
d = json.load(open(p, encoding="utf-8"))
d["random"] = [e for e in d["random"] if not str(e["id"]).startswith("h215_")] + E
json.dump(d, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(E), "eventos novos;", len(d["random"]), "no total")
