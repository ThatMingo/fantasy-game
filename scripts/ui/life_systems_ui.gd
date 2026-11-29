class_name LifeSystemsUI
extends CanvasLayer
## Multi-tab Main Zone hub UI for Crafting, Stitching Shop, Homes & Personal
## Storage, Guild Contracts, and Training Stats. Supports mouse, keyboard, and
## controller navigation as well as deterministic headless testing.

signal ui_closed
signal tab_changed(tab_index: int)
signal action_performed(action: String, result: Dictionary)

enum TabIndex {
	CRAFTING = 0,
	STITCHING = 1,
	HOUSING = 2,
	GUILD_CONTRACTS = 3,
	TRAINING_STATS = 4,
}

const TAB_TITLES: Array[String] = [
	"Crafting",
	"Stitching Shop",
	"Homes & Personal Storage",
	"Guild Contracts",
	"Training Stats",
]

const COLOR_BACKDROP: Color = Color(0.05, 0.04, 0.03, 0.74)
const COLOR_PANEL_BG: Color = Color(0.14, 0.10, 0.08, 0.96)
const COLOR_CARD_BG: Color = Color(0.20, 0.15, 0.11, 0.94)
const COLOR_BORDER: Color = Color(0.84, 0.68, 0.34, 0.88)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.78, 0.72, 0.62)
const COLOR_GOLD: Color = Color(0.96, 0.78, 0.32)
const COLOR_GOOD: Color = Color(0.42, 0.88, 0.48)
const COLOR_WARN: Color = Color(0.94, 0.42, 0.34)

var crafting_system: CraftingSystem = CraftingSystem.new()
var stitching_shop: StitchingShop = StitchingShop.new()
var housing_system: HousingSystem = HousingSystem.new()
var guild_system: GuildSystem = GuildSystem.new()
var arena_training_system: ArenaTrainingSystem = ArenaTrainingSystem.new()
var inventory_manager: InventoryManager = InventoryManager.new()

var _active_profile: RefCounted = null
var _current_tab: int = TabIndex.CRAFTING
var _selected_workshop: String = "blacksmith"
var _selected_plot_id: String = HousingSystem.STARTING_HOME_ID
var _selected_guild_filter: Terms.GuildId = Terms.GuildId.NONE
var _current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
var _is_open: bool = false
var _status_message: String = ""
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
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_shell()
	var eb: Node = _get_event_bus()
	if eb != null and eb.has_signal("training_stats_updated"):
		if not eb.is_connected("training_stats_updated", _on_training_stats_updated):
			eb.connect("training_stats_updated", _on_training_stats_updated)
	visible = _is_open
	if _is_open:
		refresh_ui()


func _exit_tree() -> void:
	var eb: Node = _get_event_bus()
	if eb != null and eb.has_signal("training_stats_updated"):
		if eb.is_connected("training_stats_updated", _on_training_stats_updated):
			eb.disconnect("training_stats_updated", _on_training_stats_updated)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		close_ui()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_tab_prev"):
		var count: int = TAB_TITLES.size()
		var prev_idx: int = (_current_tab - 1 + count) % count if ControllerUIHelper.should_wrap_focus() else maxi(0, _current_tab - 1)
		select_tab(prev_idx)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_tab_next"):
		var count: int = TAB_TITLES.size()
		var next_idx: int = (_current_tab + 1) % count if ControllerUIHelper.should_wrap_focus() else mini(count - 1, _current_tab + 1)
		select_tab(next_idx)
		get_viewport().set_input_as_handled()


func _get_coop() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("CoopSession")
	return InventoryManager._autoload("CoopSession")


func _get_event_bus() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("EventBus")
	return InventoryManager._autoload("EventBus")


func set_systems(
	p_crafting: CraftingSystem = null,
	p_stitching: StitchingShop = null,
	p_housing: HousingSystem = null,
	p_guild: GuildSystem = null,
	p_arena: ArenaTrainingSystem = null
) -> void:
	if p_crafting != null:
		crafting_system = p_crafting
	if p_stitching != null:
		stitching_shop = p_stitching
	if p_housing != null:
		housing_system = p_housing
	if p_guild != null:
		guild_system = p_guild
	if p_arena != null:
		arena_training_system = p_arena
	if is_node_ready() and _is_open:
		refresh_ui()


func is_open() -> bool:
	return _is_open


func get_current_tab() -> int:
	return _current_tab


func get_tab_count() -> int:
	return TAB_TITLES.size()


func get_tab_titles() -> Array[String]:
	return TAB_TITLES.duplicate()


