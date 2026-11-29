class_name InventoryShopUI
extends CanvasLayer
## Modern medieval-fantasy UI for Equipment & Regular Inventory, Materials
## Inventory, Merchant (Buy / Sell / Upgrade / Potion Refill), and 10-slot Bank.

signal ui_closed
signal item_action_performed(action: String, details: Dictionary)

enum TabIndex {
	EQUIPMENT_BAG = 0,
	MATERIALS = 1,
	MERCHANT = 2,
	BANK = 3,
}

const COLOR_BACKDROP: Color = Color(0.05, 0.04, 0.03, 0.72)
const COLOR_PANEL_BG: Color = Color(0.14, 0.10, 0.08, 0.96)
const COLOR_CARD_BG: Color = Color(0.20, 0.15, 0.11, 0.94)
const COLOR_BORDER: Color = Color(0.84, 0.68, 0.34, 0.88)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.78, 0.72, 0.62)
const COLOR_GOLD: Color = Color(0.96, 0.78, 0.32)
const COLOR_GOOD: Color = Color(0.42, 0.88, 0.48)
const COLOR_WARN: Color = Color(0.94, 0.42, 0.34)

var inventory_manager: InventoryManager = InventoryManager.new()
var merchant_system: MerchantSystem = MerchantSystem.new()

var _active_profile: RefCounted = null
var _current_tab: int = TabIndex.EQUIPMENT_BAG
var _current_merchant_type: String = "main_zone_merchant"
var _current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
var _is_open: bool = false
var _status_message: String = ""
var _drop_position_getter: Callable = Callable()
var _preserve_focus_on_refresh: bool = false
var _last_focus_idx: int = 0

var _root: Control
var _backdrop: ColorRect
var _main_panel: PanelContainer
var _title_label: Label
var _gold_label: Label
var _status_label: Label
var _tab_buttons: Array[Button] = []
var _content_box: VBoxContainer
var _scroll: ScrollContainer
var _close_btn: Button
var _prompt_bar: HBoxContainer


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_shell()
	visible = _is_open
	if _is_open:
		refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_ui()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_tab_prev"):
		var prev_idx: int = (_current_tab - 1 + 4) % 4 if ControllerUIHelper.should_wrap_focus() else maxi(0, _current_tab - 1)
		select_tab(prev_idx)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_tab_next"):
		var next_idx: int = (_current_tab + 1) % 4 if ControllerUIHelper.should_wrap_focus() else mini(3, _current_tab + 1)
		select_tab(next_idx)
		get_viewport().set_input_as_handled()


func _get_coop() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("CoopSession")
	return InventoryManager._autoload("CoopSession")


func set_managers(inv_mgr: InventoryManager, merch_sys: MerchantSystem) -> void:
	if inv_mgr != null:
		inventory_manager = inv_mgr
	if merch_sys != null:
		merchant_system = merch_sys
	if is_node_ready() and _is_open:
		refresh_ui()


func set_drop_position_getter(cb: Callable) -> void:
	_drop_position_getter = cb


func _resolve_drop_position() -> Vector3:
	if _drop_position_getter.is_valid() and _active_profile != null:
		var pos_val: Variant = _drop_position_getter.call(int(_active_profile.get("player_id")))
		if pos_val is Vector3:
			return pos_val as Vector3
	return Vector3.ZERO


func _refresh_preserving_focus() -> void:
	_preserve_focus_on_refresh = true
	if is_inside_tree() and _content_box != null:
		var focus_owner: Control = get_viewport().gui_get_focus_owner()
		if focus_owner != null:
			var focusables: Array[Control] = ControllerUIHelper.find_focusables(_content_box)
			var idx: int = focusables.find(focus_owner)
			if idx >= 0:
				_last_focus_idx = idx
	refresh_ui()


func is_open() -> bool:
	return _is_open


func get_current_tab() -> int:
	return _current_tab


