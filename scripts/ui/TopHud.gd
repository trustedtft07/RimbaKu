extends Control

const ICON_VOL_ON := preload("res://assets/visual/ui/icons/ic_volume_on.svg")
const ICON_VOL_MUTED := preload("res://assets/visual/ui/icons/ic_volume_muted.svg")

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
	mute_btn.pressed.connect(_on_mute_pressed)
	GameState.mute_changed.connect(_sync_mute_label)
	_sync_mute_label(GameState.is_muted)


func set_title(text: String) -> void:
	screen_title = text
	if title_label:
		title_label.text = text


func _on_home_pressed() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	SceneRouter.reset_to_hub()


func _on_back_pressed() -> void:
	AudioManager.play_sfx("sfx_back")
	SceneRouter.go_back()


func _on_mute_pressed() -> void:
	GameState.toggle_mute()
	AudioManager.play_sfx("sfx_toggle_mute")


func _sync_mute_label(muted: bool) -> void:
	mute_btn.text = "Suara: Mati" if muted else "Suara: Hidup"
	mute_btn.icon = ICON_VOL_MUTED if muted else ICON_VOL_ON
