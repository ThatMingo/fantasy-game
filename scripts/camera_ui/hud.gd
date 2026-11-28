class_name GameHUD
extends CanvasLayer
## Cozy medieval-fantasy HUD providing top-left/top-right player cards,
## top-center Zone/Clock/Main Objective strip, notification banners,
## world-projected popup dialogue bubbles & DamageNumbers, controls hint bar,
## and pause/settings overlay.

const COLOR_CARD_BG: Color = Color(0.16, 0.12, 0.09, 0.84)
const COLOR_CARD_BORDER: Color = Color(0.84, 0.68, 0.34, 0.86)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED_CREAM: Color = Color(0.82, 0.76, 0.66)
const COLOR_GOLD: Color = Color(0.95, 0.78, 0.32)
const COLOR_HP: Color = Color(0.84, 0.30, 0.28)
const COLOR_STAMINA: Color = Color(0.88, 0.66, 0.24)
const COLOR_MANA: Color = Color(0.30, 0.64, 0.90)
const COLOR_DOWNED: Color = Color(0.94, 0.32, 0.26)

var _camera_rig: CouchCameraRig = null

var _root_control: Control
var _damage_layer: Control
var _dialogue_layer: Control

var _player_cards: Array[Dictionary] = []

var _zone_label: Label
var _clock_label: Label
var _ff_badge: Label
var _objective_label: Label
var _ability_roll_badge: PanelContainer

var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_subtitle: Label
var _banner_timer: float = 0.0

var _controls_bar: PanelContainer
var _controls_label: Label

var _pause_overlay: ColorRect
var _pause_panel: PanelContainer
var _sprint_toggle_btn: Button
var _dmg_mode_btn: Button
var _hud_layout_btn: Button
var _resume_btn: Button

var _active_bubbles: Array[Dictionary] = []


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
	_update_banner(delta)
	_update_dialogue_bubbles(delta)


func set_camera_rig(rig: CouchCameraRig) -> void:
	_camera_rig = rig


func get_camera_rig() -> CouchCameraRig:
	return _camera_rig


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
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)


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
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)


func _make_card_style(border_color: Color = COLOR_CARD_BORDER, bg_color: Color = COLOR_CARD_BG) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _make_bar_style(fill_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill_color
	style.set_corner_radius_all(4)
	return style


func _make_bar_bg_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.06, 0.05, 0.85)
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

	# Player 1 (Top-Left) & Player 2 (Top-Right) Cards
	_player_cards.clear()
	_player_cards.append(_build_player_card(0, true))
	_player_cards.append(_build_player_card(1, false))

	_build_top_center_strip()
	_build_notification_banner()
	_build_controls_bar()
	_build_pause_overlay()


