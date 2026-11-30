class_name PersonalMenuOverlay
extends CanvasLayer
## Non-pausing per-player personal menu host (Inventory, Character, Abilities)
## rendered strictly within each player's own screen region (full/centered for 1P,
## Left/Right half for 2P, 2x2 quadrants for 3-4P). Driven per-player by
## InputRouter.personal_ui_action so multiple players can navigate menus or keep
## playing gameplay simultaneously with zero pausing and zero focus conflict.

signal panel_opened(player_id: int, menu_kind: String)
signal panel_closed(player_id: int)
signal item_action_performed(player_id: int, action: String, details: Dictionary)
signal stats_updated(player_id: int)
signal ability_updated(player_id: int)
signal leave_party_requested(player_id: int)

const KIND_INVENTORY: String = "inventory"
const KIND_CHARACTER: String = "character"
const KIND_ABILITIES: String = "abilities"

var _inventory_manager: InventoryManager = null
var _ability_roll_system: AbilityRollSystem = null
var _passive_engine: PassiveAbilityEngine = null
var _drop_position_getter: Callable = Callable()

var _root: Control
# player_id (int) -> Dictionary state
var _panels: Dictionary = {}


func _init() -> void:
	layer = 16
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


static func get_player_region_anchors(slot_index: int, total_slots: int) -> Rect2:
	if total_slots <= 1:
		return Rect2(0.10, 0.14, 0.80, 0.74)
	if total_slots == 2:
		if slot_index <= 0:
			return Rect2(0.01, 0.06, 0.48, 0.86)
		return Rect2(0.51, 0.06, 0.48, 0.86)
	# 3P or 4P: 2x2 quadrants matching CouchCameraRig
	match clampi(slot_index, 0, 3):
		0:
			return Rect2(0.01, 0.03, 0.48, 0.45)
		1:
			return Rect2(0.51, 0.03, 0.48, 0.45)
		2:
			return Rect2(0.01, 0.52, 0.48, 0.45)
		_:
			return Rect2(0.51, 0.52, 0.48, 0.45)


func setup(
	inv_mgr: InventoryManager,
	roll_sys: AbilityRollSystem,
	pass_eng: PassiveAbilityEngine,
	drop_pos_cb: Callable = Callable()
) -> void:
	_inventory_manager = inv_mgr
	_ability_roll_system = roll_sys
	_passive_engine = pass_eng
	_drop_position_getter = drop_pos_cb


func _build_root() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "PersonalMenusRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func is_player_open(player_id: int) -> bool:
	return _panels.has(player_id)


func is_any_open() -> bool:
	return not _panels.is_empty()


func get_open_count() -> int:
	return _panels.size()


func get_player_menu_kind(player_id: int) -> String:
	if not _panels.has(player_id):
		return ""
	return str((_panels[player_id] as Dictionary).get("kind", ""))


func get_player_panel_anchors(player_id: int) -> Rect2:
	if not _panels.has(player_id):
		return Rect2()
	var panel: PanelContainer = (_panels[player_id] as Dictionary).get("panel") as PanelContainer
	if panel == null:
		return Rect2()
	return Rect2(
		panel.anchor_left,
		panel.anchor_top,
		panel.anchor_right - panel.anchor_left,
		panel.anchor_bottom - panel.anchor_top
	)


