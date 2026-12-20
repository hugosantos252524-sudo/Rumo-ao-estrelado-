class_name MatchEngine
extends RefCounted
## Partida NARRATIVA: narração + escolhas + consequências (sem joystick).
## Portado de startM/stepM/resolve/prob/finishM. A probabilidade de cada escolha
## depende do atributo, energia, confiança, moral, habilidades, traços e do adversário.

signal line(item: Dictionary)

var s: Dictionary
var comp := "liga"          # liga | copa | selecao
var opp := ""
var O := 60.0               # força do adversário
var T := 60.0               # força do seu time
var home := true
var ev: Array = []
var i := 0
var minute := 0
var sc := [0, 0]
var st := {"g": 0, "a": 0, "kp": 0, "er": 0, "tk": 0, "yc": 0, "red": 0, "off": 0}
var narr: Array = []
var cur: Dictionary = {}
var out := false
var benched := false
var subbed_off := false
var tb := 0.0
var focus := 0.0   # v20.7: queda nas decisões por discussão em aberto (vida pessoal)
var ht_done := false
var finished := false
var summary: Dictionary = {}
var rng := RandomNumberGenerator.new()
var round_idx := -1
var role := "plano"
var weather := "sol"     # sol | nublado | chuva | calor
var night := false
var kick := "16:00"        # v21.2: horário do jogo (CalendarSys.kickoff), mostrado na abertura
## v16 — profundidade das escolhas
var rhythm := 0            # ritmo: acertos seguidos esquentam (+3%/nível até +9%), erro esfria (até -6%)
var fol := 80.0            # fôlego dentro da partida (começa na energia do jogador)
var recent: Array = []     # tipos das últimas jogadas: repetir deixa a defesa "ler" você
var special := 0.0         # barra da jogada especial (0..100): cada acerto enche 34
var special_used := false
var moments := 0           # v19.3: cenas curtas de desarme/drible já mostradas nesta partida (máx. 2)
var weak := ""             # ponto fraco do adversário neste jogo (um tipo de jogada rende mais)
var gk: Dictionary = {}    # v20.0: goleiro adversário (KeeperSys): reflexo, posicionamento, mergulho, saída
var rebound_used := false  # v20.0: no máximo um rebote por partida
var chain_used := 0         # v22.4: jogadas construídas que viraram chance de finalização (máx. P3DPlayBridge.CHAIN_MAX)
## v20.5 (Fase 6): acréscimos, prorrogação, impedimento e expulsão do adversário
var add1 := 1              # acréscimo do 1º tempo (minutos)
var add2 := 3              # acréscimo do 2º tempo
var et := false            # prorrogação jogada (copa e continental, empate no tempo normal)
var opp_red := false       # o adversário ficou com um a menos
var minute_txt := "1"      # minuto para mostrar ("90+3", "105")
const KNOCKOUT := ["copa", "continental"]
const FOL_COST := {"shot": 3.0, "dribble": 7.0, "pass": 2.0, "def": 6.0, "hold": 1.0, "pen": 2.0}
const SPECIALS := {"Finalizador": ["Finalização de craque", "shot", "fin", 0.5], "Driblador": ["Elástico e arrancada", "dribble", "dri", 0.6],
	"Armador": ["Passe de trivela no espaço", "pass", "vis", 0.72], "Velocista": ["Arrancada fulminante", "dribble", "vel", 0.6],
	"Defensor": ["Desarme cirúrgico", "def", "mar", 0.78], "Físico": ["Ganhar no corpo e finalizar", "shot", "for", 0.48]}
## v25.0: cada acontecimento tem um ID único (idempotência: o mesmo lance nunca é resolvido duas vezes)
## e os gols, dos dois lados, chegam com a jogada narrada antes (nada de gol "do nada").
var next_id := 1
var resolved: Dictionary = {}    # id do lance -> true depois de choose()
var nrng := RandomNumberGenerator.new()   # só para escolher frases (não mexe nos sorteios do jogo)
const GOAL_GAP := 6
const HT_REST_FOL := 10.0        # v26.0: fôlego recuperado ao "Poupar energia" no intervalo              # minutos mínimos entre dois gols simulados
const BUILD_US := ["{t} troca passes com paciência e encontra espaço pelo meio.", "{t} acelera pela direita e chega à linha de fundo.",
	"Roubada de bola no meio-campo! {t} sai rápido no contra-ataque.", "{t} pressiona a saída de bola e recupera a posse no ataque.",
	"Escanteio para {t}. A bola é levantada na área...", "{t} tabela na entrada da área e ganha da marcação.",
	"Inversão de jogo do {t}: a bola atravessa o campo e cai nos pés do lateral.", "Cobrança de falta rápida do {t}; a defesa ainda se arruma.",
	"O {t} gira a bola de um lado para o outro até achar a brecha.", "Lançamento longo do {t} nas costas da zaga!"]
const BUILD_OPP := ["{o} troca passes e começa a construir a jogada pelo meio.", "O {o} aproveita a bola perdida e sai em velocidade.",
	"Cruzamento do {o} pela esquerda; a zaga não afasta direito.", "O {o} pressiona e rouba a bola na intermediária.",
	"Escanteio para o {o}. A bola viaja até a segunda trave...", "O meia do {o} encontra espaço e prepara o passe em profundidade.",
	"Falta perigosa para o {o} na entrada da área.", "O {o} insiste pela direita e ganha a disputa na linha de fundo.",
	"Saída errada do seu time, e o {o} recupera perto da área.", "Contra-ataque do {o} em três contra dois!"]
const GOAL_US := ["GOL do {t}! {w} completa a jogada e marca. Placar {a} x {b}", "GOL do {t}! {w} aparece livre e não perdoa. Placar {a} x {b}",
	"GOL do {t}! {w} finaliza de primeira, sem chance para o goleiro. Placar {a} x {b}",
	"GOL do {t}! {w} bate cruzado, a bola beija a trave e entra. Placar {a} x {b}", "GOL do {t}! {w} pega de chapa e coloca no ângulo. Placar {a} x {b}",
	"GOL do {t}! {w} se antecipa à zaga e escora para a rede. Placar {a} x {b}"]
## v25.3: com o elenco do adversário conhecido, o gol dele tem autor.
const GOAL_OPP_N := ["Gol do {o}. {w} finaliza no canto e o goleiro não alcança. Placar {a} x {b}",
	"Gol do {o}. A bola sobra na área e {w} empurra para a rede. Placar {a} x {b}",
	"Gol do {o}. {w} sobe livre e cabeceia firme depois do cruzamento. Placar {a} x {b}",
	"Gol do {o}. {w} dribla o zagueiro e toca na saída do goleiro. Placar {a} x {b}", "Gol do {o}. {w} arrisca de fora da área e acerta o canto. Placar {a} x {b}"]
const GOAL_OPP := ["Gol do {o}. O atacante finaliza no canto e o goleiro não alcança. Placar {a} x {b}",
	"Gol do {o}. A bola sobra na área e o centroavante empurra para a rede. Placar {a} x {b}",
	"Gol do {o}. Cabeçada firme depois do cruzamento. Placar {a} x {b}",
	"Gol do {o}. Chute de fora da área no canto. Placar {a} x {b}"]
## v25.6: o gol vem com o momento do jogo (abre o placar, empata, vira, amplia, desconta, no fim).
## {t} = seu time, {o} = adversário. Só escolhe frase com nrng (não muda nenhum resultado).
const GOAL_CTX := {
	"abre_us": ["O {t} abre o placar!", "Saiu o primeiro! O {t} na frente."],
	"empata_us": ["Tudo igual de novo!", "É o empate! O {t} não desiste."],
	"vira_us": ["VIRADA! O {t} passa à frente!", "Que reação! O {t} vira o jogo!"],
	"frente_us": ["O {t} volta a ficar na frente!", "O {t} desempata!"],
	"amplia_us": ["O {t} amplia a vantagem.", "Mais um! O {t} vai abrindo distância."],
	"goleada_us": ["É goleada! A torcida canta olé.", "Passeio do {t}! Goleada construída."],
	"desconta_us": ["O {t} desconta e ainda acredita.", "Gol para dar esperança ao {t}."],
	"abre_op": ["O {o} sai na frente.", "Primeiro golpe do {o}."],
	"empata_op": ["O {o} empata a partida.", "Balde de água fria: o {o} empata."],
	"vira_op": ["O {o} vira o jogo. Silêncio na arquibancada.", "Virada do {o}! O time sente o golpe."],
	"frente_op": ["O {o} volta a ficar na frente.", "O {o} desempata."],
	"amplia_op": ["O {o} amplia. Situação complicada.", "O {o} aumenta a vantagem."],
	"desconta_op": ["O {o} desconta. O jogo ainda não acabou.", "Gol do {o} para diminuir."],
	"fim": ["No apagar das luzes!", "Nos minutos finais!", "Quase no fim do jogo!"]}
## v25.6: retrato do jogo na reta final (75') e no intervalo, conforme o placar.
const STATUS_TXT := {
	"vence": ["Reta final: o {t} vence por {a} x {b}. Agora é administrar sem recuar demais.", "Faltam 15 minutos e o {t} está na frente: {a} x {b}."],
	"empata": ["Reta final com tudo igual: {a} x {b}. Um gol decide.", "Faltam 15 minutos e ninguém sai do {a} x {b}. Quem vai arriscar?"],
	"perde": ["Reta final: o {t} perde por {a} x {b} e precisa correr atrás.", "Faltam 15 minutos e o {t} está atrás: {a} x {b}. Hora de se lançar ao ataque."]}
const FINAL_TXT := {   # v25.9: apito final com o resultado ({t} = seu time, {o} = adversário)
	"vitoria": ["Vitória do {t}!", "Apito final e festa: vitória do {t}!", "O {t} sai de campo vencedor."],
	"virada": ["Virada do {t}! Que jogo!", "Saiu atrás e virou: vitória de virada do {t}!"],
	"goleada": ["Goleada do {t}! Atuação de gala.", "Passeio do {t}: goleada para guardar na memória."],
	"empate": ["Tudo igual no placar.", "Empate: placar dividido.", "Ninguém sai vencedor hoje."],
	"penaltis": ["Tudo igual depois de 120 minutos: a decisão vai para os pênaltis!", "Ninguém desempata: vai para os pênaltis!"],
	"derrota": ["Derrota do {t}.", "O {o} leva a melhor desta vez.", "Não deu: vitória do {o}."],
	"virada_contra": ["O {o} buscou a virada. Derrota amarga.", "Estava na frente, mas o {o} virou o jogo."],
	"goleada_contra": ["Noite para esquecer: goleada do {o}.", "O {o} passou por cima. Hora de levantar a cabeça."],
}
var _txt_used := {}           # v25.6: frases já usadas nesta partida (por lista), para não repetir
var _trailed := [false, false] # v25.6: [nós já estivemos atrás, eles já estiveram atrás] (para narrar a virada)
var highlights: Array = []   # [{m, kind, ok, scored, conceded, t}] para o replay   # ataque | plano | marcacao (combinado com o técnico antes do jogo)

