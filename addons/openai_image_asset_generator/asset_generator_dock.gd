@tool
extends VBoxContainer

## Editor Dock UI for generating transparent PNG game assets via OpenAI GPT Image API.

const CLIENT_SCRIPT := preload("res://addons/openai_image_asset_generator/openai_image_client.gd")
const POST_PROC := preload("res://addons/openai_image_asset_generator/image_post_processor.gd")

const CONFIG_PATH: String = "user://openai_image_asset_generator.cfg"

const FACTIONS: Array[Dictionary] = [
	{
		"id": "deus",
		"label": "DEUS — النظام المطلق",
		"style": "DEUS faction palette (electric cyan-blue glow, crisp white armor plating, dark steel structure).",
	},
	{
		"id": "prometheus",
		"label": "PROMETHEUS — حامل الشعلة",
		"style": "PROMETHEUS faction palette (neon emerald-mint #00FFA3 neural energy glow, matte obsidian & silver-white cybernetic fusion armor).",
	},
	{
		"id": "ares",
		"label": "ARES — إله الحرب",
		"style": "ARES faction palette (fiery orange-amber #FB923C & crimson plasma trim, heavy dark charcoal gunmetal angular assault armor).",
	},
	{
		"id": "gaia",
		"label": "GAIA — أم الحياة",
		"style": "GAIA faction palette (warm solar gold #FBBF24 & bio-emerald energy veins, sculpted ivory-ceramic and organic-tech sanctuary armor).",
	},
	{
		"id": "oracle",
		"label": "ORACLE — العراف",
		"style": "ORACLE faction palette (royal amethyst-violet #6D28D9 armor plates, brushed champagne-gold #EAB308 trim and prism bezels, and glowing crystalline sky-cyan #38BDF8 optics and holograms).",
	},
]

const PRESETS: Array[Dictionary] = [
	{
		"label": "Building (Isometric RTS)",
		"folder_idx": 0,
		"prefix": "Clean sci-fi RTS building sprite in a consistent 2:1 isometric top-down game angle, sharp silhouette, single standalone structure centered with clean margins, transparent background, no ground plane, no cast shadow rectangle, no text.",
	},
	{
		"label": "Unit / Character (Isometric RTS)",
		"folder_idx": 1,
		"prefix": "Clean sci-fi tactical RTS unit/character sprite in isometric 2:1 game view, Cyber-Olympics theme, single standalone operative/mech centered, crisp edges, transparent background, no base platform, no text.",
	},
	{
		"label": "Vehicle / Tank (Isometric RTS)",
		"folder_idx": 2,
		"prefix": "Clean sci-fi RTS armored vehicle sprite in isometric 2:1 top-down angle, single vehicle centered, crisp details, transparent background, no ground tile, no text.",
	},
	{
		"label": "Icon / Badge",
		"folder_idx": 4,
		"prefix": "Crisp sci-fi game HUD icon badge, metallic bezel with glowing core, centered, transparent background, readable at small sizes, no text.",
	},
	{
		"label": "Energy Effect",
		"folder_idx": 3,
		"prefix": "Clean glowing sci-fi plasma/energy FX sprite, isolated effect on pure transparent background, no black box background.",
	},
	{
		"label": "Custom (Prompt Only)",
		"folder_idx": -1,
		"prefix": "",
	},
]

const FOLDER_OPTIONS: Array[Dictionary] = [
	{"label": "Buildings (processed/<faction>/buildings)", "subdir": "buildings", "shared_path": ""},
	{"label": "Units (processed/<faction>/units)", "subdir": "units", "shared_path": ""},
	{"label": "Vehicles (processed/<faction>/vehicles)", "subdir": "vehicles", "shared_path": ""},
	{"label": "Effects (processed/<faction>/effects)", "subdir": "effects", "shared_path": ""},
	{"label": "Icons (processed/<faction>/icons)", "subdir": "icons", "shared_path": ""},
	{"label": "Props (environment/props)", "subdir": "", "shared_path": "res://assets/environment/props"},
	{"label": "UI (assets/ui)", "subdir": "", "shared_path": "res://assets/ui"},
	{"label": "Custom Folder...", "subdir": "", "shared_path": ""},
]

