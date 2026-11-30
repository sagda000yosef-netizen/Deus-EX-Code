class_name CyberpunkSkybridgeBackground
extends Node2D

@export var backdrop_size: Vector2 = Vector2(1600.0, 648.0)
@export_range(8, 64, 1) var skyline_density: int = 38
@export_range(0, 180, 1) var rain_count: int = 72
@export var rain_speed: float = 420.0
@export var random_seed: int = 5031

var _random := RandomNumberGenerator.new()
var _buildings: Array[Rect2] = []
var _building_colors: Array[Color] = []
var _reflections: Array[Vector4] = []
var _rain_drops: Array[Vector3] = []


func _ready() -> void:
	_random.seed = random_seed
	_generate_skyline()
	_generate_reflections()
	_generate_rain()
	queue_redraw()


func _process(delta: float) -> void:
	for index: int in range(_rain_drops.size()):
		var drop: Vector3 = _rain_drops[index]
		drop.x -= drop.z * 0.045 * delta
		drop.y += drop.z * delta
		if drop.y > backdrop_size.y:
			drop.x = _random.randf_range(0.0, backdrop_size.x)
			drop.y = _random.randf_range(-48.0, -8.0)
			drop.z = _random.randf_range(0.72, 1.28)
		_rain_drops[index] = drop
	queue_redraw()


func _generate_skyline() -> void:
	_buildings.clear()
	_building_colors.clear()

	var x: float = backdrop_size.x * 0.32
	var skyline_floor: float = backdrop_size.y * 0.70
	while x < backdrop_size.x + 24.0 and _buildings.size() < skyline_density:
		var width: float = _random.randf_range(34.0, 86.0)
		var height: float = _random.randf_range(backdrop_size.y * 0.15, backdrop_size.y * 0.46)
		_buildings.append(Rect2(x, skyline_floor - height, width, height))
		_building_colors.append(
			Color("#10212B").lerp(Color("#1A3540"), _random.randf_range(0.0, 0.65))
		)
		x += width + _random.randf_range(8.0, 24.0)


func _generate_rain() -> void:
	_rain_drops.clear()
	for _index: int in range(rain_count):
		_rain_drops.append(
			Vector3(
				_random.randf_range(0.0, backdrop_size.x),
				_random.randf_range(0.0, backdrop_size.y),
				_random.randf_range(0.72, 1.28)
			)
		)


func _generate_reflections() -> void:
	_reflections.clear()
	for index: int in range(34):
		_reflections.append(
			Vector4(
				_random.randf_range(0.0, backdrop_size.x),
				_random.randf_range(backdrop_size.y * 0.80, backdrop_size.y * 0.98),
				_random.randf_range(12.0, 80.0),
				1.0 if index % 7 == 0 else 0.0
			)
		)


func _draw() -> void:
	if backdrop_size.x <= 0.0 or backdrop_size.y <= 0.0:
		return

	_draw_sky()
	_draw_skyline()
	_draw_industrial_canopy()
	_draw_skybridge()
	_draw_rain()


func _draw_sky() -> void:
	draw_rect(Rect2(Vector2.ZERO, backdrop_size), Color("#050A11"), true)
	var band_count: int = 28
	var band_height: float = backdrop_size.y * 0.70 / float(band_count)
	for band: int in range(band_count):
		var blend: float = float(band) / float(band_count - 1)
		var band_color: Color = Color("#08121D").lerp(Color("#31535A"), blend)
		draw_rect(
			Rect2(0.0, float(band) * band_height, backdrop_size.x, band_height + 1.0),
			band_color,
			true
		)
	draw_rect(
		Rect2(0.0, backdrop_size.y * 0.58, backdrop_size.x, backdrop_size.y * 0.15),
		Color(0.12, 0.40, 0.44, 0.16),
		true
	)


func _draw_skyline() -> void:
	for index: int in range(_buildings.size()):
		var building: Rect2 = _buildings[index]
		draw_rect(building, _building_colors[index], true)
		draw_rect(building, Color("#34515B"), false, 1.0)

		var columns: int = maxi(1, int(building.size.x / 14.0))
		var rows: int = maxi(1, int(building.size.y / 22.0))
		for row: int in range(rows):
			for column: int in range(columns):
				var pattern: int = (row * 13 + column * 7 + index * 5) % 17
				if pattern > 3:
					continue
				var window_color: Color = Color("#42D6DF", 0.55)
				if pattern == 0:
					window_color = Color("#F5AE65", 0.62)
				var window_rect := Rect2(
					building.position + Vector2(6.0 + column * 14.0, 8.0 + row * 22.0),
					Vector2(4.0, 7.0)
				)
				draw_rect(window_rect, window_color, true)

	draw_line(
		Vector2(backdrop_size.x * 0.30, backdrop_size.y * 0.70),
		Vector2(backdrop_size.x, backdrop_size.y * 0.70),
		Color("#65C8CC", 0.36),
		2.0,
		true
	)