func _init(state: Dictionary, entry: Dictionary) -> void:
	s = state
	comp = entry.get("comp", "liga")
	rng.seed = hash([int(s.seas), int(s.day), PlayerLogic.seed_name(s)])  # v27.5: nome original
	T = LeagueSys.team_strength(s)
	match comp:
		"liga":
			round_idx = int(entry.round)
			var oi := LeagueSys.opponent_index(s, round_idx)
			opp = s.lg.t[oi].n
			O = float(s.lg.t[oi].s) + float(rng.randi_range(-3, 3))
			home = LeagueSys.is_home(s, round_idx)
		"copa":
			opp = s.cup.opp
			O = float(s.cup.s)
			home = rng.randf() < 0.5
		"continental":
			opp = s.cont.opp
			O = float(s.cont.s)
			home = rng.randf() < 0.5
		"regional":
			var ro := RegionalSys.opp(s, int(entry.get("ri", 0)))
			opp = String(ro.n)
			O = float(ro.s) + float(rng.randi_range(-3, 3))
			home = int(entry.get("ri", 0)) % 2 == 0
		"selecao":
			opp = entry.get("opp", "Argentina")
			O = float(entry.get("s", 75))
			T = 70.0 + round(float(s.rep) * 0.1 + (PlayerLogic.ovr(s) - 65) * 0.1)
	if comp != "selecao": O += Difficulty.k(s, "opp")   # dificuldade: adversários mais fortes
	focus = PersonalSys.focus_pen(s)
	tb = float(s.get("tb", 0.0)) + RelationshipSys.partner_bonus(s) - focus
	role = String(s.get("match_role", "plano"))
	kick = CalendarSys.kickoff(entry)
	night = kick >= "20:00"
	var wq := rng.randf()
	weather = "chuva" if wq < 0.2 else ("nublado" if wq < 0.45 else ("calor" if wq < 0.6 and not night else "sol"))
	fol = clampf(float(s.en), 20.0, 100.0)
	var wk: Array = {"Atacante": ["shot", "dribble", "dribble", "pass"], "Meia": ["pass", "dribble", "shot", "pass"],
		"Volante": ["def", "pass", "def", "dribble"], "Zagueiro": ["def", "def", "pass", "pass"]}.get(String(s.pos), ["pass", "dribble", "shot", "def"])
	weak = String(wk[rng.randi() % wk.size()])
	gk = KeeperSys.of(opp, O)
	nrng.seed = rng.seed ^ 0x2500
	_build()

func R() -> float: return rng.randf()

func _build() -> void:
	var tac := 1
	var rk1 := 1.08 if role == "ataque" else (0.94 if role == "marcacao" else 1.0)
	var rk2 := 1.1 if role == "ataque" else (0.85 if role == "marcacao" else 1.0)
	var l1 := clampf(1.25 * pow(T / O, 2) * [1.25, 1.0, 0.82][tac] * (1.05 if home else 0.95) * rk1, 0.35, 3.2)
	var l2 := clampf(1.15 * pow(O / T, 2) * [1.2, 1.0, 0.78][tac] * (0.95 if home else 1.05) * rk2, 0.35, 3.2)
	ev.append({"m": 1, "t": "Começa o jogo! %s x %s. Você atua de %s." % [_us(), opp, String(s.pos).to_lower()], "fx": "apito"})
	var wtxt := {"chuva": "Chuva forte: gramado pesado, a bola escorrega no drible e no passe.", "calor": "Calor intenso: o cansaço vai pesar mais hoje.",
		"nublado": "Tempo nublado e gramado perfeito.", "sol": "Céu limpo e gramado impecável."}
	ev.append({"m": 1, "t": ("Noite de refletores acesos. " if night else "") + String(wtxt[weather])})
	ev.append({"m": 3, "t": "No gol do %s, %s." % [opp, KeeperSys.describe(gk)]})
	if focus > 0.0:
		var ag: Dictionary = PersonalSys.arg_open(s)
		ev.append({"m": 2, "fx": "cabeca", "t": "Você entra em campo com a cabeça na discussão com %s. Difícil se concentrar (−%d%% nas decisões)." % [String(ag.get("n", "alguém")), int(round(focus * 100))]})
	add1 = rng.randi_range(1, 3)
	add2 = rng.randi_range(2, 5) + (1 if RivalSys.is_rival_team(s, opp) else 0)
	ev.append({"m": 45, "mt": "45+%d" % add1, "ht": true, "t": "Fim do primeiro tempo, depois de %d minuto%s de acréscimo. O técnico reúne o grupo no vestiário." % [add1, "" if add1 == 1 else "s"]})
	# 5% dos gols são anulados por impedimento (dos dois lados): a média sobe 5% para compensar
	for _k in _pois(l1 * 1.05): ev.append({"m": 2 + rng.randi_range(0, 86), "goal": 0})
	for _k in _pois(l2 * 1.05): ev.append({"m": 2 + rng.randi_range(0, 86), "goal": 1})
	var me_d: Dictionary = Data.match_events
	var full: Array = (me_d.decisions.get(s.pos, me_d.decisions.Meia) as Array)
	# sem repetição entre partidas: lances vistos recentemente ficam de fora (enquanto houver opção)
	var seen: Array = (s.get("dec_seen", {}) as Dictionary).get(String(s.pos), [])
	var pool: Array = full.filter(func(d): return not (String(d[0]) in seen))
	if pool.size() < me_d.slots.size(): pool = full.duplicate()
	var used: Array = []
	for b in me_d.slots:
		if pool.is_empty(): break
		var d: Array = pool.pop_at(rng.randi() % pool.size())
		used.append(String(d[0]))
		ev.append({"m": int(b) + rng.randi_range(0, 3), "dec": d, "late": int(b) >= 68})
	_remember(used, full.size())
	var spc: Dictionary = me_d.get("special", {})
	var mid := ev.filter(func(e): return e.has("dec") and not e.get("late", false) and int(e.m) > 15)
	# situações especiais (no lugar de um lance comum)
	var pen_ch: float = {"Atacante": 0.15, "Meia": 0.13, "Volante": 0.07, "Zagueiro": 0.04}.get(String(s.pos), 0.08) + (0.05 if s.get("captain", false) else 0.0)
	if spc.has("penalty") and R() < pen_ch and mid.size() > 0:
		var e0: Dictionary = mid.pop_at(rng.randi() % mid.size())
		e0.dec = PlayerLogic.pick(spc.penalty)
	if spc.has("rain") and weather == "chuva" and R() < 0.6 and mid.size() > 0:
		var e1: Dictionary = mid.pop_at(rng.randi() % mid.size())
		e1.dec = PlayerLogic.pick(spc.rain)
	if spc.has("rival") and RivalSys.is_rival_team(s, opp) and R() < 0.7 and mid.size() > 0:
		var e2: Dictionary = mid.pop_at(rng.randi() % mid.size())
		var rd: Array = (PlayerLogic.pick(spc.rival) as Array).duplicate(true)
		rd[0] = String(rd[0]).replace("{rival}", String(s.rv.n))
		e2.dec = rd
	# v20.5: bola parada como lance próprio (escanteio para todos; a falta é de quem costuma bater)
	if spc.has("corner") and R() < 0.35 and mid.size() > 0:
		var e3: Dictionary = mid.pop_at(rng.randi() % mid.size())
		e3.dec = PlayerLogic.pick(spc.corner)
		e3.sp = "escanteio"
	var fk_ch: float = {"Atacante": 0.3, "Meia": 0.35, "Volante": 0.12, "Zagueiro": 0.08}.get(String(s.pos), 0.15)
	if spc.has("freekick") and R() < fk_ch and mid.size() > 0:
		var e4: Dictionary = mid.pop_at(rng.randi() % mid.size())
		e4.dec = PlayerLogic.pick(spc.freekick)
		e4.sp = "falta"
	# provocação: o temperamento entra em jogo (temperamental e clássico pessoal atraem mais)
	var prov_ch := (0.4 if "Temperamental" in s.get("traits", []) else 0.1) + (0.25 if RivalSys.is_rival_team(s, opp) else 0.0)
	if spc.has("provoke") and R() < prov_ch and mid.size() > 0:
		var e5: Dictionary = mid.pop_at(rng.randi() % mid.size())
		e5.dec = PlayerLogic.pick(spc.provoke)
		e5.sp = "provocacao"
	# o adversário pode ficar com um a menos (a partir daí, os lances ficam mais fáceis)
	if R() < 0.06:
		ev.append({"m": rng.randi_range(30, 84), "opp_red": true, "t": "Cartão vermelho para o %s! O adversário fica com um a menos." % opp, "fx": "vermelho"})
	if comp != "liga" or R() < 0.12:
		# último lance: sorteado entre vários (formato antigo, uma jogada só, continua aceito)
		var lp: Array = me_d.last_play
		var last_dec: Array = lp if (lp.size() > 0 and lp[0] is String) else PlayerLogic.pick(lp)
		var lm := rng.randi_range(1, add2)
		ev.append({"m": 90 + lm, "mt": "90+%d" % lm, "dec": last_dec, "last": true})
	# narração: clima do jogo, torcida (casa/fora) e quase-gols dos dois lados
	var fl: Array = (me_d.flavor as Array).duplicate()
	fl.append_array(me_d.get("flavor_home" if home else "flavor_away", []))
	var frules: Array = me_d.get("flavor_rules", [])
	fl = fl.filter(func(t): return flavor_fits(String(t), frules, weather, home))   # v25.9: nada de chuva com sol
	for _k in rng.randi_range(2, 3):
		if fl.is_empty(): break
		var fm := 6 + rng.randi_range(0, 80)
		var ft := String(fl.pop_at(rng.randi() % fl.size()))
		var fr := flavor_rule(ft, frules)
		ev.append({"m": clampi(fm, int(fr.get("min", 0)), int(fr.get("max", 200))), "t": ft, "me": bool(fr.get("me", false)), "lead": bool(fr.get("lead", false))})
	var cf: Array = (me_d.get("chances_for", []) as Array).duplicate()
	var ca: Array = (me_d.get("chances_against", []) as Array).duplicate()
	for _k in mini(3, _pois(clampf(0.9 * T / O, 0.3, 2.0))):
		if cf.is_empty(): break
		ev.append({"m": 4 + rng.randi_range(0, 84), "t": cf.pop_at(rng.randi() % cf.size()), "chance": 0})
	for _k in mini(3, _pois(clampf(0.9 * O / T, 0.3, 2.0))):
		if ca.is_empty(): break
		ev.append({"m": 4 + rng.randi_range(0, 84), "t": ca.pop_at(rng.randi() % ca.size()), "chance": 1})
	if int(s.en) < 50 and R() < 0.3:
		ev.append({"m": 55 + rng.randi_range(0, 15), "t": "Você sente o cansaço nas pernas. O físico começa a pesar.", "me": true})
	if RivalSys.is_rival_team(s, opp):
		ev.append({"m": 5, "t": "%s, seu rival, te encara no túnel. Clássico pessoal." % s.rv.n})
	# titularidade depende da confiança do técnico; energia baixa = substituição
	if comp != "selecao":
		if float(s.coach) < 35:
			benched = true
			ev = ev.filter(func(e): return not (e.has("dec") and int(e.m) < 46))
			ev.append({"m": 2, "t": "Você começa no banco de reservas e entra no segundo tempo."})
			for e in ev:   # v25.9: quem começa no banco não "entra em campo" no minuto 2
				if String(e.get("fx", "")) == "cabeca": e.t = String(e.t).replace("Você entra em campo com a cabeça", "Do banco, você não tira da cabeça")
		if int(s.en) < 30:
			subbed_off = true
			ev = ev.filter(func(e): return not (e.has("dec") and int(e.m) >= 70))
			ev.append({"m": 70, "t": "Cansado, você é substituído e assiste ao fim do jogo do banco.", "me": true})
	ev.append({"m": 75, "status": true})   # v25.6: retrato do jogo na reta final (texto montado na hora, com o placar)
	ev.append({"m": 90, "mt": "90", "fx": "acrescimos", "t": "O quarto árbitro levanta a placa: mais %d minutos de acréscimo." % add2})
	_space_goals()
	ev.sort_custom(func(a, b): return int(a.m) < int(b.m))
	for e in ev:
		e.id = next_id
		next_id += 1

