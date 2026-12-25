class_name RTSHeroCommander
extends CharacterBody2D

## البطل القائد لـ DEUS (يستخدم hero_sprite_frames.tres) بكامل قدرات:
## - الحركة الحرة + الابتعاد للداخل والاقتراب للخارج (Depth Perspective Scaling)
## - التصويب بزاوية 360° باتجاه الماوس + 3 أسلحة ([1] عصا النبضة، [2] بندقية سريعة، [3] سلاح الليزر)
## - الإطلاق بزر الماوس الأيسر + تبديل السلاح بالأيمن أو 1/2/3
## - القفز (Space) + الانخفاض (Shift) + الزحف (Ctrl)
## - نظام التزامن sync_level (0..100) و STANDBY لمدة 5 ثوانٍ وفق AGENTS.md.

signal weapon_changed(weapon_index: int, weapon_name_ar: String)
signal weapon_fired(weapon_id: String, world_pos: Vector2, hit_enemy: bool)
signal hero_jumped(world_pos: Vector2)
signal hero_landed(world_pos: Vector2)
signal direct_control_changed(active: bool)
signal sync_changed(unit: Node2D, current_sync: float, max_sync: float)
signal standby_changed(unit: Node2D, is_standby: bool)
signal gait_changed(unit: Node2D, new_gait: int)

const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const LOCOMOTION_SCRIPT := preload("res://scripts/units/rts_locomotion_animator.gd")
const HERO_FRAMES := preload("res://data/animations/hero_sprite_frames.tres")
const GAME_FEEL := preload("res://scripts/managers/rts_game_feel.gd")
const PROGRESSION := preload("res://ui/hud/deus_progression_panel.gd")
const VFX := preload("res://scripts/managers/rts_visual_fx.gd")
const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")
const HERO_SCAN_GROUPS: Array[String] = ["faction_deus", "faction_ares", "faction_gaia", "faction_oracle", "faction_prometheus"]

enum Stance { STAND, CROUCH, CRAWL }

@export var faction_id: String = "deus"
@export var base_move_speed: float = 230.0
@export var jump_velocity: float = 340.0
@export var gravity_strength: float = 920.0
@export var base_visual_scale: float = 0.43
@export var attack_range: float = 260.0
@export var attack_cooldown: float = 0.45

var sync_level: float = 100.0
var max_sync: float = 100.0
var standby_duration: float = 5.0
var is_in_standby: bool = false
var is_selected: bool = false
var direct_control_active: bool = false

var current_stance: int = Stance.STAND
var active_weapon_index: int = 0
var aim_direction: Vector2 = Vector2.RIGHT
var jump_height: float = 0.0
var depth_scale_factor: float = 1.0

var iso_map: Node2D = null

var _jump_vel_z: float = 0.0
var _fire_cooldown: float = 0.0
var _fire_held: bool = false
var _beam_timer: float = 0.0
var _beam_end_world: Vector2 = Vector2.ZERO
var _attack_anim_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _weapon_banner_timer: float = 0.0
var _last_fired_weapon_id: String = "baton"
var _standby_timer: float = 0.0
var _anim_sprite: AnimatedSprite2D = null
var _shadow_sprite: Sprite2D = null
var _fx_mat: ShaderMaterial = null
var _desired_rts_vel: Vector2 = Vector2.ZERO
var is_running: bool = false
var current_gait: int = 0
@export var run_speed_multiplier: float = 1.45
var _locomotion: RefCounted = null
var _loc_state: Dictionary = {}
var _step_puffs: Array[Dictionary] = []
var _sprint_trail: Array[Vector2] = []
var _trail_timer: float = 0.0
var _weapon_cooldown_mult: float = 1.0

const WEAPONS: Array[Dictionary] = [
	{"id": "baton", "name_ar": "[1] عصا النبضة", "range": 130.0, "disruption": 26.0, "cooldown": 0.42, "color": Color("#00F0FF")},
	{"id": "rifle", "name_ar": "[2] بندقية سريعة", "range": 290.0, "disruption": 18.0, "cooldown": 0.22, "color": Color("#38BDF8")},
	{"id": "laser", "name_ar": "[3] سلاح الليزر", "range": 380.0, "disruption": 38.0, "cooldown": 0.65, "color": Color("#00FFA3")},
]


