extends Control

const HISTORY_ROW_SCENE := preload("res://scenes/vn/HistoryRow.tscn")
const FONT_FREDOKA_SEMI := preload("res://assets/fonts/fredoka_semibold.tres")
const FONT_JAKARTA_MED := preload("res://assets/fonts/jakarta_medium.tres")
const ICON_WARN := preload("res://assets/visual/ui/icons/ic_berita.svg")
const ICON_KILAU := preload("res://assets/visual/ui/icons/ic_kilau.svg")
const ICON_LEAF := preload("res://assets/visual/ui/icons/ic_leaf.svg")
const ICON_KOLEKSI := preload("res://assets/visual/ui/icons/ic_koleksi.svg")
const LEAF_TEXTURES: Array[Texture2D] = [
	preload("res://assets/visual/ui/leaf_transition/leaf_light.svg"),
	preload("res://assets/visual/ui/leaf_transition/leaf_mid.svg"),
	preload("res://assets/visual/ui/leaf_transition/leaf_gold.svg"),
]

# Coordinates match Figma 1920x1080 storyboards scaled by 2/3 to Godot 1280x720.
const WALK_STEPS: Array[Vector2] = [
	Vector2(280.0, 485.0),
	Vector2(325.0, 471.0),
	Vector2(372.0, 459.0),
	Vector2(421.0, 451.0),
	Vector2(472.0, 445.0),
]
const WALK_START_POS := Vector2(180.0, 214.0)
const WALK_END_POS := Vector2(508.0, 167.0)
const WALK_SIZE := Vector2(197.0, 295.0)
const OVERLAY_X: float = 760.0
const OVERLAY_W: float = 427.0

@onready var stage_shake: Control = $StageShake
@onready var background: TextureRect = $StageShake/Background
@onready var background_fade: TextureRect = $StageShake/BackgroundFade
@onready var leaf_layer: Control = $StageShake/LeafLayer
@onready var walk_layer: Control = $StageShake/WalkLayer
@onready var back_cast_layer: Control = $StageShake/BackCastLayer
@onready var dim_layer: ColorRect = $StageShake/DimLayer
@onready var front_cast_layer: Control = $StageShake/FrontCastLayer
@onready var alert_flash: ColorRect = $StageShake/AlertFlash
@onready var overlay_host: Control = $StageShake/OverlayHost

@onready var chapter_title: Label = $TopBar/ChapterPill/Row/TitleLabel
@onready var progress_dots: HBoxContainer = $TopBar/ChapterPill/Row/ProgressDots
@onready var counter_label: Label = $TopBar/ChapterPill/Row/CounterLabel
@onready var log_btn: Button = $TopBar/Controls/LogBtn
@onready var auto_btn: Button = $TopBar/Controls/AutoBtn
@onready var skip_btn: Button = $TopBar/Controls/SkipBtn
@onready var mute_btn: Button = $TopBar/Controls/MuteBtn

@onready var dialogue_box: Control = $DialogueBox
@onready var history_modal: ColorRect = $HistoryModal
@onready var history_card: Panel = $HistoryModal/Center/Card
@onready var history_close_btn: Button = $HistoryModal/Center/Card/VBox/Header/CloseBtn
@onready var history_list: VBoxContainer = $HistoryModal/Center/Card/VBox/Scroll/HistoryList

var _total_steps: int = 12
var _current_bg: String = ""
var _current_overlay: String = ""
var _instant_transition: bool = false
var _is_typing: bool = false
var _talk_time: float = 0.0
var _leaf_time: float = 0.0

var _cast_nodes: Dictionary = {}
var _slot_tweens: Dictionary = {}
var _anim_tweens: Dictionary = {}
var _active_actor: AnimatedSheetRect = null
var _walk_actor: AnimatedSheetRect = null
var _walk_dots: Array[Panel] = []
var _leaf_items: Array[Dictionary] = []

var _bg_tween: Tween
var _dim_tween: Tween
var _shake_tween: Tween
var _flash_tween: Tween
var _walk_tween: Tween
var _overlay_tween: Tween


func _ready() -> void:
	_style_top_pill(log_btn, false)
	_style_top_pill(auto_btn, false)
	_style_top_pill(skip_btn, false)
	_style_top_pill(mute_btn, false)
	AudioManager.bind_mute_button(mute_btn)
	AudioManager.play_bgm("bgm_main")
	_setup_ambient_leaves()
	_setup_walk_layer()

	log_btn.pressed.connect(_open_history_modal)
	auto_btn.pressed.connect(_toggle_auto)
	skip_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_finish_prologue()
	)
	history_close_btn.pressed.connect(_close_history_modal)
	history_modal.gui_input.connect(_on_history_backdrop_input)

	dialogue_box.node_entered.connect(_on_node_entered)
	dialogue_box.typing_state_changed.connect(_on_typing_state_changed)
	dialogue_box.dialogue_finished.connect(_finish_prologue)

	var data: Variant = GameState.load_json("res://data/prologue_dialogue.json")
	if data is Dictionary:
		_total_steps = maxi(1, int(data.get("total_steps", 12)))
		chapter_title.text = str(data.get("title", "Prolog Cerita"))
		dialogue_box.start_dialogue(data)
	else:
		_finish_prologue()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_ESCAPE and history_modal.visible:
		get_viewport().set_input_as_handled()
		_close_history_modal()
	elif key_event.keycode == KEY_H:
		get_viewport().set_input_as_handled()
		if history_modal.visible:
			_close_history_modal()
		else:
			_open_history_modal()


