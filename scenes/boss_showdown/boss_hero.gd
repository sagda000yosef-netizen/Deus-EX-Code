class_name BossHero
extends Node2D
## Rigged foreground Cyber Hero: 2-bone Shoulder/Elbow arm IK, 2D cliff movement, Jump & Dash.

signal stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, shield_sec: float)
signal weapon_selected(idx: int)
signal weapon_fired(wpn: Dictionary, muzzle_pos: Vector2, target_pos: Vector2)
signal shield_absorbed(gain_energy: float)
signal sfx_requested(sfx_name: String)
signal hero_defeated

const WEAPON_CATALOG := preload("res://scenes/boss_showdown/boss_weapon_catalog.gd")

const MAX_HP: float = 100.0
const MAX_ENERGY: float = 100.0
const ENERGY_REGEN_PER_SEC: float = 15.0
const MOVE_SPEED_X: float = 275.0
const MOVE_SPEED_Y: float = 210.0
const JUMP_IMPULSE: float = 540.0
const GRAVITY: float = 1480.0
const DASH_SPEED: float = 690.0
const DASH_DURATION: float = 0.20
const DASH_COOLDOWN: float = 1.15
const CLIFF_MIN_Y: float = 352.0
const CLIFF_MAX_Y: float = 545.0
const START_POS := Vector2(245.0, 488.0)

var hp: float = MAX_HP
var energy: float = MAX_ENERGY
var selected_idx: int = 0
var cooldowns: Array[float] = []
var mobile_move_vec := Vector2.ZERO
var jump_height: float = 0.0

var _rig_root: Node2D = null
var _torso_sprite: Sprite2D = null
var _leg_l_pivot: Node2D = null
var _leg_r_pivot: Node2D = null
var _shoulder_pivot: Node2D = null
var _elbow_pivot: Node2D = null
var _hand_grip: Node2D = null
var _weapon_sprite: Sprite2D = null
var _hand_clasp_sprite: Sprite2D = null
var _muzzle_marker: Node2D = null

var _shield_timer: float = 0.0
var _jump_vel: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _dash_dir := Vector2.RIGHT
var _invuln_timer: float = 0.0
var _recoil: float = 0.0
var _aim_angle: float = -0.15
var _aim_override := Vector2.INF
var _walk_phase: float = 0.0
var _bob_time: float = 0.0
var _hit_flash: float = 0.0
var _weapon_textures: Dictionary = {}


func _ready() -> void:
	cooldowns.resize(WEAPON_CATALOG.get_count())
	for i: int in range(cooldowns.size()):
		cooldowns[i] = 0.0
	position = START_POS
	_build_visuals()
	select_weapon(0)
	_clamp_to_cliff()
	emit_stats()


func _process(delta: float) -> void:
	_bob_time += delta
	energy = minf(MAX_ENERGY, energy + ENERGY_REGEN_PER_SEC * delta)
	if _shield_timer > 0.0:
		_shield_timer = maxf(0.0, _shield_timer - delta)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _dash_cd_timer > 0.0:
		_dash_cd_timer = maxf(0.0, _dash_cd_timer - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 4.5)
	for i: int in range(cooldowns.size()):
		if cooldowns[i] > 0.0:
			cooldowns[i] = maxf(0.0, cooldowns[i] - delta)

	_update_movement(delta)
	_update_jump(delta)
	_update_aim_and_visuals(delta)
	emit_stats()
	queue_redraw()


func _draw() -> void:
	draw_ellipse_shadow()
	if _shield_timer > 0.0:
		var pulse: float = 0.78 + 0.22 * sin(_bob_time * 10.0)
		var r_pts := PackedVector2Array()
		for k: int in range(6):
			var ang: float = float(k) * (TAU / 6.0) + _bob_time * 0.6
			r_pts.append(Vector2(28.0 + cos(ang) * 86.0, -jump_height - 24.0 + sin(ang) * 112.0))
		draw_colored_polygon(r_pts, Color(0.0, 0.96, 0.85, 0.16 * pulse))
		var border := PackedVector2Array(r_pts)
		border.append(r_pts[0])
		draw_polyline(border, Color(0.18, 1.0, 0.92, 0.88 * pulse), 3.0)


