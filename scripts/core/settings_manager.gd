extends Node
## Per-installation settings manager (shared across local couch players and
## characters on this machine, matching design/settings.md).

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"
const VALID_FPS_LIMITS: Array[int] = [30, 45, 60, 90, 120, 144, 165, 240, 0]

# --- Graphics ---
var graphics_preset: Terms.GraphicsPreset = Terms.GraphicsPreset.HIGH
var fps_limit: int = 120
var show_fps_counter: bool = false
var display_mode: int = 1 # 0=Windowed, 1=Borderless Fullscreen, 2=Fullscreen
var resolution_size: Vector2i = Vector2i(1920, 1080)
var monitor_index: int = 0
var render_scale: float = 1.0 # 0.50 .. 2.00
var vsync_enabled: bool = true
var hdr_mode: Terms.HdrMode = Terms.HdrMode.AUTO
var hdr_peak_brightness: float = 1000.0
var brightness: float = 1.0
var hud_brightness: float = 1.0
var shadow_quality: int = 2 # 0..3
var lighting_quality: int = 2 # 0..3
var effects_quality: int = 2 # 0..3

# --- Audio ---
var master_volume: float = 0.85
var music_volume: float = 0.8
var sfx_volume: float = 0.7
var ambience_volume: float = 0.35
var dialogue_volume: float = 0.8
var dynamic_range: Terms.DynamicRangeMode = Terms.DynamicRangeMode.NORMAL
var mono_audio: bool = false
var mute_when_unfocused: bool = false

# --- Controls ---
var sprint_mode: Terms.SprintMode = Terms.SprintMode.HOLD
var stick_deadzone: float = 0.2
var controller_vibration: int = 2 # 0=Off, 1=Low, 2=Medium, 3=High
var vibration_intensity: float = 0.7
var move_sensitivity: float = 1.0
var aim_sensitivity: float = 1.0
var invert_x: bool = false
var invert_y: bool = false
var haptics_enabled: bool = true
var adaptive_triggers_enabled: bool = true
var action_bindings: Dictionary = {}
var couch_controller_bindings: Dictionary = {}
var hold_toggle_actions: Dictionary = {}
# Per-player button glyph override: player_id String ("0".."3") -> -1 (Auto), 0 (PlayStation), 1 (Xbox), 2 (Steam), 3 (Keyboard)
var player_glyph_overrides: Dictionary = {}

# --- Gameplay (Assistance, Subtitles, Language, Damage Numbers, Camera, Interface) ---
var language: String = "en"
var aim_assist: Terms.AimAssistLevel = Terms.AimAssistLevel.LOW
var interaction_highlight: bool = true
var tutorial_hints_enabled: bool = true
var subtitles_enabled: bool = true
var subtitle_speaker_names: bool = true
var subtitle_size: int = 1 # 0=Small, 1=Medium, 2=Large, 3=Extra Large
var subtitle_background: int = 1 # 0=None, 1=Transparent, 2=Solid
var dialogue_speed: float = 1.0 # 0.0 = Instant, 0.5..3.0 multiplier
var dialogue_auto_advance: bool = false
var damage_numbers_mode: Terms.DamageNumberMode = Terms.DamageNumberMode.ALL
var damage_number_size: int = 1 # 0=Small, 1=Medium, 2=Large
var damage_number_animated: bool = true
var damage_number_use_custom_colors: bool = false
var damage_number_custom_colors: Dictionary = {}
var screen_shake: float = 0.7
var flashing_effects: bool = true
var flashing_effects_mode: int = 2 # 0=Off, 1=Reduced, 2=On
var particle_intensity: int = 2 # 0=Low, 1=Medium, 2=High
var camera_zoom: float = 1.0
var camera_smoothness: float = 0.85
var hud_layout: Terms.HudLayoutMode = Terms.HudLayoutMode.FULL
var hud_scale: float = 1.0
var hud_visible_elements: Dictionary = {}
var show_quest_markers: bool = true
var show_interaction_prompts: bool = true
var item_labels_mode: int = 1 # 0=Always, 1=Nearby, 2=On Demand
var menu_wraparound: bool = true

