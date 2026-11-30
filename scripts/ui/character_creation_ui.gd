class_name CharacterCreationUI
extends CanvasLayer
## Cozy medieval-fantasy Character Creation (1-4 Local Couch Play),
## Main-Zone Stat Redistribution, and Free Species-Changing Shop overlay.

signal creation_completed(profiles: Array)
signal creation_completed_with_options(profiles: Array, skip_introduction: bool)
signal stat_redistribution_applied(player_id: int)
signal species_changed(player_id: int, new_species: Terms.SpeciesId)
signal ui_closed()

enum Mode {
	NONE,
	CREATION,
	STAT_REDISTRIBUTION,
	SPECIES_SHOP,
}

const COLOR_BACKDROP: Color = Color(0.08, 0.06, 0.05, 0.86)
const COLOR_PANEL_BG: Color = Color(0.16, 0.12, 0.09, 0.96)
const COLOR_CARD_BG: Color = Color(0.21, 0.16, 0.12, 0.94)
const COLOR_BORDER: Color = Color(0.84, 0.68, 0.34, 0.88)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.76, 0.70, 0.60)
const COLOR_GOLD: Color = Color(0.95, 0.78, 0.32)
const COLOR_READY: Color = Color(0.36, 0.82, 0.44)
const COLOR_WARN: Color = Color(0.96, 0.46, 0.32)
const COLOR_DISABLED_TINT: Color = Color(0.55, 0.55, 0.55, 0.68)

var _mode: Mode = Mode.NONE
var _player_count: int = 1
var _target_character_slot: int = -1
var _single_slot_mode: bool = false
var _drafts: Array[CharacterProgression.CreationDraft] = []

var _slot_widgets: Array[Dictionary] = []

var _active_player_id: int = 0
var _redist_working_attrs: Dictionary = {}
var _redist_total_points: int = 10
var _redist_remaining_label: Label
var _redist_attr_labels: Dictionary = {}
var _redist_status_label: Label

var _shop_selected_species: Terms.SpeciesId = Terms.SpeciesId.FOX
var _shop_species_buttons: Dictionary = {}
var _shop_status_label: Label

var _root: Control
var _main_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _count_buttons: Array[Button] = []
var _body_container: Control
var _start_button: Button
var _close_button: Button
var _skip_intro_check: CheckButton
var _prompt_bar: HBoxContainer


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_shell()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if _mode == Mode.STAT_REDISTRIBUTION or _mode == Mode.SPECIES_SHOP or (_mode == Mode.CREATION and _close_button != null and _close_button.visible):
			ControllerUIHelper.play_ui_sfx("ui_cancel")
			close_ui()
			get_viewport().set_input_as_handled()
			return
	if _mode == Mode.CREATION and not _slot_widgets.is_empty():
		if event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev"):
			if _start_button != null and not _start_button.disabled:
				_start_button.grab_focus()
				get_viewport().set_input_as_handled()


func _get_autoload(autoload_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(autoload_name)
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null(autoload_name)
	return null


func _build_shell() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "CharacterCreationRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = COLOR_BACKDROP
	_root.add_child(backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_root.add_child(margin)

	_main_panel = PanelContainer.new()
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL_BG, COLOR_BORDER, 10, 2, 14))
	margin.add_child(_main_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(vbox)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_col)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	title_col.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", COLOR_MUTED)
	title_col.add_child(_subtitle_label)

	_count_buttons.clear()
	for count: int in range(1, 5):
		var c_btn: Button = _make_button("%dP" % count, func() -> void:
			open_creation(count)
		)
		c_btn.custom_minimum_size = Vector2(44, 32)
		header.add_child(c_btn)
		_count_buttons.append(c_btn)

	_skip_intro_check = CheckButton.new()
	_skip_intro_check.name = "SkipIntroductionCheck"
	_skip_intro_check.text = "Skip introduction"
	_skip_intro_check.button_pressed = false
	header.add_child(_skip_intro_check)

	_start_button = _make_button("Start Adventure", func() -> void:
		confirm_all()
	)
	_start_button.custom_minimum_size = Vector2(160, 36)
	header.add_child(_start_button)

	_close_button = _make_button("Close", func() -> void:
		close_ui()
	)
	_close_button.custom_minimum_size = Vector2(90, 36)
	header.add_child(_close_button)

	_body_container = VBoxContainer.new()
	_body_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_body_container)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select"},
		{"action": "ui_cancel", "label": "Close / Back"},
	])
	vbox.add_child(_prompt_bar)


