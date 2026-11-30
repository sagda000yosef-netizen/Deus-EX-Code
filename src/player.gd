class_name SideViewPlayer
extends CharacterBody2D

## وحدة اللاعب الجانبية 2D (KineticUnit) بنظام السايبر-أولمبياد السلمي.
## تدعم AnimatedSprite2D (idle/walk/jump/strike) وترسانة أسلحة قائمة على WeaponData (عصا النبضة، البندقية السريعة، الليزر).

signal sync_changed(current: float, max_val: float)
signal standby_toggled(active: bool, remaining: float)
signal pulse_fired(facing_dir: int)
signal weapon_changed(weapon_id: String, display_name_ar: String, slot_index: int)
signal stance_changed(stance: String)
signal jumped()
signal impact_landed(world_pos: Vector2, weapon_id: String)

const DEFAULT_WEAPON_PATHS: Array[String] = [
	"res://data/weapons/weapon_kinetic_baton.tres",
	"res://data/weapons/weapon_rapid_rifle.tres",
	"res://data/weapons/weapon_laser_beam.tres",
]
const WEAPON_DATA_SCRIPT := preload("res://src/weapon_data.gd")
const PULSE_BOLT_SCRIPT := preload("res://src/weapons/pulse_bolt_2d.gd")
const LASER_FX_SCRIPT := preload("res://src/weapons/laser_beam_fx_2d.gd")
const GROUND_SHADOW_SCRIPT := preload("res://arenas/components/ground_shadow_2d.gd")
const DEPTH_SCALER_SCRIPT := preload("res://arenas/components/depth_scaler.gd")

@export var move_speed: float = 340.0
@export var jump_velocity: float = -560.0
@export var gravity: float = 1300.0
@export var max_sync: float = 100.0
@export var standby_duration: float = 5.0
@export var pulse_sync_drain: float = 35.0
@export var pulse_cooldown: float = 0.35
@export var pulse_knockback: float = 240.0
@export_range(0, 3, 1) var initial_depth_stage: int = 3
@export var crouch_speed_factor: float = 0.65
@export var crawl_speed_factor: float = 0.38
@export var crouch_collision_height: float = 54.0
@export var crawl_collision_height: float = 34.0
@export var weapons: Array[WEAPON_DATA_SCRIPT] = []

var sync_level: float = 100.0
var is_in_standby: bool = false
var active_weapon_index: int = 0
var aim_dir: Vector2 = Vector2.RIGHT
var is_crouching: bool = false
var is_crawling: bool = false

var _standby_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _pulse_fx_timer: float = 0.0
var _strike_anim_timer: float = 0.0
var _facing: int = 1
var _prev_jump_down: bool = false
var _fire_held: bool = false
var _depth_scaler: DepthScaler = null
var _depth_move_dir: int = 0
var _mouse_aim_active: bool = false
var _forced_crouch: bool = false
var _forced_crawl: bool = false
var _stance: String = "stand"
var _crawl_bob_time: float = 0.0
var _base_visual_scale: Vector2 = Vector2.ONE
var _base_visual_pos: Vector2 = Vector2.ZERO
var _base_capsule_height: float = 88.0
var _base_col_pos_y: float = 0.0

@onready var _visual: Node2D = get_node_or_null("Visual") as Node2D
@onready var _weapon_visual: Sprite2D = get_node_or_null("WeaponVisual") as Sprite2D
@onready var _attack_area: Area2D = get_node_or_null("AttackArea") as Area2D
@onready var _collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D


func _ready() -> void:
	add_to_group("player")
	sync_level = max_sync
	if _visual != null:
		_base_visual_scale = _visual.scale
		_base_visual_pos = _visual.position
	if _collision_shape != null:
		_base_col_pos_y = _collision_shape.position.y
		if _collision_shape.shape is CapsuleShape2D:
			_base_capsule_height = (_collision_shape.shape as CapsuleShape2D).height
	_add_ground_shadow()
	_setup_depth_scaler()
	_ensure_default_weapons()
	sync_changed.emit(sync_level, max_sync)
	_update_facing_visuals()
	select_weapon_slot(0)
	_update_animation_state()


