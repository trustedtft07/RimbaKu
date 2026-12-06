class_name TycoonManager
extends Node

signal state_changed
signal slot_updated(slot_id: String)
signal zone_unlocked(zone_id: String)
signal research_completed(research_id: String)
signal fauna_arrived(fauna_id: String)
signal harvest_bubble_spawned(slot_id: String, amount: int)
signal harvest_collected(slot_id: String, amount: int)
signal sanctuary_completed
signal toast_requested(text: String)

const DATA_PATH := "res://data/tycoon_data.json"
const SAVE_PATH := "user://suaka_tycoon_v2_save.json"

var config: Dictionary = {}
var zones_by_id: Dictionary = {}
var flora_by_id: Dictionary = {}
var facilities_by_id: Dictionary = {}
var research_by_id: Dictionary = {}
var fauna_by_id: Dictionary = {}

var energy: float = 90.0
var research_points: float = 0.0
var unlocked_zones: Dictionary = {}
var slots: Dictionary = {}
var slot_order: Array[String] = []
var completed_research: Dictionary = {}
var unlocked_fauna: Dictionary = {}
var active_bubbles: Dictionary = {}
var victory_triggered: bool = false

var _save_timer: float = 0.0
var _bubble_timer: float = 4.0
var _sync_timer: float = 0.0


func _ready() -> void:
	load_config()
	_init_default_state()
	load_save()
	_check_fauna_conditions(false)


func load_config() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("TycoonManager: missing " + DATA_PATH)
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("TycoonManager: invalid JSON in " + DATA_PATH)
		return
	config = parsed

	zones_by_id.clear()
	for z in config.get("zones", []):
		zones_by_id[String(z["id"])] = z

	flora_by_id.clear()
	for f in config.get("flora", []):
		flora_by_id[String(f["id"])] = f

	facilities_by_id.clear()
	for fac in config.get("facilities", []):
		facilities_by_id[String(fac["id"])] = fac

	research_by_id.clear()
	for r in config.get("research", []):
		research_by_id[String(r["id"])] = r

	fauna_by_id.clear()
	for fa in config.get("fauna", []):
		fauna_by_id[String(fa["id"])] = fa


func _init_default_state() -> void:
	if config.is_empty():
		load_config()
	var world_cfg: Dictionary = config.get("world", {})
	energy = float(world_cfg.get("starting_energy", 90.0))
	research_points = float(world_cfg.get("starting_research", 0.0))
	unlocked_zones = { "lantai": true }
	completed_research = {}
	unlocked_fauna = {}
	active_bubbles = {}
	victory_triggered = false
	slots.clear()
	slot_order.clear()

	var zone_w := float(world_cfg.get("zone_width", 1920))
	var layout: Dictionary = config.get("zone_slot_layout", {})

	for z in config.get("zones", []):
		var zid := String(z["id"])
		var zidx := int(z["index"])
		var ox := float(zidx) * zone_w
		var zone_open := unlocked_zones.has(zid)

		var riset_pts: Array = layout.get("riset", [])
		for i in riset_pts.size():
			var pt: Dictionary = riset_pts[i]
			_register_slot(
				"%s_riset_%d" % [zid, i],
				zid, zidx, "riset", i,
				ox + float(pt["x"]), float(pt["y"]),
				zone_open, 0
			)

		var tanam_pts: Array = layout.get("tanam", [])
		var tanam_costs: Array = z.get("slot_tanam_costs", [])
		for i in tanam_pts.size():
			var pt: Dictionary = tanam_pts[i]
			var unlock_cost := int(tanam_costs[i]) if i < tanam_costs.size() else 100
			_register_slot(
				"%s_tanam_%d" % [zid, i],
				zid, zidx, "tanam", i,
				ox + float(pt["x"]), float(pt["y"]),
				zone_open and unlock_cost == 0, unlock_cost
			)

		var fac_pts: Array = layout.get("fasilitas", [])
		var fac_costs: Array = z.get("slot_fasilitas_costs", [])
		for i in fac_pts.size():
			var pt: Dictionary = fac_pts[i]
			var unlock_cost := int(fac_costs[i]) if i < fac_costs.size() else 200
			_register_slot(
				"%s_fasilitas_%d" % [zid, i],
				zid, zidx, "fasilitas", i,
				ox + float(pt["x"]), float(pt["y"]),
				zone_open and unlock_cost == 0, unlock_cost
			)

		var satwa_pts: Array = layout.get("satwa", [])
		for i in satwa_pts.size():
			var pt: Dictionary = satwa_pts[i]
			_register_slot(
				"%s_satwa_%d" % [zid, i],
				zid, zidx, "satwa", i,
				ox + float(pt["x"]), float(pt["y"]),
				zone_open, 0
			)

	# Starter Rafflesia in Zone 1 so the sanctuary produces energy immediately.
	if slots.has("lantai_tanam_0"):
		slots["lantai_tanam_0"]["item_id"] = "rafflesia"
		slots["lantai_tanam_0"]["level"] = 1


