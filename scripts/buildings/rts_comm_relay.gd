class_name RTSCommRelay
extends Node2D

## محطة اتصالات إيزومترية قابلة للاكتشاف والتأمين وإعادة التشغيل (Mission 02: LOST SIGNAL).
## تستخدم الأصل الجاهز res://assets/cyberforge/assets/PRP-T01_cyber_terminal.png عبر Sprite2D.

signal relay_discovered(relay: Node2D, relay_id: String)
signal relay_secured(relay: Node2D, relay_id: String)
signal relay_activated(relay: Node2D, relay_id: String)

enum RelayState {
	UNDISCOVERED = 0,
	DISCOVERED = 1,
	SECURED = 2,
	ACTIVE = 3,
}

const TERMINAL_TEX_PATH: String = "res://assets/cyberforge/assets/PRP-T01_cyber_terminal.png"

@export var relay_id: String = "relay_alpha"
@export var display_name_ar: String = "محطة الاتصالات ألفا"
@export var discovery_radius: float = 240.0
@export var capture_radius: float = 175.0
@export var secure_clear_radius: float = 280.0
@export var activation_duration: float = 3.0
@export var vision_radius_cells: int = 7

var current_state: int = RelayState.UNDISCOVERED
var activation_progress: float = 0.0
var blocked_by_jammer: Node2D = null
var grid_cell: Vector2i = Vector2i.ZERO

var _sprite: Sprite2D = null
var _pulse: float = 0.0


func _ready() -> void:
	add_to_group("rts_comm_relays")
	_setup_visual()
	queue_redraw()


func _setup_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "RelaySprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(TERMINAL_TEX_PATH):
		var tex: Texture2D = load(TERMINAL_TEX_PATH) as Texture2D
		if tex != null:
			_sprite.texture = tex
			var max_dim: float = float(maxi(tex.get_width(), tex.get_height()))
			var sc: float = 84.0 / maxf(max_dim, 1.0)
			_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(0.0, -24.0)
	_sprite.modulate = Color(0.65, 0.72, 0.85, 0.85)
	add_child(_sprite)


func is_relay_active() -> bool:
	return current_state == RelayState.ACTIVE


func is_jammed() -> bool:
	return blocked_by_jammer != null and is_instance_valid(blocked_by_jammer) and bool(blocked_by_jammer.call("is_jammer_active"))


func force_activate_for_test() -> void:
	if current_state == RelayState.UNDISCOVERED:
		current_state = RelayState.DISCOVERED
		relay_discovered.emit(self, relay_id)
	if current_state == RelayState.DISCOVERED:
		current_state = RelayState.SECURED
		relay_secured.emit(self, relay_id)
	if current_state != RelayState.ACTIVE:
		activation_progress = activation_duration
		current_state = RelayState.ACTIVE
		if _sprite != null:
			_sprite.modulate = Color("#00FFA3")
		relay_activated.emit(self, relay_id)
		queue_redraw()


func evaluate_step(delta: float, deus_units: Array[Node2D], enemy_units: Array[Node2D]) -> void:
	_pulse = fmod(_pulse + delta * 2.2, 1.0)
	if current_state == RelayState.ACTIVE:
		queue_redraw()
		return

	var nearest_friendly: float = INF
	for u: Node2D in deus_units:
		if is_instance_valid(u) and not bool(u.get("is_in_standby")):
			nearest_friendly = minf(nearest_friendly, global_position.distance_to(u.global_position))

	if current_state == RelayState.UNDISCOVERED and nearest_friendly <= discovery_radius:
		current_state = RelayState.DISCOVERED
		if _sprite != null:
			_sprite.modulate = Color("#FDE047")
		relay_discovered.emit(self, relay_id)

	if current_state == RelayState.DISCOVERED:
		var hostiles_near: int = 0
		for e: Node2D in enemy_units:
			if is_instance_valid(e) and not bool(e.get("is_in_standby")):
				if global_position.distance_to(e.global_position) <= secure_clear_radius:
					hostiles_near += 1
		if hostiles_near == 0 and not is_jammed():
			current_state = RelayState.SECURED
			if _sprite != null:
				_sprite.modulate = Color("#38BDF8")
			relay_secured.emit(self, relay_id)

	if current_state == RelayState.SECURED:
		if is_jammed():
			queue_redraw()
			return
		if nearest_friendly <= capture_radius:
			activation_progress = minf(activation_duration, activation_progress + delta)
			if activation_progress >= activation_duration:
				current_state = RelayState.ACTIVE
				if _sprite != null:
					_sprite.modulate = Color("#00FFA3")
				relay_activated.emit(self, relay_id)
		else:
			activation_progress = maxf(0.0, activation_progress - delta * 0.4)

	queue_redraw()


func _draw() -> void:
	var ring_col: Color = Color("#FDE047")
	if current_state == RelayState.ACTIVE:
		ring_col = Color("#00FFA3")
	elif is_jammed():
		ring_col = Color("#EF4444")
	elif current_state == RelayState.SECURED:
		ring_col = Color("#00F0FF")

	draw_set_transform(Vector2(0.0, 10.0), 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 32, ring_col, 2.5)
	draw_arc(Vector2.ZERO, 44.0 + _pulse * 22.0, 0.0, TAU, 32, Color(ring_col.r, ring_col.g, ring_col.b, 0.5 * (1.0 - _pulse)), 1.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if current_state == RelayState.SECURED and activation_progress > 0.0:
		var bw: float = 52.0
		var ratio: float = clampf(activation_progress / maxf(activation_duration, 0.1), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, -66.0, bw, 6.0), Color(0.04, 0.08, 0.16, 0.9), true)
		draw_rect(Rect2(-bw * 0.5, -66.0, bw * ratio, 6.0), Color("#00FFA3"), true)
