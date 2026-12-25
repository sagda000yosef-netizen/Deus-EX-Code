class_name SectorMapNodes
extends Control

## خريطة قطاعات بصرية — عقد متوهجة على مسار متعرج (Zig-Zag) بدل شبكة البطاقات النصية.
## • كل عقدة: دائرة بحالة (مقفلة / مفتوحة / مكتملة) + أيقونة + عنوان قصير.
## • خطوط ربط متوهجة بين العقد (المكتملة مضيئة بالكامل).
## • نقر عقدة مفتوحة = إطلاق المرحلة (نفس سلوك sector_map_screen).
## • تُبنى بالكود بالكامل من بيانات RTSCampaignFlow.STAGES.

signal stage_clicked(stage_id: String)

const FLOW := preload("res://scripts/core/rts_campaign_flow.gd")
const UI_KIT := preload("res://ui/deus_ui_kit.gd")

const ACCENT := Color("#39A7DF")
const ACCENT_OK := Color("#2EB88B")
const ACCENT_WARN := Color("#E67E22")
const TEXT := Color("#2C241E")

const NODE_RADIUS: float = 34.0
const PULSE_SPEED: float = 2.2

## مواقع العقد تُوزّع تلقائيًا على مسار متعرج حسب عدد المراحل (STAGES.size())،
## بدلاً من مصفوفة ثابتة كانت تتوقف عند 4 مراحل فقط.
const NODE_POSITIONS: Array[Vector2] = []