func _register_slot(
	sid: String,
	zone_id: String,
	zone_index: int,
	slot_type: String,
	local_idx: int,
	x: float,
	y: float,
	unlocked: bool,
	unlock_cost: int
) -> void:
	slots[sid] = {
		"id": sid,
		"zone_id": zone_id,
		"zone_index": zone_index,
		"type": slot_type,
		"local_idx": local_idx,
		"x": x,
		"y": y,
		"unlocked": unlocked,
		"unlock_cost": unlock_cost,
		"item_id": "",
		"level": 0,
	}
	slot_order.append(sid)


func _process(delta: float) -> void:
	var e_rate := get_energy_per_sec()
	var r_rate := get_research_per_min() / 60.0
	if e_rate > 0.0:
		energy += e_rate * delta
	if r_rate > 0.0:
		research_points += r_rate * delta

	_bubble_timer -= delta
	if _bubble_timer <= 0.0:
		_try_spawn_harvest_bubble()
		var speed_mult := 1.0 + _get_bubble_speed_bonus()
		_bubble_timer = maxf(3.2, 7.5 / speed_mult)

	_sync_timer += delta
	if _sync_timer >= 0.25:
		_sync_timer = 0.0
		state_changed.emit()

	_save_timer += delta
	if _save_timer >= 8.0:
		_save_timer = 0.0
		save_game()


func get_zone_slots(zone_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) == zone_id:
			result.append(s)
	return result


func is_zone_unlocked(zone_id: String) -> bool:
	return unlocked_zones.has(zone_id)


func can_unlock_zone(zone_id: String) -> Dictionary:
	if not zones_by_id.has(zone_id):
		return { "ok": false, "reason": "Zona tidak ditemukan" }
	if unlocked_zones.has(zone_id):
		return { "ok": false, "reason": "Zona sudah terbuka" }
	var z: Dictionary = zones_by_id[zone_id]
	var prev_idx := int(z["index"]) - 1
	if prev_idx >= 0:
		var prev_id := String(config["zones"][prev_idx]["id"])
		if not unlocked_zones.has(prev_id):
			return { "ok": false, "reason": "Buka zona sebelumnya dulu" }
	var req_res := String(z.get("unlock_research_id", ""))
	if not req_res.is_empty() and not completed_research.has(req_res):
		var rname := String(research_by_id.get(req_res, {}).get("name", req_res))
		return { "ok": false, "reason": "Perlu Riset: " + rname }
	var cost := float(z.get("unlock_energy", 0))
	if energy < cost:
		return { "ok": false, "reason": "Butuh %d Energi" % int(cost) }
	return { "ok": true, "cost": int(cost) }


func unlock_zone(zone_id: String) -> bool:
	var check := can_unlock_zone(zone_id)
	if not check["ok"]:
		toast_requested.emit(String(check["reason"]))
		return false
	energy -= float(check["cost"])
	unlocked_zones[zone_id] = true

	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) != zone_id:
			continue
		if int(s["unlock_cost"]) == 0:
			s["unlocked"] = true
			slot_updated.emit(sid)

	var zname := String(zones_by_id[zone_id]["name"])
	toast_requested.emit("Zona terbuka: " + zname)
	zone_unlocked.emit(zone_id)
	_check_fauna_conditions(true)
	save_game()
	state_changed.emit()
	return true


