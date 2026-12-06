extends Control

const FONT_FREDOKA_SEMI := preload("res://assets/fonts/fredoka_semibold.tres")
const FONT_JAKARTA_MED := preload("res://assets/fonts/jakarta_medium.tres")
const ICON_ARROW := preload("res://assets/visual/ui/icons/ic_arrow_right.svg")
const STAGE_TREE_INDEX := {
	"seedling": 1,
	"planting": 2,
	"watering": 3,
	"growing": 4,
	"grown": 5,
	"celebrate": 5,
}

@onready var checklist_view: Control = $Layout/MainMargin/ChecklistView
@onready var panel_title: Label = $Layout/MainMargin/ChecklistView/LeftPanel/VBox/PanelTitle
@onready var checklist_container: Control = $Layout/MainMargin/ChecklistView/LeftPanel/VBox/ChecklistContainer
@onready var stage_label: Label = $Layout/MainMargin/ChecklistView/RightPanel/VBox/StagePill/StageLabel
@onready var tree_sprite: TextureRect = $Layout/MainMargin/ChecklistView/RightPanel/VBox/TreeSprite
@onready var complete_btn: Button = $Layout/MainMargin/ChecklistView/RightPanel/VBox/CompleteBtn

@onready var ending_view: Control = $Layout/MainMargin/EndingView
@onready var banner_card: Panel = $Layout/MainMargin/EndingView/BannerCard
@onready var banner_title: Label = $Layout/MainMargin/EndingView/BannerCard/VBox/BannerTitle
@onready var stage_chars: Control = $Layout/MainMargin/EndingView/StageCharacters
@onready var char_bagas: AnimatedSheetRect = $Layout/MainMargin/EndingView/StageCharacters/Bagas
@onready var char_rani: AnimatedSheetRect = $Layout/MainMargin/EndingView/StageCharacters/Rani
@onready var char_sari: AnimatedSheetRect = $Layout/MainMargin/EndingView/StageCharacters/Sari
@onready var char_dimas: AnimatedSheetRect = $Layout/MainMargin/EndingView/StageCharacters/Dimas
@onready var growing_tree: TextureRect = $Layout/MainMargin/EndingView/StageCharacters/GrowingTree
@onready var ending_card: Panel = $Layout/MainMargin/EndingView/EndingDialogCard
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
var _ending_dim: ColorRect = null
var _speaker_tag: PanelContainer = null
var _speaker_label: Label = null
var _step_pill: PanelContainer = null
var _step_label: Label = null
var _type_tween: Tween
var _is_typing: bool = false
var _actors: Dictionary = {}
var _base_rects: Dictionary = {}


func _ready() -> void:
	ThemeHelper.style_heading(panel_title, 24, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(banner_title, 24, ThemeHelper.COL_INK)
	_setup_ending_stage()

	AudioManager.play_bgm("bgm_main")

	complete_btn.pressed.connect(_start_ending_cutscene)
	next_beat_btn.pressed.connect(_on_next_beat_pressed)
	credits_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		credits_modal.open_modal()
	)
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

	var loaded: Variant = GameState.load_json("res://data/actions.json")
	if loaded is Dictionary:
		_growth_stages = loaded.get("growth_stages", [])
		_ending_scenes = loaded.get("ending_scenes", [])

	_sync_tree_stage(false)


