class_name TycoonView3D
extends SubViewportContainer

signal plot_clicked(slot_idx: int)
signal fauna_clicked(fauna_id: String)

const ENV_GROUND_PATH := "res://assets/models/tycoon/environment/env_sanctuary_ground.glb"
const PLOT_PLANTED_PATH := "res://assets/models/tycoon/plots/plot_planted.glb"
const PLOT_EMPTY_PATH := "res://assets/models/tycoon/plots/plot_empty.glb"
const PLOT_LOCKED_PATH := "res://assets/models/tycoon/plots/plot_locked.glb"

var _manager: TycoonManager
var _viewport: SubViewport
var _world_root: Node3D
var _props_root: Node3D
var _fauna_root: Node3D
var _aura_root: Node3D
var _sel_ring: MeshInstance3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _world_env: WorldEnvironment

var _selected_slot: int = -1
var _show_water_aura: bool = false
var _scene_cache: Dictionary = {}

# Smooth cozy 3D orbit camera state
var _cam_yaw: float = 0.0
var _cam_pitch: float = deg_to_rad(-33.0)
var _cam_dist: float = 19.2
var _dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false

# Autonomous cozy fauna walk/idle agents
var _fauna_agents: Array[Dictionary] = []


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_viewport_scene()


func _build_viewport_scene() -> void:
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	_world_root = Node3D.new()
	_world_root.name = "SanctuaryWorld3D"
	_viewport.add_child(_world_root)

	# Cozy morning storybook lighting calibrated for Godot GL Compatibility (prevents sRGB highlight clipping)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#DCECE0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E8F4E6")
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	_world_root.add_child(_world_env)

	# Warm sunlit key light + soft mint bounce fill
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#FFF4E0")
	sun.light_energy = 0.42
	sun.shadow_enabled = true
	sun.shadow_blur = 2.2
	sun.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
	_world_root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#D8EFE4")
	fill.light_energy = 0.12
	fill.rotation_degrees = Vector3(-35.0, 145.0, 0.0)
	_world_root.add_child(fill)

	# Isometric-feel 3/4 cozy camera rig
	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 0.4, 0.2)
	_world_root.add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.fov = 34.0
	_camera.near = 0.2
	_camera.far = 120.0
	_camera.current = true
	_cam_pivot.add_child(_camera)
	_sync_camera_transform()

	# Base low-poly floating sanctuary meadow island
	var ground := _instantiate_glb(ENV_GROUND_PATH)
	if ground != null:
		_world_root.add_child(ground)
		_play_first_anim(ground, "idle")

	_aura_root = Node3D.new()
	_world_root.add_child(_aura_root)

	_props_root = Node3D.new()
	_world_root.add_child(_props_root)

	_fauna_root = Node3D.new()
	_world_root.add_child(_fauna_root)

	# Soft warm golden selection torus ring
	_sel_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.18
	torus.outer_radius = 1.32
	torus.rings = 24
	torus.ring_segments = 8
	_sel_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = TycoonStyle.HONEY
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sel_ring.material_override = ring_mat
	_sel_ring.visible = false
	_world_root.add_child(_sel_ring)


func setup(manager: TycoonManager) -> void:
	_manager = manager
	rebuild()


func set_active_rendering(active: bool) -> void:
	if _viewport:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func set_selected_slot(slot_idx: int) -> void:
	_selected_slot = slot_idx
	_update_selection_ring()


func set_show_water_aura(enabled: bool) -> void:
	_show_water_aura = enabled
	_rebuild_auras()


func get_plot_screen_pos(slot_idx: int) -> Vector2:
	if _manager == null or _camera == null:
		return size * 0.5
	var pos3 := _get_plot_world_pos(slot_idx) + Vector3(0.0, 2.0, 0.0)
	return _camera.unproject_position(pos3)