func open_ui(
	profile: RefCounted = null,
	initial_tab: int = TabIndex.EQUIPMENT_BAG,
	merchant_type: String = "main_zone_merchant",
	current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> void:
	_active_profile = profile
	if _active_profile == null:
		var coop: Node = _get_coop()
		if coop != null:
			var all_players: Array = coop.call("get_all_players") as Array
			if not all_players.is_empty():
				_active_profile = all_players[0] as RefCounted
	_current_tab = clampi(initial_tab, TabIndex.EQUIPMENT_BAG, TabIndex.BANK)
	_current_merchant_type = merchant_type
	_current_zone = current_zone
	_status_message = ""
	_preserve_focus_on_refresh = false
	_last_focus_idx = 0
	_is_open = true
	visible = true
	if is_node_ready():
		refresh_ui()


func close_ui() -> void:
	_is_open = false
	visible = false
	ui_closed.emit()


func select_tab(tab_idx: int) -> void:
	_current_tab = clampi(tab_idx, TabIndex.EQUIPMENT_BAG, TabIndex.BANK)
	_status_message = ""
	_preserve_focus_on_refresh = false
	_last_focus_idx = 0
	if is_node_ready():
		refresh_ui()


func _build_shell() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	_root.add_child(_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(920.0, 560.0)
	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_PANEL_BG, COLOR_BORDER, 2))
	center.add_child(_main_panel)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(outer_vbox)

	# Header bar
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	outer_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = "Adventurer's Pack & Market"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 20)
	_title_label.add_theme_color_override("font_color", COLOR_CREAM)
	header.add_child(_title_label)

	_gold_label = Label.new()
	_gold_label.text = "Gold: 0g"
	_gold_label.add_theme_font_size_override("font_size", 16)
	_gold_label.add_theme_color_override("font_color", COLOR_GOLD)
	header.add_child(_gold_label)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.pressed.connect(close_ui)
	header.add_child(_close_btn)

	# Tab strip
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	outer_vbox.add_child(tab_bar)

	var tab_names: Array[String] = [
		"Equipment & Bag",
		"Materials",
		"Merchant",
		"Bank (10 Slots)",
	]
	_tab_buttons.clear()
	for i: int in range(tab_names.size()):
		var btn: Button = Button.new()
		btn.text = tab_names[i]
		btn.toggle_mode = true
		btn.pressed.connect(func() -> void: select_tab(i))
		tab_bar.add_child(btn)
		_tab_buttons.append(btn)

	# Scrollable body
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	outer_vbox.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content_box)

	# Footer status line
	_status_label = Label.new()
	_status_label.text = ""
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", COLOR_GOOD)
	outer_vbox.add_child(_status_label)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Select"},
		{"action": "ui_tabs", "label": "Switch Tab"},
		{"action": "ui_cancel", "label": "Close"},
	])
	outer_vbox.add_child(_prompt_bar)


func _clear_content() -> void:
	if _content_box == null:
		return
	for child: Node in _content_box.get_children():
		_content_box.remove_child(child)
		child.queue_free()


func refresh_ui() -> void:
	if not is_node_ready():
		return
	for i: int in range(_tab_buttons.size()):
		_tab_buttons[i].button_pressed = (i == _current_tab)

	if _active_profile == null:
		_title_label.text = "Adventurer's Pack & Market"
		_gold_label.text = "Gold: 0g"
		_clear_content()
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No active character selected."
		empty_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		_content_box.add_child(empty_lbl)
		return

	_title_label.text = "%s — %s" % [str(_active_profile.get("display_name")), Terms.zone_name(_current_zone)]
	_gold_label.text = "Gold: %dg | Tokens: %d | Potions: %d/%d" % [
		int(_active_profile.get("gold")),
		int(_active_profile.get("reroll_tokens")),
		int(_active_profile.get("potion_charges")),
		int(_active_profile.get("max_potion_charges")),
	]
	_status_label.text = _status_message

	_clear_content()
	match _current_tab:
		TabIndex.EQUIPMENT_BAG:
			_build_equipment_and_bag_tab()
		TabIndex.MATERIALS:
			_build_materials_tab()
		TabIndex.MERCHANT:
			_build_merchant_tab()
		TabIndex.BANK:
			_build_bank_tab()
	_apply_controller_focus()


func _apply_controller_focus() -> void:
	if not _is_open or not is_inside_tree():
		return
	ControllerUIHelper.apply_focus_visuals_recursive(_main_panel)
	var tab_controls: Array[Control] = []
	for tb: Button in _tab_buttons:
		tab_controls.append(tb)
	ControllerUIHelper.wire_focus_chain(tab_controls, ControllerUIHelper.should_wrap_focus(), false)
	var focusables: Array[Control] = ControllerUIHelper.find_focusables(_content_box)
	if not focusables.is_empty():
		var target_idx: int = clampi(_last_focus_idx, 0, focusables.size() - 1) if _preserve_focus_on_refresh else 0
		_preserve_focus_on_refresh = false
		var target: Control = focusables[target_idx]
		target.grab_focus()
		(func() -> void:
			if is_instance_valid(target) and target.is_inside_tree() and target.is_visible_in_tree():
				target.grab_focus()
		).call_deferred()
		return
	_preserve_focus_on_refresh = false
	if _current_tab < _tab_buttons.size():
		var tb: Button = _tab_buttons[_current_tab]
		tb.grab_focus()
		(func() -> void:
			if is_instance_valid(tb) and tb.is_inside_tree() and tb.is_visible_in_tree():
				tb.grab_focus()
		).call_deferred()


