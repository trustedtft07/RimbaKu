extends Node

const BGM_DEFAULT_DB := -4.0
const AMB_DEFAULT_DB := -8.0
const DUCK_DB := -18.0 # Reduces BGM amplitude to ~20% while VO/nature cue plays.

var _bgm_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _vo_player: AudioStreamPlayer

var _current_bgm: String = ""
var _current_amb: String = ""
var _duck_tween: Tween
var _synth_cache: Dictionary = {}


func _ready() -> void:
	_bgm_player = _create_player("BGM")
	_amb_player = _create_player("Ambience")
	_sfx_player = _create_player("SFX")
	_vo_player = _create_player("VO")
	_vo_player.finished.connect(_restore_from_duck)


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_bgm_player, _amb_player, _sfx_player, _vo_player]:
		if player:
			player.stop()
			player.stream = null
	_synth_cache.clear()


func _create_player(bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if AudioServer.get_bus_index(bus_name) >= 0:
		player.bus = bus_name
	add_child(player)
	return player


func _resolve_audio(folder: String, cue_name: String) -> AudioStream:
	if cue_name.is_empty():
		return null
	var clean_name := cue_name.get_basename()
	for ext in [".ogg", ".mp3", ".wav"]:
		var path := "res://assets/audio/%s/%s%s" % [folder, clean_name, ext]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func play_bgm(cue_name: String) -> void:
	if cue_name == _current_bgm and _bgm_player.playing:
		return
	_current_bgm = cue_name
	var stream := _resolve_audio("bgm", cue_name)
	if stream == null:
		_bgm_player.stop()
		return
	_bgm_player.stream = stream
	_bgm_player.play()


func play_ambience(cue_name: String) -> void:
	if cue_name.is_empty():
		_current_amb = ""
		_amb_player.stop()
		return
	if cue_name == _current_amb and _amb_player.playing:
		return
	_current_amb = cue_name
	var stream := _resolve_audio("ambience", cue_name)
	if stream == null:
		_amb_player.stop()
		return
	_amb_player.stream = stream
	_amb_player.play()


func play_sfx(cue_name: String) -> void:
	if cue_name.is_empty():
		return
	var stream := _resolve_audio("sfx", cue_name)
	if stream == null:
		stream = _get_synth_cue(cue_name)
	if stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.play()


func play_vo(cue_name: String) -> void:
	if cue_name.is_empty():
		return
	var stream := _resolve_audio("vo", cue_name)
	if stream == null:
		stream = _resolve_audio("sfx", cue_name)
	if stream == null:
		stream = _get_synth_cue(cue_name)
	if stream == null:
		return
	_duck_bgm()
	_vo_player.stream = stream
	_vo_player.play()


func _duck_bgm() -> void:
	var bgm_idx := AudioServer.get_bus_index("BGM")
	var amb_idx := AudioServer.get_bus_index("Ambience")
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween().set_parallel(true)
	if bgm_idx >= 0:
		_duck_tween.tween_method(
			func(v: float) -> void: AudioServer.set_bus_volume_db(bgm_idx, v),
			AudioServer.get_bus_volume_db(bgm_idx),
			DUCK_DB,
			0.15
		)
	if amb_idx >= 0:
		_duck_tween.tween_method(
			func(v: float) -> void: AudioServer.set_bus_volume_db(amb_idx, v),
			AudioServer.get_bus_volume_db(amb_idx),
			DUCK_DB,
			0.15
		)


func _restore_from_duck() -> void:
	var bgm_idx := AudioServer.get_bus_index("BGM")
	var amb_idx := AudioServer.get_bus_index("Ambience")
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween().set_parallel(true)
	if bgm_idx >= 0:
		_duck_tween.tween_method(
			func(v: float) -> void: AudioServer.set_bus_volume_db(bgm_idx, v),
			AudioServer.get_bus_volume_db(bgm_idx),
			BGM_DEFAULT_DB,
			0.35
		)
	if amb_idx >= 0:
		_duck_tween.tween_method(
			func(v: float) -> void: AudioServer.set_bus_volume_db(amb_idx, v),
			AudioServer.get_bus_volume_db(amb_idx),
			AMB_DEFAULT_DB,
			0.35
		)


func _get_synth_cue(cue_name: String) -> AudioStreamWAV:
	if _synth_cache.has(cue_name):
		return _synth_cache[cue_name] as AudioStreamWAV

	var wav: AudioStreamWAV
	if cue_name.contains("correct") or cue_name.contains("badge") or cue_name.contains("sparkle") or cue_name.contains("complete"):
		wav = _build_tone_sequence([523.25, 659.25, 783.99], 0.08, 0.18)
	elif cue_name.contains("wrong") or cue_name.contains("timeout") or cue_name.contains("shock"):
		wav = _build_tone_sequence([240.0, 185.0], 0.11, 0.18)
	elif cue_name.contains("vo_") or cue_name.contains("flies"):
		wav = _build_animal_placeholder(cue_name)
	elif cue_name.contains("whoosh") or cue_name.contains("turn") or cue_name.contains("flip"):
		wav = _build_tone_sequence([340.0, 460.0], 0.06, 0.10)
	elif cue_name.contains("grow") or cue_name.contains("magic") or cue_name.contains("start"):
		wav = _build_tone_sequence([440.0, 554.37, 659.25, 880.0], 0.07, 0.16)
	else:
		wav = _build_tone_sequence([620.0], 0.05, 0.12)

	_synth_cache[cue_name] = wav
	return wav


func _build_animal_placeholder(cue_name: String) -> AudioStreamWAV:
	if cue_name.contains("harimau") or cue_name.contains("macan") or cue_name.contains("badak"):
		return _build_tone_sequence([130.0, 110.0, 95.0], 0.16, 0.22)
	if cue_name.contains("elang") or cue_name.contains("cenderawasih"):
		return _build_tone_sequence([980.0, 1180.0, 880.0], 0.10, 0.16)
	return _build_tone_sequence([360.0, 480.0, 410.0], 0.12, 0.18)


func _build_tone_sequence(freqs: Array, step_sec: float, amp: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var samples_per_step := int(sample_rate * step_sec)
	var total_samples := samples_per_step * freqs.size()
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var idx := 0
	for f in freqs:
		var freq := float(f)
		for i in range(samples_per_step):
			var t := float(i) / float(sample_rate)
			var env := 1.0 - (float(i) / float(samples_per_step))
			var sample_val := sin(TAU * freq * t) * amp * env
			var s16 := clampi(int(sample_val * 32767.0), -32768, 32767)
			data[idx] = s16 & 0xFF
			data[idx + 1] = (s16 >> 8) & 0xFF
			idx += 2

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav
