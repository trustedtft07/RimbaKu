extends Control

const TIME_PER_QUESTION := 15
const LETTERS := ["A", "B", "C", "D"]
const STYLE_SUCCESS := preload("res://assets/themes/panel_success.tres")
const STYLE_DANGER := preload("res://assets/themes/panel_danger.tres")

@onready var question_timer: Timer = $QuestionTimer

@onready var intro_card: Panel = $Layout/Body/IntroCard
@onready var intro_title: Label = $Layout/Body/IntroCard/VBox/IntroTitle
@onready var start_quiz_btn: Button = $Layout/Body/IntroCard/VBox/StartQuizBtn

@onready var quiz_box: Control = $Layout/Body/QuizBox
@onready var progress_dots: Control = $Layout/Body/QuizBox/StatusHeader/ProgressDots
@onready var timer_label: Label = $Layout/Body/QuizBox/StatusHeader/TimerPill/TimerRow/TimerLabel
@onready var counter_label: Label = $Layout/Body/QuizBox/QuestionCard/VBox/TopMeta/CounterLabel
@onready var rani_mini: AnimatedSheetRect = $Layout/Body/QuizBox/QuestionCard/VBox/TopMeta/RaniMini
@onready var reaction_label: Label = $Layout/Body/QuizBox/QuestionCard/VBox/TopMeta/ReactionLabel
@onready var question_label: Label = $Layout/Body/QuizBox/QuestionCard/VBox/QuestionLabel
@onready var options_grid: Control = $Layout/Body/QuizBox/QuestionCard/VBox/OptionsGrid
@onready var feedback_box: Panel = $Layout/Body/QuizBox/QuestionCard/VBox/FeedbackBox
@onready var explanation_label: Label = $Layout/Body/QuizBox/QuestionCard/VBox/FeedbackBox/Row/ExplanationLabel
@onready var next_question_btn: Button = $Layout/Body/QuizBox/QuestionCard/VBox/FeedbackBox/Row/NextQuestionBtn

@onready var result_card: Panel = $Layout/Body/ResultCard
@onready var badge_title: Label = $Layout/Body/ResultCard/VBox/BadgeTitle
@onready var score_label: Label = $Layout/Body/ResultCard/VBox/ScoreLabel
@onready var result_desc: Label = $Layout/Body/ResultCard/VBox/ResultDesc
@onready var retry_btn: Button = $Layout/Body/ResultCard/VBox/Actions/RetryBtn
@onready var to_action_btn: Button = $Layout/Body/ResultCard/VBox/Actions/ToActionBtn

var _questions: Array = []
var _current_idx: int = 0
var _score: int = 0
var _time_left: int = TIME_PER_QUESTION
var _answered: bool = false


