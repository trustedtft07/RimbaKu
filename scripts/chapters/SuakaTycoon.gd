extends Control

const DRAWER_CARD_SCENE := preload("res://scenes/tycoon/TycoonDrawerCard.tscn")
const RESEARCH_CARD_SCENE := preload("res://scenes/tycoon/TycoonResearchCard.tscn")
const FAUNA_CARD_SCENE := preload("res://scenes/tycoon/TycoonFaunaCard.tscn")

@onready var manager: TycoonManager = $TycoonManager
@onready var world_view: TycoonView2D = $WorldView

# Top Bar
@onready var btn_home: Button = $TopBar/HomeBtn
@onready var lbl_energy: Label = $TopBar/EnergyPill/Row/EnergyLabel
@onready var lbl_energy_rate: Label = $TopBar/EnergyPill/Row/EnergyRateLabel
@onready var lbl_research: Label = $TopBar/ResearchPill/Row/ResearchLabel
@onready var lbl_research_rate: Label = $TopBar/ResearchPill/Row/ResearchRateLabel
@onready var zone_buttons_row: Control = $TopBar/ZoneSwitcher/Row
@onready var lbl_progress: Label = $TopBar/ProgressPill/Row/ProgressLabel
@onready var btn_sound: Button = $TopBar/SoundBtn

# Bottom Dock
@onready var btn_dock_tanam: Button = $BottomDockWrap/DockCenter/DockPanel/Row/TanamBtn
@onready var btn_dock_fasilitas: Button = $BottomDockWrap/DockCenter/DockPanel/Row/FasilitasBtn
@onready var btn_dock_riset: Button = $BottomDockWrap/DockCenter/DockPanel/Row/RisetBtn
@onready var btn_dock_satwa: Button = $BottomDockWrap/DockCenter/DockPanel/Row/SatwaBtn
@onready var scroll_rail: HSlider = $BottomDockWrap/RailCenter/ScrollRail

# Drawer
@onready var drawer_panel: Panel = $DrawerPanel
@onready var drawer_title: Label = $DrawerPanel/VBox/Header/DrawerTitle
@onready var drawer_tabs_box: Control = $DrawerPanel/VBox/Header/LayerTabs
@onready var btn_close_drawer: Button = $DrawerPanel/VBox/Header/CloseDrawerBtn
@onready var drawer_cards_box: HBoxContainer = $DrawerPanel/VBox/CardsScroll/CardsBox

# Inspector
@onready var inspector_panel: Panel = $InspectorPanel
@onready var insp_title: Label = $InspectorPanel/VBox/Header/TitleLabel
@onready var insp_close_btn: Button = $InspectorPanel/VBox/Header/CloseBtn
@onready var insp_desc: Label = $InspectorPanel/VBox/DescLabel
@onready var insp_unlock_btn: Button = $InspectorPanel/VBox/UnlockSlotBtn
@onready var insp_actions_row: Control = $InspectorPanel/VBox/ActionsRow
@onready var insp_upgrade_btn: Button = $InspectorPanel/VBox/ActionsRow/UpgradeBtn
@onready var insp_remove_btn: Button = $InspectorPanel/VBox/ActionsRow/RemoveBtn

# Modal Overlay & Views
@onready var modal_backdrop: ColorRect = $ModalBackdrop
@onready var modal_title: Label = $ModalBackdrop/Center/ModalCard/VBox/Header/ModalTitle
@onready var btn_close_modal: Button = $ModalBackdrop/Center/ModalCard/VBox/Header/CloseModalBtn
@onready var research_scroll: ScrollContainer = $ModalBackdrop/Center/ModalCard/VBox/ResearchScroll
@onready var research_grid: GridContainer = $ModalBackdrop/Center/ModalCard/VBox/ResearchScroll/ResearchGrid
@onready var fauna_scroll: ScrollContainer = $ModalBackdrop/Center/ModalCard/VBox/FaunaScroll
@onready var fauna_grid: GridContainer = $ModalBackdrop/Center/ModalCard/VBox/FaunaScroll/FaunaGrid
@onready var zone_body: Control = $ModalBackdrop/Center/ModalCard/VBox/ZoneBody
@onready var zone_info_label: Label = $ModalBackdrop/Center/ModalCard/VBox/ZoneBody/InfoLabel
@onready var zone_req_label: Label = $ModalBackdrop/Center/ModalCard/VBox/ZoneBody/ReqLabel
@onready var zone_cost_label: Label = $ModalBackdrop/Center/ModalCard/VBox/ZoneBody/CostLabel
@onready var zone_open_btn: Button = $ModalBackdrop/Center/ModalCard/VBox/ZoneBody/BtnRow/OpenZoneBtn
@onready var zone_go_riset_btn: Button = $ModalBackdrop/Center/ModalCard/VBox/ZoneBody/BtnRow/GoResearchBtn
@onready var victory_body: Control = $ModalBackdrop/Center/ModalCard/VBox/VictoryBody
@onready var victory_ok_btn: Button = $ModalBackdrop/Center/ModalCard/VBox/VictoryBody/TextCol/OkBtn

