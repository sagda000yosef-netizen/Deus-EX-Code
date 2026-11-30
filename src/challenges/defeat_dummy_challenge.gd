class_name DefeatDummyChallenge
extends BaseChallenge

## تحدي إخضاع دمية التدريب سلمياً (إفراغ التزامن sync_level لإدخالها حالة STANDBY لمدة 5 ثوانٍ).

@export var dummy_unit_path: NodePath = NodePath("TrainingDummyUnit")

var _dummy_unit: TrainingDummyUnit = null
var _last_sync_pct: int = 100

@onready var _status_label: Label = get_node_or_null("StatusLabel") as Label


func _ready() -> void:
	super._ready()
	_dummy_unit = get_node_or_null(dummy_unit_path) as TrainingDummyUnit
	if _dummy_unit != null:
		if not _dummy_unit.standby_entered.is_connected(_on_dummy_standby_entered):
			_dummy_unit.standby_entered.connect(_on_dummy_standby_entered)
		if _dummy_unit.has_signal("neutralized") and not _dummy_unit.neutralized.is_connected(_on_dummy_neutralized):
			_dummy_unit.neutralized.connect(_on_dummy_neutralized)
		if not _dummy_unit.sync_changed.is_connected(_on_dummy_sync_changed):
			_dummy_unit.sync_changed.connect(_on_dummy_sync_changed)
		_last_sync_pct = roundi((_dummy_unit.sync_level / maxf(_dummy_unit.max_sync, 1.0)) * 100.0)
	_refresh_label()


func _on_dummy_sync_changed(current: float, max_val: float) -> void:
	_last_sync_pct = roundi((current / maxf(max_val, 1.0)) * 100.0)
	_refresh_label()
	if not is_solved:
		progress_updated.emit(room_id, get_status_text())


func _on_dummy_standby_entered() -> void:
	complete_challenge()


func _on_dummy_neutralized() -> void:
	complete_challenge()
	_refresh_label()


func _on_solved() -> void:
	_refresh_label()


func _refresh_label() -> void:
	if _status_label == null:
		return
	if _dummy_unit != null and _dummy_unit.is_neutralized:
		_status_label.text = "SENTINEL NEUTRALIZED ✓"
		_status_label.modulate = Color("#00FFA3")
	elif is_solved:
		_status_label.text = "SENTINEL IN STANDBY ✓"
		_status_label.modulate = Color("#00FFA3")
	else:
		_status_label.text = "SENTINEL SYNC: %d%% [F/Click]" % _last_sync_pct


func get_status_text() -> String:
	if is_solved:
		return "%s (STANDBY ✓)" % challenge_title
	return "%s (%d%% Sync)" % [challenge_title, _last_sync_pct]
