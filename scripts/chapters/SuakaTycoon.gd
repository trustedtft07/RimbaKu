extends Control

const IC_ENERGI := preload("res://assets/visual/tycoon/icons/ic_energi.svg")
const IC_RISET := preload("res://assets/visual/tycoon/icons/ic_riset.svg")
const IC_TANAM := preload("res://assets/visual/tycoon/icons/ic_tanam.svg")
const IC_FASILITAS := preload("res://assets/visual/tycoon/icons/ic_fasilitas.svg")
const IC_BUKU_RISET := preload("res://assets/visual/tycoon/icons/ic_buku_riset.svg")
const IC_SATWA := preload("res://assets/visual/tycoon/icons/ic_satwa.svg")
const IC_HOME := preload("res://assets/visual/tycoon/icons/ic_home.svg")
const IC_SOUND := preload("res://assets/visual/tycoon/icons/ic_sound.svg")
const IC_SOUND_OFF := preload("res://assets/visual/tycoon/icons/ic_sound_off.svg")
const IC_LOCK := preload("res://assets/visual/tycoon/icons/ic_lock.svg")
const IC_CUBE_3D := preload("res://assets/visual/tycoon/icons/ic_cube_3d.svg")

var _manager: TycoonManager
var _view_2d: TycoonView2D
var _view_3d: TycoonView3D

# HUD widgets
var _energy_val_lbl: Label
var _energy_rate_lbl: Label
var _research_val_lbl: Label
var _research_rate_lbl: Label
var _layer_buttons: Dictionary = {}
var _btn_2d: Button
var _btn_3d: Button
var _level_badge_lbl: Label
var _level_bar: ProgressBar
var _sound_btn: Button
var _hint_3d_pill: PanelContainer

# Bottom Dock & Panels
var _dock_buttons: Dictionary = {}
var _satwa_count_lbl: Label
var _active_panel: String = "" # "", "tanam", "fasilitas", "riset", "satwa"
var _bottom_drawer: PanelContainer
var _drawer_title_lbl: Label
var _drawer_sub_lbl: Label
var _drawer_cards_row: HBoxContainer

# Plot Popover
var _popover: PanelContainer
var _popover_vbox: VBoxContainer
var _selected_slot: int = -1

# Modals & Toast
var _modal_scrim: ColorRect
var _modal_shell: PanelContainer
var _modal_content: VBoxContainer
var _research_cat: String = "botani"
var _selected_research_id: String = "bot_buah"
var _toast_panel: PanelContainer
var _toast_icon: TextureRect
var _toast_lbl: Label
var _toast_tween: Tween


func _ready() -> void:
	_manager = TycoonManager.new()
	add_child(_manager)

	_build_views()
	_build_hud()
	_build_popover()
	_build_bottom_drawer()
	_build_modal_shell()
	_build_bottom_dock()
	_build_toast()

	_view_2d.setup(_manager)
	_view_3d.setup(_manager)

	_manager.state_changed.connect(_refresh_hud_numbers)
	_manager.plot_updated.connect(_on_plot_updated)
	_manager.fauna_arrived.connect(_on_fauna_arrived)
	_manager.harvest_bubble_ready.connect(_on_harvest_bubble)
	GameState.mute_changed.connect(_sync_sound_icon)

	_view_2d.plot_clicked.connect(_on_plot_clicked)
	_view_3d.plot_clicked.connect(_on_plot_clicked)
	_view_2d.fauna_clicked.connect(_on_fauna_clicked)
	_view_3d.fauna_clicked.connect(_on_fauna_clicked)
	_view_2d.harvest_clicked.connect(_on_harvest_clicked)

	_apply_view_mode(_manager.view_mode, false)
	_refresh_all()
	_sync_sound_icon(GameState.is_muted)

	AudioManager.play_bgm("bgm_aksi")
	AudioManager.play_ambience("amb_layer2_birds")


func _build_views() -> void:
	_view_2d = TycoonView2D.new()
	_view_2d.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_view_2d)

	_view_3d = TycoonView3D.new()
	_view_3d.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_view_3d)


func _build_hud() -> void:
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_theme_constant_override("margin_left", 22)
	top_margin.add_theme_constant_override("margin_right", 22)
	top_margin.add_theme_constant_override("margin_top", 16)
	add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_bar)

	# --- Left cluster: Home + 2 Resource pills ---
	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(left_row)

	var home_btn := Button.new()
	home_btn.custom_minimum_size = Vector2(42, 42)
	home_btn.icon = IC_HOME
	home_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_btn.expand_icon = true
	home_btn.tooltip_text = "Kembali ke Pos Penjelajah"
	TycoonStyle.apply_button(home_btn, TycoonStyle.PARCHMENT, TycoonStyle.PAPER_SOFT, TycoonStyle.INK, TycoonStyle.INK, 14, 6, 6, 2)
	home_btn.pressed.connect(func() -> void:
		_manager.save_state()
		AudioManager.play_sfx("sfx_back")
		SceneRouter.reset_to_hub()
	)
	left_row.add_child(home_btn)

	var e_refs := _make_resource_pill(IC_ENERGI, "220", "+0/dtk", TycoonStyle.MOSS_BG, TycoonStyle.MOSS_DEEP)
	_energy_val_lbl = e_refs["val"]
	_energy_rate_lbl = e_refs["rate"]
	left_row.add_child(e_refs["pill"])

	var r_refs := _make_resource_pill(IC_RISET, "40", "+0/mnt", TycoonStyle.WATER_BG, TycoonStyle.WATER_DARK)
	_research_val_lbl = r_refs["val"]
	_research_rate_lbl = r_refs["rate"]
	left_row.add_child(r_refs["pill"])

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_l)

	# --- Center cluster: 4-Layer Habitat Switcher ---
	var layer_wrap := PanelContainer.new()
	layer_wrap.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 22, 5, 4, true))
	top_bar.add_child(layer_wrap)

	var layer_row := HBoxContainer.new()
	layer_row.add_theme_constant_override("separation", 3)
	layer_wrap.add_child(layer_row)

	for layer in _manager.config.get("layers", []):
		var lid := str(layer["id"])
		var btn := Button.new()
		btn.text = str(layer["name"])
		btn.add_theme_font_size_override("font_size", 12)
		btn.custom_minimum_size = Vector2(0, 32)
		btn.pressed.connect(func() -> void: _on_layer_pressed(lid))
		layer_row.add_child(btn)
		_layer_buttons[lid] = btn

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_r)

	# --- Right cluster: 2D/3D Toggle + Suaka Level + Sound ---
	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(right_row)

	var view_wrap := PanelContainer.new()
	view_wrap.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 20, 4, 4, true))
	right_row.add_child(view_wrap)

	var view_row := HBoxContainer.new()
	view_row.add_theme_constant_override("separation", 2)
	view_wrap.add_child(view_row)

	_btn_2d = Button.new()
	_btn_2d.text = "2D"
	_btn_2d.add_theme_font_size_override("font_size", 12)
	_btn_2d.custom_minimum_size = Vector2(44, 32)
	_btn_2d.pressed.connect(func() -> void: _apply_view_mode("2d", true))
	view_row.add_child(_btn_2d)

	_btn_3d = Button.new()
	_btn_3d.text = "3D"
	_btn_3d.icon = IC_CUBE_3D
	_btn_3d.expand_icon = true
	_btn_3d.add_theme_font_size_override("font_size", 12)
	_btn_3d.custom_minimum_size = Vector2(58, 32)
	_btn_3d.pressed.connect(func() -> void: _apply_view_mode("3d", true))
	view_row.add_child(_btn_3d)

	# Sanctuary Level Pill
	var lv_pill := PanelContainer.new()
	lv_pill.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 22, 8, 5, true))
	right_row.add_child(lv_pill)

	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 8)
	lv_pill.add_child(lv_row)

	var lv_badge := PanelContainer.new()
	lv_badge.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.HONEY, TycoonStyle.INK, 2, 14, 8, 2))
	lv_row.add_child(lv_badge)

	_level_badge_lbl = Label.new()
	_level_badge_lbl.text = "Lv. 1"
	_level_badge_lbl.add_theme_font_size_override("font_size", 12)
	_level_badge_lbl.add_theme_color_override("font_color", TycoonStyle.INK)
	lv_badge.add_child(_level_badge_lbl)

	var lv_col := VBoxContainer.new()
	lv_col.add_theme_constant_override("separation", 3)
	lv_col.alignment = BoxContainer.ALIGNMENT_CENTER
	lv_row.add_child(lv_col)

	var lv_title := Label.new()
	lv_title.text = "Suaka Rimba"
	lv_title.add_theme_font_size_override("font_size", 11)
	lv_title.add_theme_color_override("font_color", TycoonStyle.INK)
	lv_col.add_child(lv_title)

	_level_bar = ProgressBar.new()
	_level_bar.custom_minimum_size = Vector2(74, 7)
	_level_bar.max_value = 100.0
	_level_bar.show_percentage = false
	_level_bar.add_theme_stylebox_override("background", TycoonStyle.make_box(Color("#E6D9C2"), Color.TRANSPARENT, 0, 4, 0, 0))
	_level_bar.add_theme_stylebox_override("fill", TycoonStyle.make_box(TycoonStyle.CANOPY, Color.TRANSPARENT, 0, 4, 0, 0))
	lv_col.add_child(_level_bar)

	_sound_btn = Button.new()
	_sound_btn.custom_minimum_size = Vector2(42, 42)
	_sound_btn.icon = IC_SOUND
	_sound_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sound_btn.expand_icon = true
	TycoonStyle.apply_button(_sound_btn, TycoonStyle.PARCHMENT, TycoonStyle.PAPER_SOFT, TycoonStyle.INK, TycoonStyle.INK, 14, 6, 6, 2)
	_sound_btn.pressed.connect(func() -> void:
		GameState.toggle_mute()
		AudioManager.play_sfx("sfx_toggle_mute")
	)
	right_row.add_child(_sound_btn)

	# Quiet 3D camera helper pill (bottom-right, visible only in 3D view)
	_hint_3d_pill = PanelContainer.new()
	_hint_3d_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint_3d_pill.offset_left = -280
	_hint_3d_pill.offset_right = -20
	_hint_3d_pill.offset_top = -48
	_hint_3d_pill.offset_bottom = -18
	_hint_3d_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_3d_pill.add_theme_stylebox_override("panel", TycoonStyle.make_box(Color(0.98, 0.96, 0.92, 0.9), TycoonStyle.BORDER_SOFT, 1, 14, 10, 4))
	var hint_lbl := Label.new()
	hint_lbl.text = "Seret: putar 3D  |  Scroll: zoom"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_3d_pill.add_child(hint_lbl)
	add_child(_hint_3d_pill)


func _make_resource_pill(icon_tex: Texture2D, val_str: String, rate_str: String, rate_bg: Color, rate_col: Color) -> Dictionary:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 22, 10, 5, true))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	pill.add_child(row)

	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.custom_minimum_size = Vector2(20, 20)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(ic)

	var val := Label.new()
	val.text = val_str
	val.add_theme_font_size_override("font_size", 16)
	val.add_theme_color_override("font_color", TycoonStyle.INK)
	row.add_child(val)

	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", TycoonStyle.make_box(rate_bg, Color.TRANSPARENT, 0, 10, 7, 2))
	row.add_child(tag)

	var rate := Label.new()
	rate.text = rate_str
	rate.add_theme_font_size_override("font_size", 11)
	rate.add_theme_color_override("font_color", rate_col)
	tag.add_child(rate)

	return { "pill": pill, "val": val, "rate": rate }


func _build_popover() -> void:
	_popover = PanelContainer.new()
	_popover.visible = false
	_popover.custom_minimum_size = Vector2(246, 0)
	_popover.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 18, 14, 12, true))
	add_child(_popover)

	_popover_vbox = VBoxContainer.new()
	_popover_vbox.add_theme_constant_override("separation", 8)
	_popover.add_child(_popover_vbox)


