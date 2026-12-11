class_name RTSKineticUnit
extends CharacterBody2D

## وحدة الحركة الفيزيائية (CharacterBody2D) لنظام DEUS EX CODE RTS.
## تتبع قواعد AGENTS.md:
## - فصل تام عن RTSAvatarBrain (الذكاء الاصطناعي والقرارات).
## - استخدام sync_level (0..100) ودخول حالة STANDBY لمدة 5 ثوانٍ عند الوصول إلى 0.

signal sync_changed(unit: Node2D, current_sync: float, max_sync: float)
signal standby_changed(unit: Node2D, is_standby: bool)
signal selection_changed(unit: Node2D, selected: bool)

const UNIT_DATA_SCRIPT := preload("res://scripts/core/rts_unit_data.gd")
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const LOCOMOTION_SCRIPT := preload("res://scripts/units/rts_locomotion_animator.gd")

const DEUS_SPRITE_PATHS: Dictionary = {
	"deus_recon_drone": "res://assets/processed/deus/units/deus_recon_drone.png",
	"deus_combat_bot": "res://assets/processed/deus/units/deus_combat_bot.png",
	"deus_medium_tank": "res://assets/processed/deus/vehicles/deus_medium_tank.png",
	"deus_maintenance_drone": "res://assets/processed/deus/units/deus_maintenance_drone.png",
	"deus_medevac_helicopter": "res://assets/processed/deus/vehicles/deus_medevac_helicopter.png",
}

@export var unit_data: Resource = null
## معرّف الفصيل المالك للوحدة — يُستخدم في اكتشاف الأعداء والاشتباك التلقائي.
@export var faction_id: String = "deus"

var sync_level: float = 100.0
var max_sync: float = 100.0
var standby_duration: float = 5.0
var is_in_standby: bool = false
var is_selected: bool = false
var control_group_id: int = -1
var is_running: bool = false
var current_gait: int = 0
@export var run_speed_multiplier: float = 1.40

var _standby_timer: float = 0.0
var _desired_velocity: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2(1.0, 0.5).normalized()
var _order_target: Vector2 = Vector2.ZERO
var _has_order_target: bool = false
var _collision_shape: CollisionShape2D = null
var _locomotion: RefCounted = null
var _loc_state: Dictionary = {}
var _sprint_trail: Array[Vector2] = []
var _trail_timer: float = 0.0
var _unit_sprite: Sprite2D = null
var _front_tex: Texture2D = null
var _back_tex: Texture2D = null
var _front_scale: float = 0.10
var _back_scale: float = 0.10


func _ready() -> void:
	add_to_group("rts_units")
	add_to_group("faction_" + faction_id)
	collision_layer = 2
	collision_mask = 1 | 2
	_apply_unit_data()
	_setup_unit_sprite()
	_ensure_collider()
	queue_redraw()


func _setup_unit_sprite() -> void:
	var uid: String = get_unit_id()
	var f_path: String = str(DEUS_SPRITE_PATHS.get(uid, ""))
	if f_path.is_empty():
		var u_cls: String = get_unit_class()
		if u_cls == "medium_tank":
			f_path = str(DEUS_SPRITE_PATHS["deus_medium_tank"])
		elif u_cls == "recon":
			f_path = str(DEUS_SPRITE_PATHS["deus_recon_drone"])
		else:
			f_path = str(DEUS_SPRITE_PATHS["deus_combat_bot"])
	if not ResourceLoader.exists(f_path):
		return
	_front_tex = load(f_path) as Texture2D
	if _front_tex == null:
		return
	var b_path: String = f_path.replace(".png", "_back.png")
	if ResourceLoader.exists(b_path):
		_back_tex = load(b_path) as Texture2D
	var role: String = "tank" if uid.contains("tank") else ("helicopter" if uid.contains("helicopter") else ("drone" if uid.contains("drone") else "trooper"))
	_front_scale = DEPTH_PERSP.compute_role_scale(_front_tex, role)
	_back_scale = DEPTH_PERSP.compute_role_scale(_back_tex, role) if _back_tex != null else _front_scale
	_unit_sprite = Sprite2D.new()
	_unit_sprite.name = "UnitSprite"
	_unit_sprite.texture = _front_tex
	_unit_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_unit_sprite.scale = Vector2(_front_scale, _front_scale)
	_unit_sprite.position = Vector2(0.0, -16.0)
	add_child(_unit_sprite)


