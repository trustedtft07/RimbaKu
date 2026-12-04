class_name TycoonView2D
extends Control

signal plot_clicked(slot_idx: int)
signal fauna_clicked(fauna_id: String)
signal harvest_clicked(amount: int)

const BG_TEX := preload("res://assets/visual/tycoon/bg_suaka_diorama.svg")
const PLOT_PLANTED_TEX := preload("res://assets/visual/tycoon/plots/plot_planted.svg")
const PLOT_EMPTY_TEX := preload("res://assets/visual/tycoon/plots/plot_empty.svg")
const PLOT_LOCKED_TEX := preload("res://assets/visual/tycoon/plots/plot_locked.svg")
const SEL_RING_TEX := preload("res://assets/visual/tycoon/plots/plot_selection_ring.svg")
const WATER_AURA_TEX := preload("res://assets/visual/tycoon/plots/water_aura_ring.svg")
const ICON_ENERGI := preload("res://assets/visual/tycoon/icons/ic_energi.svg")

var _manager: TycoonManager
var _bg_rect: TextureRect
var _aura_layer: Control
var _sel_ring: TextureRect
var _world_layer: Control
var _harvest_layer: Control

var _selected_slot: int = -1
var _show_water_aura: bool = false
var _tex_cache: Dictionary = {}
var _active_bubble: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.texture = BG_TEX
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	_aura_layer = Control.new()
	_aura_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aura_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aura_layer)

	_sel_ring = TextureRect.new()
	_sel_ring.texture = SEL_RING_TEX
	_sel_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sel_ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sel_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_ring.visible = false
	add_child(_sel_ring)

	_world_layer = Control.new()
	_world_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_world_layer)

	_harvest_layer = Control.new()
	_harvest_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_harvest_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_harvest_layer)

	resized.connect(rebuild)


func setup(manager: TycoonManager) -> void:
	_manager = manager
	rebuild()


func set_selected_slot(slot_idx: int) -> void:
	_selected_slot = slot_idx
	_update_selection_ring()


func set_show_water_aura(enabled: bool) -> void:
	_show_water_aura = enabled
	_rebuild_auras()


func get_plot_screen_pos(slot_idx: int) -> Vector2:
	if _manager == null:
		return size * 0.5
	var plots: Array = _manager.config.get("plots", [])
	if slot_idx < 0 or slot_idx >= plots.size():
		return size * 0.5
	var p: Array = plots[slot_idx]["pos_2d"]
	return Vector2(float(p[0]) * size.x, float(p[1]) * size.y)


func spawn_harvest_bubble(slot_idx: int, amount: int) -> void:
	if _active_bubble != null and is_instance_valid(_active_bubble):
		_active_bubble.queue_free()
		_active_bubble = null
	if not visible or _manager == null:
		return

	var pos := get_plot_screen_pos(slot_idx)
	var btn := Button.new()
	btn.text = "+%d" % amount
	btn.icon = ICON_ENERGI
	btn.expand_icon = true
	btn.add_theme_font_size_override("font_size", 13)
	TycoonStyle.apply_button(btn, TycoonStyle.PAPER_CARD, TycoonStyle.MOSS_BG, TycoonStyle.INK, TycoonStyle.MOSS_DEEP, 16, 10, 4, 2)
	btn.position = pos + Vector2(18, -110)
	btn.pressed.connect(func() -> void:
		harvest_clicked.emit(amount)
		var pop := create_tween().set_parallel(true)
		pop.tween_property(btn, "position:y", btn.position.y - 26.0, 0.25)
		pop.tween_property(btn, "modulate:a", 0.0, 0.25)
		pop.chain().tween_callback(btn.queue_free)
		_active_bubble = null
	)
	_harvest_layer.add_child(btn)
	_active_bubble = btn

	var bob := btn.create_tween().set_loops()
	bob.tween_property(btn, "position:y", btn.position.y - 6.0, 1.1).set_trans(Tween.TRANS_SINE)
	bob.tween_property(btn, "position:y", btn.position.y, 1.1).set_trans(Tween.TRANS_SINE)