## v25.0: gols simulados nunca ficam colados (mínimo GOAL_GAP minutos entre eles) nem caem em cima
## de um lance seu. Determinístico (não usa o sorteio): só desloca o minuto para o espaço livre mais perto.
func _space_goals() -> void:
	var dec_m: Array = []
	for e in ev:
		if e.has("dec") and not e.get("last", false): dec_m.append(int(e.m))
	var goals: Array = ev.filter(func(e): return e.has("goal"))
	goals.sort_custom(func(a, b): return int(a.m) < int(b.m))
	var placed: Array = []
	for g in goals:
		var want := int(g.m)
		var best := -1
		for d in 84:
			for m in [want + d, want - d]:
				if best < 0 and m >= 3 and m <= 88 and m != 45 and _free_minute(m, placed, dec_m): best = m
			if best >= 0: break
		if best >= 0: g.m = best
		placed.append(int(g.m))

func _new_id() -> int:
	next_id += 1
	return next_id - 1

func _free_minute(m: int, placed: Array, dec_m: Array) -> bool:
	for x in placed:
		if absi(m - int(x)) < GOAL_GAP: return false
	for x in dec_m:
		if absi(m - int(x)) < 2: return false
	return true

## v27.0: a sua defesa falhou; vira gol do adversário? Antes era sempre 48%, sem olhar os gols ao redor,
## e o gol do lance podia cair colado a outro (ou somar com o gol simulado deles que vinha logo depois).
## Gol de qualquer lado há menos de GOAL_GAP minutos, ou gol nosso logo adiante: o time se recupera.
## Gol deles logo adiante: o gol do lance É esse gol (sai da fila, não há dois). Senão, o sorteio de 48%.
func _def_fail_goal() -> bool:
	for h in highlights:
		if (bool(h.get("scored", false)) or bool(h.get("conceded", false))) and absi(minute - int(h.get("m", -99))) < GOAL_GAP:
			return false
	for j in range(i, ev.size()):
		var e: Dictionary = ev[j]
		if not e.has("goal") or int(e.m) < minute or int(e.m) - minute >= GOAL_GAP: continue
		if int(e.goal) == 1:
			ev.remove_at(j)
			return true
		return false
	return R() < 0.48

## v25.0: a jogada antes do gol (quem construiu, por onde) e o próprio gol, com nomes do jogo.
func _goal_story(g: int, who: String) -> Array:
	var t := _us()
	var pre: String = _pick_txt("build%d" % g, BUILD_US if g == 0 else BUILD_OPP).format({"t": t, "o": opp})
	var gkey := "goal_us" if g == 0 else ("goal_opn" if who != "" else "goal_op")
	var gset: Array = GOAL_US if g == 0 else (GOAL_OPP_N if who != "" else GOAL_OPP)
	var gl: String = _pick_txt(gkey, gset).format({"t": t, "o": opp, "w": who, "a": sc[0], "b": sc[1]})
	var ctx := goal_context(g, int(sc[0]), int(sc[1]), _trailed[g], minute, et)
	if not ctx.is_empty(): gl += "."
	for k in ctx: gl += " " + _pick_txt(k, GOAL_CTX[k]).format({"t": t, "o": opp})
	return [pre, gl]

## v25.6: o momento do gol, já com o placar novo (a = nossos, b = deles). Devolve chaves de GOAL_CTX.
## was_behind: quem marcou já esteve atrás neste jogo (o gol que desempata vira "virada").
static func goal_context(g: int, a: int, b: int, was_behind: bool, m: int, in_et: bool = false) -> Array:
	var mine := a if g == 0 else b
	var theirs := b if g == 0 else a
	var suf := "_us" if g == 0 else "_op"
	var out: Array = []
	if mine == 1 and theirs == 0: out.append("abre" + suf)
	elif mine == theirs: out.append("empata" + suf)
	elif mine == theirs + 1: out.append(("vira" if was_behind else "frente") + suf)
	elif mine < theirs: out.append("desconta" + suf)
	elif g == 0 and mine - theirs >= 3: out.append("goleada_us")
	else: out.append("amplia" + suf)
	if m >= (115 if in_et else 85): out.append("fim")   # v25.7: na prorrogação, só no fim dela (acréscimos 90+X contam como fim)
	return out

## v25.7: frase de contexto para o gol saído de um lance do jogador ("" sem contexto). sc0 = placar antes.
func player_goal_ctx(g: int, sc0: Array) -> String:
	var behind := bool(_trailed[g]) or (int(sc0[g]) < int(sc0[1 - g]))
	var ctx := goal_context(g, int(sc[0]), int(sc[1]), behind, minute, et)
	var out := ""
	for k in ctx: out += " " + _pick_txt(k, GOAL_CTX[k]).format({"t": _us(), "o": opp})
	return ("." + out) if out != "" else ""

## v26.0: resultado do lance do atleta com frases variadas (data/matches/match_events.json "result_txt";
## a 1ª de cada lista é a antiga). Sem a lista, usa `fallback`. Só nrng: não muda nenhum resultado.
func _res_txt(key: String, fallback: String) -> String:
	var pool: Array = (Data.match_events.get("result_txt", {}) as Dictionary).get(key, [])
	return _pick_txt("r_" + key, pool) if not pool.is_empty() else fallback

## v25.9: frase de defesa do goleiro adversário (varia, sem repetir na partida). Só nrng.
func _save_txt() -> String:
	return _pick_txt("save", KeeperSys.save_lines(gk))

## v25.9: complemento do apito final: diz o resultado (vitória, empate, derrota, virada, goleada).
func _final_txt() -> String:
	var k := final_key(int(sc[0]), int(sc[1]), bool(_trailed[0]), bool(_trailed[1]), et and comp in KNOCKOUT)
	return " " + _pick_txt("fim_" + k, FINAL_TXT[k]).format({"t": _us(), "o": opp})

## Tipo do resultado para o apito final. pens = mata-mata empatado depois da prorrogação.
static func final_key(a: int, b: int, we_trailed: bool, they_trailed: bool, pens := false) -> String:
	if a == b: return "penaltis" if pens else "empate"
	if a > b:
		if a - b >= 3: return "goleada"
		return "virada" if we_trailed else "vitoria"
	if b - a >= 3: return "goleada_contra"
	return "virada_contra" if they_trailed else "derrota"

## v25.9: regra da lista "flavor_rules" que vale para esta frase ({} se nenhuma).
static func flavor_rule(t: String, rules: Array) -> Dictionary:
	for r in rules:
		var h := String((r as Dictionary).get("has", ""))
		if h != "" and t.contains(h): return r
	return {}

## v25.9: a frase combina com o clima e com o mando (decidido antes do jogo, sem sortear).
static func flavor_fits(t: String, rules: Array, w: String, is_home: bool) -> bool:
	var r := flavor_rule(t, rules)
	if r.has("weather") and not (w in (r.weather as Array)): return false
	if r.has("home") and bool(r.home) != is_home: return false
	return true

## v25.9: na hora de narrar: fala sobre você só com você em campo; "olé" só com o time na frente.
func _line_fits(e: Dictionary) -> bool:
	return line_fits(e, out, benched, subbed_off, minute, sc)

static func line_fits(e: Dictionary, is_out: bool, on_bench: bool, subbed: bool, m: int, score: Array) -> bool:
	if e.get("me", false):
		if is_out or (on_bench and m < 46) or (subbed and m > 70): return false
	if e.get("lead", false) and int(score[0]) <= int(score[1]): return false
	return true

## v25.6: frase de uma lista sem repetir dentro da partida (recomeça quando todas já saíram). Só nrng.
func _pick_txt(key: String, arr: Array) -> String:
	if arr.is_empty(): return ""
	var used: Array = _txt_used.get(key, [])
	if used.size() >= arr.size(): used = []
	var free: Array = []
	for k in arr.size():
		if not (k in used): free.append(k)
	var idx: int = free[nrng.randi() % free.size()]
	used.append(idx)
	_txt_used[key] = used
	return String(arr[idx])

## v25.6: texto do retrato do jogo (75') conforme o placar.
func status_line() -> String:
	var k := "vence" if sc[0] > sc[1] else ("empata" if sc[0] == sc[1] else "perde")
	return _pick_txt("status_" + k, STATUS_TXT[k]).format({"t": _us(), "a": sc[0], "b": sc[1]})

## v25.3: nomes de verdade na narração. Os textos das chances falam em "o companheiro", "o goleiro
## adversário", "o atacante deles"...; aqui cada um vira um jogador do elenco certo. Só lê o elenco
## (o do adversário só se já estiver guardado: não cria nada no save) e só usa nrng.
const NAME_US := [["Cabeçada perigosa do zagueiro", "Cabeçada perigosa de {zag}"], ["A cabeçada do zagueiro do seu time", "A cabeçada de {zag}"],
	["O chute do companheiro", "O chute de {ata}"], ["O ponta tenta", "{pon} tenta"], ["o atacante do seu time", "{ata}"],
	["O goleiro adversário", "O goleiro {ogk}"], ["O goleiro rival", "O goleiro {ogk}"]]
