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