## يسجل الإشارات الموحّدة للأسلحة على يد التحكم والهاتف (مرة واحدة فقط)
func _connect_input_hub() -> void:
	var hub: Node = get_node_or_null("/root/PlayerInputHub")
	if hub == null:
		return
	if hub.has_signal("primary_action_triggered") and not hub.is_connected("primary_action_triggered", _on_hub_primary_action):
		hub.connect("primary_action_triggered", _on_hub_primary_action)
	if hub.has_signal("quick_slot_triggered") and not hub.is_connected("quick_slot_triggered", _on_hub_quick_slot):
		hub.connect("quick_slot_triggered", _on_hub_quick_slot)
	if hub.has_signal("jump_triggered") and not hub.is_connected("jump_triggered", _on_hub_jump_triggered):
		hub.connect("jump_triggered", _on_hub_jump_triggered)


## [A] / زر الهجوم اللمسي: إطلاق السلاح النشط
func _on_hub_primary_action() -> void:
	if direct_control_active and not is_in_standby:
		fire_active_weapon()


## زر القفز اللمسي على الهواتف
func _on_hub_jump_triggered() -> void:
	if direct_control_active and not is_in_standby:
		trigger_jump()


## شرائح السلاح على يد التحكم / الموبايل
func _on_hub_quick_slot(slot_index: int) -> void:
	if not direct_control_active or is_in_standby:
		return
	select_weapon(slot_index - 1)


func _ready() -> void:
	# تتبّع الإنجازات: الأسلحة المستخدمة + دخول STANDBY
	if not weapon_fired.is_connected(_ach_on_weapon_fired):
		weapon_fired.connect(_ach_on_weapon_fired)
	if not standby_changed.is_connected(_ach_on_standby):
		standby_changed.connect(_ach_on_standby)
	add_to_group("rts_units")
	add_to_group("faction_" + faction_id)
	add_to_group("deus_hero")
	collision_layer = 2
	collision_mask = 1 | 2

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 15.0
	col.shape = shape
	add_child(col)

	_shadow_sprite = VFX.attach_contact_shadow(self, 44.0, 22.0, Vector2(0.0, 6.0))
	_fx_mat = VFX.create_entity_material(Color("#00F0FF"))

	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "HeroSprite"
	_anim_sprite.sprite_frames = HERO_FRAMES
	_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim_sprite.position = Vector2(0.0, -20.0)
	_anim_sprite.material = _fx_mat
	_anim_sprite.play("idle")
	add_child(_anim_sprite)
	_apply_progression_perks()
	attack_range = 360.0
	attack_cooldown = float(WEAPONS[active_weapon_index]["cooldown"]) * _weapon_cooldown_mult
	_apply_depth_scaling()
	queue_redraw()
	call_deferred("_connect_input_hub")


func _apply_progression_perks() -> void:
	if PROGRESSION.is_perk_unlocked("hero_hp_20"):
		max_sync = 120.0
		sync_level = max_sync
	if PROGRESSION.is_perk_unlocked("hero_speed_15"):
		base_move_speed *= 1.15
	if PROGRESSION.is_perk_unlocked("hero_cooldown_20"):
		_weapon_cooldown_mult = 0.80
	if PROGRESSION.is_perk_unlocked("hero_standby_fast"):
		standby_duration = 3.0


func set_direct_control(active: bool) -> void:
	if direct_control_active == active:
		return
	direct_control_active = active
	attack_range = float(WEAPONS[active_weapon_index]["range"]) if direct_control_active else 360.0
	direct_control_changed.emit(direct_control_active)
	queue_redraw()


func get_display_name_ar() -> String:
	return "بطل DEUS القائد"


func get_unit_class() -> String:
	return "recon"


