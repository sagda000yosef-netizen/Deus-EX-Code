extends NavigationRegion2D

@export var world_bounds := Rect2(-1400.0, -100.0, 2800.0, 1500.0)
@export var obstacle_padding := 30.0


func _ready() -> void:
	if navigation_polygon == null:
		var poly: NavigationPolygon = NavigationPolygon.new()
		var rect: Rect2 = Rect2(Vector2(60.0, 60.0), Vector2(1030.0, 520.0))
		poly.add_outline(
			PackedVector2Array([
				rect.position,
				Vector2(rect.end.x, rect.position.y),
				rect.end,
				Vector2(rect.position.x, rect.end.y),
			])
		)
		poly.agent_radius = 18.0
		NavigationServer2D.bake_from_source_geometry_data(poly, NavigationMeshSourceGeometryData2D.new())
		navigation_polygon = poly
	_build_navigation_polygon()
	call_deferred("_build_navigation_polygon")


func _build_navigation_polygon() -> void:
	var polygon := NavigationPolygon.new()
	polygon.agent_radius = 18.0
	polygon.add_outline(
		PackedVector2Array(
			[
				world_bounds.position,
				Vector2(world_bounds.end.x, world_bounds.position.y),
				world_bounds.end,
				Vector2(world_bounds.position.x, world_bounds.end.y),
			]
		)
	)

	var obstacle_rects: Array[Rect2] = []
	for obstacle in get_tree().get_nodes_in_group("navigation_obstacles"):
		if not is_instance_valid(obstacle) or not obstacle.has_method("get_navigation_bounds"):
			continue

		var bounds: Rect2 = obstacle.call("get_navigation_bounds")
		obstacle_rects.append(bounds.grow(obstacle_padding))

	var merged_rects := _merge_overlapping_rects(obstacle_rects)
	var source_geometry := NavigationMeshSourceGeometryData2D.new()
	for bounds in merged_rects:
		source_geometry.add_obstruction_outline(
			PackedVector2Array(
				[
					Vector2(bounds.position.x, bounds.position.y),
					Vector2(bounds.position.x, bounds.end.y),
					bounds.end,
					Vector2(bounds.end.x, bounds.position.y),
				]
			)
		)

	NavigationServer2D.bake_from_source_geometry_data(polygon, source_geometry)
	navigation_polygon = polygon


func _merge_overlapping_rects(rects: Array[Rect2]) -> Array[Rect2]:
	var result := rects.duplicate()
	var merged := true
	while merged:
		merged = false
		for i in range(result.size()):
			for j in range(i + 1, result.size()):
				if result[i].intersects(result[j], true):
					result[i] = result[i].merge(result[j])
					result.remove_at(j)
					merged = true
					break
			if merged:
				break
	return result