func draw_ellipse_shadow() -> void:
	var scale_f: float = lerpf(1.0, 0.58, clampf(jump_height / 130.0, 0.0, 1.0))
	var alpha: float = lerpf(0.42, 0.18, clampf(jump_height / 130.0, 0.0, 1.0))
	var pts := PackedVector2Array()
	for i: int in range(16):
		var a: float = float(i) * (TAU / 16.0)
		pts.append(Vector2(cos(a) * 68.0 * scale_f, 128.0 + sin(a) * 15.0 * scale_f))
	draw_colored_polygon(pts, Color(0.04, 0.02, 0.06, alpha))


func select_weapon(idx: int) -> void:
	selected_idx = clampi(idx, 0, WEAPON_CATALOG.get_count() - 1)
	var wpn: Dictionary = WEAPON_CATALOG.get_weapon(selected_idx)
	if _weapon_sprite != null:
		var tpath: String = str(wpn["tex"])
		if not _weapon_textures.has(tpath) and ResourceLoader.exists(tpath):
			_weapon_textures[tpath] = load(tpath) as Texture2D
		_weapon_sprite.texture = _weapon_textures.get(tpath, null) as Texture2D
		_weapon_sprite.flip_h = bool(wpn["flip_right"])
		var sc: float = float(wpn["scale"])
		_weapon_sprite.scale = Vector2(sc, sc)
		_weapon_sprite.position = wpn.get("grip_offset", Vector2.ZERO) as Vector2
	if _hand_clasp_sprite != null:
		_hand_clasp_sprite.visible = bool(wpn.get("show_clasp", true))
	if _muzzle_marker != null:
		_muzzle_marker.position = wpn.get("muzzle_offset", Vector2(44.0, -14.0)) as Vector2
	weapon_selected.emit(selected_idx)


func trigger_jump() -> bool:
	if jump_height > 2.0 or hp <= 0.0:
		return false
	_jump_vel = JUMP_IMPULSE
	sfx_requested.emit("click")
	return true


func trigger_dash(dir_hint: Vector2 = Vector2.ZERO) -> bool:
	if _dash_cd_timer > 0.0 or hp <= 0.0:
		return false
	var d: Vector2 = dir_hint if dir_hint.length() > 0.1 else _get_input_move_vec()
	_dash_dir = d.normalized() if d.length() > 0.1 else Vector2.RIGHT
	_dash_timer = DASH_DURATION
	_dash_cd_timer = DASH_COOLDOWN
	_invuln_timer = DASH_DURATION + 0.10
	sfx_requested.emit("click")
	return true


func try_fire(target_pos: Vector2) -> bool:
	if hp <= 0.0 or cooldowns[selected_idx] > 0.0:
		return false
	var wpn: Dictionary = WEAPON_CATALOG.get_weapon(selected_idx)
	var cost: float = float(wpn["energy"])
	if energy < cost:
		return false

	energy -= cost
	cooldowns[selected_idx] = float(wpn["cooldown"])
	_recoil = 14.0

	if str(wpn["kind"]) == "shield":
		_shield_timer = 2.6
		sfx_requested.emit("amber")
		emit_stats()
		return true

	weapon_fired.emit(wpn, _get_muzzle_world_pos(target_pos), target_pos)
	emit_stats()
	return true


func take_damage(amount: float) -> float:
	if hp <= 0.0 or _invuln_timer > 0.0:
		return 0.0
	var actual: float = amount
	if _shield_timer > 0.0:
		actual = amount * 0.10
		var gain: float = 18.0
		energy = minf(MAX_ENERGY, energy + gain)
		shield_absorbed.emit(gain)
		sfx_requested.emit("amber")
	else:
		_hit_flash = 1.0
		sfx_requested.emit("demolish")
	hp = maxf(0.0, hp - actual)
	emit_stats()
	if hp <= 0.0:
		hero_defeated.emit()
	return actual