func _process(delta: float) -> void:
	if leaf_layer.visible:
		_leaf_time += delta
		for item in _leaf_items:
			var node: TextureRect = item["node"] as TextureRect
			var base_pos: Vector2 = item["base"] as Vector2
			var phase: float = float(item["phase"])
			var speed: float = float(item["speed"])
			var rot_base: float = float(item["rot"])
			node.position.x = base_pos.x + sin(_leaf_time * speed + phase) * 14.0
			node.position.y = base_pos.y + cos(_leaf_time * speed * 0.72 + phase) * 8.0
			node.rotation_degrees = rot_base + sin(_leaf_time * speed * 0.9 + phase) * 9.0

	if _is_typing and _active_actor != null and is_instance_valid(_active_actor):
		_talk_time += delta * 14.0
		_active_actor.position.y = -absf(sin(_talk_time)) * 3.0


func jump_to_node(node_id: String, instant: bool = false) -> void:
	_instant_transition = instant
	dialogue_box.jump_to_node(node_id, instant)
	_instant_transition = false


func _style_top_pill(btn: Button, active: bool) -> void:
	var bg: Color = ThemeHelper.COL_CANOPY if active else ThemeHelper.COL_PAPER_CREAM
	var fg: Color = Color("#FFFDF8") if active else ThemeHelper.COL_INK
	btn.add_theme_stylebox_override("normal", _make_pill_box(bg, 2.0))
	btn.add_theme_stylebox_override("hover", _make_pill_box(bg.lightened(0.05) if active else Color("#F3EAD5"), 2.0))
	btn.add_theme_stylebox_override("pressed", _make_pill_box(bg.darkened(0.08), 0.0))
	var focus: StyleBoxFlat = _make_pill_box(bg, 2.0)
	focus.border_color = ThemeHelper.COL_AMBER
	focus.set_border_width_all(3)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_constant_override("h_separation", 6)
	btn.add_theme_constant_override("icon_max_width", 14)


func _make_pill_box(bg: Color, shadow_y: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	if shadow_y > 0.0:
		sb.shadow_color = Color(0.29, 0.212, 0.157, 0.14)
		sb.shadow_size = 0
		sb.shadow_offset = Vector2(0.0, shadow_y)
	return sb


func _update_progress_dots(step: int) -> void:
	for child in progress_dots.get_children():
		child.queue_free()

	for i in range(1, _total_steps + 1):
		var dot: Panel = Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.set_corner_radius_all(999)
		if i == step:
			dot.custom_minimum_size = Vector2(16.0, 6.0)
			sb.bg_color = ThemeHelper.COL_CANOPY
			sb.border_color = ThemeHelper.COL_INK
			sb.set_border_width_all(1)
		elif i < step:
			dot.custom_minimum_size = Vector2(6.0, 6.0)
			sb.bg_color = Color("#A9C88B")
		else:
			dot.custom_minimum_size = Vector2(6.0, 6.0)
			sb.bg_color = Color("#DFD1B8")
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", sb)
		progress_dots.add_child(dot)

	counter_label.text = "%d / %d" % [clampi(step, 1, _total_steps), _total_steps]


func _setup_ambient_leaves() -> void:
	var presets: Array[Dictionary] = [
		{ "tex": 0, "pos": Vector2(280.0, 118.0), "size": 28.0, "rot": -18.0, "speed": 1.15, "phase": 0.4, "alpha": 0.78 },
		{ "tex": 2, "pos": Vector2(650.0, 96.0), "size": 24.0, "rot": 22.0, "speed": 0.95, "phase": 1.9, "alpha": 0.74 },
		{ "tex": 1, "pos": Vector2(972.0, 134.0), "size": 28.0, "rot": 15.0, "speed": 1.25, "phase": 3.4, "alpha": 0.76 },
	]
	for p in presets:
		var leaf: TextureRect = TextureRect.new()
		var sz: float = float(p["size"])
		leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		leaf.texture = LEAF_TEXTURES[int(p["tex"])]
		leaf.custom_minimum_size = Vector2(sz, sz)
		leaf.size = Vector2(sz, sz)
		leaf.pivot_offset = Vector2(sz * 0.5, sz * 0.5)
		leaf.position = p["pos"] as Vector2
		leaf.rotation_degrees = float(p["rot"])
		leaf.modulate.a = float(p["alpha"])
		leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		leaf_layer.add_child(leaf)
		_leaf_items.append({
			"node": leaf,
			"base": p["pos"] as Vector2,
			"rot": float(p["rot"]),
			"speed": float(p["speed"]),
			"phase": float(p["phase"]),
		})


func _setup_walk_layer() -> void:
	for i in range(WALK_STEPS.size()):
		var dot: Panel = Panel.new()
		dot.size = Vector2(11.0, 7.0)
		dot.position = WALK_STEPS[i]
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.541, 0.376, 0.231, 0.16 + float(i) * 0.06)
		sb.set_corner_radius_all(999)
		dot.add_theme_stylebox_override("panel", sb)
		walk_layer.add_child(dot)
		_walk_dots.append(dot)

	_walk_actor = AnimatedSheetRect.new()
	_walk_actor.name = "RaniWalk"
	_walk_actor.size = WALK_SIZE
	_walk_actor.position = WALK_END_POS
	_walk_actor.randomize_phase = false
	_walk_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_walk_actor.frame_durations = PackedFloat32Array([0.16, 0.16, 0.16, 0.16])
	var walk_tex: Texture2D = ThemeHelper.load_visual("res://assets/visual/spritesheets/rani_walk_full_sheet.png")
	if walk_tex != null:
		_walk_actor.set_sheet(walk_tex, 4)
	walk_layer.add_child(_walk_actor)


