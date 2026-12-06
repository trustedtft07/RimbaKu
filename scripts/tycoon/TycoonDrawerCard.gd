extends Panel

@onready var art_wrap: Panel = $Row/ArtWrap
@onready var icon_rect: TextureRect = $Row/ArtWrap/IconRect
@onready var name_label: Label = $Row/InfoCol/NameLabel
@onready var stat_label: Label = $Row/InfoCol/StatLabel
@onready var action_btn: Button = $Row/InfoCol/ActionBtn


func setup_flora(f: Dictionary, unlocked: bool, cost: int, on_press: Callable) -> void:
	name_label.text = String(f["name"])
	stat_label.text = "+%.1f E/dtk · +%.1f Riset/mnt" % [float(f["energy_rate"]), float(f["research_rate"])]
	icon_rect.texture = ThemeHelper.load_visual(String(f["icon"]))
	art_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_LEAF_SOFT, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))

	if not unlocked:
		var req := String(f.get("requires_research", ""))
		action_btn.text = "Perlu Riset" if not req.is_empty() else ("Buka " + String(f["layer_label"]))
		action_btn.disabled = true
		return

	action_btn.disabled = false
	action_btn.text = "Tanam · %s E" % TycoonStyle.format_num(float(cost))
	TycoonStyle.style_pill_btn(action_btn, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 12.0, 4.0)
	action_btn.pressed.connect(on_press)


func setup_facility(fac: Dictionary, unlocked: bool, cost: int, on_press: Callable) -> void:
	name_label.text = String(fac["name"])
	stat_label.text = String(fac["effect_short"])
	icon_rect.texture = ThemeHelper.load_visual(String(fac["icon"]))
	art_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_TEAL_SOFT, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))

	if not unlocked:
		action_btn.text = "Perlu Riset"
		action_btn.disabled = true
		return

	action_btn.disabled = false
	action_btn.text = "Bangun · %s E" % TycoonStyle.format_num(float(cost))
	TycoonStyle.style_pill_btn(action_btn, TycoonStyle.COL_TEAL, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 12.0, 4.0)
	action_btn.pressed.connect(on_press)


func setup_riset_shortcut(research_points: float, ready_count: int, on_press: Callable) -> void:
	name_label.text = "Riset Ekologi"
	if ready_count > 0:
		stat_label.text = "%s Poin · %d riset siap dibuka" % [TycoonStyle.format_num(research_points), ready_count]
	else:
		stat_label.text = "%s Poin Riset terkumpul" % TycoonStyle.format_num(research_points)
	icon_rect.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/facilities/fac_pos_riset.svg")
	art_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_TEAL_SOFT, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))
	action_btn.disabled = false
	action_btn.text = "Buka Pohon Riset"
	TycoonStyle.style_pill_btn(action_btn, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 12.0, 4.0)
	action_btn.pressed.connect(on_press)


func setup_satwa_slot(fa: Dictionary, progress_text: String, ready: bool, on_press: Callable) -> void:
	name_label.text = String(fa.get("name", "Satwa Endemik"))
	stat_label.text = "%s · %s" % [progress_text, String(fa.get("bonus_text", ""))]
	icon_rect.texture = ThemeHelper.load_visual(String(fa.get("icon", "")))
	icon_rect.modulate = Color.WHITE if ready else Color(0.55, 0.5, 0.45, 0.72)
	art_wrap.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_box(TycoonStyle.COL_LEAF_SOFT if ready else TycoonStyle.COL_SAND, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0)
	)
	if ready:
		action_btn.disabled = false
		action_btn.text = "Hadirkan · Gratis"
		TycoonStyle.style_pill_btn(action_btn, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 12.0, 4.0)
		action_btn.pressed.connect(on_press)
	else:
		action_btn.disabled = true
		action_btn.text = "Syarat Belum Penuh"


func setup_satwa_book(placed_count: int, total_count: int, on_press: Callable) -> void:
	name_label.text = "Satwa Suaka (%d/%d)" % [placed_count, total_count]
	stat_label.text = "Lihat daftar dan syarat seluruh satwa endemik"
	icon_rect.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/fauna/fauna_harimau_sumatra.svg")
	art_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_box(TycoonStyle.COL_SAND, TycoonStyle.COL_BORDER_SOFT, 14, 1, 6.0, 6.0, 0.0))
	action_btn.disabled = false
	action_btn.text = "Lihat Buku Satwa"
	TycoonStyle.style_pill_btn(action_btn, TycoonStyle.COL_AMBER_SOFT, TycoonStyle.COL_INK, TycoonStyle.COL_INK, 999, 12.0, 4.0)
	action_btn.pressed.connect(on_press)
