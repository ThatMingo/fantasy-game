class_name TitleScreenUI
extends CanvasLayer
## Functional, plain Title Screen opened on launch matching design/multiplayer.md:
## Continue (last played character), Characters (5 Player slots / Create New /
## Delete), Join Online (placeholder), Settings, and Quit.

signal continue_requested(slot: int)
signal play_character_requested(slot: int)
signal create_character_requested(slot: int)
signal delete_character_requested(slot: int)
signal settings_requested()
signal quit_requested()

enum View {
	MAIN,
	CHARACTERS,
	JOIN_ONLINE,
}

var _save_manager: SaveManager = null
var _current_view: View = View.MAIN
var _last_played_slot: int = -1
var _pending_delete_slot: int = -1

var _root: Control
var _main_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _body_container: VBoxContainer
var _prompt_bar: HBoxContainer

var _continue_btn: Button
var _characters_btn: Button
var _join_online_btn: Button
var _settings_btn: Button
var _quit_btn: Button

var _confirm_overlay: ColorRect
var _confirm_msg_lbl: Label
var _confirm_yes_btn: Button
var _confirm_no_btn: Button


func _init() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_build_shell()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Do not intercept input while SettingsUI or CharacterCreationUI is open above us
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
			return
	if event.is_action_pressed("ui_cancel"):
		if _confirm_overlay != null and _confirm_overlay.visible:
			_cancel_delete()
			get_viewport().set_input_as_handled()
			return
		if _current_view != View.MAIN:
			ControllerUIHelper.play_ui_sfx("ui_cancel")
			show_main_view()
			get_viewport().set_input_as_handled()
			return


func _build_shell() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "TitleScreenRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "TitleBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.06, 0.06, 0.08, 0.78)
	_root.add_child(backdrop)

	_main_panel = PanelContainer.new()
	_main_panel.name = "TitleMainPanel"
	_main_panel.anchor_left = 0.5
	_main_panel.anchor_right = 0.5
	_main_panel.anchor_top = 0.5
	_main_panel.anchor_bottom = 0.5
	_main_panel.offset_left = -280.0
	_main_panel.offset_right = 280.0
	_main_panel.offset_top = -230.0
	_main_panel.offset_bottom = 230.0
	_root.add_child(_main_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	_main_panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.name = "TitleHeading"
	_title_label.text = "Hearthbound Tales"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 26)
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "TitleSubtitle"
	_subtitle_label.text = ""
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_subtitle_label)

	_body_container = VBoxContainer.new()
	_body_container.name = "TitleBody"
	_body_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_container.add_theme_constant_override("separation", 8)
	vbox.add_child(_body_container)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select"},
		{"action": "ui_cancel", "label": "Back"},
	])
	vbox.add_child(_prompt_bar)

	# Plain delete confirmation dialog
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.name = "DeleteConfirmOverlay"
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.0, 0.0, 0.0, 0.65)
	_confirm_overlay.visible = false
	_root.add_child(_confirm_overlay)

	var c_panel: PanelContainer = PanelContainer.new()
	c_panel.anchor_left = 0.5
	c_panel.anchor_right = 0.5
	c_panel.anchor_top = 0.5
	c_panel.anchor_bottom = 0.5
	c_panel.offset_left = -220.0
	c_panel.offset_right = 220.0
	c_panel.offset_top = -85.0
	c_panel.offset_bottom = 85.0
	_confirm_overlay.add_child(c_panel)

	var c_margin: MarginContainer = MarginContainer.new()
	c_margin.add_theme_constant_override("margin_left", 16)
	c_margin.add_theme_constant_override("margin_right", 16)
	c_margin.add_theme_constant_override("margin_top", 14)
	c_margin.add_theme_constant_override("margin_bottom", 14)
	c_panel.add_child(c_margin)

	var c_vbox: VBoxContainer = VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 12)
	c_margin.add_child(c_vbox)

	_confirm_msg_lbl = Label.new()
	_confirm_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_vbox.add_child(_confirm_msg_lbl)

	var c_row: HBoxContainer = HBoxContainer.new()
	c_row.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row.add_theme_constant_override("separation", 12)
	c_vbox.add_child(c_row)

	_confirm_no_btn = Button.new()
	_confirm_no_btn.name = "ConfirmCancelButton"
	_confirm_no_btn.text = "Cancel"
	_confirm_no_btn.pressed.connect(_cancel_delete)
	c_row.add_child(_confirm_no_btn)

	_confirm_yes_btn = Button.new()
	_confirm_yes_btn.name = "ConfirmDeleteButton"
	_confirm_yes_btn.text = "Delete Character"
	_confirm_yes_btn.pressed.connect(_confirm_delete)
	c_row.add_child(_confirm_yes_btn)


func open_title(save_mgr: SaveManager = null) -> void:
	_build_shell()
	if save_mgr != null:
		_save_manager = save_mgr
	elif _save_manager == null:
		_save_manager = SaveManager.new()
	visible = true
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	show_main_view()


func close_title() -> void:
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	visible = false


func is_open() -> bool:
	return visible


func get_current_view() -> View:
	return _current_view


func get_continue_button() -> Button:
	return _continue_btn


func refresh_current_view() -> void:
	if not visible:
		return
	match _current_view:
		View.MAIN:
			show_main_view()
		View.CHARACTERS:
			open_characters_view()
		View.JOIN_ONLINE:
			open_join_online_view()


func _clear_body() -> void:
	if _body_container == null:
		return
	for child: Node in _body_container.get_children():
		_body_container.remove_child(child)
		child.queue_free()


func show_main_view() -> void:
	_build_shell()
	_current_view = View.MAIN
	_clear_body()

	_title_label.text = "Hearthbound Tales"
	_subtitle_label.text = "Solo, Local Couch & Online Co-op"

	_last_played_slot = _save_manager.get_last_played_slot() if _save_manager != null else -1
	var continue_text: String = "Continue"
	if _last_played_slot >= 0 and _save_manager != null:
		var slots: Array[Dictionary] = _save_manager.list_slots()
		if _last_played_slot < slots.size() and bool(slots[_last_played_slot].get("exists", false)):
			var s: Dictionary = slots[_last_played_slot]
			var sp_name: String = Terms.species_name(int(s.get("species", 0)) as Terms.SpeciesId)
			continue_text = "Continue — %s (Lv.%d %s)" % [
				str(s.get("display_name", "Adventurer")),
				int(s.get("level", 1)),
				sp_name,
			]

	_continue_btn = Button.new()
	_continue_btn.name = "ContinueButton"
	_continue_btn.text = continue_text
	_continue_btn.disabled = (_last_played_slot < 0)
	_continue_btn.pressed.connect(func() -> void:
		if _last_played_slot >= 0:
			continue_requested.emit(_last_played_slot)
	)
	_body_container.add_child(_continue_btn)

	_characters_btn = Button.new()
	_characters_btn.name = "CharactersButton"
	_characters_btn.text = "Characters"
	_characters_btn.pressed.connect(open_characters_view)
	_body_container.add_child(_characters_btn)

	_join_online_btn = Button.new()
	_join_online_btn.name = "JoinOnlineButton"
	_join_online_btn.text = "Join Online"
	_join_online_btn.pressed.connect(open_join_online_view)
	_body_container.add_child(_join_online_btn)

	_settings_btn = Button.new()
	_settings_btn.name = "SettingsButton"
	_settings_btn.text = "Settings"
	_settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	_body_container.add_child(_settings_btn)

	_quit_btn = Button.new()
	_quit_btn.name = "QuitButton"
	_quit_btn.text = "Quit"
	_quit_btn.pressed.connect(func() -> void: quit_requested.emit())
	_body_container.add_child(_quit_btn)

	_focus_body()


