@tool
extends RefCounted

## Utility helpers for alpha verification, safe margin trimming, aspect-preserving resizing,
## safe non-overwriting file naming, and checkerboard preview rendering.


static func has_real_transparency(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	return img.detect_alpha() != Image.ALPHA_NONE


## Crops transparent empty borders around the opaque/semi-transparent subject while preserving
## all dark opaque pixels (uses `Image.get_used_rect()`, never deletes black pixels).
static func trim_transparent_margins(img: Image, padding: int = 4) -> Image:
	if img == null or img.is_empty():
		return img

	var used: Rect2i = img.get_used_rect()
	if not used.has_area():
		return img

	var w: int = img.get_width()
	var h: int = img.get_height()
	var pad: int = maxi(0, padding)
	var x0: int = maxi(0, used.position.x - pad)
	var y0: int = maxi(0, used.position.y - pad)
	var x1: int = mini(w, used.position.x + used.size.x + pad)
	var y1: int = mini(h, used.position.y + used.size.y + pad)
	var crop_rect := Rect2i(x0, y0, x1 - x0, y1 - y0)
	if not crop_rect.has_area():
		return img

	return img.get_region(crop_rect)


## Scales down images larger than `max_dim` on their longest side while keeping exact aspect ratio.
static func resize_preserve_aspect(img: Image, max_dim: int) -> Image:
	if img == null or img.is_empty() or max_dim <= 0:
		return img

	var w: int = img.get_width()
	var h: int = img.get_height()
	var longest: int = maxi(w, h)
	if longest <= max_dim:
		return img

	var scale_factor: float = float(max_dim) / float(longest)
	var new_w: int = maxi(1, roundi(float(w) * scale_factor))
	var new_h: int = maxi(1, roundi(float(h) * scale_factor))

	var copy := img.duplicate() as Image
	copy.resize(new_w, new_h, Image.INTERPOLATE_LANCZOS)
	return copy


static func sanitize_filename(raw_name: String) -> String:
	var lowered: String = raw_name.strip_edges().to_lower()
	var out: String = ""
	var prev_underscore: bool = false

	for i: int in range(lowered.length()):
		var ch: String = lowered.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_alpha: bool = code >= 97 and code <= 122
		var is_digit: bool = code >= 48 and code <= 57
		if is_alpha or is_digit:
			out += ch
			prev_underscore = false
		elif ch == "_" or ch == "-" or ch == " ":
			if not prev_underscore and not out.is_empty():
				out += "_"
				prev_underscore = true

	while out.ends_with("_"):
		out = out.left(out.length() - 1)

	if out.is_empty():
		return "generated_asset"
	return out


## Ensures `res_dir` exists on disk and resolves a `.png` path.
## When `allow_overwrite` is false and `<stem>.png` exists, returns `<stem>_01.png`, `_02.png`, etc.
static func resolve_safe_save_path(res_dir: String, file_stem: String, allow_overwrite: bool) -> String:
	var dir_clean: String = res_dir.strip_edges()
	while dir_clean.ends_with("/") and dir_clean.length() > 6:
		dir_clean = dir_clean.left(dir_clean.length() - 1)
	if not dir_clean.begins_with("res://"):
		dir_clean = "res://assets/processed/deus/props"

	var abs_dir: String = ProjectSettings.globalize_path(dir_clean)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var stem: String = sanitize_filename(file_stem)
	var candidate: String = "%s/%s.png" % [dir_clean, stem]
	if allow_overwrite or not FileAccess.file_exists(candidate):
		return candidate

	for idx: int in range(1, 1000):
		var numbered: String = "%s/%s_%02d.png" % [dir_clean, stem, idx]
		if not FileAccess.file_exists(numbered):
			return numbered

	return "%s/%s_%d.png" % [dir_clean, stem, int(Time.get_unix_time_from_system())]


static func create_checkerboard_texture(width: int = 256, height: int = 256, cell: int = 16) -> ImageTexture:
	var w: int = maxi(16, width)
	var h: int = maxi(16, height)
	var c: int = maxi(4, cell)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var light := Color(0.24, 0.27, 0.33, 1.0)
	var dark := Color(0.15, 0.17, 0.22, 1.0)
	for y: int in range(h):
		for x: int in range(w):
			var even: bool = ((x / c) + (y / c)) % 2 == 0
			img.set_pixel(x, y, light if even else dark)
	return ImageTexture.create_from_image(img)