func _clear_body() -> void:
	if _body_container == null:
		return
	for child: Node in _body_container.get_children():
		child.queue_free()
	_slot_widgets.clear()
	_redist_attr_labels.clear()
	_shop_species_buttons.clear()


func open_creation(player_count: int = 1, allow_cancel: bool = false) -> void:
	_single_slot_mode = false
	_target_character_slot = -1
	_open_creation_internal(player_count, allow_cancel, true)


func open_single_player_creation(slot_idx: int, allow_cancel: bool = true) -> void:
	_single_slot_mode = true
	_target_character_slot = clampi(slot_idx, 0, SaveManager.MAX_CHARACTER_SLOTS - 1)
	_open_creation_internal(1, allow_cancel, false)


func _open_creation_internal(player_count: int, allow_cancel: bool, show_count_buttons: bool) -> void:
	_build_shell()
	_mode = Mode.CREATION
	var coop: Node = _get_autoload("CoopSession")
	var max_p: int = int(coop.get("max_players")) if coop != null else CharacterProgression.MAX_PARTY_PLAYERS
	_player_count = clampi(player_count, 1, max_p)
	_drafts.clear()
	for slot: int in range(_player_count):
		var draft: CharacterProgression.CreationDraft = CharacterProgression.CreationDraft.new(slot)
		draft.apply_suggested_defaults(slot)
		_drafts.append(draft)

	_title_label.text = "Character Creation" if not _single_slot_mode else "New Character (Slot %d)" % (_target_character_slot + 1)
	_subtitle_label.text = "Choose your species (cosmetic), weapon, Active & Passive Abilities, and allocate 10 Stat Points."
	for btn: Button in _count_buttons:
		btn.visible = show_count_buttons
	if _skip_intro_check != null:
		_skip_intro_check.visible = true
		# Switched ON by default for every character after the Player's first; OFF for the Player's first
		var has_first: bool = bool(coop.get("has_created_first_character")) if coop != null else false
		_skip_intro_check.button_pressed = has_first
	_start_button.visible = true
	_close_button.visible = allow_cancel

	_build_creation_columns()
	refresh_creation_ui()
	visible = true
	ControllerUIHelper.wire_scroll_containers_follow_focus(_body_container)
	ControllerUIHelper.apply_focus_visuals_recursive(_main_panel)
	ControllerUIHelper.grab_first_focus(_body_container)
	ControllerUIHelper.animate_modal_open(_main_panel)


func is_skip_introduction_checked() -> bool:
	return _skip_intro_check != null and _skip_intro_check.button_pressed


func set_skip_introduction(skip_val: bool) -> void:
	_build_shell()
	if _skip_intro_check != null:
		_skip_intro_check.button_pressed = skip_val


func get_skip_introduction_check() -> CheckButton:
	return _skip_intro_check