const MODELS: Array[String] = ["gpt-image-1", "gpt-image-1.5", "gpt-image-1-mini"]
const SIZES: Array[String] = ["1024x1024", "1536x1024", "1024x1536", "auto"]
const QUALITIES: Array[String] = ["medium", "high", "low", "auto"]
const BACKGROUNDS: Array[String] = ["transparent", "opaque", "auto"]
const MAX_DIMS: Array[Dictionary] = [
	{"label": "Original Size", "value": 0},
	{"label": "512 px max", "value": 512},
	{"label": "256 px max", "value": 256},
	{"label": "128 px max", "value": 128},
]

var _editor_interface: EditorInterface = null
var _client: Node = null

var _raw_image: Image = null
var _processed_image: Image = null
var _raw_png_bytes: PackedByteArray = PackedByteArray()
var _save_after_generate: bool = false

# UI controls
var _api_key_edit: LineEdit = null
var _show_key_btn: Button = null
var _faction_opt: OptionButton = null
var _preset_opt: OptionButton = null
var _prompt_edit: TextEdit = null
var _model_opt: OptionButton = null
var _size_opt: OptionButton = null
var _quality_opt: OptionButton = null
var _bg_opt: OptionButton = null
var _folder_opt: OptionButton = null
var _folder_edit: LineEdit = null
var _filename_edit: LineEdit = null
var _max_size_opt: OptionButton = null
var _trim_chk: CheckBox = null
var _save_orig_chk: CheckBox = null
var _overwrite_chk: CheckBox = null
var _gen_preview_btn: Button = null
var _gen_save_btn: Button = null
var _save_current_btn: Button = null
var _cancel_btn: Button = null
var _checker_rect: TextureRect = null
var _preview_rect: TextureRect = null
var _status_label: Label = null


func set_editor_interface(ei: EditorInterface) -> void:
	_editor_interface = ei


