extends Node

signal mute_changed(muted: bool)
signal volume_changed(channel: String, linear: float)
signal settings_changed

const BUS_LAYOUT_PATH := "res://default_bus_layout.tres"
const SETTINGS_PATH := "user://audio_settings.json"
const MODAL_SCENE_PATH := "res://scenes/ui/AudioSettingsModal.tscn"
const ICON_VOLUME_ON := preload("res://assets/visual/ui/icons/ic_volume_on.svg")
const ICON_VOLUME_MUTED := preload("res://assets/visual/ui/icons/ic_volume_muted.svg")
const AUDIO_EXTS: PackedStringArray = [".ogg", ".mp3", ".wav"]
const SFX_POOL_SIZE := 8
const SETTINGS_VERSION := 2
const SILENT_DB := -80.0

const CHANNELS: PackedStringArray = ["master", "bgm", "sfx", "vo"]
const DEFAULT_VOLUMES := {
	"master": 0.5,
	"bgm": 0.5,
	"sfx": 0.5,
	"vo": 0.6,
}
const BUS_MAP := {
	"master": &"Master",
	"bgm": &"BGM",
	"sfx": &"SFX",
	"vo": &"VO",
}
# Animal VO clips peak hotter than acoustic BGM, so attenuate VO bus to keep default 60% balanced.
const BUS_TRIM_DB := {
	"master": 0.0,
	"bgm": -2.0,
	"sfx": 0.0,
	"vo": -8.0,
}

const ALIASES := {
	"vo_orangutan_longcall": "vo_orangutan_call",
}

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active_idx: int = 0
var _current_bgm_id: String = ""
var _bgm_tween: Tween

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _vo_player: AudioStreamPlayer

var _stream_cache: Dictionary = {}
var _muted: bool = false
var _volumes: Dictionary = _default_volumes()
var _settings_modal: CanvasLayer


func _ready() -> void:
	_ensure_bus_layout()
	_setup_players()
	_load_settings()
	_apply_all_audio()


func _exit_tree() -> void:
	_cleanup_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_cleanup_audio()


func _cleanup_audio() -> void:
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	for p in _bgm_players:
		p.stop()
		p.stream = null
	for p in _sfx_pool:
		p.stop()
		p.stream = null
	if _vo_player != null:
		_vo_player.stop()
		_vo_player.stream = null
	if is_instance_valid(_settings_modal):
		_settings_modal.queue_free()
		_settings_modal = null
	_stream_cache.clear()


func is_muted() -> bool:
	return _muted


func get_volume(channel: String) -> float:
	return float(_volumes.get(channel, DEFAULT_VOLUMES.get(channel, 0.5)))


func get_all_volumes() -> Dictionary:
	return _volumes.duplicate()


func set_volume(channel: String, linear: float, save_now: bool = true) -> void:
	if not BUS_MAP.has(channel):
		return
	var clamped := clampf(linear, 0.0, 1.0)
	_volumes[channel] = clamped
	_apply_bus_volume(channel)
	if save_now:
		_save_settings()
	if channel == "master":
		mute_changed.emit(_is_visually_muted())
	volume_changed.emit(channel, clamped)
	settings_changed.emit()


func reset_audio_settings() -> void:
	_muted = false
	_volumes = _default_volumes()
	_apply_all_audio()
	_save_settings()
	mute_changed.emit(false)
	for ch in CHANNELS:
		volume_changed.emit(ch, get_volume(ch))
	settings_changed.emit()


func save_settings() -> void:
	_save_settings()


func open_audio_settings() -> void:
	if not is_instance_valid(_settings_modal):
		var packed := load(MODAL_SCENE_PATH) as PackedScene
		if packed == null:
			push_warning("AudioManager: missing audio settings modal scene")
			return
		_settings_modal = packed.instantiate() as CanvasLayer
		if _settings_modal == null:
			return
		add_child(_settings_modal)
	if _settings_modal.has_method("open_modal"):
		_settings_modal.call("open_modal")


