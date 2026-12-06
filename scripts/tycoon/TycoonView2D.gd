class_name TycoonView2D
extends Control

signal slot_clicked(slot_id: String)
signal zone_gate_clicked(zone_id: String)
signal fauna_tapped(fauna_id: String)
signal scroll_changed(ratio: float, active_zone_idx: int)

const WORLD_W := 4800.0
const WORLD_H := 1080.0
const ZONE_W := 1200.0
const DRAG_THRESHOLD := 8.0

const SLOT_SCENE := preload("res://scenes/tycoon/TycoonSlotNode.tscn")
const SIGN_SCENE := preload("res://scenes/tycoon/TycoonZoneSign.tscn")
const GATE_SCENE := preload("res://scenes/tycoon/TycoonZoneGate.tscn")
const BUBBLE_SCENE := preload("res://scenes/tycoon/TycoonHarvestBubble.tscn")
const FLOAT_TEXT_SCENE := preload("res://scenes/tycoon/TycoonFloatText.tscn")

@onready var _world_root: Control = $WorldRoot
@onready var _slots_layer: Control = $WorldRoot/SlotsLayer
@onready var _selection_ring: TextureRect = $WorldRoot/SlotsLayer/SelectionRing
@onready var _bubbles_layer: Control = $WorldRoot/BubblesLayer
@onready var _gates_layer: Control = $WorldRoot/GatesLayer
@onready var _fx_layer: Control = $WorldRoot/FxLayer

var manager: TycoonManager
var _slot_nodes: Dictionary = {}
var _flora_sprites: Dictionary = {}
var _fauna_sheets: Dictionary = {}
var _bubble_nodes: Dictionary = {}
var _gate_nodes: Dictionary = {}

var _world_scale: float = 1.0
var _scroll_x: float = 0.0
var _max_scroll_x: float = 0.0

var _is_pressing: bool = false
var _is_dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_drag_x: float = 0.0
var _pan_tween: Tween
var _wind_time: float = 0.0


func _ready() -> void:
	resized.connect(_update_world_transform)


func bind_manager(mgr: TycoonManager) -> void:
	manager = mgr
	_populate_world()
	_update_world_transform()
	manager.slot_updated.connect(_refresh_slot)
	manager.zone_unlocked.connect(_on_zone_unlocked)
	manager.harvest_bubble_spawned.connect(_spawn_bubble)
	manager.harvest_collected.connect(_on_bubble_collected)
	manager.state_changed.connect(_refresh_gate_states)


func _populate_world() -> void:
	for child in _slots_layer.get_children():
		if child != _selection_ring:
			child.queue_free()
	for child in _gates_layer.get_children():
		child.queue_free()
	_slot_nodes.clear()
	_flora_sprites.clear()
	_fauna_sheets.clear()
	_gate_nodes.clear()

	for z in manager.config.get("zones", []):
		var zidx := int(z["index"])
		var ox := float(zidx) * ZONE_W
		var sign_node := SIGN_SCENE.instantiate() as Panel
		sign_node.position = Vector2(ox + 56.0, 186.0)
		(sign_node.get_node("SignLabel") as Label).text = "%s · %s (%s)" % [
			String(z["short_name"]), String(z["name"]), String(z["elevation"])
		]
		_slots_layer.add_child(sign_node)

	for sid in manager.slot_order:
		_create_slot_node(sid)
		_refresh_slot(sid)

	for z in manager.config.get("zones", []):
		if int(z["index"]) > 0:
			_create_zone_gate(z)

	_refresh_gate_states()
	for sid in manager.active_bubbles.keys():
		_spawn_bubble(String(sid), int(manager.active_bubbles[sid]))


func _create_slot_node(slot_id: String) -> void:
	var s: Dictionary = manager.slots[slot_id]
	var stype := String(s["type"])
	var slot_node := SLOT_SCENE.instantiate()
	slot_node.position = Vector2(float(s["x"]) - 84.0, float(s["y"]) - 56.0)
	_slots_layer.add_child(slot_node)
	slot_node.setup_press(func() -> void:
		if not _is_dragging:
			_on_slot_hit(slot_id, stype)
	)
	_slot_nodes[slot_id] = slot_node