# --- Accessibility ---
var color_vision_mode: Terms.ColorVisionMode = Terms.ColorVisionMode.NORMAL
var high_contrast_mode: bool = false
var ui_opacity: float = 0.85
var ui_text_scale: float = 1.0
var reduced_motion: bool = false
var reduce_repeated_presses: bool = false
var screen_edge_warnings: bool = true
var additional_audio_cues: bool = false


func _ready() -> void:
	_init_default_dictionaries()
	load_settings()


func _init_default_dictionaries() -> void:
	if action_bindings.is_empty():
		action_bindings = _create_default_action_bindings()
	if damage_number_custom_colors.is_empty():
		damage_number_custom_colors = _create_default_damage_colors()
	if hud_visible_elements.is_empty():
		hud_visible_elements = _create_default_hud_elements()


static func _create_default_action_bindings() -> Dictionary:
	return {
		"attack": {"key": "J", "button": "Square / X"},
		"heavy_attack": {"key": "Z", "button": "R2 / RT"},
		"dodge": {"key": "Space", "button": "Cross / A"},
		"block": {"key": "L", "button": "L1 / LB"},
		"interact": {"key": "F", "button": "Triangle / Y"},
		"weapon_switch": {"key": "Tab", "button": "Circle / B"},
		"ability_1": {"key": "Q", "button": "R1 / RB"},
		"ability_2": {"key": "E", "button": "L2 / LT"},
		"potion": {"key": "R", "button": "D-Pad Up"},
		"open_inventory": {"key": "I", "button": "D-Pad Down"},
		"open_character": {"key": "C", "button": "D-Pad Left"},
		"open_abilities": {"key": "K", "button": "D-Pad Right"},
		"drop_item": {"key": "G", "button": "L1 + D-Pad Down"},
		"map": {"key": "M", "button": "Create / Touchpad"},
		"pause": {"key": "Escape", "button": "Options / Menu"},
	}


static func _create_default_damage_colors() -> Dictionary:
	return {
		"physical": Terms.damage_type_color(Terms.DamageType.PHYSICAL).to_html(),
		"fire": Terms.damage_type_color(Terms.DamageType.FIRE).to_html(),
		"water": Terms.damage_type_color(Terms.DamageType.WATER).to_html(),
		"ice": Terms.damage_type_color(Terms.DamageType.ICE).to_html(),
		"earth": Terms.damage_type_color(Terms.DamageType.EARTH).to_html(),
		"wind": Terms.damage_type_color(Terms.DamageType.WIND).to_html(),
		"lightning": Terms.damage_type_color(Terms.DamageType.LIGHTNING).to_html(),
		"healing": Terms.healing_color().to_html(),
	}


static func _create_default_hud_elements() -> Dictionary:
	return {
		"player_cards": true,
		"objective": true,
		"clock": true,
		"controls_bar": false,
		"ability_prompts": true,
	}


func _reset_graphics_fields() -> void:
	graphics_preset = Terms.GraphicsPreset.HIGH
	fps_limit = 120
	show_fps_counter = false
	display_mode = 1
	resolution_size = Vector2i(1920, 1080)
	monitor_index = 0
	render_scale = 1.0
	vsync_enabled = true
	hdr_mode = Terms.HdrMode.AUTO
	hdr_peak_brightness = 1000.0
	brightness = 1.0
	hud_brightness = 1.0
	shadow_quality = 2
	lighting_quality = 2
	effects_quality = 2


func _reset_audio_fields() -> void:
	master_volume = 0.85
	music_volume = 0.8
	sfx_volume = 0.7
	ambience_volume = 0.35
	dialogue_volume = 0.8
	dynamic_range = Terms.DynamicRangeMode.NORMAL
	mono_audio = false
	mute_when_unfocused = false


func _reset_controls_fields() -> void:
	sprint_mode = Terms.SprintMode.HOLD
	stick_deadzone = 0.2
	controller_vibration = 2
	vibration_intensity = 0.7
	move_sensitivity = 1.0
	aim_sensitivity = 1.0
	invert_x = false
	invert_y = false
	haptics_enabled = true
	adaptive_triggers_enabled = true
	action_bindings = _create_default_action_bindings()
	couch_controller_bindings.clear()
	hold_toggle_actions.clear()
	player_glyph_overrides.clear()


