extends Control

const ICON_VOL_ON := preload("res://assets/visual/ui/icons/ic_volume_on.svg")
const ICON_VOL_MUTED := preload("res://assets/visual/ui/icons/ic_volume_muted.svg")

@onready var icon_rect: TextureRect = $Center/HeroBox/Icon
@onready var title_label: Label = $Center/HeroBox/TitleCard/VBox/TitleLabel
@onready var start_btn: Button = $Center/HeroBox/StartBtn
@onready var skip_to_hub_btn: Button = $Center/HeroBox/SkipToHubBtn
@onready var mute_btn: Button = $TopRight/MuteBtn


func _ready() -> void:
	ThemeHelper.style_heading(title_label, 48, ThemeHelper.COL_INK)
	start_btn.pressed.connect(_on_start_pressed)
	skip_to_hub_btn.pressed.connect(_on_skip_to_hub_pressed)
	mute_btn.pressed.connect(_on_mute_pressed)
	GameState.mute_changed.connect(_sync_mute)
	_sync_mute(GameState.is_muted)

	AudioManager.play_bgm("bgm_splash_theme")

	icon_rect.scale = Vector2(0.84, 0.84)
	icon_rect.pivot_offset = icon_rect.custom_minimum_size * 0.5
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(icon_rect, "scale", Vector2.ONE, 0.42)


func _on_start_pressed() -> void:
	AudioManager.play_sfx("sfx_start_press")
	SceneRouter.go_to("res://scenes/chapters/PrologueVN.tscn")


func _on_skip_to_hub_pressed() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	GameState.prologue_done = true
	SceneRouter.reset_to_hub()


func _on_mute_pressed() -> void:
	GameState.toggle_mute()
	AudioManager.play_sfx("sfx_toggle_mute")


func _sync_mute(muted: bool) -> void:
	mute_btn.text = "Suara: Mati" if muted else "Suara: Hidup"
	mute_btn.icon = ICON_VOL_MUTED if muted else ICON_VOL_ON
