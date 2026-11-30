class_name TrainingDummyUnit
extends CharacterBody2D

const GROUND_SHADOW_SCRIPT := preload("res://arenas/components/ground_shadow_2d.gd")
const DEPTH_SCALER_SCRIPT := preload("res://arenas/components/depth_scaler.gd")

## وحدة الحركة الفيزيائية لدمية التدريب (KineticUnit).
## تدعم AnimatedSprite2D (idle/walk/strike) ومفصولة عن TrainingDummyBrain، وتستخدم sync_level وSTANDBY (5 ثوانٍ).

signal sync_changed(current: float, max_val: float)
signal standby_entered()
signal standby_exited()
signal neutralized()

@export var archetype: DummyArchetypeData
@export var max_sync: float = 100.0
@export var move_speed: float = 115.0
@export var gravity: float = 1300.0
@export var standby_duration: float = 5.0
@export var pulse_resistance: float = 1.0
@export var max_standby_before_neutralize: int = 2
@export_range(0, 3, 1) var initial_depth_stage: int = 3

var sync_level: float = 100.0
var is_standby: bool = false
var is_neutralized: bool = false

var _standby_timer: float = 0.0
var _standby_count: int = 0
var _desired_dir_x: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _redraw_accum: float = 0.0
var _recoil_anim_timer: float = 0.0
var _depth_scaler: DepthScaler = null
var _depth_move_dir: int = 0

@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_add_ground_shadow()
	_setup_depth_scaler()
	if archetype != null:
		apply_archetype(archetype)
	else:
		sync_level = max_sync
	sync_changed.emit(sync_level, max_sync)
	_update_animation_state()
	queue_redraw()


func _add_ground_shadow() -> void:
	var shadow: Node2D = GROUND_SHADOW_SCRIPT.new() as Node2D
	shadow.name = "GroundShadow"
	shadow.position = Vector2(0.0, 43.0)
	add_child(shadow)


func _setup_depth_scaler() -> void:
	if _visual == null:
		return
	_depth_scaler = DEPTH_SCALER_SCRIPT.new() as DepthScaler
	_depth_scaler.name = "DepthScaler"
	_depth_scaler.target = _visual
	_depth_scaler.collision_body = self
	_depth_scaler.world_layer_mask = 1
	_depth_scaler.depth_layer_offset = 4
	_depth_scaler.far_y_offset = -48.0
	_depth_scaler.stage = initial_depth_stage
	add_child(_depth_scaler)
	_depth_scaler.depth_move_started.connect(_on_depth_move_started)
	_depth_scaler.depth_move_finished.connect(_on_depth_move_finished)


func get_depth_scaler() -> DepthScaler:
	return _depth_scaler


func _on_depth_move_started(dir: int) -> void:
	_depth_move_dir = dir
	_update_animation_state()


func _on_depth_move_finished() -> void:
	_depth_move_dir = 0
	_update_animation_state()


func apply_archetype(data: DummyArchetypeData) -> void:
	if data == null:
		return
	archetype = data
	max_sync = maxf(data.max_sync, 1.0)
	move_speed = data.move_speed
	standby_duration = maxf(data.standby_duration, 1.0)
	pulse_resistance = maxf(data.pulse_resistance, 0.1)
	sync_level = max_sync
	if _visual is Sprite2D and not data.sprite_path.is_empty() and ResourceLoader.exists(data.sprite_path):
		var tex: Texture2D = load(data.sprite_path) as Texture2D
		if tex != null:
			(_visual as Sprite2D).texture = tex
	queue_redraw()


func set_move_direction(dir_x: float) -> void:
	_desired_dir_x = clampf(dir_x, -1.0, 1.0)
	if _visual != null and _depth_move_dir == 0 and absf(_desired_dir_x) > 0.05:
		if _visual is AnimatedSprite2D:
			(_visual as AnimatedSprite2D).flip_h = _desired_dir_x < 0.0
		elif _visual is Sprite2D:
			(_visual as Sprite2D).flip_h = _desired_dir_x < 0.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	_knockback_vel.x = move_toward(_knockback_vel.x, 0.0, 680.0 * delta)
	if _recoil_anim_timer > 0.0:
		_recoil_anim_timer = maxf(_recoil_anim_timer - delta, 0.0)

	if is_neutralized:
		_desired_dir_x = 0.0
		velocity.x = 0.0
		move_and_slide()
		_update_animation_state()
		return

	if is_standby:
		_standby_timer = maxf(_standby_timer - delta, 0.0)
		velocity.x = _knockback_vel.x
		move_and_slide()
		_update_animation_state()
		_redraw_accum += delta
		if _redraw_accum >= 0.1:
			_redraw_accum = 0.0
			queue_redraw()
		if _standby_timer <= 0.0:
			_exit_standby()
		return

	velocity.x = _desired_dir_x * move_speed + _knockback_vel.x
	if _knockback_vel.y < -1.0 and is_on_floor():
		velocity.y = _knockback_vel.y
		_knockback_vel.y = 0.0
	move_and_slide()
	_update_animation_state()


