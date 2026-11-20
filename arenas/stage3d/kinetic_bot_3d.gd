class_name KineticBot3D
extends CharacterBody3D

## روبوت التنس السيبراني ثلاثي الأبعاد (Stage 3D).
## يتنبأ بحركة الكرة على المحور Z ويلوّح بالمضرب الليزري تلقائياً، مع دعم أوامر BottomUplinkDeck.

const CYBERFORGE_ASSETS := preload("res://core/cyberforge_assets.gd")

@export var team_id: int = 0
@export var base_speed: float = 9.5
@export var power_throttle: float = 1.0
@export var direct_player_control: bool = false

var baton_pivot: Node3D
var is_swinging: bool = false
var _scramble_timer: float = 0.0
var _scramble_factor: float = 1.0
var _aim_bias: float = 0.0
var _smash_multiplier: float = 1.0
var _ring_material: StandardMaterial3D
var _manual_move_input: Vector2 = Vector2.ZERO
var _manual_aim_input: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("kinetic_bots_3d")
	_build_3d_robot_chassis()
	global_position = Vector3(-9.5 if team_id == 0 else 9.5, 0.0, 0.0)


func _build_3d_robot_chassis() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap: CylinderShape3D = CylinderShape3D.new()
	cap.radius = 0.65
	cap.height = 1.4
	col.shape = cap
	col.position = Vector3(0.0, 0.7, 0.0)
	add_child(col)

	var team_color: Color = Color("#00F0FF") if team_id == 0 else Color("#FF2A85")

	# جسم الروبوت الأساسي
	var body_mesh: MeshInstance3D = MeshInstance3D.new()
	body_mesh.name = "BodyChassis"
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.65
	cyl.height = 1.2
	body_mesh.mesh = cyl
	body_mesh.position = Vector3(0.0, 0.6, 0.0)

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color("#162238")
	body_mat.metallic = 0.7
	body_mat.roughness = 0.25
	body_mesh.material_override = body_mat
	add_child(body_mesh)

	# حلقة الطاقة المضيئة حول الروبوت
	var ring_mesh: MeshInstance3D = MeshInstance3D.new()
	ring_mesh.name = "EnergyRing"
	var torus: CylinderMesh = CylinderMesh.new()
	torus.top_radius = 0.68
	torus.bottom_radius = 0.68
	torus.height = 0.15
	ring_mesh.mesh = torus
	ring_mesh.position = Vector3(0.0, 0.85, 0.0)

	var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
	glow_mat.albedo_color = team_color
	glow_mat.emission_enabled = true
	glow_mat.emission = team_color
	glow_mat.emission_energy_multiplier = 2.8
	_ring_material = glow_mat
	ring_mesh.material_override = glow_mat
	add_child(ring_mesh)

	# ذراع المضرب الليزري (Baton)
	baton_pivot = Node3D.new()
	baton_pivot.name = "BatonPivot"
	baton_pivot.position = Vector3(0.0, 0.7, 0.0)
	add_child(baton_pivot)

	var blade: MeshInstance3D = MeshInstance3D.new()
	blade.name = "BatonBlade"
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.2, 0.15, 1.4)
	blade.mesh = box
	blade.position = Vector3(0.0, 0.0, 1.0)
	blade.material_override = glow_mat
	baton_pivot.add_child(blade)

	# شعار الدرون الطائر (CyberForge Recon Quad) أعلى الروبوت
	var drone_tex: Texture2D = CYBERFORGE_ASSETS.load_texture(CYBERFORGE_ASSETS.ASSET_DRONE)
	if drone_tex != null:
		var drone_sprite := Sprite3D.new()
		drone_sprite.name = "ReconDroneSprite3D"
		drone_sprite.texture = drone_tex
		drone_sprite.position = Vector3(0.0, 1.72, 0.0)
		drone_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		drone_sprite.pixel_size = 1.05 / float(maxi(drone_tex.get_height(), 1))
		drone_sprite.modulate = team_color.lerp(Color.WHITE, 0.65)
		add_child(drone_sprite)


