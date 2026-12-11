class_name Stage3KineticUnit
extends CharacterBody2D

## وحدة الحركة والقتال السلمي غير المميت في المرحلة الثالثة (2.5D Deus EX Raid).
## تفصل الحركة والفيزياء والترسانة (`sync_level` + 5s `STANDBY`) عن عقل الذكاء الاصطناعي (`Stage3AvatarBrain`).

const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")
const LASER_FX_SCRIPT := preload("res://src/weapons/laser_beam_fx_2d.gd")
const HERO_FRAMES_PATH: String = "res://data/animations/hero_sprite_frames.tres"
const SENTINEL_FRAMES_PATH: String = "res://data/animations/sentinel_sprite_frames.tres"
const DEPTH_SCALER_SCRIPT := preload("res://arenas/components/depth_scaler.gd")
const DEPTH_DIRECTIONAL_SPRITE_SCRIPT := preload("res://arenas/components/depth_directional_sprite.gd")

signal sync_changed(unit: Stage3KineticUnit, sync_val: float, max_val: float)
signal standby_entered(unit: Stage3KineticUnit)
signal unit_neutralized(unit: Stage3KineticUnit)
signal weapon_fired(unit: Stage3KineticUnit, weapon_id: String)

@export var unit_id: String = "nr07"
@export var display_name: String = "NR-07"
@export var team_id: int = 0
@export var role_type: String = "player" # "player", "rival_boss", "rival_drone"
@export var max_sync: float = 100.0
@export var base_speed: float = 240.0
@export var standby_duration: float = 5.0
@export var max_standby_before_neutralize: int = 2
@export var crouch_speed_factor: float = 0.68
@export var crawl_speed_factor: float = 0.40
@export var jump_velocity: float = 340.0
@export var gravity_strength: float = 920.0
@export var walk_bounds: Rect2 = Rect2(70.0, 315.0, 1460.0, 225.0)

var sync_level: float = 100.0
var is_in_standby: bool = false
var is_neutralized: bool = false
var standby_timer: float = 0.0
var _standby_count: int = 0
var power_throttle: float = 1.0
var carrying_virus_chip: bool = false
var active_weapon_id: String = "stun_blade"
var facing_dir: Vector2 = Vector2.RIGHT
var aim_dir: Vector2 = Vector2.RIGHT
var is_crouching: bool = false
var is_crawling: bool = false
var jump_height: float = 0.0
var weapon_configs: Dictionary = {}

var _jump_vel_z: float = 0.0

var _desired_move_dir: Vector2 = Vector2.ZERO
var _weapon_cooldowns: Dictionary = {}
var _slow_timer: float = 0.0
var _slow_factor: float = 1.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _slash_fx_timer: float = 0.0
var _slash_fx_weapon: String = ""
var _slash_fx_angle: float = 0.0
var _hit_flash_timer: float = 0.0
var _barrier_cooldown: float = 0.0
var _anim_time: float = 0.0

var _char_texture: Texture2D
var _katana_texture: Texture2D
var _chip_texture: Texture2D
var _anim_sprite: AnimatedSprite2D = null
var _depth_visual_root: Node2D
var _depth_scaler: Node2D
var _depth_move_dir: int = 0
var _attack_anim_timer: float = 0.0
var _base_sprite_scale: Vector2 = Vector2(0.32, 0.32)
var _base_sprite_pos: Vector2 = Vector2(0.0, -34.0)
var _wants_crouch: bool = false


class RubberProjectileNode:
	extends Node2D

	var owner_team: int = 0
	var vel: Vector2 = Vector2.ZERO
	var sync_drain: float = 14.0
	var knockback: float = 130.0
	var max_dist: float = 520.0
	var traveled: float = 0.0
	var accent_color: Color = Color("#00F0FF")

	func _process(delta: float) -> void:
		var step: Vector2 = vel * delta
		global_position += step
		traveled += step.length()
		if traveled >= max_dist:
			queue_free()
			return

		var space_tree: SceneTree = get_tree()
		if space_tree == null:
			return
		# فحص الاصطدام بالحواجز الضوئية القريبة
		for b: Node in space_tree.get_nodes_in_group("stage3_barriers"):
			if b is Node2D and is_instance_valid(b):
				if int(b.get("team_id")) != owner_team and global_position.distance_to((b as Node2D).global_position) <= 28.0:
					queue_free()
					return

		# فحص الاصطدام بوحدات الفريق المنافس
		for u_node: Node in space_tree.get_nodes_in_group("stage3_units"):
			if not (u_node is Stage3KineticUnit) or not is_instance_valid(u_node):
				continue
			var target_u: Stage3KineticUnit = u_node as Stage3KineticUnit
			if target_u.team_id == owner_team or target_u.is_neutralized or (target_u.is_in_standby and owner_team != 0):
				continue
			if global_position.distance_to(target_u.global_position) <= 26.0:
				var push_dir: Vector2 = vel.normalized()
				target_u.apply_sync_impact(sync_drain, push_dir * knockback)
				var bus: Node = get_node_or_null("/root/TelemetryBus")
				if bus != null:
					bus.emit_signal("world_feedback_requested", target_u.global_position + Vector2(0.0, -34.0), "💥 RUBBER HIT", accent_color, "gadget_pulse")
				queue_free()
				return

		queue_redraw()

	func _draw() -> void:
		var dir_norm: Vector2 = vel.normalized() if vel.length_squared() > 0.01 else Vector2.RIGHT
		draw_line(-dir_norm * 10.0, dir_norm * 6.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.55), 5.0, true)
		draw_circle(Vector2.ZERO, 4.5, accent_color)
		draw_circle(Vector2.ZERO, 2.2, Color.WHITE)


