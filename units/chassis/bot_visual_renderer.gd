class_name BotVisualRenderer
extends Node2D

## Procedural 2D Cyber-Olympics unit renderer.
## Uses smooth circles, antialiased arcs, curved aero-wings, and rounded capsules
## with zero pentagons or hexagons.

const MAX_TRAIL_POINTS: int = 16
const TRAIL_SAMPLE_INTERVAL: float = 0.045
const CRESCENT_SAMPLES: int = 16
const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")

@export var avatar_id: String = "architect"
@export var team_id: int = 0
@export var sync_level: float = 100.0
@export var max_sync: float = 100.0
@export var is_standby: bool = false
@export var is_selected: bool = false
@export var is_shielded: bool = false
@export var is_overclocked: bool = false
@export var carried_data: int = 0

var _anim_time: float = 0.0
var _trail_timer: float = 0.0
var _world_trail: Array[Vector2] = []
var _last_world_pos: Vector2 = Vector2.ZERO
var _drone_texture: Texture2D


func _ready() -> void:
	_last_world_pos = global_position
	_drone_texture = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_DRONE)
	queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta
	_trail_timer += delta
	if _trail_timer >= TRAIL_SAMPLE_INTERVAL:
		_trail_timer = 0.0
		var moved_sq: float = global_position.distance_squared_to(_last_world_pos)
		_last_world_pos = global_position
		if moved_sq > 9.0:
			_world_trail.push_front(global_position)
			if _world_trail.size() > MAX_TRAIL_POINTS:
				_world_trail.pop_back()
		elif not _world_trail.is_empty():
			_world_trail.pop_back()
	queue_redraw()


func set_render_state(
	new_avatar_id: String,
	new_team_id: int,
	new_sync: float,
	new_max_sync: float,
	standby: bool
) -> void:
	avatar_id = new_avatar_id
	team_id = new_team_id
	sync_level = new_sync
	max_sync = maxf(new_max_sync, 1.0)
	is_standby = standby
	queue_redraw()


func _draw() -> void:
	var colors: Dictionary = TeamPalette.get_team_colors(team_id)
	var primary: Color = colors["primary"] as Color
	var secondary: Color = colors["secondary"] as Color
	var glow: Color = colors["glow"] as Color

	# 2.5D grounded drop shadow & underside extruded chassis ring (always angled screen-downward)
	var shadow_offset: Vector2 = Vector2(3.0, 12.0).rotated(-global_rotation)
	draw_set_transform(shadow_offset, 0.0, Vector2(1.0, 0.65))
	draw_circle(Vector2.ZERO, 20.0, Color(0.01, 0.02, 0.05, 0.56))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var base_depth_offset: Vector2 = Vector2(0.0, 5.0).rotated(-global_rotation)
	draw_circle(base_depth_offset, 14.0, Color(0.05, 0.09, 0.16, 0.88))

	_draw_light_trail(glow, primary)
	_draw_sync_ring(primary, glow)
	_draw_status_auras(primary, glow)

	match avatar_id:
		"ghost":
			_draw_ghost_crescent(primary, secondary, glow)
		"dynamo":
			_draw_dynamo_capsule(primary, secondary, glow)
		"spider":
			_draw_spider(primary, secondary, glow)
		"scorpion":
			_draw_scorpion(primary, secondary, glow)
		_:
			_draw_architect_gyro(primary, secondary, glow)

	if _drone_texture != null:
		var sprite_col: Color = primary.lerp(Color.WHITE, 0.72)
		sprite_col.a = 0.45 if is_standby else 0.92
		draw_texture_rect(_drone_texture, Rect2(Vector2(-20.0, -20.0), Vector2(40.0, 40.0)), false, sprite_col)

	if carried_data > 0:
		draw_circle(Vector2(-15.0, -14.0), 4.0, Color(1.0, 0.88, 0.25, 0.95))
		draw_arc(Vector2(-15.0, -14.0), 6.0, 0.0, TAU, 16, Color(1.0, 0.96, 0.6, 0.6), 1.2, true)


