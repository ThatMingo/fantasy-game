class_name SettingsUI
extends CanvasLayer
## Full Settings UI implementing design/settings.md across 5 official tabs:
## Graphics, Audio, Controls, Gameplay, and Accessibility, with live Damage
## Number preview, Main Zone Difficulty lock, and confirmed category/all resets.

signal settings_applied()
signal ui_closed()
signal reset_requested(category: String)
signal reset_confirmed(category: String)
signal reset_cancelled(category: String)

const TAB_NAMES: Array[String] = ["Graphics", "Audio", "Controls", "Gameplay", "Accessibility"]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1280, 800),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const COLOR_BACKDROP: Color = Color(0.05, 0.04, 0.03, 0.78)
const COLOR_PANEL_BG: Color = Color(0.15, 0.11, 0.08, 0.96)
const COLOR_CARD_BG: Color = Color(0.20, 0.15, 0.11, 0.92)
const COLOR_BORDER: Color = Color(0.84, 0.68, 0.34, 0.88)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.78, 0.72, 0.62)
const COLOR_GOLD: Color = Color(0.95, 0.78, 0.32)
const COLOR_HC_BG: Color = Color(0.02, 0.02, 0.03, 0.98)
const COLOR_HC_BORDER: Color = Color(1.0, 0.94, 0.32, 1.0)

var _ui_built: bool = false
var _syncing_ui: bool = false
var _active_tab: String = "Graphics"
var _pending_reset_category: String = ""
var _selected_controller_slot: int = 0 # 0=Default/KB, 1..4=Controller P1..P4
var _rebinding_action: String = ""
var _preview_phase: float = 0.0

var _backdrop: ColorRect
var _main_panel: PanelContainer
var _title_label: Label
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _close_btn: Button
var _reset_all_btn: Button

# Graphics widgets
var _gfx_preset_opt: OptionButton
var _gfx_fps_opt: OptionButton
var _gfx_display_opt: OptionButton
var _gfx_res_opt: OptionButton
var _gfx_monitor_opt: OptionButton
var _gfx_render_scale: Dictionary = {}
var _gfx_vsync_chk: CheckButton
var _gfx_hdr_opt: OptionButton
var _gfx_hdr_status_lbl: Label
var _gfx_hdr_peak: Dictionary = {}
var _gfx_brightness: Dictionary = {}
var _gfx_hud_brightness: Dictionary = {}
var _gfx_fps_counter_chk: CheckButton
var _gfx_shadow_opt: OptionButton
var _gfx_lighting_opt: OptionButton
var _gfx_vfx_opt: OptionButton

# Audio widgets
var _aud_master: Dictionary = {}
var _aud_music: Dictionary = {}
var _aud_sfx: Dictionary = {}
var _aud_ambience: Dictionary = {}
var _aud_dialogue: Dictionary = {}
var _aud_dynamic_range_opt: OptionButton
var _aud_mono_chk: CheckButton
var _aud_mute_unfocused_chk: CheckButton

# Controls widgets
var _ctrl_sprint_opt: OptionButton
var _ctrl_vibration_opt: OptionButton
var _ctrl_vib_intensity: Dictionary = {}
var _ctrl_deadzone: Dictionary = {}
var _ctrl_move_sens: Dictionary = {}
var _ctrl_aim_sens: Dictionary = {}
var _ctrl_invert_x_chk: CheckButton
var _ctrl_invert_y_chk: CheckButton
var _ctrl_haptics_chk: CheckButton
var _ctrl_adaptive_chk: CheckButton
var _ctrl_wraparound_chk: CheckButton
var _ctrl_slot_opt: OptionButton
var _ctrl_glyph_opts: Array[OptionButton] = []
var _ctrl_bindings_box: VBoxContainer
var _ctrl_binding_buttons: Dictionary = {}

# Gameplay widgets
var _gp_difficulty_opt: OptionButton
var _gp_difficulty_lock_lbl: Label
var _gp_aim_assist_opt: OptionButton
var _gp_interact_highlight_chk: CheckButton
var _gp_tutorial_hints_chk: CheckButton
var _gp_cam_zoom: Dictionary = {}
var _gp_cam_smooth: Dictionary = {}
var _gp_hud_layout_opt: OptionButton
var _gp_hud_scale: Dictionary = {}
var _gp_quest_markers_chk: CheckButton
var _gp_interact_prompts_chk: CheckButton
var _gp_item_labels_opt: OptionButton
var _gp_dmg_mode_opt: OptionButton
var _gp_dmg_size_opt: OptionButton
var _gp_dmg_anim_opt: OptionButton
var _gp_dmg_custom_colors_chk: CheckButton
var _gp_shake_opt: OptionButton
var _gp_flash_opt: OptionButton
var _gp_particle_opt: OptionButton
var _gp_subtitles_chk: CheckButton
var _gp_sub_names_chk: CheckButton
var _gp_sub_size_opt: OptionButton
var _gp_sub_bg_opt: OptionButton
var _gp_dlg_speed_opt: OptionButton
var _gp_dlg_auto_chk: CheckButton
var _gp_language_opt: OptionButton

# Damage preview widgets
var _dmg_preview_panel: PanelContainer
var _dmg_preview_normal_lbl: Label
var _dmg_preview_crit_badge: Label
var _dmg_preview_crit_lbl: Label
var _dmg_preview_heal_lbl: Label
var _dmg_preview_off_lbl: Label

# Accessibility widgets
var _acc_color_vision_opt: OptionButton
var _acc_swatches: Array[ColorRect] = []
var _acc_high_contrast_chk: CheckButton
var _acc_ui_opacity: Dictionary = {}
var _acc_text_scale: Dictionary = {}
var _acc_reduced_motion_chk: CheckButton
var _acc_reduce_presses_chk: CheckButton
var _acc_edge_warnings_chk: CheckButton
var _acc_audio_cues_chk: CheckButton

# Confirmation dialog
var _confirm_overlay: ColorRect
var _confirm_panel: PanelContainer
var _confirm_msg_lbl: Label
var _confirm_yes_btn: Button
var _confirm_no_btn: Button


func _init() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_ensure_ui()
	refresh_from_settings()


func _process(delta: float) -> void:
	if not visible:
		return
	if _active_tab == "Gameplay" and SettingsManager.damage_number_animated and not SettingsManager.reduced_motion:
		_preview_phase += delta * 4.2
		_animate_damage_preview()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not _rebinding_action.is_empty():
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var key_ev: InputEventKey = event as InputEventKey
			var key_name: String = OS.get_keycode_string(key_ev.keycode)
			if not key_name.is_empty():
				_apply_rebind(_rebinding_action, key_name, true)
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb: InputEventJoypadButton = event as InputEventJoypadButton
			_apply_rebind(_rebinding_action, "Button %d" % jb.button_index, false)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel"):
		ControllerUIHelper.play_ui_sfx("ui_cancel")
		if is_reset_dialog_open():
			cancel_reset()
		else:
			close_settings()
		get_viewport().set_input_as_handled()
		return
	if not is_reset_dialog_open():
		if event.is_action_pressed("ui_tab_prev"):
			var idx: int = TAB_NAMES.find(_active_tab)
			var count: int = TAB_NAMES.size()
			var prev_idx: int = (idx - 1 + count) % count if SettingsManager.menu_wraparound else maxi(0, idx - 1)
			select_tab(TAB_NAMES[prev_idx])
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_tab_next"):
			var idx: int = TAB_NAMES.find(_active_tab)
			var count: int = TAB_NAMES.size()
			var next_idx: int = (idx + 1) % count if SettingsManager.menu_wraparound else mini(count - 1, idx + 1)
			select_tab(TAB_NAMES[next_idx])
			get_viewport().set_input_as_handled()


func open_settings(initial_tab: String = "Graphics") -> void:
	_ensure_ui()
	visible = true
	select_tab(initial_tab)
	refresh_from_settings()
	ControllerUIHelper.animate_modal_open(_main_panel)