func _on_slot_hit(slot_id: String, stype: String) -> void:
	if stype == "satwa":
		var fid: String = String(manager.slots[slot_id]["item_id"])
		if not fid.is_empty():
			var sheet: AnimatedSheetRect = _fauna_sheets.get(slot_id) as AnimatedSheetRect
			if sheet != null:
				sheet.play_hop(16.0, 0.32)
			fauna_tapped.emit(fid)
	slot_clicked.emit(slot_id)


func _refresh_slot(slot_id: String) -> void:
	if not _slot_nodes.has(slot_id) or not manager.slots.has(slot_id):
		return
	var s: Dictionary = manager.slots[slot_id]
	var slot_node: Node = _slot_nodes[slot_id]
	var unlocked_zone := manager.is_zone_unlocked(String(s["zone_id"]))
	slot_node.apply_state(s, manager, unlocked_zone)

	_flora_sprites.erase(slot_id)
	_fauna_sheets.erase(slot_id)
	if String(s["type"]) == "tanam" and bool(s["unlocked"]) and not String(s["item_id"]).is_empty():
		_flora_sprites[slot_id] = slot_node.item_sprite
	elif String(s["type"]) == "satwa" and not String(s["item_id"]).is_empty() and slot_node.fauna_sheet.visible:
		_fauna_sheets[slot_id] = slot_node.fauna_sheet


func _create_zone_gate(zone_cfg: Dictionary) -> void:
	var zid := String(zone_cfg["id"])
	var ox := float(int(zone_cfg["index"])) * ZONE_W
	var gate := GATE_SCENE.instantiate()
	gate.position = Vector2(ox, 0.0)
	_gates_layer.add_child(gate)
	gate.setup(zone_cfg, func() -> void:
		if not _is_dragging:
			zone_gate_clicked.emit(zid)
	)
	_gate_nodes[zid] = gate


func _on_zone_unlocked(zone_id: String) -> void:
	if _gate_nodes.has(zone_id):
		var gate: ColorRect = _gate_nodes[zone_id]
		var tw := create_tween()
		tw.tween_property(gate, "modulate:a", 0.0, 0.35)
		tw.tween_callback(func() -> void: gate.visible = false)
	for s in manager.get_zone_slots(zone_id):
		_refresh_slot(String(s["id"]))


func _refresh_gate_states() -> void:
	for zid in _gate_nodes.keys():
		var gate: Node = _gate_nodes[zid]
		var zcfg: Dictionary = manager.zones_by_id[zid]
		var req_res := String(zcfg.get("unlock_research_id", ""))
		var req_name := String(manager.research_by_id.get(req_res, {}).get("name", ""))
		gate.refresh_state(manager.is_zone_unlocked(zid), manager.can_unlock_zone(zid), zcfg, req_name)


func _spawn_bubble(slot_id: String, amount: int) -> void:
	if _bubble_nodes.has(slot_id) or not manager.slots.has(slot_id):
		return
	var s: Dictionary = manager.slots[slot_id]
	var btn := BUBBLE_SCENE.instantiate() as Button
	btn.text = "+%d E" % amount
	btn.position = Vector2(float(s["x"]) - 48.0, float(s["y"]) - 172.0)
	btn.pressed.connect(func() -> void:
		if not _is_dragging:
			manager.collect_bubble(slot_id)
	)
	_bubbles_layer.add_child(btn)
	_bubble_nodes[slot_id] = btn


func _on_bubble_collected(slot_id: String, amount: int) -> void:
	if _bubble_nodes.has(slot_id):
		var btn: Control = _bubble_nodes[slot_id]
		_bubble_nodes.erase(slot_id)
		btn.queue_free()
	if not manager.slots.has(slot_id):
		return
	var s: Dictionary = manager.slots[slot_id]
	spawn_floating_text("+%d Energi" % amount, Vector2(float(s["x"]), float(s["y"]) - 120.0), TycoonStyle.COL_CANOPY_DEEP)


