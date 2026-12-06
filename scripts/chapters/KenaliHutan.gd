extends Control

@onready var tab_functions_btn: Button = $Layout/TabBar/TabFunctionsBtn
@onready var tab_layers_btn: Button = $Layout/TabBar/TabLayersBtn
@onready var functions_view: Control = $Layout/ContentMargin/FunctionsView
@onready var layers_view: Control = $Layout/ContentMargin/LayersView

@onready var diagram_bg: TextureRect = $Layout/ContentMargin/LayersView/DiagramPanel/DiagramClip/DiagramBg
@onready var highlight_band: ColorRect = $Layout/ContentMargin/LayersView/DiagramPanel/DiagramClip/HighlightBand
@onready var layer_hotspots: Control = $Layout/ContentMargin/LayersView/DiagramPanel/DiagramClip/LayerHotspots
@onready var layer_buttons_grid: Control = $Layout/ContentMargin/LayersView/InfoCol/LayerButtonsGrid

@onready var height_badge: Label = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/HeightBadge
@onready var layer_title: Label = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/LayerTitle
@onready var layer_desc: Label = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/LayerDesc
@onready var animal_icon: AnimatedSheetRect = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/AnimalBox/Row/AnimalIcon
@onready var animal_name: Label = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/AnimalBox/Row/AnimalText/AnimalName
@onready var animal_desc: Label = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/AnimalBox/Row/AnimalText/AnimalDesc
@onready var listen_btn: Button = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/AnimalBox/Row/AnimalText/ListenBtn
@onready var listen_label: Label = $Layout/ContentMargin/LayersView/InfoCol/LayerCard/VBox/AnimalBox/Row/AnimalText/ListenBtn/Content/TextLabel
@onready var to_collection_btn: Button = $Layout/ContentMargin/LayersView/InfoCol/ToCollectionBtn

@onready var fact_modal: ColorRect = $FactModal
@onready var modal_title: Label = $FactModal/Center/ModalCard/VBox/ModalTitle
@onready var modal_body: Label = $FactModal/Center/ModalCard/VBox/ModalBody
@onready var quote_label: Label = $FactModal/Center/ModalCard/VBox/RaniQuoteBox/RaniRow/QuoteLabel
@onready var close_modal_btn: Button = $FactModal/Center/ModalCard/VBox/CloseModalBtn

var _functions_by_id: Dictionary = {}
var _layers: Array = []
var _current_layer_vo: String = ""

const _LAYER_SHEET_IDS := {
	"emergent": "elang_jawa",
	"kanopi": "orangutan",
	"understory": "macan_dahan",
	"floor": "badak_jawa",
}


func _ready() -> void:
	ThemeHelper.style_heading(layer_title, 22, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(animal_name, 17, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(modal_title, 22, ThemeHelper.COL_INK)

	AudioManager.play_bgm("bgm_main")

	tab_functions_btn.pressed.connect(func() -> void: _switch_tab(true, true))
	tab_layers_btn.pressed.connect(func() -> void: _switch_tab(false, true))
	listen_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		if not _current_layer_vo.is_empty():
			AudioManager.play_vo(_current_layer_vo)
	)
	close_modal_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		fact_modal.visible = false
	)
	to_collection_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		SceneRouter.go_to("res://scenes/chapters/KoleksiRimba.tscn")
	)

	for card in functions_view.get_children():
		if card.has_signal("fact_requested"):
			card.fact_requested.connect(_open_fact_by_id)

	var hotspots := layer_hotspots.get_children()
	for i in range(hotspots.size()):
		var idx := i
		(hotspots[i] as Button).pressed.connect(func() -> void: _select_layer(idx, true))

	var layer_btns := layer_buttons_grid.get_children()
	for i in range(layer_btns.size()):
		var idx := i
		(layer_btns[i] as Button).pressed.connect(func() -> void: _select_layer(idx, true))

	var loaded: Variant = GameState.load_json("res://data/forest_data.json")
	if loaded is Dictionary:
		for f_item in loaded.get("functions", []):
			if f_item is Dictionary:
				_functions_by_id[str(f_item.get("id", ""))] = f_item
		_layers = loaded.get("layers", [])

	_switch_tab(true, false)


func _switch_tab(show_functions: bool, from_user: bool = false) -> void:
	if from_user:
		AudioManager.play_sfx("sfx_btn_click")
	functions_view.visible = show_functions
	layers_view.visible = not show_functions

	tab_functions_btn.theme_type_variation = &"ForestButton" if show_functions else &"SecondaryButton"
	tab_layers_btn.theme_type_variation = &"SecondaryButton" if show_functions else &"ForestButton"

	if not show_functions and not _layers.is_empty():
		_select_layer(0, false)


func _open_fact_by_id(func_id: String) -> void:
	if not _functions_by_id.has(func_id):
		return
	var item: Dictionary = _functions_by_id[func_id]
	GameState.mark_function_discovered(func_id)
	AudioManager.play_sfx("sfx_btn_click")
	modal_title.text = str(item.get("modal_title", ""))
	modal_body.text = str(item.get("modal_body", ""))
	quote_label.text = "Rani: \"%s\"" % str(item.get("rani_quote", ""))
	fact_modal.visible = true


func _select_layer(index: int, play_vo_now: bool = true) -> void:
	if index < 0 or index >= _layers.size():
		return
	var layer: Dictionary = _layers[index]
	var lid := str(layer.get("id", ""))
	GameState.mark_layer_discovered(lid)

	_current_layer_vo = str(layer.get("vo", ""))
	listen_label.text = str(layer.get("button_label", "Dengar Suara"))
	listen_btn.visible = not _current_layer_vo.is_empty()

	if play_vo_now:
		AudioManager.play_sfx("sfx_btn_click")
		if not _current_layer_vo.is_empty():
			AudioManager.play_vo(_current_layer_vo)

	height_badge.text = str(layer.get("height", ""))
	height_badge.add_theme_color_override("font_color", Color(str(layer.get("badge_color", "#3F6B48"))))
	layer_title.text = str(layer.get("name", ""))
	layer_desc.text = str(layer.get("desc", ""))

	animal_name.text = "%s (%s)" % [str(layer.get("animal_name", "")), str(layer.get("scientific", ""))]
	animal_desc.text = str(layer.get("animal_desc", ""))

	var sheet_id := String(_LAYER_SHEET_IDS.get(lid, ""))
	var sheet_tex := ThemeHelper.load_fauna_sheet(sheet_id) if not sheet_id.is_empty() else null
	if sheet_tex != null:
		animal_icon.set_sheet(sheet_tex, 4)
		animal_icon.playing = true
	else:
		animal_icon.set_static_texture(ThemeHelper.load_visual(str(layer.get("image", ""))))

	var layer_btns := layer_buttons_grid.get_children()
	for i in range(layer_btns.size()):
		(layer_btns[i] as Button).theme_type_variation = &"" if i == index else &"SecondaryButton"

	var total_h := maxf(diagram_bg.size.y, 460.0)
	var band_h := total_h / 4.0
	var target_y := band_h * float(index)
	var tween := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(highlight_band, "position:y", target_y, 0.25)
	tween.tween_property(highlight_band, "size:y", band_h, 0.25)
