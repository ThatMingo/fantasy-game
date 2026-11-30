class_name CouchJoinPanel
extends CanvasLayer
## Plain, functional, non-pausing Main Zone Couch Join panel opened when an
## unassigned controller presses Options/Start. Renders on that joining player's
## half/quarter of the screen while gameplay continues uninterrupted for everyone
## else. Supports choosing an existing Guest character (up to 10 stored on the
## machine), creating a new Guest character, and choosing a Guest to delete when
## the 10-Guest list is full.

signal guest_joined(device_id: int, guest_profile: RefCounted)
signal join_cancelled(device_id: int)

const VIEW_SELECT: String = "select"
const VIEW_DELETE_FULL: String = "delete_full"
const VIEW_CREATE: String = "create"

const GUEST_PRESET_NAMES: Array[String] = [
	"Clover", "Bramble", "Willow", "Hazel", "Pippin",
	"Acorn", "Fern", "Maple", "Moss", "Rowan",
]

var _save_manager: SaveManager = null
var _root: Control
# device_id (int) -> Dictionary panel state
var _panels: Dictionary = {}


func _init() -> void:
	layer = 17
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_build_root()
	var ir: Node = _autoload("InputRouter")
	if ir != null and ir.has_signal("personal_ui_action"):
		if not ir.is_connected("personal_ui_action", _on_personal_ui_action):
			ir.connect("personal_ui_action", _on_personal_ui_action)


func _exit_tree() -> void:
	var ir: Node = _autoload("InputRouter")
	if ir != null and ir.has_signal("personal_ui_action"):
		if ir.is_connected("personal_ui_action", _on_personal_ui_action):
			ir.disconnect("personal_ui_action", _on_personal_ui_action)


static func _autoload(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).root != null:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


func _build_root() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "CouchJoinRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func is_device_open(device_id: int) -> bool:
	return _panels.has(device_id)


func is_any_open() -> bool:
	return not _panels.is_empty()


func get_open_count() -> int:
	return _panels.size()


func get_device_view(device_id: int) -> String:
	if not _panels.has(device_id):
		return ""
	return str((_panels[device_id] as Dictionary).get("view", ""))


func get_device_panel_anchors(device_id: int) -> Rect2:
	if not _panels.has(device_id):
		return Rect2()
	var panel: PanelContainer = (_panels[device_id] as Dictionary).get("panel") as PanelContainer
	if panel == null:
		return Rect2()
	return Rect2(
		panel.anchor_left,
		panel.anchor_top,
		panel.anchor_right - panel.anchor_left,
		panel.anchor_bottom - panel.anchor_top
	)


func open_for_device(device_id: int, save_mgr: SaveManager = null) -> bool:
	_build_root()
	if _panels.has(device_id):
		return true
	if save_mgr != null:
		_save_manager = save_mgr
	elif _save_manager == null:
		_save_manager = SaveManager.new()

	var coop: Node = _autoload("CoopSession")
	var current_count: int = int(coop.call("get_player_count")) if coop != null else 1
	var max_p: int = int(coop.get("max_players")) if coop != null else 4
	if current_count + _panels.size() >= max_p:
		return false

	var joining_slot: int = clampi(current_count + _panels.size(), 1, 3)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CouchJoinPanel_Dev%d" % device_id
	_root.add_child(panel)

	var draft: CharacterProgression.CreationDraft = CharacterProgression.CreationDraft.new(joining_slot)
	draft.apply_suggested_defaults(joining_slot)
	draft.set_display_name(GUEST_PRESET_NAMES[joining_slot % GUEST_PRESET_NAMES.size()])

	var state: Dictionary = {
		"device_id": device_id,
		"joining_slot": joining_slot,
		"view": VIEW_SELECT,
		"panel": panel,
		"buttons": [] as Array[Button],
		"cursor": 0,
		"status": "",
		"target_guest_slot": -1,
		"draft": draft,
		"name_idx": joining_slot % GUEST_PRESET_NAMES.size(),
	}
	_panels[device_id] = state
	visible = true
	_apply_region_layout(device_id)
	_rebuild_panel(device_id)

	var ir: Node = _autoload("InputRouter")
	if ir != null and ir.has_method("set_device_personal_ui_active"):
		ir.call("set_device_personal_ui_active", device_id, true)
	return true


