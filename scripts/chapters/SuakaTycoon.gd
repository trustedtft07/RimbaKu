extends Control

const DRAWER_CARD_SCENE := preload("res://scenes/tycoon/TycoonDrawerCard.tscn")
const RESEARCH_CARD_SCENE := preload("res://scenes/tycoon/TycoonResearchCard.tscn")
const FAUNA_CARD_SCENE := preload("res://scenes/tycoon/TycoonFaunaCard.tscn")

const FAUNA_VO_MAP := {
	"badak_jawa": "vo_badak_jawa",
	"harimau_sumatra": "vo_harimau_sumatra",
	"macan_dahan": "vo_macan_dahan_growl",
	"tarsius": "vo_tarsius",
	"orangutan": "vo_orangutan_call",
	"cenderawasih": "vo_cenderawasih",
	"elang_jawa": "vo_elang_jawa",
	"rangkong_gading": "vo_rangkong_gading",
}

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
@onready var btn_mute: Button = $TopBar/MuteBtn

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
@onready var inspector_backdrop: ColorRect = $InspectorBackdrop
@onready var inspector_panel: Panel = $InspectorBackdrop/Center/InspectorPanel
@onready var insp_icon_wrap: Panel = $InspectorBackdrop/Center/InspectorPanel/VBox/Header/IconWrap
@onready var insp_icon: TextureRect = $InspectorBackdrop/Center/InspectorPanel/VBox/Header/IconWrap/IconRect
@onready var insp_title: Label = $InspectorBackdrop/Center/InspectorPanel/VBox/Header/TitleLabel
@onready var insp_subtitle: Label = $InspectorBackdrop/Center/InspectorPanel/VBox/Header/SubtitleLabel
@onready var insp_close_btn: Button = $InspectorBackdrop/Center/InspectorPanel/VBox/Header/CloseBtn
@onready var insp_desc: Label = $InspectorBackdrop/Center/InspectorPanel/VBox/DescLabel
@onready var insp_extra_btn: Button = $InspectorBackdrop/Center/InspectorPanel/VBox/ExtraBtn
@onready var insp_unlock_btn: Button = $InspectorBackdrop/Center/InspectorPanel/VBox/UnlockSlotBtn
@onready var insp_actions_row: Control = $InspectorBackdrop/Center/InspectorPanel/VBox/ActionsRow
@onready var insp_upgrade_btn: Button = $InspectorBackdrop/Center/InspectorPanel/VBox/ActionsRow/UpgradeBtn
@onready var insp_remove_btn: Button = $InspectorBackdrop/Center/InspectorPanel/VBox/ActionsRow/RemoveBtn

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
	_wire_controls()
	world_view.bind_manager(manager)

	AudioManager.bind_mute_button(btn_mute)
	AudioManager.play_bgm("bgm_main")

	manager.state_changed.connect(_refresh_hud)
	manager.slot_updated.connect(_on_slot_updated)
	manager.zone_unlocked.connect(_on_zone_unlocked)
	manager.research_completed.connect(_on_research_completed)
	manager.fauna_arrived.connect(_on_fauna_arrived)
	manager.harvest_collected.connect(_on_harvest_collected)
	manager.sanctuary_completed.connect(_show_victory_modal)
	manager.toast_requested.connect(_show_toast)

	_refresh_hud()


func _exit_tree() -> void:
	if manager != null:
		manager.save_game()