func _physics_process(delta: float) -> void:
	if _scramble_timer > 0.0:
		_scramble_timer = maxf(_scramble_timer - delta, 0.0)
		if _scramble_timer <= 0.0:
			_scramble_factor = 1.0
			if _ring_material != null:
				var base_col: Color = Color("#00F0FF") if team_id == 0 else Color("#FF2A85")
				_ring_material.albedo_color = base_col
				_ring_material.emission = base_col

	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var balls: Array[Node] = tree.get_nodes_in_group("tennis_balls_3d")
	if balls.is_empty() or not is_instance_valid(balls[0]) or not (balls[0] is CharacterBody3D):
		return

	var ball: CharacterBody3D = balls[0] as CharacterBody3D
	var eff_speed: float = base_speed * power_throttle * _scramble_factor

	if direct_player_control:
		var basis_xz: Array[Vector3] = _get_camera_horizontal_basis()
		var world_move: Vector3 = basis_xz[0] * _manual_move_input.x + basis_xz[1] * (-_manual_move_input.y)
		if world_move.length_squared() > 0.002:
			world_move = world_move.normalized() * eff_speed * 1.15
			velocity.x = world_move.x
			velocity.z = world_move.z
		else:
			velocity.x = move_toward(velocity.x, 0.0, eff_speed * delta * 12.0)
			velocity.z = move_toward(velocity.z, 0.0, eff_speed * delta * 12.0)

		move_and_slide()
		global_position.x = clampf(global_position.x, -11.4, -1.6) if team_id == 0 else clampf(global_position.x, 1.6, 11.4)
		global_position.z = clampf(global_position.z, -6.4, 6.4)

		var can_hit_manual: bool = ball.call("can_be_hit_by_team", team_id) == true if ball.has_method("can_be_hit_by_team") else (ball.get("is_in_play") == true)
		if not is_swinging and can_hit_manual and Vector2(global_position.x - ball.global_position.x, global_position.z - ball.global_position.z).length() <= 2.15:
			_apply_manual_aim_bias()
			_swing_3d_baton(ball)
		return

	var target_x: float = -9.5 if team_id == 0 else 9.5
	var target_z: float = 0.0

	# التنبؤ بحركة الكرة على المحورين X و Z للتمركز خلف نقطة الارتداد الأولى
	var ball_dir_var: Variant = ball.get("move_dir")
	var ball_dir: Vector3 = ball_dir_var as Vector3 if ball_dir_var is Vector3 else Vector3.ZERO
	var approaching: bool = (team_id == 0 and ball_dir.x < 0.0) or (team_id == 1 and ball_dir.x > 0.0)
	var ball_on_my_side: bool = (team_id == 0 and ball.global_position.x < 0.0) or (team_id == 1 and ball.global_position.x >= 0.0)
	if approaching or ball_on_my_side:
		target_z = clampf(ball.global_position.z, -6.2, 6.2)
		if ball.has_method("get_intercept_x_for_team"):
			target_x = float(ball.call("get_intercept_x_for_team", team_id))

	var to_target: Vector2 = Vector2(target_x - global_position.x, target_z - global_position.z)
	if to_target.length() > 0.18:
		var move_dir_2d: Vector2 = to_target.normalized()
		velocity.x = move_dir_2d.x * eff_speed
		velocity.z = move_dir_2d.y * eff_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, eff_speed * delta * 10.0)
		velocity.z = move_toward(velocity.z, 0.0, eff_speed * delta * 10.0)

	move_and_slide()
	global_position.x = clampf(global_position.x, -11.4, -1.6) if team_id == 0 else clampf(global_position.x, 1.6, 11.4)
	global_position.z = clampf(global_position.z, -6.4, 6.4)

	# قانون التنس: لا يُسمح للروبوت بضرب الكرة إلا بعد ارتدادها مرة واحدة في ملعبه
	var can_hit: bool = ball.call("can_be_hit_by_team", team_id) == true if ball.has_method("can_be_hit_by_team") else (ball.get("is_in_play") == true)
	if not is_swinging and can_hit and Vector2(global_position.x - ball.global_position.x, global_position.z - ball.global_position.z).length() <= 2.25:
		_swing_3d_baton(ball)


func _swing_3d_baton(ball: CharacterBody3D) -> void:
	is_swinging = true
	if is_instance_valid(baton_pivot):
		var tw: Tween = create_tween()
		tw.tween_property(baton_pivot, "rotation_degrees:y", 110.0, 0.1)
		tw.tween_property(baton_pivot, "rotation_degrees:y", 0.0, 0.12)

	var prev_speed: float = float(ball.get("current_speed"))
	var next_speed: float = clampf(prev_speed * 1.07 * _smash_multiplier, 12.0, 23.0)
	_smash_multiplier = 1.0

	var landing_x: float = randf_range(5.5, 10.2) if team_id == 0 else randf_range(-10.2, -5.5)
	var landing_z: float = clampf(_aim_bias * 7.5, -5.6, 5.6) if not is_zero_approx(_aim_bias) else randf_range(-5.2, 5.2)
	_aim_bias = 0.0

	if ball.has_method("launch_shot"):
		ball.call("launch_shot", team_id, Vector3(landing_x, 0.35, landing_z), next_speed)
	else:
		var return_x: float = 1.0 if team_id == 0 else -1.0
		ball.set("move_dir", Vector3(return_x, 0.0, randf_range(-0.5, 0.5)).normalized())
		ball.set("current_speed", next_speed)

	var tree: SceneTree = get_tree()
	if tree != null:
		await tree.create_timer(0.3).timeout
	if is_inside_tree():
		is_swinging = false


func apply_scramble_3d(duration: float = 2.5, factor: float = 0.55) -> void:
	_scramble_timer = maxf(_scramble_timer, duration)
	_scramble_factor = clampf(factor, 0.25, 1.0)
	if _ring_material != null:
		_ring_material.albedo_color = Color("#B388FF")
		_ring_material.emission = Color("#B388FF")


## دوال التحكم اليدوي المباشر والتوافق مع BottomUplinkDeck
func set_direct_movement_input(dir_2d: Vector2, aim_2d: Vector2 = Vector2.ZERO) -> void:
	_manual_move_input = dir_2d.limit_length(1.0)
	_manual_aim_input = aim_2d.limit_length(1.0)


func trigger_manual_swing_3d(is_smash: bool = false) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null or is_swinging:
		return false
	var balls: Array[Node] = tree.get_nodes_in_group("tennis_balls_3d")
	if balls.is_empty() or not is_instance_valid(balls[0]) or not (balls[0] is CharacterBody3D):
		return false
	var ball: CharacterBody3D = balls[0] as CharacterBody3D
	var allowed: bool = ball.call("can_be_hit_by_team", team_id) == true if ball.has_method("can_be_hit_by_team") else (ball.get("is_in_play") == true)
	if not allowed:
		return false
	var horiz_dist: float = Vector2(global_position.x - ball.global_position.x, global_position.z - ball.global_position.z).length()
	if horiz_dist > 3.6:
		return false
	_smash_multiplier = maxf(_smash_multiplier, 1.32 if is_smash else 1.18)
	_apply_manual_aim_bias()
	_swing_3d_baton(ball)
	return true


func _apply_manual_aim_bias() -> void:
	var src_aim: Vector2 = _manual_aim_input if _manual_aim_input.length_squared() > 0.05 else _manual_move_input
	if src_aim.length_squared() > 0.05:
		var basis_xz: Array[Vector3] = _get_camera_horizontal_basis()
		var world_aim: Vector3 = basis_xz[0] * src_aim.x + basis_xz[1] * (-src_aim.y)
		_aim_bias = clampf(world_aim.z * 0.75, -0.75, 0.75)


func _get_camera_horizontal_basis() -> Array[Vector3]:
	var cam_right: Vector3 = Vector3(1.0, 0.0, 0.0)
	var cam_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	var vp: Viewport = get_viewport()
	var cam3d: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam3d != null:
		var cr: Vector3 = cam3d.global_transform.basis.x
		cr.y = 0.0
		if cr.length_squared() > 0.001:
			cam_right = cr.normalized()
		var cf: Vector3 = -cam3d.global_transform.basis.z
		cf.y = 0.0
		if cf.length_squared() > 0.001:
			cam_forward = cf.normalized()
	return [cam_right, cam_forward]


func set_throttle(new_throttle: float) -> void:
	power_throttle = new_throttle


