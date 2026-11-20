extends Node

signal auth_succeeded(user_data: Dictionary)
signal auth_failed(error_message: String)
signal signed_out

signal document_saved(collection: String, document_id: String, data: Dictionary)
signal document_loaded(collection: String, document_id: String, data: Dictionary)
signal player_state_saved(state_data: Dictionary)
signal player_state_loaded(state_data: Dictionary)
signal leaderboard_loaded(entries: Array)
signal firestore_error(operation: String, error_message: String)

signal rtdb_data_received(path: String, data: Variant)
signal rtdb_write_completed(path: String)
signal rtdb_error(path: String, error_message: String)

signal agent_uploaded(success: bool)
signal opponent_agent_fetched(agent_config: Dictionary)

signal _refresh_finished(success: bool)

const USER_CONFIG_PATH := "user://firebase_config.json"
const RES_CONFIG_PATH := "res://firebase_config.json"
const SESSION_PATH := "user://firebase_session.cfg"

const PLACEHOLDER_API_KEY := "YOUR_FIREBASE_WEB_API_KEY"
const PLACEHOLDER_PROJECT_ID := "YOUR_FIREBASE_PROJECT_ID"

const AUTH_SIGN_UP_URL := "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=%s"
const AUTH_SIGN_IN_URL := "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=%s"
const AUTH_REFRESH_URL := "https://securetoken.googleapis.com/v1/token?key=%s"
const FIRESTORE_BASE_URL := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents"

var api_key := ""
var project_id := ""
var database_url := ""

var id_token := ""
var refresh_token := ""
var user_id := ""
var user_email := ""
var is_anonymous := false
var expires_at_unix := 0

var _is_refreshing := false


func _ready() -> void:
	load_config()
	_load_session()


func load_config() -> void:
	var config_path := USER_CONFIG_PATH if FileAccess.file_exists(USER_CONFIG_PATH) else RES_CONFIG_PATH
	if not FileAccess.file_exists(config_path):
		return

	var file := FileAccess.open(config_path, FileAccess.READ)
	if file == null:
		push_warning("FirebaseManager: Failed to open config file at %s." % config_path)
		return

	var raw_text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if not parsed is Dictionary:
		push_warning("FirebaseManager: Invalid JSON in %s." % config_path)
		return

	var data := parsed as Dictionary
	api_key = str(data.get("api_key", "")).strip_edges()
	project_id = str(data.get("project_id", "")).strip_edges()
	database_url = str(data.get("database_url", "")).strip_edges()
	if database_url.is_empty() and not project_id.is_empty() and project_id != PLACEHOLDER_PROJECT_ID:
		database_url = "https://%s-default-rtdb.firebaseio.com" % project_id