func _update_animation_state() -> void:
	if not (_visual is AnimatedSprite2D):
		return
	var anim_sp: AnimatedSprite2D = _visual as AnimatedSprite2D
	if anim_sp.sprite_frames == null:
		return
	if is_standby:
		if anim_sp.is_playing():
			anim_sp.pause()
		return

	var target: StringName = &"idle"
	if _recoil_anim_timer > 0.0 and anim_sp.sprite_frames.has_animation(&"strike"):
		target = &"strike"
	elif _depth_move_dir > 0 and anim_sp.sprite_frames.has_animation(&"front"):
		target = &"front"
		anim_sp.flip_h = false
	elif _depth_move_dir < 0 and anim_sp.sprite_frames.has_animation(&"back"):
		target = &"back"
		anim_sp.flip_h = false
	elif absf(velocity.x) > 12.0 and anim_sp.sprite_frames.has_animation(&"walk"):
		target = &"walk"

	if anim_sp.animation != target or not anim_sp.is_playing():
		anim_sp.play(target)


func apply_sync_impact(amount: float, push_velocity: Vector2 = Vector2.ZERO) -> void:
	if is_neutralized or amount <= 0.0:
		return
	if is_standby:
		neutralize_permanently()
		return

	var effective: float = amount / maxf(pulse_resistance, 0.1)
	sync_level = clampf(sync_level - effective, 0.0, max_sync)
	_knockback_vel += push_velocity
	_recoil_anim_timer = 0.25
	_flash_impact()
	sync_changed.emit(sync_level, max_sync)
	queue_redraw()

	if sync_level <= 0.0:
		_standby_count += 1
		if _standby_count >= max_standby_before_neutralize:
			neutralize_permanently()
			return
		is_standby = true
		_standby_timer = standby_duration
		_desired_dir_x = 0.0
		_redraw_accum = 0.0
		if _visual != null:
			_visual.modulate = Color(0.55, 0.62, 0.72, 0.72)
		standby_entered.emit()
	_update_animation_state()


func neutralize_permanently() -> void:
	if is_neutralized:
		return
	var was_standby: bool = is_standby
	is_neutralized = true
	is_standby = true
	sync_level = 0.0
	_standby_timer = 0.0
	_desired_dir_x = 0.0
	velocity.x = 0.0
	_knockback_vel = Vector2.ZERO
	if _depth_scaler != null:
		_depth_scaler.collision_body = null
	collision_layer = 0
	collision_mask = 1
	if _visual != null:
		_visual.modulate = Color(0.30, 0.42, 0.52, 0.55)
	_update_animation_state()
	sync_changed.emit(0.0, max_sync)
	if not was_standby:
		standby_entered.emit()
	neutralized.emit()
	queue_redraw()


func _exit_standby() -> void:
	is_standby = false
	sync_level = max_sync
	if _visual != null:
		_visual.modulate = Color.WHITE
	sync_changed.emit(sync_level, max_sync)
	standby_exited.emit()
	_update_animation_state()
	queue_redraw()


func _flash_impact() -> void:
	if _visual == null:
		return
	var tw: Tween = create_tween()
	_visual.modulate = Color(1.0, 0.62, 0.35, 1.0)
	tw.tween_property(_visual, "modulate", Color(0.55, 0.62, 0.72, 0.72) if is_standby else Color.WHITE, 0.16)


func _draw() -> void:
	var bar_w: float = 56.0
	var bar_rect := Rect2(Vector2(-bar_w * 0.5, -66.0), Vector2(bar_w, 7.0))
	draw_rect(bar_rect, Color(0.05, 0.07, 0.13, 0.92), true)
	if is_neutralized:
		draw_rect(Rect2(bar_rect.position + Vector2(1.0, 1.0), Vector2(bar_w - 2.0, 5.0)), Color("#00FFA3"), true)
		var font_n: Font = ThemeDB.fallback_font
		if font_n != null:
			draw_string(font_n, Vector2(-56.0, -72.0), "🔒 NEUTRALIZED ✓", HORIZONTAL_ALIGNMENT_CENTER, 112.0, 11, Color("#00FFA3"))
	elif is_standby:
		var recov: float = 1.0 - clampf(_standby_timer / maxf(standby_duration, 0.1), 0.0, 1.0)
		draw_rect(Rect2(bar_rect.position + Vector2(1.0, 1.0), Vector2((bar_w - 2.0) * recov, 5.0)), Color("#FFD740"), true)
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(-42.0, -72.0), "STANDBY %.1fs" % _standby_timer, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 11, Color("#FFD740"))
	else:
		var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
		draw_rect(Rect2(bar_rect.position + Vector2(1.0, 1.0), Vector2((bar_w - 2.0) * ratio, 5.0)), Color("#F59E0B"), true)