func _on_typing_state_changed(is_typing: bool) -> void:
	_is_typing = is_typing
	if not is_typing:
		_talk_time = 0.0
		if _active_actor != null and is_instance_valid(_active_actor):
			_active_actor.position.y = 0.0


func _on_node_entered(_node_id: String, node_data: Dictionary) -> void:
	var step: int = int(node_data.get("step", 1))
	_update_progress_dots(step)

	var bg_name: String = str(node_data.get("bg", "bg_room"))
	_apply_background(bg_name)

	leaf_layer.visible = bool(node_data.get("leaves", false))
	_apply_dim(float(node_data.get("dim", 0.0)))

	if bool(node_data.get("alert_flash", false)) and not _instant_transition:
		_play_alert_flash()

	var layout_name: String = str(node_data.get("layout", "solo"))
	if layout_name == "walk":
		_clear_cast()
		_play_walk_sequence()
	else:
		walk_layer.visible = false
		if _walk_tween and _walk_tween.is_valid():
			_walk_tween.kill()
		var cast_list: Array = node_data.get("cast", [])
		_render_cast(layout_name, cast_list, str(node_data.get("anim", "none")))

	var has_choices: bool = not (node_data.get("choices", []) as Array).is_empty()
	_update_overlay(str(node_data.get("overlay", "")), has_choices)


func _apply_background(bg_name: String) -> void:
	if bg_name == _current_bg:
		return
	var next_tex: Texture2D = ThemeHelper.load_visual("res://assets/visual/backgrounds/%s.png" % bg_name)
	if next_tex == null:
		return

	var had_prev: bool = not _current_bg.is_empty() and background.texture != null
	_current_bg = bg_name
	if _bg_tween and _bg_tween.is_valid():
		_bg_tween.kill()

	if had_prev and not _instant_transition:
		background_fade.texture = background.texture
		background_fade.modulate.a = 1.0
		background_fade.visible = true
		background.texture = next_tex
		_bg_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_bg_tween.tween_property(background_fade, "modulate:a", 0.0, 0.36)
		_bg_tween.tween_callback(func() -> void: background_fade.visible = false)
	else:
		background_fade.visible = false
		background.texture = next_tex


func _apply_dim(target_alpha: float) -> void:
	if _dim_tween and _dim_tween.is_valid():
		_dim_tween.kill()
	if _instant_transition:
		dim_layer.color.a = target_alpha
		return
	_dim_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_dim_tween.tween_property(dim_layer, "color:a", target_alpha, 0.24)


func _play_alert_flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	alert_flash.color.a = 0.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(alert_flash, "color:a", 0.16, 0.08)
	_flash_tween.tween_property(alert_flash, "color:a", 0.0, 0.28)


func _play_screen_shake(strength: float = 7.0) -> void:
	if _instant_transition:
		stage_shake.position = Vector2.ZERO
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	stage_shake.position = Vector2.ZERO
	_shake_tween = create_tween()
	_shake_tween.tween_property(stage_shake, "position", Vector2(-strength, 2.0), 0.05)
	_shake_tween.tween_property(stage_shake, "position", Vector2(strength, -2.0), 0.05)
	_shake_tween.tween_property(stage_shake, "position", Vector2(-strength * 0.55, 1.0), 0.05)
	_shake_tween.tween_property(stage_shake, "position", Vector2(strength * 0.35, 0.0), 0.04)
	_shake_tween.tween_property(stage_shake, "position", Vector2.ZERO, 0.05)


