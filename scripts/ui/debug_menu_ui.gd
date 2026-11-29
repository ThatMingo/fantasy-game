class_name DebugMenuUI
extends CanvasLayer
## Controller-navigable Debug & QA Menu opened with Select+Start (controller)
## or F12 (keyboard). Provides Economy/Gear, Unlocks, District/Interior/Subzone
## Teleport, Combat Spawner, World/Time presets, and Local Couch Play controls.

signal ui_closed()
signal open_character_creation_requested()
signal trigger_story_vote_requested()
signal open_fast_travel_map_requested()
signal teleport_requested(world_pos: Vector3)
signal interior_teleport_requested(building_id: String)
signal exit_interior_requested()
signal spawn_enemy_requested(enemy_type: String, is_elite: bool)
signal clear_enemies_requested()
signal couch_player_count_requested(count: int)
signal toggle_split_camera_test_requested()

enum TabIndex {
	ECONOMY = 0,
	UNLOCKS = 1,
	TELEPORT = 2,
	COMBAT = 3,
	WORLD_TIME = 4,
	COUCH_PLAY = 5,
}

const TAB_TITLES: Array[String] = [
	"Economy & Gear",
	"Unlocks",
	"Teleport",
	"Combat",
	"World & Time",
	"Couch Play",
]

const COLOR_BACKDROP: Color = Color(0.04, 0.03, 0.03, 0.78)
const COLOR_PANEL_BG: Color = Color(0.13, 0.10, 0.08, 0.97)
const COLOR_CARD_BG: Color = Color(0.19, 0.15, 0.11, 0.94)
const COLOR_BORDER: Color = Color(0.88, 0.70, 0.34, 0.92)
const COLOR_CREAM: Color = Color(0.96, 0.91, 0.80)
const COLOR_MUTED: Color = Color(0.78, 0.72, 0.62)
const COLOR_GOLD: Color = Color(0.98, 0.80, 0.32)
const COLOR_GOOD: Color = Color(0.46, 0.90, 0.54)

var inventory_manager: InventoryManager = null
var crafting_system: CraftingSystem = null
var housing_system: HousingSystem = null
var ability_roll_system: AbilityRollSystem = null
var interior_manager: Node = null

var _is_open: bool = false
var _current_tab: int = TabIndex.ECONOMY
var _status_message: String = "Debug Menu ready."
var _ui_built: bool = false

var _root: Control
var _main_panel: PanelContainer
var _title_label: Label
var _status_label: Label
var _tab_buttons: Array[Button] = []
var _scroll: ScrollContainer
var _content_box: VBoxContainer
var _close_btn: Button
var _prompt_bar: HBoxContainer


func _init() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_ensure_systems()
	_build_shell()
	visible = _is_open


func setup(systems: Dictionary) -> void:
	if systems.has("inventory_manager") and systems["inventory_manager"] != null:
		inventory_manager = systems["inventory_manager"] as InventoryManager
	if systems.has("crafting_system") and systems["crafting_system"] != null:
		crafting_system = systems["crafting_system"] as CraftingSystem
	if systems.has("housing_system") and systems["housing_system"] != null:
		housing_system = systems["housing_system"] as HousingSystem
	if systems.has("ability_roll_system") and systems["ability_roll_system"] != null:
		ability_roll_system = systems["ability_roll_system"] as AbilityRollSystem
	if systems.has("interior_manager") and systems["interior_manager"] != null:
		interior_manager = systems["interior_manager"] as Node
	_ensure_systems()
	if _ui_built and _is_open:
		refresh_ui()


func _ensure_systems() -> void:
	if inventory_manager == null:
		inventory_manager = InventoryManager.new()
	if crafting_system == null:
		crafting_system = CraftingSystem.new(inventory_manager)
	if housing_system == null:
		housing_system = HousingSystem.new(inventory_manager)
	if ability_roll_system == null:
		ability_roll_system = AbilityRollSystem.new()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_debug()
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


