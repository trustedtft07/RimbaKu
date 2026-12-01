class_name ThemeHelper
extends RefCounted

const FOREST_DARK := Color("#1B4332")
const FOREST_MID := Color("#2D6A4F")
const CREAM_CARD := Color("#FFFDF7")
const AMBER := Color("#E9C46A")
const DANGER := Color("#B91C1C")


static func make_panel(
	bg_color: Color = CREAM_CARD,
	border_color: Color = FOREST_DARK,
	border_width: int = 3,
	corner_radius: int = 16
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(corner_radius)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	return box


static func load_visual(path_or_base: String) -> Texture2D:
	if path_or_base.is_empty():
		return null

	var base := path_or_base.get_basename()
	for ext: String in [".png", ".webp", ".jpg", ".svg"]:
		var candidate: String = base + ext
		if ResourceLoader.exists(candidate):
			return load(candidate) as Texture2D

	if ResourceLoader.exists(path_or_base):
		return load(path_or_base) as Texture2D
	return null
