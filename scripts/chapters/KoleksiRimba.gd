extends Control

const STYLE_PILL := preload("res://assets/themes/panel_pill.tres")
const STYLE_AMBER := preload("res://assets/themes/panel_amber.tres")

@onready var progress_pill: Panel = $Layout/StatusRow/ProgressPill
@onready var progress_label: Label = $Layout/StatusRow/ProgressPill/ProgressLabel
@onready var cards_row: Control = $Layout/CardsMargin/CardsRow
@onready var to_quiz_btn: Button = $Layout/FooterMargin/FooterRow/ToQuizBtn


var _specimens_by_id: Dictionary = {}


func _ready() -> void:
	AudioManager.play_bgm("bgm_main")

	var loaded: Variant = GameState.load_json("res://data/specimens.json")
	if loaded is Array:
		for item in loaded:
			if item is Dictionary:
				_specimens_by_id[str(item.get("id", ""))] = item

	to_quiz_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		SceneRouter.go_to("res://scenes/chapters/KuisRimba.tscn")
	)

	for card in cards_row.get_children():
		if card.has_signal("flipped"):
			var sid := str(card.specimen_id)
			if _specimens_by_id.has(sid):
				var spec: Dictionary = _specimens_by_id[sid]
				card.audio_label = str(spec.get("audio_label", "Dengar Suara"))
				card.vo_id = str(spec.get("vo", ""))
			card.flip_started.connect(_on_card_flip_started)
			card.flipped.connect(_on_card_flipped)
			card.audio_requested.connect(_on_card_audio_requested)
			if GameState.unlocked_specimens.has(sid):
				card.set_flipped_instant(true)

	_update_counter()


func _on_card_flip_started(_spec_id: String, _to_back: bool) -> void:
	AudioManager.play_sfx("sfx_btn_click")


func _on_card_flipped(spec_id: String, to_back: bool) -> void:
	if to_back:
		GameState.unlock_specimen(spec_id)
		_update_counter()
		if _specimens_by_id.has(spec_id):
			var vo_id := str(_specimens_by_id[spec_id].get("vo", ""))
			if not vo_id.is_empty():
				AudioManager.play_vo(vo_id)


func _on_card_audio_requested(vo_id: String) -> void:
	AudioManager.play_sfx("sfx_btn_click")
	AudioManager.play_vo(vo_id)


func _update_counter() -> void:
	var count := GameState.unlocked_specimens.size()
	if count >= 5:
		progress_label.text = "Semua 5 Kartu Koleksi Terbuka!"
		progress_pill.add_theme_stylebox_override("panel", STYLE_AMBER)
	else:
		progress_label.text = "Kartu Terbuka: %d / 5" % count
		progress_pill.add_theme_stylebox_override("panel", STYLE_PILL)