func _build_bottom_drawer() -> void:
	_bottom_drawer = PanelContainer.new()
	_bottom_drawer.visible = false
	_bottom_drawer.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bottom_drawer.offset_left = -410
	_bottom_drawer.offset_right = 410
	_bottom_drawer.offset_top = -196
	_bottom_drawer.offset_bottom = -82
	_bottom_drawer.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 20, 16, 10, true))
	add_child(_bottom_drawer)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_bottom_drawer.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	_drawer_title_lbl = Label.new()
	_drawer_title_lbl.add_theme_font_size_override("font_size", 14)
	_drawer_title_lbl.add_theme_color_override("font_color", TycoonStyle.INK)
	header.add_child(_drawer_title_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)

	_drawer_sub_lbl = Label.new()
	_drawer_sub_lbl.add_theme_font_size_override("font_size", 11)
	_drawer_sub_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
	header.add_child(_drawer_sub_lbl)

	_drawer_cards_row = HBoxContainer.new()
	_drawer_cards_row.add_theme_constant_override("separation", 10)
	vbox.add_child(_drawer_cards_row)


func _build_modal_shell() -> void:
	_modal_scrim = ColorRect.new()
	_modal_scrim.visible = false
	_modal_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_scrim.color = Color(0.23, 0.17, 0.12, 0.28)
	_modal_scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_set_active_panel("")
	)
	add_child(_modal_scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 64
	center.offset_bottom = -84
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_scrim.add_child(center)

	_modal_shell = PanelContainer.new()
	_modal_shell.custom_minimum_size = Vector2(820, 0)
	_modal_shell.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 3, 22, 22, 18, true))
	center.add_child(_modal_shell)

	_modal_content = VBoxContainer.new()
	_modal_content.add_theme_constant_override("separation", 12)
	_modal_shell.add_child(_modal_content)


func _build_bottom_dock() -> void:
	var dock_wrap := CenterContainer.new()
	dock_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock_wrap.offset_top = -74
	dock_wrap.offset_bottom = -14
	dock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock_wrap)

	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PARCHMENT, TycoonStyle.INK, 2, 22, 10, 7, true))
	dock_wrap.add_child(dock)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	dock.add_child(row)

	var specs := [
		["tanam", "Tanam", IC_TANAM],
		["fasilitas", "Fasilitas", IC_FASILITAS],
		["riset", "Riset", IC_BUKU_RISET],
		["satwa", "Satwa", IC_SATWA],
	]
	for s in specs:
		var pid: String = s[0]
		var btn := Button.new()
		btn.text = str(s[1])
		btn.icon = s[2] as Texture2D
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(114, 42)
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_tab_switch")
			_set_active_panel("" if _active_panel == pid else pid)
		)
		row.add_child(btn)
		_dock_buttons[pid] = btn

	_satwa_count_lbl = Label.new()
	_satwa_count_lbl.text = "0/6"
	_satwa_count_lbl.add_theme_font_size_override("font_size", 11)
	_satwa_count_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
	row.add_child(_satwa_count_lbl)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -220
	_toast_panel.offset_right = 220
	_toast_panel.offset_top = 72
	_toast_panel.offset_bottom = 118
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PAPER_CARD, TycoonStyle.HONEY_BORDER, 2, 18, 14, 8, true))
	add_child(_toast_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_toast_panel.add_child(row)

	_toast_icon = TextureRect.new()
	_toast_icon.custom_minimum_size = Vector2(30, 30)
	_toast_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_toast_icon)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_lbl.add_theme_color_override("font_color", TycoonStyle.INK)
	row.add_child(_toast_lbl)


func _apply_view_mode(mode: String, animate: bool) -> void:
	_manager.view_mode = mode
	var is_3d := mode == "3d"
	_view_2d.visible = not is_3d
	_view_3d.visible = is_3d
	_view_3d.set_active_rendering(is_3d)
	_hint_3d_pill.visible = is_3d

	TycoonStyle.apply_button(
		_btn_2d,
		TycoonStyle.CANOPY if not is_3d else Color.TRANSPARENT,
		TycoonStyle.CANOPY_HOVER if not is_3d else TycoonStyle.PAPER_SOFT,
		TycoonStyle.MOSS_DEEP if not is_3d else Color.TRANSPARENT,
		Color.WHITE if not is_3d else TycoonStyle.INK,
		15, 10, 4, 1 if not is_3d else 0
	)
	TycoonStyle.apply_button(
		_btn_3d,
		TycoonStyle.CANOPY if is_3d else Color.TRANSPARENT,
		TycoonStyle.CANOPY_HOVER if is_3d else TycoonStyle.PAPER_SOFT,
		TycoonStyle.MOSS_DEEP if is_3d else Color.TRANSPARENT,
		Color.WHITE if is_3d else TycoonStyle.INK,
		15, 10, 4, 1 if is_3d else 0
	)

	if animate:
		AudioManager.play_sfx("sfx_tab_switch")
		var active_view: Control = _view_3d if is_3d else _view_2d
		active_view.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(active_view, "modulate:a", 1.0, 0.22)
	if _selected_slot >= 0 and _popover.visible:
		_open_plot_popover(_selected_slot)


func _on_layer_pressed(layer_id: String) -> void:
	if not _manager.is_layer_unlocked(layer_id):
		AudioManager.play_sfx("sfx_answer_wrong_soft")
		_show_toast(IC_LOCK, "Buka lapisan ini dulu lewat Meja Riset Ekologi.")
		return
	if _manager.current_layer == layer_id:
		return
	AudioManager.play_sfx("sfx_layer_zoom")
	_manager.current_layer = layer_id
	_selected_slot = -1
	_popover.visible = false
	_view_2d.set_selected_slot(-1)
	_view_3d.set_selected_slot(-1)
	_view_2d.rebuild()
	_view_3d.rebuild()
	_refresh_layer_tabs()


