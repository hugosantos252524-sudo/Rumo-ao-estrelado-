class_name CoachChallenge
extends RefCounted
## Desafio do treinador (v10.2): evoluir o atributo mais fraco da posição em +2 em 21 dias.

const POSK := {"Atacante": ["fin", "dri", "vel"], "Meia": ["pas", "vis", "dec"], "Volante": ["mar", "pas", "res"], "Zagueiro": ["mar", "for", "dec"]}

static func S(s: Dictionary) -> Dictionary:
	if not s.has("cc"):
		s.cc = {"st": "none", "k": "", "b": 0, "dl": 0, "next": 14, "done": 0, "fail": 0}
	return s.cc

static func abs_day(s: Dictionary) -> int: return int(s.seas) * 1000 + int(s.day)

static func maybe_offer(s: Dictionary) -> void:
	var c := S(s)
	if c.st != "none" or int(s.gm) < 2 or abs_day(s) < int(c.next) or int(s.get("inj_days", 0)) > 0:
		return
	var ks: Array = (POSK.get(s.pos, POSK.Meia) as Array).duplicate()
	ks.sort_custom(func(a, b): return int(s.a[a]) < int(s.a[b]))
	var k: String = ks[0]
	if int(s.a[k]) >= mini(99, int(s.pot) + 6): return
	c.st = "offer"; c.k = k; c.b = int(s.a[k])
	GameManager.toast("Desafio do treinador: veja no TREINO", "coach")

static func accept(s: Dictionary) -> void:
	var c := S(s)
	if c.st != "offer": return
	c.st = "on"
	c.b = int(s.a[c.k])   # v26.2: a meta parte do valor de hoje (pontos gastos durante a oferta não contam)
	c.dl = abs_day(s) + 21
	PlayerLogic.ch(s, {"coach": 1}, "Aceitou o desafio do treinador")

## v26.2: aviso ao aceitar (o jogador vê a meta, o prazo e o +1 com o técnico)
static func accept_msg(s: Dictionary) -> String:
	var c := S(s)
	return "Desafio aceito: %s %d → %d em 21 dias · Técnico +1" % [Data.attr_name(String(c.k)), int(c.b), int(c.b) + 2]

static func refuse(s: Dictionary) -> void:
	var c := S(s)
	if c.st != "offer": return
	c.st = "none"
	c.next = abs_day(s) + 21
	PlayerLogic.ch(s, {"coach": -1}, "Recusou o desafio do treinador")

static func check(s: Dictionary) -> String:
	var c := S(s)
	if c.st != "on": return ""
	var gain := int(s.a[c.k]) - int(c.b)
	var an := Data.attr_name(c.k).to_lower()
	if gain >= 2:
		c.st = "none"; c.done = int(c.done) + 1; c.next = abs_day(s) + 21
		PlayerLogic.ch(s, {"coach": 5, "mor": 3}, "Cumpriu o desafio do treinador")
		PlayerLogic.gain_xp(s, 40)
		NewsSys.add(s, "%s elogia %s: %s" % [Data.coach.name, s.n, Data.coach.challenge_done.replace("{attr}", an)], "carreira")
		GameManager.toast("DESAFIO CUMPRIDO! Técnico +5 · XP +40", "ok")
		return "done"
	if abs_day(s) > int(c.dl):
		c.st = "none"; c.fail = int(c.fail) + 1; c.next = abs_day(s) + 21
		PlayerLogic.ch(s, {"coach": -3}, "Não cumpriu o desafio do treinador")
		NewsSys.add(s, Data.coach.challenge_fail.replace("{n}", String(s.n)).replace("{attr}", an), "carreira")
		return "fail"
	return ""
