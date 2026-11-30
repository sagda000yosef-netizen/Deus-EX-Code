class_name RTSSignalInterference
extends CharacterBody2D

## مصدر التشويش الإلكتروني (Signal Jammer Core) — Mission 02: LOST SIGNAL.
## يستخدم الأصل الجاهز DRN-S05_spider_bot.png ونظام sync_level (0..100) ليتم تحييده بوحدات DEUS.

signal jammer_discovered(jammer: Node2D)
signal jammer_disabled(jammer: Node2D)
signal sync_changed(unit: Node2D, current_sync: float, max_sync: float)
signal standby_changed(unit: Node2D, is_standby: bool)

const SPIDER_TEX_PATH: String = "res://assets/cyberforge/assets/DRN-S05_spider_bot.png"

@export var faction_id: String = "ares"
@export var interference_radius: float = 340.0
@export var max_sync: float = 120.0

var sync_level: float = 120.0
var is_in_standby: bool = false
var is_discovered: bool = false
var grid_cell: Vector2i = Vector2i.ZERO

var _sprite: Sprite2D = null
var _pulse: float = 0.0


func _ready() -> void:
	add_to_group("rts_units")
	add_to_group("faction_ares")
	add_to_group("rts_jammers")
	collision_layer = 2
	collision_mask = 1
	sync_level = max_sync

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 24.0
	col.shape = shape
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.name = "JammerSpiderSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(SPIDER_TEX_PATH):
		var tex: Texture2D = load(SPIDER_TEX_PATH) as Texture2D
		if tex != null:
			_sprite.texture = tex
			var max_dim: float = float(maxi(tex.get_width(), tex.get_height()))
			var sc: float = 82.0 / maxf(max_dim, 1.0)
			_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(0.0, -16.0)
	_sprite.modulate = Color("#FF6B6B")
	add_child(_sprite)
	queue_redraw()


func is_jammer_active() -> bool:
	return not is_in_standby


func mark_discovered() -> void:
	if is_discovered:
		return
	is_discovered = true
	jammer_discovered.emit(self)


func apply_sync_disruption(amount: float) -> void:
	if is_in_standby or amount <= 0.0:
		return
	sync_level = maxf(0.0, sync_level - amount)
	sync_changed.emit(self, sync_level, max_sync)
	if sync_level <= 0.0:
		is_in_standby = true
		if _sprite != null:
			_sprite.modulate = Color(0.45, 0.50, 0.58, 0.65)
		standby_changed.emit(self, true)
		jammer_disabled.emit(self)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_in_standby:
		_pulse = fmod(_pulse + delta * 1.6, 1.0)
		queue_redraw()


func _draw() -> void:
	if not is_in_standby:
		draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, interference_radius * 0.25, Color(0.94, 0.27, 0.27, 0.12))
		draw_arc(Vector2.ZERO, 42.0 + _pulse * 65.0, 0.0, TAU, 36, Color(0.95, 0.28, 0.28, 0.7 * (1.0 - _pulse)), 2.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var bw: float = 48.0
	var ratio: float = clampf(sync_level / maxf(max_sync, 1.0), 0.0, 1.0)
	draw_rect(Rect2(-bw * 0.5, -54.0, bw, 5.0), Color(0.05, 0.08, 0.14, 0.88), true)
	draw_rect(Rect2(-bw * 0.5, -54.0, bw * ratio, 5.0), Color("#F59E0B") if is_in_standby else Color("#EF4444"), true)
