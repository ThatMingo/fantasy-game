class_name AbilityRollUI
extends CanvasLayer
## Non-intrusive medieval-fantasy UI for Ability Rolls (3 choices + Reroll Tokens),
## one-time New-Ability Swap modal in Zones, and Main Zone Ability Library & Loadout
## management (2 Active + 3 Passive slots). Never auto-interrupts gameplay.

signal ability_chosen(player_id: int, ability_id: String, result: Dictionary)
signal ability_equipped(player_id: int, ability_id: String, slot_idx: int)
signal ui_closed(player_id: int)

const COLOR_BACKDROP: Color = Color(0.05, 0.04, 0.03, 0.72)
const COLOR_PANEL_BG: Color = Color(0.14, 0.11, 0.08, 0.96)
const COLOR_CARD_BG: Color = Color(0.19, 0.15, 0.11, 0.96)
const COLOR_BORDER_GOLD: Color = Color(0.86, 0.70, 0.34, 0.90)
const COLOR_BORDER_MUTED: Color = Color(0.48, 0.40, 0.30, 0.85)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED_CREAM: Color = Color(0.80, 0.74, 0.64)
const COLOR_GOLD: Color = Color(0.96, 0.78, 0.30)
const COLOR_COMPAT_OK: Color = Color(0.46, 0.90, 0.54)
const COLOR_COMPAT_WARN: Color = Color(0.94, 0.60, 0.30)

var roll_system: AbilityRollSystem = null
var passive_engine: PassiveAbilityEngine = null

var _player_id: int = 0
var _active_tab: String = "roll"
var _current_options: Array[Dictionary] = []
var _pending_swap_ability_id: String = ""
var _ui_built: bool = false

var _backdrop: ColorRect
var _main_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _tab_roll_btn: Button
var _tab_library_btn: Button
var _close_btn: Button

var _roll_view: VBoxContainer
var _cards_row: HBoxContainer
var _roll_cards: Array[Dictionary] = []
var _roll_empty_label: Label
var _reroll_btn: Button
var _roll_status_label: Label

var _library_view: VBoxContainer
var _zone_lock_label: Label
var _equipped_summary_label: Label
var _library_scroll: ScrollContainer
var _library_list: VBoxContainer

var _swap_modal: PanelContainer
var _swap_title_label: Label
var _swap_desc_label: Label
var _swap_buttons_box: VBoxContainer
var _swap_keep_btn: Button
var _prompt_bar: HBoxContainer


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_ensure_systems()
	_build_ui_if_needed()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if is_swap_modal_visible():
			keep_current_loadout()
		else:
			close_ui()
		get_viewport().set_input_as_handled()
		return
	if not is_swap_modal_visible():
		if event.is_action_pressed("ui_tab_prev") or event.is_action_pressed("ui_tab_next"):
			_active_tab = "library" if _active_tab == "roll" else "roll"
			_refresh_all()
			get_viewport().set_input_as_handled()


func setup(p_roll_system: AbilityRollSystem = null, p_passive_engine: PassiveAbilityEngine = null) -> void:
	if p_roll_system != null:
		roll_system = p_roll_system
	if p_passive_engine != null:
		passive_engine = p_passive_engine
	_ensure_systems()
	_build_ui_if_needed()


func _ensure_systems() -> void:
	if roll_system == null:
		roll_system = AbilityRollSystem.new()
	if passive_engine == null:
		passive_engine = PassiveAbilityEngine.new()


func is_open() -> bool:
	return visible


func get_active_tab() -> String:
	return _active_tab


func get_current_options() -> Array[Dictionary]:
	return _current_options.duplicate(true)


func is_swap_modal_visible() -> bool:
	return _swap_modal != null and _swap_modal.visible


func open_roll_modal(p_player_id: int = 0, rng_seed: int = -1) -> bool:
	_ensure_systems()
	_build_ui_if_needed()
	_player_id = p_player_id
	var profile: Variant = _get_profile(_player_id)
	if profile == null:
		return false

	_pending_swap_ability_id = ""
	if _swap_modal != null:
		_swap_modal.visible = false

	_current_options = roll_system.open_ability_roll(profile, rng_seed)
	_active_tab = "roll"
	visible = true
	_refresh_all()
	return not _current_options.is_empty()


func open_library_tab(p_player_id: int = 0) -> void:
	_ensure_systems()
	_build_ui_if_needed()
	_player_id = p_player_id
	_active_tab = "library"
	visible = true
	_refresh_all()