var _status: Dictionary = {} # stage_id -> "locked"|"unlocked"|"completed"
var _hover_idx: int = -1
var _phase: float = 0.0
var _redraw_accum: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(900.0, 420.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	refresh_status()


func refresh_status() -> void:
	_status.clear()
	var cs: Node = get_node_or_null("/root/CampaignState")
	if cs == null:
		return
	for s: Dictionary in FLOW.STAGES:
		var sid: String = str(s.get("id", ""))
		if not sid.is_empty():
			_status[sid] = str(cs.call("get_stage_status", sid))


func _process(delta: float) -> void:
	var has_unlocked: bool = false
	for st: Variant in _status.values():
		if str(st) == "unlocked":
			has_unlocked = true
			break
	if not has_unlocked:
		return
	_phase = fmod(_phase + delta * PULSE_SPEED, TAU)
	_redraw_accum += delta
	if _redraw_accum >= 0.033:
		_redraw_accum = 0.0
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hover_idx = _node_at(mm.position)
		if _hover_idx != -1:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var idx: int = _node_at(mb.position)
			if idx >= 0 and idx < FLOW.STAGES.size():
				var sid: String = str((FLOW.STAGES[idx] as Dictionary).get("id", ""))
				if str(_status.get(sid, "locked")) != "locked":
					stage_clicked.emit(sid)
					accept_event()


func _node_radius() -> float:
	return 24.0 if FLOW.STAGES.size() > 8 else NODE_RADIUS


func _get_node_norm(index: int) -> Vector2:
	if index >= 0 and index < NODE_POSITIONS.size():
		return NODE_POSITIONS[index]
	var total: int = maxi(FLOW.STAGES.size(), 1)
	if total <= 8:
		var nx: float = lerpf(0.08, 0.92, float(index) / float(maxi(total - 1, 1)))
		var ny: float = 0.68 if (index % 2 == 0) else 0.32
		return Vector2(nx, ny)
	var per_row: int = ceili(float(total) * 0.5)
	var row: int = int(index / per_row)
	var col_in_row: int = index % per_row
	var denom: int = maxi(per_row - 1, 1)
	var t_x: float = float(col_in_row) / float(denom)
	if row % 2 == 1:
		t_x = 1.0 - t_x
	var nx2: float = lerpf(0.08, 0.92, t_x)
	var base_y: float = 0.25 if row == 0 else 0.72
	var jitter: float = -0.05 if (col_in_row % 2 == 0) else 0.05
	return Vector2(nx2, base_y + jitter)


func _get_node_pos(index: int, bounds: Rect2) -> Vector2:
	var norm: Vector2 = _get_node_norm(index)
	return bounds.position + Vector2(norm.x * bounds.size.x, norm.y * bounds.size.y)


func _node_at(pos: Vector2) -> int:
	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	var r: float = _node_radius()
	for i: int in range(FLOW.STAGES.size()):
		var p: Vector2 = _get_node_pos(i, bounds)
		if pos.distance_to(p) <= r + 10.0:
			return i
	return -1


func _draw() -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	if bounds.size.length() < 10.0:
		return

	# خطوط الربط
	for i: int in range(FLOW.STAGES.size() - 1):
		var a: Vector2 = _get_node_pos(i, bounds)
		var b: Vector2 = _get_node_pos(i + 1, bounds)
		var sid_a: String = str((FLOW.STAGES[i] as Dictionary).get("id", ""))
		var completed_a: bool = str(_status.get(sid_a, "locked")) == "completed"
		var line_col: Color = ACCENT_OK if completed_a else Color(0.75, 0.68, 0.58, 0.65)
		var line_w: float = 3.5 if completed_a else 2.0
		# خط متقطع للمقفل
		var segs: int = 24
		for s: int in range(segs):
			var t0: float = float(s) / float(segs)
			var t1: float = float(s + 1) / float(segs)
			var thickness: float = line_w * (1.0 if s % 2 == 0 else 0.4)
			draw_line(a.lerp(b, t0), a.lerp(b, t1), line_col, thickness, true)

	# العقد
	var nr: float = _node_radius()
	var is_compact: bool = FLOW.STAGES.size() > 8
	for i: int in range(FLOW.STAGES.size()):
		var stage: Dictionary = FLOW.STAGES[i] as Dictionary
		var sid: String = str(stage.get("id", ""))
		var st_str: String = str(_status.get(sid, "locked"))
		var p: Vector2 = _get_node_pos(i, bounds)
		var raw_accent := Color.from_string(str(stage.get("accent", "#0284C7")), ACCENT)
		var accent: Color = DeusUiKit.light_safe_accent(raw_accent)
		var unlocked: bool = st_str != "locked"
		var completed: bool = st_str == "completed"
		var hovered: bool = i == _hover_idx

		# هالة النبض للمفتوحة غير المكتملة
		if st_str == "unlocked":
			var pulse: float = 0.5 + 0.5 * sin(_phase * 2.0 + float(i) * 1.1)
			var halo_r: float = nr + 8.0 + pulse * 6.0
			draw_circle(p, halo_r, Color(accent.r, accent.g, accent.b, 0.14 + pulse * 0.10))
		elif completed:
			draw_circle(p, nr + 5.0, Color(ACCENT_OK.r, ACCENT_OK.g, ACCENT_OK.b, 0.14))

		# ظل ناعم دافئ أسفل العقدة
		draw_circle(p + Vector2(0.0, 4.0), nr + 1.0, Color(0.30, 0.22, 0.13, 0.12))

		# جسم العقدة
		var fill: Color
		if completed:
			fill = Color("#E7FAF3")
		elif unlocked:
			fill = Color("#FFFDF9")
		else:
			fill = Color("#ECE3D4")
		draw_circle(p, nr, fill)
		draw_arc(
			p,
			nr,
			0.0,
			TAU,
			40,
			ACCENT_OK if completed else (accent if unlocked else Color("#C7B49A")),
			3.2 if completed else (3.5 if unlocked else 1.8),
			true
		)
		if hovered and unlocked:
			draw_arc(p, nr + 5.0, 0.0, TAU, 40, accent, 2.0, true)

		# الرقم داخل العقدة أو علامة الإكمال
		var fnt: Font = DeusUiKit.arabic_font()
		if fnt == null:
			fnt = ThemeDB.fallback_font
		var num_sz: int = 18 if is_compact else 22
		if completed:
			draw_string(fnt, p + Vector2(-14.0, 7.0), "✔", HORIZONTAL_ALIGNMENT_CENTER, 30.0, num_sz, ACCENT_OK)
		elif unlocked:
			draw_string(fnt, p + Vector2(-14.0, 8.0), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 30.0, num_sz, TEXT)
		else:
			draw_string(fnt, p + Vector2(-14.0, 8.0), "🔒", HORIZONTAL_ALIGNMENT_CENTER, 30.0, 14 if is_compact else 16, Color("#8B7D6E"))

		# العنوان أسفل العقدة
		var title: String = FLOW.get_stage_title(stage)
		var lbl_w: float = 160.0 if is_compact else 220.0
		var lbl_sz: int = 11 if is_compact else 13
		var title_pos: Vector2 = p + Vector2(-lbl_w * 0.5, nr + 20.0)
		var tcol: Color = DeusUiKit.L_TEXT if unlocked else DeusUiKit.L_TEXT_SUBTLE
		if fnt != null:
			draw_string_outline(fnt, title_pos, title, HORIZONTAL_ALIGNMENT_CENTER, lbl_w, lbl_sz, 3, Color(1.0, 0.99, 0.97, 0.92))
			draw_string(fnt, title_pos, title, HORIZONTAL_ALIGNMENT_CENTER, lbl_w, lbl_sz, tcol)