func _draw_light_trail(glow: Color, primary: Color) -> void:
	if _world_trail.size() < 2:
		return
	var total: int = _world_trail.size()
	for i in range(total - 1):
		var fade: float = 1.0 - float(i) / float(total)
		var p_a: Vector2 = to_local(_world_trail[i])
		var p_b: Vector2 = to_local(_world_trail[i + 1])
		var line_width: float = 5.0 if avatar_id == "ghost" else 3.2
		if avatar_id == "spider":
			line_width = 4.0
		line_width *= fade
		var col: Color = primary.lerp(glow, 0.5)
		col.a = fade * (0.68 if avatar_id == "ghost" else (0.52 if avatar_id == "spider" else 0.42))
		draw_line(p_a, p_b, col, line_width, true)
		if avatar_id in ["ghost", "spider"] and i % 2 == 0:
			draw_circle(p_a, 2.8 * fade, Color(glow.r, glow.g, glow.b, fade * 0.65))


func _draw_sync_ring(primary: Color, glow: Color) -> void:
	var base_ring_col: Color = Color(primary.r, primary.g, primary.b, 0.16)
	draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 48, base_ring_col, 2.5, true)

	if is_standby:
		var pulse_alpha: float = 0.30 + 0.35 * (0.5 + 0.5 * sin(_anim_time * 3.0))
		var standby_col: Color = Color(1.0, 0.76, 0.25, pulse_alpha)
		draw_arc(Vector2.ZERO, 24.0, _anim_time * 0.9, _anim_time * 0.9 + PI * 1.45, 48, standby_col, 3.0, true)
	else:
		var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
		if ratio > 0.01:
			var sync_col: Color = primary.lerp(glow, 0.35)
			sync_col.a = 0.45 + 0.50 * ratio
			draw_arc(Vector2.ZERO, 24.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, sync_col, 3.0, true)

	if is_selected:
		draw_arc(Vector2.ZERO, 29.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.88), 1.8, true)


func _draw_status_auras(primary: Color, glow: Color) -> void:
	if is_shielded:
		var shield_col: Color = Color(glow.r, glow.g, glow.b, 0.65)
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 48, shield_col, 2.2, true)
	if is_overclocked:
		var oc_col: Color = Color(primary.r, primary.g, primary.b, 0.75)
		draw_arc(Vector2.ZERO, 21.0, -_anim_time * 5.0, -_anim_time * 5.0 + PI * 1.1, 24, oc_col, 2.2, true)


func _draw_architect_gyro(primary: Color, secondary: Color, glow: Color) -> void:
	# Glowing circular core
	draw_circle(Vector2.ZERO, 14.5, Color(glow.r, glow.g, glow.b, 0.16))
	draw_circle(Vector2.ZERO, 9.5, secondary)
	draw_circle(Vector2.ZERO, 6.8, primary)
	draw_circle(Vector2.ZERO, 3.2, Color(1.0, 1.0, 1.0, 0.95))

	# Outer counter-rotating orbital arcs
	var outer_rot: float = _anim_time * 2.1
	draw_arc(Vector2.ZERO, 17.5, outer_rot, outer_rot + PI * 0.72, 32, primary, 2.4, true)
	draw_arc(Vector2.ZERO, 17.5, outer_rot + PI, outer_rot + PI * 1.72, 32, primary, 2.4, true)

	# Inner opposite-rotating orbital arcs
	var inner_rot: float = -_anim_time * 3.0
	draw_arc(Vector2.ZERO, 13.0, inner_rot, inner_rot + PI * 0.65, 24, glow, 2.0, true)
	draw_arc(Vector2.ZERO, 13.0, inner_rot + PI, inner_rot + PI * 1.65, 24, glow, 2.0, true)

	# Sleek laser direction pointer (+X)
	draw_line(Vector2(8.0, 0.0), Vector2(21.5, 0.0), Color(glow.r, glow.g, glow.b, 0.9), 2.4, true)
	draw_circle(Vector2(21.5, 0.0), 2.8, Color.WHITE)