func _build_equipment_and_bag_tab() -> void:
	_add_section_header("Equipped Gear")
	var equipped: Dictionary = inventory_manager.get_all_equipped_items(_active_profile)
	for slot_val: int in range(int(Terms.EquipmentSlot.WEAPON), int(Terms.EquipmentSlot.ACCESSORY) + 1):
		var slot_enum: Terms.EquipmentSlot = slot_val as Terms.EquipmentSlot
		var slot_name: String = Terms.equipment_slot_name(slot_enum)
		var item: GearItem = equipped.get(slot_enum, null) as GearItem
		if item == null:
			var empty_row: HBoxContainer = _add_card_row()
			var lbl: Label = Label.new()
			lbl.text = "%s: [Empty]" % slot_name
			lbl.add_theme_color_override("font_color", COLOR_MUTED)
			empty_row.add_child(lbl)
		else:
			var row: HBoxContainer = _add_gear_row(item, "%s: " % slot_name)
			var unequip_btn: Button = Button.new()
			unequip_btn.text = "Unequip"
			unequip_btn.pressed.connect(func() -> void:
				var ok: bool = inventory_manager.unequip_slot(_active_profile, slot_enum)
				_status_message = "Unequipped %s." % item.display_name if ok else "Regular Inventory is full!"
				item_action_performed.emit("unequip", {"slot": int(slot_enum), "success": ok})
				_refresh_preserving_focus()
			)
			row.add_child(unequip_btn)

	var bonuses: Dictionary = inventory_manager.compute_gear_stat_bonuses(_active_profile)
	var passives: Array[Dictionary] = inventory_manager.get_active_equipment_passives(_active_profile)
	_add_section_header("Gear Stat Bonuses & Equipment Passive Effects (Separate from Passive Abilities)")
	var summary_lbl: Label = Label.new()
	summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	var stat_parts: Array[String] = []
	for k: Variant in bonuses.keys():
		stat_parts.append("%s +%s" % [str(k).replace("_", " ").capitalize(), str(bonuses[k])])
	var passive_parts: Array[String] = []
	for p: Dictionary in passives:
		passive_parts.append("%s (%s)" % [str(p.get("name", "Effect")), str(p.get("description", ""))])
	summary_lbl.text = "Stats: %s\nEquipment Passives: %s" % [
		", ".join(stat_parts) if not stat_parts.is_empty() else "None",
		" | ".join(passive_parts) if not passive_parts.is_empty() else "None",
	]
	_content_box.add_child(summary_lbl)

	var used: int = inventory_manager.get_used_slots(_active_profile)
	var cap: int = inventory_manager.get_capacity(_active_profile)
	_add_section_header("Regular Inventory (%d / %d Slots)" % [used, cap])
	var items: Array[GearItem] = inventory_manager.get_inventory_items(_active_profile)
	if items.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "Your Regular Inventory is empty."
		none_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		_content_box.add_child(none_lbl)
	else:
		for item: GearItem in items:
			var row: HBoxContainer = _add_gear_row(item)
			var equip_btn: Button = Button.new()
			equip_btn.text = "Equip"
			equip_btn.pressed.connect(func() -> void:
				var ok: bool = inventory_manager.equip_item(_active_profile, item.uid)
				_status_message = "Equipped %s." % item.display_name if ok else "Unable to equip item."
				item_action_performed.emit("equip", {"uid": item.uid, "success": ok})
				_refresh_preserving_focus()
			)
			row.add_child(equip_btn)

			var scrap_btn: Button = Button.new()
			scrap_btn.text = "Scrap"
			scrap_btn.pressed.connect(func() -> void:
				var mats: Dictionary = inventory_manager.scrap_item(_active_profile, item.uid)
				_status_message = "Scrapped %s -> %s" % [item.display_name, str(mats)]
				item_action_performed.emit("scrap", {"uid": item.uid, "materials": mats})
				_refresh_preserving_focus()
			)
			row.add_child(scrap_btn)

			var drop_btn: Button = Button.new()
			drop_btn.text = "Drop Item"
			drop_btn.pressed.connect(func() -> void:
				var drop_pos: Vector3 = _resolve_drop_position()
				var dropped: Dictionary = inventory_manager.drop_item_from_inventory(_active_profile, item.uid, drop_pos)
				_status_message = "Dropped %s on the ground for teammates." % item.display_name if not dropped.is_empty() else "Could not drop item."
				item_action_performed.emit("drop", dropped)
				_refresh_preserving_focus()
			)
			row.add_child(drop_btn)


