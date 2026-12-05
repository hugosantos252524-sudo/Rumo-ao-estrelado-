class_name VidaSys
extends RefCounted
## VIDA FORA DE CAMPO — família, imóveis, garagem, investimentos, estilo de vida e patrimônio.
## Regra: DINHEIRO → POSSIBILIDADE → CONSEQUÊNCIA. Sem dinheiro não compra; quem tem casa paga
## manutenção; carro tem custo; filhos têm despesas; investimento pode ganhar ou perder.
## Tudo roda pelo calendário da carreira (fechamento semanal) e fica no save (s.vida).

static func R() -> float: return GameManager.rng.randf()

static func ensure(s: Dictionary) -> void:
	LifeSys.ensure(s)
	LoveSys.ensure(s)
	if not s.has("vida") or not (s.vida is Dictionary):
		var par: Array = Data.life.get("parents", [["Carlos", "Helena"]])
		var pi := absi(String(s.get("hero", "M01")).hash()) % maxi(1, par.size())
		s.vida = {"homes": [], "main_home": "", "cars": [], "main_car": -1, "slots_extra": 0, "inv": {}, "style": 2,
			"kids": [], "parents": {"pai": String(par[pi][0]), "mae": String(par[pi][1])}, "hist": [], "last_week": {},
			"preg": -1, "kid_events": [], "fam_last": -99}
		_migrate_assets(s)
	for k in ["homes", "cars", "kids", "hist", "kid_events"]:
		if not s.vida.has(k): s.vida[k] = []
	if not s.vida.has("inv"): s.vida.inv = {}

## Bens do sistema antigo viram imóvel/veículo de verdade (sem perder o que o jogador comprou).
static func _migrate_assets(s: Dictionary) -> void:
	var own: Array = s.get("own", [])
	if "house" in own: _add_home(s, "casa_2", 0.0, true)
	elif "apt" in own: _add_home(s, "casa_1", 0.0, true)
	if "car" in own: _add_car(s, "carro_esp", true)

## Bônus de recuperação noturna pelo conforto da casa (0 sem casa própria; até +4).
static func rest_bonus(s: Dictionary) -> int:
	if not s.has("vida"): return 0
	var mh := main_home(s)
	return 0 if mh.is_empty() else mini(4, int(house(String(mh.id)).comfort))

static func abs_week(s: Dictionary) -> int:
	return (int(s.seas) - 1) * 20 + CalendarSys.week_of(int(s.day))

# ================================================================= imóveis
static func house(id: String) -> Dictionary: return Data.life_item("houses", id)

static func _add_home(s: Dictionary, id: String, debt: float, free: bool = false) -> Dictionary:
	var h := house(id)
	var it := {"id": id, "value": float(h.price), "paid": 0.0 if free else float(h.price), "debt": debt, "inst": 0.0, "weeks": 0}
	(s.vida.homes as Array).append(it)
	if String(s.vida.main_home) == "" or float(h.comfort) > float(house(String(s.vida.main_home)).get("comfort", 0)):
		s.vida.main_home = id
	return it

static func owns_home(s: Dictionary, id: String) -> bool:
	for h in s.vida.homes:
		if String(h.id) == id: return true
	return false

static func main_home(s: Dictionary) -> Dictionary:
	for h in s.vida.homes:
		if String(h.id) == String(s.vida.main_home): return h
	return {}

## Parcela semanal (tabela price) de um financiamento.
static func installment(principal: float, weeks: int) -> float:
	var r := float(Data.life.mortgage.rate)
	if weeks <= 0: return principal
	return principal * r / (1.0 - pow(1.0 + r, -weeks))