func execute_wireless_command(cmd_name: String) -> void:
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	var feedback_sfx: String = "gadget_pulse"
	var feedback_label: String = ""
	var feedback_color: Color = Color("#00F0FF")

	match cmd_name:
		"collect_data", "tennis_smash":
			_smash_multiplier = 1.32
			power_throttle = maxf(power_throttle, 1.35)
			feedback_label = "⚡ SMASH SURGE"
			feedback_color = Color("#00FFA3")
			var balls := get_tree().get_nodes_in_group("tennis_balls_3d") if get_tree() != null else []
			if not balls.is_empty() and is_instance_valid(balls[0]) and balls[0] is CharacterBody3D:
				var ball_node := balls[0] as CharacterBody3D
				var allowed: bool = ball_node.call("can_be_hit_by_team", team_id) == true if ball_node.has_method("can_be_hit_by_team") else true
				if allowed and global_position.distance_to(ball_node.global_position) <= 3.4 and not is_swinging:
					_swing_3d_baton(ball_node)
		"control_mirror", "tennis_cross":
			_aim_bias = 0.65 if global_position.z < 0.0 else -0.65
			power_throttle = maxf(power_throttle, 1.2)
			feedback_label = "📐 CROSS ANGLE"
			feedback_color = Color("#B388FF")
		"recharge_sync", "tennis_mirror_aim":
			_aim_bias = -global_position.z * 0.08
			feedback_label = "🎯 MIRROR AIM"
			feedback_color = Color("#FFD740")
			feedback_sfx = "recharge_tick"
		"virtual_weapon_push":
			power_throttle = 1.55
			_smash_multiplier = 1.25
			_spawn_3d_shockwave(Color("#FF3366"))
			feedback_label = "🌊 KINETIC PUSH"
			feedback_color = Color("#FF3366")
		"deploy_light_barrier":
			_deploy_3d_light_barrier()
			feedback_label = "🛡️ LIGHT BARRIER"
			feedback_color = Color("#00F0FF")
		"trigger_logic_scramble":
			_trigger_3d_logic_scramble()
			feedback_label = "🌀 LOGIC SCRAMBLE"
			feedback_color = Color("#B388FF")

	if bus != null and not feedback_label.is_empty():
		bus.emit_signal("wireless_command_sent", team_id, cmd_name.to_upper())
		bus.emit_signal("world_feedback_requested", Vector2(576.0, 260.0), feedback_label, feedback_color, feedback_sfx)


func _spawn_3d_shockwave(col: Color) -> void:
	var wave := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.15
	cyl.height = 0.12
	wave.mesh = cyl
	wave.position = Vector3(0.0, 0.35, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.75
	wave.material_override = mat
	add_child(wave)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(wave, "scale", Vector3(3.4, 1.0, 3.4), 0.35)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(wave.queue_free)


func _deploy_3d_light_barrier() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return

	var barrier := StaticBody3D.new()
	var x_offset: float = -1.6 if team_id == 0 else 1.6
	barrier.position = Vector3(clampf(global_position.x + x_offset, -11.5, 11.5), 0.65, global_position.z)

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.25, 1.4, 3.4)
	col.shape = box_shape
	barrier.add_child(col)
	barrier.add_collision_exception_with(self)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.22, 1.3, 3.4)
	mesh_inst.mesh = box_mesh
	var mat := StandardMaterial3D.new()
	var team_col: Color = Color("#00F0FF") if team_id == 0 else Color("#FF2A85")
	mat.albedo_color = Color(team_col.r, team_col.g, team_col.b, 0.65)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = team_col
	mat.emission_energy_multiplier = 2.6
	mesh_inst.material_override = mat
	barrier.add_child(mesh_inst)

	parent_node.add_child(barrier)
	var tw: Tween = barrier.create_tween()
	tw.tween_interval(3.8)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(barrier.queue_free)


func _trigger_3d_logic_scramble() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group("kinetic_bots_3d"):
		if not is_instance_valid(node) or node == self:
			continue
		if int(node.get("team_id")) != team_id and node.has_method("apply_scramble_3d"):
			node.call("apply_scramble_3d", 2.5, 0.55)