func can_unlock_slot(slot_id: String) -> Dictionary:
	if not slots.has(slot_id):
		return { "ok": false, "reason": "Lahan tidak ditemukan" }
	var s: Dictionary = slots[slot_id]
	if bool(s["unlocked"]):
		return { "ok": false, "reason": "Lahan sudah terbuka" }
	if not is_zone_unlocked(String(s["zone_id"])):
		return { "ok": false, "reason": "Buka zona ini terlebih dulu" }
	var cost := int(s["unlock_cost"])
	if energy < float(cost):
		return { "ok": false, "reason": "Butuh %d Energi" % cost }
	return { "ok": true, "cost": cost }


func unlock_slot(slot_id: String) -> bool:
	var check := can_unlock_slot(slot_id)
	if not check["ok"]:
		toast_requested.emit(String(check["reason"]))
		return false
	energy -= float(check["cost"])
	slots[slot_id]["unlocked"] = true
	slot_updated.emit(slot_id)
	toast_requested.emit("Lahan baru dibuka!")
	save_game()
	state_changed.emit()
	return true


func is_flora_available(flora_id: String) -> bool:
	if not flora_by_id.has(flora_id):
		return false
	var f: Dictionary = flora_by_id[flora_id]
	var zid := String(f["zone_id"])
	if not is_zone_unlocked(zid):
		return false
	var req := String(f.get("requires_research", ""))
	return req.is_empty() or completed_research.has(req)


func is_facility_available(fac_id: String) -> bool:
	if not facilities_by_id.has(fac_id):
		return false
	var req := String(facilities_by_id[fac_id].get("requires_research", ""))
	return req.is_empty() or completed_research.has(req)


func get_zone_discount(zone_id: String) -> float:
	var disc := 0.0
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) != zone_id or String(s["item_id"]) != "rumah_kompos":
			continue
		var fac: Dictionary = facilities_by_id["rumah_kompos"]
		var lv := maxi(1, int(s["level"]))
		disc += float(fac.get("zone_discount", 0.15)) + float(lv - 1) * float(fac.get("zone_discount_per_lv", 0.06))
	return minf(0.45, disc)


func get_plant_cost(flora_id: String, zone_id: String) -> int:
	if not flora_by_id.has(flora_id):
		return 0
	var base := float(flora_by_id[flora_id]["cost"])
	var disc := get_zone_discount(zone_id)
	return maxi(1, int(round(base * (1.0 - disc))))


func get_facility_cost(fac_id: String) -> int:
	if not facilities_by_id.has(fac_id):
		return 0
	var base := float(facilities_by_id[fac_id]["cost"])
	var count := count_item(fac_id)
	return int(round(base * pow(1.45, float(count))))


func get_upgrade_cost(slot_id: String) -> int:
	if not slots.has(slot_id):
		return 0
	var s: Dictionary = slots[slot_id]
	var item_id := String(s["item_id"])
	var lv := int(s["level"])
	if item_id.is_empty():
		return 0
	if String(s["type"]) == "tanam" and flora_by_id.has(item_id):
		var f: Dictionary = flora_by_id[item_id]
		if lv >= int(f.get("max_level", 5)):
			return 0
		var base := float(f.get("upgrade_base", 30))
		var raw := base * pow(1.65, float(lv - 1))
		var disc := get_zone_discount(String(s["zone_id"]))
		return maxi(1, int(round(raw * (1.0 - disc))))
	if facilities_by_id.has(item_id):
		var fac: Dictionary = facilities_by_id[item_id]
		if lv >= int(fac.get("max_level", 3)):
			return 0
		var base := float(fac.get("upgrade_base", 150))
		return int(round(base * pow(1.85, float(lv - 1))))
	return 0