func _set_active_panel(panel_id: String) -> void:
	_active_panel = panel_id
	_bottom_drawer.visible = panel_id == "tanam" or panel_id == "fasilitas"
	_modal_scrim.visible = panel_id == "riset" or panel_id == "satwa"
	_view_2d.set_show_water_aura(panel_id == "fasilitas")
	_view_3d.set_show_water_aura(panel_id == "fasilitas")

	if _modal_scrim.visible:
		_popover.visible = false

	if panel_id == "tanam":
		_populate_tanam_drawer()
	elif panel_id == "fasilitas":
		_populate_fasilitas_drawer()
	elif panel_id == "riset":
		_populate_research_modal()
	elif panel_id == "satwa":
		_populate_fauna_modal()

	_refresh_dock_styles()


func _on_plot_clicked(slot_idx: int) -> void:
	AudioManager.play_sfx("sfx_card_click")
	if not _manager.is_slot_unlocked(slot_idx):
		var req_lv := int(_manager.config["plots"][slot_idx].get("unlock_level", 2))
		_show_toast(IC_LOCK, "Petak ini terbuka otomatis saat Suaka mencapai Lv. %d." % req_lv)
		return

	_selected_slot = slot_idx
	_view_2d.set_selected_slot(slot_idx)
	_view_3d.set_selected_slot(slot_idx)

	var entry := _manager.get_plot_entry(_manager.current_layer, slot_idx)
	if entry.is_empty():
		_popover.visible = false
		if _active_panel != "tanam" and _active_panel != "fasilitas":
			_set_active_panel("tanam")
		else:
			_refresh_active_panel()
	else:
		_open_plot_popover(slot_idx)


func _on_fauna_clicked(fauna_id: String) -> void:
	var info: Dictionary = _manager.fauna_by_id.get(fauna_id, {})
	if info.is_empty():
		return
	AudioManager.play_vo(str(info.get("vo", "")))
	_show_toast(ThemeHelper.load_visual(str(info.get("svg", ""))), "%s • %s" % [str(info["name"]), str(info["buff_text"])])


func _on_harvest_bubble(layer_id: String, slot_idx: int, amount: int) -> void:
	if layer_id == _manager.current_layer:
		_view_2d.spawn_harvest_bubble(slot_idx, amount)


func _on_harvest_clicked(amount: int) -> void:
	AudioManager.play_sfx("sfx_answer_correct_ting")
	_manager.collect_harvest_bonus(amount)


func _on_plot_updated(_layer_id: String, _slot_idx: int) -> void:
	_view_2d.rebuild()
	_view_3d.rebuild()
	_refresh_all()
	if _selected_slot >= 0 and _popover.visible:
		_open_plot_popover(_selected_slot)


func _on_fauna_arrived(info: Dictionary) -> void:
	AudioManager.play_sfx("sfx_badge_unlock")
	_view_2d.rebuild()
	_view_3d.rebuild()
	_show_toast(
		ThemeHelper.load_visual(str(info.get("svg", ""))),
		"%s berkunjung! Bantuan aktif: %s" % [str(info["name"]), str(info["buff_text"])]
	)
	_refresh_all()


func _open_plot_popover(slot_idx: int) -> void:
	var entry := _manager.get_plot_entry(_manager.current_layer, slot_idx)
	if entry.is_empty():
		_popover.visible = false
		return

	for ch in _popover_vbox.get_children():
		ch.queue_free()

	var kind := str(entry.get("kind", ""))
	if kind == "tree":
		var tid := str(entry["id"])
		var lv := int(entry.get("level", 1))
		var info: Dictionary = _manager.trees_by_id.get(tid, {})
		var max_lv := int(info.get("max_level", 5))

		var head := HBoxContainer.new()
		_popover_vbox.add_child(head)

		var name_lbl := Label.new()
		name_lbl.text = str(info.get("name", "Pohon"))
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", TycoonStyle.INK)
		head.add_child(name_lbl)

		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(sp)

		var lv_tag := PanelContainer.new()
		lv_tag.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.HONEY_BG, TycoonStyle.HONEY_BORDER, 1, 10, 7, 2))
		var lv_lbl := Label.new()
		lv_lbl.text = "Lv. %d / %d" % [lv, max_lv]
		lv_lbl.add_theme_font_size_override("font_size", 11)
		lv_lbl.add_theme_color_override("font_color", Color("#6C4E12"))
		lv_tag.add_child(lv_lbl)
		head.add_child(lv_tag)

		var stat_box := PanelContainer.new()
		stat_box.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PAPER_CARD, TycoonStyle.BORDER_SOFT, 1, 12, 10, 8))
		_popover_vbox.add_child(stat_box)

		var scol := VBoxContainer.new()
		scol.add_theme_constant_override("separation", 4)
		stat_box.add_child(scol)

		var cur_rate := _manager.get_plot_energy_rate(_manager.current_layer, slot_idx)
		var next_rate := _manager.get_plot_energy_rate(_manager.current_layer, slot_idx, mini(lv + 1, max_lv))
		var rate_txt := "+%.0f/dtk" % cur_rate if lv >= max_lv else "+%.0f → +%.0f/dtk" % [cur_rate, next_rate]
		_add_kv_row(scol, "Energi Hijau", rate_txt, TycoonStyle.MOSS_DEEP)

		var synergies: Array[String] = []
		if _manager.is_plot_in_water_aura(_manager.current_layer, slot_idx):
			synergies.append("Aura Air")
		if _manager.get_facility_count("rumah_kompos") > 0:
			synergies.append("Kompos -15%")
		if _manager.visited_fauna.has("tapir"):
			synergies.append("Tapir -15%")
		_add_kv_row(scol, "Sinergi Aktif", "Belum ada" if synergies.is_empty() else ", ".join(synergies), TycoonStyle.CANOPY)

		if lv < max_lv:
			var cost := _manager.get_tree_upgrade_cost(tid, lv)
			var up_btn := Button.new()
			up_btn.text = "Upgrade ke Lv. %d  •  %d" % [lv + 1, cost]
			up_btn.icon = IC_ENERGI
			up_btn.expand_icon = true
			up_btn.disabled = _manager.energy < float(cost)
			up_btn.add_theme_font_size_override("font_size", 13)
			TycoonStyle.apply_button(up_btn, TycoonStyle.CANOPY, TycoonStyle.CANOPY_HOVER, TycoonStyle.MOSS_DEEP, Color.WHITE, 12, 12, 8, 2)
			up_btn.pressed.connect(func() -> void:
				if _manager.upgrade_plot(_manager.current_layer, slot_idx):
					AudioManager.play_sfx("sfx_sprout_grow")
			)
			_popover_vbox.add_child(up_btn)
		else:
			var max_lbl := Label.new()
			max_lbl.text = "Pohon sudah tumbuh maksimal"
			max_lbl.add_theme_font_size_override("font_size", 12)
			max_lbl.add_theme_color_override("font_color", TycoonStyle.MOSS_DEEP)
			max_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_popover_vbox.add_child(max_lbl)
	else:
		var fid := str(entry["id"])
		var finfo: Dictionary = _manager.facilities_by_id.get(fid, {})
		var name_lbl := Label.new()
		name_lbl.text = str(finfo.get("name", "Fasilitas"))
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", TycoonStyle.INK)
		_popover_vbox.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(finfo.get("desc", ""))
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_popover_vbox.add_child(desc_lbl)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.add_theme_font_size_override("font_size", 11)
	TycoonStyle.apply_button(close_btn, TycoonStyle.PAPER_SOFT, TycoonStyle.PAPER_CARD, TycoonStyle.BORDER_SOFT, TycoonStyle.INK_MUTED, 10, 8, 4, 1)
	close_btn.pressed.connect(func() -> void:
		_popover.visible = false
		_selected_slot = -1
		_view_2d.set_selected_slot(-1)
		_view_3d.set_selected_slot(-1)
	)
	_popover_vbox.add_child(close_btn)

	_popover.visible = true
	_popover.reset_size()
	var anchor := _view_3d.get_plot_screen_pos(slot_idx) if _manager.view_mode == "3d" else _view_2d.get_plot_screen_pos(slot_idx)
	var px := clampf(anchor.x - _popover.size.x * 0.5, 24.0, size.x - _popover.size.x - 24.0)
	var py := clampf(anchor.y - _popover.size.y - 84.0, 118.0, size.y - _popover.size.y - 100.0)
	_popover.position = Vector2(px, py)