func _draw_industrial_canopy() -> void:
	var canopy := PackedVector2Array([
		Vector2.ZERO,
		Vector2(backdrop_size.x * 0.76, 0.0),
		Vector2(backdrop_size.x * 0.61, backdrop_size.y * 0.25),
		Vector2(0.0, backdrop_size.y * 0.36),
	])
	draw_colored_polygon(canopy, Color("#080E15"))
	draw_polyline(
		PackedVector2Array([canopy[3], canopy[2], canopy[1]]),
		Color("#233A44"),
		4.0,
		true
	)
	draw_line(
		Vector2(0.0, backdrop_size.y * 0.34),
		Vector2(backdrop_size.x * 0.61, backdrop_size.y * 0.23),
		Color("#18C6D4", 0.76),
		3.0,
		true
	)

	for beam: int in range(1, 7):
		var x: float = backdrop_size.x * float(beam) / 8.0
		var top_point := Vector2(x, 4.0)
		var bottom_point := Vector2(x - backdrop_size.x * 0.09, backdrop_size.y * 0.29)
		draw_line(top_point, bottom_point, Color("#111D26"), 10.0, true)
		draw_line(top_point, bottom_point, Color("#344C54", 0.58), 1.5, true)

	for cable: int in range(3):
		var cable_y: float = backdrop_size.y * (0.13 + float(cable) * 0.045)
		draw_line(
			Vector2(backdrop_size.x * 0.20, cable_y),
			Vector2(backdrop_size.x * 0.82, cable_y + 18.0),
			Color("#02060B", 0.90),
			3.0,
			true
		)

	var left_facade := Rect2(0.0, backdrop_size.y * 0.31, backdrop_size.x * 0.18, backdrop_size.y * 0.44)
	draw_rect(left_facade, Color("#0B141C"), true)
	draw_rect(left_facade, Color("#243942", 0.72), false, 2.0)
	for panel: int in range(4):
		var panel_y: float = left_facade.position.y + 24.0 + float(panel) * 52.0
		draw_line(
			Vector2(12.0, panel_y),
			Vector2(left_facade.end.x - 12.0, panel_y - 4.0),
			Color("#40535A", 0.42),
			1.0,
			true
		)
	draw_line(
		Vector2(left_facade.end.x - 8.0, left_facade.position.y),
		Vector2(left_facade.end.x - 8.0, left_facade.end.y),
		Color("#F2B66F", 0.8),
		3.0,
		true
	)


func _draw_skybridge() -> void:
	var deck := PackedVector2Array([
		Vector2(0.0, backdrop_size.y * 0.75),
		Vector2(backdrop_size.x * 0.61, backdrop_size.y * 0.61),
		Vector2(backdrop_size.x, backdrop_size.y * 0.67),
		Vector2(backdrop_size.x, backdrop_size.y),
		Vector2(0.0, backdrop_size.y),
	])
	draw_colored_polygon(deck, Color("#0A1119"))
	draw_polyline(
		PackedVector2Array([deck[0], deck[1], deck[2]]),
		Color("#32C7D2", 0.66),
		3.0,
		true
	)

	var rail_start := Vector2(backdrop_size.x * 0.58, backdrop_size.y * 0.62)
	var rail_end := Vector2(backdrop_size.x, backdrop_size.y * 0.67)
	draw_line(rail_start, rail_end, Color("#263B44"), 7.0, true)
	draw_line(rail_start + Vector2(0.0, 17.0), rail_end + Vector2(0.0, 17.0), Color("#7A9B9D", 0.62), 2.0, true)
	for support: int in range(9):
		var ratio: float = float(support) / 8.0
		var x: float = lerpf(rail_start.x, rail_end.x, ratio)
		var y: float = lerpf(rail_start.y, rail_end.y, ratio)
		draw_line(Vector2(x, y), Vector2(x, y + 34.0), Color("#263B44"), 2.0, true)

	for seam: int in range(1, 15):
		var x: float = backdrop_size.x * float(seam) / 15.0
		var y: float = lerpf(backdrop_size.y * 0.74, backdrop_size.y * 0.67, x / backdrop_size.x)
		draw_line(
			Vector2(x, y + 8.0),
			Vector2(x - backdrop_size.x * 0.08, backdrop_size.y),
			Color("#24313A", 0.48),
			1.2,
			true
		)

	for reflection: Vector4 in _reflections:
		var reflection_color := Color("#28C7D2", 0.13)
		if reflection.w > 0.5:
			reflection_color = Color("#E6A65C", 0.13)
		draw_line(
			Vector2(reflection.x, reflection.y),
			Vector2(reflection.x + reflection.z, reflection.y - 2.0),
			reflection_color,
			2.0,
			true
		)


func _draw_rain() -> void:
	for drop: Vector3 in _rain_drops:
		var start := Vector2(drop.x, drop.y)
		var length: float = 9.0 + drop.z * 8.0
		draw_line(
			start,
			start + Vector2(-4.0, length),
			Color(0.56, 0.83, 0.91, 0.24),
			1.0,
			true
		)