func close_settings() -> void:
	_rebinding_action = ""
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	SettingsManager.save_settings()
	visible = false
	ui_closed.emit()


func is_open() -> bool:
	return visible


func get_tab_names() -> Array[String]:
	return TAB_NAMES.duplicate()


func get_active_tab() -> String:
	return _active_tab


func select_tab(tab_name: String) -> void:
	_ensure_ui()
	var matched: String = "Graphics"
	for candidate: String in TAB_NAMES:
		if candidate.to_lower() == tab_name.to_lower():
			matched = candidate
			break
	_active_tab = matched
	for t_name: String in TAB_NAMES:
		var page: Control = _tab_pages.get(t_name) as Control
		if page != null:
			page.visible = (t_name == _active_tab)
		var btn: Button = _tab_buttons.get(t_name) as Button
		if btn != null:
			btn.button_pressed = (t_name == _active_tab)
	if _active_tab == "Gameplay":
		_refresh_difficulty_lock()
		_update_damage_preview()
	_apply_controller_focus()


func _apply_controller_focus() -> void:
	if not visible or not is_inside_tree():
		return
	var tab_btn_list: Array[Button] = []
	for t_name: String in TAB_NAMES:
		var btn: Button = _tab_buttons.get(t_name) as Button
		if btn != null:
			tab_btn_list.append(btn)
	_apply_menu_wraparound(tab_btn_list)
	var page: Control = _tab_pages.get(_active_tab) as Control
	if page != null:
		ControllerUIHelper.apply_focus_visuals_recursive(page)
		var focusables: Array[Control] = ControllerUIHelper.find_focusables(page)
		ControllerUIHelper.wire_focus_chain(focusables, SettingsManager.menu_wraparound, true)
		var first_ctrl: Control = ControllerUIHelper.grab_first_focus(page)
		if first_ctrl != null:
			return
	var active_tab_btn: Button = _tab_buttons.get(_active_tab) as Button
	if active_tab_btn != null:
		active_tab_btn.grab_focus()
		active_tab_btn.call_deferred("grab_focus")


func is_difficulty_locked() -> bool:
	return not WorldState.can_change_difficulty(_get_current_zone())


func is_reset_dialog_open() -> bool:
	return _confirm_overlay != null and _confirm_overlay.visible


func request_reset_category(category: String) -> void:
	_ensure_ui()
	_pending_reset_category = category
	var label_cat: String = "All Settings" if category.to_lower() == "all" else ("%s Settings" % category)
	_confirm_msg_lbl.text = (
		"Reset %s to installation defaults?\n" % label_cat
		+ "Your character saves, inventory, and story progression will not be affected."
	)
	_confirm_overlay.visible = true
	reset_requested.emit(category)
	if is_inside_tree() and _confirm_no_btn != null:
		ControllerUIHelper.apply_focus_visuals(_confirm_yes_btn)
		ControllerUIHelper.apply_focus_visuals(_confirm_no_btn)
		_confirm_no_btn.grab_focus()
		_confirm_no_btn.call_deferred("grab_focus")


func confirm_reset() -> void:
	if _pending_reset_category.is_empty():
		return
	var cat: String = _pending_reset_category
	_pending_reset_category = ""
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	SettingsManager.reset_category(cat)
	SettingsManager.save_settings()
	refresh_from_settings()
	settings_applied.emit()
	reset_confirmed.emit(cat)


func cancel_reset() -> void:
	var cat: String = _pending_reset_category
	_pending_reset_category = ""
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	reset_cancelled.emit(cat)


func trigger_damage_preview() -> void:
	_ensure_ui()
	_preview_phase = 0.25
	_update_damage_preview()


func get_damage_preview_state() -> Dictionary:
	_ensure_ui()
	return {
		"mode": SettingsManager.damage_numbers_mode,
		"size": SettingsManager.damage_number_size,
		"animated": SettingsManager.damage_number_animated,
		"normal_visible": _dmg_preview_normal_lbl.visible,
		"crit_visible": _dmg_preview_crit_lbl.visible,
		"heal_visible": _dmg_preview_heal_lbl.visible,
		"off_notice_visible": _dmg_preview_off_lbl.visible,
		"normal_text": _dmg_preview_normal_lbl.text,
		"crit_text": _dmg_preview_crit_lbl.text,
		"normal_font_size": _dmg_preview_normal_lbl.get_theme_font_size("font_size"),
		"crit_font_size": _dmg_preview_crit_lbl.get_theme_font_size("font_size"),
		"normal_color": _dmg_preview_normal_lbl.get_theme_color("font_color"),
	}


func _get_current_zone() -> Terms.ZoneId:
	var locals: Array[CoopSession.PlayerProfile] = CoopSession.get_local_players()
	if not locals.is_empty():
		return locals[0].current_zone
	return Terms.ZoneId.MAIN_ZONE


func _make_style(border_col: Color, bg_col: Color, pad: float = 10.0) -> StyleBoxFlat:
	return ControllerUIHelper.make_panel_style(border_col, bg_col, 10, pad, pad * 0.8, 2 if SettingsManager.high_contrast_mode else 1)


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_backdrop = ColorRect.new()
	_backdrop.name = "SettingsBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	add_child(_backdrop)

	_main_panel = PanelContainer.new()
	_main_panel.name = "SettingsMainPanel"
	_main_panel.add_theme_stylebox_override("panel", _make_style(COLOR_BORDER, COLOR_PANEL_BG, 16.0))
	_main_panel.anchor_left = 0.5
	_main_panel.anchor_right = 0.5
	_main_panel.anchor_top = 0.5
	_main_panel.anchor_bottom = 0.5
	_main_panel.offset_left = -450.0
	_main_panel.offset_right = 450.0
	_main_panel.offset_top = -310.0
	_main_panel.offset_bottom = 310.0
	_backdrop.add_child(_main_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(root_vbox)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = "Settings (Installation-Wide)"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 20)
	_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	header.add_child(_title_label)

	_close_btn = Button.new()
	_close_btn.text = "Save & Close"
	_close_btn.pressed.connect(close_settings)
	header.add_child(_close_btn)

	# 5 Category Tabs
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	root_vbox.add_child(tab_bar)

	var tab_btn_list: Array[Button] = []
	for t_name: String in TAB_NAMES:
		var btn: Button = Button.new()
		btn.name = "Tab_" + t_name
		btn.text = t_name
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: select_tab(t_name))
		tab_bar.add_child(btn)
		_tab_buttons[t_name] = btn
		tab_btn_list.append(btn)

	_apply_menu_wraparound(tab_btn_list)

	# Scrollable Tab Body
	var content_holder: PanelContainer = PanelContainer.new()
	content_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_holder.add_theme_stylebox_override("panel", _make_style(Color(0.55, 0.44, 0.25, 0.55), COLOR_CARD_BG, 10.0))
	root_vbox.add_child(content_holder)

	for t_name: String in TAB_NAMES:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = "Scroll_" + t_name
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.follow_focus = true
		scroll.visible = (t_name == _active_tab)
		content_holder.add_child(scroll)

		var page: VBoxContainer = VBoxContainer.new()
		page.name = "Page_" + t_name
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 8)
		scroll.add_child(page)
		_tab_pages[t_name] = scroll

		match t_name:
			"Graphics":
				_build_graphics_tab(page)
			"Audio":
				_build_audio_tab(page)
			"Controls":
				_build_controls_tab(page)
			"Gameplay":
				_build_gameplay_tab(page)
			"Accessibility":
				_build_accessibility_tab(page)

	# Global Footer
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root_vbox.add_child(footer)

	var persist_note: Label = Label.new()
	persist_note.text = "Shared across all characters & couch players on this installation."
	persist_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	persist_note.add_theme_font_size_override("font_size", 11)
	persist_note.add_theme_color_override("font_color", COLOR_MUTED)
	footer.add_child(persist_note)

	_reset_all_btn = Button.new()
	_reset_all_btn.name = "ResetAllButton"
	_reset_all_btn.text = "Reset All Settings"
	_reset_all_btn.pressed.connect(func() -> void: request_reset_category("All"))
	footer.add_child(_reset_all_btn)

	var prompt_bar: HBoxContainer = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Change / Toggle"},
		{"action": "ui_tabs", "label": "Switch Tab"},
		{"action": "ui_cancel", "label": "Save & Close"},
	])
	root_vbox.add_child(prompt_bar)

	_build_confirm_dialog()


