class_name KeeperSys
extends RefCounted
## v20.0: goleiro adversário com atributos próprios.
## Conceito inspirado no CFM-1 (crystal-cpp, licença MIT): atributos de goleiro derivados
## da força do time, defesa como evento próprio e rebote depois da defesa. Código escrito
## do zero para este jogo (nenhuma linha copiada).
##
## Os atributos são FICTÍCIOS e determinísticos: saem da força do adversário (O) mais uma
## variação fixa pelo nome do clube. Nada é afirmado sobre goleiros reais.
## Na média, o goleiro tem a mesma força do time, então a dificuldade calibrada não muda;
## ele só dá personalidade a cada adversário (um pega mais, outro sofre mais rebote).

const ATTRS := ["ref", "pos", "mer", "sai"]
const NAMES := {"ref": "Reflexo", "pos": "Posicionamento", "mer": "Mergulho", "sai": "Saída do gol"}
const BEST_TXT := {"ref": "de reflexos rápidos", "pos": "muito bem posicionado", "mer": "elástico nos cantos", "sai": "que sai bem do gol"}
const WORST_TXT := {"ref": "lento na reação", "pos": "que se posiciona mal", "mer": "que demora a cair no canto", "sai": "inseguro nas saídas"}
const MAX_SHOT_MOD := 0.04     # no máximo 4 pontos percentuais a mais ou a menos no chute
const MAX_PEN_MOD := 0.03
const VAR := 8                 # variação de cada atributo em torno da força do time

## Atributos do goleiro do time `team` com força `strength`. Sempre o mesmo resultado para o mesmo clube e força.
static func of(team: String, strength: float) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("gk:" + team)
	var k := {"team": team, "base": strength}
	for a in ATTRS:
		k[a] = clampi(roundi(strength) + r.randi_range(-VAR, VAR), 30, 97)
	return k

## Nota geral contra finalizações (reflexo e posicionamento pesam mais).
static func rating(k: Dictionary) -> float:
	return float(k.ref) * 0.4 + float(k.pos) * 0.35 + float(k.mer) * 0.25

## Ajuste na chance de um chute: goleiro acima da força do próprio time pega mais.
static func shot_mod(k: Dictionary) -> float:
	return clampf(-(rating(k) - float(k.base)) * 0.006, -MAX_SHOT_MOD, MAX_SHOT_MOD)

## Ajuste no pênalti: mergulho e reflexo.
static func pen_mod(k: Dictionary) -> float:
	var r := float(k.mer) * 0.6 + float(k.ref) * 0.4
	return clampf(-(r - float(k.base)) * 0.005, -MAX_PEN_MOD, MAX_PEN_MOD)

## Num chute que não entrou: foi defesa do goleiro (true) ou a bola saiu (false)?
## Quanto melhor o goleiro, mais vezes é ele quem segura. `roll` 0..1.
static func is_save(k: Dictionary, roll: float) -> bool:
	return roll < clampf(0.45 + (rating(k) - 60.0) * 0.006, 0.3, 0.7)

## Depois de uma defesa: a bola sobra (rebote)? Reflexo bom espalma para longe; posicionamento ruim deixa a bola viva.
static func rebound_chance(k: Dictionary) -> float:
	return clampf(0.32 + (60.0 - float(k.pos)) * 0.004 + (60.0 - float(k.ref)) * 0.003, 0.15, 0.5)

static func best(k: Dictionary) -> String:
	var b: String = ATTRS[0]
	for a in ATTRS: if int(k[a]) > int(k[b]): b = a
	return b

static func worst(k: Dictionary) -> String:
	var w: String = ATTRS[0]
	for a in ATTRS: if int(k[a]) < int(k[w]): w = a
	return w

## Linha de narração/olheiro: "um goleiro de reflexos rápidos, mas inseguro nas saídas".
static func describe(k: Dictionary) -> String:
	var b := best(k)
	var w := worst(k)
	var t := "um goleiro " + String(BEST_TXT[b])
	if w != b and int(k[b]) - int(k[w]) >= 6:
		t += ", mas " + String(WORST_TXT[w])
	return t

## v25.9: frases de defesa por ponto forte do goleiro (a primeira de cada lista é a clássica).
## Nenhuma diz que o goleiro ficou com a bola ou mandou para escanteio: pode vir um rebote depois.
const SAVE_TXT := {
	"ref": ["O goleiro reage rápido e espalma!", "Reflexo puro: o goleiro tira com a ponta dos dedos!",
		"O goleiro desvia no susto!", "Que reflexo! O goleiro bloqueia à queima-roupa."],
	"pos": ["O goleiro estava no lugar certo e defende.", "Bem posicionado, o goleiro bloqueia o chute.",
		"O goleiro lê a jogada e faz a defesa.", "Sem drama: o goleiro estava no caminho do chute."],
	"mer": ["O goleiro voa no canto e salva!", "Ponte espetacular! O goleiro busca no ângulo.",
		"O goleiro se estica todo e espalma!", "Voo no cantinho: o goleiro salva o time!"],
	"sai": ["O goleiro sai bem e fecha o ângulo.", "O goleiro sai do gol e abafa o chute.",
		"Saída rápida: o goleiro cresce na frente do chute.", "O goleiro antecipa a saída e trava a finalização."],
}

## Frases possíveis de defesa para este goleiro (a narração escolhe uma sem repetir).
static func save_lines(k: Dictionary) -> Array:
	var b := best(k) if not k.is_empty() else "pos"
	return SAVE_TXT.get(b, SAVE_TXT["sai"])

## Texto da defesa, conforme o ponto forte do goleiro.
static func save_text(k: Dictionary) -> String:
	return String(save_lines(k)[0])

## Curva de cansaço (conceito do CFM-1): 0,62 + 0,38 × fôlego. 1,0 com fôlego cheio.
static func fatigue_mult(fol: float) -> float:
	return 0.62 + 0.38 * clampf(fol, 0.0, 100.0) / 100.0
