extends Node

const DEFAULT_PROJECT_ID := "deus-ex-code-cr86"
const USER_CONFIG_PATH := "user://firebase_config.json"
const RES_CONFIG_PATH := "res://firebase_config.json"
const FIRESTORE_URL_TEMPLATE := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents"

signal agent_uploaded(success: bool)
signal opponent_agent_fetched(agent_config: Dictionary)
signal cloud_agent_document_fetched(document_data: Dictionary)
signal cloud_match_created(match_id: String, success: bool)
signal cloud_match_scores_updated(match_id: String, success: bool)

var project_id: String = DEFAULT_PROJECT_ID
var api_key: String = ""

@onready var http_request: HTTPRequest = HTTPRequest.new()


func _ready() -> void:
	add_child(http_request)
	_sync_credentials()


func _sync_credentials() -> void:
	var firebase := get_node_or_null("/root/FirebaseManager")
	if firebase != null:
		var fb_project := str(firebase.get("project_id")).strip_edges()
		var fb_key := str(firebase.get("api_key")).strip_edges()
		if not fb_project.is_empty():
			project_id = fb_project
		if not fb_key.is_empty():
			api_key = fb_key
		if not api_key.is_empty():
			return

	var config_path := USER_CONFIG_PATH if FileAccess.file_exists(USER_CONFIG_PATH) else RES_CONFIG_PATH
	if not FileAccess.file_exists(config_path):
		return

	var file := FileAccess.open(config_path, FileAccess.READ)
	if file == null:
		return
	var raw_text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var data := parsed as Dictionary
		var cfg_project := str(data.get("project_id", "")).strip_edges()
		var cfg_key := str(data.get("api_key", "")).strip_edges()
		if not cfg_project.is_empty() and cfg_project != "YOUR_FIREBASE_PROJECT_ID":
			project_id = cfg_project
		if not cfg_key.is_empty() and cfg_key != "YOUR_FIREBASE_WEB_API_KEY":
			api_key = cfg_key


func _firestore_base_url() -> String:
	return FIRESTORE_URL_TEMPLATE % project_id


## رفع إعدادات الوكيل الذكي للاعب إلى السحابة ليتمكن الآخرون من منافسته
func upload_player_agent(player_id: String, avatar_config: Dictionary) -> void:
	_sync_credentials()
	var clean_id := player_id.strip_edges()
	if clean_id.is_empty():
		push_warning("FirebaseBridge: player_id must not be empty.")
		agent_uploaded.emit(false)
		return

	var firebase := get_node_or_null("/root/FirebaseManager")
	if firebase != null and not await _ensure_authenticated(firebase):
		push_warning("FirebaseBridge: Authentication is required to upload cloud agents.")
		agent_uploaded.emit(false)
		return

	if firebase != null:
		var auth_uid: String = str(firebase.get("user_id")).strip_edges()
		if not auth_uid.is_empty():
			clean_id = auth_uid

	var url := "%s/cloud_agents/%s" % [_firestore_base_url(), clean_id.uri_encode()]
	if not api_key.is_empty():
		url += "?key=%s" % api_key.uri_encode()

	var headers := PackedStringArray(["Content-Type: application/json"])
	var fields := {
		"player_id": {"stringValue": clean_id},
		"archetype_id": {"stringValue": str(avatar_config.get("id", "architect"))},
		"config_json": {"stringValue": JSON.stringify(avatar_config)},
		"updated_at": {"integerValue": str(int(Time.get_unix_time_from_system()))},
	}

	if firebase != null and bool(firebase.call("is_authenticated")):
		var token := str(firebase.get("id_token"))
		var uid := str(firebase.get("user_id"))
		if not token.is_empty():
			headers.append("Authorization: Bearer %s" % token)
		if not uid.is_empty():
			fields["owner_uid"] = {"stringValue": uid}

	var payload := {"fields": fields}
	_send_request(
		url,
		headers,
		HTTPClient.METHOD_PATCH,
		JSON.stringify(payload),
		func(result: int, response_code: int, _raw_text: String) -> void:
			if response_code != 200:
				push_warning("FirebaseBridge: HTTP Error %d (Result: %d)" % [response_code, result])
				agent_uploaded.emit(false)
				return
			agent_uploaded.emit(true)
	)