func _add_ground_shadow() -> void:
	var shadow: Node2D = GROUND_SHADOW_SCRIPT.new() as Node2D
	shadow.name = "GroundShadow"
	shadow.position = Vector2(0.0, 43.0)
	shadow.set("radius", 23.0)
	shadow.set("opacity", 0.42)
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
	_depth_scaler.stage_changed.connect(_on_depth_stage_changed)
	_sync_attack_area_mask()


func _sync_attack_area_mask() -> void:
	if _attack_area != null:
		_attack_area.collision_mask = collision_mask


func get_depth_scaler() -> DepthScaler:
	return _depth_scaler


func step_depth_farther() -> void:
	if _depth_scaler != null:
		_depth_scaler.go_farther()


func step_depth_nearer() -> void:
	if _depth_scaler != null:
		_depth_scaler.go_nearer()


func _on_depth_move_started(dir: int) -> void:
	_depth_move_dir = dir
	_update_facing_visuals()
	_update_animation_state()


func _on_depth_move_finished() -> void:
	_depth_move_dir = 0
	_apply_stance_visual(0.0)
	_update_facing_visuals()
	_update_animation_state()


func _on_depth_stage_changed(_s: int) -> void:
	_sync_attack_area_mask()


func set_aim_direction(dir: Vector2) -> void:
	if dir.length_squared() <= 0.0001:
		return
	aim_dir = dir.normalized()
	if absf(aim_dir.x) > 0.15:
		_facing = 1 if aim_dir.x > 0.0 else -1
	_update_facing_visuals()
	queue_redraw()


func get_aim_direction() -> Vector2:
	return aim_dir


func set_crouching(active: bool) -> void:
	_forced_crouch = active
	_update_stance_state(absf(velocity.x) > 5.0, 0.0)


func set_crawling(active: bool) -> void:
	_forced_crawl = active
	_update_stance_state(absf(velocity.x) > 5.0, 0.0)


func get_stance() -> String:
	return _stance


func try_neutralize_nearby_enemies(radius: float = 115.0) -> int:
	var tree: SceneTree = get_tree()
	var root_search: Node = tree.current_scene if (tree != null and tree.current_scene != null) else get_parent()
	if root_search == null:
		return 0
	var count: int = 0
	var stack: Array[Node] = [root_search]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is TrainingDummyUnit:
			var dummy: TrainingDummyUnit = cur as TrainingDummyUnit
			if not dummy.is_neutralized and dummy.global_position.distance_to(global_position) <= radius:
				dummy.neutralize_permanently()
				count += 1
		for ch: Node in cur.get_children():
			stack.append(ch)
	return count


func _get_weapon_pivot_local_pos() -> Vector2:
	return Vector2(0.0, 20.0 if is_crawling else (10.0 if is_crouching else -8.0))


func _get_weapon_pivot_global_pos() -> Vector2:
	return global_position + _get_weapon_pivot_local_pos()


func _update_stance_state(_moving_horiz: bool, delta: float) -> void:
	var wants_crawl: bool = _forced_crawl or Input.is_key_pressed(KEY_CTRL)
	var wants_crouch: bool = _forced_crouch or Input.is_key_pressed(KEY_SHIFT)
	var on_ground_or_forced: bool = is_on_floor() or _forced_crouch or _forced_crawl
	is_crawling = wants_crawl and not is_in_standby and on_ground_or_forced
	is_crouching = (wants_crouch or wants_crawl) and not is_in_standby and on_ground_or_forced
	var new_stance: String = "crawl" if is_crawling else ("crouch" if is_crouching else "stand")
	_apply_stance_physics()
	_apply_stance_visual(delta)
	if new_stance != _stance:
		_stance = new_stance
		stance_changed.emit(_stance)
		_update_facing_visuals()
		queue_redraw()


func _apply_stance_physics() -> void:
	if _collision_shape == null:
		return
	var target_h: float = crawl_collision_height if is_crawling else (crouch_collision_height if is_crouching else _base_capsule_height)
	if _collision_shape.shape is CapsuleShape2D:
		(_collision_shape.shape as CapsuleShape2D).height = target_h
	_collision_shape.position.y = _base_col_pos_y + (_base_capsule_height - target_h) * 0.5