func _reset_gameplay_fields() -> void:
	language = "en"
	aim_assist = Terms.AimAssistLevel.LOW
	interaction_highlight = true
	tutorial_hints_enabled = true
	subtitles_enabled = true
	subtitle_speaker_names = true
	subtitle_size = 1
	subtitle_background = 1
	dialogue_speed = 1.0
	dialogue_auto_advance = false
	damage_numbers_mode = Terms.DamageNumberMode.ALL
	damage_number_size = 1
	damage_number_animated = true
	damage_number_use_custom_colors = false
	damage_number_custom_colors = _create_default_damage_colors()
	screen_shake = 0.7
	flashing_effects = true
	flashing_effects_mode = 2
	particle_intensity = 2
	camera_zoom = 1.0
	camera_smoothness = 0.85
	hud_layout = Terms.HudLayoutMode.FULL
	hud_scale = 1.0
	hud_visible_elements = _create_default_hud_elements()
	show_quest_markers = true
	show_interaction_prompts = true
	item_labels_mode = 1
	menu_wraparound = true


func _reset_accessibility_fields() -> void:
	color_vision_mode = Terms.ColorVisionMode.NORMAL
	high_contrast_mode = false
	ui_opacity = 0.85
	ui_text_scale = 1.0
	reduced_motion = false
	reduce_repeated_presses = false
	screen_edge_warnings = true
	additional_audio_cues = false


func reset_category(category: String) -> void:
	match category.to_lower():
		"graphics":
			_reset_graphics_fields()
		"audio":
			_reset_audio_fields()
		"controls":
			_reset_controls_fields()
		"gameplay", "combat", "interface":
			_reset_gameplay_fields()
		"accessibility":
			_reset_accessibility_fields()
		"all":
			reset_to_defaults()
			return
	settings_changed.emit()


func reset_to_defaults() -> void:
	_reset_graphics_fields()
	_reset_audio_fields()
	_reset_controls_fields()
	_reset_gameplay_fields()
	_reset_accessibility_fields()
	settings_changed.emit()


func apply_graphics_preset(preset: Terms.GraphicsPreset) -> void:
	graphics_preset = preset
	match preset:
		Terms.GraphicsPreset.LOW:
			render_scale = 0.75
			shadow_quality = 0
			lighting_quality = 0
			effects_quality = 0
			particle_intensity = 0
		Terms.GraphicsPreset.MEDIUM:
			render_scale = 0.90
			shadow_quality = 1
			lighting_quality = 1
			effects_quality = 1
			particle_intensity = 1
		Terms.GraphicsPreset.HIGH:
			render_scale = 1.0
			shadow_quality = 2
			lighting_quality = 2
			effects_quality = 2
			particle_intensity = 2
		Terms.GraphicsPreset.EXTREME:
			render_scale = 1.25
			shadow_quality = 3
			lighting_quality = 3
			effects_quality = 3
			particle_intensity = 2
		Terms.GraphicsPreset.STEAM_DECK:
			resolution_size = Vector2i(1280, 800)
			fps_limit = 60
			render_scale = 1.0
			shadow_quality = 1
			lighting_quality = 2
			effects_quality = 1
			particle_intensity = 1
		Terms.GraphicsPreset.CUSTOM:
			pass
	settings_changed.emit()


func restore_default_bindings() -> void:
	action_bindings = _create_default_action_bindings()
	couch_controller_bindings.clear()
	settings_changed.emit()


func get_player_glyph_override(player_id: int) -> int:
	var key: String = str(maxi(0, player_id))
	if player_glyph_overrides.has(key):
		return clampi(int(player_glyph_overrides[key]), -1, 3)
	return -1


func set_player_glyph_override(player_id: int, override_val: int) -> void:
	var key: String = str(maxi(0, player_id))
	var clamped: int = clampi(override_val, -1, 3)
	if clamped < 0:
		player_glyph_overrides.erase(key)
	else:
		player_glyph_overrides[key] = clamped
	settings_changed.emit()


