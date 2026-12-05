extends SceneTree

## يُنتج لوحتي معاينة بصرية (Contact Sheets) للأصول الأصلية المعالَجة لـ ORACLE و PROMETHEUS
## في مجلد المخرجات للتحقق البصري من تفريغ الشفافية وتناسق الأسلوب.

const OUT_DIR: String = "C:/Users/CR_86/.gemini/antigravity/brain/d28c7d1d-2071-4933-9754-1df210c13d89"

const ORACLE_ITEMS: Array[String] = [
	"res://assets/processed/oracle/buildings/oracle_hq.png",
	"res://assets/processed/oracle/buildings/oracle_power_plant.png",
	"res://assets/processed/oracle/buildings/oracle_unit_factory.png",
	"res://assets/processed/oracle/buildings/oracle_mining_cave.png",
	"res://assets/processed/oracle/buildings/oracle_research_center.png",
	"res://assets/processed/oracle/buildings/oracle_diplomatic_tower.png",
	"res://assets/processed/oracle/buildings/oracle_bank.png",
	"res://assets/processed/oracle/buildings/oracle_financial_market.png",
	"res://assets/processed/oracle/units/oracle_trooper.png",
	"res://assets/processed/oracle/units/oracle_champion.png",
	"res://assets/processed/oracle/units/oracle_recon_drone.png",
	"res://assets/processed/oracle/units/oracle_maintenance_drone.png",
	"res://assets/processed/oracle/vehicles/oracle_vehicle.png",
	"res://assets/processed/oracle/vehicles/oracle_medevac_helicopter.png",
]

const PROM_ITEMS: Array[String] = [
	"res://assets/processed/prometheus/buildings/prometheus_hq.png",
	"res://assets/processed/prometheus/buildings/prometheus_power_plant.png",
	"res://assets/processed/prometheus/buildings/prometheus_unit_factory.png",
	"res://assets/processed/prometheus/buildings/prometheus_mining_cave.png",
	"res://assets/processed/prometheus/buildings/prometheus_research_center.png",
	"res://assets/processed/prometheus/buildings/prometheus_diplomatic_tower.png",
	"res://assets/processed/prometheus/buildings/prometheus_bank.png",
	"res://assets/processed/prometheus/buildings/prometheus_financial_market.png",
	"res://assets/processed/prometheus/units/prometheus_trooper.png",
	"res://assets/processed/prometheus/units/prometheus_champion.png",
	"res://assets/processed/prometheus/units/prometheus_recon_drone.png",
	"res://assets/processed/prometheus/units/prometheus_maintenance_drone.png",
	"res://assets/processed/prometheus/vehicles/prometheus_vehicle.png",
	"res://assets/processed/prometheus/vehicles/prometheus_medevac_helicopter.png",
]


const BACK_ITEMS: Array[String] = [
	"res://assets/processed/oracle/units/oracle_trooper_back.png",
	"res://assets/processed/oracle/units/oracle_champion_back.png",
	"res://assets/processed/oracle/units/oracle_recon_drone_back.png",
	"res://assets/processed/oracle/units/oracle_maintenance_drone_back.png",
	"res://assets/processed/oracle/vehicles/oracle_vehicle_back.png",
	"res://assets/processed/oracle/vehicles/oracle_medevac_helicopter_back.png",
	"res://assets/processed/prometheus/units/prometheus_trooper_back.png",
	"res://assets/processed/prometheus/units/prometheus_champion_back.png",
	"res://assets/processed/prometheus/units/prometheus_recon_drone_back.png",
	"res://assets/processed/prometheus/units/prometheus_maintenance_drone_back.png",
	"res://assets/processed/prometheus/vehicles/prometheus_vehicle_back.png",
	"res://assets/processed/prometheus/vehicles/prometheus_medevac_helicopter_back.png",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_build_sheet(
		ORACLE_ITEMS,
		4,
		4,
		Color(0.08, 0.05, 0.16, 1.0),
		Color(0.45, 0.30, 0.85, 1.0),
		OUT_DIR + "/oracle_assets_preview.png"
	)
	_build_sheet(
		PROM_ITEMS,
		4,
		4,
		Color(0.05, 0.10, 0.12, 1.0),
		Color(0.0, 0.85, 0.60, 1.0),
		OUT_DIR + "/prometheus_assets_preview.png"
	)
	_build_sheet(
		BACK_ITEMS,
		6,
		2,
		Color(0.07, 0.08, 0.14, 1.0),
		Color(0.35, 0.72, 0.85, 1.0),
		OUT_DIR + "/oracle_prometheus_back_preview.png"
	)
	quit(0)


func _build_sheet(paths: Array[String], cols: int, rows: int, bg_col: Color, border_col: Color, out_abs: String) -> void:
	var cell_sz: int = 320
	var pad: int = 20
	var inner: int = 276
	var w: int = cols * cell_sz + (cols + 1) * pad
	var h: int = rows * cell_sz + (rows + 1) * pad
	var canvas := Image.create(w, h, false, Image.FORMAT_RGBA8)
	canvas.fill(bg_col)

	var card_bg := Color(bg_col.r * 1.35, bg_col.g * 1.35, bg_col.b * 1.35, 1.0)
	for i: int in range(paths.size()):
		var col_idx: int = i % cols
		var row_idx: int = int(i / cols)
		var x0: int = pad + col_idx * (cell_sz + pad)
		var y0: int = pad + row_idx * (cell_sz + pad)
		canvas.fill_rect(Rect2i(x0, y0, cell_sz, cell_sz), card_bg)
		_draw_border(canvas, Rect2i(x0, y0, cell_sz, cell_sz), border_col, 2)

		var abs_p: String = ProjectSettings.globalize_path(paths[i])
		var src := Image.new()
		if src.load(abs_p) != OK or src.is_empty():
			push_warning("Missing sheet sprite: %s" % paths[i])
			continue
		if src.get_format() != Image.FORMAT_RGBA8:
			src.convert(Image.FORMAT_RGBA8)
		var scale_f: float = minf(float(inner) / maxf(float(src.get_width()), 1.0), float(inner) / maxf(float(src.get_height()), 1.0))
		var nw: int = maxi(1, int(round(float(src.get_width()) * scale_f)))
		var nh: int = maxi(1, int(round(float(src.get_height()) * scale_f)))
		src.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		var dx: int = x0 + int((cell_sz - nw) / 2)
		var dy: int = y0 + int((cell_sz - nh) / 2)
		canvas.blend_rect(src, Rect2i(0, 0, nw, nh), Vector2i(dx, dy))

	var err: Error = canvas.save_png(out_abs)
	if err != OK:
		push_error("Failed to save sheet %s (err=%d)" % [out_abs, err])
		return
	print("SAVED SHEET: %s (%dx%d)" % [out_abs, w, h])


func _draw_border(img: Image, r: Rect2i, col: Color, thick: int) -> void:
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, thick), col)
	img.fill_rect(Rect2i(r.position.x, r.position.y + r.size.y - thick, r.size.x, thick), col)
	img.fill_rect(Rect2i(r.position.x, r.position.y, thick, r.size.y), col)
	img.fill_rect(Rect2i(r.position.x + r.size.x - thick, r.position.y, thick, r.size.y), col)