func _wire_controls() -> void:
	world_view.slot_clicked.connect(_on_slot_clicked)
	world_view.zone_gate_clicked.connect(func(zid: String) -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_open_zone_modal(zid)
	)
	world_view.fauna_tapped.connect(_on_fauna_tapped)
	world_view.scroll_changed.connect(_on_world_scrolled)

	btn_home.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		manager.save_game()
		SceneRouter.reset_to_hub()
	)

	var zones: Array = manager.config.get("zones", [])
	var zbtns := zone_buttons_row.get_children()
	for i in range(mini(zbtns.size(), zones.size())):
		var zidx := int(zones[i]["index"])
		var zid := String(zones[i]["id"])
		(zbtns[i] as Button).pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_btn_click")
			world_view.pan_to_zone(zidx)
			if not manager.is_zone_unlocked(zid):
				_open_zone_modal(zid)
		)

	btn_dock_tanam.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_toggle_drawer("tanam")
	)
	btn_dock_fasilitas.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_toggle_drawer("fasilitas")
	)
	btn_dock_riset.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_open_research_modal()
	)
	btn_dock_satwa.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_open_fauna_modal()
	)
	scroll_rail.value_changed.connect(func(v: float) -> void:
		if not _updating_slider:
			world_view.set_scroll_ratio(v)
	)

	btn_close_drawer.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_close_drawer()
	)
	var tab_ids := ["lantai", "understory", "kanopi", "emergent"]
	var tabs := drawer_tabs_box.get_children()
	for i in range(mini(tabs.size(), tab_ids.size())):
		var zid: String = tab_ids[i]
		(tabs[i] as Button).pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_btn_click")
			active_flora_layer = zid
			_populate_drawer()
		)

	inspector_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_inspector()
	)
	insp_close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_close_inspector()
	)
	insp_extra_btn.pressed.connect(_on_inspector_extra)
	insp_unlock_btn.pressed.connect(_on_inspector_unlock)
	insp_upgrade_btn.pressed.connect(_on_inspector_upgrade)
	insp_remove_btn.pressed.connect(_on_inspector_remove)

	modal_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_modal()
	)
	btn_close_modal.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_close_modal()
	)
	zone_open_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		if not _pending_zone_id.is_empty():
			manager.unlock_zone(_pending_zone_id)
	)
	zone_go_riset_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_open_research_modal()
	)
	victory_ok_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		_close_modal()
	)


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
	btn_dock_satwa.text = "Satwa %d/%d" % [manager.get_placed_fauna_count(), manager.config.get("fauna", []).size()]

	_refresh_dock_buttons()
	_refresh_zone_buttons(world_view.get_active_zone_index())


func _refresh_dock_buttons() -> void:
	var can_research: bool = manager.has_affordable_research()
	var mode: String = active_drawer
	if not active_modal.is_empty():
		mode = active_modal

	var specs: Array[Array] = [
		[btn_dock_tanam, mode == "tanam", TycoonStyle.COL_SAND],
		[btn_dock_fasilitas, mode == "fasilitas", TycoonStyle.COL_SAND],
		[btn_dock_riset, mode == "riset" or mode == "research", TycoonStyle.COL_AMBER_SOFT if can_research else TycoonStyle.COL_SAND],
		[btn_dock_satwa, mode == "satwa" or mode == "fauna", TycoonStyle.COL_SAND],
	]
	for entry in specs:
		var btn: Button = entry[0] as Button
		var active: bool = bool(entry[1])
		var idle_bg: Color = entry[2] as Color
		TycoonStyle.style_pill_btn(
			btn,
			TycoonStyle.COL_CANOPY if active else idle_bg,
			TycoonStyle.COL_CARD if active else TycoonStyle.COL_INK,
			TycoonStyle.COL_INK, 999, 14.0, 6.0
		)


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
	selected_slot_id = slot_id
	world_view.set_selected_slot(slot_id)

	var s: Dictionary = manager.slots[slot_id]
	if not bool(s["unlocked"]):
		_close_drawer()
		_show_inspector(slot_id)
		return

	if String(s["item_id"]).is_empty():
		AudioManager.play_sfx("sfx_btn_click")
		_hide_inspector()
		var stype: String = String(s["type"])
		if stype == "tanam":
			active_flora_layer = String(s["zone_id"])
			_open_drawer("tanam")
		elif stype in ["fasilitas", "riset", "satwa"]:
			_open_drawer(stype)
		return

	if String(s["type"]) != "satwa":
		AudioManager.play_sfx("sfx_btn_click")
	_close_drawer()
	_show_inspector(slot_id)


func _on_slot_updated(slot_id: String) -> void:
	if inspector_panel.visible and selected_slot_id == slot_id:
		_show_inspector(slot_id)
	if not active_drawer.is_empty():
		_populate_drawer()
	_refresh_hud()


func _on_zone_unlocked(_zone_id: String) -> void:
	_refresh_hud()
	if active_modal == "zone":
		_close_modal()
	if not active_drawer.is_empty():
		_populate_drawer()


func _on_research_completed(_research_id: String) -> void:
	_refresh_hud()
	if active_modal == "research":
		_populate_research_modal()


func _on_fauna_arrived(fauna_id: String) -> void:
	_play_fauna_vo(fauna_id)
	_refresh_hud()


func _on_fauna_tapped(fauna_id: String) -> void:
	AudioManager.play_sfx("sfx_btn_click")
	_play_fauna_vo(fauna_id)


func _play_fauna_vo(fauna_id: String) -> void:
	var vo_id: String = String(FAUNA_VO_MAP.get(fauna_id, ""))
	if not vo_id.is_empty():
		AudioManager.play_vo(vo_id)


func _on_harvest_collected(_slot_id: String, _amount: int) -> void:
	AudioManager.play_sfx("sfx_btn_click")


func _toggle_drawer(mode: String) -> void:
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
	_hide_inspector()
	drawer_panel.visible = true
	_populate_drawer()
	_refresh_dock_buttons()


func _close_drawer() -> void:
	active_drawer = ""
	drawer_panel.visible = false
	_refresh_dock_buttons()


func _resolve_drawer_zone_id() -> String:
	if not selected_slot_id.is_empty() and manager.slots.has(selected_slot_id):
		return String(manager.slots[selected_slot_id]["zone_id"])
	var zidx: int = world_view.get_active_zone_index()
	var zones: Array = manager.config.get("zones", [])
	if zidx < zones.size():
		return String(zones[zidx]["id"])
	return "lantai"


func _populate_drawer() -> void:
	for c in drawer_cards_box.get_children():
		c.queue_free()

	var is_tanam: bool = (active_drawer == "tanam")
	drawer_tabs_box.visible = is_tanam
	drawer_title.offset_right = 205.0 if is_tanam else 520.0

	if is_tanam:
		drawer_title.text = "Tanam Flora"
		var tab_ids: Array[String] = ["lantai", "understory", "kanopi", "emergent"]
		var tabs: Array[Node] = drawer_tabs_box.get_children()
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
			var fid: String = String(f["id"])
			var zid: String = String(f["zone_id"])
			var card: Node = DRAWER_CARD_SCENE.instantiate()
			drawer_cards_box.add_child(card)
			card.setup_flora(f, manager.is_flora_available(fid), manager.get_plant_cost(fid, zid), func() -> void:
				AudioManager.play_sfx("sfx_btn_click")
				_plant_from_drawer(fid, zid)
			)
	elif active_drawer == "fasilitas":
		drawer_title.text = "Bangun Fasilitas"
		for fac in manager.config.get("facilities", []):
			var slot_type: String = String(fac["slot_type"])
			if slot_type != "fasilitas":
				continue
			var fac_id: String = String(fac["id"])
			var card: Node = DRAWER_CARD_SCENE.instantiate()
			drawer_cards_box.add_child(card)
			card.setup_facility(fac, manager.is_facility_available(fac_id), manager.get_facility_cost(fac_id), func() -> void:
				AudioManager.play_sfx("sfx_btn_click")
				_build_from_drawer(fac_id, slot_type)
			)
	elif active_drawer == "riset":
		var zid: String = _resolve_drawer_zone_id()
		var zshort: String = String(manager.zones_by_id.get(zid, {}).get("short_name", "Zona 1"))
		drawer_title.text = "Tapak Riset · %s" % zshort
		for fac in manager.config.get("facilities", []):
			if String(fac["slot_type"]) != "riset":
				continue
			var fac_id: String = String(fac["id"])
			var card: Node = DRAWER_CARD_SCENE.instantiate()
			drawer_cards_box.add_child(card)
			card.setup_facility(fac, manager.is_facility_available(fac_id), manager.get_facility_cost(fac_id), func() -> void:
				AudioManager.play_sfx("sfx_btn_click")
				_build_from_drawer(fac_id, "riset")
			)
		var rcard: Node = DRAWER_CARD_SCENE.instantiate()
		drawer_cards_box.add_child(rcard)
		rcard.setup_riset_shortcut(manager.research_points, manager.get_affordable_research_count(), func() -> void:
			AudioManager.play_sfx("sfx_btn_click")
			_open_research_modal()
		)
	elif active_drawer == "satwa":
		var zid: String = _resolve_drawer_zone_id()
		var zshort: String = String(manager.zones_by_id.get(zid, {}).get("short_name", "Zona 1"))
		drawer_title.text = "Habitat Satwa · %s" % zshort
		var target_sid: String = selected_slot_id
		if target_sid.is_empty() or not manager.slots.has(target_sid) or String(manager.slots[target_sid]["type"]) != "satwa":
			target_sid = manager.find_first_empty_slot("satwa", zid)
		var fid: String = manager.get_fauna_for_slot(target_sid)
		if not fid.is_empty() and manager.fauna_by_id.has(fid):
			var fa: Dictionary = manager.fauna_by_id[fid]
			var check: Dictionary = manager.can_invite_fauna_to_slot(target_sid)
			var ready: bool = bool(check.get("ok", false))
			var scard: Node = DRAWER_CARD_SCENE.instantiate()
			drawer_cards_box.add_child(scard)
			scard.setup_satwa_slot(fa, String(check.get("reason", "")), ready, func() -> void:
				AudioManager.play_sfx("sfx_btn_click")
				_invite_fauna_from_drawer(target_sid)
			)
		var bcard: Node = DRAWER_CARD_SCENE.instantiate()
		drawer_cards_box.add_child(bcard)
		bcard.setup_satwa_book(manager.get_placed_fauna_count(), manager.config.get("fauna", []).size(), func() -> void:
			AudioManager.play_sfx("sfx_btn_click")
			_open_fauna_modal()
		)