# Toast
@onready var toast_panel: Panel = $ToastPanel
@onready var toast_label: Label = $ToastPanel/ToastLabel

var _updating_slider: bool = false
var active_drawer: String = ""
var active_flora_layer: String = "lantai"
var selected_slot_id: String = ""
var active_modal: String = ""
var _pending_zone_id: String = ""
var _toast_tween: Tween


func _ready() -> void:
	AudioManager.play_bgm("bgm_tycoon")
	_wire_controls()
	world_view.bind_manager(manager)

	manager.state_changed.connect(_refresh_hud)
	manager.slot_updated.connect(_on_slot_updated)
	manager.zone_unlocked.connect(_on_zone_unlocked)
	manager.research_completed.connect(_on_research_completed)
	manager.fauna_arrived.connect(_on_fauna_arrived)
	manager.sanctuary_completed.connect(_show_victory_modal)
	manager.toast_requested.connect(_show_toast)

	_refresh_hud()
	_update_sound_icon()


func _exit_tree() -> void:
	if manager != null:
		manager.save_game()


func _wire_controls() -> void:
	world_view.slot_clicked.connect(_on_slot_clicked)
	world_view.zone_gate_clicked.connect(_open_zone_modal)
	world_view.fauna_tapped.connect(_on_fauna_tapped)
	world_view.scroll_changed.connect(_on_world_scrolled)

	btn_home.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		manager.save_game()
		SceneRouter.reset_to_hub()
	)
	btn_sound.pressed.connect(func() -> void:
		GameState.toggle_mute()
		_update_sound_icon()
	)

	var zones: Array = manager.config.get("zones", [])
	var zbtns := zone_buttons_row.get_children()
	for i in range(mini(zbtns.size(), zones.size())):
		var zidx := int(zones[i]["index"])
		var zid := String(zones[i]["id"])
		(zbtns[i] as Button).pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click")
			world_view.pan_to_zone(zidx)
			if not manager.is_zone_unlocked(zid):
				_open_zone_modal(zid)
		)

	btn_dock_tanam.pressed.connect(func() -> void: _toggle_drawer("tanam"))
	btn_dock_fasilitas.pressed.connect(func() -> void: _toggle_drawer("fasilitas"))
	btn_dock_riset.pressed.connect(_open_research_modal)
	btn_dock_satwa.pressed.connect(_open_fauna_modal)
	scroll_rail.value_changed.connect(func(v: float) -> void:
		if not _updating_slider:
			world_view.set_scroll_ratio(v)
	)

	btn_close_drawer.pressed.connect(_close_drawer)
	var tab_ids := ["lantai", "understory", "kanopi", "emergent"]
	var tabs := drawer_tabs_box.get_children()
	for i in range(mini(tabs.size(), tab_ids.size())):
		var zid: String = tab_ids[i]
		(tabs[i] as Button).pressed.connect(func() -> void:
			active_flora_layer = zid
			_populate_drawer()
		)

	insp_close_btn.pressed.connect(func() -> void:
		inspector_panel.visible = false
		selected_slot_id = ""
		world_view.set_selected_slot("")
	)
	insp_unlock_btn.pressed.connect(_on_inspector_unlock)
	insp_upgrade_btn.pressed.connect(_on_inspector_upgrade)
	insp_remove_btn.pressed.connect(_on_inspector_remove)

	modal_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_modal()
	)
	btn_close_modal.pressed.connect(_close_modal)
	zone_open_btn.pressed.connect(func() -> void:
		if not _pending_zone_id.is_empty():
			manager.unlock_zone(_pending_zone_id)
	)
	zone_go_riset_btn.pressed.connect(_open_research_modal)
	victory_ok_btn.pressed.connect(_close_modal)