func set_sprint_mode(mode: Terms.SprintMode) -> void:
	if sprint_mode == mode:
		return
	sprint_mode = mode
	settings_changed.emit()


func set_damage_numbers_mode(mode: Terms.DamageNumberMode) -> void:
	if damage_numbers_mode == mode:
		return
	damage_numbers_mode = mode
	settings_changed.emit()


func set_hud_layout(layout: Terms.HudLayoutMode) -> void:
	if hud_layout == layout:
		return
	hud_layout = layout
	settings_changed.emit()


func set_stick_deadzone(value: float) -> void:
	stick_deadzone = clampf(value, 0.05, 0.6)
	settings_changed.emit()


func set_screen_shake(value: float) -> void:
	screen_shake = clampf(value, 0.0, 1.0)
	settings_changed.emit()


func set_flashing_effects(enabled: bool) -> void:
	flashing_effects = enabled
	flashing_effects_mode = 2 if enabled else 0
	settings_changed.emit()


func set_flashing_effects_mode(mode: int) -> void:
	flashing_effects_mode = clampi(mode, 0, 2)
	flashing_effects = flashing_effects_mode > 0
	settings_changed.emit()


func get_effective_music_volume() -> float:
	return clampf(master_volume * music_volume, 0.0, 1.0)


func get_effective_sfx_volume() -> float:
	return clampf(master_volume * sfx_volume, 0.0, 1.0)


func get_effective_ambience_volume() -> float:
	return clampf(master_volume * ambience_volume, 0.0, 1.0)


func get_effective_dialogue_volume() -> float:
	return clampf(master_volume * dialogue_volume, 0.0, 1.0)


func get_damage_number_color(damage_type: Terms.DamageType, is_healing: bool = false) -> Color:
	if is_healing:
		if damage_number_use_custom_colors and damage_number_custom_colors.has("healing"):
			return Color.from_string(str(damage_number_custom_colors["healing"]), Terms.healing_color())
		return Terms.healing_color()
	var key: String = Terms.damage_type_name(damage_type).to_lower()
	if damage_number_use_custom_colors and damage_number_custom_colors.has(key):
		return Color.from_string(str(damage_number_custom_colors[key]), Terms.damage_type_color(damage_type))
	return Terms.damage_type_color(damage_type)