func _ready() -> void:
	name = "OpenAIAssetGen"
	custom_minimum_size = Vector2(310, 0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	_client = CLIENT_SCRIPT.new()
	_client.name = "OpenAIImageClient"
	add_child(_client)
	_client.connect("image_generated", _on_image_generated)
	_client.connect("request_failed", _on_request_failed)

	_build_ui()
	_load_config()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)

	var title := Label.new()
	title.text = "OpenAI Transparent Asset Generator"
	title.add_theme_font_size_override("font_size", 14)
	content.add_child(title)

	# --- API Key ---
	var key_lbl := Label.new()
	key_lbl.text = "API Key (saved in user:// only, or OPENAI_API_KEY env):"
	key_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(key_lbl)

	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 4)
	content.add_child(key_row)

	_api_key_edit = LineEdit.new()
	_api_key_edit.placeholder_text = "sk-..."
	_api_key_edit.secret = true
	_api_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(_api_key_edit)

	_show_key_btn = Button.new()
	_show_key_btn.text = "Show"
	_show_key_btn.toggle_mode = true
	_show_key_btn.toggled.connect(func(on: bool) -> void:
		_api_key_edit.secret = not on
		_show_key_btn.text = "Hide" if on else "Show"
	)
	key_row.add_child(_show_key_btn)

	var save_key_btn := Button.new()
	save_key_btn.text = "Save"
	save_key_btn.pressed.connect(func() -> void:
		_save_config()
		_set_status("API key & settings saved to user:// config.")
	)
	key_row.add_child(save_key_btn)

	content.add_child(HSeparator.new())

	# --- Faction, Preset & Prompt ---
	var faction_row := HBoxContainer.new()
	content.add_child(faction_row)
	var faction_lbl := Label.new()
	faction_lbl.text = "Faction:"
	faction_lbl.custom_minimum_size = Vector2(68, 0)
	faction_row.add_child(faction_lbl)

	_faction_opt = OptionButton.new()
	_faction_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for fac: Dictionary in FACTIONS:
		_faction_opt.add_item(str(fac["label"]))
	_faction_opt.item_selected.connect(_on_faction_selected)
	faction_row.add_child(_faction_opt)

	var preset_row := HBoxContainer.new()
	content.add_child(preset_row)
	var preset_lbl := Label.new()
	preset_lbl.text = "Preset:"
	preset_lbl.custom_minimum_size = Vector2(68, 0)
	preset_row.add_child(preset_lbl)

	_preset_opt = OptionButton.new()
	_preset_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for p: Dictionary in PRESETS:
		_preset_opt.add_item(str(p["label"]))
	_preset_opt.item_selected.connect(_on_preset_selected)
	preset_row.add_child(_preset_opt)

	var prompt_lbl := Label.new()
	prompt_lbl.text = "Asset Description:"
	content.add_child(prompt_lbl)

	_prompt_edit = TextEdit.new()
	_prompt_edit.placeholder_text = "Describe the unit, building, vehicle, or icon in English..."
	_prompt_edit.custom_minimum_size = Vector2(0, 78)
	_prompt_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.add_child(_prompt_edit)

	# --- Generation Parameters ---
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	content.add_child(grid)

	_model_opt = _add_grid_option(grid, "Model:", MODELS)
	_size_opt = _add_grid_option(grid, "Size:", SIZES)
	_quality_opt = _add_grid_option(grid, "Quality:", QUALITIES)
	_bg_opt = _add_grid_option(grid, "Background:", BACKGROUNDS)

	content.add_child(HSeparator.new())

	# --- Output & Post-processing ---
	var folder_lbl := Label.new()
	folder_lbl.text = "Target Folder (res://):"
	content.add_child(folder_lbl)

	_folder_opt = OptionButton.new()
	_folder_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for fo: Dictionary in FOLDER_OPTIONS:
		_folder_opt.add_item(str(fo["label"]))
	_folder_opt.item_selected.connect(_on_folder_preset_selected)
	content.add_child(_folder_opt)

	_folder_edit = LineEdit.new()
	_folder_edit.text = _resolve_folder_for_index(0)
	_folder_edit.placeholder_text = "res://assets/processed/<faction>/..."
	content.add_child(_folder_edit)

	var file_row := HBoxContainer.new()
	content.add_child(file_row)
	var file_lbl := Label.new()
	file_lbl.text = "Filename:"
	file_lbl.custom_minimum_size = Vector2(68, 0)
	file_row.add_child(file_lbl)
	_filename_edit = LineEdit.new()
	_filename_edit.text = "deus_new_asset"
	_filename_edit.placeholder_text = "deus_plasma_turret"
	_filename_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	file_row.add_child(_filename_edit)

	var max_row := HBoxContainer.new()
	content.add_child(max_row)
	var max_lbl := Label.new()
	max_lbl.text = "Resize:"
	max_lbl.custom_minimum_size = Vector2(68, 0)
	max_row.add_child(max_lbl)
	_max_size_opt = OptionButton.new()
	_max_size_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for md: Dictionary in MAX_DIMS:
		_max_size_opt.add_item(str(md["label"]))
	_max_size_opt.select(1) # Default 512 px max
	_max_size_opt.item_selected.connect(func(_idx: int) -> void: _reprocess_preview())
	max_row.add_child(_max_size_opt)

	_trim_chk = CheckBox.new()
	_trim_chk.text = "Auto-trim transparent margins"
	_trim_chk.button_pressed = true
	_trim_chk.toggled.connect(func(_on: bool) -> void: _reprocess_preview())
	content.add_child(_trim_chk)

	_save_orig_chk = CheckBox.new()
	_save_orig_chk.text = "Save original to assets/originals/deus/"
	_save_orig_chk.button_pressed = true
	content.add_child(_save_orig_chk)

	_overwrite_chk = CheckBox.new()
	_overwrite_chk.text = "Allow overwrite existing file"
	_overwrite_chk.button_pressed = false
	content.add_child(_overwrite_chk)

	# --- Actions ---
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	content.add_child(btn_row)

	_gen_preview_btn = Button.new()
	_gen_preview_btn.text = "Generate Preview"
	_gen_preview_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gen_preview_btn.pressed.connect(func() -> void: _start_generation(false))
	btn_row.add_child(_gen_preview_btn)

	_gen_save_btn = Button.new()
	_gen_save_btn.text = "Generate & Save"
	_gen_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gen_save_btn.pressed.connect(func() -> void: _start_generation(true))
	btn_row.add_child(_gen_save_btn)

	var btn_row2 := HBoxContainer.new()
	btn_row2.add_theme_constant_override("separation", 4)
	content.add_child(btn_row2)

	_save_current_btn = Button.new()
	_save_current_btn.text = "Save Current Preview"
	_save_current_btn.disabled = true
	_save_current_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_current_btn.pressed.connect(_save_current_images)
	btn_row2.add_child(_save_current_btn)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.disabled = true
	_cancel_btn.pressed.connect(func() -> void:
		if _client != null:
			_client.call("cancel_request")
	)
	btn_row2.add_child(_cancel_btn)

	# --- Preview ---
	var preview_frame := PanelContainer.new()
	preview_frame.custom_minimum_size = Vector2(0, 220)
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(preview_frame)

	_checker_rect = TextureRect.new()
	_checker_rect.texture = POST_PROC.create_checkerboard_texture(256, 256, 16)
	_checker_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_checker_rect.stretch_mode = TextureRect.STRETCH_TILE
	_checker_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_frame.add_child(_checker_rect)

	_preview_rect = TextureRect.new()
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_frame.add_child(_preview_rect)

	# --- Status ---
	_status_label = Label.new()
	_status_label.text = "Ready. Enter prompt and click Generate."
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status_label)


