extends Node
## AudioManager: barramentos separados Música / Efeitos / Voz / Ambiente.
## Música por contexto com crossfade (menu, carreira, partida, conversa, festa).

const BUSES := ["Music", "SFX", "Voice", "Ambient"]
const SFX := ["click", "ok", "bad", "level", "coin", "notify", "whistle", "goal", "page", "whoosh",
	"stinger", "flip", "cash", "ooh", "net", "fanfare", "heartbeat", "shutter", "message", "impact", "sparkle", "kick", "crowd_roar", "horn", "riser",
	"save", "fall", "applause",   # v19.5: defesa, queda, aplausos (CC0, ver CREDITOS.md)
	"firework", "drum", "chime", "trophy", "pop",   # v22.8: sons autorais sintetizados (ver CREDITOS.md)
	"pass", "bounce", "post", "card", "whistle_end"]   # v27.3: autorais (tools/sfx_v273.py, ver CREDITOS.md)
## Sons que se repetem muito: pequena variação de tom para não soar "metralhadora".
const VARY := ["click", "page", "flip", "shutter", "net", "coin", "save", "fall", "firework", "pop", "drum", "pass", "bounce"]

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _rain: AudioStreamPlayer     # v22.8: chuva das cenas 3D (segunda camada de ambiente)
var _rain_until := 0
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
	_rain = _player("Ambient")
	_rain.volume_db = -40.0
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
	# v27.4: volume GERAL no barramento Master; SILENCIAR TUDO cala o Master sem mexer nos volumes
	var mi := AudioServer.get_bus_index("Master")
	var mv := clampf(float(st.get("master", 1.0)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(mv, 0.0001)))
	AudioServer.set_bus_mute(mi, mv <= 0.001 or bool(st.get("mute_all", false)))

func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)

## v27.4: liga/desliga o SILENCIAR TUDO (guarda nas configurações; os volumes ficam como estavam).
func set_mute_all(on: bool) -> void:
	SaveManager.settings["mute_all"] = on
	apply_volumes()
	SaveManager.save_settings()

func set_volume(bus_key: String, v: float) -> void:
	SaveManager.settings[bus_key] = clampf(v, 0, 1)
	apply_volumes()
	SaveManager.save_settings()

## v26.7: os últimos sons tocados (para testes e diagnóstico; não vai para o save).
var sfx_log: Array = []
var _sfx_last := {}
## Sons que podem repetir em sequência rápida de propósito (toques, chutes e passos do 3D).
const SFX_REPEAT := ["click", "kick", "page", "flip", "step", "drum", "coin", "pass", "bounce"]

func sfx(n: String) -> void:
	if not _streams.has(n) or _streams[n] == null: return
	# v26.7: o mesmo som duas vezes em menos de 0,25 s toca uma vez (gol + replay, "uuuh" no Turbo)
	var now := Time.get_ticks_msec()
	if not n in SFX_REPEAT and not n in VARY and now - int(_sfx_last.get(n, -9999)) < 250: return
	_sfx_last[n] = now
	sfx_log.append(n)
	if sfx_log.size() > 40: sfx_log.pop_front()
	# v22.8: com todos os canais ocupados, corta o som que já tocou mais (não sempre o primeiro,
	# que podia ser a torcida ou a fanfarra que acabou de começar)
	var pick: AudioStreamPlayer = null
	var oldest := -1.0
	for p in _sfx_pool:
		if not p.playing:
			pick = p
			break
		var pos := p.get_playback_position()
		if pos > oldest:
			oldest = pos
			pick = p
	pick.stream = _streams[n]
	pick.pitch_scale = randf_range(0.95, 1.05) if n in VARY else 1.0
	pick.play()
	haptic(n)

## Vibração por tipo de som (v17.4). Padrão = [liga, pausa, liga, ...] em ms. Cada momento
## importante tem um "toque" próprio; o clique comum não vibra (bateria e conforto).
const HAPTIC := {"impact": [90], "kick": [18], "goal": [140, 70, 90], "level": [40, 60, 40, 60, 80], "fanfare": [60, 50, 60, 50, 160],
	"whistle": [45], "ooh": [70, 50, 40], "cash": [25, 40, 25], "shutter": [20], "save": [35], "fall": [60, 40],
	"firework": [20, 500, 40], "drum": [45, 380, 40], "trophy": [50, 60, 120], "post": [70, 40, 30]}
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

