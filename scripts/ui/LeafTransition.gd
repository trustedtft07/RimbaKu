extends CanvasLayer

const EDGE_OVERHANG: float = 128.0
const COVER_DURATION: float = 0.36
const REVEAL_DURATION: float = 0.38

var _leafSpecs: Array[Dictionary] = []
var _activeTween: Tween

@onready var rootControl: Control = $Root
@onready var curtainPanel: Control = $Root/Curtain
@onready var emblemRect: TextureRect = $Root/Curtain/Emblem
@onready var swirlRoot: Control = $Root/SwirlLeaves


func _ready() -> void:
	rootControl.visible = false
	rootControl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cacheLeafSpecs()


func cover() -> void:
	_killActiveTween()
	AudioManager.play_sfx("sfx_transition_whoosh", -4.0)
	var vpSize: Vector2 = get_viewport().get_visible_rect().size
	var startY: float = -(vpSize.y + EDGE_OVERHANG)

	rootControl.visible = true
	rootControl.mouse_filter = Control.MOUSE_FILTER_STOP
	curtainPanel.position.y = startY
	curtainPanel.modulate.a = 1.0

	emblemRect.scale = Vector2(0.68, 0.68)
	emblemRect.rotation = -0.22
	emblemRect.modulate.a = 0.0

	var tween: Tween = create_tween()
	_activeTween = tween

	tween.tween_property(curtainPanel, "position:y", 0.0, COVER_DURATION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(emblemRect, "scale", Vector2.ONE, COVER_DURATION * 0.85).set_delay(0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(emblemRect, "rotation", 0.0, COVER_DURATION * 0.85).set_delay(0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(emblemRect, "modulate:a", 1.0, 0.16).set_delay(0.08)

	for i: int in range(_leafSpecs.size()):
		var spec: Dictionary = _leafSpecs[i]
		var leaf: TextureRect = spec["node"] as TextureRect
		var basePos: Vector2 = spec["pos"]
		var baseRot: float = float(spec["rot"])
		var windDir: float = -1.0 if i % 2 == 0 else 1.0
		var delay: float = 0.015 * float(i % 6)

		leaf.position = basePos + Vector2(windDir * -95.0, -vpSize.y * 0.55 - 40.0 * float(i % 3))
		leaf.rotation = baseRot - windDir * 0.75
		leaf.scale = Vector2(0.55, 0.55)
		leaf.modulate.a = 0.0

		var dur: float = COVER_DURATION * (0.82 + 0.05 * float(i % 4))
		tween.parallel().tween_property(leaf, "position", basePos, dur).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.parallel().tween_property(leaf, "rotation", baseRot + windDir * 0.14, dur).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(leaf, "scale", Vector2.ONE, dur * 0.75).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.parallel().tween_property(leaf, "modulate:a", 1.0, 0.14).set_delay(delay)

	await tween.finished


func reveal() -> void:
	_killActiveTween()
	var vpSize: Vector2 = get_viewport().get_visible_rect().size
	var exitY: float = vpSize.y + EDGE_OVERHANG

	var tween: Tween = create_tween()
	_activeTween = tween

	tween.tween_property(curtainPanel, "position:y", exitY, REVEAL_DURATION).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(emblemRect, "scale", Vector2(0.72, 0.72), REVEAL_DURATION * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(emblemRect, "rotation", 0.24, REVEAL_DURATION * 0.6)
	tween.parallel().tween_property(emblemRect, "modulate:a", 0.0, REVEAL_DURATION * 0.55)

	for i: int in range(_leafSpecs.size()):
		var spec: Dictionary = _leafSpecs[i]
		var leaf: TextureRect = spec["node"] as TextureRect
		var basePos: Vector2 = spec["pos"]
		var baseRot: float = float(spec["rot"])
		var windDir: float = 1.0 if i % 2 == 0 else -1.0
		var delay: float = 0.012 * float(i % 5)
		var driftPos: Vector2 = basePos + Vector2(windDir * (110.0 + 18.0 * float(i % 3)), vpSize.y * 0.52 + 70.0)
		var dur: float = REVEAL_DURATION * (0.85 + 0.06 * float(i % 3))

		tween.parallel().tween_property(leaf, "position", driftPos, dur).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(leaf, "rotation", baseRot + windDir * 0.85, dur).set_delay(delay).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(leaf, "scale", Vector2(0.7, 0.7), dur).set_delay(delay)
		tween.parallel().tween_property(leaf, "modulate:a", 0.0, dur * 0.55).set_delay(delay + dur * 0.42)

	await tween.finished
	_resetLeaves()
	curtainPanel.position.y = 0.0
	rootControl.visible = false
	rootControl.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _cacheLeafSpecs() -> void:
	_leafSpecs.clear()
	for child: Node in swirlRoot.get_children():
		if child is TextureRect:
			var leafRect: TextureRect = child as TextureRect
			leafRect.pivot_offset = leafRect.size * 0.5
			_leafSpecs.append({
				"node": leafRect,
				"pos": leafRect.position,
				"rot": leafRect.rotation,
			})


func _resetLeaves() -> void:
	for spec: Dictionary in _leafSpecs:
		var leaf: TextureRect = spec["node"] as TextureRect
		leaf.position = spec["pos"]
		leaf.rotation = float(spec["rot"])
		leaf.scale = Vector2.ONE
		leaf.modulate.a = 1.0


func _killActiveTween() -> void:
	if _activeTween != null and _activeTween.is_valid():
		_activeTween.kill()
	_activeTween = null
