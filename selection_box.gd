extends Node2D

@export var player_team_id: int = 1

var dragging = false
var drag_start = Vector2.ZERO
var drag_end = Vector2.ZERO
var selected_units: Array[Node2D] = []

# عنصر واجهة المستخدم لعرض عدد الوحدات
var counter_label: Label


func _ready() -> void:
	# إنشاء طبقة واجهة رسومية CanvasLayer لضمان ثبات العداد على الشاشة فوق الكاميرا
	var canvas_layer = CanvasLayer.new()
	add_child(canvas_layer)

	counter_label = Label.new()
	counter_label.position = Vector2(20, 20)  # مكان العداد في أعلى اليسار
	counter_label.text = "Selected Units: 0"

	# تنسيق نصي بسيط وواضح للعداد
	counter_label.add_theme_color_override("font_color", Color.WHITE)
	counter_label.add_theme_font_size_override("font_size", 18)

	canvas_layer.add_child(counter_label)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.connect("language_changed", _on_language_changed)
	_update_counter_label()


func _input(event: InputEvent) -> void:
	if (
		dragging
		and event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and not event.pressed
	):
		dragging = false
		select_units()
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Handle box selection with Left Mouse Button using World Coordinates
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			drag_start = get_global_mouse_position()
			drag_end = drag_start
		else:
			if dragging:
				dragging = false
				select_units()
				queue_redraw()

	elif event is InputEventMouseMotion and dragging:
		drag_end = get_global_mouse_position()
		queue_redraw()

	# Dispatch right-clicks to attack a hostile unit or move to the ground.
	elif (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_RIGHT
		and event.pressed
	):
		_cleanup_selected_units()
		var click_pos = get_global_mouse_position()
		var clicked_resource := _find_resource_at_position(click_pos)
		var clicked_unit := _find_unit_at_position(click_pos)
		var count = selected_units.size()

		for i in range(count):
			var unit = selected_units[i]
			if int(unit.get("team_id")) != player_team_id:
				continue

			if is_instance_valid(clicked_resource) and unit.has_method("command_gather"):
				if unit.has_method("notify_manual_order"):
					unit.call("notify_manual_order")
				unit.call("command_gather", clicked_resource)
			elif (
				is_instance_valid(clicked_unit)
				and int(clicked_unit.get("team_id")) != int(unit.get("team_id"))
				and unit.has_method("command_attack")
			):
				if unit.has_method("notify_manual_order"):
					unit.call("notify_manual_order")
				unit.call("command_attack", clicked_unit)
			elif unit.has_method("move_to"):
				if unit.has_method("notify_manual_order"):
					unit.call("notify_manual_order")
				# إضافة إزاحة بسيطة لتجنب تكدس الوحدات فوق بعضها عند التحرك
				var offset = Vector2((i % 3) * 30.0, floori(float(i) / 3.0) * 30.0)
				unit.call("move_to", click_pos + offset)


func _draw() -> void:
	if dragging:
		# استخدام abs() لضمان رسم المربع بسلاسة في أي اتجاه سحب
		var local_start = to_local(drag_start)
		var local_end = to_local(drag_end)
		var rect = Rect2(local_start, local_end - local_start).abs()
		draw_rect(rect, Color(0, 1, 0, 0.2), true)  # Transparent green fill
		draw_rect(rect, Color(0, 1, 0, 1), false, 2.0)  # Green border


func select_units() -> void:
	var box = Rect2(drag_start, drag_end - drag_start).abs()
	var all_units = get_tree().get_nodes_in_group("selectable")

	# Reset selection state for all units
	for unit in all_units:
		if unit.has_method("set_selected"):
			unit.call("set_selected", false)

	selected_units.clear()
	for unit in all_units:
		if not unit is Node2D:
			push_warning(
				"Selectable node must extend Node2D to support box selection: %s" % unit.get_path()
			)
			continue

		var selectable := unit as Node2D
		if int(selectable.get("team_id")) != player_team_id or selectable.get("is_benched") == true:
			continue

		var unit_rect: Rect2
		if selectable.has_method("get_selection_rect"):
			unit_rect = selectable.call("get_selection_rect")
		else:
			continue

		var clicked_unit = drag_start.distance_to(drag_end) < 4.0 and unit_rect.has_point(drag_end)

		if clicked_unit or box.intersects(unit_rect):
			selected_units.append(selectable)
			if selectable.has_method("set_selected"):
				selectable.call("set_selected", true)

	# تحديث النص الظاهر على الشاشة بعدد الوحدات المحددة
	_update_counter_label()

	print("Selected units count: ", selected_units.size())


func _cleanup_selected_units() -> void:
	var valid_units: Array[Node2D] = []
	for unit in selected_units:
		if is_instance_valid(unit):
			valid_units.append(unit)
	if valid_units.size() != selected_units.size():
		selected_units = valid_units
		_update_counter_label()


func _on_language_changed(_lang: String) -> void:
	_update_counter_label()


func _update_counter_label() -> void:
	if counter_label:
		var bus: Node = get_node_or_null("/root/TelemetryBus")
		var is_ar: bool = bus != null and bool(bus.call("is_arabic"))
		var prefix: String = "الوحدات المحددة: " if is_ar else "Selected Units: "
		counter_label.text = prefix + str(selected_units.size())


func _find_unit_at_position(world_pos: Vector2) -> Node2D:
	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("selectable"))
	candidates.append_array(get_tree().get_nodes_in_group("buildings"))

	for candidate in candidates:
		if not candidate is Node2D or not candidate.has_method("take_damage"):
			continue

		var target := candidate as Node2D
		if target.has_method("get_selection_rect"):
			var target_rect: Rect2 = target.call("get_selection_rect")
			if target_rect.has_point(world_pos):
				return target
		elif target.has_method("get_navigation_bounds"):
			var bounds_rect: Rect2 = target.call("get_navigation_bounds")
			if bounds_rect.has_point(world_pos):
				return target

	return null


func _find_resource_at_position(world_pos: Vector2) -> Node2D:
	for resource in get_tree().get_nodes_in_group("resources"):
		if not resource is Node2D or not resource.has_method("get_interaction_rect"):
			continue

		var interaction_rect: Rect2 = resource.call("get_interaction_rect")
		if interaction_rect.has_point(world_pos):
			return resource as Node2D

	return null