## جلب وكيل ذكي لمنافس من السحابة لتشغيله في الحلبة
func fetch_opponent_agent(opponent_id: String) -> void:
	_sync_credentials()
	var clean_id := opponent_id.strip_edges()
	if clean_id.is_empty():
		push_warning("FirebaseBridge: opponent_id must not be empty.")
		opponent_agent_fetched.emit({})
		return

	var url := "%s/cloud_agents/%s" % [_firestore_base_url(), clean_id.uri_encode()]
	if not api_key.is_empty():
		url += "?key=%s" % api_key.uri_encode()

	var headers := PackedStringArray()
	var firebase := get_node_or_null("/root/FirebaseManager")
	if firebase != null and not await _ensure_authenticated(firebase):
		push_warning("FirebaseBridge: Authentication is required to read cloud agents.")
		opponent_agent_fetched.emit({})
		return
	if firebase != null and bool(firebase.call("is_authenticated")):
		var token := str(firebase.get("id_token"))
		if not token.is_empty():
			headers.append("Authorization: Bearer %s" % token)

	_send_request(
		url,
		headers,
		HTTPClient.METHOD_GET,
		"",
		func(result: int, response_code: int, raw_text: String) -> void:
			if response_code != 200:
				push_warning("FirebaseBridge: HTTP Error %d (Result: %d)" % [response_code, result])
				opponent_agent_fetched.emit({})
				return

			var parsed_response: Variant = JSON.parse_string(raw_text)
			if parsed_response is Dictionary:
				var response_dict := parsed_response as Dictionary
				var fields: Variant = response_dict.get("fields", null)
				if fields is Dictionary:
					var config_field: Variant = (fields as Dictionary).get("config_json", null)
					if config_field is Dictionary:
						var raw_config := str((config_field as Dictionary).get("stringValue", ""))
						var parsed_config: Variant = JSON.parse_string(raw_config)
						if parsed_config is Dictionary:
							opponent_agent_fetched.emit(parsed_config as Dictionary)
							return

			push_warning("FirebaseBridge: Invalid cloud_agents response format.")
			opponent_agent_fetched.emit({})
	)


## جلب مستند الوكيل السحابي كاملاً (بما فيه الطابع الزمني updated_at) لحل النزاعات
func fetch_cloud_agent_document(agent_id: String = "") -> void:
	_sync_credentials()
	var firebase: Node = get_node_or_null("/root/FirebaseManager")
	if firebase == null or not await _ensure_authenticated(firebase):
		cloud_agent_document_fetched.emit({})
		return

	var clean_id: String = agent_id.strip_edges()
	if clean_id.is_empty():
		clean_id = str(firebase.get("user_id")).strip_edges()
	if clean_id.is_empty():
		cloud_agent_document_fetched.emit({})
		return

	var url: String = "%s/cloud_agents/%s" % [_firestore_base_url(), clean_id.uri_encode()]
	if not api_key.is_empty():
		url += "?key=%s" % api_key.uri_encode()

	var headers: PackedStringArray = PackedStringArray()
	var token: String = str(firebase.get("id_token"))
	if not token.is_empty():
		headers.append("Authorization: Bearer %s" % token)

	_send_request(
		url,
		headers,
		HTTPClient.METHOD_GET,
		"",
		func(result: int, response_code: int, raw_text: String) -> void:
			if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
				cloud_agent_document_fetched.emit({})
				return
			var parsed: Variant = JSON.parse_string(raw_text)
			if parsed is Dictionary:
				cloud_agent_document_fetched.emit(parsed as Dictionary)
				return
			cloud_agent_document_fetched.emit({})
	)


## إنشاء جلسة مباراة 1v1 سحابية متوافقة مع قواعد /matches/{matchId}
func create_cloud_match(match_id: String, guest_id: String = "") -> void:
	_sync_credentials()
	var clean_match_id: String = match_id.strip_edges()
	if clean_match_id.is_empty():
		push_warning("FirebaseBridge: match_id must not be empty.")
		cloud_match_created.emit(clean_match_id, false)
		return

	var firebase: Node = get_node_or_null("/root/FirebaseManager")
	if firebase == null or not await _ensure_authenticated(firebase):
		push_warning("FirebaseBridge: Authentication is required to create a cloud match.")
		cloud_match_created.emit(clean_match_id, false)
		return

	var host_uid: String = str(firebase.get("user_id")).strip_edges()
	var token: String = str(firebase.get("id_token"))
	if host_uid.is_empty() or token.is_empty():
		cloud_match_created.emit(clean_match_id, false)
		return

	var now_ts: int = int(Time.get_unix_time_from_system())
	var fields: Dictionary = {
		"host_id": {"stringValue": host_uid},
		"scores": {
			"mapValue": {
				"fields": {
					"team_0": {"integerValue": "0"},
					"team_1": {"integerValue": "0"},
				}
			}
		},
		"status": {"stringValue": "active"},
		"created_at": {"integerValue": str(now_ts)},
		"updated_at": {"integerValue": str(now_ts)},
	}
	var clean_guest: String = guest_id.strip_edges()
	if not clean_guest.is_empty() and clean_guest != host_uid:
		fields["guest_id"] = {"stringValue": clean_guest}

	var url: String = "%s/matches/%s?currentDocument.exists=false" % [_firestore_base_url(), clean_match_id.uri_encode()]
	if not api_key.is_empty():
		url += "&key=%s" % api_key.uri_encode()

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % token,
	])
	_send_request(
		url,
		headers,
		HTTPClient.METHOD_PATCH,
		JSON.stringify({"fields": fields}),
		func(result: int, response_code: int, _raw_text: String) -> void:
			var ok: bool = response_code == 200
			if not ok:
				push_warning("FirebaseBridge: create_cloud_match HTTP Error %d (Result: %d)" % [response_code, result])
			cloud_match_created.emit(clean_match_id, ok)
	)