func _build_player_card(slot_index: int, is_left: bool) -> Dictionary:
	var card: PanelContainer = PanelContainer.new()
	card.name = "PlayerCard_%d" % slot_index
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _make_card_style())
	if is_left:
		card.anchor_left = 0.0
		card.anchor_right = 0.0
		card.anchor_top = 0.0
		card.anchor_bottom = 0.0
		card.offset_left = 14.0
		card.offset_top = 12.0
		card.offset_right = 278.0
		card.offset_bottom = 176.0
	else:
		card.anchor_left = 1.0
		card.anchor_right = 1.0
		card.anchor_top = 0.0
		card.anchor_bottom = 0.0
		card.offset_left = -278.0
		card.offset_top = 12.0
		card.offset_right = -14.0
		card.offset_bottom = 176.0
	_root_control.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	# Header row: Species badge + Player name + Gold
	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var species_panel: PanelContainer = PanelContainer.new()
	species_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style: StyleBoxFlat = _make_card_style(Color(1, 1, 1, 0.25), Color(0.85, 0.48, 0.22, 0.92))
	badge_style.content_margin_left = 6.0
	badge_style.content_margin_right = 6.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	species_panel.add_theme_stylebox_override("panel", badge_style)
	header.add_child(species_panel)

	var species_lbl: Label = Label.new()
	species_lbl.text = "FOX"
	species_lbl.add_theme_font_size_override("font_size", 11)
	species_lbl.add_theme_color_override("font_color", Color(0.10, 0.07, 0.05))
	species_panel.add_child(species_lbl)

	var name_lbl: Label = Label.new()
	name_lbl.text = "Pip"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	header.add_child(name_lbl)

	var gold_lbl: Label = Label.new()
	gold_lbl.text = "25g"
	gold_lbl.add_theme_font_size_override("font_size", 12)
	gold_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	header.add_child(gold_lbl)

	# Downed indicator
	var downed_lbl: Label = Label.new()
	downed_lbl.text = "DOWNED — Revive Needed!"
	downed_lbl.visible = false
	downed_lbl.add_theme_font_size_override("font_size", 11)
	downed_lbl.add_theme_color_override("font_color", COLOR_DOWNED)
	vbox.add_child(downed_lbl)

	# Bars: Health, Stamina, Mana
	var hp_row: Dictionary = _create_stat_bar("HP", COLOR_HP, 14.0)
	vbox.add_child(hp_row["container"] as Control)

	var stam_row: Dictionary = _create_stat_bar("STM", COLOR_STAMINA, 9.0)
	vbox.add_child(stam_row["container"] as Control)

	var mana_row: Dictionary = _create_stat_bar("MP", COLOR_MANA, 9.0)
	vbox.add_child(mana_row["container"] as Control)

	# Weapon + Potion charges row
	var gear_row: HBoxContainer = HBoxContainer.new()
	gear_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_row.add_theme_constant_override("separation", 8)
	vbox.add_child(gear_row)

	var weapon_lbl: Label = Label.new()
	weapon_lbl.text = "Ember Blade"
	weapon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_lbl.add_theme_font_size_override("font_size", 12)
	weapon_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	gear_row.add_child(weapon_lbl)

	var potion_lbl: Label = Label.new()
	potion_lbl.text = "Potions 3/3"
	potion_lbl.add_theme_font_size_override("font_size", 11)
	potion_lbl.add_theme_color_override("font_color", Terms.healing_color())
	gear_row.add_child(potion_lbl)

	# Active Abilities row
	var ab_row: HBoxContainer = HBoxContainer.new()
	ab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab_row.add_theme_constant_override("separation", 6)
	vbox.add_child(ab_row)

	var ab1_lbl: Label = Label.new()
	ab1_lbl.text = "[Y] Flame Arc"
	ab1_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab1_lbl.add_theme_font_size_override("font_size", 11)
	ab1_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	ab_row.add_child(ab1_lbl)

	var ab2_lbl: Label = Label.new()
	ab2_lbl.text = "[B] Whirl Dash"
	ab2_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab2_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ab2_lbl.add_theme_font_size_override("font_size", 11)
	ab2_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	ab_row.add_child(ab2_lbl)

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
		"ab1_label": ab1_lbl,
		"ab2_label": ab2_lbl,
		"ab_row": ab_row,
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
	bar.custom_minimum_size = Vector2(100.0, bar_height)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0
	bar.add_theme_stylebox_override("background", _make_bar_bg_style())
	bar.add_theme_stylebox_override("fill", _make_bar_style(fill_color))
	hbox.add_child(bar)

	var val_lbl: Label = Label.new()
	val_lbl.text = ""
	val_lbl.custom_minimum_size = Vector2(48.0, 0.0)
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
	var strip: PanelContainer = PanelContainer.new()
	strip.name = "TopCenterStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", _make_card_style())
	strip.anchor_left = 0.5
	strip.anchor_right = 0.5
	strip.anchor_top = 0.0
	strip.anchor_bottom = 0.0
	strip.offset_left = -185.0
	strip.offset_right = 185.0
	strip.offset_top = 12.0
	strip.offset_bottom = 86.0
	_root_control.add_child(strip)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	strip.add_child(vbox)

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
	_ff_badge.text = "[T] x1"
	_ff_badge.add_theme_font_size_override("font_size", 11)
	_ff_badge.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	top_row.add_child(_ff_badge)

	_objective_label = Label.new()
	_objective_label.text = "Main Objective: Clear Briar Overlook (0/3)"
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.add_theme_font_size_override("font_size", 12)
	_objective_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.64))
	vbox.add_child(_objective_label)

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
	_ability_roll_badge.offset_left = -90.0
	_ability_roll_badge.offset_right = 90.0
	_ability_roll_badge.offset_top = 92.0
	_ability_roll_badge.offset_bottom = 116.0
	_root_control.add_child(_ability_roll_badge)

	var roll_lbl: Label = Label.new()
	roll_lbl.text = "★ Ability Roll Ready!"
	roll_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	roll_lbl.add_theme_font_size_override("font_size", 12)
	roll_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_ability_roll_badge.add_child(roll_lbl)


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
	_banner_panel.offset_top = 122.0
	_banner_panel.offset_bottom = 180.0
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


