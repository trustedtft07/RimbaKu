extends Control

@onready var checklist_view: Control = $Layout/MainMargin/ChecklistView
@onready var panel_title: Label = $Layout/MainMargin/ChecklistView/LeftPanel/VBox/PanelTitle
@onready var checklist_container: Control = $Layout/MainMargin/ChecklistView/LeftPanel/VBox/ChecklistContainer
@onready var stage_label: Label = $Layout/MainMargin/ChecklistView/RightPanel/VBox/StagePill/StageLabel
@onready var tree_sprite: TextureRect = $Layout/MainMargin/ChecklistView/RightPanel/VBox/TreeSprite
@onready var complete_btn: Button = $Layout/MainMargin/ChecklistView/RightPanel/VBox/CompleteBtn

@onready var ending_view: Control = $Layout/MainMargin/EndingView
@onready var banner_card: Panel = $Layout/MainMargin/EndingView/BannerCard
@onready var banner_title: Label = $Layout/MainMargin/EndingView/BannerCard/VBox/BannerTitle
@onready var growing_tree: TextureRect = $Layout/MainMargin/EndingView/StageCharacters/GrowingTree
@onready var ending_text: Label = $Layout/MainMargin/EndingView/EndingDialogCard/Row/EndingText
@onready var next_beat_btn: Button = $Layout/MainMargin/EndingView/EndingDialogCard/Row/NextBeatBtn
@onready var end_actions: Control = $Layout/MainMargin/EndingView/EndingDialogCard/Row/EndActions
@onready var credits_btn: Button = $Layout/MainMargin/EndingView/EndingDialogCard/Row/EndActions/CreditsBtn
@onready var replay_scene_btn: Button = $Layout/MainMargin/EndingView/EndingDialogCard/Row/EndActions/ReplaySceneBtn
@onready var home_btn: Button = $Layout/MainMargin/EndingView/EndingDialogCard/Row/EndActions/HomeBtn
@onready var credits_modal: ColorRect = $CreditsModal

var _growth_stages: Array = []
var _ending_scenes: Array = []
var _ending_idx: int = 0


func _ready() -> void:
	ThemeHelper.style_heading(panel_title, 24, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(banner_title, 24, ThemeHelper.COL_INK)

	complete_btn.pressed.connect(_start_ending_cutscene)
	next_beat_btn.pressed.connect(_advance_ending)
	credits_btn.pressed.connect(func() -> void: credits_modal.open_modal())
	replay_scene_btn.pressed.connect(_start_ending_cutscene)
	home_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		SceneRouter.reset_to_hub()
	)

	var rows := checklist_container.get_children()
	for i in range(rows.size()):
		var row := rows[i]
		if row.has_signal("commitment_toggled"):
			row.set_checked_silent(GameState.checked_commitments[i])
			row.commitment_toggled.connect(_on_commitment_toggled)

	AudioManager.play_bgm("bgm_aksi")
	AudioManager.play_ambience("")

	var loaded: Variant = GameState.load_json("res://data/actions.json")
	if loaded is Dictionary:
		_growth_stages = loaded.get("growth_stages", [])
		_ending_scenes = loaded.get("ending_scenes", [])

	_sync_tree_stage(false)


func _on_commitment_toggled(index: int, checked: bool) -> void:
	GameState.set_commitment(index, checked)
	if checked:
		AudioManager.play_sfx("sfx_check_draw")
		AudioManager.play_sfx("sfx_sprout_grow")
	else:
		AudioManager.play_sfx("sfx_uncheck")
	_sync_tree_stage(checked)


func _sync_tree_stage(animate: bool) -> void:
	var count := GameState.get_checked_count()
	var stage_name := "Biji Pohon Tertanam"
	if count >= 0 and count < _growth_stages.size():
		stage_name = str(_growth_stages[count])
	stage_label.text = "Tahap %d / 5: %s" % [count, stage_name]
	tree_sprite.texture = ThemeHelper.load_visual("res://assets/visual/ui/tree_stage_%d.svg" % count)

	if animate:
		tree_sprite.pivot_offset = tree_sprite.custom_minimum_size * Vector2(0.5, 1.0)
		tree_sprite.scale = Vector2(0.82, 0.82)
		var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.tween_property(tree_sprite, "scale", Vector2.ONE, 0.32)

	complete_btn.disabled = count < 5
	if count >= 5:
		complete_btn.text = "Selesaikan Komitmen & Tanam Bersama!"
		AudioManager.play_sfx("sfx_action_complete")
	else:
		complete_btn.text = "Centang %d Komitmen Lagi" % (5 - count)


func _start_ending_cutscene() -> void:
	GameState.actions_completed = true
	checklist_view.visible = false
	ending_view.visible = true
	_ending_idx = 0
	AudioManager.play_bgm("bgm_ending_theme")
	AudioManager.play_ambience("amb_ending_birds")
	_show_ending_beat(0)


func _show_ending_beat(idx: int) -> void:
	if idx < 0 or idx >= _ending_scenes.size():
		return
	var beat: Dictionary = _ending_scenes[idx]
	ending_text.text = str(beat.get("text", ""))
	AudioManager.play_sfx(str(beat.get("sfx", "sfx_btn_click")))

	var stage := str(beat.get("stage", "planting"))
	if stage == "planting":
		banner_card.visible = false
		growing_tree.texture = ThemeHelper.load_visual("res://assets/visual/ui/tree_stage_2.svg")
		next_beat_btn.visible = true
		end_actions.visible = false
	elif stage == "grown":
		banner_card.visible = false
		growing_tree.texture = ThemeHelper.load_visual("res://assets/visual/ui/tree_stage_5.svg")
		growing_tree.pivot_offset = growing_tree.custom_minimum_size * Vector2(0.5, 1.0)
		growing_tree.scale = Vector2(0.7, 0.7)
		var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.tween_property(growing_tree, "scale", Vector2.ONE, 0.5)
		next_beat_btn.visible = true
		end_actions.visible = false
	else:
		banner_card.visible = true
		growing_tree.texture = ThemeHelper.load_visual("res://assets/visual/ui/tree_stage_5.svg")
		next_beat_btn.visible = false
		end_actions.visible = true


func _advance_ending() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	_ending_idx += 1
	if _ending_idx < _ending_scenes.size():
		_show_ending_beat(_ending_idx)