func _build_materials_tab() -> void:
	_add_section_header("Materials Inventory (Capacity: Unlimited)")
	var mats_inv: Dictionary = _active_profile.get("materials_inventory") as Dictionary
	if mats_inv.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No crafting ingredients stored yet."
		empty_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		_content_box.add_child(empty_lbl)
		return
	var keys: Array = mats_inv.keys()
	keys.sort()
	for k: Variant in keys:
		var mat_id: String = str(k)
		var count: int = int(mats_inv[k])
		var row: HBoxContainer = _add_card_row()
		var lbl: Label = Label.new()
		lbl.text = "%s x%d" % [mat_id.replace("_", " ").capitalize(), count]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_color_override("font_color", COLOR_CREAM)
		row.add_child(lbl)

		var drop_btn: Button = Button.new()
		drop_btn.text = "Drop 1"
		drop_btn.pressed.connect(func() -> void:
			var drop_pos: Vector3 = _resolve_drop_position()
			var dropped: Dictionary = inventory_manager.drop_material_from_inventory(_active_profile, mat_id, 1, drop_pos)
			_status_message = "Dropped 1x %s." % mat_id if not dropped.is_empty() else "Drop failed."
			item_action_performed.emit("drop_material", dropped)
			_refresh_preserving_focus()
		)
		row.add_child(drop_btn)