func _refresh_hud() -> void:
	lbl_energy.text = "%s Energi" % TycoonStyle.format_num(manager.energy)
	lbl_energy_rate.text = "+%.1f/dtk" % manager.get_energy_per_sec()
	lbl_research.text = TycoonStyle.format_num(manager.research_points)
	lbl_research_rate.text = "+%.1f/mnt" % manager.get_research_per_min()
	lbl_progress.text = "Lv.%d · %d/%d" % [
		manager.get_sanctuary_level(),
		manager.get_unlocked_slot_count(),
		manager.get_total_slot_count()
	]
	btn_dock_satwa.text = "Satwa %d/%d" % [manager.unlocked_fauna.size(), manager.config.get("fauna", []).size()]

	var can_research := manager.has_affordable_research()
	TycoonStyle.style_pill_btn(
		btn_dock_riset,
		TycoonStyle.COL_AMBER_SOFT if can_research else TycoonStyle.COL_PAPER,
		TycoonStyle.COL_INK, TycoonStyle.COL_INK, 999, 14.0, 6.0
	)
	_refresh_zone_buttons(world_view.get_active_zone_index())


func _refresh_zone_buttons(active_idx: int) -> void:
	var zones: Array = manager.config.get("zones", [])
	var zbtns := zone_buttons_row.get_children()
	for i in range(mini(zbtns.size(), zones.size())):
		var zid := String(zones[i]["id"])
		var unlocked := manager.is_zone_unlocked(zid)
		var zb := zbtns[i] as Button
		if i == active_idx and unlocked:
			TycoonStyle.style_pill_btn(zb, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 10.0, 4.0)
		elif unlocked:
			TycoonStyle.style_pill_btn(zb, TycoonStyle.COL_SAND, TycoonStyle.COL_INK, TycoonStyle.COL_INK, 999, 10.0, 4.0)
		else:
			TycoonStyle.style_pill_btn(zb, TycoonStyle.COL_LOCKED, TycoonStyle.COL_INK_SOFT, TycoonStyle.COL_BORDER_SOFT, 999, 10.0, 4.0)


func _on_world_scrolled(ratio: float, active_idx: int) -> void:
	_updating_slider = true
	scroll_rail.value = ratio
	_updating_slider = false
	_refresh_zone_buttons(active_idx)


func _on_slot_clicked(slot_id: String) -> void:
	AudioManager.play_sfx("sfx_click")
	selected_slot_id = slot_id
	world_view.set_selected_slot(slot_id)

	var s: Dictionary = manager.slots[slot_id]
	if not bool(s["unlocked"]):
		_close_drawer()
		_show_inspector(slot_id)
		return

	if String(s["item_id"]).is_empty():
		inspector_panel.visible = false
		var stype := String(s["type"])
		if stype == "tanam":
			active_flora_layer = String(s["zone_id"])
			_open_drawer("tanam")
		elif stype == "fasilitas" or stype == "riset":
			_open_drawer("fasilitas")
		return

	_close_drawer()
	_show_inspector(slot_id)


func _on_slot_updated(slot_id: String) -> void:
	if inspector_panel.visible and selected_slot_id == slot_id:
		_show_inspector(slot_id)
	if not active_drawer.is_empty():
		_populate_drawer()
	_refresh_hud()


func _on_zone_unlocked(_zone_id: String) -> void:
	AudioManager.play_sfx("sfx_quiz_correct")
	_refresh_hud()
	if active_modal == "zone":
		_close_modal()
	if not active_drawer.is_empty():
		_populate_drawer()


func _on_research_completed(_research_id: String) -> void:
	AudioManager.play_sfx("sfx_quiz_correct")
	_refresh_hud()
	if active_modal == "research":
		_populate_research_modal()


func _on_fauna_arrived(_fauna_id: String) -> void:
	AudioManager.play_sfx("sfx_quiz_correct")
	_refresh_hud()


func _on_fauna_tapped(fauna_id: String) -> void:
	AudioManager.play_sfx("sfx_click")
	var fa: Dictionary = manager.fauna_by_id.get(fauna_id, {})
	if not fa.is_empty():
		_show_toast("%s · %s" % [String(fa["name"]), String(fa["bonus_text"])])


