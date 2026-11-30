extends SceneTree

## اختبار نظام الملاحة A* — يتأكد أن الوحدات تجد مسارًا حول العوائق
## بدل أن تعلق في الخط المستقيم.

const NAV_GRID := preload("res://scripts/core/rts_navigation_grid.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var grid: RTSNavigationGrid = NAV_GRID.new(Vector2i(24, 24))
	if grid.get_map_size() != Vector2i(24, 24):
		_fail("Grid size mismatch")
		return
	if grid.is_baked():
		_fail("A fresh grid should not be baked yet")
		return

	# جدار أفقي كامل في الصف 12 يغطي الأعمدة 0..20، يترك ممرًا عند العمود 21
	for x: int in range(0, 21):
		grid.add_dynamic_block(Vector2i(x, 12))

	var from_cell := Vector2i(4, 6)
	var to_cell := Vector2i(4, 18)
	if not grid.is_cell_solid(Vector2i(10, 12)):
		_fail("The wall cells must be solid")
		return
	if grid.is_cell_solid(Vector2i(22, 12)):
		_fail("The corridor cell must stay walkable")
		return

	var path: Array[Vector2i] = grid.find_path_cells(from_cell, to_cell)
	if path.size() < 3:
		_fail("Expected a detour path around the wall, got %d waypoints" % path.size())
		return
	if path[0] != from_cell:
		_fail("Path must start at the origin cell")
		return
	if path[path.size() - 1] != to_cell:
		_fail("Path must end at the destination cell")
		return

	# لا يجوز أن يمرّ المسار عبر أي خلية من الجدار
	for c: Vector2i in path:
		if c.y == 12 and c.x <= 20:
			_fail("Path crosses the wall at %s" % str(c))
			return

	# يجب أن يمرّ عبر الممر المفتوح
	var passed_corridor: bool = false
	for c: Vector2i in path:
		if c.y == 12 and c.x >= 21:
			passed_corridor = true
			break
	if not passed_corridor:
		_fail("Path must route through the open corridor at column >= 21")
		return

	# هدف محظور: يجب أن يعود بأقرب خلية سالكة لا بمسار فارغ
	var blocked_goal := Vector2i(10, 12)
	var near: Vector2i = grid.find_nearest_walkable_cell(blocked_goal)
	if near == blocked_goal or grid.is_cell_solid(near):
		_fail("find_nearest_walkable_cell must leave a solid cell")
		return

	# إزالة العائق يجب أن تفتح الممر المباشر من جديد
	for x: int in range(0, 21):
		grid.remove_dynamic_block(Vector2i(x, 12))
	if grid.is_cell_solid(Vector2i(10, 12)):
		_fail("Removing the block must free the cell")
		return

	# تبسيط المسار: نقاط على استقامة واحدة تُدمج
	var straight: Array[Vector2] = [
		Vector2(0, 0), Vector2(10, 0), Vector2(20, 0), Vector2(20, 30),
	]
	var simplified: Array[Vector2] = RTSNavigationGrid.simplify_path(straight)
	if simplified.size() >= straight.size():
		_fail("simplify_path should collapse collinear points (got %d of %d)" % [simplified.size(), straight.size()])
		return

	print("PASS: navigation grid finds detours, blocks, frees cells, and simplifies paths.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	print("FAIL: " + message)
	quit(1)
