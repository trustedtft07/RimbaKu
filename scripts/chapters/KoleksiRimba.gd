extends Control

const STYLE_PILL := preload("res://assets/themes/panel_pill.tres")
const STYLE_AMBER := preload("res://assets/themes/panel_amber.tres")

@onready var progress_pill: Panel = $Layout/StatusRow/ProgressPill
@onready var progress_label: Label = $Layout/StatusRow/ProgressPill/ProgressLabel
@onready var cards_row: Control = $Layout/CardsMargin/CardsRow
@onready var to_quiz_btn: Button = $Layout/FooterMargin/FooterRow/ToQuizBtn


func _ready() -> void:
	to_quiz_btn.pressed.connect(func() -> void:
		SceneRouter.go_to("res://scenes/chapters/KuisRimba.tscn")
	)

	for card in cards_row.get_children():
		if card.has_signal("flipped"):
			card.flipped.connect(_on_card_flipped)
			if GameState.unlocked_specimens.has(card.specimen_id):
				card.set_flipped_instant(true)

	_update_counter()


func _on_card_flipped(_spec_id: String, to_back: bool) -> void:
	if to_back:
		GameState.unlock_specimen(_spec_id)
		_update_counter()


func _update_counter() -> void:
	var count := GameState.unlocked_specimens.size()
	if count >= 5:
		progress_label.text = "Semua 5 Kartu Koleksi Terbuka!"
		progress_pill.add_theme_stylebox_override("panel", STYLE_AMBER)
	else:
		progress_label.text = "Kartu Terbuka: %d / 5" % count
		progress_pill.add_theme_stylebox_override("panel", STYLE_PILL)
