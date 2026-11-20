class_name CloudConflictResolver
extends Node

## Resolves synchronization conflicts between local offline saves and Firestore
## cloud_agents documents using Unix timestamp comparison.

signal local_data_updated_from_cloud(cloud_config: Dictionary)
signal conflict_detected_and_resolved(winning_source: String)


## مقارنة الطابع الزمني للبيانات المحلية مع البيانات الواردة من Firebase
func resolve_and_sync(local_data: Dictionary, cloud_document_data: Dictionary) -> Dictionary:
	var resolved: Dictionary = local_data.duplicate(true)

	# استخراج الطابع الزمني لكل من النسختين (Unix Timestamp)
	var local_timestamp: int = int(resolved.get("last_local_save", 0))

	# استخراج الطابع الزمني من حقول Firestore (تأتي عادة كـ integerValue أو stringValue)
	var cloud_fields_var: Variant = cloud_document_data.get("fields", {})
	var cloud_fields: Dictionary = cloud_fields_var as Dictionary if cloud_fields_var is Dictionary else {}
	var updated_field_var: Variant = cloud_fields.get("updated_at", {})
	var updated_field: Dictionary = updated_field_var as Dictionary if updated_field_var is Dictionary else {}
	var cloud_timestamp: int = int(updated_field.get("integerValue", updated_field.get("stringValue", 0)))

	# استخراج محتوى JSON الخاص بالإعدادات السحابية
	var config_field_var: Variant = cloud_fields.get("config_json", {})
	var config_field: Dictionary = config_field_var as Dictionary if config_field_var is Dictionary else {}
	var cloud_config_str: String = str(config_field.get("stringValue", "{}"))
	var parsed_cfg: Variant = JSON.parse_string(cloud_config_str)
	var cloud_config_dict: Dictionary = parsed_cfg as Dictionary if parsed_cfg is Dictionary else {}

	print("ConflictResolver: Comparing timestamps -> Local: %d | Cloud: %d" % [local_timestamp, cloud_timestamp])

	# القاعدة الأولى: إذا كانت النسخة السحابية أحدث بوضوح من المحلية
	if cloud_timestamp > local_timestamp and not cloud_config_dict.is_empty():
		print("ConflictResolver: Cloud data is newer. Updating local storage...")

		# تحديث البيانات المحلية لتطابق النسخة السحابية الحديثة
		resolved["custom_weights"] = cloud_config_dict.get("priority_weights", resolved.get("custom_weights", {}))
		if cloud_config_dict.has("tactical_thresholds") and cloud_config_dict["tactical_thresholds"] is Dictionary:
			resolved["tactical_thresholds"] = (cloud_config_dict["tactical_thresholds"] as Dictionary).duplicate(true)
		resolved["selected_archetype"] = str(cloud_config_dict.get("id", resolved.get("selected_archetype", "architect")))
		resolved["last_local_save"] = cloud_timestamp
		resolved["pending_sync"] = false

		# إرسال إشارة لتحديث واجهة المستخدم (مثل مختبر اللابتوب) فوراً
		local_data_updated_from_cloud.emit(cloud_config_dict.duplicate(true))
		conflict_detected_and_resolved.emit("cloud")

	elif local_timestamp > cloud_timestamp:
		print("ConflictResolver: Local data is newer. Keeping local and flagging for upload.")
		resolved["pending_sync"] = true
		conflict_detected_and_resolved.emit("local")
	else:
		print("ConflictResolver: Data is fully synchronized.")
		resolved["pending_sync"] = false

	return resolved