func _toggle_drawer(mode: String) -> void:
	AudioManager.play_sfx("sfx_click")
	if active_drawer == mode:
		_close_drawer()
		return
	if mode == "tanam":
		var zidx := world_view.get_active_zone_index()
		var zones: Array = manager.config.get("zones", [])
		if zidx < zones.size():
			active_flora_layer = String(zones[zidx]["id"])
	_open_drawer(mode)


func _open_drawer(mode: String) -> void:
	active_drawer = mode
	inspector_panel.visible = false
	drawer_panel.visible = true
	_populate_drawer()


func _close_drawer() -> void:
	active_drawer = ""
	drawer_panel.visible = false


func _populate_drawer() -> void:
	for c in drawer_cards_box.get_children():
		c.queue_free()

	var is_tanam := (active_drawer == "tanam")
	drawer_tabs_box.visible = is_tanam
	drawer_title.text = "Tanam Flora Endemik" if is_tanam else "Bangun Fasilitas & Riset"

	if is_tanam:
		var tab_ids := ["lantai", "understory", "kanopi", "emergent"]
		var tabs := drawer_tabs_box.get_children()
		for i in range(mini(tabs.size(), tab_ids.size())):
			var is_sel: bool = (tab_ids[i] == active_flora_layer)
			TycoonStyle.style_pill_btn(
				tabs[i] as Button,
				TycoonStyle.COL_CANOPY if is_sel else TycoonStyle.COL_SAND,
				TycoonStyle.COL_CARD if is_sel else TycoonStyle.COL_INK,
				TycoonStyle.COL_INK, 999, 10.0, 3.0
			)

		for f in manager.config.get("flora", []):
			if String(f["zone_id"]) != active_flora_layer:
				continue
			var fid := String(f["id"])
			var zid := String(f["zone_id"])
			var card := DRAWER_CARD_SCENE.instantiate()
			drawer_cards_box.add_child(card)
			card.setup_flora(f, manager.is_flora_available(fid), manager.get_plant_cost(fid, zid), func() -> void:
				_plant_from_drawer(fid, zid)
			)
	else:
		for fac in manager.config.get("facilities", []):
			var fac_id := String(fac["id"])
			var slot_type := String(fac["slot_type"])
			var card := DRAWER_CARD_SCENE.instantiate()
			drawer_cards_box.add_child(card)
			card.setup_facility(fac, manager.is_facility_available(fac_id), manager.get_facility_cost(fac_id), func() -> void:
				_build_from_drawer(fac_id, slot_type)
			)


func _plant_from_drawer(flora_id: String, zone_id: String) -> void:
	var target := selected_slot_id
	if target.is_empty() or not manager.slots.has(target):
		target = manager.find_first_empty_slot("tanam", zone_id)
	else:
		var s: Dictionary = manager.slots[target]
		if String(s["type"]) != "tanam" or String(s["zone_id"]) != zone_id or not String(s["item_id"]).is_empty() or not bool(s["unlocked"]):
			target = manager.find_first_empty_slot("tanam", zone_id)

	if target.is_empty():
		_show_toast("Semua lahan tanam terbuka di zona ini penuh. Buka lahan baru!")
		return

	if manager.plant_flora(target, flora_id):
		AudioManager.play_sfx("sfx_plant")
		selected_slot_id = target
		world_view.set_selected_slot(target)
		var pt: Dictionary = manager.slots[target]
		world_view.spawn_floating_text("Ditanam!", Vector2(float(pt["x"]), float(pt["y"]) - 90.0), TycoonStyle.COL_CANOPY_DEEP)
		_close_drawer()


func _build_from_drawer(fac_id: String, slot_type: String) -> void:
	var zidx := world_view.get_active_zone_index()
	var pref_zid := String(manager.config["zones"][zidx]["id"])
	var target := selected_slot_id
	if target.is_empty() or not manager.slots.has(target):
		target = manager.find_first_empty_slot(slot_type, pref_zid)
	else:
		var s: Dictionary = manager.slots[target]
		if String(s["type"]) != slot_type or not String(s["item_id"]).is_empty() or not bool(s["unlocked"]):
			target = manager.find_first_empty_slot(slot_type, pref_zid)

	if target.is_empty():
		_show_toast("Lahan Pos Riset penuh." if slot_type == "riset" else "Lahan fasilitas penuh. Buka lahan fasilitas baru!")
		return

	if manager.build_facility(target, fac_id):
		AudioManager.play_sfx("sfx_plant")
		selected_slot_id = target
		world_view.set_selected_slot(target)
		var pt: Dictionary = manager.slots[target]
		world_view.spawn_floating_text("Dibangun!", Vector2(float(pt["x"]), float(pt["y"]) - 90.0), TycoonStyle.COL_TEAL)
		_close_drawer()


func _show_inspector(slot_id: String) -> void:
	if not manager.slots.has(slot_id):
		inspector_panel.visible = false
		return

	var s: Dictionary = manager.slots[slot_id]
	var unlocked := bool(s["unlocked"])
	var item_id := String(s["item_id"])
	var stype := String(s["type"])

	if not unlocked:
		inspector_panel.visible = true
		insp_title.text = "Lahan Fasilitas" if stype == "fasilitas" else "Lahan Tanam"
		insp_desc.text = "Buka lahan ini untuk memperluas suaka."
		insp_desc.add_theme_color_override("font_color", TycoonStyle.COL_INK_SOFT)
		insp_unlock_btn.visible = true
		insp_unlock_btn.text = "Buka Lahan · %s E" % TycoonStyle.format_num(float(s["unlock_cost"]))
		TycoonStyle.style_pill_btn(insp_unlock_btn, TycoonStyle.COL_AMBER, TycoonStyle.COL_INK, TycoonStyle.COL_INK, 999, 14.0, 6.0)
		insp_actions_row.visible = false
		return

	if item_id.is_empty():
		inspector_panel.visible = false
		return

	inspector_panel.visible = true
	insp_unlock_btn.visible = false
	insp_actions_row.visible = true

	var lv := int(s["level"])
	var max_lv := 5
	if stype == "tanam" and manager.flora_by_id.has(item_id):
		var f: Dictionary = manager.flora_by_id[item_id]
		insp_title.text = "%s (Lv.%d)" % [String(f["name"]), lv]
		max_lv = int(f.get("max_level", 5))
		insp_desc.text = "+%.1f E/dtk · +%.1f Riset/mnt" % [manager.get_slot_energy_rate(slot_id), manager.get_slot_research_rate(slot_id)]
	elif manager.facilities_by_id.has(item_id):
		var fac: Dictionary = manager.facilities_by_id[item_id]
		insp_title.text = "%s (Lv.%d)" % [String(fac["name"]), lv]
		max_lv = int(fac.get("max_level", 3))
		insp_desc.text = String(fac["effect_short"])
	insp_desc.add_theme_color_override("font_color", TycoonStyle.COL_CANOPY_DEEP)

	var up_cost := manager.get_upgrade_cost(slot_id)
	if lv >= max_lv or up_cost <= 0:
		insp_upgrade_btn.text = "Level Maksimal"
		insp_upgrade_btn.disabled = true
	else:
		insp_upgrade_btn.text = "Upgrade · %s E" % TycoonStyle.format_num(float(up_cost))
		insp_upgrade_btn.disabled = false
		TycoonStyle.style_pill_btn(insp_upgrade_btn, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 10.0, 5.0)


func _on_inspector_unlock() -> void:
	if selected_slot_id.is_empty() or not manager.slots.has(selected_slot_id):
		return
	var s: Dictionary = manager.slots[selected_slot_id]
	if manager.unlock_slot(selected_slot_id):
		AudioManager.play_sfx("sfx_quiz_correct")
		inspector_panel.visible = false
		if String(s["type"]) == "tanam":
			active_flora_layer = String(s["zone_id"])
			_open_drawer("tanam")
		else:
			_open_drawer("fasilitas")


func _on_inspector_upgrade() -> void:
	if selected_slot_id.is_empty() or not manager.slots.has(selected_slot_id):
		return
	var s: Dictionary = manager.slots[selected_slot_id]
	if manager.upgrade_slot(selected_slot_id):
		AudioManager.play_sfx("sfx_quiz_correct")
		world_view.spawn_floating_text("Lv.%d!" % int(s["level"]), Vector2(float(s["x"]), float(s["y"]) - 100.0), TycoonStyle.COL_AMBER)


