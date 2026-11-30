extends SceneTree

const DEPTH_SCALER_SCRIPT := preload("res://arenas/components/depth_scaler.gd")
const EXPECTED_SCALES: Array[float] = [0.4, 0.543, 0.737, 1.0]


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var target := Node2D.new()
	target.scale = Vector2(0.32, 0.32)
	target.position.y = -34.0
	root.add_child(target)

	var body := CharacterBody2D.new()
	body.collision_layer = 2
	body.collision_mask = 4
	root.add_child(body)

	var scaler: Node2D = DEPTH_SCALER_SCRIPT.new() as Node2D
	scaler.set("target", target)
	scaler.set("tween_time", 0.05)
	root.add_child(scaler)

	for stage_index: int in range(EXPECTED_SCALES.size()):
		var actual_scale: float = float(scaler.call("scale_for_stage", stage_index))
		if absf(actual_scale - EXPECTED_SCALES[stage_index]) > 0.001:
			_fail("Unexpected scale for depth stage %d" % stage_index)
			return

	if not is_equal_approx(float(scaler.call("speed_factor")), 1.0):
		_fail("The near-stage speed factor should be 1")
		return
	if not is_equal_approx(float(scaler.call("y_for_stage", 0)), -94.0):
		_fail("The far stage should apply its configured vertical offset")
		return

	var move_dirs: Array[int] = []
	var finished_count: Array[int] = [0]
	scaler.connect("depth_move_started", func(d: int) -> void: move_dirs.append(d))
	scaler.connect("depth_move_finished", func() -> void: finished_count[0] += 1)

	scaler.call("go_farther")
	var far_stage: int = int(scaler.get("stage"))
	if far_stage != 2 or body.collision_layer != 2 or body.collision_mask != 4:
		_fail("Visual depth changes must not modify physics collision layers")
		return
	if move_dirs.is_empty() or move_dirs[0] != -1:
		_fail("go_farther should emit depth_move_started(-1)")
		return

	await create_timer(0.2).timeout
	var expected_scale: float = 0.32 * EXPECTED_SCALES[2]
	if absf(target.scale.x - expected_scale) > 0.001:
		_fail("Depth tween did not apply the expected target scale (got %.5f vs %.5f, stage=%d)" % [target.scale.x, expected_scale, int(scaler.get("stage"))])
		return
	var expected_speed: float = EXPECTED_SCALES[2]
	if absf(float(scaler.call("speed_factor")) - expected_speed) > 0.001:
		_fail("The speed factor should track visual depth scale")
		return
	if finished_count[0] < 1:
		_fail("depth_move_finished should emit when depth tween completes")
		return

	scaler.call("go_nearer")
	if move_dirs.size() < 2 or move_dirs[1] != 1:
		_fail("go_nearer should emit depth_move_started(+1)")
		return
	await create_timer(0.2).timeout
	if finished_count[0] < 2:
		_fail("depth_move_finished should emit after go_nearer tween completes")
		return
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
