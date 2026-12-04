extends Node

signal progress_changed
signal mute_changed(muted: bool)

var prologue_done: bool = false
var discovered_functions: Dictionary = {}
var discovered_layers: Dictionary = {}
var unlocked_specimens: Dictionary = {}
var best_quiz_score: int = 0
var quiz_played: bool = false
var checked_commitments: Array[bool] = [false, false, false, false, false]
var actions_completed: bool = false
var is_muted: bool = false


func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("Missing JSON file: %s" % path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_warning("Invalid JSON format in: %s" % path)
	return parsed


func mark_function_discovered(func_id: String) -> void:
	if not discovered_functions.has(func_id):
		discovered_functions[func_id] = true
		progress_changed.emit()


func mark_layer_discovered(layer_id: String) -> void:
	if not discovered_layers.has(layer_id):
		discovered_layers[layer_id] = true
		progress_changed.emit()


func unlock_specimen(specimen_id: String) -> void:
	if not unlocked_specimens.has(specimen_id):
		unlocked_specimens[specimen_id] = true
		progress_changed.emit()


func record_quiz_result(score: int) -> void:
	quiz_played = true
	if score > best_quiz_score:
		best_quiz_score = score
	progress_changed.emit()


func set_commitment(index: int, checked: bool) -> void:
	if index < 0 or index >= checked_commitments.size():
		return
	checked_commitments[index] = checked
	progress_changed.emit()


func get_checked_count() -> int:
	var count := 0
	for item in checked_commitments:
		if item:
			count += 1
	return count


func get_badge_info(score: int) -> Dictionary:
	if score >= 7:
		return {
			"title": "Lencana Emas: Penjaga Hutan",
			"desc": "Luar biasa! Pemahamanmu tentang hutan tropis dan satwa langka Indonesia sudah matang.",
			"color": Color("#D97706")
		}
	if score >= 4:
		return {
			"title": "Lencana Perak: Penjelajah Rimba",
			"desc": "Bagus sekali! Kamu sudah mengenal banyak hal tentang hutan. Coba ulangi kuis untuk meraih Lencana Penjaga Hutan.",
			"color": Color("#4B5563")
		}
	return {
		"title": "Lencana Perunggu: Sahabat Alam",
		"desc": "Awal yang baik! Jelajahi lagi Kenali Hutan dan Koleksi Rimba lalu coba kuisnya kembali.",
		"color": Color("#92400E")
	}


func get_tycoon_summary() -> String:
	const save_path := "user://suaka_tycoon_v2_save.json"
	if not FileAccess.file_exists(save_path):
		return "4 Zona · 56 Lahan"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (parsed is Dictionary):
		return "4 Zona · 56 Lahan"
	var summary: Dictionary = parsed.get("summary", {})
	var slots_open := int(summary.get("unlocked_slots", 6))
	var slots_total := int(summary.get("total_slots", 56))
	var fauna_cnt := int(summary.get("fauna_count", 0))
	var fauna_tot := int(summary.get("fauna_total", 8))
	return "%d/%d Lahan · %d/%d Satwa" % [slots_open, slots_total, fauna_cnt, fauna_tot]


func toggle_mute() -> bool:
	is_muted = not is_muted
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, is_muted)
	mute_changed.emit(is_muted)
	return is_muted