func rebuild() -> void:
	if _manager == null or size.x < 10.0:
		return

	var layer_info: Dictionary = _manager.layers_by_id.get(_manager.current_layer, {})
	_bg_rect.modulate = Color(str(layer_info.get("tint_2d", "#FFFFFF")))

	for ch in _world_layer.get_children():
		ch.queue_free()

	var scale_f := size.x / 1920.0
	var plots: Array = _manager.config.get("plots", [])

	for i in range(plots.size()):
		var p_arr: Array = plots[i]["pos_2d"]
		var center := Vector2(float(p_arr[0]) * size.x, float(p_arr[1]) * size.y)
		var entry := _manager.get_plot_entry(_manager.current_layer, i)
		var unlocked := _manager.is_slot_unlocked(i)

		var hit := TextureButton.new()
		hit.ignore_texture_size = true
		hit.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var idx := i
		hit.pressed.connect(func() -> void: plot_clicked.emit(idx))

		if not unlocked:
			var w := 156.0 * scale_f
			var h := 86.0 * scale_f
			hit.texture_normal = PLOT_LOCKED_TEX
			hit.size = Vector2(w, h)
			hit.position = center - Vector2(w * 0.5, h * 0.5)
			hit.tooltip_text = "Terbuka di Suaka Lv. %d" % int(plots[i].get("unlock_level", 2))
			_world_layer.add_child(hit)
			continue

		if entry.is_empty():
			var w := 204.0 * scale_f
			var h := 112.0 * scale_f
			hit.texture_normal = PLOT_EMPTY_TEX
			hit.size = Vector2(w, h)
			hit.position = center - Vector2(w * 0.5, h * 0.5)
			hit.tooltip_text = "Petak kosong — klik untuk tanam pohon atau bangun fasilitas"
			_world_layer.add_child(hit)
			continue

		var kind := str(entry.get("kind", ""))
		if kind == "tree":
			var pad := TextureRect.new()
			pad.texture = PLOT_PLANTED_TEX
			pad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pad.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pw := 208.0 * scale_f
			var ph := 114.0 * scale_f
			pad.size = Vector2(pw, ph)
			pad.position = center - Vector2(pw * 0.5, ph * 0.5)
			_world_layer.add_child(pad)

			var tree_id := str(entry["id"])
			var lv := int(entry.get("level", 1))
			var t_size := (215.0 + float(lv - 1) * 10.0) * scale_f
			hit.texture_normal = _load_tex(_manager.get_tree_svg_path(tree_id, lv))
			hit.size = Vector2(t_size, t_size)
			hit.position = Vector2(center.x - t_size * 0.5, center.y - t_size * 0.87)
			hit.pivot_offset = Vector2(t_size * 0.5, t_size * 0.87)
			_world_layer.add_child(hit)
			_attach_gentle_sway(hit, idx)
		elif kind == "facility":
			var fac_id := str(entry["id"])
			var fac_info: Dictionary = _manager.facilities_by_id.get(fac_id, {})
			var f_size := 228.0 * scale_f
			hit.texture_normal = _load_tex(str(fac_info.get("svg", "")))
			hit.size = Vector2(f_size, f_size)
			hit.position = Vector2(center.x - f_size * 0.5, center.y - f_size * 0.78)
			hit.pivot_offset = Vector2(f_size * 0.5, f_size * 0.78)
			_world_layer.add_child(hit)

	# Spawn visited fauna sprites resting happily in the clearing
	for f_info in _manager.config.get("fauna", []):
		var fid := str(f_info["id"])
		if not _manager.visited_fauna.has(fid):
			continue
		var h_arr: Array = f_info["home_2d"]
		var f_pos := Vector2(float(h_arr[0]) * size.x, float(h_arr[1]) * size.y)
		var f_sz := 118.0 * scale_f

		var f_btn := TextureButton.new()
		f_btn.texture_normal = _load_tex(str(f_info["svg"]))
		f_btn.ignore_texture_size = true
		f_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		f_btn.size = Vector2(f_sz, f_sz)
		f_btn.position = Vector2(f_pos.x - f_sz * 0.5, f_pos.y - f_sz * 0.82)
		f_btn.pivot_offset = Vector2(f_sz * 0.5, f_sz * 0.82)
		f_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		f_btn.tooltip_text = "%s (%s)" % [str(f_info["name"]), str(f_info["buff_text"])]
		f_btn.pressed.connect(func() -> void:
			_hop_node(f_btn)
			fauna_clicked.emit(fid)
		)
		_world_layer.add_child(f_btn)
		_attach_fauna_breath(f_btn)

	_update_selection_ring()
	_rebuild_auras()


func _update_selection_ring() -> void:
	if _selected_slot < 0 or _manager == null or size.x < 10.0:
		_sel_ring.visible = false
		return
	var scale_f := size.x / 1920.0
	var center := get_plot_screen_pos(_selected_slot)
	var rw := 244.0 * scale_f
	var rh := 138.0 * scale_f
	_sel_ring.size = Vector2(rw, rh)
	_sel_ring.position = center - Vector2(rw * 0.5, rh * 0.5)
	_sel_ring.visible = true


func _rebuild_auras() -> void:
	for ch in _aura_layer.get_children():
		ch.queue_free()
	if not _show_water_aura or _manager == null or size.x < 10.0:
		return
	var scale_f := size.x / 1920.0
	var slots: Dictionary = _manager.layer_plots.get(_manager.current_layer, {})
	for k in slots.keys():
		var entry: Dictionary = slots[k]
		if str(entry.get("kind", "")) == "facility" and str(entry.get("id", "")) == "sumur_resapan":
			var center := get_plot_screen_pos(int(k))
			var ring := TextureRect.new()
			ring.texture = WATER_AURA_TEX
			ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var aw := 460.0 * scale_f
			var ah := 250.0 * scale_f
			ring.size = Vector2(aw, ah)
			ring.position = center - Vector2(aw * 0.5, ah * 0.5)
			_aura_layer.add_child(ring)

			var pill := PanelContainer.new()
			pill.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, Color("#4A868E"), 2, 14, 10, 4, true))
			var lbl := Label.new()
			var pct := 50 if _manager.visited_fauna.has("badak") else 30
			lbl.text = "Aura Air: +%d%% Energi Hijau sekitar" % pct
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", TycoonStyle.WATER_DARK)
			pill.add_child(lbl)
			pill.position = center + Vector2(-95.0 * scale_f, -125.0 * scale_f)
			_aura_layer.add_child(pill)


func _attach_gentle_sway(node: Control, seed_idx: int) -> void:
	var dur := 2.4 + float(seed_idx % 3) * 0.35
	var tw := node.create_tween().set_loops()
	tw.tween_property(node, "rotation_degrees", 1.8, dur).set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "rotation_degrees", -1.8, dur).set_trans(Tween.TRANS_SINE)


func _attach_fauna_breath(node: Control) -> void:
	var tw := node.create_tween().set_loops()
	tw.tween_property(node, "scale", Vector2(1.03, 0.97), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "scale", Vector2(1.0, 1.0), 1.2).set_trans(Tween.TRANS_SINE)


func _hop_node(node: Control) -> void:
	var orig_y := node.position.y
	var tw := node.create_tween()
	tw.tween_property(node, "position:y", orig_y - 16.0, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(node, "position:y", orig_y, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex := ThemeHelper.load_visual(path)
	if tex != null:
		_tex_cache[path] = tex
	return tex
