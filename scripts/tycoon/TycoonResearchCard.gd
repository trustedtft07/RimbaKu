extends Panel

@onready var title_label: Label = $VBox/Header/TitleLabel
@onready var category_label: Label = $VBox/Header/CategoryPill/CategoryLabel
@onready var effect_label: Label = $VBox/EffectLabel
@onready var research_btn: Button = $VBox/ResearchBtn


func setup(r: Dictionary, done: bool, check: Dictionary, on_press: Callable) -> void:
	title_label.text = String(r["name"])
	category_label.text = String(r["category"])
	effect_label.text = String(r["effect"])

	add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_box(TycoonStyle.COL_LEAF_SOFT if done else TycoonStyle.COL_CARD, TycoonStyle.COL_BORDER_SOFT, 16, 2, 14.0, 12.0, 2.0)
	)
	if done:
		research_btn.text = "Selesai"
		research_btn.disabled = true
		TycoonStyle.style_pill_btn(research_btn, TycoonStyle.COL_CANOPY, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 12.0, 4.0)
	elif bool(check["ok"]):
		research_btn.text = "Teliti · %d Riset" % int(r["cost"])
		research_btn.disabled = false
		TycoonStyle.style_pill_btn(research_btn, TycoonStyle.COL_TEAL, TycoonStyle.COL_CARD, TycoonStyle.COL_INK, 999, 12.0, 4.0)
		research_btn.pressed.connect(on_press)
	else:
		research_btn.text = String(check["reason"])
		research_btn.disabled = true
