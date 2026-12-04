extends ColorRect

@onready var title_label: Label = $GateCard/VBox/TitleLabel
@onready var req_label: Label = $GateCard/VBox/ReqLabel
@onready var open_btn: Button = $GateCard/VBox/OpenBtn


func setup(zone_cfg: Dictionary, press_callback: Callable) -> void:
	title_label.text = "%s · %s" % [String(zone_cfg["short_name"]), String(zone_cfg["name"])]
	open_btn.text = "Buka Zona (%s E)" % TycoonStyle.format_num(float(zone_cfg["unlock_energy"]))
	open_btn.pressed.connect(press_callback)


func refresh_state(unlocked: bool, check: Dictionary, zcfg: Dictionary, req_name: String) -> void:
	if unlocked:
		visible = false
		return
	visible = true
	if bool(check["ok"]):
		req_label.text = "Siap dibuka! 14 lahan baru menunggu."
		req_label.add_theme_color_override("font_color", TycoonStyle.COL_CANOPY_DEEP)
	else:
		req_label.text = String(check["reason"]) if req_name.is_empty() else ("Syarat: %s · %s E" % [req_name, TycoonStyle.format_num(float(zcfg["unlock_energy"]))])
		req_label.add_theme_color_override("font_color", TycoonStyle.COL_INK_SOFT)