func _build_merchant_tab() -> void:
	var selector_row: HBoxContainer = HBoxContainer.new()
	selector_row.add_theme_constant_override("separation", 6)
	_content_box.add_child(selector_row)
	var merch_types: Array[Array] = [
		["main_zone_merchant", "Main Zone"],
		["blacksmith", "Blacksmith"],
		["caravan_merchant", "Caravan Camp"],
		["wild_merchant", "Wild Peddler"],
	]
	for pair: Array in merch_types:
		var m_id: String = str(pair[0])
		var m_btn: Button = Button.new()
		m_btn.text = str(pair[1])
		m_btn.toggle_mode = true
		m_btn.button_pressed = (_current_merchant_type == m_id)
		m_btn.pressed.connect(func() -> void:
			_current_merchant_type = m_id
			refresh_ui()
		)
		selector_row.add_child(m_btn)

	var stock: Dictionary = merchant_system.get_merchant_stock(_current_merchant_type)
	var loc_type: String = str(stock.get("location_type", "main_zone"))
	var potion_price: int = int(stock.get("potion_price_per_charge", MerchantSystem.POTION_PRICE_MAIN_ZONE))

	_add_section_header("%s — Healing Potions (%dg / charge)" % [str(stock.get("title", "Merchant")), potion_price])
	var potion_row: HBoxContainer = _add_card_row()
	var potion_lbl: Label = Label.new()
	potion_lbl.text = "Potion Charges: %d / %d (%dg per charge)" % [
		int(_active_profile.get("potion_charges")),
		int(_active_profile.get("max_potion_charges")),
		potion_price,
	]
	potion_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	potion_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	potion_row.add_child(potion_lbl)
	var refill_btn: Button = Button.new()
	refill_btn.text = "Refill Potions"
	refill_btn.pressed.connect(func() -> void:
		var res: Dictionary = merchant_system.refill_potions(_active_profile, loc_type)
		_status_message = "Refilled %d charge(s) for %dg." % [int(res.get("charges_added", 0)), int(res.get("gold_spent", 0))] if bool(res.get("success", false)) else "Cannot refill: %s" % str(res.get("reason", ""))
		item_action_performed.emit("refill_potions", res)
		_refresh_preserving_focus()
	)
	potion_row.add_child(refill_btn)

	_add_section_header("Buy Gear & Reroll Tokens")
	var gear_stock: Array = stock.get("gear", []) as Array
	for idx: int in range(gear_stock.size()):
		var entry: Dictionary = gear_stock[idx] as Dictionary
		var item: GearItem = GearItem.from_dict(entry["item"] as Dictionary)
		var price: int = int(entry.get("price", 20))
		var row: HBoxContainer = _add_gear_row(item)
		var buy_btn: Button = Button.new()
		buy_btn.text = "Buy (%dg)" % price
		buy_btn.pressed.connect(func() -> void:
			var res: Dictionary = merchant_system.buy_gear(_active_profile, _current_merchant_type, idx, inventory_manager)
			_status_message = "Purchased %s for %dg." % [item.display_name, price] if bool(res.get("success", false)) else "Purchase failed: %s" % str(res.get("reason", ""))
			item_action_performed.emit("buy_gear", res)
			_refresh_preserving_focus()
		)
		row.add_child(buy_btn)

	var tokens_avail: int = int(stock.get("reroll_tokens", 0))
	var token_price: int = int(stock.get("reroll_token_price", MerchantSystem.REROLL_TOKEN_PRICE))
	if tokens_avail > 0:
		var tok_row: HBoxContainer = _add_card_row()
		var tok_lbl: Label = Label.new()
		tok_lbl.text = "Reroll Token (Stock: %d) — %dg" % [tokens_avail, token_price]
		tok_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tok_lbl.add_theme_color_override("font_color", COLOR_GOLD)
		tok_row.add_child(tok_lbl)
		var tok_btn: Button = Button.new()
		tok_btn.text = "Buy Token"
		tok_btn.pressed.connect(func() -> void:
			var res: Dictionary = merchant_system.buy_reroll_token(_active_profile, _current_merchant_type, 1)
			_status_message = "Purchased Reroll Token!" if bool(res.get("success", false)) else "Failed: %s" % str(res.get("reason", ""))
			item_action_performed.emit("buy_token", res)
			refresh_ui()
		)
		tok_row.add_child(tok_btn)

	_add_section_header("Upgrade Gear (100% Success — Never Fails)")
	var upgradables: Array[GearItem] = []
	var eq_map: Dictionary = inventory_manager.get_all_equipped_items(_active_profile)
	for eq_item: Variant in eq_map.values():
		if eq_item is GearItem and (eq_item as GearItem).can_upgrade():
			upgradables.append(eq_item as GearItem)
	for bag_item: GearItem in inventory_manager.get_inventory_items(_active_profile):
		if bag_item.can_upgrade():
			upgradables.append(bag_item)

	if upgradables.is_empty():
		var no_up: Label = Label.new()
		no_up.text = "No gear currently eligible for upgrade."
		no_up.add_theme_color_override("font_color", COLOR_MUTED)
		_content_box.add_child(no_up)
	else:
		for up_item: GearItem in upgradables:
			var cost: Dictionary = up_item.get_upgrade_cost()
			var row: HBoxContainer = _add_gear_row(up_item)
			var up_btn: Button = Button.new()
			up_btn.text = "Upgrade (%dg)" % int(cost.get("gold", 0))
			up_btn.pressed.connect(func() -> void:
				var res: Dictionary = merchant_system.upgrade_gear(_active_profile, up_item.uid, inventory_manager, _current_merchant_type)
				_status_message = "Upgraded %s to +%d/%d!" % [up_item.display_name, int(res.get("new_level", 0)), int(res.get("max_level", 1))] if bool(res.get("success", false)) else "Upgrade blocked: %s" % str(res.get("reason", ""))
				item_action_performed.emit("upgrade", res)
				_refresh_preserving_focus()
			)
			row.add_child(up_btn)

	_add_section_header("Sell Gear from Bag")
	for sell_item: GearItem in inventory_manager.get_inventory_items(_active_profile):
		var row: HBoxContainer = _add_gear_row(sell_item)
		var sell_val: int = merchant_system.get_sell_price(sell_item)
		var sell_btn: Button = Button.new()
		sell_btn.text = "Sell (+%dg)" % sell_val
		sell_btn.pressed.connect(func() -> void:
			var gained: int = merchant_system.sell_gear(_active_profile, sell_item.uid, inventory_manager)
			_status_message = "Sold %s for %dg." % [sell_item.display_name, gained] if gained > 0 else "Sell failed."
			item_action_performed.emit("sell", {"uid": sell_item.uid, "gold": gained})
			_refresh_preserving_focus()
		)
		row.add_child(sell_btn)