func is_open() -> bool:
	return _is_open


func get_current_tab() -> int:
	return _current_tab


func open_debug(initial_tab: int = TabIndex.ECONOMY) -> void:
	_ensure_systems()
	_build_shell()
	_current_tab = clampi(initial_tab, 0, TAB_TITLES.size() - 1)
	_is_open = true
	visible = true
	refresh_ui()


func close_debug() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	ui_closed.emit()


func toggle_debug() -> void:
	if _is_open:
		close_debug()
	else:
		open_debug(_current_tab)


func select_tab(tab_idx: int) -> void:
	_current_tab = clampi(tab_idx, 0, TAB_TITLES.size() - 1)
	if _ui_built:
		refresh_ui()


func _build_shell() -> void:
	if _ui_built:
		return
	_ui_built = true

	_root = Control.new()
	_root.name = "DebugMenuRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = COLOR_BACKDROP
	_root.add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(960.0, 580.0)
	_main_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL_BG, COLOR_BORDER, 10, 2, 14))
	center.add_child(_main_panel)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(outer_vbox)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	outer_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = "Developer & QA Debug Menu"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 20)
	_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	header.add_child(_title_label)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	ControllerUIHelper.apply_focus_visuals(_close_btn)
	_close_btn.pressed.connect(close_debug)
	header.add_child(_close_btn)

	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	outer_vbox.add_child(tab_bar)

	_tab_buttons.clear()
	for i: int in range(TAB_TITLES.size()):
		var t_btn: Button = Button.new()
		t_btn.text = TAB_TITLES[i]
		t_btn.toggle_mode = true
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ControllerUIHelper.apply_focus_visuals(t_btn)
		t_btn.pressed.connect(func() -> void: select_tab(i))
		tab_bar.add_child(t_btn)
		_tab_buttons.append(t_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	outer_vbox.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content_box)

	_status_label = Label.new()
	_status_label.text = _status_message
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", COLOR_GOOD)
	outer_vbox.add_child(_status_label)

	_prompt_bar = ControllerUIHelper.build_prompt_bar([
		{"action": "ui_nav", "label": "Navigate"},
		{"action": "ui_accept", "label": "Execute"},
		{"action": "ui_tabs", "label": "Switch Tab"},
		{"action": "ui_cancel", "label": "Close"},
	])
	outer_vbox.add_child(_prompt_bar)


func refresh_ui() -> void:
	if not _ui_built:
		return
	for i: int in range(_tab_buttons.size()):
		_tab_buttons[i].button_pressed = (i == _current_tab)

	if _status_label != null:
		_status_label.text = _status_message

	for child: Node in _content_box.get_children():
		_content_box.remove_child(child)
		child.queue_free()

	match _current_tab:
		TabIndex.ECONOMY:
			_build_economy_tab()
		TabIndex.UNLOCKS:
			_build_unlocks_tab()
		TabIndex.TELEPORT:
			_build_teleport_tab()
		TabIndex.COMBAT:
			_build_combat_tab()
		TabIndex.WORLD_TIME:
			_build_world_time_tab()
		TabIndex.COUCH_PLAY:
			_build_couch_play_tab()

	_apply_controller_focus()


func _apply_controller_focus() -> void:
	if not _is_open or not is_inside_tree():
		return
	ControllerUIHelper.apply_focus_visuals_recursive(_main_panel)
	var tab_ctrls: Array[Control] = []
	for tb: Button in _tab_buttons:
		tab_ctrls.append(tb)
	ControllerUIHelper.wire_focus_chain(tab_ctrls, ControllerUIHelper.should_wrap_focus(), false)

	var content_focus: Control = ControllerUIHelper.grab_first_focus(_content_box)
	if content_focus == null and _current_tab < _tab_buttons.size():
		var tb: Button = _tab_buttons[_current_tab]
		tb.grab_focus()
		(func() -> void:
			if is_instance_valid(tb) and tb.is_inside_tree() and tb.is_visible_in_tree():
				tb.grab_focus()
		).call_deferred()