## v22.8: chuva ambiente das cenas 3D. A cena chama keep_rain() a cada quadro enquanto chove;
## parou de chamar (cena fechou, pulou, guardou), a chuva some sozinha em meio segundo.
func keep_rain() -> void:
	_rain_until = Time.get_ticks_msec() + 300
	if not _rain.playing:
		var st := _loop_stream("res://assets/audio/ambient/chuva")
		if st == null: return
		_rain.stream = st
		_rain.volume_db = -40.0
		_rain.play()

func _process(dt: float) -> void:
	if not _rain.playing: return
	var on := Time.get_ticks_msec() < _rain_until
	_rain.volume_db = move_toward(_rain.volume_db, -6.0 if on else -40.0, dt * (60.0 if on else 70.0))
	if not on and _rain.volume_db <= -39.5: _rain.stop()

func rain_playing() -> bool:
	return _rain.playing and Time.get_ticks_msec() < _rain_until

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
	# v26.7: estado da torcida zerado a cada troca (nada de tween ou "calada" de uma partida antiga)
	if _crowd_tw and _crowd_tw.is_valid(): _crowd_tw.kill()
	_duck_until = 0
	if ctx == "partida":
		_amb.stream = _loop_stream("res://assets/audio/ambient/torcida")
		_amb.stream_paused = false
		_amb.volume_db = CROWD_MID
		_crowd_db = CROWD_MID
		_amb.play()
	elif _amb.playing or _amb.stream_paused:
		# pausada, a torcida não conta como "tocando": para do mesmo jeito (senão volta fora da partida)
		_amb.stream_paused = false
		_amb.stop()
		_amb.volume_db = 0.0

## v26.7: torcida da partida que acompanha o jogo. A pressão (0 = adversário no ataque, 1 = o seu
## time no ataque) vira o volume do ambiente, entre CROWD_LOW e CROWD_HIGH dB. O barramento Ambient
## (volume das Configurações) continua valendo por cima.
const CROWD_LOW := -10.0
const CROWD_MID := -4.0
const CROWD_HIGH := 0.0
var _crowd_db := CROWD_MID
var _crowd_tw: Tween
var _duck_until := 0

func crowd_level(pressure: float) -> void:
	_crowd_db = lerpf(CROWD_LOW, CROWD_HIGH, clampf(inverse_lerp(0.18, 0.82, pressure), 0.0, 1.0))
	if Time.get_ticks_msec() < _duck_until - 100 or context != "partida": return   # calada pelo gol sofrido
	_crowd_tween(_crowd_db, 0.6)

## Gol sofrido: a torcida cala (db) por `secs` segundos e volta ao nível da pressão.
func duck_crowd(db: float = -22.0, secs: float = 2.5) -> void:
	if context != "partida": return
	_duck_until = Time.get_ticks_msec() + int(secs * 1000.0)
	_crowd_tween(db, 0.35)
	get_tree().create_timer(secs).timeout.connect(func() -> void:
		# o timer pode disparar alguns ms antes da marca: tolerância de 100 ms (senão a torcida não volta)
		if Time.get_ticks_msec() >= _duck_until - 100 and context == "partida": _crowd_tween(_crowd_db, 1.2))

func _crowd_tween(db: float, t: float) -> void:
	if _crowd_tw and _crowd_tw.is_valid(): _crowd_tw.kill()
	_crowd_tw = create_tween()
	_crowd_tw.tween_property(_amb, "volume_db", db, t).set_trans(Tween.TRANS_SINE)

## Pausa da partida: a torcida pausa junto (e volta de onde parou).
func ambient_pause(on: bool) -> void:
	if context != "partida":
		_amb.stream_paused = false
		return
	_amb.stream_paused = on and _amb.stream != null
	# ao voltar, a torcida vai para o nível da pressão (a volta da "calada" pode ter caído na pausa)
	if not on and Time.get_ticks_msec() >= _duck_until - 100: _crowd_tween(_crowd_db, 0.6)