func spawn_floating_text(text: String, world_pos: Vector2, color: Color = TycoonStyle.COL_INK) -> void:
	var lbl := FLOAT_TEXT_SCENE.instantiate() as Label
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.position = world_pos - Vector2(90.0, 0.0)
	_fx_layer.add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", world_pos.y - 68.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.9).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)


func set_selected_slot(slot_id: String) -> void:
	if slot_id.is_empty() or not manager.slots.has(slot_id):
		_selection_ring.visible = false
		return
	var s: Dictionary = manager.slots[slot_id]
	_selection_ring.position = Vector2(float(s["x"]) - 91.0, float(s["y"]) - 42.0)
	_selection_ring.visible = true


func pan_to_zone(zone_idx: int, instant: bool = false) -> void:
	var target_world_x := clampf(float(zone_idx) * ZONE_W, 0.0, maxf(0.0, WORLD_W - size.x / maxf(0.01, _world_scale)))
	var target_scroll := clampf(target_world_x * _world_scale, 0.0, _max_scroll_x)
	if _pan_tween and _pan_tween.is_valid():
		_pan_tween.kill()
	if instant:
		_set_scroll_px(target_scroll)
		return
	_pan_tween = create_tween()
	_pan_tween.tween_method(_set_scroll_px, _scroll_x, target_scroll, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_scroll_ratio(ratio: float) -> void:
	_set_scroll_px(clampf(ratio, 0.0, 1.0) * _max_scroll_x)


func get_active_zone_index() -> int:
	if _world_scale <= 0.0:
		return 0
	var center_world_x := (_scroll_x + size.x * 0.5) / _world_scale
	return clampi(int(center_world_x / ZONE_W), 0, 3)


func _update_world_transform() -> void:
	if size.y <= 0.0 or _world_root == null:
		return
	_world_scale = size.y / WORLD_H
	_world_root.scale = Vector2(_world_scale, _world_scale)
	_max_scroll_x = maxf(0.0, WORLD_W * _world_scale - size.x)
	_set_scroll_px(clampf(_scroll_x, 0.0, _max_scroll_x))


func _set_scroll_px(px: float) -> void:
	_scroll_x = clampf(px, 0.0, _max_scroll_x)
	_world_root.position = Vector2(-_scroll_x, 0.0)
	var ratio := _scroll_x / _max_scroll_x if _max_scroll_x > 0.0 else 0.0
	scroll_changed.emit(ratio, get_active_zone_index())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_pressing = true
				_is_dragging = false
				_press_pos = mb.position
				_last_drag_x = mb.position.x
				if _pan_tween and _pan_tween.is_valid():
					_pan_tween.kill()
			else:
				_is_pressing = false
				call_deferred("_clear_drag_flag")
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_set_scroll_px(_scroll_x - 140.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_set_scroll_px(_scroll_x + 140.0)
	elif event is InputEventMouseMotion and _is_pressing:
		var mm := event as InputEventMouseMotion
		if not _is_dragging and absf(mm.position.x - _press_pos.x) > DRAG_THRESHOLD:
			_is_dragging = true
		if _is_dragging:
			var dx := mm.position.x - _last_drag_x
			_last_drag_x = mm.position.x
			_set_scroll_px(_scroll_x - dx)


func _clear_drag_flag() -> void:
	_is_dragging = false


func _process(delta: float) -> void:
	_wind_time += delta
	var i := 0
	for sid in _flora_sprites.keys():
		var sp := _flora_sprites[sid] as TextureRect
		if sp != null:
			sp.rotation = sin(_wind_time * 1.9 + float(i) * 0.7) * 0.025
		i += 1
	var b := 0
	for sid in _bubble_nodes.keys():
		var btn := _bubble_nodes[sid] as Control
		if btn != null and manager.slots.has(sid):
			var base_y := float(manager.slots[sid]["y"]) - 150.0
			btn.position.y = base_y + sin(_wind_time * 3.0 + float(b)) * 7.0
		b += 1

	var pan_dir := Input.get_axis("ui_left", "ui_right")
	if absf(pan_dir) > 0.01:
		_set_scroll_px(_scroll_x + pan_dir * 520.0 * delta)
