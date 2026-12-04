extends SceneTree

## معالجة الصور الخلفية الثلاث لوحدات ومركبات DEUS:
## - إزالة الخلفية البيضاء من الحواف الخارجية فقط عبر BFS (لا يمس الدروع البيضاء الداخلية أو الخطوط الداكنة)
## - توحيد الاتجاه نحو الأعلى-اليمين NE (flip_x لدرون الاستطلاع فقط)
## - مطابقة الحجم الفعلي لكل وحدة مع أبعاد نسختها الأمامية لتجنّب أي تغيّر مفاجئ في الحجم أثناء الحركة.

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const TARGETS: Array[Dictionary] = [
	{
		"id": "deus_combat_bot_back",
		"front": "res://assets/processed/deus/units/deus_combat_bot.png",
		"dst": "res://assets/processed/deus/units/deus_combat_bot_back.png",
		"flip_x": false,
		"match_axis": "y",
	},
	{
		"id": "deus_recon_drone_back",
		"front": "res://assets/processed/deus/units/deus_recon_drone.png",
		"dst": "res://assets/processed/deus/units/deus_recon_drone_back.png",
		"flip_x": true,
		"match_axis": "x",
	},
	{
		"id": "deus_medium_tank_back",
		"front": "res://assets/processed/deus/vehicles/deus_medium_tank.png",
		"dst": "res://assets/processed/deus/vehicles/deus_medium_tank_back.png",
		"flip_x": false,
		"match_axis": "x",
	},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for spec: Dictionary in TARGETS:
		var uid: String = str(spec["id"])
		var src_abs: String = ProjectSettings.globalize_path("res://assets/originals/deus/%s_orig.jpg" % uid)
		if not FileAccess.file_exists(src_abs):
			push_error("Missing original DEUS file: %s" % src_abs)
			quit(1)
			return

		var front_abs: String = ProjectSettings.globalize_path(str(spec["front"]))
		var dst_res: String = str(spec["dst"])
		var dst_abs: String = ProjectSettings.globalize_path(dst_res)

		var front_img := Image.new()
		if front_img.load(front_abs) != OK or front_img.is_empty():
			push_error("Failed to load front reference: %s" % front_abs)
			quit(1)
			return
		var front_rect: Rect2i = front_img.get_used_rect()

		var img := Image.new()
		if img.load(src_abs) != OK or img.is_empty():
			push_error("Failed to load %s" % src_abs)
			quit(1)
			return
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)

		if bool(spec.get("flip_x", false)):
			img.flip_x()

		if not POST.has_real_transparency(img):
			_remove_outer_white_background_bfs(img)

		img = POST.trim_transparent_margins(img, 4)

		var target_w: int = img.get_width()
		var target_h: int = img.get_height()
		var axis: String = str(spec.get("match_axis", "y"))
		if axis == "x" and img.get_width() > 0:
			var sc_x: float = float(front_rect.size.x) / float(img.get_width())
			target_w = maxi(1, int(round(float(img.get_width()) * sc_x)))
			target_h = maxi(1, int(round(float(img.get_height()) * sc_x)))
		elif img.get_height() > 0:
			var sc_y: float = float(front_rect.size.y) / float(img.get_height())
			target_w = maxi(1, int(round(float(img.get_width()) * sc_y)))
			target_h = maxi(1, int(round(float(img.get_height()) * sc_y)))

		if target_w != img.get_width() or target_h != img.get_height():
			img.resize(target_w, target_h, Image.INTERPOLATE_LANCZOS)

		var save_err: Error = img.save_png(dst_abs)
		if save_err != OK:
			push_error("Failed to save PNG %s (err=%d)" % [dst_abs, save_err])
			quit(1)
			return

		print("PROCESSED: %s -> %dx%d (front used: %dx%d) alpha=%s" % [
			dst_res,
			img.get_width(),
			img.get_height(),
			front_rect.size.x,
			front_rect.size.y,
			str(POST.has_real_transparency(img)),
		])

	quit(0)


static func _is_near_white_bg(c: Color) -> bool:
	var mx: float = maxf(c.r, maxf(c.g, c.b))
	var mn: float = minf(c.r, minf(c.g, c.b))
	return mn >= 0.88 and (mx - mn) <= 0.09


static func _remove_outer_white_background_bfs(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var total: int = w * h
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)

	var queue := PackedInt32Array()
	var head: int = 0

	for x: int in range(w):
		for y: int in [0, h - 1]:
			var idx: int = y * w + x
			if visited[idx] == 0 and _is_near_white_bg(img.get_pixel(x, y)):
				visited[idx] = 1
				queue.append(idx)
	for y: int in range(1, h - 1):
		for x: int in [0, w - 1]:
			var idx: int = y * w + x
			if visited[idx] == 0 and _is_near_white_bg(img.get_pixel(x, y)):
				visited[idx] = 1
				queue.append(idx)

	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % w
		var cy: int = cur / w
		img.set_pixel(cx, cy, Color(0.0, 0.0, 0.0, 0.0))

		if cx > 0:
			var n0: int = cur - 1
			if visited[n0] == 0 and _is_near_white_bg(img.get_pixel(cx - 1, cy)):
				visited[n0] = 1
				queue.append(n0)
		if cx + 1 < w:
			var n1: int = cur + 1
			if visited[n1] == 0 and _is_near_white_bg(img.get_pixel(cx + 1, cy)):
				visited[n1] = 1
				queue.append(n1)
		if cy > 0:
			var n2: int = cur - w
			if visited[n2] == 0 and _is_near_white_bg(img.get_pixel(cx, cy - 1)):
				visited[n2] = 1
				queue.append(n2)
		if cy + 1 < h:
			var n3: int = cur + w
			if visited[n3] == 0 and _is_near_white_bg(img.get_pixel(cx, cy + 1)):
				visited[n3] = 1
				queue.append(n3)

	# 1px feather on outer boundary pixels touching removed background
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			var idx: int = y * w + x
			if visited[idx] != 0:
				continue
			var touches_bg: bool = (
				visited[idx - 1] != 0 or visited[idx + 1] != 0
				or visited[idx - w] != 0 or visited[idx + w] != 0
			)
			if not touches_bg:
				continue
			var px: Color = img.get_pixel(x, y)
			var mn: float = minf(px.r, minf(px.g, px.b))
			var mx: float = maxf(px.r, maxf(px.g, px.b))
			if mn >= 0.72 and (mx - mn) <= 0.12:
				var fade: float = clampf((0.92 - mn) / 0.20, 0.0, 1.0)
				img.set_pixel(x, y, Color(px.r * 0.65, px.g * 0.65, px.b * 0.70, fade * 0.75))