func configure(new_api_key: String, new_project_id: String, new_database_url: String = "") -> void:
	api_key = new_api_key.strip_edges()
	project_id = new_project_id.strip_edges()
	database_url = new_database_url.strip_edges()
	if database_url.is_empty() and not project_id.is_empty():
		database_url = "https://%s-default-rtdb.firebaseio.com" % project_id

	var payload := {
		"api_key": api_key,
		"project_id": project_id,
		"database_url": database_url,
	}
	var file := FileAccess.open(USER_CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		push_error("FirebaseManager: Failed to save configuration to %s." % USER_CONFIG_PATH)
		return
	file.store_string(JSON.stringify(payload, "  "))
	file.close()


func is_configured() -> bool:
	return (
		not api_key.is_empty()
		and api_key != PLACEHOLDER_API_KEY
		and not project_id.is_empty()
		and project_id != PLACEHOLDER_PROJECT_ID
	)


func is_rtdb_configured() -> bool:
	return (
		is_configured()
		and not database_url.is_empty()
		and not database_url.contains(PLACEHOLDER_PROJECT_ID)
	)


func is_authenticated() -> bool:
	return not id_token.is_empty() and not user_id.is_empty()


func is_token_expired() -> bool:
	if expires_at_unix <= 0:
		return false
	return int(Time.get_unix_time_from_system()) >= expires_at_unix - 60


func sign_in_anonymous() -> void:
	if not _check_config_for_auth():
		return

	var url := AUTH_SIGN_UP_URL % api_key
	var body := JSON.stringify({"returnSecureToken": true})
	_send_json_request(
		url,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		body,
		func(ok: bool, _code: int, data: Variant, err: String) -> void:
			if not ok:
				auth_failed.emit(err)
				return
			_handle_auth_response(data, true)
	)


func sign_up_email(email: String, password: String) -> void:
	if not _check_config_for_auth():
		return

	var url := AUTH_SIGN_UP_URL % api_key
	var body := JSON.stringify({
		"email": email.strip_edges(),
		"password": password,
		"returnSecureToken": true,
	})
	_send_json_request(
		url,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		body,
		func(ok: bool, _code: int, data: Variant, err: String) -> void:
			if not ok:
				auth_failed.emit(err)
				return
			_handle_auth_response(data, false)
	)


func sign_in_email(email: String, password: String) -> void:
	if not _check_config_for_auth():
		return

	var url := AUTH_SIGN_IN_URL % api_key
	var body := JSON.stringify({
		"email": email.strip_edges(),
		"password": password,
		"returnSecureToken": true,
	})
	_send_json_request(
		url,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		body,
		func(ok: bool, _code: int, data: Variant, err: String) -> void:
			if not ok:
				auth_failed.emit(err)
				return
			_handle_auth_response(data, false)
	)


func refresh_auth_token() -> void:
	if not _check_config_for_auth():
		_refresh_finished.emit(false)
		return
	if refresh_token.is_empty():
		auth_failed.emit("No refresh token available.")
		_refresh_finished.emit(false)
		return
	if _is_refreshing:
		return

	_is_refreshing = true
	var url := AUTH_REFRESH_URL % api_key
	var body := "grant_type=refresh_token&refresh_token=%s" % refresh_token.uri_encode()
	_send_json_request(
		url,
		PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
		HTTPClient.METHOD_POST,
		body,
		func(ok: bool, _code: int, data: Variant, err: String) -> void:
			_is_refreshing = false
			if not ok:
				auth_failed.emit(err)
				_refresh_finished.emit(false)
				return
			if not data is Dictionary:
				auth_failed.emit("Unexpected refresh response format.")
				_refresh_finished.emit(false)
				return

			var dict := data as Dictionary
			id_token = str(dict.get("id_token", ""))
			refresh_token = str(dict.get("refresh_token", refresh_token))
			user_id = str(dict.get("user_id", user_id))
			var expires_in := int(str(dict.get("expires_in", "3600")))
			expires_at_unix = int(Time.get_unix_time_from_system()) + expires_in
			_save_session()
			auth_succeeded.emit(_build_user_data())
			_refresh_finished.emit(true)
	)


func restore_or_sign_in_anonymously() -> void:
	if not is_configured():
		auth_failed.emit("Firebase is not configured.")
		return
	if not refresh_token.is_empty():
		if is_authenticated() and not is_token_expired():
			auth_succeeded.emit(_build_user_data())
		else:
			refresh_auth_token()
	else:
		sign_in_anonymous()


func sign_out() -> void:
	id_token = ""
	refresh_token = ""
	user_id = ""
	user_email = ""
	is_anonymous = false
	expires_at_unix = 0
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))
	signed_out.emit()


func save_document(collection: String, document_id: String, data: Dictionary) -> void:
	if not is_configured():
		firestore_error.emit("save_document", "Firebase is not configured.")
		return

	var clean_collection := _clean_segment(collection)
	var clean_doc_id := _clean_segment(document_id)
	if clean_collection.is_empty() or clean_doc_id.is_empty():
		firestore_error.emit("save_document", "Collection and document ID must not be empty.")
		return

	var url := "%s/%s/%s" % [_firestore_base_url(), clean_collection.uri_encode(), clean_doc_id.uri_encode()]
	var payload := {"fields": _to_firestore_fields(data)}
	_send_firestore_request(
		url,
		HTTPClient.METHOD_PATCH,
		JSON.stringify(payload),
		"save_document",
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("save_document", err)
				return
			var saved_fields := data
			if response_data is Dictionary and (response_data as Dictionary).has("fields"):
				saved_fields = _from_firestore_fields((response_data as Dictionary).get("fields", {}))
			document_saved.emit(clean_collection, clean_doc_id, saved_fields)
	)


