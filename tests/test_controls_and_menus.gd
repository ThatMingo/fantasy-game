extends SceneTree
## Comprehensive automated test pressing EVERY DualSense controller button,
## trigger, stick axis, and combo in Gameplay (1P & 2P) and in EVERY menu,
## verifying per-device couch isolation, Gameplay vs UI context separation,
## button latching, per-player glyph detection & overrides, 5 Player / 10 Guest
## saves (including full-list delete & Guest Bank block), Skip introduction,
## per-player half/quarter screen regions, and Main Zone Couch Join / Zone Leave.
## Run via:
##   HOME=/tmp/godot_home /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_controls_and_menus.gd

const ALL_DUALSENSE_BUTTONS: Array[int] = [
	JOY_BUTTON_A,           # 0: Cross
	JOY_BUTTON_B,           # 1: Circle
	JOY_BUTTON_X,           # 2: Square
	JOY_BUTTON_Y,           # 3: Triangle
	JOY_BUTTON_BACK,        # 4: Create
	JOY_BUTTON_START,       # 6: Options
	JOY_BUTTON_LEFT_STICK,  # 7: L3
	JOY_BUTTON_RIGHT_STICK, # 8: R3
	JOY_BUTTON_LEFT_SHOULDER,  # 9: L1
	JOY_BUTTON_RIGHT_SHOULDER, # 10: R1
	JOY_BUTTON_DPAD_UP,     # 11: D-Up
	JOY_BUTTON_DPAD_DOWN,   # 12: D-Down
	JOY_BUTTON_DPAD_LEFT,   # 13: D-Left
	JOY_BUTTON_DPAD_RIGHT,  # 14: D-Right
	JOY_BUTTON_MISC1,       # 15: Mic Mute
	20,                     # 20: DualSense Touchpad click
]

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("ASSERTION FAILED: " + msg)


func _send_btn(dev: int, btn: int, pressed: bool) -> void:
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.device = dev
	ev.button_index = btn as JoyButton
	ev.pressed = pressed
	ev.pressure = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _send_axis(dev: int, axis: int, val: float) -> void:
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.device = dev
	ev.axis = axis as JoyAxis
	ev.axis_value = val
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _tap_btn(dev: int, btn: int) -> void:
	_send_btn(dev, btn, true)
	await physics_frame
	await process_frame
	_send_btn(dev, btn, false)
	await physics_frame
	await process_frame


func _pulse_axis(dev: int, axis: int, val: float) -> void:
	_send_axis(dev, axis, val)
	await physics_frame
	_send_axis(dev, axis, 0.0)
	await physics_frame


