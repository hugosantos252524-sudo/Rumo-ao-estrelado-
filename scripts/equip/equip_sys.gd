class_name EquipSys
extends RefCounted
## Inventário e equipamentos (v19.2). Catálogo em data/items/equipment.json (IDs permanentes
## EQ-XXX-000). Cada item comprado vira uma instância no save (uid próprio, desgaste próprio).
##
## REGRA DE OURO: o bônus NUNCA é gravado nos atributos (s.a). Ele é calculado na hora, num ponto
## só (bonus()), a partir do que está equipado. Trocar de tela, carregar o save ou equipar de novo
## não acumula nada. PlayerLogic.attr()/ovr() somam o bônus; base_ovr() mostra o OVR sem itens.
##
## Atributos de equipamento -> atributos do jogo (o jogo tem 9 atributos; os 12 do equipamento
## são convertidos aqui, com pesos):
##   VEL = velocidade + 0,5·aceleração · FIN = finalização · PAS = passe + 0,4·controle
##   DRI = drible + 0,6·controle + 0,5·agilidade · FOR = força · RES = resistência · MAR = defesa
##   Reflexo: só goleiro (luvas). Proteção: reduz o risco de lesão (não entra no OVR).

const SLOTS := ["boots", "shin", "socks", "acc1", "acc2", "gloves", "training", "visual"]
const SLOT_NAME := {"boots": "Chuteira principal", "shin": "Caneleira", "socks": "Meias", "acc1": "Acessório 1", "acc2": "Acessório 2",
	"gloves": "Luvas de goleiro", "training": "Equipamento de treino", "visual": "Visual (sem bônus)"}
const CATS := [["todas", "Todos"], ["chuteiras", "Chuteiras"], ["caneleiras", "Caneleiras"], ["luvas", "Luvas"], ["meias", "Meias"],
	["treino", "Treino"], ["acessorios", "Acessórios"], ["cosmeticos", "Uniformes e cosméticos"]]
const RARITIES := ["comum", "incomum", "raro", "epico", "lendario"]
const RAR_NAME := {"comum": "Comum", "incomum": "Incomum", "raro": "Raro", "epico": "Épico", "lendario": "Lendário"}
const RAR_COLOR := {"comum": Color("#9e9e9e"), "incomum": Color("#4caf50"), "raro": Color("#2f7bff"), "epico": Color("#b05cff"), "lendario": Color("#e8b33a")}
const STAT_NAME := {"vel": "Velocidade", "ace": "Aceleração", "fin": "Finalização", "pas": "Passe", "con": "Controle", "dri": "Drible",
	"for": "Força", "res": "Resistência", "def": "Defesa", "ref": "Reflexo", "agi": "Agilidade", "pro": "Proteção"}
const STAT_ORDER := ["vel", "ace", "fin", "pas", "con", "dri", "for", "res", "def", "ref", "agi", "pro"]
## conversão (atributo do jogo <- [atributo do equipamento, peso])
const MAP := {"vel": [["vel", 1.0], ["ace", 0.5]], "fin": [["fin", 1.0]], "pas": [["pas", 1.0], ["con", 0.4]],
	"dri": [["dri", 1.0], ["con", 0.6], ["agi", 0.5]], "for": [["for", 1.0]], "res": [["res", 1.0]], "mar": [["def", 1.0]]}
const CAP_ATTR := 6          # bônus máximo dos itens em cada atributo do jogo
const CAP_PROTECT := 0.3     # proteção reduz no máximo 30% do risco de lesão
const CAP_TRAIN := 0.2       # equipamento de treino: no máximo +20% de chance de evoluir
## desgaste por uso (pontos de conservação, de 100)
const WEAR := {"match": {"boots": 3, "socks": 4, "shin": 2, "acc1": 1, "acc2": 1, "gloves": 2}, "training": {"training": 3, "boots": 1, "socks": 1}}
const SELL_K := 0.45

static var _items: Dictionary = {}
static var _list: Array = []

static func catalog() -> Array:
	if _list.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/items/equipment.json"))
		if d is Dictionary:
			_list = d.items
			for it in _list: _items[String(it.id)] = it
	return _list

static func item(id: String) -> Dictionary:
	catalog()
	return _items.get(id, {})