func plant_flora(slot_id: String, flora_id: String) -> bool:
	if not slots.has(slot_id) or not flora_by_id.has(flora_id):
		return false
	var s: Dictionary = slots[slot_id]
	if String(s["type"]) != "tanam":
		toast_requested.emit("Pilih lahan tanam untuk menanam flora.")
		return false
	if not bool(s["unlocked"]):
		toast_requested.emit("Buka lahan ini terlebih dulu.")
		return false
	if not String(s["item_id"]).is_empty():
		toast_requested.emit("Lahan ini sudah terisi.")
		return false
	if not is_flora_available(flora_id):
		toast_requested.emit("Flora ini belum terbuka.")
		return false
	var f: Dictionary = flora_by_id[flora_id]
	if String(f["zone_id"]) != String(s["zone_id"]):
		var target_z := String(zones_by_id[String(f["zone_id"])]["name"])
		toast_requested.emit("%s hanya tumbuh di %s." % [String(f["name"]), target_z])
		return false

	var cost := get_plant_cost(flora_id, String(s["zone_id"]))
	if energy < float(cost):
		toast_requested.emit("Energi belum cukup (%d E)." % cost)
		return false

	energy -= float(cost)
	s["item_id"] = flora_id
	s["level"] = 2 if _zone_has_facility(String(s["zone_id"]), "rumah_bibit") else 1
	slot_updated.emit(slot_id)
	_check_fauna_conditions(true)
	save_game()
	state_changed.emit()
	return true


func build_facility(slot_id: String, fac_id: String) -> bool:
	if not slots.has(slot_id) or not facilities_by_id.has(fac_id):
		return false
	var s: Dictionary = slots[slot_id]
	var fac: Dictionary = facilities_by_id[fac_id]
	var req_type := String(fac.get("slot_type", "fasilitas"))
	if String(s["type"]) != req_type:
		var label := "Pos Riset" if req_type == "riset" else "Fasilitas"
		toast_requested.emit("Pilih lahan %s yang sesuai." % label)
		return false
	if not bool(s["unlocked"]):
		toast_requested.emit("Buka lahan ini terlebih dulu.")
		return false
	if not String(s["item_id"]).is_empty():
		toast_requested.emit("Lahan ini sudah terisi.")
		return false
	if not is_facility_available(fac_id):
		toast_requested.emit("Fasilitas ini perlu riset dulu.")
		return false

	var cost := get_facility_cost(fac_id)
	if energy < float(cost):
		toast_requested.emit("Energi belum cukup (%d E)." % cost)
		return false

	energy -= float(cost)
	s["item_id"] = fac_id
	s["level"] = 1
	slot_updated.emit(slot_id)
	_check_fauna_conditions(true)
	save_game()
	state_changed.emit()
	return true


func upgrade_slot(slot_id: String) -> bool:
	var cost := get_upgrade_cost(slot_id)
	if cost <= 0:
		toast_requested.emit("Sudah mencapai level maksimal.")
		return false
	if energy < float(cost):
		toast_requested.emit("Energi belum cukup (%d E)." % cost)
		return false
	energy -= float(cost)
	slots[slot_id]["level"] = int(slots[slot_id]["level"]) + 1
	slot_updated.emit(slot_id)
	save_game()
	state_changed.emit()
	return true


func get_sell_refund(slot_id: String) -> int:
	if not slots.has(slot_id):
		return 0
	var s: Dictionary = slots[slot_id]
	var item_id: String = String(s["item_id"])
	if item_id.is_empty():
		return 0
	var lv: int = maxi(1, int(s["level"]))
	var stype: String = String(s["type"])
	if stype == "tanam" and flora_by_id.has(item_id):
		var f: Dictionary = flora_by_id[item_id]
		var upg: float = float(f.get("upgrade_base", 30))
		return int(round(float(f["cost"]) * 0.5)) + (lv - 1) * int(round(upg * 0.4))
	if facilities_by_id.has(item_id):
		var fac: Dictionary = facilities_by_id[item_id]
		var upg: float = float(fac.get("upgrade_base", 140))
		return int(round(float(fac["cost"]) * 0.5)) + (lv - 1) * int(round(upg * 0.4))
	if stype == "satwa":
		return 80 * (int(s["zone_index"]) + 1)
	return 0


func remove_slot_item(slot_id: String) -> bool:
	if not slots.has(slot_id):
		return false
	var s: Dictionary = slots[slot_id]
	var item_id: String = String(s["item_id"])
	if item_id.is_empty():
		return false
	var refund: int = get_sell_refund(slot_id)
	energy += float(refund)
	s["item_id"] = ""
	s["level"] = 0
	active_bubbles.erase(slot_id)
	slot_updated.emit(slot_id)
	toast_requested.emit("Terjual! +%d Energi." % refund)
	save_game()
	state_changed.emit()
	return true


