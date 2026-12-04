extends Control

signal node_entered(node_id: String, node_data: Dictionary)
signal dialogue_finished

@onready var choices_box: Control = $VBox/ChoicesBox
@onready var speaker_tag: Panel = $VBox/SpeakerTag
@onready var speaker_label: Label = $VBox/SpeakerTag/SpeakerLabel
@onready var body_label: RichTextLabel = $VBox/DialogPanel/Row/BodyLabel
@onready var next_btn: Button = $VBox/DialogPanel/Row/NextBtn

var history: Array[Dictionary] = []
var auto_mode: bool = false

var _nodes: Dictionary = {}
var _current_node: Dictionary = {}
var _choice_targets: Array[String] = []
var _type_tween: Tween
var _auto_tween: Tween
var _is_typing: bool = false


func _ready() -> void:
	next_btn.pressed.connect(_on_next_pressed)
	var btns := choices_box.get_children()
	for i in range(btns.size()):
		var idx := i
		(btns[i] as Button).pressed.connect(func() -> void: _on_choice_pressed(idx))


func set_auto_mode(enabled: bool) -> void:
	auto_mode = enabled
	if _auto_tween and _auto_tween.is_valid():
		_auto_tween.kill()
	if auto_mode and not _is_typing and _current_node.get("choices", []).is_empty():
		_schedule_auto_advance()


func start_dialogue(dialogue_data: Dictionary) -> void:
	_nodes = dialogue_data.get("nodes", {})
	history.clear()
	var start_id := str(dialogue_data.get("start_node", ""))
	if start_id.is_empty() or not _nodes.has(start_id):
		dialogue_finished.emit()
		return
	visible = true
	_show_node(start_id)


func _show_node(node_id: String) -> void:
	if _auto_tween and _auto_tween.is_valid():
		_auto_tween.kill()
	if node_id == "END" or not _nodes.has(node_id):
		dialogue_finished.emit()
		return

	_current_node = _nodes[node_id]
	node_entered.emit(node_id, _current_node)

	var speaker := str(_current_node.get("speaker", ""))
	var line_text := str(_current_node.get("text", ""))
	speaker_tag.visible = not speaker.is_empty()
	speaker_label.text = speaker
	history.append({ "speaker": speaker, "text": line_text })

	var sfx := str(_current_node.get("sfx", ""))
	if not sfx.is_empty():
		AudioManager.play_sfx(sfx)

	_clear_choices()
	_start_typewriter(line_text)


func _start_typewriter(text: String) -> void:
	if _type_tween:
		_type_tween.kill()
	body_label.text = text
	body_label.visible_ratio = 0.0
	_is_typing = true
	next_btn.visible = true
	next_btn.text = "Cepat"

	var duration := clampf(float(text.length()) * 0.022, 0.25, 2.0)
	_type_tween = create_tween()
	_type_tween.tween_property(body_label, "visible_ratio", 1.0, duration)
	_type_tween.finished.connect(_finish_typing)


func _finish_typing() -> void:
	_is_typing = false
	body_label.visible_ratio = 1.0
	var choices: Array = _current_node.get("choices", [])
	if not choices.is_empty():
		next_btn.visible = false
		_render_choices(choices)
		return

	next_btn.visible = true
	next_btn.text = "Mulai" if str(_current_node.get("next", "")) == "END" else "Lanjut"
	if auto_mode:
		_schedule_auto_advance()


func _schedule_auto_advance() -> void:
	if _auto_tween and _auto_tween.is_valid():
		_auto_tween.kill()
	_auto_tween = create_tween()
	_auto_tween.tween_interval(1.9)
	_auto_tween.tween_callback(func() -> void:
		if auto_mode and not _is_typing:
			_show_node(str(_current_node.get("next", "END")))
	)


func _render_choices(choices: Array) -> void:
	choices_box.visible = true
	_choice_targets.clear()
	var btns := choices_box.get_children()
	for i in range(btns.size()):
		var btn := btns[i] as Button
		if i < choices.size() and choices[i] is Dictionary:
			var item: Dictionary = choices[i]
			btn.text = str(item.get("label", "..."))
			btn.visible = true
			_choice_targets.append(str(item.get("next", "END")))
		else:
			btn.visible = false


func _on_choice_pressed(idx: int) -> void:
	if idx < 0 or idx >= _choice_targets.size():
		return
	AudioManager.play_sfx("sfx_btn_click")
	_show_node(_choice_targets[idx])


func _clear_choices() -> void:
	choices_box.visible = false
	_choice_targets.clear()
	for child in choices_box.get_children():
		(child as Button).visible = false


func _on_next_pressed() -> void:
	if _is_typing:
		if _type_tween:
			_type_tween.kill()
		_finish_typing()
		return
	AudioManager.play_sfx("sfx_btn_click")
	_show_node(str(_current_node.get("next", "END")))
