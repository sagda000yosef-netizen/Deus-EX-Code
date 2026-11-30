extends RefCounted
class_name Stage3RainOverlay

## طبقة المطر السيبيراني للمرحلة الثالثة (2.5D) — جسر السماء الممطر.
## تُحدَّث عبر update(delta) وتُرسم من النقطة الأب عبر paint(canvas_item).
## لا تعتمد على أي عقد — آمنة تمامًا للاستخدام داخل `_draw()` للأب.

const WORLD_SIZE: Vector2 = Vector2(1600.0, 648.0)
const DROP_COUNT: int = 65

var _rain_phase: float = 0.0
var _rain_drops: Array[Vector3] = []


func init(seedless: bool = false) -> void:
	_rain_drops.clear()
	for i: int in range(DROP_COUNT):
		_rain_drops.append(Vector3(randf_range(0.0, WORLD_SIZE.x), randf_range(0.0, WORLD_SIZE.y), randf_range(380.0, 620.0)))
	if seedless:
		pass # نقطة توفيق مستقبلية لبذرة ثابتة (اختبارات headless)


func update(delta: float) -> void:
	_rain_phase += delta
	for i: int in range(_rain_drops.size()):
		var d: Vector3 = _rain_drops[i]
		d.y += d.z * delta
		d.x -= d.z * 0.18 * delta
		if d.y > WORLD_SIZE.y:
			d.y = -12.0
			d.x = randf_range(0.0, WORLD_SIZE.x + 120.0)
		_rain_drops[i] = d


func paint(canvas_item: CanvasItem) -> void:
	var rain_col := Color(0.55, 0.88, 1.0, 0.24)
	for drop: Vector3 in _rain_drops:
		var p1 := Vector2(drop.x, drop.y)
		var p2 := p1 + Vector2(-4.0, 18.0)
		canvas_item.draw_line(p1, p2, rain_col, 1.2, true)