func can_do_research(research_id: String) -> Dictionary:
	if not research_by_id.has(research_id):
		return { "ok": false, "reason": "Riset tidak ditemukan" }
	if completed_research.has(research_id):
		return { "ok": false, "reason": "Sudah selesai" }
	var r: Dictionary = research_by_id[research_id]
	var req := String(r.get("requires", ""))
	if not req.is_empty() and not completed_research.has(req):
		var pname := String(research_by_id.get(req, {}).get("name", req))
		return { "ok": false, "reason": "Perlu: " + pname }
	var cost := float(r["cost"])
	if research_points < cost:
		return { "ok": false, "reason": "Butuh %d Riset" % int(cost) }
	return { "ok": true, "cost": int(cost) }


func complete_research(research_id: String) -> bool:
	var check := can_do_research(research_id)
	if not check["ok"]:
		toast_requested.emit(String(check["reason"]))
		return false
	research_points -= float(check["cost"])
	completed_research[research_id] = true
	var rname := String(research_by_id[research_id]["name"])
	toast_requested.emit("Riset selesai: " + rname)
	research_completed.emit(research_id)
	save_game()
	state_changed.emit()
	return true


func get_affordable_research_count() -> int:
	var n: int = 0
	for r in config.get("research", []):
		if bool(can_do_research(String(r["id"]))["ok"]):
			n += 1
	return n


func has_affordable_research() -> bool:
	return get_affordable_research_count() > 0


func collect_bubble(slot_id: String) -> int:
	if not active_bubbles.has(slot_id):
		return 0
	var amount := int(active_bubbles[slot_id])
	active_bubbles.erase(slot_id)
	energy += float(amount)
	harvest_collected.emit(slot_id, amount)
	state_changed.emit()
	return amount


func _try_spawn_harvest_bubble() -> void:
	if active_bubbles.size() >= 6:
		return
	var candidates: Array[String] = []
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["type"]) == "tanam" and not String(s["item_id"]).is_empty() and not active_bubbles.has(sid):
			candidates.append(sid)
	if candidates.is_empty():
		return
	var pick := candidates[randi() % candidates.size()]
	var base := get_slot_energy_rate(pick) * 9.0
	var bubble_mult := 1.0
	for rid in completed_research.keys():
		bubble_mult += float(research_by_id.get(rid, {}).get("bubble_bonus", 0.0))
	var amount := maxi(8, int(round(base * bubble_mult)))
	active_bubbles[pick] = amount
	harvest_bubble_spawned.emit(pick, amount)


func get_slot_energy_rate(slot_id: String) -> float:
	if not slots.has(slot_id):
		return 0.0
	var s: Dictionary = slots[slot_id]
	if String(s["type"]) != "tanam":
		return 0.0
	var item_id := String(s["item_id"])
	if item_id.is_empty() or not flora_by_id.has(item_id):
		return 0.0
	var f: Dictionary = flora_by_id[item_id]
	var lv := maxi(1, int(s["level"]))
	var base := float(f["energy_rate"]) * (1.0 + 0.55 * float(lv - 1))
	return base * _get_zone_energy_mult(String(s["zone_id"])) * _get_global_energy_mult()


func get_slot_research_rate(slot_id: String) -> float:
	if not slots.has(slot_id):
		return 0.0
	var s: Dictionary = slots[slot_id]
	var item_id := String(s["item_id"])
	if item_id.is_empty():
		return 0.0
	var lv := maxi(1, int(s["level"]))
	var base := 0.0
	if String(s["type"]) == "tanam" and flora_by_id.has(item_id):
		base = float(flora_by_id[item_id].get("research_rate", 0.0)) * (1.0 + 0.35 * float(lv - 1))
	elif facilities_by_id.has(item_id):
		var fac: Dictionary = facilities_by_id[item_id]
		var r_base := float(fac.get("research_bonus", 0.0))
		if r_base > 0.0:
			var r_step := float(fac.get("research_per_lv", r_base * 0.5))
			base = r_base + float(lv - 1) * r_step
	if base <= 0.0:
		return 0.0
	return base * _get_zone_research_mult(String(s["zone_id"])) * _get_global_research_mult()


func get_energy_per_sec() -> float:
	var total := 0.0
	for sid in slot_order:
		total += get_slot_energy_rate(sid)
	return total