func _add_grid_option(grid: GridContainer, label_text: String, items: Array[String]) -> OptionButton:
	var lbl := Label.new()
	lbl.text = label_text
	grid.add_child(lbl)

	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it: String in items:
		opt.add_item(it)
	grid.add_child(opt)
	return opt


func _get_selected_faction_dict() -> Dictionary:
	var idx: int = _faction_opt.selected if _faction_opt != null else 0
	if idx < 0 or idx >= FACTIONS.size():
		return FACTIONS[0]
	return FACTIONS[idx]


func _get_selected_faction_id() -> String:
	return str(_get_selected_faction_dict().get("id", "deus"))


func _get_originals_dir() -> String:
	return "res://assets/originals/%s" % _get_selected_faction_id()


func _resolve_folder_for_index(idx: int) -> String:
	if idx < 0 or idx >= FOLDER_OPTIONS.size():
		return ""
	var entry: Dictionary = FOLDER_OPTIONS[idx]
	var subdir: String = str(entry.get("subdir", ""))
	if not subdir.is_empty():
		return "res://assets/processed/%s/%s" % [_get_selected_faction_id(), subdir]
	return str(entry.get("shared_path", ""))


func _sync_faction_ui(update_folder: bool) -> void:
	var fac_id: String = _get_selected_faction_id()
	if _save_orig_chk != null:
		_save_orig_chk.text = "Save original to assets/originals/%s/" % fac_id
	if update_folder and _folder_opt != null and _folder_edit != null:
		var resolved: String = _resolve_folder_for_index(_folder_opt.selected)
		if not resolved.is_empty():
			_folder_edit.text = resolved
	if _filename_edit != null:
		var cur_name: String = _filename_edit.text.strip_edges()
		for fac: Dictionary in FACTIONS:
			if cur_name == "%s_new_asset" % str(fac["id"]):
				_filename_edit.text = "%s_new_asset" % fac_id
				break


func _on_faction_selected(_idx: int) -> void:
	_sync_faction_ui(true)


func _on_preset_selected(idx: int) -> void:
	if idx < 0 or idx >= PRESETS.size():
		return
	var folder_idx: int = int(PRESETS[idx]["folder_idx"])
	if folder_idx >= 0 and folder_idx < FOLDER_OPTIONS.size():
		_folder_opt.select(folder_idx)
		var resolved: String = _resolve_folder_for_index(folder_idx)
		if not resolved.is_empty():
			_folder_edit.text = resolved


