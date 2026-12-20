class_name PlayerLogic
extends RefCounted
## Regras do jogador: criação, overall, XP, evolução, valor de mercado.
## Fórmulas portadas 1:1 da versão HTML (mkHero, ovr, gainXP, develop, marketVal).

static func R() -> float: return GameManager.rng.randf()
static func ri(n: int) -> int: return GameManager.rng.randi_range(1, n)
static func pick(a: Array) -> Variant: return a[GameManager.rng.randi() % a.size()]
static func cl(v: float, a: float, b: float) -> float: return clampf(v, a, b)

## OVR com os equipamentos (pesos da posição). O bônus vem só de EquipSys.bonus (nunca de s.a).
static func ovr(s: Dictionary) -> int:
	return ovr_with(s, EquipSys.bonus(s) if s.has("inv") else {})

## OVR sem equipamentos (evolução real do jogador: histórico, temporadas, potencial).
static func base_ovr(s: Dictionary) -> int:
	return ovr_with(s, {})

static func ovr_with(s: Dictionary, b: Dictionary) -> int:
	var w: Array = Data.weights(s.pos)
	var keys: Array = Data.attr_keys()
	var tot := 0.0
	var ws := 0.0
	for i in keys.size():
		tot += float(clampi(int(s.a[keys[i]]) + int(b.get(keys[i], 0)), 1, 99)) * float(w[i])
		ws += float(w[i])
	return int(round(tot / ws))

## Atributo efetivo (base + equipamento, 1..99). Use nas partidas e minigames; a evolução usa s.a.
static func attr(s: Dictionary, k: String) -> int:
	var b := EquipSys.bonus(s) if s.has("inv") else {}
	return clampi(int(s.a.get(k, 50)) + int(b.get(k, 0)), 1, 99)

## Cria o estado inicial do jogador a partir do herói escolhido e das opções da criação.
static func make_attributes(sty: String, pos: String, age: int, foot: String) -> Dictionary:
	var a := {}
	var keys: Array = Data.attr_keys()
	var base: Array = Data.attributes.styles[sty]
	var pb: Dictionary = Data.attributes.pos_bonus.get(pos, {})
	for i in keys.size():
		a[keys[i]] = int(cl(float(base[i]) + float(pb.get(keys[i], 0)) + float(age - 20), 30, 90))
	if foot == "Ambidestro":
		a.pas = int(cl(a.pas + 2, 30, 90))
		a.fin = int(cl(a.fin + 2, 30, 90))
	return a

## Valores iniciais de status: personalidade dá bônus (igual ao ED.pers da versão HTML).
static func apply_personality(s: Dictionary, pers: String) -> void:
	var p: Dictionary = Data.attributes.personalities.get(pers, {})
	for k in p.get("st", {}):
		s[k] = int(cl(float(s.get(k, 0)) + float(p.st[k]), 0, 100))

static func skills(s: Dictionary) -> Array:
	var out := []
	for sk in Data.attributes.skills:
		if float(s.a.get(sk[1], 0)) >= float(sk[2]):
			out.append(sk)
	return out

static func skill_tree(s: Dictionary) -> Array:
	return Data.attributes.skill_tree.get(s.sty, [])

## Aplica variações de status (moral, confiança, técnico...) com limites 0..100.
static func ch(s: Dictionary, o: Dictionary, ctx: String = "") -> void:
	for k in o:
		var v: float = float(o[k])
		match k:
			"money":
				s.money = float(s.money) + v
			"xp":
				gain_xp(s, int(v))
			"en":
				s.en = int(cl(float(s.en) + v, 0, 100))
			_:
				s[k] = cl(float(s.get(k, 0)) + v, 0, 100)
		if k == "coach" and v != 0:
			RelationshipSys.log_change(s, "coach", v, ctx)

static func gain_xp(s: Dictionary, n: int) -> int:
	s.xp = int(s.xp) + n
	var ups := 0
	while int(s.xp) >= int(s.lvl) * 100:
		s.xp = int(s.xp) - int(s.lvl) * 100
		s.lvl = int(s.lvl) + 1
		s.pts = int(s.pts) + (3 if int(s.get("age", 20)) <= 30 else 1)   # veterano evolui menos
		s.tp = int(s.get("tp", 0)) + 1
		ups += 1
		NewsSys.add(s, "%s sobe para o nível %d." % [s.n, s.lvl], "carreira")
	if ups > 0:
		GameManager.emit_level_up(int(s.lvl))
	return ups

## Gasta ponto de atributo (ganho ao subir de nível).
static func spend_point(s: Dictionary, k: String) -> bool:
	if int(s.pts) <= 0 or int(s.a[k]) >= mini(99, int(s.pot) + 9):
		return false
	s.pts = int(s.pts) - 1
	s.a[k] = int(s.a[k]) + 1
	# v26.2: ponto de nível no atributo do desafio move a base: só o treino cumpre o desafio do treinador
	var cc := CoachChallenge.S(s)
	if String(cc.st) == "on" and String(cc.k) == k: cc.b = int(cc.b) + 1
	CoachChallenge.check(s)
	return true