func close_ui() -> void:
	visible = false
	if _swap_modal != null:
		_swap_modal.visible = false
	ui_closed.emit(_player_id)


func reroll_current(rng_seed: int = -1) -> bool:
	_ensure_systems()
	var profile: Variant = _get_profile(_player_id)
	if profile == null or _current_options.is_empty():
		return false
	var next_opts: Array[Dictionary] = roll_system.reroll_options(profile, _current_options, rng_seed)
	if next_opts.is_empty():
		_refresh_roll_view(profile)
		return false
	_current_options = next_opts
	_refresh_all()
	return true


func choose_option(index_or_ability_id: Variant) -> Dictionary:
	_ensure_systems()
	var profile: Variant = _get_profile(_player_id)
	if profile == null:
		return { "ok": false, "reason": "no_profile" }

	var target_id: String = ""
	if typeof(index_or_ability_id) == TYPE_INT:
		var idx: int = int(index_or_ability_id)
		if idx < 0 or idx >= _current_options.size():
			return { "ok": false, "reason": "invalid_option_index" }
		target_id = str(_current_options[idx].get("ability_id", ""))
	else:
		target_id = str(index_or_ability_id)

	if target_id.is_empty():
		return { "ok": false, "reason": "empty_ability_id" }

	var result: Dictionary = roll_system.select_roll_option(profile, target_id)
	if not bool(result.get("ok", false)):
		return result

	_current_options.clear()
	ability_chosen.emit(_player_id, target_id, result)

	if bool(result.get("can_swap_in_zone", false)):
		_pending_swap_ability_id = target_id
		_show_swap_modal(profile, target_id)
	else:
		_active_tab = "library"

	_refresh_all()
	return result


func confirm_zone_swap(slot_idx: int) -> bool:
	_ensure_systems()
	var profile: Variant = _get_profile(_player_id)
	if profile == null or _pending_swap_ability_id.is_empty():
		return false
	var swapped: bool = roll_system.equip_ability(profile, _pending_swap_ability_id, slot_idx, true)
	if swapped:
		var chosen_id: String = _pending_swap_ability_id
		_pending_swap_ability_id = ""
		if _swap_modal != null:
			_swap_modal.visible = false
		_active_tab = "library"
		ability_equipped.emit(_player_id, chosen_id, slot_idx)
		_refresh_all()
	return swapped


func keep_current_loadout() -> void:
	_ensure_systems()
	roll_system.clear_pending_new_ability_swap(_player_id)
	_pending_swap_ability_id = ""
	if _swap_modal != null:
		_swap_modal.visible = false
	_active_tab = "library"
	_refresh_all()