const NAME_OPP := [["O atacante adversário", "{oata}"], ["O atacante deles", "{oata}"], ["O ponta adversário", "{opon}"],
	["o goleiro do seu time", "o goleiro {gk}"], ["O goleiro do seu time", "O goleiro {gk}"], ["O zagueiro do seu time", "{zag}"]]
const ROLE_POS := {"zag": ["Zagueiro"], "ata": ["Atacante", "Ponta", "Meia"], "pon": ["Ponta", "Atacante"], "gk": ["Goleiro"],
	"ogk": ["Goleiro"], "oata": ["Atacante", "Ponta"], "opon": ["Ponta", "Atacante", "Meia"]}

func _opp_xi() -> Array:
	var c = s.get("opp_sq", {})
	if c is Dictionary and c.get(opp) is Dictionary: return (c[opp].get("xi", []) as Array)
	return []

func _pick_name(role: String) -> String:
	var pool: Array = _opp_xi() if role.begins_with("o") else ([] if comp == "selecao" else (s.get("squad", []) as Array))
	for pos in ROLE_POS.get(role, []):
		var c := pool.filter(func(p): return p is Dictionary and String(p.get("pos", "")) == pos and not p.get("hero", false) and String(p.get("n", "")) != "")
		if not c.is_empty(): return String(c[nrng.randi() % c.size()].n)
	return ""

func _named(t: String, side: int) -> String:
	for pair in (NAME_US if side == 0 else NAME_OPP):
		if not (String(pair[0]) in t): continue
		var tpl := String(pair[1])
		var role := tpl.get_slice("{", 1).get_slice("}", 0)
		var nm := _pick_name(role)
		if nm != "": t = t.replace(String(pair[0]), tpl.replace("{" + role + "}", nm))
	return t

## v25.0: estado estruturado do lance pendente (o que a narração e a cena 3D precisam saber).
## playable = existe uma ação real do atleta da carreira; o 3D só abre com playable = true.
func event_info() -> Dictionary:
	if cur.is_empty() or not cur.has("dec"): return {}
	var kinds: Array = []
	for o in (cur.dec[1] as Array):
		var k: String = "pen" if (o.size() > 4 and String(o[4]) == "pen") else String(o[1])
		if not (k in kinds): kinds.append(k)
	var att := kinds.any(func(k): return k in ["shot", "pass", "dribble", "pen"])
	return {"id": int(cur.get("id", 0)), "type": String(cur.get("sp", "")) if String(cur.get("sp", "")) != "" else ("penalti" if "pen" in kinds else ("defesa" if "def" in kinds and not att else "ataque")),
		"minute": minute, "minute_txt": minute_txt, "player": String(s.get("nick", s.get("n", ""))), "career_id": String(s.get("n", "")),
		"team": _us(), "possession": "nossa" if att else "deles", "interactions": kinds,
		"playable": kinds.any(func(k): return k in ["shot", "pass", "dribble", "pen", "def"]), "state": "resolvido" if resolved.has(int(cur.get("id", 0))) else "pendente"}

## Guarda os lances usados (por posição) para não repetirem nas próximas partidas.
func _remember(used: Array, pool_size: int) -> void:
	if not s.has("dec_seen") or not (s.dec_seen is Dictionary): s.dec_seen = {}
	var k := String(s.pos)
	var lst: Array = s.dec_seen.get(k, [])
	lst.append_array(used)
	var keep := maxi(0, pool_size - int(Data.match_events.slots.size()) - 2)
	while lst.size() > keep: lst.pop_front()
	s.dec_seen[k] = lst

## Minuto para mostrar de um item narrado ou de um lance ("90+3", "105").
static func mlabel(it: Dictionary) -> String:
	return String(it.get("mt", str(int(it.get("m", 0)))))

func _us() -> String:
	return ("Seleção " + String(s.nat)) if comp == "selecao" else String(s.club)

func _pois(lam: float) -> int:
	var L := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= R()
		if p <= L: break
		k += 1
	return k

## Avança a narração até o próximo ponto de decisão (ou fim).
## Retorna {"kind": "decision"|"halftime"|"end", ...}; as linhas narradas vão para `log` e o sinal `line`.
## Decisão/intervalo devolvido por advance() e ainda sem resposta (a tela mostra de novo se for remontada).
var pending: Dictionary = {}

func advance() -> Dictionary:
	pending = {}
	var r := _advance()
	if r.kind in ["decision", "halftime"]: pending = r
	return r

func _advance() -> Dictionary:
	while i < ev.size():
		var e: Dictionary = ev[i]
		i += 1
		if sc[0] < sc[1]: _trailed[0] = true   # v25.6: gols dos lances do jogador também contam
		if sc[1] < sc[0]: _trailed[1] = true
		minute = int(e.m)
		minute_txt = mlabel(e)
		if e.has("goal"):
			var g := int(e.goal)
			if R() < 0.05:
				# impedimento marcado depois do gol (vale para os dois lados)
				_say({"m": minute, "mt": minute_txt, "t": "Gol do %s anulado! A bandeira estava levantada: impedimento." % (_us() if g == 0 else opp), "fx": "apito"})
				continue
			sc[g] += 1
			if sc[0] < sc[1]: _trailed[0] = true
			if sc[1] < sc[0]: _trailed[1] = true
			var who := LeagueSys.teammate(s) if g == 0 else _pick_name("oata")   # v25.3: autor do gol deles, se o elenco é conhecido
			highlights.append({"m": minute, "kind": "shot" if rng.randf() < 0.6 else "pass", "ok": g == 0, "scored": g == 0, "conceded": g == 1,
				"t": ("GOL do %s — %s" % [_us(), who]) if g == 0 else ("Gol do %s" % opp)})
			var story := _goal_story(g, who)
			# v25.6: a construção vem um minuto antes, mas nunca antes da última linha narrada (ordem cronológica)
			var bm := clampi(minute - 1, mini(_last_m(), minute), minute) if minute > 1 else 1
			_say({"m": bm, "mt": str(bm) if minute_txt == str(minute) else minute_txt, "t": story[0], "fx": "", "build": g, "id": int(e.get("id", 0))})
			_say({"m": minute, "mt": minute_txt, "t": story[1], "goal": g, "who": who, "fx": "gol" if g == 0 else "", "id": int(e.get("id", 0))})
		elif e.get("opp_red", false):
			opp_red = true
			O = maxf(40.0, O - 5.0)
			_say({"m": minute, "mt": minute_txt, "t": e.t, "fx": e.fx})
		elif e.get("ht", false):
			_say({"m": 45, "mt": minute_txt, "t": "%s Placar: %s %d x %d %s." % [e.t, _us(), sc[0], sc[1], opp], "fx": "apito"})
			if not ht_done:
				cur = e
				return {"kind": "halftime", "m": 45, "t": "Intervalo: %s %d x %d %s. O que você faz?" % [_us(), sc[0], sc[1], opp], "opts": Data.match_events.halftime}
		elif e.get("status", false):
			_say({"m": minute, "mt": minute_txt, "t": status_line(), "fx": "", "status": true})
		elif e.has("t"):
			if not _line_fits(e): continue   # v25.9: fala sobre você só se você está em campo; "olé" só vencendo
			var it := {"m": minute, "mt": minute_txt, "t": e.t, "fx": e.get("fx", "")}
			if e.has("chance"):
				it.chance = int(e.chance)
				it.t = _named(String(it.t), int(e.chance))
				it.fx = "chute" if int(e.chance) == 0 else "defesa"
			elif "falta" in String(e.t): it.fx = "falta"
			if e.get("score", false): it.t = "%s Placar: %s %d x %d %s." % [it.t, _us(), sc[0], sc[1], opp]   # v25.6
			_say(it)
		else:
			if out: continue
			# reta final: o lance muda conforme o placar (perdendo = abafa; vencendo = segurar)
			if e.get("late", false) and minute >= 68 and Data.match_events.has("special"):
				var dif: int = sc[0] - sc[1]
				var spc: Dictionary = Data.match_events.special
				if dif < 0 and R() < 0.75: e.dec = PlayerLogic.pick(spc.late_losing)
				elif dif > 0 and R() < 0.6: e.dec = PlayerLogic.pick(spc.late_winning)
			cur = e
			var d: Array = e.dec
			var opts := []
			for o in d[1]:
				var p := shown_prob(prob(o))   # v26.0: a etiqueta já inclui o bônus tático (tb), como o sorteio
				var kd: String = "pen" if (o.size() > 4 and String(o[4]) == "pen") else String(o[1])
				var tags := []
				if kd == weak: tags.append("PONTO FRACO")
				if _reps(kd) > 0: tags.append("DEFESA JÁ LEU")
				opts.append({"t": o[0], "kind": kd, "attr": o[2], "p": p, "label": chance_label(p), "tags": tags})
			var sp := special_opt()
			if not sp.is_empty():
				var spp := shown_prob(special_prob(sp))
				opts.append({"t": "★ " + String(sp[0]), "kind": String(sp[1]), "attr": sp[2], "p": spp, "label": chance_label(spp), "tags": ["JOGADA ESPECIAL"], "special": true})
			return {"kind": "decision", "m": minute, "mt": minute_txt, "t": _narrate(String(d[0])), "opts": opts, "last": e.get("last", false), "sp": String(e.get("sp", ""))}
	if _start_extra_time(): return _advance()
	if et:
		minute = 120
		minute_txt = "120"
		_say({"m": 120, "mt": "120", "t": "Fim da prorrogação. %s %d x %d %s.%s" % [_us(), sc[0], sc[1], opp, _final_txt()], "fx": "apito"})
	else:
		minute = 90 + add2
		minute_txt = "90+%d" % add2
		_say({"m": minute, "mt": minute_txt, "t": "Fim de jogo. %s %d x %d %s.%s" % [_us(), sc[0], sc[1], opp, _final_txt()], "fx": "apito"})
	return {"kind": "end"}

## v20.5: mata-mata empatado no tempo normal = prorrogação (2 x 15) antes dos pênaltis.
## Gols com chance menor (pernas cansadas) e um lance decisivo para o jogador, se ainda estiver em campo.
func _start_extra_time() -> bool:
	if et or not (comp in KNOCKOUT) or sc[0] != sc[1]: return false
	et = true
	var base := i
	# v25.9: o relógio não volta (o último lance pode ter sido aos 90+X) e a linha traz o placar
	ev.append({"m": 91, "mt": "90+%d" % add2, "t": "Fim do tempo normal: %s %d x %d %s. Vai ter PRORROGAÇÃO!" % [_us(), sc[0], sc[1], opp], "fx": "prorrogacao"})
	ev.append({"m": 105, "mt": "105", "t": "Fim do primeiro tempo da prorrogação. Troca de lado.", "score": true})
	for _k in _pois(clampf(0.32 * pow(T / O, 2), 0.1, 0.9)): ev.append({"m": rng.randi_range(92, 119), "goal": 0})
	for _k in _pois(clampf(0.3 * pow(O / T, 2), 0.1, 0.9)): ev.append({"m": rng.randi_range(92, 119), "goal": 1})
	var pool: Array = (Data.match_events.get("special", {}) as Dictionary).get("extra_time", [])
	if not out and not subbed_off and not pool.is_empty():
		ev.append({"m": rng.randi_range(98, 117), "dec": PlayerLogic.pick(pool), "et": true})
	var tail := ev.slice(base)
	tail.sort_custom(func(a, b): return int(a.m) < int(b.m))
	for e in tail:
		e.id = next_id
		next_id += 1
	ev = ev.slice(0, base) + tail
	fol = maxf(10.0, fol - 8.0)   # mais 30 minutos nas pernas
	return true

