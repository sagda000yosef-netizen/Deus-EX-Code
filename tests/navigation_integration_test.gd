extends SceneTree

## اختبار تكامل: وحدة حقيقية على الخريطة الحقيقية تتلقى أمر حركة يمرّ خلف عائق،
## وتجب أن تصل فعلًا (بدل أن تعلق في جدار).

const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const UNIT_BOT_RES := preload("res://data/units/deus_combat_bot.tres")

var _map: Node2D = null
var _unit: CharacterBody2D = null
var _brain: Node = null
var _target: Vector2 = Vector2.ZERO


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	_map = ISO_MAP_SCRIPT.new() as Node2D
	root.add_child(_map)
	await process_frame
	await process_frame

	if _map.get("nav_grid") == null:
		_fail("RTSIsoMap did not build a navigation grid")
		return

	# أعمدة الخريطة في (20,12) و(21,12) و(12,24) و(12,25) — نستخدم الأولى.
	# نضع الوحدة أسفل العمود والهدف فوقه: الخط المستقيم يمر بالعائق تمامًا.
	var start_cell := Vector2i(20, 16)
	var goal_cell := Vector2i(20, 8)
	if not bool(_map.call("is_cell_walkable", Vector2i(20, 12))):
		pass # متوقع: الخلية محجوبة
	else:
		_fail("Test setup: pillar cell (20,12) should be blocked")
		return

	var start_world: Vector2 = _map.call("cell_to_world", start_cell)
	_target = _map.call("cell_to_world", goal_cell)

	_unit = COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	_unit.name = "NavTestUnit"
	_unit.set("unit_data", UNIT_BOT_RES)
	_unit.set("faction_id", "deus")
	_unit.position = start_world
	_brain = COMBAT_BRAIN_SCRIPT.new()
	_brain.name = "RTSAvatarBrain"
	_brain.set("vision_range", 0.0) # منع الاشتباك التلقائي أثناء الاختبار
	_unit.add_child(_brain)
	root.add_child(_unit)
	await process_frame

	_brain.call("issue_move_order", _target)

	# نمنح الوحدة حتى 6 ثوانٍ (360 إطارًا) لتصل
	var max_frames: int = 360
	for i: int in range(max_frames):
		await physics_frame
		if _unit.global_position.distance_to(_target) <= 26.0:
			var dist: float = start_world.distance_to(_target)
			print("PASS: unit navigated around the pillar to the target (%d frames, straight-line dist %.0f px)." % [i, dist])
			quit(0)
			return

	_fail("Unit did not reach the target within %d frames — stuck at %s (target %s)" % [
		max_frames, str(_unit.global_position), str(_target)
	])


func _fail(message: String) -> void:
	push_error(message)
	print("FAIL: " + message)
	quit(1)
