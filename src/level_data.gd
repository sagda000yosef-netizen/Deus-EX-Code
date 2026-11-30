class_name LevelData
extends Resource

## ملف بيانات المرحلة الكامل (Data-Driven Level Configuration) يحدد الغرف والمشهد التالي وعرض الأرضية.

@export var level_id: String = "level_01"
@export var level_title: String = "Stage 01 — Calibration Corridor"
@export var next_scene_path: String = "res://scenes/level_02.tscn"
@export var floor_width: float = 4096.0
@export var rooms: Array[RoomData] = []