func get_move_speed() -> float:
	return base_move_speed


func get_effective_move_speed() -> float:
	return base_move_speed * run_speed_multiplier if is_running else base_move_speed


func set_run_mode(enabled: bool) -> void:
	is_running = enabled


func toggle_run_mode() -> bool:
	is_running = not is_running
	return is_running


func get_gait_name() -> String:
	if current_gait == 2:
		return "RUN"
	if current_gait == 1:
		return "WALK"
	return "IDLE"


func get_selection_radius() -> float:
	return 26.0


func set_selected(sel: bool) -> void:
	is_selected = sel
	queue_redraw()


## أوامر RTS العادية: المسار يُدار داخل RTSAvatarBrain المرافق، لذا هنا نحفظ النية فقط.
func set_move_intent(desired_vel: Vector2, _order_target: Vector2 = Vector2.ZERO, _has_target: bool = false) -> void:
	_desired_rts_vel = desired_vel


func _play_hero_sfx(sfx_key: String) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
	if deck != null and deck.has_method("play_sfx_at"):
		deck.call("play_sfx_at", sfx_key, global_position)


func select_weapon(idx: int) -> void:
	var next_idx: int = posmod(idx, WEAPONS.size())
	var changed: bool = next_idx != active_weapon_index
	active_weapon_index = next_idx
	attack_cooldown = float(WEAPONS[active_weapon_index]["cooldown"]) * _weapon_cooldown_mult
	attack_range = float(WEAPONS[active_weapon_index]["range"]) if direct_control_active else 360.0
	_weapon_banner_timer = 1.6
	if changed and not _is_audio_deck_connected(weapon_changed):
		_play_hero_sfx("weapon_switch")
	weapon_changed.emit(active_weapon_index, str(WEAPONS[active_weapon_index]["name_ar"]))
	queue_redraw()


func _is_audio_deck_connected(sig: Signal) -> bool:
	for conn: Dictionary in sig.get_connections():
		var cb: Variant = conn.get("callable", null)
		if cb is Callable:
			var target: Object = (cb as Callable).get_object()
			if target is Node and (target as Node).is_in_group("rts_audio_deck"):
				return true
	return false


func trigger_jump() -> bool:
	if is_in_standby or jump_height > 0.5:
		return false
	_jump_vel_z = jump_velocity
	if _anim_sprite != null and _anim_sprite.sprite_frames.has_animation("jump"):
		_anim_sprite.play("jump")
	hero_jumped.emit(global_position)
	return true


func set_stance(stance: int) -> void:
	current_stance = stance


func fire_pulse_at(target_unit: Node2D) -> void:
	if is_in_standby or target_unit == null or not is_instance_valid(target_unit):
		return
	var dir: Vector2 = target_unit.global_position - global_position
	var dist: float = dir.length()
	if dir.length_squared() > 1.0:
		aim_direction = dir.normalized()
	if not direct_control_active:
		# في الدفاع الآلي يختار البطل السلاح المناسب لمدى العدو مثل المرحلة السادسة
		var auto_idx: int = 0 if dist <= 135.0 else (1 if dist <= 290.0 else 2)
		if auto_idx != active_weapon_index:
			active_weapon_index = auto_idx
			weapon_changed.emit(active_weapon_index, str(WEAPONS[active_weapon_index]["name_ar"]))
	fire_active_weapon()