func _build_creation_columns() -> void:
	_clear_body()

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 10)
	_body_container.add_child(columns)

	var species_pool: Array[Terms.SpeciesId] = CharacterProgression.get_initial_species()
	var starter_weapons: Array[CombatTypes.WeaponDef] = CharacterProgression.get_starter_weapons()
	var active_pool: Array[CombatTypes.AbilityDef] = CharacterProgression.get_all_active_abilities()
	var passive_pool: Array[CombatTypes.AbilityDef] = CharacterProgression.get_all_passive_abilities()

	for slot: int in range(_player_count):
		var col_panel: PanelContainer = PanelContainer.new()
		col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col_panel.add_theme_stylebox_override("panel", _make_box(COLOR_CARD_BG, COLOR_BORDER, 8, 1, 10))
		columns.add_child(col_panel)

		var col_vbox: VBoxContainer = VBoxContainer.new()
		col_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col_vbox.add_theme_constant_override("separation", 6)
		col_panel.add_child(col_vbox)

		var p_head: HBoxContainer = HBoxContainer.new()
		col_vbox.add_child(p_head)
		var p_lbl: Label = Label.new()
		p_lbl.text = "Player %d" % (slot + 1)
		p_lbl.add_theme_font_size_override("font_size", 16)
		p_lbl.add_theme_color_override("font_color", COLOR_GOLD)
		p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_head.add_child(p_lbl)

		var ready_badge: Label = Label.new()
		ready_badge.text = "Editing"
		ready_badge.add_theme_font_size_override("font_size", 12)
		p_head.add_child(ready_badge)

		var name_edit: LineEdit = LineEdit.new()
		name_edit.text = _drafts[slot].display_name
		name_edit.placeholder_text = "Adventurer Name"
		name_edit.text_changed.connect(func(new_text: String) -> void:
			_drafts[slot].set_display_name(new_text)
		)
		col_vbox.add_child(name_edit)

		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col_vbox.add_child(scroll)

		var inner: VBoxContainer = VBoxContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_theme_constant_override("separation", 6)
		scroll.add_child(inner)

		inner.add_child(_make_section_label("Species (Cosmetic Only)"))
		var sp_flow: HFlowContainer = HFlowContainer.new()
		sp_flow.add_theme_constant_override("h_separation", 4)
		sp_flow.add_theme_constant_override("v_separation", 4)
		inner.add_child(sp_flow)
		var sp_buttons: Dictionary = {}
		for sp: Terms.SpeciesId in species_pool:
			var sp_btn: Button = _make_button(Terms.species_name(sp), func() -> void:
				_drafts[slot].set_species(sp)
				_refresh_column(slot)
			)
			sp_flow.add_child(sp_btn)
			sp_buttons[int(sp)] = sp_btn

		inner.add_child(_make_section_label("Starting Weapon"))
		var wp_flow: HFlowContainer = HFlowContainer.new()
		wp_flow.add_theme_constant_override("h_separation", 4)
		wp_flow.add_theme_constant_override("v_separation", 4)
		inner.add_child(wp_flow)
		var wp_buttons: Dictionary = {}
		for w_def: CombatTypes.WeaponDef in starter_weapons:
			var cat_label: String = Terms.combat_category_name(w_def.combat_category)
			var w_btn: Button = _make_button("%s (%s)" % [w_def.display_name, cat_label], func() -> void:
				_drafts[slot].set_weapon(w_def.id)
				_refresh_column(slot)
			)
			wp_flow.add_child(w_btn)
			wp_buttons[w_def.id] = w_btn

		inner.add_child(_make_section_label("Active Ability (1 of 10)"))
		var act_flow: HFlowContainer = HFlowContainer.new()
		act_flow.add_theme_constant_override("h_separation", 4)
		act_flow.add_theme_constant_override("v_separation", 4)
		inner.add_child(act_flow)
		var ability_buttons: Dictionary = {}
		for ab: CombatTypes.AbilityDef in active_pool:
			var ab_btn: Button = _make_button(ab.display_name, func() -> void:
				_drafts[slot].set_active_ability(ab.id)
				_refresh_column(slot)
			)
			act_flow.add_child(ab_btn)
			ability_buttons[ab.id] = ab_btn

		inner.add_child(_make_section_label("Passive Ability (1 of 10)"))
		var pas_flow: HFlowContainer = HFlowContainer.new()
		pas_flow.add_theme_constant_override("h_separation", 4)
		pas_flow.add_theme_constant_override("v_separation", 4)
		inner.add_child(pas_flow)
		for pab: CombatTypes.AbilityDef in passive_pool:
			var pab_btn: Button = _make_button(pab.display_name, func() -> void:
				_drafts[slot].set_passive_ability(pab.id)
				_refresh_column(slot)
			)
			pas_flow.add_child(pab_btn)
			ability_buttons[pab.id] = pab_btn

		var stat_header: HBoxContainer = HBoxContainer.new()
		inner.add_child(stat_header)
		var remaining_lbl: Label = _make_section_label("Stat Points: 10 / 10")
		remaining_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_header.add_child(remaining_lbl)
		var reset_btn: Button = _make_button("Reset", func() -> void:
			_drafts[slot].reset_attributes()
			_refresh_column(slot)
		)
		stat_header.add_child(reset_btn)

		var attr_labels: Dictionary = {}
		var attr_minus_btns: Dictionary = {}
		var attr_plus_btns: Dictionary = {}
		for attr_key: String in Terms.ATTRIBUTE_KEYS:
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			inner.add_child(row)

			var a_name: Label = Label.new()
			a_name.text = Terms.attribute_display_name(attr_key)
			a_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a_name.add_theme_font_size_override("font_size", 12)
			a_name.add_theme_color_override("font_color", COLOR_CREAM)
			row.add_child(a_name)

			var minus_btn: Button = _make_button("-", func() -> void:
				_drafts[slot].adjust_attribute(attr_key, -1)
				_refresh_column(slot)
			)
			minus_btn.custom_minimum_size = Vector2(26, 24)
			row.add_child(minus_btn)
			attr_minus_btns[attr_key] = minus_btn

			var val_lbl: Label = Label.new()
			val_lbl.custom_minimum_size = Vector2(26, 0)
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val_lbl.add_theme_font_size_override("font_size", 12)
			val_lbl.add_theme_color_override("font_color", COLOR_GOLD)
			row.add_child(val_lbl)
			attr_labels[attr_key] = val_lbl

			var plus_btn: Button = _make_button("+", func() -> void:
				_drafts[slot].adjust_attribute(attr_key, 1)
				_refresh_column(slot)
			)
			plus_btn.custom_minimum_size = Vector2(26, 24)
			row.add_child(plus_btn)
			attr_plus_btns[attr_key] = plus_btn

		var warn_lbl: Label = Label.new()
		warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warn_lbl.add_theme_font_size_override("font_size", 11)
		warn_lbl.add_theme_color_override("font_color", COLOR_WARN)
		col_vbox.add_child(warn_lbl)

		var ready_btn: Button = _make_button("Ready", func() -> void:
			var d: CharacterProgression.CreationDraft = _drafts[slot]
			d.set_ready(not d.is_ready)
			_refresh_column(slot)
			_refresh_header_buttons()
			if _start_button != null and not _start_button.disabled and is_inside_tree():
				_start_button.grab_focus()
		)
		ready_btn.custom_minimum_size = Vector2(0, 34)
		col_vbox.add_child(ready_btn)

		_slot_widgets.append({
			"ready_badge": ready_badge,
			"name_edit": name_edit,
			"species_buttons": sp_buttons,
			"weapon_buttons": wp_buttons,
			"ability_buttons": ability_buttons,
			"remaining_label": remaining_lbl,
			"reset_btn": reset_btn,
			"attr_labels": attr_labels,
			"attr_minus": attr_minus_btns,
			"attr_plus": attr_plus_btns,
			"warning_label": warn_lbl,
			"ready_button": ready_btn,
		})

	if not _slot_widgets.is_empty():
		var first_sp: Dictionary = _slot_widgets[0].get("species_buttons", {}) as Dictionary
		if not first_sp.is_empty():
			var first_btn: Button = first_sp.values()[0] as Button
			if first_btn != null and is_inside_tree():
				first_btn.grab_focus()


