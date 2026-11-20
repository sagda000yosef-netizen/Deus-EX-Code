class_name MotionRibbonTrail
extends Line2D

## Smooth Olympic motion ribbon trailing behind an active KineticBot.
## Uses top_level coordinates, a tapered width_curve (14px -> 0px), and a
## team-colored transparency gradient that gracefully fades out during Standby.

const MAX_TRAIL_POINTS: int = 8
const BASE_WIDTH: float = 9.0
const MIN_STEP_SQ: float = 9.0
const TELEPORT_RESET_SQ: float = 32400.0

var bot: KineticBot
var _last_team_id: int = -99


func _ready() -> void:
	bot = get_parent() as KineticBot
	top_level = true
	z_index = -1
	width = BASE_WIDTH
	joint_mode = Line2D.LINE_JOINT_ROUND
	begin_cap_mode = Line2D.LINE_CAP_ROUND
	end_cap_mode = Line2D.LINE_CAP_ROUND
	antialiased = true

	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	width_curve = curve

	gradient = Gradient.new()
	update_trail_palette()


func update_trail_palette() -> void:
	var team_id: int = bot.team_id if bot != null else 0
	_last_team_id = team_id
	var palette: Dictionary = TeamPalette.get_team_colors(team_id)
	var primary_color: Color = palette.get("primary", Color("#00F0FF")) as Color
	var glow_color: Color = palette.get("glow", primary_color) as Color

	if gradient == null:
		gradient = Gradient.new()
	while gradient.get_point_count() > 2:
		gradient.remove_point(gradient.get_point_count() - 1)
	if gradient.get_point_count() < 2:
		gradient.add_point(0.0, Color(glow_color.r, glow_color.g, glow_color.b, 0.35))
		gradient.add_point(1.0, Color(primary_color.r, primary_color.g, primary_color.b, 0.0))
	else:
		gradient.set_offset(0, 0.0)
		gradient.set_color(0, Color(glow_color.r, glow_color.g, glow_color.b, 0.35))
		gradient.set_offset(1, 1.0)
		gradient.set_color(1, Color(primary_color.r, primary_color.g, primary_color.b, 0.0))


func _process(delta: float) -> void:
	if bot == null or not is_instance_valid(bot):
		queue_free()
		return

	if bot.team_id != _last_team_id:
		update_trail_palette()

	if bot.is_in_standby or bot.is_benched:
		modulate.a = move_toward(modulate.a, 0.0, delta * 3.5)
		if get_point_count() > 0:
			remove_point(get_point_count() - 1)
		if modulate.a <= 0.02 and get_point_count() > 0:
			clear_points()
		return

	modulate.a = move_toward(modulate.a, 1.0, delta * 4.5)
	var current_pos: Vector2 = bot.global_position

	if get_point_count() == 0:
		add_point(current_pos, 0)
		return

	var head_dist_sq: float = current_pos.distance_squared_to(get_point_position(0))
	if head_dist_sq > TELEPORT_RESET_SQ:
		clear_points()
		add_point(current_pos, 0)
		return

	if head_dist_sq >= MIN_STEP_SQ:
		add_point(current_pos, 0)
		while get_point_count() > MAX_TRAIL_POINTS:
			remove_point(get_point_count() - 1)
	elif bot.velocity.length_squared() < 16.0 and get_point_count() > 1:
		remove_point(get_point_count() - 1)
