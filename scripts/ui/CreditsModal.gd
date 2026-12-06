extends ColorRect

@onready var title_label: Label = $Center/Card/VBox/TitleLabel
@onready var subtitle_label: Label = $Center/Card/VBox/SubtitleLabel
@onready var content_label: RichTextLabel = $Center/Card/VBox/Scroll/ContentLabel
@onready var close_btn: Button = $Center/Card/VBox/CloseBtn


func _ready() -> void:
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		hide_modal()
	)
	_populate()


func _populate() -> void:
	var data: Variant = GameState.load_json("res://data/credits.json")
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	title_label.text = str(d.get("title", ""))
	var sub_parts: Array[String] = []
	var subtitle: String = str(d.get("subtitle", "")).strip_edges()
	var course: String = str(d.get("course", "")).strip_edges()
	if not subtitle.is_empty():
		sub_parts.append(subtitle)
	if not course.is_empty():
		sub_parts.append(course)
	subtitle_label.text = "\n".join(sub_parts)
	title_label.visible = not title_label.text.is_empty()
	subtitle_label.visible = not subtitle_label.text.is_empty()

	var lines: Array[String] = []
	var team: Array = d.get("team", [])
	if not team.is_empty():
		lines.append("[b]Tim Pengembang[/b]")
		for member in team:
			lines.append("- %s" % str(member))

	var licenses: Array = d.get("asset_licenses", [])
	if not licenses.is_empty():
		if not lines.is_empty():
			lines.append("")
		lines.append("[b]Lisensi Aset Gratis[/b]")
		for entry in licenses:
			if entry is Dictionary:
				lines.append("- [b]%s:[/b] %s (%s)" % [
					str(entry.get("category", "")),
					str(entry.get("source", "")),
					str(entry.get("license", ""))
				])

	content_label.text = "\n".join(lines)


func open_modal() -> void:
	visible = true


func hide_modal() -> void:
	visible = false