class StunGrenadeNode:
	extends Node2D

	var owner_team: int = 0
	var start_pos: Vector2 = Vector2.ZERO
	var target_pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var flight_duration: float = 0.52
	var blast_radius: float = 140.0
	var sync_drain: float = 32.0
	var knockback: float = 220.0
	var slow_factor: float = 0.48
	var slow_duration: float = 2.5
	var detonated: bool = false
	var blast_fx_timer: float = 0.0
	var grenade_tex: Texture2D
	var accent_color: Color = Color("#B388FF")

	func _process(delta: float) -> void:
		if not detonated:
			elapsed += delta
			var t: float = clampf(elapsed / maxf(flight_duration, 0.1), 0.0, 1.0)
			var ground_pos: Vector2 = start_pos.lerp(target_pos, t)
			var arc_height: float = sin(t * PI) * 58.0
			global_position = ground_pos + Vector2(0.0, -arc_height)
			if t >= 1.0:
				_detonate()
		else:
			blast_fx_timer -= delta
			if blast_fx_timer <= 0.0:
				queue_free()
				return
		queue_redraw()

	func _detonate() -> void:
		detonated = true
		global_position = target_pos
		blast_fx_timer = 0.36
		var tree: SceneTree = get_tree()
		if tree == null:
			return
		for u_node: Node in tree.get_nodes_in_group("stage3_units"):
			if not (u_node is Stage3KineticUnit) or not is_instance_valid(u_node):
				continue
			var target_u: Stage3KineticUnit = u_node as Stage3KineticUnit
			if target_u.team_id == owner_team or target_u.is_neutralized or (target_u.is_in_standby and owner_team != 0):
				continue
			var dist: float = target_pos.distance_to(target_u.global_position)
			if dist <= blast_radius:
				var push_dir: Vector2 = target_pos.direction_to(target_u.global_position)
				if push_dir.length_squared() < 0.001:
					push_dir = Vector2.RIGHT
				target_u.apply_sync_impact(sync_drain, push_dir * knockback, slow_factor, slow_duration)
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		if bus != null:
			bus.emit_signal("world_feedback_requested", target_pos + Vector2(0.0, -28.0), "💣 EMP STUN!", accent_color, "gadget_pulse")

	func _draw() -> void:
		if not detonated:
			draw_circle(Vector2.ZERO, 9.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.35))
			if grenade_tex != null:
				draw_texture_rect(grenade_tex, Rect2(Vector2(-10.0, -10.0), Vector2(20.0, 20.0)), false)
			else:
				draw_circle(Vector2.ZERO, 6.0, accent_color)
		else:
			var prog: float = 1.0 - clampf(blast_fx_timer / 0.36, 0.0, 1.0)
			var r: float = lerpf(16.0, blast_radius, prog)
			var alpha: float = (1.0 - prog) * 0.88
			draw_circle(Vector2.ZERO, r, Color(accent_color.r, accent_color.g, accent_color.b, alpha * 0.18))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(accent_color.r, accent_color.g, accent_color.b, alpha), 3.2, true)


class Barrier25DNode:
	extends StaticBody2D

	var team_id: int = 0
	var accent_color: Color = Color("#00F0FF")
	var duration: float = 4.5
	var _life: float = 4.5
	var _phase: float = 0.0

	func _ready() -> void:
		add_to_group("stage3_barriers")
		collision_layer = 1
		collision_mask = 0
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(18.0, 96.0)
		col.shape = rect
		add_child(col)
		_life = duration

	func _process(delta: float) -> void:
		_life -= delta
		_phase += delta * 6.0
		if _life <= 0.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade: float = clampf(_life / 0.6, 0.0, 1.0)
		draw_rect(Rect2(Vector2(-6.0, -48.0), Vector2(18.0, 96.0)), Color(0.0, 0.0, 0.0, 0.40 * fade), true)
		draw_rect(Rect2(Vector2(-9.0, -52.0), Vector2(18.0, 96.0)), Color(accent_color.r, accent_color.g, accent_color.b, 0.25 * fade), true)
		draw_rect(Rect2(Vector2(-9.0, -52.0), Vector2(18.0, 96.0)), Color(accent_color.r, accent_color.g, accent_color.b, 0.88 * fade), false, 2.2)
		var pulse_y: float = sin(_phase) * 40.0
		draw_line(Vector2(-7.0, pulse_y), Vector2(7.0, pulse_y), Color(1.0, 1.0, 1.0, 0.85 * fade), 2.0, true)