func _play_walk_sequence() -> void:
	walk_layer.visible = true
	if _walk_tween and _walk_tween.is_valid():
		_walk_tween.kill()

	if _instant_transition:
		_walk_actor.position = WALK_END_POS
		_walk_actor.rotation_degrees = 0.0
		_walk_actor.scale = Vector2.ONE
		var happy_full: Texture2D = ThemeHelper.load_character_sheet("rani_happy")
		if happy_full != null:
			_walk_actor.set_sheet(happy_full, 4)
			_walk_actor.frame_durations = PackedFloat32Array([0.85, 0.36, 0.78, 0.16])
		for dot in _walk_dots:
			dot.modulate.a = 1.0
		return

	var walk_tex: Texture2D = ThemeHelper.load_visual("res://assets/visual/spritesheets/rani_walk_full_sheet.png")
	if walk_tex != null:
		_walk_actor.set_sheet(walk_tex, 4)
		_walk_actor.frame_durations = PackedFloat32Array([0.14, 0.14, 0.14, 0.14])
		_walk_actor.playing = true

	_walk_actor.position = WALK_START_POS
	_walk_actor.pivot_offset = WALK_SIZE * Vector2(0.5, 1.0)
	for dot in _walk_dots:
		dot.modulate.a = 0.0

	_walk_tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_walk_tween.tween_property(_walk_actor, "position", Vector2(292.0, 194.0), 0.42)
	_walk_tween.parallel().tween_property(_walk_dots[0], "modulate:a", 1.0, 0.18).set_delay(0.12)
	_walk_tween.parallel().tween_property(_walk_dots[1], "modulate:a", 1.0, 0.18).set_delay(0.28)
	_walk_tween.tween_property(_walk_actor, "position", Vector2(404.0, 175.0), 0.42)
	_walk_tween.parallel().tween_property(_walk_dots[2], "modulate:a", 1.0, 0.18).set_delay(0.08)
	_walk_tween.parallel().tween_property(_walk_dots[3], "modulate:a", 1.0, 0.18).set_delay(0.26)
	_walk_tween.tween_property(_walk_actor, "position", WALK_END_POS, 0.44)
	_walk_tween.parallel().tween_property(_walk_dots[4], "modulate:a", 1.0, 0.18).set_delay(0.1)
	_walk_tween.tween_callback(func() -> void:
		var happy_tex: Texture2D = ThemeHelper.load_character_sheet("rani_happy")
		if happy_tex != null and walk_layer.visible:
			_walk_actor.set_sheet(happy_tex, 4)
			_walk_actor.frame_durations = PackedFloat32Array([0.85, 0.36, 0.78, 0.16])
			_walk_actor.play_hop(6.0, 0.24)
	)


func _slot_rect(layout_name: String, slot: String, active: bool) -> Rect2:
	match layout_name:
		"solo":
			return Rect2(160.0, 185.0, 349.0, 427.0)
		"solo_overlay":
			return Rect2(133.0, 188.0, 339.0, 414.0)
		"duo":
			if slot == "left":
				return Rect2(144.0, 185.0, 344.0, 420.0) if active else Rect2(144.0, 200.0, 331.0, 404.0)
			return Rect2(779.0, 185.0, 344.0, 420.0) if active else Rect2(785.0, 200.0, 331.0, 404.0)
		"trio":
			if slot == "left":
				return Rect2(115.0, 211.0, 312.0, 381.0)
			if slot == "right":
				return Rect2(853.0, 211.0, 312.0, 381.0)
			return Rect2(471.0, 185.0, 339.0, 414.0)
		"quartet":
			var centers := { "q1": 248.0, "q2": 509.0, "q3": 771.0, "q4": 1032.0 }
			var cx: float = float(centers.get(slot, 640.0))
			if active:
				return Rect2(cx - 150.5, 235.0, 301.0, 368.0)
			return Rect2(cx - 141.5, 256.0, 283.0, 345.0)
		_:
			return Rect2(160.0, 185.0, 349.0, 427.0)


func _kill_dict_tween(dict: Dictionary, key: String) -> void:
	if dict.has(key):
		var tw: Tween = dict[key] as Tween
		if tw != null and tw.is_valid():
			tw.kill()
		dict.erase(key)


func _clear_cast() -> void:
	_active_actor = null
	for k in _slot_tweens.keys():
		_kill_dict_tween(_slot_tweens, str(k))
	for k in _anim_tweens.keys():
		_kill_dict_tween(_anim_tweens, str(k))
	for entry in _cast_nodes.values():
		var slot_node: Control = (entry as Dictionary).get("slot") as Control
		if slot_node != null and is_instance_valid(slot_node):
			slot_node.queue_free()
	_cast_nodes.clear()


