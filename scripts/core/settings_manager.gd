extends Node
## Per-installation settings manager (shared across local couch players and
## characters on this machine, matching design/settings.md).

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"

var sprint_mode: Terms.SprintMode = Terms.SprintMode.HOLD
var stick_deadzone: float = 0.2
var master_volume: float = 0.85
var music_volume: float = 0.8
var sfx_volume: float = 0.7
var ambience_volume: float = 0.35
var dialogue_volume: float = 0.8
var damage_numbers_mode: Terms.DamageNumberMode = Terms.DamageNumberMode.ALL
var screen_shake: float = 0.7
var hud_layout: Terms.HudLayoutMode = Terms.HudLayoutMode.FULL
var flashing_effects: bool = true
var subtitles_enabled: bool = true
var tutorial_hints_enabled: bool = true


func _ready() -> void:
	load_settings()


func reset_to_defaults() -> void:
	sprint_mode = Terms.SprintMode.HOLD
	stick_deadzone = 0.2
	master_volume = 0.85
	music_volume = 0.8
	sfx_volume = 0.7
	ambience_volume = 0.35
	dialogue_volume = 0.8
	damage_numbers_mode = Terms.DamageNumberMode.ALL
	screen_shake = 0.7
	hud_layout = Terms.HudLayoutMode.FULL
	flashing_effects = true
	subtitles_enabled = true
	tutorial_hints_enabled = true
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
	settings_changed.emit()


func get_effective_music_volume() -> float:
	return clampf(master_volume * music_volume, 0.0, 1.0)


func get_effective_sfx_volume() -> float:
	return clampf(master_volume * sfx_volume, 0.0, 1.0)


func get_effective_ambience_volume() -> float:
	return clampf(master_volume * ambience_volume, 0.0, 1.0)


func save_settings() -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("controls", "sprint_mode", int(sprint_mode))
	cfg.set_value("controls", "stick_deadzone", stick_deadzone)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambience_volume", ambience_volume)
	cfg.set_value("audio", "dialogue_volume", dialogue_volume)
	cfg.set_value("combat", "damage_numbers_mode", int(damage_numbers_mode))
	cfg.set_value("combat", "screen_shake", screen_shake)
	cfg.set_value("combat", "flashing_effects", flashing_effects)
	cfg.set_value("interface", "hud_layout", int(hud_layout))
	cfg.set_value("interface", "subtitles_enabled", subtitles_enabled)
	cfg.set_value("interface", "tutorial_hints_enabled", tutorial_hints_enabled)
	return cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		return
	sprint_mode = int(cfg.get_value("controls", "sprint_mode", int(sprint_mode))) as Terms.SprintMode
	stick_deadzone = clampf(float(cfg.get_value("controls", "stick_deadzone", stick_deadzone)), 0.05, 0.6)
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", ambience_volume)), 0.0, 1.0)
	dialogue_volume = clampf(float(cfg.get_value("audio", "dialogue_volume", dialogue_volume)), 0.0, 1.0)
	damage_numbers_mode = int(cfg.get_value("combat", "damage_numbers_mode", int(damage_numbers_mode))) as Terms.DamageNumberMode
	screen_shake = clampf(float(cfg.get_value("combat", "screen_shake", screen_shake)), 0.0, 1.0)
	flashing_effects = bool(cfg.get_value("combat", "flashing_effects", flashing_effects))
	hud_layout = int(cfg.get_value("interface", "hud_layout", int(hud_layout))) as Terms.HudLayoutMode
	subtitles_enabled = bool(cfg.get_value("interface", "subtitles_enabled", subtitles_enabled))
	tutorial_hints_enabled = bool(cfg.get_value("interface", "tutorial_hints_enabled", tutorial_hints_enabled))
	settings_changed.emit()


func to_dict() -> Dictionary:
	return {
		"sprint_mode": int(sprint_mode),
		"stick_deadzone": stick_deadzone,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"ambience_volume": ambience_volume,
		"dialogue_volume": dialogue_volume,
		"damage_numbers_mode": int(damage_numbers_mode),
		"screen_shake": screen_shake,
		"hud_layout": int(hud_layout),
		"flashing_effects": flashing_effects,
		"subtitles_enabled": subtitles_enabled,
		"tutorial_hints_enabled": tutorial_hints_enabled,
	}
