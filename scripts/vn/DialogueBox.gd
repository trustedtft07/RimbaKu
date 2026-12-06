extends Control

signal node_entered(node_id: String, node_data: Dictionary)
signal typing_state_changed(is_typing: bool)
signal dialogue_finished

const FONT_FREDOKA_SEMI := preload("res://assets/fonts/fredoka_semibold.tres")
const FONT_JAKARTA_SEMI := preload("res://assets/fonts/jakarta_semibold.tres")
const ICON_ARROW := preload("res://assets/visual/ui/icons/ic_arrow_right.svg")
const ICON_LEAF := preload("res://assets/visual/ui/icons/ic_leaf.svg")
const ICON_CHOICE := preload("res://assets/visual/ui/icons/ic_pilihan.svg")
const CHOICE_KEYS: PackedStringArray = ["A", "B", "C", "D"]

@onready var choices_box: VBoxContainer = $ChoicesBox
@onready var dialog_panel: PanelContainer = $DialogPanel
@onready var body_label: RichTextLabel = $DialogPanel/Row/BodyCenter/BodyLabel
@onready var next_btn: Button = $DialogPanel/Row/NextBtn
@onready var speaker_tag: PanelContainer = $SpeakerTag
@onready var speaker_label: Label = $SpeakerTag/SpeakerLabel

var history: Array[Dictionary] = []
var auto_mode: bool = false
var input_locked: bool = false

var _nodes: Dictionary = {}
var _current_node: Dictionary = {}
var _current_speaker_id: String = ""
var _choice_targets: Array[String] = []
var _choice_rows: Array[Dictionary] = []
var _type_tween: Tween
var _auto_tween: Tween
var _speaker_tween: Tween
var _is_typing: bool = false


func _ready() -> void:
	next_btn.pressed.connect(_on_next_pressed)
	dialog_panel.gui_input.connect(_on_dialog_panel_input)
	_apply_honey_cta_style()


func _unhandled_key_input(event: InputEvent) -> void:
	if input_locked or not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if choices_box.visible and not _choice_targets.is_empty():
		var picked: int = -1
		match key_event.keycode:
			KEY_1, KEY_KP_1:
				picked = 0
			KEY_2, KEY_KP_2:
				picked = 1
			KEY_3, KEY_KP_3:
				picked = 2
		if picked >= 0 and picked < _choice_targets.size():
			get_viewport().set_input_as_handled()
			_on_choice_pressed(picked)
		return

	if key_event.keycode == KEY_SPACE or key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER:
		get_viewport().set_input_as_handled()
		_on_next_pressed()


func set_auto_mode(enabled: bool) -> void:
	auto_mode = enabled
	if _auto_tween and _auto_tween.is_valid():
		_auto_tween.kill()
	if auto_mode and not _is_typing and _current_node.get("choices", []).is_empty():
		_schedule_auto_advance()


func start_dialogue(dialogue_data: Dictionary) -> void:
	_nodes = dialogue_data.get("nodes", {})
	history.clear()
	_current_speaker_id = ""
	var start_id: String = str(dialogue_data.get("start_node", ""))
	if start_id.is_empty() or not _nodes.has(start_id):
		dialogue_finished.emit()
		return
	visible = true
	_show_node(start_id, false)


func jump_to_node(node_id: String, instant: bool = false) -> void:
	if not _nodes.has(node_id):
		return
	_show_node(node_id, instant)


func finish_typing_instant() -> void:
	if _is_typing:
		if _type_tween and _type_tween.is_valid():
			_type_tween.kill()
		_finish_typing(true)


func _show_node(node_id: String, instant: bool) -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	if _auto_tween and _auto_tween.is_valid():
		_auto_tween.kill()
	if node_id == "END" or not _nodes.has(node_id):
		dialogue_finished.emit()
		return

	_current_node = _nodes[node_id]
	node_entered.emit(node_id, _current_node)

	var speaker: String = str(_current_node.get("speaker", ""))
	var speaker_id: String = str(_current_node.get("speaker_id", speaker.to_lower()))
	var line_text: String = str(_current_node.get("text", ""))

	speaker_tag.visible = not speaker.is_empty()
	if speaker_tag.visible:
		speaker_label.text = speaker
		_apply_speaker_style(speaker_id)
		speaker_tag.reset_size()
		if not instant and speaker_id != _current_speaker_id:
			_animate_speaker_tag()
		_current_speaker_id = speaker_id

	var is_same_tail: bool = not history.is_empty() and str(history[history.size() - 1].get("text", "")) == line_text
	if not is_same_tail:
		history.append({ "speaker": speaker, "speaker_id": speaker_id, "text": line_text })

	_clear_choices()
	if instant:
		body_label.text = line_text
		body_label.visible_ratio = 1.0
		_is_typing = false
		typing_state_changed.emit(false)
		_finish_typing(true)
	else:
		_start_typewriter(line_text)