func refresh_creation_ui() -> void:
	if _mode != Mode.CREATION:
		return
	for slot: int in range(_drafts.size()):
		_refresh_column(slot)
	_refresh_header_buttons()


func _refresh_column(slot: int) -> void:
	if slot < 0 or slot >= _drafts.size() or slot >= _slot_widgets.size():
		return
	var draft: CharacterProgression.CreationDraft = _drafts[slot]
	var w: Dictionary = _slot_widgets[slot]
	var locked: bool = draft.is_ready

	var ready_badge: Label = w["ready_badge"] as Label
	ready_badge.text = "READY" if locked else "Editing"
	ready_badge.add_theme_color_override("font_color", COLOR_READY if locked else COLOR_MUTED)

	var name_edit: LineEdit = w["name_edit"] as LineEdit
	name_edit.editable = not locked
	if name_edit.text != draft.display_name:
		name_edit.text = draft.display_name

	var sp_buttons: Dictionary = w["species_buttons"] as Dictionary
	for sp_key: Variant in sp_buttons.keys():
		var btn: Button = sp_buttons[sp_key] as Button
		var selected: bool = (int(sp_key) == int(draft.species))
		btn.disabled = locked
		btn.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
		btn.modulate = Color(1.15, 1.05, 0.8) if selected else Color.WHITE
		btn.text = ("* " + Terms.species_name(int(sp_key) as Terms.SpeciesId)) if selected else Terms.species_name(int(sp_key) as Terms.SpeciesId)

	var wp_buttons: Dictionary = w["weapon_buttons"] as Dictionary
	for w_id: Variant in wp_buttons.keys():
		var btn: Button = wp_buttons[w_id] as Button
		var w_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(str(w_id))
		var base_txt: String = "%s (%s)" % [w_def.display_name, Terms.combat_category_name(w_def.combat_category)] if w_def != null else str(w_id)
		var selected: bool = (str(w_id) == draft.weapon_id)
		btn.disabled = locked
		btn.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
		btn.modulate = Color(1.15, 1.05, 0.8) if selected else Color.WHITE
		btn.text = ("* " + base_txt) if selected else base_txt

	var ability_buttons: Dictionary = w["ability_buttons"] as Dictionary
	for ab_id: Variant in ability_buttons.keys():
		var btn: Button = ability_buttons[ab_id] as Button
		var ab_def: CombatTypes.AbilityDef = CombatTypes.get_ability(str(ab_id))
		var compatible: bool = CharacterProgression.is_ability_selectable(draft.weapon_id, str(ab_id))
		var selected: bool = (str(ab_id) == draft.active_ability_id) or (str(ab_id) == draft.passive_ability_id)
		btn.disabled = locked or (not compatible)
		btn.focus_mode = Control.FOCUS_NONE if btn.disabled else Control.FOCUS_ALL
		if not compatible:
			btn.modulate = COLOR_DISABLED_TINT
			btn.text = "%s (Incompatible)" % (ab_def.display_name if ab_def != null else str(ab_id))
		elif selected:
			btn.modulate = Color(1.15, 1.05, 0.8)
			btn.text = "* " + (ab_def.display_name if ab_def != null else str(ab_id))
		else:
			btn.modulate = Color.WHITE
			btn.text = ab_def.display_name if ab_def != null else str(ab_id)

	var remaining: int = draft.get_remaining_stat_points()
	var rem_lbl: Label = w["remaining_label"] as Label
	rem_lbl.text = "Stat Points: %d / %d" % [remaining, CharacterProgression.STARTING_STAT_POINTS]
	(w["reset_btn"] as Button).disabled = locked

	var attr_labels: Dictionary = w["attr_labels"] as Dictionary
	var attr_minus: Dictionary = w["attr_minus"] as Dictionary
	var attr_plus: Dictionary = w["attr_plus"] as Dictionary
	for attr_key: String in Terms.ATTRIBUTE_KEYS:
		var val: int = int(draft.attributes.get(attr_key, 0))
		(attr_labels[attr_key] as Label).text = str(val)
		(attr_minus[attr_key] as Button).disabled = locked or (val <= 0)
		(attr_plus[attr_key] as Button).disabled = locked or (remaining <= 0)

	var warn_lbl: Label = w["warning_label"] as Label
	warn_lbl.text = draft.last_warning

	var ready_btn: Button = w["ready_button"] as Button
	ready_btn.text = "Ready ✓ (Click to Edit)" if locked else "Ready"
	ready_btn.modulate = COLOR_READY if locked else Color.WHITE


