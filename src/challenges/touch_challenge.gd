class_name TouchChallenge
extends BaseChallenge

## تحدي اللمس/الوصول إلى محطة الاختراق (Touch Terminal Challenge).

@export var accent_color: Color = Color("#00F0FF")
@export var solved_color: Color = Color("#00FFA3")

@onready var _trigger_area: Area2D = get_node_or_null("TriggerArea") as Area2D
@onready var _visual: CanvasItem = get_node_or_null("Visual") as CanvasItem
@onready var _status_label: Label = get_node_or_null("StatusLabel") as Label


func _ready() -> void:
	super._ready()
	if _visual != null:
		_visual.modulate = accent_color
	if _status_label != null:
		_status_label.text = "TOUCH TERMINAL"
	if _trigger_area != null:
		_trigger_area.collision_mask |= 0x0FF0
		_trigger_area.monitoring = true
		if not _trigger_area.body_entered.is_connected(_on_trigger_body_entered):
			_trigger_area.body_entered.connect(_on_trigger_body_entered)


func _on_trigger_body_entered(body: Node2D) -> void:
	if is_solved or body == null or not body.is_in_group("player"):
		return
	complete_challenge()


func _on_solved() -> void:
	if _trigger_area != null:
		_trigger_area.set_deferred("monitoring", false)
	if _status_label != null:
		_status_label.text = "SYNCED ✓"
		_status_label.modulate = solved_color
	if _visual != null:
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_visual, "modulate", solved_color, 0.25)
		if _visual is Node2D:
			var base_scale: Vector2 = (_visual as Node2D).scale
			tw.tween_property(_visual, "scale", base_scale * 1.15, 0.15).set_trans(Tween.TRANS_BACK)
			tw.chain().tween_property(_visual, "scale", base_scale, 0.15)


func get_status_text() -> String:
	return "%s (%s)" % [challenge_title, "SYNCED" if is_solved else "TOUCH TERMINAL"]