func fire_active_weapon() -> bool:
	if is_in_standby or _fire_cooldown > 0.0:
		return false
	var w: Dictionary = WEAPONS[active_weapon_index]
	_fire_cooldown = float(w["cooldown"]) * _weapon_cooldown_mult
	_attack_anim_timer = 0.22
	_last_fired_weapon_id = str(w["id"])
	var max_r: float = float(w["range"])
	var disr: float = float(w["disruption"])

	if _anim_sprite != null and _anim_sprite.sprite_frames.has_animation("strike"):
		_anim_sprite.play("strike")

	var best_enemy: Node2D = null
	var best_dist: float = max_r
	var tree: SceneTree = get_tree()
	if tree != null:
		for grp: String in HERO_SCAN_GROUPS:
			if grp == "faction_" + faction_id:
				continue
			for n: Node in tree.get_nodes_in_group(grp):
				if not (n is Node2D) or not is_instance_valid(n) or bool(n.get("is_in_standby")):
					continue
				if not THEATER_DIPLO.are_factions_hostile_in_tree(tree, faction_id, str(n.get("faction_id"))):
					continue
				var enemy := n as Node2D
				var to_e: Vector2 = enemy.global_position - global_position
				var d: float = to_e.length()
				if d <= best_dist and (d < 48.0 or to_e.normalized().dot(aim_direction) >= 0.45):
					best_dist = d
					best_enemy = enemy

	if best_enemy != null:
		_beam_end_world = best_enemy.global_position
		if best_enemy.has_method("apply_sync_disruption"):
			best_enemy.call("apply_sync_disruption", disr)
		VFX.spawn_impact_burst(get_parent(), _beam_end_world + Vector2(0.0, -14.0), w["color"], 10, 125.0)
	else:
		_beam_end_world = global_position + aim_direction * max_r

	_beam_timer = 0.18 if _last_fired_weapon_id == "laser" else 0.14
	var sfx_key: String = "baton" if _last_fired_weapon_id == "baton" else ("rifle" if _last_fired_weapon_id == "rifle" else "laser_beam")
	if not _is_audio_deck_connected(weapon_fired):
		_play_hero_sfx(sfx_key)
	weapon_fired.emit(_last_fired_weapon_id, global_position, best_enemy != null)
	queue_redraw()
	return true


func _ach_on_weapon_fired(weapon_id: String, _pos: Vector2, _hit: bool) -> void:
	var ach: Node = get_node_or_null("/root/Achievements")
	if ach != null and ach.has_method("track_weapon_used"):
		ach.call("track_weapon_used", weapon_id)


func _ach_on_standby(_unit: Node2D, is_standby: bool) -> void:
	if is_standby:
		var ach: Node = get_node_or_null("/root/Achievements")
		if ach != null and ach.has_method("track_hero_standby"):
			ach.call("track_hero_standby")


