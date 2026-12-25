class_name RTSCombatUnit
extends CharacterBody2D

## وحدة قتال وحركة إيزومترية (CharacterBody2D) لنظام DEUS EX CODE.
## - تدعم عرض Sprite2D حقيقي للأصول الشفافة في assets/processed/deus/ مع fallback نظيف.
## - تتبع قواعد AGENTS.md: sync_level (0..100) + STANDBY 5 ثوانٍ + فصل كامل عن RTSCombatBrain.

signal sync_changed(unit: Node2D, current_sync: float, max_sync: float)
signal standby_changed(unit: Node2D, is_standby: bool)
signal selection_changed(unit: Node2D, selected: bool)
signal gait_changed(unit: Node2D, new_gait: int)

const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")
const LOCOMOTION_SCRIPT := preload("res://scripts/units/rts_locomotion_animator.gd")
const VFX := preload("res://scripts/managers/rts_visual_fx.gd")
const DIFFICULTY := preload("res://scripts/core/rts_difficulty.gd")
const THEATER_DIPLO := preload("res://scripts/core/rts_theater_diplomacy.gd")
const SENTINEL_FRAMES_PATH: String = "res://data/animations/sentinel_sprite_frames.tres"

enum FacingQuadrant {
	SE,
	SW,
	NE,
	NW,
}

const QUADRANT_NAMES: Array[String] = ["SE", "SW", "NE", "NW"]
const FACTION_ACCENT_COLORS: Dictionary = {
	"deus": Color("#00D4FF"),
	"ares": Color("#EF4444"),
	"gaia": Color("#00FFA3"),
	"oracle": Color("#B388FF"),
	"prometheus": Color("#FBBF24"),
}

@export var unit_data: Resource = null
@export var faction_id: String = "deus"
@export var visual_faction_id: String = ""
@export var player_controlled_faction: String = "deus"
@export var sprite_path: String = ""
@export var back_sprite_path: String = ""
@export var native_faces_right: bool = true
@export var sprite_scale: float = 0.085
@export var custom_sprite_scale: float = 0.0
@export var sprite_offset_y: float = -10.0
@export var attack_range: float = 195.0
@export var attack_disruption: float = 18.0
@export var attack_cooldown: float = 0.95

var sync_level: float = 100.0
var max_sync: float = 100.0
var standby_duration: float = 5.0
var is_in_standby: bool = false
var is_selected: bool = false
var control_group_id: int = -1
var permanent_neutralize_on_zero: bool = false
var is_running: bool = false
var current_gait: int = 0
@export var run_speed_multiplier: float = 1.42

## حالات الحرب الإلكترونية (Phase 3 Cyber Warfare)
var emp_disabled_timer: float = 0.0
var override_timer: float = 0.0
var _original_faction_id: String = ""
var is_cloaked: bool = false
var scan_reveal_timer: float = 0.0

var _standby_timer: float = 0.0
var _desired_velocity: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2(1.0, 0.5).normalized()
var _order_target: Vector2 = Vector2.ZERO
var _has_order_target: bool = false
var _locomotion: RefCounted = null
var _loc_state: Dictionary = {}
var _step_puffs: Array[Dictionary] = []
var _sprint_trail: Array[Vector2] = []
var _trail_timer: float = 0.0
var _beam_target_world: Vector2 = Vector2.ZERO
var _beam_timer: float = 0.0
var _beam_is_laser: bool = false
var _recoil_offset: Vector2 = Vector2.ZERO
var _muzzle_flash_timer: float = 0.0
var _volley_counter: int = 0
var _burst_shots_left: int = 0
var _burst_timer: float = 0.0
var _burst_target: Node2D = null
var facing_quadrant: int = FacingQuadrant.SE
var _front_tex: Texture2D = null
var _back_tex: Texture2D = null
var _back_sprite_path_resolved: String = ""
var _back_tex_attempted: bool = false
var _quad_textures: Dictionary = {}
var _front_norm_scale: float = 0.085
var _back_norm_scale: float = 0.085
var _quad_norm_scales: Dictionary = {}
var _active_norm_scale: float = 0.085
var _base_tint: Color = Color.WHITE
var _target_tilt_rad: float = 0.0
var _sprite: Sprite2D = null
var _shadow_sprite: Sprite2D = null
var _fx_mat: ShaderMaterial = null
var _anim_sprite: AnimatedSprite2D = null
var _attack_anim_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _base_anim_scale: float = 0.30
var _collision_shape: CollisionShape2D = null
var _cached_y_bounds: Vector2 = Vector2.ZERO
var _has_cached_y_bounds: bool = false
var _redraw_accum: float = 0.0
var _last_shader_flash: float = -1.0
var _last_shader_standby: float = -1.0
var _last_depth_y: float = INF
var _idle_anim_accum: float = 0.0
var _cached_data_ref: Resource = null
var _cached_move_speed: float = 170.0
var _cached_accel: float = 950.0
var _cached_unit_class: String = "infantry_robot"
var _did_initial_slide: bool = false


