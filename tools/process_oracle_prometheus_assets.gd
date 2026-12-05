extends SceneTree

## معالجة صور ORACLE و PROMETHEUS من assets/originals/<faction>/*_orig.{png,jpg}
## إلى assets/processed/<faction>/{buildings,units,vehicles}/*.png
## - إزالة الخلفية البيضاء من الحواف الخارجية فقط عبر BFS + تنظيف حافة 1px
## - قص الهوامش الشفافة وتقليص الحجم مع الحفاظ على النسبة إلى حد أقصى 512px
## - يتخطى بهدوء الأصول غير المولدة بعد ليعمل الآن وعلى دفعات مستقبلية.

const POST := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const TARGETS: Array[Dictionary] = [
	# === ORACLE Buildings ===
	{"faction": "oracle", "id": "oracle_power_plant", "folder": "buildings"},
	{"faction": "oracle", "id": "oracle_unit_factory", "folder": "buildings"},
	{"faction": "oracle", "id": "oracle_mining_cave", "folder": "buildings"},
	{"faction": "oracle", "id": "oracle_research_center", "folder": "buildings"},
	{"faction": "oracle", "id": "oracle_diplomatic_tower", "folder": "buildings"},
	{"faction": "oracle", "id": "oracle_bank", "folder": "buildings"},
	{"faction": "oracle", "id": "oracle_financial_market", "folder": "buildings"},
	# === ORACLE Drones / Vehicles / Back ===
	{"faction": "oracle", "id": "oracle_recon_drone", "folder": "units"},
	{"faction": "oracle", "id": "oracle_maintenance_drone", "folder": "units"},
	{"faction": "oracle", "id": "oracle_medevac_helicopter", "folder": "vehicles"},
	{"faction": "oracle", "id": "oracle_trooper_back", "folder": "units"},
	{"faction": "oracle", "id": "oracle_champion_back", "folder": "units", "flip_x": true},
	{"faction": "oracle", "id": "oracle_recon_drone_back", "folder": "units", "flip_x": true},
	{"faction": "oracle", "id": "oracle_maintenance_drone_back", "folder": "units", "flip_x": true},
	{"faction": "oracle", "id": "oracle_vehicle_back", "folder": "vehicles"},
	{"faction": "oracle", "id": "oracle_medevac_helicopter_back", "folder": "vehicles", "flip_x": true},
	# === PROMETHEUS Buildings ===
	{"faction": "prometheus", "id": "prometheus_power_plant", "folder": "buildings"},
	{"faction": "prometheus", "id": "prometheus_unit_factory", "folder": "buildings"},
	{"faction": "prometheus", "id": "prometheus_mining_cave", "folder": "buildings"},
	{"faction": "prometheus", "id": "prometheus_research_center", "folder": "buildings"},
	{"faction": "prometheus", "id": "prometheus_diplomatic_tower", "folder": "buildings"},
	{"faction": "prometheus", "id": "prometheus_bank", "folder": "buildings"},
	{"faction": "prometheus", "id": "prometheus_financial_market", "folder": "buildings"},
	# === PROMETHEUS Drones / Vehicles / Back ===
	{"faction": "prometheus", "id": "prometheus_recon_drone", "folder": "units"},
	{"faction": "prometheus", "id": "prometheus_maintenance_drone", "folder": "units"},
	{"faction": "prometheus", "id": "prometheus_medevac_helicopter", "folder": "vehicles"},
	{"faction": "prometheus", "id": "prometheus_trooper_back", "folder": "units"},
	{"faction": "prometheus", "id": "prometheus_champion_back", "folder": "units"},
	{"faction": "prometheus", "id": "prometheus_recon_drone_back", "folder": "units"},
	{"faction": "prometheus", "id": "prometheus_maintenance_drone_back", "folder": "units"},
	{"faction": "prometheus", "id": "prometheus_vehicle_back", "folder": "vehicles", "flip_x": true},
	{"faction": "prometheus", "id": "prometheus_medevac_helicopter_back", "folder": "vehicles", "flip_x": true},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for fac: String in ["oracle", "prometheus"]:
		for folder: String in ["buildings", "units", "vehicles"]:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/processed/%s/%s" % [fac, folder]))

	var processed_count: int = 0
	var skipped_count: int = 0
	var uptodate_count: int = 0
	for spec: Dictionary in TARGETS:
		var fac: String = str(spec["faction"])
		var aid: String = str(spec["id"])
		var folder: String = str(spec["folder"])

		var src_abs: String = _find_original_abs(fac, aid)
		if src_abs.is_empty():
			skipped_count += 1
			continue

		var dst_res: String = "res://assets/processed/%s/%s/%s.png" % [fac, folder, aid]
		var dst_abs: String = ProjectSettings.globalize_path(dst_res)
		if FileAccess.file_exists(dst_abs) and FileAccess.get_modified_time(dst_abs) >= FileAccess.get_modified_time(src_abs):
			uptodate_count += 1
			continue

		var img := Image.new()
		var err: Error = img.load(src_abs)
		if err != OK or img.is_empty():
			push_error("Failed to load %s (err=%d)" % [src_abs, err])
			quit(1)
			return

		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if bool(spec.get("flip_x", false)):
			img.flip_x()

		if not POST.has_real_transparency(img):
			_remove_outer_white_background_bfs(img)
			if fac == "oracle" and aid != "oracle_medevac_helicopter" and not aid.ends_with("_back"):
				_clear_enclosed_white_pockets(img)
			elif aid == "prometheus_power_plant":
				_clear_flat_white_bg_pockets(img, 350)
			if aid != "oracle_champion_back":
				_remove_tiny_stray_islands(img, 400)
			_soften_white_fringe_pass(img)

		img = POST.trim_transparent_margins(img, 4)
		img = POST.resize_preserve_aspect(img, 512)

		var save_err: Error = img.save_png(dst_abs)
		if save_err != OK:
			push_error("Failed to save PNG %s (err=%d)" % [dst_abs, save_err])
			quit(1)
			return

		if not POST.has_real_transparency(img) or maxi(img.get_width(), img.get_height()) > 512:
			push_error("Validation failed for %s (%dx%d, alpha=%s)" % [dst_res, img.get_width(), img.get_height(), str(POST.has_real_transparency(img))])
			quit(1)
			return

		processed_count += 1
		print("PROCESSED: %s -> %dx%d alpha=%s" % [dst_res, img.get_width(), img.get_height(), str(POST.has_real_transparency(img))])

	print("SUMMARY: processed=%d up_to_date=%d skipped_missing=%d" % [processed_count, uptodate_count, skipped_count])
	quit(0)


static func _find_original_abs(faction: String, asset_id: String) -> String:
	for ext: String in ["png", "jpg", "jpeg"]:
		var res_p: String = "res://assets/originals/%s/%s_orig.%s" % [faction, asset_id, ext]
		var abs_p: String = ProjectSettings.globalize_path(res_p)
		if FileAccess.file_exists(abs_p):
			return abs_p
	return ""


static func _is_near_white_bg(c: Color) -> bool:
	var mx: float = maxf(c.r, maxf(c.g, c.b))
	var mn: float = minf(c.r, minf(c.g, c.b))
	return mn >= 0.89 and (mx - mn) <= 0.085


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
		var cy: int = int(cur / w)
		var c: Color = img.get_pixel(cx, cy)
		img.set_pixel(cx, cy, Color(c.r, c.g, c.b, 0.0))

		if cx > 0:
			var nl: int = cur - 1
			if visited[nl] == 0 and _is_near_white_bg(img.get_pixel(cx - 1, cy)):
				visited[nl] = 1
				queue.append(nl)
		if cx + 1 < w:
			var nr: int = cur + 1
			if visited[nr] == 0 and _is_near_white_bg(img.get_pixel(cx + 1, cy)):
				visited[nr] = 1
				queue.append(nr)
		if cy > 0:
			var nu: int = cur - w
			if visited[nu] == 0 and _is_near_white_bg(img.get_pixel(cx, cy - 1)):
				visited[nu] = 1
				queue.append(nu)
		if cy + 1 < h:
			var nd: int = cur + w
			if visited[nd] == 0 and _is_near_white_bg(img.get_pixel(cx, cy + 1)):
				visited[nd] = 1
				queue.append(nd)


static func _soften_white_fringe_pass(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var to_fade: Array[Vector2i] = []
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.1:
				continue
			var mx: float = maxf(c.r, maxf(c.g, c.b))
			var mn: float = minf(c.r, minf(c.g, c.b))
			if mn < 0.82 or (mx - mn) > 0.12:
				continue
			var trans_neighbors: int = 0
			if img.get_pixel(x - 1, y).a < 0.1: trans_neighbors += 1
			if img.get_pixel(x + 1, y).a < 0.1: trans_neighbors += 1
			if img.get_pixel(x, y - 1).a < 0.1: trans_neighbors += 1
			if img.get_pixel(x, y + 1).a < 0.1: trans_neighbors += 1
			if trans_neighbors >= 2:
				to_fade.append(Vector2i(x, y))
	for pt: Vector2i in to_fade:
		var pc: Color = img.get_pixel(pt.x, pt.y)
		img.set_pixel(pt.x, pt.y, Color(pc.r, pc.g, pc.b, 0.0))


static func _clear_enclosed_white_pockets(img: Image) -> void:
	## يُنظّف الجيوب البيضاء المغلقة داخل الحلقات المدارية لفصيل ORACLE فقط
	## (لأن لوحة ألوان ORACLE لا تحتوي أي أبيض نقي بخلاف الخلفية).
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.05:
				continue
			var mx: float = maxf(c.r, maxf(c.g, c.b))
			var mn: float = minf(c.r, minf(c.g, c.b))
			if mn >= 0.93 and (mx - mn) <= 0.045:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))