func close_for_device(device_id: int, emit_cancel: bool = true) -> void:
	if not _panels.has(device_id):
		return
	var panel: PanelContainer = (_panels[device_id] as Dictionary).get("panel") as PanelContainer
	if panel != null and is_instance_valid(panel):
		if panel.get_parent() != null:
			panel.get_parent().remove_child(panel)
		panel.queue_free()
	_panels.erase(device_id)
	visible = not _panels.is_empty()
	var ir: Node = _autoload("InputRouter")
	if ir != null and ir.has_method("set_device_personal_ui_active"):
		ir.call("set_device_personal_ui_active", device_id, false)
	if emit_cancel:
		join_cancelled.emit(device_id)


func close_all() -> void:
	var devs: Array = _panels.keys()
	for d_val: Variant in devs:
		close_for_device(int(d_val), false)
	visible = false


func _apply_region_layout(device_id: int) -> void:
	if not _panels.has(device_id):
		return
	var state: Dictionary = _panels[device_id] as Dictionary
	var panel: PanelContainer = state.get("panel") as PanelContainer
	if panel == null:
		return
	var coop: Node = _autoload("CoopSession")
	var current_count: int = int(coop.call("get_player_count")) if coop != null else 1
	var total_slots: int = maxi(2, current_count + _panels.size())
	var joining_slot: int = int(state.get("joining_slot", 1))
	var rect: Rect2 = PersonalMenuOverlay.get_player_region_anchors(joining_slot, total_slots)
	panel.anchor_left = rect.position.x
	panel.anchor_top = rect.position.y
	panel.anchor_right = rect.position.x + rect.size.x
	panel.anchor_bottom = rect.position.y + rect.size.y
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0


func _on_personal_ui_action(owner_id: int, is_device_owner: bool, action: String) -> void:
	if not is_device_owner or not _panels.has(owner_id):
		return
	var state: Dictionary = _panels[owner_id] as Dictionary
	var view: String = str(state.get("view", VIEW_SELECT))
	match action:
		"ui_cancel":
			ControllerUIHelper.play_ui_sfx("ui_cancel")
			if view == VIEW_SELECT:
				close_for_device(owner_id, true)
			else:
				state["view"] = VIEW_SELECT
				state["cursor"] = 0
				_rebuild_panel(owner_id)
		"ui_up", "ui_left":
			_move_cursor(owner_id, -1)
		"ui_down", "ui_right":
			_move_cursor(owner_id, 1)
		"ui_accept":
			_activate_cursor(owner_id)


func _move_cursor(device_id: int, delta_idx: int) -> void:
	if not _panels.has(device_id):
		return
	var state: Dictionary = _panels[device_id] as Dictionary
	var btns: Array = state.get("buttons", []) as Array
	if btns.is_empty():
		return
	var cur: int = int(state.get("cursor", 0))
	var count: int = btns.size()
	if ControllerUIHelper.should_wrap_focus():
		cur = (cur + delta_idx + count) % count
	else:
		cur = clampi(cur + delta_idx, 0, count - 1)
	state["cursor"] = cur
	_update_cursor_highlight(device_id)
	ControllerUIHelper.play_ui_sfx("ui_nav")


func _activate_cursor(device_id: int) -> void:
	if not _panels.has(device_id):
		return
	var state: Dictionary = _panels[device_id] as Dictionary
	var btns: Array = state.get("buttons", []) as Array
	if btns.is_empty():
		return
	var cur: int = clampi(int(state.get("cursor", 0)), 0, btns.size() - 1)
	var btn: Button = btns[cur] as Button
	if btn != null and is_instance_valid(btn) and not btn.disabled:
		btn.pressed.emit()


