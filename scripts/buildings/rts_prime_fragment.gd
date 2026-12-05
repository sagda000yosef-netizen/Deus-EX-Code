class_name RTSPrimeFragment
extends Node2D

# cspell:disable
## جزء من شفرة THE PRIME CODE — هدف جمع ميداني في المهمة 5 (UNKNOWN CODE).
## يبدأ مخفيًا حتى تقترب منه وحدة DEUS، ثم يمكن جمعه بالاقتراب وتفعيله خلال مدة قصيرة.

signal fragment_revealed(fragment: Node2D)
signal fragment_collected(fragment: Node2D)

const TEX_PATH: String = "res://assets/cyberforge/assets/CYB-N99_neural_chip.png"

@export var fragment_index: int = 1
@export var reveal_radius: float = 220.0
@export var collect_radius: float = 110.0
@export var collect_duration: float = 2.5

var is_revealed: bool = false
var is_collected: bool = false
var collect_progress: float = 0.0
var grid_cell: Vector2i = Vector2i.ZERO

var _sprite: Sprite2D = null
var _pulse: float = 0.0


func _ready() -> void:
	add_to_group("rts_prime_fragments")
	_setup_visual()
	queue_redraw()


func _setup_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "PrimeFragmentSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(TEX_PATH):
		var tex: Texture2D = load(TEX_PATH) as Texture2D
		if tex != null:
			_sprite.texture = tex
			var max_dim: float = float(maxi(tex.get_width(), tex.get_height()))
			var sc: float = 52.0 / maxf(max_dim, 1.0)
			_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(0.0, -26.0)
	_sprite.modulate = Color(1.0, 0.92, 0.45, 0.35)
	add_child(_sprite)


func force_collect_for_test() -> void:
	if is_collected:
		return
	if not is_revealed:
		is_revealed = true
		fragment_revealed.emit(self)
	collect_progress = collect_duration
	is_collected = true
	if _sprite != null:
		_sprite.modulate = Color("#00FFA3")
	fragment_collected.emit(self)
	queue_redraw()


func evaluate_step(delta: float, deus_units: Array[Node2D]) -> void:
	_pulse = fmod(_pulse + delta * 2.4, 1.0)
	if is_collected:
		return

	var nearest_friendly: float = INF
	for u: Node2D in deus_units:
		if is_instance_valid(u) and not bool(u.get("is_in_standby")):
			nearest_friendly = minf(nearest_friendly, global_position.distance_to(u.global_position))

	if not is_revealed and nearest_friendly <= reveal_radius:
		is_revealed = true
		if _sprite != null:
			_sprite.modulate = Color(1.0, 0.92, 0.45, 0.95)
		fragment_revealed.emit(self)

	if is_revealed and nearest_friendly <= collect_radius:
		collect_progress = minf(collect_duration, collect_progress + delta)
		if collect_progress >= collect_duration:
			is_collected = true
			if _sprite != null:
				_sprite.modulate = Color("#00FFA3")
			fragment_collected.emit(self)
	else:
		collect_progress = maxf(0.0, collect_progress - delta * 0.5)

	queue_redraw()


func _draw() -> void:
	if is_collected:
		return
	var ring_col: Color = Color("#00FFA3") if is_revealed else Color(0.85, 0.75, 0.35, 0.55)
	draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 34.0 + _pulse * 14.0, 0.0, TAU, 32, Color(ring_col.r, ring_col.g, ring_col.b, 0.75 * (1.0 - _pulse)), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_revealed and collect_progress > 0.0:
		var bw: float = 64.0
		var ratio: float = clampf(collect_progress / maxf(collect_duration, 0.1), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, -62.0, bw, 6.0), Color(0.05, 0.06, 0.14, 0.9), true)
		draw_rect(Rect2(-bw * 0.5, -62.0, bw * ratio, 6.0), Color("#00FFA3"), true)

	var fnt: Font = ThemeDB.fallback_font
	if fnt != null and is_revealed:
		draw_string(fnt, Vector2(-60.0, -72.0), "جزء PRIME CODE %d" % fragment_index, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 10, ring_col)
