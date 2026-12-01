class_name NeuralTowerController
extends Node

const LEVEL_ONE_SCENE: String = "res://scenes/level_01.tscn"
const MAX_ATTEMPTS: int = 3

@export var player_path: NodePath = NodePath("Player")
@export var start_position: Vector2 = Vector2(160.0, 580.0)

var _player: SideViewPlayer = null
var _attempt_label: Label = null
var _status_label: Label = null
var _failure_timer: float = 0.0
var _failed: bool = false
var _sync_failure_debounce: bool = false


func _ready() -> void:
	_player = get_node_or_null(player_path) as SideViewPlayer
	if _player != null:
		_player.visible = true
		_player.z_index = 100
		_player.set("y_sort_enabled", false)
		var visual: Node2D = _player.get_node_or_null("Visual") as Node2D
		if visual != null:
			visual.visible = true
			visual.z_index = 100
			visual.modulate = Color.WHITE
	if _player != null and not _player.standby_toggled.is_connected(_on_player_standby):
		_player.standby_toggled.connect(_on_player_standby)
	var room_manager: Node = get_node_or_null("RoomManager")
	if room_manager != null and room_manager.has_signal("stage_completed") and not room_manager.is_connected("stage_completed", _on_stage_completed):
		room_manager.stage_completed.connect(_on_stage_completed)
	if room_manager != null and room_manager.has_signal("room_entered") and not room_manager.is_connected("room_entered", _on_room_entered):
		room_manager.room_entered.connect(_on_room_entered)
	_build_attempt_hud()
	_refresh_attempt_hud()


func _on_stage_completed(_level_title: String, _next_scene_path: String) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.set_meta("level02_attempt_count", 0)


func _on_room_entered(room_id: int, _room_rect: Rect2, _room_name: String) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.visible = true
	_player.z_index = 100
	var visual: Node2D = _player.get_node_or_null("Visual") as Node2D
	if visual != null:
		visual.visible = true
		visual.z_index = 100
		visual.modulate = Color.WHITE
	if room_id == 1 and _player.global_position.x < 1024.0:
		_player.global_position = Vector2(1120.0, 610.0)


func _build_attempt_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "NeuralTowerAttemptHUD"
	canvas.layer = 20
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.name = "AttemptPanel"
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -188.0
	panel.offset_top = 58.0
	panel.offset_right = -18.0
	panel.offset_bottom = 102.0
	panel.modulate.a = 0.68
	canvas.add_child(panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.08, 0.16, 0.92)
	style.border_color = Color("#38BDF8")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	panel.add_child(box)

	_attempt_label = Label.new()
	_attempt_label.name = "AttemptLabel"
	_attempt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_attempt_label)

	_status_label = Label.new()
	_status_label.name = "TowerStatus"
	_status_label.text = "اصعد إلى الشبكة"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 11)
	box.add_child(_status_label)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _failed:
		_failure_timer -= delta
		if _failure_timer <= 0.0:
			_finish_failed_attempt()
		return
	if _player.global_position.y > 760.0 or _player.global_position.x < -40.0 or _player.global_position.x > 2060.0:
		_trigger_attempt_failure("سقطت خارج برج الشبكة")


func _on_player_standby(active: bool, _remaining: float) -> void:
	if active and not _sync_failure_debounce:
		_sync_failure_debounce = true
		_trigger_attempt_failure("انقطع تزامن القائد")


func _trigger_attempt_failure(reason: String) -> void:
	if _failed:
		return
	_failed = true
	_failure_timer = 1.0
	if _status_label != null:
		_status_label.text = reason
		_status_label.add_theme_color_override("font_color", Color("#FF5252"))


func _finish_failed_attempt() -> void:
	var tree: SceneTree = get_tree()
	var attempt_count: int = 0
	if tree != null:
		attempt_count = int(tree.get_meta("level02_attempt_count", 0)) + 1
		tree.set_meta("level02_attempt_count", attempt_count)

	_refresh_attempt_hud()
	if attempt_count >= MAX_ATTEMPTS:
		if _status_label != null:
			_status_label.text = "انتهت المحاولات — العودة للمرحلة الأولى"
		if tree != null:
			tree.set_meta("level02_attempt_count", 0)
			tree.change_scene_to_file(LEVEL_ONE_SCENE)
		return

	if tree != null:
		tree.reload_current_scene()


func _refresh_attempt_hud() -> void:
	if _attempt_label == null:
		return
	var tree: SceneTree = get_tree()
	var used: int = int(tree.get_meta("level02_attempt_count", 0)) if tree != null else 0
	var remaining: int = maxi(MAX_ATTEMPTS - used, 0)
	_attempt_label.text = "محاولات الشبكة: %d / %d" % [remaining, MAX_ATTEMPTS]
	_attempt_label.add_theme_color_override("font_color", Color("#00FFA3") if remaining > 1 else Color("#F59E0B"))