func get_status_message() -> String:
	return _status_message


func open_ui(
	profile: RefCounted = null,
	initial_tab: int = TabIndex.CRAFTING,
	current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE,
	initial_subselect: String = ""
) -> void:
	_active_profile = profile
	if _active_profile == null:
		var coop: Node = _get_coop()
		if coop != null:
			var all_players: Array = coop.call("get_all_players") as Array
			if not all_players.is_empty():
				_active_profile = all_players[0] as RefCounted
	if _active_profile != null:
		housing_system.ensure_starting_home(_active_profile)
	_current_tab = clampi(initial_tab, TabIndex.CRAFTING, TabIndex.TRAINING_STATS)
	_current_zone = current_zone
	if initial_subselect in CraftingSystem.WORKSHOPS:
		_selected_workshop = initial_subselect
	elif _current_tab == TabIndex.GUILD_CONTRACTS:
		var lower_sub: String = initial_subselect.to_lower()
		if lower_sub == "adventurers" or lower_sub == str(int(Terms.GuildId.ADVENTURERS_GUILD)):
			_selected_guild_filter = Terms.GuildId.ADVENTURERS_GUILD
		elif lower_sub == "merchants" or lower_sub == str(int(Terms.GuildId.MERCHANTS_GUILD)):
			_selected_guild_filter = Terms.GuildId.MERCHANTS_GUILD
		elif lower_sub == "tradesfolk" or lower_sub == str(int(Terms.GuildId.TRADESFOLK_GUILD)):
			_selected_guild_filter = Terms.GuildId.TRADESFOLK_GUILD
		elif lower_sub == "all" or lower_sub == "none" or lower_sub == str(int(Terms.GuildId.NONE)):
			_selected_guild_filter = Terms.GuildId.NONE
	_status_message = ""
	_preserve_focus_on_refresh = false
	_last_focus_idx = 0
	_is_open = true
	visible = true
	if is_node_ready():
		refresh_ui()


func select_guild_filter(guild_id: Terms.GuildId) -> void:
	_selected_guild_filter = guild_id
	if is_node_ready() and _is_open:
		refresh_ui()


func select_workshop(workshop_id: String) -> void:
	if workshop_id in CraftingSystem.WORKSHOPS:
		_selected_workshop = workshop_id
		if is_node_ready() and _is_open:
			refresh_ui()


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


func close_ui() -> void:
	_is_open = false
	visible = false
	ui_closed.emit()


func select_tab(tab_idx: int) -> void:
	var clamped: int = clampi(tab_idx, TabIndex.CRAFTING, TabIndex.TRAINING_STATS)
	var changed: bool = clamped != _current_tab
	_current_tab = clamped
	_status_message = ""
	if is_node_ready():
		refresh_ui()
	if changed:
		tab_changed.emit(_current_tab)


func _on_training_stats_updated(player_id: int, _dps: float, _total_damage: float, _crit_count: int) -> void:
	if not _is_open or _current_tab != TabIndex.TRAINING_STATS or _active_profile == null:
		return
	if int(_active_profile.get("player_id")) == player_id and is_node_ready():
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
	_main_panel.custom_minimum_size = Vector2(980.0, 600.0)
	_main_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_PANEL_BG, COLOR_BORDER, 2))
	center.add_child(_main_panel)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(outer_vbox)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	outer_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = "Capital Quarter Services"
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
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.pressed.connect(close_ui)
	header.add_child(_close_btn)

	# Tab Bar
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	outer_vbox.add_child(tab_bar)

	_tab_buttons.clear()
	for i: int in range(TAB_TITLES.size()):
		var btn: Button = Button.new()
		btn.text = TAB_TITLES[i]
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void: select_tab(i))
		tab_bar.add_child(btn)
		_tab_buttons.append(btn)

	# Scrollable Content
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	outer_vbox.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content_box)

	# Footer status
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
		_title_label.text = "Capital Quarter Services"
		_gold_label.text = "Gold: 0g"
		_clear_content()
		_add_muted_label("No active character selected.")
		return

	_title_label.text = "%s — %s (%s)" % [
		str(_active_profile.get("display_name")),
		TAB_TITLES[_current_tab],
		Terms.zone_name(_current_zone),
	]
	_gold_label.text = "Gold: %dg | Lv.%d" % [
		int(_active_profile.get("gold")),
		int(_active_profile.get("level")),
	]
	_status_label.text = _status_message

	_clear_content()
	match _current_tab:
		TabIndex.CRAFTING:
			_build_crafting_tab()
		TabIndex.STITCHING:
			_build_stitching_tab()
		TabIndex.HOUSING:
			_build_housing_tab()
		TabIndex.GUILD_CONTRACTS:
			_build_guild_tab()
		TabIndex.TRAINING_STATS:
			_build_training_tab()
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


