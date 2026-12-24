class_name SfxManager
extends Node

## Lightweight procedural acoustic SFX synthesizer (zero external audio asset files).
## Generates crisp, warm wooden clicks, stone build thuds, discovery chimes, crisis horns,
## and cosmic DNA resonance notes using Godot's native AudioStreamWAV.

const SAMPLE_RATE: int = 22050
const AMB_SAMPLE_RATE: int = 11025
const AMB_MOOD_SPECS: Dictionary = {
	"cosmic": {"notes": [73.42, 110.0, 164.81, 220.0, 293.66], "dur": 2.4, "gain": 0.14},
	"dawn": {"notes": [65.41, 98.0, 146.83, 196.0], "dur": 2.4, "gain": 0.13},
	"classical": {"notes": [73.42, 110.0, 146.83, 220.0, 277.18], "dur": 2.4, "gain": 0.13},
	"industrial": {"notes": [55.0, 82.41, 110.0, 164.81], "dur": 2.4, "gain": 0.12},
	"orbital": {"notes": [87.31, 130.81, 196.0, 261.63, 329.63], "dur": 2.4, "gain": 0.14},
}

var _streams: Dictionary = {}
var _amb_streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _amb_players: Array[AudioStreamPlayer] = []
var _amb_active_idx: int = 0
var _amb_fade_t: float = 1.0
var _current_mood: String = ""
var _next_player: int = 0
var muted: bool = false
var volume_linear: float = 0.75
var ambience_enabled: bool = true
var ambience_volume: float = 0.45


func _ready() -> void:
	for _i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = _linear_to_sfx_db(volume_linear)
		add_child(p)
		_players.append(p)

	for _j in range(2):
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -80.0
		add_child(ap)
		_amb_players.append(ap)

	_streams["click"] = _synth_tone([520.0, 680.0], 0.055, 0.22, "sine")
	_streams["hover"] = _synth_tone([420.0, 500.0], 0.032, 0.08, "sine")
	_streams["card"] = _synth_tone([340.0, 440.0], 0.075, 0.18, "tri")
	_streams["assign"] = _synth_arpeggio([440.0, 587.33], 0.045, 0.20)
	_streams["unassign"] = _synth_tone([480.0, 330.0], 0.070, 0.16, "sine")
	_streams["salvage"] = _synth_arpeggio([392.0, 493.88, 659.25], 0.048, 0.20)
	_streams["purge"] = _synth_tone([380.0, 210.0], 0.095, 0.20, "tri")
	_streams["turn_dawn"] = _synth_arpeggio([329.63, 493.88], 0.055, 0.16)
	_streams["breakthrough"] = _synth_arpeggio([440.0, 587.33, 880.0, 1318.51], 0.068, 0.26)
	_streams["shield"] = _synth_arpeggio([220.0, 440.0, 880.0], 0.055, 0.24)
	_streams["dilemma"] = _synth_arpeggio([293.66, 369.99, 440.0], 0.085, 0.22)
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
	_streams["victory"] = _synth_arpeggio([261.63, 329.63, 392.0, 493.88, 523.25, 659.25, 783.99], 0.115, 0.30)


func has_sfx(sfx_id: String) -> bool:
	return _streams.has(sfx_id)


func get_sfx_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in _streams.keys():
		ids.append(String(k))
	return ids


func get_ambient_stream(mood: String) -> AudioStreamWAV:
	if _amb_streams.has(mood):
		return _amb_streams[mood] as AudioStreamWAV
	if not AMB_MOOD_SPECS.has(mood):
		return null
	var spec: Dictionary = AMB_MOOD_SPECS[mood]
	var wav := _synth_ambient_pad(spec["notes"], float(spec["dur"]), float(spec["gain"]))
	_amb_streams[mood] = wav
	return wav


func _process(delta: float) -> void:
	if _amb_players.size() < 2:
		return
	if _amb_fade_t < 1.0:
		_amb_fade_t = minf(1.0, _amb_fade_t + delta * 0.85)
		_update_ambience_volumes()


func _linear_to_sfx_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return clampf(linear_to_db(v) - 6.0, -48.0, 0.0)


func _linear_to_amb_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return clampf(linear_to_db(v) - 16.0, -56.0, -6.0)


