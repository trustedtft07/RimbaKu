@tool
extends Panel

signal flip_started(specimen_id: String, to_back: bool)
signal flipped(specimen_id: String, is_back: bool)
signal audio_requested(vo_id: String)

@export var specimen_id: String = "harimau"

@export var specimen_name: String = "Harimau Sumatra":
	set(v):
		specimen_name = v
		if is_node_ready():
			name_label.text = v
			back_title.text = v

@export var scientific_name: String = "Panthera tigris sumatrae":
	set(v):
		scientific_name = v
		if is_node_ready():
			sci_label.text = v

@export var region: String = "Pulau Sumatra":
	set(v):
		region = v
		if is_node_ready():
			region_label.text = v

@export var status_text: String = "Kritis (CR)":
	set(v):
		status_text = v
		if is_node_ready():
			status_label.text = v

@export var status_color: Color = Color("#A64438"):
	set(v):
		status_color = v
		if is_node_ready():
			status_label.add_theme_color_override("font_color", v)

@export var specimen_texture: Texture2D:
	set(v):
		specimen_texture = v
		if is_node_ready() and specimen_sheet == null and v != null:
			specimen_pic.set_static_texture(v)

@export var specimen_sheet: Texture2D:
	set(v):
		specimen_sheet = v
		if is_node_ready():
			if v != null:
				specimen_pic.playing = true
				specimen_pic.set_sheet(v, 4)
			elif specimen_texture != null:
				specimen_pic.set_static_texture(specimen_texture)

@export_multiline var habitat: String = "Hutan Pegunungan Bukit Barisan, Sumatra"
@export_multiline var fact: String = "Satu-satunya subspesies harimau Indonesia yang masih bertahan."
@export_multiline var threat: String = "Penyempitan dataran rendah dan perburuan liar."
@export var audio_label: String = "Dengar Suara":
	set(v):
		audio_label = v
		if is_node_ready():
			listen_label.text = v
@export var vo_id: String = "":
	set(v):
		vo_id = v
		if is_node_ready():
			listen_btn.visible = not v.is_empty()

@onready var front_box: Control = $RootBox/FrontBox
@onready var status_label: Label = $RootBox/FrontBox/StatusLabel
@onready var specimen_pic: AnimatedSheetRect = $RootBox/FrontBox/SpecimenPic
@onready var name_label: Label = $RootBox/FrontBox/NameLabel
@onready var sci_label: Label = $RootBox/FrontBox/SciLabel
@onready var region_label: Label = $RootBox/FrontBox/RegionLabel
@onready var flip_open_btn: Button = $RootBox/FrontBox/FlipOpenBtn

@onready var back_box: Control = $RootBox/BackBox
@onready var back_title: Label = $RootBox/BackBox/BackTitle
@onready var detail_label: RichTextLabel = $RootBox/BackBox/DetailLabel
@onready var listen_btn: Button = $RootBox/BackBox/ListenBtn
@onready var listen_label: Label = $RootBox/BackBox/ListenBtn/Content/TextLabel
@onready var flip_close_btn: Button = $RootBox/BackBox/FlipCloseBtn


func _ready() -> void:
	ThemeHelper.style_heading(name_label, 18, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(back_title, 17, ThemeHelper.COL_INK)
	_sync_display()
	if not Engine.is_editor_hint():
		flip_open_btn.pressed.connect(func() -> void: animate_flip(true))
		flip_close_btn.pressed.connect(func() -> void: animate_flip(false))
		listen_btn.pressed.connect(func() -> void:
			if not vo_id.is_empty():
				audio_requested.emit(vo_id)
		)


func _sync_display() -> void:
	status_label.text = status_text
	status_label.add_theme_color_override("font_color", status_color)
	if specimen_sheet != null:
		specimen_pic.playing = true
		specimen_pic.set_sheet(specimen_sheet, 4)
	elif specimen_texture != null:
		specimen_pic.set_static_texture(specimen_texture)
	name_label.text = specimen_name
	back_title.text = specimen_name
	sci_label.text = scientific_name
	region_label.text = region
	detail_label.text = "[b]Habitat:[/b]\n%s\n\n[b]Fakta Unik:[/b]\n%s\n\n[b]Ancaman:[/b]\n%s" % [habitat, fact, threat]
	listen_label.text = audio_label
	listen_btn.visible = not vo_id.is_empty()


func set_flipped_instant(show_back: bool) -> void:
	front_box.visible = not show_back
	back_box.visible = show_back


func animate_flip(to_back: bool) -> void:
	flip_started.emit(specimen_id, to_back)
	pivot_offset = size * 0.5
	var tween := create_tween()
	tween.tween_property(self, "scale:x", 0.02, 0.14)
	tween.tween_callback(func() -> void:
		set_flipped_instant(to_back)
		flipped.emit(specimen_id, to_back)
	)
	tween.tween_property(self, "scale:x", 1.0, 0.14)
