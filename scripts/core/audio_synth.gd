extends Node

# =============================================================================
# AudioSynth — Sintetizador procedural nativo en Godot 4 (cero archivos WAV)
# Genera efectos de cañón, explosiones, arcos Tesla, láser Prisma y misiles SAM
# =============================================================================

var enabled: bool = true
var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_play: Dictionary = {}

func _ready() -> void:
	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_bake_all_sounds()

func _bake_all_sounds() -> void:
	_cache["bullet"] = _make_wave(0.07, func(t: float, _d: float) -> float:
		var env := exp(-t * 48.0)
		return (sin(TAU * (240.0 - t * 1400.0) * t) + randf_range(-0.6, 0.6)) * env * 0.45
	)
	_cache["shell"] = _make_wave(0.28, func(t: float, _d: float) -> float:
		var env := exp(-t * 14.0)
		return (sin(TAU * maxf(35.0, 145.0 - t * 420.0) * t) * 0.75 + randf_range(-0.5, 0.5) * 0.45) * env
	)
	_cache["explosion"] = _make_wave(0.55, func(t: float, _d: float) -> float:
		var env := exp(-t * 6.5)
		var rumble := sin(TAU * maxf(26.0, 90.0 - t * 130.0) * t)
		return (rumble * 0.6 + randf_range(-1.0, 1.0) * 0.7) * env * 0.9
	)
	_cache["tesla"] = _make_wave(0.32, func(t: float, _d: float) -> float:
		var env := exp(-t * 9.0)
		var f := 520.0 + sin(t * 90.0) * 320.0
		var saw := fmod(t * f, 1.0) * 2.0 - 1.0
		return (saw * 0.55 + randf_range(-0.4, 0.4)) * env * 0.75
	)
	_cache["prism"] = _make_wave(0.30, func(t: float, _d: float) -> float:
		var env := exp(-t * 10.0)
		return (sin(TAU * (1180.0 - t * 900.0) * t) * 0.6 + sin(TAU * 1760.0 * t) * 0.35) * env * 0.7
	)
	_cache["rocket"] = _make_wave(0.25, func(t: float, _d: float) -> float:
		var env := exp(-t * 9.5)
		return randf_range(-0.8, 0.8) * env * 0.65
	)
	_cache["flak"] = _make_wave(0.18, func(t: float, _d: float) -> float:
		var env := exp(-t * 20.0)
		return (sin(TAU * 190.0 * t) * 0.5 + randf_range(-0.9, 0.9) * 0.6) * env * 0.8
	)
	_cache["ui_ready"] = _make_wave(0.22, func(t: float, _d: float) -> float:
		var f := 520.0 if t < 0.09 else 780.0
		return sin(TAU * f * t) * exp(-t * 10.0) * 0.55
	)
	_cache["ui_alert"] = _make_wave(0.30, func(t: float, _d: float) -> float:
		var f := 460.0 if t < 0.14 else 330.0
		var sq := 1.0 if sin(TAU * f * t) >= 0.0 else -1.0
		return sq * exp(-t * 7.0) * 0.35
	)

func _make_wave(duration: float, sample_fn: Callable) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var v := clampf(float(sample_fn.call(t, duration)), -1.0, 1.0)
		var s := int(v * 32767.0)
		bytes[i * 2] = s & 0xFF
		bytes[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav

func play_sfx(sound_name: String, vol_offset_db: float = 0.0) -> void:
	if not enabled or not _cache.has(sound_name):
		return
	var now := Time.get_ticks_msec()
	var prev: int = int(_last_play.get(sound_name, 0))
	if now - prev < 55:
		return
	_last_play[sound_name] = now
	for p in _players:
		if not p.playing:
			p.stream = _cache[sound_name]
			p.volume_db = -8.0 + vol_offset_db
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return
