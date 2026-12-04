class_name TycoonManager
extends Node

signal state_changed
signal plot_updated(layer_id: String, slot_idx: int)
signal fauna_arrived(fauna_info: Dictionary)
signal harvest_bubble_ready(layer_id: String, slot_idx: int, amount: int)

const DATA_PATH := "res://data/tycoon_data.json"
const SAVE_PATH := "user://suaka_tycoon_save.json"
const AURA_RADIUS_3D := 5.2

var config: Dictionary = {}
var trees_by_id: Dictionary = {}
var facilities_by_id: Dictionary = {}
var research_by_id: Dictionary = {}
var fauna_by_id: Dictionary = {}
var layers_by_id: Dictionary = {}

var energy: float = 220.0
var research_points: float = 40.0
var current_layer: String = "lantai"
var view_mode: String = "2d"

# { layer_id: { slot_idx_str: { "kind": "tree"|"facility", "id": String, "level": int } } }
var layer_plots: Dictionary = {}
var completed_research: Dictionary = {}
var visited_fauna: Dictionary = {}
var claimed_chapter_bonus: int = 0

var _tick_accum: float = 0.0
var _bubble_accum: float = 0.0
var _save_accum: float = 0.0


func _ready() -> void:
	_load_config()
	if not _load_save():
		_init_new_sanctuary()
	_grant_chapter_progress_bonus()
	_check_fauna_unlocks(false)


func _process(delta: float) -> void:
	var e_rate := get_energy_per_sec()
	var r_rate := get_research_per_min() / 60.0
	energy += e_rate * delta
	research_points += r_rate * delta

	_tick_accum += delta
	if _tick_accum >= 0.25:
		_tick_accum = 0.0
		state_changed.emit()

	_bubble_accum += delta
	if _bubble_accum >= 8.0:
		_bubble_accum = 0.0
		_try_emit_harvest_bubble()

	_save_accum += delta
	if _save_accum >= 12.0:
		_save_accum = 0.0
		save_state()


func _exit_tree() -> void:
	save_state()


func _load_config() -> void:
	var loaded: Variant = GameState.load_json(DATA_PATH)
	if not (loaded is Dictionary):
		return
	config = loaded
	for item in config.get("trees", []):
		trees_by_id[str(item["id"])] = item
	for item in config.get("facilities", []):
		facilities_by_id[str(item["id"])] = item
	for item in config.get("research", []):
		research_by_id[str(item["id"])] = item
	for item in config.get("fauna", []):
		fauna_by_id[str(item["id"])] = item
	for item in config.get("layers", []):
		layers_by_id[str(item["id"])] = item


func _init_new_sanctuary() -> void:
	energy = 220.0
	research_points = 40.0
	current_layer = "lantai"
	view_mode = "2d"
	layer_plots.clear()
	completed_research.clear()
	visited_fauna.clear()

	for layer in config.get("layers", []):
		layer_plots[str(layer["id"])] = {}
	for res in config.get("research", []):
		if bool(res.get("completed_default", false)):
			completed_research[str(res["id"])] = true

	# Start with one living Perintis Lv.2 tree so the clearing immediately breathes and ticks.
	layer_plots["lantai"]["0"] = { "kind": "tree", "id": "perintis", "level": 2 }


func _grant_chapter_progress_bonus() -> void:
	var earned := GameState.discovered_functions.size() * 4 \
		+ GameState.discovered_layers.size() * 4 \
		+ GameState.unlocked_specimens.size() * 5 \
		+ GameState.best_quiz_score * 3
	if earned > claimed_chapter_bonus:
		research_points += float(earned - claimed_chapter_bonus)
		claimed_chapter_bonus = earned
		save_state()


func get_sanctuary_xp() -> int:
	var xp := 0
	for layer_id in layer_plots.keys():
		var slots: Dictionary = layer_plots[layer_id]
		for slot_key in slots.keys():
			var entry: Dictionary = slots[slot_key]
			if str(entry.get("kind", "")) == "tree":
				xp += int(entry.get("level", 1)) * 12
			else:
				xp += 25
	xp += visited_fauna.size() * 30
	xp += maxi(completed_research.size() - 1, 0) * 20
	return xp


func get_sanctuary_level() -> int:
	var xp := get_sanctuary_xp()
	if xp >= 360:
		return 5
	if xp >= 230:
		return 4
	if xp >= 120:
		return 3
	if xp >= 48:
		return 2
	return 1


func get_level_progress_ratio() -> float:
	var thresholds := [0, 48, 120, 230, 360]
	var lv := get_sanctuary_level()
	if lv >= 5:
		return 1.0
	var xp := get_sanctuary_xp()
	var low: int = thresholds[lv - 1]
	var high: int = thresholds[lv]
	return clampf(float(xp - low) / float(maxi(high - low, 1)), 0.0, 1.0)