## Evolução de intertemporada (develop): idade, jogos e nota média.
static func develop(s: Dictionary, g: int, r: float) -> Dictionary:
	var w: Array = Data.weights(s.pos)
	var keys: Array = Data.attr_keys()
	var o0 := base_ovr(s)
	var ag := int(s.age)
	var n := (4.5 if ag <= 21 else 3.2 if ag <= 24 else 1.5 if ag <= 27 else 0.3 if ag <= 30 else -8.0 if ag <= 32 else -12.0 if ag <= 34 else -16.0)
	n += (2.2 if r >= 7.2 else 1.1 if r >= 6.2 else 0.0) if g >= 8 else -1.1
	if ag >= 31: n -= Difficulty.k(s, "aging")   # dificuldade: o corpo cobra mais cedo
	var tr: Array = s.get("traits", [])
	if "Disciplinado" in tr: n += 0.6
	if "Ambicioso" in tr and g >= 7: n += 0.5
	if "Guerreiro" in tr and g >= 6: n += 0.3
	var ni := int(round(n))
	if int(s.pot) - o0 < 3 and ni > 1:
		ni = 1
	var d := {}
	while ni > 0:
		var ks := []
		for i in keys.size():
			if int(s.a[keys[i]]) < mini(99, int(s.pot) + 9):
				ks.append([keys[i], float(w[i]) + 1.0])
		if ks.is_empty():
			break
		var k: String = _wpick(ks)
		s.a[k] = int(s.a[k]) + 1
		d[k] = int(d.get(k, 0)) + 1
		ni -= 1
	while ni < 0:
		var k: String = _wpick([["vel", 3.0], ["res", 3.0], ["dri", 2.0], ["for", 1.0], ["fin", 1.0], ["pas", 0.5]])
		s.a[k] = maxi(28, int(s.a[k]) - 1)
		d[k] = int(d.get(k, 0)) - 1
		ni += 1
	if g >= 8:
		if r >= 7.4: s.pot = mini(96, int(s.pot) + 1)
		elif r < 5.4: s.pot = maxi(o0, int(s.pot) - 1)
	var o1 := base_ovr(s)
	if o1 != o0:
		NewsSys.add(s, "%s evolui na intertemporada: OVR %d para %d." % [s.n, o0, o1], "carreira")
	return {"o0": o0, "o1": o1, "d": d}

static func _wpick(ks: Array) -> String:
	var t := 0.0
	for x in ks: t += float(x[1])
	var q := R() * t
	for x in ks:
		q -= float(x[1])
		if q < 0:
			return x[0]
	return ks[0][0]

static func market_value(s: Dictionary) -> int:
	var o := base_ovr(s)
	var ag := int(s.age)
	var af := 1.3 if ag <= 21 else 1.1 if ag <= 25 else 0.6 if ag >= 31 else 1.0
	var v := pow(maxf(o - 40, 1), 2.4) * 900.0 * (1.0 + (float(s.pot) - o) / 100.0) * (1.0 + float(s.rep) / 200.0) * af
	return int(round(v / 10000.0)) * 10000

static func avg_rating(s: Dictionary) -> float:
	return float(s.rs) / float(s.gm) if int(s.gm) > 0 else 0.0

## Expressão do protagonista conforme o estado (usada em INÍCIO/JOGADOR).
static func mood(s: Dictionary) -> String:
	if int(s.get("inj_days", 0)) > 0: return "triste"
	if int(s.en) < 30: return "cansado"
	if float(s.mor) >= 80: return "feliz"
	if float(s.conf) >= 70: return "confiante"
	if float(s.mor) < 40: return "triste"
	return "neutro"

## v27.5: nome usado no sorteio das partidas. Fica o nome original mesmo depois de trocar,
## senão trocar o nome viraria um jeito de sortear a partida de novo.
static func seed_name(s: Dictionary) -> String:
	return String(s.get("seed_n", s.get("n", "")))

const NAME_MIN := 2
const NAME_MAX := 35   # criador 3D: nome 16 + sobrenome 18 + espaço
const NICK_MAX := 16   # criador 3D: apelido vazio vira o nome (até 16)

## v27.5: troca nome, apelido e camisa. Devolve "" se gravou, ou o motivo da recusa (nada muda).
## Apelido vazio vira o primeiro nome. Se um companheiro usa a camisa, ele fica com a antiga.
static func rename(s: Dictionary, nome: String, apelido: String, num: int) -> String:
	var n := " ".join(nome.strip_edges().split(" ", false))
	if n.length() < NAME_MIN: return "O nome precisa de pelo menos %d letras." % NAME_MIN
	if n.length() > NAME_MAX: return "O nome pode ter no máximo %d letras." % NAME_MAX
	var nk := apelido.strip_edges()
	if nk.length() > NICK_MAX: return "O apelido pode ter no máximo %d letras." % NICK_MAX
	if nk == "": nk = n.get_slice(" ", 0).left(NICK_MAX)
	if num < 1 or num > 99: return "A camisa vai de 1 a 99."
	var mate_num: Dictionary = {}
	for p in s.get("squad", []):
		if not (p is Dictionary): continue
		if String(p.get("n", "")).to_lower() == n.to_lower():
			return "%s já é o nome de um companheiro." % String(p.n)
		if int(p.get("num", 0)) == num: mate_num = p
	if not s.has("seed_n"): s.seed_n = String(s.get("n", ""))
	if not mate_num.is_empty() and num != int(s.get("num", 0)):
		mate_num.num = int(s.get("num", 99))
	s.n = n
	s.nick = nk
	s.num = num
	return ""
