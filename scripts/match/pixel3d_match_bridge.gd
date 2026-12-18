class_name P3DMatchBridge
extends RefCounted
## v22.3 (Fase 02): a ponte entre a finalização 3D e o MatchEngine.
##
##   O MOTOR DECIDE. O JOGADOR INFLUENCIA. A CÂMERA MOSTRA. A CARREIRA REGISTRA.
##
## Fluxo de um lance interativo:
##   1. surge uma chance real (decisão de chute do MatchEngine);
##   2. can_interact() diz se este lance pode virar finalização 3D;
##   3. a cena 3D abre e mostra o atacante;
##   4. o jogador desliza o dedo (ou toca num canto, no modo simplificado);
##   5. o gesto vira uma INTENÇÃO (intent_from_swipe / intent_simple);
##   6. a intenção vai para o MatchEngine.choose(idx, {}, intent);
##   7. o motor calcula o resultado com os atributos reais (intent_mod é só um ajuste pequeno);
##   8. a cena mostra exatamente esse resultado (outcome_of);
##   9. a partida continua.
## Se a cena 3D falhar ou demorar, a tela da partida resolve o lance pelo caminho antigo.
## Tudo aqui é função pura: mesma intenção + mesmo estado = mesmo ajuste (determinístico).
## Nada é gravado no save: a intenção só existe durante o lance.

const GOAL_HALF := 3.66
const GOAL_H := 2.44
const MOD_MAX := 0.08          # o gesto nunca mexe mais que 8 pontos na chance

## Tipos de finalização. attr = atributo real que pesa nesse tipo de chute.
const TYPES := {
	"colocado": {"n": "COLOCADO", "attr": "fin", "power": 0.55, "height": 0.45},
	"forte": {"n": "FORTE", "attr": "for", "power": 0.85, "height": 0.4},
	"rasteiro": {"n": "RASTEIRO", "attr": "fin", "power": 0.6, "height": 0.08},
	"alto": {"n": "POR COBERTURA", "attr": "dec", "power": 0.35, "height": 0.85},
	"cabeceio": {"n": "CABECEIO", "attr": "for", "power": 0.6, "height": 0.4},
	"voleio": {"n": "VOLEIO", "attr": "fin", "power": 0.8, "height": 0.5},
	"primeira": {"n": "DE PRIMEIRA", "attr": "dec", "power": 0.7, "height": 0.35},
}

## Que tipos a situação comporta, a partir do tipo do lance (o texto da opção escolhida).
const ALLOWED := {
	"colocado": ["colocado", "forte", "rasteiro"],
	"forte": ["forte", "colocado", "rasteiro"],
	"rasteiro": ["rasteiro", "colocado", "forte"],
	"alto": ["alto", "colocado"],
	"primeira": ["primeira", "rasteiro", "forte"],
	"voleio": ["voleio", "primeira"],
	"cabeceio": ["cabeceio"],
	"pen": ["colocado", "forte", "alto"],
}

## Tipo do lance pelo texto da opção ("Bater de voleio", "Cavadinha", "Cabecear no canto"...).
static func type_of(option_text: String, is_pen := false) -> String:
	var t := option_text.to_lower()
	if is_pen:
		if "cavadinha" in t: return "alto"
		if "forte" in t or "força" in t or "meio" in t: return "forte"
		return "colocado"
	if "cabe" in t or "testar" in t: return "cabeceio"
	if "voleio" in t or "bate-pronto" in t: return "voleio"
	if "cavadinha" in t or "cobertura" in t or "encobrir" in t: return "alto"
	if "rasteiro" in t: return "rasteiro"
	if "de primeira" in t or "na hora" in t or "empurrar" in t or "completar" in t or "toquinho" in t or "antes d" in t or "antecipar" in t:
		return "primeira"
	if "forte" in t or "bomba" in t or "força" in t or "raça" in t or "meio da rua" in t: return "forte"
	return "colocado"

static func allowed_types(base: String, is_pen := false) -> Array:
	return (ALLOWED["pen"] if is_pen else ALLOWED.get(base, ["colocado"])).duplicate()

## A opção idx do lance atual pode virar finalização 3D interativa?
## Devolve {ok, reason, kind, base, types}. Não mexe em nada.
static func can_interact(ms: MatchEngine, idx: int) -> Dictionary:
	var out := {"ok": false, "reason": "", "kind": "", "base": "", "types": []}
	if ms == null or ms.cur.is_empty() or not ms.cur.has("dec"):
		out.reason = "sem lance"
		return out
	var opts: Array = ms.cur.dec[1]
	var spo := ms.special_opt()
	var o: Array = spo if (idx >= opts.size() and not spo.is_empty()) else opts[clampi(idx, 0, opts.size() - 1)]
	var is_pen := o.size() > 4 and String(o[4]) == "pen"
	out.kind = "pen" if is_pen else String(o[1])
	if String(o[1]) != "shot":
		out.reason = "não é finalização"
		return out
	var sp := String(ms.cur.get("sp", ""))
	if sp == "falta":
		out.reason = "falta tem minigame próprio"
		return out
	out.base = type_of(String(o[0]), is_pen)
	# v25.4: cabeceio (e a cabeçada do escanteio) agora tem cena 3D própria: cruzamento, salto e cabeçada.
	# Na chave de reversão do minicampo 2D (match_pitch2d) fica como antes.
	if sp == "escanteio" and not is_pen: out.base = "cabeceio" if out.base in ["cabeceio", "colocado", "forte"] else out.base
	if (sp == "escanteio" or out.base == "cabeceio") and bool(SaveManager.settings.get("match_pitch2d", false)):
		out.reason = "cabeceio fica no minicampo (reversão)"
		return out
	if not Lance3D.enabled():
		out.reason = "lances 3D desligados"
		return out
	if control_mode() == "assistir":
		out.reason = "modo só assistir"
		return out
	out.types = allowed_types(String(out.base), is_pen)
	out.ok = true
	return out

