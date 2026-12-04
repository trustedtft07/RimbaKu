@tool
extends Panel

signal fact_requested(func_id: String)

@export var func_id: String = "karbon"

@export var title: String = "Penyerap Karbon (CO2)":
	set(v):
		title = v
		if is_node_ready():
			title_label.text = v

@export_multiline var short_desc: String = "Menyerap gas polusi karbon dioksida dan melepaskan oksigen bersih bagi makhluk hidup.":
	set(v):
		short_desc = v
		if is_node_ready():
			desc_label.text = v

@export var icon_texture: Texture2D:
	set(v):
		icon_texture = v
		if is_node_ready() and v != null:
			icon_rect.texture = v

@export var accent_color: Color = Color("#2D6A4F"):
	set(v):
		accent_color = v
		if is_node_ready():
			accent_bar.color = v

@onready var accent_bar: ColorRect = $VBox/AccentBar
@onready var icon_rect: TextureRect = $VBox/IconRect
@onready var title_label: Label = $VBox/TitleLabel
@onready var desc_label: Label = $VBox/DescLabel
@onready var fact_btn: Button = $VBox/FactBtn


func _ready() -> void:
	ThemeHelper.style_heading(title_label, 20, ThemeHelper.COL_INK)
	accent_bar.color = accent_color
	title_label.text = title
	desc_label.text = short_desc
	if icon_texture != null:
		icon_rect.texture = icon_texture
	if not Engine.is_editor_hint():
		fact_btn.pressed.connect(func() -> void: fact_requested.emit(func_id))
