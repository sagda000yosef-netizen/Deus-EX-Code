class_name RTSGameFeelShakeDriver
extends Node

## مشغّل اهتزاز الكاميرا — تابع لـ RTSGameFeel.shake_camera().
## يُنشأ مرة واحدة لكل كاميرا، ويحرّك offset الكاميرا موجةً اضمحلالية.
## الشدة تتضاعف بقيمة الإعدادات DeusOptionsPanel.get_screen_shake_scale().

const OPTIONS := preload("res://ui/hud/deus_options_panel.gd")

var target_path: NodePath = NodePath("..")


func _process(delta: float) -> void:
	var cam := get_node_or_null(target_path) as Camera2D
	if cam == null:
		queue_free()
		return
	var t: float = float(cam.get_meta("deus_shake_t", 0.0))
	var dur: float = float(cam.get_meta("deus_shake_duration", 0.0))
	if dur <= 0.0 or t >= dur:
		cam.offset = Vector2.ZERO
		return
	t += delta
	cam.set_meta("deus_shake_t", t)
	var progress: float = t / dur
	var amp: float = float(cam.get_meta("deus_shake_intensity", 0.0)) * (1.0 - progress)
	amp *= OPTIONS.get_screen_shake_scale()
	cam.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
