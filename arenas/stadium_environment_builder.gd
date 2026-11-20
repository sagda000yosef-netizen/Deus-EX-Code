class_name StadiumEnvironmentBuilder
extends Node2D

## سكريبت لإضافة وتنسيق محيط الملعب الأولمبي (المتفرجين، المعلقين، والصحافة)
## يتم استدعاؤه تلقائياً في بداية كل مرحلة لتصغير الملعب نسبياً وتوفير مساحة المدرجات.

const STADIUM_BOUNDS: Rect2 = Rect2(Vector2(40.0, 40.0), Vector2(1072.0, 568.0))


func _ready() -> void:
	z_index = -8
	queue_redraw()


func _draw() -> void:
	# 1. رسم السوار الخارجي للاستاد الأولمبي (Stadium Outer Concourse) دون طمس أرضية الملعب
	draw_rect(STADIUM_BOUNDS, Color("#00F0FF"), false, 2.0)

	# 2. بناء مقاعد المتفرجين والجمهور (Spectator Stands / Tiers) على أطراف الاستاد بتأثير 2.5D
	_draw_spectator_stands()

	# 3. بناء مقصورة المعلقين في الأعلى (Commentator Booth)
	_draw_commentator_booth()

	# 4. بناء منصة الصحافة والإعلام على الجانبين (Press Box)
	_draw_press_boxes()


func _draw_spectator_stands() -> void:
	var stand_color: Color = Color("#11192C")
	var extrude_col: Color = Color("#091020")
	var border_col: Color = Color("#1F3050")

	# مدرجات علوية وسفلية مع جدار عمق 2.5D
	var top_stand: Rect2 = Rect2(Vector2(60.0, 14.0), Vector2(1032.0, 38.0))
	draw_rect(Rect2(Vector2(top_stand.position.x, top_stand.end.y), Vector2(top_stand.size.x, 8.0)), extrude_col, true)
	draw_rect(top_stand, stand_color, true)
	draw_rect(top_stand, border_col, false, 1.2)

	var bot_stand: Rect2 = Rect2(Vector2(60.0, 594.0), Vector2(1032.0, 42.0))
	draw_rect(Rect2(Vector2(bot_stand.position.x, bot_stand.end.y), Vector2(bot_stand.size.x, 10.0)), extrude_col, true)
	draw_rect(bot_stand, stand_color, true)
	draw_rect(bot_stand, border_col, false, 1.2)

	# رسم صفوف المقاعد كخطوط متقطعة دقيقة لتوحي بوجود آلاف المتفرجين
	for i: int in range(3):
		var dy: float = 9.0 + float(i * 10)
		draw_line(Vector2(72.0, top_stand.position.y + dy), Vector2(1080.0, top_stand.position.y + dy), Color(0.25, 0.45, 0.65, 0.35), 1.2)
		draw_line(Vector2(72.0, bot_stand.position.y + dy), Vector2(1080.0, bot_stand.position.y + dy), Color(0.25, 0.45, 0.65, 0.35), 1.2)


func _draw_commentator_booth() -> void:
	# مقصورة المعلقين في منتصف الحافة العلوية للاستاد مع ظل وعمق 2.5D
	var booth_rect: Rect2 = Rect2(Vector2(446.0, 6.0), Vector2(260.0, 32.0))
	draw_rect(Rect2(Vector2(booth_rect.position.x, booth_rect.end.y), Vector2(booth_rect.size.x, 8.0)), Color("#080C18"), true)
	draw_rect(booth_rect, Color("#0D1322"), true)
	draw_rect(booth_rect, Color("#B388FF"), false, 1.5)

	# محاكاة شاشة بث المعلقين المضيئة
	draw_rect(Rect2(Vector2(456.0, 10.0), Vector2(240.0, 24.0)), Color("#1A1530"), true)


func _draw_press_boxes() -> void:
	# منصات الصحافة والإعلام على الجانب الأيسر والأيمن مع عمق 2.5D
	var left_press: Rect2 = Rect2(Vector2(10.0, 220.0), Vector2(26.0, 180.0))
	draw_rect(Rect2(Vector2(left_press.position.x, left_press.end.y), Vector2(left_press.size.x, 8.0)), Color("#070B14"), true)
	draw_rect(left_press, Color("#0D1322"), true)
	draw_rect(left_press, Color("#FFD740"), false, 1.2)

	var right_press: Rect2 = Rect2(Vector2(1116.0, 220.0), Vector2(26.0, 180.0))
	draw_rect(Rect2(Vector2(right_press.position.x, right_press.end.y), Vector2(right_press.size.x, 8.0)), Color("#070B14"), true)
	draw_rect(right_press, Color("#0D1322"), true)
	draw_rect(right_press, Color("#FFD740"), false, 1.2)