func apply_sync_disruption(amount: float) -> void:
	if is_in_standby or amount <= 0.0:
		return
	sync_level = maxf(0.0, sync_level - amount)
	_hit_flash_timer = 0.22
	_play_hero_sfx("sync_hit")
	# Game Feel: رقم طافٍ بلون السلاح المصيب + اهتزاز خفيف
	var w_col: Color = Color("#38BDF8")
	if active_weapon_index < WEAPONS.size():
		w_col = WEAPONS[active_weapon_index]["color"]
	var parent_node: Node = get_parent()
	if parent_node != null:
		GAME_FEEL.show_float_number(parent_node, global_position, amount, w_col)
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		GAME_FEEL.shake_camera(cam, 5.0, 0.2)
	GAME_FEEL.hit_stop(0.05, 0.25)
	sync_changed.emit(self, sync_level, max_sync)
	if sync_level <= 0.0:
		is_in_standby = true
		_standby_timer = standby_duration
		velocity = Vector2.ZERO
		VFX.spawn_standby_ring_burst(get_parent(), global_position, Color("#F59E0B"))
		standby_changed.emit(self, true)
	if _fx_mat != null:
		_fx_mat.set_shader_parameter("hit_flash", clampf(_hit_flash_timer / 0.22, 0.0, 1.0))
		_fx_mat.set_shader_parameter("standby_amount", 1.0 if is_in_standby else 0.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not direct_control_active or is_in_standby:
		_fire_held = false
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_fire_held = mb.pressed
			if mb.pressed:
				fire_active_weapon()
			get_viewport().set_input_as_handled()
		elif mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				select_weapon(active_weapon_index + 1)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				select_weapon(active_weapon_index - 1)
				get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_SPACE:
				trigger_jump()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_1:
				select_weapon(0)
			elif k.keycode == KEY_2:
				select_weapon(1)
			elif k.keycode == KEY_3:
				select_weapon(2)
			elif k.keycode == KEY_Q:
				select_weapon(active_weapon_index + 1)
			elif k.keycode == KEY_R:
				toggle_run_mode()
				get_viewport().set_input_as_handled()


func _auto_react_to_nearby_enemies() -> void:
	if is_in_standby or _fire_cooldown > 0.0 or _fire_held:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var react_radius: float = 140.0 if direct_control_active else float(WEAPONS[active_weapon_index]["range"])
	if not direct_control_active:
		react_radius = 360.0
	var nearest: Node2D = null
	var nearest_d: float = react_radius
	for grp: String in HERO_SCAN_GROUPS:
		if grp == "faction_" + faction_id:
			continue
		for n: Node in tree.get_nodes_in_group(grp):
			if not (n is Node2D) or not is_instance_valid(n) or bool(n.get("is_in_standby")):
				continue
			if not THEATER_DIPLO.are_factions_hostile_in_tree(tree, faction_id, str(n.get("faction_id"))):
				continue
			var d: float = global_position.distance_to((n as Node2D).global_position)
			if d <= nearest_d:
				nearest_d = d
				nearest = n as Node2D
	if nearest != null:
		fire_pulse_at(nearest)


func _physics_process(delta: float) -> void:
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	_weapon_banner_timer = maxf(0.0, _weapon_banner_timer - delta)
	if _beam_timer > 0.0:
		_beam_timer = maxf(0.0, _beam_timer - delta)

	if is_in_standby:
		_fire_held = false
		_standby_timer -= delta
		velocity = Vector2.ZERO
		if _standby_timer <= 0.0:
			is_in_standby = false
			sync_level = max_sync
			sync_changed.emit(self, sync_level, max_sync)
			standby_changed.emit(self, false)
		_update_animation()
		queue_redraw()
		return

	# تحديث القفز الرأسي (Jump Arc)
	if jump_height > 0.0 or _jump_vel_z > 0.0:
		var was_airborne: bool = jump_height > 0.0
		jump_height += _jump_vel_z * delta
		_jump_vel_z -= gravity_strength * delta
		if jump_height <= 0.0:
			jump_height = 0.0
			_jump_vel_z = 0.0
			if was_airborne:
				hero_landed.emit(global_position)

	if direct_control_active:
		var hub: Node = get_node_or_null("/root/PlayerInputHub")
		# وضعية الانخفاض (Shift) والزحف (Ctrl) مع دعم زر الوضعية على الهاتف
		if Input.is_key_pressed(KEY_CTRL):
			current_stance = Stance.CRAWL
		elif Input.is_key_pressed(KEY_SHIFT):
			current_stance = Stance.CROUCH
		elif hub != null and hub.has_method("get_virtual_stance"):
			current_stance = clampi(int(hub.call("get_virtual_stance")), Stance.STAND, Stance.CRAWL)
		else:
			current_stance = Stance.STAND

		# الحركة: مركز الإدخال (Keyboard + Gamepad + عصا اللمس) ثم كيبورد كاحتياطي
		var move_in := Vector2.ZERO
		if hub != null and hub.has_method("get_move_vector"):
			move_in = hub.call("get_move_vector") as Vector2
		if move_in.length_squared() < 0.01:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				move_in.y -= 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				move_in.y += 1.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				move_in.x -= 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				move_in.x += 1.0

		var v_fire: bool = (
			hub != null
			and hub.has_method("is_virtual_fire_held")
			and bool(hub.call("is_virtual_fire_held"))
		)
		var mobile_mode: bool = (
			hub != null
			and hub.has_method("should_show_mobile_controls")
			and bool(hub.call("should_show_mobile_controls"))
		)

		# التصويب 360° نحو الماوس أو عصا اللمس/التحكم
		if mobile_mode and not _fire_held:
			if move_in.length_squared() > 0.04:
				aim_direction = move_in.normalized()
		else:
			var to_mouse: Vector2 = get_global_mouse_position() - global_position
			if to_mouse.length_squared() > 4.0:
				aim_direction = to_mouse.normalized()
		if hub != null and hub.has_method("get_aim_vector"):
			var pad_aim: Vector2 = hub.call("get_aim_vector", aim_direction) as Vector2
			if pad_aim.length_squared() > 0.01 and pad_aim != aim_direction:
				aim_direction = pad_aim.normalized()

		var sprint_now: bool = (is_running or Input.is_key_pressed(KEY_ALT)) and current_stance == Stance.STAND
		var stance_mult: float = 1.0 if current_stance == Stance.STAND else (0.62 if current_stance == Stance.CROUCH else 0.36)
		var run_mult: float = run_speed_multiplier if sprint_now else 1.0
		var air_mult: float = 1.22 if jump_height > 0.5 else 1.0
		velocity = move_in.normalized() * base_move_speed * stance_mult * run_mult * air_mult if move_in != Vector2.ZERO else Vector2.ZERO
		if (_fire_held or v_fire) and _fire_cooldown <= 0.0:
			fire_active_weapon()
		else:
			_auto_react_to_nearby_enemies()
	else:
		_fire_held = false
		current_stance = Stance.STAND
		velocity = _desired_rts_vel
		if velocity.length_squared() > 4.0:
			aim_direction = velocity.normalized()
		_auto_react_to_nearby_enemies()

	move_and_slide()
	if _locomotion == null:
		_locomotion = LOCOMOTION_SCRIPT.new()
	var effective_run: bool = (is_running or (direct_control_active and Input.is_key_pressed(KEY_ALT))) and current_stance == Stance.STAND and jump_height <= 0.5
	var prev_gait: int = current_gait
	_loc_state = _locomotion.call("step", delta, velocity.length(), base_move_speed, effective_run, aim_direction.x, "infantry_robot") as Dictionary
	current_gait = int(_loc_state.get("gait", 0))
	if current_gait != prev_gait:
		gait_changed.emit(self, current_gait)

	if jump_height <= 0.5 and current_stance == Stance.STAND and bool(_loc_state.get("footstep_triggered", false)):
		_step_puffs.append({
			"world": global_position + Vector2(-aim_direction.x * 4.0, 5.0),
			"age": 0.0,
			"max_age": 0.34 if current_gait == 2 else 0.24,
			"run": current_gait == 2,
		})
	for i: int in range(_step_puffs.size() - 1, -1, -1):
		var p: Dictionary = _step_puffs[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["max_age"]):
			_step_puffs.remove_at(i)
	if current_gait == 2 and jump_height <= 0.5:
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.04
			_sprint_trail.append(global_position + Vector2(0.0, -18.0))
			if _sprint_trail.size() > 6:
				_sprint_trail.remove_at(0)
	elif not _sprint_trail.is_empty():
		_sprint_trail.remove_at(0)

	_apply_depth_scaling()
	_update_animation()
	queue_redraw()


func _apply_depth_scaling() -> void:
	if iso_map != null and iso_map.has_method("get_map_world_bounds"):
		var b: Rect2 = iso_map.call("get_map_world_bounds")
		depth_scale_factor = DEPTH_PERSP.compute_depth_factor(global_position.y, b.position.y, b.end.y)
	else:
		depth_scale_factor = DEPTH_PERSP.compute_stage_depth_factor(global_position.y, self)
	if _anim_sprite != null:
		var sx: float = base_visual_scale * depth_scale_factor
		var sy: float = sx * (1.0 if current_stance == Stance.STAND else (0.76 if current_stance == Stance.CROUCH else 0.54))
		var sm: Vector2 = _loc_state.get("scale_mult", Vector2.ONE) as Vector2 if (current_stance == Stance.STAND and jump_height <= 0.5) else Vector2.ONE
		var bob_y: float = float(_loc_state.get("bob_y", 0.0)) if (current_stance == Stance.STAND and jump_height <= 0.5) else 0.0
		var sway_x: float = float(_loc_state.get("sway_x", 0.0)) if (current_stance == Stance.STAND and jump_height <= 0.5) else 0.0
		var gait_rot: float = float(_loc_state.get("rotation_rad", 0.0)) if (current_stance == Stance.STAND and jump_height <= 0.5) else 0.0
		_anim_sprite.scale = Vector2(sx * sm.x, sy * sm.y)
		_anim_sprite.position = Vector2(sway_x, -20.0 * depth_scale_factor - jump_height + bob_y)
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, gait_rot, 0.35)
		var moving_vertical: bool = velocity.length_squared() > 25.0 and absf(velocity.y) > absf(velocity.x) * 1.1
		_anim_sprite.flip_h = false if moving_vertical else (aim_direction.x < -0.1)
	if _shadow_sprite != null:
		var sh_k: float = depth_scale_factor * maxf(0.55, 1.0 - jump_height / 180.0)
		_shadow_sprite.scale = Vector2((44.0 * sh_k) / 64.0, (22.0 * sh_k) / 64.0)
		_shadow_sprite.modulate.a = clampf(1.0 - jump_height / 240.0, 0.35, 1.0)