func _narrate(t: String) -> String:
	return t.replace("o companheiro", LeagueSys.teammate(s)).replace("seu companheiro", LeagueSys.teammate(s))

## v25.6: minuto da última linha narrada (0 se nada ainda).
func _last_m() -> int:
	return int(narr[-1].get("m", 0)) if not narr.is_empty() else 0

func _say(item: Dictionary) -> void:
	narr.append(item)
	line.emit(item)

static func chance_label(p: float) -> String:
	if p >= 0.6: return "ALTA"
	if p >= 0.35: return "MÉDIA"
	return "BAIXA"

## Probabilidade de sucesso de uma opção [texto, tipo, atributo, base].
func prob(o: Array) -> float:
	var k: String = o[1]
	var a := float(PlayerLogic.attr(s, o[2])) if s.a.has(o[2]) else 60.0
	var b := 0.0
	for sk in PlayerLogic.skills(s):
		if sk[3] == k or sk[3] == "*":
			b += 0.05 if sk[3] == "*" else (0.07 if sk[0] == "Velocidade explosiva" else 0.09)
	var aff := float(Data.match_events.pos_affinity.get(s.pos, {}).get(k, 0.0))
	var tr: Array = s.get("traits", [])
	var trb := 0.0
	if "Frio" in tr: trb += 0.04 if minute >= 75 else 0.01
	if "Temperamental" in tr: trb += -0.03 if float(s.mor) < 50 else 0.02
	if "Líder" in tr: trb += 0.015
	if s.get("captain", false) and minute >= 75: trb += 0.025
	if "Técnico" in tr and (k == "pass" or k == "dribble"): trb += 0.03
	if "Guerreiro" in tr: trb += 0.04 if int(s.en) < 40 else 0.01
	if weather == "chuva": trb += -0.03 if k == "dribble" else (-0.02 if k == "pass" else 0.0)
	if role == "ataque": trb += 0.03 if k in ["shot", "dribble"] else (-0.02 if k == "def" else 0.0)
	elif role == "marcacao": trb += 0.04 if k in ["def", "hold"] else (-0.02 if k == "shot" else 0.0)
	var late := minute >= 70 and absi(sc[0] - sc[1]) <= 1
	var press := maxf(0.0, 0.06 - (float(s.conf) - 50) * 0.0012) if late else 0.0
	var base := float(o[3]) + (a - 55) * 0.007 + (fol - 65) * 0.0022 + (float(s.conf) - 50) * 0.0012 + (float(s.mor) - 55) * 0.001 + _skb(k) + b + aff + trb - press - (O - 62) * 0.005
	if o.size() > 4 and String(o[4]) == "pen":
		# pênalti: frieza e técnica contam; nunca é garantido (máx. 88%)
		var cold := 0.04 if "Frio" in tr else 0.0
		return clampf(float(o[3]) + (a - 55) * 0.006 + (float(s.conf) - 50) * 0.002 + cold - press * 0.5 + _gk_pen(), 0.3, 0.88)
	# v16: ritmo, ponto fraco e defesa que já leu a jogada repetida valem DEPOIS do teto da
	# dificuldade (antes, numa jogada já no teto, eles simplesmente não mudavam nada)
	# v20.0: goleiro adversário (só no chute) e cansaço na reta final (curva 0,62 + 0,38 × fôlego)
	if k == "shot" and not gk.is_empty(): base += KeeperSys.shot_mod(gk)
	if minute >= 70: base -= (1.0 - KeeperSys.fatigue_mult(fol)) * 0.08
	var adj := rhythm * 0.03 + (0.08 if k == weak else 0.0) - 0.06 * _reps(k)
	var mult := Difficulty.k(s, "shot") if k == "shot" else 1.0
	return clampf(clampf(base, 0.04, Difficulty.k(s, "cap")) + adj, 0.03, 0.96) * mult

## v26.0: ritmo depois de um lance: acerto esquenta (até +3), erro esfria (até -2); segurar mantém.
static func next_rhythm(r: int, ok: bool, kind: String) -> int:
	if not ok: return maxi(-2, mini(r, 0) - 1)
	return r if kind == "hold" else mini(3, r + 1)

## v26.0: chance real do sorteio = chance do lance + bônus tático (treino, parceria, intervalo, foco).
## A mesma conta vale para a etiqueta mostrada ao jogador e para o sorteio em choose().
func shown_prob(p: float) -> float:
	return clampf(p + tb, 0.03, 0.97)

## Jogada especial: a chance normal do lance + 18 pontos (até 92%). É o "lance de craque" do estilo.
func special_prob(o: Array) -> float:
	return clampf(prob(o) + 0.18, 0.05, 0.92)

## Quantas das últimas 2 jogadas foram do mesmo tipo (a marcação se adapta).
func _reps(k: String) -> int:
	var n := 0
	for x in recent.slice(-2): if String(x) == k and k != "hold": n += 1
	return n

## Jogada especial disponível neste lance? (barra cheia, não usada, e a situação comporta o tipo)
func special_opt() -> Array:
	if special < 100.0 or special_used or cur.is_empty() or not cur.has("dec"): return []
	var sp: Array = SPECIALS.get(String(s.sty), [])
	if sp.is_empty(): return []
	# defensores físicos: o lance de craque é ganhar a dividida, não finalizar (gols de zagueiro realistas)
	if String(s.pos) in ["Zagueiro", "Volante"] and String(sp[1]) == "shot":
		sp = ["Ganhar no corpo e sair jogando", "def", "for", 0.78]
	for o in cur.dec[1]:
		if String(o[1]) == String(sp[1]) and not (o.size() > 4): return sp
	return []

func _skb(k: String) -> float:
	var b := 0.0
	var tree := PlayerLogic.skill_tree(s)
	for j in tree.size():
		if j < int(s.get("tu", 0)) and (tree[j][1] == k or (tree[j][1] == "*" and minute >= 60 and absi(sc[0] - sc[1]) <= 1)):
			b += float(tree[j][2])
	return b