func _build_crafting_tab() -> void:
	_add_section_header("Main Zone Workshops (Recipe-Based — Godlike Gear Cannot Be Crafted)")
	if _current_zone != Terms.ZoneId.MAIN_ZONE:
		_add_muted_label("Crafting workshops are only accessible in the Main Zone (not at Fast Travel Points).")

	var ws_row: HBoxContainer = HBoxContainer.new()
	ws_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(ws_row)
	for ws_id: String in CraftingSystem.WORKSHOPS:
		var btn: Button = Button.new()
		btn.text = ws_id.capitalize()
		btn.toggle_mode = true
		btn.button_pressed = (_selected_workshop == ws_id)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			_selected_workshop = ws_id
			refresh_ui()
		)
		ws_row.add_child(btn)

	var recipes: Array[CraftingSystem.RecipeDef] = crafting_system.get_recipes_for_workshop(_selected_workshop)
	for rec: CraftingSystem.RecipeDef in recipes:
		var card: PanelContainer = _make_card()
		_content_box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info_col: VBoxContainer = VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info_col)

		var title_lbl: Label = Label.new()
		title_lbl.text = "%s [%s | %s]" % [
			rec.display_name,
			Terms.gear_rarity_name(rec.rarity),
			rec.category.capitalize(),
		]
		title_lbl.add_theme_color_override("font_color", Terms.gear_rarity_color(rec.rarity))
		info_col.add_child(title_lbl)

		var mat_parts: Array[String] = []
		for mk: Variant in rec.ingredients.keys():
			var mat_id: String = str(mk)
			var needed: int = int(rec.ingredients[mk])
			var owned: int = inventory_manager.get_material_count(_active_profile, mat_id)
			mat_parts.append("%s %d/%d" % [mat_id.replace("_", " ").capitalize(), owned, needed])
		var sub_lbl: Label = Label.new()
		sub_lbl.text = "%s — Materials: %s" % [rec.description, ", ".join(mat_parts)]
		sub_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_col.add_child(sub_lbl)

		var is_learned: bool = crafting_system.has_learned_recipe(_active_profile, rec.id)
		if not is_learned:
			var learn_btn: Button = Button.new()
			learn_btn.text = "Learn Recipe"
			learn_btn.focus_mode = Control.FOCUS_ALL
			learn_btn.pressed.connect(func() -> void:
				var res: Dictionary = crafting_system.learn_recipe(_active_profile, rec.id)
				_status_message = "Learned %s (character-bound)." % rec.display_name if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("learn_recipe", res)
				_refresh_preserving_focus()
			)
			row.add_child(learn_btn)
		else:
			var craft_btn: Button = Button.new()
			var check: Dictionary = crafting_system.can_craft(_active_profile, rec.id, _selected_workshop, _current_zone)
			var can_do: bool = bool(check.get("can_craft", false))
			craft_btn.text = "Craft" if can_do else "Need Mats"
			craft_btn.focus_mode = Control.FOCUS_NONE if not can_do else Control.FOCUS_ALL
			craft_btn.disabled = not can_do
			craft_btn.pressed.connect(func() -> void:
				var res: Dictionary = crafting_system.craft_recipe(_active_profile, rec.id, _selected_workshop, _current_zone)
				_status_message = "Crafted %s! Added to Bag." % rec.display_name if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("craft_recipe", res)
				_refresh_preserving_focus()
			)
			row.add_child(craft_btn)