func _build_ui_if_needed() -> void:
	if _ui_built:
		return
	_ui_built = true

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	add_child(_backdrop)

	_main_panel = PanelContainer.new()
	_main_panel.name = "AbilityRollPanel"
	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_BORDER_GOLD, COLOR_PANEL_BG, 14.0))
	_main_panel.anchor_left = 0.08
	_main_panel.anchor_right = 0.92
	_main_panel.anchor_top = 0.08
	_main_panel.anchor_bottom = 0.92
	add_child(_main_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(root_vbox)

	# Header bar
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	_title_label = Label.new()
	_title_label.text = "Ability Roll & Tome"
	_title_label.add_theme_font_size_override("font_size", 20)
	_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	title_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "Select an ability or customize your loadout"
	_subtitle_label.add_theme_font_size_override("font_size", 12)
	_subtitle_label.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	title_box.add_child(_subtitle_label)

	_tab_roll_btn = Button.new()
	_tab_roll_btn.text = "Ability Roll"
	_tab_roll_btn.pressed.connect(func() -> void:
		_active_tab = "roll"
		_refresh_all()
	)
	header.add_child(_tab_roll_btn)

	_tab_library_btn = Button.new()
	_tab_library_btn.text = "Library & Loadout"
	_tab_library_btn.pressed.connect(func() -> void:
		_active_tab = "library"
		_refresh_all()
	)
	header.add_child(_tab_library_btn)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.pressed.connect(close_ui)
	header.add_child(_close_btn)

	# Roll View
	_roll_view = VBoxContainer.new()
	_roll_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roll_view.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_roll_view)

	_cards_row = HBoxContainer.new()
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_row.add_theme_constant_override("separation", 12)
	_roll_view.add_child(_cards_row)

	_roll_cards.clear()
	for i: int in range(AbilityRollSystem.OPTIONS_PER_ROLL):
		_roll_cards.append(_create_roll_card(i))

	_roll_empty_label = Label.new()
	_roll_empty_label.text = "No active Ability Roll open. Open a pending Ability Roll or browse your Library."
	_roll_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roll_empty_label.visible = false
	_roll_empty_label.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	_roll_view.add_child(_roll_empty_label)

	var roll_footer: HBoxContainer = HBoxContainer.new()
	roll_footer.add_theme_constant_override("separation", 12)
	_roll_view.add_child(roll_footer)

	_reroll_btn = Button.new()
	_reroll_btn.text = "Reroll (0 Tokens)"
	_reroll_btn.pressed.connect(func() -> void:
		reroll_current()
	)
	roll_footer.add_child(_reroll_btn)

	_roll_status_label = Label.new()
	_roll_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roll_status_label.add_theme_font_size_override("font_size", 12)
	_roll_status_label.add_theme_color_override("font_color", COLOR_CREAM)
	roll_footer.add_child(_roll_status_label)

	# Library View
	_library_view = VBoxContainer.new()
	_library_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_library_view.add_theme_constant_override("separation", 8)
	_library_view.visible = false
	root_vbox.add_child(_library_view)

	_zone_lock_label = Label.new()
	_zone_lock_label.add_theme_font_size_override("font_size", 13)
	_zone_lock_label.add_theme_color_override("font_color", COLOR_GOLD)
	_library_view.add_child(_zone_lock_label)

	_equipped_summary_label = Label.new()
	_equipped_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equipped_summary_label.add_theme_font_size_override("font_size", 12)
	_equipped_summary_label.add_theme_color_override("font_color", COLOR_CREAM)
	_library_view.add_child(_equipped_summary_label)

	_library_scroll = ScrollContainer.new()
	_library_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_library_scroll.follow_focus = true
	_library_view.add_child(_library_scroll)

	_library_list = VBoxContainer.new()
	_library_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_library_list.add_theme_constant_override("separation", 6)
	_library_scroll.add_child(_library_list)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select"},
		{"action": "ui_tabs", "label": "Switch Tab"},
		{"action": "ui_cancel", "label": "Close"},
	])
	root_vbox.add_child(_prompt_bar)

	# One-time New-Ability Swap Modal
	_swap_modal = PanelContainer.new()
	_swap_modal.name = "NewAbilitySwapModal"
	_swap_modal.visible = false
	_swap_modal.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GOLD, Color(0.11, 0.09, 0.07, 0.98), 16.0))
	_swap_modal.anchor_left = 0.24
	_swap_modal.anchor_right = 0.76
	_swap_modal.anchor_top = 0.24
	_swap_modal.anchor_bottom = 0.76
	add_child(_swap_modal)

	var swap_vbox: VBoxContainer = VBoxContainer.new()
	swap_vbox.add_theme_constant_override("separation", 10)
	_swap_modal.add_child(swap_vbox)

	_swap_title_label = Label.new()
	_swap_title_label.text = "New Ability Discovered!"
	_swap_title_label.add_theme_font_size_override("font_size", 18)
	_swap_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	swap_vbox.add_child(_swap_title_label)

	_swap_desc_label = Label.new()
	_swap_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_swap_desc_label.add_theme_color_override("font_color", COLOR_CREAM)
	swap_vbox.add_child(_swap_desc_label)

	_swap_buttons_box = VBoxContainer.new()
	_swap_buttons_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_swap_buttons_box.add_theme_constant_override("separation", 6)
	swap_vbox.add_child(_swap_buttons_box)

	_swap_keep_btn = Button.new()
	_swap_keep_btn.text = "Keep Current Loadout"
	_swap_keep_btn.pressed.connect(keep_current_loadout)
	swap_vbox.add_child(_swap_keep_btn)


