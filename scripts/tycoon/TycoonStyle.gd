class_name TycoonStyle
extends RefCounted

const COL_PAPER := Color("#FBF6EA")
const COL_SAND := Color("#F3EAD5")
const COL_CARD := Color("#FFFDF8")
const COL_BORDER_SOFT := Color("#E2D6BE")
const COL_INK := Color("#4A3628")
const COL_INK_SOFT := Color("#7A6351")
const COL_CANOPY := Color("#639460")
const COL_CANOPY_DEEP := Color("#3F6B48")
const COL_LEAF_SOFT := Color("#E2F0DA")
const COL_AMBER := Color("#EAB854")
const COL_AMBER_SOFT := Color("#FCEBC2")
const COL_TEAL := Color("#4A868E")
const COL_TEAL_SOFT := Color("#E2F1F2")
const COL_CORAL := Color("#D96B52")
const COL_LOCKED := Color("#D8CEB8")


static func style_pill_btn(
	btn: Button,
	bg: Color = COL_PAPER,
	fg: Color = COL_INK,
	border: Color = COL_INK,
	radius: int = 999,
	pad_x: float = 14.0,
	pad_y: float = 7.0
) -> void:
	ThemeHelper.style_button(btn, bg, fg, border, radius, pad_x, pad_y, 2, 2.0)


static func format_num(val: float) -> String:
	var n := int(round(val))
	if n >= 1000000:
		return "%.1fJt" % (float(n) / 1000000.0)
	if n >= 10000:
		return "%.1frb" % (float(n) / 1000.0)
	return str(n)