## Resolve a escolha i do lance atual. Retorna o resultado narrado.
## v20.6: `fk` é o resultado do minigame de falta (FreeKickSys.judge): o ajuste `mod` entra na
## chance do chute e o `risk` diz como a bola se perde se o lance não der certo. Vazio = sem minigame
## (simular o resto, robôs e testes): o lance é igual ao da v20.5.
## v22.3 (Fase 02): `intent` é a intenção da finalização 3D (P3DMatchBridge): direção, altura,
## força, efeito, precisão e tipo de chute. Entra como um ajuste pequeno e determinístico na chance
## (P3DMatchBridge.intent_mod); quem decide continua sendo este motor. Vazio = lance igual ao de antes.
func choose(idx: int, fk: Dictionary = {}, intent: Dictionary = {}) -> Dictionary:
	if cur.is_empty() or not cur.has("dec"): return {}
	var eid := int(cur.get("id", 0))
	if eid > 0 and resolved.has(eid): return {}   # v25.0: o mesmo lance nunca é resolvido duas vezes
	if eid > 0: resolved[eid] = true
	pending = {}
	var off0 := int(st.off)
	var sc0 := [int(sc[0]), int(sc[1])]   # v25.7: placar antes do lance (contexto do gol)
	var sp_opt := special_opt()
	var is_special := idx >= (cur.dec[1] as Array).size() and not sp_opt.is_empty()
	var o: Array = sp_opt if is_special else cur.dec[1][clampi(idx, 0, (cur.dec[1] as Array).size() - 1)]
	var is_pen := o.size() > 4 and String(o[4]) == "pen"
	var tag := String(o[4]) if o.size() > 4 else ""     # "pen", "revide" ou "reclama"
	var sp_kind := String(cur.get("sp", ""))            # "escanteio", "falta", "provocacao" ou ""
	var p := special_prob(o) if is_special else prob(o)
	var use_fk := not fk.is_empty() and sp_kind == "falta" and String(o[1]) == "shot" and not is_special
	if use_fk: p = clampf(p + float(fk.get("mod", 0.0)), 0.03, 0.95)
	var use_intent := not intent.is_empty() and String(o[1]) == "shot" and sp_kind != "falta"
	var imod := P3DMatchBridge.intent_mod(intent, s, o) if use_intent else 0.0
	# v22.4 (Fase 03): passe e drible também recebem a intenção do jogador (ajuste menor, ±6 pontos)
	var play_intent := not intent.is_empty() and String(o[1]) in ["pass", "dribble"] and String(intent.get("kind", "")) == String(o[1]) \
		and sp_kind != "falta" and sp_kind != "escanteio"
	if play_intent and not bool(intent.get("neutral", false)):
		use_intent = true
		imod = P3DPlayBridge.intent_mod(intent, s, o)
	# v22.6 (Fase 04): a defesa também recebe a intenção do jogador (tipo de entrada e tempo do bote,
	# ±6 pontos). Revide, reclamação e bola parada ficam de fora.
	var def_intent := not intent.is_empty() and String(o[1]) == "def" and String(intent.get("kind", "")) == "def" \
		and tag == "" and sp_kind == ""
	if def_intent and not bool(intent.get("neutral", false)):
		use_intent = true
		imod = P3DDefenseBridge.intent_mod(intent, s, o)
	if use_intent: p = clampf(p + imod, 0.03, 0.96)
	var fk_risk := String(fk.get("risk", "")) if use_fk else ""
	var fk_route := String(fk.get("route", "")) if use_fk else ""
	var fk_miss := ""
	var ok := R() < shown_prob(p)
	var av := float(PlayerLogic.attr(s, o[2])) if s.a.has(o[2]) else 60.0
	var en := int(s.en)
	var t := ""
	var why := ""
	var fx := ""
	var expr := "feliz" if ok else "triste"
	var rebound := false
	var saved := false
	var post := false
	match o[1]:
		"shot":
			if ok:
				st.g += 1; sc[0] += 1; fx = "gol"; expr = "comemorando"
				if is_pen: t = "GOL DE PÊNALTI! Você não treme. Placar %d x %d" % [sc[0], sc[1]]
				elif sp_kind == "falta": t = _fk_goal_text(fk_route, bool(fk.get("angle", false)) if use_fk else true) + " Placar %d x %d" % [sc[0], sc[1]]
				elif sp_kind == "escanteio" or cur.get("et", false) and String(o[2]) == "for": t = "GOL DE CABEÇA! Você sobe mais que todo mundo! Placar %d x %d" % [sc[0], sc[1]]
				else: t = "GOL! Você manda pra rede! Placar %d x %d" % [sc[0], sc[1]]
				why = "Finalização afiada." if av >= 75 else ("Boa decisão de chute." if av >= 60 else "Sorte e posicionamento.")
			else:
				fx = "chute"
				# v24.4: o gesto do jogador diz para onde a bola foi. Mirou DENTRO do gol e não marcou:
				# o mais provável é o goleiro pegar (chute no gol), não a bola sair. Mirou fora: erra mais.
				# A chance de gol não muda; só muda o jeito do erro (mesmo número de sorteios).
				var sroll := R()
				if use_intent and not play_intent and not def_intent:
					sroll *= SAVE_ROLL_ON_TARGET if float(intent.get("precision", 0.0)) > 0.0 else SAVE_ROLL_OFF_TARGET
				saved = KeeperSys.is_save(gk, sroll) if not gk.is_empty() else sroll < 0.6
				if fk_risk != "": saved = fk_risk == "defesa"       # v20.6: o minigame diz como a bola se perdeu
				# v24.4: impedimento no chute ficou mais raro (antes 1 em cada 8 chutes de atacante)
				var offside := not is_pen and sp_kind == "" and R() < _offside_ch() * OFFSIDE_SHOT_K
				if offside:
					saved = false
					st.off += 1
					t = _res_txt("offside_shot", "Você sai na cara do gol, mas a bandeira sobe: impedimento.")
				elif is_pen:
					post = not saved and _hits_post(p, idx)
					t = "O goleiro defende o pênalti!" if saved else ("O pênalti explode na trave!" if post else "O pênalti vai para fora!")
				elif sp_kind == "falta":
					fk_miss = "defesa" if saved else (fk_risk if fk_risk != "" else ("barreira" if R() < 0.5 else "fora"))
					if saved: t = _save_txt()
					elif fk_miss == "barreira": t = "A cobrança explode na barreira."
					elif fk_route == "forte": t = "Força demais: a bola vai para a arquibancada."
					else: t = "A bola passa raspando o travessão."
				elif sp_kind == "escanteio": t = _save_txt() if saved else _res_txt("header_over", "A cabeçada sai por cima do gol.")
				else:
					# v22.3: parte dos chutes para fora explode na trave (sem sortear de novo: o resto
					# da partida continua igual, só o jeito do erro muda)
					post = not saved and _hits_post(p, idx)
					t = _save_txt() if saved else (_res_txt("shot_post", "A bola explode na trave!") if post else _res_txt("shot_wide", "A bola sai, por pouco."))
				if use_fk and not offside: why = _fk_why(fk_miss, fk_route)
				elif offside: why = "Saiu antes do passe."
				elif post: why = "Faltou um palmo."
				else: why = ("Finalização fraca." if av < 55 else ("Cansaço prejudicou o chute." if en < 40 else ("Grande goleiro." if saved else "Faltou pontaria.")))
				if saved and not is_pen: rebound = _try_rebound()
				if rebound: t += " A bola sobra na área!"
		"dribble":
			fx = "drible"
			if not ok:
				st.er += 1
				t = _res_txt("dribble_lost", "Você perde a bola no drible.")
				why = "Drible sem qualidade." if av < 55 else ("Pernas pesadas." if en < 35 else "Marcação apertada.")
			elif R() < Difficulty.k(s, "drib") + (av - 60) * 0.002 + (0.12 if is_special else 0.0):
				st.g += 1; sc[0] += 1; fx = "gol"; expr = "comemorando"
				t = "Você passa pelo marcador e marca! Placar %d x %d" % [sc[0], sc[1]]
				why = "Drible + finalização perfeita."
			else:
				st.kp += 1
				t = _res_txt("dribble_ok", "Você passa pelo marcador e cria perigo.")
				why = "Drible de qualidade." if av >= 70 else "Boa movimentação."
		"pass":
			if not ok:
				st.er += 1
				if sp_kind == "" and R() < _offside_ch() * 0.6:
					st.off += 1
					t = "Você acha o passe, mas %s estava impedido." % LeagueSys.teammate(s)
					why = "Passe na hora errada."
				else:
					t = _res_txt("pass_bad", "O passe sai errado e o adversário recupera.")
					why = "Passe impreciso." if av < 55 else ("Falta de concentração." if float(s.mor) < 45 else "Linha de passe fechada.")
			elif R() < Difficulty.k(s, "assist") + (av - 60) * 0.0025 + (0.12 if is_special else 0.0):
				st.a += 1; sc[0] += 1; fx = "assist"; expr = "comemorando"
				t = "Passe perfeito! %s marca. Assistência! Placar %d x %d" % [LeagueSys.teammate(s), sc[0], sc[1]]
				why = "Visão e precisão excelentes."
			else:
				st.kp += 1
				t = _res_txt("pass_ok", "Bom passe, o time mantém a pressão.")
				why = "Passe bem medido." if av >= 68 else "Posse mantida."
		"def":
			fx = "defesa"
			if tag == "revide":
				# revidar não vale gol contra: o risco é o cartão (resolvido abaixo)
				expr = "irritado"
				t = "Você responde no corpo." if ok else "Você revida e o árbitro marca falta contra você."
				why = "Não levou desaforo para casa." if ok else "Perdeu a cabeça."
			elif ok:
				st.tk += 1
				t = _res_txt("def_ok", "Você corta a jogada com precisão.")
				why = "Leitura e desarme impecáveis." if av >= 70 else "Boa cobertura."
			else:
				st.er += 1
				if _def_fail_goal():
					sc[1] += 1
					t = "Você falha e o adversário marca. Placar %d x %d" % [sc[0], sc[1]]
					why = "Erro de posicionamento." if av < 55 else "Superado no 1x1."
				else:
					t = _res_txt("def_fail_saved", "Você falha, mas o time se recupera a tempo.")
					why = "Recuperação coletiva."
		_:
			expr = "confiante" if ok else "pensativo"
			if sp_kind == "provocacao" and tag != "reclama":
				t = "Você não cai na provocação e o marcador perde a paciência." if ok else "Você segura a raiva, mas perde a concentração no lance."
				why = "Cabeça fria." if ok else "A provocação mexeu com você."
				if ok: PlayerLogic.ch(s, {"conf": 1}, "")
			elif tag == "reclama":
				t = "O árbitro escuta e adverte o adversário." if ok else "O árbitro não gosta da reclamação."
				why = "Conversa na medida." if ok else "Reclamação demais."
			else:
				t = _res_txt("hold_ok", "Decisão segura, o time respira.") if ok else _res_txt("hold_lost", "A posse é perdida, mas sem perigo.")
				why = "Leitura de jogo." if ok else "Pressão do adversário."
	# v25.7: o gol do lance do jogador (ou o que ele deixou passar) também diz o que significa
	var gg := 0 if int(sc[0]) > int(sc0[0]) else (1 if int(sc[1]) > int(sc0[1]) else -1)
	if gg >= 0: t += player_goal_ctx(gg, sc0)
	# v20.5: cartões ligados ao temperamento (traços e moral). Revidar e reclamar também pesam.
	var tm := temper_mult()
	var card_ch := 0.0
	var direct_red := false
	if tag == "revide":
		card_ch = 0.45 * tm
		direct_red = R() < 0.06 * tm
		if ok and not direct_red: t = "Você responde no corpo e ganha a dividida." + ("" if R() < 0.5 else " O estádio inteiro reage.")
	elif tag == "reclama" and not ok: card_ch = 0.5 * tm
	elif o[1] == "def" and not ok:
		# v22.6: o tipo de entrada (carrinho, bote, interceptação...) pesa no MESMO risco de antes;
		# sem intenção da defesa 3D o peso é 1.0 (igual à v22.5). A sequência de sorteios não muda.
		var dmul := P3DDefenseBridge.foul_mult(intent) if def_intent else 1.0
		card_ch = minf(0.22 * tm * dmul, 0.6)
		direct_red = R() < 0.012 * tm * dmul
	if direct_red:
		st.red = 1
		out = true
		fx = "vermelho"; expr = "irritado"
		s.susp = maxi(int(s.get("susp", 0)), 2)
		t += " Cartão vermelho direto!"
		why = "Perdeu a cabeça." if tag == "revide" else "Entrada violenta."
		NewsSys.add(s, "%s é expulso direto contra o %s." % [s.n, opp], "polemica")
		PlayerLogic.ch(s, {"coach": -5}, "Vermelho direto contra o " + opp)
	elif card_ch > 0.0 and R() < card_ch:
		st.yc += 1
		fx = "amarelo"; expr = "irritado"
		t += " Cartão amarelo!"
		s.yc = int(s.get("yc", 0)) + 1
		if int(st.yc) >= 2:
			st.red = 1
			out = true
			fx = "vermelho"
			s.susp = maxi(int(s.get("susp", 0)), 1)
			t += " Segundo amarelo: você é expulso!"
			NewsSys.add(s, "%s é expulso contra o %s." % [s.n, opp], "polemica")
			PlayerLogic.ch(s, {"coach": -3}, "Expulsão contra o " + opp)
		elif int(s.yc) >= 3:
			s.yc = 0
			s.susp = maxi(int(s.get("susp", 0)), 1)
			t += " Terceiro amarelo: suspensão."
	# v16: o lance mexe no ritmo, no fôlego, na leitura da defesa e na barra da jogada especial
	var kk: String = "pen" if is_pen else String(o[1])
	# v26.0: segurar a bola é a saída segura: não esquenta o ritmo nem "apaga" a leitura da defesa
	rhythm = next_rhythm(rhythm, ok, kk)
	fol = maxf(10.0, fol - float(FOL_COST.get(kk, 2.0)) * (1.3 if weather == "calor" else 1.0))
	if kk != "hold": recent.append(kk)
	if is_special:
		special = 0.0
		special_used = true
	elif ok and kk != "hold":
		special = minf(100.0, special + 34.0)
	var r := {"m": minute, "mt": minute_txt, "ok": ok, "t": t, "why": why, "fx": fx, "expr": expr, "choice": o[0], "p": p, "special": is_special, "rhythm": rhythm, "rebound": rebound, "sp": sp_kind, "off": int(st.off) > off0}
	if String(o[1]) == "shot":
		r.saved = saved
		r.post = post
	if use_intent: r.intent = {"type": String(intent.get("type", "")), "mode": String(intent.get("mode", "")), "mod": imod}
	if String(o[1]) in ["pass", "dribble"]:
		var ptype := String(intent.get("type", "")) if play_intent else ""
		if ptype == "": ptype = P3DPlayBridge.type_of(String(o[0]), String(o[1]))
		r.play = _play_info(String(o[1]), ok, fx, idx, p, ptype, int(st.off) > off0, play_intent)
	if r.has("play") and bool(r.play.chain): r.t = String(r.t) + " A jogada abre espaço para você finalizar!"
	if String(o[1]) == "def" and tag == "" and sp_kind == "":
		var dtype := String(intent.get("type", "")) if def_intent else ""
		if dtype == "": dtype = P3DDefenseBridge.type_of(String(o[0]))
		r.defense = _def_info(ok, fx, idx, p, dtype, "adversário marca" in t, def_intent)
		if bool(r.defense.chain): r.t = String(r.t) + " A bola recuperada vira contra-ataque!"
	if r.has("play") and fx == "assist" and "Passe perfeito! " in t: r.play.mate = t.get_slice("Passe perfeito! ", 1).get_slice(" marca", 0)
	if sp_kind == "falta" and String(o[1]) == "shot": r.fk = {"route": fk_route, "miss": fk_miss, "angle": bool(fk.get("angle", false)), "mod": float(fk.get("mod", 0.0)) if use_fk else 0.0, "used": use_fk}
	if fx in ["gol", "assist"] or (ok and o[1] in ["shot", "dribble"]) or "adversário marca" in t:
		highlights.append({"m": minute, "kind": "pen" if is_pen else String(o[1]), "ok": ok, "scored": fx in ["gol", "assist"], "conceded": "adversário marca" in t,
			"t": ("GOL de %s!" % s.nick) if fx == "gol" else (("Assistência de %s" % s.nick) if fx == "assist" else ("%s: %s" % [o[0], t.get_slice("!", 0).get_slice(".", 0)]))})
	narr.append({"m": minute, "mt": minute_txt, "t": "%s → %s: %s (%s)" % [cur.dec[0], o[0], t, why], "fx": fx, "player": true, "id": eid, "kind": "pen" if is_pen else String(o[1])})
	r.id = eid
	cur = {}
	return r

