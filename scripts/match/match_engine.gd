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
var st := {"g": 0, "a": 0, "kp": 0, "er": 0, "tk": 0, "yc": 0, "red": 0}
var narr: Array = []
var cur: Dictionary = {}
var out := false
var benched := false
var subbed_off := false
var tb := 0.0
var ht_done := false
var finished := false
var summary: Dictionary = {}
var rng := RandomNumberGenerator.new()
var round_idx := -1
var role := "plano"
var weather := "sol"     # sol | nublado | chuva | calor
var night := false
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
var added := 0             # v20.4: minutos de acréscimo anunciados pelo quarto árbitro
var offsides := 0          # v20.6: impedimentos marcados contra você na partida (vai para as estatísticas)
const FOL_COST := {"shot": 3.0, "dribble": 7.0, "pass": 2.0, "def": 6.0, "hold": 1.0, "pen": 2.0}
const SPECIALS := {"Finalizador": ["Finalização de craque", "shot", "fin", 0.5], "Driblador": ["Elástico e arrancada", "dribble", "dri", 0.6],
	"Armador": ["Passe de trivela no espaço", "pass", "vis", 0.72], "Velocista": ["Arrancada fulminante", "dribble", "vel", 0.6],
	"Defensor": ["Desarme cirúrgico", "def", "mar", 0.78], "Físico": ["Ganhar no corpo e finalizar", "shot", "for", 0.48]}
var highlights: Array = []   # [{m, kind, ok, scored, conceded, t}] para o replay   # ataque | plano | marcacao (combinado com o técnico antes do jogo)