func _ready() -> void:
	ThemeHelper.style_heading(intro_title, 28, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(question_label, 21, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(badge_title, 26, ThemeHelper.COL_INK)
	ThemeHelper.style_heading(timer_label, 18, ThemeHelper.COL_INK)

	start_quiz_btn.pressed.connect(_start_quiz)
	next_question_btn.pressed.connect(_next_question)
	retry_btn.pressed.connect(_start_quiz)
	to_action_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_btn_click")
		SceneRouter.go_to("res://scenes/chapters/AksiKita.tscn")
	)
	question_timer.timeout.connect(_on_tick)

	var opt_nodes := options_grid.get_children()
	for i in range(opt_nodes.size()):
		var chosen := i
		(opt_nodes[i] as Button).pressed.connect(func() -> void: _submit_answer(chosen))

	AudioManager.play_bgm("bgm_quiz")
	AudioManager.play_ambience("")

	var loaded: Variant = GameState.load_json("res://data/quiz_questions.json")
	if loaded is Array:
		_questions = loaded


func _set_rani_mini_expression(expr_key: String) -> void:
	var sheet := ThemeHelper.load_character_sheet(expr_key)
	if sheet != null:
		rani_mini.set_sheet(sheet, 4)
		rani_mini.playing = true
	else:
		rani_mini.set_static_texture(ThemeHelper.load_visual("res://assets/visual/characters/%s.svg" % expr_key))


func _start_quiz() -> void:
	if _questions.is_empty():
		return
	AudioManager.play_sfx("sfx_quiz_start")
	AudioManager.play_bgm("bgm_quiz")
	_current_idx = 0
	_score = 0
	intro_card.visible = false
	result_card.visible = false
	quiz_box.visible = true
	_reset_progress_dots()
	_show_question(0)


func _reset_progress_dots() -> void:
	for dot in progress_dots.get_children():
		(dot as Panel).add_theme_stylebox_override(
			"panel",
			ThemeHelper.make_box(ThemeHelper.COL_PAPER_CREAM, ThemeHelper.COL_INK, 999, 2, 0.0, 0.0, 0.0)
		)


func _show_question(index: int) -> void:
	_current_idx = index
	_answered = false
	_time_left = TIME_PER_QUESTION
	timer_label.text = "%d dtk" % _time_left
	feedback_box.visible = false

	var q: Dictionary = _questions[index]
	counter_label.text = "Soal %d dari %d" % [index + 1, _questions.size()]
	question_label.text = str(q.get("question", ""))
	reaction_label.text = "Bersiap..."
	_set_rani_mini_expression("rani_neutral")

	var options: Array = q.get("options", [])
	var opt_nodes := options_grid.get_children()
	for i in range(opt_nodes.size()):
		var btn := opt_nodes[i] as Button
		btn.visible = i < options.size()
		if i < options.size():
			btn.disabled = false
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("disabled")
			btn.theme_type_variation = &"SecondaryButton"
			btn.text = "%s. %s" % [LETTERS[i], str(options[i])]

	_set_dot_color(_current_idx, ThemeHelper.COL_AMBER)
	question_timer.start()


func _on_tick() -> void:
	if _answered:
		return
	_time_left -= 1
	timer_label.text = "%d dtk" % maxi(_time_left, 0)
	if _time_left > 0 and _time_left <= 5:
		AudioManager.play_sfx("sfx_timer_tick")
	if _time_left <= 0:
		question_timer.stop()
		_handle_timeout()


func _submit_answer(chosen_idx: int) -> void:
	if _answered:
		return
	_answered = true
	question_timer.stop()

	var q: Dictionary = _questions[_current_idx]
	var correct_idx := int(q.get("correct_index", 0))
	var opt_nodes := options_grid.get_children()

	for i in range(opt_nodes.size()):
		var btn := opt_nodes[i] as Button
		btn.disabled = true
		if i == correct_idx:
			btn.add_theme_stylebox_override("disabled", STYLE_SUCCESS)
		elif i == chosen_idx:
			btn.add_theme_stylebox_override("disabled", STYLE_DANGER)

	if chosen_idx == correct_idx:
		_score += 1
		AudioManager.play_sfx("sfx_answer_correct_ting")
		reaction_label.text = "Tepat!"
		_set_rani_mini_expression("rani_happy")
		_set_dot_color(_current_idx, ThemeHelper.COL_CANOPY)
	else:
		AudioManager.play_sfx("sfx_answer_wrong_soft")
		reaction_label.text = "Hampir tepat!"
		_set_rani_mini_expression("rani_confused")
		_set_dot_color(_current_idx, ThemeHelper.COL_CORAL)

	_show_feedback(str(q.get("explanation", "")))


func _handle_timeout() -> void:
	if _answered:
		return
	_answered = true
	AudioManager.play_sfx("sfx_timeout")
	var q: Dictionary = _questions[_current_idx]
	var correct_idx := int(q.get("correct_index", 0))
	var opt_nodes := options_grid.get_children()
	for i in range(opt_nodes.size()):
		var btn := opt_nodes[i] as Button
		btn.disabled = true
		if i == correct_idx:
			btn.add_theme_stylebox_override("disabled", STYLE_SUCCESS)
	reaction_label.text = "Waktu habis!"
	_set_rani_mini_expression("rani_shocked")
	_set_dot_color(_current_idx, ThemeHelper.COL_AMBER)
	_show_feedback("Waktu habis! " + str(q.get("explanation", "")))


func _set_dot_color(idx: int, col: Color) -> void:
	var dots := progress_dots.get_children()
	if idx < 0 or idx >= dots.size():
		return
	(dots[idx] as Panel).add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_box(col, ThemeHelper.COL_INK, 999, 2, 0.0, 0.0, 0.0)
	)


func _show_feedback(text: String) -> void:
	explanation_label.text = text
	next_question_btn.text = "Lihat Hasil & Lencana" if _current_idx == _questions.size() - 1 else "Soal Berikutnya"
	feedback_box.visible = true


func _next_question() -> void:
	AudioManager.play_sfx("sfx_btn_click")
	if _current_idx + 1 < _questions.size():
		_show_question(_current_idx + 1)
	else:
		_show_result()


func _show_result() -> void:
	quiz_box.visible = false
	result_card.visible = true
	GameState.record_quiz_result(_score)
	AudioManager.play_bgm("bgm_quiz_result")
	AudioManager.play_sfx("sfx_badge_unlock")

	var badge := GameState.get_badge_info(_score)
	badge_title.text = str(badge["title"])
	badge_title.add_theme_color_override("font_color", badge["color"] as Color)
	score_label.text = "Skor Akhir: %d / %d" % [_score, _questions.size()]
	result_desc.text = str(badge["desc"])