func _refresh_header_buttons() -> void:
	for idx: int in range(_count_buttons.size()):
		var active: bool = (_player_count == idx + 1)
		_count_buttons[idx].modulate = COLOR_GOLD if active else Color.WHITE
	if _start_button != null:
		var all_ok: bool = not _drafts.is_empty()
		for d: CharacterProgression.CreationDraft in _drafts:
			if not d.is_ready:
				all_ok = false
				break
		_start_button.disabled = not all_ok


func get_player_count() -> int:
	return _player_count


func get_draft(slot: int) -> CharacterProgression.CreationDraft:
	if slot < 0 or slot >= _drafts.size():
		return null
	return _drafts[slot]


func get_species_button(slot: int, species_id: Terms.SpeciesId) -> Button:
	if slot < 0 or slot >= _slot_widgets.size():
		return null
	var sp_map: Dictionary = _slot_widgets[slot].get("species_buttons", {}) as Dictionary
	return sp_map.get(int(species_id), null) as Button


func get_weapon_button(slot: int, weapon_id: String) -> Button:
	if slot < 0 or slot >= _slot_widgets.size():
		return null
	var wp_map: Dictionary = _slot_widgets[slot].get("weapon_buttons", {}) as Dictionary
	return wp_map.get(weapon_id, null) as Button


