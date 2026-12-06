extends Control

@export var screen_title: String = "RimbaKu"
@export var show_navigation: bool = true

@onready var home_btn: Button = $Row/HomeBtn
@onready var back_btn: Button = $Row/BackBtn
@onready var title_label: Label = $Row/TitlePill/TitleLabel
@onready var mute_btn: Button = $Row/MuteBtn


func _ready() -> void:
	ThemeHelper.style_heading(title_label, 18, ThemeHelper.COL_INK)
	set_title(screen_title)
	home_btn.visible = show_navigation
	back_btn.visible = show_navigation

	home_btn.pressed.connect(_on_home_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	AudioManager.bind_mute_button(mute_btn)


func set_title(text: String) -> void:
	screen_title = text
	if title_label:
		title_label.text = text


func _on_home_pressed() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	SceneRouter.reset_to_hub()


func _on_back_pressed() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	SceneRouter.go_back()
