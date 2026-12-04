extends Control

@onready var speech_label: Label = $Layout/Body/Columns/LeftGuide/SpeechBubble/SpeechLabel
@onready var replay_btn: Button = $Layout/Body/Columns/LeftGuide/UtilityRow/ReplayPrologueBtn
@onready var credits_btn: Button = $Layout/Body/Columns/LeftGuide/UtilityRow/CreditsBtn
@onready var card_kenali: PanelContainer = $Layout/Body/Columns/RightMenu/MenuGrid/CardKenali
@onready var card_koleksi: PanelContainer = $Layout/Body/Columns/RightMenu/MenuGrid/CardKoleksi
@onready var card_kuis: PanelContainer = $Layout/Body/Columns/RightMenu/MenuGrid/CardKuis
@onready var card_aksi: PanelContainer = $Layout/Body/Columns/RightMenu/MenuGrid/CardAksi
@onready var card_tycoon: PanelContainer = $Layout/Body/Columns/RightMenu/CardTycoon
@onready var credits_modal: ColorRect = $CreditsModal


func _ready() -> void:
	replay_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		SceneRouter.go_to("res://scenes/chapters/PrologueVN.tscn")
	)
	credits_btn.pressed.connect(func() -> void: credits_modal.open_modal())

	for card in [card_kenali, card_koleksi, card_kuis, card_aksi, card_tycoon]:
		card.opened.connect(_on_card_opened)

	AudioManager.play_bgm("bgm_menu_theme")
	AudioManager.play_ambience("")
	_refresh_progress()


func _on_card_opened(target_scene: String) -> void:
	AudioManager.play_sfx("sfx_card_click")
	SceneRouter.go_to(target_scene)


func _refresh_progress() -> void:
	var funcs_done := GameState.discovered_functions.size()
	var layers_done := GameState.discovered_layers.size()
	var specs_done := GameState.unlocked_specimens.size()

	card_kenali.progress_text = "Fungsi %d/3 | Lapisan %d/4" % [funcs_done, layers_done]
	card_koleksi.progress_text = "%d/5 Kartu Terbuka" % specs_done
	card_kuis.progress_text = ("Skor Terbaik: %d/8" % GameState.best_quiz_score) if GameState.quiz_played else "Belum Dicoba"
	card_aksi.progress_text = "%d/5 Komitmen" % GameState.get_checked_count()
	card_tycoon.progress_text = GameState.get_tycoon_summary()

	if funcs_done == 0 and layers_done == 0:
		speech_label.text = "Halo! Belum tahu mulai dari mana? Coba buka Kenali Hutan dulu!"
	elif specs_done < 5:
		speech_label.text = "Koleksi Rimba baru terbuka %d/5 kartu. Yuk kenali semua satwa & flora!" % specs_done
	elif not GameState.quiz_played:
		speech_label.text = "Semua koleksi sudah terbuka! Saatnya uji pemahaman di Kuis Rimba."
	elif not GameState.actions_completed:
		speech_label.text = "Skor kuis terbaikmu %d/8. Ayo lanjut ke Aksi Kita untuk menanam pohon!" % GameState.best_quiz_score
	else:
		speech_label.text = "Terima kasih, Penjaga Hutan! Kamu bisa jelajahi bab mana saja lagi."
