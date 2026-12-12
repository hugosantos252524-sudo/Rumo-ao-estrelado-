class_name P3DDefenseBridge
extends RefCounted
## v22.6 (Fase 04): a ponte entre a defesa em 3D (marcação, desarme, carrinho, interceptação,
## bloqueio, disputa física e goleiro) e o MatchEngine.
##
##   O MOTOR DECIDE. A DEFESA REAGE. O GOLEIRO PROTEGE. O JOGADOR PARTICIPA. A CARREIRA REGISTRA.
##
## Fluxo de um lance defensivo:
##   1. o MatchEngine oferece um lance de defesa (opção "def" que já existia: "Dar o bote",
##      "Dar o carrinho", "Antecipar o passe", "Bloquear o chute", "Ganhar no corpo"...);
##   2. can_interact() diz se esse lance abre a defesa 3D (mesma configuração das jogadas 3D:
##      sempre, só os importantes ou nunca);
##   3. a cena mostra o atacante vindo com a bola, a marcação (individual e por zona), a cobertura,
##      a linha de defesa no bloco do time e o goleiro;
##   4. o jogador desliza o dedo (até o atacante = bote; longo = carrinho; na linha do passe =
##      interceptação; para trás = acompanhar; segurar o dedo = disputa no corpo) ou toca num botão;
##   5. o gesto vira INTENÇÃO (tipo + tempo do bote); a intenção vai para MatchEngine.choose(idx, {}, intent);
##   6. o motor decide com os atributos reais (intent_mod: ajuste pequeno, ±6 pontos). A falta e o
##      cartão continuam sendo os do motor (sistema disciplinar original); o tipo de entrada só pesa
##      no risco que já existia (carrinho arrisca mais, interceptação arrisca menos);
##   7. a cena mostra o que o motor decidiu: desarme, carrinho, interceptação, bloqueio, disputa
##      ganha, falta com cartão, o atacante passando, a defesa do goleiro e a reposição;
##   8. uma bola recuperada pode virar CONTRA-ATAQUE: o próximo lance é a jogada/finalização das
##      Fases 03 e 02 (mesmo limite por partida da Fase 03; nenhum contador novo).
## Funções puras: mesma intenção + mesmo estado = mesmo resultado. Nada vai para o save.

const MOD_MAX := 0.06          # a defesa mexe tanto quanto a construção (±6 pontos)
const COUNTER_PCT := 28        # das bolas recuperadas na cena 3D, quantas viram contra-ataque
const IDEAL_DIST := 2.4        # distância (m) do atacante na hora certa do bote

## Tipos de ação defensiva. attr = atributo real do jogador (nenhum atributo novo).
## foul = peso no risco de falta/cartão QUE O MOTOR JÁ TINHA quando o lance dá errado.
const DEF_TYPES := {
	"bote": {"n": "DESARME", "attr": "mar", "foul": 1.0},
	"carrinho": {"n": "CARRINHO", "attr": "mar", "foul": 1.7},
	"antecipar": {"n": "INTERCEPTAR", "attr": "dec", "foul": 0.5},
	"bloqueio": {"n": "BLOQUEAR", "attr": "for", "foul": 0.5},
	"corpo": {"n": "NO CORPO", "attr": "for", "foul": 1.25},
	"pressao": {"n": "PRESSIONAR", "attr": "res", "foul": 0.6},
	"acompanhar": {"n": "ACOMPANHAR", "attr": "vel", "foul": 0.6},
	"afastar": {"n": "AFASTAR", "attr": "for", "foul": 0.8},
}
## Ações possíveis para cada posição (o protagonista não faz o que a posição não faz).
## O tipo do lance oferecido pelo motor vem sempre primeiro, mesmo fora da lista.
const POS_BUTTONS := {
	"Atacante": ["pressao", "bote", "antecipar", "acompanhar"],
	"Meia": ["pressao", "bote", "antecipar", "acompanhar"],
	"Volante": ["bote", "carrinho", "antecipar", "corpo", "pressao"],
	"Zagueiro": ["bote", "carrinho", "antecipar", "bloqueio", "corpo"],
}
const MAX_BUTTONS := 5