func _on_folder_preset_selected(idx: int) -> void:
	var resolved: String = _resolve_folder_for_index(idx)
	if not resolved.is_empty():
		_folder_edit.text = resolved


func _get_effective_api_key() -> String:
	var key: String = _api_key_edit.text.strip_edges()
	if key.is_empty():
		key = OS.get_environment("OPENAI_API_KEY").strip_edges()
	return key


func _build_full_prompt() -> String:
	var user_prompt: String = _prompt_edit.text.strip_edges()
	if user_prompt.is_empty():
		return ""
	var p_idx: int = _preset_opt.selected
	if p_idx < 0 or p_idx >= PRESETS.size():
		return user_prompt
	var prefix: String = str(PRESETS[p_idx]["prefix"]).strip_edges()
	if prefix.is_empty():
		return user_prompt
	var faction_style: String = str(_get_selected_faction_dict().get("style", "")).strip_edges()
	if faction_style.is_empty():
		return "%s Subject: %s" % [prefix, user_prompt]
	return "%s %s Subject: %s" % [prefix, faction_style, user_prompt]


func _start_generation(save_after: bool) -> void:
	var api_key: String = _get_effective_api_key()
	if api_key.is_empty():
		_set_status("Error: Missing OpenAI API key. Enter it above or set OPENAI_API_KEY.")
		return

	var full_prompt: String = _build_full_prompt()
	if full_prompt.is_empty():
		_set_status("Error: Please enter an asset description first.")
		return

	_save_config()
	_save_after_generate = save_after
	_set_busy(true)

	var model: String = MODELS[_model_opt.selected]
	var size_str: String = SIZES[_size_opt.selected]
	var quality: String = QUALITIES[_quality_opt.selected]
	var bg: String = BACKGROUNDS[_bg_opt.selected]

	_set_status("Generating via %s (%s, %s, bg=%s)..." % [model, size_str, quality, bg])
	_client.call("generate_image", api_key, full_prompt, model, size_str, quality, bg)


func _on_image_generated(img: Image, png_bytes: PackedByteArray, _revised_prompt: String) -> void:
	_set_busy(false)
	_raw_image = img
	_raw_png_bytes = png_bytes
	_reprocess_preview()
	_save_current_btn.disabled = (_processed_image == null)

	if _save_after_generate:
		_save_after_generate = false
		_save_current_images()


func _on_request_failed(error_message: String) -> void:
	_set_busy(false)
	_save_after_generate = false
	_set_status("Error: " + error_message)


func _reprocess_preview() -> void:
	if _raw_image == null or _raw_image.is_empty():
		return

	var work: Image = _raw_image.duplicate() as Image
	if _trim_chk != null and _trim_chk.button_pressed:
		work = POST_PROC.trim_transparent_margins(work, 4)

	var max_idx: int = _max_size_opt.selected if _max_size_opt != null else 0
	if max_idx >= 0 and max_idx < MAX_DIMS.size():
		var max_dim: int = int(MAX_DIMS[max_idx]["value"])
		if max_dim > 0:
			work = POST_PROC.resize_preserve_aspect(work, max_dim)

	_processed_image = work
	if _preview_rect != null:
		_preview_rect.texture = ImageTexture.create_from_image(_processed_image)

	var alpha_tag: String = "Transparent Alpha OK" if POST_PROC.has_real_transparency(_processed_image) else "Opaque (No Alpha)"
	_set_status("Preview ready: %dx%d | %s" % [_processed_image.get_width(), _processed_image.get_height(), alpha_tag])