class TankShellFX:
	extends Node2D

	var target_node: Node2D = null
	var target_pos: Vector2 = Vector2.ZERO
	var speed: float = 560.0
	var disruption: float = 32.0
	var splash_radius: float = 48.0
	var owner_faction: String = "deus"
	var shell_color: Color = Color("#F59E0B")
	var _vel_dir: Vector2 = Vector2.RIGHT
	var _impacted: bool = false
	var _blast_timer: float = 0.0

	func _process(delta: float) -> void:
		if _impacted:
			_blast_timer -= delta
			if _blast_timer <= 0.0:
				queue_free()
				return
			queue_redraw()
			return

		if target_node != null and is_instance_valid(target_node):
			target_pos = target_node.global_position + Vector2(0.0, -10.0)
		var to_t: Vector2 = target_pos - global_position
		var dist: float = to_t.length()
		if dist > 0.01:
			_vel_dir = to_t / dist
		var step: float = speed * delta
		if dist <= step + 8.0:
			global_position = target_pos
			_detonate()
		else:
			global_position += _vel_dir * step
		queue_redraw()

	func _detonate() -> void:
		_impacted = true
		_blast_timer = 0.24
		var tree: SceneTree = get_tree()
		if tree != null:
			VFX.spawn_explosion_burst(get_parent(), global_position, shell_color, splash_radius)
			var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
			if deck != null and deck.has_method("play_sfx_at"):
				deck.call("play_sfx_at", "tank_impact", global_position)
			var visited: Dictionary = {}
			var scan_groups: Array[String] = [
				"faction_deus",
				"faction_ares",
				"faction_gaia",
				"faction_oracle",
				"faction_prometheus",
				"rts_units",
			]
			for grp: String in scan_groups:
				if grp == "faction_" + owner_faction:
					continue
				for n: Variant in tree.get_nodes_in_group(grp):
					if not is_instance_valid(n) or not (n is Node2D):
						continue
					var u := n as Node2D
					var uid: int = u.get_instance_id()
					if visited.has(uid):
						continue
					visited[uid] = true
					if str(u.get("faction_id")) == owner_faction or bool(u.get("is_in_standby")):
						continue
					if not THEATER_DIPLO.are_factions_hostile_in_tree(tree, owner_faction, str(u.get("faction_id"))):
						continue
					var d: float = u.global_position.distance_to(global_position)
					if u == target_node:
						if u.has_method("apply_sync_disruption"):
							u.call("apply_sync_disruption", disruption)
					elif d <= splash_radius:
						if u.has_method("apply_sync_disruption"):
							u.call("apply_sync_disruption", disruption * 0.45)

	func _draw() -> void:
		if _impacted:
			var t: float = 1.0 - clampf(_blast_timer / 0.24, 0.0, 1.0)
			var r: float = lerpf(10.0, splash_radius, t)
			var a: float = 1.0 - t
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(shell_color.r, shell_color.g, shell_color.b, a * 0.85), 3.0)
			draw_circle(Vector2.ZERO, r * 0.38, Color(1.0, 0.92, 0.65, a * 0.75))
			return
		draw_line(-_vel_dir * 16.0, _vel_dir * 6.0, Color(shell_color.r, shell_color.g, shell_color.b, 0.55), 5.0, true)
		draw_circle(Vector2.ZERO, 4.2, shell_color)
		draw_circle(Vector2.ZERO, 2.0, Color.WHITE)


class PulseBoltFX:
	extends Node2D

	var target_node: Node2D = null
	var target_pos: Vector2 = Vector2.ZERO
	var speed: float = 720.0
	var disruption: float = 7.0
	var bolt_color: Color = Color("#00F0FF")
	var _vel_dir: Vector2 = Vector2.RIGHT

	func _process(delta: float) -> void:
		if target_node != null and is_instance_valid(target_node):
			target_pos = target_node.global_position + Vector2(0.0, -10.0)
		var to_t: Vector2 = target_pos - global_position
		var dist: float = to_t.length()
		if dist > 0.01:
			_vel_dir = to_t / dist
		var step: float = speed * delta
		if dist <= step + 8.0:
			if target_node != null and is_instance_valid(target_node) and not bool(target_node.get("is_in_standby")):
				if target_node.has_method("apply_sync_disruption"):
					target_node.call("apply_sync_disruption", disruption)
			queue_free()
			return
		global_position += _vel_dir * step
		queue_redraw()

	func _draw() -> void:
		draw_line(-_vel_dir * 14.0, _vel_dir * 5.0, bolt_color, 2.8, true)
		draw_circle(Vector2.ZERO, 2.6, Color.WHITE)


func _ready() -> void:
	add_to_group("rts_units")
	add_to_group("faction_" + faction_id)
	collision_layer = 2
	collision_mask = 1 | 2
	if unit_data != null:
		_refresh_unit_data_cache()
		max_sync = float(unit_data.get("max_sync"))
		standby_duration = float(unit_data.get("standby_duration"))
		var u_class: String = _cached_unit_class
		if u_class == "medium_tank":
			sprite_scale = 0.11
			attack_range = 285.0
			attack_disruption = 32.0
			attack_cooldown = 1.35
			run_speed_multiplier = 1.25
		elif u_class == "recon":
			sprite_scale = 0.078
			attack_range = 210.0
			attack_disruption = 14.0
			attack_cooldown = 0.78
			run_speed_multiplier = 1.32
		else:
			sprite_scale = 0.085
			attack_range = 230.0
			attack_disruption = 20.0
			attack_cooldown = 0.88
			run_speed_multiplier = 1.42
	if custom_sprite_scale > 0.0:
		sprite_scale = custom_sprite_scale
	if faction_id != "deus":
		max_sync = roundf(max_sync * DIFFICULTY.get_enemy_sync_mult())
		attack_disruption *= DIFFICULTY.get_enemy_disruption_mult()
	sync_level = max_sync
	_locomotion = LOCOMOTION_SCRIPT.new()
	_ensure_collider()
	_setup_sprite()
	queue_redraw()


func _ensure_collider() -> void:
	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = get_collision_radius()
	_collision_shape.shape = circle
	add_child(_collision_shape)


func _get_sentinel_base_tint() -> Color:
	return Color(1.0, 0.62, 0.56, 1.0) if max_sync > 110.0 else Color(1.0, 0.76, 0.76, 1.0)