func _build_controls_bar() -> void:
	_controls_bar = PanelContainer.new()
	_controls_bar.name = "ControlsHintBar"
	_controls_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = _make_card_style(Color(0.84, 0.68, 0.34, 0.45), Color(0.14, 0.10, 0.08, 0.72))
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	_controls_bar.add_theme_stylebox_override("panel", style)
	_controls_bar.anchor_left = 0.5
	_controls_bar.anchor_right = 0.5
	_controls_bar.anchor_top = 1.0
	_controls_bar.anchor_bottom = 1.0
	_controls_bar.offset_left = -455.0
	_controls_bar.offset_right = 455.0
	_controls_bar.offset_top = -36.0
	_controls_bar.offset_bottom = -8.0
	_root_control.add_child(_controls_bar)

	_controls_label = Label.new()
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_label.add_theme_font_size_override("font_size", 11)
	_controls_label.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	_controls_label.text = "Move: L-Stick / WASD · Arrows  |  Attack: X / J · K  |  Dodge/Sprint: A / Space · R-Shift  |  Abilities: Y,B / Q,E · U,O  |  Pause: Start / Esc"
	_controls_bar.add_child(_controls_label)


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
	_pause_panel.offset_left = -280.0
	_pause_panel.offset_right = 280.0
	_pause_panel.offset_top = -225.0
	_pause_panel.offset_bottom = 225.0
	_pause_overlay.add_child(_pause_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "Paused — Controls & Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(title)

	var bindings_lbl: Label = Label.new()
	bindings_lbl.text = (
		"PlayStation / Xbox / Steam Controller  &  Couch Keyboard (P1 / P2):\n"
		+ "• Move: Left Stick  (WASD / Arrow Keys)\n"
		+ "• Attack: X / RT  (J / K)   |   Block / Parry: LB / LT  (L / I)\n"
		+ "• Tap Dodge / Hold Sprint: A  (Space / Right Shift)\n"
		+ "• Active Abilities & Synergy (Y+B): Y, B  (Q, E / U, O)\n"
		+ "• Interact / Revive: RB  (F / Enter)   |   Potion: D-Pad Up  (R / P)\n"
		+ "• Weapon Switch: D-Pad L/R  (Tab / N)   |   Drop Item: D-Pad Down  (G / M)\n"
		+ "• Day/Night Fast-Forward: L3+R3  (T)"
	)
	bindings_lbl.add_theme_font_size_override("font_size", 12)
	bindings_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(bindings_lbl)

	var settings_row: VBoxContainer = VBoxContainer.new()
	settings_row.add_theme_constant_override("separation", 6)
	vbox.add_child(settings_row)

	_sprint_toggle_btn = Button.new()
	_sprint_toggle_btn.pressed.connect(_on_sprint_mode_pressed)
	settings_row.add_child(_sprint_toggle_btn)

	_dmg_mode_btn = Button.new()
	_dmg_mode_btn.pressed.connect(_on_damage_numbers_mode_pressed)
	settings_row.add_child(_dmg_mode_btn)

	_hud_layout_btn = Button.new()
	_hud_layout_btn.pressed.connect(_on_hud_layout_pressed)
	settings_row.add_child(_hud_layout_btn)

	_resume_btn = Button.new()
	_resume_btn.text = "Resume Adventure"
	_resume_btn.pressed.connect(_on_resume_pressed)
	vbox.add_child(_resume_btn)

	_sync_pause_buttons()


func refresh_hud() -> void:
	_update_player_cards()
	_update_clock_and_rolls()
	_update_zone_header()
	_update_objective_text(
		WorldState.main_objective_title,
		WorldState.main_objective_progress,
		WorldState.main_objective_target,
		WorldState.main_objective_completed
	)
	_apply_hud_settings()


func _apply_hud_settings() -> void:
	var is_minimal: bool = SettingsManager.hud_layout == Terms.HudLayoutMode.MINIMAL
	if _controls_bar != null:
		_controls_bar.visible = SettingsManager.tutorial_hints_enabled and not is_minimal
	for card_dict: Dictionary in _player_cards:
		var stam_c: Control = card_dict["stam_container"] as Control
		var mana_c: Control = card_dict["mana_container"] as Control
		var ab_row: Control = card_dict["ab_row"] as Control
		stam_c.visible = not is_minimal
		mana_c.visible = not is_minimal
		ab_row.visible = not is_minimal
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
	for i: int in range(_player_cards.size()):
		var card_dict: Dictionary = _player_cards[i]
		var card: PanelContainer = card_dict["card"] as PanelContainer
		if i >= locals.size():
			card.visible = false
			continue

		card.visible = true
		var p: CoopSession.PlayerProfile = locals[i]
		var species_panel: PanelContainer = card_dict["species_panel"] as PanelContainer
		var badge_style: StyleBoxFlat = species_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if badge_style != null:
			badge_style.bg_color = p.accent_color

		(card_dict["species_label"] as Label).text = Terms.species_name(p.species).to_upper()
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
		var ab1_key: String = "[Y/Q]" if i == 0 else "[Y/U]"
		var ab2_key: String = "[B/E]" if i == 0 else "[B/O]"
		if p.active_ability_ids.size() >= 1:
			var ab1: CombatTypes.AbilityDef = CombatTypes.get_ability(p.active_ability_ids[0])
			ab1_lbl.text = "%s %s" % [ab1_key, ab1.display_name if ab1 != null else p.active_ability_ids[0]]
		else:
			ab1_lbl.text = ab1_key + " —"
		if p.active_ability_ids.size() >= 2:
			var ab2: CombatTypes.AbilityDef = CombatTypes.get_ability(p.active_ability_ids[1])
			ab2_lbl.text = "%s %s" % [ab2_key, ab2.display_name if ab2 != null else p.active_ability_ids[1]]
		else:
			ab2_lbl.text = ab2_key + " —"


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
	_zone_label.text = "%s · %s" % [z_str, sz_str] if not sz_str.is_empty() else z_str


func _update_clock_and_rolls() -> void:
	if _clock_label != null:
		var icon: String = "☾" if WorldState.is_night() else "☀"
		_clock_label.text = "%s %s" % [icon, WorldState.get_time_formatted()]
	if _ff_badge != null:
		if WorldState.is_fast_forward:
			_ff_badge.text = "[T] x%d" % int(WorldState.fast_forward_scale)
			_ff_badge.add_theme_color_override("font_color", COLOR_GOLD)
		else:
			_ff_badge.text = "[T] Fast"
			_ff_badge.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	if _ability_roll_badge != null:
		var has_roll: bool = false
		for p: CoopSession.PlayerProfile in CoopSession.get_local_players():
			if WorldState.get_pending_ability_roll_count(p.player_id) > 0:
				has_roll = true
				break
		_ability_roll_badge.visible = has_roll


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

	# Replace existing bubble from same NPC so speech doesn't stack on top of itself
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
	var style: StyleBoxFlat = _make_card_style(COLOR_CARD_BORDER, Color(0.96, 0.92, 0.84, 0.94))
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

	var speaker_lbl: Label = Label.new()
	speaker_lbl.text = speaker_name
	speaker_lbl.add_theme_font_size_override("font_size", 11)
	speaker_lbl.add_theme_color_override("font_color", Color(0.56, 0.34, 0.14))
	vbox.add_child(speaker_lbl)

	var text_lbl: Label = Label.new()
	text_lbl.text = line
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.custom_minimum_size = Vector2(180.0, 0.0)
	text_lbl.add_theme_font_size_override("font_size", 12)
	text_lbl.add_theme_color_override("font_color", Color(0.16, 0.12, 0.09))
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
			player_idx = clampi(prof.local_slot, 0, 1)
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
		player_idx = clampi(prof.local_slot, 0, 1)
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


func _on_player_zone_changed(_player_id: int, zone_id: Terms.ZoneId, subzone_id: Terms.SubzoneId) -> void:
	_update_zone_header()
	var z_name: String = Terms.zone_name(zone_id)
	var sz_name: String = Terms.subzone_name(subzone_id)
	var title: String = sz_name if not sz_name.is_empty() else z_name
	show_notification("Discovered: " + title, z_name, COLOR_GOLD)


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
	if _pause_overlay != null:
		_pause_overlay.visible = paused
	_sync_pause_buttons()


func _on_notification_banner(title: String, subtitle: String, accent_color: Color) -> void:
	show_notification(title, subtitle, accent_color)


func _on_settings_changed() -> void:
	_apply_hud_settings()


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
