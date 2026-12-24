class_name SfxManager
extends Node

## Lightweight procedural acoustic SFX synthesizer (zero external audio asset files).
## Generates crisp, warm wooden clicks, stone build thuds, discovery chimes, crisis horns,
## and cosmic DNA resonance notes using Godot's native AudioStreamWAV.

const SAMPLE_RATE: int = 22050

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var muted: bool = false
var volume_linear: float = 0.75


func _ready() -> void:
	for _i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = _linear_to_sfx_db(volume_linear)
		add_child(p)
		_players.append(p)

	_streams["click"] = _synth_tone([520.0, 680.0], 0.055, 0.22, "sine")
	_streams["hover"] = _synth_tone([420.0, 500.0], 0.032, 0.08, "sine")
	_streams["card"] = _synth_tone([340.0, 440.0], 0.075, 0.18, "tri")
	_streams["build"] = _synth_thud(150.0, 72.0, 0.14, 0.34)
	_streams["buy"] = _synth_arpeggio([523.25, 659.25, 783.99], 0.055, 0.22)
	_streams["harvest"] = _synth_arpeggio([440.0, 554.37], 0.06, 0.18)
	_streams["discover"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.075, 0.25)
	_streams["eureka"] = _synth_arpeggio([587.33, 739.99, 880.0, 1174.66], 0.08, 0.28)
	_streams["golden"] = _synth_arpeggio([392.0, 493.88, 587.33, 783.99, 987.77], 0.075, 0.26)
	_streams["era"] = _synth_arpeggio([261.63, 329.63, 392.0, 523.25, 659.25], 0.11, 0.28)
	_streams["milestone"] = _synth_arpeggio([493.88, 659.25, 987.77], 0.075, 0.24)
	_streams["warn"] = _synth_tone([240.0, 210.0], 0.18, 0.24, "tri")
	_streams["danger"] = _synth_tone([165.0, 130.0], 0.28, 0.30, "saw")
	_streams["dna"] = _synth_arpeggio([392.0, 587.33, 783.99, 1174.66], 0.09, 0.22)


func _linear_to_sfx_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return clampf(linear_to_db(v) - 6.0, -48.0, 0.0)


func set_volume(v: float) -> void:
	volume_linear = clampf(v, 0.0, 1.0)
	var db := _linear_to_sfx_db(volume_linear)
	for p in _players:
		p.volume_db = db


func apply_settings(settings_mgr: SettingsManager) -> void:
	if settings_mgr == null:
		return
	muted = settings_mgr.sfx_muted
	set_volume(settings_mgr.sfx_volume)


func toggle_mute() -> bool:
	muted = not muted
	return muted


func play(sfx_id: String, pitch_jitter: float = 0.04) -> void:
	if muted or _players.is_empty() or not _streams.has(sfx_id):
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_id]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func _synth_tone(freqs: Array, duration: float, gain: float, wave: String) -> AudioStreamWAV:
	var n := maxi(64, int(float(SAMPLE_RATE) * duration))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var f0 := float(freqs[0])
	var f1 := float(freqs[freqs.size() - 1])
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t)
		phase += TAU * f / float(SAMPLE_RATE)
		var env := minf(1.0, t * 18.0) * pow(1.0 - t, 1.8)
		var s := _wave_sample(phase, wave) * env * gain
		var sample_i := clampi(int(round(s * 32767.0)), -32767, 32767)
		pcm[i * 2] = sample_i & 0xFF
		pcm[i * 2 + 1] = (sample_i >> 8) & 0xFF
	return _pack_wav(pcm)


func _synth_thud(f_start: float, f_end: float, duration: float, gain: float) -> AudioStreamWAV:
	var n := maxi(64, int(float(SAMPLE_RATE) * duration))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var f := lerpf(f_start, f_end, pow(t, 0.5))
		phase += TAU * f / float(SAMPLE_RATE)
		var env := minf(1.0, t * 40.0) * pow(1.0 - t, 2.2)
		var s := (sin(phase) * 0.75 + sin(phase * 2.1) * 0.25) * env * gain
		var sample_i := clampi(int(round(s * 32767.0)), -32767, 32767)
		pcm[i * 2] = sample_i & 0xFF
		pcm[i * 2 + 1] = (sample_i >> 8) & 0xFF
	return _pack_wav(pcm)


func _synth_arpeggio(notes: Array, step_dur: float, gain: float) -> AudioStreamWAV:
	var total_dur := step_dur * float(notes.size()) + 0.12
	var n := maxi(64, int(float(SAMPLE_RATE) * total_dur))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var phases: Array[float] = []
	for _k in range(notes.size()):
		phases.append(0.0)
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var mix := 0.0
		for k in range(notes.size()):
			var start_t := float(k) * step_dur
			if sec < start_t:
				continue
			var local_t := sec - start_t
			var env := minf(1.0, local_t * 32.0) * exp(-local_t * 9.5)
			phases[k] += TAU * float(notes[k]) / float(SAMPLE_RATE)
			mix += (sin(phases[k]) * 0.72 + sin(phases[k] * 2.0) * 0.18) * env
		var s := clampf(mix * gain * 0.65, -0.95, 0.95)
		var sample_i := clampi(int(round(s * 32767.0)), -32767, 32767)
		pcm[i * 2] = sample_i & 0xFF
		pcm[i * 2 + 1] = (sample_i >> 8) & 0xFF
	return _pack_wav(pcm)


func _wave_sample(phase: float, wave: String) -> float:
	match wave:
		"tri":
			return (2.0 / PI) * asin(sin(phase))
		"saw":
			return 2.0 * (phase / TAU - floor(phase / TAU + 0.5)) * 0.6
		_:
			return sin(phase)


func _pack_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