func save_settings() -> Error:
	var cfg: ConfigFile = ConfigFile.new()

	# Graphics
	cfg.set_value("graphics", "graphics_preset", int(graphics_preset))
	cfg.set_value("graphics", "fps_limit", fps_limit)
	cfg.set_value("graphics", "show_fps_counter", show_fps_counter)
	cfg.set_value("graphics", "display_mode", display_mode)
	cfg.set_value("graphics", "resolution_w", resolution_size.x)
	cfg.set_value("graphics", "resolution_h", resolution_size.y)
	cfg.set_value("graphics", "monitor_index", monitor_index)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)
	cfg.set_value("graphics", "hdr_mode", int(hdr_mode))
	cfg.set_value("graphics", "hdr_peak_brightness", hdr_peak_brightness)
	cfg.set_value("graphics", "brightness", brightness)
	cfg.set_value("graphics", "hud_brightness", hud_brightness)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "lighting_quality", lighting_quality)
	cfg.set_value("graphics", "effects_quality", effects_quality)

	# Audio
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambience_volume", ambience_volume)
	cfg.set_value("audio", "dialogue_volume", dialogue_volume)
	cfg.set_value("audio", "dynamic_range", int(dynamic_range))
	cfg.set_value("audio", "mono_audio", mono_audio)
	cfg.set_value("audio", "mute_when_unfocused", mute_when_unfocused)

	# Controls
	cfg.set_value("controls", "sprint_mode", int(sprint_mode))
	cfg.set_value("controls", "stick_deadzone", stick_deadzone)
	cfg.set_value("controls", "controller_vibration", controller_vibration)
	cfg.set_value("controls", "vibration_intensity", vibration_intensity)
	cfg.set_value("controls", "move_sensitivity", move_sensitivity)
	cfg.set_value("controls", "aim_sensitivity", aim_sensitivity)
	cfg.set_value("controls", "invert_x", invert_x)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "haptics_enabled", haptics_enabled)
	cfg.set_value("controls", "adaptive_triggers_enabled", adaptive_triggers_enabled)
	cfg.set_value("controls", "action_bindings", action_bindings)
	cfg.set_value("controls", "couch_controller_bindings", couch_controller_bindings)
	cfg.set_value("controls", "hold_toggle_actions", hold_toggle_actions)
	cfg.set_value("controls", "player_glyph_overrides", player_glyph_overrides)

	# Gameplay / Combat / Interface
	cfg.set_value("gameplay", "language", language)
	cfg.set_value("gameplay", "aim_assist", int(aim_assist))
	cfg.set_value("gameplay", "interaction_highlight", interaction_highlight)
	cfg.set_value("gameplay", "subtitle_speaker_names", subtitle_speaker_names)
	cfg.set_value("gameplay", "subtitle_size", subtitle_size)
	cfg.set_value("gameplay", "subtitle_background", subtitle_background)
	cfg.set_value("gameplay", "dialogue_speed", dialogue_speed)
	cfg.set_value("gameplay", "dialogue_auto_advance", dialogue_auto_advance)
	cfg.set_value("gameplay", "camera_zoom", camera_zoom)
	cfg.set_value("gameplay", "camera_smoothness", camera_smoothness)
	cfg.set_value("gameplay", "hud_scale", hud_scale)
	cfg.set_value("gameplay", "hud_visible_elements", hud_visible_elements)
	cfg.set_value("gameplay", "show_quest_markers", show_quest_markers)
	cfg.set_value("gameplay", "show_interaction_prompts", show_interaction_prompts)
	cfg.set_value("gameplay", "item_labels_mode", item_labels_mode)
	cfg.set_value("gameplay", "menu_wraparound", menu_wraparound)

	cfg.set_value("combat", "damage_numbers_mode", int(damage_numbers_mode))
	cfg.set_value("combat", "damage_number_size", damage_number_size)
	cfg.set_value("combat", "damage_number_animated", damage_number_animated)
	cfg.set_value("combat", "damage_number_use_custom_colors", damage_number_use_custom_colors)
	cfg.set_value("combat", "damage_number_custom_colors", damage_number_custom_colors)
	cfg.set_value("combat", "screen_shake", screen_shake)
	cfg.set_value("combat", "flashing_effects", flashing_effects)
	cfg.set_value("combat", "flashing_effects_mode", flashing_effects_mode)
	cfg.set_value("combat", "particle_intensity", particle_intensity)

	cfg.set_value("interface", "hud_layout", int(hud_layout))
	cfg.set_value("interface", "subtitles_enabled", subtitles_enabled)
	cfg.set_value("interface", "tutorial_hints_enabled", tutorial_hints_enabled)

	# Accessibility
	cfg.set_value("accessibility", "color_vision_mode", int(color_vision_mode))
	cfg.set_value("accessibility", "high_contrast_mode", high_contrast_mode)
	cfg.set_value("accessibility", "ui_opacity", ui_opacity)
	cfg.set_value("accessibility", "ui_text_scale", ui_text_scale)
	cfg.set_value("accessibility", "reduced_motion", reduced_motion)
	cfg.set_value("accessibility", "reduce_repeated_presses", reduce_repeated_presses)
	cfg.set_value("accessibility", "screen_edge_warnings", screen_edge_warnings)
	cfg.set_value("accessibility", "additional_audio_cues", additional_audio_cues)

	return cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		return

	# Graphics
	graphics_preset = int(cfg.get_value("graphics", "graphics_preset", int(graphics_preset))) as Terms.GraphicsPreset
	fps_limit = int(cfg.get_value("graphics", "fps_limit", fps_limit))
	show_fps_counter = bool(cfg.get_value("graphics", "show_fps_counter", show_fps_counter))
	display_mode = clampi(int(cfg.get_value("graphics", "display_mode", display_mode)), 0, 2)
	var rw: int = maxi(640, int(cfg.get_value("graphics", "resolution_w", resolution_size.x)))
	var rh: int = maxi(480, int(cfg.get_value("graphics", "resolution_h", resolution_size.y)))
	resolution_size = Vector2i(rw, rh)
	monitor_index = maxi(0, int(cfg.get_value("graphics", "monitor_index", monitor_index)))
	render_scale = clampf(float(cfg.get_value("graphics", "render_scale", render_scale)), 0.5, 2.0)
	vsync_enabled = bool(cfg.get_value("graphics", "vsync_enabled", vsync_enabled))
	hdr_mode = int(cfg.get_value("graphics", "hdr_mode", int(hdr_mode))) as Terms.HdrMode
	hdr_peak_brightness = clampf(float(cfg.get_value("graphics", "hdr_peak_brightness", hdr_peak_brightness)), 400.0, 2000.0)
	brightness = clampf(float(cfg.get_value("graphics", "brightness", brightness)), 0.5, 1.5)
	hud_brightness = clampf(float(cfg.get_value("graphics", "hud_brightness", hud_brightness)), 0.5, 1.5)
	shadow_quality = clampi(int(cfg.get_value("graphics", "shadow_quality", shadow_quality)), 0, 3)
	lighting_quality = clampi(int(cfg.get_value("graphics", "lighting_quality", lighting_quality)), 0, 3)
	effects_quality = clampi(int(cfg.get_value("graphics", "effects_quality", effects_quality)), 0, 3)

	# Audio
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", ambience_volume)), 0.0, 1.0)
	dialogue_volume = clampf(float(cfg.get_value("audio", "dialogue_volume", dialogue_volume)), 0.0, 1.0)
	dynamic_range = int(cfg.get_value("audio", "dynamic_range", int(dynamic_range))) as Terms.DynamicRangeMode
	mono_audio = bool(cfg.get_value("audio", "mono_audio", mono_audio))
	mute_when_unfocused = bool(cfg.get_value("audio", "mute_when_unfocused", mute_when_unfocused))

	# Controls
	sprint_mode = int(cfg.get_value("controls", "sprint_mode", int(sprint_mode))) as Terms.SprintMode
	stick_deadzone = clampf(float(cfg.get_value("controls", "stick_deadzone", stick_deadzone)), 0.05, 0.6)
	controller_vibration = clampi(int(cfg.get_value("controls", "controller_vibration", controller_vibration)), 0, 3)
	vibration_intensity = clampf(float(cfg.get_value("controls", "vibration_intensity", vibration_intensity)), 0.0, 1.0)
	move_sensitivity = clampf(float(cfg.get_value("controls", "move_sensitivity", move_sensitivity)), 0.25, 2.0)
	aim_sensitivity = clampf(float(cfg.get_value("controls", "aim_sensitivity", aim_sensitivity)), 0.25, 2.0)
	invert_x = bool(cfg.get_value("controls", "invert_x", invert_x))
	invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
	haptics_enabled = bool(cfg.get_value("controls", "haptics_enabled", haptics_enabled))
	adaptive_triggers_enabled = bool(cfg.get_value("controls", "adaptive_triggers_enabled", adaptive_triggers_enabled))
	var loaded_bindings: Variant = cfg.get_value("controls", "action_bindings", action_bindings)
	if loaded_bindings is Dictionary:
		action_bindings = (loaded_bindings as Dictionary).duplicate(true)
	var loaded_couch_bindings: Variant = cfg.get_value("controls", "couch_controller_bindings", couch_controller_bindings)
	if loaded_couch_bindings is Dictionary:
		couch_controller_bindings = (loaded_couch_bindings as Dictionary).duplicate(true)
	var loaded_hold_toggle: Variant = cfg.get_value("controls", "hold_toggle_actions", hold_toggle_actions)
	if loaded_hold_toggle is Dictionary:
		hold_toggle_actions = (loaded_hold_toggle as Dictionary).duplicate(true)
	var loaded_glyph_overrides: Variant = cfg.get_value("controls", "player_glyph_overrides", player_glyph_overrides)
	if loaded_glyph_overrides is Dictionary:
		player_glyph_overrides = (loaded_glyph_overrides as Dictionary).duplicate(true)

	# Gameplay / Combat / Interface
	language = str(cfg.get_value("gameplay", "language", language))
	aim_assist = int(cfg.get_value("gameplay", "aim_assist", int(aim_assist))) as Terms.AimAssistLevel
	interaction_highlight = bool(cfg.get_value("gameplay", "interaction_highlight", interaction_highlight))
	subtitle_speaker_names = bool(cfg.get_value("gameplay", "subtitle_speaker_names", subtitle_speaker_names))
	subtitle_size = clampi(int(cfg.get_value("gameplay", "subtitle_size", subtitle_size)), 0, 3)
	subtitle_background = clampi(int(cfg.get_value("gameplay", "subtitle_background", subtitle_background)), 0, 2)
	dialogue_speed = clampf(float(cfg.get_value("gameplay", "dialogue_speed", dialogue_speed)), 0.0, 3.0)
	dialogue_auto_advance = bool(cfg.get_value("gameplay", "dialogue_auto_advance", dialogue_auto_advance))
	camera_zoom = clampf(float(cfg.get_value("gameplay", "camera_zoom", camera_zoom)), 0.75, 1.4)
	camera_smoothness = clampf(float(cfg.get_value("gameplay", "camera_smoothness", camera_smoothness)), 0.1, 1.0)
	hud_scale = clampf(float(cfg.get_value("gameplay", "hud_scale", hud_scale)), 0.75, 1.35)
	var loaded_hud_elems: Variant = cfg.get_value("gameplay", "hud_visible_elements", hud_visible_elements)
	if loaded_hud_elems is Dictionary:
		hud_visible_elements = (loaded_hud_elems as Dictionary).duplicate(true)
	show_quest_markers = bool(cfg.get_value("gameplay", "show_quest_markers", show_quest_markers))
	show_interaction_prompts = bool(cfg.get_value("gameplay", "show_interaction_prompts", show_interaction_prompts))
	item_labels_mode = clampi(int(cfg.get_value("gameplay", "item_labels_mode", item_labels_mode)), 0, 2)
	menu_wraparound = bool(cfg.get_value("gameplay", "menu_wraparound", menu_wraparound))

	damage_numbers_mode = int(cfg.get_value("combat", "damage_numbers_mode", int(damage_numbers_mode))) as Terms.DamageNumberMode
	damage_number_size = clampi(int(cfg.get_value("combat", "damage_number_size", damage_number_size)), 0, 2)
	damage_number_animated = bool(cfg.get_value("combat", "damage_number_animated", damage_number_animated))
	damage_number_use_custom_colors = bool(cfg.get_value("combat", "damage_number_use_custom_colors", damage_number_use_custom_colors))
	var loaded_dmg_colors: Variant = cfg.get_value("combat", "damage_number_custom_colors", damage_number_custom_colors)
	if loaded_dmg_colors is Dictionary:
		damage_number_custom_colors = (loaded_dmg_colors as Dictionary).duplicate(true)
	screen_shake = clampf(float(cfg.get_value("combat", "screen_shake", screen_shake)), 0.0, 1.0)
	flashing_effects = bool(cfg.get_value("combat", "flashing_effects", flashing_effects))
	flashing_effects_mode = clampi(int(cfg.get_value("combat", "flashing_effects_mode", 2 if flashing_effects else 0)), 0, 2)
	particle_intensity = clampi(int(cfg.get_value("combat", "particle_intensity", particle_intensity)), 0, 2)

	hud_layout = int(cfg.get_value("interface", "hud_layout", int(hud_layout))) as Terms.HudLayoutMode
	subtitles_enabled = bool(cfg.get_value("interface", "subtitles_enabled", subtitles_enabled))
	tutorial_hints_enabled = bool(cfg.get_value("interface", "tutorial_hints_enabled", tutorial_hints_enabled))

	# Accessibility
	color_vision_mode = int(cfg.get_value("accessibility", "color_vision_mode", int(color_vision_mode))) as Terms.ColorVisionMode
	high_contrast_mode = bool(cfg.get_value("accessibility", "high_contrast_mode", high_contrast_mode))
	ui_opacity = clampf(float(cfg.get_value("accessibility", "ui_opacity", ui_opacity)), 0.3, 1.0)
	ui_text_scale = clampf(float(cfg.get_value("accessibility", "ui_text_scale", ui_text_scale)), 0.8, 1.5)
	reduced_motion = bool(cfg.get_value("accessibility", "reduced_motion", reduced_motion))
	reduce_repeated_presses = bool(cfg.get_value("accessibility", "reduce_repeated_presses", reduce_repeated_presses))
	screen_edge_warnings = bool(cfg.get_value("accessibility", "screen_edge_warnings", screen_edge_warnings))
	additional_audio_cues = bool(cfg.get_value("accessibility", "additional_audio_cues", additional_audio_cues))

	_init_default_dictionaries()
	settings_changed.emit()


