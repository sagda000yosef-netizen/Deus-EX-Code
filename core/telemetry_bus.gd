extends Node

## Central Autoload Signal Bus for Deus Ex Code Cyber-Olympics telemetry & match flow.

@warning_ignore_start("unused_signal")
signal unit_registered(unit_id: String, team_id: int, avatar_id: String)
signal unit_sync_changed(unit_id: String, current_sync: float, max_sync: float)
signal unit_standby_toggled(unit_id: String, is_standby: bool)
signal unit_entered_standby(unit_id: String, duration: float)
signal unit_recalibrated(unit_id: String)
signal agent_state_changed(unit_id: String, new_state_name: String)
signal avatar_decision_made(unit_id: String, state_name: String)
signal data_node_captured(team_id: int, points: int)
signal score_updated(team_id: int, points_delta: int)
signal team_total_score_changed(team_id: int, total_score: int)
signal gadget_activated(unit_id: String, gadget_id: String)
signal tag_switch_performed(team_id: int, outgoing_unit_id: String, incoming_unit_id: String)
signal match_timer_tick(seconds_left: int)
signal match_ended(winning_team_id: int, final_scores: Dictionary)
signal match_won(winning_team_id: int, xp_awarded: int, round_number: int)
@warning_ignore_restore("unused_signal")
signal language_changed(lang: String)
@warning_ignore_start("unused_signal")
signal player_agent_deployed(custom_config: Dictionary)
signal stat_node_collected(team_id: int, points: int)
signal stat_mirror_tick_scored(team_id: int, points: int)
signal stat_gadget_activated(team_id: int, gadget_name: String)
signal stat_energy_recharged(team_id: int, amount: float)
signal match_analytics_ready(winning_team_id: int, analytics_report: Dictionary)
signal world_feedback_requested(world_pos: Vector2, text: String, color: Color, sfx_type: String)
signal wireless_command_sent(team_id: int, command_name: String)
@warning_ignore_restore("unused_signal")

var current_language: String = "ar"


func is_arabic() -> bool:
	return current_language == "ar"


func set_language(lang: String) -> void:
	var normalized: String = "ar" if lang == "ar" else "en"
	if current_language == normalized:
		return
	current_language = normalized
	language_changed.emit(current_language)


func toggle_language() -> String:
	var next_lang: String = "en" if current_language == "ar" else "ar"
	set_language(next_lang)
	return current_language