func _invite_fauna_from_drawer(slot_id: String) -> void:
	if manager.invite_fauna_to_slot(slot_id):
		selected_slot_id = slot_id
		world_view.set_selected_slot(slot_id)
		var pt: Dictionary = manager.slots[slot_id]
		world_view.spawn_floating_text("Hadir!", Vector2(float(pt["x"]), float(pt["y"]) - 90.0), TycoonStyle.COL_CANOPY_DEEP)
		_close_drawer()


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
		selected_slot_id = target
		world_view.set_selected_slot(target)
		var pt: Dictionary = manager.slots[target]
		world_view.spawn_floating_text("Dibangun!", Vector2(float(pt["x"]), float(pt["y"]) - 90.0), TycoonStyle.COL_TEAL)
		_close_drawer()


func _hide_inspector() -> void:
	inspector_backdrop.visible = false
	inspector_panel.visible = false


func _close_inspector() -> void:
	_hide_inspector()
	selected_slot_id = ""
	world_view.set_selected_slot("")


func _set_inspector_compact(compact: bool) -> void:
	var half_h: float = 102.0 if compact else 124.0
	inspector_panel.offset_top = -half_h
	inspector_panel.offset_bottom = half_h


func _show_inspector(slot_id: String) -> void:
	if not manager.slots.has(slot_id):
		_hide_inspector()
		return

	var s: Dictionary = manager.slots[slot_id]
	var unlocked: bool = bool(s["unlocked"])
	var item_id: String = String(s["item_id"])
	var stype: String = String(s["type"])
	var zid: String = String(s["zone_id"])
	var zshort: String = String(manager.zones_by_id.get(zid, {}).get("short_name", zid))

	if not unlocked:
		inspector_backdrop.visible = true
		inspector_panel.visible = true
		_set_inspector_compact(true)
		var is_fac: bool = (stype == "fasilitas")
		insp_icon.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_fasilitas_kunci.svg" if is_fac else "res://assets/visual/tycoon/plots/pad_tanam_kunci.svg")
		insp_icon_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_SAND, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))
		insp_title.text = "Lahan Fasilitas" if is_fac else "Lahan Tanam"
		insp_subtitle.text = "Terkunci · %s" % zshort
		insp_subtitle.add_theme_color_override("font_color", TycoonStyle.COL_INK_SOFT)
		insp_desc.text = "Buka tapak lahan ini untuk menambah ruang pembangunan di %s." % zshort
		insp_desc.add_theme_color_override("font_color", TycoonStyle.COL_INK_SOFT)
		insp_extra_btn.visible = false
		insp_unlock_btn.visible = true
		insp_unlock_btn.text = "Buka Lahan · %s E" % TycoonStyle.format_num(float(s["unlock_cost"]))
		TycoonStyle.style_pill_btn(insp_unlock_btn, TycoonStyle.COL_AMBER, TycoonStyle.COL_INK, TycoonStyle.COL_INK, 999, 14.0, 6.0)
		insp_actions_row.visible = false
		return

	if item_id.is_empty():
		_hide_inspector()
		return

	inspector_backdrop.visible = true
	inspector_panel.visible = true
	insp_unlock_btn.visible = false
	insp_actions_row.visible = true
	insp_extra_btn.visible = false

	var lv: int = int(s["level"])
	var max_lv: int = 5
	var show_upgrade: bool = true

	if stype == "tanam" and manager.flora_by_id.has(item_id):
		var f: Dictionary = manager.flora_by_id[item_id]
		max_lv = int(f.get("max_level", 5))
		insp_icon.texture = ThemeHelper.load_visual(String(f.get("icon", "")))
		insp_icon_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_LEAF_SOFT, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))
		insp_title.text = String(f["name"])
		insp_subtitle.text = "Lv. %d / %d · Tapak Tanam %s" % [lv, max_lv, zshort]
		insp_subtitle.add_theme_color_override("font_color", TycoonStyle.COL_CANOPY_DEEP)
		insp_desc.text = "Info: +%.1f E/dtk · +%.1f Riset/mnt. Memperkuat produksi ekosistem %s." % [manager.get_slot_energy_rate(slot_id), manager.get_slot_research_rate(slot_id), zshort]
	elif stype in ["fasilitas", "riset"] and manager.facilities_by_id.has(item_id):
		var fac: Dictionary = manager.facilities_by_id[item_id]
		max_lv = int(fac.get("max_level", 3))
		insp_icon.texture = ThemeHelper.load_visual(String(fac.get("icon", "")))
		insp_icon_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_TEAL_SOFT, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))
		insp_title.text = String(fac["name"])
		var label_type: String = "Tapak Riset" if stype == "riset" else "Tapak Fasilitas"
		insp_subtitle.text = "Lv. %d / %d · %s %s" % [lv, max_lv, label_type, zshort]
		insp_subtitle.add_theme_color_override("font_color", TycoonStyle.COL_TEAL)
		if stype == "riset":
			insp_desc.text = "Info: %s (+%.1f Riset/mnt aktif saat ini)." % [String(fac["effect_short"]), manager.get_slot_research_rate(slot_id)]
			insp_extra_btn.visible = true
			insp_extra_btn.text = "Buka Pohon Riset Ekologi"
			TycoonStyle.style_pill_btn(insp_extra_btn, TycoonStyle.COL_TEAL_SOFT, TycoonStyle.COL_TEAL, TycoonStyle.COL_INK, 999, 10.0, 4.0)
		else:
			insp_desc.text = "Info: %s. Efek aktif di area konservasi %s." % [String(fac["effect_short"]), zshort]
	elif stype == "satwa" and manager.fauna_by_id.has(item_id):
		var fa: Dictionary = manager.fauna_by_id[item_id]
		show_upgrade = false
		insp_icon.texture = ThemeHelper.load_visual(String(fa.get("icon", "")))
		insp_icon_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_LEAF_SOFT, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))
		insp_title.text = String(fa["name"])
		insp_subtitle.text = "Aktif · Habitat Satwa %s" % zshort
		insp_subtitle.add_theme_color_override("font_color", TycoonStyle.COL_CANOPY_DEEP)
		insp_desc.text = "Info: %s · Hadir dari %s." % [String(fa["bonus_text"]), String(fa["condition_text"])]
		insp_extra_btn.visible = true
		insp_extra_btn.text = "Lihat Buku Satwa"
		TycoonStyle.style_pill_btn(insp_extra_btn, TycoonStyle.COL_AMBER_SOFT, TycoonStyle.COL_INK, TycoonStyle.COL_INK, 999, 10.0, 4.0)

	_set_inspector_compact(not insp_extra_btn.visible)
	insp_desc.add_theme_color_override("font_color", TycoonStyle.COL_INK_SOFT)
	insp_upgrade_btn.visible = show_upgrade
	if show_upgrade:
		insp_remove_btn.offset_left = -182.0
		var up_cost: int = manager.get_upgrade_cost(slot_id)
		if lv >= max_lv or up_cost <= 0:
			insp_upgrade_btn.text = "Level Maksimal"
			insp_upgrade_btn.disabled = true
		else:
			insp_upgrade_btn.text = "Upgrade · %s E" % TycoonStyle.format_num(float(up_cost))
			insp_upgrade_btn.disabled = false
			TycoonStyle.style_pill_btn(insp_upgrade_btn, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 10.0, 5.0)
	else:
		insp_remove_btn.offset_left = -376.0

	var refund: int = manager.get_sell_refund(slot_id)
	insp_remove_btn.text = "Jual · +%s E" % TycoonStyle.format_num(float(refund))
	TycoonStyle.style_pill_btn(insp_remove_btn, TycoonStyle.COL_CORAL, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 10.0, 5.0)