func _apply_stance_visual(delta: float) -> void:
	if _visual == null:
		return
	if is_crawling and absf(velocity.x) > 10.0:
		_crawl_bob_time += delta
	else:
		_crawl_bob_time = 0.0
	if _depth_scaler != null and _depth_scaler._tween != null and _depth_scaler._tween.is_running():
		return
	var d_scale: float = _depth_scaler.scale_for_stage(_depth_scaler.stage) if _depth_scaler != null else 1.0
	var d_y: float = _depth_scaler.y_for_stage(_depth_scaler.stage) if _depth_scaler != null else _base_visual_pos.y
	var squash_y: float = 0.46 if is_crawling else (0.68 if is_crouching else 1.0)
	var crawl_bob: float = sin(_crawl_bob_time * 12.0) * 2.5 if (is_crawling and absf(velocity.x) > 10.0) else 0.0
	var crouch_y_shift: float = 24.0 if is_crawling else (14.0 if is_crouching else 0.0)
	_visual.scale = Vector2(_base_visual_scale.x * d_scale, _base_visual_scale.y * d_scale * squash_y)
	_visual.position.y = d_y + crouch_y_shift + crawl_bob


func _ensure_default_weapons() -> void:
	if not weapons.is_empty():
		return
	for w_path: String in DEFAULT_WEAPON_PATHS:
		if ResourceLoader.exists(w_path):
			var res: WEAPON_DATA_SCRIPT = load(w_path) as WEAPON_DATA_SCRIPT
			if res != null:
				weapons.append(res)


func get_active_weapon() -> WEAPON_DATA_SCRIPT:
	if active_weapon_index >= 0 and active_weapon_index < weapons.size():
		return weapons[active_weapon_index]
	return null


func select_weapon_slot(slot_index: int) -> void:
	if weapons.is_empty():
		return
	var clamped: int = clampi(slot_index, 0, weapons.size() - 1)
	active_weapon_index = clamped
	var active_w: WEAPON_DATA_SCRIPT = weapons[clamped]
	_refresh_weapon_visual(active_w)
	weapon_changed.emit(active_w.weapon_id, active_w.display_name_ar, clamped)


func _refresh_weapon_visual(w: WEAPON_DATA_SCRIPT) -> void:
	if _weapon_visual == null:
		return
	if w == null or w.weapon_texture_path.is_empty() or not ResourceLoader.exists(w.weapon_texture_path):
		_weapon_visual.visible = false
		return
	var tex: Texture2D = load(w.weapon_texture_path) as Texture2D
	if tex != null:
		_weapon_visual.texture = tex
		_weapon_visual.visible = true
	else:
		_weapon_visual.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if is_in_standby:
		_fire_held = false
		return
	if event is InputEventMouseMotion:
		_mouse_aim_active = true
		var aim_vec: Vector2 = get_global_mouse_position() - _get_weapon_pivot_global_pos()
		set_aim_direction(aim_vec)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_fire_held = mb.pressed
			if mb.pressed:
				_mouse_aim_active = true
				set_aim_direction(get_global_mouse_position() - _get_weapon_pivot_global_pos())
				fire_active_weapon()
		elif mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if not weapons.is_empty():
					select_weapon_slot((active_weapon_index + 1) % weapons.size())
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if not weapons.is_empty():
					select_weapon_slot(posmod(active_weapon_index - 1, weapons.size()))
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode == KEY_ALT:
			if ke.pressed and not ke.echo:
				try_neutralize_nearby_enemies()
		elif ke.keycode == KEY_F or ke.keycode == KEY_J or ke.keycode == KEY_E:
			_fire_held = ke.pressed
			if ke.pressed and not ke.echo:
				if try_neutralize_nearby_enemies() == 0:
					fire_active_weapon()
		elif ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_1:
					select_weapon_slot(0)
				KEY_2:
					select_weapon_slot(1)
				KEY_3:
					select_weapon_slot(2)
				KEY_4:
					if weapons.size() > 3:
						select_weapon_slot(3)
				KEY_Q, KEY_TAB:
					if not weapons.is_empty():
						select_weapon_slot((active_weapon_index + 1) % weapons.size())
				KEY_PAGEUP, KEY_I:
					step_depth_farther()
				KEY_PAGEDOWN, KEY_K:
					step_depth_nearer()