func _resolve_visual_role() -> String:
	var tag: String = (sprite_path + " " + get_unit_id()).to_lower()
	var u_cls: String = get_unit_class()
	if tag.contains("helicopter") or tag.contains("medevac"):
		return "helicopter"
	if tag.contains("drone"):
		return "drone"
	if tag.contains("champion") or tag.contains("heavy_mech") or u_cls == "heavy" or max_sync >= 140.0:
		return "champion"
	if u_cls == "medium_tank" or tag.contains("tank") or tag.contains("vehicle"):
		return "medium_tank"
	if tag.contains("trooper") or tag.contains("combat_bot") or tag.contains("assault_bot") or u_cls == "infantry_robot":
		return "trooper"
	if u_cls == "recon" or u_cls == "support":
		return "drone"
	return "trooper"


func _setup_sprite() -> void:
	var sel_r: float = get_selection_radius()
	_shadow_sprite = VFX.attach_contact_shadow(self, sel_r * 2.1, sel_r * 1.05, Vector2(0.0, 10.0))
	if _fx_mat == null:
		_fx_mat = VFX.create_entity_material(_get_accent_color())
	if sprite_path.is_empty():
		if faction_id == "ares" and ResourceLoader.exists(SENTINEL_FRAMES_PATH):
			var sf: SpriteFrames = load(SENTINEL_FRAMES_PATH) as SpriteFrames
			if sf != null:
				_anim_sprite = AnimatedSprite2D.new()
				_anim_sprite.name = "SentinelAnimatedSprite"
				_anim_sprite.sprite_frames = sf
				_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_base_anim_scale = 0.41 if max_sync > 110.0 else 0.35
				_anim_sprite.scale = Vector2(_base_anim_scale, _base_anim_scale)
				_anim_sprite.position = Vector2(0.0, -24.0)
				_anim_sprite.modulate = _get_sentinel_base_tint()
				_anim_sprite.material = _fx_mat
				_anim_sprite.play("idle")
				add_child(_anim_sprite)
		return
	if not ResourceLoader.exists(sprite_path):
		return
	var tex: Texture2D = load(sprite_path) as Texture2D
	if tex == null:
		return
	_front_tex = tex
	var back_p: String = back_sprite_path
	if back_p.is_empty() and sprite_path.ends_with(".png"):
		back_p = sprite_path.replace(".png", "_back.png")
	_back_sprite_path_resolved = back_p
	_back_tex_attempted = false

	var role: String = _resolve_visual_role()
	_front_norm_scale = DEPTH_PERSP.compute_role_scale(_front_tex, role)
	_back_norm_scale = _front_norm_scale
	_active_norm_scale = _front_norm_scale

	_quad_textures.clear()
	_quad_norm_scales.clear()
	if sprite_path.ends_with(".png"):
		var quad_suffixes: Dictionary = {
			FacingQuadrant.SE: "_se.png",
			FacingQuadrant.SW: "_sw.png",
			FacingQuadrant.NE: "_ne.png",
			FacingQuadrant.NW: "_nw.png",
		}
		for q_key: int in quad_suffixes.keys():
			var qp: String = sprite_path.replace(".png", str(quad_suffixes[q_key]))
			if ResourceLoader.exists(qp):
				var qt: Texture2D = load(qp) as Texture2D
				if qt != null:
					_quad_textures[q_key] = qt
					_quad_norm_scales[q_key] = DEPTH_PERSP.compute_role_scale(qt, role)

	_sprite = Sprite2D.new()
	_sprite.name = "UnitSprite"
	_sprite.texture = _front_tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.scale = Vector2(_active_norm_scale, _active_norm_scale)
	_sprite.position = Vector2(0.0, sprite_offset_y)
	_sprite.modulate = _base_tint
	_sprite.material = _fx_mat
	add_child(_sprite)
	_apply_facing_visual(_facing)


func get_unit_id() -> String:
	return str(unit_data.get("unit_id")) if unit_data != null else "unit"


func get_display_name_ar() -> String:
	return str(unit_data.get("display_name_ar")) if unit_data != null else "وحدة"


func _refresh_unit_data_cache() -> void:
	_cached_data_ref = unit_data
	if unit_data == null:
		_cached_move_speed = 170.0
		_cached_accel = 950.0
		_cached_unit_class = "infantry_robot"
		return
	_cached_move_speed = float(unit_data.get("move_speed"))
	_cached_accel = float(unit_data.get("acceleration"))
	_cached_unit_class = str(unit_data.get("unit_class"))


func get_unit_class() -> String:
	if unit_data != _cached_data_ref:
		_refresh_unit_data_cache()
	return _cached_unit_class


func get_move_speed() -> float:
	if unit_data != _cached_data_ref:
		_refresh_unit_data_cache()
	return _cached_move_speed


func get_effective_move_speed() -> float:
	var base: float = get_move_speed()
	return base * run_speed_multiplier if is_running else base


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


func get_acceleration() -> float:
	if unit_data != _cached_data_ref:
		_refresh_unit_data_cache()
	return _cached_accel


func get_collision_radius() -> float:
	return float(unit_data.get("collision_radius")) if unit_data != null else 15.0


func get_selection_radius() -> float:
	return float(unit_data.get("selection_radius")) if unit_data != null else 24.0


func is_player_owned() -> bool:
	return faction_id == player_controlled_faction


func set_selected(selected: bool) -> void:
	if not is_player_owned():
		return
	if is_selected == selected:
		return
	is_selected = selected
	selection_changed.emit(self, is_selected)
	queue_redraw()