func _add_kv_row(parent: VBoxContainer, key_txt: String, val_txt: String, val_col: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var k := Label.new()
	k.text = key_txt
	k.add_theme_font_size_override("font_size", 11)
	k.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
	row.add_child(k)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var v := Label.new()
	v.text = val_txt
	v.add_theme_font_size_override("font_size", 12)
	v.add_theme_color_override("font_color", val_col)
	row.add_child(v)


func _populate_tanam_drawer() -> void:
	_drawer_title_lbl.text = "Pilih Bibit untuk Petak Kosong"
	_drawer_sub_lbl.text = "Klik petak bertanda + atau langsung tekan Tanam"
	for ch in _drawer_cards_row.get_children():
		ch.queue_free()

	for tree_info in _manager.config.get("trees", []):
		var tid := str(tree_info["id"])
		var unlocked := _manager.has_research(str(tree_info.get("research_req", "")))
		var cost := _manager.get_tree_plant_cost(tid)
		var can_afford := _manager.energy >= float(cost)
		var target_slot := _resolve_empty_target_slot()

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", TycoonStyle.make_box(
			TycoonStyle.PAPER_CARD if unlocked else TycoonStyle.PAPER_SOFT,
			TycoonStyle.BORDER_SOFT, 1, 14, 10, 8
		))
		_drawer_cards_row.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var thumb := PanelContainer.new()
		thumb.custom_minimum_size = Vector2(48, 48)
		thumb.add_theme_stylebox_override("panel", TycoonStyle.make_box(Color("#EDF5E5") if unlocked else TycoonStyle.PAPER_LOCKED, Color.TRANSPARENT, 0, 10, 4, 4))
		var img := TextureRect.new()
		img.texture = ThemeHelper.load_visual(str(tree_info["icon_svg"]))
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not unlocked:
			img.modulate.a = 0.45
		thumb.add_child(img)
		row.add_child(thumb)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		row.add_child(col)

		var title := Label.new()
		title.text = str(tree_info["name"])
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", TycoonStyle.INK if unlocked else TycoonStyle.INK_MUTED)
		col.add_child(title)

		var meta := Label.new()
		meta.text = str(tree_info["meta"])
		meta.add_theme_font_size_override("font_size", 10)
		meta.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		col.add_child(meta)

		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 11)
		if not unlocked:
			btn.text = "Riset Botani"
			btn.icon = IC_LOCK
			btn.expand_icon = true
			TycoonStyle.apply_button(btn, TycoonStyle.PAPER_LOCKED, TycoonStyle.PAPER_SOFT, TycoonStyle.BORDER_SOFT, TycoonStyle.INK_MUTED, 8, 8, 3, 1)
			btn.pressed.connect(func() -> void: _set_active_panel("riset"))
		else:
			btn.text = "Tanam • %d" % cost
			btn.icon = IC_ENERGI
			btn.expand_icon = true
			btn.disabled = not can_afford or target_slot < 0
			TycoonStyle.apply_button(btn, TycoonStyle.CANOPY, TycoonStyle.CANOPY_HOVER, TycoonStyle.MOSS_DEEP, Color.WHITE, 8, 8, 3, 1)
			btn.pressed.connect(func() -> void:
				var slot := _resolve_empty_target_slot()
				if slot >= 0 and _manager.plant_tree(_manager.current_layer, slot, tid):
					AudioManager.play_sfx("sfx_sprout_grow")
					_selected_slot = slot
					_view_2d.set_selected_slot(slot)
					_view_3d.set_selected_slot(slot)
					_populate_tanam_drawer()
			)
		col.add_child(btn)