static func buy_home(s: Dictionary, id: String, entry_pct: float = 1.0, weeks: int = 0) -> Dictionary:
	ensure(s)
	var h := house(id)
	if h.is_empty() or owns_home(s, id): return {"title": "Indisponível", "text": "Você já tem esse imóvel.", "fx": {}, "expr": "pensativo"}
	var price := float(h.price)
	var entry := price * clampf(entry_pct, float(Data.life.mortgage.min_entry), 1.0)
	if float(s.money) < entry:
		return {"title": "Sem dinheiro", "text": "Você precisa de %s %s." % [FinanceSys.fmt(entry), "de entrada" if entry < price else "à vista"], "fx": {}, "expr": "pensativo"}
	if entry < price and s.stage != "pro":
		return {"title": "Financiamento negado", "text": "O banco só financia para jogadores profissionais.", "fx": {}, "expr": "pensativo"}
	var debt := price - entry
	if debt > 0:
		var inst := installment(debt, weeks)
		# o banco limita a parcela a 45% da renda semanal
		if inst > float(s.sal) * 0.45 + FinanceSys.sponsor_income(s) * 0.45:
			return {"title": "Financiamento negado", "text": "A parcela (%s/semana) passa de 45%% da sua renda." % FinanceSys.fmt(inst), "fx": {}, "expr": "pensativo"}
	s.money = float(s.money) - entry
	FinanceSys.record(s, -entry, ("Entrada: " if debt > 0 else "Compra: ") + String(h.n))
	var it := _add_home(s, id, debt)
	it.paid = entry
	if debt > 0:
		it.inst = installment(debt, weeks)
		it.weeks = weeks
	s.vida.main_home = id if float(h.comfort) >= float(house(String(s.vida.main_home)).get("comfort", 0)) else s.vida.main_home
	_hist(s, "Comprou: %s" % String(h.n))
	NewsSys.add(s, "%s compra %s." % [s.n, String(h.n).to_lower()], "carreira")
	s.life.happy = clampf(float(s.life.happy) + 6 + float(h.comfort), 0, 100)
	var txt := "Chaves na mão! %s." % String(h.area)
	if debt > 0: txt += " Financiamento: %s por semana durante %d semanas." % [FinanceSys.fmt(it.inst), weeks]
	return {"title": String(h.n), "text": txt, "fx": {"money": -entry}, "expr": "comemorando", "icon": id}

## Venda pelo valor de mercado (menos 4% de taxas); quita o que faltar do financiamento.
static func sell_home(s: Dictionary, id: String) -> Dictionary:
	ensure(s)
	var homes: Array = s.vida.homes
	for i in homes.size():
		var it: Dictionary = homes[i]
		if String(it.id) != id: continue
		var net := float(it.value) * 0.96 - float(it.debt)
		s.money = float(s.money) + net
		FinanceSys.record(s, net, "Venda: " + String(house(id).n))
		homes.remove_at(i)
		if String(s.vida.main_home) == id:
			s.vida.main_home = ""
			var best := -1.0
			for h in homes:
				if float(house(String(h.id)).comfort) > best:
					best = float(house(String(h.id)).comfort)
					s.vida.main_home = String(h.id)
		_hist(s, "Vendeu: %s" % String(house(id).n))
		var cap := car_capacity(s)
		while (s.vida.cars as Array).size() > cap and (s.vida.cars as Array).size() > 0:
			sell_car(s, (s.vida.cars as Array).size() - 1)
		return {"title": "Imóvel vendido", "text": "Você recebeu %s (valor de mercado %s, menos taxas e o que faltava do financiamento)." % [FinanceSys.fmt(net), FinanceSys.fmt(float(it.value))], "fx": {"money": net}, "expr": "neutro"}
	return {}

static func payoff_home(s: Dictionary, id: String) -> Dictionary:
	for it in s.vida.homes:
		if String(it.id) == id and float(it.debt) > 0:
			if float(s.money) < float(it.debt): return {"title": "Sem dinheiro", "text": "Faltam %s para quitar." % FinanceSys.fmt(float(it.debt)), "fx": {}, "expr": "pensativo"}
			var d := float(it.debt)
			s.money = float(s.money) - d
			FinanceSys.record(s, -d, "Quitação: " + String(house(id).n))
			it.debt = 0.0
			it.inst = 0.0
			it.weeks = 0
			_hist(s, "Quitou o financiamento: %s" % String(house(id).n))
			return {"title": "Imóvel quitado!", "text": "Sem parcelas a partir de agora.", "fx": {"money": -d}, "expr": "comemorando"}
	return {}