func set_base_tint(c: Color) -> void:
	_base_tint = c
	if _sprite != null and not is_in_standby:
		_apply_facing_visual(_facing)


func get_facing_quadrant_name() -> String:
	if facing_quadrant >= 0 and facing_quadrant < QUADRANT_NAMES.size():
		return QUADRANT_NAMES[facing_quadrant]
	return "SE"


func _ensure_back_texture() -> void:
	if _back_tex_attempted:
		return
	_back_tex_attempted = true
	if not _back_sprite_path_resolved.is_empty() and ResourceLoader.exists(_back_sprite_path_resolved):
		_back_tex = load(_back_sprite_path_resolved) as Texture2D
		if _back_tex != null:
			_back_norm_scale = DEPTH_PERSP.compute_role_scale(_back_tex, _resolve_visual_role())


func has_back_angle_texture() -> bool:
	_ensure_back_texture()
	return _back_tex != null or _quad_textures.has(FacingQuadrant.NE) or _quad_textures.has(FacingQuadrant.NW)


func _get_accent_color() -> Color:
	var key: String = (visual_faction_id if not visual_faction_id.is_empty() else faction_id).to_lower()
	return FACTION_ACCENT_COLORS.get(key, Color("#00D4FF")) as Color


func _apply_facing_visual(dir: Vector2) -> void:
	var was_right: bool = facing_quadrant == FacingQuadrant.SE or facing_quadrant == FacingQuadrant.NE
	var was_back: bool = facing_quadrant == FacingQuadrant.NE or facing_quadrant == FacingQuadrant.NW
	var is_right: bool = was_right if absf(dir.x) <= 0.08 else (dir.x >= 0.0)
	var is_back: bool = was_back if absf(dir.y) <= 0.12 else (dir.y < 0.0)

	if is_back:
		facing_quadrant = FacingQuadrant.NE if is_right else FacingQuadrant.NW
	else:
		facing_quadrant = FacingQuadrant.SE if is_right else FacingQuadrant.SW

	if _sprite != null:
		var prev_norm_scale: float = _active_norm_scale
		if _quad_textures.has(facing_quadrant):
			_sprite.texture = _quad_textures[facing_quadrant] as Texture2D
			_sprite.flip_h = false
			_active_norm_scale = float(_quad_norm_scales.get(facing_quadrant, _front_norm_scale))
		else:
			if facing_quadrant == FacingQuadrant.NE or facing_quadrant == FacingQuadrant.NW:
				_ensure_back_texture()
			_sprite.flip_h = (not is_right) if native_faces_right else is_right
			if _back_tex != null and _front_tex != null:
				_sprite.texture = _back_tex if is_back else _front_tex
				_active_norm_scale = _back_norm_scale if is_back else _front_norm_scale
			elif _front_tex != null:
				_sprite.texture = _front_tex
				_active_norm_scale = _front_norm_scale

		if not is_equal_approx(_active_norm_scale, prev_norm_scale):
			_last_depth_y = -999999.0
			var min_y: float = _cached_y_bounds.x if _has_cached_y_bounds else -60.0
			var max_y: float = _cached_y_bounds.y if _has_cached_y_bounds else 2300.0
			DEPTH_PERSP.apply_to_visual(_sprite, _active_norm_scale, global_position.y, min_y, max_y)

		var pitch_mag: float = 0.075 if get_unit_class() == "medium_tank" else 0.045
		if facing_quadrant == FacingQuadrant.NE or facing_quadrant == FacingQuadrant.SW:
			_target_tilt_rad = -pitch_mag
		else:
			_target_tilt_rad = pitch_mag

		if not is_in_standby:
			var needs_depth_shade: bool = is_back and _back_tex == null and not _quad_textures.has(facing_quadrant)
			_sprite.modulate = _base_tint.darkened(0.08) if needs_depth_shade else _base_tint

	if _anim_sprite != null and absf(dir.x) > 0.08:
		_anim_sprite.flip_h = not is_right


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
		_apply_facing_visual(_facing)


func _play_unit_sfx(sfx_key: String, world_pos: Vector2) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var deck: Node = tree.get_first_node_in_group("rts_audio_deck")
	if deck != null and deck.has_method("play_sfx_at"):
		deck.call("play_sfx_at", sfx_key, world_pos)


func _spawn_tank_shell(target_unit: Node2D) -> void:
	var parent_layer: Node = get_parent()
	if parent_layer == null:
		return
	var shell := TankShellFX.new()
	shell.global_position = global_position + Vector2(0.0, -14.0) + _facing * 20.0
	shell.target_node = target_unit
	shell.target_pos = target_unit.global_position + Vector2(0.0, -10.0)
	shell.disruption = attack_disruption
	shell.owner_faction = faction_id
	shell.shell_color = _get_accent_color() if not visual_faction_id.is_empty() else (Color("#F59E0B") if faction_id == "deus" else Color("#FF5252"))
	parent_layer.add_child(shell)


func _spawn_pulse_bolt(target_unit: Variant, bolt_disruption: float) -> void:
	var parent_layer: Node = get_parent()
	if parent_layer == null or not is_instance_valid(target_unit) or not (target_unit is Node2D):
		return
	var target_2d: Node2D = target_unit as Node2D
	var bolt := PulseBoltFX.new()
	bolt.global_position = global_position + Vector2(0.0, -10.0) + _facing * 14.0
	bolt.target_node = target_2d
	bolt.target_pos = target_2d.global_position + Vector2(0.0, -10.0)
	bolt.disruption = bolt_disruption
	bolt.bolt_color = _get_accent_color() if not visual_faction_id.is_empty() else (Color("#00F0FF") if faction_id == "deus" else Color("#FF4D4D"))
	parent_layer.add_child(bolt)
	_play_unit_sfx("rapid_shot", global_position)