func _init(state: Dictionary, entry: Dictionary) -> void:
	s = state
	comp = entry.get("comp", "liga")
	rng.seed = hash([int(s.seas), int(s.day), String(s.n)])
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
	tb = float(s.get("tb", 0.0)) + RelationshipSys.partner_bonus(s)
	role = String(s.get("match_role", "plano"))
	night = CalendarSys.kickoff(entry) >= "20:00"
	var wq := rng.randf()
	weather = "chuva" if wq < 0.2 else ("nublado" if wq < 0.45 else ("calor" if wq < 0.6 and not night else "sol"))
	fol = clampf(float(s.en), 20.0, 100.0)
	var wk: Array = {"Atacante": ["shot", "dribble", "dribble", "pass"], "Meia": ["pass", "dribble", "shot", "pass"],
		"Volante": ["def", "pass", "def", "dribble"], "Zagueiro": ["def", "def", "pass", "pass"]}.get(String(s.pos), ["pass", "dribble", "shot", "def"])
	weak = String(wk[rng.randi() % wk.size()])
	gk = KeeperSys.of(opp, O)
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
	ev.append({"m": 45, "ht": true, "t": "Intervalo. O técnico reúne o grupo no vestiário."})
	for _k in _pois(l1): ev.append({"m": 2 + rng.randi_range(0, 86), "goal": 0})
	for _k in _pois(l2): ev.append({"m": 2 + rng.randi_range(0, 86), "goal": 1})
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
	if comp != "liga" or R() < 0.12:
		# último lance: sorteado entre vários (formato antigo, uma jogada só, continua aceito)
		var lp: Array = me_d.last_play
		var last_dec: Array = lp if (lp.size() > 0 and lp[0] is String) else PlayerLogic.pick(lp)
		ev.append({"m": 88 + rng.randi_range(0, 2), "dec": last_dec, "last": true})
	# narração: clima do jogo, torcida (casa/fora) e quase-gols dos dois lados
	var fl: Array = (me_d.flavor as Array).duplicate()
	fl.append_array(me_d.get("flavor_home" if home else "flavor_away", []))
	for _k in rng.randi_range(2, 3):
		if fl.is_empty(): break
		ev.append({"m": 6 + rng.randi_range(0, 80), "t": fl.pop_at(rng.randi() % fl.size())})
	var cf: Array = (me_d.get("chances_for", []) as Array).duplicate()
	var ca: Array = (me_d.get("chances_against", []) as Array).duplicate()
	for _k in mini(3, _pois(clampf(0.9 * T / O, 0.3, 2.0))):
		if cf.is_empty(): break
		ev.append({"m": 4 + rng.randi_range(0, 84), "t": cf.pop_at(rng.randi() % cf.size()), "chance": 0})
	for _k in mini(3, _pois(clampf(0.9 * O / T, 0.3, 2.0))):
		if ca.is_empty(): break
		ev.append({"m": 4 + rng.randi_range(0, 84), "t": ca.pop_at(rng.randi() % ca.size()), "chance": 1})
	if int(s.en) < 50 and R() < 0.3:
		ev.append({"m": 55 + rng.randi_range(0, 15), "t": "Você sente o cansaço nas pernas. O físico começa a pesar."})
	if RivalSys.is_rival_team(s, opp):
		ev.append({"m": 5, "t": "%s, seu rival, te encara no túnel. Clássico pessoal." % s.rv.n})
	# v20.4: bolas paradas como lances próprios (escanteio e falta perigosa) e impedimento narrado
	var sp_d: Dictionary = me_d.get("setpieces", {})
	if not sp_d.is_empty():
		var sp_cf: Array = (sp_d.get("corner_for", []) as Array).duplicate()
		if not sp_cf.is_empty() and R() < clampf(0.45 + (T - O) * 0.012, 0.25, 0.7):
			ev.append({"m": rng.randi_range(10, 84), "dec": sp_cf.pop_at(rng.randi() % sp_cf.size()), "set": "escanteio"})
		if not sp_cf.is_empty() and R() < 0.3:
			ev.append({"m": rng.randi_range(10, 84), "dec": sp_cf.pop_at(rng.randi() % sp_cf.size()), "set": "escanteio"})
		var sp_ca: Array = (sp_d.get("corner_against", []) as Array).duplicate()
		if not sp_ca.is_empty() and R() < 0.3:
			ev.append({"m": rng.randi_range(10, 84), "dec": sp_ca.pop_at(rng.randi() % sp_ca.size()), "set": "escanteio"})
		var ff: Array = (sp_d.get("free_for", []) as Array).duplicate()
		if not ff.is_empty() and R() < 0.4:
			ev.append({"m": rng.randi_range(12, 82), "dec": ff.pop_at(rng.randi() % ff.size()), "set": "falta"})
		var off: Array = (sp_d.get("offside", []) as Array).duplicate()
		# quem lê o jogo (dec) cai menos em impedimento
		if not off.is_empty() and R() < clampf(0.5 - (float(PlayerLogic.attr(s, "dec")) - 60) * 0.006, 0.15, 0.6):
			ev.append({"m": rng.randi_range(6, 86), "t": String(off[rng.randi() % off.size()]), "fx": "impedimento"})
			offsides += 1
	# v20.4: acréscimos anunciados e, às vezes, um susto no fim
	added = rng.randi_range(2, 5)
	ev.append({"m": 90, "t": "O quarto árbitro indica %d minuto%s de acréscimo." % [added, "" if added == 1 else "s"], "fx": "acrescimos"})
	if R() < 0.35:
		var for_us := R() < 0.6
		var pool_late: Array = (me_d.get("chances_for" if for_us else "chances_against", []) as Array).duplicate()
		if not pool_late.is_empty():
			ev.append({"m": 90 + added - 1, "t": String(pool_late.pop_at(rng.randi() % pool_late.size())), "chance": 0 if for_us else 1})
	# titularidade depende da confiança do técnico; energia baixa = substituição
	if comp != "selecao":
		if float(s.coach) < 35:
			benched = true
			ev = ev.filter(func(e): return not (e.has("dec") and int(e.m) < 46))
			ev.append({"m": 2, "t": "Você começa no banco de reservas e entra no segundo tempo."})
		if int(s.en) < 30:
			subbed_off = true
			ev = ev.filter(func(e): return not (e.has("dec") and int(e.m) >= 70))
			ev.append({"m": 70, "t": "Cansado, você é substituído e assiste ao fim do jogo do banco."})
	ev.sort_custom(func(a, b): return int(a.m) < int(b.m))

