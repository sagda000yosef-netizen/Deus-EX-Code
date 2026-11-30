@tool
class_name OpenAIImageClient
extends Node

## Async OpenAI Images API client (`gpt-image-1`, `gpt-image-1.5`, `gpt-image-1-mini`)
## tuned for generating transparent-background PNG assets inside Godot 4.7.2.

signal image_generated(image: Image, png_bytes: PackedByteArray, revised_prompt: String)
signal request_failed(error_message: String)

const API_URL: String = "https://api.openai.com/v1/images/generations"
const REQUEST_TIMEOUT_SEC: float = 120.0

var _http: HTTPRequest = null
var _is_busy: bool = false


func _ready() -> void:
	_ensure_http_request()


func _ensure_http_request() -> void:
	if _http != null and is_instance_valid(_http):
		return
	_http = HTTPRequest.new()
	_http.name = "OpenAIImageHTTPRequest"
	_http.timeout = REQUEST_TIMEOUT_SEC
	add_child(_http)
	if not _http.request_completed.is_connected(_on_request_completed):
		_http.request_completed.connect(_on_request_completed)


func is_request_in_flight() -> bool:
	return _is_busy


## Builds the JSON request dictionary for OpenAI `/v1/images/generations`.
## Note: gpt-image-* models return `b64_json` automatically and reject `response_format`.
static func build_request_payload(
	prompt: String,
	model: String = "gpt-image-1",
	size: String = "1024x1024",
	quality: String = "medium",
	background: String = "transparent"
) -> Dictionary:
	return {
		"model": model.strip_edges(),
		"prompt": prompt.strip_edges(),
		"n": 1,
		"size": size.strip_edges(),
		"quality": quality.strip_edges(),
		"background": background.strip_edges(),
		"output_format": "png",
	}


func generate_image(
	api_key: String,
	prompt: String,
	model: String = "gpt-image-1",
	size: String = "1024x1024",
	quality: String = "medium",
	background: String = "transparent"
) -> void:
	var clean_key: String = api_key.strip_edges()
	if clean_key.is_empty():
		request_failed.emit("OpenAI API key is empty. Enter your key or set OPENAI_API_KEY.")
		return

	var clean_prompt: String = prompt.strip_edges()
	if clean_prompt.is_empty():
		request_failed.emit("Prompt is empty. Describe the asset to generate.")
		return

	if _is_busy:
		request_failed.emit("A generation request is already in progress.")
		return

	_ensure_http_request()
	var payload: Dictionary = build_request_payload(clean_prompt, model, size, quality, background)
	var body: String = JSON.stringify(payload)
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + clean_key,
	])

	_is_busy = true
	var err: Error = _http.request(API_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_is_busy = false
		request_failed.emit("Failed to start HTTPRequest (error %d: %s)." % [err, error_string(err)])


func cancel_request() -> void:
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()
	if _is_busy:
		_is_busy = false
		request_failed.emit("Request cancelled by user.")


func _on_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	_is_busy = false

	if result != HTTPRequest.RESULT_SUCCESS:
		request_failed.emit("Network/HTTP error (result code %d)." % result)
		return

	var raw_text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		request_failed.emit("Invalid JSON response (HTTP %d)." % response_code)
		return

	var data_dict := parsed as Dictionary
	if response_code < 200 or response_code >= 300:
		var err_msg: String = "OpenAI API returned HTTP %d." % response_code
		var err_obj: Variant = data_dict.get("error")
		if err_obj is Dictionary:
			var api_msg: String = str((err_obj as Dictionary).get("message", ""))
			if not api_msg.is_empty():
				err_msg = "HTTP %d: %s" % [response_code, api_msg]
		request_failed.emit(err_msg)
		return

	var items: Variant = data_dict.get("data")
	if not (items is Array) or (items as Array).is_empty():
		request_failed.emit("OpenAI response did not contain any image data.")
		return

	var first_item: Variant = (items as Array)[0]
	if not (first_item is Dictionary):
		request_failed.emit("Unexpected image entry format in OpenAI response.")
		return

	var item_dict := first_item as Dictionary
	var b64_str: String = str(item_dict.get("b64_json", ""))
	if b64_str.is_empty():
		request_failed.emit("Response missing `b64_json` field.")
		return

	var png_bytes: PackedByteArray = Marshalls.base64_to_raw(b64_str)
	if png_bytes.is_empty():
		request_failed.emit("Failed to decode base64 PNG bytes.")
		return

	var img := Image.new()
	var load_err: Error = img.load_png_from_buffer(png_bytes)
	if load_err != OK:
		request_failed.emit("Failed to load PNG image from buffer (error %d)." % load_err)
		return

	var revised_prompt: String = str(item_dict.get("revised_prompt", ""))
	image_generated.emit(img, png_bytes, revised_prompt)
