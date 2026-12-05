extends Node
## AudioManager: barramentos separados Música / Efeitos / Voz / Ambiente.
## Música por contexto com crossfade (menu, carreira, partida, conversa, festa).

const BUSES := ["Music", "SFX", "Voice", "Ambient"]
const SFX := ["click", "ok", "bad", "level", "coin", "notify", "whistle", "goal", "page", "whoosh",
	"stinger", "flip", "cash", "ooh", "net", "fanfare", "heartbeat", "shutter", "message", "impact", "sparkle", "kick", "crowd_roar", "horn", "riser",
	"save", "fall", "applause"]   # v19.5: defesa, queda, aplausos (CC0, ver CREDITOS.md)
## Sons que se repetem muito: pequena variação de tom para não soar "metralhadora".
const VARY := ["click", "page", "flip", "shutter", "net", "coin", "save", "fall"]

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _streams := {}
var context := ""

func _ready() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	_music_a = _player("Music")
	_music_b = _player("Music")
	_amb = _player("Ambient")
	for _k in 8:
		_sfx_pool.append(_player("SFX"))
	for n in SFX:
		_streams[n] = load("res://assets/audio/sfx/%s.wav" % n)
	apply_volumes()

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func apply_volumes() -> void:
	var st: Dictionary = SaveManager.settings
	_set_bus("Music", float(st.music))
	_set_bus("SFX", float(st.sfx))
	_set_bus("Voice", float(st.voice))
	_set_bus("Ambient", float(st.ambient))

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)

func set_volume(bus_key: String, v: float) -> void:
	SaveManager.settings[bus_key] = clampf(v, 0, 1)
	apply_volumes()
	SaveManager.save_settings()

func sfx(n: String) -> void:
	if not _streams.has(n) or _streams[n] == null: return
	var pick: AudioStreamPlayer = _sfx_pool[0]
	for p in _sfx_pool:
		if not p.playing:
			pick = p
			break
	pick.stream = _streams[n]
	pick.pitch_scale = randf_range(0.95, 1.05) if n in VARY else 1.0
	pick.play()
	haptic(n)

## Vibração por tipo de som (v17.4). Padrão = [liga, pausa, liga, ...] em ms. Cada momento
## importante tem um "toque" próprio; o clique comum não vibra (bateria e conforto).
const HAPTIC := {"impact": [90], "kick": [18], "goal": [140, 70, 90], "level": [40, 60, 40, 60, 80], "fanfare": [60, 50, 60, 50, 160],
	"whistle": [45], "ooh": [70, 50, 40], "cash": [25, 40, 25], "shutter": [20], "save": [35], "fall": [60, 40]}
var _haptic_last := {}

## Vibra com o padrão do som `n` (se existir, a opção estiver ligada e não vibrou há pouco).
func haptic(n: String) -> void:
	if not HAPTIC.has(n) or not bool(SaveManager.settings.get("vibrate", true)): return
	var now := Time.get_ticks_msec()
	if now - int(_haptic_last.get(n, -9999)) < 600: return   # o mesmo som em sequência não vibra de novo
	_haptic_last[n] = now
	_buzz(HAPTIC[n])

func _buzz(pattern: Array) -> void:
	for i in pattern.size():
		if i % 2 == 0: Input.vibrate_handheld(int(pattern[i]))
		await get_tree().create_timer(float(pattern[i]) / 1000.0).timeout

## Música/ambiente em loop. As trilhas novas são OGG Vorbis (estéreo, ~1 MB por minuto) com
## loop perfeito; WAV continua aceito como reserva.
func _loop_stream(base: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		var path: String = base + String(ext)
		if not ResourceLoader.exists(path): continue
		var st: AudioStream = load(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		elif st is AudioStreamWAV:
			var w := st as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		return st
	return null

## Troca a música do contexto com crossfade de 0,8 s (sem cortes secos).
func set_context(ctx: String) -> void:
	if ctx == context: return
	context = ctx
	var stream := _loop_stream("res://assets/audio/music/%s" % ctx)
	var next := _music_b if _music_a.playing else _music_a
	var prev := _music_a if next == _music_b else _music_b
	if stream:
		next.stream = stream
		next.volume_db = -40
		next.play()
		var tw := create_tween().set_parallel(true)
		tw.tween_property(next, "volume_db", 0.0, 0.8)
		if prev.playing:
			tw.tween_property(prev, "volume_db", -40.0, 0.8)
			tw.chain().tween_callback(prev.stop)
	if ctx == "partida":
		_amb.stream = _loop_stream("res://assets/audio/ambient/torcida")
		_amb.play()
	elif _amb.playing:
		_amb.stop()