func get_ability_button(slot: int, ability_id: String) -> Button:
	if slot < 0 or slot >= _slot_widgets.size():
		return null
	var ab_map: Dictionary = _slot_widgets[slot].get("ability_buttons", {}) as Dictionary
	return ab_map.get(ability_id, null) as Button


func get_ready_button(slot: int) -> Button:
	if slot < 0 or slot >= _slot_widgets.size():
		return null
	return _slot_widgets[slot].get("ready_button", null) as Button


func get_start_button() -> Button:
	return _start_button


func confirm_all() -> bool:
	if _mode != Mode.CREATION or _drafts.is_empty():
		return false

	for slot: int in range(_drafts.size()):
		var draft: CharacterProgression.CreationDraft = _drafts[slot]
		if not draft.is_ready:
			if not draft.set_ready(true):
				_refresh_column(slot)
				_refresh_header_buttons()
				return false
		elif not draft.can_ready():
			return false

	var skip_intro: bool = is_skip_introduction_checked()
	var created: Array = []
	for i: int in range(_drafts.size()):
		var draft: CharacterProgression.CreationDraft = _drafts[i]
		var profile: RefCounted = CharacterProgression.apply_draft_to_profile(draft)
		if profile == null:
			return false
		if _single_slot_mode and i == 0 and _target_character_slot >= 0:
			profile.set("character_slot", _target_character_slot)
			profile.set("is_guest", false)
			profile.set("guest_slot", -1)
		created.append(profile)

	var coop: Node = _get_autoload("CoopSession")
	if coop != null:
		var players_arr: Variant = coop.get("players")
		if players_arr is Array:
			(players_arr as Array).clear()
			for profile: Variant in created:
				(players_arr as Array).append(profile)
		coop.call("revive_all_players")
		if not created.is_empty() and created[0] is RefCounted:
			var p0_c: RefCounted = created[0] as RefCounted
			if not bool(p0_c.get("is_guest")):
				coop.set("last_played_slot", int(p0_c.get("character_slot")))
				coop.set("has_created_first_character", true)

	var event_bus: Node = _get_autoload("EventBus")
	if event_bus != null:
		for profile_val: Variant in created:
			var p_ref: RefCounted = profile_val as RefCounted
			if p_ref != null:
				event_bus.emit_signal("character_creation_completed", int(p_ref.get("player_id")), int(p_ref.get("character_slot")))

	creation_completed_with_options.emit(created, skip_intro)
	creation_completed.emit(created)
	close_ui()
	return true