func _ready() -> void:
	add_to_group("stage3_units")
	collision_layer = 2
	collision_mask = 1
	sync_level = maxf(max_sync, 1.0)

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = 18.0
		col.shape = circle
		add_child(col)

	_depth_visual_root = Node2D.new()
	_depth_visual_root.name = "DepthVisualRoot"
	add_child(_depth_visual_root)
	_load_unit_textures()
	_setup_animated_sprite()
	_setup_depth_scaler()
	_update_25d_transform()
	queue_redraw()


func _setup_animated_sprite() -> void:
	var frames_path: String = ""
	var target_scale := Vector2(0.42, 0.42)
	var target_pos := Vector2(0.0, -34.0)
	if role_type == "player":
		frames_path = HERO_FRAMES_PATH
	elif role_type == "rival_boss":
		frames_path = SENTINEL_FRAMES_PATH
		target_scale = Vector2(0.45, 0.45)
		target_pos = Vector2(0.0, -36.0)
	if frames_path.is_empty() or not ResourceLoader.exists(frames_path):
		return
	var sf: SpriteFrames = load(frames_path) as SpriteFrames
	if sf == null:
		return
	_anim_sprite = DEPTH_DIRECTIONAL_SPRITE_SCRIPT.new() as AnimatedSprite2D
	_anim_sprite.name = "UnitAnimatedSprite"
	_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim_sprite.sprite_frames = sf
	_base_sprite_scale = target_scale
	_base_sprite_pos = target_pos
	_anim_sprite.scale = target_scale
	_anim_sprite.position = target_pos
	_depth_visual_root.add_child(_anim_sprite)
	_update_unit_animation()


func _setup_depth_scaler() -> void:
	_depth_scaler = DEPTH_SCALER_SCRIPT.new() as Node2D
	_depth_scaler.name = "DepthScaler"
	_depth_scaler.set("target", _depth_visual_root)
	_depth_scaler.set("collision_body", self)
	_depth_scaler.set("min_scale", 0.68)
	_depth_scaler.set("max_scale", 1.06)
	_depth_scaler.set("far_y_offset", 0.0)
	var depth_t: float = clampf(
		(global_position.y - walk_bounds.position.y) / maxf(walk_bounds.size.y, 1.0),
		0.0,
		1.0
	)
	var depth_stages: int = int(_depth_scaler.get("stages"))
	_depth_scaler.set("stage", roundi(depth_t * float(depth_stages - 1)))
	add_child(_depth_scaler)
	if _anim_sprite != null and _anim_sprite.has_method("bind_scaler"):
		_anim_sprite.call("bind_scaler", _depth_scaler)
	_depth_scaler.connect("depth_move_started", _on_depth_move_started)
	_depth_scaler.connect("depth_move_finished", _on_depth_move_finished)


func _on_depth_move_started(dir: int) -> void:
	_depth_move_dir = dir


func _on_depth_move_finished() -> void:
	_depth_move_dir = 0


func _load_unit_textures() -> void:
	match role_type:
		"player":
			_char_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.CHAR_PLAYER_FULL)
		"rival_boss":
			_char_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.CHAR_RIVAL_FULL)
		_:
			_char_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_DRONE)
	_katana_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_PLASMA_KATANA)
	_chip_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_NEURAL_CHIP)


func apply_config(cfg: Dictionary, all_weapons: Dictionary) -> void:
	display_name = str(cfg.get("name", display_name))
	max_sync = maxf(float(cfg.get("max_sync", max_sync)), 1.0)
	base_speed = maxf(float(cfg.get("base_speed", base_speed)), 40.0)
	standby_duration = maxf(float(cfg.get("standby_seconds", standby_duration)), 1.0)
	sync_level = max_sync
	weapon_configs = all_weapons.duplicate(true)
	emit_signal("sync_changed", self, sync_level, max_sync)
	queue_redraw()


func set_desired_movement(dir_vec: Vector2) -> void:
	_desired_move_dir = dir_vec.limit_length(1.0)
	if _desired_move_dir.length_squared() > 0.04 and aim_dir.length_squared() <= 0.001:
		facing_dir = _desired_move_dir.normalized()


func set_aim_direction(dir: Vector2) -> void:
	if dir.length_squared() > 0.0001:
		aim_dir = dir.normalized()
		facing_dir = aim_dir
		queue_redraw()


func set_crouching(active: bool) -> void:
	_wants_crouch = active
	_refresh_stance()


func set_crawling(active: bool) -> void:
	var new_crawl: bool = active and not is_in_standby
	if is_crawling == new_crawl:
		return
	is_crawling = new_crawl
	_refresh_stance()