## Garante a estrutura no save (migração: saves antigos ganham a chuteira de base, sem bônus,
## e as recompensas dos patrocínios que já tinham).
static func ensure(s: Dictionary) -> void:
	if s.is_empty(): return
	if not s.has("inv") or not (s.inv is Dictionary):
		s.inv = {"items": [], "eq": {}, "hist": [], "seq": 0, "v": 1}
		var u := _add(s, "EQ-CHU-001", "inicial")
		s.inv.eq["boots"] = u
	for k in ["items", "hist"]:
		if not s.inv.has(k): s.inv[k] = []
	if not s.inv.has("eq"): s.inv.eq = {}
	if not s.inv.has("seq"): s.inv.seq = (s.inv.items as Array).size()
	# equipados que não existem mais na mochila (save mexido): solta, sem quebrar
	for sl in (s.inv.eq as Dictionary).keys():
		if inst(s, String(s.inv.eq[sl])).is_empty(): s.inv.eq.erase(sl)
	for sp in s.get("sp", []): on_sponsor(s, String(sp.n), true)

static func _add(s: Dictionary, id: String, src: String) -> String:
	s.inv.seq = int(s.inv.seq) + 1
	var uid := "%s#%d" % [id, int(s.inv.seq)]
	(s.inv.items as Array).append({"uid": uid, "id": id, "cond": 100.0, "src": src, "d": int(s.get("day", 0)), "seas": int(s.get("seas", 1))})
	return uid

static func inst(s: Dictionary, uid: String) -> Dictionary:
	if not s.has("inv"): return {}
	for x in s.inv.items:
		if String(x.uid) == uid: return x
	return {}

static func owned(s: Dictionary, id: String) -> int:
	if not s.has("inv"): return 0
	return (s.inv.items as Array).filter(func(x): return String(x.id) == id).size()

static func equipped_uid(s: Dictionary, slot: String) -> String:
	if not s.has("inv"): return ""
	return String(s.inv.eq.get(slot, ""))

static func is_equipped(s: Dictionary, uid: String) -> bool:
	return s.has("inv") and uid in (s.inv.eq as Dictionary).values()

static func slots_for(it: Dictionary) -> Array:
	var sl := String(it.get("slot", ""))
	return ["acc1", "acc2"] if sl == "acc" else [sl]

## Motivo para NÃO poder equipar (vazio = pode).
static func block_reason(s: Dictionary, it: Dictionary) -> String:
	var rq: Dictionary = it.get("req", {})
	if rq.has("pos") and not String(s.get("pos", "")) in rq.pos:
		return "Só para %s. Jogador de linha não recebe bônus de luvas de goleiro." % "/".join(rq.pos).to_lower() if "Goleiro" in rq.pos else "Não é para a sua posição."
	if int(rq.get("lvl", 0)) > int(s.get("lvl", 1)): return "Exige nível %d." % int(rq.lvl)
	if int(rq.get("rep", 0)) > int(s.get("rep", 0)): return "Exige reputação %d." % int(rq.rep)
	return ""

## Contrato de patrocínio de chuteiras: só a marca do patrocinador na chuteira principal.
## A cláusula de exclusividade vale na temporada em que o contrato é fechado e na seguinte
## (o patrocínio continua pagando depois; só a exigência da marca termina).
static func sponsor_brand_lock(s: Dictionary) -> String:
	if not s.has("inv"): return ""
	for sp in s.get("sp", []):
		if String(sp.n) == "Chuteiras Alfa" and int(s.inv.get("alfa_until", 0)) >= int(s.get("seas", 1)): return "Alfa"
	return ""

static func lock_until(s: Dictionary) -> int:
	return int(s.inv.get("alfa_until", 0)) if s.has("inv") else 0

static func can_equip(s: Dictionary, uid: String, slot: String = "") -> String:
	var x := inst(s, uid)
	if x.is_empty(): return "Item não encontrado."
	var it := item(String(x.id))
	var sl: String = slot if slot != "" else (String(slots_for(it)[0]) if not slots_for(it).is_empty() else "")
	if not sl in slots_for(it): return "Esse item não vai nesse espaço."
	var r := block_reason(s, it)
	if r != "": return r
	var lock := sponsor_brand_lock(s)
	if sl == "boots" and lock != "" and String(it.get("brand", "")) != lock:
		return "Contrato com Chuteiras Alfa: na partida, só chuteiras da marca Alfa."
	return ""

