extends Node
## Save versionado e à prova de falhas.
## - 3 espaços: user://saves/slot_N.json  (+ .bak com a versão anterior)
## - escrita atômica: grava em .tmp e só então substitui
## - migração por versão (SAVE_VERSION) para saves antigos
## - configurações separadas em user://settings.json

const SAVE_VERSION := 3   # v20.2: missões (s.missions); v20.3: memória das conversas (s.dlg). Regras por presença de campo.
const DIR := "user://saves"
const SETTINGS := "user://settings.json"
const SLOTS := 3

var settings := {
	"music": 0.7, "sfx": 0.9, "voice": 1.0, "ambient": 0.6, "master": 1.0, "mute_all": false,   # v27.4: volume geral e silenciar tudo
	"hugo_tips": true, "bg_fx": true, "ui_scale": 1.0, "match_speed": 1.0, "news_read": {}, "hugo_seen": {}, "last_slot": 0, "vibrate": true, "drill_play": true,
	"anim": "full",   # "full" | "reduced": animações reduzidas (acessibilidade e celular mais fraco)
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	load_settings()
	# v22.2: abriu de novo depois de fechar sozinho? desliga o que estava rodando
	CrashGuard.start(settings)

## Saída normal (não é queda): apaga as marcas de etapa arriscada.
func _exit_tree() -> void:
	CrashGuard.clear()

func path(slot: int) -> String: return "%s/slot_%d.json" % [DIR, slot]

## Último erro de save ("" = tudo certo). O GameManager mostra um aviso na tela quando falha.
var last_error := ""

## Números inválidos (NaN/infinito) viram JSON inválido e o save falharia: troca por 0 e avisa onde.
var bad_numbers: Array = []
func _sanitize(v: Variant, at: String) -> Variant:
	if v is float:
		if is_nan(v) or is_inf(v):
			bad_numbers.append(at)
			push_warning("Save: número inválido em " + at)
			return 0.0
		return v
	if v is Dictionary:
		for k in v.keys(): v[k] = _sanitize(v[k], at + "." + str(k))
		return v
	if v is Array:
		for i in v.size(): v[i] = _sanitize(v[i], "%s[%d]" % [at, i])
		return v
	return v

func save_slot(slot: int, state: Dictionary) -> bool:
	_sanitize(state, "s")
	var doc := {"version": SAVE_VERSION, "game": ProjectSettings.get_setting("application/config/version", "11.0"),
		"saved_at": Time.get_unix_time_from_system(), "meta": meta_of(state), "state": state}
	var txt := JSON.stringify(doc, "", false, true)
	var p := path(slot)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save: não abriu " + tmp)
		last_error = "open"
		return false
	f.store_string(txt)
	f.close()
	# confere se o arquivo temporário está íntegro antes de trocar
	var chk: Variant = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if not (chk is Dictionary and chk.has("state")):
		push_error("Save: verificação falhou")
		last_error = "verify"
		return false
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(p, p + ".bak")
	var err := DirAccess.rename_absolute(tmp, p)
	if err != OK:
		# v20.2: a troca falhou. O .bak tem a versão anterior; o .tmp íntegro fica para a próxima tentativa.
		push_error("Save: troca do arquivo falhou (erro %d)" % err)
		last_error = "rename:%d" % err
		return false
	last_error = ""
	settings.last_slot = slot
	save_settings()
	return true

func meta_of(s: Dictionary) -> Dictionary:
	if s.is_empty(): return {}
	return {"n": s.get("nick", s.get("n", "")), "hero": s.get("hero", "M01"), "club": s.get("club", ""), "seas": s.get("seas", 1),
		"date": CalendarSys.date_str(s) if s.has("cal") else "", "ovr": PlayerLogic.ovr(s) if s.has("a") else 0, "pos": s.get("pos", ""),
		"look": s.look if s.get("look") is Dictionary else null}

func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if v is Dictionary and v.has("state") and v.state is Dictionary:
		return v
	return {}

## Carrega o slot (usa o backup se o principal estiver corrompido). Retorna {} se vazio.
func load_slot(slot: int) -> Dictionary:
	var doc := _read(path(slot))
	if doc.is_empty():
		doc = _read(path(slot) + ".bak")
		if not doc.is_empty():
			push_warning("Save: usando backup do slot %d" % slot)
	if doc.is_empty(): return {}
	var st: Dictionary = fix_types(doc.state)
	return migrate(st, int(doc.get("version", 0)))

func slot_meta(slot: int) -> Dictionary:
	var doc := _read(path(slot))
	if doc.is_empty(): doc = _read(path(slot) + ".bak")
	return doc.get("meta", {})

## v24.6: data e hora do último salvamento do espaço ("" se vazio). Lê o campo saved_at que o
## arquivo já grava; o formato do save não muda.
func slot_saved_at(slot: int) -> String:
	var doc := _read(path(slot))
	if doc.is_empty(): doc = _read(path(slot) + ".bak")
	var t := float(doc.get("saved_at", 0.0))
	if t <= 0.0: return ""
	var d := Time.get_datetime_dict_from_unix_time(int(t + Time.get_time_zone_from_system().get("bias", 0) * 60))
	return "%02d/%02d/%04d %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]

## v24.6: texto que identifica a carreira de um espaço (nome, posição, clube e temporada).
func slot_label(slot: int) -> String:
	var m := slot_meta(slot)
	if m.is_empty(): return ""
	var pos := String(m.get("pos", ""))
	return "%s%s · %s · Temporada %d" % [String(m.get("n", "")), (" (%s)" % pos) if pos != "" else "", String(m.get("club", "")), int(m.get("seas", 1))]

func has_slot(slot: int) -> bool:
	return not slot_meta(slot).is_empty()

func delete_slot(slot: int) -> void:
	for suf in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path(slot) + suf):
			DirAccess.remove_absolute(path(slot) + suf)

