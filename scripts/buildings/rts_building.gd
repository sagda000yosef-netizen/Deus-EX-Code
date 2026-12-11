class_name RTSBuilding
extends StaticBody2D

## منشأة استراتيجية إيزومترية تستخدم Sprite2D للأصول الشفافة المعتمدة في DEUS EX CODE.

signal sync_changed(building: Node2D, current_sync: float, max_sync: float)
signal standby_changed(building: Node2D, is_standby: bool)
signal alert_badge_clicked(building: Node2D)
signal building_double_clicked(building: Node2D)

const VFX := preload("res://scripts/managers/rts_visual_fx.gd")
const DEPTH_PERSP := preload("res://scripts/core/rts_depth_perspective.gd")

@export var building_data: Resource = null
@export var visual_faction_id: String = ""

var faction_id: String = "deus"
var grid_cell: Vector2i = Vector2i.ZERO
var sync_level: float = 100.0
var max_sync: float = 100.0
var is_in_standby: bool = false
var is_being_repaired: bool = false
var rally_offset: Vector2 = Vector2(96.0, 62.0)

var has_alert_badge: bool = false
var alert_badge_text: String = "?"
var alert_badge_color: Color = Color("#FDE047")

var _sprite: Sprite2D = null
var _shadow_sprite: Sprite2D = null
var _fx_mat: ShaderMaterial = null
var _build_progress: float = 0.0
var _vfx_cooldown: float = 0.0
var _collider: CollisionShape2D = null
var _badge_pulse: float = 0.0
var _damage_flash_timer: float = 0.0
var _repair_flash_timer: float = 0.0
var _last_click_msec: int = 0


func _ready() -> void:
	add_to_group("rts_buildings")
	collision_layer = 1
	collision_mask = 0
	if building_data != null:
		max_sync = float(building_data.get("max_sync"))
		if visual_faction_id.is_empty():
			visual_faction_id = str(building_data.get("faction_id"))
	sync_level = max_sync
	_setup_visual_sprite()
	_setup_collider()
	queue_redraw()


func _setup_visual_sprite() -> void:
	var fp: Vector2i = building_data.get("footprint_cells") if building_data != null else Vector2i(2, 2)
	_shadow_sprite = VFX.attach_contact_shadow(self, 128.0 if fp.x <= 2 else 168.0, 64.0 if fp.x <= 2 else 84.0, Vector2(0.0, 12.0))
	_sprite = Sprite2D.new()
	_sprite.name = "BuildingSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var s_path: String = str(building_data.get("sprite_path")) if building_data != null else ""
	var s_scale: float = float(building_data.get("sprite_scale")) if building_data != null else 0.20
	if not s_path.is_empty() and ResourceLoader.exists(s_path):
		var tex: Texture2D = load(s_path) as Texture2D
		if tex != null:
			_sprite.texture = tex
	var b_id: String = get_building_id().to_lower()
	var is_hq: bool = (fp.x >= 3 or fp.y >= 3 or b_id.ends_with("_hq") or b_id.ends_with("command_center"))
	if _sprite.texture != null:
		s_scale = DEPTH_PERSP.compute_role_scale(_sprite.texture, "building_hq" if is_hq else "building_standard")
	_sprite.scale = Vector2(s_scale, s_scale)
	_sprite.position = Vector2(0.0, -28.0)
	var accent: Color = VFX.faction_accent(visual_faction_id if not visual_faction_id.is_empty() else faction_id)
	_fx_mat = VFX.create_entity_material(accent)
	_build_progress = 0.0
	_fx_mat.set_shader_parameter("build_progress", 0.0)
	_sprite.material = _fx_mat
	add_child(_sprite)


func _setup_collider() -> void:
	_collider = CollisionShape2D.new()
	_collider.name = "BuildingCollider"
	var shape := CircleShape2D.new()
	var fp: Vector2i = building_data.get("footprint_cells") if building_data != null else Vector2i(2, 2)
	shape.radius = 28.0 if fp.x <= 2 else 40.0
	_collider.shape = shape
	add_child(_collider)


