extends RefCounted
class_name Stage3RivalDirector

## مدير سيناريوهات الخصم (المفاجآت الديناميكية) للمرحلة الثالثة.
## يتولى: اختيار السيناريو (مفروض أو عشوائي)، تطبيقه على عقول AVATAR،
## وإشعارات اللافتة والـ Telemetry. لا يملك أي عقد — يُؤشَّر من الأب فقط.

signal scenario_triggered(title_ar: String, is_initial: bool)

var _scenarios: Array = []
var _current_scenario_idx: int = -1
var _timer: float = 20.0
var _chip_trigger_used: bool = false
var _breach_trigger_used: bool = false

var banner_setter: Callable = Callable() # (text: String, is_initial: bool) -> void
var feedback_emit: Callable = Callable() # (pos: Vector2, text: String) -> void
var brains_getter: Callable = Callable() # () -> Array
var boss_position_getter: Callable = Callable() # () -> Vector2


func configure(scenarios: Array) -> void:
	_scenarios = scenarios


func reset() -> void:
	_current_scenario_idx = -1
	_timer = 20.0
	_chip_trigger_used = false
	_breach_trigger_used = false


func mark_chip_used() -> void:
	_chip_trigger_used = true


func is_breach_trigger_used() -> bool:
	return _breach_trigger_used


func mark_breach_used() -> void:
	_breach_trigger_used = true


func tick(delta: float, player_x: float) -> void:
	## يعمل فقط عندما لا يكون هناك سيناريو مفروض بالفعل.
	if not _breach_trigger_used and player_x >= 980.0:
		_breach_trigger_used = true
		trigger_forced("DEUS_EX_LOCKDOWN", false)
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 18.0
		trigger_next(false)


func trigger_next(is_initial: bool) -> void:
	if _scenarios.is_empty():
		return
	var next_idx: int = randi() % _scenarios.size()
	if _scenarios.size() > 1 and next_idx == _current_scenario_idx:
		next_idx = (next_idx + 1) % _scenarios.size()
	_current_scenario_idx = next_idx
	_apply(_scenarios[next_idx] as Dictionary, is_initial)


func trigger_forced(forced_id: String, is_initial: bool) -> void:
	if _scenarios.is_empty():
		return
	var chosen: Dictionary = {}
	for i: int in range(_scenarios.size()):
		var sc: Dictionary = _scenarios[i] as Dictionary
		if str(sc.get("id", "")) == forced_id:
			_current_scenario_idx = i
			chosen = sc
			break
	if chosen.is_empty():
		# لا يوجد سيناريو بهذا المعرف — نلجأ للاختيار العشوائي.
		trigger_next(is_initial)
		return
	_apply(chosen, is_initial)


func apply_doctrine(doctrine: Dictionary) -> void:
	if doctrine.is_empty():
		return
	for brain in _collect_brains():
		brain.apply_scenario(doctrine)


func _apply(chosen: Dictionary, is_initial: bool) -> void:
	for brain in _collect_brains():
		brain.apply_scenario(chosen)

	var title_ar: String = str(chosen.get("title_ar", ""))
	if banner_setter.is_valid():
		banner_setter.call(("سيناريو الخصم: " if is_initial else "⚠️ مفاجأة الخصم: ") + title_ar, is_initial)
	if feedback_emit.is_valid():
		var pos: Vector2 = boss_position_getter.call() as Vector2 if boss_position_getter.is_valid() else Vector2(800.0, 220.0)
		feedback_emit.call(pos, "⚡ " + title_ar)
	scenario_triggered.emit(title_ar, is_initial)


func _collect_brains() -> Array:
	if brains_getter.is_valid():
		return brains_getter.call() as Array
	return []