func _on_inspector_remove() -> void:
	if selected_slot_id.is_empty():
		return
	AudioManager.play_sfx("sfx_click")
	manager.remove_slot_item(selected_slot_id)
	inspector_panel.visible = false


func _set_modal_view(view_name: String) -> void:
	active_modal = view_name
	modal_backdrop.visible = true
	research_scroll.visible = (view_name == "research")
	fauna_scroll.visible = (view_name == "fauna")
	zone_body.visible = (view_name == "zone")
	victory_body.visible = (view_name == "victory")


func _open_research_modal() -> void:
	AudioManager.play_sfx("sfx_click")
	_close_drawer()
	inspector_panel.visible = false
	_set_modal_view("research")
	_populate_research_modal()


func _populate_research_modal() -> void:
	for c in research_grid.get_children():
		c.queue_free()
	modal_title.text = "Riset Ekologi · %s Poin Riset" % TycoonStyle.format_num(manager.research_points)

	for r in manager.config.get("research", []):
		var rid := String(r["id"])
		var card := RESEARCH_CARD_SCENE.instantiate()
		research_grid.add_child(card)
		card.setup(r, manager.completed_research.has(rid), manager.can_do_research(rid), func() -> void:
			manager.complete_research(rid)
		)


func _open_fauna_modal() -> void:
	AudioManager.play_sfx("sfx_click")
	_close_drawer()
	inspector_panel.visible = false
	_set_modal_view("fauna")
	modal_title.text = "Satwa Suaka (%d/%d)" % [manager.unlocked_fauna.size(), manager.config.get("fauna", []).size()]

	for c in fauna_grid.get_children():
		c.queue_free()
	for fa in manager.config.get("fauna", []):
		var fid := String(fa["id"])
		var card := FAUNA_CARD_SCENE.instantiate()
		fauna_grid.add_child(card)
		card.setup(fa, manager.unlocked_fauna.has(fid))


func _open_zone_modal(zone_id: String) -> void:
	if not manager.zones_by_id.has(zone_id):
		return
	_pending_zone_id = zone_id
	var z: Dictionary = manager.zones_by_id[zone_id]
	var check := manager.can_unlock_zone(zone_id)
	_set_modal_view("zone")
	modal_title.text = "Ekspansi · %s (%s)" % [String(z["short_name"]), String(z["name"])]

	zone_info_label.text = "Membuka %s (%s) menyediakan 14 lahan baru terpisah: 8 Tanam, 3 Fasilitas, 1 Pos Riset, dan 2 Habitat Satwa endemik." % [
		String(z["name"]), String(z["elevation"])
	]
	var req_res := String(z.get("unlock_research_id", ""))
	zone_req_label.visible = not req_res.is_empty()
	if not req_res.is_empty():
		var rname := String(manager.research_by_id.get(req_res, {}).get("name", req_res))
		var r_done := manager.completed_research.has(req_res)
		zone_req_label.text = "Syarat Riset: %s (%s)" % [rname, "Terpenuhi" if r_done else "Belum diteliti"]
		zone_req_label.add_theme_color_override("font_color", TycoonStyle.COL_CANOPY_DEEP if r_done else TycoonStyle.COL_CORAL)
	zone_go_riset_btn.visible = not req_res.is_empty() and not manager.completed_research.has(req_res)

	zone_cost_label.text = "Biaya Energi: %s E (Milikmu: %s E)" % [
		TycoonStyle.format_num(float(z["unlock_energy"])), TycoonStyle.format_num(manager.energy)
	]
	zone_open_btn.text = "Buka %s" % String(z["name"]) if bool(check["ok"]) else String(check["reason"])
	zone_open_btn.disabled = not bool(check["ok"])


func _show_victory_modal() -> void:
	_set_modal_view("victory")
	modal_title.text = "Suaka RimbaKu Pulih!"


func _close_modal() -> void:
	active_modal = ""
	modal_backdrop.visible = false


func _show_toast(text: String) -> void:
	toast_label.text = text
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: toast_panel.visible = false)


func _update_sound_icon() -> void:
	var icon_path := "res://assets/visual/tycoon/icons/ic_sound_off.svg" if GameState.is_muted else "res://assets/visual/tycoon/icons/ic_sound.svg"
	btn_sound.icon = ThemeHelper.load_visual(icon_path)
