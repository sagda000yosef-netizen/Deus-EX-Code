extends RefCounted
class_name Stage3ChipObjective

## منطق هدف شريحة الفيروس للمرحلة الثالثة: التقاط/إسقاط/زرع عند المحطة/النصر.
## لا يملك عقدًا — يُحدَّث عبر tick() ويُبلغ الأب عبر إشارة victory_concluded.

signal chip_acquired(at: Vector2)
signal chip_dropped(at: Vector2)
signal victory_concluded

const DROP_PICKUP_RADIUS: float = 44.0
const TERMINAL_RADIUS: float = 115.0
const NEUTRALIZE_RADIUS: float = 95.0

var chip_pos: Vector2 = Vector2(680.0, 430.0)
var chip_on_ground: bool = true
var plant_duration: float = 3.0
var plant_progress: float = 0.0
var concluded: bool = false
var chip_terminal_ref: Vector2 = Vector2(1440.0, 425.0)
var _terminal_set: bool = false

var planting_requested_timer: float = 0.0


func configure(chip_spawn: Vector2, duration_sec: float) -> void:
	chip_pos = chip_spawn
	chip_on_ground = true
	plant_duration = maxf(duration_sec, 1.0)
	plant_progress = 0.0
	concluded = false
	planting_requested_timer = 0.0


func tick(delta: float, player: Node, is_interact_held: bool) -> void:
	## player: STAGE3KineticUnit (يُقرأ ديناميكيًا لتجنب dependency دائري)
	if player == null or not is_instance_valid(player) or concluded:
		if planting_requested_timer > 0.0:
			planting_requested_timer = maxf(planting_requested_timer - delta, 0.0)
		return

	# 1) التقاط الشريحة من الأرض
	if chip_on_ground and not player.is_in_standby:
		if player.global_position.distance_to(chip_pos) <= DROP_PICKUP_RADIUS:
			chip_on_ground = false
			player.carrying_virus_chip = true
			chip_acquired.emit(player.global_position)

	# 2) مؤقت زرع مطلوب (من UplinkDeck أو Gamepad)
	if planting_requested_timer > 0.0:
		planting_requested_timer = maxf(planting_requested_timer - delta, 0.0)
	var holding_e: bool = is_interact_held or planting_requested_timer > 0.0

	# 3) تثبيت خصم واقف قريب (التقاط غير المميت عند STANDBY)
	if holding_e and not player.is_in_standby:
		pass # الأب يتولى الفحص (لديه مرجع الخصوم مباشرة)

	# 4) زرع الشريحة عند المحطة → النصر
	var near_terminal: bool = _terminal_set and player.global_position.distance_to(chip_terminal_ref) <= TERMINAL_RADIUS
	if player.carrying_virus_chip and near_terminal and not player.is_in_standby and holding_e:
		plant_progress += delta
		if plant_progress >= plant_duration:
			concluded = true
			victory_concluded.emit()
	else:
		plant_progress = maxf(plant_progress - delta * 0.65, 0.0)


func set_terminal_pos(pos: Vector2) -> void:
	chip_terminal_ref = pos
	_terminal_set = true


func is_near_terminal(player: Node) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return player.global_position.distance_to(chip_terminal_ref) <= TERMINAL_RADIUS


func drop_chip(at: Vector2) -> void:
	chip_on_ground = true
	chip_pos = at
	plant_progress = 0.0
	chip_dropped.emit(at)
