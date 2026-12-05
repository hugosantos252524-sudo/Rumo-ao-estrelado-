class_name FinanceSys
extends RefCounted
## Finanças: salário semanal, patrocínios, despesas, bens e extrato.

static func record(s: Dictionary, v: float, what: String) -> void:
	var arr: Array = s.get("ledger", [])
	arr.push_front({"d": int(s.day), "seas": int(s.seas), "v": v, "t": what})
	if arr.size() > 40: arr.resize(40)
	s.ledger = arr

static func sponsor_income(s: Dictionary) -> int:
	var tot := 0
	for sp in s.get("sp", []):
		tot += int(sp.weekly)
	return tot

## Despesas fixas do fechamento (aluguel se não tiver casa, empresário e serviços pessoais).
## Casa própria, carros, família e estilo de vida ficam no VidaSys (sem cobrar em dobro).
static func expenses(s: Dictionary) -> int:
	if s.stage != "pro":
		return 10   # alojamento da base pago pelo clube; só despesas pessoais
	var e := 0
	if not s.has("vida") or (s.vida.homes as Array).is_empty():
		e += 90   # aluguel
	if s.get("agent", false):
		e += int(float(s.sal) * float(Data.economy.agent_cut))
	for a in Data.economy.assets:
		if a.id in s.get("own", []) and a.id in ["phy", "nut", "cloth"]:
			e += int(int(a.price) * 0.002)
	return e

static func weekly_net(s: Dictionary) -> int:
	return int(s.sal) + sponsor_income(s) - expenses(s)

## Fechamento semanal: salário, patrocínios, despesas e efeitos dos bens.
static func weekly(s: Dictionary) -> Dictionary:
	var sal := int(s.sal)
	var spi := sponsor_income(s)
	var ex := expenses(s)
	s.money = float(s.money) + sal + spi - ex
	if sal > 0: record(s, sal, "Salário")
	if spi > 0: record(s, spi, "Patrocínios")
	record(s, -ex, "Despesas da semana")
	if float(s.money) < 0:
		PlayerLogic.ch(s, {"mor": -3}, "")
		NewsSys.add(s, "%s está com as contas no vermelho." % s.n, "polemica")
	for a in Data.economy.assets:
		if a.id in s.get("own", []):
			for k in a.weekly:
				PlayerLogic.ch(s, {k: float(a.weekly[k])}, "")
	_check_sponsors(s)
	return {"sal": sal, "sp": spi, "ex": ex}

static func _check_sponsors(s: Dictionary) -> void:
	var have := []
	for sp in s.get("sp", []): have.append(sp.n)
	for sp in Data.economy.sponsors:
		if not sp.n in have and float(s.pop) >= float(sp.pop) and s.stage == "pro":
			var arr: Array = s.get("sp", [])
			arr.append({"n": sp.n, "weekly": int(sp.weekly)})
			s.sp = arr
			NewsSys.add(s, "%s fecha patrocínio com %s (€ %d por semana)." % [s.n, sp.n, int(sp.weekly)], "mercado")
			EquipSys.on_sponsor(s, String(sp.n))
			return

## Só serviços pessoais (roupas, fisioterapeuta, nutricionista): casa e carro agora são
## imóveis e veículos de verdade na tela VIDA (VidaSys), com manutenção e valor de mercado.
const SERVICES := ["cloth", "phy", "nut"]

static func can_buy(s: Dictionary, id: String) -> bool:
	if not id in SERVICES: return false
	for a in Data.economy.assets:
		if a.id == id:
			return float(s.money) >= float(a.price) and not id in s.get("own", [])
	return false

static func buy(s: Dictionary, id: String) -> bool:
	for a in Data.economy.assets:
		if a.id == id and can_buy(s, id):
			s.money = float(s.money) - float(a.price)
			var own: Array = s.get("own", [])
			own.append(id)
			s.own = own
			record(s, -float(a.price), "Compra: " + String(a.n))
			NewsSys.add(s, "%s compra: %s." % [s.n, a.n], "carreira")
			return true
	return false

static func fmt(v: float) -> String:
	var neg := v < 0
	var n := int(absf(v))
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "." + t.right(3) + out
		t = t.left(t.length() - 3)
	return ("-€ " if neg else "€ ") + t + out