func _physics_process(delta: float) -> void:
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)

	if _pulse_fx_timer > 0.0:
		_pulse_fx_timer = maxf(_pulse_fx_timer - delta, 0.0)
		queue_redraw()

	if _strike_anim_timer > 0.0:
		_strike_anim_timer = maxf(_strike_anim_timer - delta, 0.0)

	if is_in_standby:
		_fire_held = false
		_standby_timer = maxf(_standby_timer - delta, 0.0)
		if not is_on_floor():
			velocity.y += gravity * delta
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 4.0)
		move_and_slide()
		_update_animation_state()
		if _standby_timer <= 0.0:
			is_in_standby = false
			sync_level = max_sync
			if _visual != null:
				_visual.modulate = Color.WHITE
			sync_changed.emit(sync_level, max_sync)
			standby_toggled.emit(false, 0.0)
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	if DisplayServer.get_name() != "headless":
		_mouse_aim_active = true
		set_aim_direction(get_global_mouse_position() - _get_weapon_pivot_global_pos())

	var input_x: float = _read_horizontal_axis()
	var moving_horiz: bool = absf(input_x) > 0.05
	_update_stance_state(moving_horiz, delta)
	var stance_speed_mult: float = crawl_speed_factor if is_crawling else (crouch_speed_factor if is_crouching else 1.0)
	var eff_move_speed: float = move_speed * stance_speed_mult

	if moving_horiz:
		velocity.x = input_x * eff_move_speed
		var new_facing: int = 1 if input_x > 0.0 else -1
		if not _mouse_aim_active and absf(aim_dir.y) < 0.05:
			aim_dir = Vector2(float(new_facing), 0.0)
		if new_facing != _facing and not _mouse_aim_active:
			_facing = new_facing
			_update_facing_visuals()
	else:
		velocity.x = move_toward(velocity.x, 0.0, eff_move_speed * delta * 10.0)

	if _is_jump_just_pressed() and is_on_floor() and not is_crouching:
		velocity.y = jump_velocity
		jumped.emit()

	move_and_slide()

	if _fire_held and _attack_cooldown_timer <= 0.0:
		var active_w: WEAPON_DATA_SCRIPT = get_active_weapon()
		if active_w != null and active_w.auto_fire:
			fire_active_weapon()

	_update_animation_state()
	queue_redraw()


func _read_horizontal_axis() -> float:
	var axis: float = Input.get_axis("ui_left", "ui_right")
	if is_zero_approx(axis):
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			axis += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			axis -= 1.0
	return clampf(axis, -1.0, 1.0)


func _is_jump_just_pressed() -> bool:
	var key_down: bool = Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_SPACE)
	var key_just_pressed: bool = key_down and not _prev_jump_down
	_prev_jump_down = key_down
	return (
		Input.is_action_just_pressed("ui_up")
		or key_just_pressed
	)


func _update_facing_visuals() -> void:
	if _visual != null:
		var flip_left: bool = false if _depth_move_dir != 0 else (_facing < 0)
		if _visual is AnimatedSprite2D:
			(_visual as AnimatedSprite2D).flip_h = flip_left
		elif _visual is Sprite2D:
			(_visual as Sprite2D).flip_h = flip_left
	var pivot: Vector2 = _get_weapon_pivot_local_pos()
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2(float(_facing), 0.0)
	if _weapon_visual != null:
		_weapon_visual.position = pivot + dir * 22.0
		_weapon_visual.rotation = dir.angle()
		_weapon_visual.flip_h = false
		_weapon_visual.flip_v = dir.x < 0.0
	if _attack_area != null:
		_attack_area.position = pivot + dir * 46.0


