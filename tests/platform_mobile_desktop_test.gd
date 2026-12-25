extends SceneTree

## اختبار جاهزية المنصتين (الهواتف Android/iOS + الكمبيوتر Windows)
## وقابلية القراءة على شاشات الهواتف الصغيرة + التحكم باللمس + قوالب التصدير.

const PLATFORM := preload("res://scripts/core/rts_platform_profile.gd")
const RTS_CAMERA_SCRIPT := preload("res://scripts/managers/rts_camera.gd")
const SELECTION_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const MOBILE_OVERLAY_SCRIPT := preload("res://ui/hud/rts_mobile_touch_overlay.gd")
const OPTIONS_SCRIPT := preload("res://ui/hud/deus_options_panel.gd")
const SAVE_MGR := preload("res://core/local_save_manager.gd")

var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)


class MockUnit:
	extends Node2D

	var faction_id: String = "deus"
	var is_selected: bool = false
	var is_running: bool = false
	var last_move: Vector2 = Vector2.ZERO
	var last_forced_run: bool = false
	var last_attacked: Node2D = null

	func _ready() -> void:
		add_to_group("rts_units")
		var brain := MockBrain.new()
		brain.name = "RTSCombatBrain"
		brain.owner_unit = self
		add_child(brain)

	func is_player_owned() -> bool:
		return faction_id == "deus"

	func get_selection_radius() -> float:
		return 24.0

	func set_selected(s: bool) -> void:
		is_selected = s

	func set_run_mode(r: bool) -> void:
		is_running = r


class MockBrain:
	extends Node

	var owner_unit: MockUnit = null
	var _forced_run_order: bool = false

	func issue_move_order(dest: Vector2) -> void:
		if owner_unit != null:
			owner_unit.last_move = dest

	func issue_attack_order(enemy: Node2D) -> void:
		if owner_unit != null:
			owner_unit.last_attacked = enemy

	func issue_stop_order() -> void:
		pass


class MockHero:
	extends Node2D

	signal direct_control_changed(active: bool)

	var direct_control_active: bool = false

	func set_direct_control(active: bool) -> void:
		direct_control_active = active
		direct_control_changed.emit(active)


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var orig_touch_mode: String = PLATFORM.get_touch_controls_mode()
	var orig_scale_meta: float = float(Engine.get_meta(PLATFORM.UI_SCALE_META, 0.0))
	var orig_save: Dictionary = SAVE_MGR.load_game_data()

	_test_platform_profile_scaling()
	_test_hud_mobile_readability()
	_test_camera_touch_and_zoom()
	_test_selection_mobile_touch()
	await _test_mobile_touch_overlay()
	_test_options_persistence()
	_test_export_presets()

	# استعادة الحالة الأصلية
	PLATFORM.set_touch_controls_mode(orig_touch_mode)
	Engine.set_meta(PLATFORM.UI_SCALE_META, orig_scale_meta)
	SAVE_MGR.save_game_data(orig_save)

	await process_frame
	if _failed > 0:
		printerr("PLATFORM MOBILE/DESKTOP TEST FAILED: %d checks" % _failed)
		quit(1)
	else:
		print("ALL PLATFORM MOBILE/DESKTOP TESTS PASSED")
		quit(0)


func _test_platform_profile_scaling() -> void:
	# هاتف صغير 5.5" (1920x1080 @ 400 dpi -> ~5.5")
	var s_small: float = PLATFORM.compute_auto_ui_scale(Vector2i(1920, 1080), 400, true)
	_assert(is_equal_approx(s_small, 1.28), "Small 5.5-inch phone auto UI scale should be 1.28, got %.2f" % s_small)

	# هاتف 6.2" (2340x1080 @ 416 dpi -> ~6.2")
	var s_mid: float = PLATFORM.compute_auto_ui_scale(Vector2i(2340, 1080), 416, true)
	_assert(is_equal_approx(s_mid, 1.22), "6.2-inch phone auto UI scale should be 1.22, got %.2f" % s_mid)

	# جهاز لوحي 10" (2560x1600 @ 300 dpi -> ~10.0")
	var s_tab: float = PLATFORM.compute_auto_ui_scale(Vector2i(2560, 1600), 300, true)
	_assert(is_equal_approx(s_tab, 1.0), "10-inch tablet auto UI scale should be 1.0, got %.2f" % s_tab)

	# سطح المكتب في الوضع headless يكون 1.0
	var s_desk: float = PLATFORM.compute_auto_ui_scale()
	_assert(is_equal_approx(s_desk, 1.0), "Desktop/headless auto UI scale should be 1.0, got %.2f" % s_desk)

	PLATFORM.set_touch_controls_mode("always")
	_assert(PLATFORM.is_touch_ui_enabled(), "Touch UI must be enabled when mode is 'always'")
	PLATFORM.set_touch_controls_mode("hidden")
	_assert(not PLATFORM.is_touch_ui_enabled(), "Touch UI must be disabled when mode is 'hidden'")
	PLATFORM.set_touch_controls_mode("invalid_val")
	_assert(PLATFORM.get_touch_controls_mode() == "auto", "Invalid touch mode should fall back to 'auto'")


func _test_hud_mobile_readability() -> void:
	var hud_root := Control.new()
	var top_bar := PanelContainer.new()
	top_bar.offset_left = 10.0
	top_bar.offset_top = 6.0
	top_bar.offset_right = -10.0
	top_bar.offset_bottom = 36.0
	hud_root.add_child(top_bar)

	var hbox := HBoxContainer.new()
	top_bar.add_child(hbox)

	var small_lbl := Label.new()
	small_lbl.add_theme_font_size_override("font_size", 9)
	hbox.add_child(small_lbl)

	var small_btn := Button.new()
	small_btn.custom_minimum_size = Vector2(60.0, 22.0)
	small_btn.add_theme_font_size_override("font_size", 10)
	hbox.add_child(small_btn)

	var pip_btn := Button.new()
	pip_btn.custom_minimum_size = Vector2(12.0, 12.0)
	pip_btn.add_theme_font_size_override("font_size", 9)
	hbox.add_child(pip_btn)

	root.add_child(hud_root)
	PLATFORM.apply_hud_mobile_readability(hud_root, top_bar, true)

	_assert(small_lbl.get_theme_font_size("font_size") >= 12, "Label font < 12 should bump to >= 12")
	_assert(small_btn.get_theme_font_size("font_size") >= 12, "Button font < 12 should bump to >= 12")
	_assert(small_btn.custom_minimum_size.y >= 34.0, "Button height < 34 should bump to >= 34")
	_assert(pip_btn.custom_minimum_size.y < 34.0, "Tiny pip button should stay untouched")
	_assert(top_bar.offset_bottom - top_bar.offset_top >= 46.0, "Top bar height should be >= 46px")
	var has_scroll: bool = false
	for ch: Node in top_bar.get_children():
		if ch is ScrollContainer:
			has_scroll = true
	_assert(has_scroll, "Top bar HBoxContainer should be wrapped in ScrollContainer for narrow phones")

	root.remove_child(hud_root)
	hud_root.free()


func _test_camera_touch_and_zoom() -> void:
	var cam := RTS_CAMERA_SCRIPT.new() as Camera2D
	root.add_child(cam)
	cam.configure_bounds(Rect2(-1000.0, -1000.0, 2000.0, 2000.0), Vector2.ZERO)
	var z_before: float = float(cam.get("_target_zoom"))
	cam.call("zoom_by_step", 1.0)
	var z_after_in: float = float(cam.get("_target_zoom"))
	_assert(z_after_in > z_before, "zoom_by_step(+1) should zoom in")

	# محاكاة قرص بإصبعين (Pinch-to-Zoom)
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(300.0, 300.0)
	cam._unhandled_input(t0)

	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(400.0, 300.0)
	cam._unhandled_input(t1)
	_assert(bool(cam.call("is_multi_touch_active")), "Two active touches should trigger multi-touch state")

	var z_pinch_start: float = float(cam.get("_target_zoom"))
	var d1 := InputEventScreenDrag.new()
	d1.index = 1
	d1.position = Vector2(520.0, 300.0)
	cam._unhandled_input(d1)
	_assert(float(cam.get("_target_zoom")) > z_pinch_start, "Spreading two fingers should zoom in")

	t0.pressed = false
	cam._unhandled_input(t0)
	t1.pressed = false
	cam._unhandled_input(t1)
	_assert(not bool(cam.call("is_multi_touch_active")), "Releasing touches should clear multi-touch state")

	root.remove_child(cam)
	cam.free()


func _test_selection_mobile_touch() -> void:
	PLATFORM.set_touch_controls_mode("always")
	var container := Node2D.new()
	root.add_child(container)

	var ally := MockUnit.new()
	ally.faction_id = "deus"
	ally.position = Vector2(100.0, 100.0)
	container.add_child(ally)

	var enemy := MockUnit.new()
	enemy.faction_id = "ares"
	enemy.position = Vector2(260.0, 100.0)
	container.add_child(enemy)

	var sel := SELECTION_SCRIPT.new() as Node2D
	sel.set("units_container", container)
	root.add_child(sel)

	var count_all: int = int(sel.call("select_all_player_units"))
	_assert(count_all == 1 and ally.is_selected, "select_all_player_units should select only player-owned units")

	# وضع ذكي: النقر على أرض فارغة يصدر أمر حركة مع إبقاء التحديد
	sel.call("set_touch_order_mode", "smart")
	sel.set("_drag_start_world", Vector2(180.0, 220.0))
	sel.set("_drag_current_world", Vector2(180.0, 220.0))
	sel.call("_finish_left_selection", false)
	_assert(ally.is_selected and ally.last_move.distance_to(Vector2(180.0, 220.0)) < 5.0, "Smart tap on ground should move selected unit")

	# هامش اللمس الموسّع للعثور على الأعداء
	var found: Node2D = sel.call("find_enemy_at", Vector2(298.0, 100.0)) as Node2D
	_assert(found == enemy, "Touch selection padding should catch enemy slightly beyond desktop radius")

	root.remove_child(sel)
	sel.free()
	root.remove_child(container)
	container.free()


func _test_mobile_touch_overlay() -> void:
	var hub: Node = root.get_node_or_null("PlayerInputHub")
	var hero := MockHero.new()
	root.add_child(hero)
	var overlay := MOBILE_OVERLAY_SCRIPT.new() as CanvasLayer
	root.add_child(overlay)
	overlay.call("mount", {"hero_node": hero})

	# على الكمبيوتر في وضع auto يجب أن تكون الطبقة مخفية تمامًا
	PLATFORM.set_touch_controls_mode("auto")
	overlay.call("refresh_visibility")
	_assert(not bool(overlay.call("is_overlay_visible")), "Touch overlay must start hidden on desktop (auto)")

	# عند التفعيل اليدوي تظهر لوحة RTS و الجويستيك فورًا حتى قبل تفعيل وضع البطل
	PLATFORM.set_touch_controls_mode("always")
	overlay.call("refresh_visibility")
	_assert(bool(overlay.call("is_rts_pad_visible")), "RTS touch pad should be visible when touch mode is always")
	_assert(bool(overlay.call("is_joystick_visible")), "Hero joystick should be IMMEDIATELY visible on mobile")
	_assert(not bool(overlay.call("is_hero_pad_visible")), "Hero action pad should stay hidden until hero control starts")

	# تحريك الجويستيك يفعل قيادة البطل تلقائيًا ويبدل اللوحة لأزرار البطل
	var joy_node: Control = overlay.find_child("HeroTouchJoystick", true, false) as Control
	_assert(joy_node != null, "Overlay should expose HeroTouchJoystick")
	if joy_node != null:
		joy_node.emit_signal("joystick_engaged")
	_assert(hero.direct_control_active, "Engaging joystick should auto-enable hero direct control")
	_assert(bool(overlay.call("is_hero_pad_visible")), "Hero touch pad should appear when joystick engages")
	_assert(not bool(overlay.call("is_rts_pad_visible")), "RTS touch pad should hide during direct hero control")

	# زر التبديل يعيد اللاعب لوضع RTS
	var hero_btn: Button = overlay.find_child("TouchHeroToggleButton", true, false) as Button
	_assert(hero_btn != null, "Overlay should expose TouchHeroToggleButton")
	if hero_btn != null:
		hero_btn.pressed.emit()
	_assert(not hero.direct_control_active, "TouchHeroToggleButton should toggle hero direct control off")
	_assert(bool(overlay.call("is_rts_pad_visible")), "RTS touch pad should return after toggling hero off")

	if hub != null:
		hub.call("set_virtual_stance", 1)
		_assert(int(hub.call("get_virtual_stance")) == 1, "Virtual stance should store crouch")
		hub.call("set_virtual_stance", 0)

	hero.set_direct_control(false)
	root.remove_child(overlay)
	overlay.free()
	root.remove_child(hero)
	hero.free()
	await process_frame