func _refresh_stance() -> void:
	var next_crouch: bool = (_wants_crouch or is_crawling) and not is_in_standby
	is_crouching = next_crouch
	_sync_stance_hitbox()
	_update_unit_animation()
	queue_redraw()


func _sync_stance_hitbox() -> void:
	var col_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col_node != null and col_node.shape is CircleShape2D:
		(col_node.shape as CircleShape2D).radius = 8.0 if is_crawling else (12.0 if is_crouching else 18.0)


func cycle_next_weapon() -> String:
	var cycle_order: Array[String] = ["rapid_pulse_rifle", "kinetic_laser", "stun_blade", "stun_grenade"]
	var idx: int = cycle_order.find(active_weapon_id)
	var next_id: String = cycle_order[(idx + 1) % cycle_order.size()]
	select_weapon(next_id)
	return next_id


func set_throttle(new_throttle: float) -> void:
	power_throttle = clampf(new_throttle, 0.5, 2.0)


func select_weapon(weapon_id: String) -> void:
	if weapon_configs.has(weapon_id) or weapon_id in ["rubber_rounds", "rapid_pulse_rifle", "kinetic_laser", "stun_blade", "stun_dagger", "stun_grenade"]:
		active_weapon_id = weapon_id
		queue_redraw()


func trigger_jump() -> bool:
	if is_in_standby or is_neutralized or jump_height > 0.5:
		return false
	_jump_vel_z = jump_velocity
	return true


func _physics_process(delta: float) -> void:
	_anim_time += delta
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(_attack_anim_timer - delta, 0.0)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)
	if _slash_fx_timer > 0.0:
		_slash_fx_timer = maxf(_slash_fx_timer - delta, 0.0)
	if _barrier_cooldown > 0.0:
		_barrier_cooldown = maxf(_barrier_cooldown - delta, 0.0)
	if _slow_timer > 0.0:
		_slow_timer = maxf(_slow_timer - delta, 0.0)
		if _slow_timer <= 0.0:
			_slow_factor = 1.0

	for w_key: Variant in _weapon_cooldowns.keys():
		var cd_val: float = maxf(float(_weapon_cooldowns[w_key]) - delta, 0.0)
		_weapon_cooldowns[w_key] = cd_val

	if is_in_standby:
		velocity = Vector2.ZERO
		_knockback_vel = Vector2.ZERO
		if is_neutralized:
			_update_25d_transform()
			_update_unit_animation()
			queue_redraw()
			return
		standby_timer -= delta
		if standby_timer <= 0.0:
			is_in_standby = false
			standby_timer = 0.0
			sync_level = max_sync
			emit_signal("sync_changed", self, sync_level, max_sync)
			var bus: Node = get_node_or_null("/root/TelemetryBus")
			if bus != null:
				bus.emit_signal("unit_standby_toggled", unit_id, false)
				bus.emit_signal("world_feedback_requested", global_position + Vector2(0.0, -34.0), "✅ ONLINE", _get_team_color(), "recharge_tick")
		_update_25d_transform()
		_update_unit_animation()
		queue_redraw()
		return

	# تحديث القفز الرأسي (Jump Arc)
	if jump_height > 0.0 or _jump_vel_z > 0.0:
		jump_height += _jump_vel_z * delta
		_jump_vel_z -= gravity_strength * delta
		if jump_height <= 0.0:
			jump_height = 0.0
			_jump_vel_z = 0.0

	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 680.0 * delta)
	var stance_factor: float = crawl_speed_factor if is_crawling else (crouch_speed_factor if is_crouching else 1.0)
	var air_factor: float = 1.20 if jump_height > 0.5 else 1.0
	var eff_speed: float = base_speed * power_throttle * _slow_factor * stance_factor * air_factor
	var desired_vel: Vector2 = _desired_move_dir * eff_speed + _knockback_vel
	velocity = velocity.move_toward(desired_vel, 1450.0 * delta)
	move_and_slide()

	global_position.x = clampf(global_position.x, walk_bounds.position.x, walk_bounds.end.x)
	global_position.y = clampf(global_position.y, walk_bounds.position.y, walk_bounds.end.y)
	_update_25d_transform()
	_update_unit_animation()
	queue_redraw()


