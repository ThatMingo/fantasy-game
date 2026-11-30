class_name GameHUD
extends CanvasLayer
## Cozy medieval-fantasy HUD supporting 1-4 Local Couch Play cards, Minimal/Full
## layouts, Quest/Training Grounds/PvP Arena telemetry, quick-action menu
## triggers, world-projected DamageNumbers & dialogue bubbles, and Accessibility
## (High Contrast, UI Opacity, Color Vision) settings.

signal open_character_requested()
signal open_new_character_requested()
signal open_abilities_requested()
signal open_inventory_requested()
signal open_map_requested()
signal open_services_requested()
signal open_settings_requested()
signal save_game_requested()
signal open_party_requested()
signal return_to_title_requested()

const COLOR_CARD_BG: Color = Color(0.12, 0.11, 0.13, 0.86)
const COLOR_CARD_BORDER: Color = Color(0.86, 0.72, 0.38, 0.86)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED_CREAM: Color = Color(0.82, 0.76, 0.66)
const COLOR_GOLD: Color = Color(0.95, 0.78, 0.32)
const COLOR_HP: Color = Color(0.84, 0.30, 0.28)
const COLOR_STAMINA: Color = Color(0.88, 0.66, 0.24)
const COLOR_MANA: Color = Color(0.30, 0.64, 0.90)
const COLOR_DOWNED: Color = Color(0.94, 0.32, 0.26)
const COLOR_HC_BG: Color = Color(0.02, 0.02, 0.03, 0.96)
const COLOR_HC_BORDER: Color = Color(1.0, 0.94, 0.32, 1.0)

var _camera_rig: CouchCameraRig = null
var _settings_ui_ref: Node = null
var _interior_manager_ref: Node = null
var _ability_runners_ref: Dictionary = {}

var _root_control: Control
var _damage_layer: Control
var _dialogue_layer: Control

var _player_cards: Array[Dictionary] = []

var _top_strip: PanelContainer
var _zone_label: Label
var _clock_label: Label
var _ff_badge: Label
var _quest_marker_tag: Label
var _objective_label: Label
var _subquest_label: Label
var _ability_roll_badge: PanelContainer
var _ability_roll_label: Label

var _pvp_banner: PanelContainer
var _pvp_label: Label
var _training_card: PanelContainer
var _training_label: Label
var _interaction_prompt_chip: PanelContainer
var _interaction_prompt_label: Label
var _fps_badge: PanelContainer
var _fps_label: Label
var _edge_warning_badge: PanelContainer
var _edge_warning_label: Label

var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_subtitle: Label
var _banner_timer: float = 0.0

var _quick_strip: PanelContainer
var _controls_bar: PanelContainer
var _controls_prompt_bar: HBoxContainer

var _pause_overlay: ColorRect
var _pause_panel: PanelContainer
var _pause_bindings_lbl: Label
var _pause_prompt_bar: HBoxContainer
var _pause_focus_controls: Array[Control] = []
var _sprint_toggle_btn: Button
var _dmg_mode_btn: Button
var _hud_layout_btn: Button
var _resume_btn: Button

var _active_bubbles: Array[Dictionary] = []
var _last_training_stats: Dictionary = {"player_id": 0, "dps": 0.0, "total_damage": 0.0, "crit_count": 0}
var _has_training_stats: bool = false
var _pvp_override_active: bool = false


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_connect_signals()
	refresh_hud()


func _exit_tree() -> void:
	_disconnect_signals()


func _process(delta: float) -> void:
	_update_player_cards()
	_update_clock_and_rolls()
	_update_zone_badges()
	_update_fps_counter()
	_update_banner(delta)
	_update_dialogue_bubbles(delta)


func set_camera_rig(rig: CouchCameraRig) -> void:
	_camera_rig = rig


func get_camera_rig() -> CouchCameraRig:
	return _camera_rig


func set_settings_ui(settings_ui: Node) -> void:
	_settings_ui_ref = settings_ui


func set_interior_manager(mgr: Node) -> void:
	_interior_manager_ref = mgr
	if mgr != null:
		if mgr.has_signal("building_entered") and not mgr.is_connected("building_entered", _on_interior_building_entered):
			mgr.connect("building_entered", _on_interior_building_entered)
		if mgr.has_signal("building_exited") and not mgr.is_connected("building_exited", _on_interior_building_exited):
			mgr.connect("building_exited", _on_interior_building_exited)
	_update_zone_header()


func _on_interior_building_entered(_building_id: String, _label: String) -> void:
	_update_zone_header()


func _on_interior_building_exited(_building_id: String) -> void:
	_update_zone_header()


func set_ability_runners(runners: Dictionary) -> void:
	_ability_runners_ref = runners


func get_visible_player_card_count() -> int:
	var count: int = 0
	for card_dict: Dictionary in _player_cards:
		var card: PanelContainer = card_dict.get("card") as PanelContainer
		if card != null and card.visible:
			count += 1
	return count


func is_pvp_banner_visible() -> bool:
	return _pvp_banner != null and _pvp_banner.visible


func is_training_card_visible() -> bool:
	return _training_card != null and _training_card.visible


func get_training_card_text() -> String:
	return _training_label.text if _training_label != null else ""


func are_quest_markers_visible() -> bool:
	return _quest_marker_tag != null and _quest_marker_tag.visible


func show_interaction_prompt(prompt_text: String) -> void:
	if _interaction_prompt_chip == null or _interaction_prompt_label == null:
		return
	if not SettingsManager.show_interaction_prompts:
		_interaction_prompt_chip.visible = false
		return
	_interaction_prompt_label.text = prompt_text
	_interaction_prompt_chip.visible = not prompt_text.is_empty()


func hide_interaction_prompt() -> void:
	if _interaction_prompt_chip != null:
		_interaction_prompt_chip.visible = false


func show_edge_warning(text: String) -> void:
	if _edge_warning_badge == null or _edge_warning_label == null:
		return
	if not SettingsManager.screen_edge_warnings or text.is_empty():
		_edge_warning_badge.visible = false
		_sync_banner_vertical_offset()
		return
	_edge_warning_label.text = text
	_edge_warning_badge.visible = true
	_sync_banner_vertical_offset()


func hide_edge_warning() -> void:
	if _edge_warning_badge != null:
		_edge_warning_badge.visible = false
	_sync_banner_vertical_offset()


func _sync_banner_vertical_offset() -> void:
	if _banner_panel == null:
		return
	var edge_visible: bool = _edge_warning_badge != null and _edge_warning_badge.visible
	var top_y: float = 224.0 if edge_visible else 192.0
	_banner_panel.offset_top = top_y
	_banner_panel.offset_bottom = top_y + 58.0


func _connect_signals() -> void:
	if not EventBus.damage_dealt.is_connected(_on_damage_dealt):
		EventBus.damage_dealt.connect(_on_damage_dealt)
	if not EventBus.healing_applied.is_connected(_on_healing_applied):
		EventBus.healing_applied.connect(_on_healing_applied)
	if not EventBus.synergy_triggered.is_connected(_on_synergy_triggered):
		EventBus.synergy_triggered.connect(_on_synergy_triggered)
	if not EventBus.player_zone_changed.is_connected(_on_player_zone_changed):
		EventBus.player_zone_changed.connect(_on_player_zone_changed)
	if not EventBus.fast_travel_unlocked.is_connected(_on_fast_travel_unlocked):
		EventBus.fast_travel_unlocked.connect(_on_fast_travel_unlocked)
	if not EventBus.objective_updated.is_connected(_on_objective_updated):
		EventBus.objective_updated.connect(_on_objective_updated)
	if not EventBus.popup_dialogue_requested.is_connected(_on_popup_dialogue_requested):
		EventBus.popup_dialogue_requested.connect(_on_popup_dialogue_requested)
	if not EventBus.time_of_day_changed.is_connected(_on_time_of_day_changed):
		EventBus.time_of_day_changed.connect(_on_time_of_day_changed)
	if not EventBus.time_fast_forward_toggled.is_connected(_on_time_fast_forward_toggled):
		EventBus.time_fast_forward_toggled.connect(_on_time_fast_forward_toggled)
	if not EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.connect(_on_pause_toggled)
	if not EventBus.notification_banner.is_connected(_on_notification_banner):
		EventBus.notification_banner.connect(_on_notification_banner)
	if not EventBus.pvp_zone_changed.is_connected(_on_pvp_zone_changed):
		EventBus.pvp_zone_changed.connect(_on_pvp_zone_changed)
	if not EventBus.training_stats_updated.is_connected(_on_training_stats_updated):
		EventBus.training_stats_updated.connect(_on_training_stats_updated)
	if not EventBus.ability_roll_ready.is_connected(_on_ability_roll_ready):
		EventBus.ability_roll_ready.connect(_on_ability_roll_ready)
	if not EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.connect(_on_quest_updated)
	if not EventBus.player_downed.is_connected(_on_player_downed):
		EventBus.player_downed.connect(_on_player_downed)
	if not EventBus.player_revived.is_connected(_on_player_revived):
		EventBus.player_revived.connect(_on_player_revived)
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	var ir: Node = get_tree().root.get_node_or_null("InputRouter") if is_inside_tree() else null
	if ir != null:
		if ir.has_signal("prompt_family_changed") and not ir.is_connected("prompt_family_changed", _on_prompt_family_changed):
			ir.connect("prompt_family_changed", _on_prompt_family_changed)
		if ir.has_signal("player_prompt_family_changed") and not ir.is_connected("player_prompt_family_changed", _on_player_prompt_family_changed):
			ir.connect("player_prompt_family_changed", _on_player_prompt_family_changed)


func _disconnect_signals() -> void:
	if EventBus.damage_dealt.is_connected(_on_damage_dealt):
		EventBus.damage_dealt.disconnect(_on_damage_dealt)
	if EventBus.healing_applied.is_connected(_on_healing_applied):
		EventBus.healing_applied.disconnect(_on_healing_applied)
	if EventBus.synergy_triggered.is_connected(_on_synergy_triggered):
		EventBus.synergy_triggered.disconnect(_on_synergy_triggered)
	if EventBus.player_zone_changed.is_connected(_on_player_zone_changed):
		EventBus.player_zone_changed.disconnect(_on_player_zone_changed)
	if EventBus.fast_travel_unlocked.is_connected(_on_fast_travel_unlocked):
		EventBus.fast_travel_unlocked.disconnect(_on_fast_travel_unlocked)
	if EventBus.objective_updated.is_connected(_on_objective_updated):
		EventBus.objective_updated.disconnect(_on_objective_updated)
	if EventBus.popup_dialogue_requested.is_connected(_on_popup_dialogue_requested):
		EventBus.popup_dialogue_requested.disconnect(_on_popup_dialogue_requested)
	if EventBus.time_of_day_changed.is_connected(_on_time_of_day_changed):
		EventBus.time_of_day_changed.disconnect(_on_time_of_day_changed)
	if EventBus.time_fast_forward_toggled.is_connected(_on_time_fast_forward_toggled):
		EventBus.time_fast_forward_toggled.disconnect(_on_time_fast_forward_toggled)
	if EventBus.pause_toggled.is_connected(_on_pause_toggled):
		EventBus.pause_toggled.disconnect(_on_pause_toggled)
	if EventBus.notification_banner.is_connected(_on_notification_banner):
		EventBus.notification_banner.disconnect(_on_notification_banner)
	if EventBus.pvp_zone_changed.is_connected(_on_pvp_zone_changed):
		EventBus.pvp_zone_changed.disconnect(_on_pvp_zone_changed)
	if EventBus.training_stats_updated.is_connected(_on_training_stats_updated):
		EventBus.training_stats_updated.disconnect(_on_training_stats_updated)
	if EventBus.ability_roll_ready.is_connected(_on_ability_roll_ready):
		EventBus.ability_roll_ready.disconnect(_on_ability_roll_ready)
	if EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.disconnect(_on_quest_updated)
	if EventBus.player_downed.is_connected(_on_player_downed):
		EventBus.player_downed.disconnect(_on_player_downed)
	if EventBus.player_revived.is_connected(_on_player_revived):
		EventBus.player_revived.disconnect(_on_player_revived)
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)
	var ir: Node = get_tree().root.get_node_or_null("InputRouter") if is_inside_tree() else null
	if ir != null:
		if ir.has_signal("prompt_family_changed") and ir.is_connected("prompt_family_changed", _on_prompt_family_changed):
			ir.disconnect("prompt_family_changed", _on_prompt_family_changed)
		if ir.has_signal("player_prompt_family_changed") and ir.is_connected("player_prompt_family_changed", _on_player_prompt_family_changed):
			ir.disconnect("player_prompt_family_changed", _on_player_prompt_family_changed)


func _get_effective_card_bg() -> Color:
	var base: Color = COLOR_HC_BG if SettingsManager.high_contrast_mode else COLOR_CARD_BG
	var alpha: float = clampf(SettingsManager.ui_opacity, 0.3, 1.0)
	if SettingsManager.high_contrast_mode:
		alpha = maxf(alpha, 0.92)
	return Color(base.r, base.g, base.b, alpha)


func _get_effective_card_border() -> Color:
	return COLOR_HC_BORDER if SettingsManager.high_contrast_mode else COLOR_CARD_BORDER


func _get_bar_palette() -> Dictionary:
	var cv: Terms.ColorVisionMode = SettingsManager.color_vision_mode
	if SettingsManager.high_contrast_mode:
		return {
			"hp": Color(1.0, 0.25, 0.25),
			"stamina": Color(1.0, 0.85, 0.15),
			"mana": Color(0.25, 0.78, 1.0),
			"downed": Color(1.0, 0.35, 0.35),
		}
	match cv:
		Terms.ColorVisionMode.PROTANOPIA, Terms.ColorVisionMode.DEUTERANOPIA:
			return {
				"hp": Color(0.90, 0.48, 0.12),
				"stamina": Color(0.95, 0.84, 0.28),
				"mana": Color(0.24, 0.60, 0.96),
				"downed": Color(0.98, 0.56, 0.12),
			}
		Terms.ColorVisionMode.TRITANOPIA:
			return {
				"hp": Color(0.92, 0.26, 0.38),
				"stamina": Color(0.96, 0.62, 0.58),
				"mana": Color(0.20, 0.80, 0.82),
				"downed": Color(0.98, 0.30, 0.42),
			}
	return {
		"hp": COLOR_HP,
		"stamina": COLOR_STAMINA,
		"mana": COLOR_MANA,
		"downed": COLOR_DOWNED,
	}


func _make_card_style(border_color: Color = COLOR_CARD_BORDER, bg_color: Color = COLOR_CARD_BG) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(2 if SettingsManager.high_contrast_mode else 1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = ControllerUIHelper.COLOR_SHADOW
	style.shadow_size = 4
	style.shadow_offset = Vector2(0.0, 2.0)
	return style


func _make_bar_style(fill_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill_color
	style.set_corner_radius_all(4)
	return style


func _make_bar_bg_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.06, 0.05, 0.88)
	style.set_corner_radius_all(4)
	return style


func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.name = "HUDRoot"
	_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_control)

	# World-projected layers beneath HUD chrome
	_damage_layer = Control.new()
	_damage_layer.name = "DamageNumbersLayer"
	_damage_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.add_child(_damage_layer)

	_dialogue_layer = Control.new()
	_dialogue_layer.name = "DialogueBubblesLayer"
	_dialogue_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.add_child(_dialogue_layer)

	# Up to 4 Player Cards: Top-Left (0), Top-Right (1), Bottom-Left (2), Bottom-Right (3)
	_player_cards.clear()
	for i: int in range(4):
		_player_cards.append(_build_player_card(i))

	_build_top_center_strip()
	_build_telemetry_widgets()
	_build_notification_banner()
	_build_quick_action_strip()
	_build_controls_bar()
	_build_pause_overlay()


func _position_player_card(card: PanelContainer, slot_index: int, compact: bool) -> void:
	var width: float = 242.0 if compact else 264.0
	var height: float = 138.0 if compact else 164.0
	var margin_x: float = 14.0
	var top_y: float = 12.0
	var bottom_clear: float = 42.0
	var is_left: bool = (slot_index % 2 == 0)
	var is_top: bool = (slot_index < 2)

	card.anchor_left = 0.0 if is_left else 1.0
	card.anchor_right = 0.0 if is_left else 1.0
	card.anchor_top = 0.0 if is_top else 1.0
	card.anchor_bottom = 0.0 if is_top else 1.0

	if is_left:
		card.offset_left = margin_x
		card.offset_right = margin_x + width
	else:
		card.offset_left = -(margin_x + width)
		card.offset_right = -margin_x

	if is_top:
		card.offset_top = top_y
		card.offset_bottom = top_y + height
	else:
		card.offset_top = -(bottom_clear + height)
		card.offset_bottom = -bottom_clear


