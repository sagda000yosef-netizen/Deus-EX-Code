class_name RTSAvatarBrain
extends Node

## عقل الذكاء الاصطناعي للوحدة الاستراتيجية (مفصول تمامًا عن RTSKineticUnit).
## يدير آلة الحالات (IDLE, MOVING, HOLD, STANDBY) ويحوّل أوامر اللاعب إلى نوايا حركة.

signal state_changed(new_state: int)
signal order_completed(unit: Node2D)

enum AIState {
	IDLE,
	MOVING,
	HOLD,
	STANDBY,
}

@export var arrival_tolerance: float = 10.0
@export var stuck_timeout: float = 1.6

var kinetic_unit: CharacterBody2D = null
var current_state: int = AIState.IDLE
var target_position: Vector2 = Vector2.ZERO

var _last_check_pos: Vector2 = Vector2.ZERO
var _stuck_timer: float = 0.0


func _ready() -> void:
	if kinetic_unit == null and get_parent() is CharacterBody2D:
		kinetic_unit = get_parent() as CharacterBody2D
	if kinetic_unit != null and kinetic_unit.has_signal("standby_changed"):
		kinetic_unit.connect("standby_changed", _on_standby_changed)


func issue_move_order(world_target: Vector2) -> void:
	if current_state == AIState.STANDBY:
		return
	target_position = world_target
	_stuck_timer = 0.0
	if kinetic_unit != null:
		_last_check_pos = kinetic_unit.global_position
	_set_state(AIState.MOVING)


func issue_stop_order() -> void:
	if current_state == AIState.STANDBY:
		return
	_set_state(AIState.HOLD)
	if kinetic_unit != null and kinetic_unit.has_method("set_move_intent"):
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)


func _on_standby_changed(_unit: Node2D, is_standby: bool) -> void:
	if is_standby:
		_set_state(AIState.STANDBY)
	else:
		_set_state(AIState.IDLE)


func _set_state(next_state: int) -> void:
	if current_state == next_state:
		return
	current_state = next_state
	state_changed.emit(current_state)


func _physics_process(delta: float) -> void:
	if kinetic_unit == null or not is_instance_valid(kinetic_unit):
		return

	if current_state == AIState.STANDBY or current_state == AIState.IDLE or current_state == AIState.HOLD:
		kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
		return

	if current_state == AIState.MOVING:
		var to_target: Vector2 = target_position - kinetic_unit.global_position
		var dist: float = to_target.length()
		if dist <= arrival_tolerance:
			if kinetic_unit.has_method("set_run_mode"):
				kinetic_unit.call("set_run_mode", false)
			kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
			_set_state(AIState.IDLE)
			order_completed.emit(kinetic_unit)
			return

		var speed: float = (
			float(kinetic_unit.call("get_effective_move_speed"))
			if kinetic_unit.has_method("get_effective_move_speed")
			else float(kinetic_unit.call("get_move_speed"))
		)
		var slow_factor: float = clampf(dist / 42.0, 0.35, 1.0)
		var desired_vel: Vector2 = to_target.normalized() * speed * slow_factor
		kinetic_unit.call("set_move_intent", desired_vel, target_position, true)

		# منع التعليق الطويل إذا اصطدمت الوحدة بعائق أو وحدة أخرى
		if kinetic_unit.global_position.distance_to(_last_check_pos) < 4.0:
			_stuck_timer += delta
			if _stuck_timer >= stuck_timeout:
				kinetic_unit.call("set_move_intent", Vector2.ZERO, Vector2.ZERO, false)
				_set_state(AIState.IDLE)
				order_completed.emit(kinetic_unit)
		else:
			_stuck_timer = 0.0
			_last_check_pos = kinetic_unit.global_position