func _update_unit_animation() -> void:
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var tint: Color = Color(1.0, 0.55, 0.55, 0.95) if _hit_flash_timer > 0.0 else Color.WHITE
	if is_neutralized:
		tint = Color(0.32, 0.45, 0.54, 0.55)
	elif is_in_standby:
		tint = Color(0.55, 0.58, 0.65, 0.55)
	elif _slow_timer > 0.0:
		tint = Color(0.75, 0.62, 1.0, 0.95)
	_anim_sprite.modulate = tint

	if is_in_standby:
		if _anim_sprite.is_playing():
			_anim_sprite.pause()
		return

	if is_crawling:
		_anim_sprite.scale = Vector2(_base_sprite_scale.x, _base_sprite_scale.y * 0.48)
		var crawl_bob: float = sin(_anim_time * 12.0) * 1.8 if velocity.length() > 14.0 else 0.0
		_anim_sprite.position = _base_sprite_pos + Vector2(0.0, 16.0 + crawl_bob - jump_height)
		_anim_sprite.speed_scale = 0.58 if velocity.length() > 14.0 else 1.0
	elif is_crouching:
		_anim_sprite.scale = Vector2(_base_sprite_scale.x, _base_sprite_scale.y * 0.68)
		_anim_sprite.position = _base_sprite_pos + Vector2(0.0, 10.0 - jump_height)
		_anim_sprite.speed_scale = 0.78
	else:
		_anim_sprite.scale = _base_sprite_scale
		_anim_sprite.position = _base_sprite_pos + Vector2(0.0, -jump_height)
		_anim_sprite.speed_scale = 1.0

	var sf: SpriteFrames = _anim_sprite.sprite_frames
	var target: StringName = &"idle"
	var moving_depth_anim: bool = false

	if _attack_anim_timer > 0.0 and sf.has_animation(&"strike"):
		target = &"strike"
	elif (jump_height > 2.0 or _knockback_vel.length() > 65.0) and sf.has_animation(&"jump"):
		target = &"jump"
	elif _depth_move_dir > 0 or (velocity.y > 18.0 and absf(velocity.y) > absf(velocity.x) * 1.15):
		if sf.has_animation(&"front"):
			target = &"front"
			moving_depth_anim = true
		elif sf.has_animation(&"walk"):
			target = &"walk"
	elif _depth_move_dir < 0 or (velocity.y < -18.0 and absf(velocity.y) > absf(velocity.x) * 1.15):
		if sf.has_animation(&"back"):
			target = &"back"
			moving_depth_anim = true
		elif sf.has_animation(&"walk"):
			target = &"walk"
	elif velocity.length() > 18.0:
		if sf.has_animation(&"side"):
			target = &"side"
		elif sf.has_animation(&"walk"):
			target = &"walk"

	if moving_depth_anim:
		_anim_sprite.flip_h = false
	elif _anim_sprite.has_method("face"):
		_anim_sprite.call("face", facing_dir.x)
	else:
		_anim_sprite.flip_h = facing_dir.x < 0.0

	if _anim_sprite.animation != target or not _anim_sprite.is_playing():
		_anim_sprite.play(target)


func _update_25d_transform() -> void:
	var depth_t: float = clampf(
		(global_position.y - walk_bounds.position.y) / maxf(walk_bounds.size.y, 1.0),
		0.0,
		1.0
	)
	scale = Vector2.ONE
	if _depth_scaler != null:
		_update_depth_scaler_stage(_depth_scaler, depth_t)
	z_index = int(global_position.y)


func _update_depth_scaler_stage(depth_scaler: Node2D, depth_t: float) -> void:
	var depth_stages: int = int(depth_scaler.get("stages"))
	var current_stage: int = int(depth_scaler.get("stage"))
	var target_stage: int = roundi(depth_t * float(depth_stages - 1))
	while current_stage < target_stage:
		depth_scaler.call("go_nearer")
		current_stage += 1
	while current_stage > target_stage:
		depth_scaler.call("go_farther")
		current_stage -= 1


