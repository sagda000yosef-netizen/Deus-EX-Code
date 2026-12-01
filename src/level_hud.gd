class_name LevelHUD
extends CanvasLayer

## واجهة معلومات المرحلة الجانبية 2D: تعرض الغرفة الحالية وحالة التحدي ومقياس التزامن
## وشريط تبديل الأسلحة ([1] عصا النبضة، [2] بندقية سريعة، [3] سلاح الليزر) عبر الإشارات فقط.

const STAGE3_DEUS_EX_SCENE: String = "res://arenas/stage3_deus_ex/stage3_deus_ex.tscn"
const AUDIO_BRIDGE_SCRIPT := preload("res://src/stage_audio_bridge.gd")
const STORY_OVERLAY_SCRIPT := preload("res://ui/hud/story_campaign_overlay.gd")
const CONTROLS_GUIDE_SCRIPT := preload("res://ui/hud/controls_guide_overlay.gd")

@export var room_manager_path: NodePath
@export var player_path: NodePath

var _room_label: Label = null
var _objective_label: Label = null
var _sync_label: Label = null
var _weapon_label: Label = null
var _weapon_buttons: Array[Button] = []
var _story_button: Button = null
var _stage3_button: Button = null
var _story_overlay: CanvasLayer = null
var _controls_guide: CanvasLayer = null
var _guide_button: Button = null
var _player_ref: Node = null
var _room_count: int = 4
var _current_room: int = 0


func _ready() -> void:
	layer = 10
	_ensure_hud_nodes()
	if get_node_or_null("StoryCampaignOverlay") == null:
		_story_overlay = STORY_OVERLAY_SCRIPT.new() as CanvasLayer
		_story_overlay.name = "StoryCampaignOverlay"
		if _story_overlay.has_signal("faction_mission_requested"):
			_story_overlay.connect("faction_mission_requested", _on_faction_mission_requested)
		add_child(_story_overlay)
	if get_node_or_null("ControlsGuideOverlay") == null:
		_controls_guide = CONTROLS_GUIDE_SCRIPT.new() as CanvasLayer
		_controls_guide.name = "ControlsGuideOverlay"
		add_child(_controls_guide)
		call_deferred("_set_guide_stage")
	else:
		_controls_guide = get_node_or_null("ControlsGuideOverlay") as CanvasLayer
	if get_node_or_null("StageAudioBridge") == null:
		var audio_bridge := AUDIO_BRIDGE_SCRIPT.new()
		audio_bridge.name = "StageAudioBridge"
		add_child(audio_bridge)
	call_deferred("_bind_scene_signals")


func _ensure_hud_nodes() -> void:
	_room_label = find_child("RoomLabel", true, false) as Label
	_objective_label = find_child("ObjectiveLabel", true, false) as Label
	_sync_label = find_child("SyncLabel", true, false) as Label
	_weapon_label = find_child("WeaponLabel", true, false) as Label
	_story_button = find_child("StoryButton", true, false) as Button
	_stage3_button = find_child("Stage3Button", true, false) as Button

	if _room_label == null:
		_build_default_top_bar()

	if _story_button != null and not _story_button.pressed.is_connected(_on_story_button_pressed):
		_story_button.pressed.connect(_on_story_button_pressed)
	if _stage3_button != null and not _stage3_button.pressed.is_connected(_on_stage3_pressed):
		_stage3_button.pressed.connect(_on_stage3_pressed)


