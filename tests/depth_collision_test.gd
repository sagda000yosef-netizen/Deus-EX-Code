extends SceneTree

const DEPTH_SCALER_SCRIPT := preload("res://arenas/components/depth_scaler.gd")
const DEPTH_SPRITE_SCRIPT := preload("res://arenas/components/depth_directional_sprite.gd")
const HERO_FRAMES_PATH: String = "res://data/animations/hero_sprite_frames.tres"

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] " + msg)
	else:
		_failures += 1
		push_error("[FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _make_box_body(is_static: bool, size: Vector2, pos: Vector2) -> CollisionObject2D:
	var body: CollisionObject2D = StaticBody2D.new() if is_static else CharacterBody2D.new()
	body.position = pos
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	col.shape = rect
	body.add_child(col)
	return body


func _run() -> void:
	# 1. اختبار flip_h يمين ويسار مع DepthDirectionalSprite
	var spr_scaler := DEPTH_SCALER_SCRIPT.new() as DepthScaler
	var spr_target := Node2D.new()
	spr_scaler.target = spr_target
	spr_scaler.tween_time = 0.05
	var spr := DEPTH_SPRITE_SCRIPT.new() as DepthDirectionalSprite
	spr.sprite_frames = load(HERO_FRAMES_PATH) as SpriteFrames
	spr.scaler = spr_scaler
	root.add_child(spr_target)
	root.add_child(spr_scaler)
	root.add_child(spr)
	await process_frame

	spr.face(-1.0)
	_assert(spr.flip_h, "face(-1.0) sets flip_h = true (facing left)")
	spr.face(1.0)
	_assert(not spr.flip_h, "face(1.0) sets flip_h = false (facing right)")
	spr_scaler.go_farther()
	spr.face(-1.0)
	_assert(not spr.flip_h and spr.animation == &"back", "face(-1.0) ignored while moving in depth (_depth_dir != 0)")
	spr.queue_free()
	spr_scaler.queue_free()
	spr_target.queue_free()

	# 2. اختبار عدم تصادم شخصية في طبقة بعيدة مع وحش في طبقة قريبة
	var player := _make_box_body(false, Vector2(32.0, 32.0), Vector2.ZERO) as CharacterBody2D
	var player_vis := Node2D.new()
	player.add_child(player_vis)
	var player_scaler := DEPTH_SCALER_SCRIPT.new() as DepthScaler
	player_scaler.target = player_vis
	player_scaler.collision_body = player
	player_scaler.stage = 0 # طبقة بعيدة
	player_scaler.tween_time = 0.01
	player.add_child(player_scaler)
	root.add_child(player)

	var monster := _make_box_body(false, Vector2(32.0, 32.0), Vector2(60.0, 0.0)) as CharacterBody2D
	var monster_vis := Node2D.new()
	monster.add_child(monster_vis)
	var monster_scaler := DEPTH_SCALER_SCRIPT.new() as DepthScaler
	monster_scaler.target = monster_vis
	monster_scaler.collision_body = monster
	monster_scaler.stage = 3 # طبقة قريبة
	monster_scaler.tween_time = 0.01
	monster.add_child(monster_scaler)
	root.add_child(monster)

	await physics_frame
	await physics_frame

	var far_vs_near_hit: KinematicCollision2D = player.move_and_collide(Vector2(100.0, 0.0))
	_assert(far_vs_near_hit == null and player.position.x > monster.position.x, "Far player (stage 0) passes through near monster (stage 3) without collision")

	# 3. التأكد أن الشخصية تصطدم بالوحش عندما يكونان في نفس الطبقة (stage 3)
	player.position = Vector2.ZERO
	player_scaler.set_stage(3)
	await create_timer(0.05).timeout
	await physics_frame
	var same_layer_hit: KinematicCollision2D = player.move_and_collide(Vector2(100.0, 0.0))
	_assert(same_layer_hit != null and same_layer_hit.get_collider() == monster, "Same-layer player (stage 3) collides with near monster (stage 3)")

	# 4. التأكد أن الأرضية والجدران (الطبقة 1) تعمل على جميع طبقات العمق (0..3)
	monster.queue_free()
	await process_frame

	var floor_body := _make_box_body(true, Vector2(400.0, 20.0), Vector2(0.0, 50.0)) as StaticBody2D
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	root.add_child(floor_body)

	var wall_body := _make_box_body(true, Vector2(20.0, 200.0), Vector2(80.0, 0.0)) as StaticBody2D
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	root.add_child(wall_body)

	await physics_frame
	for s: int in range(4):
		player_scaler.set_stage(s)
		await create_timer(0.05).timeout
		player.position = Vector2.ZERO
		await physics_frame
		var floor_hit: KinematicCollision2D = player.move_and_collide(Vector2(0.0, 60.0))
		_assert(floor_hit != null and floor_hit.get_collider() == floor_body, "Floor collides on depth stage %d" % s)

		player.position = Vector2.ZERO
		await physics_frame
		var wall_hit: KinematicCollision2D = player.move_and_collide(Vector2(120.0, 0.0))
		_assert(wall_hit != null and wall_hit.get_collider() == wall_body, "Wall collides on depth stage %d" % s)

	print("=== Depth Collision & Flip Test Complete: failures = %d ===" % _failures)
	quit(0 if _failures == 0 else 1)