func get_building_id() -> String:
	return str(building_data.get("building_id")) if building_data != null else "deus_building"


func get_display_name_ar() -> String:
	return str(building_data.get("display_name_ar")) if building_data != null else "منشأة DEUS"


func can_produce_units() -> bool:
	return bool(building_data.get("can_produce_units")) if building_data != null else false


func get_spawn_world_pos() -> Vector2:
	return global_position + rally_offset


func get_readiness_pct() -> int:
	return int(round((sync_level / maxf(max_sync, 1.0)) * 100.0))


func apply_sync_disruption(amount: float) -> void:
	if amount <= 0.0:
		return
	sync_level = maxf(0.0, sync_level - amount)
	_damage_flash_timer = 0.25
	if _vfx_cooldown <= 0.0:
		_vfx_cooldown = 0.15
		VFX.spawn_impact_burst(get_parent(), global_position + Vector2(0.0, -22.0), Color("#EF4444"), 9, 105.0)
	if sync_level <= 0.0 and not is_in_standby:
		is_in_standby = true
		if _sprite != null and _fx_mat == null:
			_sprite.modulate = Color(0.55, 0.62, 0.72, 0.72)
		VFX.spawn_standby_ring_burst(get_parent(), global_position, Color("#F59E0B"))
		standby_changed.emit(self, true)
	_sync_shader_params()
	sync_changed.emit(self, sync_level, max_sync)
	queue_redraw()


func repair_sync(amount: float) -> bool:
	if amount <= 0.0 or sync_level >= max_sync:
		return false
	sync_level = minf(max_sync, sync_level + amount)
	is_being_repaired = true
	_repair_flash_timer = 0.28
	if is_in_standby and sync_level >= max_sync * 0.50:
		is_in_standby = false
		if _sprite != null:
			_sprite.modulate = Color.WHITE
		standby_changed.emit(self, false)
	_sync_shader_params()
	sync_changed.emit(self, sync_level, max_sync)
	queue_redraw()
	return true


func set_alert_badge(active: bool, text: String = "?", col: Color = Color("#FDE047")) -> void:
	has_alert_badge = active
	alert_badge_text = text
	alert_badge_color = col
	queue_redraw()


func _process(delta: float) -> void:
	var needs_redraw: bool = false
	if _vfx_cooldown > 0.0:
		_vfx_cooldown = maxf(0.0, _vfx_cooldown - delta)
	if _build_progress < 1.0:
		_build_progress = minf(1.0, _build_progress + delta / 0.85)
	if has_alert_badge:
		_badge_pulse = fmod(_badge_pulse + delta * 3.0, TAU)
		needs_redraw = true
	if _damage_flash_timer > 0.0:
		_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)
		needs_redraw = true
	if _repair_flash_timer > 0.0:
		_repair_flash_timer = maxf(0.0, _repair_flash_timer - delta)
		if _repair_flash_timer <= 0.0:
			is_being_repaired = false
		needs_redraw = true
	_sync_shader_params()
	if needs_redraw:
		queue_redraw()