## "deslizar" (padrão), "toque" (simplificado: botões de canto) ou "assistir" (só a cena, como na v22.1).
static func control_mode() -> String:
	var m := String(SaveManager.settings.get("lance3d_ctrl", "deslizar"))
	return m if m in ["deslizar", "toque", "assistir"] else "deslizar"

## Intenção a partir do chute que a cena montou do gesto (P3DShot.from_swipe).
## Gesto inválido = {} (a cena pede outro gesto; o motor nunca recebe lixo).
static func intent_from_swipe(sw: Dictionary, type: String) -> Dictionary:
	if sw.is_empty() or not bool(sw.get("valid", false)) or not sw.get("target") is Vector3: return {}
	var t: Vector3 = sw.target
	var pw := float(sw.get("power", -1.0))
	var cv := float(sw.get("curve", 0.0))
	if is_nan(t.x) or is_nan(t.y) or is_nan(pw) or is_nan(cv) or pw < 0.0: return {}
	return _make("deslizar", type, t.x, t.y, pw, cv / P3DShot.CURVE_MAX)

## Modo simplificado: o jogador só escolhe o canto (-1 esquerda, 0 meio, 1 direita).
static func intent_simple(corner: int, type: String) -> Dictionary:
	var td: Dictionary = TYPES.get(type, TYPES.colocado)
	var x := 0.4 if corner == 0 else float(signi(corner)) * 2.75
	return _make("toque", type, x, float(td.height) * GOAL_H, float(td.power), 0.0)

static func _make(mode: String, type: String, x: float, y: float, power: float, curve: float) -> Dictionary:
	if not TYPES.has(type): type = "colocado"
	x = clampf(x, -7.5, 7.5)
	y = clampf(y, 0.0, 4.5)
	return {"mode": mode, "type": type, "dir": clampf(x / GOAL_HALF, -2.0, 2.0), "height": clampf(y / GOAL_H, 0.0, 1.85),
		"power": clampf(power, 0.0, 1.0), "curve": clampf(curve, -1.0, 1.0), "precision": precision_of(x, y),
		"target": Vector3(x, y, 0.0)}

## Precisão 0..1: dentro do gol e longe do meio (onde o goleiro está) vale mais. Fora do gol = 0.
static func precision_of(x: float, y: float) -> float:
	if absf(x) > GOAL_HALF - 0.08 or y > GOAL_H - 0.06: return 0.0
	return 0.35 + 0.65 * clampf((absf(x) - 0.9) / 2.3, 0.0, 1.0)

## O ajuste que a intenção faz na chance do lance (pontos de probabilidade, ±MOD_MAX).
## Combina o gesto com os atributos reais: o tipo de chute usa o atributo dele.
static func intent_mod(intent: Dictionary, s: Dictionary, o: Array) -> float:
	if intent.is_empty() or not TYPES.has(String(intent.get("type", ""))): return 0.0
	var type := String(intent.type)
	var prec := float(intent.get("precision", 0.5))
	var pw := float(intent.get("power", 0.5))
	var ht := float(intent.get("height", 0.4))
	var cv := absf(float(intent.get("curve", 0.0)))
	var m := (prec - 0.5) * 0.08
	if prec <= 0.0: m -= 0.03                                   # mirou fora do gol
	if pw > 0.92: m -= 0.02                                      # força demais: a bola sobe
	elif pw >= 0.4 and pw <= 0.85: m += 0.01
	match type:
		"forte": if pw < 0.45: m -= 0.02
		"colocado", "alto": if pw > 0.88: m -= 0.02
		"rasteiro": if ht > 0.5: m -= 0.02
	if type == "alto" and ht < 0.55: m -= 0.02
	if cv > 0.2 and prec > 0.6: m += 0.01                        # efeito bem usado no canto
	var base_attr := String(o[2]) if o.size() > 2 else "fin"
	var ta := String(TYPES[type].attr)
	if s.has("a") and (s.a as Dictionary).has(ta) and (s.a as Dictionary).has(base_attr):
		m += clampf(float(PlayerLogic.attr(s, ta) - PlayerLogic.attr(s, base_attr)) * 0.0015, -0.03, 0.03)
	return clampf(m, -MOD_MAX, MOD_MAX)

## O que a cena 3D mostra para o resultado que o motor decidiu.
## "" = este resultado não tem cena (a partida mostra no minicampo).
static func outcome_of(res: Dictionary) -> String:
	if res.is_empty(): return ""
	if bool(res.get("off", false)): return "IMPEDIMENTO"
	var fx := String(res.get("fx", ""))
	if fx == "gol": return "GOL"
	if bool(res.get("post", false)): return "TRAVE"
	if res.has("saved"): return "DEFESA" if bool(res.saved) else "ERRO"
	return "DEFESA" if "goleiro" in String(res.get("t", "")).to_lower() else "ERRO"