func open_stat_redistribution(player_id: int) -> bool:
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if not CharacterProgression.can_redistribute_stats(profile):
		return false

	_build_shell()
	_mode = Mode.STAT_REDISTRIBUTION
	_active_player_id = player_id
	_redist_total_points = CharacterProgression.get_total_earned_stat_points(profile)
	_redist_working_attrs = CharacterProgression.create_default_attributes()
	for key: String in Terms.ATTRIBUTE_KEYS:
		_redist_working_attrs[key] = maxi(0, int((profile.attributes as Dictionary).get(key, 0)))

	_title_label.text = "Stat Redistribution — %s" % str(profile.display_name)
	_subtitle_label.text = "Main Zone Training: freely redistribute your %d Stat Points across all 15 Attributes." % _redist_total_points
	for btn: Button in _count_buttons:
		btn.visible = false
	if _skip_intro_check != null:
		_skip_intro_check.visible = false
	_start_button.visible = false
	_close_button.visible = true

	_clear_body()
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_box(COLOR_CARD_BG, COLOR_BORDER, 8, 1, 14))
	_body_container.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_row)
	_redist_remaining_label = _make_section_label("")
	_redist_remaining_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_redist_remaining_label)

	var reset_btn: Button = _make_button("Reset All", func() -> void:
		for key: String in Terms.ATTRIBUTE_KEYS:
			_redist_working_attrs[key] = 0
		_refresh_redistribution_ui()
	)
	top_row.add_child(reset_btn)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)

	for attr_key: String in Terms.ATTRIBUTE_KEYS:
		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		grid.add_child(row)

		var lbl: Label = Label.new()
		lbl.text = Terms.attribute_display_name(attr_key)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_color_override("font_color", COLOR_CREAM)
		row.add_child(lbl)

		var minus_btn: Button = _make_button("-", func() -> void:
			var cur: int = int(_redist_working_attrs.get(attr_key, 0))
			if cur > 0:
				_redist_working_attrs[attr_key] = cur - 1
				_refresh_redistribution_ui()
		)
		minus_btn.custom_minimum_size = Vector2(28, 26)
		row.add_child(minus_btn)

		var val_lbl: Label = Label.new()
		val_lbl.custom_minimum_size = Vector2(28, 0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val_lbl.add_theme_color_override("font_color", COLOR_GOLD)
		row.add_child(val_lbl)
		_redist_attr_labels[attr_key] = val_lbl

		var plus_btn: Button = _make_button("+", func() -> void:
			if _get_redist_remaining() > 0:
				_redist_working_attrs[attr_key] = int(_redist_working_attrs.get(attr_key, 0)) + 1
				_refresh_redistribution_ui()
		)
		plus_btn.custom_minimum_size = Vector2(28, 26)
		row.add_child(plus_btn)

	_redist_status_label = Label.new()
	_redist_status_label.add_theme_color_override("font_color", COLOR_WARN)
	vbox.add_child(_redist_status_label)

	var apply_btn: Button = _make_button("Apply Attributes", func() -> void:
		apply_stat_redistribution()
	)
	apply_btn.custom_minimum_size = Vector2(180, 36)
	vbox.add_child(apply_btn)

	_refresh_redistribution_ui()
	visible = true
	ControllerUIHelper.wire_scroll_containers_follow_focus(_body_container)
	ControllerUIHelper.grab_first_focus(_body_container)
	ControllerUIHelper.animate_modal_open(_main_panel)
	return true


func _get_redist_remaining() -> int:
	var used: int = 0
	for key: String in Terms.ATTRIBUTE_KEYS:
		used += maxi(0, int(_redist_working_attrs.get(key, 0)))
	return _redist_total_points - used


func _refresh_redistribution_ui() -> void:
	if _redist_remaining_label != null:
		_redist_remaining_label.text = "Available Stat Points: %d / %d" % [_get_redist_remaining(), _redist_total_points]
	for key: String in Terms.ATTRIBUTE_KEYS:
		if _redist_attr_labels.has(key):
			(_redist_attr_labels[key] as Label).text = str(int(_redist_working_attrs.get(key, 0)))


func apply_stat_redistribution() -> bool:
	if _mode != Mode.STAT_REDISTRIBUTION:
		return false
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", _active_player_id) if coop != null else null
	if not CharacterProgression.redistribute_stats(profile, _redist_working_attrs):
		if _redist_status_label != null:
			_redist_status_label.text = "Stat redistribution is only allowed in the Main Zone."
		return false
	stat_redistribution_applied.emit(_active_player_id)
	close_ui()
	return true


func open_species_shop(player_id: int) -> bool:
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", player_id) if coop != null else null
	if profile == null or int(profile.current_zone) != int(Terms.ZoneId.MAIN_ZONE):
		return false

	_build_shell()
	_mode = Mode.SPECIES_SHOP
	_active_player_id = player_id
	_shop_selected_species = int(profile.species) as Terms.SpeciesId

	_title_label.text = "Species-Changing Shop — %s" % str(profile.display_name)
	_subtitle_label.text = "Main Zone Tailor (Free): change to any unlocked animal species without affecting stats, gear, or abilities."
	for btn: Button in _count_buttons:
		btn.visible = false
	if _skip_intro_check != null:
		_skip_intro_check.visible = false
	_start_button.visible = false
	_close_button.visible = true

	_clear_body()
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_box(COLOR_CARD_BG, COLOR_BORDER, 8, 1, 14))
	_body_container.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	vbox.add_child(flow)

	var available_species: Array[Terms.SpeciesId] = CharacterProgression.get_initial_species()
	if coop != null and coop.has_method("get_unlocked_species_for_profile"):
		available_species = coop.call("get_unlocked_species_for_profile", profile) as Array[Terms.SpeciesId]
	for sp: Terms.SpeciesId in available_species:
		var sp_btn: Button = _make_button(Terms.species_name(sp), func() -> void:
			_shop_selected_species = sp
			_refresh_species_shop_ui()
		)
		sp_btn.custom_minimum_size = Vector2(120, 40)
		flow.add_child(sp_btn)
		_shop_species_buttons[int(sp)] = sp_btn

	_shop_status_label = Label.new()
	_shop_status_label.add_theme_color_override("font_color", COLOR_CREAM)
	vbox.add_child(_shop_status_label)

	var confirm_btn: Button = _make_button("Confirm Free Species Change", func() -> void:
		confirm_species_shop(_shop_selected_species)
	)
	confirm_btn.custom_minimum_size = Vector2(220, 38)
	vbox.add_child(confirm_btn)

	_refresh_species_shop_ui()
	visible = true
	ControllerUIHelper.wire_scroll_containers_follow_focus(_body_container)
	ControllerUIHelper.grab_first_focus(_body_container)
	ControllerUIHelper.animate_modal_open(_main_panel)
	return true