func open_for_player(player_id: int, menu_kind: String, initial_tab: int = 0) -> bool:
	_build_root()
	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return false
	var profile: RefCounted = coop.call("get_player", player_id) as RefCounted
	if profile == null:
		return false

	if _panels.has(player_id):
		var existing: Dictionary = _panels[player_id] as Dictionary
		if str(existing.get("kind", "")) == menu_kind:
			close_for_player(player_id)
			return false
		_destroy_panel_node(player_id)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PersonalMenu_P%d_%s" % [player_id, menu_kind]
	_root.add_child(panel)

	var state: Dictionary = {
		"player_id": player_id,
		"kind": menu_kind,
		"tab": initial_tab,
		"panel": panel,
		"buttons": [] as Array[Button],
		"cursor": 0,
		"status": "",
		"roll_options": [] as Array[Dictionary],
		"pending_swap_id": "",
		"working_attrs": {},
		"total_stat_points": 10,
	}
	if menu_kind == KIND_CHARACTER:
		_init_character_working_attrs(state, profile)
	elif menu_kind == KIND_ABILITIES:
		var ws: Node = _autoload("WorldState")
		var pending: int = int(ws.call("get_pending_ability_roll_count", player_id)) if ws != null else 0
		state["tab"] = 0 if pending > 0 else 1
		if pending > 0 and _ability_roll_system != null:
			state["roll_options"] = _ability_roll_system.open_ability_roll(profile)

	_panels[player_id] = state
	visible = true
	_apply_region_layout(player_id)
	_rebuild_panel_contents(player_id)

	var ir: Node = _autoload("InputRouter")
	if ir != null and ir.has_method("set_player_personal_ui_active"):
		ir.call("set_player_personal_ui_active", player_id, true)

	panel_opened.emit(player_id, menu_kind)
	return true


func close_for_player(player_id: int) -> void:
	if not _panels.has(player_id):
		return
	_destroy_panel_node(player_id)
	_panels.erase(player_id)
	visible = not _panels.is_empty()
	var ir: Node = _autoload("InputRouter")
	if ir != null and ir.has_method("set_player_personal_ui_active"):
		ir.call("set_player_personal_ui_active", player_id, false)
	panel_closed.emit(player_id)


func close_all() -> void:
	var pids: Array = _panels.keys()
	for pid_val: Variant in pids:
		close_for_player(int(pid_val))
	visible = false


func relayout_all() -> void:
	for pid_val: Variant in _panels.keys():
		_apply_region_layout(int(pid_val))


func _destroy_panel_node(player_id: int) -> void:
	if not _panels.has(player_id):
		return
	var panel: PanelContainer = (_panels[player_id] as Dictionary).get("panel") as PanelContainer
	if panel != null and is_instance_valid(panel):
		if panel.get_parent() != null:
			panel.get_parent().remove_child(panel)
		panel.queue_free()


func _apply_region_layout(player_id: int) -> void:
	if not _panels.has(player_id):
		return
	var panel: PanelContainer = (_panels[player_id] as Dictionary).get("panel") as PanelContainer
	if panel == null:
		return
	var coop: Node = _autoload("CoopSession")
	var slot_idx: int = 0
	var total_locals: int = 1
	if coop != null:
		var locals: Array = coop.call("get_local_players") as Array
		total_locals = maxi(1, locals.size())
		var prof: RefCounted = coop.call("get_player", player_id) as RefCounted
		if prof != null:
			slot_idx = clampi(int(prof.get("local_slot")), 0, 3)
	var rect: Rect2 = get_player_region_anchors(slot_idx, total_locals)
	panel.anchor_left = rect.position.x
	panel.anchor_top = rect.position.y
	panel.anchor_right = rect.position.x + rect.size.x
	panel.anchor_bottom = rect.position.y + rect.size.y
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0


func _on_personal_ui_action(owner_id: int, is_device_owner: bool, action: String) -> void:
	if is_device_owner or not _panels.has(owner_id):
		return
	var state: Dictionary = _panels[owner_id] as Dictionary
	var kind: String = str(state.get("kind", ""))

	match action:
		"ui_cancel":
			ControllerUIHelper.play_ui_sfx("ui_cancel")
			close_for_player(owner_id)
		"ui_up", "ui_left":
			_move_cursor(owner_id, -1)
		"ui_down", "ui_right":
			_move_cursor(owner_id, 1)
		"ui_accept":
			_activate_cursor(owner_id)
		"ui_tab_prev":
			if kind == KIND_INVENTORY:
				var cur: int = int(state.get("tab", 0))
				state["tab"] = (cur - 1 + 3) % 3 if ControllerUIHelper.should_wrap_focus() else maxi(0, cur - 1)
				state["cursor"] = 0
				_rebuild_panel_contents(owner_id)
			elif kind == KIND_ABILITIES:
				var cur_a: int = int(state.get("tab", 0))
				state["tab"] = 1 - cur_a
				state["cursor"] = 0
				_rebuild_panel_contents(owner_id)
		"ui_tab_next":
			if kind == KIND_INVENTORY:
				var cur: int = int(state.get("tab", 0))
				state["tab"] = (cur + 1) % 3 if ControllerUIHelper.should_wrap_focus() else mini(2, cur + 1)
				state["cursor"] = 0
				_rebuild_panel_contents(owner_id)
			elif kind == KIND_ABILITIES:
				var cur_a: int = int(state.get("tab", 0))
				state["tab"] = 1 - cur_a
				state["cursor"] = 0
				_rebuild_panel_contents(owner_id)