func any_save() -> bool:
	for i in range(1, SLOTS + 1):
		if has_slot(i): return true
	return false

## JSON devolve todo número como float; números inteiros voltam a ser int
## (mantém índices de array e contadores com o mesmo tipo de um jogo novo).
func fix_types(v: Variant) -> Variant:
	return Data.norm(v)

## Migrações de saves antigos (cada versão nova adiciona um passo aqui).
func migrate(s: Dictionary, from: int) -> Dictionary:
	# v22.9 (Player Creator 2.0): regra por presença de campo (sem mudar SAVE_VERSION). Carreira do
	# editor sem aparência válida ganha a padrão; campos que faltam são completados. Heróis antigos: nada muda.
	if String(s.get("hero", "")) == PlayerLook.ID: s.look = PlayerLook.sanitize(s.get("look", {}))
	# v15.2: carreiras de antes dos níveis de dificuldade continuam exatamente como eram (Fácil)
	if not s.has("diff"): s.diff = "facil"
	if s.has("lg") and not s.has("board"): BoardSys.setup(s)
	# v11.8: ligas estrangeiras antigas tinham 7 clubes (calendário quebrava)
	if s.has("lg") and s.lg.has("t") and s.lg.t.size() % 2 == 1:
		var rd := int(s.lg.rd)
		s.lg.t.append({"n": "Atlético Continental", "s": 78, "p": rd, "j": rd, "w": 0, "e": rd, "l": 0, "gf": rd, "ga": rd})
	if from < 1:
		if not s.has("rel"): RelationshipSys.ensure(s)
		if not s.has("cc"): CoachChallenge.S(s)
	# v14: vida pessoal (namoro com personagens, família, imóveis, garagem, investimentos).
	# Nada é apagado: a namorada antiga vira personagem e casa/carro antigos viram bens reais.
	# v19.2: inventário de equipamentos (antes ficava no GameManager.load_slot; idempotente)
	if s.has("a"): EquipSys.ensure(s)
	# v20.2 (SAVE_VERSION 2): missões. Campo novo com valor padrão; nada antigo muda.
	if s.has("cal") and not s.has("missions"): MissionSys.ensure(s)
	# v20.3 (SAVE_VERSION 3): memória das conversas e promessas. Começa vazia.
	if s.has("cal") and not s.has("dlg"): DialogueSys.ensure(s)
	if s.has("life") and s.has("cal"):
		RelationshipSys.ensure(s)
		VidaSys.ensure(s)
		var own: Array = s.get("own", [])
		for k in ["apt", "house", "car"]: own.erase(k)
		s.own = own
	return s

# ---------- configurações ----------
func load_settings() -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS)) if FileAccess.file_exists(SETTINGS) else null
	if v is Dictionary:
		for k in v: settings[k] = v[k]
	settings.last_slot = int(settings.last_slot)

## v20.2: escrita atômica, igual à dos slots (grava em .tmp, confere e troca).
func save_settings() -> bool:
	var tmp := SETTINGS + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(settings))
	f.close()
	if not (JSON.parse_string(FileAccess.get_file_as_string(tmp)) is Dictionary): return false
	return DirAccess.rename_absolute(tmp, SETTINGS) == OK