func _unhandled_key_input(event: InputEvent) -> void:
	if not ending_view.visible or credits_modal.visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if next_beat_btn.visible and (key_event.keycode == KEY_SPACE or key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		_on_next_beat_pressed()


func preview_ending_beat(idx: int, instant: bool = true) -> void:
	checklist_view.visible = false
	ending_view.visible = true
	_ending_idx = clampi(idx, 0, maxi(0, _ending_scenes.size() - 1))
	_show_ending_beat(_ending_idx, instant)


func _setup_ending_stage() -> void:
	var top_hud: Control = get_node_or_null("Layout/TopHud") as Control
	if top_hud != null:
		top_hud.z_index = 5

	# Match Figma App - Penutup / Epilog ordering: Bagas, Rani, Tree, Sari, Dimas with half-body sheets.
	_actors = {
		"bagas": char_bagas,
		"rani": char_rani,
		"sari": char_sari,
		"dimas": char_dimas,
	}
	_base_rects = {
		"bagas": Rect2(88.0, 178.0, 224.0, 274.0),
		"rani": Rect2(272.0, 178.0, 224.0, 274.0),
		"sari": Rect2(648.0, 178.0, 224.0, 274.0),
		"dimas": Rect2(832.0, 178.0, 224.0, 274.0),
	}
	stage_chars.offset_top = 86.0
	stage_chars.offset_bottom = -84.0
	growing_tree.position = Vector2(466.0, 198.0)
	growing_tree.size = Vector2(212.0, 222.0)

	for char_id in _actors.keys():
		var actor: AnimatedSheetRect = _actors[char_id] as AnimatedSheetRect
		var sheet: Texture2D = ThemeHelper.load_character_half_sheet("%s_happy" % char_id)
		if sheet != null:
			actor.set_sheet(sheet, 4)
			actor.playing = true
		var rect: Rect2 = _base_rects[char_id] as Rect2
		actor.position = rect.position
		actor.size = rect.size
		actor.pivot_offset = rect.size * Vector2(0.5, 1.0)

	_ending_dim = ColorRect.new()
	_ending_dim.name = "EndingDim"
	_ending_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_dim.offset_left = -80.0
	_ending_dim.offset_top = -180.0
	_ending_dim.offset_right = 80.0
	_ending_dim.offset_bottom = 120.0
	_ending_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_dim.color = Color(0.239, 0.18, 0.141, 0.0)
	stage_chars.add_child(_ending_dim)

	ending_card.offset_left = 40.0
	ending_card.offset_right = -40.0
	ending_card.offset_top = -108.0
	ending_card.offset_bottom = -6.0
	ending_text.add_theme_font_override("font", FONT_JAKARTA_MED)
	ending_text.add_theme_font_size_override("font_size", 16)
	ending_text.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	ending_text.offset_top = 8.0

	_speaker_tag = PanelContainer.new()
	_speaker_tag.name = "SpeakerTag"
	_speaker_tag.custom_minimum_size = Vector2(72.0, 36.0)
	_speaker_tag.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_speaker_tag.offset_left = 68.0
	_speaker_tag.offset_top = -126.0
	_speaker_tag.offset_right = 152.0
	_speaker_tag.offset_bottom = -90.0
	_speaker_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_view.add_child(_speaker_tag)

	_speaker_label = Label.new()
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speaker_label.add_theme_font_override("font", FONT_FREDOKA_SEMI)
	_speaker_label.add_theme_font_size_override("font_size", 16)
	_speaker_label.add_theme_color_override("font_color", Color("#FFFDF8"))
	_speaker_tag.add_child(_speaker_label)

	_step_pill = PanelContainer.new()
	_step_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_step_pill.offset_left = -126.0
	_step_pill.offset_top = -122.0
	_step_pill.offset_right = -68.0
	_step_pill.offset_bottom = -96.0
	_step_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var step_sb: StyleBoxFlat = StyleBoxFlat.new()
	step_sb.bg_color = ThemeHelper.COL_PAPER_CREAM
	step_sb.border_color = ThemeHelper.COL_INK
	step_sb.set_border_width_all(2)
	step_sb.set_corner_radius_all(999)
	step_sb.content_margin_left = 10.0
	step_sb.content_margin_right = 10.0
	_step_pill.add_theme_stylebox_override("panel", step_sb)
	ending_view.add_child(_step_pill)

	_step_label = Label.new()
	_step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_step_label.add_theme_font_override("font", FONT_FREDOKA_SEMI)
	_step_label.add_theme_font_size_override("font_size", 11)
	_step_label.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	_step_pill.add_child(_step_label)

	ThemeHelper.style_button(next_beat_btn, ThemeHelper.COL_AMBER, ThemeHelper.COL_INK, ThemeHelper.COL_INK, 12, 16.0, 0.0, 2, 3.0)
	next_beat_btn.add_theme_font_override("font", FONT_FREDOKA_SEMI)
	next_beat_btn.add_theme_font_size_override("font_size", 13)
	next_beat_btn.icon = ICON_ARROW
	next_beat_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_beat_btn.add_theme_constant_override("icon_max_width", 14)
	next_beat_btn.add_theme_constant_override("h_separation", 6)
	next_beat_btn.offset_left = -112.0
	next_beat_btn.offset_top = -18.0
	next_beat_btn.offset_bottom = 18.0

	ThemeHelper.style_button(replay_scene_btn, ThemeHelper.COL_AMBER, ThemeHelper.COL_INK, ThemeHelper.COL_INK, 12, 14.0, 0.0, 2, 3.0)


func _on_commitment_toggled(index: int, checked: bool) -> void:
	GameState.set_commitment(index, checked)
	AudioManager.play_sfx("sfx_btn_click")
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
	else:
		complete_btn.text = "Centang %d Komitmen Lagi" % (5 - count)


func _start_ending_cutscene() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	GameState.actions_completed = true
	checklist_view.visible = false
	ending_view.visible = true
	_ending_idx = 0
	_show_ending_beat(0, false)


func _show_ending_beat(idx: int, instant: bool) -> void:
	if idx < 0 or idx >= _ending_scenes.size():
		return
	var beat: Dictionary = _ending_scenes[idx]
	var speaker: String = str(beat.get("speaker", "Rani"))
	var speaker_id: String = str(beat.get("speaker_id", speaker.to_lower()))
	var stage: String = str(beat.get("stage", "planting"))
	var is_final: bool = stage == "celebrate" or idx == _ending_scenes.size() - 1

	_step_label.text = "%d / %d" % [idx + 1, _ending_scenes.size()]
	_step_pill.visible = not is_final
	_speaker_tag.visible = not speaker.is_empty()
	_speaker_label.text = speaker
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = ThemeHelper.speaker_color(speaker_id)
	sb.border_color = ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.shadow_color = Color(0.29, 0.212, 0.157, 0.15)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0.0, 2.0)
	_speaker_tag.add_theme_stylebox_override("panel", sb)
	_speaker_tag.reset_size()

	var tree_num: int = int(STAGE_TREE_INDEX.get(stage, 2))
	growing_tree.texture = ThemeHelper.load_visual("res://assets/visual/ui/tree_stage_%d.svg" % tree_num)
	if not instant:
		growing_tree.pivot_offset = growing_tree.size * Vector2(0.5, 1.0)
		growing_tree.scale = Vector2(0.84, 0.84)
		var tree_tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tree_tw.tween_property(growing_tree, "scale", Vector2.ONE, 0.42)

	# Keep all character sprites solid; sandwich _ending_dim below the active speaker.
	for id_key in _actors.keys():
		var actor: AnimatedSheetRect = _actors[id_key] as AnimatedSheetRect
		var base_r: Rect2 = _base_rects[id_key] as Rect2
		var is_active: bool = (not is_final) and id_key == speaker_id
		actor.size = base_r.size * (1.06 if is_active else 1.0)
		actor.position = Vector2(
			base_r.position.x - (actor.size.x - base_r.size.x) * 0.5,
			base_r.position.y - (actor.size.y - base_r.size.y)
		)
		actor.pivot_offset = actor.size * Vector2(0.5, 1.0)
		actor.scale = Vector2.ONE
		stage_chars.move_child(actor, 0)

	stage_chars.move_child(growing_tree, 0)
	stage_chars.move_child(_ending_dim, stage_chars.get_child_count() - 1)
	if is_final:
		_ending_dim.color.a = 0.0
		if not instant:
			var delay: float = 0.0
			for id_key in ["bagas", "rani", "sari", "dimas"]:
				var a: AnimatedSheetRect = _actors[id_key] as AnimatedSheetRect
				var hop_tw: Tween = create_tween()
				hop_tw.tween_interval(delay)
				hop_tw.tween_callback(func() -> void: a.play_hop(8.0, 0.28))
				delay += 0.07
	else:
		_ending_dim.color.a = 0.16
		if _actors.has(speaker_id):
			var active_actor: AnimatedSheetRect = _actors[speaker_id] as AnimatedSheetRect
			stage_chars.move_child(active_actor, stage_chars.get_child_count() - 1)
			if not instant:
				active_actor.play_hop(7.0, 0.26)

	banner_card.visible = is_final
	next_beat_btn.visible = not is_final
	end_actions.visible = is_final
	ending_text.offset_right = -472.0 if is_final else -136.0

	var line: String = str(beat.get("text", ""))
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	ending_text.text = line
	if instant:
		ending_text.visible_ratio = 1.0
		_is_typing = false
	else:
		ending_text.visible_ratio = 0.0
		_is_typing = true
		var dur: float = clampf(float(line.length()) * 0.018, 0.25, 1.6)
		_type_tween = create_tween()
		_type_tween.tween_property(ending_text, "visible_ratio", 1.0, dur)
		_type_tween.finished.connect(func() -> void: _is_typing = false)


func _on_next_beat_pressed() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	if _is_typing:
		if _type_tween and _type_tween.is_valid():
			_type_tween.kill()
		ending_text.visible_ratio = 1.0
		_is_typing = false
		return
	_ending_idx += 1
	if _ending_idx < _ending_scenes.size():
		_show_ending_beat(_ending_idx, false)
