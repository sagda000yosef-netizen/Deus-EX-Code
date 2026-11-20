class_name TennisSpeedMirror3D
extends Area3D

## بوابة مرآة السرعة الكهرومغناطيسية ثلاثية الأبعاد (Stage 3D).
## تتبدل كل 4 ثوانٍ بين التسريع (1.65x برتقالي) والإبطاء (0.45x سماوي) عند مرور الكرة 3D.

enum MirrorMode { ACCELERATOR, DECELERATOR }

const ACCEL_COLOR: Color = Color("#FF9100")
const DECEL_COLOR: Color = Color("#00E5FF")

@export var current_mode: MirrorMode = MirrorMode.ACCELERATOR
@export var switch_interval: float = 4.0

var _switch_timer: float = 4.0
var _retrigger_cooldown: float = 0.0
var _ring_mesh: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("tennis_speed_mirrors_3d")
	_switch_timer = switch_interval

	var col := CollisionShape3D.new()
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = 1.1
	cyl_shape.height = 1.4
	col.shape = cyl_shape
	add_child(col)

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.1
	_ring_mesh.mesh = torus
	_ring_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_mat = StandardMaterial3D.new()
	_mat.emission_enabled = true
	_mat.emission_energy_multiplier = 2.6
	_ring_mesh.material_override = _mat
	add_child(_ring_mesh)

	_apply_mode_visual()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _retrigger_cooldown > 0.0:
		_retrigger_cooldown = maxf(_retrigger_cooldown - delta, 0.0)

	_switch_timer -= delta
	if _switch_timer <= 0.0:
		_switch_timer = switch_interval
		_randomize_mode()

	if _ring_mesh != null:
		_ring_mesh.rotate_y(delta * 1.4)


func _randomize_mode() -> void:
	current_mode = MirrorMode.ACCELERATOR if (randi() % 2 == 0) else MirrorMode.DECELERATOR
	_apply_mode_visual()


func _apply_mode_visual() -> void:
	if _mat == null:
		return
	var col: Color = ACCEL_COLOR if current_mode == MirrorMode.ACCELERATOR else DECEL_COLOR
	_mat.albedo_color = col
	_mat.emission = col


func _on_body_entered(body: Node3D) -> void:
	if _retrigger_cooldown > 0.0:
		return
	if not body.is_in_group("tennis_balls_3d") or not body.has_method("apply_speed_modifier"):
		return
	if body.get("is_in_play") != true:
		return

	_retrigger_cooldown = 0.45
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	var col: Color = ACCEL_COLOR if current_mode == MirrorMode.ACCELERATOR else DECEL_COLOR

	if current_mode == MirrorMode.ACCELERATOR:
		body.call("apply_speed_modifier", 1.65)
		if bus != null:
			bus.emit_signal("world_feedback_requested", Vector2(576.0, 200.0), ">> 1.65x BOOST", col, "mirror_score")
	else:
		body.call("apply_speed_modifier", 0.45)
		if bus != null:
			bus.emit_signal("world_feedback_requested", Vector2(576.0, 200.0), "<< 0.45x DROP", col, "recharge_tick")

	_switch_timer = switch_interval
	_randomize_mode()
