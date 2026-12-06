class_name ThemeHelper
extends RefCounted

const FONT_HEADING_PATH := "res://assets/fonts/fredoka_bold.tres"
const FONT_BODY_BOLD_PATH := "res://assets/fonts/jakarta_bold.tres"

# Warm storybook palette matching Figma RimbaKu design system
const COL_PAPER_CREAM := Color("#FBF6EA")
const COL_INK := Color("#4A3628")
const COL_INK_SOFT := Color("#7A6351")
const COL_CANOPY := Color("#639460")
const COL_CANOPY_DEEP := Color("#3F6B48")
const COL_AMBER := Color("#EAB854")
const COL_CORAL := Color("#D96B52")
const COL_SHADOW := Color(0.290, 0.212, 0.157, 0.22)

const _VISUAL_EXTENSIONS: PackedStringArray = [".png", ".webp", ".jpg", ".svg"]

static var _font_cache: Dictionary = {}


static func get_font(path: String) -> Font:
	if _font_cache.has(path):
		return _font_cache[path]
	var font := load(path) as Font
	if font != null:
		_font_cache[path] = font
	return font


static func heading_font() -> Font:
	return get_font(FONT_HEADING_PATH)


static func body_bold_font() -> Font:
	return get_font(FONT_BODY_BOLD_PATH)


static func load_visual(path: String) -> Texture2D:
	if path.is_empty():
		return null
	var base := path.get_basename()
	for ext in _VISUAL_EXTENSIONS:
		var candidate := base + ext
		if ResourceLoader.exists(candidate):
			return load(candidate) as Texture2D
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func load_character_sheet(expression_key: String) -> Texture2D:
	var normalized: String = expression_key.trim_suffix("_full")
	var full_path: String = "res://assets/visual/spritesheets/%s_full_sheet.png" % normalized
	if ResourceLoader.exists(full_path):
		return load(full_path) as Texture2D
	var path: String = "res://assets/visual/spritesheets/%s_sheet.png" % expression_key
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func load_character_half_sheet(expression_key: String) -> Texture2D:
	var normalized: String = expression_key.trim_suffix("_full")
	var path: String = "res://assets/visual/spritesheets/%s_sheet.png" % normalized
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return load_character_sheet(normalized)


static func speaker_color(speaker_id: String) -> Color:
	match speaker_id.to_lower():
		"rani":
			return Color("#3F6B48")
		"sari":
			return Color("#C9684E")
		"dimas":
			return Color("#3B747C")
		"bagas":
			return Color("#7A5638")
		_:
			return COL_INK


static func load_character_visual(expression_key: String) -> Texture2D:
	var normalized: String = expression_key.trim_suffix("_full")
	var full_path: String = "res://assets/visual/characters/%s_full.svg" % normalized
	if ResourceLoader.exists(full_path):
		return load_visual(full_path)
	return load_visual("res://assets/visual/characters/%s.svg" % normalized)


static func load_fauna_sheet(fauna_id: String) -> Texture2D:
	var normalized := fauna_id.trim_prefix("fauna_")
	var path := "res://assets/visual/spritesheets/fauna_%s_sheet.png" % normalized
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func make_box(
	bg: Color,
	border: Color = COL_INK,
	radius: int = 18,
	border_w: int = 2,
	pad_x: float = 16.0,
	pad_y: float = 12.0,
	shadow_y: float = 3.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	if shadow_y > 0.0:
		sb.shadow_color = COL_SHADOW
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(0.0, shadow_y)
	return sb


static func style_button(
	btn: Button,
	bg: Color,
	fg: Color = COL_INK,
	border: Color = COL_INK,
	radius: int = 999,
	pad_x: float = 16.0,
	pad_y: float = 8.0,
	border_w: int = 2,
	shadow_y: float = 2.0
) -> void:
	var normal := make_box(bg, border, radius, border_w, pad_x, pad_y, shadow_y)
	var hover := make_box(bg.lightened(0.07), border, radius, border_w, pad_x, pad_y, shadow_y + 1.0)
	var pressed := make_box(bg.darkened(0.08), border, radius, border_w, pad_x, pad_y, 0.0)
	var disabled := make_box(Color("#E3DAC8"), Color("#B5A792"), radius, border_w, pad_x, pad_y, 0.0)
	var focus := make_box(Color(0, 0, 0, 0), COL_AMBER, radius, 3, pad_x, pad_y, 0.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(COL_INK_SOFT, 0.65))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_heading(label: Label, font_size: int = 24, color: Color = COL_INK) -> void:
	var f := heading_font()
	if f != null:
		label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