func load_document(collection: String, document_id: String) -> void:
	if not is_configured():
		firestore_error.emit("load_document", "Firebase is not configured.")
		return

	var clean_collection := _clean_segment(collection)
	var clean_doc_id := _clean_segment(document_id)
	if clean_collection.is_empty() or clean_doc_id.is_empty():
		firestore_error.emit("load_document", "Collection and document ID must not be empty.")
		return

	var url := "%s/%s/%s" % [_firestore_base_url(), clean_collection.uri_encode(), clean_doc_id.uri_encode()]
	_send_firestore_request(
		url,
		HTTPClient.METHOD_GET,
		"",
		"load_document",
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("load_document", err)
				return
			if not response_data is Dictionary:
				firestore_error.emit("load_document", "Unexpected document payload.")
				return
			var fields: Dictionary = (response_data as Dictionary).get("fields", {})
			var decoded := _from_firestore_fields(fields)
			document_loaded.emit(clean_collection, clean_doc_id, decoded)
	)


func save_player_state(state_data: Dictionary) -> void:
	if not is_authenticated():
		firestore_error.emit("save_player_state", "User is not authenticated.")
		return

	var url := "%s/players/%s" % [_firestore_base_url(), user_id.uri_encode()]
	var payload := {"fields": _to_firestore_fields(state_data)}
	_send_firestore_request(
		url,
		HTTPClient.METHOD_PATCH,
		JSON.stringify(payload),
		"save_player_state",
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("save_player_state", err)
				return
			var saved := state_data
			if response_data is Dictionary and (response_data as Dictionary).has("fields"):
				saved = _from_firestore_fields((response_data as Dictionary).get("fields", {}))
			player_state_saved.emit(saved)
	)


func load_player_state() -> void:
	if not is_authenticated():
		firestore_error.emit("load_player_state", "User is not authenticated.")
		return

	var url := "%s/players/%s" % [_firestore_base_url(), user_id.uri_encode()]
	_send_firestore_request(
		url,
		HTTPClient.METHOD_GET,
		"",
		"load_player_state",
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("load_player_state", err)
				return
			if not response_data is Dictionary:
				firestore_error.emit("load_player_state", "Unexpected player state payload.")
				return
			var fields: Dictionary = (response_data as Dictionary).get("fields", {})
			var decoded := _from_firestore_fields(fields)
			player_state_loaded.emit(decoded)
	)


func submit_score(player_name: String, score: int, extra_data: Dictionary = {}) -> void:
	if not is_authenticated():
		firestore_error.emit("submit_score", "User is not authenticated.")
		return

	var payload := extra_data.duplicate(true)
	payload["player_name"] = player_name
	payload["score"] = score
	payload["user_id"] = user_id
	payload["updated_at"] = int(Time.get_unix_time_from_system())
	save_document("leaderboard", user_id, payload)


func fetch_leaderboard(limit: int = 10) -> void:
	if not is_configured():
		firestore_error.emit("fetch_leaderboard", "Firebase is not configured.")
		return

	var clamped_limit := maxi(limit, 1)
	var url := "%s:runQuery" % _firestore_base_url()
	var query := {
		"structuredQuery": {
			"from": [{"collectionId": "leaderboard"}],
			"orderBy": [
				{
					"field": {"fieldPath": "score"},
					"direction": "DESCENDING",
				}
			],
			"limit": clamped_limit,
		}
	}
	_send_firestore_request(
		url,
		HTTPClient.METHOD_POST,
		JSON.stringify(query),
		"fetch_leaderboard",
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("fetch_leaderboard", err)
				return
			var entries: Array = []
			if response_data is Array:
				for item in response_data as Array:
					if not item is Dictionary:
						continue
					var item_dict := item as Dictionary
					if not item_dict.has("document"):
						continue
					var doc: Dictionary = item_dict["document"]
					var doc_name := str(doc.get("name", ""))
					var doc_id := doc_name.get_file()
					var decoded := _from_firestore_fields(doc.get("fields", {}))
					decoded["id"] = doc_id
					entries.append(decoded)
			leaderboard_loaded.emit(entries)
	)


