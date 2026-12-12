class_name P3DPlayBridge
extends RefCounted
## v22.4 (Fase 03): a ponte entre a construção de jogadas em 3D (passes e dribles) e o MatchEngine.
##
##   O MOTOR SIMULA. O JOGADOR PARTICIPA. OS COMPANHEIROS SE MOVIMENTAM.
##   A CÂMERA APRESENTA. A CARREIRA REGISTRA.
##
## Fluxo de uma jogada:
##   1. o MatchEngine oferece um lance de passe ou drible (opção normal da partida);
##   2. can_interact() diz se esse lance abre a construção 3D (Configurações: sempre, só os
##      importantes ou nunca; o jogador não precisa controlar todo passe);
##   3. a cena mostra o herói com a bola, os companheiros se movimentando e os marcadores;
##   4. o jogador desliza o dedo (ou toca num botão: PASSE, PASSE LONGO, DRIBLE, PROTEGER BOLA...);
##   5. o gesto vira INTENÇÃO (tipo + precisão); a intenção vai para MatchEngine.choose(idx, {}, intent);
##   6. o motor decide com os atributos reais (intent_mod é só um ajuste pequeno, ±6 pontos);
##   7. a cena mostra o que o motor decidiu: passe certo, assistência, interceptação, desarme,
##      duelo, bola protegida, drible certo ou gol;
##   8. se a jogada armou uma chance (res.play.chain), o próximo lance da partida é a finalização
##      da Fase 02.
## Funções puras: mesma intenção + mesmo estado = mesmo resultado. Nada vai para o save.

const MOD_MAX := 0.06          # a construção mexe menos que a finalização (±6 pontos)
const CHAIN_PCT := 30          # das jogadas que "criam perigo", quantas viram chance de finalização
const CHAIN_MAX := 2           # no máximo duas por partida (não muda o ritmo do jogo)

## Tipos de passe. attr = atributo real (os mesmos do jogador; nenhum atributo novo).
const PASS_TYPES := {
	"curto": {"n": "PASSE", "attr": "pas"},
	"longo": {"n": "PASSE LONGO", "attr": "vis"},
	"profundidade": {"n": "EM PROFUNDIDADE", "attr": "vis"},
	"primeira": {"n": "DE PRIMEIRA", "attr": "dec"},
}
## Tipos de drible.
const DRIB_TYPES := {
	"curto": {"n": "DRIBLE", "attr": "dri"},
	"corte_esq": {"n": "CORTE PARA A ESQUERDA", "b": "CORTE ESQ.", "attr": "dri"},
	"corte_dir": {"n": "CORTE PARA A DIREITA", "b": "CORTE DIR.", "attr": "dri"},
	"mudanca": {"n": "MUDANÇA DE DIREÇÃO", "attr": "vel"},
	"proteger": {"n": "PROTEGER BOLA", "attr": "for"},
	"finta": {"n": "FINTA", "attr": "dec"},
}
## Botões de contexto de cada lance (o primeiro é o tipo sugerido pela opção escolhida).
const PASS_BUTTONS := ["curto", "longo", "profundidade", "primeira"]
const DRIB_BUTTONS := ["curto", "corte_esq", "corte_dir", "proteger", "finta"]

static func types_of(kind: String) -> Dictionary:
	return PASS_TYPES if kind == "pass" else DRIB_TYPES

## Tipo do lance pelo texto da opção ("Lançar em profundidade", "Proteger e girar"...).
static func type_of(option_text: String, kind: String) -> String:
	var t := option_text.to_lower()
	if kind == "pass":
		if "profundidade" in t or "espaço" in t or "enfiar" in t or "nas costas" in t: return "profundidade"
		if "de primeira" in t or "tabela" in t or "toque rápido" in t: return "primeira"
		if "longo" in t or "lançamento" in t or "lançar" in t or "virar" in t or "inverter" in t or "cruzar" in t or "cruzamento" in t: return "longo"
		return "curto"
	if "proteger" in t or "segurar" in t or "girar" in t or "corpo" in t: return "proteger"
	if "finta" in t or "pedalada" in t or "chapéu" in t or "caneta" in t or "elástico" in t: return "finta"
	if "corte" in t or "cortar" in t or "para dentro" in t: return "corte_dir"
	if "arrancada" in t or "velocidade" in t or "mudar" in t or "direção" in t: return "mudanca"
	return "curto"

## Ordem dos botões: o tipo sugerido primeiro, depois os outros do mesmo lance.
static func buttons_for(kind: String, base: String) -> Array:
	var all: Array = (PASS_BUTTONS if kind == "pass" else DRIB_BUTTONS).duplicate()
	all.erase(base)
	all.push_front(base)
	return all