## Equipa no espaço (acessório: o espaço livre, ou o 1). Devolve "" ou o motivo do bloqueio.
## O item que estava no espaço volta para a mochila (nunca dois itens no mesmo espaço; o mesmo
## item nunca em dois espaços).
static func equip(s: Dictionary, uid: String, slot: String = "") -> String:
	ensure(s)
	var x := inst(s, uid)
	if x.is_empty(): return "Item não encontrado."
	var it := item(String(x.id))
	var opts := slots_for(it)
	if slot == "":
		slot = opts[0]
		if opts.size() > 1:
			for o in opts:
				if equipped_uid(s, o) == "": slot = o; break
	var why := can_equip(s, uid, slot)
	if why != "": return why
	for k in (s.inv.eq as Dictionary).keys():
		if String(s.inv.eq[k]) == uid: s.inv.eq.erase(k)
	s.inv.eq[slot] = uid
	GameManager.changed()
	return ""

static func unequip(s: Dictionary, slot: String) -> String:
	ensure(s)
	if slot == "boots" and sponsor_brand_lock(s) != "": return "Contrato com Chuteiras Alfa: a chuteira do patrocinador fica no pé."
	s.inv.eq.erase(slot)
	GameManager.changed()
	return ""

## Eficiência pelo desgaste: 100% de conservação = 100%; 0% = 60% (nunca some).
static func efficiency(s: Dictionary, x: Dictionary) -> float:
	if not wear_on(): return 1.0
	return 0.6 + 0.4 * clampf(float(x.get("cond", 100)) / 100.0, 0.0, 1.0)

static func wear_on() -> bool:
	return bool(SaveManager.settings.get("equip_wear", true))

## Soma dos atributos de equipamento (já com eficiência), só de itens equipados válidos.
static func eq_stats(s: Dictionary, override: Dictionary = {}) -> Dictionary:
	var tot := {}
	if not s.has("inv") and override.is_empty(): return tot
	var eq: Dictionary = (s.inv.eq as Dictionary).duplicate() if s.has("inv") else {}
	for k in override: eq[k] = override[k]
	var seen := {}
	for sl in eq:
		var uid := String(eq[sl])
		if uid == "" or seen.has(uid): continue   # o mesmo item nunca conta duas vezes
		seen[uid] = true
		var x := inst(s, uid)
		if x.is_empty(): continue
		var it := item(String(x.id))
		if it.is_empty() or block_reason(s, it) != "": continue   # requisito perdido (ex.: posição) = sem bônus
		var ef := efficiency(s, x)
		for k in it.get("st", {}):
			tot[k] = float(tot.get(k, 0.0)) + float(it.st[k]) * ef
	return tot

## Bônus por atributo do jogo (inteiro, com teto). ÚNICO lugar onde o bônus é calculado.
static func bonus(s: Dictionary, override: Dictionary = {}) -> Dictionary:
	var st := eq_stats(s, override)
	var out := {}
	if st.is_empty(): return out
	for k in MAP:
		var v := 0.0
		for p in MAP[k]: v += float(st.get(p[0], 0.0)) * float(p[1])
		var b := clampi(int(round(v)), -CAP_ATTR, CAP_ATTR)
		if b != 0: out[k] = b
	return out

## Multiplicador do risco de lesão (proteção).
static func injury_mult(s: Dictionary) -> float:
	return 1.0 - minf(CAP_PROTECT, float(eq_stats(s).get("pro", 0.0)) * 0.04)

## Bônus de evolução no treino (equipamento de treino).
static func train_bonus(s: Dictionary) -> float:
	var x := inst(s, equipped_uid(s, "training"))
	if x.is_empty(): return 0.0
	return minf(CAP_TRAIN, float(item(String(x.id)).get("train", 0.0)) * efficiency(s, x))