func _update_cursor_highlight(device_id: int) -> void:
	if not _panels.has(device_id):
		return
	var state: Dictionary = _panels[device_id] as Dictionary
	var btns: Array = state.get("buttons", []) as Array
	var cur: int = clampi(int(state.get("cursor", 0)), 0, maxi(0, btns.size() - 1))
	state["cursor"] = cur
	var scroll: ScrollContainer = state.get("scroll", null) as ScrollContainer
	for i: int in range(btns.size()):
		var b: Button = btns[i] as Button
		if b == null or not is_instance_valid(b):
			continue
		if i == cur:
			b.modulate = Color(1.25, 1.15, 0.72)
			if scroll != null and is_instance_valid(scroll) and scroll.is_ancestor_of(b):
				scroll.ensure_control_visible(b)
		else:
			b.modulate = Color.WHITE


func _register_button(state: Dictionary, btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	if not btn.disabled:
		(state["buttons"] as Array).append(btn)


func _get_active_guest_slots() -> Dictionary:
	var active: Dictionary = {}
	var coop: Node = _autoload("CoopSession")
	if coop != null:
		for p_val: Variant in (coop.call("get_all_players") as Array):
			var prof: RefCounted = p_val as RefCounted
			if prof != null and bool(prof.get("is_guest")):
				active[int(prof.get("guest_slot"))] = true
	return active


func _rebuild_panel(device_id: int) -> void:
	if not _panels.has(device_id):
		return
	var state: Dictionary = _panels[device_id] as Dictionary
	var panel: PanelContainer = state.get("panel") as PanelContainer
	if panel == null or not is_instance_valid(panel):
		return

	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()

	var btns: Array[Button] = []
	state["buttons"] = btns

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var joining_slot: int = int(state.get("joining_slot", 1))
	var dev_fam: int = ControllerUIHelper.get_device_family(device_id)
	var fam_str: String = "PlayStation" if dev_fam == 0 else ("Xbox" if dev_fam == 1 else ("Steam" if dev_fam == 2 else "Keyboard"))

	var heading: Label = Label.new()
	heading.text = "Couch Join — Player %d (%s)" % [joining_slot + 1, fam_str]
	vbox.add_child(heading)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	state["scroll"] = scroll

	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 5)
	scroll.add_child(content)

	var view: String = str(state.get("view", VIEW_SELECT))
	match view:
		VIEW_SELECT:
			_build_select_guest_view(device_id, state, content)
		VIEW_DELETE_FULL:
			_build_delete_guest_view(device_id, state, content)
		VIEW_CREATE:
			_build_create_guest_view(device_id, state, content)

	var st: String = str(state.get("status", ""))
	if not st.is_empty():
		var st_lbl: Label = Label.new()
		st_lbl.text = st
		st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(st_lbl)

	var prompt_bar: HBoxContainer = ControllerUIHelper.build_prompt_bar_for_device([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select"},
		{"action": "ui_cancel", "label": "Back / Cancel"},
	], device_id)
	vbox.add_child(prompt_bar)

	_update_cursor_highlight(device_id)