func _update_animation() -> void:
	if _fx_mat != null:
		_fx_mat.set_shader_parameter("hit_flash", clampf(_hit_flash_timer / 0.22, 0.0, 1.0))
		_fx_mat.set_shader_parameter("standby_amount", 1.0 if is_in_standby else 0.0)
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = _anim_sprite.sprite_frames
	if is_in_standby:
		if _fx_mat == null:
			_anim_sprite.modulate = Color(0.55, 0.58, 0.65, 0.58)
		else:
			_anim_sprite.modulate = Color.WHITE
		if _anim_sprite.is_playing():
			_anim_sprite.pause()
		return
	if _fx_mat != null:
		_anim_sprite.modulate = Color.WHITE
	else:
		_anim_sprite.modulate = Color(1.0, 0.48, 0.48, 0.96) if _hit_flash_timer > 0.0 else Color.WHITE

	var target_anim: StringName = &"idle"
	if _attack_anim_timer > 0.0 and sf.has_animation(&"strike"):
		target_anim = &"strike"
	elif jump_height > 2.0 and sf.has_animation(&"jump"):
		target_anim = &"jump"
	elif velocity.length_squared() > 25.0:
		if velocity.y < -20.0 and absf(velocity.y) > absf(velocity.x) * 1.1 and sf.has_animation(&"back"):
			target_anim = &"back"
		elif velocity.y > 20.0 and absf(velocity.y) > absf(velocity.x) * 1.1 and sf.has_animation(&"front"):
			target_anim = &"front"
		elif sf.has_animation(&"walk"):
			target_anim = &"walk"

	_anim_sprite.speed_scale = float(_loc_state.get("anim_speed_scale", 1.0)) if target_anim in [&"walk", &"front", &"back"] else 1.0
	if _anim_sprite.animation != target_anim:
		_anim_sprite.play(target_anim)
	elif not _anim_sprite.is_playing():
		_anim_sprite.play(target_anim)