func use_weapon(weapon_id: String, shot_aim_dir: Vector2) -> bool:
	if is_in_standby or is_neutralized:
		return false
	if float(_weapon_cooldowns.get(weapon_id, 0.0)) > 0.0:
		return false

	var cfg: Dictionary = weapon_configs.get(weapon_id, {}) as Dictionary
	var cd: float = float(cfg.get("cooldown", 0.5))
	var sync_drain: float = float(cfg.get("sync_drain", 15.0))
	var w_range: float = float(cfg.get("range", 120.0))
	var knockback: float = float(cfg.get("knockback", 150.0))
	var slow_factor: float = float(cfg.get("slow_factor", 1.0))
	var slow_duration: float = float(cfg.get("slow_duration", 0.0))

	var dir: Vector2 = shot_aim_dir.normalized() if shot_aim_dir.length_squared() > 0.001 else facing_dir
	facing_dir = dir
	aim_dir = dir
	active_weapon_id = weapon_id
	_weapon_cooldowns[weapon_id] = cd
	_attack_anim_timer = 0.14 if weapon_id == "rapid_pulse_rifle" else 0.25

	var world_parent: Node = get_parent()
	match weapon_id:
		"rubber_rounds", "rapid_pulse_rifle":
			if world_parent != null:
				var proj := RubberProjectileNode.new()
				proj.owner_team = team_id
				proj.global_position = global_position + dir * 20.0 + Vector2(0.0, -18.0)
				proj.vel = dir * float(cfg.get("speed", 880.0 if weapon_id == "rapid_pulse_rifle" else 760.0))
				proj.sync_drain = sync_drain
				proj.knockback = knockback
				proj.max_dist = w_range
				proj.accent_color = Color("#00FFA3") if weapon_id == "rapid_pulse_rifle" else _get_team_color()
				world_parent.add_child(proj)
		"kinetic_laser":
			_fire_stage3_laser_beam(world_parent, dir, w_range, sync_drain, knockback, slow_factor, slow_duration)
		"stun_blade", "stun_dagger":
			_slash_fx_weapon = weapon_id
			_slash_fx_angle = dir.angle()
			_slash_fx_timer = 0.22
			var tree: SceneTree = get_tree()
			if tree != null:
				for u_node: Node in tree.get_nodes_in_group("stage3_units"):
					if not (u_node is Stage3KineticUnit) or not is_instance_valid(u_node):
						continue
					var enemy: Stage3KineticUnit = u_node as Stage3KineticUnit
					if enemy.team_id == team_id or enemy.is_neutralized or (enemy.is_in_standby and team_id != 0):
						continue
					var offset_vec: Vector2 = enemy.global_position - global_position
					if offset_vec.length() <= w_range:
						var dot_val: float = offset_vec.normalized().dot(dir) if offset_vec.length_squared() > 1.0 else 1.0
						if dot_val >= 0.15:
							var tag: String = "⚔️ STUN SLASH" if weapon_id == "stun_blade" else "🗡️ DAGGER STUN"
							enemy.apply_sync_impact(sync_drain, dir * knockback, slow_factor, slow_duration)
							var bus_m: Node = get_node_or_null("/root/TelemetryBus")
							if bus_m != null:
								bus_m.emit_signal("world_feedback_requested", enemy.global_position + Vector2(0.0, -34.0), tag, _get_team_color(), "gadget_pulse")
		"stun_grenade":
			if world_parent != null:
				var gren := StunGrenadeNode.new()
				gren.owner_team = team_id
				gren.start_pos = global_position + Vector2(0.0, -16.0)
				var raw_target: Vector2 = global_position + dir * minf(w_range, 280.0)
				gren.target_pos = Vector2(
					clampf(raw_target.x, walk_bounds.position.x, walk_bounds.end.x),
					clampf(raw_target.y, walk_bounds.position.y, walk_bounds.end.y)
				)
				gren.blast_radius = float(cfg.get("blast_radius", 140.0))
				gren.sync_drain = sync_drain
				gren.knockback = knockback
				gren.slow_factor = slow_factor
				gren.slow_duration = slow_duration
				gren.accent_color = Color("#B388FF") if team_id == 0 else Color("#FF8A50")
				gren.grenade_tex = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_EMP_GRENADE)
				world_parent.add_child(gren)

	emit_signal("weapon_fired", self, weapon_id)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("gadget_activated", unit_id, weapon_id)
	queue_redraw()
	return true


func _fire_stage3_laser_beam(
	world_parent: Node,
	dir: Vector2,
	w_range: float,
	sync_drain: float,
	knockback: float,
	slow_factor: float,
	slow_duration: float
) -> void:
	var muzzle_pos: Vector2 = global_position + dir * 20.0 + Vector2(0.0, -24.0)
	var end_pos: Vector2 = muzzle_pos + dir * maxf(w_range, 160.0)
	var best_t: float = maxf(w_range, 160.0)
	var hit_unit: Stage3KineticUnit = null

	var tree: SceneTree = get_tree()
	if tree != null:
		for b: Node in tree.get_nodes_in_group("stage3_barriers"):
			if not (b is Node2D) or not is_instance_valid(b):
				continue
			if int(b.get("team_id")) == team_id:
				continue
			var b_pos: Vector2 = (b as Node2D).global_position
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(b_pos, muzzle_pos, end_pos)
			if closest.distance_to(b_pos) <= 28.0:
				var d_b: float = muzzle_pos.distance_to(closest)
				if d_b < best_t:
					best_t = d_b

		for u_node: Node in tree.get_nodes_in_group("stage3_units"):
			if not (u_node is Stage3KineticUnit) or not is_instance_valid(u_node):
				continue
			var target_u: Stage3KineticUnit = u_node as Stage3KineticUnit
			if target_u.team_id == team_id or target_u.is_neutralized or (target_u.is_in_standby and team_id != 0):
				continue
			var u_center: Vector2 = target_u.global_position + Vector2(0.0, -20.0)
			var seg_end: Vector2 = muzzle_pos + dir * best_t
			var closest_u: Vector2 = Geometry2D.get_closest_point_to_segment(u_center, muzzle_pos, seg_end)
			if closest_u.distance_to(u_center) <= 28.0:
				var d_u: float = muzzle_pos.distance_to(closest_u)
				if d_u < best_t:
					best_t = d_u
					hit_unit = target_u

	end_pos = muzzle_pos + dir * best_t
	if hit_unit != null:
		hit_unit.apply_sync_impact(sync_drain, dir * knockback, slow_factor, slow_duration)
		var bus_l: Node = get_node_or_null("/root/TelemetryBus")
		if bus_l != null:
			bus_l.emit_signal("world_feedback_requested", hit_unit.global_position + Vector2(0.0, -34.0), "⚡ LASER HIT", Color("#38BDF8"), "gadget_pulse")

	if world_parent != null:
		var beam: LASER_FX_SCRIPT = LASER_FX_SCRIPT.new() as LASER_FX_SCRIPT
		beam.global_position = Vector2.ZERO
		beam.start_pos = muzzle_pos
		beam.end_pos = end_pos
		beam.beam_color = Color("#38BDF8") if team_id == 0 else Color("#F59E0B")
		world_parent.add_child(beam)


