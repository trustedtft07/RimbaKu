extends Panel

@onready var sheet_sprite: AnimatedSheetRect = $VBox/ArtCenter/SheetSprite
@onready var sil_icon: TextureRect = $VBox/ArtCenter/SilIcon
@onready var name_label: Label = $VBox/NameLabel
@onready var layer_label: Label = $VBox/LayerLabel
@onready var desc_label: Label = $VBox/DescLabel


func setup(fa: Dictionary, found: bool) -> void:
	var fid := String(fa["id"])
	add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_box(TycoonStyle.COL_CARD if found else TycoonStyle.COL_SAND, TycoonStyle.COL_BORDER_SOFT, 16, 2, 10.0, 10.0, 2.0)
	)
	sheet_sprite.visible = found
	sil_icon.visible = not found
	if found:
		sheet_sprite.set_sheet(ThemeHelper.load_fauna_sheet(fid), 4)
	else:
		sil_icon.texture = ThemeHelper.load_visual(String(fa["icon"]))

	name_label.text = String(fa["name"]) if found else "Belum Hadir"
	layer_label.text = String(fa["layer_label"])
	desc_label.text = String(fa["bonus_text"]) if found else String(fa["condition_text"])
	desc_label.add_theme_color_override("font_color", TycoonStyle.COL_CANOPY_DEEP if found else TycoonStyle.COL_INK_SOFT)
