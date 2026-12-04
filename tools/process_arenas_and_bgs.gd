extends SceneTree

## معالجة ساحات اللعب والخلفيات الناتجة من Nano Banana:
## - تحويل الصور الأصلية في assets/originals/arenas/*_orig.jpg إلى PNG بدقة قصوى 1920px مع حفظ النسبة.
## - إزالة الخلفية البيضاء من حواف ساحة ORACLE الماسية عبر BFS خارجي آمن دون مساس بالتفاصيل الداكنة.

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const ARENA_IDS: Array[String] = [
	"arena_deus_reboot_citadel",
	"arena_oracle_signal_sanctum",
	"arena_ares_iron_front",
	"arena_gaia_bio_domain",
]

const BG_IDS: Array[String] = [
	"bg_deus_reboot_citadel",
	"bg_oracle_signal_sanctum",
	"bg_ares_iron_front",
	"bg_gaia_bio_domain",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/environment/terrain"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/backgrounds_ready"))

	for aid: String in ARENA_IDS:
		var src_name: String = "arena_oracle_signal_sanctum_silver_orig.jpg" if aid == "arena_oracle_signal_sanctum" else ("%s_orig.jpg" % aid)
		var src_abs: String = ProjectSettings.globalize_path("res://assets/originals/arenas/%s" % src_name)
		var dst_abs: String = ProjectSettings.globalize_path("res://assets/environment/terrain/%s.png" % aid)
		var img := Image.new()
		var err: Error = img.load(src_abs)
		if err != OK or img.is_empty():
			push_error("Failed to load arena original: %s (err=%d)" % [src_abs, err])
			quit(1)
			return
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if aid == "arena_oracle_signal_sanctum":
			_remove_outer_white_background_bfs(img)
			img = POST.trim_transparent_margins(img, 4)
		img = POST.resize_preserve_aspect(img, 1920)
		var save_err: Error = img.save_png(dst_abs)
		if save_err != OK:
			push_error("Failed to save arena PNG: %s (err=%d)" % [dst_abs, save_err])
			quit(1)
			return
		print("ARENA READY: %s (%dx%d)" % [dst_abs, img.get_width(), img.get_height()])

	for bid: String in BG_IDS:
		var src_abs: String = ProjectSettings.globalize_path("res://assets/originals/arenas/%s_orig.jpg" % bid)
		var dst_abs: String = ProjectSettings.globalize_path("res://assets/backgrounds_ready/%s.png" % bid)
		var img := Image.new()
		var err: Error = img.load(src_abs)
		if err != OK or img.is_empty():
			push_error("Failed to load background original: %s (err=%d)" % [src_abs, err])
			quit(1)
			return
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		img = POST.resize_preserve_aspect(img, 1920)
		var save_err: Error = img.save_png(dst_abs)
		if save_err != OK:
			push_error("Failed to save background PNG: %s (err=%d)" % [dst_abs, save_err])
			quit(1)
			return
		print("BG READY: %s (%dx%d)" % [dst_abs, img.get_width(), img.get_height()])

	print("PASS: processed 4 arenas and 4 backgrounds.")
	quit(0)


static func _is_white_bg_pixel(c: Color) -> bool:
	return c.r >= 0.94 and c.g >= 0.94 and c.b >= 0.94 and (maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))) <= 0.05


static func _remove_outer_white_background_bfs(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return
	var total: int = w * h
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)

	var queue := PackedInt32Array()
	queue.resize(total)
	var head: int = 0
	var tail: int = 0

	for x: int in range(w):
		for y: int in [0, h - 1]:
			var idx: int = y * w + x
			if visited[idx] == 0 and _is_white_bg_pixel(img.get_pixel(x, y)):
				visited[idx] = 1
				queue[tail] = idx
				tail += 1
	for y: int in range(1, h - 1):
		for x: int in [0, w - 1]:
			var idx: int = y * w + x
			if visited[idx] == 0 and _is_white_bg_pixel(img.get_pixel(x, y)):
				visited[idx] = 1
				queue[tail] = idx
				tail += 1

	while head < tail:
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % w
		var cy: int = cur / w
		var col: Color = img.get_pixel(cx, cy)
		img.set_pixel(cx, cy, Color(col.r, col.g, col.b, 0.0))

		if cx > 0:
			var n: int = cur - 1
			if visited[n] == 0 and _is_white_bg_pixel(img.get_pixel(cx - 1, cy)):
				visited[n] = 1
				queue[tail] = n
				tail += 1
		if cx + 1 < w:
			var n: int = cur + 1
			if visited[n] == 0 and _is_white_bg_pixel(img.get_pixel(cx + 1, cy)):
				visited[n] = 1
				queue[tail] = n
				tail += 1
		if cy > 0:
			var n: int = cur - w
			if visited[n] == 0 and _is_white_bg_pixel(img.get_pixel(cx, cy - 1)):
				visited[n] = 1
				queue[tail] = n
				tail += 1
		if cy + 1 < h:
			var n: int = cur + w
			if visited[n] == 0 and _is_white_bg_pixel(img.get_pixel(cx, cy + 1)):
				visited[n] = 1
				queue[tail] = n
				tail += 1

	# تنعيم حافة بيكسل واحد عند الحدود مع البياض الشبه-شفاف
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			var idx: int = y * w + x
			if visited[idx] == 1:
				continue
			var touches_bg: bool = (
				visited[idx - 1] == 1 or visited[idx + 1] == 1
				or visited[idx - w] == 1 or visited[idx + w] == 1
			)
			if touches_bg:
				var c: Color = img.get_pixel(x, y)
				if c.r >= 0.88 and c.g >= 0.88 and c.b >= 0.88:
					img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.35))
