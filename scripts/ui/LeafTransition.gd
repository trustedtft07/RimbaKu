extends CanvasLayer

@onready var curtain: TextureRect = $Curtain


func _ready() -> void:
	var tex := ThemeHelper.load_visual("res://assets/visual/ui/leaf_curtain.svg")
	if tex:
		curtain.texture = tex
	curtain.visible = false
	curtain.modulate.a = 0.0


func cover() -> void:
	curtain.visible = true
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	curtain.position.y = -get_viewport().get_visible_rect().size.y
	curtain.modulate.a = 1.0
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(curtain, "position:y", 0.0, 0.28)
	await tween.finished


func reveal() -> void:
	var h := get_viewport().get_visible_rect().size.y
	var tween := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(curtain, "position:y", h, 0.28)
	await tween.finished
	curtain.visible = false
	curtain.position.y = 0.0
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