func _create_roll_card(index: int) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "RollCard_%d" % index
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_BORDER_MUTED, COLOR_CARD_BG, 12.0))
	_cards_row.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var status_lbl: Label = Label.new()
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(status_lbl)

	var name_lbl: Label = Label.new()
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(name_lbl)

	var badges_lbl: Label = Label.new()
	badges_lbl.add_theme_font_size_override("font_size", 11)
	badges_lbl.add_theme_color_override("font_color", COLOR_MUTED_CREAM)
	vbox.add_child(badges_lbl)

	var compat_lbl: Label = Label.new()
	compat_lbl.add_theme_font_size_override("font_size", 11)
	vbox.add_child(compat_lbl)

	var desc_lbl: Label = Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(desc_lbl)

	var final_lbl: Label = Label.new()
	final_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	final_lbl.add_theme_font_size_override("font_size", 12)
	final_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	vbox.add_child(final_lbl)

	var choose_btn: Button = Button.new()
	choose_btn.text = "Select Ability"
	choose_btn.pressed.connect(func() -> void:
		choose_option(index)
	)
	vbox.add_child(choose_btn)

	return {
		"panel": panel,
		"status_label": status_lbl,
		"name_label": name_lbl,
		"badges_label": badges_lbl,
		"compat_label": compat_lbl,
		"desc_label": desc_lbl,
		"final_label": final_lbl,
		"choose_button": choose_btn,
	}


func _refresh_all() -> void:
	var profile: Variant = _get_profile(_player_id)
	if profile == null:
		return

	var player_name: String = str(profile.get("display_name"))
	var zone_id: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId
	var tokens: int = int(profile.get("reroll_tokens"))
	var pending_rolls: int = _get_pending_roll_count(_player_id)
	_title_label.text = "Abilities — %s" % player_name
	_subtitle_label.text = "%s · Pending Rolls: %d · Reroll Tokens: %d" % [
		Terms.zone_name(zone_id),
		pending_rolls,
		tokens,
	]

	var show_roll: bool = (_active_tab == "roll")
	_roll_view.visible = show_roll
	_library_view.visible = not show_roll
	_tab_roll_btn.disabled = show_roll
	_tab_library_btn.disabled = not show_roll

	_refresh_roll_view(profile)
	_refresh_library_view(profile)
	_apply_controller_focus()


func _apply_controller_focus() -> void:
	if not visible or not is_inside_tree():
		return
	if is_swap_modal_visible():
		ControllerUIHelper.grab_first_focus(_swap_modal)
		return
	ControllerUIHelper.apply_focus_visuals_recursive(_main_panel)
	if _active_tab == "roll":
		for card: Dictionary in _roll_cards:
			var panel: PanelContainer = card["panel"] as PanelContainer
			var btn: Button = card["choose_button"] as Button
			if panel.visible and btn != null and not btn.disabled:
				btn.grab_focus()
				(func() -> void:
					if is_instance_valid(btn) and btn.is_inside_tree() and btn.is_visible_in_tree():
						btn.grab_focus()
				).call_deferred()
				return
		ControllerUIHelper.grab_first_focus(_main_panel)
	else:
		ControllerUIHelper.grab_first_focus(_library_view)
		if _library_list.get_child_count() == 0:
			ControllerUIHelper.grab_first_focus(_main_panel)