func _build_select_guest_view(device_id: int, state: Dictionary, content: VBoxContainer) -> void:
	var note: Label = Label.new()
	note.text = "Choose an existing Guest character or create a new one. (Guests share nothing; no Bank access.)"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(note)

	var active_guests: Dictionary = _get_active_guest_slots()
	var occupied: Array[Dictionary] = _save_manager.get_occupied_guests() if _save_manager != null else []

	for info: Dictionary in occupied:
		var g_slot: int = int(info.get("guest_slot", -1))
		var g_name: String = str(info.get("display_name", "Guest"))
		var g_lvl: int = int(info.get("level", 1))
		var g_sp: String = Terms.species_name(int(info.get("species", 0)) as Terms.SpeciesId)
		var in_party: bool = active_guests.has(g_slot)
		var btn: Button = Button.new()
		btn.name = "PickGuest_%d" % g_slot
		btn.text = "%s — Lv.%d %s%s" % [g_name, g_lvl, g_sp, " (In Party)" if in_party else ""]
		btn.disabled = in_party
		var captured_slot: int = g_slot
		btn.pressed.connect(func() -> void:
			join_existing_guest(device_id, captured_slot)
		)
		content.add_child(btn)
		_register_button(state, btn)

	var create_btn: Button = Button.new()
	create_btn.name = "CreateNewGuestButton"
	create_btn.text = "Create New Guest Character (%d/%d)" % [occupied.size(), SaveManager.MAX_GUEST_SLOTS]
	create_btn.pressed.connect(func() -> void:
		begin_create_new_guest(device_id)
	)
	content.add_child(create_btn)
	_register_button(state, create_btn)

	var cancel_btn: Button = Button.new()
	cancel_btn.name = "CancelJoinButton"
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(func() -> void: close_for_device(device_id, true))
	content.add_child(cancel_btn)
	_register_button(state, cancel_btn)


func _build_delete_guest_view(device_id: int, state: Dictionary, content: VBoxContainer) -> void:
	var warn: Label = Label.new()
	warn.text = "Guest list is full (10/10). Choose an existing Guest character to delete before creating a new one:"
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(warn)

	var active_guests: Dictionary = _get_active_guest_slots()
	var occupied: Array[Dictionary] = _save_manager.get_occupied_guests() if _save_manager != null else []
	for info: Dictionary in occupied:
		var g_slot: int = int(info.get("guest_slot", -1))
		var g_name: String = str(info.get("display_name", "Guest"))
		var g_lvl: int = int(info.get("level", 1))
		var g_sp: String = Terms.species_name(int(info.get("species", 0)) as Terms.SpeciesId)
		var in_party: bool = active_guests.has(g_slot)
		var del_btn: Button = Button.new()
		del_btn.name = "DeleteGuest_%d" % g_slot
		del_btn.text = "Delete %s (Lv.%d %s)%s" % [g_name, g_lvl, g_sp, " [In Party]" if in_party else ""]
		del_btn.disabled = in_party
		var captured_slot: int = g_slot
		del_btn.pressed.connect(func() -> void:
			delete_guest_and_continue(device_id, captured_slot)
		)
		content.add_child(del_btn)
		_register_button(state, del_btn)

	var back_btn: Button = Button.new()
	back_btn.text = "Back"
	back_btn.pressed.connect(func() -> void:
		state["view"] = VIEW_SELECT
		state["cursor"] = 0
		_rebuild_panel(device_id)
	)
	content.add_child(back_btn)
	_register_button(state, back_btn)