func _render_cast(layout_name: String, cast_list: Array, anim_cue: String) -> void:
	_active_actor = null
	var needed: Dictionary = {}
	for entry in cast_list:
		if entry is Dictionary:
			needed[str(entry.get("id", "rani"))] = true

	for existing_id in _cast_nodes.keys():
		if not needed.has(existing_id):
			_kill_dict_tween(_slot_tweens, str(existing_id))
			_kill_dict_tween(_anim_tweens, str(existing_id))
			var old_slot: Control = (_cast_nodes[existing_id] as Dictionary).get("slot") as Control
			if old_slot != null and is_instance_valid(old_slot):
				old_slot.queue_free()
			_cast_nodes.erase(existing_id)

	var newly_created: Dictionary = {}
	var actor_list: Array[Dictionary] = []
	for entry in cast_list:
		if not (entry is Dictionary):
			continue
		var char_id: String = str(entry.get("id", "rani"))
		var expr: String = str(entry.get("expr", "happy"))
		var slot_name: String = str(entry.get("slot", "left"))
		var active: bool = bool(entry.get("active", false))
		var enter_mode: String = str(entry.get("enter", "none"))
		var rect: Rect2 = _slot_rect(layout_name, slot_name, active)

		var target_layer: Control = front_cast_layer if active else back_cast_layer
		var slot_node: Control = null
		var sprite: AnimatedSheetRect = null
		if _cast_nodes.has(char_id):
			var rec: Dictionary = _cast_nodes[char_id] as Dictionary
			slot_node = rec.get("slot") as Control
			sprite = rec.get("sprite") as AnimatedSheetRect
		if slot_node == null or not is_instance_valid(slot_node) or sprite == null or not is_instance_valid(sprite):
			slot_node = Control.new()
			slot_node.name = "Slot_%s" % char_id
			slot_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			target_layer.add_child(slot_node)

			sprite = AnimatedSheetRect.new()
			sprite.name = "Char_%s" % char_id
			sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
			sprite.randomize_phase = false
			sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_node.add_child(sprite)

			_cast_nodes[char_id] = { "slot": slot_node, "sprite": sprite }
			newly_created[char_id] = true
		elif slot_node.get_parent() != target_layer:
			slot_node.reparent(target_layer, false)

		# Keep listener opacity solid 1.0; DimLayer between back/front creates depth focus.
		sprite.modulate = Color.WHITE
		var expr_key: String = "%s_%s" % [char_id, expr]
		var sheet: Texture2D = ThemeHelper.load_character_half_sheet(expr_key)
		if sheet == null:
			sheet = ThemeHelper.load_character_half_sheet("%s_happy" % char_id)
		if sheet != null:
			if sprite.sheet_texture != sheet:
				sprite.set_sheet(sheet, 4)
			sprite.playing = true
		else:
			sprite.set_static_texture(ThemeHelper.load_character_visual(expr_key))

		_kill_dict_tween(_slot_tweens, char_id)
		_kill_dict_tween(_anim_tweens, char_id)
		slot_node.size = rect.size
		sprite.position = Vector2.ZERO
		sprite.pivot_offset = rect.size * Vector2(0.5, 1.0)
		sprite.rotation_degrees = 0.0
		sprite.scale = Vector2.ONE
		actor_list.append({ "id": char_id, "sprite": sprite })

		if _instant_transition:
			slot_node.position = rect.position
		elif newly_created.has(char_id) and enter_mode != "none":
			_animate_actor_enter(char_id, slot_node, sprite, rect.position, enter_mode)
		else:
			var move_tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			move_tw.tween_property(slot_node, "position", rect.position, 0.24)
			_slot_tweens[char_id] = move_tw

		if active:
			_active_actor = sprite

	if not _instant_transition:
		_play_stage_anim(anim_cue, actor_list)


func _animate_actor_enter(char_id: String, slot_node: Control, sprite: AnimatedSheetRect, target_pos: Vector2, enter_mode: String) -> void:
	var offset: Vector2 = Vector2.ZERO
	match enter_mode:
		"slide_left":
			offset = Vector2(-56.0, 0.0)
		"slide_right":
			offset = Vector2(56.0, 0.0)
		"slide_up":
			offset = Vector2(0.0, 42.0)
		"pop":
			slot_node.position = target_pos
			sprite.scale = Vector2(0.92, 0.92)
			var pop_tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			pop_tw.tween_property(sprite, "scale", Vector2.ONE, 0.26)
			_anim_tweens[char_id] = pop_tw
			return

	slot_node.position = target_pos + offset
	var tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(slot_node, "position", target_pos, 0.3)
	_slot_tweens[char_id] = tw


