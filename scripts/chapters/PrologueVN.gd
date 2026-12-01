extends Control

const ICON_VOL_ON := preload("res://assets/visual/ui/icons/ic_volume_on.svg")
const ICON_VOL_MUTED := preload("res://assets/visual/ui/icons/ic_volume_muted.svg")
const STYLE_DANGER := preload("res://assets/themes/panel_danger.tres")
const STYLE_CREAM := preload("res://assets/themes/panel_cream.tres")

@onready var background: TextureRect = $Background
@onready var skip_btn: Button = $TopBar/Row/SkipBtn
@onready var mute_btn: Button = $TopBar/Row/MuteBtn
@onready var portrait: TextureRect = $StageRow/CharacterPortrait
@onready var overlay_card: PanelContainer = $StageRow/OverlayCard
@onready var overlay_badge: Label = $StageRow/OverlayCard/VBox/OverlayBadge
@onready var overlay_icon: TextureRect = $StageRow/OverlayCard/VBox/OverlayIcon
@onready var overlay_title: Label = $StageRow/OverlayCard/VBox/OverlayTitle
@onready var overlay_desc: Label = $StageRow/OverlayCard/VBox/OverlayDesc
@onready var dialogue_box: MarginContainer = $DialogueBox

var _current_bg: String = ""


func _ready() -> void:
	skip_btn.pressed.connect(_finish_prologue)
	mute_btn.pressed.connect(_on_mute_pressed)
	GameState.mute_changed.connect(_sync_mute)
	_sync_mute(GameState.is_muted)

	dialogue_box.node_entered.connect(_on_node_entered)
	dialogue_box.dialogue_finished.connect(_finish_prologue)

	AudioManager.play_bgm("bgm_intro_story")

	var data: Variant = GameState.load_json("res://data/prologue_dialogue.json")
	if data is Dictionary:
		dialogue_box.start_dialogue(data)
	else:
		_finish_prologue()


func _on_node_entered(_node_id: String, node_data: Dictionary) -> void:
	var bg_name := str(node_data.get("bg", "bg_room"))
	if bg_name != _current_bg:
		_current_bg = bg_name
		background.texture = ThemeHelper.load_visual("res://assets/visual/backgrounds/%s.svg" % bg_name)

	var char_name := str(node_data.get("character", "rani"))
	var expr := str(node_data.get("expression", "happy"))
	var tex := ThemeHelper.load_visual("res://assets/visual/characters/%s_%s.svg" % [char_name, expr])
	if tex == null:
		tex = ThemeHelper.load_visual("res://assets/visual/characters/%s_happy.svg" % char_name)
	portrait.texture = tex
	_bounce_portrait()

	_update_overlay(str(node_data.get("overlay", "")))


func _bounce_portrait() -> void:
	portrait.pivot_offset = portrait.size * Vector2(0.5, 1.0)
	portrait.scale = Vector2(0.95, 0.95)
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(portrait, "scale", Vector2.ONE, 0.22)


func _update_overlay(overlay_type: String) -> void:
	if overlay_type.is_empty():
		overlay_card.visible = false
		return

	overlay_card.visible = true
	if overlay_type == "news_fire":
		overlay_card.add_theme_stylebox_override("panel", STYLE_DANGER)
		overlay_badge.text = "BERITA TERKINI"
		overlay_badge.add_theme_color_override("font_color", ThemeHelper.DANGER)
		overlay_icon.texture = ThemeHelper.load_visual("res://assets/visual/flora_fauna/harimau_sumatra.svg")
		overlay_title.text = "Kebakaran Hutan Meluas"
		overlay_desc.text = "Habitat satwa langka & cadangan air terancam di musim kemarau."
	elif overlay_type == "app_card":
		overlay_card.add_theme_stylebox_override("panel", STYLE_CREAM)
		overlay_badge.text = "APLIKASI EDUKASI"
		overlay_badge.add_theme_color_override("font_color", ThemeHelper.FOREST_MID)
		overlay_icon.texture = ThemeHelper.load_visual("res://assets/visual/ui/app_icon.svg")
		overlay_title.text = "RimbaKu"
		overlay_desc.text = "Belajar Fungsi Hutan, Satwa Langka, Kuis, & Aksi Nyata."


func _finish_prologue() -> void:
	GameState.prologue_done = true
	SceneRouter.reset_to_hub()


func _on_mute_pressed() -> void:
	GameState.toggle_mute()
	AudioManager.play_sfx("sfx_toggle_mute")


func _sync_mute(muted: bool) -> void:
	mute_btn.text = "Suara: Mati" if muted else "Suara: Hidup"
	mute_btn.icon = ICON_VOL_MUTED if muted else ICON_VOL_ON