func _set_status(msg: String) -> void:
	_status_message = msg
	if _status_label != null:
		_status_label.text = msg


func _add_section(title: String) -> GridContainer:
	var lbl: Label = Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_content_box.add_child(lbl)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_content_box.add_child(grid)
	return grid


func _add_action_button(grid: GridContainer, label: String, on_pressed: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 34.0)
	ControllerUIHelper.apply_focus_visuals(btn)
	btn.pressed.connect(on_pressed)
	grid.add_child(btn)
	return btn


func _get_local_profiles() -> Array[CoopSession.PlayerProfile]:
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return []
	var list: Array = coop.call("get_local_players") as Array
	var out: Array[CoopSession.PlayerProfile] = []
	for p: Variant in list:
		if p is CoopSession.PlayerProfile:
			out.append(p as CoopSession.PlayerProfile)
	return out


func _get_autoload(node_name: String) -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null(node_name)
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null(node_name)
	return null


# =========================================================================
# Tab 1: Economy & Gear
# =========================================================================
func _build_economy_tab() -> void:
	var prog_grid: GridContainer = _add_section("Economy & Progression (All Local Players)")
	_add_action_button(prog_grid, "+500 Gold", func() -> void:
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			p.gold += 500
		_set_status("Granted +500 Gold to all local players.")
	)
	_add_action_button(prog_grid, "+5000 Gold", func() -> void:
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			p.gold += 5000
		_set_status("Granted +5000 Gold to all local players.")
	)
	_add_action_button(prog_grid, "+250 XP (Level Up)", func() -> void:
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			CharacterProgression.grant_xp(p, 250)
		_set_status("Granted +250 XP to all local players.")
	)
	_add_action_button(prog_grid, "+3 Reroll Tokens", func() -> void:
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			p.reroll_tokens += 3
		_set_status("Granted +3 Reroll Tokens to all local players.")
	)
	_add_action_button(prog_grid, "Refill Potions & Heal", func() -> void:
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			p.potion_charges = p.max_potion_charges
			p.is_downed = false
			p.hp = p.get_effective_max_hp()
			p.stamina = p.get_effective_max_stamina()
			p.mana = p.get_effective_max_mana()
		_set_status("Refilled potions and restored full HP/Stamina/Mana.")
	)
	_add_action_button(prog_grid, "Grant Crafting Materials (+20)", func() -> void:
		var mats: Array[String] = ["iron_ingot", "oak_timber", "ember_shard", "moon_thread", "briar_fiber", "meadow_herb", "star_ore"]
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			for m_id: String in mats:
				inventory_manager.add_material(p, m_id, 20)
		_set_status("Granted +20 of every crafting material.")
	)

	var gear_grid: GridContainer = _add_section("Grant Gear by Rarity")
	_add_action_button(gear_grid, "Grant Starter Gear", func() -> void:
		_grant_gear_bundle(Terms.GearRarity.COMMON, ["oak_sword", "hunters_bow", "meadow_hood", "traveler_tunic", "swift_boots"])
		_set_status("Granted Starter gear bundle.")
	)
	_add_action_button(gear_grid, "Grant Epic Gear", func() -> void:
		_grant_gear_bundle(Terms.GearRarity.EPIC, ["storm_pike", "ironbound_helm", "briar_brigandine", "sunlit_amulet", "ranger_gloves"])
		_set_status("Granted Epic gear bundle.")
	)
	_add_action_button(gear_grid, "Grant Legendary Gear", func() -> void:
		_grant_gear_bundle(Terms.GearRarity.LEGENDARY, ["ember_blade", "frost_longbow", "thunder_grimoire", "briar_signet", "iron_greaves"])
		_set_status("Granted Legendary gear bundle.")
	)
	_add_action_button(gear_grid, "Grant Godlike Gear", func() -> void:
		_grant_gear_bundle(Terms.GearRarity.GODLIKE, ["ember_blade", "frostbite_greatsword", "briar_brigandine", "sunlit_amulet", "briar_signet"])
		_set_status("Granted Godlike gear bundle.")
	)