func _refresh_roll_view(profile: Variant) -> void:
	var has_options: bool = not _current_options.is_empty()
	_cards_row.visible = has_options
	_roll_empty_label.visible = not has_options

	var weapon_id: String = str(profile.get("weapon_id"))
	var weapon_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(weapon_id)
	var weapon_name: String = weapon_def.display_name if weapon_def != null else weapon_id

	for i: int in range(_roll_cards.size()):
		var card: Dictionary = _roll_cards[i]
		var panel: PanelContainer = card["panel"] as PanelContainer
		if i >= _current_options.size():
			panel.visible = false
			continue
		panel.visible = true
		var opt: Dictionary = _current_options[i]
		var is_upgrade: bool = bool(opt.get("is_upgrade", false))
		var is_final: bool = bool(opt.get("is_final_form", false))
		var is_passive: bool = bool(opt.get("is_passive", false))
		var is_healing: bool = bool(opt.get("is_healing", false))
		var cur_lvl: int = int(opt.get("current_level", 0))
		var next_lvl: int = int(opt.get("next_level", 1))
		var max_lvl: int = int(opt.get("max_level", 4))

		var status_text: String = "NEW DISCOVERY (Lv 1/%d)" % max_lvl
		if is_upgrade:
			status_text = "UPGRADE Lv %d -> %d / %d" % [cur_lvl, next_lvl, max_lvl]
		if is_final:
			status_text += " · ★ FINAL FORM"

		var status_lbl: Label = card["status_label"] as Label
		status_lbl.text = status_text

		var name_lbl: Label = card["name_label"] as Label
		name_lbl.text = str(opt.get("display_name", ""))

		var cat: Terms.CombatCategory = int(opt.get("combat_category", 0)) as Terms.CombatCategory
		var dmg: Terms.DamageType = int(opt.get("damage_type", 0)) as Terms.DamageType
		var type_tag: String = "Passive" if is_passive else "Active"
		var dmg_tag: String = "Healing" if is_healing else Terms.damage_type_name(dmg)
		var badges_lbl: Label = card["badges_label"] as Label
		badges_lbl.text = "[%s] [%s · %s]" % [type_tag, Terms.combat_category_name(cat), dmg_tag]

		var compat: bool = bool(opt.get("is_weapon_compatible", true))
		var compat_lbl: Label = card["compat_label"] as Label
		if is_passive:
			compat_lbl.text = "Always active when equipped (Passive slot)"
			compat_lbl.add_theme_color_override("font_color", COLOR_COMPAT_OK)
		elif compat:
			compat_lbl.text = "Compatible with %s" % weapon_name
			compat_lbl.add_theme_color_override("font_color", COLOR_COMPAT_OK)
		else:
			compat_lbl.text = "Incompatible with %s (requires matching weapon)" % weapon_name
			compat_lbl.add_theme_color_override("font_color", COLOR_COMPAT_WARN)

		var desc_lbl: Label = card["desc_label"] as Label
		desc_lbl.text = str(opt.get("description", ""))

		var final_lbl: Label = card["final_label"] as Label
		if is_final:
			final_lbl.visible = true
			final_lbl.text = "★ Final Form (%s): %s" % [
				str(opt.get("final_form_name", "")),
				str(opt.get("final_form_desc", "")),
			]
		else:
			final_lbl.visible = false

		var accent: Color = opt.get("accent_color", COLOR_BORDER_MUTED) as Color
		panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_GOLD if is_final else accent, COLOR_CARD_BG, 12.0))

	var tokens: int = int(profile.get("reroll_tokens"))
	_reroll_btn.text = "Reroll (%d Tokens)" % tokens
	_reroll_btn.disabled = (not has_options) or tokens <= 0
	_roll_status_label.text = "Choose 1 of 3 abilities." if has_options else "Ready."


func _refresh_library_view(profile: Variant) -> void:
	var in_main_zone: bool = roll_system.can_change_loadout(profile)
	if in_main_zone:
		_zone_lock_label.text = "Main Zone: Freely equip up to 2 Active & 3 Passive Abilities from your Library."
		_zone_lock_label.add_theme_color_override("font_color", COLOR_COMPAT_OK)
	else:
		_zone_lock_label.text = "In Zone: Equipped Abilities are locked (except one-time New-Ability Swaps)."
		_zone_lock_label.add_theme_color_override("font_color", COLOR_COMPAT_WARN)

	var active_ids: Array = profile.get("active_ability_ids") as Array
	var passive_ids: Array = profile.get("passive_ability_ids") as Array
	var active_names: Array[String] = []
	for i: int in range(AbilityRollSystem.MAX_ACTIVE_SLOTS):
		if i < active_ids.size():
			var d: CombatTypes.AbilityDef = CombatTypes.get_ability(str(active_ids[i]))
			active_names.append("[%d] %s" % [i + 1, d.display_name if d != null else str(active_ids[i])])
		else:
			active_names.append("[%d] Empty" % [i + 1])

	var passive_names: Array[String] = []
	for i: int in range(AbilityRollSystem.MAX_PASSIVE_SLOTS):
		if i < passive_ids.size():
			var d: CombatTypes.AbilityDef = CombatTypes.get_ability(str(passive_ids[i]))
			passive_names.append("[%d] %s" % [i + 1, d.display_name if d != null else str(passive_ids[i])])
		else:
			passive_names.append("[%d] Empty" % [i + 1])

	var syn_text: String = "None"
	if active_ids.size() >= 2:
		var syn: CombatTypes.SynergyDef = CombatTypes.find_synergy(str(active_ids[0]), str(active_ids[1]), false)
		if syn != null:
			syn_text = "✦ [%s+%s] %s" % [
				ControllerUIHelper.get_prompt("ability_1"),
				ControllerUIHelper.get_prompt("ability_2"),
				syn.display_name,
			]

	_equipped_summary_label.text = "Active (2): %s\nPassive (3): %s\nSolo Synergy: %s" % [
		", ".join(active_names),
		", ".join(passive_names),
		syn_text,
	]

	for child: Node in _library_list.get_children():
		_library_list.remove_child(child)
		child.queue_free()

	AbilityRollSystem.sync_library_with_equipped(profile)
	var lib: Array = profile.get("ability_library") as Array
	for raw_id: Variant in lib:
		var ab_id: String = str(raw_id)
		var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ab_id)
		if def == null:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_library_list.add_child(row)

		var lvl: int = clampi(int(profile.call("get_ability_level", ab_id)), 1, def.max_level)
		var is_final: bool = lvl >= def.max_level
		var tag: String = "Passive" if def.is_passive else "Active"
		var final_badge: String = " ★ FINAL FORM" if is_final else ""
		var info_lbl: Label = Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.text = "%s (%s · Lv %d/%d%s) — %s" % [
			def.display_name,
			tag,
			lvl,
			def.max_level,
			final_badge,
			def.description,
		]
		info_lbl.add_theme_font_size_override("font_size", 12)
		info_lbl.add_theme_color_override("font_color", COLOR_GOLD if is_final else COLOR_CREAM)
		row.add_child(info_lbl)

		var slot_count: int = AbilityRollSystem.MAX_PASSIVE_SLOTS if def.is_passive else AbilityRollSystem.MAX_ACTIVE_SLOTS
		for slot_idx: int in range(slot_count):
			var btn: Button = Button.new()
			btn.text = "Slot %d" % [slot_idx + 1]
			btn.disabled = not in_main_zone
			ControllerUIHelper.apply_focus_visuals(btn)
			var captured_id: String = ab_id
			var captured_slot: int = slot_idx
			btn.pressed.connect(func() -> void:
				var p: Variant = _get_profile(_player_id)
				if p != null and roll_system.equip_ability(p, captured_id, captured_slot, false):
					ability_equipped.emit(_player_id, captured_id, captured_slot)
					_refresh_all()
			)
			row.add_child(btn)