func _apply_menu_wraparound(buttons: Array[Button]) -> void:
	if buttons.is_empty():
		return
	var enable_wrap: bool = SettingsManager.menu_wraparound
	for i: int in range(buttons.size()):
		var prev_btn: Button = buttons[(i - 1 + buttons.size()) % buttons.size()]
		var next_btn: Button = buttons[(i + 1) % buttons.size()]
		if enable_wrap:
			buttons[i].focus_neighbor_left = prev_btn.get_path()
			buttons[i].focus_neighbor_right = next_btn.get_path()
		else:
			buttons[i].focus_neighbor_left = prev_btn.get_path() if i > 0 else NodePath("")
			buttons[i].focus_neighbor_right = next_btn.get_path() if i < buttons.size() - 1 else NodePath("")


func _build_confirm_dialog() -> void:
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.name = "ResetConfirmOverlay"
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.02, 0.02, 0.02, 0.72)
	_confirm_overlay.visible = false
	_backdrop.add_child(_confirm_overlay)

	_confirm_panel = PanelContainer.new()
	_confirm_panel.add_theme_stylebox_override("panel", _make_style(COLOR_GOLD, COLOR_PANEL_BG, 18.0))
	_confirm_panel.anchor_left = 0.5
	_confirm_panel.anchor_right = 0.5
	_confirm_panel.anchor_top = 0.5
	_confirm_panel.anchor_bottom = 0.5
	_confirm_panel.offset_left = -240.0
	_confirm_panel.offset_right = 240.0
	_confirm_panel.offset_top = -95.0
	_confirm_panel.offset_bottom = 95.0
	_confirm_overlay.add_child(_confirm_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_confirm_panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "Confirm Settings Reset"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(title)

	_confirm_msg_lbl = Label.new()
	_confirm_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_msg_lbl.add_theme_font_size_override("font_size", 13)
	_confirm_msg_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(_confirm_msg_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	_confirm_no_btn = Button.new()
	_confirm_no_btn.name = "CancelResetButton"
	_confirm_no_btn.text = "Cancel"
	_confirm_no_btn.pressed.connect(cancel_reset)
	btn_row.add_child(_confirm_no_btn)

	_confirm_yes_btn = Button.new()
	_confirm_yes_btn.name = "ConfirmResetButton"
	_confirm_yes_btn.text = "Confirm Reset"
	_confirm_yes_btn.pressed.connect(confirm_reset)
	btn_row.add_child(_confirm_yes_btn)


# --- Row Builder Helpers ---

func _add_section_header(parent: VBoxContainer, text: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", COLOR_GOLD)
	parent.add_child(lbl)


func _add_note_label(parent: VBoxContainer, text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COLOR_MUTED)
	parent.add_child(lbl)
	return lbl


func _make_row(parent: VBoxContainer, label_text: String, hint_text: String = "") -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.tooltip_text = hint_text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", COLOR_CREAM)
	row.add_child(lbl)
	return row


func _add_option_row(
	parent: VBoxContainer,
	label_text: String,
	options: Array[String],
	on_selected: Callable,
	hint_text: String = ""
) -> OptionButton:
	var row: HBoxContainer = _make_row(parent, label_text, hint_text)
	var opt: OptionButton = OptionButton.new()
	opt.custom_minimum_size = Vector2(220.0, 0.0)
	opt.tooltip_text = hint_text
	for o: String in options:
		opt.add_item(o)
	opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui:
			on_selected.call(idx)
	)
	row.add_child(opt)
	return opt


func _add_toggle_row(
	parent: VBoxContainer,
	label_text: String,
	on_toggled: Callable,
	hint_text: String = ""
) -> CheckButton:
	var row: HBoxContainer = _make_row(parent, label_text, hint_text)
	var chk: CheckButton = CheckButton.new()
	chk.text = "On"
	chk.tooltip_text = hint_text
	chk.toggled.connect(func(pressed: bool) -> void:
		chk.text = "On" if pressed else "Off"
		if not _syncing_ui:
			on_toggled.call(pressed)
	)
	row.add_child(chk)
	return chk


func _add_slider_row(
	parent: VBoxContainer,
	label_text: String,
	min_v: float,
	max_v: float,
	step_v: float,
	formatter: Callable,
	on_changed: Callable,
	hint_text: String = ""
) -> Dictionary:
	var row: HBoxContainer = _make_row(parent, label_text, hint_text)
	var slider: HSlider = HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.custom_minimum_size = Vector2(170.0, 0.0)
	slider.tooltip_text = hint_text
	row.add_child(slider)

	var val_lbl: Label = Label.new()
	val_lbl.custom_minimum_size = Vector2(68.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 12)
	val_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	row.add_child(val_lbl)

	slider.value_changed.connect(func(val: float) -> void:
		val_lbl.text = str(formatter.call(val))
		if not _syncing_ui:
			on_changed.call(val)
	)
	return {"slider": slider, "value_label": val_lbl, "formatter": formatter}


func _add_category_reset_footer(parent: VBoxContainer, category_name: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	parent.add_child(row)
	var btn: Button = Button.new()
	btn.name = "Reset_%s_Button" % category_name
	btn.text = "Reset %s to Defaults" % category_name
	btn.pressed.connect(func() -> void: request_reset_category(category_name))
	row.add_child(btn)


func _commit_setting() -> void:
	SettingsManager.settings_changed.emit()
	SettingsManager.save_settings()
	settings_applied.emit()


# --- Tab Builders ---

func _build_graphics_tab(page: VBoxContainer) -> void:
	_add_section_header(page, "Display & Native Rendering")
	_add_note_label(page, "Native rendering prioritized (no upscaling or frame generation). Dedicated Steam Deck preset included.")

	_gfx_preset_opt = _add_option_row(
		page,
		"Graphics Preset",
		["Low", "Medium", "High", "Extreme", "Steam Deck", "Custom"],
		func(idx: int) -> void:
			SettingsManager.apply_graphics_preset(idx as Terms.GraphicsPreset)
			SettingsManager.save_settings()
			refresh_from_settings()
			settings_applied.emit()
	)

	var fps_labels: Array[String] = ["30 FPS", "45 FPS", "60 FPS", "90 FPS", "120 FPS", "144 FPS", "165 FPS", "240 FPS", "Unlimited"]
	_gfx_fps_opt = _add_option_row(
		page,
		"FPS Limit",
		fps_labels,
		func(idx: int) -> void:
			SettingsManager.fps_limit = SettingsManager.VALID_FPS_LIMITS[idx]
			_commit_setting()
	)

	_gfx_display_opt = _add_option_row(
		page,
		"Display Mode",
		["Windowed", "Borderless Fullscreen", "Fullscreen"],
		func(idx: int) -> void:
			SettingsManager.display_mode = idx
			_commit_setting()
	)

	var res_labels: Array[String] = ["1280x720 (16:9)", "1280x800 (Steam Deck 16:10)", "1920x1080 (16:9)", "2560x1440 (16:9)", "3840x2160 (4K)"]
	_gfx_res_opt = _add_option_row(
		page,
		"Display Resolution",
		res_labels,
		func(idx: int) -> void:
			SettingsManager.resolution_size = RESOLUTIONS[idx]
			_commit_setting()
	)

	var screen_count: int = maxi(1, DisplayServer.get_screen_count()) if not DisplayServer.get_name().is_empty() else 1
	var mon_labels: Array[String] = []
	for m: int in range(maxi(2, screen_count)):
		mon_labels.append("Display %d" % (m + 1))
	_gfx_monitor_opt = _add_option_row(
		page,
		"Monitor",
		mon_labels,
		func(idx: int) -> void:
			SettingsManager.monitor_index = idx
			_commit_setting()
	)

	_gfx_render_scale = _add_slider_row(
		page,
		"Render Resolution Scale",
		0.5, 2.0, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.render_scale = v
			SettingsManager.graphics_preset = Terms.GraphicsPreset.CUSTOM
			_sync_graphics_preset_only()
			_commit_setting()
	)

	_gfx_vsync_chk = _add_toggle_row(
		page,
		"VSync",
		func(on: bool) -> void:
			SettingsManager.vsync_enabled = on
			_commit_setting()
	)

	_gfx_fps_counter_chk = _add_toggle_row(
		page,
		"Show FPS Counter",
		func(on: bool) -> void:
			SettingsManager.show_fps_counter = on
			_commit_setting()
	)

	_add_section_header(page, "HDR & Brightness Calibration")
	_gfx_hdr_opt = _add_option_row(
		page,
		"HDR Mode",
		["Auto", "On", "Off"],
		func(idx: int) -> void:
			SettingsManager.hdr_mode = idx as Terms.HdrMode
			_refresh_hdr_status()
			_commit_setting()
	)
	_gfx_hdr_status_lbl = _add_note_label(page, "HDR Status: Auto (SDR fallback when HDR display is unavailable)")

	_gfx_hdr_peak = _add_slider_row(
		page,
		"HDR Peak Brightness",
		400.0, 2000.0, 50.0,
		func(v: float) -> String: return "%d nits" % int(round(v)),
		func(v: float) -> void:
			SettingsManager.hdr_peak_brightness = v
			_commit_setting()
	)

	_gfx_brightness = _add_slider_row(
		page,
		"Overall Brightness",
		0.5, 1.5, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.brightness = v
			_commit_setting()
	)

	_gfx_hud_brightness = _add_slider_row(
		page,
		"HUD & Menu Brightness",
		0.5, 1.5, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.hud_brightness = v
			_commit_setting()
	)

	_add_section_header(page, "Quality Options")
	var qual_opts: Array[String] = ["Low", "Medium", "High", "Ultra"]
	_gfx_shadow_opt = _add_option_row(
		page,
		"Shadow Quality",
		qual_opts,
		func(idx: int) -> void:
			SettingsManager.shadow_quality = idx
			SettingsManager.graphics_preset = Terms.GraphicsPreset.CUSTOM
			_sync_graphics_preset_only()
			_commit_setting()
	)
	_gfx_lighting_opt = _add_option_row(
		page,
		"Lighting Quality",
		qual_opts,
		func(idx: int) -> void:
			SettingsManager.lighting_quality = idx
			SettingsManager.graphics_preset = Terms.GraphicsPreset.CUSTOM
			_sync_graphics_preset_only()
			_commit_setting()
	)
	_gfx_vfx_opt = _add_option_row(
		page,
		"Visual Effects Quality",
		qual_opts,
		func(idx: int) -> void:
			SettingsManager.effects_quality = idx
			SettingsManager.graphics_preset = Terms.GraphicsPreset.CUSTOM
			_sync_graphics_preset_only()
			_commit_setting()
	)

	_add_category_reset_footer(page, "Graphics")


func _build_audio_tab(page: VBoxContainer) -> void:
	_add_section_header(page, "Volume Mix (Music Primary Layer)")
	var pct_fmt: Callable = func(v: float) -> String: return "%d%%" % int(round(v * 100.0))

	_aud_master = _add_slider_row(page, "Master Volume", 0.0, 1.0, 0.05, pct_fmt, func(v: float) -> void:
		SettingsManager.master_volume = v
		_commit_setting()
	)
	_aud_music = _add_slider_row(page, "Music Volume", 0.0, 1.0, 0.05, pct_fmt, func(v: float) -> void:
		SettingsManager.music_volume = v
		_commit_setting()
	)
	_aud_sfx = _add_slider_row(page, "Sound Effects Volume", 0.0, 1.0, 0.05, pct_fmt, func(v: float) -> void:
		SettingsManager.sfx_volume = v
		_commit_setting()
	)
	_aud_ambience = _add_slider_row(page, "Ambience Volume", 0.0, 1.0, 0.05, pct_fmt, func(v: float) -> void:
		SettingsManager.ambience_volume = v
		_commit_setting()
	)
	_aud_dialogue = _add_slider_row(page, "Dialogue Volume", 0.0, 1.0, 0.05, pct_fmt, func(v: float) -> void:
		SettingsManager.dialogue_volume = v
		_commit_setting()
	)

	_add_section_header(page, "Output & Focus")
	_aud_dynamic_range_opt = _add_option_row(
		page,
		"Dynamic Range",
		["Night", "Normal", "Wide"],
		func(idx: int) -> void:
			SettingsManager.dynamic_range = idx as Terms.DynamicRangeMode
			_commit_setting()
	)
	_aud_mono_chk = _add_toggle_row(page, "Mono Audio", func(on: bool) -> void:
		SettingsManager.mono_audio = on
		_commit_setting()
	)
	_aud_mute_unfocused_chk = _add_toggle_row(page, "Mute When Unfocused", func(on: bool) -> void:
		SettingsManager.mute_when_unfocused = on
		_commit_setting()
	)

	_add_category_reset_footer(page, "Audio")


func _build_controls_tab(page: VBoxContainer) -> void:
	_add_section_header(page, "Movement & Controller Feel")
	_ctrl_sprint_opt = _add_option_row(
		page,
		"Sprint Mode",
		["Hold", "Toggle"],
		func(idx: int) -> void:
			SettingsManager.set_sprint_mode(idx as Terms.SprintMode)
			SettingsManager.save_settings()
			settings_applied.emit()
	)
	_ctrl_vibration_opt = _add_option_row(
		page,
		"Controller Vibration",
		["Off", "Low", "Medium", "High"],
		func(idx: int) -> void:
			SettingsManager.controller_vibration = idx
			_commit_setting()
	)
	_ctrl_vib_intensity = _add_slider_row(
		page,
		"Vibration Intensity",
		0.0, 1.0, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.vibration_intensity = v
			_commit_setting()
	)
	_ctrl_deadzone = _add_slider_row(
		page,
		"Analog Stick Deadzone",
		0.05, 0.60, 0.01,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.set_stick_deadzone(v)
			SettingsManager.save_settings()
			settings_applied.emit()
	)
	_ctrl_move_sens = _add_slider_row(
		page,
		"Movement Sensitivity",
		0.25, 2.0, 0.05,
		func(v: float) -> String: return "%.2fx" % v,
		func(v: float) -> void:
			SettingsManager.move_sensitivity = v
			_commit_setting()
	)
	_ctrl_aim_sens = _add_slider_row(
		page,
		"Aiming Sensitivity",
		0.25, 2.0, 0.05,
		func(v: float) -> String: return "%.2fx" % v,
		func(v: float) -> void:
			SettingsManager.aim_sensitivity = v
			_commit_setting()
	)
	_ctrl_invert_x_chk = _add_toggle_row(page, "Invert Horizontal Axis", func(on: bool) -> void:
		SettingsManager.invert_x = on
		_commit_setting()
	)
	_ctrl_invert_y_chk = _add_toggle_row(page, "Invert Vertical Axis", func(on: bool) -> void:
		SettingsManager.invert_y = on
		_commit_setting()
	)
	_ctrl_haptics_chk = _add_toggle_row(page, "Haptic Feedback (Supported Devices)", func(on: bool) -> void:
		SettingsManager.haptics_enabled = on
		_commit_setting()
	)
	_ctrl_adaptive_chk = _add_toggle_row(page, "Adaptive Triggers (PlayStation)", func(on: bool) -> void:
		SettingsManager.adaptive_triggers_enabled = on
		_commit_setting()
	)
	_ctrl_wraparound_chk = _add_toggle_row(page, "Menu Wraparound", func(on: bool) -> void:
		SettingsManager.menu_wraparound = on
		var btns: Array[Button] = []
		for t_name: String in TAB_NAMES:
			btns.append(_tab_buttons[t_name] as Button)
		_apply_menu_wraparound(btns)
		_commit_setting()
	)

	_add_section_header(page, "Button Glyphs (Per Player)")
	_ctrl_glyph_opts.clear()
	for p_idx: int in range(4):
		var captured_pid: int = p_idx
		var glyph_opt: OptionButton = _add_option_row(
			page,
			"Player %d Button Glyphs" % (p_idx + 1),
			["Auto", "PlayStation", "Xbox", "Steam", "Keyboard"],
			func(idx: int) -> void:
				SettingsManager.set_player_glyph_override(captured_pid, idx - 1)
				SettingsManager.save_settings()
				settings_applied.emit()
		)
		glyph_opt.name = "GlyphOverride_P%d" % (p_idx + 1)
		_ctrl_glyph_opts.append(glyph_opt)

	_add_section_header(page, "Remappable Bindings (Keyboard & Couch Controllers)")
	_ctrl_slot_opt = _add_option_row(
		page,
		"Active Binding Profile",
		["Shared Keyboard & Default", "Couch Controller P1", "Couch Controller P2", "Couch Controller P3", "Couch Controller P4"],
		func(idx: int) -> void:
			_selected_controller_slot = idx
			_rebinding_action = ""
			_refresh_bindings_list()
	)

	_ctrl_bindings_box = VBoxContainer.new()
	_ctrl_bindings_box.add_theme_constant_override("separation", 4)
	page.add_child(_ctrl_bindings_box)

	var restore_row: HBoxContainer = HBoxContainer.new()
	restore_row.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(restore_row)
	var restore_btn: Button = Button.new()
	restore_btn.text = "Restore Default Bindings"
	restore_btn.pressed.connect(func() -> void:
		_rebinding_action = ""
		SettingsManager.restore_default_bindings()
		SettingsManager.save_settings()
		_refresh_bindings_list()
		settings_applied.emit()
	)
	restore_row.add_child(restore_btn)

	_add_category_reset_footer(page, "Controls")


func _build_gameplay_tab(page: VBoxContainer) -> void:
	_add_section_header(page, "Difficulty & Language")
	_gp_difficulty_opt = _add_option_row(
		page,
		"Difficulty",
		["Normal"],
		func(idx: int) -> void:
			if not is_difficulty_locked():
				WorldState.difficulty = idx as Terms.DifficultyMode
	)
	_gp_difficulty_lock_lbl = _add_note_label(page, "Difficulty can only be changed in the Main Zone (host choice applies to party).")

	_gp_language_opt = _add_option_row(
		page,
		"Language",
		["English"],
		func(_idx: int) -> void:
			SettingsManager.language = "en"
			_commit_setting()
	)

	_add_section_header(page, "Gameplay Assistance & Interface")
	_gp_aim_assist_opt = _add_option_row(
		page,
		"Aim Assist",
		["Off", "Low", "Medium", "High"],
		func(idx: int) -> void:
			SettingsManager.aim_assist = idx as Terms.AimAssistLevel
			_commit_setting()
	)
	_gp_interact_highlight_chk = _add_toggle_row(page, "Interaction Highlight", func(on: bool) -> void:
		SettingsManager.interaction_highlight = on
		_commit_setting()
	)
	_gp_tutorial_hints_chk = _add_toggle_row(page, "Tutorial Hints", func(on: bool) -> void:
		SettingsManager.tutorial_hints_enabled = on
		_commit_setting()
	)
	_gp_cam_zoom = _add_slider_row(
		page,
		"Solo Camera Zoom (Auto in Couch Co-op)",
		0.75, 1.40, 0.05,
		func(v: float) -> String: return "%.2fx" % v,
		func(v: float) -> void:
			SettingsManager.camera_zoom = v
			_commit_setting()
	)
	_gp_cam_smooth = _add_slider_row(
		page,
		"Camera Smoothness",
		0.10, 1.00, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.camera_smoothness = v
			_commit_setting()
	)
	_gp_hud_layout_opt = _add_option_row(
		page,
		"HUD Layout",
		["Full", "Minimal"],
		func(idx: int) -> void:
			SettingsManager.set_hud_layout(idx as Terms.HudLayoutMode)
			SettingsManager.save_settings()
			settings_applied.emit()
	)
	_gp_hud_scale = _add_slider_row(
		page,
		"HUD Scale",
		0.75, 1.35, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.hud_scale = v
			_commit_setting()
	)
	_gp_quest_markers_chk = _add_toggle_row(page, "Quest Markers", func(on: bool) -> void:
		SettingsManager.show_quest_markers = on
		_commit_setting()
	)
	_gp_interact_prompts_chk = _add_toggle_row(page, "Interaction Prompts", func(on: bool) -> void:
		SettingsManager.show_interaction_prompts = on
		_commit_setting()
	)
	_gp_item_labels_opt = _add_option_row(
		page,
		"Item Labels",
		["Always", "Nearby", "On Demand"],
		func(idx: int) -> void:
			SettingsManager.item_labels_mode = idx
			_commit_setting()
	)

	_add_section_header(page, "Damage Numbers & Live Preview")
	_gp_dmg_mode_opt = _add_option_row(
		page,
		"Damage Numbers",
		["All damage", "Critical hits only", "Off"],
		func(idx: int) -> void:
			SettingsManager.set_damage_numbers_mode(idx as Terms.DamageNumberMode)
			SettingsManager.save_settings()
			_update_damage_preview()
			settings_applied.emit()
	)
	_gp_dmg_size_opt = _add_option_row(
		page,
		"Damage Number Size",
		["Small", "Medium", "Large"],
		func(idx: int) -> void:
			SettingsManager.damage_number_size = idx
			_update_damage_preview()
			_commit_setting()
	)
	_gp_dmg_anim_opt = _add_option_row(
		page,
		"Damage Number Animation",
		["Static", "Animated"],
		func(idx: int) -> void:
			SettingsManager.damage_number_animated = (idx == 1)
			_update_damage_preview()
			_commit_setting()
	)
	_gp_dmg_custom_colors_chk = _add_toggle_row(page, "Custom Damage Colors", func(on: bool) -> void:
		SettingsManager.damage_number_use_custom_colors = on
		if on:
			SettingsManager.damage_number_custom_colors["fire"] = "#ff7a33"
			SettingsManager.damage_number_custom_colors["lightning"] = "#ffe045"
			SettingsManager.damage_number_custom_colors["healing"] = "#58e884"
		_update_damage_preview()
		_commit_setting()
	)

	_build_damage_preview_box(page)

	_add_section_header(page, "Combat Visuals")
	_gp_shake_opt = _add_option_row(
		page,
		"Screen Shake",
		["Off", "Low", "Medium", "High"],
		func(idx: int) -> void:
			var vals: Array[float] = [0.0, 0.35, 0.70, 1.0]
			SettingsManager.set_screen_shake(vals[idx])
			SettingsManager.save_settings()
			settings_applied.emit()
	)
	_gp_flash_opt = _add_option_row(
		page,
		"Flashing Effects",
		["Off", "Reduced", "On"],
		func(idx: int) -> void:
			SettingsManager.set_flashing_effects_mode(idx)
			SettingsManager.save_settings()
			settings_applied.emit()
	)
	_gp_particle_opt = _add_option_row(
		page,
		"Particle Intensity",
		["Low", "Medium", "High"],
		func(idx: int) -> void:
			SettingsManager.particle_intensity = idx
			_commit_setting()
	)

	_add_section_header(page, "Subtitles & Dialogue")
	_add_note_label(page, "Note: Dialogue skipping is an in-game action rather than a Settings option.")
	_gp_subtitles_chk = _add_toggle_row(page, "Subtitles", func(on: bool) -> void:
		SettingsManager.subtitles_enabled = on
		_commit_setting()
	)
	_gp_sub_names_chk = _add_toggle_row(page, "Speaker Names", func(on: bool) -> void:
		SettingsManager.subtitle_speaker_names = on
		_commit_setting()
	)
	_gp_sub_size_opt = _add_option_row(
		page,
		"Subtitle Size",
		["Small", "Medium", "Large", "Extra Large"],
		func(idx: int) -> void:
			SettingsManager.subtitle_size = idx
			_commit_setting()
	)
	_gp_sub_bg_opt = _add_option_row(
		page,
		"Subtitle Background",
		["None", "Transparent", "Solid"],
		func(idx: int) -> void:
			SettingsManager.subtitle_background = idx
			_commit_setting()
	)
	_gp_dlg_speed_opt = _add_option_row(
		page,
		"Dialogue Text Speed",
		["Slow (0.5x)", "Normal (1.0x)", "Fast (2.0x)", "Instant"],
		func(idx: int) -> void:
			var speeds: Array[float] = [0.5, 1.0, 2.0, 0.0]
			SettingsManager.dialogue_speed = speeds[idx]
			_commit_setting()
	)
	_gp_dlg_auto_chk = _add_toggle_row(page, "Dialogue Auto-Advance", func(on: bool) -> void:
		SettingsManager.dialogue_auto_advance = on
		_commit_setting()
	)

	_add_category_reset_footer(page, "Gameplay")


func _build_damage_preview_box(page: VBoxContainer) -> void:
	_dmg_preview_panel = PanelContainer.new()
	_dmg_preview_panel.name = "DamageNumberLivePreview"
	_dmg_preview_panel.add_theme_stylebox_override("panel", _make_style(COLOR_GOLD, Color(0.10, 0.08, 0.06, 0.94), 10.0))
	page.add_child(_dmg_preview_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_dmg_preview_panel.add_child(vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header_row)
	var title: Label = Label.new()
	title.text = "Live Damage Number Preview"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", COLOR_MUTED)
	header_row.add_child(title)

	var replay_btn: Button = Button.new()
	replay_btn.text = "Replay Hit"
	replay_btn.pressed.connect(trigger_damage_preview)
	header_row.add_child(replay_btn)

	var sample_row: HBoxContainer = HBoxContainer.new()
	sample_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sample_row.custom_minimum_size = Vector2(0.0, 48.0)
	sample_row.add_theme_constant_override("separation", 28)
	vbox.add_child(sample_row)

	_dmg_preview_normal_lbl = Label.new()
	_dmg_preview_normal_lbl.text = "24"
	sample_row.add_child(_dmg_preview_normal_lbl)

	var crit_col: VBoxContainer = VBoxContainer.new()
	crit_col.alignment = BoxContainer.ALIGNMENT_CENTER
	crit_col.add_theme_constant_override("separation", -2)
	sample_row.add_child(crit_col)

	_dmg_preview_crit_badge = Label.new()
	_dmg_preview_crit_badge.text = "CRIT!"
	_dmg_preview_crit_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dmg_preview_crit_badge.add_theme_font_size_override("font_size", 11)
	_dmg_preview_crit_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	crit_col.add_child(_dmg_preview_crit_badge)

	_dmg_preview_crit_lbl = Label.new()
	_dmg_preview_crit_lbl.text = "★ 68!"
	_dmg_preview_crit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crit_col.add_child(_dmg_preview_crit_lbl)

	_dmg_preview_heal_lbl = Label.new()
	_dmg_preview_heal_lbl.text = "+18"
	sample_row.add_child(_dmg_preview_heal_lbl)

	_dmg_preview_off_lbl = Label.new()
	_dmg_preview_off_lbl.text = "Damage Numbers Hidden (Mode: Off)"
	_dmg_preview_off_lbl.visible = false
	_dmg_preview_off_lbl.add_theme_color_override("font_color", COLOR_MUTED)
	sample_row.add_child(_dmg_preview_off_lbl)


func _build_accessibility_tab(page: VBoxContainer) -> void:
	_add_section_header(page, "Vision & Readability")
	_acc_color_vision_opt = _add_option_row(
		page,
		"Color Vision",
		["Normal", "Protanopia", "Deuteranopia", "Tritanopia"],
		func(idx: int) -> void:
			SettingsManager.color_vision_mode = idx as Terms.ColorVisionMode
			_refresh_accessibility_swatches()
			_commit_setting()
	)

	var swatch_row: HBoxContainer = HBoxContainer.new()
	swatch_row.add_theme_constant_override("separation", 8)
	page.add_child(swatch_row)
	var sw_lbl: Label = Label.new()
	sw_lbl.text = "Palette Check (HP / Stamina / Mana / Healing):"
	sw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sw_lbl.add_theme_font_size_override("font_size", 11)
	sw_lbl.add_theme_color_override("font_color", COLOR_MUTED)
	swatch_row.add_child(sw_lbl)
	_acc_swatches.clear()
	for _i: int in range(4):
		var sw: ColorRect = ColorRect.new()
		sw.custom_minimum_size = Vector2(28.0, 16.0)
		swatch_row.add_child(sw)
		_acc_swatches.append(sw)

	_acc_high_contrast_chk = _add_toggle_row(page, "High Contrast Mode", func(on: bool) -> void:
		SettingsManager.high_contrast_mode = on
		_apply_panel_accessibility_theme()
		_commit_setting()
	)
	_acc_ui_opacity = _add_slider_row(
		page,
		"UI Opacity",
		0.30, 1.00, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.ui_opacity = v
			_apply_panel_accessibility_theme()
			_commit_setting()
	)
	_acc_text_scale = _add_slider_row(
		page,
		"Text Size",
		0.80, 1.50, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)),
		func(v: float) -> void:
			SettingsManager.ui_text_scale = v
			_commit_setting()
	)

	_add_section_header(page, "Motion, Input & Cues")
	_acc_reduced_motion_chk = _add_toggle_row(page, "Reduced Motion", func(on: bool) -> void:
		SettingsManager.reduced_motion = on
		_commit_setting()
	)
	_acc_reduce_presses_chk = _add_toggle_row(page, "Input Accessibility (Reduce Repeated Presses)", func(on: bool) -> void:
		SettingsManager.reduce_repeated_presses = on
		_commit_setting()
	)
	_acc_edge_warnings_chk = _add_toggle_row(page, "Screen-Edge Warnings", func(on: bool) -> void:
		SettingsManager.screen_edge_warnings = on
		_commit_setting()
	)
	_acc_audio_cues_chk = _add_toggle_row(page, "Additional Audio Cues", func(on: bool) -> void:
		SettingsManager.additional_audio_cues = on
		_commit_setting()
	)

	_add_category_reset_footer(page, "Accessibility")


# --- Sync & Refresh ---

func refresh_from_settings() -> void:
	_ensure_ui()
	_syncing_ui = true

	# Graphics
	_gfx_preset_opt.selected = clampi(int(SettingsManager.graphics_preset), 0, 5)
	var fps_idx: int = SettingsManager.VALID_FPS_LIMITS.find(SettingsManager.fps_limit)
	_gfx_fps_opt.selected = fps_idx if fps_idx >= 0 else 4
	_gfx_display_opt.selected = clampi(SettingsManager.display_mode, 0, 2)
	var res_idx: int = RESOLUTIONS.find(SettingsManager.resolution_size)
	_gfx_res_opt.selected = res_idx if res_idx >= 0 else 2
	_gfx_monitor_opt.selected = clampi(SettingsManager.monitor_index, 0, _gfx_monitor_opt.item_count - 1)
	_set_slider_value(_gfx_render_scale, SettingsManager.render_scale)
	_set_toggle_value(_gfx_vsync_chk, SettingsManager.vsync_enabled)
	_set_toggle_value(_gfx_fps_counter_chk, SettingsManager.show_fps_counter)
	_gfx_hdr_opt.selected = clampi(int(SettingsManager.hdr_mode), 0, 2)
	_refresh_hdr_status()
	_set_slider_value(_gfx_hdr_peak, SettingsManager.hdr_peak_brightness)
	_set_slider_value(_gfx_brightness, SettingsManager.brightness)
	_set_slider_value(_gfx_hud_brightness, SettingsManager.hud_brightness)
	_gfx_shadow_opt.selected = clampi(SettingsManager.shadow_quality, 0, 3)
	_gfx_lighting_opt.selected = clampi(SettingsManager.lighting_quality, 0, 3)
	_gfx_vfx_opt.selected = clampi(SettingsManager.effects_quality, 0, 3)

	# Audio
	_set_slider_value(_aud_master, SettingsManager.master_volume)
	_set_slider_value(_aud_music, SettingsManager.music_volume)
	_set_slider_value(_aud_sfx, SettingsManager.sfx_volume)
	_set_slider_value(_aud_ambience, SettingsManager.ambience_volume)
	_set_slider_value(_aud_dialogue, SettingsManager.dialogue_volume)
	_aud_dynamic_range_opt.selected = clampi(int(SettingsManager.dynamic_range), 0, 2)
	_set_toggle_value(_aud_mono_chk, SettingsManager.mono_audio)
	_set_toggle_value(_aud_mute_unfocused_chk, SettingsManager.mute_when_unfocused)

	# Controls
	_ctrl_sprint_opt.selected = clampi(int(SettingsManager.sprint_mode), 0, 1)
	_ctrl_vibration_opt.selected = clampi(SettingsManager.controller_vibration, 0, 3)
	_set_slider_value(_ctrl_vib_intensity, SettingsManager.vibration_intensity)
	_set_slider_value(_ctrl_deadzone, SettingsManager.stick_deadzone)
	_set_slider_value(_ctrl_move_sens, SettingsManager.move_sensitivity)
	_set_slider_value(_ctrl_aim_sens, SettingsManager.aim_sensitivity)
	_set_toggle_value(_ctrl_invert_x_chk, SettingsManager.invert_x)
	_set_toggle_value(_ctrl_invert_y_chk, SettingsManager.invert_y)
	_set_toggle_value(_ctrl_haptics_chk, SettingsManager.haptics_enabled)
	_set_toggle_value(_ctrl_adaptive_chk, SettingsManager.adaptive_triggers_enabled)
	_set_toggle_value(_ctrl_wraparound_chk, SettingsManager.menu_wraparound)
	for p_idx: int in range(_ctrl_glyph_opts.size()):
		var ov: int = SettingsManager.get_player_glyph_override(p_idx)
		_ctrl_glyph_opts[p_idx].selected = clampi(ov + 1, 0, 4)
	_refresh_bindings_list()

	# Gameplay
	_gp_difficulty_opt.selected = clampi(int(WorldState.difficulty), 0, 0)
	_refresh_difficulty_lock()
	_gp_language_opt.selected = 0
	_gp_aim_assist_opt.selected = clampi(int(SettingsManager.aim_assist), 0, 3)
	_set_toggle_value(_gp_interact_highlight_chk, SettingsManager.interaction_highlight)
	_set_toggle_value(_gp_tutorial_hints_chk, SettingsManager.tutorial_hints_enabled)
	_set_slider_value(_gp_cam_zoom, SettingsManager.camera_zoom)
	_set_slider_value(_gp_cam_smooth, SettingsManager.camera_smoothness)
	_gp_hud_layout_opt.selected = clampi(int(SettingsManager.hud_layout), 0, 1)
	_set_slider_value(_gp_hud_scale, SettingsManager.hud_scale)
	_set_toggle_value(_gp_quest_markers_chk, SettingsManager.show_quest_markers)
	_set_toggle_value(_gp_interact_prompts_chk, SettingsManager.show_interaction_prompts)
	_gp_item_labels_opt.selected = clampi(SettingsManager.item_labels_mode, 0, 2)
	_gp_dmg_mode_opt.selected = clampi(int(SettingsManager.damage_numbers_mode), 0, 2)
	_gp_dmg_size_opt.selected = clampi(SettingsManager.damage_number_size, 0, 2)
	_gp_dmg_anim_opt.selected = 1 if SettingsManager.damage_number_animated else 0
	_set_toggle_value(_gp_dmg_custom_colors_chk, SettingsManager.damage_number_use_custom_colors)
	_gp_shake_opt.selected = _shake_to_index(SettingsManager.screen_shake)
	_gp_flash_opt.selected = clampi(SettingsManager.flashing_effects_mode, 0, 2)
	_gp_particle_opt.selected = clampi(SettingsManager.particle_intensity, 0, 2)
	_set_toggle_value(_gp_subtitles_chk, SettingsManager.subtitles_enabled)
	_set_toggle_value(_gp_sub_names_chk, SettingsManager.subtitle_speaker_names)
	_gp_sub_size_opt.selected = clampi(SettingsManager.subtitle_size, 0, 3)
	_gp_sub_bg_opt.selected = clampi(SettingsManager.subtitle_background, 0, 2)
	_gp_dlg_speed_opt.selected = _speed_to_index(SettingsManager.dialogue_speed)
	_set_toggle_value(_gp_dlg_auto_chk, SettingsManager.dialogue_auto_advance)

	# Accessibility
	_acc_color_vision_opt.selected = clampi(int(SettingsManager.color_vision_mode), 0, 3)
	_refresh_accessibility_swatches()
	_set_toggle_value(_acc_high_contrast_chk, SettingsManager.high_contrast_mode)
	_set_slider_value(_acc_ui_opacity, SettingsManager.ui_opacity)
	_set_slider_value(_acc_text_scale, SettingsManager.ui_text_scale)
	_set_toggle_value(_acc_reduced_motion_chk, SettingsManager.reduced_motion)
	_set_toggle_value(_acc_reduce_presses_chk, SettingsManager.reduce_repeated_presses)
	_set_toggle_value(_acc_edge_warnings_chk, SettingsManager.screen_edge_warnings)
	_set_toggle_value(_acc_audio_cues_chk, SettingsManager.additional_audio_cues)

	_syncing_ui = false
	_update_damage_preview()
	_apply_panel_accessibility_theme()


func _set_slider_value(slider_dict: Dictionary, val: float) -> void:
	var slider: HSlider = slider_dict.get("slider") as HSlider
	var lbl: Label = slider_dict.get("value_label") as Label
	var fmt: Callable = slider_dict.get("formatter", Callable())
	if slider != null:
		slider.value = val
	if lbl != null and fmt.is_valid():
		lbl.text = str(fmt.call(val))


func _set_toggle_value(chk: CheckButton, on: bool) -> void:
	if chk != null:
		chk.button_pressed = on
		chk.text = "On" if on else "Off"


func _sync_graphics_preset_only() -> void:
	var prev: bool = _syncing_ui
	_syncing_ui = true
	if _gfx_preset_opt != null:
		_gfx_preset_opt.selected = clampi(int(SettingsManager.graphics_preset), 0, 5)
	_syncing_ui = prev


func _shake_to_index(val: float) -> int:
	if val <= 0.05:
		return 0
	if val <= 0.45:
		return 1
	if val <= 0.82:
		return 2
	return 3


func _speed_to_index(spd: float) -> int:
	if spd <= 0.01:
		return 3 # Instant
	if spd < 0.75:
		return 0
	if spd < 1.5:
		return 1
	return 2


func _refresh_hdr_status() -> void:
	if _gfx_hdr_status_lbl == null:
		return
	var hdr_supported: bool = (OS.get_name() == "macOS" and DisplayServer.get_name() != "headless")
	match SettingsManager.hdr_mode:
		Terms.HdrMode.OFF:
			_gfx_hdr_status_lbl.text = "HDR Status: Off (Standard Dynamic Range active)"
		Terms.HdrMode.ON:
			_gfx_hdr_status_lbl.text = "HDR Status: On (Automatic SDR fallback if current display lacks HDR)" if not hdr_supported else "HDR Status: Active HDR Output"
		Terms.HdrMode.AUTO:
			_gfx_hdr_status_lbl.text = "HDR Status: Auto (Uses native HDR on compatible displays, SDR fallback otherwise)"


func _refresh_difficulty_lock() -> void:
	if _gp_difficulty_opt == null or _gp_difficulty_lock_lbl == null:
		return
	var locked: bool = is_difficulty_locked()
	_gp_difficulty_opt.disabled = locked
	if locked:
		_gp_difficulty_lock_lbl.text = "Locked: Difficulty can only be changed in the Main Zone (host choice applies to party)."
		_gp_difficulty_lock_lbl.add_theme_color_override("font_color", Color(0.98, 0.56, 0.34))
	else:
		_gp_difficulty_lock_lbl.text = "Unlocked in Main Zone: Host difficulty applies to the entire party."
		_gp_difficulty_lock_lbl.add_theme_color_override("font_color", COLOR_MUTED)


func _refresh_bindings_list() -> void:
	if _ctrl_bindings_box == null:
		return
	for child: Node in _ctrl_bindings_box.get_children():
		child.queue_free()
	_ctrl_binding_buttons.clear()

	for action_key: Variant in SettingsManager.action_bindings.keys():
		var action_name: String = str(action_key)
		var base_bind: Dictionary = SettingsManager.action_bindings[action_name] as Dictionary
		var active_bind: Dictionary = base_bind
		if _selected_controller_slot > 0:
			var slot_key: String = str(_selected_controller_slot - 1)
			var slot_map: Dictionary = SettingsManager.couch_controller_bindings.get(slot_key, {}) as Dictionary
			if slot_map.has(action_name):
				active_bind = slot_map[action_name] as Dictionary

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_ctrl_bindings_box.add_child(row)

		var lbl: Label = Label.new()
		lbl.text = action_name.capitalize()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", COLOR_CREAM)
		row.add_child(lbl)

		var bind_btn: Button = Button.new()
		bind_btn.custom_minimum_size = Vector2(220.0, 0.0)
		var k_str: String = str(active_bind.get("key", base_bind.get("key", "—")))
		var b_str: String = str(active_bind.get("button", base_bind.get("button", "—")))
		if _rebinding_action == action_name:
			bind_btn.text = "Press Key or Controller Button..."
		else:
			bind_btn.text = "Key: %s  |  Pad: %s" % [k_str, b_str]
		bind_btn.pressed.connect(func() -> void:
			_rebinding_action = action_name
			_refresh_bindings_list()
		)
		row.add_child(bind_btn)
		_ctrl_binding_buttons[action_name] = bind_btn


func _apply_rebind(action_name: String, input_label: String, is_key: bool) -> void:
	if _selected_controller_slot == 0:
		var entry: Dictionary = (SettingsManager.action_bindings.get(action_name, {}) as Dictionary).duplicate()
		if is_key:
			entry["key"] = input_label
		else:
			entry["button"] = input_label
		SettingsManager.action_bindings[action_name] = entry
	else:
		var slot_key: String = str(_selected_controller_slot - 1)
		var slot_map: Dictionary = (SettingsManager.couch_controller_bindings.get(slot_key, {}) as Dictionary).duplicate(true)
		var base_entry: Dictionary = (SettingsManager.action_bindings.get(action_name, {}) as Dictionary).duplicate()
		var entry: Dictionary = (slot_map.get(action_name, base_entry) as Dictionary).duplicate()
		if is_key:
			entry["key"] = input_label
		else:
			entry["button"] = input_label
		slot_map[action_name] = entry
		SettingsManager.couch_controller_bindings[slot_key] = slot_map

	_rebinding_action = ""
	_refresh_bindings_list()
	_commit_setting()


func _update_damage_preview() -> void:
	if _dmg_preview_normal_lbl == null:
		return
	var mode: Terms.DamageNumberMode = SettingsManager.damage_numbers_mode
	var sz_idx: int = clampi(SettingsManager.damage_number_size, 0, 2)
	var base_sizes: Array[int] = [15, 19, 24]
	var crit_sizes: Array[int] = [22, 28, 35]
	var norm_px: int = base_sizes[sz_idx]
	var crit_px: int = crit_sizes[sz_idx]

	var fire_col: Color = SettingsManager.get_damage_number_color(Terms.DamageType.FIRE, false)
	var crit_col: Color = SettingsManager.get_damage_number_color(Terms.DamageType.LIGHTNING, false)
	var heal_col: Color = SettingsManager.get_damage_number_color(Terms.DamageType.WATER, true)

	_dmg_preview_normal_lbl.add_theme_font_size_override("font_size", norm_px)
	_dmg_preview_normal_lbl.add_theme_color_override("font_color", fire_col)

	_dmg_preview_crit_lbl.add_theme_font_size_override("font_size", crit_px)
	_dmg_preview_crit_lbl.add_theme_color_override("font_color", crit_col)

	_dmg_preview_heal_lbl.add_theme_font_size_override("font_size", norm_px)
	_dmg_preview_heal_lbl.add_theme_color_override("font_color", heal_col)

	match mode:
		Terms.DamageNumberMode.OFF:
			_dmg_preview_normal_lbl.visible = false
			_dmg_preview_crit_badge.visible = false
			_dmg_preview_crit_lbl.visible = false
			_dmg_preview_heal_lbl.visible = false
			_dmg_preview_off_lbl.visible = true
		Terms.DamageNumberMode.CRITS_ONLY:
			_dmg_preview_normal_lbl.visible = false
			_dmg_preview_crit_badge.visible = true
			_dmg_preview_crit_lbl.visible = true
			_dmg_preview_heal_lbl.visible = false
			_dmg_preview_off_lbl.visible = false
		Terms.DamageNumberMode.ALL:
			_dmg_preview_normal_lbl.visible = true
			_dmg_preview_crit_badge.visible = true
			_dmg_preview_crit_lbl.visible = true
			_dmg_preview_heal_lbl.visible = true
			_dmg_preview_off_lbl.visible = false

	_animate_damage_preview()


func _animate_damage_preview() -> void:
	if _dmg_preview_crit_lbl == null:
		return
	if SettingsManager.damage_number_animated and not SettingsManager.reduced_motion:
		var pulse: float = 1.0 + 0.08 * sin(_preview_phase)
		_dmg_preview_crit_lbl.scale = Vector2(pulse, pulse)
		_dmg_preview_normal_lbl.modulate.a = 0.78 + 0.22 * absf(sin(_preview_phase * 0.7))
	else:
		_dmg_preview_crit_lbl.scale = Vector2.ONE
		_dmg_preview_normal_lbl.modulate.a = 1.0


func _refresh_accessibility_swatches() -> void:
	if _acc_swatches.size() < 4:
		return
	var cv: Terms.ColorVisionMode = SettingsManager.color_vision_mode
	var cols: Array[Color] = [
		Color(0.84, 0.30, 0.28),
		Color(0.88, 0.66, 0.24),
		Color(0.30, 0.64, 0.90),
		Color(0.38, 0.92, 0.48),
	]
	if cv == Terms.ColorVisionMode.PROTANOPIA or cv == Terms.ColorVisionMode.DEUTERANOPIA:
		cols = [Color(0.90, 0.48, 0.12), Color(0.95, 0.84, 0.28), Color(0.24, 0.60, 0.96), Color(0.30, 0.85, 0.92)]
	elif cv == Terms.ColorVisionMode.TRITANOPIA:
		cols = [Color(0.92, 0.26, 0.38), Color(0.96, 0.62, 0.58), Color(0.20, 0.80, 0.82), Color(0.45, 0.88, 0.68)]
	for i: int in range(4):
		_acc_swatches[i].color = cols[i]


func _apply_panel_accessibility_theme() -> void:
	if _main_panel == null:
		return
	var hc: bool = SettingsManager.high_contrast_mode
	var alpha: float = maxf(0.92, SettingsManager.ui_opacity) if hc else clampf(SettingsManager.ui_opacity, 0.3, 1.0)
	var bg: Color = Color(COLOR_HC_BG.r, COLOR_HC_BG.g, COLOR_HC_BG.b, alpha) if hc else Color(COLOR_PANEL_BG.r, COLOR_PANEL_BG.g, COLOR_PANEL_BG.b, alpha)
	var border: Color = COLOR_HC_BORDER if hc else COLOR_BORDER
	_main_panel.add_theme_stylebox_override("panel", _make_style(border, bg, 16.0))