func _move_cursor(player_id: int, delta_idx: int) -> void:
	if not _panels.has(player_id):
		return
	var state: Dictionary = _panels[player_id] as Dictionary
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
	_update_cursor_highlight(player_id)
	ControllerUIHelper.play_ui_sfx("ui_nav")


func _activate_cursor(player_id: int) -> void:
	if not _panels.has(player_id):
		return
	var state: Dictionary = _panels[player_id] as Dictionary
	var btns: Array = state.get("buttons", []) as Array
	if btns.is_empty():
		return
	var cur: int = clampi(int(state.get("cursor", 0)), 0, btns.size() - 1)
	var btn: Button = btns[cur] as Button
	if btn != null and is_instance_valid(btn) and not btn.disabled:
		btn.pressed.emit()


func _update_cursor_highlight(player_id: int) -> void:
	if not _panels.has(player_id):
		return
	var state: Dictionary = _panels[player_id] as Dictionary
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


func _rebuild_panel_contents(player_id: int) -> void:
	if not _panels.has(player_id):
		return
	var state: Dictionary = _panels[player_id] as Dictionary
	var panel: PanelContainer = state.get("panel") as PanelContainer
	if panel == null or not is_instance_valid(panel):
		return

	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()

	var btns: Array[Button] = []
	state["buttons"] = btns

	var coop: Node = _autoload("CoopSession")
	var profile: RefCounted = coop.call("get_player", player_id) as RefCounted if coop != null else null
	if profile == null:
		return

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

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var kind: String = str(state.get("kind", KIND_INVENTORY))
	var kind_title: String = "Inventory" if kind == KIND_INVENTORY else ("Character" if kind == KIND_CHARACTER else "Abilities")
	var title_lbl: Label = Label.new()
	title_lbl.text = "P%d %s — %s" % [int(profile.get("local_slot")) + 1, str(profile.get("display_name")), kind_title]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func() -> void: close_for_player(player_id))
	header.add_child(close_btn)

	# Optional tab row for Inventory (ONLY Equipment / Bag / Materials) or Abilities (Roll / Library)
	if kind == KIND_INVENTORY:
		var tab_row: HBoxContainer = HBoxContainer.new()
		tab_row.add_theme_constant_override("separation", 4)
		vbox.add_child(tab_row)
		var inv_tabs: Array[String] = ["Equipment", "Bag", "Materials"]
		var cur_tab: int = clampi(int(state.get("tab", 0)), 0, 2)
		for t_idx: int in range(inv_tabs.size()):
			var tb: Button = Button.new()
			tb.text = ("* " + inv_tabs[t_idx]) if t_idx == cur_tab else inv_tabs[t_idx]
			tb.focus_mode = Control.FOCUS_NONE
			var captured_t: int = t_idx
			tb.pressed.connect(func() -> void:
				state["tab"] = captured_t
				state["cursor"] = 0
				_rebuild_panel_contents(player_id)
			)
			tab_row.add_child(tb)
	elif kind == KIND_ABILITIES:
		var ab_tab_row: HBoxContainer = HBoxContainer.new()
		ab_tab_row.add_theme_constant_override("separation", 4)
		vbox.add_child(ab_tab_row)
		var ab_tabs: Array[String] = ["Ability Roll", "Library & Loadout"]
		var cur_ab: int = clampi(int(state.get("tab", 0)), 0, 1)
		for t_idx: int in range(ab_tabs.size()):
			var tb: Button = Button.new()
			tb.text = ("* " + ab_tabs[t_idx]) if t_idx == cur_ab else ab_tabs[t_idx]
			tb.focus_mode = Control.FOCUS_NONE
			var captured_t: int = t_idx
			tb.pressed.connect(func() -> void:
				state["tab"] = captured_t
				state["cursor"] = 0
				_rebuild_panel_contents(player_id)
			)
			ab_tab_row.add_child(tb)

	# Scrollable body
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	state["scroll"] = scroll

	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 5)
	scroll.add_child(content)

	match kind:
		KIND_INVENTORY:
			_build_inventory_body(player_id, state, profile, content)
		KIND_CHARACTER:
			_build_character_body(player_id, state, profile, content)
		KIND_ABILITIES:
			_build_abilities_body(player_id, state, profile, content)

	_register_button(state, close_btn)

	# Status line
	var status_txt: String = str(state.get("status", ""))
	if not status_txt.is_empty():
		var st_lbl: Label = Label.new()
		st_lbl.text = status_txt
		st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(st_lbl)

	# Per-player button glyph prompt bar (using THIS player's controller glyphs!)
	var bar_actions: Array[Dictionary] = [
		{"action": "ui_nav", "label": "Nav"},
		{"action": "ui_accept", "label": "Select"},
	]
	if kind == KIND_INVENTORY or kind == KIND_ABILITIES:
		bar_actions.append({"action": "ui_tabs", "label": "Tab"})
	bar_actions.append({"action": "ui_cancel", "label": "Close"})
	var prompt_bar: HBoxContainer = ControllerUIHelper.build_prompt_bar_for_player(bar_actions, player_id)
	vbox.add_child(prompt_bar)

	_update_cursor_highlight(player_id)