func _build_create_guest_view(device_id: int, state: Dictionary, content: VBoxContainer) -> void:
	var draft: CharacterProgression.CreationDraft = state.get("draft") as CharacterProgression.CreationDraft
	if draft == null:
		return

	var info_lbl: Label = Label.new()
	info_lbl.text = "New Guest Character (Slot %d)" % (int(state.get("target_guest_slot", 0)) + 1)
	content.add_child(info_lbl)

	# Name cycler (controller-friendly, no on-screen keyboard needed!)
	var name_btn: Button = Button.new()
	name_btn.name = "GuestNameButton"
	name_btn.text = "Name: %s (Press to Cycle)" % draft.display_name
	name_btn.pressed.connect(func() -> void:
		var next_n: int = (int(state.get("name_idx", 0)) + 1) % GUEST_PRESET_NAMES.size()
		state["name_idx"] = next_n
		draft.set_display_name(GUEST_PRESET_NAMES[next_n])
		_rebuild_panel(device_id)
	)
	content.add_child(name_btn)
	_register_button(state, name_btn)

	# Species cycler
	var species_pool: Array[Terms.SpeciesId] = CharacterProgression.get_initial_species()
	var sp_btn: Button = Button.new()
	sp_btn.name = "GuestSpeciesButton"
	sp_btn.text = "Species: %s" % Terms.species_name(draft.species)
	sp_btn.pressed.connect(func() -> void:
		var idx: int = species_pool.find(draft.species)
		var next_sp: Terms.SpeciesId = species_pool[(idx + 1) % species_pool.size()]
		draft.set_species(next_sp)
		_rebuild_panel(device_id)
	)
	content.add_child(sp_btn)
	_register_button(state, sp_btn)

	# Weapon cycler
	var weapons: Array[CombatTypes.WeaponDef] = CharacterProgression.get_starter_weapons()
	var cur_w: CombatTypes.WeaponDef = CombatTypes.get_weapon(draft.weapon_id)
	var w_btn: Button = Button.new()
	w_btn.name = "GuestWeaponButton"
	w_btn.text = "Weapon: %s" % (cur_w.display_name if cur_w != null else draft.weapon_id)
	w_btn.pressed.connect(func() -> void:
		var w_idx: int = 0
		for i: int in range(weapons.size()):
			if weapons[i].id == draft.weapon_id:
				w_idx = i
				break
		var next_w: CombatTypes.WeaponDef = weapons[(w_idx + 1) % weapons.size()]
		draft.set_weapon(next_w.id)
		# Auto-pick first compatible active ability if current became incompatible
		if not CharacterProgression.is_ability_selectable(draft.weapon_id, draft.active_ability_id):
			for ab: CombatTypes.AbilityDef in CharacterProgression.get_all_active_abilities():
				if CharacterProgression.is_ability_selectable(draft.weapon_id, ab.id):
					draft.set_active_ability(ab.id)
					break
		_rebuild_panel(device_id)
	)
	content.add_child(w_btn)
	_register_button(state, w_btn)

	# Active Ability cycler (filtered to weapon-compatible)
	var compat_actives: Array[CombatTypes.AbilityDef] = []
	for ab: CombatTypes.AbilityDef in CharacterProgression.get_all_active_abilities():
		if CharacterProgression.is_ability_selectable(draft.weapon_id, ab.id):
			compat_actives.append(ab)
	var cur_act: CombatTypes.AbilityDef = CombatTypes.get_ability(draft.active_ability_id)
	var act_btn: Button = Button.new()
	act_btn.name = "GuestActiveAbilityButton"
	act_btn.text = "Active Ability: %s" % (cur_act.display_name if cur_act != null else draft.active_ability_id)
	act_btn.pressed.connect(func() -> void:
		if compat_actives.is_empty():
			return
		var a_idx: int = 0
		for i: int in range(compat_actives.size()):
			if compat_actives[i].id == draft.active_ability_id:
				a_idx = i
				break
		draft.set_active_ability(compat_actives[(a_idx + 1) % compat_actives.size()].id)
		_rebuild_panel(device_id)
	)
	content.add_child(act_btn)
	_register_button(state, act_btn)

	# Passive Ability cycler
	var passives: Array[CombatTypes.AbilityDef] = CharacterProgression.get_all_passive_abilities()
	var cur_pas: CombatTypes.AbilityDef = CombatTypes.get_ability(draft.passive_ability_id)
	var pas_btn: Button = Button.new()
	pas_btn.name = "GuestPassiveAbilityButton"
	pas_btn.text = "Passive Ability: %s" % (cur_pas.display_name if cur_pas != null else draft.passive_ability_id)
	pas_btn.pressed.connect(func() -> void:
		if passives.is_empty():
			return
		var p_idx: int = 0
		for i: int in range(passives.size()):
			if passives[i].id == draft.passive_ability_id:
				p_idx = i
				break
		draft.set_passive_ability(passives[(p_idx + 1) % passives.size()].id)
		_rebuild_panel(device_id)
	)
	content.add_child(pas_btn)
	_register_button(state, pas_btn)

	var stat_lbl: Label = Label.new()
	stat_lbl.text = "Stat Points: 10/10 allocated (editable anytime in Main Zone Character menu)"
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(stat_lbl)

	var join_btn: Button = Button.new()
	join_btn.name = "ConfirmCreateGuestButton"
	join_btn.text = "Join Adventure"
	join_btn.pressed.connect(func() -> void:
		confirm_create_guest(device_id)
	)
	content.add_child(join_btn)
	_register_button(state, join_btn)

	var back_btn: Button = Button.new()
	back_btn.text = "Back"
	back_btn.pressed.connect(func() -> void:
		state["view"] = VIEW_SELECT
		state["cursor"] = 0
		_rebuild_panel(device_id)
	)
	content.add_child(back_btn)
	_register_button(state, back_btn)