# ================================================================= garagem
static func vehicle(id: String) -> Dictionary: return Data.life_item("vehicles", id)

static func car_capacity(s: Dictionary) -> int:
	var base := 1
	for h in s.vida.homes: base = maxi(base, int(house(String(h.id)).slots))
	return base + int(s.vida.slots_extra)

static func _add_car(s: Dictionary, id: String, free: bool = false) -> void:
	var v := vehicle(id)
	(s.vida.cars as Array).append({"id": id, "value": float(v.price), "paid": 0.0 if free else float(v.price)})
	if int(s.vida.main_car) < 0: s.vida.main_car = (s.vida.cars as Array).size() - 1

static func buy_car(s: Dictionary, id: String) -> Dictionary:
	ensure(s)
	var v := vehicle(id)
	if v.is_empty(): return {}
	if (s.vida.cars as Array).size() >= car_capacity(s):
		return {"title": "Garagem cheia", "text": "Compre uma vaga ou um imóvel com mais garagem.", "fx": {}, "expr": "pensativo"}
	if float(s.money) < float(v.price):
		return {"title": "Sem dinheiro", "text": "%s custa %s." % [String(v.n), FinanceSys.fmt(float(v.price))], "fx": {}, "expr": "pensativo"}
	s.money = float(s.money) - float(v.price)
	FinanceSys.record(s, -float(v.price), "Compra: " + String(v.n))
	_add_car(s, id)
	s.vida.main_car = (s.vida.cars as Array).size() - 1 if int(v.prest) >= int(vehicle(String(main_car(s).get("id", ""))).get("prest", 0)) else s.vida.main_car
	_hist(s, "Comprou: %s" % String(v.n))
	if int(v.prest) >= 3: NewsSys.add(s, "%s chega ao treino de %s novo." % [s.n, String(v.n)], "carreira")
	PlayerLogic.ch(s, {"mor": 2}, "")
	return {"title": String(v.n), "text": "%s · %d km/h · prestígio %d." % [String(v.cat), int(v.speed), int(v.prest)], "fx": {"money": -float(v.price)}, "expr": "comemorando", "icon": id}

static func main_car(s: Dictionary) -> Dictionary:
	var cs: Array = s.vida.cars
	var i := int(s.vida.main_car)
	return cs[i] if i >= 0 and i < cs.size() else {}

static func sell_car(s: Dictionary, idx: int) -> Dictionary:
	var cs: Array = s.vida.cars
	if idx < 0 or idx >= cs.size(): return {}
	var it: Dictionary = cs[idx]
	var net := float(it.value) * 0.95
	s.money = float(s.money) + net
	FinanceSys.record(s, net, "Venda: " + String(vehicle(String(it.id)).n))
	cs.remove_at(idx)
	if int(s.vida.main_car) == idx: s.vida.main_car = 0 if cs.size() > 0 else -1
	elif int(s.vida.main_car) > idx: s.vida.main_car = int(s.vida.main_car) - 1
	return {"title": "Veículo vendido", "text": "Você recebeu %s." % FinanceSys.fmt(net), "fx": {"money": net}, "expr": "neutro"}

static func buy_slot(s: Dictionary) -> Dictionary:
	var p := float(Data.life.slot_price)
	if int(s.vida.slots_extra) >= 4: return {"title": "Limite", "text": "Máximo de 4 vagas extras.", "fx": {}, "expr": "pensativo"}
	if float(s.money) < p: return {"title": "Sem dinheiro", "text": "A vaga custa %s." % FinanceSys.fmt(p), "fx": {}, "expr": "pensativo"}
	s.money = float(s.money) - p
	FinanceSys.record(s, -p, "Vaga de garagem")
	s.vida.slots_extra = int(s.vida.slots_extra) + 1
	return {"title": "Vaga comprada", "text": "Capacidade: %d veículos." % car_capacity(s), "fx": {"money": -p}, "expr": "feliz"}

# ================================================================= investimentos
static func product(id: String) -> Dictionary: return Data.life_item("investments", id)