## Configuração: "sempre", "importantes" (padrão) ou "nunca".
static func play_mode() -> String:
	var m := String(SaveManager.settings.get("lance3d_play", "importantes"))
	return m if m in ["sempre", "importantes", "nunca"] else "importantes"

## A opção idx do lance atual abre a construção 3D? Devolve {ok, reason, kind, base, types}.
static func can_interact(ms: MatchEngine, idx: int) -> Dictionary:
	var out := {"ok": false, "reason": "", "kind": "", "base": "", "types": []}
	if ms == null or ms.cur.is_empty() or not ms.cur.has("dec"):
		out.reason = "sem lance"
		return out
	var opts: Array = ms.cur.dec[1]
	var spo := ms.special_opt()
	var special := idx >= opts.size() and not spo.is_empty()
	var o: Array = spo if special else opts[clampi(idx, 0, opts.size() - 1)]
	var kind := String(o[1])
	out.kind = kind
	if kind != "pass" and kind != "dribble":
		out.reason = "não é passe nem drible"
		return out
	var sp := String(ms.cur.get("sp", ""))
	if sp == "falta" or sp == "escanteio":
		out.reason = "bola parada fica no minicampo"
		return out
	if not Lance3D.enabled():
		out.reason = "lances 3D desligados"
		return out
	if P3DMatchBridge.control_mode() == "assistir":
		out.reason = "modo só assistir"
		return out
	var pm := play_mode()
	if pm == "nunca":
		out.reason = "jogadas 3D desligadas"
		return out
	if pm == "importantes" and not special and not is_important(ms):
		out.reason = "lance comum (só os importantes abrem em 3D)"
		return out
	out.base = type_of(String(o[0]), kind)
	out.types = buttons_for(kind, String(out.base))
	out.ok = true
	return out

## Lance importante: perto do gol (o lance também tem opção de chute), reta final ou jogo apertado.
static func is_important(ms: MatchEngine) -> bool:
	for o in (ms.cur.dec[1] as Array):
		if String(o[1]) == "shot": return true
	if bool(ms.cur.get("last", false)) or bool(ms.cur.get("rebound", false)): return true
	return int(ms.minute) >= 75 and absi(int(ms.sc[0]) - int(ms.sc[1])) <= 1

## --- intenção ---------------------------------------------------------------------------

## Tipo de passe pelo gesto: distância até o alvo (m), duração (s) e se o alvo está à frente
## do companheiro que corre (bola no espaço).
static func pass_type_from_gesture(dist_m: float, dur: float, ahead: bool) -> String:
	if ahead: return "profundidade"
	if dist_m >= 24.0: return "longo"
	if dur > 0.0 and dur < 0.16: return "primeira"
	return "curto"

## Tipo de drible pelo gesto. dir = direção do deslize na tela (x direita, y para cima),
## reversals = quantas vezes o dedo trocou de lado, len_n = comprimento (fração da altura da tela).
static func dribble_type_from_gesture(dir: Vector2, reversals: int, len_n: float) -> String:
	if reversals >= 2: return "mudanca"
	if len_n < 0.09: return "finta"
	if dir.y < -0.45: return "proteger"           # puxou para trás: protege a bola
	if dir.x < -0.55: return "corte_esq"
	if dir.x > 0.55: return "corte_dir"
	return "curto"

## Intenção de passe. precision 0..1 (quão perto do ponto ideal), power 0..1, target = índice do companheiro.
static func pass_intent(type: String, mode: String, precision: float, power: float, target: int, dist_m: float) -> Dictionary:
	if not PASS_TYPES.has(type) or is_nan(precision) or is_nan(power) or is_nan(dist_m): return {}
	return {"kind": "pass", "type": type, "mode": mode, "precision": clampf(precision, 0.0, 1.0),
		"power": clampf(power, 0.0, 1.0), "target": target, "dist": clampf(dist_m, 0.0, 70.0)}

## Intenção de drible. precision 0..1 (o lado escolhido foge do marcador?), side -1/0/1.
static func dribble_intent(type: String, mode: String, precision: float, side: int) -> Dictionary:
	if not DRIB_TYPES.has(type) or is_nan(precision): return {}
	return {"kind": "dribble", "type": type, "mode": mode, "precision": clampf(precision, 0.0, 1.0), "side": clampi(side, -1, 1)}

## Modo simplificado (botão): sem gesto, precisão média.
static func intent_simple(kind: String, type: String, target := 0) -> Dictionary:
	if kind == "pass": return pass_intent(type, "toque", 0.6, 0.6, target, 14.0)
	return dribble_intent(type, "toque", 0.6, -1 if type == "corte_esq" else (1 if type == "corte_dir" else 0))