static func _clear_flat_white_bg_pockets(img: Image, min_area: int = 350) -> void:
	## يُنظّف الفراغات البيضاء المسطّحة المغلقة (مثل الفتحات بين الأنابيب والهيكل)
	## دون المساس بدرع PROMETHEUS اللؤلؤي المظلّل.
	var w: int = img.get_width()
	var h: int = img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	for sy: int in range(h):
		for sx: int in range(w):
			var s_idx: int = sy * w + sx
			if visited[s_idx] != 0:
				continue
			var sc: Color = img.get_pixel(sx, sy)
			if sc.a <= 0.1:
				continue
			var smx: float = maxf(sc.r, maxf(sc.g, sc.b))
			var smn: float = minf(sc.r, minf(sc.g, sc.b))
			if smn < 0.965 or (smx - smn) > 0.025:
				continue
			var comp := PackedInt32Array([s_idx])
			visited[s_idx] = 1
			var head: int = 0
			while head < comp.size():
				var cur: int = comp[head]
				head += 1
				var cx: int = cur % w
				var cy: int = int(cur / w)
				for n_idx: int in [cur - 1 if cx > 0 else -1, cur + 1 if cx + 1 < w else -1, cur - w if cy > 0 else -1, cur + w if cy + 1 < h else -1]:
					if n_idx < 0 or visited[n_idx] != 0:
						continue
					var nc: Color = img.get_pixel(n_idx % w, int(n_idx / w))
					if nc.a <= 0.1:
						continue
					var nmx: float = maxf(nc.r, maxf(nc.g, nc.b))
					var nmn: float = minf(nc.r, minf(nc.g, nc.b))
					if nmn >= 0.955 and (nmx - nmn) <= 0.03:
						visited[n_idx] = 1
						comp.append(n_idx)
			if comp.size() >= min_area:
				for p_idx: int in comp:
					var px: int = p_idx % w
					var py: int = int(p_idx / w)
					var pc: Color = img.get_pixel(px, py)
					img.set_pixel(px, py, Color(pc.r, pc.g, pc.b, 0.0))