func _grant_gear_bundle(rarity: Terms.GearRarity, template_ids: Array[String]) -> void:
	for p: CoopSession.PlayerProfile in _get_local_profiles():
		if inventory_manager.get_capacity(p) < inventory_manager.get_used_slots(p) + template_ids.size():
			inventory_manager.expand_capacity(p, template_ids.size())
		for t_id: String in template_ids:
			var item: GearItem = GearItem.create_from_template(t_id, int(rarity))
			inventory_manager.add_item(p, item)


# =========================================================================
# Tab 2: Unlocks
# =========================================================================
func _build_unlocks_tab() -> void:
	var grid: GridContainer = _add_section("Progression & Account Unlocks")
	_add_action_button(grid, "Unlock All Crafting Recipes", func() -> void:
		var recipes: Array[CraftingSystem.RecipeDef] = crafting_system.get_all_recipes()
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			for rec: CraftingSystem.RecipeDef in recipes:
				crafting_system.learn_recipe(p, rec.id)
		_set_status("Unlocked all %d crafting recipes for all local players." % recipes.size())
	)
	_add_action_button(grid, "Grant Ability Roll", func() -> void:
		var ws: Node = _get_autoload("WorldState")
		if ws != null:
			for p: CoopSession.PlayerProfile in _get_local_profiles():
				ws.call("award_ability_roll", p.player_id, "Debug Menu Roll")
		_set_status("Awarded pending Ability Roll to all local players.")
	)
	_add_action_button(grid, "Unlock All Abilities (Max Lv)", func() -> void:
		var all_abs: Array[CombatTypes.AbilityDef] = CombatTypes.get_all_abilities()
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			for ab: CombatTypes.AbilityDef in all_abs:
				if not (ab.id in p.ability_library):
					p.ability_library.append(ab.id)
				p.ability_levels[ab.id] = ab.max_level
		_set_status("Unlocked all %d abilities at max level." % all_abs.size())
	)
	_add_action_button(grid, "Unlock All Homes & Furniture", func() -> void:
		var plots: Array[Dictionary] = housing_system.get_all_plot_defs()
		var catalog: Array[Dictionary] = housing_system.get_furnishing_catalog()
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			housing_system.ensure_starting_home(p)
			p.gold += 5000
			for plot: Dictionary in plots:
				var pid: String = str(plot.get("plot_id", ""))
				if not housing_system.owns_home(p, pid):
					housing_system.buy_home(p, pid, Terms.ZoneId.MAIN_ZONE)
			if inventory_manager.get_capacity(p) < inventory_manager.get_used_slots(p) + catalog.size():
				inventory_manager.expand_capacity(p, catalog.size())
			for furn: Dictionary in catalog:
				var f_id: String = str(furn.get("id", ""))
				var f_dict: Dictionary = {
					"type": "furnishing",
					"uid": "debug_furn_%d_%s" % [p.player_id, f_id],
					"furnishing_id": f_id,
					"template_id": f_id,
					"display_name": str(furn.get("display_name", f_id)),
					"name": str(furn.get("display_name", f_id)),
					"placement_area": str(furn.get("placement_area", "indoor")),
					"matching_set": str(furn.get("matching_set", "")),
					"is_interactive": bool(furn.get("is_interactive", false)),
					"gold_value": int(furn.get("price", 20)),
				}
				inventory_manager.add_item_dict(p, f_dict)
		_set_status("Unlocked all Homes & granted all %d furniture items." % catalog.size())
	)
	_add_action_button(grid, "Unlock All Species", func() -> void:
		var coop: Node = _get_autoload("CoopSession")
		if coop != null:
			for sp: int in Terms.SpeciesId.values():
				coop.call("unlock_species", sp as Terms.SpeciesId)
		_set_status("Unlocked all %d playable animal species." % Terms.SpeciesId.size())
	)
	_add_action_button(grid, "Unlock All Fast Travel Points", func() -> void:
		var ws: Node = _get_autoload("WorldState")
		var coop: Node = _get_autoload("CoopSession")
		if ws != null and coop != null:
			var pts: Array = ws.call("get_all_fast_travel_points") as Array
			for p: CoopSession.PlayerProfile in _get_local_profiles():
				for pt: Variant in pts:
					if pt != null:
						coop.call("record_personal_discovery", p.player_id, int(pt.get("zone_id")) as Terms.ZoneId, int(pt.get("subzone_id")) as Terms.SubzoneId, str(pt.get("id")))
		_set_status("Unlocked all Fast Travel Points for all local players.")
	)

	var qa_grid: GridContainer = _add_section("Wave A Quick Actions")
	_add_action_button(qa_grid, "Open Character Creation", func() -> void:
		close_debug()
		open_character_creation_requested.emit()
	)
	_add_action_button(qa_grid, "Equip Solo Synergy Pair", func() -> void:
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			p.weapon_id = "ember_blade"
			p.active_ability_ids = ["flame_arc", "whirl_dash"]
			if not ("flame_arc" in p.ability_library):
				p.ability_library.append("flame_arc")
			if not ("whirl_dash" in p.ability_library):
				p.ability_library.append("whirl_dash")
		_set_status("Equipped Flame Arc + Whirl Dash (Ember Cyclone synergy) on Ember Blade.")
	)
	_add_action_button(qa_grid, "Spawn 2 Enemies in Front", func() -> void:
		spawn_enemy_requested.emit("bandit_ferret", false)
		spawn_enemy_requested.emit("bramble_slime", false)
		_set_status("Spawned 2 combat enemies right in front of P1.")
	)

	var wb_grid: GridContainer = _add_section("Wave B Quick Actions")
	_add_action_button(wb_grid, "Trigger Story Group Vote", func() -> void:
		close_debug()
		trigger_story_vote_requested.emit()
	)
	_add_action_button(wb_grid, "Open Fast Travel Map", func() -> void:
		close_debug()
		open_fast_travel_map_requested.emit()
	)
	_add_action_button(wb_grid, "Grant Furniture & 2000g", func() -> void:
		var starter_ids: Array[String] = ["oak_reading_chair", "hearth_woven_rug", "lantern_stand"]
		for p: CoopSession.PlayerProfile in _get_local_profiles():
			housing_system.ensure_starting_home(p)
			p.gold += 2000
			for fid: String in starter_ids:
				var fdef: Dictionary = housing_system.get_furnishing_def(fid)
				if not fdef.is_empty():
					inventory_manager.add_item_dict(p, {
						"type": "furnishing",
						"uid": "debug_furn_%d_%s_%d" % [p.player_id, fid, Time.get_ticks_usec()],
						"furnishing_id": fid,
						"template_id": fid,
						"display_name": str(fdef.get("display_name", fid)),
						"name": str(fdef.get("display_name", fid)),
						"placement_area": str(fdef.get("placement_area", "indoor")),
						"matching_set": str(fdef.get("matching_set", "")),
						"is_interactive": bool(fdef.get("is_interactive", false)),
						"gold_value": int(fdef.get("price", 20)),
					})
		_set_status("Granted +2000 Gold & starter furniture (Oak Reading Chair, Hearth Woven Rug, Lantern Stand).")
	)


