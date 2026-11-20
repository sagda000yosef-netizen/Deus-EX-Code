class_name Stage3AvatarBrain
extends Node

## عقل الذكاء الاصطناعي الديناميكي للمنافسين في المرحلة الثالثة (Stage3AvatarBrain).
## ينفذ سيناريوهات مفاجئة متنوعة (كمين، قصف مطاطي وقنابل، اعتراض الشريحة، إغلاق غرفة Deus EX).

const STAGE3_UNIT_SCRIPT := preload("res://arenas/stage3_deus_ex/stage3_kinetic_unit.gd")

@export var tick_interval: float = 0.22
@export var is_support_drone: bool = false

var _unit: STAGE3_UNIT_SCRIPT
var _player_unit: STAGE3_UNIT_SCRIPT
var _terminal_pos: Vector2 = Vector2(1440.0, 425.0)
var _chip_world_pos: Vector2 = Vector2(680.0, 430.0)
var _chip_on_ground: bool = true

var active_scenario: Dictionary = {
	"id": "SUPPRESSION_BARRAGE",
	"title_ar": "تغطية بالطلقات المطاطية والقنابل",
	"preferred_weapons": ["rubber_rounds", "stun_grenade", "stun_blade"],
	"aggression": 0.65,
	"guard_bias": 0.70,
	"intercept_chip": false,
	"deploy_barrier": false,
}

var _tick_timer: float = 0.0
var _strafe_phase: float = 0.0


func _ready() -> void:
	_unit = get_parent() as STAGE3_UNIT_SCRIPT
	_strafe_phase = randf() * TAU


func configure(player_ref: STAGE3_UNIT_SCRIPT, terminal_p: Vector2) -> void:
	_player_unit = player_ref
	_terminal_pos = terminal_p


func update_chip_state(chip_pos: Vector2, on_ground: bool) -> void:
	_chip_world_pos = chip_pos
	_chip_on_ground = on_ground


func apply_scenario(scenario_dict: Dictionary) -> void:
	if not scenario_dict.is_empty():
		active_scenario = scenario_dict.duplicate(true)


func _process(delta: float) -> void:
	if _unit == null or not is_instance_valid(_unit) or _unit.is_in_standby:
		return
	_strafe_phase += delta * 2.4
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = tick_interval
		_evaluate_and_act()


func _evaluate_and_act() -> void:
	if not is_instance_valid(_player_unit):
		return

	var dist_to_player: float = _unit.global_position.distance_to(_player_unit.global_position)
	var dir_to_player: Vector2 = _unit.global_position.direction_to(_player_unit.global_position)
	var preferred: Array = active_scenario.get("preferred_weapons", ["rubber_rounds", "stun_blade", "stun_grenade"]) as Array
	var aggression: float = float(active_scenario.get("aggression", 0.75))
	var guard_bias: float = float(active_scenario.get("guard_bias", 0.5))
	var intercept_chip: bool = bool(active_scenario.get("intercept_chip", false))
	var should_barrier: bool = bool(active_scenario.get("deploy_barrier", false))

	# اختيار موقع الهدف التكتيكي حسب السيناريو الحالي
	var desired_target: Vector2 = _player_unit.global_position
	var guard_spot: Vector2 = Vector2(_terminal_pos.x - 165.0, _terminal_pos.y + sin(_strafe_phase) * 72.0)

	if should_barrier and _unit.global_position.distance_to(guard_spot) <= 180.0:
		_unit.deploy_light_barrier()

	if _player_unit.is_in_standby:
		# المنافس فاقد للوعي: التمركز بينه وبين غرفة Deus EX
		desired_target = guard_spot
	elif intercept_chip and _chip_on_ground:
		# سيناريو اعتراض شريحة الفيروس قبل اللاعب
		desired_target = _chip_world_pos + Vector2(36.0, sin(_strafe_phase) * 42.0)
	elif is_support_drone:
		# درون الاستطلاع يحافظ على مسافة اشتباك جانبية ويزعج اللاعب بالطلقات
		var flank_offset: Vector2 = Vector2(-210.0 if _unit.global_position.x < _player_unit.global_position.x else 210.0, sin(_strafe_phase) * 95.0)
		desired_target = _player_unit.global_position + flank_offset
	elif aggression >= 0.85 and guard_bias < 0.6:
		# سيناريو كمين هجومي مباشر بالسيوف والخناجر
		desired_target = _player_unit.global_position + Vector2(38.0, cos(_strafe_phase) * 32.0)
	else:
		# موازنة بين حماية بوابة Deus EX ومطاردة اللاعب
		desired_target = _player_unit.global_position.lerp(guard_spot, guard_bias)
		desired_target.y += sin(_strafe_phase) * 48.0

	var move_vec: Vector2 = _unit.global_position.direction_to(desired_target)
	if _unit.global_position.distance_to(desired_target) < 18.0:
		move_vec = Vector2.ZERO
	_unit.set_desired_movement(move_vec)

	# استخدام الأسلحة غير المميتة في المدى المناسب
	if _player_unit.is_in_standby:
		return

	if dist_to_player <= 68.0 and preferred.has("stun_dagger"):
		_unit.use_weapon("stun_dagger", dir_to_player)
	elif dist_to_player <= 94.0 and not is_support_drone and preferred.has("stun_blade"):
		_unit.use_weapon("stun_blade", dir_to_player)
	elif dist_to_player >= 110.0 and dist_to_player <= 360.0 and preferred.has("stun_grenade") and _unit.use_weapon("stun_grenade", dir_to_player):
		return
	elif dist_to_player <= 500.0:
		_unit.use_weapon("rubber_rounds", dir_to_player)
