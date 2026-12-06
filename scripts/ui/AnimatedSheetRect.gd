@tool
class_name AnimatedSheetRect
extends TextureRect

@export var sheet_texture: Texture2D:
	set(value):
		sheet_texture = value
		_setup_atlas()

@export var hframes: int = 4:
	set(value):
		hframes = maxi(1, value)
		_setup_atlas()

# Non-uniform cadence gives a natural idle breathe + brief blink on the final frame.
@export var frame_durations: PackedFloat32Array = PackedFloat32Array([0.85, 0.36, 0.78, 0.16])
@export var playing: bool = true
@export var randomize_phase: bool = true

var _atlas: AtlasTexture
var _frame_idx: int = 0
var _elapsed: float = 0.0
var _frame_size: Vector2 = Vector2.ZERO
var _hop_tween: Tween
var _has_hop_base: bool = false
var _hop_base_y: float = 0.0


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_setup_atlas()
	if not Engine.is_editor_hint() and randomize_phase and hframes > 1 and frame_durations.size() > 0:
		_frame_idx = randi() % hframes
		_elapsed = randf() * _duration_for(_frame_idx)
		_apply_frame(_frame_idx)


func set_sheet(tex: Texture2D, frames: int = 4) -> void:
	hframes = maxi(1, frames)
	sheet_texture = tex


func set_static_texture(tex: Texture2D) -> void:
	playing = false
	sheet_texture = null
	_atlas = null
	texture = tex


func play_hop(height: float = 8.0, duration: float = 0.28) -> void:
	if Engine.is_editor_hint():
		return
	if _hop_tween and _hop_tween.is_valid():
		_hop_tween.kill()
		if _has_hop_base:
			position.y = _hop_base_y
	else:
		_hop_base_y = position.y
		_has_hop_base = true
	pivot_offset = Vector2(size.x * 0.5, size.y)
	_hop_tween = create_tween()
	_hop_tween.tween_property(self, "scale", Vector2(1.06, 0.94), duration * 0.25)
	_hop_tween.tween_property(self, "scale", Vector2(0.96, 1.06), duration * 0.35).set_trans(Tween.TRANS_SINE)
	_hop_tween.parallel().tween_property(self, "position:y", _hop_base_y - height, duration * 0.35)
	_hop_tween.tween_property(self, "scale", Vector2.ONE, duration * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hop_tween.parallel().tween_property(self, "position:y", _hop_base_y, duration * 0.4)
	_hop_tween.tween_callback(func() -> void: _has_hop_base = false)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not playing or _atlas == null or hframes <= 1:
		return
	_elapsed += delta
	var dur := _duration_for(_frame_idx)
	if _elapsed < dur:
		return
	_elapsed -= dur
	_frame_idx = (_frame_idx + 1) % hframes
	_apply_frame(_frame_idx)


func _setup_atlas() -> void:
	if sheet_texture == null:
		return
	var tex_size := sheet_texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	_frame_size = Vector2(tex_size.x / float(hframes), tex_size.y)
	if _atlas == null:
		_atlas = AtlasTexture.new()
	_atlas.atlas = sheet_texture
	_atlas.filter_clip = true
	_frame_idx = 0 if Engine.is_editor_hint() else (_frame_idx % hframes)
	_apply_frame(_frame_idx)
	texture = _atlas


func _apply_frame(idx: int) -> void:
	if _atlas == null or _frame_size.x <= 0.0:
		return
	_atlas.region = Rect2(float(idx) * _frame_size.x, 0.0, _frame_size.x, _frame_size.y)


func _duration_for(idx: int) -> float:
	if frame_durations.is_empty():
		return 0.4
	return maxf(0.05, frame_durations[idx % frame_durations.size()])
