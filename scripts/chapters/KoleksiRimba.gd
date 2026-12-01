extends Control

const STYLE_PILL := preload("res://assets/themes/panel_pill.tres")
const STYLE_AMBER := preload("res://assets/themes/panel_amber.tres")

@onready var progress_pill: PanelContainer = $Layout/StatusRow/ProgressPill
@onready var progress_label: Label = $Layout/StatusRow/ProgressPill/ProgressLabel
@onready var cards_row: HBoxContainer = $Layout/CardsMargin/CardsRow
@onready var to_quiz_btn: Button = $Layout/FooterMargin/FooterRow/ToQuizBtn


func _ready() -> void:
	to_quiz_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		SceneRouter.go_to("res://scenes/chapters/KuisRimba.tscn")
	)

	for card in cards_row.get_children():
		if card.has_signal("flipped"):
			card.flipped.connect(_on_card_flipped)
			card.vo_requested.connect(func(cue: String) -> void: AudioManager.play_vo(cue))
			if GameState.unlocked_specimens.has(card.specimen_id):
				card.set_flipped_instant(true)

	AudioManager.play_bgm("bgm_koleksi")
	AudioManager.play_ambience("")
	_update_counter()


func _on_card_flipped(spec_id: String, to_back: bool) -> void:
	AudioManager.play_sfx("sfx_card_flip")
	if to_back:
		var before := GameState.unlocked_specimens.size()
		GameState.unlock_specimen(spec_id)
		var after := GameState.unlocked_specimens.size()
		_update_counter()
		if after == 5 and before < 5:
			AudioManager.play_sfx("sfx_collection_complete")


func _update_counter() -> void:
	var count := GameState.unlocked_specimens.size()
	if count >= 5:
		progress_label.text = "Semua 5 Kartu Koleksi Terbuka!"
		progress_pill.add_theme_stylebox_override("panel", STYLE_AMBER)
	else:
		progress_label.text = "Kartu Terbuka: %d / 5" % count
		progress_pill.add_theme_stylebox_override("panel", STYLE_PILL)