func _update_animation_state() -> void:
	if not (_visual is AnimatedSprite2D):
		return
	var anim_sp: AnimatedSprite2D = _visual as AnimatedSprite2D
	if anim_sp.sprite_frames == null:
		return

	if is_in_standby:
		if anim_sp.is_playing():
			anim_sp.pause()
		return

	var target_anim: StringName = &"idle"
	anim_sp.speed_scale = 1.0
	if _strike_anim_timer > 0.0 and anim_sp.sprite_frames.has_animation(&"strike"):
		target_anim = &"strike"
	elif not is_on_floor() and anim_sp.sprite_frames.has_animation(&"jump"):
		target_anim = &"jump"
	elif _depth_move_dir > 0 and anim_sp.sprite_frames.has_animation(&"front"):
		target_anim = &"front"
		anim_sp.flip_h = false
	elif _depth_move_dir < 0 and anim_sp.sprite_frames.has_animation(&"back"):
		target_anim = &"back"
		anim_sp.flip_h = false
	elif is_crawling and absf(velocity.x) > 15.0 and anim_sp.sprite_frames.has_animation(&"walk"):
		target_anim = &"walk"
		anim_sp.speed_scale = 0.55
		anim_sp.flip_h = _facing < 0
	elif is_crawling:
		target_anim = &"idle"
		anim_sp.flip_h = _facing < 0
	elif is_crouching and absf(velocity.x) > 15.0 and anim_sp.sprite_frames.has_animation(&"walk"):
		target_anim = &"walk"
		anim_sp.speed_scale = 0.72
		anim_sp.flip_h = _facing < 0
	elif is_crouching:
		target_anim = &"idle"
		anim_sp.flip_h = _facing < 0
	elif absf(velocity.x) > 15.0 and anim_sp.sprite_frames.has_animation(&"walk"):
		target_anim = &"walk"
		anim_sp.flip_h = _facing < 0

	if anim_sp.animation != target_anim or not anim_sp.is_playing():
		anim_sp.play(target_anim)


func fire_kinetic_pulse() -> void:
	fire_active_weapon()


func fire_active_weapon() -> void:
	if is_in_standby or _attack_cooldown_timer > 0.0:
		return

	var w: WEAPON_DATA_SCRIPT = get_active_weapon()
	var mode: String = w.fire_mode if w != null else "melee"
	var cd: float = w.cooldown if w != null else pulse_cooldown
	var drain: float = w.sync_drain if w != null else pulse_sync_drain
	var kb: float = w.knockback if w != null else pulse_knockback
	var w_range: float = w.range_px if w != null else 100.0
	var p_speed: float = w.projectile_speed if w != null else 880.0
	var col: Color = w.accent_color if w != null else Color("#00F0FF")

	_attack_cooldown_timer = maxf(cd, 0.05)
	pulse_fired.emit(_facing)

	match mode:
		"rapid_projectile":
			_strike_anim_timer = 0.14
			_spawn_rapid_bolt(drain, kb, w_range, p_speed, col)
		"laser_beam":
			_strike_anim_timer = 0.24
			_fire_tactical_laser(drain, kb, w_range, col)
		_:
			_strike_anim_timer = 0.28
			_pulse_fx_timer = 0.16
			queue_redraw()
			_perform_melee_pulse(drain, kb)


func _perform_melee_pulse(drain: float, kb: float) -> void:
	if _attack_area == null:
		return
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2(float(_facing), 0.0)
	var w: WEAPON_DATA_SCRIPT = get_active_weapon()
	var w_id: String = w.weapon_id if w != null else "kinetic_baton"
	var bodies: Array[Node2D] = _attack_area.get_overlapping_bodies()
	for body: Node2D in bodies:
		if body == null or body == self:
			continue
		if body.has_method("apply_sync_impact"):
			var push_vec: Vector2 = dir * kb + Vector2(0.0, -70.0)
			body.call("apply_sync_impact", drain, push_vec)
			impact_landed.emit(body.global_position, w_id)