func get_research_per_min() -> float:
	var total := 0.0
	for sid in slot_order:
		total += get_slot_research_rate(sid)
	return total


func _get_zone_energy_mult(zone_id: String) -> float:
	var mult := 1.0
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) != zone_id:
			continue
		var item_id: String = String(s["item_id"])
		if String(s["type"]) == "fasilitas" and item_id == "sumur_resapan":
			var fac: Dictionary = facilities_by_id["sumur_resapan"]
			var lv := maxi(1, int(s["level"]))
			mult += float(fac.get("zone_energy_bonus", 0.25)) + float(lv - 1) * float(fac.get("zone_energy_per_lv", 0.10))
		elif String(s["type"]) == "satwa" and not item_id.is_empty():
			mult += float(fauna_by_id.get(item_id, {}).get("zone_energy_bonus", 0.0))
	return mult


func _get_zone_research_mult(zone_id: String) -> float:
	var mult := 1.0
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) != zone_id or String(s["type"]) != "satwa":
			continue
		var item_id: String = String(s["item_id"])
		if not item_id.is_empty():
			mult += float(fauna_by_id.get(item_id, {}).get("zone_research_bonus", 0.0))
	return mult


func _get_global_energy_mult() -> float:
	var mult := 1.0
	for rid in completed_research.keys():
		mult += float(research_by_id.get(rid, {}).get("global_energy_bonus", 0.0))
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		var item_id: String = String(s["item_id"])
		if item_id == "menara_kanopi":
			var lv := maxi(1, int(s["level"]))
			mult += float(facilities_by_id["menara_kanopi"].get("global_energy_bonus", 0.20)) * float(lv)
		elif String(s["type"]) == "satwa" and not item_id.is_empty():
			mult += float(fauna_by_id.get(item_id, {}).get("global_energy_bonus", 0.0))
	return mult


func _get_global_research_mult() -> float:
	var mult := 1.0
	for rid in completed_research.keys():
		mult += float(research_by_id.get(rid, {}).get("global_research_bonus", 0.0))
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["item_id"]) == "menara_kanopi":
			var lv := maxi(1, int(s["level"]))
			mult += float(facilities_by_id["menara_kanopi"].get("global_research_bonus", 0.15)) * float(lv)
	return mult


func _get_bubble_speed_bonus() -> float:
	var bonus := 0.0
	for sid in slot_order:
		if String(slots[sid]["item_id"]) == "rumah_bibit":
			bonus += float(facilities_by_id["rumah_bibit"].get("bubble_speed_bonus", 0.35))
	return minf(1.4, bonus)


func _zone_has_facility(zone_id: String, fac_id: String) -> bool:
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) == zone_id and String(s["item_id"]) == fac_id:
			return true
	return false


func count_item(item_id: String) -> int:
	var n := 0
	for sid in slot_order:
		if String(slots[sid]["item_id"]) == item_id:
			n += 1
	return n


func count_zone_flora(zone_id: String) -> int:
	var n := 0
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) == zone_id and String(s["type"]) == "tanam" and not String(s["item_id"]).is_empty():
			n += 1
	return n


func count_zone_facilities(zone_id: String) -> int:
	var n := 0
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["zone_id"]) == zone_id and String(s["type"]) == "fasilitas" and not String(s["item_id"]).is_empty():
			n += 1
	return n


func get_unlocked_slot_count() -> int:
	var n := 0
	for sid in slot_order:
		if bool(slots[sid]["unlocked"]):
			n += 1
	return n


func get_total_slot_count() -> int:
	return slot_order.size()


func get_sanctuary_level() -> int:
	var score := 0
	score += unlocked_zones.size() * 2
	score += unlocked_fauna.size() * 2
	score += completed_research.size()
	for sid in slot_order:
		if not String(slots[sid]["item_id"]).is_empty():
			score += 1
	return clampi(1 + int(score / 6), 1, 10)


func get_fauna_for_slot(slot_id: String) -> String:
	if not slots.has(slot_id):
		return ""
	var s: Dictionary = slots[slot_id]
	if String(s["type"]) != "satwa":
		return ""
	for fa in config.get("fauna", []):
		if String(fa["zone_id"]) == String(s["zone_id"]) and int(fa["habitat_slot"]) == int(s["local_idx"]):
			return String(fa["id"])
	return ""