func _build_stitching_tab() -> void:
	_add_section_header("Stitching Shop (Shared Account Appearance Catalog — Same Weapon Category Required)")
	var catalog_entries: Array[Dictionary] = stitching_shop.get_catalog_entries()
	_add_muted_label("Unlocked Shared Appearances: %d" % catalog_entries.size())

	var inv_items: Array[GearItem] = inventory_manager.get_inventory_items(_active_profile)
	if inv_items.is_empty():
		_add_muted_label("Carry gear in your Regular Inventory to catalog its appearance or restyle it.")
	for item: GearItem in inv_items:
		var card: PanelContainer = _make_card()
		_content_box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (%s) — Appearance: %s" % [
			item.display_name,
			Terms.equipment_slot_name(item.slot),
			item.appearance_id,
		]
		lbl.add_theme_color_override("font_color", COLOR_CREAM)
		row.add_child(lbl)

		var cat_cost: int = StitchingShop.get_catalog_cost(item)
		var cat_btn: Button = Button.new()
		cat_btn.text = "Catalog & Destroy (%dg)" % cat_cost
		cat_btn.focus_mode = Control.FOCUS_ALL
		cat_btn.pressed.connect(func() -> void:
			var res: Dictionary = stitching_shop.catalog_appearance(_active_profile, item.uid, _current_zone)
			_status_message = "Cataloged %s!" % str(res.get("appearance_id", "")) if bool(res.get("success", false)) else str(res.get("reason", "failed"))
			action_performed.emit("catalog_appearance", res)
			_refresh_preserving_focus()
		)
		row.add_child(cat_btn)

		for entry: Dictionary in catalog_entries:
			if int(entry.get("slot", -1)) != int(item.slot):
				continue
			if item.slot == Terms.EquipmentSlot.WEAPON and int(entry.get("weapon_category", -1)) != int(item.weapon_category):
				continue
			var app_id: String = str(entry.get("appearance_id", ""))
			var app_cost: int = StitchingShop.get_apply_cost(item)
			var apply_btn: Button = Button.new()
			apply_btn.text = "Apply %s (%dg)" % [str(entry.get("display_name", app_id)), app_cost]
			apply_btn.focus_mode = Control.FOCUS_ALL
			apply_btn.pressed.connect(func() -> void:
				var res: Dictionary = stitching_shop.apply_appearance(_active_profile, item.uid, app_id, _current_zone)
				_status_message = "Applied %s!" % app_id if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("apply_appearance", res)
				_refresh_preserving_focus()
			)
			row.add_child(apply_btn)