## تحديث نقاط المباراة تصاعدياً في السحابة دون المساس بهيكل المباراة أو هويات اللاعبين
func update_cloud_match_scores(match_id: String, team_0_score: int, team_1_score: int) -> void:
	_sync_credentials()
	var clean_match_id: String = match_id.strip_edges()
	if clean_match_id.is_empty():
		cloud_match_scores_updated.emit(clean_match_id, false)
		return

	var firebase: Node = get_node_or_null("/root/FirebaseManager")
	if firebase == null or not await _ensure_authenticated(firebase):
		cloud_match_scores_updated.emit(clean_match_id, false)
		return

	var token: String = str(firebase.get("id_token"))
	if token.is_empty():
		cloud_match_scores_updated.emit(clean_match_id, false)
		return

	var now_ts: int = int(Time.get_unix_time_from_system())
	var payload: Dictionary = {
		"fields": {
			"scores": {
				"mapValue": {
					"fields": {
						"team_0": {"integerValue": str(maxi(team_0_score, 0))},
						"team_1": {"integerValue": str(maxi(team_1_score, 0))},
					}
				}
			},
			"updated_at": {"integerValue": str(now_ts)},
		}
	}

	var url: String = "%s/matches/%s?currentDocument.exists=true&updateMask.fieldPaths=scores&updateMask.fieldPaths=updated_at" % [
		_firestore_base_url(),
		clean_match_id.uri_encode(),
	]
	if not api_key.is_empty():
		url += "&key=%s" % api_key.uri_encode()

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % token,
	])
	_send_request(
		url,
		headers,
		HTTPClient.METHOD_PATCH,
		JSON.stringify(payload),
		func(result: int, response_code: int, _raw_text: String) -> void:
			var ok: bool = response_code == 200
			if not ok:
				push_warning("FirebaseBridge: update_cloud_match_scores HTTP Error %d (Result: %d)" % [response_code, result])
			cloud_match_scores_updated.emit(clean_match_id, ok)
	)


func _ensure_authenticated(firebase: Node) -> bool:
	if bool(firebase.call("is_authenticated")):
		if not bool(firebase.call("is_token_expired")):
			return true

	if not bool(firebase.call("is_configured")):
		return false

	var state := {"done": false, "ok": false}
	var on_ok := func(_user_data: Dictionary) -> void:
		state["done"] = true
		state["ok"] = true
	var on_fail := func(_err: String) -> void:
		state["done"] = true
		state["ok"] = false

	firebase.connect("auth_succeeded", on_ok, CONNECT_ONE_SHOT)
	firebase.connect("auth_failed", on_fail, CONNECT_ONE_SHOT)
	firebase.call("restore_or_sign_in_anonymously")

	while not bool(state["done"]):
		await get_tree().process_frame

	if firebase.is_connected("auth_succeeded", on_ok):
		firebase.disconnect("auth_succeeded", on_ok)
	if firebase.is_connected("auth_failed", on_fail):
		firebase.disconnect("auth_failed", on_fail)

	return bool(state["ok"])


func _send_request(
	url: String,
	headers: PackedStringArray,
	method: HTTPClient.Method,
	body: String,
	on_complete: Callable
) -> void:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	req.request_completed.connect(
		func(result: int, response_code: int, _res_headers: PackedStringArray, res_body: PackedByteArray) -> void:
			req.queue_free()
			on_complete.call(result, response_code, res_body.get_string_from_utf8())
	)
	var err := req.request(url, headers, method, body)
	if err != OK:
		req.queue_free()
		on_complete.call(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