func _draw() -> void:
	if _sprint_trail.size() >= 2:
		for ti: int in range(_sprint_trail.size() - 1):
			var a_t: float = float(ti + 1) / float(_sprint_trail.size()) * 0.48
			draw_line(to_local(_sprint_trail[ti]), to_local(_sprint_trail[ti + 1]), Color(0.0, 0.94, 1.0, a_t), 3.2, true)
	for puff: Dictionary in _step_puffs:
		var t_p: float = clampf(float(puff["age"]) / maxf(float(puff["max_age"]), 0.01), 0.0, 1.0)
		var lp: Vector2 = to_local(puff["world"] as Vector2)
		var pr: float = lerpf(4.0, 14.0 if bool(puff["run"]) else 9.0, t_p)
		var pa: float = (1.0 - t_p) * (0.48 if bool(puff["run"]) else 0.30)
		draw_set_transform(lp, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, pr, 0.0, TAU, 16, Color(0.0, 1.0, 0.64, pa), 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var r: float = 20.0 * depth_scale_factor
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.5))
	if _shadow_sprite == null:
		draw_circle(Vector2.ZERO, r * maxf(0.55, 1.0 - jump_height / 180.0), Color(0.0, 0.0, 0.0, 0.42))
	if is_in_standby:
		var sb_ratio: float = 1.0 - clampf(_standby_timer / maxf(standby_duration, 0.1), 0.0, 1.0)
		draw_arc(Vector2.ZERO, r * 1.32, 0.0, TAU, 28, Color(0.96, 0.62, 0.04, 0.25), 2.4)
		draw_arc(Vector2.ZERO, r * 1.32, -PI * 0.5, -PI * 0.5 + TAU * sb_ratio, 28, Color("#F59E0B"), 3.4, true)
	elif direct_control_active:
		draw_arc(Vector2.ZERO, r * 1.35, 0.0, TAU, 28, Color("#00F0FF"), 2.6)
	elif is_selected:
		draw_arc(Vector2.ZERO, r * 1.25, 0.0, TAU, 28, Color("#00FFA3"), 2.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# مؤشر السلاح النشط والتصويب 360°
	var origin := Vector2(0.0, -19.0 * depth_scale_factor - jump_height)
	var w_col: Color = WEAPONS[active_weapon_index]["color"]
	if not is_in_standby:
		var barrel_len: float = 16.0 if active_weapon_index == 0 else (24.0 if active_weapon_index == 1 else 28.0)
		var barrel_w: float = 4.2 if active_weapon_index == 0 else (3.2 if active_weapon_index == 1 else 3.8)
		draw_line(origin + aim_direction * 6.0, origin + aim_direction * barrel_len, w_col, barrel_w, true)
		if direct_control_active:
			draw_line(origin + aim_direction * barrel_len, origin + aim_direction * 44.0, Color(w_col.r, w_col.g, w_col.b, 0.55), 1.8)
			draw_circle(origin + aim_direction * 44.0, 3.5, w_col)

	if _beam_timer > 0.0:
		var w_col2: Color = WEAPONS[active_weapon_index]["color"]
		var hit_pt: Vector2 = to_local(_beam_end_world) + Vector2(0.0, -16.0)
		if _last_fired_weapon_id == "baton":
			var ang: float = aim_direction.angle()
			draw_arc(origin, 48.0 * depth_scale_factor, ang - 0.9, ang + 0.9, 18, w_col2, 4.5, true)
			draw_arc(origin, 42.0 * depth_scale_factor, ang - 0.7, ang + 0.7, 14, Color.WHITE, 2.0, true)
		elif _last_fired_weapon_id == "laser":
			draw_line(origin, hit_pt, Color(w_col2.r, w_col2.g, w_col2.b, 0.42), 8.0, true)
			draw_line(origin, hit_pt, w_col2, 3.6, true)
			draw_line(origin, hit_pt, Color.WHITE, 1.4, true)
			draw_circle(hit_pt, 8.0, w_col2)
		else:
			draw_line(origin, hit_pt, w_col2, 3.0, true)
			draw_circle(hit_pt, 5.5, Color.WHITE)

	# شريط التزامن واسم السلاح عند التبديل
	var bw: float = 36.0 * depth_scale_factor
	var by: float = -48.0 * depth_scale_factor - jump_height
	var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
	draw_rect(Rect2(-bw * 0.5, by, bw, 4.0), Color(0.05, 0.08, 0.14, 0.85), true)
	draw_rect(Rect2(-bw * 0.5, by, bw * ratio, 4.0), Color("#F59E0B") if is_in_standby else Color("#00F0FF"), true)
	if _weapon_banner_timer > 0.0:
		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			draw_string(fnt, Vector2(-64.0, by - 6.0), str(WEAPONS[active_weapon_index]["name_ar"]), HORIZONTAL_ALIGNMENT_CENTER, 128.0, 11, w_col)
