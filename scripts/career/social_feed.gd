class_name SocialFeed
extends RefCounted
## v24.8 Football Social: o que os outros perfis estão falando da sua carreira.
## Tudo simulado e offline. O feed é montado na hora a partir das notícias que a carreira já guarda
## (nada novo vai para o save) e usa um sorteio próprio por notícia: abrir a tela não muda o
## sorteio da carreira, e a mesma notícia sempre gera o mesmo post.
## Os perfis são fictícios (clube do jogador, imprensa, torcida, companheiros, rival).

const MAX_ITEMS := 8
const PRESS := "@bola_na_rede"
const MARKET := "@mercado_da_bola"

## Categoria da notícia -> quem posta e como.
const KIND := {
	"partida": "club", "premio": "club", "derrota": "fans_bad", "polemica": "press_bad", "rival": "rival",
	"mercado": "market", "proposta": "market", "contrato": "club", "lesao": "club_care", "carreira": "mate", "clube": "club",
}

## Comentários que combinam com o assunto do post (os de lance só aparecem em post de jogo).
const LINES := {
	"general": ["Esse garoto tem futuro.", "Orgulho de ter você no time!", "Que jogador! Fica no clube pra sempre.", "Esse é o futuro da seleção.", "Melhor promessa da base dos últimos anos.", "Camisa vendida! Já comprei a minha."],
	"market": ["Não vende, diretoria!", "Se for, vai fazer história lá fora.", "Fica, por favor!", "Quanto será que pagam?", "Ainda tem muito a mostrar aqui."],
	"care": ["Volta logo, craque!", "Recupera com calma.", "Estamos com você!", "Força, garoto!"],
	"controversy": ["Precisa controlar a cabeça.", "Muita marra e pouco futebol hoje.", "Calma, jovem, ainda vai acertar.", "Isso não pode se repetir."],
	"rival": ["Isso vai dar jogo!", "Rivalidade boa demais.", "Responde dentro de campo!", "Pipoca na mão para o próximo duelo."],
}

static func _lines(cat: String, tone: String) -> Array:
	match tone:
		"care": return LINES.care
		"rival": return LINES.rival
		"bad": return Data.match_events.get("social_bad", []) if cat == "derrota" else LINES.controversy
	if cat == "partida" or cat == "premio": return Data.match_events.get("social_good", [])
	if cat == "mercado" or cat == "proposta": return LINES.market
	return LINES.general

static func handle(name: String) -> String:
	var t := name.to_lower().strip_edges()
	for pair in [["á", "a"], ["à", "a"], ["â", "a"], ["ã", "a"], ["é", "e"], ["ê", "e"], ["í", "i"], ["ó", "o"], ["ô", "o"], ["õ", "o"], ["ú", "u"], ["ç", "c"]]:
		t = t.replace(pair[0], pair[1])
	var out := ""
	for ch in t:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"): out += ch
		elif ch == " " and not out.ends_with("_"): out += "_"
	return "@" + out.trim_suffix("_")

static func _rng(item: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d|%d" % [String(item.get("t", "")), int(item.get("d", 0)), int(item.get("seas", 1))])
	return r

static func _pick(r: RandomNumberGenerator, a: Array) -> Variant:
	return a[r.randi_range(0, a.size() - 1)] if not a.is_empty() else ""

static func _mate(s: Dictionary, r: RandomNumberGenerator) -> String:
	var sq: Array = s.get("squad", [])
	if sq.is_empty(): return "Companheiro"
	for p in sq:
		if p.get("cap", false) and r.randf() < 0.5: return String(p.n)
	return String(_pick(r, sq).n)

## Lista de posts (mais recentes primeiro). Cada um: {who, at, text, likes, c: [comentários], tone}
static func build(s: Dictionary) -> Array:
	var out: Array = []
	var nick := String(s.get("nick", s.get("n", "")))
	var club := String(s.get("club", ""))
	var fol := maxi(int(s.get("soc", {}).get("fol", 300)), 50)
	var fans := ["bruno", "lu", "tigrao", "gabi", "zeca", "mari", "rafa10", "lobo_fiel", "nanda", "juca"]
	for item in s.get("news", []):
		if out.size() >= MAX_ITEMS: break
		var cat := String(item.get("cat", ""))
		if not KIND.has(cat): continue
		var t := String(item.get("t", ""))
		if t == "": continue
		var r := _rng(item)
		var kind := String(KIND[cat])
		var who := ""
		var txt := ""
		var tone := "good"
		match kind:
			"club":
				who = handle(club) + "_oficial"
				txt = String(_pick(r, ["Comunicado: %s", "%s Vamos juntos!", "%s Seguimos!"])) % t
			"club_care":
				who = handle(club) + "_oficial"
				txt = "Força, %s! O departamento médico já está cuidando de você. %s" % [nick, t]
				tone = "care"
			"fans_bad":
				who = "@torcida_" + handle(club).substr(1)
				txt = String(_pick(r, ["Dia ruim. %s Cabeça erguida e próximo jogo.", "%s Precisamos de mais raça."])) % t
				tone = "bad"
			"press_bad":
				who = PRESS
				txt = "POLÊMICA: %s" % t
				tone = "bad"
			"rival":
				var rv: Dictionary = s.get("rv", {})
				who = handle(String(rv.get("n", "rival"))) if not rv.is_empty() else PRESS
				txt = String(_pick(r, ["Ele fala muito. Em campo a gente resolve.", "Respeito, mas o próximo duelo é meu.", "Quero ver repetir isso contra mim."]))
				tone = "rival"
			"market":
				who = MARKET
				txt = "MERCADO: %s Fontes confirmam o interesse." % t if r.randf() < 0.5 else "EXCLUSIVO: %s" % t
			"mate":
				who = handle(_mate(s, r))
				txt = String(_pick(r, ["Orgulho de jogar ao lado do %s! %s", "Esse %s vai longe. %s", "Trabalho no CT dando resultado, %s! %s"])) % [nick, t]
		var base := fol * (0.04 if who == PRESS or who == MARKET else 0.08)
		var likes := int(base * (0.6 + r.randf() * 1.2)) + r.randi_range(3, 40)
		var lines: Array = _lines(cat, tone)
		var c: Array = []
		var i0 := r.randi_range(0, lines.size() - 1)
		var i1 := (i0 + r.randi_range(1, maxi(1, lines.size() - 1))) % lines.size()
		for i in [i0, i1]:
			c.append("@%s_%d: %s" % [String(_pick(r, fans)), r.randi_range(1, 99), String(lines[i])])
		out.append({"who": who, "at": int(item.get("d", 0)), "text": txt, "likes": likes, "c": c, "tone": tone, "cat": cat})
	return out