func reset_hero() -> void:
	hp = MAX_HP
	energy = MAX_ENERGY
	jump_height = 0.0
	_jump_vel = 0.0
	_shield_timer = 0.0
	_dash_timer = 0.0
	_dash_cd_timer = 0.0
	_invuln_timer = 0.0
	_hit_flash = 0.0
	_aim_override = Vector2.INF
	position = START_POS
	_clamp_to_cliff()
	for i: int in range(cooldowns.size()):
		cooldowns[i] = 0.0
	emit_stats()


func is_shield_active() -> bool:
	return _shield_timer > 0.0


func get_dash_cooldown() -> float:
	return _dash_cd_timer


func get_aim_angles() -> Vector2:
	if _shoulder_pivot == null or _elbow_pivot == null:
		return Vector2.ZERO
	return Vector2(_shoulder_pivot.rotation, _elbow_pivot.rotation)


func set_aim_override(world_target: Vector2) -> void:
	_aim_override = world_target
	_update_aim_and_visuals(1.0)


func emit_stats() -> void:
	stats_changed.emit(hp, MAX_HP, energy, MAX_ENERGY, _shield_timer)


func _build_visuals() -> void:
	_rig_root = Node2D.new()
	add_child(_rig_root)

	_leg_l_pivot = Node2D.new()
	_leg_l_pivot.position = Vector2(-34.0, 20.0)
	_rig_root.add_child(_leg_l_pivot)
	_leg_l_pivot.add_child(_make_part("boss_hero_leg_l.png", Vector2(34.0, -20.0)))

	_leg_r_pivot = Node2D.new()
	_leg_r_pivot.position = Vector2(8.0, 20.0)
	_rig_root.add_child(_leg_r_pivot)
	_leg_r_pivot.add_child(_make_part("boss_hero_leg_r.png", Vector2(-8.0, -20.0)))

	_torso_sprite = _make_part("boss_hero_torso.png", Vector2.ZERO)
	_rig_root.add_child(_torso_sprite)

	_shoulder_pivot = Node2D.new()
	_shoulder_pivot.position = Vector2(18.0, -63.0)
	_torso_sprite.add_child(_shoulder_pivot)
	_shoulder_pivot.add_child(_make_part("boss_hero_upper_arm.png", Vector2.ZERO))

	_elbow_pivot = Node2D.new()
	_elbow_pivot.position = Vector2(40.31, 0.0)
	_shoulder_pivot.add_child(_elbow_pivot)
	_elbow_pivot.add_child(_make_part("boss_hero_forearm_hand.png", Vector2.ZERO))

	_hand_grip = Node2D.new()
	_hand_grip.position = Vector2(47.89, 0.0)
	_elbow_pivot.add_child(_hand_grip)

	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.z_index = 1
	_hand_grip.add_child(_weapon_sprite)

	_hand_clasp_sprite = _make_part("boss_hero_hand_clasp.png", Vector2(2.0, 2.0))
	_hand_clasp_sprite.z_index = 2
	_hand_grip.add_child(_hand_clasp_sprite)

	_muzzle_marker = Node2D.new()
	_hand_grip.add_child(_muzzle_marker)


func _make_part(fname: String, offset_pos: Vector2) -> Sprite2D:
	var sp := Sprite2D.new()
	var path: String = "res://assets/boss_showdown/hero_parts/" + fname
	if ResourceLoader.exists(path):
		sp.texture = load(path) as Texture2D
	sp.position = offset_pos
	return sp


func _get_input_move_vec() -> Vector2:
	var mv := mobile_move_vec
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0
	return mv.normalized() if mv.length() > 1.0 else mv