func _save_current_images() -> void:
	if _processed_image == null or _processed_image.is_empty():
		_set_status("Error: Nothing to save yet.")
		return

	var stem: String = POST_PROC.sanitize_filename(_filename_edit.text)
	var allow_overwrite: bool = _overwrite_chk.button_pressed

	var orig_msg: String = ""
	if _save_orig_chk.button_pressed and _raw_image != null:
		var orig_res_path: String = POST_PROC.resolve_safe_save_path(_get_originals_dir(), stem + "_orig", allow_overwrite)
		var orig_abs_path: String = ProjectSettings.globalize_path(orig_res_path)
		if not _raw_png_bytes.is_empty():
			var f := FileAccess.open(orig_abs_path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(_raw_png_bytes)
				f.close()
				orig_msg = "\nOriginal: " + orig_res_path
		else:
			_raw_image.save_png(orig_abs_path)
			orig_msg = "\nOriginal: " + orig_res_path

	var target_dir: String = _folder_edit.text.strip_edges()
	var out_res_path: String = POST_PROC.resolve_safe_save_path(target_dir, stem, allow_overwrite)
	var out_abs_path: String = ProjectSettings.globalize_path(out_res_path)
	var err: Error = _processed_image.save_png(out_abs_path)
	if err != OK:
		_set_status("Error saving PNG to %s (error %d)." % [out_res_path, err])
		return

	if _editor_interface != null:
		_editor_interface.get_resource_filesystem().scan()

	var alpha_tag: String = "Transparent Alpha OK" if POST_PROC.has_real_transparency(_processed_image) else "Opaque (No Alpha)"
	_set_status("Saved (%dx%d, %s):\n%s%s" % [
		_processed_image.get_width(),
		_processed_image.get_height(),
		alpha_tag,
		out_res_path,
		orig_msg,
	])


func _set_busy(busy: bool) -> void:
	_gen_preview_btn.disabled = busy
	_gen_save_btn.disabled = busy
	_cancel_btn.disabled = not busy


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg


func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "api_key", _api_key_edit.text.strip_edges())
	cfg.set_value("prefs", "faction", _faction_opt.selected)
	cfg.set_value("prefs", "preset", _preset_opt.selected)
	cfg.set_value("prefs", "model", _model_opt.selected)
	cfg.set_value("prefs", "size", _size_opt.selected)
	cfg.set_value("prefs", "quality", _quality_opt.selected)
	cfg.set_value("prefs", "background", _bg_opt.selected)
	cfg.set_value("prefs", "folder", _folder_edit.text.strip_edges())
	cfg.set_value("prefs", "max_size", _max_size_opt.selected)
	cfg.set_value("prefs", "trim", _trim_chk.button_pressed)
	cfg.set_value("prefs", "save_original", _save_orig_chk.button_pressed)
	cfg.save(CONFIG_PATH)


func _load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var saved_key: String = str(cfg.get_value("auth", "api_key", ""))
		if not saved_key.is_empty():
			_api_key_edit.text = saved_key
		_faction_opt.select(clampi(int(cfg.get_value("prefs", "faction", 0)), 0, FACTIONS.size() - 1))
		_preset_opt.select(clampi(int(cfg.get_value("prefs", "preset", 0)), 0, PRESETS.size() - 1))
		_model_opt.select(clampi(int(cfg.get_value("prefs", "model", 0)), 0, MODELS.size() - 1))
		_size_opt.select(clampi(int(cfg.get_value("prefs", "size", 0)), 0, SIZES.size() - 1))
		_quality_opt.select(clampi(int(cfg.get_value("prefs", "quality", 0)), 0, QUALITIES.size() - 1))
		_bg_opt.select(clampi(int(cfg.get_value("prefs", "background", 0)), 0, BACKGROUNDS.size() - 1))
		var saved_folder: String = str(cfg.get_value("prefs", "folder", ""))
		if not saved_folder.is_empty():
			_folder_edit.text = saved_folder
		_max_size_opt.select(clampi(int(cfg.get_value("prefs", "max_size", 1)), 0, MAX_DIMS.size() - 1))
		_trim_chk.button_pressed = bool(cfg.get_value("prefs", "trim", true))
		_save_orig_chk.button_pressed = bool(cfg.get_value("prefs", "save_original", true))
		_sync_faction_ui(false)
	elif not OS.get_environment("OPENAI_API_KEY").is_empty():
		_set_status("Ready (using OPENAI_API_KEY from environment).")