## Guarda os lances usados (por posição) para não repetirem nas próximas partidas.
func _remember(used: Array, pool_size: int) -> void:
	if not s.has("dec_seen") or not (s.dec_seen is Dictionary): s.dec_seen = {}
	var k := String(s.pos)
	var lst: Array = s.dec_seen.get(k, [])
	lst.append_array(used)
	var keep := maxi(0, pool_size - int(Data.match_events.slots.size()) - 2)
	while lst.size() > keep: lst.pop_front()
	s.dec_seen[k] = lst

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
		minute = int(e.m)
		if e.has("goal"):
			var g := int(e.goal)
			sc[g] += 1
			var who := LeagueSys.teammate(s) if g == 0 else ""
			highlights.append({"m": minute, "kind": "shot" if rng.randf() < 0.6 else "pass", "ok": g == 0, "scored": g == 0, "conceded": g == 1,
				"t": ("GOL do %s — %s" % [_us(), who]) if g == 0 else ("Gol do %s" % opp)})
			_say({"m": minute, "t": ("GOL do %s! %s marca. Placar %d x %d" % [_us(), who, sc[0], sc[1]]) if g == 0 else ("Gol do %s. Placar %d x %d" % [opp, sc[0], sc[1]]), "goal": g, "fx": "gol" if g == 0 else ""})
		elif e.get("ht", false):
			_say({"m": 45, "t": e.t, "fx": "apito"})
			if not ht_done:
				cur = e
				return {"kind": "halftime", "m": 45, "t": "Intervalo: %s %d x %d %s. O que você faz?" % [_us(), sc[0], sc[1], opp], "opts": Data.match_events.halftime}
		elif e.has("t"):
			var it := {"m": minute, "t": e.t, "fx": e.get("fx", "")}
			if e.has("chance"):
				it.chance = int(e.chance)
				it.fx = "chute" if int(e.chance) == 0 else "defesa"
			elif "falta" in String(e.t): it.fx = "falta"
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
				var p := prob(o)
				var kd: String = "pen" if (o.size() > 4 and String(o[4]) == "pen") else String(o[1])
				var tags := []
				var setk := String(e.get("set", ""))
				if setk != "": tags.append(setk.to_upper())
				if kd == weak: tags.append("PONTO FRACO")
				if _reps(kd) > 0: tags.append("DEFESA JÁ LEU")
				opts.append({"t": o[0], "kind": kd, "attr": o[2], "p": p, "label": chance_label(p), "tags": tags})
			var sp := special_opt()
			if not sp.is_empty():
				var spp := special_prob(sp)
				opts.append({"t": "★ " + String(sp[0]), "kind": String(sp[1]), "attr": sp[2], "p": spp, "label": chance_label(spp), "tags": ["JOGADA ESPECIAL"], "special": true})
			return {"kind": "decision", "m": minute, "t": _narrate(String(d[0])), "opts": opts, "last": e.get("last", false), "set": String(e.get("set", ""))}
	_say({"m": 90 + added, "t": "Fim de jogo. %s %d x %d %s." % [_us(), sc[0], sc[1], opp], "fx": "apito"})
	return {"kind": "end", "m": 90 + added}