func is_layer_unlocked(layer_id: String) -> bool:
	var info: Dictionary = layers_by_id.get(layer_id, {})
	if bool(info.get("unlocked_default", false)):
		return true
	var req := str(info.get("research_id", ""))
	return not req.is_empty() and completed_research.has(req)


func is_slot_unlocked(slot_idx: int) -> bool:
	var plots: Array = config.get("plots", [])
	if slot_idx < 0 or slot_idx >= plots.size():
		return false
	return get_sanctuary_level() >= int(plots[slot_idx].get("unlock_level", 1))


func get_plot_entry(layer_id: String, slot_idx: int) -> Dictionary:
	var slots: Dictionary = layer_plots.get(layer_id, {})
	var key := str(slot_idx)
	if slots.has(key):
		return slots[key] as Dictionary
	return {}


func has_research(res_id: String) -> bool:
	return res_id.is_empty() or completed_research.has(res_id)


func can_research(res_id: String) -> bool:
	if not research_by_id.has(res_id) or completed_research.has(res_id):
		return false
	var info: Dictionary = research_by_id[res_id]
	var req := str(info.get("requires", ""))
	if not req.is_empty() and not completed_research.has(req):
		return false
	return research_points >= float(info.get("cost", 0))


func start_research(res_id: String) -> bool:
	if not can_research(res_id):
		return false
	var info: Dictionary = research_by_id[res_id]
	research_points -= float(info.get("cost", 0))
	completed_research[res_id] = true
	_check_fauna_unlocks(true)
	save_state()
	state_changed.emit()
	return true


func get_cost_discount() -> float:
	var mult := 1.0
	if get_facility_count("rumah_kompos") > 0:
		mult *= 0.85
	if visited_fauna.has("tapir"):
		var bonus := 0.18 if has_research("kon_koridor") else 0.15
		mult *= (1.0 - bonus)
	return mult


func get_tree_plant_cost(tree_id: String) -> int:
	var info: Dictionary = trees_by_id.get(tree_id, {})
	var base := float(info.get("base_cost", 40))
	var existing := get_tree_count(tree_id)
	var scaled := base * pow(1.22, float(existing))
	return maxi(10, int(round(scaled * get_cost_discount())))


func get_tree_upgrade_cost(tree_id: String, current_lv: int) -> int:
	var info: Dictionary = trees_by_id.get(tree_id, {})
	var base := float(info.get("base_cost", 40))
	var mult := float(info.get("upgrade_mult", 1.65))
	var raw := base * pow(mult, float(current_lv))
	return maxi(15, int(round(raw * get_cost_discount())))


func get_facility_cost(fac_id: String) -> int:
	var info: Dictionary = facilities_by_id.get(fac_id, {})
	var base := float(info.get("base_cost", 220))
	var count := get_facility_count(fac_id)
	return maxi(50, int(round(base * pow(1.6, float(count)) * get_cost_discount())))


func get_facility_count(fac_id: String) -> int:
	var total := 0
	for layer_id in layer_plots.keys():
		var slots: Dictionary = layer_plots[layer_id]
		for entry in slots.values():
			if str(entry.get("kind", "")) == "facility" and str(entry.get("id", "")) == fac_id:
				total += 1
	return total


func get_tree_count(tree_id: String = "") -> int:
	var total := 0
	for layer_id in layer_plots.keys():
		var slots: Dictionary = layer_plots[layer_id]
		for entry in slots.values():
			if str(entry.get("kind", "")) != "tree":
				continue
			if tree_id.is_empty() or str(entry.get("id", "")) == tree_id:
				total += 1
	return total


func _count_trees_at_least_level(min_lv: int) -> int:
	var total := 0
	for layer_id in layer_plots.keys():
		var slots: Dictionary = layer_plots[layer_id]
		for entry in slots.values():
			if str(entry.get("kind", "")) == "tree" and int(entry.get("level", 1)) >= min_lv:
				total += 1
	return total


func is_plot_in_water_aura(layer_id: String, slot_idx: int) -> bool:
	var plots: Array = config.get("plots", [])
	if slot_idx < 0 or slot_idx >= plots.size():
		return false
	var p_arr: Array = plots[slot_idx]["pos_3d"]
	var pos := Vector2(float(p_arr[0]), float(p_arr[1]))
	var slots: Dictionary = layer_plots.get(layer_id, {})
	for k in slots.keys():
		var entry: Dictionary = slots[k]
		if str(entry.get("kind", "")) == "facility" and str(entry.get("id", "")) == "sumur_resapan":
			var f_idx := int(k)
			if f_idx >= 0 and f_idx < plots.size():
				var f_arr: Array = plots[f_idx]["pos_3d"]
				var f_pos := Vector2(float(f_arr[0]), float(f_arr[1]))
				if pos.distance_to(f_pos) <= AURA_RADIUS_3D:
					return true
	return false