func to_dict() -> Dictionary:
	return {
		"graphics_preset": int(graphics_preset),
		"fps_limit": fps_limit,
		"show_fps_counter": show_fps_counter,
		"display_mode": display_mode,
		"resolution_size": [resolution_size.x, resolution_size.y],
		"monitor_index": monitor_index,
		"render_scale": render_scale,
		"vsync_enabled": vsync_enabled,
		"hdr_mode": int(hdr_mode),
		"hdr_peak_brightness": hdr_peak_brightness,
		"brightness": brightness,
		"hud_brightness": hud_brightness,
		"shadow_quality": shadow_quality,
		"lighting_quality": lighting_quality,
		"effects_quality": effects_quality,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"ambience_volume": ambience_volume,
		"dialogue_volume": dialogue_volume,
		"dynamic_range": int(dynamic_range),
		"mono_audio": mono_audio,
		"mute_when_unfocused": mute_when_unfocused,
		"sprint_mode": int(sprint_mode),
		"stick_deadzone": stick_deadzone,
		"controller_vibration": controller_vibration,
		"vibration_intensity": vibration_intensity,
		"move_sensitivity": move_sensitivity,
		"aim_sensitivity": aim_sensitivity,
		"invert_x": invert_x,
		"invert_y": invert_y,
		"haptics_enabled": haptics_enabled,
		"adaptive_triggers_enabled": adaptive_triggers_enabled,
		"action_bindings": action_bindings.duplicate(true),
		"couch_controller_bindings": couch_controller_bindings.duplicate(true),
		"hold_toggle_actions": hold_toggle_actions.duplicate(true),
		"player_glyph_overrides": player_glyph_overrides.duplicate(true),
		"language": language,
		"aim_assist": int(aim_assist),
		"interaction_highlight": interaction_highlight,
		"tutorial_hints_enabled": tutorial_hints_enabled,
		"subtitles_enabled": subtitles_enabled,
		"subtitle_speaker_names": subtitle_speaker_names,
		"subtitle_size": subtitle_size,
		"subtitle_background": subtitle_background,
		"dialogue_speed": dialogue_speed,
		"dialogue_auto_advance": dialogue_auto_advance,
		"damage_numbers_mode": int(damage_numbers_mode),
		"damage_number_size": damage_number_size,
		"damage_number_animated": damage_number_animated,
		"damage_number_use_custom_colors": damage_number_use_custom_colors,
		"damage_number_custom_colors": damage_number_custom_colors.duplicate(true),
		"screen_shake": screen_shake,
		"flashing_effects": flashing_effects,
		"flashing_effects_mode": flashing_effects_mode,
		"particle_intensity": particle_intensity,
		"camera_zoom": camera_zoom,
		"camera_smoothness": camera_smoothness,
		"hud_layout": int(hud_layout),
		"hud_scale": hud_scale,
		"hud_visible_elements": hud_visible_elements.duplicate(true),
		"show_quest_markers": show_quest_markers,
		"show_interaction_prompts": show_interaction_prompts,
		"item_labels_mode": item_labels_mode,
		"menu_wraparound": menu_wraparound,
		"color_vision_mode": int(color_vision_mode),
		"high_contrast_mode": high_contrast_mode,
		"ui_opacity": ui_opacity,
		"ui_text_scale": ui_text_scale,
		"reduced_motion": reduced_motion,
		"reduce_repeated_presses": reduce_repeated_presses,
		"screen_edge_warnings": screen_edge_warnings,
		"additional_audio_cues": additional_audio_cues,
	}
