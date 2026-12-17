class_name CyberTennisBall3D
extends CharacterBody3D

## كرة التنس المضيئة ثلاثية الأبعاد لحلبة التنس الأولمبية (Stage 3D).
## تلتزم بقانون التنس الرسمي: يجب أن تلمس الكرة أرضية ملعب المستقبل مرة واحدة قبل التصدّي لها،
## ويُحتسب الهدف ضد المدافع إذا ارتدت مرتين في ملعبه أو خرجت عند خط النهاية، أو ضد الضارب إذا أخطأ الملعب (OUT).

signal ball_scored(scoring_team_id: int)

const BALL_RADIUS: float = 0.35
const GRAVITY: float = 22.0
const COURT_HALF_X: float = 12.0
const COURT_HALF_Z: float = 7.0
const NET_HEIGHT: float = 0.85

@export var base_speed: float = 12.5
var current_speed: float = 12.5
var move_dir: Vector3 = Vector3.ZERO
var vertical_vel: float = 0.0
var is_in_play: bool = false
var last_hit_team: int = -1
var current_court_side: int = 1 # 0 = أيسر (x < 0), 1 = أيمن (x >= 0)
var bounces_on_current_side: int = 0

var _ball_mesh: MeshInstance3D
var _shadow_disc: MeshInstance3D
var _prev_x: float = 0.0


func _ready() -> void:
	add_to_group("tennis_balls_3d")
	_build_glowing_sphere()
	reset_ball(0)


func _build_glowing_sphere() -> void:
	# الشكل الفيزيائي
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var sphere_shape: SphereShape3D = SphereShape3D.new()
	sphere_shape.radius = BALL_RADIUS
	col.shape = sphere_shape
	add_child(col)

	# المجسم الكروي المضيء
	_ball_mesh = MeshInstance3D.new()
	_ball_mesh.name = "BallMesh"
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = BALL_RADIUS
	sphere_mesh.height = BALL_RADIUS * 2.0
	_ball_mesh.mesh = sphere_mesh

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("#CCFF00")
	mat.emission_enabled = true
	mat.emission = Color("#CCFF00")
	mat.emission_energy_multiplier = 3.2
	_ball_mesh.material_override = mat
	add_child(_ball_mesh)

	# ظل أرضي يوضح ارتفاع الكرة وموقع سقوطها فوق الملعب
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.name = "GroundShadowDisc"
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.36
	disc_mesh.bottom_radius = 0.36
	disc_mesh.height = 0.02
	_shadow_disc.mesh = disc_mesh
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.55)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_disc.material_override = shadow_mat
	add_child(_shadow_disc)


func reset_ball(serving_team: int) -> void:
	var serve_x: float = -8.5 if serving_team == 0 else 8.5
	var start_pos: Vector3 = Vector3(serve_x, 1.15, 0.0)
	if is_inside_tree():
		global_position = start_pos
	else:
		position = start_pos

	_prev_x = start_pos.x
	is_in_play = false
	current_speed = base_speed
	last_hit_team = serving_team
	current_court_side = 0 if serve_x < 0.0 else 1
	bounces_on_current_side = 0
	move_dir = Vector3(1.0 if serving_team == 0 else -1.0, 0.0, 0.0)
	vertical_vel = 0.0
	_update_ground_shadow()

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.create_timer(0.9).timeout
	if not is_inside_tree():
		return

	# إرسال قوسي رسمي يعبر الشبكة ليسقط داخل مربع إرسال الخصم (يرتد مرة واحدة)
	var target_x: float = randf_range(4.2, 7.2) * (1.0 if serving_team == 0 else -1.0)
	var target_z: float = randf_range(-3.6, 3.6)
	launch_shot(serving_team, Vector3(target_x, BALL_RADIUS, target_z), base_speed)
	is_in_play = true


