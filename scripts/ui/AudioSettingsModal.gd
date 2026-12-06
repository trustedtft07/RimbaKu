extends CanvasLayer

const FONT_FREDOKA_SEMIBOLD := preload("res://assets/fonts/fredoka_semibold.tres")
const FONT_JAKARTA_SEMIBOLD := preload("res://assets/fonts/jakarta_semibold.tres")
const ICON_VOLUME_ON := preload("res://assets/visual/ui/icons/ic_volume_on.svg")
const ICON_VOLUME_MUTED := preload("res://assets/visual/ui/icons/ic_volume_muted.svg")
const ICON_TOGGLE_OFF := preload("res://assets/visual/ui/icons/ic_toggle_off.svg")
const ICON_TOGGLE_ON := preload("res://assets/visual/ui/icons/ic_toggle_on.svg")
const ICON_KNOB := preload("res://assets/visual/ui/icons/ic_slider_knob.svg")
const ICON_KNOB_HOVER := preload("res://assets/visual/ui/icons/ic_slider_knob_hover.svg")

const COL_INK := Color("#4A3628")
const COL_TRACK := Color("#EDE2CC")
const COL_CANOPY_DEEP := Color("#3F6B48")
const COL_CANOPY := Color("#639460")
const COL_DIVIDER := Color("#E0D2B8")

const CHANNEL_SPECS := [
	{ "key": "master", "label": "Volume Utama", "primary": true },
	{ "key": "bgm", "label": "Musik Latar", "primary": false },
	{ "key": "sfx", "label": "Efek Tombol", "primary": false },
	{ "key": "vo", "label": "Suara Satwa", "primary": false },
]

@onready var card: PanelContainer = $Root/Center/Card
@onready var backdrop: ColorRect = $Root/Backdrop
@onready var close_btn: Button = $Root/Center/Card/VBox/Header/CloseBtn
@onready var mute_icon: TextureRect = $Root/Center/Card/VBox/MutePanel/MuteRow/MuteIcon
@onready var mute_toggle_btn: Button = $Root/Center/Card/VBox/MutePanel/MuteRow/MuteToggleBtn
@onready var channels_panel: PanelContainer = $Root/Center/Card/VBox/ChannelsPanel
@onready var channels_list: VBoxContainer = $Root/Center/Card/VBox/ChannelsPanel/ChannelsList
@onready var reset_btn: Button = $Root/Center/Card/VBox/Actions/ResetBtn
@onready var simpan_btn: Button = $Root/Center/Card/VBox/Actions/SimpanBtn

var _sliders: Dictionary = {}
var _pct_labels: Dictionary = {}
var _syncing_ui: bool = false
var _open_tween: Tween


func _ready() -> void:
	_build_channel_rows()
	_wire_signals()
	sync_from_audio_manager()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_modal()


func _exit_tree() -> void:
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()


func open_modal() -> void:
	sync_from_audio_manager()
	visible = true
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()
	card.pivot_offset = card.size * 0.5 if card.size.x > 0.0 else Vector2(234.0, 200.0)
	card.scale = Vector2(0.95, 0.95)
	card.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(card, "modulate:a", 1.0, 0.14)


func close_modal() -> void:
	if not visible:
		return
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()
	AudioManager.save_settings()
	visible = false


func sync_from_audio_manager() -> void:
	_syncing_ui = true
	var muted := AudioManager.is_muted()
	mute_toggle_btn.set_pressed_no_signal(muted)
	mute_toggle_btn.icon = ICON_TOGGLE_ON if muted else ICON_TOGGLE_OFF
	mute_icon.texture = ICON_VOLUME_MUTED if (muted or AudioManager.get_volume("master") <= 0.001) else ICON_VOLUME_ON
	channels_panel.modulate.a = 0.58 if muted else 1.0

	for spec in CHANNEL_SPECS:
		var key: String = spec["key"]
		var val := AudioManager.get_volume(key)
		if _sliders.has(key):
			(_sliders[key] as HSlider).value = val
		if _pct_labels.has(key):
			(_pct_labels[key] as Label).text = _format_pct(val)
	_syncing_ui = false


func _build_channel_rows() -> void:
	var track_style := _make_track_style()
	var fill_primary := _make_fill_style(COL_CANOPY_DEEP)
	var fill_channel := _make_fill_style(COL_CANOPY)

	for i in CHANNEL_SPECS.size():
		var spec: Dictionary = CHANNEL_SPECS[i]
		var key: String = spec["key"]
		var is_primary: bool = spec["primary"]

		var row := HBoxContainer.new()
		row.name = "Row_" + key
		row.add_theme_constant_override("separation", 12)

		var lbl := Label.new()
		lbl.text = spec["label"]
		lbl.custom_minimum_size = Vector2(120, 0)
		lbl.add_theme_font_override("font", FONT_FREDOKA_SEMIBOLD if is_primary else FONT_JAKARTA_SEMIBOLD)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", COL_INK)
		row.add_child(lbl)

		var slider := HSlider.new()
		slider.name = "Slider_" + key
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = AudioManager.get_volume(key)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size = Vector2(190, 24)
		slider.add_theme_stylebox_override("slider", track_style)
		var fill := fill_primary if is_primary else fill_channel
		slider.add_theme_stylebox_override("grabber_area", fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill)
		slider.add_theme_icon_override("grabber", ICON_KNOB)
		slider.add_theme_icon_override("grabber_highlight", ICON_KNOB_HOVER)
		slider.value_changed.connect(func(v: float) -> void: _on_slider_changed(key, v))
		slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.save_settings())
		row.add_child(slider)

		var val_lbl := Label.new()
		val_lbl.name = "Value_" + key
		val_lbl.custom_minimum_size = Vector2(44, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.text = _format_pct(slider.value)
		val_lbl.add_theme_font_override("font", FONT_FREDOKA_SEMIBOLD)
		val_lbl.add_theme_font_size_override("font_size", 14)
		val_lbl.add_theme_color_override("font_color", COL_INK)
		row.add_child(val_lbl)

		channels_list.add_child(row)
		_sliders[key] = slider
		_pct_labels[key] = val_lbl

		if i == 0:
			var divider := ColorRect.new()
			divider.custom_minimum_size = Vector2(0, 1)
			divider.color = COL_DIVIDER
			channels_list.add_child(divider)


func _wire_signals() -> void:
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		close_modal()
	)
	simpan_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		close_modal()
	)
	reset_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		AudioManager.reset_audio_settings()
		sync_from_audio_manager()
	)
	mute_toggle_btn.toggled.connect(func(pressed: bool) -> void:
		if _syncing_ui:
			return
		AudioManager.set_muted(pressed, true)
		sync_from_audio_manager()
	)
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_sfx("sfx_btn_click")
			close_modal()
	)


func _on_slider_changed(channel: String, value: float) -> void:
	if _pct_labels.has(channel):
		(_pct_labels[channel] as Label).text = _format_pct(value)
	if _syncing_ui:
		return
	AudioManager.set_volume(channel, value, false)
	if channel == "master":
		var muted := AudioManager.is_muted()
		mute_icon.texture = ICON_VOLUME_MUTED if (muted or value <= 0.001) else ICON_VOLUME_ON


func _make_track_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_TRACK
	sb.border_color = COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(7)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _make_fill_style(fill_color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_color
	sb.border_color = COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(7)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _format_pct(linear: float) -> String:
	return "%d%%" % roundi(clampf(linear, 0.0, 1.0) * 100.0)