func upload_player_agent(player_id: String, avatar_config: Dictionary) -> void:
	var clean_id := player_id.strip_edges()
	if clean_id.is_empty():
		firestore_error.emit("upload_player_agent", "player_id must not be empty.")
		agent_uploaded.emit(false)
		return
	if not is_configured():
		firestore_error.emit("upload_player_agent", "Firebase is not configured.")
		agent_uploaded.emit(false)
		return

	if not is_authenticated():
		var state := {"done": false, "ok": false}
		var on_ok := func(_u: Dictionary) -> void:
			state["done"] = true
			state["ok"] = true
		var on_fail := func(_e: String) -> void:
			state["done"] = true
			state["ok"] = false
		auth_succeeded.connect(on_ok, CONNECT_ONE_SHOT)
		auth_failed.connect(on_fail, CONNECT_ONE_SHOT)
		restore_or_sign_in_anonymously()
		while not bool(state["done"]):
			await get_tree().process_frame
		if auth_succeeded.is_connected(on_ok):
			auth_succeeded.disconnect(on_ok)
		if auth_failed.is_connected(on_fail):
			auth_failed.disconnect(on_fail)
		if not bool(state["ok"]):
			agent_uploaded.emit(false)
			return

	var url := "%s/cloud_agents/%s" % [_firestore_base_url(), clean_id.uri_encode()]
	var fields := {
		"player_id": {"stringValue": clean_id},
		"archetype_id": {"stringValue": str(avatar_config.get("id", "architect"))},
		"config_json": {"stringValue": JSON.stringify(avatar_config)},
		"updated_at": {"integerValue": str(int(Time.get_unix_time_from_system()))},
	}
	if not user_id.is_empty():
		fields["owner_uid"] = {"stringValue": user_id}

	var payload := {"fields": fields}
	_send_firestore_request(
		url,
		HTTPClient.METHOD_PATCH,
		JSON.stringify(payload),
		"upload_player_agent",
		func(ok: bool, _code: int, _response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("upload_player_agent", err)
				agent_uploaded.emit(false)
				return
			agent_uploaded.emit(true)
	)


func fetch_opponent_agent(opponent_id: String) -> void:
	var clean_id := opponent_id.strip_edges()
	if clean_id.is_empty():
		firestore_error.emit("fetch_opponent_agent", "opponent_id must not be empty.")
		opponent_agent_fetched.emit({})
		return
	if not is_configured():
		firestore_error.emit("fetch_opponent_agent", "Firebase is not configured.")
		opponent_agent_fetched.emit({})
		return

	var url := "%s/cloud_agents/%s" % [_firestore_base_url(), clean_id.uri_encode()]
	if not api_key.is_empty():
		url += "?key=%s" % api_key.uri_encode()
	_send_firestore_request(
		url,
		HTTPClient.METHOD_GET,
		"",
		"fetch_opponent_agent",
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				firestore_error.emit("fetch_opponent_agent", err)
				opponent_agent_fetched.emit({})
				return
			if response_data is Dictionary:
				var fields: Variant = (response_data as Dictionary).get("fields", null)
				if fields is Dictionary:
					var config_field: Variant = (fields as Dictionary).get("config_json", null)
					if config_field is Dictionary:
						var raw_config := str((config_field as Dictionary).get("stringValue", ""))
						var parsed_config: Variant = JSON.parse_string(raw_config)
						if parsed_config is Dictionary:
							opponent_agent_fetched.emit(parsed_config as Dictionary)
							return
			firestore_error.emit("fetch_opponent_agent", "Invalid cloud_agents response format.")
			opponent_agent_fetched.emit({})
	)


func rtdb_write(path: String, data: Variant) -> void:
	_send_rtdb_request(path, HTTPClient.METHOD_PUT, data, false)


func rtdb_update(path: String, data: Dictionary) -> void:
	_send_rtdb_request(path, HTTPClient.METHOD_PATCH, data, false)


func rtdb_read(path: String) -> void:
	_send_rtdb_request(path, HTTPClient.METHOD_GET, null, true)


func rtdb_delete(path: String) -> void:
	_send_rtdb_request(path, HTTPClient.METHOD_DELETE, null, false)


func _send_rtdb_request(path: String, method: HTTPClient.Method, payload: Variant, is_read: bool) -> void:
	if not is_rtdb_configured():
		rtdb_error.emit(path, "Firebase Realtime Database URL is not configured.")
		return

	if not refresh_token.is_empty() and is_token_expired():
		var refreshed := await _refresh_token_async()
		if not refreshed or not is_authenticated():
			rtdb_error.emit(path, "Authentication session expired and could not be refreshed.")
			return

	var clean_path := path.strip_edges().trim_prefix("/").trim_suffix(".json")
	var base := database_url.trim_suffix("/")
	var url := "%s/%s.json" % [base, clean_path]
	if is_authenticated():
		url += "?auth=%s" % id_token.uri_encode()

	var headers := PackedStringArray(["Content-Type: application/json"])
	var body := ""
	if method == HTTPClient.METHOD_PUT or method == HTTPClient.METHOD_PATCH:
		body = JSON.stringify(payload)

	_send_json_request(
		url,
		headers,
		method,
		body,
		func(ok: bool, _code: int, response_data: Variant, err: String) -> void:
			if not ok:
				rtdb_error.emit(path, err)
				return
			if is_read:
				rtdb_data_received.emit(path, response_data)
			else:
				rtdb_write_completed.emit(path)
	)


func _send_firestore_request(
	url: String,
	method: HTTPClient.Method,
	body: String,
	operation: String,
	on_done: Callable
) -> void:
	if not refresh_token.is_empty() and is_token_expired():
		var refreshed := await _refresh_token_async()
		if not refreshed or not is_authenticated():
			firestore_error.emit(operation, "Authentication session expired and could not be refreshed.")
			return

	var headers := PackedStringArray(["Content-Type: application/json"])
	if is_authenticated():
		headers.append("Authorization: Bearer %s" % id_token)

	_send_json_request(url, headers, method, body, on_done)


func _refresh_token_async() -> bool:
	if not _is_refreshing:
		refresh_auth_token()
		if not _is_refreshing:
			return is_authenticated() and not is_token_expired()
	return await _refresh_finished


func _send_json_request(
	url: String,
	headers: PackedStringArray,
	method: HTTPClient.Method,
	body: String,
	on_done: Callable
) -> void:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)

	http.request_completed.connect(
		func(result: int, response_code: int, _res_headers: PackedStringArray, res_body: PackedByteArray) -> void:
			http.queue_free()
			var raw_text := res_body.get_string_from_utf8()
			var parsed: Variant = null
			if not raw_text.is_empty():
				var json := JSON.new()
				if json.parse(raw_text) == OK:
					parsed = json.data

			if result != HTTPRequest.RESULT_SUCCESS:
				on_done.call(false, response_code, parsed, "Network request failed (code %d)." % result)
				return

			if response_code < 200 or response_code >= 300:
				var err_msg := _extract_error_message(parsed, response_code, raw_text)
				on_done.call(false, response_code, parsed, err_msg)
				return

			on_done.call(true, response_code, parsed, "")
	)

	var err := http.request(url, headers, method, body)
	if err != OK:
		http.queue_free()
		on_done.call(false, 0, null, "Failed to initiate HTTP request (error %d)." % err)