## Comparação: OVR e atributos se o item entrar no espaço (sem mudar nada no save).
static func preview(s: Dictionary, uid: String, slot: String = "") -> Dictionary:
	var x := inst(s, uid)
	var it := item(String(x.get("id", ""))) if not x.is_empty() else {}
	if slot == "" and not it.is_empty(): slot = slots_for(it)[0]
	var b0 := bonus(s)
	var b1 := bonus(s, {slot: uid})
	var d := {}
	for k in Data.attr_keys():
		var v := int(b1.get(k, 0)) - int(b0.get(k, 0))
		if v != 0: d[k] = v
	return {"ovr0": PlayerLogic.ovr(s), "ovr1": PlayerLogic.ovr_with(s, b1), "diff": d, "slot": slot}

## Comparação de um item da loja (ainda não comprado).
static func preview_id(s: Dictionary, id: String) -> Dictionary:
	ensure(s)
	var it := item(id)
	var tmp := "__preview__"
	(s.inv.items as Array).append({"uid": tmp, "id": id, "cond": 100.0})
	var slot: String = slots_for(it)[0]
	if slots_for(it).size() > 1 and equipped_uid(s, "acc1") != "" and equipped_uid(s, "acc2") == "": slot = "acc2"
	var r := preview(s, tmp, slot)
	(s.inv.items as Array).pop_back()
	return r

# ---------- loja ----------
## Estoque da semana: comuns e incomuns sempre; raros, épicos e lendários aparecem com menos
## frequência (raridade = disponibilidade). Exclusivos de patrocínio nunca estão à venda.
static func stock(s: Dictionary) -> Array:
	var wk := int(s.get("seas", 1)) * 100 + int(int(s.get("day", 0)) / 7.0)
	var out := []
	for it in catalog():
		if String(it.get("excl", "")) != "" or int(it.price) <= 0: continue
		var p: float = {"comum": 1.0, "incomum": 1.0, "raro": 0.6, "epico": 0.35, "lendario": 0.2}.get(String(it.rar), 1.0)
		var roll := float(absi(("%s:%d:%s" % [String(it.id), wk, PlayerLogic.seed_name(s)]).hash()) % 1000) / 1000.0  # v27.5: nome original
		if roll < p: out.append(it)
	return out

static func next_restock_days(s: Dictionary) -> int:
	return 7 - int(s.get("day", 0)) % 7

static func buy(s: Dictionary, id: String) -> Dictionary:
	ensure(s)
	var it := item(id)
	if it.is_empty(): return {"ok": false, "t": "Item inexistente."}
	if String(it.get("excl", "")) != "": return {"ok": false, "t": "Item exclusivo de patrocínio: não está à venda."}
	if not stock(s).any(func(x): return String(x.id) == id): return {"ok": false, "t": "Fora de estoque nesta semana."}
	var rq: Dictionary = it.get("req", {})
	if rq.has("pos") and not String(s.get("pos", "")) in rq.pos: return {"ok": false, "t": block_reason(s, it)}
	var price := int(it.price)
	if float(s.money) < price: return {"ok": false, "t": "Saldo insuficiente: faltam € %d." % (price - int(float(s.money)))}
	s.money = float(s.money) - price
	var uid := _add(s, id, "loja")
	_hist(s, "Compra", String(it.n), -price)
	FinanceSys.record(s, -price, "Loja: " + String(it.n))
	GameManager.changed()
	return {"ok": true, "uid": uid, "t": "%s comprado por € %d." % [it.n, price]}

static func sell_value(s: Dictionary, x: Dictionary) -> int:
	var it := item(String(x.id))
	return int(float(it.get("price", 0)) * SELL_K * (0.5 + 0.5 * float(x.get("cond", 100)) / 100.0))

static func sell(s: Dictionary, uid: String) -> Dictionary:
	ensure(s)
	var x := inst(s, uid)
	if x.is_empty(): return {"ok": false, "t": "Item não encontrado."}
	var it := item(String(x.id))
	if String(it.get("excl", "")) != "" and (s.get("sp", []) as Array).any(func(sp): return String(sp.n) == String(it.excl)):
		return {"ok": false, "t": "Item do contrato com %s: não pode ser vendido durante o contrato." % it.excl}
	if is_equipped(s, uid):
		for k in (s.inv.eq as Dictionary).keys():
			if String(s.inv.eq[k]) == uid:
				var why := unequip(s, k)
				if why != "": return {"ok": false, "t": why}
	var v := sell_value(s, x)
	(s.inv.items as Array).erase(x)
	s.money = float(s.money) + v
	_hist(s, "Venda", String(it.n), v)
	if v > 0: FinanceSys.record(s, v, "Venda: " + String(it.n))
	GameManager.changed()
	return {"ok": true, "t": "%s vendido por € %d." % [it.n, v]}

