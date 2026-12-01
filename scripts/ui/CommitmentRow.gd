@tool
extends PanelContainer

signal commitment_toggled(index: int, checked: bool)

const STYLE_PALE := preload("res://assets/themes/panel_pale.tres")
const STYLE_SUCCESS := preload("res://assets/themes/panel_success.tres")

@export var commitment_index: int = 0

@export var commitment_text: String = "Menghemat penggunaan kertas & tisu dalam kegiatan sehari-hari":
	set(v):
		commitment_text = v
		if is_node_ready():
			check_box.text = v

@onready var check_box: CheckBox = $Check


func _ready() -> void:
	check_box.text = commitment_text
	if not Engine.is_editor_hint():
		check_box.toggled.connect(_on_toggled)


func set_checked_silent(checked: bool) -> void:
	check_box.set_pressed_no_signal(checked)
	_apply_style(checked)


func _on_toggled(pressed: bool) -> void:
	_apply_style(pressed)
	commitment_toggled.emit(commitment_index, pressed)


func _apply_style(checked: bool) -> void:
	add_theme_stylebox_override("panel", STYLE_SUCCESS if checked else STYLE_PALE)