func _handle_auth_response(data: Variant, anonymous: bool) -> void:
	if not data is Dictionary:
		auth_failed.emit("Unexpected authentication response.")
		return

	var dict := data as Dictionary
	id_token = str(dict.get("idToken", ""))
	refresh_token = str(dict.get("refreshToken", ""))
	user_id = str(dict.get("localId", ""))
	user_email = str(dict.get("email", ""))
	is_anonymous = anonymous or user_email.is_empty()
	var expires_in := int(str(dict.get("expiresIn", "3600")))
	expires_at_unix = int(Time.get_unix_time_from_system()) + expires_in

	_save_session()
	auth_succeeded.emit(_build_user_data())


func _build_user_data() -> Dictionary:
	return {
		"user_id": user_id,
		"email": user_email,
		"is_anonymous": is_anonymous,
		"expires_at_unix": expires_at_unix,
	}


func _save_session() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "id_token", id_token)
	cfg.set_value("session", "refresh_token", refresh_token)
	cfg.set_value("session", "user_id", user_id)
	cfg.set_value("session", "user_email", user_email)
	cfg.set_value("session", "is_anonymous", is_anonymous)
	cfg.set_value("session", "expires_at_unix", expires_at_unix)
	cfg.save(SESSION_PATH)


func _load_session() -> void:
	if not FileAccess.file_exists(SESSION_PATH):
		return

	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) != OK:
		return

	id_token = str(cfg.get_value("session", "id_token", ""))
	refresh_token = str(cfg.get_value("session", "refresh_token", ""))
	user_id = str(cfg.get_value("session", "user_id", ""))
	user_email = str(cfg.get_value("session", "user_email", ""))
	is_anonymous = bool(cfg.get_value("session", "is_anonymous", false))
	expires_at_unix = int(cfg.get_value("session", "expires_at_unix", 0))


func _check_config_for_auth() -> bool:
	if is_configured():
		return true
	auth_failed.emit("Firebase is not configured. Update firebase_config.json with your api_key and project_id.")
	return false


func _firestore_base_url() -> String:
	return FIRESTORE_BASE_URL % project_id