func _spawn_rapid_bolt(drain: float, kb: float, w_range: float, p_speed: float, col: Color) -> void:
	var world_parent: Node = get_parent()
	if world_parent == null:
		return
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2(float(_facing), 0.0)
	var bolt: PULSE_BOLT_SCRIPT = PULSE_BOLT_SCRIPT.new() as PULSE_BOLT_SCRIPT
	bolt.owner_body = self
	bolt.direction = dir
	bolt.speed = maxf(p_speed, 200.0)
	bolt.sync_drain = drain
	bolt.knockback = kb
	bolt.max_range = maxf(w_range, 120.0)
	bolt.accent_color = col
	bolt.collision_mask = collision_mask
	bolt.global_position = _get_weapon_pivot_global_pos() + dir * 30.0
	world_parent.add_child(bolt)


func _fire_tactical_laser(drain: float, kb: float, w_range: float, col: Color) -> void:
	var world_parent: Node = get_parent()
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2(float(_facing), 0.0)
	var muzzle_pos: Vector2 = _get_weapon_pivot_global_pos() + dir * 30.0
	var end_pos: Vector2 = muzzle_pos + dir * maxf(w_range, 120.0)

	var w: WEAPON_DATA_SCRIPT = get_active_weapon()
	var w_id: String = w.weapon_id if w != null else "kinetic_laser"
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters2D.create(muzzle_pos, end_pos, collision_mask, [get_rid()])
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var result: Dictionary = space.intersect_ray(query)
		if not result.is_empty():
			end_pos = result.get("position", end_pos) as Vector2
			var hit_obj: Object = result.get("collider", null)
			if hit_obj != null and hit_obj.has_method("apply_sync_impact"):
				hit_obj.call("apply_sync_impact", drain, dir * kb + Vector2(0.0, -50.0))
				impact_landed.emit(end_pos, w_id)

	if world_parent != null:
		var fx: LASER_FX_SCRIPT = LASER_FX_SCRIPT.new() as LASER_FX_SCRIPT
		fx.global_position = Vector2.ZERO
		fx.start_pos = muzzle_pos
		fx.end_pos = end_pos
		fx.beam_color = col
		world_parent.add_child(fx)


func apply_sync_impact(amount: float, push_velocity: Vector2 = Vector2.ZERO) -> void:
	if is_in_standby or amount <= 0.0:
		return
	sync_level = clampf(sync_level - amount, 0.0, max_sync)
	velocity += push_velocity
	sync_changed.emit(sync_level, max_sync)

	if sync_level <= 0.0:
		is_in_standby = true
		_fire_held = false
		_standby_timer = standby_duration
		if _visual != null:
			_visual.modulate = Color(0.55, 0.60, 0.72, 0.75)
		standby_toggled.emit(true, _standby_timer)
		_update_animation_state()


func _draw() -> void:
	if not is_in_standby:
		var active_w: WEAPON_DATA_SCRIPT = get_active_weapon()
		if active_w != null and (active_w.fire_mode == "rapid_projectile" or active_w.fire_mode == "laser_beam"):
			var pivot: Vector2 = _get_weapon_pivot_local_pos()
			var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2(float(_facing), 0.0)
			var sight_start: Vector2 = pivot + dir * 24.0
			var sight_end: Vector2 = pivot + dir * 72.0
			var sight_col := Color(active_w.accent_color.r, active_w.accent_color.g, active_w.accent_color.b, 0.55)
			draw_line(sight_start, sight_end, sight_col, 1.8, true)
			draw_circle(sight_end, 3.0, active_w.accent_color)

	if _pulse_fx_timer <= 0.0:
		return
	var alpha: float = clampf(_pulse_fx_timer / 0.16, 0.0, 1.0)
	var dir_p: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2(float(_facing), 0.0)
	var center: Vector2 = _get_weapon_pivot_local_pos() + dir_p * 42.0
	var base_ang: float = dir_p.angle()
	var start_ang: float = base_ang - 0.85
	var end_ang: float = base_ang + 0.85
	draw_arc(center, 38.0, start_ang, end_ang, 18, Color(0.0, 0.94, 1.0, alpha), 6.0, true)
	draw_arc(center, 30.0, start_ang, end_ang, 14, Color(1.0, 1.0, 1.0, alpha * 0.85), 2.5, true)