func rebuild() -> void:
	if _manager == null or _props_root == null:
		return

	var layer_info: Dictionary = _manager.layers_by_id.get(_manager.current_layer, {})
	if _world_env and _world_env.environment:
		_world_env.environment.background_color = Color(str(layer_info.get("sky_3d", "#DCECE0")))

	for ch in _props_root.get_children():
		ch.queue_free()

	var plots: Array = _manager.config.get("plots", [])
	for i in range(plots.size()):
		var world_pos := _get_plot_world_pos(i)
		var entry := _manager.get_plot_entry(_manager.current_layer, i)
		var unlocked := _manager.is_slot_unlocked(i)

		if not unlocked:
			var locked_node := _instantiate_glb(PLOT_LOCKED_PATH)
			if locked_node:
				locked_node.position = world_pos
				locked_node.scale = Vector3.ONE * 0.88
				_props_root.add_child(locked_node)
			continue

		if entry.is_empty():
			var empty_node := _instantiate_glb(PLOT_EMPTY_PATH)
			if empty_node:
				empty_node.position = world_pos
				_props_root.add_child(empty_node)
				_play_first_anim(empty_node, "idle")
			continue

		var kind := str(entry.get("kind", ""))
		if kind == "tree":
			var pad := _instantiate_glb(PLOT_PLANTED_PATH)
			if pad:
				pad.position = world_pos
				_props_root.add_child(pad)

			var tree_id := str(entry["id"])
			var lv := int(entry.get("level", 1))
			var tree_node := _instantiate_glb(_manager.get_tree_glb_path(tree_id, lv))
			if tree_node:
				tree_node.position = world_pos + Vector3(0.0, 0.08, 0.0)
				tree_node.rotation.y = deg_to_rad(float((i * 37) % 40 - 20))
				var lv_scale := 0.92 + float(lv - 1) * 0.06
				tree_node.scale = Vector3.ONE * lv_scale
				_props_root.add_child(tree_node)
				_play_first_anim(tree_node, "idle_bloom" if tree_id == "rafflesia" else "idle_sway")
		elif kind == "facility":
			var fac_id := str(entry["id"])
			var fac_info: Dictionary = _manager.facilities_by_id.get(fac_id, {})
			var fac_node := _instantiate_glb(str(fac_info.get("glb", "")))
			if fac_node:
				fac_node.position = world_pos
				fac_node.rotation.y = deg_to_rad(-12.0 if world_pos.x > 0.0 else 14.0)
				_props_root.add_child(fac_node)
				_play_first_anim(fac_node, "active")

	_rebuild_fauna()
	_update_selection_ring()
	_rebuild_auras()


func _rebuild_fauna() -> void:
	_fauna_agents.clear()
	for ch in _fauna_root.get_children():
		ch.queue_free()

	for f_info in _manager.config.get("fauna", []):
		var fid := str(f_info["id"])
		if not _manager.visited_fauna.has(fid):
			continue
		var node := _instantiate_glb(str(f_info["glb"]))
		if node == null:
			continue
		var h_arr: Array = f_info["home_3d"]
		var home := Vector3(float(h_arr[0]), 0.0, float(h_arr[1]))
		node.position = home
		node.scale = Vector3.ONE * 1.05
		node.rotation.y = randf_range(-0.6, 0.6)
		_fauna_root.add_child(node)

		var anim := _find_anim_player(node)
		_configure_loops(anim)
		if anim and anim.has_animation("idle"):
			anim.play("idle")

		_fauna_agents.append({
			"id": fid,
			"node": node,
			"anim": anim,
			"home": home,
			"target": home,
			"state": "idle",
			"timer": randf_range(1.6, 4.2),
		})


func _process(delta: float) -> void:
	if not visible:
		return
	for agent in _fauna_agents:
		var node := agent["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var anim := agent["anim"] as AnimationPlayer
		var state := str(agent["state"])

		if state == "idle":
			agent["timer"] = float(agent["timer"]) - delta
			if float(agent["timer"]) <= 0.0:
				var home: Vector3 = agent["home"]
				var offset := Vector3(randf_range(-1.9, 1.9), 0.0, randf_range(-1.5, 1.5))
				var dest := home + offset
				dest.x = clampf(dest.x, -7.0, 7.0)
				dest.z = clampf(dest.z, -3.5, 3.6)
				agent["target"] = dest
				agent["state"] = "walk"
				if anim and anim.has_animation("walk"):
					anim.play("walk", 0.18)
		else:
			var target: Vector3 = agent["target"]
			var to_target := target - node.position
			to_target.y = 0.0
			var dist := to_target.length()
			if dist < 0.15:
				agent["state"] = "idle"
				agent["timer"] = randf_range(2.6, 5.2)
				if anim and anim.has_animation("idle"):
					anim.play("idle", 0.2)
			else:
				var dir := to_target / dist
				# Models face +Z in glTF 2.0, so atan2(dir.x, dir.z) aligns their front cleanly.
				var desired_yaw := atan2(dir.x, dir.z)
				node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(delta * 5.5, 0.0, 1.0))
				node.position += dir * minf(0.85 * delta, dist)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 1.2, 12.5, 25.0)
			_sync_camera_transform()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 1.2, 12.5, 25.0)
			_sync_camera_transform()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_press_pos = mb.position
			else:
				_dragging = false
				if not _drag_moved:
					_handle_3d_click(mb.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_press_pos) > 8.0:
			_drag_moved = true
		_cam_yaw = clampf(_cam_yaw - mm.relative.x * 0.0055, deg_to_rad(-38.0), deg_to_rad(38.0))
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.0045, deg_to_rad(-54.0), deg_to_rad(-20.0))
		_sync_camera_transform()
		accept_event()


