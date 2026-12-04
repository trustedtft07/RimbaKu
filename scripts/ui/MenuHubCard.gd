@tool
extends Panel

signal opened(target_scene: String)

@export var title: String = "Kenali Hutan":
	set(v):
		title = v
		if is_node_ready():
			title_label.text = v

@export var subtitle: String = "Fungsi & 4 lapisan hutan tropis":
	set(v):
		subtitle = v
		if is_node_ready():
			subtitle_label.text = v

@export var progress_text: String = "Fungsi 0/3 | Lapisan 0/4":
	set(v):
		progress_text = v
		if is_node_ready():
			progress_label.text = v

@export var icon_texture: Texture2D:
	set(v):
		icon_texture = v
		if is_node_ready() and v != null:
			icon_rect.texture = v

@export var accent_color: Color = Color("#2D6A4F"):
	set(v):
		accent_color = v
		if is_node_ready():
			progress_label.add_theme_color_override("font_color", v)

@export_file("*.tscn") var target_scene: String = ""

@onready var icon_rect: TextureRect = $VBox/TopRow/IconWrap/IconRect
@onready var title_label: Label = $VBox/TopRow/TextCol/TitleLabel
@onready var subtitle_label: Label = $VBox/TopRow/TextCol/SubtitleLabel
@onready var progress_label: Label = $VBox/BottomRow/ProgressLabel
@onready var open_btn: Button = $VBox/BottomRow/OpenBtn


func _ready() -> void:
	ThemeHelper.style_heading(title_label, 20, ThemeHelper.COL_INK)
	title_label.text = title
	subtitle_label.text = subtitle
	progress_label.text = progress_text
	progress_label.add_theme_color_override("font_color", accent_color)
	if icon_texture != null:
		icon_rect.texture = icon_texture
	if not Engine.is_editor_hint():
		open_btn.pressed.connect(func() -> void: opened.emit(target_scene))