func _update_movement(delta: float) -> void:
	var moved_len: float = 0.0
	var vel := Vector2.ZERO
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		vel = _dash_dir * DASH_SPEED
		position += vel * delta
		moved_len = vel.length()
	else:
		var mv: Vector2 = _get_input_move_vec()
		vel = Vector2(mv.x * MOVE_SPEED_X, mv.y * MOVE_SPEED_Y)
		position += vel * delta
		moved_len = vel.length()

	_clamp_to_cliff()
	var is_moving: bool = moved_len > 15.0 and jump_height <= 2.0
	if is_moving:
		_walk_phase += delta * 12.0
		var swing: float = sin(_walk_phase) * 0.34
		_leg_l_pivot.rotation = swing
		_leg_r_pivot.rotation = -swing
	elif jump_height > 2.0:
		_leg_l_pivot.rotation = lerpf(_leg_l_pivot.rotation, 0.28, delta * 14.0)
		_leg_r_pivot.rotation = lerpf(_leg_r_pivot.rotation, -0.22, delta * 14.0)
	else:
		_leg_l_pivot.rotation = lerpf(_leg_l_pivot.rotation, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_leg_r_pivot.rotation = lerpf(_leg_r_pivot.rotation, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	if _torso_sprite != null:
		var walk_lean: float = clampf(vel.x * 0.00025, -0.08, 0.08)
		var pitch_lean: float = clampf(_aim_angle * 0.08, -0.08, 0.06)
		_torso_sprite.rotation = lerpf(
			_torso_sprite.rotation, walk_lean + pitch_lean, clampf(delta * 12.0, 0.0, 1.0)
		)


func _clamp_to_cliff() -> void:
	position.y = clampf(position.y, CLIFF_MIN_Y, CLIFF_MAX_Y)
	var depth_t: float = clampf((position.y - CLIFF_MIN_Y) / (CLIFF_MAX_Y - CLIFF_MIN_Y), 0.0, 1.0)
	var min_x: float = lerpf(188.0, 108.0, depth_t)
	var max_x: float = lerpf(468.0, 348.0, depth_t)
	position.x = clampf(position.x, min_x, max_x)
	if _rig_root != null:
		var depth_sc: float = lerpf(0.84, 1.08, depth_t)
		_rig_root.scale = Vector2(depth_sc, depth_sc)


func _update_jump(delta: float) -> void:
	if jump_height > 0.0 or _jump_vel > 0.0:
		jump_height += _jump_vel * delta
		_jump_vel -= GRAVITY * delta
		if jump_height <= 0.0:
			jump_height = 0.0
			_jump_vel = 0.0


func _update_aim_and_visuals(delta: float) -> void:
	_recoil = maxf(0.0, _recoil - delta * 65.0)
	var aim_pos: Vector2 = (
		_aim_override if _aim_override.is_finite() else get_global_mouse_position()
	)
	if _shoulder_pivot != null and _elbow_pivot != null and _hand_grip != null:
		var aim_dir: Vector2 = (aim_pos - _shoulder_pivot.global_position).normalized()
		var target_angle: float = clampf(aim_dir.angle(), -1.05, 0.78)
		_aim_angle = lerpf(_aim_angle, target_angle, clampf(delta * 22.0, 0.0, 1.0))

		var pitch_t: float = clampf((_aim_angle + 1.05) / 1.83, 0.0, 1.0)
		var elbow_bend: float = lerpf(-0.72, -0.08, pitch_t)
		var recoil_rad: float = _recoil * 0.016

		_shoulder_pivot.rotation = _aim_angle - elbow_bend * 0.45 - recoil_rad * 0.45
		_elbow_pivot.rotation = elbow_bend * 0.72 + recoil_rad * 0.85
		_hand_grip.rotation = _aim_angle - (_shoulder_pivot.rotation + _elbow_pivot.rotation)

	if _rig_root != null:
		var idle_bob: float = sin(_bob_time * 3.5) * 1.8
		var stride_bounce: float = (
			-absf(sin(_walk_phase)) * 4.0 if absf(_leg_l_pivot.rotation) > 0.04 else 0.0
		)
		_rig_root.position = Vector2(0.0, -jump_height + idle_bob + stride_bounce)
		if _hit_flash > 0.0:
			_rig_root.modulate = Color(1.0, 0.45, 0.45)
		elif _invuln_timer > 0.0:
			_rig_root.modulate = Color(0.55, 0.95, 1.0, 0.78)
		else:
			_rig_root.modulate = Color.WHITE


func _get_muzzle_world_pos(_target_pos: Vector2) -> Vector2:
	if _muzzle_marker != null:
		return _muzzle_marker.global_position
	return global_position + Vector2(56.0, -32.0)