# ------------------------------------------------------------------
# Action helpers (also directly callable by tests & MCP scripts)
# ------------------------------------------------------------------

func join_existing_guest(device_id: int, guest_slot: int) -> bool:
	if not _panels.has(device_id) or _save_manager == null:
		return false
	var active_guests: Dictionary = _get_active_guest_slots()
	if active_guests.has(guest_slot):
		return false
	var loaded: RefCounted = _save_manager.load_guest_character(guest_slot)
	if loaded == null:
		return false
	close_for_device(device_id, false)
	guest_joined.emit(device_id, loaded)
	return true


func begin_create_new_guest(device_id: int) -> void:
	if not _panels.has(device_id) or _save_manager == null:
		return
	var state: Dictionary = _panels[device_id] as Dictionary
	var free_slot: int = _save_manager.get_first_free_guest_slot_local()
	if free_slot < 0:
		state["view"] = VIEW_DELETE_FULL
		state["cursor"] = 0
		_rebuild_panel(device_id)
	else:
		state["target_guest_slot"] = free_slot
		state["view"] = VIEW_CREATE
		state["cursor"] = 0
		_rebuild_panel(device_id)


func delete_guest_and_continue(device_id: int, guest_slot_to_delete: int) -> bool:
	if not _panels.has(device_id) or _save_manager == null:
		return false
	if _get_active_guest_slots().has(guest_slot_to_delete):
		return false
	if not _save_manager.delete_guest_character(guest_slot_to_delete):
		return false
	var state: Dictionary = _panels[device_id] as Dictionary
	state["target_guest_slot"] = guest_slot_to_delete
	state["view"] = VIEW_CREATE
	state["cursor"] = 0
	state["status"] = "Deleted Guest slot %d. Create your new Guest:" % (guest_slot_to_delete + 1)
	_rebuild_panel(device_id)
	return true


func confirm_create_guest(device_id: int) -> bool:
	if not _panels.has(device_id) or _save_manager == null:
		return false
	var state: Dictionary = _panels[device_id] as Dictionary
	var draft: CharacterProgression.CreationDraft = state.get("draft") as CharacterProgression.CreationDraft
	if draft == null:
		return false
	if not draft.is_ready:
		if not draft.set_ready(true):
			state["status"] = draft.last_warning
			_rebuild_panel(device_id)
			return false
	var g_slot: int = int(state.get("target_guest_slot", -1))
	if g_slot < 0:
		g_slot = _save_manager.get_first_free_guest_slot_local()
	if g_slot < 0:
		state["view"] = VIEW_DELETE_FULL
		_rebuild_panel(device_id)
		return false
	var profile: RefCounted = CharacterProgression.apply_draft_to_profile(draft)
	if profile == null:
		return false
	profile.set("is_guest", true)
	profile.set("guest_slot", g_slot)
	profile.set("is_local", true)
	if not _save_manager.save_guest_character(profile):
		state["status"] = "Failed to save Guest character."
		_rebuild_panel(device_id)
		return false
	close_for_device(device_id, false)
	guest_joined.emit(device_id, profile)
	return true