## إطلاق ضربة قوسية مدروسة تعبر الشبكة وتلمس أرضية ملعب الخصم أولاً
func launch_shot(hitting_team: int, target_landing: Vector3, shot_speed: float) -> void:
	var clamped_x: float = clampf(target_landing.x, 3.0, 10.6) if hitting_team == 0 else clampf(target_landing.x, -10.6, -3.0)
	var clamped_z: float = clampf(target_landing.z, -5.8, 5.8)
	var delta_xz: Vector2 = Vector2(clamped_x - global_position.x, clamped_z - global_position.z)
	var horiz_dist: float = maxf(delta_xz.length(), 1.0)

	current_speed = clampf(shot_speed, 9.0, 24.0)
	var dir_xz: Vector2 = delta_xz / horiz_dist
	move_dir = Vector3(dir_xz.x, 0.0, dir_xz.y).normalized()

	var flight_time: float = horiz_dist / current_speed
	var start_y: float = maxf(global_position.y, BALL_RADIUS + 0.2)
	# حساب السرعة الرأسية بحيث تسقط الكرة عند نقطة الهبوط داخل ملعب الخصم بعد عبور الشبكة
	vertical_vel = ((BALL_RADIUS - start_y) + 0.5 * GRAVITY * flight_time * flight_time) / maxf(flight_time, 0.15)
	# ضمان عبور قوس الشبكة المركزية بارتفاع كافٍ
	vertical_vel = maxf(vertical_vel, 5.4)

	last_hit_team = hitting_team
	bounces_on_current_side = 0


## التحقق من قانون اللمسة الواحدة: مسموح بالرد فقط بعد ارتداد الكرة مرة واحدة في ملعب اللاعب
func can_be_hit_by_team(team_id: int) -> bool:
	if not is_in_play:
		return false
	return current_court_side == team_id and bounces_on_current_side == 1


## إرجاع الإحداثي الأفقي X المتوقع للارتداد أو ما بعد الارتداد لمساعدة الروبوت على التمركز
func get_intercept_x_for_team(team_id: int) -> float:
	if bounces_on_current_side == 1:
		return clampf(global_position.x + move_dir.x * 1.4, -11.2, -1.8) if team_id == 0 else clampf(global_position.x + move_dir.x * 1.4, 1.8, 11.2)
	var default_x: float = -8.6 if team_id == 0 else 8.6
	if absf(move_dir.x) < 0.05:
		return default_x
	var fall_h: float = maxf(global_position.y - BALL_RADIUS, 0.0)
	var disc: float = maxf(vertical_vel * vertical_vel + 2.0 * GRAVITY * fall_h, 0.0)
	var est_time: float = clampf((vertical_vel + sqrt(disc)) / GRAVITY, 0.0, 1.5)
	var bounce_x: float = global_position.x + move_dir.x * current_speed * est_time
	var behind_bounce: float = bounce_x + (-1.6 if team_id == 0 else 1.6)
	return clampf(behind_bounce, -11.2, -2.2) if team_id == 0 else clampf(behind_bounce, 2.2, 11.2)


