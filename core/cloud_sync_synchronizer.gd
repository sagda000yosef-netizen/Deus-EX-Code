class_name CloudSyncSynchronizer
extends Node

## Battery-friendly background network monitor & offline-to-cloud sync daemon.
## Pings Firebase Firestore REST endpoint every 30s (starting 2s after launch)
## and automatically uploads pending local saves via FirebaseBridge when online.

const DEFAULT_PROJECT_ID: String = "deus-ex-code-cr86"
const LOCAL_SAVE_MANAGER := preload("res://core/local_save_manager.gd")
const CONFLICT_RESOLVER_SCRIPT := preload("res://core/cloud_conflict_resolver.gd")

# مؤقت لفحص الاتصال كل 30 ثانية لتجنب استنزاف بطارية الهاتف على iOS
var check_interval: float = 30.0
var timer: Timer
var is_online: bool = false
var _sync_in_progress: bool = false
var _conflict_check_done: bool = false
var conflict_resolver: Node

# HTTPRequest مستقل لفحص توفر الإنترنت والاتصال بـ Firebase
var ping_request: HTTPRequest


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	conflict_resolver = CONFLICT_RESOLVER_SCRIPT.new() as Node
	conflict_resolver.name = "CloudConflictResolver"
	add_child(conflict_resolver)
	if conflict_resolver.has_signal("local_data_updated_from_cloud"):
		conflict_resolver.connect("local_data_updated_from_cloud", _on_local_data_updated_from_cloud)

	ping_request = HTTPRequest.new()
	ping_request.timeout = 8.0
	add_child(ping_request)
	ping_request.request_completed.connect(_on_ping_completed)

	timer = Timer.new()
	timer.wait_time = check_interval
	timer.autostart = true
	timer.timeout.connect(_check_internet_and_sync)
	add_child(timer)

	# إجراء فحص أولي بعد ثانيتين من تشغيل اللعبة
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.create_timer(2.0).timeout.connect(_check_internet_and_sync)


## فحص ما إذا كان الإنترنت متصلاً عبر طلب خفيف جداً لـ Firebase REST API
func _check_internet_and_sync() -> void:
	if ping_request == null or ping_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return

	var project_id: String = DEFAULT_PROJECT_ID
	var bridge: Node = get_node_or_null("/root/FirebaseBridge")
	if bridge != null:
		var bridge_pid: String = str(bridge.get("project_id")).strip_edges()
		if not bridge_pid.is_empty():
			project_id = bridge_pid

	var url: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % project_id
	var err: int = ping_request.request(url, PackedStringArray(), HTTPClient.METHOD_GET)
	if err != OK:
		is_online = false


func _on_ping_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var was_offline: bool = not is_online
	# إذا كان الرد 200 أو حتى خطأ مصادقة 401/403، فهذا يعني أن الإنترنت متصل والوصول للشبكة متاح
	if result == HTTPRequest.RESULT_SUCCESS and response_code > 0 and response_code < 500:
		is_online = true
		if was_offline:
			print("CloudSyncSynchronizer: Internet connection restored!")
		if not _conflict_check_done:
			_run_cloud_conflict_check()
		else:
			_trigger_pending_sync()
	else:
		is_online = false


func _run_cloud_conflict_check() -> void:
	var bridge: Node = get_node_or_null("/root/FirebaseBridge")
	if bridge == null or not bridge.has_method("fetch_cloud_agent_document"):
		_trigger_pending_sync()
		return

	_conflict_check_done = true
	if bridge.has_signal("cloud_agent_document_fetched") and not bridge.is_connected("cloud_agent_document_fetched", _on_cloud_agent_document_fetched):
		bridge.connect("cloud_agent_document_fetched", _on_cloud_agent_document_fetched, CONNECT_ONE_SHOT)
	bridge.call("fetch_cloud_agent_document")


func _on_cloud_agent_document_fetched(cloud_doc: Dictionary) -> void:
	if cloud_doc.is_empty() or conflict_resolver == null:
		_trigger_pending_sync()
		return

	var local_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
	var resolved_var: Variant = conflict_resolver.call("resolve_and_sync", local_data, cloud_doc)
	if resolved_var is Dictionary:
		var resolved: Dictionary = resolved_var as Dictionary
		LOCAL_SAVE_MANAGER.save_game_data(resolved)
		if resolved.get("pending_sync", false) == true:
			_trigger_pending_sync()


func _on_local_data_updated_from_cloud(cloud_config: Dictionary) -> void:
	var loader: Node = get_node_or_null("/root/DataLoader")
	if loader != null:
		loader.set("active_player_config", cloud_config.duplicate(true))
	var bus: Node = get_node_or_null("/root/TelemetryBus")
	if bus != null and not cloud_config.is_empty():
		bus.emit_signal("player_agent_deployed", cloud_config.duplicate(true))


## تنفيذ المزامنة الفعلية للبيانات المحلية مع السحابة
func _trigger_pending_sync() -> void:
	if _sync_in_progress:
		return

	var local_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
	if local_data.get("pending_sync", false) != true:
		return

	var bridge: Node = get_node_or_null("/root/FirebaseBridge")
	if bridge == null or not bridge.has_method("upload_player_agent"):
		return

	var player_id: String = str(local_data.get("player_id", "default_pilot"))
	var archetype_id: String = str(local_data.get("selected_archetype", "architect"))
	var custom_weights: Dictionary = (local_data.get("custom_weights", {}) as Dictionary).duplicate(true)
	var thresholds: Dictionary = (local_data.get("tactical_thresholds", {}) as Dictionary).duplicate(true)

	var config_to_upload: Dictionary = {
		"id": archetype_id,
		"priority_weights": custom_weights,
		"tactical_thresholds": thresholds,
	}

	_sync_in_progress = true
	if bridge.has_signal("agent_uploaded") and not bridge.is_connected("agent_uploaded", _on_sync_upload_finished):
		bridge.connect("agent_uploaded", _on_sync_upload_finished, CONNECT_ONE_SHOT)
	bridge.call("upload_player_agent", player_id, config_to_upload)


func _on_sync_upload_finished(success: bool) -> void:
	_sync_in_progress = false
	if not success:
		return

	var local_data: Dictionary = LOCAL_SAVE_MANAGER.load_game_data()
	local_data["pending_sync"] = false
	LOCAL_SAVE_MANAGER.save_game_data(local_data)
	print("CloudSyncSynchronizer: Local save successfully synced to Firebase cloud!")
