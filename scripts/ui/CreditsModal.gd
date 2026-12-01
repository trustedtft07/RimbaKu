extends ColorRect

@onready var title_label: Label = $Center/Card/VBox/TitleLabel
@onready var subtitle_label: Label = $Center/Card/VBox/SubtitleLabel
@onready var content_label: RichTextLabel = $Center/Card/VBox/Scroll/ContentLabel
@onready var close_btn: Button = $Center/Card/VBox/CloseBtn


func _ready() -> void:
	close_btn.pressed.connect(hide_modal)
	_populate()


func _populate() -> void:
	var data: Variant = GameState.load_json("res://data/credits.json")
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	title_label.text = str(d.get("title", "RimbaKu"))
	subtitle_label.text = "%s\n%s" % [str(d.get("subtitle", "")), str(d.get("course", ""))]

	var lines: Array[String] = []
	lines.append("[b]Tim Pengembang[/b]")
	for member in d.get("team", []):
		lines.append("- %s" % str(member))

	lines.append("\n[b]Lisensi Aset Gratis[/b]")
	for entry in d.get("asset_licenses", []):
		if entry is Dictionary:
			lines.append("- [b]%s:[/b] %s (%s)" % [
				str(entry.get("category", "")),
				str(entry.get("source", "")),
				str(entry.get("license", ""))
			])

	content_label.text = "\n".join(lines)


func open_modal() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	visible = true


func hide_modal() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	visible = false