func _play_stage_anim(anim_cue: String, actors: Array[Dictionary]) -> void:
	match anim_cue:
		"screen_shake":
			_play_screen_shake(7.0)
			if _active_actor != null:
				_shake_actor(_active_actor, 6.0)
		"shake":
			if _active_actor != null:
				_shake_actor(_active_actor, 5.0)
		"wave_hop", "hop":
			if _active_actor != null:
				var h: float = 9.0 if anim_cue == "wave_hop" else 6.0
				_active_actor.play_hop(h, 0.28)
		"tilt":
			if _active_actor != null:
				var tw: Tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
				tw.tween_property(_active_actor, "rotation_degrees", -2.5, 0.18)
				tw.tween_property(_active_actor, "rotation_degrees", 0.0, 0.24)
		"group_celebrate":
			for i in range(actors.size()):
				var sprite: AnimatedSheetRect = actors[i]["sprite"] as AnimatedSheetRect
				var delay_tw: Tween = create_tween()
				delay_tw.tween_interval(float(i) * 0.06)
				delay_tw.tween_callback(func() -> void:
					if is_instance_valid(sprite):
						sprite.play_hop(7.0, 0.26)
				)


func _shake_actor(actor: AnimatedSheetRect, amp: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(actor, "position:x", -amp, 0.045)
	tw.tween_property(actor, "position:x", amp, 0.045)
	tw.tween_property(actor, "position:x", -amp * 0.5, 0.045)
	tw.tween_property(actor, "position:x", 0.0, 0.045)


func _update_overlay(overlay_type: String, has_choices: bool) -> void:
	if overlay_type == _current_overlay and overlay_host.get_child_count() > 0:
		return
	_current_overlay = overlay_type
	for child in overlay_host.get_children():
		child.queue_free()
	if overlay_type.is_empty():
		return

	var card: PanelContainer = null
	var target_y: float = 256.0
	var target_h: float = 138.0
	match overlay_type:
		"notif_alert":
			card = _build_horizontal_card(
				Color("#FCEBC2"), Color("#E4CFA0"), Color("#8F5A12"),
				"NOTIFIKASI MASUK", ICON_WARN,
				load("res://assets/visual/ui/prop_notifikasi.svg") as Texture2D,
				Vector2(80.0, 80.0), Color("#FBF6EA"), "framed", 7,
				"Peringatan Dini Cuaca",
				"Status siaga kebakaran hutan aktif di musim kemarau."
			)
			target_y = 256.0
			target_h = 138.0
		"news_fire":
			card = _build_horizontal_card(
				Color("#FCE9E6"), Color("#E9C6BE"), Color("#A64438"),
				"BERITA TERKINI", ICON_WARN,
				load("res://assets/visual/ui/prop_berita.svg") as Texture2D,
				Vector2(104.0, 83.0), Color.TRANSPARENT, "raw", 0,
				"Kebakaran Hutan Meluas",
				"Habitat satwa langka & cadangan air terancam di musim kemarau."
			)
			target_y = 241.0 if has_choices else 256.0
			target_h = 138.0
		"app_card":
			card = _build_horizontal_card(
				Color("#E2F0DA"), Color("#C7DFBD"), ThemeHelper.COL_CANOPY_DEEP,
				"APLIKASI EDUKASI", ICON_KILAU,
				load("res://assets/visual/ui/app_icon.svg") as Texture2D,
				Vector2(78.0, 78.0), Color.TRANSPARENT, "raw", 0,
				"RimbaKu",
				"Belajar fungsi hutan, satwa langka, kuis, & aksi nyata."
			)
			target_y = 256.0
			target_h = 136.0
		"layers_card":
			card = _build_horizontal_card(
				Color("#E2F0DA"), Color("#C7DFBD"), ThemeHelper.COL_CANOPY_DEEP,
				"STRUKTUR HUTAN", ICON_LEAF,
				load("res://assets/visual/backgrounds/bg_forest_layers.svg") as Texture2D,
				Vector2(97.0, 89.0), Color("#E5F2E4"), "clipped", 0,
				"4 Lapisan Hutan Tropis",
				"Emergent (>40m), Kanopi, Understory, dan Lantai Hutan."
			)
			target_y = 251.0
			target_h = 148.0
		"fauna_card":
			card = _build_fauna_card()
			target_y = 229.0
			target_h = 178.0

	if card == null:
		return
	card.custom_minimum_size = Vector2(OVERLAY_W, target_h)
	card.size = Vector2(OVERLAY_W, target_h)
	card.position = Vector2(OVERLAY_X, target_y)
	overlay_host.add_child(card)
	card.set_deferred("size", Vector2(OVERLAY_W, target_h))

	if not _instant_transition:
		if _overlay_tween and _overlay_tween.is_valid():
			_overlay_tween.kill()
		card.position.y = target_y + 12.0
		card.modulate.a = 0.0
		_overlay_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_overlay_tween.tween_property(card, "position:y", target_y, 0.28)
		_overlay_tween.parallel().tween_property(card, "modulate:a", 1.0, 0.2)


func _make_card_shell(header_bg: Color, divider_col: Color, badge_col: Color, badge_text: String, icon_tex: Texture2D) -> Dictionary:
	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#FFFDF8")
	sb.border_color = ThemeHelper.COL_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(15)
	sb.shadow_color = Color(0.29, 0.212, 0.157, 0.16)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0.0, 3.0)
	card.add_theme_stylebox_override("panel", sb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 0)
	card.add_child(vbox)

	var header: PanelContainer = PanelContainer.new()
	header.custom_minimum_size = Vector2(0.0, 30.0)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb: StyleBoxFlat = StyleBoxFlat.new()
	hsb.bg_color = header_bg
	hsb.corner_radius_top_left = 13
	hsb.corner_radius_top_right = 13
	hsb.content_margin_left = 12.0
	hsb.content_margin_right = 12.0
	header.add_theme_stylebox_override("panel", hsb)
	vbox.add_child(header)

	var hrow: HBoxContainer = HBoxContainer.new()
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_theme_constant_override("separation", 6)
	header.add_child(hrow)

	var ic: TextureRect = TextureRect.new()
	ic.custom_minimum_size = Vector2(14.0, 14.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.texture = icon_tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_child(ic)

	var badge: Label = Label.new()
	badge.text = badge_text
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_override("font", FONT_FREDOKA_SEMI)
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", badge_col)
	hrow.add_child(badge)

	var div: ColorRect = ColorRect.new()
	div.custom_minimum_size = Vector2(0.0, 2.0)
	div.color = divider_col
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(div)

	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_margin.add_theme_constant_override("margin_left", 12)
	body_margin.add_theme_constant_override("margin_right", 12)
	body_margin.add_theme_constant_override("margin_top", 12)
	body_margin.add_theme_constant_override("margin_bottom", 12)
	vbox.add_child(body_margin)

	return { "card": card, "body": body_margin }


func _build_horizontal_card(
	header_bg: Color,
	divider_col: Color,
	badge_col: Color,
	badge_text: String,
	icon_tex: Texture2D,
	thumb_tex: Texture2D,
	thumb_size: Vector2,
	thumb_bg: Color,
	thumb_mode: String,
	thumb_pad: int,
	title_text: String,
	desc_text: String
) -> PanelContainer:
	var shell: Dictionary = _make_card_shell(header_bg, divider_col, badge_col, badge_text, icon_tex)
	var card: PanelContainer = shell["card"] as PanelContainer
	var body_margin: MarginContainer = shell["body"] as MarginContainer

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	body_margin.add_child(row)

	var thumb_slot: Control = Control.new()
	thumb_slot.custom_minimum_size = thumb_size
	thumb_slot.size = thumb_size
	thumb_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb_slot)

	if thumb_mode == "clipped":
		var clip_panel: PanelContainer = PanelContainer.new()
		clip_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		clip_panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		clip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var csb: StyleBoxFlat = StyleBoxFlat.new()
		csb.bg_color = thumb_bg
		csb.set_corner_radius_all(11)
		clip_panel.add_theme_stylebox_override("panel", csb)
		thumb_slot.add_child(clip_panel)

		var thumb: TextureRect = TextureRect.new()
		thumb.texture = thumb_tex
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_panel.add_child(thumb)

		var border_overlay: Panel = Panel.new()
		border_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		border_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bsb: StyleBoxFlat = StyleBoxFlat.new()
		bsb.draw_center = false
		bsb.border_color = ThemeHelper.COL_INK
		bsb.set_border_width_all(2)
		bsb.set_corner_radius_all(11)
		border_overlay.add_theme_stylebox_override("panel", bsb)
		thumb_slot.add_child(border_overlay)
	elif thumb_mode == "framed":
		var frame_panel: PanelContainer = PanelContainer.new()
		frame_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb: StyleBoxFlat = StyleBoxFlat.new()
		fsb.bg_color = thumb_bg
		fsb.border_color = ThemeHelper.COL_INK
		fsb.set_border_width_all(2)
		fsb.set_corner_radius_all(11)
		fsb.content_margin_left = float(thumb_pad)
		fsb.content_margin_right = float(thumb_pad)
		fsb.content_margin_top = float(thumb_pad)
		fsb.content_margin_bottom = float(thumb_pad)
		frame_panel.add_theme_stylebox_override("panel", fsb)
		thumb_slot.add_child(frame_panel)

		var thumb: TextureRect = TextureRect.new()
		thumb.texture = thumb_tex
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame_panel.add_child(thumb)
	else:
		var thumb: TextureRect = TextureRect.new()
		thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
		thumb.texture = thumb_tex
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_slot.add_child(thumb)

	var tcol: VBoxContainer = VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcol.add_theme_constant_override("separation", 4)
	row.add_child(tcol)

	var title_lbl: Label = Label.new()
	title_lbl.text = title_text
	title_lbl.custom_minimum_size.x = OVERLAY_W - thumb_size.x - 44.0
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_override("font", FONT_FREDOKA_SEMI)
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	tcol.add_child(title_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = desc_text
	desc_lbl.custom_minimum_size.x = OVERLAY_W - thumb_size.x - 44.0
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_override("font", FONT_JAKARTA_MED)
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK_SOFT)
	tcol.add_child(desc_lbl)

	return card