## v20.6: narração do gol de falta conforme o caminho da bola no minigame.
static func _fk_goal_text(route: String, angle: bool) -> String:
	match route:
		"contorna": return "GOLAÇO DE FALTA! A bola contorna a barreira e morre no canto!"
		"por_baixo": return "GOL DE FALTA! A barreira pula e a bola passa por baixo!"
		"barreira": return "GOL DE FALTA! A bola desvia na barreira e engana o goleiro!"
		"fraco": return "GOL DE FALTA! A bola vai devagar, mas o goleiro aceita!"
		"forte": return "GOLAÇO DE FALTA! Uma bomba que o goleiro nem vê!"
		"por_cima": return "GOLAÇO DE FALTA! Por cima da barreira, no ângulo!" if angle else "GOLAÇO DE FALTA! Por cima da barreira e na rede!"
	return "GOLAÇO DE FALTA! Por cima da barreira, no ângulo!"

## v20.6: explicação do erro na falta (mostra ao jogador o que o minigame avaliou).
static func _fk_why(miss: String, route: String) -> String:
	if route == "fraco": return "Faltou força: a bola chegou fácil."
	if route == "forte": return "Força demais."
	match miss:
		"barreira": return "A barreira pulou na hora certa." if route == "por_cima" else "Faltou efeito para contornar a barreira."
		"fora": return "Sem efeito, a bola não desceu." if route == "por_cima" else "Faltou pontaria."
		"defesa": return "Bateu no canto do goleiro."
	return "Faltou pontaria."

## v20.5: risco de cartão pelo temperamento. Temperamental e moral baixa aumentam; disciplinado e frio diminuem.
func temper_mult() -> float:
	var tr: Array = s.get("traits", [])
	var k := 1.0
	if "Temperamental" in tr: k *= 1.8 if float(s.mor) < 50 else 1.5
	if "Disciplinado" in tr: k *= 0.6
	if "Frio" in tr: k *= 0.8
	if float(s.mor) < 35: k *= 1.2
	return k

## v22.3: a bola que sai acerta a trave? Decidido por um resumo do estado do lance (hash), SEM chamar
## R(): a sequência de sorteios da partida fica igual à de antes. ~18% dos chutes para fora.
const POST_PCT := 18
func _hits_post(p: float, idx: int) -> bool:
	return posmod(hash([minute, sc[0], sc[1], i, idx, int(round(p * 1000.0)), int(st.g), int(st.off)]), 100) < POST_PCT

## v20.5: chance de a jogada de ataque morrer em impedimento (quem vive na última linha cai mais).
## v24.4: ajustes do chute que não vira gol (só o tipo do erro; a chance de gol é a mesma).
const SAVE_ROLL_ON_TARGET := 0.55    # mirou no gol: o sorteio da defesa fica ~1,8x mais fácil de cair em DEFESA
const SAVE_ROLL_OFF_TARGET := 1.3    # mirou fora do gol: mais bola para fora
const OFFSIDE_SHOT_K := 0.6

func _offside_ch() -> float:
	return float({"Atacante": 0.18, "Meia": 0.08, "Volante": 0.03, "Zagueiro": 0.02}.get(String(s.pos), 0.06))

## v20.0: ajuste do goleiro adversário no pênalti durante a partida.
func _gk_pen() -> float:
	return KeeperSys.pen_mod(gk) if not gk.is_empty() else 0.0

## v22.4 (Fase 03): o que aconteceu na jogada de passe ou drible (para a cena 3D e a narração).
## A disputa e a "jogada armada" saem de um resumo do estado (hash), SEM chamar R(): a sequência
## de sorteios da partida não muda. Uma jogada que criou perigo pode virar chance de finalização
## logo em seguida (no máximo CHAIN_MAX por partida): o lance entra na fila como o rebote.
## Só acontece em jogada feita na cena 3D (in3d): no minicampo e na simulação a partida é a de antes.
func _play_info(kind: String, ok: bool, fx: String, idx: int, p: float, type: String, offside: bool, in3d: bool) -> Dictionary:
	var h := hash([minute, sc[0], sc[1], i, idx, int(round(p * 1000.0)), int(st.er), int(st.kp), kind])
	var dispute := P3DPlayBridge.dispute_of(kind, ok, type, h, offside)
	var chain := false
	if in3d and ok and not (fx in ["gol", "assist"]) and not out and minute <= 88 and chain_used < P3DPlayBridge.CHAIN_MAX \
			and posmod(h / 100, 100) < P3DPlayBridge.CHAIN_PCT:
		var pool: Array = (Data.match_events.get("special", {}) as Dictionary).get("buildup", [])
		if not pool.is_empty():
			chain = true
			chain_used += 1
			ev.insert(i, {"id": _new_id(), "m": minute, "dec": pool[posmod(h, pool.size())], "chain": true})
	return {"kind": kind, "type": type, "dispute": dispute, "chain": chain, "mate": _mate_of(h, fx)}

## v22.6 (Fase 04): o que aconteceu no lance defensivo (para a cena 3D e a narração).
## Como o lance aparece (desarme, carrinho, goleiro, cobertura...) e o goleiro do seu time saem de
## um resumo do estado (hash), SEM chamar R(): a sequência de sorteios da partida não muda.
## Uma bola recuperada na cena 3D pode virar CONTRA-ATAQUE: o próximo lance é uma chance de
## jogada/finalização (Fases 03 e 02), no mesmo limite por partida da Fase 03 (chain_used).
## Só acontece em lance feito na cena 3D (in3d): no minicampo e na simulação a partida é a de antes.
func _def_info(ok: bool, fx: String, idx: int, p: float, type: String, conceded: bool, in3d: bool) -> Dictionary:
	var h := hash([minute, sc[0], sc[1], i, idx, int(round(p * 1000.0)), int(st.tk), int(st.er), "def"])
	var outcome := P3DDefenseBridge.outcome_name(ok, type, conceded, fx, h)
	var keeper := ""
	var dist := ""
	if outcome in ["GOLEIRO", "GOL_SOFRIDO"]:
		var own := P3DDefenseBridge.own_keeper(String(s.get("club", "")), T)
		keeper = P3DDefenseBridge.keeper_action(own, h) if outcome == "GOLEIRO" else ("mergulho" if posmod(h, 2) == 0 else "rasteira")
		if outcome == "GOLEIRO": dist = P3DDefenseBridge.distribution_of(keeper, h)
	var chain := false
	if in3d and ok and not out and minute <= 88 and chain_used < P3DPlayBridge.CHAIN_MAX \
			and posmod(h / 100, 100) < P3DDefenseBridge.COUNTER_PCT:
		var sp: Dictionary = Data.match_events.get("special", {})
		var pool: Array = sp.get("counter", sp.get("buildup", []))
		if not pool.is_empty():
			chain = true
			chain_used += 1
			ev.insert(i, {"id": _new_id(), "m": minute, "dec": pool[posmod(h, pool.size())], "chain": true})
	return {"kind": "def", "type": type, "outcome": outcome, "keeper": keeper, "dist": dist, "chain": chain, "in3d": in3d}

## Companheiro da jogada: um do elenco escolhido pelo resumo do lance (sem sortear).
## Na assistência, choose() troca pelo nome que a narração citou.
func _mate_of(h: int, fx: String) -> String:
	var sq: Array = []
	for p in s.get("squad", []):
		if String(p.get("pos", "")) != "Goleiro": sq.append(p)
	if sq.is_empty(): return "seu companheiro"
	return String(sq[posmod(h, sq.size())].n).get_slice(" ", 0)

## v20.0: depois de uma defesa, a bola pode sobrar: um lance curto de segunda bola entra
## logo em seguida (no máximo um por partida, nunca nos acréscimos nem expulso).
func _try_rebound() -> bool:
	if rebound_used or out or minute > 88 or gk.is_empty(): return false
	var pool: Array = (Data.match_events.get("special", {}) as Dictionary).get("rebound", [])
	if pool.is_empty() or R() >= KeeperSys.rebound_chance(gk): return false
	rebound_used = true
	ev.insert(i, {"id": _new_id(), "m": minute, "dec": PlayerLogic.pick(pool), "rebound": true})
	return true

## Intervalo: escolha de postura para o 2º tempo.
func halftime(idx: int) -> String:
	ht_done = true
	pending = {}
	var op: Array = Data.match_events.halftime[clampi(idx, 0, 2)]
	var fx: Dictionary = op[1]
	match op[2]:
		"ofensivo": tb += 0.02
		"poupar":
			s.en = mini(100, int(s.en) + 8)
			fol = minf(100.0, fol + HT_REST_FOL)   # v26.0: o descanso vale no 2º tempo (antes só depois do jogo)
		_: pass
	if fx.has("conf"): PlayerLogic.ch(s, {"conf": fx.conf}, "")
	if fx.has("coach"): PlayerLogic.ch(s, {"coach": fx.coach}, "Seguiu a orientação no intervalo")
	cur = {}
	return "Você decidiu: %s." % op[0]