func _build_housing_tab() -> void:
	_add_section_header("Capital Properties (Buy, Preview, Customize & Personal Storage)")
	var plots: Array[Dictionary] = housing_system.browse_properties(_active_profile)
	for pdef: Dictionary in plots:
		var pid: String = str(pdef.get("plot_id", ""))
		var owned: bool = bool(pdef.get("owned", false))
		var card: PanelContainer = _make_card()
		_content_box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var garden_txt: String = "Garden" if bool(pdef.get("has_garden", false)) else "Indoor Only"
		lbl.text = "%s [%s | %s | Limit: %d | %dg]%s" % [
			str(pdef.get("display_name", pid)),
			str(pdef.get("tier_name", "")),
			garden_txt,
			int(pdef.get("placement_limit", 12)),
			int(pdef.get("price", 0)),
			" — OWNED" if owned else "",
		]
		lbl.add_theme_color_override("font_color", COLOR_GOOD if owned else COLOR_CREAM)
		row.add_child(lbl)

		var preview_btn: Button = Button.new()
		preview_btn.text = "Preview"
		preview_btn.focus_mode = Control.FOCUS_ALL
		preview_btn.pressed.connect(func() -> void:
			var res: Dictionary = housing_system.preview_home(_active_profile, pid, _current_zone)
			_status_message = "Previewing %s (Limit %d)." % [str(res.get("display_name", pid)), int(res.get("placement_limit", 12))]
			action_performed.emit("preview_home", res)
			_refresh_preserving_focus()
		)
		row.add_child(preview_btn)

		if not owned:
			var buy_btn: Button = Button.new()
			buy_btn.text = "Buy (%dg)" % int(pdef.get("price", 0))
			buy_btn.focus_mode = Control.FOCUS_ALL
			buy_btn.pressed.connect(func() -> void:
				var res: Dictionary = housing_system.buy_home(_active_profile, pid, _current_zone)
				_status_message = "Purchased %s!" % pid if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				if bool(res.get("success", false)):
					_selected_plot_id = pid
				action_performed.emit("buy_home", res)
				_refresh_preserving_focus()
			)
			row.add_child(buy_btn)
		else:
			var select_btn: Button = Button.new()
			select_btn.text = "Manage"
			select_btn.focus_mode = Control.FOCUS_ALL
			select_btn.pressed.connect(func() -> void:
				_selected_plot_id = pid
				_refresh_preserving_focus()
			)
			row.add_child(select_btn)

			if not bool(pdef.get("is_starting_home", false)):
				var sell_btn: Button = Button.new()
				sell_btn.text = "Sell (%dg)" % int(pdef.get("sell_value", 0))
				sell_btn.focus_mode = Control.FOCUS_ALL
				sell_btn.pressed.connect(func() -> void:
					var res: Dictionary = housing_system.sell_home(_active_profile, pid, _current_zone)
					_status_message = "Sold %s!" % pid if bool(res.get("success", false)) else str(res.get("reason", "failed"))
					if bool(res.get("success", false)) and _selected_plot_id == pid:
						_selected_plot_id = HousingSystem.STARTING_HOME_ID
					action_performed.emit("sell_home", res)
					_refresh_preserving_focus()
				)
				row.add_child(sell_btn)

	if not housing_system.owns_home(_active_profile, _selected_plot_id):
		_selected_plot_id = HousingSystem.STARTING_HOME_ID

	var inst: Dictionary = housing_system.get_home_instance(_active_profile, _selected_plot_id)
	var placed_list: Array = inst.get("placed_items", []) as Array
	var limit: int = housing_system.get_placement_limit(_selected_plot_id)
	_add_section_header("Managing: %s (Placed %d/%d | Wall: %s | Floor: %s | Light: %s)" % [
		_selected_plot_id,
		placed_list.size(),
		limit,
		str(inst.get("wall_style", "")),
		str(inst.get("floor_style", "")),
		str(inst.get("lighting_style", "")),
	])

	var style_row: HBoxContainer = HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(style_row)
	var wall_btn: Button = Button.new()
	wall_btn.text = "Cycle Wall Style"
	wall_btn.focus_mode = Control.FOCUS_ALL
	wall_btn.pressed.connect(func() -> void:
		var idx: int = HousingSystem.WALL_STYLES.find(str(inst.get("wall_style", "")))
		var next_style: String = HousingSystem.WALL_STYLES[(idx + 1) % HousingSystem.WALL_STYLES.size()]
		var res: Dictionary = housing_system.set_wall_style(_active_profile, _selected_plot_id, next_style)
		_status_message = "Wall style set to %s (0 placement slots used)." % next_style
		action_performed.emit("set_wall_style", res)
		_refresh_preserving_focus()
	)
	style_row.add_child(wall_btn)

	var floor_btn: Button = Button.new()
	floor_btn.text = "Cycle Floor Style"
	floor_btn.focus_mode = Control.FOCUS_ALL
	floor_btn.pressed.connect(func() -> void:
		var idx: int = HousingSystem.FLOOR_STYLES.find(str(inst.get("floor_style", "")))
		var next_style: String = HousingSystem.FLOOR_STYLES[(idx + 1) % HousingSystem.FLOOR_STYLES.size()]
		var res: Dictionary = housing_system.set_floor_style(_active_profile, _selected_plot_id, next_style)
		_status_message = "Floor style set to %s (0 placement slots used)." % next_style
		action_performed.emit("set_floor_style", res)
		_refresh_preserving_focus()
	)
	style_row.add_child(floor_btn)

	var light_btn: Button = Button.new()
	light_btn.text = "Cycle Lighting"
	light_btn.focus_mode = Control.FOCUS_ALL
	light_btn.pressed.connect(func() -> void:
		var idx: int = HousingSystem.LIGHTING_STYLES.find(str(inst.get("lighting_style", "")))
		var next_style: String = HousingSystem.LIGHTING_STYLES[(idx + 1) % HousingSystem.LIGHTING_STYLES.size()]
		var res: Dictionary = housing_system.set_lighting_style(_active_profile, _selected_plot_id, next_style)
		_status_message = "Lighting set to %s (0 placement slots used)." % next_style
		action_performed.emit("set_lighting_style", res)
		_refresh_preserving_focus()
	)
	style_row.add_child(light_btn)

	# Placed furniture list (Remove back to Bag)
	_add_section_header("Placed Furniture (%d / %d)" % [placed_list.size(), limit])
	if placed_list.is_empty():
		_add_muted_label("No furniture placed yet. Place an item below to see it live inside your home!")
	for p_item_val: Variant in placed_list:
		if not (p_item_val is Dictionary):
			continue
		var p_item: Dictionary = p_item_val as Dictionary
		var p_uid: String = str(p_item.get("placed_uid", ""))
		var p_name: String = str(p_item.get("display_name", p_item.get("furnishing_id", "Furniture")))
		var p_card: PanelContainer = _make_card()
		_content_box.add_child(p_card)
		var p_row: HBoxContainer = HBoxContainer.new()
		p_card.add_child(p_row)
		var p_lbl: Label = Label.new()
		p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_lbl.text = "%s [%s]" % [p_name, str(p_item.get("area", "indoor")).capitalize()]
		p_lbl.add_theme_color_override("font_color", COLOR_CREAM)
		p_row.add_child(p_lbl)
		var rem_btn: Button = Button.new()
		rem_btn.text = "Remove"
		rem_btn.focus_mode = Control.FOCUS_ALL
		rem_btn.pressed.connect(func() -> void:
			var res: Dictionary = housing_system.remove_furnishing(_active_profile, _selected_plot_id, p_uid, _active_profile)
			_status_message = "Removed %s." % p_name if bool(res.get("success", false)) else str(res.get("reason", "failed"))
			action_performed.emit("remove_furnishing", res)
			_refresh_preserving_focus()
		)
		p_row.add_child(rem_btn)

	# Furniture Catalog & Bag Placement
	_add_section_header("Place Furniture (Buy or Place from Bag)")
	var bag_furn_counts: Dictionary = {}
	var raw_inv: Array = _active_profile.get("inventory") as Array
	for inv_entry: Variant in raw_inv:
		if inv_entry is Dictionary:
			var d: Dictionary = inv_entry as Dictionary
			if str(d.get("type", "")) == "furnishing":
				var fid_key: String = str(d.get("furnishing_id", d.get("template_id", "")))
				bag_furn_counts[fid_key] = int(bag_furn_counts.get(fid_key, 0)) + 1

	var has_garden: bool = bool(housing_system.get_plot_def(_selected_plot_id).get("has_garden", false))
	for furn: Dictionary in housing_system.get_furnishing_catalog():
		var f_id: String = str(furn.get("id", ""))
		var f_name: String = str(furn.get("display_name", f_id))
		var f_price: int = int(furn.get("price", 20))
		var p_area_pref: String = str(furn.get("placement_area", "indoor"))
		var target_area: String = "outdoor" if p_area_pref == "outdoor" else "indoor"
		var area_allowed: bool = (target_area == "indoor") or has_garden
		var in_bag: int = int(bag_furn_counts.get(f_id, 0))
		var f_card: PanelContainer = _make_card()
		_content_box.add_child(f_card)
		var f_row: HBoxContainer = HBoxContainer.new()
		f_row.add_theme_constant_override("separation", 8)
		f_card.add_child(f_row)
		var f_lbl: Label = Label.new()
		f_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f_lbl.text = "%s [%s | %dg]%s" % [
			f_name,
			str(furn.get("category", "furniture")).capitalize(),
			f_price,
			(" · In Bag: %d" % in_bag) if in_bag > 0 else "",
		]
		f_lbl.add_theme_color_override("font_color", COLOR_GOOD if in_bag > 0 else COLOR_CREAM)
		f_row.add_child(f_lbl)

		if in_bag > 0:
			var place_btn: Button = Button.new()
			place_btn.text = "Place from Bag" if area_allowed else "Needs Garden Plot"
			place_btn.disabled = not area_allowed
			place_btn.focus_mode = Control.FOCUS_ALL if area_allowed else Control.FOCUS_NONE
			place_btn.pressed.connect(func() -> void:
				var res: Dictionary = housing_system.place_furnishing(_active_profile, _selected_plot_id, f_id, target_area, Vector2.ZERO, _active_profile, true)
				_status_message = "Placed %s! (%d/%d)" % [f_name, int(res.get("placed_count", 0)), limit] if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("place_furnishing", res)
				_refresh_preserving_focus()
			)
			f_row.add_child(place_btn)
		else:
			var buy_furn_btn: Button = Button.new()
			buy_furn_btn.text = "Buy (%dg)" % f_price
			buy_furn_btn.focus_mode = Control.FOCUS_ALL
			buy_furn_btn.pressed.connect(func() -> void:
				var res: Dictionary = housing_system.buy_furnishing(_active_profile, f_id, _current_zone)
				_status_message = "Bought %s! Press 'Place from Bag' to place it." % f_name if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("buy_furnishing", res)
				_refresh_preserving_focus()
			)
			f_row.add_child(buy_furn_btn)

	# Personal Storage section
	var storage_res: Dictionary = housing_system.get_personal_storage(_active_profile, _active_profile, _selected_plot_id)
	var storage_items: Array = storage_res.get("items", []) as Array
	_add_section_header("Personal Storage Chest (%d stored — Shared Across All Your Homes)" % storage_items.size())
	for s_idx: int in range(storage_items.size()):
		var s_item: Dictionary = storage_items[s_idx] as Dictionary
		var s_row: HBoxContainer = HBoxContainer.new()
		_content_box.add_child(s_row)
		var s_lbl: Label = Label.new()
		s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_lbl.text = str(s_item.get("display_name", s_item.get("name", "Stored Item")))
		s_lbl.add_theme_color_override("font_color", COLOR_CREAM)
		s_row.add_child(s_lbl)
		var take_btn: Button = Button.new()
		take_btn.text = "Withdraw"
		take_btn.focus_mode = Control.FOCUS_ALL
		take_btn.pressed.connect(func() -> void:
			var res: Dictionary = housing_system.withdraw_from_personal_storage(_active_profile, _active_profile, _selected_plot_id, s_idx)
			_status_message = "Withdrew item from Personal Storage." if bool(res.get("success", false)) else str(res.get("reason", "failed"))
			action_performed.emit("withdraw_personal_storage", res)
			_refresh_preserving_focus()
		)
		s_row.add_child(take_btn)

	_add_section_header("Deposit from Bag into Personal Storage")
	var dep_count: int = 0
	for inv_entry: Variant in raw_inv:
		if not (inv_entry is Dictionary):
			continue
		var d: Dictionary = inv_entry as Dictionary
		var d_uid: String = str(d.get("uid", ""))
		if d_uid.is_empty():
			continue
		dep_count += 1
		var d_name: String = str(d.get("display_name", d.get("name", d_uid)))
		var d_row: HBoxContainer = HBoxContainer.new()
		_content_box.add_child(d_row)
		var d_lbl: Label = Label.new()
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_lbl.text = d_name
		d_lbl.add_theme_color_override("font_color", COLOR_CREAM)
		d_row.add_child(d_lbl)
		var dep_btn: Button = Button.new()
		dep_btn.text = "Deposit"
		dep_btn.focus_mode = Control.FOCUS_ALL
		dep_btn.pressed.connect(func() -> void:
			var res: Dictionary = housing_system.deposit_to_personal_storage(_active_profile, _active_profile, _selected_plot_id, d_uid)
			_status_message = "Deposited %s into Personal Storage." % d_name if bool(res.get("success", false)) else str(res.get("reason", "failed"))
			action_performed.emit("deposit_personal_storage", res)
			_refresh_preserving_focus()
		)
		d_row.add_child(dep_btn)
	if dep_count == 0:
		_add_muted_label("Bag is empty — no items available to deposit.")