## Jogada na cena 3D sem gesto nem botão (o herói decide sozinho): não muda a chance.
static func intent_neutral(kind: String) -> Dictionary:
	return {"kind": kind, "type": "", "mode": "auto", "neutral": true}

## Ajuste da intenção na chance do lance (±MOD_MAX). Usa os atributos reais do jogador.
static func intent_mod(intent: Dictionary, s: Dictionary, o: Array) -> float:
	var kind := String(intent.get("kind", ""))
	var type := String(intent.get("type", ""))
	if o.size() < 3 or kind != String(o[1]) or not types_of(kind).has(type): return 0.0
	var prec := float(intent.get("precision", 0.5))
	var m := (prec - 0.5) * 0.07
	if kind == "pass":
		var pw := float(intent.get("power", 0.6))
		var dist := float(intent.get("dist", 14.0))
		if pw > 0.95 or pw < 0.12: m -= 0.015                 # bola forte demais ou sem força
		if type == "curto" and dist > 26.0: m -= 0.02           # passe curto para quem está longe
		if type == "primeira": m += 0.005                        # o rival não tem tempo de fechar
	else:
		if type == "proteger": m += 0.01                         # mais seguro, menos agudo
		if type == "finta" and prec < 0.4: m -= 0.015
	var td: Dictionary = types_of(kind)[type]
	var ta := String(td.attr)
	var base_attr := String(o[2])
	if s.has("a") and (s.a as Dictionary).has(ta) and (s.a as Dictionary).has(base_attr):
		m += clampf(float(PlayerLogic.attr(s, ta) - PlayerLogic.attr(s, base_attr)) * 0.0015, -0.025, 0.025)
	return clampf(m, -MOD_MAX, MOD_MAX)

## --- disputa (o motor decide; isto só nomeia o que aconteceu) -------------------------------

## Como a bola foi perdida (ou guardada). h = número do resumo do lance (hash), já decidido pelo motor.
## "" = sem disputa para mostrar.
static func dispute_of(kind: String, ok: bool, type: String, h: int, offside: bool) -> String:
	if offside: return "impedimento"
	if kind == "pass":
		if ok: return ""
		return "interceptacao" if posmod(h, 100) < 70 else "desarme"
	if ok: return "protecao" if type == "proteger" else ""
	var r := posmod(h, 100)
	if type == "proteger": return "duelo" if r < 70 else "desarme"
	if type == "finta": return "interceptacao" if r < 40 else "desarme"
	return "desarme" if r < 55 else ("duelo" if r < 85 else "interceptacao")

## O que a cena mostra para o resultado do motor.
static func outcome_of(res: Dictionary) -> String:
	if res.is_empty(): return ""
	var pl: Dictionary = res.get("play", {})
	var kind := String(pl.get("kind", ""))
	var fx := String(res.get("fx", ""))
	if String(pl.get("dispute", "")) == "impedimento" or bool(res.get("off", false)): return "IMPEDIMENTO"
	if kind == "pass":
		if fx == "assist": return "ASSISTENCIA"
		if bool(res.get("ok", false)): return "CHANCE" if bool(pl.get("chain", false)) else "PASSE"
		return "INTERCEPTADO" if String(pl.get("dispute", "")) == "interceptacao" else "DESARME"
	if kind == "dribble":
		if fx == "gol": return "GOL"
		if bool(res.get("ok", false)):
			if bool(pl.get("chain", false)): return "CHANCE"
			return "PROTEGIDA" if String(pl.get("dispute", "")) == "protecao" else "DRIBLE"
		match String(pl.get("dispute", "")):
			"duelo": return "DUELO"
			"interceptacao": return "INTERCEPTADO"
		return "DESARME"
	return ""

## Texto do placar da cena para cada resultado.
const OUTCOME_TXT := {
	"PASSE": ["PASSE CERTO", "#7dffa0"], "ASSISTENCIA": ["ASSISTÊNCIA!", "#ffd21f"], "CHANCE": ["JOGADA ARMADA!", "#ffd21f"],
	"INTERCEPTADO": ["INTERCEPTADO", "#ff6a4a"], "DESARME": ["DESARMADO", "#ff6a4a"], "DUELO": ["PERDEU NO CORPO", "#ff6a4a"],
	"DRIBLE": ["PASSOU!", "#7dffa0"], "PROTEGIDA": ["BOLA PROTEGIDA", "#7dffa0"], "GOL": ["GOL!", "#ffd21f"],
	"IMPEDIMENTO": ["IMPEDIMENTO", "#ffa23a"],
}