func _draw_ghost_crescent(primary: Color, secondary: Color, glow: Color) -> void:
	# Smooth curved aero-crescent wing computed without angular polygons
	var crescent_pts: PackedVector2Array = PackedVector2Array()
	for i in range(CRESCENT_SAMPLES + 1):
		var t: float = lerpf(-1.0, 1.0, float(i) / float(CRESCENT_SAMPLES))
		var x: float = 19.0 - 27.0 * (t * t)
		var y: float = 17.0 * t
		crescent_pts.append(Vector2(x, y))
	for j in range(CRESCENT_SAMPLES, -1, -1):
		var t: float = lerpf(-1.0, 1.0, float(j) / float(CRESCENT_SAMPLES))
		var x: float = 5.0 - 13.0 * (t * t)
		var y: float = 17.0 * t
		crescent_pts.append(Vector2(x, y))

	draw_circle(Vector2(2.0, 0.0), 15.0, Color(glow.r, glow.g, glow.b, 0.14))
	draw_colored_polygon(crescent_pts, Color(secondary.r, secondary.g, secondary.b, 0.92))
	var outline: PackedVector2Array = crescent_pts.duplicate()
	outline.append(crescent_pts[0])
	draw_polyline(outline, primary, 2.2, true)

	# Forward sensor cockpit
	draw_circle(Vector2(6.0, 0.0), 5.0, primary)
	draw_circle(Vector2(7.0, 0.0), 2.4, Color.WHITE)


func _draw_dynamo_capsule(primary: Color, secondary: Color, glow: Color) -> void:
	var cap_offset: float = 7.5
	var cap_radius: float = 10.5

	# Rotating segmented kinetic energy halo
	var rot: float = _anim_time * 1.8
	for seg in range(4):
		var start_a: float = rot + float(seg) * (TAU * 0.25)
		draw_arc(Vector2.ZERO, 19.5, start_a, start_a + 0.95, 20, Color(glow.r, glow.g, glow.b, 0.8), 2.2, true)

	# Smooth rounded capsule body (two end-cap circles + central band)
	draw_circle(Vector2(-cap_offset, 0.0), cap_radius, secondary)
	draw_circle(Vector2(cap_offset, 0.0), cap_radius, secondary)
	draw_rect(Rect2(-cap_offset, -cap_radius, cap_offset * 2.0, cap_radius * 2.0), secondary, true)

	# Capsule smooth outer rim
	draw_arc(Vector2(-cap_offset, 0.0), cap_radius, PI * 0.5, PI * 1.5, 24, primary, 2.2, true)
	draw_arc(Vector2(cap_offset, 0.0), cap_radius, -PI * 0.5, PI * 0.5, 24, primary, 2.2, true)
	draw_line(Vector2(-cap_offset, -cap_radius), Vector2(cap_offset, -cap_radius), primary, 2.2, true)
	draw_line(Vector2(-cap_offset, cap_radius), Vector2(cap_offset, cap_radius), primary, 2.2, true)

	# Twin circular turbines + forward directional core
	draw_circle(Vector2(-6.5, 0.0), 5.2, Color(glow.r, glow.g, glow.b, 0.28))
	draw_arc(Vector2(-6.5, 0.0), 5.2, 0.0, TAU, 24, glow, 1.8, true)
	draw_circle(Vector2(6.5, 0.0), 5.5, primary)
	draw_circle(Vector2(7.5, 0.0), 2.6, Color.WHITE)