func _build_inventory_body(player_id: int, state: Dictionary, profile: RefCounted, content: VBoxContainer) -> void:
	if _inventory_manager == null:
		return
	var tab: int = clampi(int(state.get("tab", 0)), 0, 2)
	var gold_lbl: Label = Label.new()
	gold_lbl.text = "Gold: %dg | Potions: %d/%d | Reroll Tokens: %d" % [
		int(profile.get("gold")),
		int(profile.get("potion_charges")),
		int(profile.get("max_potion_charges")),
		int(profile.get("reroll_tokens")),
	]
	content.add_child(gold_lbl)

	if tab == 0:
		# Equipment ONLY
		var equipped: Dictionary = _inventory_manager.get_all_equipped_items(profile)
		for slot_val: int in range(int(Terms.EquipmentSlot.WEAPON), int(Terms.EquipmentSlot.ACCESSORY) + 1):
			var slot_enum: Terms.EquipmentSlot = slot_val as Terms.EquipmentSlot
			var slot_name: String = Terms.equipment_slot_name(slot_enum)
			var item: GearItem = equipped.get(slot_enum, null) as GearItem
			var row: HBoxContainer = HBoxContainer.new()
			content.add_child(row)
			var lbl: Label = Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if item == null:
				if slot_enum == Terms.EquipmentSlot.WEAPON and not str(profile.get("weapon_id")).is_empty():
					var w_id: String = str(profile.get("weapon_id"))
					var w_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(w_id)
					var w_name: String = w_def.display_name if w_def != null else w_id
					lbl.text = "%s: %s (Starter)" % [slot_name, w_name]
				else:
					lbl.text = "%s: [Empty]" % slot_name
				row.add_child(lbl)
			else:
				lbl.text = "%s: %s (+%d/%d)" % [slot_name, item.display_name, item.upgrade_level, item.max_upgrade_level]
				row.add_child(lbl)
				var u_btn: Button = Button.new()
				u_btn.text = "Unequip"
				u_btn.pressed.connect(func() -> void:
					var ok: bool = _inventory_manager.unequip_slot(profile, slot_enum)
					state["status"] = "Unequipped %s." % item.display_name if ok else "Bag is full!"
					item_action_performed.emit(player_id, "unequip", {"slot": int(slot_enum), "success": ok})
					_rebuild_panel_contents(player_id)
				)
				row.add_child(u_btn)
				_register_button(state, u_btn)
	elif tab == 1:
		# Bag (Regular Inventory) ONLY
		var used: int = _inventory_manager.get_used_slots(profile)
		var cap: int = _inventory_manager.get_capacity(profile)
		var cap_lbl: Label = Label.new()
		cap_lbl.text = "Bag (%d / %d slots)" % [used, cap]
		content.add_child(cap_lbl)
		var items: Array[GearItem] = _inventory_manager.get_inventory_items(profile)
		if items.is_empty():
			var empty_lbl: Label = Label.new()
			empty_lbl.text = "Bag is empty."
			content.add_child(empty_lbl)
		for item: GearItem in items:
			var row: HBoxContainer = HBoxContainer.new()
			content.add_child(row)
			var lbl: Label = Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s [%s]" % [item.display_name, Terms.gear_rarity_name(item.rarity)]
			row.add_child(lbl)

			var eq_btn: Button = Button.new()
			eq_btn.text = "Equip"
			eq_btn.pressed.connect(func() -> void:
				var ok: bool = _inventory_manager.equip_item(profile, item.uid)
				state["status"] = "Equipped %s." % item.display_name if ok else "Could not equip."
				item_action_performed.emit(player_id, "equip", {"uid": item.uid, "success": ok})
				_rebuild_panel_contents(player_id)
			)
			row.add_child(eq_btn)
			_register_button(state, eq_btn)

			var sc_btn: Button = Button.new()
			sc_btn.text = "Scrap"
			sc_btn.pressed.connect(func() -> void:
				var mats: Dictionary = _inventory_manager.scrap_item(profile, item.uid)
				state["status"] = "Scrapped %s -> %s" % [item.display_name, str(mats)]
				item_action_performed.emit(player_id, "scrap", {"uid": item.uid, "materials": mats})
				_rebuild_panel_contents(player_id)
			)
			row.add_child(sc_btn)
			_register_button(state, sc_btn)

			var dr_btn: Button = Button.new()
			dr_btn.text = "Drop"
			dr_btn.pressed.connect(func() -> void:
				var pos: Vector3 = Vector3.ZERO
				if _drop_position_getter.is_valid():
					var pval: Variant = _drop_position_getter.call(player_id)
					if pval is Vector3:
						pos = pval as Vector3
				var dropped: Dictionary = _inventory_manager.drop_item_from_inventory(profile, item.uid, pos)
				state["status"] = "Dropped %s." % item.display_name if not dropped.is_empty() else "Drop failed."
				item_action_performed.emit(player_id, "drop", dropped)
				_rebuild_panel_contents(player_id)
			)
			row.add_child(dr_btn)
			_register_button(state, dr_btn)
	else:
		# Materials ONLY
		var mats_inv: Dictionary = profile.get("materials_inventory") as Dictionary
		if mats_inv.is_empty():
			var empty_m: Label = Label.new()
			empty_m.text = "No crafting materials yet."
			content.add_child(empty_m)
			return
		var keys: Array = mats_inv.keys()
		keys.sort()
		for k: Variant in keys:
			var mat_id: String = str(k)
			var count: int = int(mats_inv[k])
			var row: HBoxContainer = HBoxContainer.new()
			content.add_child(row)
			var lbl: Label = Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s x%d" % [mat_id.replace("_", " ").capitalize(), count]
			row.add_child(lbl)
			var dr_btn: Button = Button.new()
			dr_btn.text = "Drop 1"
			dr_btn.pressed.connect(func() -> void:
				var pos: Vector3 = Vector3.ZERO
				if _drop_position_getter.is_valid():
					var pval: Variant = _drop_position_getter.call(player_id)
					if pval is Vector3:
						pos = pval as Vector3
				var dropped: Dictionary = _inventory_manager.drop_material_from_inventory(profile, mat_id, 1, pos)
				state["status"] = "Dropped 1x %s." % mat_id if not dropped.is_empty() else "Drop failed."
				item_action_performed.emit(player_id, "drop_material", dropped)
				_rebuild_panel_contents(player_id)
			)
			row.add_child(dr_btn)
			_register_button(state, dr_btn)


