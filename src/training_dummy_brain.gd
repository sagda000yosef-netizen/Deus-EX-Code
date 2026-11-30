class_name TrainingDummyBrain
extends Node

## عقل الذكاء الاصطناعي لدمية التدريب (AvatarBrain).
## مفصول تماماً عن الحركة الفيزيائية؛ يدير آلة الحالات (PATROL / EVADE / STANDBY) عبر مؤقت خفيف.

enum State {
	PATROL,
	EVADE,
	STANDBY,
}

@export var archetype: DummyArchetypeData
@export var decision_interval: float = 0.15
@export var patrol_radius: float = 135.0
@export var evade_distance: float = 130.0

var current_state: State = State.PATROL

var _unit: TrainingDummyUnit = null
var _player: Node2D = null
var _home_x: float = 0.0
var _patrol_dir: float = 1.0
var _tick_timer: Timer = null


func _ready() -> void:
	_unit = get_parent() as TrainingDummyUnit
	if _unit == null:
		return

	if archetype != null:
		_unit.apply_archetype(archetype)
		patrol_radius = archetype.patrol_radius
	elif _unit.archetype != null:
		patrol_radius = _unit.archetype.patrol_radius

	_home_x = _unit.global_position.x
	if not _unit.standby_entered.is_connected(_on_unit_standby_entered):
		_unit.standby_entered.connect(_on_unit_standby_entered)
	if not _unit.standby_exited.is_connected(_on_unit_standby_exited):
		_unit.standby_exited.connect(_on_unit_standby_exited)

	_tick_timer = Timer.new()
	_tick_timer.wait_time = maxf(decision_interval, 0.05)
	_tick_timer.autostart = true
	_tick_timer.timeout.connect(_on_decision_tick)
	add_child(_tick_timer)


func _on_unit_standby_entered() -> void:
	current_state = State.STANDBY
	if _unit != null:
		_unit.set_move_direction(0.0)


func _on_unit_standby_exited() -> void:
	current_state = State.PATROL


func _on_decision_tick() -> void:
	if _unit == null or not is_instance_valid(_unit):
		return
	if _unit.is_standby or current_state == State.STANDBY:
		_unit.set_move_direction(0.0)
		return

	if _player == null or not is_instance_valid(_player):
		var tree: SceneTree = get_tree()
		if tree != null:
			_player = tree.get_first_node_in_group("player") as Node2D

	var offset_from_home: float = _unit.global_position.x - _home_x
	if _player != null and is_instance_valid(_player):
		var dist: float = _unit.global_position.distance_to(_player.global_position)
		if dist <= evade_distance and _unit.sync_level < (_unit.max_sync * 0.55):
			current_state = State.EVADE
			var away_dir: float = signf(_unit.global_position.x - _player.global_position.x)
			if is_zero_approx(away_dir):
				away_dir = 1.0
			if absf(offset_from_home) >= patrol_radius and signf(offset_from_home) == away_dir:
				_unit.set_move_direction(0.0)
			else:
				_unit.set_move_direction(away_dir)
			return

	current_state = State.PATROL
	if offset_from_home >= patrol_radius:
		_patrol_dir = -1.0
	elif offset_from_home <= -patrol_radius:
		_patrol_dir = 1.0
	_unit.set_move_direction(_patrol_dir * 0.65)
