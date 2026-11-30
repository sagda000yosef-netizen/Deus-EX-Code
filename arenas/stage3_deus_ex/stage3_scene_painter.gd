extends RefCounted
class_name Stage3ScenePainter

## رسّام مشهد المرحلة الثالثة (الخلفية/الأرضية/الغرفة/المحطة/الشريحة).
## يُستدعى paint() من _draw() للأب — لا يملك أي عقد؛ يعمل على CanvasItem.

var cfg: Dictionary = {}
var arena_tex: Texture2D = null
var terminal_tex: Texture2D = null
var chip_tex: Texture2D = null
var depth_bg_layers_empty: bool = true
var walk_rect: Rect2 = Rect2(70.0, 315.0, 1460.0, 225.0)
var deus_ex_room: Rect2 = Rect2(1270.0, 310.0, 280.0, 240.0)
var terminal_pos: Vector2 = Vector2(1440.0, 425.0)
var chip_pos: Vector2 = Vector2(680.0, 430.0)
var chip_on_ground: bool = true
var plant_duration: float = 3.0
var plant_progress: float = 0.0
var core_destroyed: bool = false
var core_pulse: float = 0.0
var mouse_parallax: Vector2 = Vector2.ZERO
var camera_position: Vector2 = Vector2.ZERO


func paint(canvas_item: CanvasItem) -> void:
	# 1. خلفية احتياطية فقط إذا لم تُبنَ طبقات DepthBackground
	if depth_bg_layers_empty:
		if arena_tex != null:
			canvas_item.draw_texture_rect(arena_tex, Rect2(-mouse_parallax * 0.5, Vector2(1600.0, 648.0) + mouse_parallax.abs()), false)
		else:
			canvas_item.draw_rect(Rect2(Vector2.ZERO, Vector2(1600.0, 648.0)), Color("#08101C"), true)

	_paint_parallax_skyline(canvas_item)

	# 2. تظليل أرضية الممر 2.5D وحدود الحركة
	canvas_item.draw_rect(walk_rect, Color(0.03, 0.08, 0.14, 0.42), true)
	canvas_item.draw_rect(walk_rect, Color(0.08, 0.65, 0.90, 0.35), false, 2.0)

	# 3. غرفة Deus EX المحصنة يمين الجسر
	var chamber_col: Color = Color("#00FFA3") if core_destroyed else Color("#FF3366")
	var glow_alpha: float = 0.25 + 0.12 * sin(core_pulse)
	canvas_item.draw_rect(deus_ex_room, Color(chamber_col.r, chamber_col.g, chamber_col.b, glow_alpha * 0.45), true)
	canvas_item.draw_rect(deus_ex_room, chamber_col, false, 3.0)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		canvas_item.draw_string(font, deus_ex_room.position + Vector2(24.0, 26.0), "غرفة DEUS EX — نواة الهدف", HORIZONTAL_ALIGNMENT_LEFT, 240.0, 14, chamber_col)

	# محطة Deus EX الرئيسية
	canvas_item.draw_circle(terminal_pos + Vector2(0.0, 8.0), 34.0, Color(0.0, 0.0, 0.0, 0.55))
	canvas_item.draw_arc(terminal_pos, 46.0, 0.0, TAU, 36, chamber_col, 2.5, true)
	if terminal_tex != null:
		canvas_item.draw_texture_rect(terminal_tex, Rect2(terminal_pos - Vector2(30.0, 56.0), Vector2(60.0, 64.0)), false)

	# حلقة تقدم زرع شريحة الفيروس
	if plant_progress > 0.01:
		var prog: float = clampf(plant_progress / plant_duration, 0.0, 1.0)
		canvas_item.draw_arc(terminal_pos + Vector2(0.0, -24.0), 54.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 40, Color("#00FFA3"), 5.5, true)

	# 4. شريحة الفيروس الملقاة على الجسر
	if chip_on_ground:
		var bob_y: float = -4.0 + sin(core_pulse * 1.4) * 4.0
		canvas_item.draw_circle(chip_pos + Vector2(0.0, 8.0), 18.0, Color(0.0, 0.0, 0.0, 0.5))
		canvas_item.draw_arc(chip_pos, 24.0, 0.0, TAU, 28, Color("#38BDF8"), 2.2, true)
		if chip_tex != null:
			canvas_item.draw_texture_rect(chip_tex, Rect2(chip_pos + Vector2(-18.0, -24.0 + bob_y), Vector2(36.0, 36.0)), false)


func _paint_parallax_skyline(canvas_item: CanvasItem) -> void:
	for layer_index: int in range(2):
		var scroll_factor: float = 0.18 if layer_index == 0 else 0.42
		var camera_weight: float = 1.0 - scroll_factor
		var layer_alpha: float = 0.34 if layer_index == 0 else 0.18
		canvas_item.draw_set_transform(
			Vector2(camera_position.x * camera_weight - mouse_parallax.x * (0.4 + 0.3 * layer_index), camera_position.y * camera_weight * 0.24 - mouse_parallax.y * 0.4),
			0.0,
			Vector2.ONE
		)
		for building_index: int in range(13):
			var width: float = 62.0 + fposmod(float(building_index * 37 + layer_index * 19), 76.0)
			var height: float = 110.0 + fposmod(float(building_index * 61 + layer_index * 43), 155.0)
			var x: float = -120.0 + float(building_index) * 145.0
			var top: float = 365.0 - height
			canvas_item.draw_rect(
				Rect2(Vector2(x, top), Vector2(width, height)),
				Color(0.015, 0.035, 0.075, layer_alpha),
				true
			)
			canvas_item.draw_rect(
				Rect2(Vector2(x, top), Vector2(2.0, height)),
				Color(0.05, 0.74, 0.92, layer_alpha * 0.75),
				true
			)
			for window_index: int in range(4):
				var window_y: float = top + 18.0 + float(window_index) * 30.0
				if window_y < 355.0:
					canvas_item.draw_rect(
						Rect2(Vector2(x + 12.0, window_y), Vector2(7.0, 3.0)),
						Color(0.18, 0.83, 1.0, layer_alpha * 0.65),
						true
					)
	canvas_item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