func get_placed_fauna_count() -> int:
	var n: int = 0
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["type"]) == "satwa" and not String(s["item_id"]).is_empty():
			n += 1
	return n


func _meets_fauna_conditions(fa: Dictionary) -> bool:
	var zid: String = String(fa["zone_id"])
	if not is_zone_unlocked(zid):
		return false
	var req_zf: int = int(fa.get("req_zone_flora", 0))
	var req_zfac: int = int(fa.get("req_zone_facilities", 0))
	var req_flora_id: String = String(fa.get("req_flora_id", ""))
	var req_flora_cnt: int = int(fa.get("req_flora_count", 0))
	var req_fac_id: String = String(fa.get("req_facility_id", ""))
	if req_zf > 0 and count_zone_flora(zid) < req_zf:
		return false
	if req_zfac > 0 and count_zone_facilities(zid) < req_zfac:
		return false
	if not req_flora_id.is_empty() and count_item(req_flora_id) < req_flora_cnt:
		return false
	if not req_fac_id.is_empty() and count_item(req_fac_id) < 1:
		return false
	return true


func get_fauna_progress_text(fauna_id: String) -> String:
	if not fauna_by_id.has(fauna_id):
		return ""
	var fa: Dictionary = fauna_by_id[fauna_id]
	var zid: String = String(fa["zone_id"])
	if not is_zone_unlocked(zid):
		return "Buka %s" % String(zones_by_id.get(zid, {}).get("short_name", zid))
	if _meets_fauna_conditions(fa):
		return "Syarat Terpenuhi"
	var parts: Array[String] = []
	var req_zf: int = int(fa.get("req_zone_flora", 0))
	if req_zf > 0:
		parts.append("Flora %d/%d" % [mini(count_zone_flora(zid), req_zf), req_zf])
	var req_flora_id: String = String(fa.get("req_flora_id", ""))
	var req_flora_cnt: int = int(fa.get("req_flora_count", 0))
	if not req_flora_id.is_empty() and req_flora_cnt > 0:
		var fl_name: String = String(flora_by_id.get(req_flora_id, {}).get("name", req_flora_id))
		parts.append("%s %d/%d" % [fl_name, mini(count_item(req_flora_id), req_flora_cnt), req_flora_cnt])
	var req_zfac: int = int(fa.get("req_zone_facilities", 0))
	if req_zfac > 0:
		parts.append("Fasilitas %d/%d" % [mini(count_zone_facilities(zid), req_zfac), req_zfac])
	var req_fac_id: String = String(fa.get("req_facility_id", ""))
	if not req_fac_id.is_empty():
		var fac_name: String = String(facilities_by_id.get(req_fac_id, {}).get("name", req_fac_id))
		parts.append("%s %d/1" % [fac_name, mini(count_item(req_fac_id), 1)])
	return " · ".join(parts) if not parts.is_empty() else String(fa.get("condition_text", ""))


func can_invite_fauna_to_slot(slot_id: String) -> Dictionary:
	if not slots.has(slot_id):
		return { "ok": false, "fauna_id": "", "reason": "Lahan tidak ditemukan" }
	var s: Dictionary = slots[slot_id]
	if String(s["type"]) != "satwa":
		return { "ok": false, "fauna_id": "", "reason": "Bukan habitat satwa" }
	if not bool(s["unlocked"]):
		return { "ok": false, "fauna_id": "", "reason": "Buka zona terlebih dulu" }
	if not String(s["item_id"]).is_empty():
		return { "ok": false, "fauna_id": String(s["item_id"]), "reason": "Habitat sudah terisi" }
	var fid: String = get_fauna_for_slot(slot_id)
	if fid.is_empty() or not fauna_by_id.has(fid):
		return { "ok": false, "fauna_id": "", "reason": "Satwa belum tersedia" }
	var fa: Dictionary = fauna_by_id[fid]
	var ok: bool = _meets_fauna_conditions(fa)
	return { "ok": ok, "fauna_id": fid, "reason": get_fauna_progress_text(fid) }


