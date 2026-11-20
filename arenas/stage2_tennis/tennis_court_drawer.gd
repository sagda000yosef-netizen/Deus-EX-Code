class_name TennisCourtDrawer
extends Node2D

## Stage 2: Clean Olympic Cyber-Tennis Reflex Court Renderer & Center Energy Net.
## Draws standard Olympic tennis baselines, doubles/singles sidelines, service boxes,
## and constructs a center energy net barrier that blocks bots while letting the ball pass.

const OUT_OF_BOUNDS_COLOR: Color = Color("#07111E")
const COURT_SURFACE_COLOR: Color = Color("#0D2137")
const LINE_COLOR: Color = Color("#FFFFFF")
const NET_CYAN: Color = Color("#00F0FF")
const COURT_RECT: Rect2 = Rect2(Vector2(60.0, 60.0), Vector2(1032.0, 520.0))

@export var court_rect: Rect2 = COURT_RECT

var _net_body: StaticBody2D
var _pulse_phase: float = 0.0


func _ready() -> void:
	z_index = -9
	_build_center_net_barrier()
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_phase += delta * 4.0
	queue_redraw()


func _build_center_net_barrier() -> void:
	_net_body = get_node_or_null("CenterEnergyNetBarrier") as StaticBody2D
	if _net_body == null:
		_net_body = StaticBody2D.new()
		_net_body.name = "CenterEnergyNetBarrier"
		add_child(_net_body)

	var center_x: float = court_rect.position.x + court_rect.size.x * 0.5
	var center_y: float = court_rect.position.y + court_rect.size.y * 0.5
	_net_body.position = Vector2(center_x, center_y)
	_net_body.collision_layer = 1
	_net_body.collision_mask = 0

	if _net_body.get_node_or_null("NetShape") == null:
		var shape_node: CollisionShape2D = CollisionShape2D.new()
		shape_node.name = "NetShape"
		var rect_shape: RectangleShape2D = RectangleShape2D.new()
		rect_shape.size = Vector2(12.0, court_rect.size.y + 40.0)
		shape_node.shape = rect_shape
		_net_body.add_child(shape_node)


func _draw() -> void:
	# Quiet out-of-bounds surround
	draw_rect(court_rect.grow(520.0), OUT_OF_BOUNDS_COLOR, true)

	# 2.5D extruded court foundation slab & drop shadow
	draw_rect(Rect2(court_rect.position + Vector2(8.0, 20.0), court_rect.size), Color(0.01, 0.02, 0.05, 0.72), true)
	var court_curb: Rect2 = Rect2(Vector2(court_rect.position.x, court_rect.end.y), Vector2(court_rect.size.x, 16.0))
	draw_rect(court_curb, Color("#0E2240"), true)
	draw_rect(court_curb, Color(0.0, 0.85, 1.0, 0.30), false, 1.5)

	# Crisp Olympic Blue tennis surface
	draw_rect(court_rect, COURT_SURFACE_COLOR, true)

	var x_left: float = court_rect.position.x
	var x_right: float = court_rect.end.x
	var y_top: float = court_rect.position.y
	var y_bottom: float = court_rect.end.y
	var center_x: float = x_left + court_rect.size.x * 0.5
	var center_y: float = y_top + court_rect.size.y * 0.5

	var alley_inset: float = 52.0
	var singles_top: float = y_top + alley_inset
	var singles_bottom: float = y_bottom - alley_inset
	var service_offset_x: float = court_rect.size.x * 0.258
	var service_left_x: float = center_x - service_offset_x
	var service_right_x: float = center_x + service_offset_x

	# Bright 3px white Olympic court lines: Baselines & Doubles Sidelines
	draw_rect(court_rect, LINE_COLOR, false, 3.0)

	# Singles Sidelines
	draw_line(Vector2(x_left, singles_top), Vector2(x_right, singles_top), LINE_COLOR, 3.0, true)
	draw_line(Vector2(x_left, singles_bottom), Vector2(x_right, singles_bottom), LINE_COLOR, 3.0, true)

	# Left and Right Service Lines
	draw_line(Vector2(service_left_x, singles_top), Vector2(service_left_x, singles_bottom), LINE_COLOR, 3.0, true)
	draw_line(Vector2(service_right_x, singles_top), Vector2(service_right_x, singles_bottom), LINE_COLOR, 3.0, true)

	# Center Service Line & Baseline Center Marks
	draw_line(Vector2(service_left_x, center_y), Vector2(service_right_x, center_y), LINE_COLOR, 3.0, true)
	draw_line(Vector2(x_left, center_y), Vector2(x_left + 18.0, center_y), LINE_COLOR, 3.0, true)
	draw_line(Vector2(x_right - 18.0, center_y), Vector2(x_right, center_y), LINE_COLOR, 3.0, true)

	# Subtle side alleys shading for visual court clarity
	draw_rect(Rect2(Vector2(x_left, y_top), Vector2(court_rect.size.x, alley_inset)), Color(1.0, 1.0, 1.0, 0.03), true)
	draw_rect(Rect2(Vector2(x_left, singles_bottom), Vector2(court_rect.size.x, alley_inset)), Color(1.0, 1.0, 1.0, 0.03), true)

	# Glowing Center Energy Net (x = 576) + 2.5D ground drop shadow
	var net_top: Vector2 = Vector2(center_x, y_top - 10.0)
	var net_bottom: Vector2 = Vector2(center_x, y_bottom + 10.0)
	draw_line(net_top + Vector2(7.0, 9.0), net_bottom + Vector2(7.0, 9.0), Color(0.0, 0.0, 0.0, 0.42), 8.0, true)
	var pulse: float = 0.72 + 0.28 * sin(_pulse_phase)
	draw_line(net_top, net_bottom, Color(NET_CYAN.r, NET_CYAN.g, NET_CYAN.b, 0.26 * pulse), 10.0, true)
	draw_line(net_top, net_bottom, Color(NET_CYAN.r, NET_CYAN.g, NET_CYAN.b, 0.85), 3.0, true)
	draw_line(net_top, net_bottom, Color(1.0, 1.0, 1.0, 0.72), 1.2, true)

	# 2.5D Net Posts with grounded base shadows
	for post_pos: Vector2 in [net_top, net_bottom]:
		draw_circle(post_pos + Vector2(4.0, 7.0), 8.5, Color(0.01, 0.02, 0.05, 0.6))
		draw_circle(post_pos, 7.5, Color(0.05, 0.09, 0.16, 0.96))
		draw_arc(post_pos, 7.5, 0.0, TAU, 24, NET_CYAN, 2.0, true)
		draw_circle(post_pos, 3.0, Color.WHITE)