func _populate_fasilitas_drawer() -> void:
	_drawer_title_lbl.text = "Fasilitas Pendukung Pertumbuhan"
	_drawer_sub_lbl.text = "Mempercepat energi, menekan biaya, dan menghasilkan Poin Riset otomatis"
	for ch in _drawer_cards_row.get_children():
		ch.queue_free()

	for fac_info in _manager.config.get("facilities", []):
		var fid := str(fac_info["id"])
		var unlocked := _manager.has_research(str(fac_info.get("research_req", "")))
		var cur_count := _manager.get_facility_count(fid)
		var max_count := int(fac_info.get("max_count", 1))
		var is_max := cur_count >= max_count
		var cost := _manager.get_facility_cost(fid)
		var target_slot := _resolve_empty_target_slot()

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", TycoonStyle.make_box(
			TycoonStyle.PAPER_CARD if unlocked else TycoonStyle.PAPER_SOFT,
			TycoonStyle.BORDER_SOFT, 1, 14, 10, 8
		))
		_drawer_cards_row.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var thumb := PanelContainer.new()
		thumb.custom_minimum_size = Vector2(48, 48)
		thumb.add_theme_stylebox_override("panel", TycoonStyle.make_box(Color("#EEF5EC") if unlocked else TycoonStyle.PAPER_LOCKED, Color.TRANSPARENT, 0, 10, 4, 4))
		var img := TextureRect.new()
		img.texture = ThemeHelper.load_visual(str(fac_info["svg"]))
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not unlocked:
			img.modulate.a = 0.45
		thumb.add_child(img)
		row.add_child(thumb)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		row.add_child(col)

		var title := Label.new()
		title.text = "%s (%d/%d)" % [str(fac_info["name"]), cur_count, max_count]
		title.add_theme_font_size_override("font_size", 12)
		title.add_theme_color_override("font_color", TycoonStyle.INK if unlocked else TycoonStyle.INK_MUTED)
		col.add_child(title)

		var desc := Label.new()
		desc.text = str(fac_info["desc"])
		desc.add_theme_font_size_override("font_size", 10)
		desc.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		col.add_child(desc)

		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 11)
		if not unlocked:
			btn.text = "Riset Ekologi"
			btn.icon = IC_LOCK
			btn.expand_icon = true
			TycoonStyle.apply_button(btn, TycoonStyle.PAPER_LOCKED, TycoonStyle.PAPER_SOFT, TycoonStyle.BORDER_SOFT, TycoonStyle.INK_MUTED, 8, 8, 3, 1)
			btn.pressed.connect(func() -> void: _set_active_panel("riset"))
		elif is_max:
			btn.text = "Sudah Maksimal"
			btn.disabled = true
			TycoonStyle.apply_button(btn, TycoonStyle.MOSS_BG, TycoonStyle.MOSS_BG, TycoonStyle.BORDER_SOFT, TycoonStyle.MOSS_DEEP, 8, 8, 3, 1)
		else:
			btn.text = "Bangun • %d" % cost
			btn.icon = IC_ENERGI
			btn.expand_icon = true
			btn.disabled = _manager.energy < float(cost) or target_slot < 0
			TycoonStyle.apply_button(btn, TycoonStyle.CANOPY, TycoonStyle.CANOPY_HOVER, TycoonStyle.MOSS_DEEP, Color.WHITE, 8, 8, 3, 1)
			btn.pressed.connect(func() -> void:
				var slot := _resolve_empty_target_slot()
				if slot >= 0 and _manager.build_facility(_manager.current_layer, slot, fid):
					AudioManager.play_sfx("sfx_check_draw")
					_selected_slot = slot
					_view_2d.set_selected_slot(slot)
					_view_3d.set_selected_slot(slot)
					_populate_fasilitas_drawer()
			)
		col.add_child(btn)