func invite_fauna_to_slot(slot_id: String) -> bool:
	var check: Dictionary = can_invite_fauna_to_slot(slot_id)
	if not bool(check.get("ok", false)):
		toast_requested.emit(String(check.get("reason", "Syarat satwa belum terpenuhi.")))
		return false
	var fid: String = String(check["fauna_id"])
	var fa: Dictionary = fauna_by_id[fid]
	slots[slot_id]["item_id"] = fid
	slots[slot_id]["level"] = 1
	unlocked_fauna[fid] = true
	slot_updated.emit(slot_id)
	toast_requested.emit("%s hadir di habitatnya!" % String(fa["name"]))
	fauna_arrived.emit(fid)
	if not victory_triggered and unlocked_fauna.size() >= config.get("fauna", []).size() and unlocked_zones.size() >= 4:
		victory_triggered = true
		sanctuary_completed.emit()
	save_game()
	state_changed.emit()
	return true


func _check_fauna_conditions(emit_events: bool) -> void:
	for fa in config.get("fauna", []):
		var fid := String(fa["id"])
		if unlocked_fauna.has(fid):
			continue
		if not _meets_fauna_conditions(fa):
			continue
		var zid := String(fa["zone_id"])

		unlocked_fauna[fid] = true
		var sid := "%s_satwa_%d" % [zid, int(fa["habitat_slot"])]
		if slots.has(sid):
			slots[sid]["item_id"] = fid
			slots[sid]["level"] = 1
			if emit_events:
				slot_updated.emit(sid)
		if emit_events:
			toast_requested.emit("%s tiba di %s!" % [String(fa["name"]), String(zones_by_id[zid]["name"])])
			fauna_arrived.emit(fid)

	if not victory_triggered and unlocked_fauna.size() >= config.get("fauna", []).size() and unlocked_zones.size() >= 4:
		victory_triggered = true
		if emit_events:
			sanctuary_completed.emit()


func find_first_empty_slot(slot_type: String, preferred_zone_id: String = "") -> String:
	if not preferred_zone_id.is_empty():
		for sid in slot_order:
			var s: Dictionary = slots[sid]
			if String(s["zone_id"]) == preferred_zone_id and String(s["type"]) == slot_type and bool(s["unlocked"]) and String(s["item_id"]).is_empty():
				return sid
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		if String(s["type"]) == slot_type and bool(s["unlocked"]) and String(s["item_id"]).is_empty():
			return sid
	return ""


func save_game() -> void:
	var slot_saves := {}
	for sid in slot_order:
		var s: Dictionary = slots[sid]
		slot_saves[sid] = {
			"unlocked": bool(s["unlocked"]),
			"item_id": String(s["item_id"]),
			"level": int(s["level"]),
		}
	var payload := {
		"version": 2,
		"energy": energy,
		"research_points": research_points,
		"unlocked_zones": unlocked_zones.keys(),
		"completed_research": completed_research.keys(),
		"unlocked_fauna": unlocked_fauna.keys(),
		"victory_triggered": victory_triggered,
		"slots": slot_saves,
		"summary": {
			"unlocked_slots": get_unlocked_slot_count(),
			"total_slots": get_total_slot_count(),
			"fauna_count": unlocked_fauna.size(),
			"fauna_total": config.get("fauna", []).size(),
			"level": get_sanctuary_level(),
		},
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var raw := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 2:
		return

	energy = float(parsed.get("energy", energy))
	research_points = float(parsed.get("research_points", 0.0))
	victory_triggered = bool(parsed.get("victory_triggered", false))

	unlocked_zones.clear()
	for zid in parsed.get("unlocked_zones", ["lantai"]):
		unlocked_zones[String(zid)] = true

	completed_research.clear()
	for rid in parsed.get("completed_research", []):
		completed_research[String(rid)] = true

	unlocked_fauna.clear()
	for fid in parsed.get("unlocked_fauna", []):
		unlocked_fauna[String(fid)] = true

	var saved_slots: Dictionary = parsed.get("slots", {})
	for sid in slot_order:
		if not saved_slots.has(sid):
			continue
		var sd: Dictionary = saved_slots[sid]
		slots[sid]["unlocked"] = bool(sd.get("unlocked", slots[sid]["unlocked"]))
		slots[sid]["item_id"] = String(sd.get("item_id", ""))
		slots[sid]["level"] = int(sd.get("level", 0))


func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_init_default_state()
	state_changed.emit()