func _apply_unit_data() -> void:
	if unit_data != null:
		max_sync = float(unit_data.get("max_sync"))
		standby_duration = float(unit_data.get("standby_duration"))
	sync_level = max_sync


func _ensure_collider() -> void:
	_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		_collision_shape.name = "CollisionShape2D"
		add_child(_collision_shape)
	var circle := CircleShape2D.new()
	circle.radius = get_collision_radius()
	_collision_shape.shape = circle


func get_unit_id() -> String:
	return str(unit_data.get("unit_id")) if unit_data != null else "deus_unit"


func is_player_owned() -> bool:
	return faction_id == "deus"


func get_display_name_ar() -> String:
	return str(unit_data.get("display_name_ar")) if unit_data != null else "وحدة DEUS"


func get_unit_class() -> String:
	return str(unit_data.get("unit_class")) if unit_data != null else "infantry_robot"


func get_move_speed() -> float:
	return float(unit_data.get("move_speed")) if unit_data != null else 170.0


func get_effective_move_speed() -> float:
	var base: float = get_move_speed()
	return base * run_speed_multiplier if is_running else base


func set_run_mode(enabled: bool) -> void:
	is_running = enabled


func toggle_run_mode() -> bool:
	is_running = not is_running
	return is_running


func get_acceleration() -> float:
	return float(unit_data.get("acceleration")) if unit_data != null else 950.0


func get_collision_radius() -> float:
	return float(unit_data.get("collision_radius")) if unit_data != null else 15.0


func get_selection_radius() -> float:
	return float(unit_data.get("selection_radius")) if unit_data != null else 24.0


func set_selected(selected: bool) -> void:
	if is_selected == selected:
		return
	is_selected = selected
	selection_changed.emit(self, is_selected)
	queue_redraw()


func set_move_intent(desired_vel: Vector2, order_target: Vector2 = Vector2.ZERO, has_target: bool = false) -> void:
	if is_in_standby:
		_desired_velocity = Vector2.ZERO
		_has_order_target = false
		return
	_desired_velocity = desired_vel
	_order_target = order_target
	_has_order_target = has_target
	if desired_vel.length_squared() > 4.0:
		_facing = desired_vel.normalized()


func apply_sync_disruption(amount: float) -> void:
	if is_in_standby or amount <= 0.0:
		return
	sync_level = maxf(0.0, sync_level - amount)
	sync_changed.emit(self, sync_level, max_sync)
	if sync_level <= 0.0:
		_enter_standby()
	queue_redraw()


func _enter_standby() -> void:
	is_in_standby = true
	_standby_timer = standby_duration
	_desired_velocity = Vector2.ZERO
	_has_order_target = false
	velocity = Vector2.ZERO
	standby_changed.emit(self, true)
	queue_redraw()


func _exit_standby() -> void:
	is_in_standby = false
	sync_level = max_sync
	sync_changed.emit(self, sync_level, max_sync)
	standby_changed.emit(self, false)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_in_standby:
		_standby_timer -= delta
		velocity = Vector2.ZERO
		if _standby_timer <= 0.0:
			_exit_standby()
		queue_redraw()
		return

	var accel: float = get_acceleration()
	velocity = velocity.move_toward(_desired_velocity, accel * delta)
	move_and_slide()
	if _locomotion == null:
		_locomotion = LOCOMOTION_SCRIPT.new()
	_loc_state = _locomotion.call("step", delta, velocity.length(), get_move_speed(), is_running, _facing.x, get_unit_class()) as Dictionary
	current_gait = int(_loc_state.get("gait", 0))
	if current_gait == 2:
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.045
			_sprint_trail.append(global_position + Vector2(0.0, -6.0))
			if _sprint_trail.size() > 6:
				_sprint_trail.remove_at(0)
	elif not _sprint_trail.is_empty():
		_sprint_trail.remove_at(0)
	var df: float = DEPTH_PERSP.compute_stage_depth_factor(global_position.y, self)
	scale = Vector2(df, df)
	queue_redraw()


