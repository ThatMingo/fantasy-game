extends SceneTree
## End-to-end co-op integration test loading res://scenes/main.tscn headless.
## Run via: Godot --headless --path . --script res://tests/test_integration.gd

var _failures: Array[String] = []
var _damage_events: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("ASSERTION FAILED: " + msg)


func _on_damage_dealt(target_id: int, packet: CombatTypes.DamagePacket, result: CombatTypes.DamageResult) -> void:
	_damage_events.append({
		"target_id": target_id,
		"packet": packet,
		"result": result,
	})


func _run_tests() -> void:
	var coop: Node = root.get_node("CoopSession")
	var world_state: Node = root.get_node("WorldState")
	var settings_mgr: Node = root.get_node("SettingsManager")
	var event_bus: Node = root.get_node("EventBus")
	var input_router: Node = root.get_node("InputRouter")
	var ability_runner_script: GDScript = load("res://scripts/combat/ability_runner.gd") as GDScript

	coop.call("reset_default_couch_session")
	world_state.call("reset_state")
	settings_mgr.call("reset_to_defaults")
	input_router.call("clear_injected_frames")
	ability_runner_script.call("clear_synergy_registry")

	if not event_bus.is_connected("damage_dealt", _on_damage_dealt):
		event_bus.connect("damage_dealt", _on_damage_dealt)

	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "res://scenes/main.tscn loads cleanly")
	if main_packed == null:
		quit(1)
		return

	var main_node: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main_node)

	# Allow _ready and initial physics frames to settle
	await process_frame
	await physics_frame
	await process_frame

	# 0. Launches cleanly onto Title Screen (Continue, Characters, Join Online, Settings, Quit)
	var title_ui: CanvasLayer = main_node.get("title_screen_ui") as CanvasLayer
	_assert(title_ui != null and bool(title_ui.call("is_open")), "Game launches onto Title Screen")
	main_node.call("enter_gameplay_for_test")
	await physics_frame

	var p0: CharacterBody3D = main_node.call("get_player_node", 0) as CharacterBody3D
	var p1: CharacterBody3D = main_node.call("get_player_node", 1) as CharacterBody3D
	var rig: Control = main_node.get("camera_rig") as Control
	var zone_mgr: Node = main_node.get("zone_manager") as Node

	# 1. Clean boot in Main Zone (Sunlit Plaza), camera SHARED
	_assert(p0 != null and p1 != null, "P0 Pip and P1 Clover spawned")
	var p0_prof: RefCounted = p0.get("profile") as RefCounted
	var p1_prof: RefCounted = p1.get("profile") as RefCounted
	_assert(str(p0_prof.get("display_name")) == "Pip" and str(p1_prof.get("display_name")) == "Clover", "Profiles match Pip and Clover")
	_assert(int(p0_prof.get("current_zone")) == int(Terms.ZoneId.MAIN_ZONE), "P0 starts in Main Zone")
	_assert(int(p0_prof.get("current_subzone")) == int(Terms.SubzoneId.SUNLIT_PLAZA), "P0 starts in Sunlit Plaza")
	_assert(rig != null and not bool(rig.get("is_split")), "Camera starts in SHARED mode")

	# 2. Separating P0 & P1 splits camera; regrouping merges
	p0.global_position = Vector3(-12.0, 0.2, -2.0)
	p1.global_position = Vector3(8.0, 0.2, -2.0)
	for _i: int in range(24):
		rig.call("update_camera", 0.05)
	_assert(bool(rig.get("is_split")), "Camera splits when P0 and P1 separate beyond 14.5m")

	p0.global_position = Vector3(-2.0, 0.2, -2.0)
	p1.global_position = Vector3(2.0, 0.2, -2.0)
	for _i: int in range(24):
		rig.call("update_camera", 0.05)
	_assert(not bool(rig.get("is_split")), "Camera merges back to SHARED when P0 and P1 regroup")

	# 3. P0 hits Training Dummy -> damage resolved & EventBus.damage_dealt emitted
	var dummy: Node3D = null
	var interactables: Array = main_node.get("interactable_nodes") as Array
	for item: Variant in interactables:
		if item is Node3D and str((item as Node3D).get("interactable_type")) == "training_dummy":
			dummy = item as Node3D
			break
	_assert(dummy != null, "Training Dummy exists in Main Zone")

	_damage_events.clear()
	p0.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.3)
	await physics_frame
	var atk_frame: PlayerInputFrame = PlayerInputFrame.new()
	atk_frame.player_id = 0
	atk_frame.aim_axis = Vector2(1.0, -1.0)
	atk_frame.attack_just_pressed = true
	p0.call("apply_input_frame", atk_frame, 0.016)
	await physics_frame
	await physics_frame

	var dummy_actor_id: int = int(dummy.get("actor_id"))
	var hit_dummy: bool = false
	for ev: Dictionary in _damage_events:
		if int(ev.get("target_id", -1)) == dummy_actor_id:
			var res: CombatTypes.DamageResult = ev.get("result") as CombatTypes.DamageResult
			if res != null and res.final_amount > 0.0:
				hit_dummy = true
				break
	_assert(hit_dummy, "P0 basic attack hits Training Dummy and emits EventBus.damage_dealt")

	# 4. P0 attacks P1 -> friendly fire negated (0 damage to P1)
	var p1_hp_before: float = float(p1_prof.get("hp"))
	p1.global_position = p0.global_position + Vector3(0.0, 0.0, -1.2)
	await physics_frame
	var ff_frame: PlayerInputFrame = PlayerInputFrame.new()
	ff_frame.player_id = 0
	ff_frame.aim_axis = Vector2(1.0, -1.0)
	ff_frame.attack_just_pressed = true
	p0.call("apply_input_frame", ff_frame, 0.45)
	await physics_frame
	await physics_frame
	_assert(is_equal_approx(float(p1_prof.get("hp")), p1_hp_before), "Friendly fire between teammates deals 0 damage")

	# 5. P0 enters Sunlit Meadow & Caravan Camp -> personal discovery unlocks meadow_caravan_camp for P0 only
	p0.global_position = Vector3(0.0, 0.2, 42.0)
	p1.global_position = Vector3(0.0, 0.2, -2.0)
	zone_mgr.call("update_player_location", 0, p0.global_position)
	zone_mgr.call("update_player_location", 1, p1.global_position)
	_assert(int(p0_prof.get("current_zone")) == int(Terms.ZoneId.SUNLIT_MEADOW), "P0 enters Sunlit Meadow")
	_assert(int(p0_prof.get("current_subzone")) == int(Terms.SubzoneId.CARAVAN_CAMP), "P0 enters Caravan Camp")
	var p0_ft: Array = p0_prof.get("discovered_fast_travel") as Array
	var p1_ft: Array = p1_prof.get("discovered_fast_travel") as Array
	_assert("meadow_caravan_camp" in p0_ft, "P0 unlocks meadow_caravan_camp Fast Travel Point")
	_assert(int(p1_prof.get("current_zone")) == int(Terms.ZoneId.MAIN_ZONE), "P1 remains in Main Zone")
	_assert(not ("meadow_caravan_camp" in p1_ft), "P1 does NOT auto-unlock P0's Fast Travel discovery")

	# 6. P0 flame_arc + P1 gale_gust -> Cooperative Ability Synergy (Blazing Tempest) fires!
	var synergy_spy: Dictionary = {"fired": false, "id": ""}
	var syn_cb: Callable = func(syn: CombatTypes.SynergyDef, _pids: Array[int], _pos: Vector3) -> void:
		if syn != null:
			synergy_spy["fired"] = true
			synergy_spy["id"] = syn.id
	event_bus.connect("synergy_triggered", syn_cb)

	p0.global_position = Vector3(-1.5, 1.45, 89.0)
	p1.global_position = Vector3(1.5, 1.45, 89.0)
	p0_prof.set("mana", float(p0_prof.call("get_effective_max_mana")))
	p1_prof.set("mana", float(p1_prof.call("get_effective_max_mana")))

	var runners: Dictionary = main_node.get("ability_runners") as Dictionary
	var r0: Node = runners[0] as Node
	var r1: Node = runners[1] as Node
	_assert(bool(r0.call("trigger_ability", 0, p0.global_position, Vector3(0.0, 0.0, 1.0))), "P0 casts flame_arc")
	_assert(bool(r1.call("trigger_ability", 0, p1.global_position, Vector3(0.0, 0.0, 1.0))), "P1 casts gale_gust nearby")
	_assert(bool(synergy_spy["fired"]) and str(synergy_spy["id"]) == "blazing_tempest", "Cooperative Ability Synergy Blazing Tempest triggers")
	event_bus.disconnect("synergy_triggered", syn_cb)

	# 7. Defeating the 3 Briar Overlook objective enemies completes Main Objective & awards Ability Rolls
	var objective_enemies: Array[Node3D] = []
	var all_enemies: Array = main_node.get("enemy_nodes") as Array
	for en_val: Variant in all_enemies:
		if en_val is Node3D and bool((en_val as Node3D).get("is_objective_target")):
			objective_enemies.append(en_val as Node3D)
	_assert(objective_enemies.size() == 3, "Briar Overlook has 3 Main Objective enemy targets")

	for target_enemy: Node3D in objective_enemies:
		var fatal_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
		fatal_pkt.attacker_id = 0
		fatal_pkt.attacker_team = Terms.Team.PLAYERS
		fatal_pkt.base_amount = 999.0
		var fatal_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
		fatal_res.final_amount = 999.0
		target_enemy.call("apply_damage_result", fatal_res, fatal_pkt)

	_assert(bool(world_state.get("main_objective_completed")), "Main Objective completes after 3 Briar Overlook targets defeated")
	_assert(int(world_state.call("get_pending_ability_roll_count", 0)) >= 1, "P0 awarded pending Ability Roll")
	_assert(int(world_state.call("get_pending_ability_roll_count", 1)) >= 1, "P1 awarded pending Ability Roll")

	# 8. Full-party downed triggers party_wiped and respawns party at Caravan Camp with full HP and 0 Gold/XP loss
	p0_prof.set("gold", 77)
	p0_prof.set("xp", 45)
	p1_prof.set("gold", 63)
	p1_prof.set("xp", 30)

	var wipe_spy: Dictionary = {"wiped": false, "pos": Vector3.ZERO}
	var wipe_cb: Callable = func(respawn_pos: Vector3) -> void:
		wipe_spy["wiped"] = true
		wipe_spy["pos"] = respawn_pos
	event_bus.connect("party_wiped", wipe_cb)

	var lethal_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	lethal_pkt.attacker_id = 9999
	lethal_pkt.attacker_team = Terms.Team.ENEMIES
	lethal_pkt.base_amount = 500.0

	var res0: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	res0.final_amount = 500.0
	p0.call("apply_damage_result", res0, lethal_pkt)
	_assert(bool(p0.call("is_downed")) and not bool(wipe_spy["wiped"]), "Party stays alive while P1 is still standing")

	var res1: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	res1.final_amount = 500.0
	p1.call("apply_damage_result", res1, lethal_pkt)
	_assert(bool(wipe_spy["wiped"]), "Full-party downed emits party_wiped")
	event_bus.disconnect("party_wiped", wipe_cb)

	var camp_pos: Vector3 = Vector3(0.0, 0.0, 42.0)
	_assert((wipe_spy["pos"] as Vector3).distance_to(camp_pos) < 1.0, "Respawn position resolves to unlocked Caravan Camp")
	_assert(not bool(p0.call("is_downed")) and not bool(p1.call("is_downed")), "Both players revived after party wipe")
	_assert(is_equal_approx(float(p0_prof.get("hp")), float(p0_prof.call("get_effective_max_hp"))), "P0 restored to full HP")
	_assert(is_equal_approx(float(p1_prof.get("hp")), float(p1_prof.call("get_effective_max_hp"))), "P1 restored to full HP")
	_assert(p0.global_position.distance_to(camp_pos) < 3.0, "P0 respawned at Caravan Camp")
	_assert(p1.global_position.distance_to(camp_pos) < 3.0, "P1 respawned at Caravan Camp")
	_assert(int(p0_prof.get("gold")) == 77 and int(p0_prof.get("xp")) == 45, "P0 retains all Gold and XP")
	_assert(int(p1_prof.get("gold")) == 63 and int(p1_prof.get("xp")) == 30, "P1 retains all Gold and XP")

	# 9. Pause & Unpause round-trip via InputRouter + single healing_applied check
	var pause_on: PlayerInputFrame = PlayerInputFrame.new()
	pause_on.player_id = 0
	pause_on.pause_just_pressed = true
	input_router.call("inject_input_frame", 0, pause_on)
	await physics_frame
	_assert(bool(world_state.get("is_paused")) and paused, "Pressing pause pauses WorldState and SceneTree")

	input_router.call("clear_injected_frames")
	await physics_frame

	var pause_off: PlayerInputFrame = PlayerInputFrame.new()
	pause_off.player_id = 0
	pause_off.pause_just_pressed = true
	input_router.call("inject_input_frame", 0, pause_off)
	await physics_frame
	_assert(not bool(world_state.get("is_paused")) and not paused, "Pressing pause again unpauses WorldState and SceneTree")
	input_router.call("clear_injected_frames")

	var heal_events: Array[int] = [0]
	var heal_cb: Callable = func(_tid: int, _amt: float, _src: int, _pos: Vector3) -> void:
		heal_events[0] += 1
	event_bus.connect("healing_applied", heal_cb)
	p0.global_position = Vector3(-10.0, 0.2, -2.0)
	p1.global_position = Vector3(10.0, 0.2, -2.0)
	p1_prof.set("hp", 50.0)
	p1_prof.set("mana", float(p1_prof.call("get_effective_max_mana")))
	r1.call("trigger_ability", 1, p1.global_position, Vector3(0.0, 0.0, 1.0))
	event_bus.disconnect("healing_applied", heal_cb)
	_assert(heal_events[0] == 1, "Single-target Mending Bloom emits EventBus.healing_applied exactly once")

	# 10. Full-game systems, 7 UI overlays, XP leveling, PvP Arena, Training Grounds, & Elemental Reactions
	for sys_prop: String in [
		"elemental_interactions", "encounter_manager", "quest_manager", "group_vote_system",
		"inventory_manager", "merchant_system", "save_manager", "ability_roll_system",
		"passive_engine", "crafting_system", "stitching_shop", "housing_system",
		"guild_system", "arena_training_system"
	]:
		_assert(main_node.get(sys_prop) != null, "Main scene wires system: " + sys_prop)

	for ui_prop: String in [
		"character_creation_ui", "ability_roll_ui", "inventory_shop_ui",
		"dialogue_ui", "map_ui", "life_systems_ui", "settings_ui"
	]:
		_assert(main_node.get(ui_prop) != null, "Main scene attaches UI overlay: " + ui_prop)

	var housing_sys: RefCounted = main_node.get("housing_system") as RefCounted
	_assert(bool(housing_sys.call("owns_home", p0_prof, "starting_inn_room")), "P0 starts with Starting Home above the inn")

	# XP routing through CharacterProgression.grant_xp()
	var lvl_spy: Array[int] = [0]
	var lvl_cb: Callable = func(_pid: int, new_lvl: int, _pts: int) -> void:
		lvl_spy[0] = new_lvl
	event_bus.connect("character_leveled_up", lvl_cb)
	var lvl_before: int = int(p0_prof.get("level"))
	var pts_before: int = int(p0_prof.get("unspent_stat_points"))
	coop.call("award_personal_loot", 0, {"id": "quest_bonus", "type": "currency", "xp": 100})
	event_bus.disconnect("character_leveled_up", lvl_cb)
	_assert(int(p0_prof.get("level")) > lvl_before, "Gameplay XP routes through CharacterProgression.grant_xp() to level up")
	_assert(int(p0_prof.get("unspent_stat_points")) > pts_before, "Leveling up grants unspent Stat Points")
	_assert(lvl_spy[0] >= 2, "EventBus.character_leveled_up emitted on XP threshold")

	# PvP Arena: friendly fire enabled inside bounds, disabled outside
	var pvp_bounds: AABB = world_state.get("pvp_arena_bounds") as AABB
	var pvp_center: Vector3 = pvp_bounds.position + pvp_bounds.size * 0.5
	pvp_center.y = 0.2
	p0.global_position = pvp_center + Vector3(0.0, 0.0, 0.4)
	p1.global_position = p0.global_position + Vector3(0.0, 0.0, -1.2)
	zone_mgr.call("update_player_location", 0, p0.global_position)
	zone_mgr.call("update_player_location", 1, p1.global_position)
	_assert(bool(p0_prof.get("is_in_pvp_arena")) and bool(p1_prof.get("is_in_pvp_arena")), "Entering PvP Arena sets is_in_pvp_arena=true")
	var p1_pvp_hp_before: float = float(p1_prof.get("hp"))
	await physics_frame
	var pvp_atk: PlayerInputFrame = PlayerInputFrame.new()
	pvp_atk.player_id = 0
	pvp_atk.aim_axis = Vector2(1.0, -1.0)
	pvp_atk.attack_just_pressed = true
	p0.call("apply_input_frame", pvp_atk, 0.5)
	await physics_frame
	await physics_frame
	_assert(float(p1_prof.get("hp")) < p1_pvp_hp_before, "PvP Arena allows friendly fire between party members")

	p0.global_position = Vector3(-2.0, 0.2, -2.0)
	p1.global_position = Vector3(2.0, 0.2, -2.0)
	zone_mgr.call("update_player_location", 0, p0.global_position)
	zone_mgr.call("update_player_location", 1, p1.global_position)
	_assert(not bool(p0_prof.get("is_in_pvp_arena")), "Exiting PvP Arena restores friendly fire protection")

	# Training Grounds DPS telemetry + Elemental Reaction (Water + Fire -> Steam Cloud)
	var training_spy: Array[float] = [0.0]
	var tr_cb: Callable = func(_pid: int, dps: float, _tot: float, _crits: int) -> void:
		training_spy[0] = dps
	event_bus.connect("training_stats_updated", tr_cb)

	var react_spy: Array[String] = []
	var rx_cb: Callable = func(reaction: CombatTypes.ElementalReactionDef, _pos: Vector3, _pid: int) -> void:
		if reaction != null:
			react_spy.append(reaction.id)
	event_bus.connect("elemental_reaction_triggered", rx_cb)

	var tg_bounds: AABB = world_state.get("training_grounds_bounds") as AABB
	p0.global_position = tg_bounds.position + tg_bounds.size * 0.5
	p0.global_position.y = 0.2
	zone_mgr.call("update_player_location", 0, p0.global_position)
	_assert(bool(p0_prof.get("is_in_training_grounds")), "Entering Training Grounds sets is_in_training_grounds=true")

	var water_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	water_pkt.attacker_id = 0
	water_pkt.attacker_team = Terms.Team.PLAYERS
	water_pkt.damage_type = Terms.DamageType.WATER
	water_pkt.base_amount = 10.0
	var water_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	water_res.final_amount = 10.0
	water_res.hit_position = dummy.global_position
	event_bus.emit_signal("damage_dealt", dummy_actor_id, water_pkt, water_res)

	var fire_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	fire_pkt.attacker_id = 0
	fire_pkt.attacker_team = Terms.Team.PLAYERS
	fire_pkt.damage_type = Terms.DamageType.FIRE
	fire_pkt.base_amount = 12.0
	var fire_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	fire_res.final_amount = 12.0
	fire_res.hit_position = dummy.global_position
	event_bus.emit_signal("damage_dealt", dummy_actor_id, fire_pkt, fire_res)

	event_bus.disconnect("training_stats_updated", tr_cb)
	event_bus.disconnect("elemental_reaction_triggered", rx_cb)
	_assert(training_spy[0] > 0.0, "Training Grounds records hits and emits EventBus.training_stats_updated")
	_assert("steam_cloud" in react_spy, "Water + Fire hits trigger Steam Cloud Elemental Reaction via Main")

	# HUD menu signals open & close all UI overlays cleanly
	var hud_node: CanvasLayer = main_node.get("hud") as CanvasLayer
	hud_node.emit_signal("open_character_requested")
	var char_ui: CanvasLayer = main_node.get("character_creation_ui") as CanvasLayer
	_assert(char_ui.visible, "open_character_requested opens CharacterCreationUI")
	char_ui.call("close_ui")

	hud_node.emit_signal("open_abilities_requested")
	var ab_ui: CanvasLayer = main_node.get("ability_roll_ui") as CanvasLayer
	_assert(bool(ab_ui.call("is_open")), "open_abilities_requested opens AbilityRollUI")
	ab_ui.call("close_ui")

	hud_node.emit_signal("open_inventory_requested")
	var inv_ui: CanvasLayer = main_node.get("inventory_shop_ui") as CanvasLayer
	_assert(bool(inv_ui.call("is_open")), "open_inventory_requested opens InventoryShopUI")
	inv_ui.call("close_ui")

	hud_node.emit_signal("open_services_requested")
	var life_ui: CanvasLayer = main_node.get("life_systems_ui") as CanvasLayer
	_assert(bool(life_ui.call("is_open")), "open_services_requested opens LifeSystemsUI")
	life_ui.call("close_ui")

	hud_node.emit_signal("open_map_requested")
	var m_ui: CanvasLayer = main_node.get("map_ui") as CanvasLayer
	_assert(bool(m_ui.call("is_open")), "open_map_requested opens MapUI")
	m_ui.call("close_map")

	hud_node.emit_signal("open_settings_requested")
	var set_ui: CanvasLayer = main_node.get("settings_ui") as CanvasLayer
	_assert(bool(set_ui.call("is_open")), "open_settings_requested opens SettingsUI")
	set_ui.call("close_settings")

	# 11. Regression checks: Heavy attack, Training Grounds safety & zero-reward practice enemy, NPC UI dispatch
	_damage_events.clear()
	p0_prof.set("stamina", float(p0_prof.call("get_effective_max_stamina")))
	p0.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.3)
	p0.call("apply_input_frame", PlayerInputFrame.new(), 1.0)
	await physics_frame
	_assert(bool(p0.call("heavy_attack", Vector3.INF, Vector3(0.0, 0.0, -1.0))), "P0 heavy_attack triggers in Main")
	await physics_frame
	await physics_frame
	var heavy_hit_dummy: bool = false
	for ev: Dictionary in _damage_events:
		if int(ev.get("target_id", -1)) == dummy_actor_id:
			var hres: CombatTypes.DamageResult = ev.get("result") as CombatTypes.DamageResult
			if hres != null and hres.final_amount > 0.0:
				heavy_hit_dummy = true
				break
	_assert(heavy_hit_dummy, "Heavy attack deals damage to Training Dummy in Main")

	# Training Grounds: lethal damage never kills/downs player & restores HP >= 1.0
	p0.global_position = tg_bounds.position + tg_bounds.size * 0.5
	p0.global_position.y = 0.2
	zone_mgr.call("update_player_location", 0, p0.global_position)
	_assert(bool(p0_prof.get("is_in_training_grounds")), "P0 inside Training Grounds for safety check")
	var tg_wipe_count: Array[int] = [0]
	var tg_wipe_cb: Callable = func(_pos: Vector3) -> void:
		tg_wipe_count[0] += 1
	event_bus.connect("party_wiped", tg_wipe_cb)
	var tg_lethal_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	tg_lethal_res.final_amount = 9999.0
	p0.call("apply_damage_result", tg_lethal_res, lethal_pkt)
	event_bus.disconnect("party_wiped", tg_wipe_cb)
	_assert(not bool(p0.call("is_downed")), "Player cannot be downed inside Training Grounds")
	_assert(is_equal_approx(float(p0_prof.get("hp")), 1.0), "Player HP clamps to >= 1.0 inside Training Grounds")
	_assert(tg_wipe_count[0] == 0, "Lethal hit in Training Grounds never triggers party_wiped")

	# Training Grounds practice enemy gives 0 Gold, 0 XP, and is not marked permanently defeated
	var practice_enemy: Node3D = null
	for en_val: Variant in main_node.get("enemy_nodes") as Array:
		if en_val is Node3D and bool((en_val as Node3D).get_meta("is_practice_enemy", false)):
			practice_enemy = en_val as Node3D
			break
	_assert(practice_enemy != null, "Training Grounds practice enemy exists in Main")
	if practice_enemy != null:
		var pe_id: String = str(practice_enemy.get("enemy_id"))
		var gold_before_pe: int = int(p0_prof.get("gold"))
		var xp_before_pe: int = int(p0_prof.get("xp"))
		var pe_pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
		pe_pkt.attacker_id = 0
		pe_pkt.attacker_team = Terms.Team.PLAYERS
		pe_pkt.base_amount = 999.0
		var pe_res: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
		pe_res.final_amount = 999.0
		practice_enemy.call("apply_damage_result", pe_res, pe_pkt)
		_assert(int(p0_prof.get("gold")) == gold_before_pe, "Training Grounds practice enemy gives 0 Gold")
		_assert(int(p0_prof.get("xp")) == xp_before_pe, "Training Grounds practice enemy gives 0 XP")
		_assert(not (world_state.get("defeated_enemy_ids") as Dictionary).has(pe_id), "Training Grounds practice enemy is not locked in defeated_enemy_ids")

	# NPC interactions open DialogueUI, InventoryShopUI, LifeSystemsUI, and Species Shop
	var dlg_ui: CanvasLayer = main_node.get("dialogue_ui") as CanvasLayer
	var npcs_arr: Array = main_node.get("npc_nodes") as Array
	var npc_specs_map: Dictionary = main_node.get("_npc_specs") as Dictionary
	var tested_dlg: bool = false
	var tested_merch: bool = false
	var tested_smith: bool = false
	var tested_species: bool = false
	for npc_val: Variant in npcs_arr:
		var npc_node: Node3D = npc_val as Node3D
		if npc_node == null:
			continue
		var nid: String = str(npc_node.get("npc_id"))
		var spec: Dictionary = npc_specs_map.get(nid, {}) as Dictionary
		var r_lower: String = str(spec.get("role", "")).to_lower()
		if not tested_dlg and bool(spec.get("has_full_dialogue", false)) and not ("guild" in r_lower and "steward" in r_lower) and not ("blacksmith" in r_lower) and not ("property" in r_lower) and not ("training" in r_lower):
			npc_node.call("interact", p0)
			_assert(bool(dlg_ui.call("is_open")), "Full-dialogue NPC opens DialogueUI: " + nid)
			dlg_ui.call("close_dialogue")
			tested_dlg = true
		elif not tested_merch and ("merchant" in r_lower or "vendor" in r_lower):
			npc_node.call("interact", p0)
			_assert(bool(inv_ui.call("is_open")) and int(inv_ui.call("get_screen_mode")) == 1 and int(inv_ui.call("get_visible_tab_count")) == 0, "Merchant NPC opens dedicated Merchant trade screen")
			inv_ui.call("close_ui")
			tested_merch = true
		elif not tested_smith and "blacksmith" in r_lower:
			npc_node.call("interact", p0)
			_assert(bool(life_ui.call("is_open")) and int(life_ui.call("get_current_tab")) == 0, "Blacksmith NPC opens LifeSystemsUI Crafting tab")
			life_ui.call("close_ui")
			tested_smith = true
		elif not tested_species and ("species" in r_lower or "stylist" in r_lower):
			npc_node.call("interact", p0)
			_assert(char_ui.visible, "Species Stylist NPC opens Species Shop UI")
			char_ui.call("close_ui")
			tested_species = true
	_assert(tested_dlg and tested_merch and tested_smith and tested_species, "Verified Story NPC, Merchant, Blacksmith, and Species NPC interactions in Main")

	# Clean up
	event_bus.disconnect("damage_dealt", _on_damage_dealt)
	main_node.queue_free()
	await process_frame
	await process_frame
	coop.call("reset_default_couch_session")
	world_state.call("reset_state")
	settings_mgr.call("reset_to_defaults")
	input_router.call("clear_injected_frames")
	ability_runner_script.call("clear_synergy_registry")

	if _failures.is_empty():
		print("TEST_INTEGRATION_PASS")
		quit(0)
	else:
		printerr("TEST_INTEGRATION_FAIL: %d failures" % _failures.size())
		quit(1)
