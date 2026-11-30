@tool
extends EditorPlugin

const DOCK_SCRIPT := preload("res://addons/openai_image_asset_generator/asset_generator_dock.gd")

var _dock: Control = null


func _enter_tree() -> void:
	_dock = DOCK_SCRIPT.new() as Control
	if _dock != null:
		if _dock.has_method("set_editor_interface"):
			_dock.call("set_editor_interface", get_editor_interface())
		add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