func _build_bank_tab() -> void:
	var in_main_zone: bool = (_current_zone == Terms.ZoneId.MAIN_ZONE)
	var coop: Node = _get_coop()
	var shared_bank: Array = (coop.get("shared_bank") as Array) if coop != null else []

	_add_section_header("Shared Bank (%d / %d Shared Slots — Main Zone Only)" % [
		shared_bank.size(),
		InventoryManager.MAX_BANK_SLOTS,
	])
	if not in_main_zone:
		var warn_lbl: Label = Label.new()
		warn_lbl.text = "Bank access is only available in the Main Zone."
		warn_lbl.add_theme_color_override("font_color", COLOR_WARN)
		_content_box.add_child(warn_lbl)

	for i: int in range(InventoryManager.MAX_BANK_SLOTS):
		if i < shared_bank.size():
			var item: GearItem = GearItem.from_dict(shared_bank[i] as Dictionary)
			var row: HBoxContainer = _add_gear_row(item, "Slot %d: " % (i + 1))
			var w_btn: Button = Button.new()
			w_btn.text = "Withdraw"
			w_btn.disabled = not in_main_zone
			w_btn.pressed.connect(func() -> void:
				var ok: bool = inventory_manager.withdraw_from_bank(_active_profile, i, _current_zone)
				_status_message = "Withdrew %s from Bank." % item.display_name if ok else "Cannot withdraw item."
				item_action_performed.emit("bank_withdraw", {"slot": i, "success": ok})
				refresh_ui()
			)
			row.add_child(w_btn)
		else:
			var empty_row: HBoxContainer = _add_card_row()
			var empty_lbl: Label = Label.new()
			empty_lbl.text = "Slot %d: [Empty Shared Slot]" % (i + 1)
			empty_lbl.add_theme_color_override("font_color", COLOR_MUTED)
			empty_row.add_child(empty_lbl)

	_add_section_header("Deposit from Regular Inventory")
	for dep_item: GearItem in inventory_manager.get_inventory_items(_active_profile):
		var row: HBoxContainer = _add_gear_row(dep_item)
		var dep_btn: Button = Button.new()
		dep_btn.text = "Deposit"
		dep_btn.disabled = not in_main_zone
		dep_btn.pressed.connect(func() -> void:
			var ok: bool = inventory_manager.deposit_to_bank(_active_profile, dep_item.uid, _current_zone)
			_status_message = "Deposited %s to Shared Bank." % dep_item.display_name if ok else "Deposit failed (Bank full or outside Main Zone)."
			item_action_performed.emit("bank_deposit", {"uid": dep_item.uid, "success": ok})
			refresh_ui()
		)
		row.add_child(dep_btn)


func _add_section_header(text: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_content_box.add_child(lbl)


func _add_card_row(border_color: Color = Color(0.55, 0.44, 0.28, 0.7)) -> HBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CARD_BG, border_color, 1))
	_content_box.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	return row


func _add_gear_row(item: GearItem, prefix: String = "") -> HBoxContainer:
	var rarity_col: Color = Terms.gear_rarity_color(item.rarity)
	var row: HBoxContainer = _add_card_row(rarity_col)

	var badge_lbl: Label = Label.new()
	badge_lbl.text = GearItem.get_rarity_badge(item.rarity)
	badge_lbl.add_theme_font_size_override("font_size", 12)
	badge_lbl.add_theme_color_override("font_color", rarity_col)
	row.add_child(badge_lbl)

	var info_lbl: Label = Label.new()
	var upgrade_text: String = "Cosmetic" if item.is_cosmetic_only else "+%d/%d" % [item.upgrade_level, item.max_upgrade_level]
	var stat_parts: Array[String] = []
	if not item.is_cosmetic_only:
		var eff_stats: Dictionary = item.get_effective_stats()
		for sk: Variant in eff_stats.keys():
			stat_parts.append("%s +%s" % [str(sk).replace("_", " ").capitalize(), str(eff_stats[sk])])
	var stat_text: String = " [%s]" % ", ".join(stat_parts) if not stat_parts.is_empty() else ""
	var passive_text: String = ""
	if not item.equipment_passive.is_empty():
		passive_text = " | Passive: %s" % str(item.equipment_passive.get("name", "Effect"))
	info_lbl.text = "%s%s (%s)%s%s" % [prefix, item.display_name, upgrade_text, stat_text, passive_text]
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	row.add_child(info_lbl)
	return row


func _make_panel_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb
