class_name DamageNumber
extends Control
## Floating animated combat number / status popup respecting SettingsManager
## display modes and ensuring critical hits stand out beyond color alone.

const DEFAULT_LIFETIME: float = 0.95
const CRIT_LIFETIME: float = 1.20
const FLOAT_HEIGHT_PX: float = 44.0

var _label: Label
var _badge_label: Label
var _vbox: VBoxContainer

var _elapsed: float = 0.0
var _lifetime: float = DEFAULT_LIFETIME
var _is_crit: bool = false
var _anchor_screen_pos: Vector2 = Vector2.ZERO
var _world_pos: Vector3 = Vector3.ZERO
var _has_world_pos: bool = false
var _camera_rig: CouchCameraRig = null
var _player_index: int = 0
var _jitter_x: float = 0.0


static func should_display(is_crit: bool) -> bool:
	match SettingsManager.damage_numbers_mode:
		Terms.DamageNumberMode.OFF:
			return false
		Terms.DamageNumberMode.CRITS_ONLY:
			return is_crit
		Terms.DamageNumberMode.ALL:
			return true
	return true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox = VBoxContainer.new()
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_theme_constant_override("separation", -2)
	add_child(_vbox)

	_badge_label = Label.new()
	_badge_label.name = "CritBadge"
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label.visible = false
	_vbox.add_child(_badge_label)

	_label = Label.new()
	_label.name = "ValueLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_label)


func setup(
	p_text: String,
	p_color: Color,
	p_is_crit: bool = false,
	p_world_pos: Vector3 = Vector3.ZERO,
	p_camera_rig: CouchCameraRig = null,
	p_player_index: int = 0,
	p_screen_fallback: Vector2 = Vector2(640.0, 360.0),
	p_emphasis_tag: String = ""
) -> void:
	_is_crit = p_is_crit
	_lifetime = CRIT_LIFETIME if p_is_crit else DEFAULT_LIFETIME
	_elapsed = 0.0
	_world_pos = p_world_pos
	_camera_rig = p_camera_rig
	_player_index = p_player_index
	_has_world_pos = (p_camera_rig != null)
	_anchor_screen_pos = p_screen_fallback
	_jitter_x = randf_range(-14.0, 14.0)

	var font_size: int = 28 if p_is_crit else 19
	var display_text: String = p_text
	if p_is_crit:
		display_text = "★ " + p_text + "!"

	_label.text = display_text
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", p_color)
	_label.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.05, 0.96))
	_label.add_theme_constant_override("outline_size", 5 if p_is_crit else 4)

	if p_is_crit or not p_emphasis_tag.is_empty():
		_badge_label.visible = true
		_badge_label.text = "CRIT!" if p_is_crit else p_emphasis_tag
		_badge_label.add_theme_font_size_override("font_size", 13 if p_is_crit else 12)
		_badge_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42) if p_is_crit else p_color.lightened(0.25))
		_badge_label.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.05, 0.96))
		_badge_label.add_theme_constant_override("outline_size", 4)
	else:
		_badge_label.visible = false

	_update_screen_position(0.0)


func setup_from_result(
	result: CombatTypes.DamageResult,
	world_pos: Vector3,
	p_camera_rig: CouchCameraRig = null,
	p_player_index: int = 0
) -> bool:
	if result == null:
		return false

	if result.was_friendly_blocked:
		return false

	var is_crit: bool = result.was_crit
	if not should_display(is_crit):
		return false

	var text: String = str(maxi(1, int(round(result.final_amount))))
	var color: Color = Terms.damage_type_color(result.damage_type)
	var tag: String = ""

	if result.was_evaded:
		text = "EVADE"
		color = Color(0.84, 0.88, 0.94)
	elif result.was_parried:
		text = "PARRY!"
		color = Color(1.0, 0.88, 0.34)
		tag = "COUNTER"
	elif result.was_blocked:
		text = "BLOCK " + str(int(round(result.final_amount)))
		color = Color(0.76, 0.82, 0.90)
	elif result.is_healing:
		text = "+" + str(maxi(1, int(round(result.final_amount))))
		color = Terms.healing_color()

	setup(text, color, is_crit, world_pos, p_camera_rig, p_player_index, Vector2(640.0, 360.0), tag)
	return true


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _lifetime:
		queue_free()
		return
	_update_screen_position(_elapsed / _lifetime)


func _update_screen_position(progress: float) -> void:
	var base_pos: Vector2 = _anchor_screen_pos
	if _has_world_pos and _camera_rig != null and is_instance_valid(_camera_rig):
		var proj: Dictionary = _camera_rig.project_world_to_screen(_world_pos, _player_index)
		var is_vis: bool = bool(proj.get("visible", false))
		if not is_vis:
			visible = false
			return
		visible = true
		base_pos = proj.get("screen_pos", base_pos) as Vector2

	var eased_lift: float = (1.0 - pow(1.0 - progress, 2.0)) * FLOAT_HEIGHT_PX
	var pop_scale: float = 1.0
	if _is_crit:
		if progress < 0.16:
			pop_scale = lerpf(1.45, 1.15, progress / 0.16)
		else:
			pop_scale = lerpf(1.15, 0.96, (progress - 0.16) / 0.84)
	else:
		if progress < 0.14:
			pop_scale = lerpf(1.18, 1.0, progress / 0.14)

	scale = Vector2(pop_scale, pop_scale)
	var fade_alpha: float = 1.0
	if progress > 0.65:
		fade_alpha = clampf(1.0 - (progress - 0.65) / 0.35, 0.0, 1.0)
	modulate.a = fade_alpha

	var half_w: float = _vbox.get_combined_minimum_size().x * 0.5
	position = Vector2(base_pos.x + _jitter_x - half_w, base_pos.y - 26.0 - eased_lift)