func _populate_research_modal() -> void:
	for ch in _modal_content.get_children():
		ch.queue_free()

	_add_modal_header(
		"Meja Riset Ekologi",
		"Gunakan Poin Riset untuk membuka spesies pohon baru, lapisan habitat, dan teknologi konservasi.",
		"%d Poin Riset" % int(floor(_manager.research_points)),
		TycoonStyle.WATER_BG,
		TycoonStyle.WATER_DARK
	)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_modal_content.add_child(tabs)

	for pair in [["botani", "Riset Botani (Pohon)"], ["habitat", "Lapisan Habitat (4 Zona)"], ["konservasi", "Teknologi Konservasi"]]:
		var cid: String = pair[0]
		var active := cid == _research_cat
		var tbtn := Button.new()
		tbtn.text = str(pair[1])
		tbtn.add_theme_font_size_override("font_size", 12)
		TycoonStyle.apply_button(
			tbtn,
			TycoonStyle.CANOPY if active else TycoonStyle.PAPER_SOFT,
			TycoonStyle.CANOPY_HOVER if active else TycoonStyle.PAPER_CARD,
			TycoonStyle.MOSS_DEEP if active else TycoonStyle.BORDER_SOFT,
			Color.WHITE if active else TycoonStyle.INK,
			12, 14, 6, 1
		)
		tbtn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_tab_switch")
			_research_cat = cid
			_selected_research_id = ""
			_populate_research_modal()
		)
		tabs.add_child(tbtn)

	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PAPER_SOFT, TycoonStyle.BORDER_SOFT, 1, 16, 16, 16))
	_modal_content.add_child(board)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	board.add_child(grid)

	var items: Array = []
	for r in _manager.config.get("research", []):
		if str(r.get("category", "")) == _research_cat:
			items.append(r)

	if _selected_research_id.is_empty() and not items.is_empty():
		_selected_research_id = str(items[0]["id"])
		for it in items:
			if not _manager.has_research(str(it["id"])):
				_selected_research_id = str(it["id"])
				break

	for r in items:
		var rid := str(r["id"])
		var done := _manager.completed_research.has(rid)
		var req := str(r.get("requires", ""))
		var unlocked_req := req.is_empty() or _manager.completed_research.has(req)
		var selected := rid == _selected_research_id

		var border_col := TycoonStyle.HONEY_BORDER if selected else (TycoonStyle.CANOPY if done else (TycoonStyle.WATER_DARK if unlocked_req else TycoonStyle.BORDER_SOFT))
		var bg_col := TycoonStyle.PAPER_CARD if (done or unlocked_req) else TycoonStyle.PAPER_LOCKED

		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(360, 88)
		TycoonStyle.apply_button(card, bg_col, TycoonStyle.PAPER_CARD, border_col, TycoonStyle.INK, 14, 12, 10, 2 if selected else 1)
		card.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_btn_click")
			_selected_research_id = rid
			_populate_research_modal()
		)
		grid.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.offset_left = 10
		hbox.offset_right = -10
		hbox.offset_top = 8
		hbox.offset_bottom = -8
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var thumb := TextureRect.new()
		thumb.texture = ThemeHelper.load_visual(str(r["icon"]))
		thumb.custom_minimum_size = Vector2(54, 54)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not unlocked_req and not done:
			thumb.modulate.a = 0.4
		hbox.add_child(thumb)

		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.alignment = BoxContainer.ALIGNMENT_CENTER
		info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_col.add_theme_constant_override("separation", 3)
		hbox.add_child(info_col)

		var title := Label.new()
		title.text = str(r["name"])
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", TycoonStyle.INK if (done or unlocked_req) else TycoonStyle.INK_MUTED)
		info_col.add_child(title)

		var sub := Label.new()
		sub.text = str(r["short"])
		sub.add_theme_font_size_override("font_size", 11)
		sub.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		info_col.add_child(sub)

		var status_lbl := Label.new()
		if done:
			status_lbl.text = "Selesai"
			status_lbl.add_theme_color_override("font_color", TycoonStyle.MOSS_DEEP)
		elif unlocked_req:
			status_lbl.text = "%d Poin Riset" % int(r["cost"])
			status_lbl.add_theme_color_override("font_color", TycoonStyle.WATER_DARK)
		else:
			status_lbl.text = "Terkunci"
			status_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		status_lbl.add_theme_font_size_override("font_size", 11)
		info_col.add_child(status_lbl)

	# Selected research footer detail + CTA
	var sel: Dictionary = _manager.research_by_id.get(_selected_research_id, {})
	if not sel.is_empty():
		var foot := PanelContainer.new()
		foot.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.PAPER_CARD, TycoonStyle.HONEY_BORDER, 2, 14, 14, 10))
		_modal_content.add_child(foot)

		var frow := HBoxContainer.new()
		frow.add_theme_constant_override("separation", 12)
		foot.add_child(frow)

		var fcol := VBoxContainer.new()
		fcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fcol.add_theme_constant_override("separation", 3)
		frow.add_child(fcol)

		var ftitle := Label.new()
		ftitle.text = str(sel["name"])
		ftitle.add_theme_font_size_override("font_size", 15)
		ftitle.add_theme_color_override("font_color", TycoonStyle.INK)
		fcol.add_child(ftitle)

		var fdesc := Label.new()
		fdesc.text = str(sel["detail"])
		fdesc.add_theme_font_size_override("font_size", 12)
		fdesc.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		fdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fcol.add_child(fdesc)

		var done := _manager.completed_research.has(_selected_research_id)
		var cta := Button.new()
		cta.custom_minimum_size = Vector2(164, 42)
		cta.add_theme_font_size_override("font_size", 13)
		if done:
			cta.text = "Sudah Dikuasai"
			cta.disabled = true
			TycoonStyle.apply_button(cta, TycoonStyle.MOSS_BG, TycoonStyle.MOSS_BG, TycoonStyle.BORDER_SOFT, TycoonStyle.MOSS_DEEP, 12, 14, 8, 1)
		else:
			cta.text = "Riset • %d Poin" % int(sel["cost"])
			cta.icon = IC_RISET
			cta.expand_icon = true
			cta.disabled = not _manager.can_research(_selected_research_id)
			TycoonStyle.apply_button(cta, TycoonStyle.CANOPY, TycoonStyle.CANOPY_HOVER, TycoonStyle.MOSS_DEEP, Color.WHITE, 12, 14, 8, 2)
			cta.pressed.connect(func() -> void:
				if _manager.start_research(_selected_research_id):
					AudioManager.play_sfx("sfx_badge_unlock")
					_refresh_all()
					_populate_research_modal()
			)
		frow.add_child(cta)


func _populate_fauna_modal() -> void:
	for ch in _modal_content.get_children():
		ch.queue_free()

	_add_modal_header(
		"Buku Satwa Suaka",
		"Satwa hadir otomatis saat habitatnya terpenuhi dan membantu pertumbuhan hutanmu.",
		"%d / 6 Satwa Berkunjung" % _manager.visited_fauna.size(),
		TycoonStyle.MOSS_BG,
		TycoonStyle.MOSS_DEEP
	)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_modal_content.add_child(grid)

	for f_info in _manager.config.get("fauna", []):
		var fid := str(f_info["id"])
		var found := _manager.visited_fauna.has(fid)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", TycoonStyle.make_box(
			TycoonStyle.PAPER_CARD if found else TycoonStyle.PAPER_SOFT,
			TycoonStyle.INK if found else TycoonStyle.BORDER_SOFT,
			2 if found else 1, 16, 12, 10
		))
		grid.add_child(card)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		card.add_child(col)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		col.add_child(top)

		var circle := PanelContainer.new()
		circle.custom_minimum_size = Vector2(58, 58)
		circle.add_theme_stylebox_override("panel", TycoonStyle.make_box(Color(str(f_info["bg_hex"])), TycoonStyle.BORDER_SOFT, 1, 29, 4, 4))
		var img := TextureRect.new()
		img.texture = ThemeHelper.load_visual(str(f_info["svg"]))
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not found:
			img.modulate = Color(0.45, 0.40, 0.35, 0.32)
		circle.add_child(img)
		top.add_child(circle)

		var meta := VBoxContainer.new()
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta.alignment = BoxContainer.ALIGNMENT_CENTER
		meta.add_theme_constant_override("separation", 2)
		top.add_child(meta)

		var layer_lbl := Label.new()
		layer_lbl.text = str(f_info["layer"])
		layer_lbl.add_theme_font_size_override("font_size", 10)
		layer_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		meta.add_child(layer_lbl)

		var name_lbl := Label.new()
		name_lbl.text = str(f_info["name"]) if found else "??? (%s)" % str(f_info["layer"])
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", TycoonStyle.INK if found else TycoonStyle.INK_MUTED)
		meta.add_child(name_lbl)

		var sci_lbl := Label.new()
		sci_lbl.text = str(f_info["scientific"]) if found else "Belum berkunjung"
		sci_lbl.add_theme_font_size_override("font_size", 10)
		sci_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		meta.add_child(sci_lbl)

		var hint_lbl := Label.new()
		hint_lbl.text = str(f_info["desc"]) if found else str(f_info["hint"])
		hint_lbl.add_theme_font_size_override("font_size", 11)
		hint_lbl.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(hint_lbl)

		var buff := PanelContainer.new()
		buff.add_theme_stylebox_override("panel", TycoonStyle.make_box(TycoonStyle.MOSS_BG if found else TycoonStyle.PAPER_LOCKED, Color.TRANSPARENT, 0, 10, 8, 4))
		var b_lbl := Label.new()
		b_lbl.text = "Bantuan: %s" % str(f_info["buff_text"])
		b_lbl.add_theme_font_size_override("font_size", 11)
		b_lbl.add_theme_color_override("font_color", TycoonStyle.MOSS_DEEP if found else TycoonStyle.INK_MUTED)
		buff.add_child(b_lbl)
		col.add_child(buff)