# =========================================================================
# Tab 3: Teleport
# =========================================================================
func _build_teleport_tab() -> void:
	var mz_grid: GridContainer = _add_section("Main Zone Districts")
	var districts: Array[Array] = [
		["Sunlit Plaza", Vector3(-2.0, 0.2, -2.0)],
		["Market Quarter", Vector3(-6.0, 0.2, -12.0)],
		["Canal & Artisan Terrace", Vector3(17.0, 1.6, -4.0)],
		["Guildhall Quarter", Vector3(-2.0, 2.6, -24.0)],
		["Training Grounds", Vector3(-24.0, 0.2, -10.0)],
		["PvP Arena", Vector3(-39.0, 0.2, -4.0)],
		["Adventurers' Gate", Vector3(0.0, 0.2, 13.0)],
	]
	for spec: Array in districts:
		var label: String = str(spec[0])
		var pos: Vector3 = spec[1] as Vector3
		_add_action_button(mz_grid, label, func() -> void:
			close_debug()
			teleport_requested.emit(pos)
		)

	var int_grid: GridContainer = _add_section("Building Interiors")
	if interior_manager != null and interior_manager.has_method("get_building_ids"):
		var b_ids: Array = interior_manager.call("get_building_ids") as Array
		for b_val: Variant in b_ids:
			var b_id: String = str(b_val)
			var b_label: String = str(interior_manager.call("get_building_label", b_id)) if interior_manager.has_method("get_building_label") else b_id.capitalize()
			_add_action_button(int_grid, b_label, func() -> void:
				close_debug()
				interior_teleport_requested.emit(b_id)
			)
		_add_action_button(int_grid, "Exit Current Building", func() -> void:
			close_debug()
			exit_interior_requested.emit()
		)
	else:
		var note: Label = Label.new()
		note.text = "InteriorManager not wired yet."
		note.add_theme_color_override("font_color", COLOR_MUTED)
		int_grid.add_child(note)

	var wild_grid: GridContainer = _add_section("Sunlit Meadow Subzones")
	var subzones: Array[Array] = [
		["Caravan Camp", Vector3(0.0, 0.2, 42.0)],
		["Whispering Orchard", Vector3(26.0, 0.2, 56.0)],
		["Collapsed Statue", Vector3(-24.0, 0.2, 64.0)],
		["Mossy Hollow Cave", Vector3(30.0, 0.2, 82.0)],
		["Riverside Camp", Vector3(-22.0, 0.2, 96.0)],
		["Briar Overlook", Vector3(0.0, 1.6, 90.0)],
	]
	for spec: Array in subzones:
		var label: String = str(spec[0])
		var pos: Vector3 = spec[1] as Vector3
		_add_action_button(wild_grid, label, func() -> void:
			close_debug()
			teleport_requested.emit(pos)
		)