func fire_pulse_at(target_unit: Variant) -> void:
	if is_in_standby or not is_instance_valid(target_unit) or not (target_unit is Node2D):
		return
	var target_2d: Node2D = target_unit as Node2D
	var dir: Vector2 = target_2d.global_position - global_position
	var dist: float = dir.length()
	if dir.length_squared() > 1.0:
		_facing = dir.normalized()
		_apply_facing_visual(_facing)

	_attack_anim_timer = 0.22
	var u_class: String = get_unit_class()
	if u_class == "medium_tank":
		_recoil_offset = -_facing * 6.0
		_muzzle_flash_timer = 0.12
		_spawn_tank_shell(target_2d)
		_play_unit_sfx("tank_cannon", global_position)
		queue_redraw()
		return

	_volley_counter += 1
	if dist > attack_range * 0.65 or (_volley_counter % 2 == 0):
		_beam_target_world = target_2d.global_position
		_beam_is_laser = true
		_beam_timer = 0.22
		if target_2d.has_method("apply_sync_disruption"):
			target_2d.call("apply_sync_disruption", attack_disruption)
		_play_unit_sfx("laser_beam", global_position)
	else:
		_burst_target = target_2d
		_burst_shots_left = 3
		_burst_timer = 0.0
	queue_redraw()


func apply_sync_disruption(amount: float) -> void:
	if is_in_standby or amount <= 0.0:
		return
	sync_level = maxf(0.0, sync_level - amount)
	_hit_flash_timer = 0.18
	VFX.spawn_impact_burst(get_parent(), global_position + Vector2(0.0, -12.0), Color("#FF8A65") if faction_id == "deus" else Color("#00F0FF"), 8, 95.0)
	sync_changed.emit(self, sync_level, max_sync)
	if sync_level <= 0.0:
		_enter_standby()
	_sync_shader_params()
	queue_redraw()


func restore_sync(amount: float) -> void:
	if is_in_standby or amount <= 0.0 or sync_level >= max_sync:
		return
	sync_level = minf(max_sync, sync_level + amount)
	sync_changed.emit(self, sync_level, max_sync)
	queue_redraw()


func repair_sync(amount: float) -> void:
	restore_sync(amount)


func apply_emp_disable(duration: float) -> void:
	if duration <= 0.0 or is_in_standby:
		return
	emp_disabled_timer = maxf(emp_disabled_timer, duration)
	_desired_velocity = Vector2.ZERO
	_burst_shots_left = 0
	_burst_target = null
	velocity = Vector2.ZERO
	VFX.spawn_standby_ring_burst(get_parent(), global_position, Color("#38BDF8"))
	queue_redraw()


func is_emp_disabled() -> bool:
	return emp_disabled_timer > 0.0


func apply_neural_override(new_faction: String, duration: float) -> bool:
	if is_in_standby or duration <= 0.0 or new_faction.is_empty():
		return false
	if new_faction == faction_id and override_timer <= 0.0:
		return false
	if _original_faction_id.is_empty():
		_original_faction_id = faction_id
	remove_from_group("faction_" + faction_id)
	faction_id = new_faction
	add_to_group("faction_" + faction_id)
	override_timer = maxf(override_timer, duration)
	var brain: Node = get_node_or_null("RTSAvatarBrain")
	if brain != null:
		brain.set("target_enemy", null)
		brain.call("issue_stop_order")
	VFX.spawn_standby_ring_burst(get_parent(), global_position, Color("#F472B6"))
	queue_redraw()
	return true


func _restore_neural_override() -> void:
	if _original_faction_id.is_empty():
		return
	remove_from_group("faction_" + faction_id)
	faction_id = _original_faction_id
	_original_faction_id = ""
	add_to_group("faction_" + faction_id)
	var brain: Node = get_node_or_null("RTSAvatarBrain")
	if brain != null:
		brain.set("target_enemy", null)
		brain.call("issue_stop_order")
	queue_redraw()


func is_overridden() -> bool:
	return override_timer > 0.0


func reveal_from_cloak(duration: float) -> void:
	if duration <= 0.0:
		return
	scan_reveal_timer = maxf(scan_reveal_timer, duration)
	_sync_cloak_visual()
	queue_redraw()


func is_currently_cloaked() -> bool:
	return is_cloaked and scan_reveal_timer <= 0.0


func _sync_cloak_visual() -> void:
	var a: float = 0.38 if is_currently_cloaked() else 1.0
	if _sprite != null:
		_sprite.modulate.a = a
	if _anim_sprite != null:
		_anim_sprite.modulate.a = a


func _enter_standby() -> void:
	is_in_standby = true
	is_running = false
	current_gait = 0
	if _locomotion != null:
		_locomotion.call("reset")
	_sprint_trail.clear()
	_standby_timer = standby_duration
	_desired_velocity = Vector2.ZERO
	_has_order_target = false
	_burst_shots_left = 0
	_burst_target = null
	velocity = Vector2.ZERO
	if _sprite != null and _fx_mat == null:
		_sprite.modulate = Color(0.55, 0.62, 0.72, 0.72)
	if _anim_sprite != null:
		if _fx_mat == null:
			_anim_sprite.modulate = Color(0.48, 0.54, 0.65, 0.65)
		_anim_sprite.speed_scale = 1.0
		if _anim_sprite.is_playing():
			_anim_sprite.pause()
	VFX.spawn_standby_ring_burst(get_parent(), global_position, Color("#F59E0B"))
	gait_changed.emit(self, 0)
	standby_changed.emit(self, true)
	queue_redraw()