static func invested(s: Dictionary, id: String) -> float: return float((s.vida.inv as Dictionary).get(id, 0.0))

static func total_inv(s: Dictionary) -> float:
	var t := 0.0
	for k in s.vida.inv: t += float(s.vida.inv[k])
	return t

static func invest(s: Dictionary, id: String, amount: float) -> Dictionary:
	ensure(s)
	amount = floorf(minf(amount, float(s.money)))
	if amount < 100: return {"title": "Valor baixo", "text": "O mínimo para investir é € 100.", "fx": {}, "expr": "pensativo"}
	var p := product(id)
	s.money = float(s.money) - amount
	s.vida.inv[id] = invested(s, id) + amount
	FinanceSys.record(s, -amount, "Aplicação: " + String(p.n))
	return {"title": "Aplicação feita", "text": "%s em %s (risco %s). %s" % [FinanceSys.fmt(amount), String(p.n), String(p.risk).to_lower(), String(p.desc)], "fx": {"money": -amount}, "expr": "confiante"}

static func withdraw(s: Dictionary, id: String, amount: float) -> Dictionary:
	ensure(s)
	amount = floorf(minf(amount, invested(s, id)))
	if amount <= 0: return {}
	var fee := amount * (0.05 if id == "negocios" else 0.0)
	s.vida.inv[id] = invested(s, id) - amount
	if float(s.vida.inv[id]) < 1: s.vida.inv.erase(id)
	s.money = float(s.money) + amount - fee
	FinanceSys.record(s, amount - fee, "Resgate: " + String(product(id).n))
	return {"title": "Resgate feito", "text": "%s de volta para a conta%s." % [FinanceSys.fmt(amount - fee), (" (taxa de saída de %s)" % FinanceSys.fmt(fee)) if fee > 0 else ""], "fx": {"money": amount - fee}, "expr": "neutro"}

## Perfil pelo peso do risco na carteira.
static func profile(s: Dictionary) -> String:
	var t := total_inv(s)
	if t <= 0: return "Sem investimentos"
	var risky := (invested(s, "acoes") + invested(s, "negocios")) / t
	if risky < 0.15: return "CONSERVADOR"
	if risky < 0.4: return "MODERADO"
	if risky < 0.65: return "ARROJADO"
	return "AGRESSIVO"

static func _gauss() -> float:
	return (R() + R() + R() + R() - 2.0) * 1.732   # ~N(0,1)

# ================================================================= família
static func kid_age(s: Dictionary, k: Dictionary) -> int: return int(s.seas) - int(k.born)

static func kid_stage(age: int) -> int:
	if age <= 2: return 0
	if age <= 11: return 1
	if age <= 17: return 2
	return 3

static func kid_stage_name(age: int) -> String: return ["Bebê", "Criança", "Adolescente", "Jovem"][kid_stage(age)]

static func kid_icon(s: Dictionary, k: Dictionary) -> String:
	return "%s_%d" % ["filho" if String(k.sex) == "m" else "filha", kid_stage(kid_age(s, k))]

static func can_have_kids(s: Dictionary) -> bool:
	return String(s.love.stage) == "casado" and int(s.vida.preg) < 0 and (s.vida.kids as Array).size() < 4

## Planejamento familiar: decisão do casal (ela também precisa querer).
static func plan_kids(s: Dictionary) -> Dictionary:
	ensure(s)
	if not can_have_kids(s): return {}
	var gid := LoveSys.partner_id(s)
	var want := float(Data.girl(gid).get("kids", 0.6))
	var c := LoveSys.contact(s, gid)
	if R() < want * (0.6 + float(c.lvl) / 250.0):
		s.vida.preg = abs_week(s) + 10
		LoveSys.apply(s, gid, {"mood": 8, "lvl": 2})
		LoveSys._hist(s, "Decidiram aumentar a família")
		return {"title": "Vamos aumentar a família!", "text": "%s te abraça emocionada. Daqui a algumas semanas, um bebê chega." % LoveSys.name_of(s, gid), "fx": {"mor": 4}, "expr": "comemorando", "girl": gid}
	LoveSys.apply(s, gid, {"mood": -2})
	return {"title": "Ainda não é a hora", "text": "\"Quero, mas não agora. Vamos esperar um pouco?\"", "fx": {}, "expr": "pensativo", "girl": gid}

