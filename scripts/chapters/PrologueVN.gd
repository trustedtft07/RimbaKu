extends Control

const ICON_VOL_ON := preload("res://assets/visual/ui/icons/ic_volume_on.svg")
const ICON_VOL_MUTED := preload("res://assets/visual/ui/icons/ic_volume_muted.svg")
const STYLE_DANGER := preload("res://assets/themes/panel_danger.tres")
const STYLE_CREAM := preload("res://assets/themes/panel_cream.tres")
const HISTORY_ROW_SCENE := preload("res://scenes/vn/HistoryRow.tscn")

@onready var background: TextureRect = $Background
@onready var log_btn: Button = $TopBar/Row/LogBtn
@onready var auto_btn: Button = $TopBar/Row/AutoBtn
@onready var skip_btn: Button = $TopBar/Row/SkipBtn
@onready var mute_btn: Button = $TopBar/Row/MuteBtn
@onready var portrait: AnimatedSheetRect = $StageRow/CharacterPortrait
@onready var overlay_card: Panel = $StageRow/OverlayCard
@onready var overlay_badge: Label = $StageRow/OverlayCard/VBox/OverlayBadge
@onready var overlay_icon: TextureRect = $StageRow/OverlayCard/VBox/OverlayIcon
@onready var overlay_title: Label = $StageRow/OverlayCard/VBox/OverlayTitle
@onready var overlay_desc: Label = $StageRow/OverlayCard/VBox/OverlayDesc
@onready var dialogue_box: Control = $DialogueBox
@onready var history_modal: ColorRect = $HistoryModal
@onready var history_close_btn: Button = $HistoryModal/Center/Card/VBox/Header/CloseBtn
@onready var history_list: VBoxContainer = $HistoryModal/Center/Card/VBox/Scroll/HistoryList

var _current_bg: String = ""


func _ready() -> void:
	log_btn.pressed.connect(_open_history_modal)
	auto_btn.pressed.connect(_toggle_auto)
	skip_btn.pressed.connect(_finish_prologue)
	mute_btn.pressed.connect(_on_mute_pressed)
	history_close_btn.pressed.connect(func() -> void: history_modal.visible = false)
	history_modal.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			history_modal.visible = false
	)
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


func _open_history_modal() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	for c in history_list.get_children():
		c.queue_free()
	for entry in dialogue_box.history:
		var row := HISTORY_ROW_SCENE.instantiate()
		(row.get_node("VBox/SpeakerLabel") as Label).text = String(entry.get("speaker", "Narasi"))
		(row.get_node("VBox/TextLabel") as Label).text = String(entry.get("text", ""))
		history_list.add_child(row)
	history_modal.visible = true


func _toggle_auto() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	var next_state := not bool(dialogue_box.auto_mode)
	dialogue_box.set_auto_mode(next_state)
	auto_btn.text = "Auto: Aktif" if next_state else "Auto"
	auto_btn.theme_type_variation = &"ForestButton" if next_state else &"SecondaryButton"


func _on_node_entered(_node_id: String, node_data: Dictionary) -> void:
	var bg_name := str(node_data.get("bg", "bg_room"))
	if bg_name != _current_bg:
		_current_bg = bg_name
		background.texture = ThemeHelper.load_visual("res://assets/visual/backgrounds/%s.png" % bg_name)

	var char_name := str(node_data.get("character", "rani"))
	var expr := str(node_data.get("expression", "happy"))
	var sheet_tex := ThemeHelper.load_character_sheet("%s_%s" % [char_name, expr])
	if sheet_tex == null:
		sheet_tex = ThemeHelper.load_character_sheet("%s_happy" % char_name)
	if sheet_tex != null:
		portrait.set_sheet(sheet_tex, 4)
		portrait.playing = true
	else:
		portrait.set_static_texture(ThemeHelper.load_visual("res://assets/visual/characters/%s_%s.svg" % [char_name, expr]))
	_bounce_portrait()

	_update_overlay(str(node_data.get("overlay", "")))


func _bounce_portrait() -> void:
	portrait.pivot_offset = portrait.custom_minimum_size * Vector2(0.5, 1.0)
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
		overlay_badge.add_theme_color_override("font_color", ThemeHelper.COL_CORAL)
		overlay_icon.custom_minimum_size = Vector2(180.0, 112.0)
		overlay_icon.texture = ThemeHelper.load_visual("res://assets/visual/ui/prop_berita.png")
		overlay_title.text = "Kebakaran Hutan Meluas"
		overlay_desc.text = "Habitat satwa langka & cadangan air terancam di musim kemarau."
	elif overlay_type == "app_card":
		overlay_card.add_theme_stylebox_override("panel", STYLE_CREAM)
		overlay_badge.text = "APLIKASI EDUKASI"
		overlay_badge.add_theme_color_override("font_color", ThemeHelper.COL_CANOPY_DEEP)
		overlay_icon.custom_minimum_size = Vector2(110.0, 110.0)
		overlay_icon.texture = ThemeHelper.load_visual("res://assets/visual/ui/app_icon.svg")
		overlay_title.text = "RimbaKu"
		overlay_desc.text = "Belajar Fungsi Hutan, Satwa Langka, Kuis, & Suaka Rimba."


func _finish_prologue() -> void:
	GameState.prologue_done = true
	SceneRouter.reset_to_hub()


func _on_mute_pressed() -> void:
	GameState.toggle_mute()
	AudioManager.play_sfx("sfx_toggle_mute")


func _sync_mute(muted: bool) -> void:
	mute_btn.text = "Suara: Mati" if muted else "Suara: Hidup"
	mute_btn.icon = ICON_VOL_MUTED if muted else ICON_VOL_ON