func set_muted(muted: bool, play_feedback: bool = false) -> void:
	if _muted == muted:
		return
	if play_feedback and not muted:
		_muted = false
		_apply_master_mute()
		_save_settings()
		mute_changed.emit(_is_visually_muted())
		settings_changed.emit()
		play_sfx("sfx_btn_click")
		return
	if play_feedback and muted:
		play_sfx("sfx_btn_click")
	_muted = muted
	_apply_master_mute()
	_save_settings()
	mute_changed.emit(_is_visually_muted())
	settings_changed.emit()


func toggle_mute() -> bool:
	set_muted(not _muted, true)
	return _muted


func bind_mute_button(btn: Button) -> void:
	if btn == null:
		return
	var sync_btn := func(_muted_flag: bool = false) -> void:
		var visual_muted := _is_visually_muted()
		btn.icon = ICON_VOLUME_MUTED if visual_muted else ICON_VOLUME_ON
		btn.tooltip_text = "Pengaturan Audio (Bisukan)" if visual_muted else "Pengaturan Audio"
	sync_btn.call(_is_visually_muted())
	btn.pressed.connect(func() -> void:
		play_sfx("sfx_btn_click")
		open_audio_settings()
	)
	mute_changed.connect(sync_btn)
	btn.tree_exiting.connect(func() -> void:
		if mute_changed.is_connected(sync_btn):
			mute_changed.disconnect(sync_btn)
	)


func play_bgm(track_id: String, fade_sec: float = 0.55, volume_db: float = 0.0) -> void:
	var canonical := _resolve_id(track_id)
	if canonical.is_empty():
		stop_bgm(fade_sec)
		return
	if canonical == _current_bgm_id and _bgm_players[_bgm_active_idx].playing:
		return

	var stream := _load_stream(canonical, "bgm")
	if stream == null:
		return
	_set_stream_loop(stream, true)
	_current_bgm_id = canonical

	var next_idx := 1 - _bgm_active_idx
	var out_player := _bgm_players[_bgm_active_idx]
	var in_player := _bgm_players[next_idx]
	_bgm_active_idx = next_idx

	in_player.stop()
	in_player.stream = stream
	in_player.volume_db = -40.0 if fade_sec > 0.0 else volume_db
	in_player.play()

	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if fade_sec <= 0.0:
		out_player.stop()
		return

	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(in_player, "volume_db", volume_db, fade_sec).set_trans(Tween.TRANS_SINE)
	if out_player.playing:
		_bgm_tween.tween_property(out_player, "volume_db", -40.0, fade_sec).set_trans(Tween.TRANS_SINE)
		_bgm_tween.chain().tween_callback(out_player.stop)


func stop_bgm(fade_sec: float = 0.4) -> void:
	_current_bgm_id = ""
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	var active := _bgm_players[_bgm_active_idx]
	if not active.playing:
		return
	if fade_sec <= 0.0:
		for p in _bgm_players:
			p.stop()
		return
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(active, "volume_db", -40.0, fade_sec).set_trans(Tween.TRANS_SINE)
	_bgm_tween.tween_callback(func() -> void:
		for p in _bgm_players:
			p.stop()
	)


func play_sfx(sfx_id: String, volume_db: float = 0.0, pitch_jitter: float = 0.0) -> void:
	var canonical := _resolve_id(sfx_id)
	if canonical.is_empty():
		return
	var stream := _load_stream(canonical, "sfx")
	if stream == null:
		return
	_set_stream_loop(stream, false)

	var player := _acquire_sfx_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 if pitch_jitter <= 0.0 else randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()


func play_vo(vo_id: String, volume_db: float = 0.0) -> void:
	var canonical := _resolve_id(vo_id)
	if canonical.is_empty():
		return
	var stream := _load_stream(canonical, "vo")
	if stream == null:
		return
	_set_stream_loop(stream, false)
	_vo_player.stop()
	_vo_player.stream = stream
	_vo_player.volume_db = volume_db
	_vo_player.play()


func stop_vo() -> void:
	if _vo_player != null:
		_vo_player.stop()


func _ensure_bus_layout() -> void:
	if AudioServer.get_bus_index("BGM") != -1:
		return
	if ResourceLoader.exists(BUS_LAYOUT_PATH):
		var layout := load(BUS_LAYOUT_PATH) as AudioBusLayout
		if layout != null:
			AudioServer.set_bus_layout(layout)


