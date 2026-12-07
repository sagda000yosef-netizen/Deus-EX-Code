class_name RTSHeroStageBridge
extends Node

## جسر موحّد يضيف البطل القائد (RTSHeroCommander) وزر التحكم المباشر [E] لأي مرحلة RTS بسطرين فقط.

const HERO_SCRIPT := preload("res://scripts/units/rts_hero_commander.gd")
const COMBAT_BRAIN_SCRIPT := preload("res://scripts/ai/rts_combat_brain.gd")
const LANG := preload("res://scripts/core/rts_language.gd")

var hero_node: CharacterBody2D = null
var rts_camera: Camera2D = null
var _toggle_btn: Button = null


func mount(iso_map: Node2D, units_layer: Node2D, camera: Camera2D, spawn_cell: Vector2i, top_bar_hbox: HBoxContainer = null) -> CharacterBody2D:
	rts_camera = camera
	hero_node = HERO_SCRIPT.new() as CharacterBody2D
	hero_node.name = "DEUSHeroCommander"
	hero_node.set("iso_map", iso_map)
	hero_node.position = iso_map.call("cell_to_world", spawn_cell)

	var brain: Node = COMBAT_BRAIN_SCRIPT.new()
	brain.name = "RTSAvatarBrain"
	hero_node.add_child(brain)
	units_layer.add_child(hero_node)

	hero_node.connect("direct_control_changed", _on_hero_control_changed)

	# تمرير top_bar_hbox يبني الزر فوراً؛ يمكن أيضاً استدعاء build_toggle_button لاحقاً
	if top_bar_hbox != null:
		build_toggle_button(top_bar_hbox)

	return hero_node


## ينشئ زر [E] ويضيفه للشريط — منفصل حتى تستطيع المراحل بناءه في ترتيبها الخاص.
func build_toggle_button(parent: HBoxContainer) -> Button:
	if parent == null:
		return null
	if _toggle_btn != null and is_instance_valid(_toggle_btn):
		return _toggle_btn
	_toggle_btn = Button.new()
	_toggle_btn.name = "HeroDirectControlButton"
	_toggle_btn.text = LANG.pick("🦸 Hero [E]", "🦸 البطل [E]")
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.add_theme_font_size_override("font_size", 11)
	_toggle_btn.pressed.connect(toggle_hero_control)
	parent.add_child(_toggle_btn)
	return _toggle_btn


func toggle_hero_control() -> void:
	if hero_node == null or not is_instance_valid(hero_node):
		return
	var next_state: bool = not bool(hero_node.get("direct_control_active"))
	hero_node.call("set_direct_control", next_state)


func _on_hero_control_changed(active: bool) -> void:
	if rts_camera != null:
		rts_camera.set("follow_target", hero_node if active else null)
	if _toggle_btn != null:
		_toggle_btn.text = LANG.pick("🦸 Hero: Active [E]", "🦸 البطل: نشط [E]") if active else LANG.pick("🦸 Hero [E]", "🦸 البطل [E]")
		_toggle_btn.modulate = Color("#00FFA3") if active else Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_E:
				toggle_hero_control()
				get_viewport().set_input_as_handled()
			elif k.keycode == KEY_F and hero_node != null and is_instance_valid(hero_node) and rts_camera != null:
				rts_camera.call("focus_on", hero_node.global_position)
				get_viewport().set_input_as_handled()
