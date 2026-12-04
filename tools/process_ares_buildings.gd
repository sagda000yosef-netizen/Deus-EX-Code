extends SceneTree

## معالجة مباني ARES من assets/originals/ares/*_orig.jpg إلى assets/processed/ares/buildings/*.png
## - إزالة الخلفية البيضاء من الحواف الخارجية فقط عبر BFS (لا يمس أي تفاصيل داكنة)
## - قص الهوامش الشفافة وتقليص الحجم مع الحفاظ على النسبة إلى حد أقصى 512px.

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const BUILDING_IDS: Array[String] = [
	"ares_hq",
	"ares_power_plant",
	"ares_unit_factory",
	"ares_mining_cave",
	"ares_research_center",
	"ares_diplomatic_tower",
	"ares_bank",
	"ares_financial_market",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/processed/ares/buildings"))

	var processed_count: int = 0
	for bid: String in BUILDING_IDS:
		var src_abs: String = ProjectSettings.globalize_path("res://assets/originals/ares/%s_orig.jpg" % bid)
		if not FileAccess.file_exists(src_abs):
			var png_src: String = ProjectSettings.globalize_path("res://assets/originals/ares/%s_orig.png" % bid)
			if FileAccess.file_exists(png_src):
				src_abs = png_src
			else:
				print("SKIP (not generated yet): %s" % bid)
				continue

		var dst_res: String = "res://assets/processed/ares/buildings/%s.png" % bid
		var dst_abs: String = ProjectSettings.globalize_path(dst_res)

		var img := Image.new()
		var err: Error = img.load(src_abs)
		if err != OK or img.is_empty():
			push_error("Failed to load %s (err=%d)" % [src_abs, err])
			quit(1)
			return

		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)

		if not POST.has_real_transparency(img):
			_remove_outer_white_background_bfs(img)

		if bid == "ares_diplomatic_tower":
			_keep_largest_opaque_component(img)

		img = POST.trim_transparent_margins(img, 4)
		img = POST.resize_preserve_aspect(img, 512)

		var save_err: Error = img.save_png(dst_abs)
		if save_err != OK:
			push_error("Failed to save PNG %s (err=%d)" % [dst_abs, save_err])
			quit(1)
			return

		processed_count += 1
		print("PROCESSED: %s -> %dx%d alpha=%s" % [dst_res, img.get_width(), img.get_height(), str(POST.has_real_transparency(img))])

	if processed_count == 0:
		push_error("No ARES building originals found to process.")
		quit(1)
		return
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
				img.set_pixel(x, y, Color(px.r * 0.65, px.g * 0.62, px.b * 0.58, fade * 0.75))


static func _keep_largest_opaque_component(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var total: int = w * h
	var comp_id := PackedInt32Array()
	comp_id.resize(total)
	comp_id.fill(-1)

	var best_comp: int = -1
	var best_count: int = 0
	var next_comp: int = 0
	var queue := PackedInt32Array()

	for y: int in range(h):
		for x: int in range(w):
			var start_idx: int = y * w + x
			if comp_id[start_idx] != -1:
				continue
			if img.get_pixel(x, y).a <= 0.05:
				continue
			var cur_comp: int = next_comp
			next_comp += 1
			comp_id[start_idx] = cur_comp
			queue.resize(0)
			queue.append(start_idx)
			var head: int = 0
			while head < queue.size():
				var cur: int = queue[head]
				head += 1
				var cx: int = cur % w
				var cy: int = cur / w
				if cx > 0:
					var n0: int = cur - 1
					if comp_id[n0] == -1 and img.get_pixel(cx - 1, cy).a > 0.05:
						comp_id[n0] = cur_comp
						queue.append(n0)
				if cx + 1 < w:
					var n1: int = cur + 1
					if comp_id[n1] == -1 and img.get_pixel(cx + 1, cy).a > 0.05:
						comp_id[n1] = cur_comp
						queue.append(n1)
				if cy > 0:
					var n2: int = cur - w
					if comp_id[n2] == -1 and img.get_pixel(cx, cy - 1).a > 0.05:
						comp_id[n2] = cur_comp
						queue.append(n2)
				if cy + 1 < h:
					var n3: int = cur + w
					if comp_id[n3] == -1 and img.get_pixel(cx, cy + 1).a > 0.05:
						comp_id[n3] = cur_comp
						queue.append(n3)
			if queue.size() > best_count:
				best_count = queue.size()
				best_comp = cur_comp

	if best_comp == -1:
		return
	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			if comp_id[idx] != -1 and comp_id[idx] != best_comp:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