func _build_default_top_bar() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bar := PanelContainer.new()
	bar.name = "TopBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 12.0
	bar.offset_top = 10.0
	bar.offset_right = -12.0
	bar.offset_bottom = 52.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.11, 0.72)
	style.border_color = Color("#00F0FF")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	bar.add_theme_stylebox_override("panel", style)
	root.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hbox)

	_room_label = Label.new()
	_room_label.name = "RoomLabel"
	_room_label.text = "Room 1 / 4"
	_room_label.add_theme_font_size_override("font_size", 14)
	_room_label.add_theme_color_override("font_color", Color("#00F0FF"))
	hbox.add_child(_room_label)

	_objective_label = Label.new()
	_objective_label.name = "ObjectiveLabel"
	_objective_label.text = "Objective: 0 / 1"
	_objective_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective_label.add_theme_font_size_override("font_size", 13)
	_objective_label.add_theme_color_override("font_color", Color("#F8FAFC"))
	hbox.add_child(_objective_label)

	var controls_lbl := Label.new()
	controls_lbl.name = "ControlsLabel"
	controls_lbl.text = "A/D: حركة | W/Space: قفز | 1-3: سلاح | F/Click: إطلاق"
	controls_lbl.add_theme_font_size_override("font_size", 9)
	controls_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	controls_lbl.visible = false
	hbox.add_child(controls_lbl)

	_sync_label = Label.new()
	_sync_label.name = "SyncLabel"
	_sync_label.text = "SYNC: 100%"
	_sync_label.add_theme_font_size_override("font_size", 13)
	_sync_label.add_theme_color_override("font_color", Color("#00FFA3"))
	hbox.add_child(_sync_label)

	_story_button = Button.new()
	_story_button.name = "StoryButton"
	_story_button.text = "🏛️ 2189"
	_story_button.focus_mode = Control.FOCUS_NONE
	_story_button.custom_minimum_size = Vector2(68.0, 26.0)
	_story_button.modulate.a = 0.82
	hbox.add_child(_story_button)

	_stage3_button = Button.new()
	_stage3_button.name = "Stage3Button"
	_stage3_button.text = "⚔️ Deus EX"
	_stage3_button.focus_mode = Control.FOCUS_NONE
	_stage3_button.custom_minimum_size = Vector2(68.0, 26.0)
	_stage3_button.modulate.a = 0.82
	hbox.add_child(_stage3_button)

	_guide_button = Button.new()
	_guide_button.name = "ControlsGuideButton"
	_guide_button.text = "📖 دليل"
	_guide_button.focus_mode = Control.FOCUS_NONE
	_guide_button.custom_minimum_size = Vector2(64.0, 26.0)
	_guide_button.modulate.a = 0.90
	_guide_button.pressed.connect(_on_controls_guide_pressed)
	hbox.add_child(_guide_button)



func _bind_scene_signals() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var mgr: Node = get_node_or_null(room_manager_path) if not room_manager_path.is_empty() else tree.get_first_node_in_group("room_manager")
	if mgr != null:
		if mgr.has_method("get_room_count"):
			_room_count = int(mgr.call("get_room_count"))
		if mgr.has_signal("room_entered") and not mgr.is_connected("room_entered", _on_room_entered):
			mgr.connect("room_entered", _on_room_entered)
		if mgr.has_signal("room_progress_changed") and not mgr.is_connected("room_progress_changed", _on_room_progress_changed):
			mgr.connect("room_progress_changed", _on_room_progress_changed)
		if mgr.has_signal("door_opened") and not mgr.is_connected("door_opened", _on_door_opened):
			mgr.connect("door_opened", _on_door_opened)

	_player_ref = get_node_or_null(player_path) if not player_path.is_empty() else tree.get_first_node_in_group("player")
	if _player_ref != null:
		if _player_ref.has_signal("sync_changed") and not _player_ref.is_connected("sync_changed", _on_player_sync_changed):
			_player_ref.connect("sync_changed", _on_player_sync_changed)
		if _player_ref.has_signal("standby_toggled") and not _player_ref.is_connected("standby_toggled", _on_player_standby_toggled):
			_player_ref.connect("standby_toggled", _on_player_standby_toggled)
		if _player_ref.has_signal("weapon_changed") and not _player_ref.is_connected("weapon_changed", _on_player_weapon_changed):
			_player_ref.connect("weapon_changed", _on_player_weapon_changed)
		var slot_idx: int = int(_player_ref.get("active_weapon_index"))
		_highlight_weapon_button(slot_idx)

	for ch: Node in tree.get_nodes_in_group("challenges"):
		if ch.has_signal("progress_updated") and not ch.is_connected("progress_updated", _on_challenge_progress_updated):
			ch.connect("progress_updated", _on_challenge_progress_updated)