func _handle_3d_click(screen_pos: Vector2) -> void:
	if _manager == null or _camera == null:
		return
	var ray_origin := _camera.project_ray_origin(screen_pos)
	var ray_dir := _camera.project_ray_normal(screen_pos)
	if absf(ray_dir.y) < 0.001:
		return
	var t := -ray_origin.y / ray_dir.y
	if t <= 0.0:
		return
	var hit := ray_origin + ray_dir * t

	# Check fauna taps first so clicking a cute animal plays its VO and makes it hop.
	for agent in _fauna_agents:
		var node := agent["node"] as Node3D
		if is_instance_valid(node) and Vector2(hit.x - node.position.x, hit.z - node.position.z).length() < 0.95:
			_hop_3d(node)
			fauna_clicked.emit(str(agent["id"]))
			return

	var plots: Array = _manager.config.get("plots", [])
	var best_idx := -1
	var best_dist := 1.65
	for i in range(plots.size()):
		var wp := _get_plot_world_pos(i)
		var d := Vector2(hit.x - wp.x, hit.z - wp.z).length()
		if d < best_dist:
			best_dist = d
			best_idx = i
	if best_idx >= 0:
		plot_clicked.emit(best_idx)


func _hop_3d(node: Node3D) -> void:
	var tw := node.create_tween()
	tw.tween_property(node, "position:y", 0.45, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(node, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _sync_camera_transform() -> void:
	if _cam_pivot == null or _camera == null:
		return
	_cam_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _cam_dist)
	_camera.look_at(_cam_pivot.global_position, Vector3.UP)


func _update_selection_ring() -> void:
	if _sel_ring == null:
		return
	if _selected_slot < 0 or _manager == null:
		_sel_ring.visible = false
		return
	_sel_ring.position = _get_plot_world_pos(_selected_slot) + Vector3(0.0, 0.14, 0.0)
	_sel_ring.visible = true


func _rebuild_auras() -> void:
	if _aura_root == null:
		return
	for ch in _aura_root.get_children():
		ch.queue_free()
	if not _show_water_aura or _manager == null:
		return
	var slots: Dictionary = _manager.layer_plots.get(_manager.current_layer, {})
	for k in slots.keys():
		var entry: Dictionary = slots[k]
		if str(entry.get("kind", "")) == "facility" and str(entry.get("id", "")) == "sumur_resapan":
			var disc := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = TycoonManager.AURA_RADIUS_3D * 0.72
			cyl.bottom_radius = TycoonManager.AURA_RADIUS_3D * 0.72
			cyl.height = 0.03
			cyl.radial_segments = 32
			disc.mesh = cyl
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.55, 0.77, 0.79, 0.26)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			disc.material_override = mat
			disc.position = _get_plot_world_pos(int(k)) + Vector3(0.0, 0.06, 0.0)
			_aura_root.add_child(disc)


func _get_plot_world_pos(slot_idx: int) -> Vector3:
	var plots: Array = _manager.config.get("plots", [])
	if slot_idx < 0 or slot_idx >= plots.size():
		return Vector3.ZERO
	var p: Array = plots[slot_idx]["pos_3d"]
	return Vector3(float(p[0]), 0.0, float(p[1]))


func _instantiate_glb(path: String) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var packed: PackedScene
	if _scene_cache.has(path):
		packed = _scene_cache[path] as PackedScene
	else:
		packed = load(path) as PackedScene
		if packed != null:
			_scene_cache[path] = packed
	if packed == null:
		return null
	return packed.instantiate() as Node3D


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_anim_player(ch)
		if found != null:
			return found
	return null


func _configure_loops(anim: AnimationPlayer) -> void:
	if anim == null:
		return
	for anim_name in anim.get_animation_list():
		var a := anim.get_animation(anim_name)
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR


func _play_first_anim(node: Node, preferred: String) -> void:
	var anim := _find_anim_player(node)
	if anim == null:
		return
	_configure_loops(anim)
	if anim.has_animation(preferred):
		anim.play(preferred)
	else:
		var list := anim.get_animation_list()
		if not list.is_empty():
			anim.play(list[0])
