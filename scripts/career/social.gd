class_name SocialSys
extends RefCounted
## Redes sociais: repercussão das atuações e seguidores.

static func react(s: Dictionary, r: float, st: Dictionary) -> void:
	if r < 7.5 and int(st.g) == 0 and r >= 5:
		return
	var f := int(s.soc.fol)
	var good := r >= 6
	var likes := int(round(f * (0.03 + absf(r - 6) * 0.015)))
	var nick := ["bruno", "lu", "tigrao", "gabi", "zeca", "mari"]
	var lines: Array = Data.match_events.social_good if good else Data.match_events.social_bad
	var c := []
	for _k in 3:
		c.append("@%s_%d: %s" % [PlayerLogic.pick(nick), GameManager.rng.randi_range(1, 99), PlayerLogic.pick(lines)])
	var posts: Array = s.soc.posts
	posts.push_front({"d": int(s.day), "t": "Repercussão: grande atuação" if good else "Repercussão: atuação criticada", "l": likes, "c": c})
	s.soc.posts = posts.slice(0, 8)
	s.soc.fol = f + int(round(likes * 0.08 if good else -likes * 0.02))
	PlayerLogic.ch(s, {"pop": 1 if good else -1}, "")

static func post(s: Dictionary) -> Dictionary:
	var gain := int(50 + float(s.pop) * 12 + GameManager.rng.randi_range(0, 120))
	s.soc.fol = int(s.soc.fol) + gain
	PlayerLogic.ch(s, {"pop": 1.5}, "")
	return {"title": "Post nas redes", "text": "Seu post bombou: +%d seguidores." % gain, "fx": {"pop": 1.5}, "expr": "feliz"}

const POSTS := {
	"treino": ["Foto do treino", "Dedicação no CT. Cada dia um pouco melhor.", {"pop": 1.0}, {"coach": 1}],
	"bastidores": ["Vídeo dos bastidores", "Resenha no vestiário com o elenco.", {"pop": 2.0}, {"team": 2}],
	"familia": ["Foto com a família", "Tudo isso é por vocês.", {"pop": 1.5, "mor": 2}, {"family": 3}],
	"provocacao": ["Recado para o rival", "Domingo a gente conversa em campo.", {"pop": 3.5, "coach": -2}, {"rival": 6}],
}

static func can_post(s: Dictionary) -> bool:
	return int(s.get("soc_day", -1)) != CoachChallenge.abs_day(s)

## Post do dia escolhido pelo jogador (1 por dia). Seguidores crescem com a popularidade.
static func post_kind(s: Dictionary, kind: String) -> Dictionary:
	if not can_post(s):
		return {"title": "Calma!", "text": "Um post por dia já basta.", "fx": {}, "blocked": true, "expr": "pensativo"}
	s.soc_day = CoachChallenge.abs_day(s)
	var p: Array = POSTS.get(kind, POSTS.treino)
	var gain := int((60 + float(s.pop) * 14) * (1.6 if kind == "provocacao" else 1.0) + GameManager.rng.randi_range(0, 150))
	var likes := int(gain * (3 + GameManager.rng.randf() * 4))
	s.soc.fol = int(s.soc.fol) + gain
	var fx: Dictionary = p[2]
	for k in fx:
		if k == "coach": PlayerLogic.ch(s, {"coach": fx[k]}, "Post: " + String(p[0]))
		else: PlayerLogic.ch(s, {k: fx[k]}, "")
	var rel: Dictionary = p[3]
	for k in rel:
		match k:
			"coach": PlayerLogic.ch(s, {"coach": rel[k]}, "Post: " + String(p[0]))
			"team", "family": RelationshipSys.change(s, k, rel[k], "Post: " + String(p[0]))
			"rival":
				if s.has("rv"): s.rv.heat = mini(100, int(s.rv.heat) + int(rel[k]))
	var good: Array = Data.match_events.social_good
	var c := []
	for _k in 3:
		c.append("@%s_%d: %s" % [PlayerLogic.pick(["bruno", "lu", "tigrao", "gabi", "zeca", "mari", "rafa10", "lobo_fiel"]), GameManager.rng.randi_range(1, 99), PlayerLogic.pick(good)])
	if kind == "provocacao" and s.has("rv"):
		c.push_front("@%s: Vamos ver em campo, garoto." % String(s.rv.n).to_lower().replace(" ", "_"))
	var posts: Array = s.soc.posts
	posts.push_front({"d": int(s.day), "t": String(p[0]) + ": " + String(p[1]), "l": likes, "c": c, "mine": true})
	s.soc.posts = posts.slice(0, 12)
	var out := fx.duplicate()
	return {"title": String(p[0]), "text": "+%d seguidores · %d curtidas" % [gain, likes], "fx": out, "expr": "feliz"}

static func weekly(s: Dictionary) -> void:
	var h: Array = s.soc.get("hist", [])
	h.append(int(s.soc.fol))
	s.soc.hist = h.slice(-40)
