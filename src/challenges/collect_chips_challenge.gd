class_name CollectChipsChallenge
extends BaseChallenge

## تحدي جمع 3 شرائح بيانات عصبية (Collect-3-Data-Chips Challenge).
## يكتشف تلقائياً عقد Area2D الفرعية (Chip0..Chip2 أو مجموعة "data_chips") دون حلقات _process.

@export var required_chips: int = 3

var _collected: int = 0
var _collected_ids: Dictionary = {}

@onready var _status_label: Label = get_node_or_null("StatusLabel") as Label


func _ready() -> void:
	super._ready()
	_register_child_chips()
	_refresh_label()


func _register_child_chips() -> void:
	for child: Node in get_children():
		if child is Area2D and (child.name.begins_with("Chip") or child.is_in_group("data_chips")):
			var chip: Area2D = child as Area2D
			chip.collision_mask |= 0x0FF0
			chip.monitoring = true
			if not chip.body_entered.is_connected(_on_chip_body_entered.bind(chip)):
				chip.body_entered.connect(_on_chip_body_entered.bind(chip))
			var visual: Node2D = chip.get_node_or_null("Visual") as Node2D
			if visual != null:
				var bob_tw: Tween = chip.create_tween()
				bob_tw.set_loops()
				var base_y: float = visual.position.y
				bob_tw.tween_property(visual, "position:y", base_y - 6.0, 0.75).set_trans(Tween.TRANS_SINE)
				bob_tw.tween_property(visual, "position:y", base_y + 2.0, 0.75).set_trans(Tween.TRANS_SINE)


func _on_chip_body_entered(body: Node2D, chip: Area2D) -> void:
	if is_solved or body == null or not body.is_in_group("player"):
		return
	if chip == null or not is_instance_valid(chip):
		return

	var cid: int = chip.get_instance_id()
	if _collected_ids.has(cid):
		return
	_collected_ids[cid] = true

	chip.set_deferred("monitoring", false)
	var fade_tw: Tween = chip.create_tween()
	fade_tw.set_parallel(true)
	fade_tw.tween_property(chip, "modulate:a", 0.0, 0.22)
	fade_tw.tween_property(chip, "scale", chip.scale * 1.35, 0.22)
	fade_tw.finished.connect(func() -> void:
		if is_instance_valid(chip):
			chip.visible = false
	)

	_collected += 1
	_refresh_label()
	progress_updated.emit(room_id, get_status_text())

	if _collected >= required_chips:
		complete_challenge()


func _refresh_label() -> void:
	if _status_label != null:
		if is_solved:
			_status_label.text = "CHIPS: %d / %d ✓" % [_collected, required_chips]
			_status_label.modulate = Color("#00FFA3")
		else:
			_status_label.text = "CHIPS: %d / %d" % [_collected, required_chips]


func _on_solved() -> void:
	_refresh_label()


func get_status_text() -> String:
	return "%s (%d/%d)" % [challenge_title, _collected, required_chips]