static func _birth(s: Dictionary) -> Dictionary:
	var sex := "m" if R() < 0.5 else "f"
	var names: Array = Data.life.kid_names[sex]
	var used := []
	for k in s.vida.kids: used.append(String(k.n))
	var free := names.filter(func(n): return not n in used)
	var nm: String = String(free[GameManager.rng.randi() % free.size()] if free.size() > 0 else names[0])
	var k := {"n": nm, "sex": sex, "born": int(s.seas), "pers": PlayerLogic.pick(Data.life.kid_pers), "int": PlayerLogic.pick(Data.life.kid_interest), "rel": 80.0, "edu": 0.0, "school": 0}
	(s.vida.kids as Array).append(k)
	s.vida.preg = -1
	LoveSys._hist(s, "Nascimento de %s" % nm)
	NewsSys.add(s, "Nasceu %s, %s de %s!" % [nm, "filho" if sex == "m" else "filha", s.n], "premio")
	PlayerLogic.ch(s, {"mor": 12}, "")
	s.life.happy = clampf(float(s.life.happy) + 15, 0, 100)
	RelationshipSys.change(s, "family", 10, "Nascimento de " + nm)
	return {"title": "BEM-VINDO(A), %s!" % nm.to_upper(), "text": "Nasceu %s! A família está completa de alegria." % nm, "fx": {"mor": 12}, "expr": "comemorando"}

static func set_school(s: Dictionary, idx: int, school: int) -> void:
	var ks: Array = s.vida.kids
	if idx >= 0 and idx < ks.size(): ks[idx].school = clampi(school, 0, Data.life.school.size() - 1)

## Ações com a família (uma por dia): ligar para os pais, passeio, brincar com os filhos.
static func can_family(s: Dictionary) -> bool: return int(s.vida.fam_last) != LoveSys.abs_day(s)

static func family_action(s: Dictionary, id: String) -> Dictionary:
	ensure(s)
	s.vida.fam_last = LoveSys.abs_day(s)
	match id:
		"pais":
			RelationshipSys.change(s, "family", 4, "Ligou para os pais")
			s.life.happy = clampf(float(s.life.happy) + 2, 0, 100)
			return {"title": "Ligação para casa", "text": "%s e %s contam as novidades e dizem que assistem a todos os seus jogos." % [s.vida.parents.pai, s.vida.parents.mae], "fx": {"mor": 1}, "expr": "feliz"}
		"passeio":
			var cost := 80.0 + 40.0 * (s.vida.kids as Array).size()
			if float(s.money) < cost: return {"title": "Sem dinheiro", "text": "O passeio custa %s." % FinanceSys.fmt(cost), "fx": {}, "expr": "pensativo"}
			s.money = float(s.money) - cost
			FinanceSys.record(s, -cost, "Passeio em família")
			RelationshipSys.change(s, "family", 5, "Passeio em família")
			for k in s.vida.kids: k.rel = clampf(float(k.rel) + 6, 0, 100)
			if LoveSys.has_partner(s): LoveSys.apply(s, LoveSys.partner_id(s), {"mood": 5, "lvl": 1})
			s.life.happy = clampf(float(s.life.happy) + 6, 0, 100)
			s.life.stress = clampf(float(s.life.stress) - 6, 0, 100)
			PlayerLogic.ch(s, {"mor": 3, "en": 4}, "")
			return {"title": "Passeio em família", "text": "Parque, sorvete e muitas fotos. Um dia para guardar.", "fx": {"mor": 3, "money": -cost}, "expr": "feliz"}
		"filhos":
			for k in s.vida.kids:
				k.rel = clampf(float(k.rel) + 5, 0, 100)
				k.edu = clampf(float(k.edu) + 1, 0, 100)
			PlayerLogic.ch(s, {"mor": 2, "en": -2}, "")
			s.life.happy = clampf(float(s.life.happy) + 4, 0, 100)
			return {"title": "Tempo com os filhos", "text": "Dever de casa, videogame e uma partida no quintal.", "fx": {"mor": 2}, "expr": "feliz"}
	return {}