func _test_options_persistence() -> void:
	var panel := OPTIONS_SCRIPT.new() as PanelContainer
	root.add_child(panel)
	panel.call("open_panel")

	var touch_always_btn: Button = panel.find_child("TouchModeBtn_always", true, false) as Button
	_assert(touch_always_btn != null, "Options panel should expose TouchModeBtn_always")
	if touch_always_btn != null:
		touch_always_btn.pressed.emit()
	var saved_after: Dictionary = SAVE_MGR.load_game_data()
	var opts: Dictionary = saved_after.get("options", {}) as Dictionary
	_assert(str(opts.get("touch_controls_mode", "")) == "always", "Options should persist touch_controls_mode")

	var scale_slider: HSlider = panel.find_child("Slider_ui_scale", true, false) as HSlider
	_assert(scale_slider != null, "Options panel should expose Slider_ui_scale")
	if scale_slider != null:
		scale_slider.value = 1.25
	var opts2: Dictionary = SAVE_MGR.load_game_data().get("options", {}) as Dictionary
	_assert(is_equal_approx(float(opts2.get("ui_scale", 0.0)), 1.25), "Options should persist ui_scale")

	root.remove_child(panel)
	panel.free()


func _test_export_presets() -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load("res://export_presets.cfg")
	_assert(err == OK, "export_presets.cfg should load cleanly")
	_assert(str(cfg.get_value("preset.0", "name", "")) == "Windows Desktop", "Preset 0 must be Windows Desktop")
	_assert(str(cfg.get_value("preset.1", "name", "")) == "Android", "Preset 1 must be Android")
	_assert(bool(cfg.get_value("preset.1.options", "texture_format/etc2_astc", false)), "Android preset must enable ETC2/ASTC")
	_assert(bool(cfg.get_value("preset.1.options", "architectures/arm64-v8a", false)), "Android preset must enable arm64-v8a")
	_assert(str(cfg.get_value("preset.2", "name", "")) == "iOS", "Preset 2 must be iOS")
	_assert(bool(cfg.get_value("preset.2.options", "texture_format/etc2_astc", false)), "iOS preset must enable ETC2/ASTC")
	for icon_key: String in [
		"launcher_icons/main_192x192",
		"launcher_icons/adaptive_foreground_432x432",
		"launcher_icons/adaptive_background_432x432",
	]:
		var ipath: String = str(cfg.get_value("preset.1.options", icon_key, ""))
		_assert(not ipath.is_empty() and FileAccess.file_exists(ipath), "Android icon must exist: %s -> %s" % [icon_key, ipath])
	var pcfg := ConfigFile.new()
	_assert(pcfg.load("res://project.godot") == OK, "project.godot should load cleanly")
	_assert(
		str(pcfg.get_value("application", "config/icon", "")) == "res://assets/icons/deus_app_icon_512.png",
		"project.godot config/icon should point to deus_app_icon_512.png"
	)