func _draw() -> void:
	var primary: Color = unit_data.get("primary_color") if unit_data != null else Color("#00D4FF")
	var trim: Color = unit_data.get("trim_color") if unit_data != null else Color("#F8FAFC")
	var u_class: String = get_unit_class()
	var sel_r: float = get_selection_radius()

	# خط أمر الحركة عند التحديد
	if is_selected and _has_order_target and not is_in_standby:
		var local_target: Vector2 = to_local(_order_target)
		draw_line(Vector2.ZERO, local_target, Color(0.0, 0.94, 1.0, 0.45), 1.8)
		draw_circle(local_target, 4.0, Color("#00F0FF"))

	if _sprint_trail.size() >= 2:
		for ti: int in range(_sprint_trail.size() - 1):
			var a_t: float = float(ti + 1) / float(_sprint_trail.size()) * 0.42
			draw_line(to_local(_sprint_trail[ti]), to_local(_sprint_trail[ti + 1]), Color(primary.r, primary.g, primary.b, a_t), 2.8, true)

	var bob_y: float = float(_loc_state.get("bob_y", 0.0))
	var sh_scale: float = float(_loc_state.get("shadow_scale", 1.0))

	if _unit_sprite != null and is_instance_valid(_unit_sprite):
		var use_back: bool = _facing.y < -0.15 and _back_tex != null
		var active_s: float = _back_scale if use_back else _front_scale
		_unit_sprite.texture = _back_tex if use_back else _front_tex
		var sx: float = -active_s if _facing.x < -0.05 else active_s
		_unit_sprite.scale = Vector2(sx, active_s)
		_unit_sprite.position = Vector2(0.0, -16.0 + bob_y)
		_unit_sprite.modulate = Color("#64748B") if is_in_standby else Color.WHITE

	# ظل إيزومتري أسفل الوحدة
	draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, sel_r * 0.85 * sh_scale, Color(0.0, 0.0, 0.0, 0.35))
	if is_selected:
		draw_arc(Vector2.ZERO, sel_r * 1.12, 0.0, TAU, 28, Color("#00FFA3"), 2.8)

	if _unit_sprite == null or _unit_sprite.texture == null:
		draw_set_transform(Vector2(0.0, bob_y), 0.0, Vector2.ONE)
		var body_color: Color = Color("#64748B") if is_in_standby else primary
		if u_class == "medium_tank":
			var hull := PackedVector2Array([
				Vector2(-18.0, -4.0), Vector2(0.0, -14.0), Vector2(18.0, -4.0),
				Vector2(18.0, 6.0), Vector2(0.0, 14.0), Vector2(-18.0, 6.0)
			])
			draw_colored_polygon(hull, body_color.darkened(0.2))
			draw_polyline(hull + PackedVector2Array([hull[0]]), trim, 1.6)
			draw_circle(Vector2(0.0, -3.0), 9.0, body_color)
			draw_line(Vector2(0.0, -3.0), Vector2(0.0, -3.0) + _facing * 20.0, trim, 3.2)
		elif u_class == "recon":
			var diamond := PackedVector2Array([
				_facing * 16.0,
				_facing.orthogonal() * 11.0,
				-_facing * 12.0,
				-_facing.orthogonal() * 11.0
			])
			draw_colored_polygon(diamond, body_color)
			draw_polyline(diamond + PackedVector2Array([diamond[0]]), trim, 1.6)
			draw_circle(Vector2.ZERO, 4.0, trim)
		else:
			draw_rect(Rect2(-10.0, -16.0, 20.0, 20.0), body_color, true)
			draw_rect(Rect2(-10.0, -16.0, 20.0, 20.0), trim, false, 1.6)
			draw_circle(Vector2(0.0, -19.0), 6.0, trim)
			draw_line(Vector2(0.0, -8.0), Vector2(0.0, -8.0) + _facing * 15.0, Color("#00F0FF"), 2.4)

	# شريط التزامن (sync_level)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bar_w: float = 34.0
	var bar_y: float = -30.0
	var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 4.0), Color(0.05, 0.08, 0.14, 0.85), true)
	var sync_col: Color = Color("#F59E0B") if is_in_standby else Color("#00FFA3")
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 4.0), sync_col, true)