static func harmony(s: Dictionary) -> float:
	var vals := [float(s.rel.get("family", 60))]
	if LoveSys.has_partner(s): vals.append(float(LoveSys.contact(s, LoveSys.partner_id(s)).mood))
	for k in s.vida.kids: vals.append(float(k.rel))
	var t := 0.0
	for v in vals: t += v
	return t / vals.size()

# ================================================================= estilo de vida e finanças
static func style(s: Dictionary) -> Dictionary:
	for st in Data.life.lifestyles:
		if int(st.id) == int(s.vida.style): return st
	return Data.life.lifestyles[1]

static func set_style(s: Dictionary, id: int) -> void:
	s.vida.style = clampi(id, 1, 4)

## Custo base de vida por semana (cresce com a fase da carreira) x estilo de vida.
static func lifestyle_cost(s: Dictionary) -> float:
	var base := 20.0 if s.stage != "pro" else 110.0 + float(s.sal) * 0.05
	return base * float(style(s).mult)

## Despesas e receitas da semana, item por item (o que a tela de Finanças mostra).
static func weekly_flow(s: Dictionary) -> Dictionary:
	ensure(s)
	var inc := {"Salário": float(s.sal), "Patrocínios": float(FinanceSys.sponsor_income(s))}
	var exp := {}
	var home := 0.0
	var mort := 0.0
	for h in s.vida.homes:
		home += float(house(String(h.id)).maint)
		mort += float(h.inst)
	exp["Moradia (manutenção)" if (s.vida.homes as Array).size() > 0 else "Moradia (aluguel)"] = home if home > 0 else (0.0 if s.stage != "pro" else 90.0)
	if mort > 0: exp["Financiamento"] = mort
	var cars := 0.0
	for c in s.vida.cars: cars += float(vehicle(String(c.id)).cost)
	if cars > 0: exp["Veículos (manutenção e seguro)"] = cars
	var fam := 0.0
	for k in s.vida.kids:
		fam += float(Data.life.child_cost[kid_stage(kid_age(s, k))]) * float(style(s).mult) * 0.7
		if kid_age(s, k) >= 4 and kid_age(s, k) <= 17: fam += float(Data.life.school[int(k.get("school", 0))].cost)
	if fam > 0: exp["Família e escola"] = fam
	exp["Estilo de vida (%s)" % String(style(s).n).to_lower()] = lifestyle_cost(s)
	if s.get("agent", false): exp["Empresário"] = float(s.sal) * float(Data.economy.agent_cut)
	var serv := 0.0
	for a in Data.economy.assets:
		if a.id in s.get("own", []) and a.id in ["phy", "nut", "cloth"]: serv += int(a.price) * 0.002
	if serv > 0: exp["Serviços pessoais"] = serv
	var ti := 0.0
	for k in inc: ti += float(inc[k])
	var te := 0.0
	for k in exp: te += float(exp[k])
	return {"inc": inc, "exp": exp, "ti": ti, "te": te, "net": ti - te}

## Patrimônio: dinheiro + investimentos + imóveis + veículos − dívidas.
static func wealth(s: Dictionary) -> Dictionary:
	ensure(s)
	var homes := 0.0
	var debt := 0.0
	for h in s.vida.homes:
		homes += float(h.value)
		debt += float(h.debt)
	var cars := 0.0
	for c in s.vida.cars: cars += float(c.value)
	var inv := total_inv(s)
	var cash := float(s.money)
	return {"cash": cash, "inv": inv, "homes": homes, "cars": cars, "debt": debt, "net": cash + inv + homes + cars - debt}

