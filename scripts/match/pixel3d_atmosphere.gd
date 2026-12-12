class_name P3DAtmosphere
extends RefCounted
## v22.7 (Fase 05): atmosfera das cenas 3D a partir do que a partida JÁ tem.
## Clima e noite vêm do MatchEngine (weather / night), o horário do CalendarSys (kick), o porte do
## estádio da competição e da fase (copa / continental), as cores do Data.team_colors. Nada é sorteado
## aqui, nada vai para o save. A cena só mostra.

const TIME_TXT := {"dia": "DIA", "tarde": "TARDE", "noite": "NOITE"}
const WEATHER_TXT := {"sol": "SOL", "nublado": "NUBLADO", "chuva": "CHUVA", "calor": "CALOR"}
const TIER_TXT := {"pequeno": "ESTÁDIO PEQUENO", "medio": "ESTÁDIO MÉDIO", "grande": "GRANDE ESTÁDIO", "final": "ESTÁDIO DA FINAL"}

## Horário do jogo ("16:00") -> dia | tarde | noite. A noite segue o MatchEngine (night).
static func time_of(kick: String, night: bool) -> String:
	if night: return "noite"
	var h := int(kick.get_slice(":", 0)) if kick != "" else 16
	return "tarde" if h >= 17 else "dia"

## É uma final? Copa Nacional: 3ª fase (st 2). Copa Continental: 4ª fase (st 3).
static func is_final(comp: String, s: Dictionary) -> bool:
	match comp:
		"copa": return int((s.get("cup", {}) as Dictionary).get("st", 0)) >= 2
		"continental": return int((s.get("cont", {}) as Dictionary).get("st", 0)) >= 3
	return false

## Porte do estádio: base (sub-17/sub-20) e regional = pequeno; liga = médio (grande quando o time da
## casa é forte); copa = médio, semifinal grande; continental e seleção = grande; final = estádio da final.
static func tier_of(comp: String, stage: String, s: Dictionary, home_strength: float) -> String:
	if is_final(comp, s): return "final"
	if stage != "pro" and comp == "liga": return "pequeno"
	match comp:
		"regional": return "pequeno"
		"continental", "selecao": return "grande"
		"copa": return "grande" if int((s.get("cup", {}) as Dictionary).get("st", 0)) >= 1 else "medio"
	return "grande" if home_strength >= 72.0 else "medio"

## Sigla de 3 letras para o placar compacto (sem acento).
static func abbr(n: String) -> String:
	var t := n.to_upper()
	for pair in [["Á", "A"], ["Â", "A"], ["Ã", "A"], ["À", "A"], ["É", "E"], ["Ê", "E"], ["Í", "I"], ["Ó", "O"], ["Ô", "O"], ["Õ", "O"], ["Ú", "U"], ["Ç", "C"]]:
		t = t.replace(pair[0], pair[1])
	var words := t.split(" ", false)
	var skip := ["FC", "EC", "SC", "AC", "CF", "CLUBE", "DE", "DO", "DA", "DOS", "DAS"]
	for w in words:
		if not skip.has(w) and w.length() >= 3: return w.substr(0, 3)
	return t.replace(" ", "").substr(0, 3)

## Atmosfera de uma partida em andamento (MatchEngine + estado da carreira).
static func of(ms: Object, s: Dictionary) -> Dictionary:
	if ms == null: return {}
	var comp := String(ms.get("comp"))
	var home := bool(ms.get("home"))
	var us := String(s.get("club", "")) if comp != "selecao" else "Seleção"
	var opp := String(ms.get("opp"))
	var home_name := us if home else opp
	var away_name := opp if home else us
	var hs := float(ms.get("T")) if home else float(ms.get("O"))
	var sc: Array = ms.get("sc") if ms.get("sc") is Array else [0, 0]
	var ga := int(sc[0]) if home else int(sc[1])
	var gb := int(sc[1]) if home else int(sc[0])
	var a := {
		"tier": tier_of(comp, String(s.get("stage", "pro")), s, hs),
		"time": time_of(String(ms.get("kick")), bool(ms.get("night"))),
		"weather": String(ms.get("weather")),
		"home": Data.team_colors(home_name),
		"away": Data.team_colors(away_name),
		"home_name": home_name,
		"screen": "%s %d x %d %s" % [abbr(home_name), ga, gb, abbr(away_name)],
		"score": {"h": abbr(home_name), "a": abbr(away_name), "gh": ga, "ga": gb, "min": String(ms.get("minute_txt")), "half": "2ºT" if int(ms.get("minute")) > 45 else "1ºT"},
	}
	return a

## Placar compacto das cenas 3D (como nas transmissões): "LOB 1-0 TIG  36'  1ºT".
static func scoreboard(a: Dictionary) -> Control:
	var sc: Dictionary = a.get("score", {})
	var p := PanelContainer.new()
	p.name = "PlacarCompacto"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.08, 0.82)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.border_width_bottom = 3
	sb.border_color = Color("#ffd21f")
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.name = "Texto"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text_of(a) if not sc.is_empty() else ""
	p.add_child(l)
	p.visible = not sc.is_empty()
	return p

static func text_of(a: Dictionary) -> String:
	var sc: Dictionary = a.get("score", {})
	if sc.is_empty(): return ""
	var w := String(WEATHER_TXT.get(String(a.get("weather", "")), ""))
	return "%s %d-%d %s   %s'  %s   %s" % [sc.h, int(sc.gh), int(sc.ga), sc.a, String(sc.get("min", "")), String(sc.get("half", "")), w]