# =========================================================================
# Tab 4: Combat
# =========================================================================
func _build_combat_tab() -> void:
	var grid: GridContainer = _add_section("Combat Spawner & Party Recovery")
	_add_action_button(grid, "Spawn Regular Enemy", func() -> void:
		spawn_enemy_requested.emit("bandit_ferret", false)
		_set_status("Spawned Regular Bandit Ferret near P1.")
	)
	_add_action_button(grid, "Spawn Elite Enemy", func() -> void:
		spawn_enemy_requested.emit("thorn_boar", true)
		_set_status("Spawned Elite Thorn Boar near P1.")
	)
	_add_action_button(grid, "Spawn Briar Warden Boss", func() -> void:
		spawn_enemy_requested.emit("briar_warden", false)
		_set_status("Spawned Briar Warden Boss near P1.")
	)
	_add_action_button(grid, "Heal & Revive All Players", func() -> void:
		var coop: Node = _get_autoload("CoopSession")
		if coop != null:
			coop.call("revive_all_players")
		_set_status("Revived and healed all party members to full HP/Stamina/Mana.")
	)
	_add_action_button(grid, "Clear Debug Enemies", func() -> void:
		clear_enemies_requested.emit()
		_set_status("Cleared debug-spawned enemies.")
	)


# =========================================================================
# Tab 5: World & Time
# =========================================================================
func _build_world_time_tab() -> void:
	var time_grid: GridContainer = _add_section("Time of Day Presets")
	var presets: Array[Array] = [
		["Dawn (06:30)", 6.5],
		["Morning (09:30)", 9.5],
		["Noon (12:30)", 12.5],
		["Afternoon (16:00)", 16.0],
		["Dusk (18:15)", 18.25],
		["Night (22:30)", 22.5],
	]
	for spec: Array in presets:
		var label: String = str(spec[0])
		var hour: float = float(spec[1])
		_add_action_button(time_grid, label, func() -> void:
			var ws: Node = _get_autoload("WorldState")
			if ws != null:
				ws.call("set_time_of_day", hour)
			_set_status("Set time of day to %s." % label)
		)
	_add_action_button(time_grid, "Toggle Fast-Forward Time", func() -> void:
		var ws: Node = _get_autoload("WorldState")
		if ws != null:
			var active: bool = bool(ws.call("toggle_fast_forward"))
			_set_status("Fast-Forward Time: %s" % ("ON" if active else "OFF"))
	)

	var prompt_grid: GridContainer = _add_section("Controller Prompt Preview Override")
	var ir: Node = _get_autoload("InputRouter")
	_add_action_button(prompt_grid, "Auto-Detect Device", func() -> void:
		if ir != null and ir.has_method("clear_prompt_family_override"):
			ir.call("clear_prompt_family_override")
			_set_status("Prompt family: Auto (%s)" % str(ir.call("get_prompt_family_name")))
	)
	_add_action_button(prompt_grid, "Force PlayStation (✕○□△)", func() -> void:
		if ir != null and ir.has_method("set_prompt_family_override"):
			ir.call("set_prompt_family_override", 0)
			_set_status("Prompt family forced to PlayStation.")
	)
	_add_action_button(prompt_grid, "Force Xbox (ABXY)", func() -> void:
		if ir != null and ir.has_method("set_prompt_family_override"):
			ir.call("set_prompt_family_override", 1)
			_set_status("Prompt family forced to Xbox.")
	)
	_add_action_button(prompt_grid, "Force Steam Deck", func() -> void:
		if ir != null and ir.has_method("set_prompt_family_override"):
			ir.call("set_prompt_family_override", 2)
			_set_status("Prompt family forced to Steam Deck.")
	)
	_add_action_button(prompt_grid, "Force Keyboard", func() -> void:
		if ir != null and ir.has_method("set_prompt_family_override"):
			ir.call("set_prompt_family_override", 3)
			_set_status("Prompt family forced to Keyboard.")
	)


# =========================================================================
# Tab 6: Local Couch Play
# =========================================================================
func _build_couch_play_tab() -> void:
	var grid: GridContainer = _add_section("Local Couch Play (1–4 Players) & Split Camera")
	_add_action_button(grid, "Add Couch Player (up to 4P)", func() -> void:
		var coop: Node = _get_autoload("CoopSession")
		var count: int = int(coop.call("get_player_count")) if coop != null else 1
		var next_count: int = mini(4, count + 1)
		couch_player_count_requested.emit(next_count)
		_set_status("Local Couch Play set to %d player(s)." % next_count)
	)
	_add_action_button(grid, "Remove Last Couch Player (down to 1P)", func() -> void:
		var coop: Node = _get_autoload("CoopSession")
		var count: int = int(coop.call("get_player_count")) if coop != null else 1
		var next_count: int = maxi(1, count - 1)
		couch_player_count_requested.emit(next_count)
		_set_status("Local Couch Play set to %d player(s)." % next_count)
	)
	_add_action_button(grid, "Toggle Split Camera Test", func() -> void:
		toggle_split_camera_test_requested.emit()
		_set_status("Toggled Split Camera spread/regroup test.")
	)


func _make_box(bg: Color, border: Color, radius: int, border_w: int, pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb
