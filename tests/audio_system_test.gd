extends SceneTree

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	# 1. Verify Audio Buses
	for bus_name: String in ["Master", "BGM", "Weapons", "SFX", "Voice", "Ambience"]:
		_assert(AudioServer.get_bus_index(bus_name) != -1, "Missing audio bus: " + bus_name)

	# 2. Verify all 18 generated WAV files exist and load cleanly
	var wav_paths: Array[String] = [
		"res://assets/sounds/weapons/sfx_baton_strike_01.wav",
		"res://assets/sounds/weapons/sfx_baton_strike_02.wav",
		"res://assets/sounds/weapons/sfx_baton_strike_03.wav",
		"res://assets/sounds/weapons/sfx_rapid_pulse_01.wav",
		"res://assets/sounds/weapons/sfx_rapid_pulse_02.wav",
		"res://assets/sounds/weapons/sfx_rapid_pulse_03.wav",
		"res://assets/sounds/weapons/sfx_laser_beam_01.wav",
		"res://assets/sounds/weapons/sfx_laser_beam_02.wav",
		"res://assets/sounds/weapons/sfx_weapon_switch.wav",
		"res://assets/sounds/weapons/sfx_sync_hit_01.wav",
		"res://assets/sounds/weapons/sfx_sync_hit_02.wav",
		"res://assets/sounds/weapons/sfx_hero_jump.wav",
		"res://assets/sounds/weapons/sfx_hero_land.wav",
		"res://assets/sounds/weapons/sfx_standby_enter.wav",
		"res://assets/sounds/gadgets/sfx_kinetic_push.wav",
		"res://assets/sounds/gadgets/sfx_light_barrier.wav",
		"res://assets/sounds/gadgets/sfx_logic_scramble.wav",
		"res://assets/sounds/gadgets/sfx_weapon_charge.wav",
	]
	for p: String in wav_paths:
		_assert(ResourceLoader.exists(p), "Missing WAV resource: " + p)
		var wav := load(p) as AudioStreamWAV
		_assert(wav != null, "Failed to load AudioStreamWAV: " + p)
		if wav != null:
			_assert(wav.get_length() > 0.05, "WAV duration too short: " + p)

	# 3. Verify WeaponData .tres resources
	var w_paths: Array[String] = [
		"res://data/weapons/weapon_kinetic_baton.tres",
		"res://data/weapons/weapon_rapid_rifle.tres",
		"res://data/weapons/weapon_laser_beam.tres",
	]
	for wp: String in w_paths:
		var wd := load(wp) as WeaponData
		_assert(wd != null, "Failed to load WeaponData: " + wp)
		if wd != null:
			_assert(not wd.fire_sfx_id.is_empty(), "Empty fire_sfx_id on " + wp)
			_assert(not wd.impact_sfx_id.is_empty(), "Empty impact_sfx_id on " + wp)
			_assert(not wd.equip_sfx_id.is_empty(), "Empty equip_sfx_id on " + wp)
			_assert(wd.pitch_min < wd.pitch_max, "Invalid pitch range on " + wp)

	# 4. Verify SynthAudioManager
	var synth := SynthAudioManager.new()
	root.add_child(synth)
	await process_frame

	_assert(synth._sample_players.size() == SynthAudioManager.SAMPLE_POOL_SIZE, "SynthAudioManager sample pool mismatch")
	for key: String in SynthAudioManager.SFX_LIBRARY_DEF.keys():
		_assert(synth._sfx_streams.has(key), "SynthAudioManager missing loaded streams for: " + key)
		synth.play_sfx(key)
		# Verify debounce blocks immediate duplicate call without errors
		synth.play_sfx(key)

	# 5. Verify RTSAudioDeck + RTSHeroCommander binding
	var deck := RTSAudioDeck.new()
	root.add_child(deck)
	var hero := RTSHeroCommander.new()
	root.add_child(hero)
	await process_frame

	deck.bind_hero(hero)
	_assert(deck._sfx_players.size() == RTSAudioDeck.SFX_POOL_SIZE, "RTSAudioDeck SFX pool mismatch")
	_assert(deck._spatial_players.size() == RTSAudioDeck.SPATIAL_POOL_SIZE, "RTSAudioDeck spatial pool mismatch")

	for key: String in RTSAudioDeck.SFX_GROUPS.keys():
		_assert(deck.play_sfx(key), "RTSAudioDeck.play_sfx failed for: " + key)
	_assert(deck.play_sfx_at("laser_beam", Vector2(120.0, 240.0)), "RTSAudioDeck.play_sfx_at failed")

	var fired_count: Array[int] = [0]
	var jumped_count: Array[int] = [0]
	hero.weapon_fired.connect(func(_id: String, _pos: Vector2, _hit: bool) -> void: fired_count[0] += 1)
	hero.hero_jumped.connect(func(_pos: Vector2) -> void: jumped_count[0] += 1)

	hero.select_weapon(1)
	_assert(hero.fire_active_weapon(), "Hero fire_active_weapon failed")
	_assert(hero.trigger_jump(), "Hero trigger_jump failed")
	_assert(fired_count[0] == 1, "Hero weapon_fired signal did not emit")
	_assert(jumped_count[0] == 1, "Hero hero_jumped signal did not emit")

	# 6. Verify StageAudioBridge, SideViewPlayer, GadgetController scripts load cleanly
	var bridge_script := load("res://src/stage_audio_bridge.gd") as Script
	var player_script := load("res://src/player.gd") as Script
	var gadget_script := load("res://units/gadgets/gadget_controller.gd") as Script
	_assert(bridge_script != null and bridge_script.can_instantiate(), "StageAudioBridge script error")
	_assert(player_script != null and player_script.can_instantiate(), "SideViewPlayer script error")
	_assert(gadget_script != null and gadget_script.can_instantiate(), "GadgetController script error")

	for m_path: String in [
		"res://scripts/quests/mission_01_system_reboot.gd",
		"res://scripts/quests/mission_02_lost_signal.gd",
		"res://scripts/quests/deus_mining_diplomacy_hub.gd",
	]:
		var ms := load(m_path) as Script
		_assert(ms != null, "Quest script failed to load: " + m_path)

	synth.queue_free()
	deck.queue_free()
	hero.queue_free()
	await process_frame

	if _failures.is_empty():
		print("PASS: audio_system_test verified buses, 18 WAVs, WeaponData, SynthAudioManager, RTSAudioDeck, Hero, and scripts.")
		quit(0)
	else:
		print("FAILURES: ", _failures.size())
		quit(1)