func _apply_speaker_style(speaker_id: String) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = ThemeHelper.speaker_color(speaker_id)
	sb.border_color = ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	sb.shadow_color = Color(0.29, 0.212, 0.157, 0.15)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0.0, 2.0)
	speaker_tag.add_theme_stylebox_override("panel", sb)


func _animate_speaker_tag() -> void:
	if _speaker_tween and _speaker_tween.is_valid():
		_speaker_tween.kill()
	speaker_tag.pivot_offset = Vector2(0.0, speaker_tag.size.y * 0.5)
	speaker_tag.scale = Vector2(0.92, 0.92)
	_speaker_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_speaker_tween.tween_property(speaker_tag, "scale", Vector2.ONE, 0.2)


func _make_cta_box(bg: Color, shadow_y: float = 3.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	if shadow_y > 0.0:
		sb.shadow_color = Color(0.29, 0.212, 0.157, 0.16)
		sb.shadow_size = 0
		sb.shadow_offset = Vector2(0.0, shadow_y)
	return sb


func _apply_cta_colors(bg: Color, fg: Color) -> void:
	next_btn.add_theme_stylebox_override("normal", _make_cta_box(bg, 3.0))
	next_btn.add_theme_stylebox_override("hover", _make_cta_box(bg.lightened(0.06), 3.0))
	next_btn.add_theme_stylebox_override("pressed", _make_cta_box(bg.darkened(0.08), 0.0))
	var focus: StyleBoxFlat = _make_cta_box(bg, 3.0)
	focus.border_color = Color("#3F6B48") if bg == ThemeHelper.COL_AMBER else ThemeHelper.COL_AMBER
	focus.set_border_width_all(3)
	next_btn.add_theme_stylebox_override("focus", focus)
	next_btn.add_theme_color_override("font_color", fg)
	next_btn.add_theme_color_override("font_hover_color", fg)
	next_btn.add_theme_color_override("font_pressed_color", fg)
	next_btn.add_theme_color_override("font_focus_color", fg)
	next_btn.add_theme_constant_override("h_separation", 7)
	next_btn.add_theme_constant_override("icon_max_width", 14)


func _apply_honey_cta_style() -> void:
	_apply_cta_colors(ThemeHelper.COL_AMBER, ThemeHelper.COL_INK)
	next_btn.custom_minimum_size = Vector2(96.0, 36.0)
	next_btn.icon = ICON_ARROW
	next_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _apply_canopy_cta_style() -> void:
	_apply_cta_colors(ThemeHelper.COL_CANOPY, Color("#FFFDF8"))
	next_btn.custom_minimum_size = Vector2(168.0, 36.0)
	next_btn.icon = ICON_LEAF
	next_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _start_typewriter(text: String) -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	body_label.text = text
	body_label.visible_ratio = 0.0
	_is_typing = true
	typing_state_changed.emit(true)

	var is_final: bool = str(_current_node.get("next", "")) == "END"
	var has_choices: bool = not (_current_node.get("choices", []) as Array).is_empty()
	if has_choices:
		next_btn.visible = false
	elif is_final:
		_apply_canopy_cta_style()
		next_btn.text = str(_current_node.get("cta_label", "Mulai Petualangan"))
		next_btn.visible = true
	else:
		_apply_honey_cta_style()
		next_btn.text = "Lanjut"
		next_btn.visible = true

	var duration: float = clampf(float(text.length()) * 0.02, 0.25, 1.9)
	_type_tween = create_tween()
	_type_tween.tween_property(body_label, "visible_ratio", 1.0, duration)
	_type_tween.finished.connect(func() -> void: _finish_typing(false))


func _finish_typing(instant: bool) -> void:
	_is_typing = false
	typing_state_changed.emit(false)
	body_label.visible_ratio = 1.0

	var choices: Array = _current_node.get("choices", [])
	if not choices.is_empty():
		next_btn.visible = false
		_render_choices(choices, instant)
		return

	next_btn.visible = true
	if str(_current_node.get("next", "")) == "END":
		_apply_canopy_cta_style()
		next_btn.text = str(_current_node.get("cta_label", "Mulai Petualangan"))
	else:
		_apply_honey_cta_style()
		next_btn.text = "Lanjut"

	if auto_mode and not instant:
		_schedule_auto_advance()


func _schedule_auto_advance() -> void:
	if _auto_tween and _auto_tween.is_valid():
		_auto_tween.kill()
	_auto_tween = create_tween()
	_auto_tween.tween_interval(2.1)
	_auto_tween.tween_callback(func() -> void:
		if auto_mode and not _is_typing and not input_locked:
			_show_node(str(_current_node.get("next", "END")), false)
	)


func _make_choice_box(hovered: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#E2F0DA") if hovered else Color("#FFFDF8")
	sb.border_color = ThemeHelper.COL_CANOPY_DEEP if hovered else ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	sb.shadow_color = Color(0.29, 0.212, 0.157, 0.18 if hovered else 0.13)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


func _make_badge_box(hovered: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = ThemeHelper.COL_CANOPY_DEEP if hovered else Color("#F3EAD5")
	sb.border_color = ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	return sb


func _render_choices(choices: Array, instant: bool) -> void:
	_clear_choices()
	choices_box.visible = true

	var style_default: StyleBoxFlat = _make_choice_box(false)
	var style_hover: StyleBoxFlat = _make_choice_box(true)
	var style_pressed: StyleBoxFlat = _make_choice_box(true)
	style_pressed.shadow_offset = Vector2.ZERO
	var badge_default: StyleBoxFlat = _make_badge_box(false)
	var badge_hover: StyleBoxFlat = _make_badge_box(true)

	for i in range(choices.size()):
		if not (choices[i] is Dictionary):
			continue
		var item: Dictionary = choices[i]
		var idx: int = _choice_targets.size()
		var key_char: String = str(item.get("key", CHOICE_KEYS[idx % CHOICE_KEYS.size()]))
		var label_text: String = str(item.get("label", "..."))
		_choice_targets.append(str(item.get("next", "END")))

		var btn: Button = Button.new()
		btn.name = "Choice_%s" % key_char
		btn.custom_minimum_size = Vector2(427.0, 43.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.clip_contents = false
		btn.text = ""
		btn.add_theme_stylebox_override("normal", style_default)
		btn.add_theme_stylebox_override("hover", style_hover)
		btn.add_theme_stylebox_override("focus", style_hover)
		btn.add_theme_stylebox_override("pressed", style_pressed)

		var row: HBoxContainer = HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10.0
		row.offset_right = -10.0
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		btn.add_child(row)

		var badge: PanelContainer = PanelContainer.new()
		badge.custom_minimum_size = Vector2(24.0, 24.0)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", badge_default)
		row.add_child(badge)

		var key_lbl: Label = Label.new()
		key_lbl.text = key_char
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_lbl.add_theme_font_override("font", FONT_FREDOKA_SEMI)
		key_lbl.add_theme_font_size_override("font_size", 11)
		key_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
		badge.add_child(key_lbl)

		var text_lbl: Label = Label.new()
		text_lbl.text = label_text
		text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_lbl.add_theme_font_override("font", FONT_JAKARTA_SEMI)
		text_lbl.add_theme_font_size_override("font_size", 12)
		text_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
		row.add_child(text_lbl)

		var chev: TextureRect = TextureRect.new()
		chev.custom_minimum_size = Vector2(16.0, 16.0)
		chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chev.texture = ICON_CHOICE
		chev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chev)

		var set_hi: Callable = func(active: bool) -> void:
			badge.add_theme_stylebox_override("panel", badge_hover if active else badge_default)
			key_lbl.add_theme_color_override("font_color", Color("#FFFDF8") if active else ThemeHelper.COL_INK)

		btn.mouse_entered.connect(func() -> void: set_hi.call(true))
		btn.mouse_exited.connect(func() -> void:
			if not btn.has_focus():
				set_hi.call(false)
		)
		btn.focus_entered.connect(func() -> void: set_hi.call(true))
		btn.focus_exited.connect(func() -> void: set_hi.call(false))
		btn.pressed.connect(func() -> void: _on_choice_pressed(idx))

		choices_box.add_child(btn)
		_choice_rows.append({ "btn": btn, "set_hi": set_hi })

		if not instant:
			btn.modulate.a = 0.0
			var tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_interval(float(idx) * 0.07)
			tw.tween_property(btn, "modulate:a", 1.0, 0.2)

	# Highlight first option lightly on instant render / keyboard focus parity with Figma Choice A
	if not _choice_rows.is_empty():
		var first_btn: Button = _choice_rows[0]["btn"] as Button
		if instant:
			first_btn.add_theme_stylebox_override("normal", style_hover)
			(_choice_rows[0]["set_hi"] as Callable).call(true)


func _on_choice_pressed(idx: int) -> void:
	if input_locked or idx < 0 or idx >= _choice_targets.size():
		return
	AudioManager.play_sfx("sfx_btn_click")
	_show_node(_choice_targets[idx], false)


func _clear_choices() -> void:
	choices_box.visible = false
	_choice_targets.clear()
	_choice_rows.clear()
	for child in choices_box.get_children():
		child.queue_free()


func _on_dialog_panel_input(event: InputEvent) -> void:
	if input_locked or not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if choices_box.visible and not _is_typing:
			return
		_on_next_pressed()


func _on_next_pressed() -> void:
	if input_locked:
		return
	if _is_typing:
		AudioManager.play_sfx("sfx_btn_click")
		if _type_tween and _type_tween.is_valid():
			_type_tween.kill()
		_finish_typing(false)
		return
	if not (_current_node.get("choices", []) as Array).is_empty():
		return
	AudioManager.play_sfx("sfx_btn_click")
	_show_node(str(_current_node.get("next", "END")), false)