func get_global_multiplier() -> float:
	var mult := 1.0
	var fauna_scale := 1.2 if has_research("kon_koridor") else 1.0
	if has_research("kon_irigasi"):
		mult *= 1.20
	if get_facility_count("menara_kanopi") > 0:
		mult *= 1.35
	if visited_fauna.has("macan_dahan"):
		mult *= (1.0 + 0.25 * fauna_scale)
	if visited_fauna.has("elang_jawa"):
		mult *= (1.0 + 0.50 * fauna_scale)
	return mult


func get_plot_energy_rate(layer_id: String, slot_idx: int, level_override: int = -1) -> float:
	var entry := get_plot_entry(layer_id, slot_idx)
	if entry.is_empty() or str(entry.get("kind", "")) != "tree":
		return 0.0
	var tree_id := str(entry["id"])
	var lv := level_override if level_override > 0 else int(entry.get("level", 1))
	var info: Dictionary = trees_by_id.get(tree_id, {})
	var base := float(info.get("energy_rate", 4.0)) * (1.0 + 0.65 * float(lv - 1))

	var fauna_scale := 1.2 if has_research("kon_koridor") else 1.0
	if tree_id == "buah" and visited_fauna.has("orangutan"):
		base *= (1.0 + 0.25 * fauna_scale)
	if is_plot_in_water_aura(layer_id, slot_idx):
		var water_bonus := 0.30
		if visited_fauna.has("badak"):
			water_bonus += 0.20 * fauna_scale
		base *= (1.0 + water_bonus)

	return base * get_global_multiplier()


func get_energy_per_sec() -> float:
	var total := 0.0
	for layer_id in layer_plots.keys():
		var slots: Dictionary = layer_plots[layer_id]
		for k in slots.keys():
			total += get_plot_energy_rate(layer_id, int(k))
	return total


func get_research_per_min() -> float:
	var total := 0.0
	for layer_id in layer_plots.keys():
		var slots: Dictionary = layer_plots[layer_id]
		for entry in slots.values():
			if str(entry.get("kind", "")) == "tree":
				var info: Dictionary = trees_by_id.get(str(entry["id"]), {})
				var base_r := float(info.get("research_rate_min", 0.0))
				if base_r > 0.0:
					total += base_r * (1.0 + 0.45 * float(int(entry.get("level", 1)) - 1))
			elif str(entry.get("kind", "")) == "facility" and str(entry.get("id", "")) == "pos_pengamatan":
				total += 4.0 + float(visited_fauna.size()) * 0.75

	if visited_fauna.has("cenderawasih"):
		var bonus := 0.36 if has_research("kon_koridor") else 0.30
		total *= (1.0 + bonus)
	if get_facility_count("menara_kanopi") > 0:
		total *= 1.35
	return total


func plant_tree(layer_id: String, slot_idx: int, tree_id: String) -> bool:
	if not is_layer_unlocked(layer_id) or not is_slot_unlocked(slot_idx):
		return false
	if not get_plot_entry(layer_id, slot_idx).is_empty():
		return false
	var info: Dictionary = trees_by_id.get(tree_id, {})
	if info.is_empty() or not has_research(str(info.get("research_req", ""))):
		return false
	var cost := get_tree_plant_cost(tree_id)
	if energy < float(cost):
		return false

	energy -= float(cost)
	var start_lv := 2 if has_research("kon_bibit") else 1
	layer_plots[layer_id][str(slot_idx)] = { "kind": "tree", "id": tree_id, "level": start_lv }
	_check_fauna_unlocks(true)
	save_state()
	plot_updated.emit(layer_id, slot_idx)
	state_changed.emit()
	return true


func upgrade_plot(layer_id: String, slot_idx: int) -> bool:
	var entry := get_plot_entry(layer_id, slot_idx)
	if entry.is_empty() or str(entry.get("kind", "")) != "tree":
		return false
	var tree_id := str(entry["id"])
	var lv := int(entry.get("level", 1))
	var max_lv := int(trees_by_id.get(tree_id, {}).get("max_level", 5))
	if lv >= max_lv:
		return false
	var cost := get_tree_upgrade_cost(tree_id, lv)
	if energy < float(cost):
		return false

	energy -= float(cost)
	entry["level"] = lv + 1
	layer_plots[layer_id][str(slot_idx)] = entry
	_check_fauna_unlocks(true)
	save_state()
	plot_updated.emit(layer_id, slot_idx)
	state_changed.emit()
	return true


