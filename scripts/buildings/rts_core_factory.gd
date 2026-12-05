class_name RTSCoreFactory
extends Node2D

# cspell:disable
## مصنع النواة (Core Factory) — هدف ميداني قابل للتأمين والتفعيل في المهمة 4 (THE CORE FACTORY).
## يستخدم أصل منشأة DEUS (مركز الأبحاث) مع حلقة إيزومترية تُظهر حالة المصنع:
## UNDISCOVERED -> DISCOVERED -> SECURED -> EXTRACTING (تفعيل) -> ACTIVATED.

signal factory_discovered(factory: Node2D)
signal factory_secured(factory: Node2D)
signal factory_activated(factory: Node2D)

enum FactoryState {
	UNDISCOVERED = 0,
	DISCOVERED = 1,
	SECURED = 2,
	ACTIVATED = 3,
}

const SPRITE_PATH: String = "res://assets/processed/deus/buildings/deus_research_center.png"

@export var display_name_ar: String = "مصنع النواة"
@export var discovery_radius: float = 260.0
@export var capture_radius: float = 165.0
@export var secure_clear_radius: float = 300.0
@export var activation_duration: float = 4.0

var current_state: int = FactoryState.UNDISCOVERED
var activation_progress: float = 0.0
var grid_cell: Vector2i = Vector2i.ZERO

var _sprite: Sprite2D = null
var _pulse: float = 0.0


func _ready() -> void:
	add_to_group("rts_core_factories")
	_setup_visual()
	queue_redraw()


func _setup_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "CoreFactorySprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(SPRITE_PATH):
		var tex: Texture2D = load(SPRITE_PATH) as Texture2D
		if tex != null:
			_sprite.texture = tex
			var max_dim: float = float(maxi(tex.get_width(), tex.get_height()))
			var sc: float = 160.0 / maxf(max_dim, 1.0)
			_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(0.0, -30.0)
	_sprite.modulate = Color(0.72, 0.68, 0.95, 0.92)
	add_child(_sprite)


func is_activated() -> bool:
	return current_state == FactoryState.ACTIVATED


func force_activate_for_test() -> void:
	if current_state == FactoryState.UNDISCOVERED:
		current_state = FactoryState.DISCOVERED
		factory_discovered.emit(self)
	if current_state == FactoryState.DISCOVERED:
		current_state = FactoryState.SECURED
		factory_secured.emit(self)
	if current_state != FactoryState.ACTIVATED:
		activation_progress = activation_duration
		current_state = FactoryState.ACTIVATED
		if _sprite != null:
			_sprite.modulate = Color("#00FFA3")
		factory_activated.emit(self)
		queue_redraw()


func evaluate_step(delta: float, deus_units: Array[Node2D], enemy_units: Array[Node2D]) -> void:
	_pulse = fmod(_pulse + delta * 2.0, 1.0)
	if current_state == FactoryState.ACTIVATED:
		queue_redraw()
		return

	var nearest_friendly: float = INF
	for u: Node2D in deus_units:
		if is_instance_valid(u) and not bool(u.get("is_in_standby")):
			nearest_friendly = minf(nearest_friendly, global_position.distance_to(u.global_position))

	if current_state == FactoryState.UNDISCOVERED and nearest_friendly <= discovery_radius:
		current_state = FactoryState.DISCOVERED
		if _sprite != null:
			_sprite.modulate = Color("#FDE047")
		factory_discovered.emit(self)

	if current_state == FactoryState.DISCOVERED:
		var hostiles_near: int = 0
		for e: Node2D in enemy_units:
			if is_instance_valid(e) and not bool(e.get("is_in_standby")):
				if global_position.distance_to(e.global_position) <= secure_clear_radius:
					hostiles_near += 1
		if hostiles_near == 0:
			current_state = FactoryState.SECURED
			if _sprite != null:
				_sprite.modulate = Color("#38BDF8")
			factory_secured.emit(self)

	if current_state == FactoryState.SECURED:
		if nearest_friendly <= capture_radius:
			activation_progress = minf(activation_duration, activation_progress + delta)
			if activation_progress >= activation_duration:
				current_state = FactoryState.ACTIVATED
				if _sprite != null:
					_sprite.modulate = Color("#00FFA3")
				factory_activated.emit(self)
		else:
			activation_progress = maxf(0.0, activation_progress - delta * 0.4)

	queue_redraw()


func _draw() -> void:
	var ring_col: Color = Color("#FDE047")
	if current_state == FactoryState.ACTIVATED:
		ring_col = Color("#00FFA3")
	elif current_state == FactoryState.SECURED:
		ring_col = Color("#00F0FF")

	draw_set_transform(Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 72.0, 0.0, TAU, 40, ring_col, 2.8)
	draw_arc(Vector2.ZERO, 72.0 + _pulse * 28.0, 0.0, TAU, 40, Color(ring_col.r, ring_col.g, ring_col.b, 0.5 * (1.0 - _pulse)), 1.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if current_state == FactoryState.SECURED and activation_progress > 0.0:
		var bw: float = 86.0
		var ratio: float = clampf(activation_progress / maxf(activation_duration, 0.1), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, -108.0, bw, 7.0), Color(0.05, 0.06, 0.14, 0.9), true)
		draw_rect(Rect2(-bw * 0.5, -108.0, bw * ratio, 7.0), Color("#00FFA3"), true)

	var fnt: Font = ThemeDB.fallback_font
	if fnt != null and current_state != FactoryState.UNDISCOVERED:
		var label_txt: String = display_name_ar
		if current_state == FactoryState.ACTIVATED:
			label_txt = "✅ " + display_name_ar
		draw_string(fnt, Vector2(-90.0, -122.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 11, ring_col)