func _build_guild_tab() -> void:
	_add_section_header("Main Zone Guilds (Membership is Voluntary — Professions & Crafting Always Open)")
	for g: Dictionary in guild_system.get_all_guilds():
		var gid: Terms.GuildId = int(g.get("guild_id", 0)) as Terms.GuildId
		var is_member: bool = guild_system.is_guild_member(_active_profile, gid)
		var card: PanelContainer = _make_card()
		_content_box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		card.add_child(row)
		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (%s) — %s" % [str(g.get("name", "")), str(g.get("steward", "")), str(g.get("focus", ""))]
		lbl.add_theme_color_override("font_color", COLOR_GOOD if is_member else COLOR_CREAM)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		var btn: Button = Button.new()
		btn.text = "Leave Guild" if is_member else "Join Guild"
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			var res: Dictionary = guild_system.leave_guild(_active_profile, gid) if is_member else guild_system.join_guild(_active_profile, gid)
			_status_message = "%s %s." % ["Left" if is_member else "Joined", Terms.guild_name(gid)]
			action_performed.emit("toggle_guild_membership", res)
			_refresh_preserving_focus()
		)
		row.add_child(btn)

	_add_section_header("Repeatable Guild Contracts")
	var filter_row: HBoxContainer = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	_content_box.add_child(filter_row)
	var filter_specs: Array[Array] = [
		[Terms.GuildId.NONE, "All Guilds"],
		[Terms.GuildId.ADVENTURERS_GUILD, "Adventurers"],
		[Terms.GuildId.MERCHANTS_GUILD, "Merchants"],
		[Terms.GuildId.TRADESFOLK_GUILD, "Tradesfolk"],
	]
	for fspec: Array in filter_specs:
		var f_gid: Terms.GuildId = int(fspec[0]) as Terms.GuildId
		var f_btn: Button = Button.new()
		f_btn.text = str(fspec[1])
		f_btn.toggle_mode = true
		f_btn.button_pressed = (_selected_guild_filter == f_gid)
		f_btn.focus_mode = Control.FOCUS_ALL
		f_btn.pressed.connect(func() -> void:
			_selected_guild_filter = f_gid
			_refresh_preserving_focus()
		)
		filter_row.add_child(f_btn)

	var contracts: Array[Dictionary] = guild_system.get_available_contracts(_selected_guild_filter, Terms.ZoneId.MAIN_ZONE)
	for c: Dictionary in contracts:
		var cid: String = str(c.get("id", ""))
		var active: Dictionary = guild_system.get_active_contract(_active_profile, cid)
		var card: PanelContainer = _make_card()
		_content_box.add_child(card)
		var vbox: VBoxContainer = VBoxContainer.new()
		card.add_child(vbox)

		var top_row: HBoxContainer = HBoxContainer.new()
		vbox.add_child(top_row)
		var title_lbl: Label = Label.new()
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.text = "%s [%s — %dg, %d XP]" % [
			str(c.get("title", cid)),
			Terms.guild_name(int(c.get("guild_id", 0)) as Terms.GuildId),
			int(c.get("reward_gold", 0)),
			int(c.get("reward_xp", 0)),
		]
		title_lbl.add_theme_color_override("font_color", COLOR_CREAM)
		top_row.add_child(title_lbl)

		if active.is_empty():
			var acc_btn: Button = Button.new()
			acc_btn.text = "Accept Contract"
			acc_btn.focus_mode = Control.FOCUS_ALL
			acc_btn.pressed.connect(func() -> void:
				var res: Dictionary = guild_system.accept_contract(_active_profile, cid, _current_zone)
				_status_message = "Accepted %s." % str(c.get("title", cid)) if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("accept_contract", res)
				_refresh_preserving_focus()
			)
			top_row.add_child(acc_btn)
		else:
			var prog: int = int(active.get("progress", 0))
			var tgt: int = int(active.get("target", 1))
			var turn_btn: Button = Button.new()
			turn_btn.text = "Turn In (%d/%d)" % [prog, tgt]
			turn_btn.disabled = prog < tgt
			turn_btn.focus_mode = Control.FOCUS_ALL
			turn_btn.pressed.connect(func() -> void:
				var res: Dictionary = guild_system.turn_in_contract(_active_profile, cid, _current_zone)
				_status_message = "Completed %s!" % str(c.get("title", cid)) if bool(res.get("success", false)) else str(res.get("reason", "failed"))
				action_performed.emit("turn_in_contract", res)
				_refresh_preserving_focus()
			)
			top_row.add_child(turn_btn)

		var advisor_lbl: Label = Label.new()
		advisor_lbl.text = str(c.get("difficulty_assessment", ""))
		advisor_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		advisor_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(advisor_lbl)