func _draw_spider(primary: Color, secondary: Color, glow: Color) -> void:
	_draw_arthropod_legs(primary, secondary, glow, 22.0, 9.0)

	draw_circle(Vector2(-4.0, 0.0), 12.0, Color(glow.r, glow.g, glow.b, 0.16))
	draw_circle(Vector2(-5.0, 0.0), 9.5, secondary)
	draw_arc(Vector2(-5.0, 0.0), 9.5, 0.0, TAU, 32, primary, 2.0, true)
	draw_circle(Vector2(5.0, 0.0), 8.0, secondary)
	draw_circle(Vector2(7.0, 0.0), 5.0, primary)

	for eye_y: float in [-3.0, 3.0]:
		draw_circle(Vector2(11.0, eye_y), 2.7, glow)
		draw_circle(Vector2(11.8, eye_y), 1.2, Color.WHITE)


func _draw_scorpion(primary: Color, secondary: Color, glow: Color) -> void:
	var tail_end: Vector2 = Vector2(-1.0, -28.0 + sin(_anim_time * 2.0) * 1.5)
	var tail_points: PackedVector2Array = PackedVector2Array()
	for i in range(21):
		var t: float = float(i) / 20.0
		var one_minus_t: float = 1.0 - t
		var point: Vector2 = (
			one_minus_t * one_minus_t * one_minus_t * Vector2(-8.0, -3.0)
			+ 3.0 * one_minus_t * one_minus_t * t * Vector2(-18.0, -8.0)
			+ 3.0 * one_minus_t * t * t * Vector2(-18.0, -23.0)
			+ t * t * t * tail_end
		)
		tail_points.append(point)
	draw_polyline(tail_points, secondary, 5.0, true)
	draw_polyline(tail_points, primary, 2.0, true)
	for joint_index in [5, 10, 15]:
		draw_circle(tail_points[joint_index], 3.2, secondary)
		draw_circle(tail_points[joint_index], 1.3, glow)
	draw_circle(tail_end, 5.0, primary)
	draw_circle(tail_end, 2.3, glow)

	_draw_arthropod_legs(primary, secondary, glow, 17.0, 6.0)

	for side: float in [-1.0, 1.0]:
		var claw_root: Vector2 = Vector2(7.0, side * 4.0)
		var claw_joint: Vector2 = Vector2(15.0, side * 8.0)
		var claw_tip: Vector2 = Vector2(21.0, side * 4.5)
		draw_line(claw_root, claw_joint, secondary, 4.0, true)
		draw_line(claw_joint, claw_tip, primary, 3.0, true)
		draw_line(claw_joint, Vector2(20.0, side * 11.0), glow, 2.0, true)
		draw_circle(claw_joint, 2.5, glow)

	draw_circle(Vector2(-7.0, 0.0), 9.0, secondary)
	draw_arc(Vector2(-7.0, 0.0), 9.0, 0.0, TAU, 32, primary, 2.0, true)
	draw_circle(Vector2(1.0, 0.0), 7.0, secondary)
	draw_circle(Vector2(8.0, 0.0), 5.0, primary)
	for eye_y: float in [-2.0, 2.0]:
		draw_circle(Vector2(11.0, eye_y), 2.0, glow)


func _draw_arthropod_legs(
	primary: Color, secondary: Color, glow: Color, reach: float, stride: float
) -> void:
	for side: float in [-1.0, 1.0]:
		for leg_index in range(4):
			var root_x: float = -7.0 + float(leg_index) * 4.5
			var leg_phase: float = sin(_anim_time * 5.0 + float(leg_index) * 0.8) * 1.2
			var root: Vector2 = Vector2(root_x, side * 5.0)
			var knee: Vector2 = Vector2(
				root_x + (float(leg_index) - 1.5) * 2.5,
				side * (reach * 0.62 + leg_phase)
			)
			var foot: Vector2 = Vector2(
				root_x + (float(leg_index) - 1.5) * stride,
				side * (reach + leg_phase)
			)
			draw_line(root, knee, secondary, 3.6, true)
			draw_line(knee, foot, primary, 2.6, true)
			draw_circle(knee, 2.2, glow)