func open_characters_view() -> void:
	_build_shell()
	_current_view = View.CHARACTERS
	_clear_body()

	_title_label.text = "Characters"
	_subtitle_label.text = "Player Slots (up to %d characters; shared Bank, Species & Stitching Catalog)" % SaveManager.MAX_CHARACTER_SLOTS

	var slots: Array[Dictionary] = _save_manager.list_slots() if _save_manager != null else []
	for slot_idx: int in range(SaveManager.MAX_CHARACTER_SLOTS):
		var info: Dictionary = slots[slot_idx] if slot_idx < slots.size() else {"slot": slot_idx, "exists": false}
		var exists: bool = bool(info.get("exists", false))

		var row: HBoxContainer = HBoxContainer.new()
		row.name = "CharacterSlotRow_%d" % slot_idx
		row.add_theme_constant_override("separation", 8)
		_body_container.add_child(row)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if exists:
			var sp_name: String = Terms.species_name(int(info.get("species", 0)) as Terms.SpeciesId)
			var z_name: String = Terms.zone_name(int(info.get("current_zone", 0)) as Terms.ZoneId)
			lbl.text = "Slot %d: %s — Lv.%d %s (%s)" % [
				slot_idx + 1,
				str(info.get("display_name", "Adventurer")),
				int(info.get("level", 1)),
				sp_name,
				z_name,
			]
		else:
			lbl.text = "Slot %d: Empty" % (slot_idx + 1)
		row.add_child(lbl)

		var captured_slot: int = slot_idx
		if exists:
			var play_btn: Button = Button.new()
			play_btn.name = "PlaySlot_%d" % slot_idx
			play_btn.text = "Play"
			play_btn.pressed.connect(func() -> void: play_character_requested.emit(captured_slot))
			row.add_child(play_btn)

			var del_btn: Button = Button.new()
			del_btn.name = "DeleteSlot_%d" % slot_idx
			del_btn.text = "Delete"
			var del_name: String = str(info.get("display_name", "Adventurer"))
			del_btn.pressed.connect(func() -> void: _request_delete(captured_slot, del_name))
			row.add_child(del_btn)
		else:
			var create_btn: Button = Button.new()
			create_btn.name = "CreateSlot_%d" % slot_idx
			create_btn.text = "Create New"
			create_btn.pressed.connect(func() -> void: create_character_requested.emit(captured_slot))
			row.add_child(create_btn)

	var back_btn: Button = Button.new()
	back_btn.name = "CharactersBackButton"
	back_btn.text = "Back"
	back_btn.pressed.connect(show_main_view)
	_body_container.add_child(back_btn)

	_focus_body()


func open_join_online_view() -> void:
	_build_shell()
	_current_view = View.JOIN_ONLINE
	_clear_body()

	_title_label.text = "Join Online"
	_subtitle_label.text = "Online Co-op (Placeholder)"

	var note: Label = Label.new()
	note.name = "JoinOnlinePlaceholderLabel"
	note.text = (
		"Online multiplayer matchmaking and direct party joining are not yet enabled in this build.\n\n"
		+ "You can play solo now, or add friends locally in the Main Zone by pressing Options/Menu on another controller."
	)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_container.add_child(note)

	var back_btn: Button = Button.new()
	back_btn.name = "JoinOnlineBackButton"
	back_btn.text = "Back"
	back_btn.pressed.connect(show_main_view)
	_body_container.add_child(back_btn)

	_focus_body()


func _request_delete(slot: int, char_name: String) -> void:
	_pending_delete_slot = slot
	_confirm_msg_lbl.text = "Delete %s (Slot %d)?\nThis cannot be undone. Shared Bank items are kept." % [char_name, slot + 1]
	_confirm_overlay.visible = true
	ControllerUIHelper.wire_focus_chain([_confirm_no_btn, _confirm_yes_btn], SettingsManager.menu_wraparound, false)
	ControllerUIHelper.safe_grab_focus(_confirm_no_btn)


func _cancel_delete() -> void:
	_pending_delete_slot = -1
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	_focus_body()


func _confirm_delete() -> void:
	var slot: int = _pending_delete_slot
	_pending_delete_slot = -1
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	if slot >= 0:
		delete_character_requested.emit(slot)
	open_characters_view()


func _focus_body() -> void:
	if not visible or not is_inside_tree():
		return
	var focusables: Array[Control] = ControllerUIHelper.find_focusables(_body_container)
	ControllerUIHelper.wire_focus_chain(focusables, SettingsManager.menu_wraparound, true)
	if not focusables.is_empty():
		ControllerUIHelper.safe_grab_focus(focusables[0])