func _build_training_tab() -> void:
	_add_section_header("Training Grounds Combat Telemetry (Risk-Free — 0 Gold / 0 XP / 0 Loot)")
	var pid: int = int(_active_profile.get("player_id"))
	var stats: Dictionary = arena_training_system.get_training_stats(pid)

	var card: PanelContainer = _make_card()
	_content_box.add_child(card)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var lines: Array[String] = [
		"DPS (Rolling Window): %.1f" % float(stats.get("dps", 0.0)),
		"Total Damage: %.1f" % float(stats.get("total_damage", 0.0)),
		"Hits: %d | Crits: %d (%.1f%%)" % [
			int(stats.get("hit_count", 0)),
			int(stats.get("crit_count", 0)),
			float(stats.get("crit_rate", 0.0)) * 100.0,
		],
		"Max Hit: %.1f | Last Hit: %.1f" % [
			float(stats.get("max_hit", 0.0)),
			float(stats.get("last_hit", 0.0)),
		],
		"Training Grounds Status: %s | PvP Arena Status: %s" % [
			"Inside" if bool(_active_profile.get("is_in_training_grounds")) else "Outside",
			"Inside (Friendly Fire ON, 0 Rewards)" if bool(_active_profile.get("is_in_pvp_arena")) else "Outside",
		],
	]
	for line: String in lines:
		var lbl: Label = Label.new()
		lbl.text = line
		lbl.add_theme_color_override("font_color", COLOR_CREAM)
		vbox.add_child(lbl)

	var reset_btn: Button = Button.new()
	reset_btn.text = "Reset Training Stats"
	reset_btn.focus_mode = Control.FOCUS_ALL
	reset_btn.pressed.connect(func() -> void:
		arena_training_system.reset_training_stats(pid)
		_status_message = "Training telemetry reset."
		_refresh_preserving_focus()
	)
	vbox.add_child(reset_btn)


func _add_section_header(text: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_content_box.add_child(lbl)


func _add_muted_label(text: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", COLOR_MUTED)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(lbl)


func _make_card() -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CARD_BG, COLOR_BORDER, 1))
	return card


static func _make_panel_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	return sb