func _build_fauna_card() -> PanelContainer:
	var shell: Dictionary = _make_card_shell(
		Color("#E5F2F3"), Color("#BCD8DC"), Color("#2F666E"),
		"SATWA ENDEMIK", ICON_KOLEKSI
	)
	var card: PanelContainer = shell["card"] as PanelContainer
	var body_margin: MarginContainer = shell["body"] as MarginContainer

	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 9)
	body_margin.add_child(col)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)

	var specs: Array[Dictionary] = [
		{ "id": "harimau_sumatra", "label": "Harimau", "bg": Color("#FCE9E6") },
		{ "id": "orangutan", "label": "Orangutan", "bg": Color("#FCEBC2") },
		{ "id": "cenderawasih", "label": "Cenderawasih", "bg": Color("#E2F0DA") },
	]
	for sp in specs:
		var tile: PanelContainer = PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tsb: StyleBoxFlat = StyleBoxFlat.new()
		tsb.bg_color = sp["bg"] as Color
		tsb.border_color = ThemeHelper.COL_INK
		tsb.set_border_width_all(2)
		tsb.set_corner_radius_all(11)
		tsb.content_margin_left = 6.0
		tsb.content_margin_right = 6.0
		tsb.content_margin_top = 4.0
		tsb.content_margin_bottom = 6.0
		tile.add_theme_stylebox_override("panel", tsb)
		row.add_child(tile)

		var tv: VBoxContainer = VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_theme_constant_override("separation", 1)
		tile.add_child(tv)

		var sprite: AnimatedSheetRect = AnimatedSheetRect.new()
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.custom_minimum_size = Vector2(72.0, 72.0)
		sprite.size = Vector2(72.0, 72.0)
		sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.randomize_phase = true
		var sheet: Texture2D = ThemeHelper.load_fauna_sheet(str(sp["id"]))
		if sheet != null:
			sprite.set_sheet(sheet, 4)
			sprite.playing = true
		tv.add_child(sprite)

		var lbl: Label = Label.new()
		lbl.text = str(sp["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", FONT_FREDOKA_SEMI)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
		tv.add_child(lbl)

	var desc: Label = Label.new()
	desc.text = "Ketiganya bergantung pada hutan tropis Indonesia yang utuh."
	desc.custom_minimum_size.x = OVERLAY_W - 28.0
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_override("font", FONT_JAKARTA_MED)
	desc.add_theme_font_size_override("font_size", 11)
	desc.add_theme_color_override("font_color", ThemeHelper.COL_INK_SOFT)
	col.add_child(desc)

	return card


func _open_history_modal() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	for c in history_list.get_children():
		c.queue_free()
	for entry in dialogue_box.history:
		var row: Control = HISTORY_ROW_SCENE.instantiate()
		var sp_lbl: Label = row.get_node("VBox/SpeakerLabel") as Label
		var speaker_id: String = str(entry.get("speaker_id", "sistem"))
		sp_lbl.text = str(entry.get("speaker", "Narasi"))
		sp_lbl.add_theme_color_override("font_color", ThemeHelper.speaker_color(speaker_id))
		(row.get_node("VBox/TextLabel") as Label).text = str(entry.get("text", ""))
		history_list.add_child(row)
	history_modal.visible = true
	dialogue_box.input_locked = true


func _close_history_modal() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	history_modal.visible = false
	dialogue_box.input_locked = false


func _on_history_backdrop_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = ev as InputEventMouseButton
	if mb.pressed and not history_card.get_global_rect().has_point(mb.global_position):
		_close_history_modal()


func _toggle_auto() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	var next_state: bool = not bool(dialogue_box.auto_mode)
	dialogue_box.set_auto_mode(next_state)
	auto_btn.text = "Auto: Aktif" if next_state else "Auto"
	auto_btn.custom_minimum_size.x = 96.0 if next_state else 70.0
	_style_top_pill(auto_btn, next_state)


func _finish_prologue() -> void:
	GameState.prologue_done = true
	SceneRouter.reset_to_hub()