## v26.4: o atleta decide sozinho. Valor de uma opção (gol = 1): chute e pênalti valem a chance;
## drible e passe valem a chance vezes a parte que vira gol (pela dificuldade); na defesa, errar
## custa mais do que acertar rende. É a política que deu a melhor nota em policy_sim (300 jogos).
func auto_value(o: Dictionary) -> float:
	var p := float(o.get("p", 0.0))
	match String(o.get("kind", "")):
		"shot", "pen": return p
		"dribble": return p * (Difficulty.k(s, "drib") + 0.12)
		"pass": return p * (Difficulty.k(s, "assist") + 0.1)
		"def": return p * 0.15 - (1.0 - p) * 0.48
		_: return p * 0.05

## v26.4: índice da opção que o atleta escolhe no lance (o de maior valor; empate fica com a
## primeira). Não sorteia nada: a partida continua com o mesmo sorteio de antes.
func auto_pick(r: Dictionary) -> int:
	var opts: Array = r.get("opts", [])
	var best := 0
	var bv := -INF
	for j in opts.size():
		var v := auto_value(opts[j])
		if v > bv:
			bv = v
			best = j
	return best

## v26.4: escolha do intervalo sem toque: cansado poupa energia; perdendo, pede a bola; senão,
## segue a orientação do técnico (mesma ordem de Data.match_events.halftime).
func auto_halftime() -> int:
	if fol < 55.0: return 2
	if int(sc[0]) < int(sc[1]): return 0
	return 1

## Simula o resto da partida escolhendo a opção mais provável em cada lance.
func simulate_rest() -> void:
	while true:
		var r := advance()
		if r.kind == "end": break
		if r.kind == "halftime": halftime(1); continue
		var best := 0
		for j in r.opts.size():
			if r.opts[j].p > r.opts[best].p: best = j
		choose(best)

## Encerra: nota, XP, estatísticas, consequências e tabela.
func finish() -> Dictionary:
	if finished: return summary
	finished = true
	var w: bool = sc[0] > sc[1]
	var d: bool = sc[0] == sc[1]
	var conceded: int = sc[1]
	var clean := conceded == 0
	var r := 6.0 + (0.25 if w else (0.0 if d else -0.25))
	match String(s.pos):
		"Atacante": r += 1.0 * st.g + 0.65 * st.a + 0.25 * st.kp + 0.1 * st.tk - 0.45 * st.er - 0.3 * st.yc
		"Meia": r += 0.75 * st.g + 0.85 * st.a + 0.4 * st.kp + 0.2 * st.tk - 0.4 * st.er - 0.25 * st.yc
		"Volante": r += 0.55 * st.g + 0.65 * st.a + 0.2 * st.kp + 0.65 * st.tk + (0.65 if clean else (0.3 if conceded == 1 else 0.0)) - 0.4 * st.er - 0.3 * st.yc
		_: r += 0.35 * st.g + 0.45 * st.a + 0.15 * st.kp + 0.75 * st.tk + (0.9 if clean else (0.45 if conceded == 1 else (0.1 if conceded == 2 else -0.2 * (conceded - 2)))) - 0.45 * st.er - 0.3 * st.yc
	if st.red: r -= 1.2
	if benched: r = lerpf(6.0, r, 0.6)
	r = snappedf(clampf(r, 3.0, 10.0), 0.1)
	var lb := "Péssima atuação" if r < 4 else ("Atuação ruim" if r < 5.5 else ("Regular" if r < 6.5 else ("Boa atuação" if r < 7.5 else ("Grande atuação" if r < 8.5 else "Atuação espetacular"))))
	var lv := int(s.lvl)
	var x: int = int(round(r * 8)) + st.g * 15 + st.a * 10 + (20 if w else 0)
	PlayerLogic.gain_xp(s, x)
	s.gm = int(s.gm) + 1
	s.g = int(s.g) + st.g
	s["as"] = int(s["as"]) + st.a
	s.rs = float(s.rs) + r
	s.lastR = r
	s.mins = int(s.get("mins", 0)) + (45 if benched else (70 if subbed_off else 90))
	if not benched: s.starts = int(s.get("starts", 0)) + 1
	if r >= 8.0: s.motm = int(s.get("motm", 0)) + 1
	if st.g >= 3: s.hat = int(s.get("hat", 0)) + 1
	var sea: Dictionary = s.season_stats
	sea.gm = int(sea.gm) + 1; sea.g = int(sea.g) + st.g; sea["as"] = int(sea["as"]) + st.a; sea.rs = float(sea.rs) + r
	var form: Array = s.get("form", [])
	form.append(r)
	s.form = form.slice(-5)
	var ctx := "Atuação nota %.1f contra o %s" % [r, opp]
	PlayerLogic.ch(s, {"mor": round((r - 6) * 4), "conf": round((r - 6) * 3), "rep": (r - 6.0) * 1.6 + st.g * 1.2 + st.a * 0.7, "pop": (r - 6) * 1.5 + st.g * 1.5 + st.a * 0.7}, "")
	PlayerLogic.ch(s, {"coach": round((r - 6) * 2)}, ctx)
	RelationshipSys.change(s, "team", 2.0 if w else (-1.0 if not d else 0.0), "Resultado contra o " + opp)
	var bonus := (400 if w else 150) + int(float(s.sal) * (0.2 if w else 0.0))
	if s.stage != "pro": bonus = int(bonus * (0.25 if s.stage == "sub17" else 0.5))   # bicho da base é simbólico
	s.money = float(s.money) + bonus
	FinanceSys.record(s, bonus, "Bicho da partida")
	if comp == "selecao":
		s.nt.gm = int(s.nt.gm) + 1
		s.nt.g = int(s.nt.g) + st.g
	# notícias da partida
	if int(s.gm) == 1: NewsSys.add(s, "%s faz sua estreia pelo %s." % [s.n, _us()], "carreira")
	if st.g >= 1 and int(s.g) == st.g: NewsSys.add(s, "%s marca seu primeiro gol!" % s.n, "partida")
	if st.g >= 3: NewsSys.add(s, "HAT-TRICK! %s marca %d gols contra o %s." % [s.n, st.g, opp], "premio")
	elif r >= 8: NewsSys.add(s, "%s BRILHA: melhor em campo contra o %s." % [String(s.n).to_upper(), opp], "partida")
	elif r < 5: NewsSys.add(s, "%s é criticado após atuação contra o %s." % [s.n, opp], "derrota")
	var inj := 0
	EquipSys.wear(s, "match")
	if R() < (0.04 + (0.1 if int(s.en) < 40 else 0.0) + MedicalSys.rush_risk(s)) * Difficulty.k(s, "inj") * EquipSys.injury_mult(s):
		inj = 7 * (1 + rng.randi_range(0, 2)) + (7 if s.get("rush", false) else 0)
		MedicalSys.injure(s, inj, "Partida contra o " + opp)
		NewsSys.add(s, "%s se lesiona e ficará %d dias fora." % [s.n, inj], "lesao")
	SocialSys.react(s, r, st)
	if inj == 0: s.rush = false
	s.en = maxi(0, int(s.en) - (34 if weather == "calor" else 28))
	s.tb = 0.0
	PersonalSys.mark_used(s)
	if comp == "liga":
		LeagueSys.play_round(s, sc[0], sc[1], int(st.g))
	var team := team_ratings(w, d, r)
	highlights.sort_custom(func(a, b): return int(a.m) < int(b.m))
	summary = {"stats": match_stats(), "highlights": highlights.slice(0, 6), "weather": weather, "night": night, "team": team, "r": r, "lb": lb, "x": x, "w": w, "d": d, "sc": sc.duplicate(), "st": st.duplicate(), "opp": opp, "comp": comp,
		"inj": inj, "lvl_up": int(s.lvl) > lv, "home": home, "benched": benched}
	return summary

## Notas dos 10 companheiros titulares + a sua (para o fim de jogo).
func team_ratings(w: bool, d: bool, my_r: float) -> Array:
	var out := [{"n": String(s.nick), "pos": String(s.pos), "r": my_r, "me": true}]
	var by_pos := {}
	for p in s.get("squad", []):
		if not by_pos.has(p.pos): by_pos[p.pos] = []
		by_pos[p.pos].append(p)
	var need := {"Goleiro": 1, "Zagueiro": 2, "Lateral": 2, "Volante": 1, "Meia": 2, "Atacante": 1, "Ponta": 2}
	var mine: String = s.pos
	if need.has(mine): need[mine] = int(need[mine]) - 1
	for pos in need:
		var cand: Array = (by_pos.get(pos, []) as Array).duplicate()
		cand.sort_custom(func(a, b): return int(a.ovr) > int(b.ovr))
		for i in mini(int(need[pos]), cand.size()):
			var p: Dictionary = cand[i]
			var base := 6.0 + (0.35 if w else (0.0 if d else -0.35)) + (int(p.ovr) - 60) * 0.02 + rng.randfn(0.0, 0.55)
			if pos == "Goleiro" and sc[1] == 0: base += 0.5
			out.append({"n": String(p.n).get_slice(" ", 0), "pos": pos, "r": snappedf(clampf(base, 4.0, 9.6), 0.1)})
	out.sort_custom(func(a, b): return float(a.r) > float(b.r))
	return out

## Estatísticas de TV (posse, finalizações, no gol, escanteios, faltas, cartões), coerentes com o placar.
func match_stats() -> Dictionary:
	var pos := clampi(50 + int(round((T - O) * 1.2)) + rng.randi_range(-5, 5) + (3 if home else -3) + (4 if role == "ataque" else (-3 if role == "marcacao" else 0)), 30, 70)
	var on0: int = sc[0] + int(st.kp / 2) + rng.randi_range(1, 3)
	var on1: int = sc[1] + rng.randi_range(1, 3)
	var sh0 := on0 + rng.randi_range(3, 7) + int((pos - 50) / 8)
	var sh1 := on1 + rng.randi_range(3, 7) - int((pos - 50) / 8)
	return {"Posse de bola": [pos, 100 - pos], "Finalizações": [maxi(sh0, on0), maxi(sh1, on1)], "Chutes no gol": [on0, on1],
		"Escanteios": [rng.randi_range(2, 8) + int((pos - 50) / 10), rng.randi_range(2, 8) - int((pos - 50) / 10)],
		"Faltas": [rng.randi_range(8, 16), rng.randi_range(8, 16)], "Cartões": [int(st.yc) + int(st.red) + rng.randi_range(0, 2), rng.randi_range(0, 3) + (1 if opp_red else 0)],
		"Impedimentos": [int(st.off) + rng.randi_range(0, 2), rng.randi_range(0, 3)]}