## Tipo do lance pelo texto da opção do motor. "" = lance que não abre a defesa 3D
## (falta tática, barreira e bola aérea ficam no minicampo).
static func type_of(option_text: String) -> String:
	var t := option_text.to_lower()
	if "sem fazer falta" in t: return "pressao" if "apertar" in t else "acompanhar"
	if "falta" in t or "barreira" in t: return ""
	if "respond" in t or "revid" in t: return ""
	if "cabe" in t or "alto" in t or "pular" in t or "discutir" in t: return ""
	if "carrinho" in t: return "carrinho"
	if "bloque" in t or "ângulo" in t: return "bloqueio"
	if "afastar" in t: return "afastar"
	if "antecip" in t or "intercept" in t or "linha de passe" in t or "cortar o" in t or "ler a jogada" in t: return "antecipar"
	if "corpo" in t or "dividi" in t or "força" in t or "firme" in t or "empurrar" in t or "homem forte" in t: return "corpo"
	if "bote" in t or "desarm" in t or "combate" in t or "quem tem a bola" in t or "tirar a bola" in t or "tempo certo" in t or "de frente" in t: return "bote"
	if "press" in t or "apertar" in t or "encostar" in t or "cercar" in t: return "pressao"
	return "acompanhar"

## Botões do lance: o tipo oferecido primeiro, depois os da posição (no máximo MAX_BUTTONS).
static func buttons_for(base: String, pos: String) -> Array:
	var all: Array = (POS_BUTTONS.get(pos, POS_BUTTONS.Volante) as Array).duplicate()
	all.erase(base)
	all.push_front(base)
	while all.size() > MAX_BUTTONS: all.pop_back()
	return all

## A opção idx do lance atual abre a defesa 3D? Devolve {ok, reason, kind, base, types, block}.
static func can_interact(ms: MatchEngine, idx: int) -> Dictionary:
	var out := {"ok": false, "reason": "", "kind": "def", "base": "", "types": [], "block": ""}
	if ms == null or ms.cur.is_empty() or not ms.cur.has("dec"):
		out.reason = "sem lance"
		return out
	var opts: Array = ms.cur.dec[1]
	var spo := ms.special_opt()
	var special := idx >= opts.size() and not spo.is_empty()
	var o: Array = spo if special else opts[clampi(idx, 0, opts.size() - 1)]
	if String(o[1]) != "def":
		out.reason = "não é lance de defesa"
		return out
	if o.size() > 4 and String(o[4]) != "":
		out.reason = "revide/reclamação fica no minicampo"
		return out
	var sp := String(ms.cur.get("sp", ""))
	if sp != "":
		out.reason = "bola parada fica no minicampo"
		return out
	var base := type_of(String(o[0]))
	if base == "":
		out.reason = "falta tática, barreira ou bola aérea ficam no minicampo"
		return out
	if not Lance3D.enabled():
		out.reason = "lances 3D desligados"
		return out
	if P3DMatchBridge.control_mode() == "assistir":
		out.reason = "modo só assistir"
		return out
	var pm := P3DPlayBridge.play_mode()
	if pm == "nunca":
		out.reason = "jogadas 3D desligadas"
		return out
	if pm == "importantes" and not special and not is_important(ms):
		out.reason = "lance comum (só os importantes abrem em 3D)"
		return out
	out.base = base
	out.types = buttons_for(base, String(ms.s.get("pos", "Volante")))
	out.block = block_of(ms)
	out.ok = true
	return out

## Lance defensivo importante: jogo apertado (diferença de até um gol), reta final ou último lance.
static func is_important(ms: MatchEngine) -> bool:
	if bool(ms.cur.get("last", false)) or bool(ms.cur.get("rebound", false)): return true
	return absi(int(ms.sc[0]) - int(ms.sc[1])) <= 1 or int(ms.minute) >= 70

## Bloco defensivo do time, pelo plano combinado com o técnico e pela situação do jogo
## (nada inventado: "marcacao" e "ataque" são os planos que já existiam).
static func block_of(ms: MatchEngine) -> String:
	var diff := int(ms.sc[0]) - int(ms.sc[1])
	if String(ms.role) == "marcacao" or (diff > 0 and int(ms.minute) >= 70): return "baixo"
	if String(ms.role) == "ataque" or (diff < 0 and int(ms.minute) >= 60): return "alto"
	return "medio"