func _init_character_working_attrs(state: Dictionary, profile: RefCounted) -> void:
	var working: Dictionary = CharacterProgression.create_default_attributes()
	var attrs: Dictionary = profile.get("attributes") as Dictionary
	for k: String in Terms.ATTRIBUTE_KEYS:
		working[k] = maxi(0, int(attrs.get(k, 0)))
	state["working_attrs"] = working
	state["total_stat_points"] = CharacterProgression.get_total_earned_stat_points(profile)


func _build_character_body(player_id: int, state: Dictionary, profile: RefCounted, content: VBoxContainer) -> void:
	var sp_name: String = Terms.species_name(int(profile.get("species")) as Terms.SpeciesId)
	var cur_zone: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId
	var is_guest: bool = bool(profile.get("is_guest"))
	var role_tag: String = "Guest" if is_guest else "Player Slot %d" % (int(profile.get("character_slot")) + 1)

	var summary: Label = Label.new()
	summary.text = "%s (%s) — Lv.%d %s | %s\nHP %.0f/%.0f | STM %.0f/%.0f | MP %.0f/%.0f | Gold %dg" % [
		str(profile.get("display_name")),
		role_tag,
		int(profile.get("level")),
		sp_name,
		Terms.zone_name(cur_zone),
		float(profile.get("hp")),
		float(profile.call("get_effective_max_hp")),
		float(profile.get("stamina")),
		float(profile.call("get_effective_max_stamina")),
		float(profile.get("mana")),
		float(profile.call("get_effective_max_mana")),
		int(profile.get("gold")),
	]
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(summary)

	var can_redist: bool = CharacterProgression.can_redistribute_stats(profile)
	var working: Dictionary = state.get("working_attrs", {}) as Dictionary
	var total_pts: int = int(state.get("total_stat_points", 10))
	var used_pts: int = 0
	for k: String in Terms.ATTRIBUTE_KEYS:
		used_pts += maxi(0, int(working.get(k, 0)))
	var rem_pts: int = total_pts - used_pts

	var pts_lbl: Label = Label.new()
	if can_redist:
		pts_lbl.text = "Attributes (Main Zone Redistribution) — Available Points: %d / %d" % [rem_pts, total_pts]
	else:
		pts_lbl.text = "Attributes (Unspent Points: %d — Full Redistribution in Main Zone)" % int(profile.get("unspent_stat_points"))
	content.add_child(pts_lbl)

	var live_attrs: Dictionary = profile.get("attributes") as Dictionary
	for attr_key: String in Terms.ATTRIBUTE_KEYS:
		var row: HBoxContainer = HBoxContainer.new()
		content.add_child(row)
		var val: int = int(working.get(attr_key, 0)) if can_redist else int(live_attrs.get(attr_key, 0))
		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s: %d" % [Terms.attribute_display_name(attr_key), val]
		row.add_child(lbl)

		if can_redist:
			var m_btn: Button = Button.new()
			m_btn.text = "-"
			m_btn.disabled = val <= 0
			var cap_k: String = attr_key
			m_btn.pressed.connect(func() -> void:
				var cur_v: int = int(working.get(cap_k, 0))
				if cur_v > 0:
					working[cap_k] = cur_v - 1
					_rebuild_panel_contents(player_id)
			)
			row.add_child(m_btn)
			_register_button(state, m_btn)

			var p_btn: Button = Button.new()
			p_btn.text = "+"
			p_btn.disabled = rem_pts <= 0
			p_btn.pressed.connect(func() -> void:
				working[cap_k] = int(working.get(cap_k, 0)) + 1
				_rebuild_panel_contents(player_id)
			)
			row.add_child(p_btn)
			_register_button(state, p_btn)
		elif int(profile.get("unspent_stat_points")) > 0:
			var spend_btn: Button = Button.new()
			spend_btn.text = "+1"
			var cap_k: String = attr_key
			spend_btn.pressed.connect(func() -> void:
				var unspent: int = int(profile.get("unspent_stat_points"))
				if unspent > 0:
					live_attrs[cap_k] = int(live_attrs.get(cap_k, 0)) + 1
					profile.set("unspent_stat_points", unspent - 1)
					_init_character_working_attrs(state, profile)
					state["status"] = "Allocated +1 %s." % Terms.attribute_display_name(cap_k)
					stats_updated.emit(player_id)
					_rebuild_panel_contents(player_id)
			)
			row.add_child(spend_btn)
			_register_button(state, spend_btn)

	if can_redist:
		var apply_row: HBoxContainer = HBoxContainer.new()
		content.add_child(apply_row)
		var apply_btn: Button = Button.new()
		apply_btn.text = "Apply Attributes"
		apply_btn.pressed.connect(func() -> void:
			if CharacterProgression.redistribute_stats(profile, working):
				state["status"] = "Attributes updated."
				stats_updated.emit(player_id)
				_rebuild_panel_contents(player_id)
		)
		apply_row.add_child(apply_btn)
		_register_button(state, apply_btn)

	if is_guest:
		var leave_btn: Button = Button.new()
		leave_btn.name = "LeavePartyButton_P%d" % player_id
		leave_btn.text = "Leave Party (Save Guest & Exit)"
		leave_btn.pressed.connect(func() -> void:
			close_for_player(player_id)
			leave_party_requested.emit(player_id)
		)
		content.add_child(leave_btn)
		_register_button(state, leave_btn)