func _build_player_card(slot_index: int) -> Dictionary:
	var card: PanelContainer = PanelContainer.new()
	card.name = "PlayerCard_%d" % slot_index
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _make_card_style())
	_position_player_card(card, slot_index, false)
	_root_control.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Header row: Player slot + Species badge + Player name + Gold
	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 5)
	vbox.add_child(header)

	var species_panel: PanelContainer = PanelContainer.new()
	species_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style: StyleBoxFlat = _make_card_style(Color(1, 1, 1, 0.25), Color(0.85, 0.48, 0.22, 0.92))
	badge_style.content_margin_left = 5.0
	badge_style.content_margin_right = 5.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	species_panel.add_theme_stylebox_override("panel", badge_style)
	header.add_child(species_panel)

	var species_lbl: Label = Label.new()
	species_lbl.text = "P%d FOX" % (slot_index + 1)
	species_lbl.add_theme_font_size_override("font_size", 10)
	species_lbl.add_theme_color_override("font_color", Color(0.10, 0.07, 0.05))
	species_panel.add_child(species_lbl)

	var name_lbl: Label = Label.new()
	name_lbl.text = "Pip"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	header.add_child(name_lbl)

	var gold_lbl: Label = Label.new()
	gold_lbl.text = "25g"
	gold_lbl.add_theme_font_size_override("font_size", 12)
	gold_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	header.add_child(gold_lbl)

	var downed_lbl: Label = Label.new()
	downed_lbl.text = "⚠ DOWNED — Revive Needed!"
	downed_lbl.visible = false
	downed_lbl.add_theme_font_size_override("font_size", 11)
	downed_lbl.add_theme_color_override("font_color", COLOR_DOWNED)
	vbox.add_child(downed_lbl)

	var hp_row: Dictionary = _create_stat_bar("HP", COLOR_HP, 13.0)
	vbox.add_child(hp_row["container"] as Control)

	var stam_row: Dictionary = _create_stat_bar("STM", COLOR_STAMINA, 8.0)
	vbox.add_child(stam_row["container"] as Control)

	var mana_row: Dictionary = _create_stat_bar("MP", COLOR_MANA, 8.0)
	vbox.add_child(mana_row["container"] as Control)

	var gear_row: HBoxContainer = HBoxContainer.new()
	gear_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_row.add_theme_constant_override("separation", 8)
	vbox.add_child(gear_row)

	var weapon_lbl: Label = Label.new()
	weapon_lbl.text = "Ember Blade"
	weapon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_lbl.add_theme_font_size_override("font_size", 11)
	weapon_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	gear_row.add_child(weapon_lbl)

	var potion_lbl: Label = Label.new()
	potion_lbl.text = "Potions 3/3"
	potion_lbl.add_theme_font_size_override("font_size", 11)
	potion_lbl.add_theme_color_override("font_color", Terms.healing_color())
	gear_row.add_child(potion_lbl)

	var ab_row: HBoxContainer = HBoxContainer.new()
	ab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab_row.add_theme_constant_override("separation", 6)
	vbox.add_child(ab_row)

	var ab1_lbl: Label = Label.new()
	ab1_lbl.text = "[Y] Flame Arc"
	ab1_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab1_lbl.add_theme_font_size_override("font_size", 10)
	ab1_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	ab_row.add_child(ab1_lbl)

	var ab2_lbl: Label = Label.new()
	ab2_lbl.text = "[B] Whirl Dash"
	ab2_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab2_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ab2_lbl.add_theme_font_size_override("font_size", 10)
	ab2_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	ab_row.add_child(ab2_lbl)

	var synergy_lbl: Label = Label.new()
	synergy_lbl.text = ""
	synergy_lbl.visible = false
	synergy_lbl.add_theme_font_size_override("font_size", 10)
	synergy_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(synergy_lbl)

	return {
		"card": card,
		"species_panel": species_panel,
		"species_label": species_lbl,
		"name_label": name_lbl,
		"gold_label": gold_lbl,
		"downed_label": downed_lbl,
		"hp_bar": hp_row["bar"],
		"hp_value": hp_row["value_label"],
		"stam_bar": stam_row["bar"],
		"stam_container": stam_row["container"],
		"mana_bar": mana_row["bar"],
		"mana_container": mana_row["container"],
		"weapon_label": weapon_lbl,
		"potion_label": potion_lbl,
		"gear_row": gear_row,
		"ab1_label": ab1_lbl,
		"ab2_label": ab2_lbl,
		"ab_row": ab_row,
		"synergy_label": synergy_lbl,
	}


func _create_stat_bar(tag: String, fill_color: Color, bar_height: float) -> Dictionary:
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)

	var tag_lbl: Label = Label.new()
	tag_lbl.text = tag
	tag_lbl.custom_minimum_size = Vector2(28.0, 0.0)
	tag_lbl.add_theme_font_size_override("font_size", 10)
	tag_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	hbox.add_child(tag_lbl)

	var bar: ProgressBar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(96.0, bar_height)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	bar.add_theme_stylebox_override("fill", _make_bar_style(fill_color))
	hbox.add_child(bar)

	var val_lbl: Label = Label.new()
	val_lbl.text = ""
	val_lbl.custom_minimum_size = Vector2(46.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 10)
	val_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	hbox.add_child(val_lbl)

	return {
		"container": hbox,
		"bar": bar,
		"value_label": val_lbl,
	}


func _build_top_center_strip() -> void:
	_top_strip = PanelContainer.new()
	_top_strip.name = "TopCenterStrip"
	_top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_strip.add_theme_stylebox_override("panel", _make_card_style())
	_top_strip.anchor_left = 0.5
	_top_strip.anchor_right = 0.5
	_top_strip.anchor_top = 0.0
	_top_strip.anchor_bottom = 0.0
	_top_strip.offset_left = -195.0
	_top_strip.offset_right = 195.0
	_top_strip.offset_top = 12.0
	_top_strip.offset_bottom = 92.0
	_root_control.add_child(_top_strip)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	_top_strip.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	_zone_label = Label.new()
	_zone_label.text = "Main Zone · Sunlit Plaza"
	_zone_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_label.add_theme_font_size_override("font_size", 13)
	_zone_label.add_theme_color_override("font_color", COLOR_CREAM)
	top_row.add_child(_zone_label)

	_clock_label = Label.new()
	_clock_label.text = "☀ 09:30"
	_clock_label.add_theme_font_size_override("font_size", 13)
	_clock_label.add_theme_color_override("font_color", COLOR_GOLD)
	top_row.add_child(_clock_label)

	_ff_badge = Label.new()
	_ff_badge.text = "[T] Fast"
	_ff_badge.add_theme_font_size_override("font_size", 11)
	_ff_badge.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	top_row.add_child(_ff_badge)

	var obj_row: HBoxContainer = HBoxContainer.new()
	obj_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_row.alignment = BoxContainer.ALIGNMENT_CENTER
	obj_row.add_theme_constant_override("separation", 5)
	vbox.add_child(obj_row)

	_quest_marker_tag = Label.new()
	_quest_marker_tag.name = "QuestMarkerIcon"
	_quest_marker_tag.text = "◆"
	_quest_marker_tag.add_theme_font_size_override("font_size", 12)
	_quest_marker_tag.add_theme_color_override("font_color", COLOR_GOLD)
	obj_row.add_child(_quest_marker_tag)

	_objective_label = Label.new()
	_objective_label.text = "Main Objective: Clear Briar Overlook (0/3)"
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.add_theme_font_size_override("font_size", 12)
	_objective_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.64))
	obj_row.add_child(_objective_label)

	_subquest_label = Label.new()
	_subquest_label.visible = false
	_subquest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subquest_label.add_theme_font_size_override("font_size", 10)
	_subquest_label.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	vbox.add_child(_subquest_label)

	_ability_roll_badge = PanelContainer.new()
	_ability_roll_badge.name = "AbilityRollReadyBadge"
	_ability_roll_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_roll_badge.visible = false
	var roll_style: StyleBoxFlat = _make_card_style(COLOR_GOLD, Color(0.24, 0.18, 0.10, 0.92))
	roll_style.content_margin_left = 10.0
	roll_style.content_margin_right = 10.0
	roll_style.content_margin_top = 3.0
	roll_style.content_margin_bottom = 3.0
	_ability_roll_badge.add_theme_stylebox_override("panel", roll_style)
	_ability_roll_badge.anchor_left = 0.5
	_ability_roll_badge.anchor_right = 0.5
	_ability_roll_badge.anchor_top = 0.0
	_ability_roll_badge.anchor_bottom = 0.0
	_ability_roll_badge.offset_left = -105.0
	_ability_roll_badge.offset_right = 105.0
	_ability_roll_badge.offset_top = 98.0
	_ability_roll_badge.offset_bottom = 122.0
	_root_control.add_child(_ability_roll_badge)

	_ability_roll_label = Label.new()
	_ability_roll_label.text = "★ Ability Roll Ready!"
	_ability_roll_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ability_roll_label.add_theme_font_size_override("font_size", 12)
	_ability_roll_label.add_theme_color_override("font_color", COLOR_GOLD)
	_ability_roll_badge.add_child(_ability_roll_label)


func _build_telemetry_widgets() -> void:
	# PvP Arena Banner
	_pvp_banner = PanelContainer.new()
	_pvp_banner.name = "PvPArenaBanner"
	_pvp_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pvp_banner.visible = false
	var pvp_style: StyleBoxFlat = _make_card_style(Color(0.95, 0.36, 0.28, 0.95), Color(0.26, 0.08, 0.08, 0.90))
	pvp_style.content_margin_left = 12.0
	pvp_style.content_margin_right = 12.0
	pvp_style.content_margin_top = 4.0
	pvp_style.content_margin_bottom = 4.0
	_pvp_banner.add_theme_stylebox_override("panel", pvp_style)
	_pvp_banner.anchor_left = 0.5
	_pvp_banner.anchor_right = 0.5
	_pvp_banner.anchor_top = 0.0
	_pvp_banner.anchor_bottom = 0.0
	_pvp_banner.offset_left = -195.0
	_pvp_banner.offset_right = 195.0
	_pvp_banner.offset_top = 126.0
	_pvp_banner.offset_bottom = 152.0
	_root_control.add_child(_pvp_banner)

	_pvp_label = Label.new()
	_pvp_label.text = "⚔ PvP Arena — Friendly Fire Active (No Rewards/XP)"
	_pvp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pvp_label.add_theme_font_size_override("font_size", 11)
	_pvp_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.82))
	_pvp_banner.add_child(_pvp_label)

	# Training Grounds DPS / Crit Compact Card
	_training_card = PanelContainer.new()
	_training_card.name = "TrainingGroundsCard"
	_training_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_training_card.visible = false
	var tr_style: StyleBoxFlat = _make_card_style(Color(0.42, 0.84, 0.72, 0.90), Color(0.10, 0.16, 0.14, 0.88))
	tr_style.content_margin_left = 10.0
	tr_style.content_margin_right = 10.0
	tr_style.content_margin_top = 4.0
	tr_style.content_margin_bottom = 4.0
	_training_card.add_theme_stylebox_override("panel", tr_style)
	_training_card.anchor_left = 0.5
	_training_card.anchor_right = 0.5
	_training_card.anchor_top = 0.0
	_training_card.anchor_bottom = 0.0
	_training_card.offset_left = -185.0
	_training_card.offset_right = 185.0
	_training_card.offset_top = 156.0
	_training_card.offset_bottom = 184.0
	_root_control.add_child(_training_card)

	_training_label = Label.new()
	_training_label.text = "Training Grounds · DPS: 0.0 | Total: 0 | Crits: 0"
	_training_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_training_label.add_theme_font_size_override("font_size", 11)
	_training_label.add_theme_color_override("font_color", Color(0.84, 0.98, 0.90))
	_training_card.add_child(_training_label)

	# Interaction Prompt Chip
	_interaction_prompt_chip = PanelContainer.new()
	_interaction_prompt_chip.name = "InteractionPromptChip"
	_interaction_prompt_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_prompt_chip.visible = false
	var prompt_style: StyleBoxFlat = _make_card_style(COLOR_GOLD, Color(0.14, 0.11, 0.08, 0.92))
	prompt_style.content_margin_left = 12.0
	prompt_style.content_margin_right = 12.0
	prompt_style.content_margin_top = 4.0
	prompt_style.content_margin_bottom = 4.0
	_interaction_prompt_chip.add_theme_stylebox_override("panel", prompt_style)
	_interaction_prompt_chip.anchor_left = 0.5
	_interaction_prompt_chip.anchor_right = 0.5
	_interaction_prompt_chip.anchor_top = 1.0
	_interaction_prompt_chip.anchor_bottom = 1.0
	_interaction_prompt_chip.offset_left = -150.0
	_interaction_prompt_chip.offset_right = 150.0
	_interaction_prompt_chip.offset_top = -114.0
	_interaction_prompt_chip.offset_bottom = -86.0
	_root_control.add_child(_interaction_prompt_chip)

	_interaction_prompt_label = Label.new()
	_interaction_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interaction_prompt_label.add_theme_font_size_override("font_size", 12)
	_interaction_prompt_label.add_theme_color_override("font_color", COLOR_GOLD)
	_interaction_prompt_chip.add_child(_interaction_prompt_label)

	# FPS Counter Badge
	_fps_badge = PanelContainer.new()
	_fps_badge.name = "FpsCounterBadge"
	_fps_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_badge.visible = false
	var fps_style: StyleBoxFlat = _make_card_style(COLOR_CARD_BORDER, Color(0.10, 0.08, 0.06, 0.80))
	fps_style.content_margin_left = 8.0
	fps_style.content_margin_right = 8.0
	fps_style.content_margin_top = 2.0
	fps_style.content_margin_bottom = 2.0
	_fps_badge.add_theme_stylebox_override("panel", fps_style)
	_fps_badge.anchor_left = 0.5
	_fps_badge.anchor_right = 0.5
	_fps_badge.anchor_top = 0.0
	_fps_badge.anchor_bottom = 0.0
	_fps_badge.offset_left = 204.0
	_fps_badge.offset_right = 278.0
	_fps_badge.offset_top = 12.0
	_fps_badge.offset_bottom = 36.0
	_root_control.add_child(_fps_badge)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", COLOR_GOLD)
	_fps_badge.add_child(_fps_label)

	# Screen-Edge Warning Badge
	_edge_warning_badge = PanelContainer.new()
	_edge_warning_badge.name = "ScreenEdgeWarningBadge"
	_edge_warning_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_warning_badge.visible = false
	_edge_warning_badge.add_theme_stylebox_override("panel", _make_card_style(COLOR_DOWNED, Color(0.24, 0.06, 0.05, 0.92)))
	_edge_warning_badge.anchor_left = 0.5
	_edge_warning_badge.anchor_right = 0.5
	_edge_warning_badge.anchor_top = 0.0
	_edge_warning_badge.anchor_bottom = 0.0
	_edge_warning_badge.offset_left = -160.0
	_edge_warning_badge.offset_right = 160.0
	_edge_warning_badge.offset_top = 190.0
	_edge_warning_badge.offset_bottom = 216.0
	_root_control.add_child(_edge_warning_badge)

	_edge_warning_label = Label.new()
	_edge_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edge_warning_label.add_theme_font_size_override("font_size", 11)
	_edge_warning_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.80))
	_edge_warning_badge.add_child(_edge_warning_label)


func _build_notification_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "NotificationBanner"
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	_banner_panel.add_theme_stylebox_override("panel", _make_card_style(COLOR_GOLD, Color(0.14, 0.10, 0.08, 0.92)))
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.offset_left = -210.0
	_banner_panel.offset_right = 210.0
	_banner_panel.offset_top = 192.0
	_banner_panel.offset_bottom = 250.0
	_root_control.add_child(_banner_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_panel.add_child(vbox)

	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 15)
	_banner_title.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(_banner_title)

	_banner_subtitle = Label.new()
	_banner_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_subtitle.add_theme_font_size_override("font_size", 12)
	_banner_subtitle.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(_banner_subtitle)


func _build_quick_action_strip() -> void:
	_quick_strip = PanelContainer.new()
	_quick_strip.name = "QuickActionStrip"
	_quick_strip.add_theme_stylebox_override("panel", _make_card_style(Color(0.84, 0.68, 0.34, 0.55), Color(0.14, 0.10, 0.08, 0.78)))
	_quick_strip.anchor_left = 0.5
	_quick_strip.anchor_right = 0.5
	_quick_strip.anchor_top = 1.0
	_quick_strip.anchor_bottom = 1.0
	_quick_strip.offset_left = -290.0
	_quick_strip.offset_right = 290.0
	_quick_strip.offset_top = -76.0
	_quick_strip.offset_bottom = -42.0
	_root_control.add_child(_quick_strip)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	_quick_strip.add_child(row)

	var specs: Array[Array] = [
		["Character", func() -> void: open_character_requested.emit()],
		["Abilities", func() -> void: open_abilities_requested.emit()],
		["Inventory", func() -> void: open_inventory_requested.emit()],
		["Map", func() -> void: open_map_requested.emit()],
		["Services", func() -> void: open_services_requested.emit()],
		["Settings", _on_open_settings_pressed],
	]
	for spec: Array in specs:
		var btn: Button = Button.new()
		btn.text = str(spec[0])
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(spec[1] as Callable)
		row.add_child(btn)


func _build_controls_bar() -> void:
	_controls_bar = PanelContainer.new()
	_controls_bar.name = "ControlsHintBar"
	_controls_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = _make_card_style(Color(0.84, 0.68, 0.34, 0.45), Color(0.14, 0.10, 0.08, 0.78))
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	_controls_bar.add_theme_stylebox_override("panel", style)
	_controls_bar.anchor_left = 0.5
	_controls_bar.anchor_right = 0.5
	_controls_bar.anchor_top = 1.0
	_controls_bar.anchor_bottom = 1.0
	_controls_bar.offset_left = -560.0
	_controls_bar.offset_right = 560.0
	_controls_bar.offset_top = -38.0
	_controls_bar.offset_bottom = -6.0
	_root_control.add_child(_controls_bar)

	var bar_actions: Array[Dictionary] = [
		{"action": "attack", "label": "Attack"},
		{"action": "heavy_attack", "label": "Heavy"},
		{"action": "dodge", "label": "Dodge/Sprint"},
		{"action": "block", "label": "Block"},
		{"action": "ability_1", "label": "Ab 1"},
		{"action": "ability_2", "label": "Ab 2"},
		{"action": "interact", "label": "Interact"},
		{"action": "potion", "label": "Potion"},
		{"action": "map", "label": "Map"},
		{"action": "pause", "label": "Menu"},
	]
	_controls_prompt_bar = ControllerUIHelper.build_prompt_bar(bar_actions)
	_controls_bar.add_child(_controls_prompt_bar)


func _build_pause_overlay() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.06, 0.04, 0.03, 0.68)
	_pause_overlay.visible = false
	_root_control.add_child(_pause_overlay)

	_pause_panel = PanelContainer.new()
	_pause_panel.name = "PauseMenuPanel"
	_pause_panel.add_theme_stylebox_override("panel", _make_card_style(COLOR_GOLD, Color(0.16, 0.12, 0.09, 0.96)))
	_pause_panel.anchor_left = 0.5
	_pause_panel.anchor_right = 0.5
	_pause_panel.anchor_top = 0.5
	_pause_panel.anchor_bottom = 0.5
	_pause_panel.offset_left = -330.0
	_pause_panel.offset_right = 330.0
	_pause_panel.offset_top = -295.0
	_pause_panel.offset_bottom = 295.0
	_pause_overlay.add_child(_pause_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "Paused — Adventure Menu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(title)

	var menu_grid: GridContainer = GridContainer.new()
	menu_grid.columns = 2
	menu_grid.add_theme_constant_override("h_separation", 8)
	menu_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(menu_grid)

	_pause_focus_controls.clear()
	var menu_buttons: Array[Array] = [
		["Character / Stats", func() -> void: open_character_requested.emit()],
		["New Character (Creation)", func() -> void: open_new_character_requested.emit()],
		["Abilities / Roll", func() -> void: open_abilities_requested.emit()],
		["Inventory & Gear", func() -> void: open_inventory_requested.emit()],
		["Zone / World Map", func() -> void: open_map_requested.emit()],
		["Main Zone Services", func() -> void: open_services_requested.emit()],
		["Open party", func() -> void: open_party_requested.emit()],
		["Settings", _on_open_settings_pressed],
		["Save Game", func() -> void: save_game_requested.emit()],
		["Return to Title", func() -> void: return_to_title_requested.emit()],
	]
	for spec: Array in menu_buttons:
		var m_btn: Button = Button.new()
		m_btn.text = str(spec[0])
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.pressed.connect(spec[1] as Callable)
		ControllerUIHelper.apply_focus_visuals(m_btn)
		menu_grid.add_child(m_btn)
		_pause_focus_controls.append(m_btn)

	_pause_bindings_lbl = Label.new()
	_pause_bindings_lbl.add_theme_font_size_override("font_size", 11)
	_pause_bindings_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(_pause_bindings_lbl)

	var settings_row: VBoxContainer = VBoxContainer.new()
	settings_row.add_theme_constant_override("separation", 5)
	vbox.add_child(settings_row)

	_sprint_toggle_btn = Button.new()
	_sprint_toggle_btn.pressed.connect(_on_sprint_mode_pressed)
	ControllerUIHelper.apply_focus_visuals(_sprint_toggle_btn)
	settings_row.add_child(_sprint_toggle_btn)
	_pause_focus_controls.append(_sprint_toggle_btn)

	_dmg_mode_btn = Button.new()
	_dmg_mode_btn.pressed.connect(_on_damage_numbers_mode_pressed)
	ControllerUIHelper.apply_focus_visuals(_dmg_mode_btn)
	settings_row.add_child(_dmg_mode_btn)
	_pause_focus_controls.append(_dmg_mode_btn)

	_hud_layout_btn = Button.new()
	_hud_layout_btn.pressed.connect(_on_hud_layout_pressed)
	ControllerUIHelper.apply_focus_visuals(_hud_layout_btn)
	settings_row.add_child(_hud_layout_btn)
	_pause_focus_controls.append(_hud_layout_btn)

	_resume_btn = Button.new()
	_resume_btn.text = "Resume Adventure"
	_resume_btn.pressed.connect(_on_resume_pressed)
	ControllerUIHelper.apply_focus_visuals(_resume_btn)
	vbox.add_child(_resume_btn)
	_pause_focus_controls.append(_resume_btn)

	_pause_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select"},
		{"action": "ui_cancel", "label": "Resume"},
	])
	vbox.add_child(_pause_prompt_bar)

	_refresh_pause_bindings_text()
	_sync_pause_buttons()


func refresh_hud() -> void:
	_update_player_cards()
	_update_clock_and_rolls()
	_update_zone_header()
	_update_zone_badges()
	_update_objective_text(
		WorldState.main_objective_title,
		WorldState.main_objective_progress,
		WorldState.main_objective_target,
		WorldState.main_objective_completed
	)
	_apply_hud_settings()


func _apply_hud_settings() -> void:
	var is_minimal: bool = SettingsManager.hud_layout == Terms.HudLayoutMode.MINIMAL
	var vis_map: Dictionary = SettingsManager.hud_visible_elements
	var show_cards: bool = bool(vis_map.get("player_cards", true))
	var show_obj: bool = bool(vis_map.get("objective", true))
	var show_clock: bool = bool(vis_map.get("clock", true))
	var show_ctrl: bool = bool(vis_map.get("controls_bar", true))

	var bg_col: Color = _get_effective_card_bg()
	var border_col: Color = _get_effective_card_border()
	var palette: Dictionary = _get_bar_palette()

	if _top_strip != null:
		_top_strip.visible = show_obj or show_clock
		_top_strip.add_theme_stylebox_override("panel", _make_card_style(border_col, bg_col))
	if _clock_label != null:
		_clock_label.visible = show_clock
	if _ff_badge != null:
		_ff_badge.visible = show_clock and not is_minimal
	if _objective_label != null:
		_objective_label.visible = show_obj
	if _quest_marker_tag != null:
		_quest_marker_tag.visible = show_obj and SettingsManager.show_quest_markers

	if _controls_bar != null:
		_controls_bar.visible = show_ctrl and SettingsManager.tutorial_hints_enabled and not is_minimal
		var ctrl_style: StyleBoxFlat = _make_card_style(
			Color(border_col.r, border_col.g, border_col.b, 0.55 if not SettingsManager.high_contrast_mode else 1.0),
			Color(bg_col.r, bg_col.g, bg_col.b, clampf(bg_col.a * 0.9, 0.3, 1.0))
		)
		ctrl_style.content_margin_left = 12.0
		ctrl_style.content_margin_right = 12.0
		ctrl_style.content_margin_top = 4.0
		ctrl_style.content_margin_bottom = 4.0
		_controls_bar.add_theme_stylebox_override("panel", ctrl_style)

	if _quick_strip != null:
		var kb_active: bool = ControllerUIHelper.get_active_family() == 3
		var is_split_cam: bool = _camera_rig != null and _camera_rig.is_split
		_quick_strip.visible = (not is_minimal) and kb_active and (not is_split_cam)
		_quick_strip.add_theme_stylebox_override("panel", _make_card_style(border_col, bg_col))

	if _interaction_prompt_chip != null and not SettingsManager.show_interaction_prompts:
		_interaction_prompt_chip.visible = false

	if _fps_badge != null:
		_fps_badge.visible = SettingsManager.show_fps_counter

	if _edge_warning_badge != null and not SettingsManager.screen_edge_warnings:
		_edge_warning_badge.visible = false

	for card_dict: Dictionary in _player_cards:
		var card: PanelContainer = card_dict["card"] as PanelContainer
		card.add_theme_stylebox_override("panel", _make_card_style(border_col, bg_col))
		if not show_cards:
			card.visible = false
		var stam_c: Control = card_dict["stam_container"] as Control
		var mana_c: Control = card_dict["mana_container"] as Control
		var ab_row: Control = card_dict["ab_row"] as Control
		var gear_row: Control = card_dict["gear_row"] as Control
		stam_c.visible = not is_minimal
		mana_c.visible = not is_minimal
		ab_row.visible = not is_minimal
		gear_row.visible = true

		(card_dict["hp_bar"] as ProgressBar).add_theme_stylebox_override("fill", _make_bar_style(palette["hp"] as Color))
		(card_dict["stam_bar"] as ProgressBar).add_theme_stylebox_override("fill", _make_bar_style(palette["stamina"] as Color))
		(card_dict["mana_bar"] as ProgressBar).add_theme_stylebox_override("fill", _make_bar_style(palette["mana"] as Color))
		(card_dict["downed_label"] as Label).add_theme_color_override("font_color", palette["downed"] as Color)

	var bright: float = clampf(SettingsManager.hud_brightness, 0.5, 1.5)
	if _root_control != null:
		_root_control.modulate = Color(bright, bright, bright, 1.0)

	_sync_pause_buttons()


func _sync_pause_buttons() -> void:
	if _sprint_toggle_btn != null:
		_sprint_toggle_btn.text = "Sprint Mode: " + Terms.sprint_mode_name(SettingsManager.sprint_mode)
	if _dmg_mode_btn != null:
		_dmg_mode_btn.text = "Damage Numbers: " + Terms.damage_number_mode_name(SettingsManager.damage_numbers_mode)
	if _hud_layout_btn != null:
		_hud_layout_btn.text = "HUD Layout: " + Terms.hud_layout_name(SettingsManager.hud_layout)


func _update_player_cards() -> void:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	var show_cards: bool = bool(SettingsManager.hud_visible_elements.get("player_cards", true))
	var compact: bool = locals.size() >= 3
	var any_downed: bool = false

	for i: int in range(_player_cards.size()):
		var card_dict: Dictionary = _player_cards[i]
		var card: PanelContainer = card_dict["card"] as PanelContainer
		if not show_cards or i >= locals.size():
			card.visible = false
			continue

		card.visible = true
		_position_player_card(card, i, compact)
		var p: CoopSession.PlayerProfile = locals[i]
		if p.is_downed:
			any_downed = true

		var species_panel: PanelContainer = card_dict["species_panel"] as PanelContainer
		var badge_style: StyleBoxFlat = species_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if badge_style != null:
			badge_style.bg_color = p.accent_color

		(card_dict["species_label"] as Label).text = "P%d %s" % [i + 1, Terms.species_name(p.species).to_upper()]
		(card_dict["name_label"] as Label).text = "%s (Lv.%d)" % [p.display_name, p.level]
		(card_dict["gold_label"] as Label).text = "%dg" % p.gold
		(card_dict["downed_label"] as Label).visible = p.is_downed

		var eff_hp: float = maxf(1.0, p.get_effective_max_hp())
		var hp_bar: ProgressBar = card_dict["hp_bar"] as ProgressBar
		hp_bar.max_value = eff_hp
		hp_bar.value = clampf(p.hp, 0.0, eff_hp)
		(card_dict["hp_value"] as Label).text = "%d/%d" % [int(ceil(p.hp)), int(round(eff_hp))]

		var eff_stam: float = maxf(1.0, p.get_effective_max_stamina())
		var stam_bar: ProgressBar = card_dict["stam_bar"] as ProgressBar
		stam_bar.max_value = eff_stam
		stam_bar.value = clampf(p.stamina, 0.0, eff_stam)

		var eff_mana: float = maxf(1.0, p.get_effective_max_mana())
		var mana_bar: ProgressBar = card_dict["mana_bar"] as ProgressBar
		mana_bar.max_value = eff_mana
		mana_bar.value = clampf(p.mana, 0.0, eff_mana)

		var weapon: CombatTypes.WeaponDef = CombatTypes.get_weapon(p.weapon_id)
		(card_dict["weapon_label"] as Label).text = weapon.display_name if weapon != null else p.weapon_id
		(card_dict["potion_label"] as Label).text = "Potions %d/%d" % [p.potion_charges, p.max_potion_charges]

		var ab1_lbl: Label = card_dict["ab1_label"] as Label
		var ab2_lbl: Label = card_dict["ab2_label"] as Label
		var synergy_lbl: Label = card_dict.get("synergy_label") as Label
		var p_fam: int = ControllerUIHelper.get_player_family(p.player_id)
		var ab1_prompt: String = ControllerUIHelper.get_prompt_for_family("ability_1", p_fam)
		var ab2_prompt: String = ControllerUIHelper.get_prompt_for_family("ability_2", p_fam)
		var ab1_key: String = "[%s]" % ab1_prompt if (i == 0 or p_fam != 3) else "[U]"
		var ab2_key: String = "[%s]" % ab2_prompt if (i == 0 or p_fam != 3) else "[O]"
		var runner: Object = _ability_runners_ref.get(p.player_id, null) as Object

		if p.active_ability_ids.size() >= 1:
			var ab1_id: String = p.active_ability_ids[0]
			var ab1: CombatTypes.AbilityDef = CombatTypes.get_ability(ab1_id)
			var ab1_name: String = ab1.display_name if ab1 != null else ab1_id
			var cd1: float = float(runner.call("get_cooldown_remaining", ab1_id)) if (runner != null and is_instance_valid(runner) and runner.has_method("get_cooldown_remaining")) else 0.0
			if cd1 > 0.05:
				ab1_lbl.text = "%s %s (%.1fs)" % [ab1_key, ab1_name, cd1]
				ab1_lbl.add_theme_color_override("font_color", Color(0.95, 0.72, 0.42))
			else:
				ab1_lbl.text = "%s %s" % [ab1_key, ab1_name]
				ab1_lbl.add_theme_color_override("font_color", COLOR_CREAM)
		else:
			ab1_lbl.text = ab1_key + " —"
			ab1_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)

		if p.active_ability_ids.size() >= 2:
			var ab2_id: String = p.active_ability_ids[1]
			var ab2: CombatTypes.AbilityDef = CombatTypes.get_ability(ab2_id)
			var ab2_name: String = ab2.display_name if ab2 != null else ab2_id
			var cd2: float = float(runner.call("get_cooldown_remaining", ab2_id)) if (runner != null and is_instance_valid(runner) and runner.has_method("get_cooldown_remaining")) else 0.0
			if cd2 > 0.05:
				ab2_lbl.text = "%s %s (%.1fs)" % [ab2_key, ab2_name, cd2]
				ab2_lbl.add_theme_color_override("font_color", Color(0.95, 0.72, 0.42))
			else:
				ab2_lbl.text = "%s %s" % [ab2_key, ab2_name]
				ab2_lbl.add_theme_color_override("font_color", COLOR_CREAM)
		else:
			ab2_lbl.text = ab2_key + " —"
			ab2_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)

		if synergy_lbl != null:
			if p.active_ability_ids.size() >= 2:
				var syn: CombatTypes.SynergyDef = CombatTypes.find_synergy(p.active_ability_ids[0], p.active_ability_ids[1], false)
				if syn != null:
					var s_k1: String = ab1_prompt if (i == 0 or p_fam != 3) else "U"
					var s_k2: String = ab2_prompt if (i == 0 or p_fam != 3) else "O"
					synergy_lbl.text = "✦ [%s+%s] %s" % [s_k1, s_k2, syn.display_name]
					synergy_lbl.visible = true
				else:
					synergy_lbl.visible = false
			else:
				synergy_lbl.visible = false

	if any_downed and SettingsManager.screen_edge_warnings:
		show_edge_warning("⚠ Party Member Downed — Approach & Hold %s!" % ControllerUIHelper.get_prompt("interact"))
	elif _edge_warning_badge != null and _edge_warning_badge.visible and "Downed" in _edge_warning_label.text:
		hide_edge_warning()


func _format_quest_title(quest_id: String, q_data: Dictionary) -> String:
	var explicit_title: String = str(q_data.get("title", ""))
	if not explicit_title.is_empty():
		return explicit_title
	match quest_id:
		"msq_1_road_to_meadow":
			return "Road to Sunlit Meadow"
		"msq_2_briar_overlook":
			return "Shadow Over Briar Overlook"
		"sq_lost_crate":
			return "The Lost Guild Cargo"
		"sq_mossy_relic":
			return "Mossy Hollow Relic"
	return quest_id.replace("_", " ").capitalize()


func _update_zone_header() -> void:
	if _zone_label == null:
		return
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	if locals.is_empty():
		_zone_label.text = Terms.zone_name(Terms.ZoneId.MAIN_ZONE)
		return
	var p0: CoopSession.PlayerProfile = locals[0]
	var z_str: String = Terms.zone_name(p0.current_zone)
	var sz_str: String = Terms.subzone_name(p0.current_subzone)
	var loc_display: String = ""
	if _interior_manager_ref != null and _interior_manager_ref.has_method("get_current_location_display"):
		loc_display = str(_interior_manager_ref.call("get_current_location_display"))
	if loc_display.is_empty():
		var interior_lbl: String = str(p0.get_meta("interior_label", ""))
		if not interior_lbl.is_empty():
			loc_display = "%s · %s" % [z_str, interior_lbl]
	if not loc_display.is_empty():
		_zone_label.text = loc_display
	else:
		_zone_label.text = "%s · %s" % [z_str, sz_str] if not sz_str.is_empty() else z_str

	if _subquest_label != null:
		if p0.active_quests.is_empty():
			_subquest_label.visible = false
		else:
			var first_q_key: Variant = p0.active_quests.keys()[0]
			var q_data: Dictionary = p0.active_quests[first_q_key] as Dictionary
			var q_title: String = _format_quest_title(str(first_q_key), q_data)
			var q_prog: int = int(q_data.get("progress", 0))
			var q_targ: int = int(q_data.get("target", 1))
			_subquest_label.text = "Quest: %s (%d/%d)" % [q_title, q_prog, q_targ]
			_subquest_label.visible = SettingsManager.hud_layout == Terms.HudLayoutMode.FULL


func _update_zone_badges() -> void:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	var in_pvp: bool = _pvp_override_active
	var in_training: bool = false
	for p: CoopSession.PlayerProfile in locals:
		if p.is_in_pvp_arena or p.current_subzone == Terms.SubzoneId.PVP_ARENA:
			in_pvp = true
		if p.is_in_training_grounds or p.current_subzone == Terms.SubzoneId.TRAINING_GROUNDS:
			in_training = true

	if _pvp_banner != null:
		_pvp_banner.visible = in_pvp
	if _training_card != null:
		_training_card.visible = in_training or _has_training_stats
		if _training_card.visible and _training_label != null:
			var pid: int = int(_last_training_stats.get("player_id", 0))
			var dps: float = float(_last_training_stats.get("dps", 0.0))
			var tot: float = float(_last_training_stats.get("total_damage", 0.0))
			var crits: int = int(_last_training_stats.get("crit_count", 0))
			_training_label.text = "Training Grounds (P%d) · DPS: %.1f | Total: %d | Crits: %d" % [
				pid + 1, dps, int(round(tot)), crits
			]

	if _quick_strip != null:
		var is_minimal: bool = SettingsManager.hud_layout == Terms.HudLayoutMode.MINIMAL
		var kb_active: bool = ControllerUIHelper.get_active_family() == 3
		var is_split_cam: bool = _camera_rig != null and _camera_rig.is_split
		_quick_strip.visible = (not is_minimal) and kb_active and (not is_split_cam)


func _update_fps_counter() -> void:
	if _fps_badge == null:
		return
	_fps_badge.visible = SettingsManager.show_fps_counter
	if _fps_badge.visible and _fps_label != null:
		_fps_label.text = "%d FPS" % int(round(Engine.get_frames_per_second()))


func _update_clock_and_rolls() -> void:
	if _clock_label != null:
		var icon: String = "☾" if WorldState.is_night() else "☀"
		_clock_label.text = "%s %s" % [icon, WorldState.get_time_formatted()]
	if _ff_badge != null:
		var ff_key: String = ControllerUIHelper.get_prompt("fast_forward")
		if WorldState.is_fast_forward:
			_ff_badge.text = "[%s] x%d" % [ff_key, int(WorldState.fast_forward_scale)]
			_ff_badge.add_theme_color_override("font_color", COLOR_GOLD)
		else:
			_ff_badge.text = "[%s] Fast" % ff_key
			_ff_badge.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	if _ability_roll_badge != null:
		var show_prompts: bool = bool(SettingsManager.hud_visible_elements.get("ability_prompts", true))
		var total_rolls: int = 0
		for p: CoopSession.PlayerProfile in CoopSession.get_local_players():
			total_rolls += WorldState.get_pending_ability_roll_count(p.player_id)
		_ability_roll_badge.visible = show_prompts and total_rolls > 0
		if _ability_roll_label != null and total_rolls > 0:
			_ability_roll_label.text = "★ Ability Roll Ready! (%d)" % total_rolls if total_rolls > 1 else "★ Ability Roll Ready!"


func _update_objective_text(title: String, progress: int, target: int, completed: bool) -> void:
	if _objective_label == null:
		return
	if completed:
		_objective_label.text = "✓ %s (%d/%d — Complete)" % [title, progress, target]
		_objective_label.add_theme_color_override("font_color", Terms.healing_color())
	else:
		_objective_label.text = "%s: %d/%d" % [title, progress, target]
		_objective_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.64))


func show_notification(title: String, subtitle: String, accent_color: Color = COLOR_GOLD) -> void:
	if _banner_panel == null:
		return
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", accent_color)
	_banner_subtitle.text = subtitle
	var style: StyleBoxFlat = _banner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = accent_color
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	_banner_timer = 3.6
	_sync_banner_vertical_offset()


func _update_banner(delta: float) -> void:
	if _banner_panel == null or not _banner_panel.visible:
		return
	_banner_timer -= delta
	if _banner_timer <= 0.0:
		_banner_panel.visible = false
	elif _banner_timer < 0.6:
		_banner_panel.modulate.a = clampf(_banner_timer / 0.6, 0.0, 1.0)


func spawn_damage_number_from_result(
	result: CombatTypes.DamageResult,
	world_pos: Vector3,
	preferred_player_index: int = 0
) -> DamageNumber:
	if _damage_layer == null or result == null:
		return null
	var popup: DamageNumber = DamageNumber.new()
	if not popup.setup_from_result(result, world_pos, _camera_rig, preferred_player_index):
		popup.free()
		return null
	_damage_layer.add_child(popup)
	return popup


func show_popup_dialogue(npc_id: String, speaker_name: String, line: String, world_pos: Vector3) -> void:
	if _dialogue_layer == null or not SettingsManager.subtitles_enabled:
		return

	for i: int in range(_active_bubbles.size() - 1, -1, -1):
		var entry: Dictionary = _active_bubbles[i]
		if str(entry.get("npc_id", "")) == npc_id:
			var old_panel: Control = entry.get("panel", null) as Control
			if old_panel != null and is_instance_valid(old_panel):
				old_panel.queue_free()
			_active_bubbles.remove_at(i)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DialogueBubble_" + npc_id
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_alpha: float = 0.0 if SettingsManager.subtitle_background == 0 else (0.76 if SettingsManager.subtitle_background == 1 else 0.96)
	var style: StyleBoxFlat = _make_card_style(COLOR_CARD_BORDER, Color(0.96, 0.92, 0.84, bg_alpha))
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(180.0, 0.0)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	if SettingsManager.subtitle_speaker_names:
		var speaker_lbl: Label = Label.new()
		speaker_lbl.text = speaker_name
		speaker_lbl.add_theme_font_size_override("font_size", 11 + SettingsManager.subtitle_size)
		speaker_lbl.add_theme_color_override("font_color", Color(0.56, 0.34, 0.14))
		vbox.add_child(speaker_lbl)

	var text_lbl: Label = Label.new()
	text_lbl.text = line
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.custom_minimum_size = Vector2(180.0, 0.0)
	text_lbl.add_theme_font_size_override("font_size", 12 + SettingsManager.subtitle_size * 2)
	text_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90) if SettingsManager.subtitle_background == 0 else Color(0.16, 0.12, 0.09))
	vbox.add_child(text_lbl)

	_dialogue_layer.add_child(panel)
	_active_bubbles.append({
		"npc_id": npc_id,
		"panel": panel,
		"world_pos": world_pos,
		"remaining": 4.5,
	})
	_position_dialogue_bubble(_active_bubbles[_active_bubbles.size() - 1])


func _update_dialogue_bubbles(delta: float) -> void:
	for i: int in range(_active_bubbles.size() - 1, -1, -1):
		var entry: Dictionary = _active_bubbles[i]
		var remaining: float = float(entry.get("remaining", 0.0)) - delta
		var panel: PanelContainer = entry.get("panel", null) as PanelContainer
		if remaining <= 0.0 or panel == null or not is_instance_valid(panel):
			if panel != null and is_instance_valid(panel):
				panel.queue_free()
			_active_bubbles.remove_at(i)
			continue
		entry["remaining"] = remaining
		if remaining < 0.6:
			panel.modulate.a = clampf(remaining / 0.6, 0.0, 1.0)
		_position_dialogue_bubble(entry)


func _position_dialogue_bubble(entry: Dictionary) -> void:
	var panel: PanelContainer = entry.get("panel", null) as PanelContainer
	if panel == null or not is_instance_valid(panel):
		return
	var world_pos: Vector3 = entry.get("world_pos", Vector3.ZERO) as Vector3
	if _camera_rig == null or not is_instance_valid(_camera_rig):
		panel.visible = true
		panel.position = Vector2(540.0, 220.0)
		return
	var proj: Dictionary = _camera_rig.project_world_to_screen(world_pos + Vector3(0.0, 2.0, 0.0), -1)
	if not bool(proj.get("visible", false)):
		panel.visible = false
		return
	panel.visible = true
	var screen_pos: Vector2 = proj.get("screen_pos", Vector2.ZERO) as Vector2
	var min_size: Vector2 = panel.get_combined_minimum_size()
	panel.position = Vector2(screen_pos.x - min_size.x * 0.5, screen_pos.y - min_size.y - 12.0)


func _on_damage_dealt(_target_id: int, packet: CombatTypes.DamagePacket, result: CombatTypes.DamageResult) -> void:
	if result == null:
		return
	var player_idx: int = 0
	if packet != null and packet.attacker_team == Terms.Team.PLAYERS and packet.attacker_id >= 0:
		var prof: CoopSession.PlayerProfile = CoopSession.get_player(packet.attacker_id)
		if prof != null:
			player_idx = clampi(prof.local_slot, 0, 3)
	elif packet != null:
		player_idx = -1
	spawn_damage_number_from_result(result, result.hit_position, player_idx)


func _on_healing_applied(_target_id: int, amount: float, source_player_id: int, world_position: Vector3) -> void:
	var res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	res.final_amount = amount
	res.is_healing = true
	res.damage_type = Terms.DamageType.WATER
	res.hit_position = world_position
	var player_idx: int = 0
	var prof: CoopSession.PlayerProfile = CoopSession.get_player(source_player_id)
	if prof != null:
		player_idx = clampi(prof.local_slot, 0, 3)
	spawn_damage_number_from_result(res, world_position, player_idx)


func _on_synergy_triggered(synergy: CombatTypes.SynergyDef, _player_ids: Array[int], world_position: Vector3) -> void:
	if synergy == null:
		return
	var kind_label: String = "Cooperative Ability Synergy!" if synergy.is_cooperative else "Ability Synergy!"
	show_notification(kind_label, synergy.display_name + "!", synergy.accent_color)
	if _damage_layer != null and DamageNumber.should_display(true):
		var popup: DamageNumber = DamageNumber.new()
		popup.setup(
			synergy.display_name + "!",
			synergy.accent_color,
			true,
			world_position + Vector3(0.0, 1.4, 0.0),
			_camera_rig,
			-1,
			Vector2(640.0, 260.0),
			"SYNERGY"
		)
		_damage_layer.add_child(popup)


func _on_player_zone_changed(_player_id: int, _zone_id: Terms.ZoneId, _subzone_id: Terms.SubzoneId) -> void:
	_update_zone_header()
	_update_zone_badges()


func _on_fast_travel_unlocked(_player_id: int, _point_id: String, point_name: String) -> void:
	show_notification("Fast Travel Point Unlocked!", point_name + " Wagon available", Color(0.58, 0.92, 0.72))


func _on_objective_updated(_objective_id: String, title: String, progress: int, target: int, completed: bool) -> void:
	_update_objective_text(title, progress, target, completed)
	_update_clock_and_rolls()


func _on_popup_dialogue_requested(npc_id: String, speaker_name: String, line: String, world_position: Vector3) -> void:
	show_popup_dialogue(npc_id, speaker_name, line, world_position)


func _on_time_of_day_changed(_hour: float) -> void:
	_update_clock_and_rolls()


func _on_time_fast_forward_toggled(_enabled: bool, _time_scale: float) -> void:
	_update_clock_and_rolls()


func _on_pause_toggled(paused: bool, _source_player_id: int) -> void:
	var show_overlay: bool = paused and WorldState.pause_shows_menu
	if _pause_overlay != null:
		_pause_overlay.visible = show_overlay
	_sync_pause_buttons()
	if show_overlay:
		refocus_pause_menu()
		ControllerUIHelper.animate_modal_open(_pause_panel)


func refocus_pause_menu() -> void:
	if _pause_overlay == null or not _pause_overlay.visible or _pause_panel == null:
		return
	ControllerUIHelper.wire_focus_chain(_pause_focus_controls, SettingsManager.menu_wraparound, true)
	ControllerUIHelper.grab_first_focus(_pause_panel)


func is_pause_menu_visible() -> bool:
	return _pause_overlay != null and _pause_overlay.visible


func _refresh_pause_bindings_text() -> void:
	if _pause_bindings_lbl == null:
		return
	var ir: Node = get_tree().root.get_node_or_null("InputRouter") if is_inside_tree() else null
	var fam_name: String = str(ir.call("get_prompt_family_name")) if ir != null and ir.has_method("get_prompt_family_name") else "Controller"
	_pause_bindings_lbl.text = (
		"Active Controls (%s):\n" % fam_name
		+ "• Move: %s   |   Aim: %s   |   Attack / Heavy: %s / %s\n" % [
			ControllerUIHelper.get_prompt("move"),
			ControllerUIHelper.get_prompt("aim"),
			ControllerUIHelper.get_prompt("attack"),
			ControllerUIHelper.get_prompt("heavy_attack"),
		]
		+ "• Dodge / Sprint: %s   |   Block / Parry: %s   |   Interact / Revive: %s\n" % [
			ControllerUIHelper.get_prompt("dodge"),
			ControllerUIHelper.get_prompt("block"),
			ControllerUIHelper.get_prompt("interact"),
		]
		+ "• Abilities & Synergy (%s): %s, %s   |   Potion: %s   |   Weapon: %s   |   Drop: %s\n" % [
			ControllerUIHelper.get_prompt("synergy"),
			ControllerUIHelper.get_prompt("ability_1"),
			ControllerUIHelper.get_prompt("ability_2"),
			ControllerUIHelper.get_prompt("potion"),
			ControllerUIHelper.get_prompt("weapon_switch"),
			ControllerUIHelper.get_prompt("drop_item"),
		]
		+ "• Menus — Inventory: %s   |   Character: %s   |   Abilities: %s   |   Map: %s\n" % [
			ControllerUIHelper.get_prompt("open_inventory"),
			ControllerUIHelper.get_prompt("open_character"),
			ControllerUIHelper.get_prompt("open_abilities"),
			ControllerUIHelper.get_prompt("map"),
		]
		+ "• Solo Zoom: %s   |   Fast-Forward: %s   |   Debug Menu: %s" % [
			ControllerUIHelper.get_prompt("zoom"),
			ControllerUIHelper.get_prompt("fast_forward"),
			ControllerUIHelper.get_prompt("debug_menu"),
		]
	)


func _on_prompt_family_changed(_family: int) -> void:
	_refresh_pause_bindings_text()
	_update_player_cards()
	_update_clock_and_rolls()
	_apply_hud_settings()


func _on_player_prompt_family_changed(_player_id: int, _family: int) -> void:
	_update_player_cards()
	_refresh_pause_bindings_text()


func _unhandled_input(event: InputEvent) -> void:
	if _pause_overlay == null or not _pause_overlay.visible:
		return
	# Higher modal overlays handle ui_cancel first; only close pause if no higher open modal is visible
	var parent_node: Node = get_parent()
	if parent_node != null:
		for child: Node in parent_node.get_children():
			if child == self or not (child is CanvasLayer):
				continue
			var cl: CanvasLayer = child as CanvasLayer
			if not cl.visible or cl.layer <= layer:
				continue
			if cl.has_method("is_open") and not bool(cl.call("is_open")):
				continue
			if cl.has_method("is_any_open") and not bool(cl.call("is_any_open")):
				continue
			return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_on_resume_pressed()
		get_viewport().set_input_as_handled()


func _on_notification_banner(title: String, subtitle: String, accent_color: Color) -> void:
	show_notification(title, subtitle, accent_color)


func _on_pvp_zone_changed(_player_id: int, in_pvp_arena: bool) -> void:
	_pvp_override_active = in_pvp_arena
	_update_zone_badges()


func _on_training_stats_updated(player_id: int, dps: float, total_damage: float, crit_count: int) -> void:
	_has_training_stats = true
	_last_training_stats = {
		"player_id": player_id,
		"dps": dps,
		"total_damage": total_damage,
		"crit_count": crit_count,
	}
	_update_zone_badges()


func _on_ability_roll_ready(_player_id: int, _reason: String, _pending_count: int) -> void:
	_update_clock_and_rolls()


func _on_quest_updated(_quest_id: String, _status: String, _progress: int, _target: int) -> void:
	_update_zone_header()


func _on_player_downed(_player_id: int) -> void:
	_update_player_cards()


func _on_player_revived(_player_id: int, _reviver_id: int) -> void:
	_update_player_cards()


func _on_settings_changed() -> void:
	_apply_hud_settings()


func _on_open_settings_pressed() -> void:
	open_settings_requested.emit()
	if _settings_ui_ref != null and is_instance_valid(_settings_ui_ref) and _settings_ui_ref.has_method("open_settings"):
		_settings_ui_ref.call("open_settings")


func _on_sprint_mode_pressed() -> void:
	var next_mode: Terms.SprintMode = (
		Terms.SprintMode.TOGGLE if SettingsManager.sprint_mode == Terms.SprintMode.HOLD
		else Terms.SprintMode.HOLD
	)
	SettingsManager.set_sprint_mode(next_mode)
	SettingsManager.save_settings()


func _on_damage_numbers_mode_pressed() -> void:
	var next_mode: Terms.DamageNumberMode = Terms.DamageNumberMode.ALL
	match SettingsManager.damage_numbers_mode:
		Terms.DamageNumberMode.ALL:
			next_mode = Terms.DamageNumberMode.CRITS_ONLY
		Terms.DamageNumberMode.CRITS_ONLY:
			next_mode = Terms.DamageNumberMode.OFF
		Terms.DamageNumberMode.OFF:
			next_mode = Terms.DamageNumberMode.ALL
	SettingsManager.set_damage_numbers_mode(next_mode)
	SettingsManager.save_settings()


func _on_hud_layout_pressed() -> void:
	var next_layout: Terms.HudLayoutMode = (
		Terms.HudLayoutMode.MINIMAL if SettingsManager.hud_layout == Terms.HudLayoutMode.FULL
		else Terms.HudLayoutMode.FULL
	)
	SettingsManager.set_hud_layout(next_layout)
	SettingsManager.save_settings()


func _on_resume_pressed() -> void:
	WorldState.set_paused(false, 0)