func _clean_segment(segment: String) -> String:
	return segment.strip_edges().trim_prefix("/").trim_suffix("/")


func _extract_error_message(parsed: Variant, response_code: int, raw_text: String) -> String:
	if parsed is Dictionary:
		var dict := parsed as Dictionary
		if dict.has("error"):
			var err_val: Variant = dict["error"]
			if err_val is Dictionary:
				return str((err_val as Dictionary).get("message", "HTTP %d" % response_code))
			return str(err_val)
	if parsed is Array and not (parsed as Array).is_empty():
		var first: Variant = (parsed as Array)[0]
		if first is Dictionary and (first as Dictionary).has("error"):
			var err_obj: Variant = (first as Dictionary)["error"]
			if err_obj is Dictionary:
				return str((err_obj as Dictionary).get("message", "HTTP %d" % response_code))
	if not raw_text.is_empty():
		return "HTTP %d: %s" % [response_code, raw_text.left(200)]
	return "HTTP error %d" % response_code


func _to_firestore_fields(dict: Dictionary) -> Dictionary:
	var fields := {}
	for key in dict.keys():
		fields[str(key)] = _to_firestore_value(dict[key])
	return fields


func _to_firestore_value(val: Variant) -> Dictionary:
	match typeof(val):
		TYPE_NIL:
			return {"nullValue": null}
		TYPE_BOOL:
			return {"booleanValue": bool(val)}
		TYPE_INT:
			return {"integerValue": str(val)}
		TYPE_FLOAT:
			return {"doubleValue": float(val)}
		TYPE_STRING, TYPE_STRING_NAME:
			return {"stringValue": str(val)}
		TYPE_VECTOR2:
			var v := val as Vector2
			return {
				"mapValue": {
					"fields": {
						"_type": {"stringValue": "Vector2"},
						"x": {"doubleValue": v.x},
						"y": {"doubleValue": v.y},
					}
				}
			}
		TYPE_COLOR:
			var c := val as Color
			return {
				"mapValue": {
					"fields": {
						"_type": {"stringValue": "Color"},
						"r": {"doubleValue": c.r},
						"g": {"doubleValue": c.g},
						"b": {"doubleValue": c.b},
						"a": {"doubleValue": c.a},
					}
				}
			}
		TYPE_DICTIONARY:
			return {"mapValue": {"fields": _to_firestore_fields(val as Dictionary)}}
		TYPE_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY:
			var values: Array = []
			for item in val:
				values.append(_to_firestore_value(item))
			return {"arrayValue": {"values": values}}
		_:
			return {"stringValue": str(val)}


func _from_firestore_fields(fields: Dictionary) -> Dictionary:
	var result := {}
	for key in fields.keys():
		var field_val: Variant = fields[key]
		if field_val is Dictionary:
			result[str(key)] = _from_firestore_value(field_val as Dictionary)
	return result


func _from_firestore_value(field: Dictionary) -> Variant:
	if field.has("nullValue"):
		return null
	if field.has("booleanValue"):
		return bool(field["booleanValue"])
	if field.has("integerValue"):
		return int(str(field["integerValue"]))
	if field.has("doubleValue"):
		return float(field["doubleValue"])
	if field.has("stringValue"):
		return str(field["stringValue"])
	if field.has("timestampValue"):
		return str(field["timestampValue"])
	if field.has("arrayValue"):
		var arr_dict: Variant = field["arrayValue"]
		var out: Array = []
		if arr_dict is Dictionary and (arr_dict as Dictionary).has("values"):
			var values: Variant = (arr_dict as Dictionary)["values"]
			if values is Array:
				for item in values as Array:
					if item is Dictionary:
						out.append(_from_firestore_value(item as Dictionary))
		return out
	if field.has("mapValue"):
		var map_dict: Variant = field["mapValue"]
		if map_dict is Dictionary and (map_dict as Dictionary).has("fields"):
			var decoded := _from_firestore_fields((map_dict as Dictionary)["fields"])
			var marker := str(decoded.get("_type", ""))
			if marker == "Vector2":
				return Vector2(float(decoded.get("x", 0.0)), float(decoded.get("y", 0.0)))
			if marker == "Color":
				return Color(
					float(decoded.get("r", 1.0)),
					float(decoded.get("g", 1.0)),
					float(decoded.get("b", 1.0)),
					float(decoded.get("a", 1.0))
				)
			return decoded
		return {}
	return null