func _build_abilities_body(player_id: int, state: Dictionary, profile: RefCounted, content: VBoxContainer) -> void:
	if _ability_roll_system == null:
		return
	var tab: int = clampi(int(state.get("tab", 0)), 0, 1)
	var cur_zone: Terms.ZoneId = int(profile.get("current_zone")) as Terms.ZoneId
	var can_swap: bool = _ability_roll_system.can_change_loadout(profile)
	var pending_swap_id: String = str(state.get("pending_swap_id", ""))

	if not pending_swap_id.is_empty():
		var ab_def: CombatTypes.AbilityDef = CombatTypes.get_ability(pending_swap_id)
		var swap_lbl: Label = Label.new()
		swap_lbl.text = "New Ability Discovered: %s — One-time Zone Swap:" % (ab_def.display_name if ab_def != null else pending_swap_id)
		swap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(swap_lbl)
		var is_act: bool = ab_def != null and not ab_def.is_passive
		var slot_count: int = AbilityRollSystem.MAX_ACTIVE_SLOTS if is_act else AbilityRollSystem.MAX_PASSIVE_SLOTS
		for s_idx: int in range(slot_count):
			var cap_s: int = s_idx
			var s_btn: Button = Button.new()
			s_btn.text = "Equip in Slot %d" % (s_idx + 1)
			s_btn.pressed.connect(func() -> void:
				_ability_roll_system.equip_ability(profile, pending_swap_id, cap_s, true)
				state["pending_swap_id"] = ""
				state["status"] = "Equipped %s." % pending_swap_id
				ability_updated.emit(player_id)
				_rebuild_panel_contents(player_id)
			)
			content.add_child(s_btn)
			_register_button(state, s_btn)
		var keep_btn: Button = Button.new()
		keep_btn.text = "Keep Current Loadout"
		keep_btn.pressed.connect(func() -> void:
			state["pending_swap_id"] = ""
			_rebuild_panel_contents(player_id)
		)
		content.add_child(keep_btn)
		_register_button(state, keep_btn)
		return

	if tab == 0:
		var opts: Array = state.get("roll_options", []) as Array
		var ws: Node = _autoload("WorldState")
		var pending: int = int(ws.call("get_pending_ability_roll_count", player_id)) if ws != null else 0
		if opts.is_empty() and pending > 0:
			var open_roll_btn: Button = Button.new()
			open_roll_btn.text = "Open Pending Ability Roll (%d ready)" % pending
			open_roll_btn.pressed.connect(func() -> void:
				state["roll_options"] = _ability_roll_system.open_ability_roll(profile)
				_rebuild_panel_contents(player_id)
			)
			content.add_child(open_roll_btn)
			_register_button(state, open_roll_btn)
			return
		if opts.is_empty():
			var none_lbl: Label = Label.new()
			none_lbl.text = "No pending Ability Rolls. Earn rolls by leveling up, quests, or Zone completion."
			none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			content.add_child(none_lbl)
			return
		for opt_val: Variant in opts:
			var opt: Dictionary = opt_val as Dictionary
			var ab_id: String = str(opt.get("ability_id", ""))
			var b: Button = Button.new()
			b.text = "%s — %s (Lv.%d -> Lv.%d)" % [
				str(opt.get("display_name", ab_id)),
				"Upgrade" if bool(opt.get("is_upgrade", false)) else "New",
				int(opt.get("current_level", 0)),
				int(opt.get("next_level", 1)),
			]
			b.pressed.connect(func() -> void:
				var res: Dictionary = _ability_roll_system.select_roll_option(profile, ab_id)
				state["roll_options"] = [] as Array[Dictionary]
				if bool(res.get("can_swap_in_zone", false)):
					state["pending_swap_id"] = ab_id
				state["status"] = "Selected %s!" % str(opt.get("display_name", ab_id))
				ability_updated.emit(player_id)
				_rebuild_panel_contents(player_id)
			)
			content.add_child(b)
			_register_button(state, b)
		var tokens: int = int(profile.get("reroll_tokens"))
		if tokens > 0:
			var rr_btn: Button = Button.new()
			rr_btn.text = "Reroll Options (%d Tokens)" % tokens
			rr_btn.pressed.connect(func() -> void:
				var typed_prev: Array[Dictionary] = []
				for o: Variant in opts:
					if o is Dictionary:
						typed_prev.append(o as Dictionary)
				var fresh: Array[Dictionary] = _ability_roll_system.reroll_options(profile, typed_prev)
				if not fresh.is_empty():
					state["roll_options"] = fresh
				_rebuild_panel_contents(player_id)
			)
			content.add_child(rr_btn)
			_register_button(state, rr_btn)
	else:
		# Library & Loadout
		var lock_lbl: Label = Label.new()
		lock_lbl.text = "Loadout editable in Main Zone (%s)." % ("Unlocked" if can_swap else "Locked in %s" % Terms.zone_name(cur_zone))
		content.add_child(lock_lbl)
		var act_ids: Array = profile.get("active_ability_ids") as Array
		var pas_ids: Array = profile.get("passive_ability_ids") as Array
		var eq_lbl: Label = Label.new()
		eq_lbl.text = "Equipped Active (2): %s\nEquipped Passive (3): %s" % [str(act_ids), str(pas_ids)]
		eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(eq_lbl)

		var lib: Array = profile.get("ability_library") as Array
		for ab_val: Variant in lib:
			var ab_id: String = str(ab_val)
			var ab_def: CombatTypes.AbilityDef = CombatTypes.get_ability(ab_id)
			if ab_def == null:
				continue
			var row: HBoxContainer = HBoxContainer.new()
			content.add_child(row)
			var lbl: Label = Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s (%s, Lv.%d)" % [
				ab_def.display_name,
				"Passive" if ab_def.is_passive else "Active",
				int(profile.call("get_ability_level", ab_id)),
			]
			row.add_child(lbl)
			if can_swap:
				var max_slots: int = AbilityRollSystem.MAX_PASSIVE_SLOTS if ab_def.is_passive else AbilityRollSystem.MAX_ACTIVE_SLOTS
				for s_idx: int in range(max_slots):
					var cap_s: int = s_idx
					var eq_btn: Button = Button.new()
					eq_btn.text = "Slot %d" % (s_idx + 1)
					eq_btn.pressed.connect(func() -> void:
						_ability_roll_system.equip_ability(profile, ab_id, cap_s, false)
						state["status"] = "Equipped %s in Slot %d." % [ab_def.display_name, cap_s + 1]
						ability_updated.emit(player_id)
						_rebuild_panel_contents(player_id)
					)
					row.add_child(eq_btn)
					_register_button(state, eq_btn)