static func repair_cost(s: Dictionary, x: Dictionary) -> int:
	var it := item(String(x.id))
	return int(ceil(float(maxi(int(it.get("price", 0)), 60)) * 0.2 * (100.0 - float(x.get("cond", 100))) / 100.0))

static func repair(s: Dictionary, uid: String) -> Dictionary:
	var x := inst(s, uid)
	if x.is_empty(): return {"ok": false, "t": "Item não encontrado."}
	var c := repair_cost(s, x)
	if c <= 0: return {"ok": false, "t": "O item já está novo."}
	if float(s.money) < c: return {"ok": false, "t": "Saldo insuficiente para a revisão (€ %d)." % c}
	s.money = float(s.money) - c
	x.cond = 100.0
	_hist(s, "Revisão", String(item(String(x.id)).n), -c)
	FinanceSys.record(s, -c, "Revisão de equipamento")
	GameManager.changed()
	return {"ok": true, "t": "Revisado: como novo (€ %d)." % c}

static func _hist(s: Dictionary, kind: String, what: String, v: int) -> void:
	var h: Array = s.inv.hist
	h.push_front({"k": kind, "n": what, "v": v, "d": int(s.get("day", 0)), "seas": int(s.get("seas", 1))})
	if h.size() > 60: h.resize(60)

# ---------- uso ----------
## Desgaste moderado depois de partida/treino (opcional nas Configurações). Nada é destruído.
static func wear(s: Dictionary, kind: String) -> void:
	if not s.has("inv") or not wear_on(): return
	var w: Dictionary = WEAR.get(kind, {})
	for sl in w:
		var x := inst(s, equipped_uid(s, sl))
		if x.is_empty(): continue
		var it := item(String(x.id))
		var k := 0.6 if String(it.get("rar", "")) in ["epico", "lendario"] else 1.0   # material melhor dura mais
		x.cond = maxf(0.0, float(x.get("cond", 100)) - float(w[sl]) * k)

## Patrocínio fechado: entrega o equipamento exclusivo (uma vez) e veste a chuteira do contrato.
static func on_sponsor(s: Dictionary, sponsor: String, silent: bool = false) -> void:
	if not s.has("inv"): return
	for it in catalog():
		if String(it.get("excl", "")) != sponsor: continue
		var got := (s.inv.get("rewards", []) as Array)
		if String(it.id) in got: continue
		got.append(String(it.id))
		s.inv.rewards = got
		var uid := _add(s, String(it.id), "patrocinio")
		_hist(s, "Patrocínio", String(it.n), 0)
		if String(it.slot) == "boots":
			s.inv.eq["boots"] = uid
			# save antigo que já tinha o contrato: a cláusula termina nesta temporada
			s.inv.alfa_until = int(s.get("seas", 1)) + (0 if silent else 1)
		if not silent:
			NewsSys.add(s, "%s recebe o equipamento exclusivo %s do patrocinador %s." % [s.n, it.n, sponsor], "mercado")
			NotifCenter.push(s, "carreira", "PRESENTE DO PATROCINADOR", "%s chegou ao seu inventário." % it.n, "inventory", "sp:" + String(it.id))

static func icon(id: String) -> Texture2D:
	var it := item(id)
	var p := String(it.get("img", ""))
	return Assets.tex(p) if p != "" and ResourceLoader.exists(p) else Assets.lib_icon("selo_estrela")

static func stat_line(it: Dictionary) -> String:
	var parts := []
	for k in STAT_ORDER:
		if it.get("st", {}).has(k):
			var v := int(it.st[k])
			parts.append("%s %s%d" % [STAT_NAME[k], "+" if v > 0 else "", v])
	if float(it.get("train", 0.0)) > 0: parts.append("Treino +%d%%" % int(round(float(it.train) * 100)))
	return ", ".join(parts) if not parts.is_empty() else "Sem bônus (visual)"