func deploy_light_barrier() -> bool:
	if is_in_standby or _barrier_cooldown > 0.0:
		return false
	var world_parent: Node = get_parent()
	if world_parent == null:
		return false
	_barrier_cooldown = 4.5
	var barrier := Barrier25DNode.new()
	barrier.team_id = team_id
	barrier.accent_color = _get_team_color()
	var offset_dir: Vector2 = facing_dir if facing_dir.length_squared() > 0.01 else Vector2.RIGHT
	barrier.position = Vector2(
		clampf(global_position.x + offset_dir.x * 46.0, walk_bounds.position.x, walk_bounds.end.x),
		clampf(global_position.y, walk_bounds.position.y, walk_bounds.end.y)
	)
	barrier.add_collision_exception_with(self)
	world_parent.add_child(barrier)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("world_feedback_requested", barrier.position + Vector2(0.0, -34.0), "🛡️ LIGHT BARRIER", _get_team_color(), "gadget_pulse")
	return true


func apply_sync_impact(amount: float, push_vec: Vector2, slow_factor: float = 1.0, slow_duration: float = 0.0) -> void:
	if is_neutralized or amount <= 0.0:
		return
	if is_in_standby:
		if role_type != "player":
			neutralize_permanently()
		return
	sync_level = clampf(sync_level - amount, 0.0, max_sync)
	_knockback_vel += push_vec
	_hit_flash_timer = 0.16
	if slow_duration > 0.0 and slow_factor < 1.0:
		_slow_factor = clampf(slow_factor, 0.25, 1.0)
		_slow_timer = maxf(_slow_timer, slow_duration)

	emit_signal("sync_changed", self, sync_level, max_sync)
	if sync_level <= 0.0:
		_standby_count += 1
		is_in_standby = true
		standby_timer = standby_duration
		emit_signal("standby_entered", self)
		if role_type != "player" and _standby_count >= max_standby_before_neutralize:
			neutralize_permanently()
			return
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		if bus != null:
			bus.emit_signal("unit_standby_toggled", unit_id, true)
			bus.emit_signal("world_feedback_requested", global_position + Vector2(0.0, -38.0), "⚠️ STANDBY (5s)", Color("#FF5252"), "standby_alert")
	queue_redraw()


func neutralize_permanently() -> void:
	if is_neutralized or role_type == "player":
		return
	var was_standby: bool = is_in_standby
	is_neutralized = true
	is_in_standby = true
	sync_level = 0.0
	standby_timer = 0.0
	_desired_move_dir = Vector2.ZERO
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	if _depth_scaler != null:
		_depth_scaler.set("collision_body", null)
	collision_layer = 0
	collision_mask = 0
	emit_signal("sync_changed", self, 0.0, max_sync)
	if not was_standby:
		emit_signal("standby_entered", self)
	emit_signal("unit_neutralized", self)
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("unit_standby_toggled", unit_id, true)
		bus.emit_signal("world_feedback_requested", global_position + Vector2(0.0, -42.0), "🔒 NEUTRALIZED ✓", Color("#00FFA3"), "stage_complete")
	_update_unit_animation()
	queue_redraw()


func _get_team_color() -> Color:
	return Color("#14B8A6") if team_id == 0 else Color("#F59E0B")


