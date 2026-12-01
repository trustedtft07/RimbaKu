extends Node

const LEAF_TRANSITION_SCENE := preload("res://scenes/ui/LeafTransition.tscn")
const HUB_SCENE := "res://scenes/main/MainHub.tscn"

var _history: Array[String] = []
var _current_scene: String = ""
var _transition_layer: Node
var _is_busy: bool = false


func _ready() -> void:
	_transition_layer = LEAF_TRANSITION_SCENE.instantiate()
	add_child(_transition_layer)
	if get_tree().current_scene:
		_current_scene = get_tree().current_scene.scene_file_path


func go_to(scene_path: String, push_history: bool = true) -> void:
	if _is_busy:
		return
	_is_busy = true

	if push_history and not _current_scene.is_empty() and _current_scene != scene_path:
		_history.append(_current_scene)

	AudioManager.play_sfx("sfx_transition_whoosh")
	await _transition_layer.cover()

	var err := get_tree().change_scene_to_file(scene_path)
	if err == OK:
		_current_scene = scene_path
	else:
		push_warning("Failed to load scene: %s" % scene_path)

	await get_tree().process_frame
	await _transition_layer.reveal()
	_is_busy = false


func go_back() -> void:
	if _history.is_empty():
		go_to(HUB_SCENE, false)
		return
	var prev: String = _history.pop_back()
	go_to(prev, false)


func reset_to_hub() -> void:
	_history.clear()
	go_to(HUB_SCENE, false)