func _update_ambience_volumes() -> void:
	if _amb_players.size() < 2:
		return
	var active_p: AudioStreamPlayer = _amb_players[_amb_active_idx]
	var prev_p: AudioStreamPlayer = _amb_players[1 - _amb_active_idx]
	if muted or not ambience_enabled or ambience_volume <= 0.001:
		active_p.volume_db = -80.0
		prev_p.volume_db = -80.0
		return
	active_p.volume_db = _linear_to_amb_db(ambience_volume * _amb_fade_t)
	prev_p.volume_db = _linear_to_amb_db(ambience_volume * (1.0 - _amb_fade_t))
	if _amb_fade_t >= 1.0 and prev_p.playing:
		prev_p.stop()


func set_ambient_mood(mood: String) -> void:
	if not AMB_MOOD_SPECS.has(mood):
		return
	if mood == _current_mood:
		if not _amb_players.is_empty() and not _amb_players[_amb_active_idx].playing and ambience_enabled and not muted:
			var cur_wav := get_ambient_stream(mood)
			if cur_wav != null:
				_amb_players[_amb_active_idx].stream = cur_wav
				_amb_players[_amb_active_idx].play()
		_update_ambience_volumes()
		return
	_current_mood = mood
	if _amb_players.size() < 2:
		return
	var wav := get_ambient_stream(mood)
	if wav == null:
		return
	_amb_active_idx = 1 - _amb_active_idx
	var next_p: AudioStreamPlayer = _amb_players[_amb_active_idx]
	next_p.stream = wav
	next_p.volume_db = -80.0
	if ambience_enabled and not muted:
		next_p.play()
	_amb_fade_t = 0.0
	_update_ambience_volumes()


func set_volume(v: float) -> void:
	volume_linear = clampf(v, 0.0, 1.0)
	var db := _linear_to_sfx_db(volume_linear)
	for p in _players:
		p.volume_db = db


func set_ambience_volume(v: float) -> void:
	ambience_volume = clampf(v, 0.0, 1.0)
	_update_ambience_volumes()


func apply_settings(settings_mgr: SettingsManager) -> void:
	if settings_mgr == null:
		return
	muted = settings_mgr.sfx_muted
	ambience_enabled = settings_mgr.ambience_enabled
	set_volume(settings_mgr.sfx_volume)
	set_ambience_volume(settings_mgr.ambience_volume)
	if ambience_enabled and not muted and not _current_mood.is_empty() and _amb_players.size() >= 2:
		var active_p: AudioStreamPlayer = _amb_players[_amb_active_idx]
		if active_p.stream != null and not active_p.playing:
			active_p.play()


func toggle_mute() -> bool:
	muted = not muted
	_update_ambience_volumes()
	return muted


func play(sfx_id: String, pitch_jitter: float = 0.04) -> void:
	if muted or _players.is_empty() or not _streams.has(sfx_id):
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_id]
	if pitch_jitter < 0.0:
		p.pitch_scale = clampf(1.0 + pitch_jitter, 0.5, 2.0)
	else:
		p.pitch_scale = clampf(1.0 + randf_range(-pitch_jitter, pitch_jitter), 0.5, 2.0)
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


func _synth_ambient_pad(notes: Array, duration: float, gain: float) -> AudioStreamWAV:
	## Synthesizes a mathematically seamless, zero-click looping ambient harmonic pad at 11025 Hz!
	var n := maxi(256, int(round(float(AMB_SAMPLE_RATE) * duration)))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var omegas: Array[float] = []
	var weights: Array[float] = []
	var k_idx := 0
	for raw_f in notes:
		var cycles := maxf(1.0, round(float(raw_f) * duration))
		var qf := cycles / duration
		omegas.append(TAU * qf / float(AMB_SAMPLE_RATE))
		weights.append(1.0 if k_idx == 0 else (0.72 if k_idx == 1 else 0.45))
		k_idx += 1
	var swell_omega := TAU / float(n)
	var scale_f := (gain / maxf(1.0, float(omegas.size()))) * 32767.0
	var num_h := omegas.size()
	for i in range(n):
		var fi := float(i)
		var swell := 0.80 + 0.20 * sin(fi * swell_omega)
		var mix := 0.0
		for k in range(num_h):
			mix += sin(fi * omegas[k]) * weights[k]
		var sample_i := clampi(int(round(mix * swell * scale_f)), -32767, 32767)
		pcm[i * 2] = sample_i & 0xFF
		pcm[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var wav := _pack_wav(pcm, AMB_SAMPLE_RATE)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


func _pack_wav(pcm: PackedByteArray, rate: int = SAMPLE_RATE) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = pcm
	return wav