func _on_weapon_btn_pressed(slot_idx: int) -> void:
	if _player_ref != null and is_instance_valid(_player_ref) and _player_ref.has_method("select_weapon_slot"):
		_player_ref.call("select_weapon_slot", slot_idx)


func _on_player_weapon_changed(_weapon_id: String, display_name_ar: String, slot_idx: int) -> void:
	if _weapon_label != null:
		_weapon_label.text = display_name_ar
	_highlight_weapon_button(slot_idx)


func _highlight_weapon_button(active_idx: int) -> void:
	for i: int in range(_weapon_buttons.size()):
		var btn: Button = _weapon_buttons[i]
		if btn != null:
			btn.modulate = Color("#00FFA3") if i == active_idx else Color(0.75, 0.82, 0.92, 0.85)


func _on_room_entered(room_id: int, _room_rect: Rect2, room_name: String) -> void:
	_current_room = room_id
	if _room_label != null:
		_room_label.text = "Room %d/%d — %s" % [room_id + 1, maxi(_room_count, 1), room_name]
	if _controls_guide != null and _controls_guide.has_method("set_current_stage"):
		_controls_guide.call("set_current_stage", 1)


func _on_room_progress_changed(room_id: int, solved: int, required: int) -> void:
	if room_id != _current_room or _objective_label == null:
		return
	if solved >= required:
		_objective_label.text = "Gate Open ✓ (%d/%d) -> تقدم يميناً" % [solved, required]
		_objective_label.add_theme_color_override("font_color", Color("#00FFA3"))
	else:
		_objective_label.text = "Challenge Progress: %d / %d" % [solved, required]
		_objective_label.add_theme_color_override("font_color", Color("#F8FAFC"))


func _on_challenge_progress_updated(room_id: int, status_text: String) -> void:
	if room_id == _current_room and _objective_label != null:
		_objective_label.text = status_text


func _on_door_opened(room_id: int) -> void:
	if room_id == _current_room and _objective_label != null:
		_objective_label.text = "البوابة %d مفتوحة ✓ — انتقل للغرفة التالية" % (room_id + 1)
		_objective_label.add_theme_color_override("font_color", Color("#00FFA3"))


func _on_player_sync_changed(current: float, max_val: float) -> void:
	if _sync_label != null:
		var pct: int = roundi((current / maxf(max_val, 1.0)) * 100.0)
		_sync_label.text = "SYNC: %d%%" % pct
		_sync_label.add_theme_color_override("font_color", Color("#00FFA3") if pct > 35 else Color("#F59E0B"))


func _on_player_standby_toggled(active: bool, remaining: float) -> void:
	if _sync_label == null:
		return
	if active:
		_sync_label.text = "STANDBY (%.0fs)" % remaining
		_sync_label.add_theme_color_override("font_color", Color("#FF5252"))
	else:
		_sync_label.text = "SYNC: 100%"
		_sync_label.add_theme_color_override("font_color", Color("#00FFA3"))


func _on_story_button_pressed() -> void:
	if _story_overlay != null and _story_overlay.has_method("toggle_codex"):
		_story_overlay.call("toggle_codex")


func _on_controls_guide_pressed() -> void:
	if _controls_guide != null and _controls_guide.has_method("toggle_guide"):
		_controls_guide.call("toggle_guide")


func _set_guide_stage() -> void:
	if _controls_guide != null and is_instance_valid(_controls_guide) and _controls_guide.has_method("set_current_stage"):
		_controls_guide.call("set_current_stage", 1)


func _on_faction_mission_requested(faction_id: String) -> void:
	var stage3_script := load("res://arenas/stage3_deus_ex/stage3_deus_ex.gd")
	if stage3_script != null:
		stage3_script.set("pending_faction_id", faction_id)
	var tree: SceneTree = get_tree()
	if tree != null and ResourceLoader.exists(STAGE3_DEUS_EX_SCENE):
		tree.change_scene_to_file(STAGE3_DEUS_EX_SCENE)


func _on_stage3_pressed() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and ResourceLoader.exists(STAGE3_DEUS_EX_SCENE):
		tree.change_scene_to_file(STAGE3_DEUS_EX_SCENE)
