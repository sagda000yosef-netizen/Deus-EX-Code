extends SceneTree

## أداة تطوير (ليست اختبارًا): تفتح مشهدًا وتلتقط صورة إطار حقيقية إلى user:// بصيغة PNG.
## الاستخدام:
##   Godot --path . --script res://tools/capture_frame.gd -- --scene=res://scenes/intro/deus_intro_screen.tscn --after=6 --out=intro_06.png
## ملاحظة: تحتاج نافذة فعلية (لا تعمل مع --headless لأن محرك العرض يُعطّل).

var _scene_path: String = "res://scenes/intro/deus_intro_screen.tscn"
var _after: float = 6.0
var _out_name: String = "capture.png"
var _timer: float = 0.0
var _shot_taken: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--after="):
			_after = float(arg.trim_prefix("--after="))
		elif arg.begins_with("--out="):
			_out_name = arg.trim_prefix("--out=")
	if not ResourceLoader.exists(_scene_path):
		printerr("capture_frame: scene not found: " + _scene_path)
		quit(2)
		return
	change_scene_to_file(_scene_path)


func _process(delta: float) -> bool:
	_timer += delta
	if _shot_taken:
		return false
	if _timer < _after:
		return false
	_shot_taken = true
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("capture_frame: viewport texture unavailable")
		quit(3)
		return true
	var path: String = "user://" + _out_name
	var err: int = img.save_png(path)
	if err == OK:
		print("capture_frame: wrote " + ProjectSettings.globalize_path(path))
	else:
		printerr("capture_frame: save_png failed with %d" % err)
	quit(0 if err == OK else 4)
	return true
