class_name RTSReactiveBackdrop
extends CanvasLayer

## طبقة خلفية متفاعلة لجميع مراحل الـ RTS (تستبدل الفراغ الرمادي وتتحرك بـ Parallax و Depth Zoom
## استجابةً لحركة الكاميرا والبطل القائد للداخل والخارج، مع دعم تبديل الخلفيات بزر F8).

const BG_CATALOG := preload("res://core/background_catalog.gd")

@export var default_bg_id: String = "deus_ex_ai_mainframe"
@export var parallax_strength: float = 0.045
@export var mouse_parallax_strength: float = 28.0
@export var depth_zoom_strength: float = 0.14
@export var backdrop_tint: Color = Color(0.72, 0.78, 0.88, 1.0)

var rts_camera: Camera2D = null
var hero_node: Node2D = null
var active_bg_id: String = ""
var current_parallax_offset: Vector2 = Vector2.ZERO
var current_reactive_scale: float = 1.18

var _bg_rect: TextureRect = null
var _base_anchor_pos: Vector2 = Vector2.ZERO
var _checked_opaque_terrain: bool = false


func _ready() -> void:
	layer = -100
	_build_layer()
	apply_background_by_id(default_bg_id)


func _build_layer() -> void:
	var root := Control.new()
	root.name = "BackdropRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# خلفية داكنة موحّدة أسفل البلاطات (إزالة الصورة الثابتة المتجمدة)
	var fallback := ColorRect.new()
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.color = Color("#060B16")
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fallback)

	_bg_rect = TextureRect.new()
	_bg_rect.name = "ReactiveBgTexture"
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.modulate = backdrop_tint
	_bg_rect.visible = false
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bg_rect)


func bind_targets(cam: Camera2D, hero: Node2D = null) -> void:
	rts_camera = cam
	hero_node = hero
	if cam != null:
		_base_anchor_pos = cam.global_position


func apply_background_by_id(bg_id: String) -> bool:
	var tex: Texture2D = BG_CATALOG.load_texture_by_id(bg_id)
	if tex == null or _bg_rect == null:
		return false
	_bg_rect.texture = tex
	_bg_rect.visible = true
	active_bg_id = bg_id
	return true


func cycle_next_background() -> String:
	var all_bgs: Array[Dictionary] = BG_CATALOG.get_all_backgrounds()
	if all_bgs.is_empty():
		return active_bg_id
	var idx: int = -1
	for i: int in range(all_bgs.size()):
		if str(all_bgs[i].get("id", "")) == active_bg_id:
			idx = i
			break
	var next_id: String = str(all_bgs[(idx + 1) % all_bgs.size()].get("id", ""))
	apply_background_by_id(next_id)
	return active_bg_id


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F8:
			cycle_next_background()


func _process(delta: float) -> void:
	if _bg_rect == null:
		return
	if not _checked_opaque_terrain:
		_checked_opaque_terrain = true
		var parent_node: Node = get_parent()
		if parent_node != null:
			var iso_map_node: Node = parent_node.get_node_or_null("RTSIsoMap")
			if iso_map_node != null and bool(iso_map_node.get("use_classic_1998_terrain")):
				_bg_rect.pivot_offset = Vector2.ZERO
				_bg_rect.scale = Vector2.ONE
				_bg_rect.position = Vector2.ZERO
				set_process(false)
				return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var focus_pos: Vector2 = _base_anchor_pos
	var cam_zoom: float = 0.78
	if rts_camera != null and is_instance_valid(rts_camera):
		focus_pos = rts_camera.global_position
		cam_zoom = rts_camera.zoom.x
	if hero_node != null and is_instance_valid(hero_node) and bool(hero_node.get("direct_control_active")):
		focus_pos = focus_pos.lerp(hero_node.global_position, 0.5)

	# حركة Parallax ناعمة متجاوبة مع حركة الكاميرا والبطل وحركة الماوس
	var delta_world: Vector2 = focus_pos - _base_anchor_pos
	var max_shift := Vector2(vp_size.x * 0.10, vp_size.y * 0.10)
	var mouse_shift := Vector2.ZERO
	if DisplayServer.get_name() != "headless":
		var mp: Vector2 = get_viewport().get_mouse_position()
		var mouse_norm := Vector2(
			clampf((mp.x / vp_size.x - 0.5) * 2.0, -1.0, 1.0),
			clampf((mp.y / vp_size.y - 0.5) * 2.0, -1.0, 1.0)
		)
		mouse_shift = -mouse_norm * mouse_parallax_strength
	var jump_shift_y: float = 0.0
	var hero_depth_boost: float = 0.0
	if hero_node != null and is_instance_valid(hero_node):
		jump_shift_y = -float(hero_node.get("jump_height")) * 0.14
		var dsf: float = float(hero_node.get("depth_scale_factor"))
		if dsf > 0.01:
			hero_depth_boost = clampf((1.0 - dsf) * 0.25, -0.06, 0.10)
	var target_offset := Vector2(
		clampf(-delta_world.x * parallax_strength + mouse_shift.x, -max_shift.x, max_shift.x),
		clampf(-delta_world.y * parallax_strength + mouse_shift.y + jump_shift_y, -max_shift.y, max_shift.y)
	)
	current_parallax_offset = current_parallax_offset.lerp(target_offset, clampf(delta * 7.0, 0.0, 1.0))

	# تكبير عمقي (Depth Zoom): عند الابتعاد للداخل (Y أصغر) أو تقريب الكاميرا تتجاوب الخلفية بسلاسة
	var depth_t: float = clampf((focus_pos.y + 100.0) / 2400.0, 0.0, 1.0)
	var target_scale: float = 1.24 + depth_zoom_strength * (1.0 - depth_t) + hero_depth_boost + clampf((cam_zoom - 0.78) * 0.10, -0.06, 0.12)
	current_reactive_scale = lerpf(current_reactive_scale, target_scale, clampf(delta * 6.0, 0.0, 1.0))

	_bg_rect.pivot_offset = vp_size * 0.5
	_bg_rect.scale = Vector2(current_reactive_scale, current_reactive_scale)
	_bg_rect.position = current_parallax_offset