func _show_swap_modal(profile: Variant, ability_id: String) -> void:
	if _swap_modal == null:
		return
	var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if def == null:
		return
	var kind_label: String = "Passive Ability" if def.is_passive else "Active Ability"
	_swap_title_label.text = "New %s: %s" % [kind_label, def.display_name]
	_swap_desc_label.text = "%s\n\nOne-time New-Ability Swap: equip immediately into an open slot or replace one of your %s slots, or keep your current loadout." % [
		def.description,
		kind_label,
	]

	for child: Node in _swap_buttons_box.get_children():
		_swap_buttons_box.remove_child(child)
		child.queue_free()

	var equipped_list: Array = (profile.get("passive_ability_ids") as Array) if def.is_passive else (profile.get("active_ability_ids") as Array)
	var max_slots: int = AbilityRollSystem.MAX_PASSIVE_SLOTS if def.is_passive else AbilityRollSystem.MAX_ACTIVE_SLOTS
	for slot_idx: int in range(max_slots):
		var btn: Button = Button.new()
		if slot_idx < equipped_list.size():
			var existing_def: CombatTypes.AbilityDef = CombatTypes.get_ability(str(equipped_list[slot_idx]))
			var existing_name: String = existing_def.display_name if existing_def != null else str(equipped_list[slot_idx])
			btn.text = "Replace Slot %d (%s)" % [slot_idx + 1, existing_name]
		else:
			btn.text = "Equip into Open Slot %d" % [slot_idx + 1]
		var captured_slot: int = slot_idx
		btn.pressed.connect(func() -> void:
			confirm_zone_swap(captured_slot)
		)
		_swap_buttons_box.add_child(btn)

	_swap_modal.visible = true
	if is_inside_tree():
		ControllerUIHelper.grab_first_focus(_swap_modal)


func _make_panel_style(border_color: Color, bg_color: Color, margin: float = 10.0) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style


func _get_autoload(autoload_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(autoload_name)
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null(autoload_name)
	return null


func _get_profile(p_player_id: int) -> Variant:
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return null
	return coop.call("get_player", p_player_id)


func _get_pending_roll_count(p_player_id: int) -> int:
	var ws: Node = _get_autoload("WorldState")
	if ws == null or not ws.has_method("get_pending_ability_roll_count"):
		return 0
	return int(ws.call("get_pending_ability_roll_count", p_player_id))
