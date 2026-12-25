class_name RTSBuildingManager
extends Node2D

## مدير بناء القاعدة وإنتاج الوحدات على الشبكة الإيزومترية (Phase 3).

signal building_placed(building: Node2D, building_id: String, cell: Vector2i)
signal placement_mode_changed(active: bool, building_name_ar: String)
signal unit_produced(unit: Node2D, unit_id: String)
signal status_message(msg: String)

const BUILDING_SCRIPT := preload("res://scripts/buildings/rts_building.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const PROGRESSION := preload("res://ui/hud/deus_progression_panel.gd")

var iso_map: Node2D = null
var economy: Node = null
var buildings_layer: Node2D = null
var units_layer: Node2D = null
@export var visual_faction_id: String = ""
@export var player_faction_id: String = "deus"

var _occupied_cells: Dictionary = {} # Vector2i -> Node2D
var _building_infos: Dictionary = {} # Node2D -> {cell, fp, cells, e_out, e_in, inc}
var _placed_buildings: Array[Node2D] = []
var _pending_building: Resource = null
var _hover_cell: Vector2i = Vector2i.ZERO
var _hover_valid: bool = false


func _ready() -> void:
	z_index = 20


func is_placing() -> bool:
	return _pending_building != null


func start_placement(b_data: Resource) -> void:
	if b_data == null:
		return
	var cost: int = int(b_data.get("alloy_cost"))
	var e_need: int = int(b_data.get("energy_consume"))
	if economy != null and not bool(economy.call("can_afford", cost, e_need)):
		status_message.emit("الموارد أو الطاقة غير كافية لبناء: " + str(b_data.get("display_name_ar")))
		return
	_pending_building = b_data
	placement_mode_changed.emit(true, str(b_data.get("display_name_ar")))
	queue_redraw()


func cancel_placement() -> void:
	if _pending_building == null:
		return
	_pending_building = null
	placement_mode_changed.emit(false, "")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _pending_building == null:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_update_hover()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placement()
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_update_hover()
			if _hover_valid:
				var placed: Node2D = place_building(_pending_building, _hover_cell, true)
				if placed != null:
					cancel_placement()
			else:
				status_message.emit("الموقع غير صالح للبناء — اختر خلية فارغة قابلة للمشي")
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and key.keycode == KEY_ESCAPE:
			cancel_placement()


func _update_hover() -> void:
	if iso_map == null or _pending_building == null:
		return
	_hover_cell = iso_map.call("world_to_cell", get_global_mouse_position())
	_hover_valid = can_place_at(_pending_building, _hover_cell)
	queue_redraw()


func can_place_at(b_data: Resource, center_cell: Vector2i) -> bool:
	if iso_map == null or b_data == null:
		return false
	var fp: Vector2i = b_data.get("footprint_cells")
	var half_x: int = floori(float(fp.x) * 0.5)
	var half_y: int = floori(float(fp.y) * 0.5)
	for dy: int in range(-half_y, fp.y - half_y):
		for dx: int in range(-half_x, fp.x - half_x):
			var c := Vector2i(center_cell.x + dx, center_cell.y + dy)
			if not bool(iso_map.call("is_cell_walkable", c)):
				return false
			if _occupied_cells.has(c):
				return false
	return true


func place_building(b_data: Resource, center_cell: Vector2i, charge_cost: bool = true) -> Node2D:
	if b_data == null or iso_map == null or buildings_layer == null:
		return null
	if not can_place_at(b_data, center_cell):
		return null

	var cost: int = int(b_data.get("alloy_cost"))
	var e_out: int = int(b_data.get("energy_output"))
	var e_in: int = int(b_data.get("energy_consume"))
	var inc: float = float(b_data.get("alloy_income_per_sec"))

	if charge_cost and economy != null:
		if not bool(economy.call("can_afford", cost, e_in)):
			status_message.emit("طاقة أو معادن غير كافية لبناء " + str(b_data.get("display_name_ar")))
			return null
		economy.call("spend_alloys", cost)

	var b: StaticBody2D = BUILDING_SCRIPT.new() as StaticBody2D
	b.name = "%s_%d_%d" % [str(b_data.get("building_id")), center_cell.x, center_cell.y]
	b.set("building_data", b_data)
	b.set("faction_id", player_faction_id)
	b.set("grid_cell", center_cell)
	b.position = iso_map.call("cell_to_world", center_cell)
	buildings_layer.add_child(b)

	var fp: Vector2i = b_data.get("footprint_cells")
	var half_x: int = floori(float(fp.x) * 0.5)
	var half_y: int = floori(float(fp.y) * 0.5)
	var placed_cells: Array[Vector2i] = []
	for dy: int in range(-half_y, fp.y - half_y):
		for dx: int in range(-half_x, fp.x - half_x):
			var c := Vector2i(center_cell.x + dx, center_cell.y + dy)
			_occupied_cells[c] = b
			placed_cells.append(c)

	_placed_buildings.append(b)
	_building_infos[b] = {
		"cell": center_cell,
		"fp": fp,
		"cells": placed_cells,
		"e_out": e_out,
		"e_in": e_in,
		"inc": inc,
	}
	if economy != null:
		economy.call("register_building", e_out, e_in, inc)
	if iso_map != null and iso_map.has_method("set_cells_blocked"):
		iso_map.call("set_cells_blocked", placed_cells, true)
	# عند تدمير أو إزالة المنشأة يُعكس تسجيلها تلقائيًا (طاقة/دخل/تحمّل + الخلايا)
	if not b.tree_exiting.is_connected(_on_building_removed):
		b.tree_exiting.connect(_on_building_removed.bind(b))
	var bid: String = str(b_data.get("building_id"))
	building_placed.emit(b, bid, center_cell)
	status_message.emit("تم بناء: " + str(b_data.get("display_name_ar")))
	return b


## يُستدعى عند خروج المنشأة من الشجرة (تدمير/إزالة): يفرغ خلاياها ويعكس مواردها.
func _on_building_removed(b: Node2D) -> void:
	var info: Dictionary = _building_infos.get(b, {})
	var cells: Array = info.get("cells", [])
	for c: Variant in cells:
		if _occupied_cells.get(c) == b:
			_occupied_cells.erase(c)
	_building_infos.erase(b)
	_placed_buildings.erase(b)
	if iso_map != null and iso_map.has_method("set_cells_blocked") and not cells.is_empty():
		var typed_cells: Array[Vector2i] = []
		for c: Variant in cells:
			if c is Vector2i:
				typed_cells.append(c as Vector2i)
		iso_map.call("set_cells_blocked", typed_cells, false)
	if economy != null:
		economy.call("unregister_building", int(info.get("e_out", 0)), int(info.get("e_in", 0)), float(info.get("inc", 0.0)))
	status_message.emit("تم إخلاء منشأة — أُعيدت الطاقة والدخل.")


func has_building(building_id: String) -> bool:
	for b: Node2D in _placed_buildings:
		if is_instance_valid(b) and str(b.call("get_building_id")) == building_id:
			return true
	return false


func get_first_factory() -> Node2D:
	for b: Node2D in _placed_buildings:
		if is_instance_valid(b) and bool(b.call("can_produce_units")):
			return b
	return null


func produce_unit(unit_data: Resource, sprite_path: String = "") -> Node2D:
	var factory: Node2D = get_first_factory()
	if factory == null:
		status_message.emit("يجب بناء مصنع الوحدات أولاً!")
		return null
	if unit_data == null or units_layer == null:
		return null

	var cost: int = int(unit_data.get("alloy_cost"))
	if PROGRESSION.is_perk_unlocked("unit_cost_10"):
		cost = maxi(1, int(round(float(cost) * 0.90)))
	var upkeep: int = int(unit_data.get("energy_upkeep"))
	if economy != null:
		if not bool(economy.call("can_afford", cost, upkeep)):
			status_message.emit("المعادن أو الطاقة غير كافية لإنتاج: " + str(unit_data.get("display_name_ar")))
			return null
		economy.call("spend_alloys", cost)
		economy.call("add_energy_upkeep", upkeep)

	var spawn_pos: Vector2 = factory.call("get_spawn_world_pos")
	if iso_map != null:
		spawn_pos = iso_map.call("clamp_world_position", spawn_pos)

	var u: CharacterBody2D = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	u.name = "%s_%d" % [str(unit_data.get("unit_id")), units_layer.get_child_count() + 1]
	u.set("unit_data", unit_data)
	u.set("faction_id", player_faction_id)
	u.set("player_controlled_faction", player_faction_id)
	var vfid: String = visual_faction_id
	if vfid.is_empty():
		var data_fid: String = str(unit_data.get("faction_id"))
		if not data_fid.is_empty() and data_fid != player_faction_id:
			vfid = data_fid
	if not vfid.is_empty():
		u.set("visual_faction_id", vfid)
	if not sprite_path.is_empty():
		u.set("sprite_path", sprite_path)
	u.position = spawn_pos

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	u.add_child(brain)
	units_layer.add_child(u)

	unit_produced.emit(u, str(unit_data.get("unit_id")))
	status_message.emit("تم إنتاج وحدة: " + str(unit_data.get("display_name_ar")))
	return u


func _draw() -> void:
	if _pending_building == null or iso_map == null:
		return
	var pos: Vector2 = iso_map.call("cell_to_world", _hover_cell)
	var col: Color = Color(0.0, 1.0, 0.64, 0.55) if _hover_valid else Color(1.0, 0.25, 0.25, 0.55)
	draw_set_transform(pos, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 56.0, Color(col.r, col.g, col.b, 0.22))
	draw_arc(Vector2.ZERO, 56.0, 0.0, TAU, 36, col, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