func _physics_process(delta: float) -> void:
	_update_ground_shadow()
	if not is_in_play:
		return

	_prev_x = global_position.x
	vertical_vel -= GRAVITY * delta

	var horiz_vel: Vector3 = Vector3(move_dir.x, 0.0, move_dir.z) * current_speed
	velocity = Vector3(horiz_vel.x, vertical_vel, horiz_vel.z)
	var collision: KinematicCollision3D = move_and_collide(velocity * delta)

	if collision != null:
		var normal: Vector3 = collision.get_normal()
		if absf(normal.z) > 0.35 or absf(normal.x) > 0.35:
			var flat_dir: Vector3 = Vector3(move_dir.x, 0.0, move_dir.z).bounce(Vector3(normal.x, 0.0, normal.z))
			if flat_dir.length_squared() > 0.001:
				move_dir = flat_dir.normalized()

		var collider: Object = collision.get_collider()
		if collider != null and collider.has_method("on_ball_hit"):
			collider.call("on_ball_hit", self)

	# إعادة ضبط عداد الارتداد عند عبور خط المنتصف (الشبكة)
	var new_side: int = 0 if global_position.x < 0.0 else 1
	if (_prev_x < 0.0 and global_position.x >= 0.0) or (_prev_x >= 0.0 and global_position.x < 0.0):
		current_court_side = new_side
		bounces_on_current_side = 0
		# فحص ملامسة الشبكة إذا كانت الكرة منخفضة جداً عن ارتفاع الشبكة
		if global_position.y < NET_HEIGHT - 0.15:
			var net_winner: int = 1 if last_hit_team == 0 else 0
			_on_team_scored(net_winner, 0 if net_winner == 1 else 1, "NET FAULT! +10")
			return
	else:
		current_court_side = new_side

	# اصطدام الكرة بأرضية الملعب وتطبيق قانون الارتداد
	if global_position.y <= BALL_RADIUS:
		global_position.y = BALL_RADIUS
		var landed_in_court: bool = (
			absf(global_position.x) <= COURT_HALF_X + 0.15
			and absf(global_position.z) <= COURT_HALF_Z + 0.15
		)
		if bounces_on_current_side == 0 and not landed_in_court:
			var fault_winner: int = 1 if last_hit_team == 0 else 0
			_on_team_scored(fault_winner, 0 if fault_winner == 1 else 1, "OUT! +10")
			return

		bounces_on_current_side += 1
		_spawn_bounce_ring(Vector3(global_position.x, 0.04, global_position.z))

		if bounces_on_current_side >= 2:
			# الكرة ارتدت مرتين في نفس الملعب -> نقطة للمنافس
			var winner: int = 1 - current_court_side
			_on_team_scored(winner, current_court_side, "2-BOUNCE! +10")
			return

		vertical_vel = clampf(absf(vertical_vel) * 0.78, 5.2, 8.2)

	# التحقق من خروج الكرة خلف خط الأساس بعد ارتدادها (أو مباشرة إذا لم تلمس الأرض)
	if global_position.x < -(COURT_HALF_X + 0.8):
		var scorer_left_out: int = 1 if bounces_on_current_side >= 1 else (1 if last_hit_team == 0 else 0)
		_on_team_scored(scorer_left_out, 0, "+10 🎾 POINT" if bounces_on_current_side >= 1 else "OUT! +10")
	elif global_position.x > (COURT_HALF_X + 0.8):
		var scorer_right_out: int = 0 if bounces_on_current_side >= 1 else (1 if last_hit_team == 0 else 0)
		_on_team_scored(scorer_right_out, 1, "+10 🎾 POINT" if bounces_on_current_side >= 1 else "OUT! +10")


func _update_ground_shadow() -> void:
	if _shadow_disc == null:
		return
	var height_above_floor: float = maxf(global_position.y - BALL_RADIUS, 0.0)
	_shadow_disc.position = Vector3(0.0, -height_above_floor - BALL_RADIUS + 0.03, 0.0)
	var scale_val: float = clampf(1.0 - height_above_floor * 0.12, 0.42, 1.0)
	_shadow_disc.scale = Vector3(scale_val, 1.0, scale_val)


func _spawn_bounce_ring(world_pos: Vector3) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.36
	ring.mesh = torus
	ring.position = world_pos

	var mat := StandardMaterial3D.new()
	var ring_col: Color = Color("#CCFF00") if bounces_on_current_side == 1 else Color("#FF5252")
	mat.albedo_color = ring_col
	mat.emission_enabled = true
	mat.emission = ring_col
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	parent_node.add_child(ring)

	var tw: Tween = ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(2.8, 1.0, 2.8), 0.38)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(ring.queue_free)


func _on_team_scored(scoring_team: int, next_server: int, badge_text: String = "+10 🎾 POINT") -> void:
	is_in_play = false
	ball_scored.emit(scoring_team)

	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null:
		bus.emit_signal("score_updated", scoring_team, 10)
		bus.emit_signal("stat_node_collected", scoring_team, 10)
		var palette: Dictionary = TeamPalette.get_team_colors(scoring_team)
		var team_color: Color = palette.get("primary", Color("#CCFF00")) as Color
		bus.emit_signal("world_feedback_requested", Vector2(576.0, 180.0), badge_text, team_color, "data_collect")

	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var synth: Node = tree.current_scene.find_child("SynthAudioManager", true, false)
		if synth != null and synth.has_method("play_crowd_cheer"):
			synth.call("play_crowd_cheer")

	reset_ball(next_server)


func apply_speed_modifier(multiplier: float) -> void:
	current_speed = clampf(current_speed * multiplier, 7.0, 26.0)