# ================================================================= semana
## Fechamento semanal da vida: parcelas, manutenção, valorização, depreciação, rendimentos,
## filhos, gravidez, estilo de vida. (O salário e as despesas básicas ficam no FinanceSys.)
static func weekly(s: Dictionary) -> Dictionary:
	ensure(s)
	var V: Dictionary = s.vida
	var rep := {"inv": 0.0, "out": 0.0}
	# imóveis: manutenção, parcela, valorização (não garantida)
	for h in V.homes:
		var hd := house(String(h.id))
		var maint := float(hd.maint)
		var pay := 0.0
		if float(h.debt) > 0:
			pay = minf(float(h.inst), float(h.debt) * (1.0 + float(Data.life.mortgage.rate)))
			var interest := float(h.debt) * float(Data.life.mortgage.rate)
			h.debt = maxf(0.0, float(h.debt) + interest - pay)
			h.weeks = maxi(0, int(h.weeks) - 1)
			if float(h.debt) < 1:
				h.debt = 0.0
				h.inst = 0.0
		s.money = float(s.money) - maint - pay
		rep.out += maint + pay
		if maint > 0: FinanceSys.record(s, -maint, "Manutenção: " + String(hd.n))
		if pay > 0: FinanceSys.record(s, -pay, "Parcela: " + String(hd.n))
		h.value = maxf(float(hd.price) * 0.5, float(h.value) * (1.0 + 0.0008 + _gauss() * 0.006))
	# veículos: custos e depreciação
	for c in V.cars:
		var vd := vehicle(String(c.id))
		s.money = float(s.money) - float(vd.cost)
		rep.out += float(vd.cost)
		c.value = maxf(float(vd.price) * 0.15, float(c.value) * 0.994)
	if (V.cars as Array).size() > 0:
		var cc := 0.0
		for c in V.cars: cc += float(vehicle(String(c.id)).cost)
		FinanceSys.record(s, -cc, "Veículos (manutenção e seguro)")
	# investimentos (podem ganhar ou perder)
	var gain := 0.0
	for id in (V.inv as Dictionary).keys():
		var p := product(String(id))
		var v := float(V.inv[id])
		var r := float(p.get("mean", 0)) + _gauss() * float(p.get("sd", 0))
		if String(id) == "negocios" and R() < 0.02: r -= 0.25    # negócio que dá errado
		var nv := maxf(0.0, v * (1.0 + r))
		gain += nv - v
		V.inv[id] = nv
	rep.inv = gain
	if absf(gain) >= 1: FinanceSys.record(s, gain, "Rendimento dos investimentos")
	# estilo de vida e família
	var st := style(s)
	var lc := lifestyle_cost(s)
	s.money = float(s.money) - lc
	rep.out += lc
	FinanceSys.record(s, -lc, "Estilo de vida")
	s.life.happy = clampf(float(s.life.happy) + float(st.happy), 0, 100)
	if float(st.get("stress", 0)) > 0: s.life.stress = clampf(float(s.life.stress) + float(st.stress), 0, 100)
	if float(st.pop) > 0: s.pop = clampf(float(s.pop) + float(st.pop), 0, 100)
	var fam := 0.0
	for k in V.kids:
		var age := kid_age(s, k)
		var cost := float(Data.life.child_cost[kid_stage(age)]) * float(st.mult) * 0.7
		if age >= 4 and age <= 17:
			var sc: Dictionary = Data.life.school[int(k.get("school", 0))]
			cost += float(sc.cost)
			k.edu = snappedf(clampf(float(k.edu) + float(sc.edu), 0, 100), 0.01)   # sem resíduo de ponto flutuante (save/load idênticos)
		fam += cost
		k.rel = clampf(float(k.rel) - 0.6, 0, 100)
	if fam > 0:
		s.money = float(s.money) - fam
		rep.out += fam
		FinanceSys.record(s, -fam, "Família e escola")
	# conforto da casa e prestígio do carro
	var mh := main_home(s)
	if not mh.is_empty():
		var cf := float(house(String(mh.id)).comfort)
		s.life.happy = clampf(float(s.life.happy) + cf * 0.4, 0, 100)
		s.life.stress = clampf(float(s.life.stress) - cf * 0.5, 0, 100)
	var mc := main_car(s)
	if not mc.is_empty(): s.pop = clampf(float(s.pop) + float(vehicle(String(mc.id)).prest) * 0.15, 0, 100)
	# gravidez
	if int(V.preg) >= 0 and abs_week(s) >= int(V.preg):
		V.last_birth = _birth(s)
	# conta no vermelho: a reserva de emergência cobre primeiro
	if float(s.money) < 0 and invested(s, "reserva") > 0:
		var cover := minf(-float(s.money), invested(s, "reserva"))
		V.inv.reserva = invested(s, "reserva") - cover
		s.money = float(s.money) + cover
		FinanceSys.record(s, cover, "Reserva de emergência cobriu a conta")
	# histórico do patrimônio (gráfico)
	var wh: Array = V.get("wealth_hist", [])
	wh.append(int(wealth(s).net))
	V.wealth_hist = wh.slice(-60)
	V.last_week = rep
	return rep