func _refresh_species_shop_ui() -> void:
	for sp_key: Variant in _shop_species_buttons.keys():
		var btn: Button = _shop_species_buttons[sp_key] as Button
		var sp: Terms.SpeciesId = int(sp_key) as Terms.SpeciesId
		var selected: bool = (sp == _shop_selected_species)
		btn.modulate = COLOR_GOLD if selected else Color.WHITE
		btn.text = ("* " + Terms.species_name(sp)) if selected else Terms.species_name(sp)
	if _shop_status_label != null:
		_shop_status_label.text = "Selected: %s (Cosmetic only — 0 Gold)" % Terms.species_name(_shop_selected_species)


func confirm_species_shop(new_species: Terms.SpeciesId) -> bool:
	if _mode != Mode.SPECIES_SHOP:
		return false
	var coop: Node = _get_autoload("CoopSession")
	var profile: Variant = coop.call("get_player", _active_player_id) if coop != null else null
	if not CharacterProgression.change_species(profile, new_species):
		if _shop_status_label != null:
			_shop_status_label.text = "Species change requires an unlocked species in the Main Zone."
		return false
	species_changed.emit(_active_player_id, new_species)
	close_ui()
	return true


func close_ui() -> void:
	_mode = Mode.NONE
	visible = false
	ui_closed.emit()


func _make_section_label(text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", COLOR_GOLD)
	return lbl


func _make_button(text: String, on_pressed: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", COLOR_CREAM)
	btn.add_theme_stylebox_override("normal", _make_box(Color(0.26, 0.20, 0.14, 0.96), COLOR_BORDER, 5, 1, 6))
	btn.add_theme_stylebox_override("hover", _make_box(Color(0.34, 0.26, 0.18, 0.98), COLOR_GOLD, 5, 1, 6))
	btn.add_theme_stylebox_override("pressed", _make_box(Color(0.20, 0.15, 0.10, 0.98), COLOR_GOLD, 5, 2, 6))
	btn.add_theme_stylebox_override("disabled", _make_box(Color(0.16, 0.14, 0.13, 0.75), Color(0.45, 0.42, 0.38, 0.5), 5, 1, 6))
	btn.add_theme_stylebox_override("focus", ControllerUIHelper.make_focus_stylebox(5))
	btn.pressed.connect(on_pressed)
	return btn


func _make_box(
	bg_color: Color,
	border_color: Color,
	corner_radius: int,
	border_width: int,
	padding: int
) -> StyleBoxFlat:
	return ControllerUIHelper.make_panel_style(border_color, bg_color, maxi(8, corner_radius), float(padding), float(padding), border_width)