func _narrate(t: String) -> String:
	return t.replace("o companheiro", LeagueSys.teammate(s)).replace("seu companheiro", LeagueSys.teammate(s))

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
func choose(idx: int) -> Dictionary:
	if cur.is_empty() or not cur.has("dec"): return {}
	pending = {}
	var sp_opt := special_opt()
	var is_special := idx >= (cur.dec[1] as Array).size() and not sp_opt.is_empty()
	var o: Array = sp_opt if is_special else cur.dec[1][clampi(idx, 0, (cur.dec[1] as Array).size() - 1)]
	var is_pen := o.size() > 4 and String(o[4]) == "pen"
	var p := special_prob(o) if is_special else prob(o)
	var ok := R() < clampf(p + tb, 0.03, 0.97)
	var av := float(PlayerLogic.attr(s, o[2])) if s.a.has(o[2]) else 60.0
	var en := int(s.en)
	var t := ""
	var why := ""
	var fx := ""
	var expr := "feliz" if ok else "triste"
	var rebound := false
	match o[1]:
		"shot":
			if ok:
				st.g += 1; sc[0] += 1; fx = "gol"; expr = "comemorando"
				t = ("GOL DE PÊNALTI! Você não treme. Placar %d x %d" if is_pen else "GOL! Você manda pra rede! Placar %d x %d") % [sc[0], sc[1]]
				why = "Finalização afiada." if av >= 75 else ("Boa decisão de chute." if av >= 60 else "Sorte e posicionamento.")
			else:
				fx = "chute"
				var saved: bool = KeeperSys.is_save(gk, R()) if not gk.is_empty() else R() < 0.6
				if is_pen: t = "O goleiro defende o pênalti!" if saved else "O pênalti vai para fora!"
				else: t = KeeperSys.save_text(gk) if saved else "A bola sai, por pouco."
				why = "Finalização fraca." if av < 55 else ("Cansaço prejudicou o chute." if en < 40 else ("Grande goleiro." if saved else "Faltou pontaria."))
				if saved and not is_pen: rebound = _try_rebound()
				if rebound: t += " A bola sobra na área!"
		"dribble":
			fx = "drible"
			if not ok:
				st.er += 1
				t = "Você perde a bola no drible."
				why = "Drible sem qualidade." if av < 55 else ("Pernas pesadas." if en < 35 else "Marcação apertada.")
			elif R() < Difficulty.k(s, "drib") + (av - 60) * 0.002 + (0.12 if is_special else 0.0):
				st.g += 1; sc[0] += 1; fx = "gol"; expr = "comemorando"
				t = "Você passa pelo marcador e marca! Placar %d x %d" % [sc[0], sc[1]]
				why = "Drible + finalização perfeita."
			else:
				st.kp += 1
				t = "Você passa pelo marcador e cria perigo."
				why = "Drible de qualidade." if av >= 70 else "Boa movimentação."
		"pass":
			if not ok:
				st.er += 1
				t = "O passe sai errado e o adversário recupera."
				why = "Passe impreciso." if av < 55 else ("Falta de concentração." if float(s.mor) < 45 else "Linha de passe fechada.")
			elif R() < Difficulty.k(s, "assist") + (av - 60) * 0.0025 + (0.12 if is_special else 0.0):
				st.a += 1; sc[0] += 1; fx = "assist"; expr = "comemorando"
				t = "Passe perfeito! %s marca. Assistência! Placar %d x %d" % [LeagueSys.teammate(s), sc[0], sc[1]]
				why = "Visão e precisão excelentes."
			else:
				st.kp += 1
				t = "Bom passe, o time mantém a pressão."
				why = "Passe bem medido." if av >= 68 else "Posse mantida."
		"def":
			fx = "defesa"
			if ok:
				st.tk += 1
				t = "Você corta a jogada com precisão."
				why = "Leitura e desarme impecáveis." if av >= 70 else "Boa cobertura."
			else:
				st.er += 1
				if R() < 0.48:
					sc[1] += 1
					t = "Você falha e o adversário marca. Placar %d x %d" % [sc[0], sc[1]]
					why = "Erro de posicionamento." if av < 55 else "Superado no 1x1."
				else:
					t = "Você falha, mas o time se recupera a tempo."
					why = "Recuperação coletiva."
		_:
			expr = "confiante" if ok else "pensativo"
			t = "Decisão segura, o time respira." if ok else "A posse é perdida, mas sem perigo."
			why = "Leitura de jogo." if ok else "Pressão do adversário."
	# v20.4: cartões ligados ao temperamento (e ao moral baixo)
	var trs: Array = s.get("traits", [])
	var card_ch := 0.18 + (0.12 if "Temperamental" in trs else 0.0) - (0.06 if "Frio" in trs else 0.0) + (0.05 if float(s.mor) < 40 else 0.0)
	if o[1] == "def" and not ok and R() < card_ch:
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
	if ok: rhythm = mini(3, rhythm + 1)
	else: rhythm = maxi(-2, mini(rhythm, 0) - 1)
	fol = maxf(10.0, fol - float(FOL_COST.get(kk, 2.0)) * (1.3 if weather == "calor" else 1.0))
	recent.append(kk)
	if is_special:
		special = 0.0
		special_used = true
	elif ok and kk != "hold":
		special = minf(100.0, special + 34.0)
	var r := {"m": minute, "ok": ok, "t": t, "why": why, "fx": fx, "expr": expr, "choice": o[0], "p": p, "special": is_special, "rhythm": rhythm, "rebound": rebound}
	if fx in ["gol", "assist"] or (ok and o[1] in ["shot", "dribble"]) or "adversário marca" in t:
		highlights.append({"m": minute, "kind": "pen" if is_pen else String(o[1]), "ok": ok, "scored": fx in ["gol", "assist"], "conceded": "adversário marca" in t,
			"t": ("GOL de %s!" % s.nick) if fx == "gol" else (("Assistência de %s" % s.nick) if fx == "assist" else ("%s: %s" % [o[0], t.get_slice("!", 0).get_slice(".", 0)]))})
	narr.append({"m": minute, "t": "%s → %s: %s (%s)" % [cur.dec[0], o[0], t, why], "fx": fx, "player": true})
	cur = {}
	return r

