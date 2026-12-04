class_name TycoonStyle
extends RefCounted

const PARCHMENT := Color("#FBF6EA")
const PAPER_CARD := Color("#FFFDF8")
const PAPER_SOFT := Color("#F3EAD5")
const PAPER_LOCKED := Color("#EAE0CC")
const INK := Color("#4A3628")
const INK_MUTED := Color("#7A6351")
const CANOPY := Color("#639460")
const CANOPY_HOVER := Color("#72A56E")
const MOSS_DEEP := Color("#3F6B48")
const MOSS_BG := Color("#E2F0DA")
const HONEY := Color("#EAB854")
const HONEY_BG := Color("#FCEBC2")
const HONEY_BORDER := Color("#C99C3B")
const WATER_BG := Color("#DFF0F2")
const WATER_DARK := Color("#336C74")
const BORDER_SOFT := Color("#DFD1B8")
const SHADOW_WARM := Color(0.29, 0.21, 0.16, 0.14)


static func make_box(
	bg: Color = PARCHMENT,
	border: Color = INK,
	border_w: int = 2,
	radius: int = 16,
	pad_h: int = 12,
	pad_v: int = 8,
	with_shadow: bool = false
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	if with_shadow:
		box.shadow_color = SHADOW_WARM
		box.shadow_offset = Vector2(0, 3)
		box.shadow_size = 0
	return box


static func apply_button(
	btn: Button,
	bg: Color,
	bg_hover: Color,
	border: Color,
	text_color: Color,
	radius: int = 14,
	pad_h: int = 14,
	pad_v: int = 8,
	border_w: int = 2
) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, border, border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", make_box(bg_hover, border, border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.08), border, border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("focus", make_box(bg_hover, border, border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("disabled", make_box(PAPER_LOCKED, BORDER_SOFT, border_w, radius, pad_h, pad_v))
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_color_override("font_disabled_color", INK_MUTED)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