func build_facility(layer_id: String, slot_idx: int, fac_id: String) -> bool:
	if not is_layer_unlocked(layer_id) or not is_slot_unlocked(slot_idx):
		return false
	if not get_plot_entry(layer_id, slot_idx).is_empty():
		return false
	var info: Dictionary = facilities_by_id.get(fac_id, {})
	if info.is_empty() or not has_research(str(info.get("research_req", ""))):
		return false
	if get_facility_count(fac_id) >= int(info.get("max_count", 1)):
		return false
	var cost := get_facility_cost(fac_id)
	if energy < float(cost):
		return false

	energy -= float(cost)
	layer_plots[layer_id][str(slot_idx)] = { "kind": "facility", "id": fac_id, "level": 1 }
	_check_fauna_unlocks(true)
	save_state()
	plot_updated.emit(layer_id, slot_idx)
	state_changed.emit()
	return true


func find_first_empty_slot(layer_id: String) -> int:
	var plots: Array = config.get("plots", [])
	for i in range(plots.size()):
		if is_slot_unlocked(i) and get_plot_entry(layer_id, i).is_empty():
			return i
	return -1


func collect_harvest_bonus(amount: int) -> void:
	energy += float(amount)
	state_changed.emit()


func _try_emit_harvest_bubble() -> void:
	var slots: Dictionary = layer_plots.get(current_layer, {})
	var tree_slots: Array[int] = []
	for k in slots.keys():
		if str(slots[k].get("kind", "")) == "tree":
			tree_slots.append(int(k))
	if tree_slots.is_empty():
		return
	var pick := tree_slots[randi() % tree_slots.size()]
	var bonus := maxi(8, int(round(get_plot_energy_rate(current_layer, pick) * 4.0)))
	harvest_bubble_ready.emit(current_layer, pick, bonus)


func _check_fauna_unlocks(notify: bool) -> void:
	var checks := {
		"tapir": get_tree_count() >= 2,
		"badak": get_facility_count("sumur_resapan") >= 1,
		"orangutan": get_tree_count("buah") >= 1,
		"cenderawasih": get_tree_count("buah") >= 1 and get_facility_count("pos_pengamatan") >= 1,
		"macan_dahan": has_research("hab_understory") and _count_trees_at_least_level(3) >= 2,
		"elang_jawa": get_tree_count("meranti") >= 1,
	}
	for fid in checks.keys():
		if checks[fid] and not visited_fauna.has(fid):
			visited_fauna[fid] = true
			var info: Dictionary = fauna_by_id.get(fid, {})
			var spec_id := str(info.get("specimen_id", ""))
			if not spec_id.is_empty():
				GameState.unlock_specimen(spec_id)
			if notify and not info.is_empty():
				fauna_arrived.emit(info)


func get_tree_svg_path(tree_id: String, lv: int) -> String:
	var info: Dictionary = trees_by_id.get(tree_id, {})
	var stages: Array = info.get("stage_svgs", [])
	if stages.is_empty():
		return str(info.get("icon_svg", ""))
	return str(stages[clampi(lv - 1, 0, stages.size() - 1)])


func get_tree_glb_path(tree_id: String, lv: int) -> String:
	var info: Dictionary = trees_by_id.get(tree_id, {})
	var stages: Array = info.get("stage_glbs", [])
	if stages.is_empty():
		return ""
	return str(stages[clampi(lv - 1, 0, stages.size() - 1)])


func save_state() -> void:
	var payload := {
		"energy": energy,
		"research_points": research_points,
		"current_layer": current_layer,
		"view_mode": view_mode,
		"layer_plots": layer_plots,
		"completed_research": completed_research,
		"visited_fauna": visited_fauna,
		"claimed_chapter_bonus": claimed_chapter_bonus,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(payload, "\t"))


func _load_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		return false
	energy = float(parsed.get("energy", 220.0))
	research_points = float(parsed.get("research_points", 40.0))
	current_layer = str(parsed.get("current_layer", "lantai"))
	view_mode = str(parsed.get("view_mode", "2d"))
	layer_plots = parsed.get("layer_plots", {})
	completed_research = parsed.get("completed_research", {})
	visited_fauna = parsed.get("visited_fauna", {})
	claimed_chapter_bonus = int(parsed.get("claimed_chapter_bonus", 0))
	for layer in config.get("layers", []):
		var lid := str(layer["id"])
		if not layer_plots.has(lid):
			layer_plots[lid] = {}
	return true
