class_name Difficulty
extends RefCounted
## Níveis de dificuldade da carreira (v15.2). Calibrados com o teste de estresse, que joga
## 10 carreiras inteiras escolhendo as jogadas ao acaso:
##   - Fácil  = o equilíbrio de antes da 15.2 (saves antigos continuam nele, sem mudar nada);
##   - Normal = jogando ao acaso, um atacante faz ~0,65 gol por jogo (antes 1,06) e nem toda
##     carreira vira lenda; Difícil ~0,5; Lenda ~0,38 (quem escolhe bem faz mais);
##   - Difícil / Lenda = adversários mais fortes, treino rende menos, o corpo cobra mais cedo.
##
## Chaves:
##   shot   multiplicador da chance de gol no chute (era 0,5 fixo)
##   cap    teto da chance de qualquer jogada
##   assist chance de o passe certo virar assistência (era 0,18 fixo: no Normal o passe virou a
##          jogada dominante depois que o chute ficou mais difícil)
##   drib   chance de o drible certo virar gol
##   opp    força extra dos adversários
##   train  multiplicador da chance de evoluir no treino individual
##   aging  pontos de atributo a mais perdidos por temporada a partir dos 31 anos
##   inj    multiplicador do risco de lesão (jogo e treino)
##   legacy multiplicador da pontuação de legado (mérito de jogar no difícil)

const ORDER := ["facil", "normal", "dificil", "lenda"]
const LEVELS := {
	"facil":   {"n": "Fácil",   "assist": 0.18, "shot": 0.50, "cap": 0.94, "drib": 0.16, "opp": 0.0, "train": 1.00, "aging": 0, "inj": 1.00, "legacy": 1.00,
		"d": "Para curtir a história. Gols saem com facilidade e o corpo aguenta até o fim."},
	"normal":  {"n": "Normal",  "assist": 0.09, "shot": 0.30, "cap": 0.90, "drib": 0.09, "opp": 2.0, "train": 0.85, "aging": 2, "inj": 1.15, "legacy": 1.00,
		"d": "O equilíbrio recomendado. Craque se faz com boas escolhas, não só com tempo."},
	"dificil": {"n": "Difícil", "assist": 0.07, "shot": 0.22, "cap": 0.86, "drib": 0.07, "opp": 4.0, "train": 0.75, "aging": 3, "inj": 1.30, "legacy": 1.10,
		"d": "Adversários mais fortes e treino rende menos. Legado vale 10% a mais."},
	"lenda":   {"n": "Lenda",   "assist": 0.055, "shot": 0.17, "cap": 0.82, "drib": 0.05, "opp": 6.0, "train": 0.65, "aging": 4, "inj": 1.50, "legacy": 1.20,
		"d": "Para quem quer suar. Cada gol é conquistado. Legado vale 20% a mais."},
}

static func id_of(s: Dictionary) -> String:
	var d := String(s.get("diff", "facil"))
	return d if LEVELS.has(d) else "facil"

static func k(s: Dictionary, key: String) -> float:
	return float(LEVELS[id_of(s)][key])

static func name_of(s: Dictionary) -> String:
	return String(LEVELS[id_of(s)].n)

## Troca de dificuldade no meio da carreira (Configurações). Fica registrado no histórico.
static func set_level(s: Dictionary, id: String) -> bool:
	if not LEVELS.has(id) or id == id_of(s): return false
	var old := name_of(s)
	s.diff = id
	if not s.has("diff_hist"): s.diff_hist = []
	(s.diff_hist as Array).append({"seas": int(s.get("seas", 1)), "de": old, "para": String(LEVELS[id].n)})
	return true