## Profundidade (m até o gol) da linha de defesa em cada bloco, para a cena.
const BLOCK_LINE := {"alto": 24.0, "medio": 18.0, "baixo": 12.5}
const BLOCK_TXT := {"alto": "PRESSÃO ALTA", "medio": "BLOCO MÉDIO", "baixo": "BLOCO BAIXO"}

## --- intenção ---------------------------------------------------------------------------

## Tipo de ação pelo gesto. near_carrier = o dedo terminou perto do atacante; near_lane = mais
## perto da linha do passe; back = puxou para trás (para o próprio gol); hold = segurou sem mexer.
## base = o tipo do lance que o motor ofereceu (bloqueio e afastar respondem ao gesto no atacante).
static func type_from_gesture(near_lane: bool, back: bool, hold: bool, len_n: float, base: String, types: Array) -> String:
	var t := ""
	if hold: t = "corpo" if "corpo" in types else "pressao"
	elif back: t = "acompanhar"
	elif near_lane: t = "antecipar"
	elif base in ["bloqueio", "afastar"]: t = base
	elif len_n >= 0.22: t = "carrinho"
	else: t = "bote"
	return t if t in types else base

## Precisão do bote pelo tempo: o atacante estava na distância certa quando o dedo soltou?
static func timing_precision(dist_m: float) -> float:
	return clampf(1.0 - absf(dist_m - IDEAL_DIST) / 3.0, 0.0, 1.0)

static func defense_intent(type: String, mode: String, precision: float) -> Dictionary:
	if not DEF_TYPES.has(type) or is_nan(precision): return {}
	return {"kind": "def", "type": type, "mode": mode, "precision": clampf(precision, 0.0, 1.0)}

## Modo simplificado (botão): sem gesto, precisão média.
static func intent_simple(type: String) -> Dictionary:
	return defense_intent(type, "toque", 0.6)

## Lance na cena 3D sem gesto nem botão (o herói decide sozinho): não muda a chance.
static func intent_neutral() -> Dictionary:
	return {"kind": "def", "type": "", "mode": "auto", "neutral": true}

## Ajuste da intenção na chance do lance (±MOD_MAX). Usa os atributos reais do jogador.
static func intent_mod(intent: Dictionary, s: Dictionary, o: Array) -> float:
	var type := String(intent.get("type", ""))
	if o.size() < 3 or String(o[1]) != "def" or String(intent.get("kind", "")) != "def" or not DEF_TYPES.has(type): return 0.0
	var prec := float(intent.get("precision", 0.5))
	var m := (prec - 0.5) * 0.07
	match type:
		"carrinho": m += 0.01 if prec >= 0.5 else -0.015         # decisivo na hora certa, perigoso atrasado
		"pressao", "acompanhar": m -= 0.005                       # mais seguro, menos decisivo
		"antecipar": m += 0.005 if prec >= 0.6 else -0.01          # ler a jogada exige leitura certa
	var ta := String(DEF_TYPES[type].attr)
	var base_attr := String(o[2])
	if s.has("a") and (s.a as Dictionary).has(ta) and (s.a as Dictionary).has(base_attr):
		m += clampf(float(PlayerLogic.attr(s, ta) - PlayerLogic.attr(s, base_attr)) * 0.0015, -0.025, 0.025)
	return clampf(m, -MOD_MAX, MOD_MAX)

## Peso do tipo de entrada no risco de falta/cartão que o motor já calcula quando o lance dá errado.
## 1.0 = igual ao de antes. Bote ou carrinho atrasado (precisão baixa) pesa um pouco mais.
static func foul_mult(intent: Dictionary) -> float:
	var type := String(intent.get("type", ""))
	if not DEF_TYPES.has(type) or bool(intent.get("neutral", false)): return 1.0
	var m := float(DEF_TYPES[type].foul)
	if type in ["bote", "carrinho"] and float(intent.get("precision", 0.5)) < 0.3: m *= 1.2
	return m

## --- o que aconteceu (o motor decidiu; isto só nomeia) ------------------------------------

