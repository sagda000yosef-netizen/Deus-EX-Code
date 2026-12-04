class_name RTSFloatingNumber
extends Node2D

## رقم طافٍ (Disruption / Heal) يرتفع ويتلاشى — يُبنى بالكود، بلا أصول.
## يستخدمه RTSGameFeel.show_float_number().

var global_start: Vector2 = Vector2.ZERO
var amount: float = 0.0
var color: Color = Color("#00F0FF")
var suffix: String = ""

var _age: float = 0.0
var _lifetime: float = 0.85


func _ready() -> void:
	z_index = 200
	top_level = true
	global_position = global_start


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	queue_redraw()
	position = global_start + Vector2(0.0, -34.0 * ease_out(_age / _lifetime))


func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.0)


func _draw() -> void:
	var t: float = clampf(_age / _lifetime, 0.0, 1.0)
	var alpha: float = 1.0 - t * t
	var fnt: Font = ThemeDB.fallback_font
	if fnt == null:
		return
	var txt: String = "-%d%s" % [int(roundf(absf(amount))), suffix]
	var s: float = 1.0 + 0.25 * (1.0 - t)
	draw_string_outline(fnt, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, int(15.0 * s), 3, Color(0.02, 0.04, 0.08, alpha))
	draw_string(fnt, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, int(15.0 * s), Color(color.r, color.g, color.b, alpha))
