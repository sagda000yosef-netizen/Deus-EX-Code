class_name IsoGrid
extends RefCounted

## دوال رياضية بحتة للتحويل بين إحداثيات الشبكة الإيزومترية (tile coords) وإحداثيات العالم 2D.

const TILE_WIDTH: float = 96.0
const TILE_HEIGHT: float = 48.0
const HALF_W: float = TILE_WIDTH * 0.5
const HALF_H: float = TILE_HEIGHT * 0.5


static func grid_to_world(cell: Vector2i) -> Vector2:
	return Vector2(
		float(cell.x - cell.y) * HALF_W,
		float(cell.x + cell.y) * HALF_H
	)


static func world_to_grid(world_pos: Vector2) -> Vector2i:
	var fx: float = (world_pos.x / HALF_W + world_pos.y / HALF_H) * 0.5
	var fy: float = (world_pos.y / HALF_H - world_pos.x / HALF_W) * 0.5
	return Vector2i(roundi(fx), roundi(fy))


static func is_in_bounds(cell: Vector2i, map_size: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_size.x and cell.y < map_size.y


static func clamp_cell(cell: Vector2i, map_size: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(cell.x, 0, maxi(map_size.x - 1, 0)),
		clampi(cell.y, 0, maxi(map_size.y - 1, 0))
	)


static func compute_formation_offsets(unit_count: int, spacing: float = 52.0) -> Array[Vector2]:
	var offsets: Array[Vector2] = []
	if unit_count <= 0:
		return offsets
	if unit_count == 1:
		offsets.append(Vector2.ZERO)
		return offsets

	var cols: int = ceili(sqrt(float(unit_count)))
	var rows: int = ceili(float(unit_count) / float(cols))
	for i: int in range(unit_count):
		var col: int = i % cols
		var row: int = floori(float(i) / float(cols))
		var gx: float = (float(col) - float(cols - 1) * 0.5) * spacing
		var gy: float = (float(row) - float(rows - 1) * 0.5) * (spacing * 0.65)
		offsets.append(Vector2(gx, gy))
	return offsets