func _sync_shader_params() -> void:
	if _fx_mat == null:
		return
	_fx_mat.set_shader_parameter("build_progress", _build_progress)
	_fx_mat.set_shader_parameter("standby_amount", 1.0 if is_in_standby else 0.0)
	if _damage_flash_timer > 0.0:
		_fx_mat.set_shader_parameter("flash_color", Color(1.0, 0.82, 0.78, 1.0))
		_fx_mat.set_shader_parameter("hit_flash", clampf(_damage_flash_timer / 0.25, 0.0, 1.0))
	elif _repair_flash_timer > 0.0:
		_fx_mat.set_shader_parameter("flash_color", Color("#00FFA3"))
		_fx_mat.set_shader_parameter("hit_flash", clampf(_repair_flash_timer / 0.28, 0.0, 0.45))
	else:
		_fx_mat.set_shader_parameter("hit_flash", 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var mouse_w: Vector2 = get_global_mouse_position()
			if has_alert_badge:
				var badge_center: Vector2 = global_position + Vector2(0.0, -124.0)
				if mouse_w.distance_to(badge_center) <= 34.0:
					alert_badge_clicked.emit(self)
					get_viewport().set_input_as_handled()
					return
			if mouse_w.distance_to(global_position + Vector2(0.0, -24.0)) <= 64.0:
				var now_ms: int = Time.get_ticks_msec()
				if mb.double_click or (now_ms - _last_click_msec) <= 360:
					_last_click_msec = 0
					building_double_clicked.emit(self)
					get_viewport().set_input_as_handled()
				else:
					_last_click_msec = now_ms


func _draw() -> void:
	# قاعدة إيزومترية خفيفة أسفل المبنى مع وميض التضرر/الإصلاح
	draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.0, 0.5))
	var base_ring_col := Color(0.0, 1.0, 0.64, 0.55) if visual_faction_id == "gaia" else Color(0.0, 0.83, 1.0, 0.45)
	if _damage_flash_timer > 0.0:
		base_ring_col = Color(0.94, 0.27, 0.27, 0.85)
	elif is_being_repaired:
		base_ring_col = Color(0.0, 1.0, 0.64, 0.85)
	draw_arc(Vector2.ZERO, 54.0, 0.0, TAU, 36, base_ring_col, 2.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# مبين جاهزية المبنى (ينقص مع الاستهداف ويزداد تدريجياً مع الصيانة)
	var bar_w: float = 68.0
	var bar_h: float = 8.0
	var bar_y: float = -102.0
	var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
	var pct: int = get_readiness_pct()
	var fill_col: Color = Color("#00FFA3") if pct >= 70 else (Color("#F59E0B") if pct >= 35 else Color("#EF4444"))
	if is_in_standby:
		fill_col = Color("#EF4444")
	var border_col: Color = Color("#00FFA3") if is_being_repaired else (Color("#EF4444") if _damage_flash_timer > 0.0 else Color(0.0, 0.83, 1.0, 0.70))
	draw_rect(Rect2(-bar_w * 0.5 - 1.5, bar_y - 1.5, bar_w + 3.0, bar_h + 3.0), Color(0.03, 0.06, 0.12, 0.92), true)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, bar_h), fill_col, true)
	draw_rect(Rect2(-bar_w * 0.5 - 1.5, bar_y - 1.5, bar_w + 3.0, bar_h + 3.0), border_col, false, 1.4)

	var fnt: Font = ThemeDB.fallback_font
	if fnt != null:
		var lbl_txt: String = "%d%%" % pct
		if is_in_standby:
			lbl_txt = "STANDBY %d%%" % pct
		elif is_being_repaired:
			lbl_txt = "🔧 %d%%" % pct
		draw_string(fnt, Vector2(-bar_w * 0.5, bar_y - 4.0), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 11, fill_col)

	# علامة الاستفهام النابضة فوق المبنى عند وصول تقرير أو اتفاقية جديدة
	if has_alert_badge:
		var bob_y: float = -132.0 + sin(_badge_pulse) * 6.0
		var ring_r: float = 20.0 + (sin(_badge_pulse) * 0.5 + 0.5) * 6.0
		draw_circle(Vector2(0.0, bob_y), 19.0, Color(0.05, 0.09, 0.18, 0.94))
		draw_arc(Vector2(0.0, bob_y), 19.0, 0.0, TAU, 28, alert_badge_color, 2.8)
		draw_arc(Vector2(0.0, bob_y), ring_r, 0.0, TAU, 28, Color(alert_badge_color.r, alert_badge_color.g, alert_badge_color.b, 0.45), 1.8)
		if fnt != null:
			draw_string(fnt, Vector2(-7.0, bob_y + 8.0), alert_badge_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 22, alert_badge_color)