func _add_modal_header(title: String, subtitle: String, pill_text: String, pill_bg: Color, pill_col: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_modal_content.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)

	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", TycoonStyle.INK)
	left.add_child(t)

	var s := Label.new()
	s.text = subtitle
	s.add_theme_font_size_override("font_size", 12)
	s.add_theme_color_override("font_color", TycoonStyle.INK_MUTED)
	left.add_child(s)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", TycoonStyle.make_box(pill_bg, pill_col, 1, 16, 12, 5))
	var b_lbl := Label.new()
	b_lbl.text = pill_text
	b_lbl.add_theme_font_size_override("font_size", 12)
	b_lbl.add_theme_color_override("font_color", pill_col)
	badge.add_child(b_lbl)
	row.add_child(badge)

	var close := Button.new()
	close.text = "X"
	close.custom_minimum_size = Vector2(34, 34)
	close.add_theme_font_size_override("font_size", 13)
	TycoonStyle.apply_button(close, TycoonStyle.PAPER_SOFT, TycoonStyle.PAPER_CARD, TycoonStyle.INK, TycoonStyle.INK, 11, 6, 4, 2)
	close.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_set_active_panel("")
	)
	row.add_child(close)


func _resolve_empty_target_slot() -> int:
	if _selected_slot >= 0 and _manager.is_slot_unlocked(_selected_slot) and _manager.get_plot_entry(_manager.current_layer, _selected_slot).is_empty():
		return _selected_slot
	return _manager.find_first_empty_slot(_manager.current_layer)


func _refresh_all() -> void:
	_refresh_hud_numbers()
	_refresh_layer_tabs()
	_refresh_dock_styles()
	_refresh_active_panel()


func _refresh_hud_numbers() -> void:
	_energy_val_lbl.text = str(int(floor(_manager.energy)))
	_energy_rate_lbl.text = "+%.0f/dtk" % _manager.get_energy_per_sec()
	_research_val_lbl.text = str(int(floor(_manager.research_points)))
	_research_rate_lbl.text = "+%.1f/mnt" % _manager.get_research_per_min()
	_level_badge_lbl.text = "Lv. %d" % _manager.get_sanctuary_level()
	_level_bar.value = _manager.get_level_progress_ratio() * 100.0
	_satwa_count_lbl.text = "%d/6" % _manager.visited_fauna.size()


func _refresh_layer_tabs() -> void:
	for lid_raw in _layer_buttons.keys():
		var lid := str(lid_raw)
		var btn := _layer_buttons[lid] as Button
		var active := lid == _manager.current_layer
		var unlocked := _manager.is_layer_unlocked(lid)
		btn.icon = null if unlocked else IC_LOCK
		btn.expand_icon = false
		btn.add_theme_constant_override("icon_max_width", 14)
		if active:
			TycoonStyle.apply_button(btn, TycoonStyle.CANOPY, TycoonStyle.CANOPY_HOVER, TycoonStyle.MOSS_DEEP, Color.WHITE, 16, 12, 4, 1)
		elif unlocked:
			TycoonStyle.apply_button(btn, Color.TRANSPARENT, TycoonStyle.PAPER_SOFT, Color.TRANSPARENT, TycoonStyle.INK, 16, 12, 4, 0)
		else:
			TycoonStyle.apply_button(btn, Color.TRANSPARENT, TycoonStyle.PAPER_SOFT, Color.TRANSPARENT, Color("#9A8573"), 16, 12, 4, 0)


func _refresh_dock_styles() -> void:
	for pid_raw in _dock_buttons.keys():
		var pid := str(pid_raw)
		var btn := _dock_buttons[pid] as Button
		var active := pid == _active_panel
		TycoonStyle.apply_button(
			btn,
			TycoonStyle.CANOPY if active else TycoonStyle.PAPER_SOFT,
			TycoonStyle.CANOPY_HOVER if active else TycoonStyle.PAPER_CARD,
			TycoonStyle.MOSS_DEEP if active else TycoonStyle.BORDER_SOFT,
			Color.WHITE if active else TycoonStyle.INK,
			14, 12, 6, 2 if active else 1
		)


func _refresh_active_panel() -> void:
	if _active_panel == "tanam":
		_populate_tanam_drawer()
	elif _active_panel == "fasilitas":
		_populate_fasilitas_drawer()


func _sync_sound_icon(muted: bool) -> void:
	if _sound_btn:
		_sound_btn.icon = IC_SOUND_OFF if muted else IC_SOUND


func _show_toast(icon_tex: Texture2D, msg: String) -> void:
	_toast_icon.texture = icon_tex
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(3.4)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)