func _on_inspector_extra() -> void:
	if selected_slot_id.is_empty() or not manager.slots.has(selected_slot_id):
		return
	AudioManager.play_sfx("sfx_btn_click")
	var stype: String = String(manager.slots[selected_slot_id]["type"])
	if stype == "riset":
		_open_research_modal()
	elif stype == "satwa":
		_open_fauna_modal()


func _on_inspector_unlock() -> void:
	if selected_slot_id.is_empty() or not manager.slots.has(selected_slot_id):
		return
	AudioManager.play_sfx("sfx_btn_click")
	var s: Dictionary = manager.slots[selected_slot_id]
	if manager.unlock_slot(selected_slot_id):
		_hide_inspector()
		var stype: String = String(s["type"])
		if stype == "tanam":
			active_flora_layer = String(s["zone_id"])
			_open_drawer("tanam")
		elif stype in ["fasilitas", "riset", "satwa"]:
			_open_drawer(stype)


func _on_inspector_upgrade() -> void:
	if selected_slot_id.is_empty() or not manager.slots.has(selected_slot_id):
		return
	AudioManager.play_sfx("sfx_btn_click")
	var s: Dictionary = manager.slots[selected_slot_id]
	if manager.upgrade_slot(selected_slot_id):
		world_view.spawn_floating_text("Lv.%d!" % int(s["level"]), Vector2(float(s["x"]), float(s["y"]) - 100.0), TycoonStyle.COL_AMBER)


func _on_inspector_remove() -> void:
	if selected_slot_id.is_empty() or not manager.slots.has(selected_slot_id):
		return
	AudioManager.play_sfx("sfx_btn_click")
	var s: Dictionary = manager.slots[selected_slot_id]
	var refund: int = manager.get_sell_refund(selected_slot_id)
	if manager.remove_slot_item(selected_slot_id) and refund > 0:
		world_view.spawn_floating_text("+%d E" % refund, Vector2(float(s["x"]), float(s["y"]) - 90.0), TycoonStyle.COL_AMBER)
	_hide_inspector()


func _set_modal_view(view_name: String) -> void:
	active_modal = view_name
	modal_backdrop.visible = true
	research_scroll.visible = (view_name == "research")
	fauna_scroll.visible = (view_name == "fauna")
	zone_body.visible = (view_name == "zone")
	victory_body.visible = (view_name == "victory")
	_refresh_dock_buttons()


func _open_research_modal() -> void:
	_close_drawer()
	_hide_inspector()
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
			AudioManager.play_sfx("sfx_btn_click")
			manager.complete_research(rid)
		)


func _open_fauna_modal() -> void:
	_close_drawer()
	_hide_inspector()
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
	_refresh_dock_buttons()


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