## Goleiro do seu time: o mesmo sistema de atributos do goleiro adversário (KeeperSys), pela
## força do seu time. Nada é gravado.
static func own_keeper(club: String, strength: float) -> Dictionary:
	return KeeperSys.of(club, strength)

## Ação do goleiro numa defesa, pelos atributos dele (h = resumo do lance, sem sortear).
## saida: sai do gol e abafa; alta/rasteira: encaixa; mergulho: voa no canto; pes: defesa com os
## pés; espalmada: espalma para o lado.
static func keeper_action(k: Dictionary, h: int) -> String:
	var w := {"saida": float(k.get("sai", 60)), "alta": float(k.get("pos", 60)) * 0.6, "rasteira": float(k.get("pos", 60)) * 0.6,
		"mergulho": float(k.get("mer", 60)), "pes": float(k.get("ref", 60)) * 0.7, "espalmada": float(k.get("ref", 60)) * 0.5 + float(k.get("mer", 60)) * 0.3}
	var total := 0.0
	for v in w.values(): total += float(v)
	var r := float(posmod(h, 1000)) / 1000.0 * total
	for key in ["saida", "alta", "rasteira", "mergulho", "pes", "espalmada"]:
		r -= float(w[key])
		if r < 0.0: return key
	return "mergulho"

## Reposição depois da defesa: mão (lançamento curto) quando encaixou; pé (tiro longo) às vezes.
static func distribution_of(action: String, h: int) -> String:
	if action in ["espalmada", "pes"]: return ""          # a bola não ficou com ele
	return "mao" if posmod(h / 7, 100) < 60 else "pe"

## Resultado da cena para o lance defensivo resolvido pelo motor.
## ok/conceded/fx vêm do motor; h é o resumo do lance (hash). type = ação do jogador.
static func outcome_name(ok: bool, type: String, conceded: bool, fx: String, h: int) -> String:
	if fx in ["amarelo", "vermelho"]: return "FALTA"
	if conceded: return "GOL_SOFRIDO"
	if not ok: return "GOLEIRO" if posmod(h / 13, 100) < 60 else "COBERTURA"
	match type:
		"carrinho": return "CARRINHO"
		"antecipar": return "INTERCEPTACAO"
		"bloqueio": return "BLOQUEIO"
		"corpo": return "DISPUTA"
		"pressao": return "PRESSAO"
		"acompanhar": return "MARCACAO"
		"afastar": return "AFASTADO"
	return "DESARME"

## O que a cena mostra para o resultado do motor ("" = sem lance).
static func outcome_of(res: Dictionary) -> String:
	if res.is_empty(): return ""
	var df: Dictionary = res.get("defense", {})
	if df.is_empty(): return ""
	return String(df.get("outcome", ""))

## Texto do placar da cena para cada resultado.
const OUTCOME_TXT := {
	"DESARME": ["DESARME!", "#7dffa0"], "CARRINHO": ["CARRINHO PERFEITO!", "#7dffa0"], "INTERCEPTACAO": ["INTERCEPTAÇÃO!", "#7dffa0"],
	"BLOQUEIO": ["BLOQUEOU!", "#7dffa0"], "DISPUTA": ["GANHOU NO CORPO", "#7dffa0"], "PRESSAO": ["ROUBOU NA PRESSÃO", "#7dffa0"],
	"MARCACAO": ["BEM MARCADO", "#7dffa0"], "AFASTADO": ["BOLA AFASTADA", "#7dffa0"],
	"FALTA": ["FALTA", "#ffa23a"], "GOLEIRO": ["O GOLEIRO SALVA!", "#ffd21f"], "COBERTURA": ["A COBERTURA SALVA", "#ffd21f"],
	"GOL_SOFRIDO": ["GOL DELES", "#ff6a4a"],
}
const KEEPER_TXT := {"saida": "SAÍDA DO GOL", "alta": "DEFESA ALTA", "rasteira": "DEFESA RASTEIRA", "mergulho": "MERGULHO NO CANTO",
	"pes": "DEFESA COM OS PÉS", "espalmada": "ESPALMOU"}
const DIST_TXT := {"mao": "REPOSIÇÃO COM AS MÃOS", "pe": "REPOSIÇÃO COM OS PÉS"}