func _exit_standby() -> void:
	is_in_standby = false
	sync_level = max_sync
	if _sprite != null:
		_sprite.modulate = _base_tint
		_apply_facing_visual(_facing)
	if _anim_sprite != null:
		_anim_sprite.modulate = _get_sentinel_base_tint()
	VFX.spawn_standby_ring_burst(get_parent(), global_position, _get_accent_color())
	_sync_shader_params()
	sync_changed.emit(self, sync_level, max_sync)
	standby_changed.emit(self, false)
	queue_redraw()


func _sync_shader_params() -> void:
	if _fx_mat == null:
		return
	var flash_v: float = clampf(_hit_flash_timer / 0.18, 0.0, 1.0)
	var sb_v: float = 1.0 if is_in_standby else 0.0
	if not is_equal_approx(flash_v, _last_shader_flash):
		_last_shader_flash = flash_v
		_fx_mat.set_shader_parameter("hit_flash", flash_v)
	if not is_equal_approx(sb_v, _last_shader_standby):
		_last_shader_standby = sb_v
		_fx_mat.set_shader_parameter("standby_amount", sb_v)


func _physics_process(delta: float) -> void:
	if scan_reveal_timer > 0.0:
		scan_reveal_timer = maxf(0.0, scan_reveal_timer - delta)
		if scan_reveal_timer <= 0.0:
			_sync_cloak_visual()
	if override_timer > 0.0:
		override_timer = maxf(0.0, override_timer - delta)
		if override_timer <= 0.0:
			_restore_neural_override()
	if emp_disabled_timer > 0.0:
		emp_disabled_timer = maxf(0.0, emp_disabled_timer - delta)

	if _beam_timer > 0.0:
		_beam_timer = maxf(0.0, _beam_timer - delta)
		queue_redraw()
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
		queue_redraw()
	_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	_sync_shader_params()
	if _recoil_offset.length_squared() > 0.01:
		_recoil_offset = _recoil_offset.move_toward(Vector2.ZERO, 28.0 * delta)
	else:
		_recoil_offset = Vector2.ZERO

	if is_in_standby:
		_burst_shots_left = 0
		velocity = Vector2.ZERO
		if _sprite != null:
			_sprite.rotation = lerpf(_sprite.rotation, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		if _anim_sprite != null:
			_base_anim_scale = 0.41 if max_sync > 110.0 else 0.35
			DEPTH_PERSP.apply_to_visual_in_stage(_anim_sprite, _base_anim_scale, global_position.y, self)
		if not permanent_neutralize_on_zero:
			_standby_timer -= delta
			if _standby_timer <= 0.0:
				_exit_standby()
			else:
				queue_redraw()
		return

	if emp_disabled_timer > 0.0:
		_burst_shots_left = 0
		_desired_velocity = Vector2.ZERO
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if _burst_shots_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			if _burst_target != null and is_instance_valid(_burst_target) and not bool(_burst_target.get("is_in_standby")):
				_spawn_pulse_bolt(_burst_target, attack_disruption / 3.0)
				_burst_shots_left -= 1
				_burst_timer = 0.075
			else:
				_burst_shots_left = 0

	var is_moving_now: bool = (
		not _did_initial_slide
		or velocity.length_squared() > 0.01
		or _desired_velocity.length_squared() > 0.01
	)
	_did_initial_slide = true
	if is_moving_now:
		velocity = velocity.move_toward(_desired_velocity, get_acceleration() * delta)
		move_and_slide()
	else:
		velocity = Vector2.ZERO

	var spd_now: float = velocity.length()
	var is_active_motion: bool = spd_now > 1.0 or not _step_puffs.is_empty() or not _sprint_trail.is_empty()
	_idle_anim_accum += delta
	var run_locomotion: bool = is_active_motion or _idle_anim_accum >= 0.08 or _loc_state.is_empty()
	if run_locomotion:
		var loc_dt: float = delta if is_active_motion else _idle_anim_accum
		_idle_anim_accum = 0.0
		if _locomotion == null:
			_locomotion = LOCOMOTION_SCRIPT.new()
		var prev_gait: int = current_gait
		_locomotion.call("step_into", _loc_state, loc_dt, spd_now, get_move_speed(), is_running, _facing.x, get_unit_class())
		current_gait = int(_loc_state.get("gait", 0))
		if current_gait != prev_gait:
			gait_changed.emit(self, current_gait)

		if bool(_loc_state.get("footstep_triggered", false)):
			_step_puffs.append({
				"world": global_position + Vector2(-_facing.x * 4.0, 6.0),
				"age": 0.0,
				"max_age": 0.34 if current_gait == 2 else 0.24,
				"run": current_gait == 2,
			})
		for i: int in range(_step_puffs.size() - 1, -1, -1):
			var p: Dictionary = _step_puffs[i]
			p["age"] = float(p["age"]) + loc_dt
			if float(p["age"]) >= float(p["max_age"]):
				_step_puffs.remove_at(i)

		if current_gait == 2:
			_trail_timer -= loc_dt
			if _trail_timer <= 0.0:
				_trail_timer = 0.045
				_sprint_trail.append(global_position + Vector2(0.0, -10.0))
				if _sprint_trail.size() > 6:
					_sprint_trail.remove_at(0)
		elif not _sprint_trail.is_empty():
			_sprint_trail.remove_at(0)

		var bob_y: float = float(_loc_state.get("bob_y", 0.0))
		var sway_x: float = float(_loc_state.get("sway_x", 0.0))
		var gait_rot: float = float(_loc_state.get("rotation_rad", 0.0))
		var sm: Vector2 = _loc_state.get("scale_mult", Vector2.ONE) as Vector2
		var anim_spd: float = float(_loc_state.get("anim_speed_scale", 1.0))

		if not _has_cached_y_bounds and is_inside_tree():
			_cached_y_bounds = DEPTH_PERSP.resolve_stage_y_bounds(self)
			_has_cached_y_bounds = true
		var stage_min_y: float = _cached_y_bounds.x if _has_cached_y_bounds else -60.0
		var stage_max_y: float = _cached_y_bounds.y if _has_cached_y_bounds else 2300.0
		var y_moved: bool = absf(global_position.y - _last_depth_y) > 0.5
		if y_moved:
			_last_depth_y = global_position.y

		if _sprite != null:
			if y_moved or sm != Vector2.ONE:
				DEPTH_PERSP.apply_to_visual(_sprite, _active_norm_scale, global_position.y, stage_min_y, stage_max_y)
				_sprite.scale = Vector2(_sprite.scale.x * sm.x, _sprite.scale.y * sm.y)
			_sprite.position = Vector2(sway_x, sprite_offset_y + bob_y) + _recoil_offset
			var base_tilt: float = _target_tilt_rad if velocity.length_squared() > 9.0 else 0.0
			_sprite.rotation = lerpf(_sprite.rotation, base_tilt * 0.4 + gait_rot, clampf(14.0 * loc_dt, 0.0, 1.0))
		if _anim_sprite != null:
			_base_anim_scale = 0.41 if max_sync > 110.0 else 0.35
			if y_moved or sm != Vector2.ONE:
				DEPTH_PERSP.apply_to_visual(_anim_sprite, _base_anim_scale, global_position.y, stage_min_y, stage_max_y)
				_anim_sprite.scale = Vector2(_anim_sprite.scale.x * sm.x, _anim_sprite.scale.y * sm.y)
			_anim_sprite.position = Vector2(sway_x, -24.0 + bob_y)
			_anim_sprite.rotation = lerpf(_anim_sprite.rotation, gait_rot, clampf(14.0 * loc_dt, 0.0, 1.0))
			_anim_sprite.speed_scale = anim_spd
			_update_sentinel_animation()

	_redraw_accum += delta
	var need_redraw: bool = (
		is_selected
		or spd_now > 1.0
		or _beam_timer > 0.0
		or _muzzle_flash_timer > 0.0
		or _hit_flash_timer > 0.0
		or not _step_puffs.is_empty()
		or not _sprint_trail.is_empty()
		or _redraw_accum >= 0.35
	)
	if need_redraw:
		_redraw_accum = 0.0
		queue_redraw()


func _update_sentinel_animation() -> void:
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = _anim_sprite.sprite_frames
	_anim_sprite.modulate = Color(1.0, 0.36, 0.36, 1.0) if _hit_flash_timer > 0.0 else _get_sentinel_base_tint()
	var moving_vertical: bool = velocity.length_squared() > 20.0 and absf(velocity.y) > absf(velocity.x) * 1.1
	_anim_sprite.flip_h = false if moving_vertical else (_facing.x < -0.1)

	var target_anim: StringName = &"idle"
	if _attack_anim_timer > 0.0 and sf.has_animation(&"strike"):
		target_anim = &"strike"
	elif velocity.length_squared() > 20.0:
		if velocity.y < -20.0 and absf(velocity.y) > absf(velocity.x) * 1.1 and sf.has_animation(&"back"):
			target_anim = &"back"
		elif velocity.y > 20.0 and absf(velocity.y) > absf(velocity.x) * 1.1 and sf.has_animation(&"front"):
			target_anim = &"front"
		elif sf.has_animation(&"walk"):
			target_anim = &"walk"

	if _anim_sprite.animation != target_anim:
		_anim_sprite.play(target_anim)
	elif not _anim_sprite.is_playing():
		_anim_sprite.play(target_anim)


func _draw() -> void:
	var primary: Color = unit_data.get("primary_color") if unit_data != null else Color("#00D4FF")
	var trim: Color = unit_data.get("trim_color") if unit_data != null else Color("#F8FAFC")
	var sel_r: float = get_selection_radius()

	if is_selected and not is_in_standby:
		draw_arc(Vector2.ZERO, attack_range, 0.0, TAU, 48, Color(0.0, 0.85, 1.0, 0.14), 1.2)
	if is_selected and _has_order_target and not is_in_standby:
		var lt: Vector2 = to_local(_order_target)
		draw_line(Vector2.ZERO, lt, Color(0.0, 0.94, 1.0, 0.45), 1.8)
		draw_circle(lt, 4.0, Color("#00F0FF"))

	# ظل وحلقة التحديد ومؤشر زاوية الاتجاه لكل الفصائل
	var accent_col: Color = _get_accent_color()
	if _sprint_trail.size() >= 2:
		for ti: int in range(_sprint_trail.size() - 1):
			var alpha_t: float = float(ti + 1) / float(_sprint_trail.size()) * 0.42
			draw_line(to_local(_sprint_trail[ti]), to_local(_sprint_trail[ti + 1]), Color(accent_col.r, accent_col.g, accent_col.b, alpha_t), 3.0, true)

	for puff: Dictionary in _step_puffs:
		var t_p: float = clampf(float(puff["age"]) / maxf(float(puff["max_age"]), 0.01), 0.0, 1.0)
		var lp: Vector2 = to_local(puff["world"] as Vector2)
		var pr: float = lerpf(4.0, 14.0 if bool(puff["run"]) else 9.0, t_p)
		var pa: float = (1.0 - t_p) * (0.48 if bool(puff["run"]) else 0.30)
		draw_set_transform(lp, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, pr, 0.0, TAU, 16, Color(accent_col.r, accent_col.g, accent_col.b, pa), 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var sh_scale: float = float(_loc_state.get("shadow_scale", 1.0))
	if _shadow_sprite != null:
		var sw_px: float = sel_r * 2.1 * sh_scale
		_shadow_sprite.scale = Vector2(sw_px / 64.0, (sw_px * 0.5) / 64.0)
	draw_set_transform(Vector2(0.0, 10.0), 0.0, Vector2(1.0, 0.5))
	if _shadow_sprite == null:
		draw_circle(Vector2.ZERO, sel_r * 0.9 * sh_scale, Color(0.0, 0.0, 0.0, 0.36))
	if is_in_standby and not permanent_neutralize_on_zero:
		var sb_ratio: float = 1.0 - clampf(_standby_timer / maxf(standby_duration, 0.1), 0.0, 1.0)
		draw_arc(Vector2.ZERO, sel_r * 1.15, 0.0, TAU, 28, Color(0.96, 0.62, 0.04, 0.25), 2.2)
		draw_arc(Vector2.ZERO, sel_r * 1.15, -PI * 0.5, -PI * 0.5 + TAU * sb_ratio, 28, Color("#F59E0B"), 3.2, true)
	if not is_in_standby and _facing.length_squared() > 0.01:
		var iso_dir := Vector2(_facing.x, _facing.y * 2.0).normalized()
		var side_v := Vector2(-iso_dir.y, iso_dir.x)
		var r_head: float = sel_r * 1.15
		var tip: Vector2 = iso_dir * (r_head + 7.0)
		var wing_l: Vector2 = iso_dir * (r_head - 2.0) + side_v * 5.0
		var wing_r: Vector2 = iso_dir * (r_head - 2.0) - side_v * 5.0
		draw_colored_polygon(PackedVector2Array([tip, wing_l, wing_r]), Color(accent_col.r, accent_col.g, accent_col.b, 0.85))
	if is_selected:
		draw_arc(Vector2.ZERO, sel_r * 1.18, 0.0, TAU, 28, Color("#00FFA3"), 2.8)
	elif faction_id == "ares":
		draw_arc(Vector2.ZERO, sel_r * 1.05, 0.0, TAU, 28, Color(0.94, 0.27, 0.27, 0.65), 2.0)
	elif not visual_faction_id.is_empty():
		draw_arc(Vector2.ZERO, sel_r * 1.05, 0.0, TAU, 28, Color(accent_col.r, accent_col.g, accent_col.b, 0.58), 1.8)
	if emp_disabled_timer > 0.0:
		draw_arc(Vector2.ZERO, sel_r * 1.32, 0.0, TAU, 24, Color(0.22, 0.74, 0.97, 0.85), 2.4)
		draw_arc(Vector2.ZERO, sel_r * 0.85, 0.2, TAU * 0.75, 18, Color(0.70, 0.53, 1.0, 0.85), 2.0)
	if override_timer > 0.0:
		draw_arc(Vector2.ZERO, sel_r * 1.45, 0.0, TAU, 28, Color(0.96, 0.45, 0.71, 0.88), 2.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# رسم fallback إذا لم يتوفر Sprite2D أو AnimatedSprite2D
	if _sprite == null and _anim_sprite == null:
		var body_col: Color = Color("#64748B") if is_in_standby else primary
		draw_rect(Rect2(-12.0, -18.0, 24.0, 22.0), body_col, true)
		draw_rect(Rect2(-12.0, -18.0, 24.0, 22.0), trim, false, 1.8)
		draw_circle(Vector2(0.0, -21.0), 6.0, body_col.lightened(0.2))
		draw_line(Vector2(0.0, -8.0), Vector2(0.0, -8.0) + _facing * 18.0, Color("#FF5252") if faction_id == "ares" else Color("#00F0FF"), 2.6)

	# وميض فوهة مدفع الدبابة
	if _muzzle_flash_timer > 0.0:
		var muzzle_pos: Vector2 = Vector2(0.0, -14.0) + _facing * 22.0
		draw_circle(muzzle_pos, 9.0, Color(1.0, 0.72, 0.18, 0.78))
		draw_circle(muzzle_pos, 4.5, Color(1.0, 0.98, 0.82, 0.95))

	# شعاع الليزر ثنائي النواة
	if _beam_timer > 0.0:
		var beam_col: Color = _get_accent_color()
		if visual_faction_id.is_empty():
			if _beam_is_laser and faction_id == "deus":
				beam_col = Color("#00FFA3")
			else:
				beam_col = Color("#00F0FF") if faction_id == "deus" else Color("#FF4D4D")
		var p_start := Vector2(0.0, -10.0)
		var p_end: Vector2 = to_local(_beam_target_world) + Vector2(0.0, -10.0)
		draw_line(p_start, p_end, Color(beam_col.r, beam_col.g, beam_col.b, 0.45), 6.5, true)
		draw_line(p_start, p_end, beam_col, 3.0, true)
		draw_line(p_start, p_end, Color.WHITE, 1.2, true)
		draw_circle(p_end, 7.0, beam_col)
		draw_circle(p_end, 3.0, Color.WHITE)

	# شريط التزامن sync_level
	var bar_w: float = 36.0
	var bar_y: float = -34.0
	var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w, 4.0), Color(0.05, 0.08, 0.14, 0.85), true)
	var bar_col: Color = Color("#F59E0B")
	if not is_in_standby:
		if not visual_faction_id.is_empty():
			bar_col = _get_accent_color()
		else:
			bar_col = Color("#00FFA3") if faction_id == "deus" else Color("#EF4444")
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 4.0), bar_col, true)
