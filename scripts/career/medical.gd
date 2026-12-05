class_name MedicalSys
extends RefCounted
## Departamento médico: tipo de lesão, previsão de retorno e escolhas de tratamento (1 por dia).

const TYPES := [[5, "Contusão leve"], [10, "Estiramento muscular"], [17, "Lesão na coxa"], [24, "Entorse no tornozelo"], [999, "Lesão grave no joelho"]]

static func injure(s: Dictionary, days: int, cause: String) -> void:
	var name := ""
	for t in TYPES:
		if days <= int(t[0]):
			name = t[1]
			break
	s.inj_days = days
	s.inj = {"type": name, "total": days, "cause": cause, "d": int(s.day), "seas": int(s.seas)}
	s.rush = false

static func info(s: Dictionary) -> Dictionary:
	return s.get("inj", {"type": "Lesão", "total": maxi(1, int(s.get("inj_days", 1))), "cause": ""})

static func can_treat(s: Dictionary) -> bool:
	return int(s.get("med_day", -1)) != CoachChallenge.abs_day(s)

const OPTIONS := [
	["padrao", "Tratamento padrão do clube", "Grátis · −1 dia extra", 0, 1],
	["fisio", "Fisioterapia intensiva", "€ 500 · −3 dias", 500, 3],
	["camara", "Câmara hiperbárica", "€ 1.500 · −5 dias", 1500, 5],
	["voltar", "Pedir para voltar já", "Volta agora · 30% de risco de nova lesão no próximo jogo", 0, 0],
]

static func treat(s: Dictionary, id: String) -> Dictionary:
	if int(s.get("inj_days", 0)) <= 0:
		return {"title": "Tudo certo", "text": "Você não está lesionado.", "fx": {}, "expr": "feliz"}
	if not can_treat(s):
		return {"title": "Já tratado hoje", "text": "O departamento médico atende você de novo amanhã.", "fx": {}, "blocked": true, "expr": "pensativo"}
	for o in OPTIONS:
		if o[0] != id: continue
		if float(s.money) < float(o[3]):
			return {"title": "Sem dinheiro", "text": "Esse tratamento custa %s." % FinanceSys.fmt(o[3]), "fx": {}, "blocked": true, "expr": "pensativo"}
		s.med_day = CoachChallenge.abs_day(s)
		if int(o[3]) > 0:
			s.money = float(s.money) - float(o[3])
			FinanceSys.record(s, -float(o[3]), o[1])
		if id == "voltar":
			s.inj_days = 0
			s.rush = true
			PlayerLogic.ch(s, {"coach": 2}, "Quis voltar antes da lesão")
			NewsSys.add(s, "%s pede para voltar antes do previsto. O médico não gostou." % s.n, "lesao")
			return {"title": "De volta (com risco)", "text": "Você está liberado, mas o corpo ainda não está 100%.", "fx": {"coach": 2}, "expr": "determinado"}
		s.inj_days = maxi(0, int(s.inj_days) - int(o[4]))
		var txt := "Faltam %d dia(s) para voltar." % s.inj_days if int(s.inj_days) > 0 else "Recuperado! Liberado para treinar."
		if int(s.inj_days) == 0: NewsSys.add(s, "%s está recuperado." % s.n, "carreira")
		return {"title": o[1], "text": txt, "fx": {"money": -float(o[3])} if int(o[3]) > 0 else {}, "expr": "feliz" if int(s.inj_days) == 0 else "pensativo"}
	return {}

## Chance extra de lesão por ter voltado antes (usada no fim da partida).
static func rush_risk(s: Dictionary) -> float:
	return 0.3 if s.get("rush", false) else 0.0