## v20.0: ajuste do goleiro adversário no pênalti durante a partida.
func _gk_pen() -> float:
	return KeeperSys.pen_mod(gk) if not gk.is_empty() else 0.0

## v20.0: depois de uma defesa, a bola pode sobrar: um lance curto de segunda bola entra
## logo em seguida (no máximo um por partida, nunca nos acréscimos nem expulso).
func _try_rebound() -> bool:
	if rebound_used or out or minute > 88 or gk.is_empty(): return false
	var pool: Array = (Data.match_events.get("special", {}) as Dictionary).get("rebound", [])
	if pool.is_empty() or R() >= KeeperSys.rebound_chance(gk): return false
	rebound_used = true
	ev.insert(i, {"m": minute, "dec": PlayerLogic.pick(pool), "rebound": true})
	return true

## Intervalo: escolha de postura para o 2º tempo.
func halftime(idx: int) -> String:
	ht_done = true
	pending = {}
	var op: Array = Data.match_events.halftime[clampi(idx, 0, 2)]
	var fx: Dictionary = op[1]
	match op[2]:
		"ofensivo": tb += 0.02
		"poupar": s.en = mini(100, int(s.en) + 8)
		_: pass
	if fx.has("conf"): PlayerLogic.ch(s, {"conf": fx.conf}, "")
	if fx.has("coach"): PlayerLogic.ch(s, {"coach": fx.coach}, "Seguiu a orientação no intervalo")
	cur = {}
	return "Você decidiu: %s." % op[0]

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
		"Faltas": [rng.randi_range(8, 16), rng.randi_range(8, 16)], "Impedimentos": [offsides, rng.randi_range(1, 4)],
		"Cartões": [int(st.yc) + rng.randi_range(0, 2), rng.randi_range(0, 3)]}