static func _remove_tiny_stray_islands(img: Image, min_keep_area: int = 400) -> void:
	## يزيل أي خطوط/شوائب معزولة صغيرة جداً منفصلة عن جسم المبنى أو الوحدة الرئيسي.
	var w: int = img.get_width()
	var h: int = img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var comps: Array[PackedInt32Array] = []
	var max_size: int = 0
	for sy: int in range(h):
		for sx: int in range(w):
			var s_idx: int = sy * w + sx
			if visited[s_idx] != 0 or img.get_pixel(sx, sy).a <= 0.1:
				continue
			var comp := PackedInt32Array([s_idx])
			visited[s_idx] = 1
			var head: int = 0
			while head < comp.size():
				var cur: int = comp[head]
				head += 1
				var cx: int = cur % w
				var cy: int = int(cur / w)
				for dy: int in range(-1, 2):
					for dx: int in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nx: int = cx + dx
						var ny: int = cy + dy
						if nx >= 0 and nx < w and ny >= 0 and ny < h:
							var n_idx: int = ny * w + nx
							if visited[n_idx] == 0 and img.get_pixel(nx, ny).a > 0.1:
								visited[n_idx] = 1
								comp.append(n_idx)
			if comp.size() > max_size:
				max_size = comp.size()
			comps.append(comp)
	if max_size <= min_keep_area:
		return
	for c_arr: PackedInt32Array in comps:
		# لا نزيل القطع الكبيرة ولا نمس شظايا الكريستال المتوسطة؛ فقط الخطوط والنقاط الدقيقة < min_keep_area
		if c_arr.size() < min_keep_area:
			for p_idx: int in c_arr:
				var px: int = p_idx % w
				var py: int = int(p_idx / w)
				var pc: Color = img.get_pixel(px, py)
				img.set_pixel(px, py, Color(pc.r, pc.g, pc.b, 0.0))