static func _hist(s: Dictionary, t: String) -> void:
	var h: Array = s.vida.hist
	h.push_front({"t": t, "d": CalendarSys.date_str(s)})
	if h.size() > 30: h.resize(30)

# ================================================================= aposentadoria
## Planejamento: quanto a vida custa por semana SEM o salário, quanto o patrimônio rende sozinho
## e por quantos anos (temporadas) o dinheiro sustenta a família.
static func retirement_plan(s: Dictionary) -> Dictionary:
	ensure(s)
	var fl := weekly_flow(s)
	var cost := 0.0
	for k in fl.exp:
		if not String(k).begins_with("Empresário"): cost += float(fl.exp[k])
	var passive := 0.0
	for id in (s.vida.inv as Dictionary).keys():
		passive += float(s.vida.inv[id]) * float(product(String(id)).get("mean", 0.0))
	var w := wealth(s)
	var liquid := maxf(0.0, float(w.cash) + float(w.inv))
	var weeks_per_year := 15.0
	var years := 999.0
	if cost > passive:
		years = liquid / ((cost - passive) * weeks_per_year)
	var st := "Aposentadoria garantida" if passive >= cost else ("Tranquila" if years >= 30 else ("Atenção" if years >= 10 else "Arriscada"))
	return {"cost": cost, "passive": passive, "years": years, "status": st, "net": float(w.net)}

## Caminhos depois dos gramados (alguns pedem currículo, fama ou dinheiro).
static func post_paths(s: Dictionary) -> Array:
	var lg := LegacySys.score(s)
	var w := wealth(s)
	return [
		{"id": "treinador", "n": "Treinador", "d": "Curso de técnico, auxiliar por 2 anos e depois o banco de um clube.", "ok": lg >= 1100 or float(s.rep) >= 60, "need": "legado de Grande Craque ou reputação 60"},
		{"id": "comentarista", "n": "Comentarista de TV", "d": "Análises ao vivo e a voz que os torcedores reconhecem.", "ok": float(s.pop) >= 45, "need": "popularidade 45"},
		{"id": "empresario", "n": "Empresário", "d": "Rede de academias, escolinha de futebol e investimentos.", "ok": float(w.net) >= 1000000, "need": "patrimônio de € 1 milhão"},
		{"id": "embaixador", "n": "Embaixador do clube", "d": "Rosto da instituição em eventos, base e projetos sociais.", "ok": (s.titles as Array).size() >= 5 or bool(s.get("captain", false)), "need": "5 títulos ou ter sido capitão"},
		{"id": "familia", "n": "Vida em família", "d": "Tempo para casa, filhos e tudo o que o futebol adiou.", "ok": true, "need": ""}]

static func choose_path(s: Dictionary, id: String) -> Dictionary:
	if not s.has("legacy"): return {}
	for p in post_paths(s):
		if String(p.id) == id and p.ok:
			s.legacy.path = id
			NewsSys.add(s, "%s define o futuro: %s." % [s.n, String(p.n).to_lower()], "carreira")
			return {"title": String(p.n), "text": String(p.d), "fx": {}, "expr": "comemorando"}
	return {}