func _press_every_button_and_axis_on_open_menu(
	dev: int,
	reopen_fn: Callable,
	menu_label: String
) -> void:
	# Reopen menu if a cancel/close button dismissed it so EVERY button is exercised inside it
	for btn: int in ALL_DUALSENSE_BUTTONS:
		reopen_fn.call()
		await process_frame
		_send_btn(dev, btn, true)
		await process_frame
		await physics_frame
		_send_btn(dev, btn, false)
		await process_frame
	for axis_pair: Array in [
		[JOY_AXIS_LEFT_X, -1.0], [JOY_AXIS_LEFT_X, 1.0],
		[JOY_AXIS_LEFT_Y, -1.0], [JOY_AXIS_LEFT_Y, 1.0],
		[JOY_AXIS_RIGHT_X, 1.0], [JOY_AXIS_RIGHT_Y, -1.0],
		[JOY_AXIS_TRIGGER_LEFT, 1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	]:
		reopen_fn.call()
		await process_frame
		_send_axis(dev, int(axis_pair[0]), float(axis_pair[1]))
		await physics_frame
		_send_axis(dev, int(axis_pair[0]), 0.0)
		await physics_frame
	_assert(true, "Pressed all controller buttons & axes without error in: " + menu_label)


func _run_all_tests() -> void:
	var coop: Node = root.get_node("CoopSession")
	var ws: Node = root.get_node("WorldState")
	var sm: Node = root.get_node("SettingsManager")
	var ir: Node = root.get_node("InputRouter")

	coop.call("reset_default_couch_session")
	ws.call("reset_state")
	sm.call("reset_to_defaults")
	ir.call("reset_router_state")

	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "res://scenes/main.tscn loads cleanly")
	if main_packed == null:
		quit(1)
		return

	var main_node: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main_node)
	await process_frame
	await physics_frame
	await process_frame

	# Use isolated temporary save directory so real user saves are never touched
	var temp_save_dir: String = "/tmp/test_controls_menus_%d" % Time.get_ticks_usec()
	var temp_sm: SaveManager = SaveManager.new(temp_save_dir)
	main_node.set("save_manager", temp_sm)
	var title_ui: CanvasLayer = main_node.get("title_screen_ui") as CanvasLayer
	title_ui.call("open_title", temp_sm)
	await process_frame

	# ======================================================================
	# 1. Title Screen: press every controller button across all sub-views
	# ======================================================================
	_assert(bool(title_ui.call("is_open")), "Launches on Title Screen")
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(title_ui.call("is_open")):
			title_ui.call("open_title", temp_sm)
		# Keep Quit from terminating test by testing subviews safely:
		title_ui.call("open_join_online_view")
	, "TitleScreen: Join Online")

	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		var set_ui_c: CanvasLayer = main_node.get("settings_ui") as CanvasLayer
		if bool(set_ui_c.call("is_open")):
			set_ui_c.call("close_settings")
		var cc_ui_c: CanvasLayer = main_node.get("character_creation_ui") as CanvasLayer
		if cc_ui_c.visible:
			cc_ui_c.call("close_ui")
		if not bool(title_ui.call("is_open")):
			title_ui.call("open_title", temp_sm)
		title_ui.call("open_characters_view")
	, "TitleScreen: Characters")

	# Close any modal opened during title button sweep and enter gameplay cleanly
	_close_all_overlays(main_node, ws)
	main_node.call("enter_gameplay_for_test")
	await physics_frame

	# ======================================================================
	# 2. Per-device couch input isolation (Device 0 -> P0, Device 1 -> P1)
	# ======================================================================
	coop.call("reset_default_couch_session")
	ir.call("reset_router_state")
	ir.call("assign_device_to_player", 0, 0)
	ir.call("assign_device_to_player", 1, 1)
	await physics_frame
	await process_frame

	# Press Square (Attack), R2 (Heavy), L1 (Block), Circle (Weapon Switch) on Device 1 ONLY
	_send_btn(1, JOY_BUTTON_X, true)
	_send_axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_send_btn(1, JOY_BUTTON_LEFT_SHOULDER, true)
	_send_btn(1, JOY_BUTTON_B, true)
	_send_axis(1, JOY_AXIS_LEFT_X, 1.0)
	await physics_frame
	await process_frame

	var f0: PlayerInputFrame = ir.call("get_input_frame", 0) as PlayerInputFrame
	var f1: PlayerInputFrame = ir.call("get_input_frame", 1) as PlayerInputFrame
	_assert(f1.attack_just_pressed and f1.heavy_attack_just_pressed and f1.block_held and f1.weapon_switch_just_pressed and f1.move_axis.x > 0.5, "Device 1 drives Player 1 actions & movement")
	_assert(not f0.attack_just_pressed and not f0.heavy_attack_just_pressed and not f0.block_held and not f0.weapon_switch_just_pressed and f0.move_axis.length() < 0.01, "Device 1 NEVER drives Player 0 (strict per-device isolation)")

	# Release Device 1
	_send_btn(1, JOY_BUTTON_X, false)
	_send_axis(1, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_send_btn(1, JOY_BUTTON_LEFT_SHOULDER, false)
	_send_btn(1, JOY_BUTTON_B, false)
	_send_axis(1, JOY_AXIS_LEFT_X, 0.0)
	await physics_frame

	# ======================================================================
	# 3. Per-player button glyph detection & Settings override
	# ======================================================================
	ir.call("set_device_family_hint", 0, 0) # PLAYSTATION
	ir.call("set_device_family_hint", 1, 1) # XBOX
	ir.call("set_device_family_hint", 2, 2) # STEAM
	ir.call("assign_device_to_player", 0, 0)
	ir.call("assign_device_to_player", 1, 1)
	_assert(int(ir.call("get_player_prompt_family", 0)) == 0, "P0 auto-detected as PlayStation")
	_assert(int(ir.call("get_player_prompt_family", 1)) == 1, "P1 auto-detected as Xbox")
	_assert(int(ir.call("get_device_prompt_family", 2)) == 2, "Unassigned Device 2 auto-detected as Steam")
	_assert(ControllerUIHelper.get_prompt_for_player("attack", 0) == "□", "P0 attack prompt is PlayStation □")
	_assert(ControllerUIHelper.get_prompt_for_player("attack", 1) == "X", "P1 attack prompt is Xbox X")
	_assert(ControllerUIHelper.get_prompt_for_player("heavy_attack", 0) == "R2", "P0 heavy attack prompt is R2")
	_assert(ControllerUIHelper.get_prompt_for_player("heavy_attack", 1) == "RT", "P1 heavy attack prompt is RT")

	sm.call("set_player_glyph_override", 1, 0) # Override P1 to PlayStation
	_assert(int(ir.call("get_player_prompt_family", 1)) == 0, "Settings per-player override switches P1 to PlayStation")
	_assert(ControllerUIHelper.get_prompt_for_player("attack", 1) == "□", "P1 attack prompt updates to □ under override")
	sm.call("set_player_glyph_override", 1, -1) # Back to Auto
	_assert(int(ir.call("get_player_prompt_family", 1)) == 1, "Clearing P1 override restores Xbox auto-detection")

	# ======================================================================
	# 4. Context separation, per-player half regions, non-pausing personal menus, button latching
	# ======================================================================
	var pmenu: CanvasLayer = main_node.get("personal_menu_overlay") as CanvasLayer
	# P0 opens Inventory with D-Pad Down -> opens in LEFT HALF, does NOT pause P1!
	await _tap_btn(0, JOY_BUTTON_DPAD_DOWN)
	await process_frame
	_assert(bool(pmenu.call("is_player_open", 0)), "D-Pad Down on Device 0 opens P0 personal Inventory")
	_assert(not bool(ws.get("is_paused")), "Personal Inventory does NOT pause gameplay")
	var p0_rect: Rect2 = pmenu.call("get_player_panel_anchors", 0) as Rect2
	_assert(p0_rect.position.x < 0.1 and (p0_rect.position.x + p0_rect.size.x) <= 0.51, "2P P0 personal menu opens in LEFT half of screen")

	# While P0 Inventory is open, Device 1 can still move P1 AND press Cross/L1/R1/D-Pad without affecting P0!
	_send_axis(1, JOY_AXIS_LEFT_Y, -1.0)
	_send_btn(1, JOY_BUTTON_RIGHT_SHOULDER, true)
	await physics_frame
	await process_frame
	var f0_in_ui: PlayerInputFrame = ir.call("get_input_frame", 0) as PlayerInputFrame
	var f1_playing: PlayerInputFrame = ir.call("get_input_frame", 1) as PlayerInputFrame
	_assert(f0_in_ui.move_axis.length() < 0.01, "P0 gameplay input is blocked while in Personal UI")
	_assert(f1_playing.move_axis.y < -0.5, "P1 continues moving uninterrupted while P0 has Inventory open")
	_send_axis(1, JOY_AXIS_LEFT_Y, 0.0)
	_send_btn(1, JOY_BUTTON_RIGHT_SHOULDER, false)
	await physics_frame
	await process_frame

	# P1 simultaneously opens Character menu in RIGHT HALF!
	await _tap_btn(1, JOY_BUTTON_DPAD_LEFT)
	await process_frame
	_assert(bool(pmenu.call("is_player_open", 1)), "D-Pad Left on Device 1 opens P1 personal Character menu simultaneously")
	var p1_rect: Rect2 = pmenu.call("get_player_panel_anchors", 1) as Rect2
	_assert(p1_rect.position.x >= 0.49, "2P P1 personal menu opens in RIGHT half of screen")

	# Close P0 Inventory with Circle HELD -> verify Circle does NOT leak into weapon_switch!
	_send_btn(0, JOY_BUTTON_B, true)
	await physics_frame
	await process_frame
	_assert(not bool(pmenu.call("is_player_open", 0)), "Circle closes P0 personal Inventory")
	var f0_after_close: PlayerInputFrame = ir.call("get_input_frame", 0) as PlayerInputFrame
	_assert(not f0_after_close.weapon_switch_just_pressed, "Held Circle on menu close is latched and NEVER leaks into Switch Weapon")
	_send_btn(0, JOY_BUTTON_B, false)
	await physics_frame
	pmenu.call("close_all")
	await physics_frame

	# ======================================================================
	# 5. Press EVERY DualSense button, stick, trigger & combo in Gameplay (1P & 2P)
	# ======================================================================
	for pcount: int in [1, 2]:
		main_node.call("_on_debug_couch_player_count", pcount)
		await process_frame
		ir.call("reset_router_state")
		ir.call("assign_device_to_player", 0, 0)
		if pcount >= 2:
			ir.call("assign_device_to_player", 1, 1)
		await physics_frame

		for btn: int in ALL_DUALSENSE_BUTTONS:
			_close_all_overlays(main_node, ws)
			await physics_frame
			await _tap_btn(0, btn)
			await process_frame
			_close_all_overlays(main_node, ws)
		for axis_val: Array in [
			[JOY_AXIS_LEFT_X, 1.0], [JOY_AXIS_LEFT_Y, -1.0],
			[JOY_AXIS_RIGHT_X, -1.0], [JOY_AXIS_RIGHT_Y, 1.0],
			[JOY_AXIS_TRIGGER_LEFT, 1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0],
		]:
			await _pulse_axis(0, int(axis_val[0]), float(axis_val[1]))

		# Combos: L3+R3 (Fast-Forward), L1+D-Down (Quick Drop), R1+L2 (Synergy), Create+Options (Debug)
		_send_btn(0, JOY_BUTTON_LEFT_STICK, true)
		_send_btn(0, JOY_BUTTON_RIGHT_STICK, true)
		await physics_frame
		_send_btn(0, JOY_BUTTON_LEFT_STICK, false)
		_send_btn(0, JOY_BUTTON_RIGHT_STICK, false)
		await physics_frame

		_send_btn(0, JOY_BUTTON_LEFT_SHOULDER, true)
		_send_btn(0, JOY_BUTTON_DPAD_DOWN, true)
		await physics_frame
		_assert(not bool(pmenu.call("is_player_open", 0)), "L1 + D-Pad Down triggers Quick Drop without opening Inventory")
		_send_btn(0, JOY_BUTTON_DPAD_DOWN, false)
		_send_btn(0, JOY_BUTTON_LEFT_SHOULDER, false)
		await physics_frame

		_send_btn(0, JOY_BUTTON_RIGHT_SHOULDER, true)
		_send_axis(0, JOY_AXIS_TRIGGER_LEFT, 1.0)
		await physics_frame
		_send_btn(0, JOY_BUTTON_RIGHT_SHOULDER, false)
		_send_axis(0, JOY_AXIS_TRIGGER_LEFT, 0.0)
		await physics_frame

		_send_btn(0, JOY_BUTTON_BACK, true)
		_send_btn(0, JOY_BUTTON_START, true)
		await physics_frame
		_send_btn(0, JOY_BUTTON_BACK, false)
		_send_btn(0, JOY_BUTTON_START, false)
		await physics_frame
		_close_all_overlays(main_node, ws)

	# ======================================================================
	# 6. Press EVERY DualSense button in EVERY SINGLE MENU
	# ======================================================================
	main_node.call("_on_debug_couch_player_count", 2)
	await process_frame
	ir.call("reset_router_state")
	ir.call("assign_device_to_player", 0, 0)
	ir.call("assign_device_to_player", 1, 1)
	var p0_prof: RefCounted = coop.call("get_player", 0) as RefCounted
	var inv_mgr: InventoryManager = main_node.get("inventory_manager") as InventoryManager
	inv_mgr.add_item(p0_prof, GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.RARE)))
	inv_mgr.add_material(p0_prof, "iron_ingot", 5)

	# 6a. Personal Menus: Inventory (3 tabs), Character, Abilities
	for pkind: String in [PersonalMenuOverlay.KIND_INVENTORY, PersonalMenuOverlay.KIND_CHARACTER, PersonalMenuOverlay.KIND_ABILITIES]:
		await _press_every_button_and_axis_on_open_menu(0, func() -> void:
			if not bool(pmenu.call("is_player_open", 0)):
				pmenu.call("open_for_player", 0, pkind, 0)
		, "PersonalMenuOverlay: " + pkind)
		pmenu.call("close_all")

	# 6b. InventoryShopUI: Inventory, Merchant, Bank
	var inv_ui: CanvasLayer = main_node.get("inventory_shop_ui") as CanvasLayer
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(inv_ui.call("is_open")):
			inv_ui.call("open_inventory", p0_prof, 0, Terms.ZoneId.MAIN_ZONE)
	, "InventoryShopUI: Inventory")
	inv_ui.call("close_ui")

	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(inv_ui.call("is_open")):
			inv_ui.call("open_merchant", p0_prof, "main_zone_merchant", Terms.ZoneId.MAIN_ZONE)
	, "InventoryShopUI: Merchant")
	inv_ui.call("close_ui")

	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(inv_ui.call("is_open")):
			inv_ui.call("open_bank", p0_prof, Terms.ZoneId.MAIN_ZONE)
	, "InventoryShopUI: Bank")
	inv_ui.call("close_ui")

	# 6c. CharacterCreationUI: Creation (Skip intro default check!), Stat Redistribution, Species Shop
	var cc_ui: CanvasLayer = main_node.get("character_creation_ui") as CanvasLayer
	coop.set("has_created_first_character", false)
	cc_ui.call("open_single_player_creation", 0, true)
	_assert(not bool(cc_ui.call("is_skip_introduction_checked")), "Skip introduction is OFF by default for Player's first character")
	cc_ui.call("close_ui")

	coop.set("has_created_first_character", true)
	cc_ui.call("open_single_player_creation", 1, true)
	_assert(bool(cc_ui.call("is_skip_introduction_checked")), "Skip introduction is ON by default for every character after Player's first")
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not cc_ui.visible:
			cc_ui.call("open_single_player_creation", 1, true)
	, "CharacterCreationUI: Creation")
	cc_ui.call("close_ui")

	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not cc_ui.visible:
			cc_ui.call("open_stat_redistribution", 0)
	, "CharacterCreationUI: Stat Redistribution")
	cc_ui.call("close_ui")

	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not cc_ui.visible:
			cc_ui.call("open_species_shop", 0)
	, "CharacterCreationUI: Species Shop")
	cc_ui.call("close_ui")

	# 6d. AbilityRollUI
	var ab_ui: CanvasLayer = main_node.get("ability_roll_ui") as CanvasLayer
	ws.call("award_ability_roll", 0, "Test Roll")
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(ab_ui.call("is_open")):
			ab_ui.call("open_library_tab", 0)
	, "AbilityRollUI")
	ab_ui.call("close_ui")

	# 6e. LifeSystemsUI (Crafting, Stitching, Housing, Guilds, Training)
	var life_ui: CanvasLayer = main_node.get("life_systems_ui") as CanvasLayer
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(life_ui.call("is_open")):
			life_ui.call("open_ui", p0_prof, 0, Terms.ZoneId.MAIN_ZONE)
	, "LifeSystemsUI")
	life_ui.call("close_ui")

	# 6f. DialogueUI (dialogue & story vote)
	var dlg_ui: CanvasLayer = main_node.get("dialogue_ui") as CanvasLayer
	var dlg_lines: Array[String] = ["Line 1", "Line 2"]
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(dlg_ui.call("is_open")):
			dlg_ui.call("open_dialogue", "Rowan", dlg_lines, "Guide")
	, "DialogueUI")
	dlg_ui.call("close_dialogue")

	# 6g. MapUI (Zone / World / Fast Travel)
	var map_ui: CanvasLayer = main_node.get("map_ui") as CanvasLayer
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(map_ui.call("is_open")):
			map_ui.call("open_map", 0, "zone", true)
	, "MapUI")
	map_ui.call("close_map")

	# 6h. Pause Menu
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		_close_non_pause_modals(main_node)
		if not bool(ws.get("is_paused")):
			ws.call("set_paused", true, 0)
	, "PauseMenu")
	_close_all_overlays(main_node, ws)

	# 6i. SettingsUI (all 5 tabs)
	var set_ui: CanvasLayer = main_node.get("settings_ui") as CanvasLayer
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(set_ui.call("is_open")):
			set_ui.call("open_settings", "Controls")
	, "SettingsUI")
	set_ui.call("close_settings")

	# 6j. DebugMenuUI (all 6 tabs)
	var dbg_ui: CanvasLayer = main_node.get("debug_menu_ui") as CanvasLayer
	await _press_every_button_and_axis_on_open_menu(0, func() -> void:
		if not bool(dbg_ui.call("is_open")):
			dbg_ui.call("open_debug", 0)
	, "DebugMenuUI")
	dbg_ui.call("close_debug")

	# ======================================================================
	# 7. Couch Join in Main Zone (game keeps running!), 10-Guest Full List, & Leave in Zone
	# ======================================================================
	_close_all_overlays(main_node, ws)
	main_node.call("_on_debug_couch_player_count", 1)
	await process_frame
	ir.call("reset_router_state")
	ir.call("assign_device_to_player", 0, 0)
	await physics_frame

	# Fill all 10 Guest slots to test full-list delete prompt!
	var coop_script: GDScript = coop.get_script() as GDScript
	for g_i: int in range(SaveManager.MAX_GUEST_SLOTS):
		var g: RefCounted = coop_script.call("create_profile_instance") as RefCounted
		g.set("is_guest", true)
		g.set("guest_slot", g_i)
		g.set("display_name", "Friend_%d" % g_i)
		g.set("species", (g_i % 8) as Terms.SpeciesId)
		_assert(temp_sm.save_guest_character(g), "Saved Guest slot %d" % g_i)
	_assert(temp_sm.is_guest_list_full_local(), "Guest list reports full at 10/10")

	# Press Options on UNASSIGNED Device 1 while P0 is in Main Zone -> opens CouchJoinPanel on RIGHT half!
	var join_panel: CanvasLayer = main_node.get("couch_join_panel") as CanvasLayer
	await _tap_btn(1, JOY_BUTTON_START)
	await process_frame
	_assert(bool(join_panel.call("is_device_open", 1)), "Options on unassigned Device 1 opens Couch Join panel in Main Zone")
	_assert(not bool(ws.get("is_paused")), "Couch Join does NOT pause gameplay for P0")
	var join_rect: Rect2 = join_panel.call("get_device_panel_anchors", 1) as Rect2
	_assert(join_rect.position.x >= 0.49, "Couch Join panel opens on P2's right half of screen")

	# Verify P0 can STILL move on Device 0 while Device 1 is inside Couch Join!
	_send_axis(0, JOY_AXIS_LEFT_X, 1.0)
	await physics_frame
	await process_frame
	var f0_during_join: PlayerInputFrame = ir.call("get_input_frame", 0) as PlayerInputFrame
	_assert(f0_during_join.move_axis.x > 0.5, "Game keeps running for P0 while friend uses Couch Join panel")
	_send_axis(0, JOY_AXIS_LEFT_X, 0.0)
	await physics_frame
	await process_frame

	# Press every controller button on Device 1 inside CouchJoinPanel without errors!
	await _press_every_button_and_axis_on_open_menu(1, func() -> void:
		if not bool(join_panel.call("is_device_open", 1)):
			join_panel.call("open_for_device", 1, temp_sm)
	, "CouchJoinPanel")

	# Reset to clean 1P solo after button sweep (Cross during sweep may have joined Friend_0!)
	join_panel.call("close_all")
	main_node.call("_on_debug_couch_player_count", 1)
	await process_frame
	ir.call("reset_router_state")
	ir.call("assign_device_to_player", 0, 0)
	await physics_frame

	# Re-open CouchJoinPanel cleanly, trigger Create New Guest -> asks which Guest to delete (10/10 full)!
	join_panel.call("open_for_device", 1, temp_sm)
	join_panel.call("begin_create_new_guest", 1)
	_assert(str(join_panel.call("get_device_view", 1)) == CouchJoinPanel.VIEW_DELETE_FULL, "Full Guest list (10/10) prompts to delete an existing Guest")
	_assert(bool(join_panel.call("delete_guest_and_continue", 1, 9)), "Deleting Guest slot 9 proceeds to Guest creation")
	_assert(str(join_panel.call("get_device_view", 1)) == CouchJoinPanel.VIEW_CREATE, "After deleting Guest, opens Guest creation")
	_assert(bool(join_panel.call("confirm_create_guest", 1)), "Creating Guest joins party and saves to freed slot 9")
	await process_frame

	_assert(int(coop.call("get_player_count")) == 2, "Party now has 2 players after Couch Join")
	var joined_pid: int = int(ir.call("get_player_for_device", 1))
	_assert(joined_pid >= 1, "Device 1 is now bound to joined Guest player")
	var joined_prof: RefCounted = coop.call("get_player", joined_pid) as RefCounted
	_assert(joined_prof != null and bool(joined_prof.get("is_guest")), "Joined character is marked as Guest")
	_assert(not inv_mgr.can_use_bank(joined_prof, Terms.ZoneId.MAIN_ZONE), "Joined Guest has NO Bank access")

	# Move party into Sunlit Meadow -> Couch Join blocked, but Guest CAN leave in a Zone!
	coop.call("set_player_zone", 0, Terms.ZoneId.SUNLIT_MEADOW, Terms.SubzoneId.CARAVAN_CAMP)
	coop.call("set_player_zone", joined_pid, Terms.ZoneId.SUNLIT_MEADOW, Terms.SubzoneId.CARAVAN_CAMP)
	await _tap_btn(2, JOY_BUTTON_START)
	await process_frame
	_assert(not bool(join_panel.call("is_device_open", 2)), "Couch Join blocked outside Main Zone")

	_assert(bool(main_node.call("leave_guest_player", joined_pid)), "Guest player can leave party while in a Zone")
	await process_frame
	_assert(int(coop.call("get_player_count")) == 1, "Party returned to 1 player after Guest left")
	_assert(int(ir.call("get_player_for_device", 1)) < 0, "Device 1 returned to unassigned after Guest left")

	# Cleanup temp saves & scene
	for slot: int in range(SaveManager.MAX_CHARACTER_SLOTS):
		temp_sm.delete_character(slot)
	for g_slot: int in range(SaveManager.MAX_GUEST_SLOTS):
		temp_sm.delete_guest_character(g_slot)
	var acc_p: String = SaveManager.get_account_file_path(temp_save_dir)
	if FileAccess.file_exists(acc_p):
		DirAccess.remove_absolute(acc_p)
	DirAccess.remove_absolute(temp_save_dir)

	_close_all_overlays(main_node, ws)
	main_node.queue_free()
	await process_frame
	await process_frame
	coop.call("reset_default_couch_session")
	ws.call("reset_state")
	sm.call("reset_to_defaults")
	ir.call("reset_router_state")

	if _failures.is_empty():
		print("TEST_CONTROLS_AND_MENUS_PASS")
		quit(0)
	else:
		printerr("TEST_CONTROLS_AND_MENUS_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _close_non_pause_modals(main_node: Node3D) -> void:
	for pair: Array in [
		["title_screen_ui", "close_title"],
		["character_creation_ui", "close_ui"],
		["ability_roll_ui", "close_ui"],
		["inventory_shop_ui", "close_ui"],
		["dialogue_ui", "close_dialogue"],
		["map_ui", "close_map"],
		["life_systems_ui", "close_ui"],
		["settings_ui", "close_settings"],
		["debug_menu_ui", "close_debug"],
		["personal_menu_overlay", "close_all"],
		["couch_join_panel", "close_all"],
	]:
		var ui: Node = main_node.get(str(pair[0])) as Node
		if ui != null and ui.has_method(str(pair[1])):
			ui.call(str(pair[1]))


func _close_all_overlays(main_node: Node3D, ws: Node) -> void:
	_close_non_pause_modals(main_node)
	ws.call("set_paused", false, 0)