func _draw() -> void:
	var team_col: Color = _get_team_color()
	var hover_y: float = -3.0 * sin(_anim_time * 3.4) if role_type == "rival_drone" else 0.0
	var depth_draw_scale: Vector2 = _depth_visual_root.scale if _depth_visual_root != null else Vector2.ONE
	var depth_draw_offset: Vector2 = Vector2(0.0, _depth_visual_root.position.y) if _depth_visual_root != null else Vector2.ZERO

	# ظل 2.5D أرضي أسفل الشخصية
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 24.0, Color(0.0, 0.0, 0.0, 0.56))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# هالة الفريق الأرضية
	draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.0, 0.48))
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color(team_col.r, team_col.g, team_col.b, 0.72 if not is_in_standby else 0.28), 2.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	draw_set_transform(depth_draw_offset, 0.0, depth_draw_scale)

	# رسم مجسم الشخصية أو الدرون من أصول CyberForge
	var tint: Color = Color(1.0, 0.55, 0.55, 0.95) if _hit_flash_timer > 0.0 else Color.WHITE
	if is_neutralized:
		tint = Color(0.32, 0.45, 0.54, 0.55)
	elif is_in_standby:
		tint = Color(0.55, 0.58, 0.65, 0.55)
	elif _slow_timer > 0.0:
		tint = Color(0.75, 0.62, 1.0, 0.95)
	if _depth_visual_root != null:
		tint *= _depth_visual_root.self_modulate

	if _anim_sprite == null:
		if _char_texture != null:
			var flip_x: float = -1.0 if facing_dir.x < 0.0 else 1.0
			var draw_w: float = 52.0 if role_type != "rival_drone" else 44.0
			var draw_h: float = 68.0 if role_type != "rival_drone" else 44.0
			var top_y: float = -draw_h + 6.0 + hover_y
			draw_set_transform(depth_draw_offset, 0.0, Vector2(flip_x * depth_draw_scale.x, depth_draw_scale.y))
			draw_texture_rect(_char_texture, Rect2(Vector2(-draw_w * 0.5, top_y), Vector2(draw_w, draw_h)), false, tint)
			if _katana_texture != null and role_type != "rival_drone" and (active_weapon_id == "stun_blade" or _slash_fx_weapon == "stun_blade"):
				draw_texture_rect(_katana_texture, Rect2(Vector2(6.0, top_y + 20.0), Vector2(34.0, 34.0)), false, tint)
			draw_set_transform(depth_draw_offset, 0.0, depth_draw_scale)
		else:
			draw_circle(Vector2(0.0, -24.0 + hover_y), 18.0, team_col)

	# تأثير الضربة بالسيف أو الخنجر
	if _slash_fx_timer > 0.0:
		var fx_alpha: float = clampf(_slash_fx_timer / 0.22, 0.0, 1.0)
		var arc_r: float = 48.0 if _slash_fx_weapon == "stun_blade" else 34.0
		var span: float = 1.05 if _slash_fx_weapon == "stun_blade" else 0.55
		draw_arc(Vector2(0.0, -24.0), arc_r, _slash_fx_angle - span, _slash_fx_angle + span, 20, Color(team_col.r, team_col.g, team_col.b, fx_alpha), 5.0, true)
		draw_arc(Vector2(0.0, -24.0), arc_r - 4.0, _slash_fx_angle - span * 0.85, _slash_fx_angle + span * 0.85, 20, Color(1.0, 1.0, 1.0, fx_alpha), 2.2, true)

	# مؤشر توجيه السلاح للاعب على الساحة (يرسم فوق الأرضية وحسب زاوية aim_dir)
	if role_type == "player" and not is_in_standby:
		var sight_origin := Vector2(0.0, -10.0 if is_crawling else (-16.0 if is_crouching else -24.0))
		var sight_dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else facing_dir
		var sight_end: Vector2 = sight_origin + sight_dir * 38.0
		draw_line(sight_origin, sight_end, Color(0.0, 0.94, 1.0, 0.55), 1.6, true)
		draw_circle(sight_end, 2.8, Color(0.0, 1.0, 0.64, 0.85))

	# شريحة الفيروس المضيئة فوق الرأس عند حملها
	if carrying_virus_chip and _chip_texture != null:
		draw_texture_rect(_chip_texture, Rect2(Vector2(-12.0, -96.0 + hover_y), Vector2(24.0, 24.0)), false, Color.WHITE)
		draw_arc(Vector2(0.0, -84.0 + hover_y), 15.0, 0.0, TAU, 20, Color("#38BDF8"), 1.8, true)

	# شريط التزامن sync_level أعلى الوحدة (أو عداد الإغماء STANDBY 5s)
	var bar_y: float = -72.0 if role_type != "rival_drone" else -54.0
	if carrying_virus_chip:
		bar_y -= 26.0
	draw_rect(Rect2(Vector2(-24.0, bar_y), Vector2(48.0, 6.0)), Color(0.04, 0.06, 0.12, 0.90), true)
	if is_neutralized:
		draw_rect(Rect2(Vector2(-23.0, bar_y + 1.0), Vector2(46.0, 4.0)), Color("#00FFA3"), true)
		var font_n: Font = ThemeDB.fallback_font
		if font_n != null:
			draw_string(font_n, Vector2(-46.0, bar_y - 4.0), "🔒 NEUTRALIZED", HORIZONTAL_ALIGNMENT_CENTER, 92.0, 10, Color("#00FFA3"))
	elif is_in_standby:
		var recov: float = 1.0 - clampf(standby_timer / maxf(standby_duration, 0.1), 0.0, 1.0)
		draw_rect(Rect2(Vector2(-23.0, bar_y + 1.0), Vector2(46.0 * recov, 4.0)), Color("#FFD740"), true)
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(-34.0, bar_y - 4.0), "STANDBY %.1fs" % standby_timer, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 10, Color("#FF5252"))
	else:
		var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
		draw_rect(Rect2(Vector2(-23.0, bar_y + 1.0), Vector2(46.0 * ratio, 4.0)), team_col, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