func _setup_players() -> void:
	var bgm_bus := _bus_name_or_master(&"BGM")
	var sfx_bus := _bus_name_or_master(&"SFX")
	var vo_bus := _bus_name_or_master(&"VO")

	for i in 2:
		var bgm := AudioStreamPlayer.new()
		bgm.name = "BgmPlayer_%d" % i
		bgm.bus = bgm_bus
		add_child(bgm)
		_bgm_players.append(bgm)

	for i in SFX_POOL_SIZE:
		var sfx := AudioStreamPlayer.new()
		sfx.name = "SfxPlayer_%d" % i
		sfx.bus = sfx_bus
		add_child(sfx)
		_sfx_pool.append(sfx)

	_vo_player = AudioStreamPlayer.new()
	_vo_player.name = "VoPlayer"
	_vo_player.bus = vo_bus
	add_child(_vo_player)


func _bus_name_or_master(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) != -1 else &"Master"


func _acquire_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	var p := _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor += 1
	p.stop()
	return p


func _resolve_id(raw_id: String) -> String:
	var clean := raw_id.strip_edges().get_basename()
	if clean.is_empty():
		return ""
	return String(ALIASES.get(clean, clean))


func _load_stream(track_id: String, preferred_folder: String) -> AudioStream:
	if _stream_cache.has(track_id):
		return _stream_cache[track_id] as AudioStream

	var folders: Array[String] = [preferred_folder]
	if track_id.begins_with("vo_") or track_id == "sfx_rafflesia_flies":
		folders = ["vo", preferred_folder]
	elif track_id.begins_with("bgm_"):
		folders = ["bgm", preferred_folder]

	for folder in ["bgm", "sfx", "vo"]:
		if not folders.has(folder):
			folders.append(folder)

	for folder in folders:
		for ext in AUDIO_EXTS:
			var path := "res://assets/audio/%s/%s%s" % [folder, track_id, ext]
			if ResourceLoader.exists(path):
				var stream := load(path) as AudioStream
				if stream != null:
					_stream_cache[track_id] = stream
					return stream

	push_warning("AudioManager: missing audio asset for '%s'" % track_id)
	return null


func _set_stream_loop(stream: AudioStream, enabled: bool) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = enabled
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = enabled


func _default_volumes() -> Dictionary:
	return DEFAULT_VOLUMES.duplicate()


func _is_visually_muted() -> bool:
	return _muted or float(_volumes.get("master", DEFAULT_VOLUMES["master"])) <= 0.001


func _apply_all_audio() -> void:
	_apply_master_mute()
	for ch in CHANNELS:
		_apply_bus_volume(ch)


func _apply_master_mute() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx != -1:
		AudioServer.set_bus_mute(idx, _muted)


func _apply_bus_volume(channel: String) -> void:
	var bus_name: StringName = BUS_MAP.get(channel, &"")
	if bus_name.is_empty():
		return
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var linear := clampf(float(_volumes.get(channel, DEFAULT_VOLUMES.get(channel, 0.5))), 0.0, 1.0)
	var trim := float(BUS_TRIM_DB.get(channel, 0.0))
	var db := SILENT_DB if linear <= 0.001 else clampf(trim + linear_to_db(linear), SILENT_DB, 6.0)
	AudioServer.set_bus_volume_db(idx, db)


func _load_settings() -> void:
	_muted = false
	_volumes = _default_volumes()
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var raw := FileAccess.get_file_as_string(SETTINGS_PATH)
	if raw.strip_edges().is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data := parsed as Dictionary
	_muted = bool(data.get("muted", false))
	var version := int(data.get("version", 1))
	var saved_vols: Variant = data.get("volumes", null)
	if saved_vols is Dictionary:
		var vols := saved_vols as Dictionary
		for ch in CHANNELS:
			if vols.has(ch):
				_volumes[ch] = clampf(float(vols[ch]), 0.0, 1.0)
	if version < SETTINGS_VERSION:
		if saved_vols is Dictionary and is_equal_approx(float((saved_vols as Dictionary).get("vo", 0.5)), 0.5):
			_volumes["vo"] = float(DEFAULT_VOLUMES["vo"])
		_save_settings()


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"version": SETTINGS_VERSION,
			"muted": _muted,
			"volumes": _volumes,
		}))
		f.close()
