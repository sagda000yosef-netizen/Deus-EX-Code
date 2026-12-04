extends SceneTree

## اختبار قدرات الفصائل الخمسة (Faction Protocols) + أصوات الواجهة وردود الوحدات الصوتية.

const UI_AUDIO := preload("res://scripts/managers/rts_ui_audio.gd")
const PROTOCOL_SCRIPT := preload("res://scripts/managers/rts_faction_protocol.gd")
const AUDIO_DECK_SCRIPT := preload("res://scripts/managers/rts_audio_deck.gd")
const SELECTION_SCRIPT := preload("res://scripts/managers/rts_selection_manager.gd")
const COMBAT_UNIT_SCRIPT := preload("res://scripts/combat/rts_combat_unit.gd")
const BUILDING_SCRIPT := preload("res://scripts/buildings/rts_building.gd")
const ISO_MAP_SCRIPT := preload("res://scripts/managers/rts_iso_map.gd")
const FOG_SCRIPT := preload("res://scripts/managers/rts_fog_of_war.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _fail(msg: String) -> void:
	UI_AUDIO.clear_cache()
	push_error(msg)
	print("FAIL: " + msg)
	quit(1)


func _run_test() -> void:
	# 1) توليد جميع أصوات الواجهة وردود الوحدات الـ 12
	for key: String in UI_AUDIO.UI_KEYS:
		var st: AudioStreamWAV = UI_AUDIO.get_stream(key)
		if st == null or st.data.is_empty():
			_fail("RTSUiAudio failed to synthesize stream for: %s" % key)
			return

	# 2) ربط أزرار الواجهة بصورة متكررة (idempotent)
	var panel := VBoxContainer.new()
	var b1 := Button.new()
	var b2 := Button.new()
	panel.add_child(b1)
	panel.add_child(b2)
	root.add_child(panel)
	var first_bind: int = UI_AUDIO.attach_to_control_tree(panel)
	var second_bind: int = UI_AUDIO.attach_to_control_tree(panel)
	if first_bind != 2 or second_bind != 0:
		_fail("attach_to_control_tree must bind 2 then 0, got %d then %d" % [first_bind, second_bind])
		return
	panel.queue_free()

	# 3) RTSAudioDeck + RTSSelectionManager: ربط الإشارات بدون تكرار وتشغيل جميع أصوات الواجهة
	var deck: Node = AUDIO_DECK_SCRIPT.new()
	root.add_child(deck)
	var sel_mgr: Node2D = SELECTION_SCRIPT.new() as Node2D
	root.add_child(sel_mgr)
	await process_frame

	for key: String in UI_AUDIO.UI_KEYS:
		if not bool(deck.call("play_sfx", key)):
			_fail("RTSAudioDeck failed to play UI/unit key: %s" % key)
			return

	deck.call("bind_stage_signals", null, sel_mgr, null, null)
	deck.call("bind_stage_signals", null, sel_mgr, null, null)
	var conn_list: Array = sel_mgr.get_signal_connection_list("selection_updated")
	var deck_conns: int = 0
	for c: Dictionary in conn_list:
		if c.get("callable").get_object() == deck:
			deck_conns += 1
	if deck_conns != 1:
		_fail("Expected 1 deduplicated selection_updated connection on deck, got %d" % deck_conns)
		return

	# 4) اختبار الفصائل الخمسة في RTSFactionProtocol
	var units_layer := Node2D.new()
	var buildings_layer := Node2D.new()
	root.add_child(units_layer)
	root.add_child(buildings_layer)

	var ally := COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	ally.set("faction_id", "deus")
	ally.global_position = Vector2(100.0, 100.0)
	units_layer.add_child(ally)

	var rival := COMBAT_UNIT_SCRIPT.new() as CharacterBody2D
	rival.set("faction_id", "ares")
	rival.global_position = Vector2(180.0, 100.0)
	units_layer.add_child(rival)

	var bld := BUILDING_SCRIPT.new() as Node2D
	bld.set("building_data", load("res://data/buildings/deus_power_plant.tres"))
	bld.global_position = Vector2(120.0, 120.0)
	buildings_layer.add_child(bld)

	var iso_map := ISO_MAP_SCRIPT.new() as Node2D
	root.add_child(iso_map)
	var fog := FOG_SCRIPT.new() as Node2D
	root.add_child(fog)
	await process_frame
	fog.call("initialize", iso_map)

	var proto := PROTOCOL_SCRIPT.new() as Node2D
	root.add_child(proto)
	proto.call("configure", "deus", units_layer, buildings_layer, fog, null)

	# اختبار إشارات التحديد والأمر بالصوت
	sel_mgr.call("select_units", [ally] as Array[Node2D])
	sel_mgr.emit_signal("move_order_issued", Vector2(220.0, 160.0), 1)
	sel_mgr.emit_signal("attack_order_issued", rival, 1)
	sel_mgr.emit_signal("stop_order_issued", 1)

	# أ) DEUS: يخرج الحليف من STANDBY ويرفع sync_level
	ally.call("_enter_standby")
	ally.set("sync_level", 0.0)
	if not bool(proto.call("activate_protocol")):
		_fail("DEUS protocol failed to activate")
		return
	if bool(ally.get("is_in_standby")) or float(ally.get("sync_level")) <= 0.0:
		_fail("DEUS protocol must exit STANDBY on allied unit")
		return
	if bool(proto.call("activate_protocol")):
		_fail("Protocol must respect cooldown and block immediate re-use")
		return

	# ب) ARES: يضر المنافس القريب ويشغّل الجري ويعزّز الضرر
	proto.call("set_faction", "ares")
	var rival_before: float = float(rival.get("sync_level"))
	var ally_disr_before: float = float(ally.get("attack_disruption"))
	proto.call("activate_protocol")
	if float(rival.get("sync_level")) >= rival_before:
		_fail("ARES kinetic surge must disrupt nearby rival unit")
		return
	if not bool(ally.get("is_running")) or float(ally.get("attack_disruption")) <= ally_disr_before:
		_fail("ARES kinetic surge must enable run mode & boost attack_disruption on ally")
		return

	# ج) GAIA: يعالج الوحدة والمبنى الحليفين
	proto.call("set_faction", "gaia")
	ally.set("sync_level", 40.0)
	bld.set("sync_level", 40.0)
	proto.call("activate_protocol")
	if float(ally.get("sync_level")) <= 40.0 or float(bld.get("sync_level")) <= 40.0:
		_fail("GAIA bio equilibrium must restore sync on allied unit & building")
		return

	# د) ORACLE: يكشف ضباب الحرب ويشوش المنافس
	proto.call("set_faction", "oracle")
	var rival_before_oracle: float = float(rival.get("sync_level"))
	proto.call("activate_protocol")
	if int(fog.call("get_cell_state", Vector2i(40, 40))) != FOG_SCRIPT.VisState.VISIBLE:
		_fail("ORACLE quantum reveal must reveal distant fog cells")
		return
	if float(rival.get("sync_level")) >= rival_before_oracle:
		_fail("ORACLE quantum reveal must disrupt active rival units")
		return

	# هـ) PROMETHEUS: يفعّل القبة الذهبية ويعالج الحليف داخلها
	proto.call("set_faction", "prometheus")
	ally.set("sync_level", 50.0)
	proto.call("activate_protocol")
	if not bool(proto.get("_dome_active")) or float(ally.get("sync_level")) <= 50.0:
		_fail("PROMETHEUS aegis dome must activate and restore sync inside dome")
		return

	# 5) وجود زر البروتوكول في المراحل الأربع + ساحات الصراع
	for sp: String in [
		"res://scenes/battlefield/mission_01_system_reboot.tscn",
		"res://scenes/battlefield/mission_02_lost_signal.tscn",
		"res://scenes/battlefield/mission_gaia_equilibrium.tscn",
		"res://scenes/battlefield/scenario_01_prophecy_forest.tscn",
	]:
		var packed: PackedScene = load(sp) as PackedScene
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		await process_frame
		if inst.find_child("FactionProtocolButton", true, false) == null:
			_fail("Missing FactionProtocolButton in %s" % sp)
			return
		inst.queue_free()
		await process_frame

	proto.queue_free()
	fog.queue_free()
	iso_map.queue_free()
	bld.queue_free()
	rival.queue_free()
	ally.queue_free()
	buildings_layer.queue_free()
	units_layer.queue_free()
	sel_mgr.queue_free()
	deck.queue_free()
	await process_frame
	UI_AUDIO.clear_cache()

	print("PASS: All 5 Faction Protocols, UI audio synthesizer, button binding, and unit order comms verified.")
	quit(0)
