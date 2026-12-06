extends Control

@onready var aura: TextureRect = $Aura
@onready var pad: TextureRect = $Pad
@onready var item_sprite: TextureRect = $ItemSprite
@onready var fauna_sheet: AnimatedSheetRect = $FaunaSheet
@onready var badge: Panel = $Badge
@onready var badge_label: Label = $Badge/BadgeLabel
@onready var hit: Button = $Hit


func setup_press(callback: Callable) -> void:
	hit.pressed.connect(callback)


func apply_state(s: Dictionary, manager: TycoonManager, zone_unlocked: bool) -> void:
	var stype := String(s["type"])
	var unlocked := bool(s["unlocked"])
	var item_id := String(s["item_id"])
	var lv := int(s["level"])

	aura.visible = false
	item_sprite.visible = false
	fauna_sheet.visible = false
	badge.visible = false

	if stype == "tanam":
		if not unlocked:
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_tanam_kunci.svg")
			if zone_unlocked:
				_set_badge("+%s E" % TycoonStyle.format_num(float(s["unlock_cost"])), TycoonStyle.COL_AMBER_SOFT)
		elif item_id.is_empty():
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_tanam_kosong.svg")
		else:
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_tanam_terisi.svg")
			var f: Dictionary = manager.flora_by_id.get(item_id, {})
			var sc := float(f.get("scale", 1.0)) * (1.0 + 0.05 * float(lv - 1))
			var sz := 156.0 * sc
			item_sprite.texture = ThemeHelper.load_visual(String(f.get("icon", "")))
			item_sprite.size = Vector2(sz, sz)
			# Anchor visible base onto lower-center of soil mound (1:1 aspect avoids centering air gap)
			item_sprite.position = Vector2(84.0 - sz * 0.5, 78.0 - sz)
			item_sprite.pivot_offset = Vector2(sz * 0.5, sz)
			item_sprite.visible = true
			_set_badge("Lv.%d" % lv, TycoonStyle.COL_LEAF_SOFT)

	elif stype == "fasilitas":
		if not unlocked:
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_fasilitas_kunci.svg")
			if zone_unlocked:
				_set_badge("+%s E" % TycoonStyle.format_num(float(s["unlock_cost"])), TycoonStyle.COL_AMBER_SOFT)
		elif item_id.is_empty():
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_fasilitas_kosong.svg")
		else:
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_fasilitas_terisi.svg")
			var fac: Dictionary = manager.facilities_by_id.get(item_id, {})
			item_sprite.texture = ThemeHelper.load_visual(String(fac.get("icon", "")))
			item_sprite.size = Vector2(146.0, 146.0)
			item_sprite.position = Vector2(11.0, -68.0)
			item_sprite.pivot_offset = Vector2(73.0, 146.0)
			item_sprite.rotation = 0.0
			item_sprite.visible = true
			aura.visible = (item_id == "sumur_resapan")
			_set_badge("Lv.%d" % lv, TycoonStyle.COL_TEAL_SOFT)

	elif stype == "riset":
		if item_id.is_empty():
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_riset_kosong.svg")
			if unlocked:
				_set_badge("Pos Riset", TycoonStyle.COL_PAPER)
		else:
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_riset_terisi.svg")
			var fac: Dictionary = manager.facilities_by_id.get(item_id, {})
			item_sprite.texture = ThemeHelper.load_visual(String(fac.get("icon", "")))
			item_sprite.size = Vector2(150.0, 150.0)
			item_sprite.position = Vector2(9.0, -74.0)
			item_sprite.rotation = 0.0
			item_sprite.visible = true
			_set_badge("Riset Lv.%d" % lv, TycoonStyle.COL_TEAL_SOFT)

	elif stype == "satwa":
		if item_id.is_empty():
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_satwa_kosong.svg")
			if unlocked:
				var invite_check: Dictionary = manager.can_invite_fauna_to_slot(String(s["id"]))
				if bool(invite_check.get("ok", false)):
					_set_badge("Siap Hadir!", TycoonStyle.COL_LEAF_SOFT)
		else:
			pad.texture = ThemeHelper.load_visual("res://assets/visual/tycoon/plots/pad_satwa.svg")
			var sheet_tex := ThemeHelper.load_fauna_sheet(item_id)
			if sheet_tex != null:
				fauna_sheet.set_sheet(sheet_tex, 4)
				fauna_sheet.playing = true
				fauna_sheet.visible = true
			else:
				var fa: Dictionary = manager.fauna_by_id.get(item_id, {})
				item_sprite.texture = ThemeHelper.load_visual(String(fa.get("icon", "")))
				item_sprite.size = Vector2(130.0, 130.0)
				item_sprite.position = Vector2(19.0, -64.0)
				item_sprite.visible = true
			_set_badge(String(manager.fauna_by_id.get(item_id, {}).get("name", "")), TycoonStyle.COL_AMBER_SOFT)


func _set_badge(text: String, bg: Color) -> void:
	badge.visible = true
	badge.add_theme_stylebox_override("panel", ThemeHelper.make_box(bg, TycoonStyle.COL_INK, 999, 2, 10.0, 3.0, 2.0))
	badge_label.text = text
