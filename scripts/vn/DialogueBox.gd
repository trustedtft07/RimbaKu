extends MarginContainer

signal node_entered(node_id: String, node_data: Dictionary)
signal dialogue_finished

@onready var choices_box: VBoxContainer = $VBox/ChoicesBox
@onready var speaker_tag: PanelContainer = $VBox/SpeakerTag
@onready var speaker_label: Label = $VBox/SpeakerTag/SpeakerLabel
@onready var body_label: RichTextLabel = $VBox/DialogPanel/Row/BodyLabel
@onready var next_btn: Button = $VBox/DialogPanel/Row/NextBtn

var _nodes: Dictionary = {}
var _current_node: Dictionary = {}
var _type_tween: Tween
var _is_typing: bool = false


func _ready() -> void:
	next_btn.pressed.connect(_on_next_pressed)


func start_dialogue(dialogue_data: Dictionary) -> void:
	_nodes = dialogue_data.get("nodes", {})
	var start_id := str(dialogue_data.get("start_node", ""))
	if start_id.is_empty() or not _nodes.has(start_id):
		dialogue_finished.emit()
		return
	visible = true
	_show_node(start_id)


func _show_node(node_id: String) -> void:
	if node_id == "END" or not _nodes.has(node_id):
		dialogue_finished.emit()
		return

	_current_node = _nodes[node_id]
	node_entered.emit(node_id, _current_node)

	var speaker := str(_current_node.get("speaker", ""))
	speaker_tag.visible = not speaker.is_empty()
	speaker_label.text = speaker

	var sfx := str(_current_node.get("sfx", ""))
	if not sfx.is_empty():
		AudioManager.play_sfx(sfx)

	_clear_choices()
	_start_typewriter(str(_current_node.get("text", "")))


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
	else:
		next_btn.visible = true
		next_btn.text = "Mulai" if str(_current_node.get("next", "")) == "END" else "Lanjut"


func _render_choices(choices: Array) -> void:
	choices_box.visible = true
	for item in choices:
		if not (item is Dictionary):
			continue
		var choice_btn := Button.new()
		choice_btn.custom_minimum_size = Vector2(460, 44)
		choice_btn.theme_type_variation = &"SecondaryButton"
		choice_btn.text = str(item.get("label", "..."))
		var target := str(item.get("next", "END"))
		choice_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_btn_click")
			_show_node(target)
		)
		choices_box.add_child(choice_btn)


func _clear_choices() -> void:
	choices_box.visible = false
	for child in choices_box.get_children():
		child.queue_free()


func _on_next_pressed() -> void:
	if _is_typing:
		if _type_tween:
			_type_tween.kill()
		_finish_typing()
		return
	AudioManager.play_sfx("sfx_btn_click")
	_show_node(str(_current_node.get("next", "END")))
