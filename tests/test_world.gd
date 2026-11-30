extends SceneTree
## Headless verification suite for MainZoneBuilder, WildZoneBuilder,
## DayNightCycle, and ZoneManager.

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("ASSERT FAILED: " + msg)


func _count_static_bodies(node: Node) -> int:
	var count: int = 0
	if node is StaticBody3D:
		var sb: StaticBody3D = node as StaticBody3D
		if (sb.collision_layer & Terms.LAYER_WORLD) != 0 and sb.get_child_count() > 0:
			count += 1
	for child: Node in node.get_children():
		count += _count_static_bodies(child)
	return count


func _run_tests() -> void:
	var coop: Node = root.get_node("CoopSession")
	var world_state: Node = root.get_node("WorldState")
	var event_bus: Node = root.get_node("EventBus")

	coop.call("reset_default_couch_session")
	world_state.call("reset_state")

	var test_root: Node3D = Node3D.new()
	test_root.name = "TestWorldRoot"
	root.add_child(test_root)

	# 1. MainZoneBuilder checks
	var main_data: Dictionary = MainZoneBuilder.build(test_root)
	var main_root: Node3D = main_data.get("root") as Node3D
	_assert(main_root != null, "MainZoneBuilder should return a root Node3D")
	_assert(_count_static_bodies(main_root) >= 10, "MainZone should have >= 10 StaticBody3D collision bodies on LAYER_WORLD")

	var main_lanterns: Array[OmniLight3D] = main_data.get("lantern_lights", []) as Array[OmniLight3D]
	var main_emissive: Array[StandardMaterial3D] = main_data.get("emissive_materials", []) as Array[StandardMaterial3D]
	var main_npcs: Array[Dictionary] = main_data.get("npc_spawns", []) as Array[Dictionary]
	var main_interactables: Array[Dictionary] = main_data.get("interactable_spawns", []) as Array[Dictionary]
	var main_player_spawns: Array[Vector3] = main_data.get("player_spawns", []) as Array[Vector3]
	var main_regions: Array[Dictionary] = main_data.get("subzone_regions", []) as Array[Dictionary]

	_assert(main_lanterns.size() >= 6, "MainZone should include lantern OmniLight3Ds")
	_assert(main_emissive.size() >= 1, "MainZone should include emissive materials")
	_assert(main_npcs.size() >= 3, "MainZone should include NPC spawn markers")
	_assert(main_player_spawns.size() >= 2, "MainZone should provide at least 2 player spawns")
	_assert(main_regions.size() >= 3, "MainZone should register >= 3 subzone regions")

	var has_dummy: bool = false
	var has_main_wagon: bool = false
	for item: Dictionary in main_interactables:
		var t: String = str(item.get("type", ""))
		var pos: Vector3 = item.get("position", Vector3.ZERO) as Vector3
		if t == "training_dummy" and pos.distance_to(Vector3(21.0, 1.4, -4.0)) < 0.1:
			has_dummy = true
		elif t == "fast_travel_wagon" and pos.distance_to(Vector3(4.5, 0.0, 11.5)) < 0.1:
			has_main_wagon = true
	_assert(has_dummy, "MainZone must mark training_dummy at (21.0, 1.4, -4.0)")
	_assert(has_main_wagon, "MainZone must mark fast_travel_wagon at (4.5, 0.0, 11.5)")

	# 2. WildZoneBuilder checks
	var wild_data: Dictionary = WildZoneBuilder.build(test_root)
	var wild_root: Node3D = wild_data.get("root") as Node3D
	_assert(wild_root != null, "WildZoneBuilder should return a root Node3D")
	_assert(_count_static_bodies(wild_root) >= 12, "Sunlit Meadow should have >= 12 StaticBody3D collision bodies on LAYER_WORLD")

	var wild_lanterns: Array[OmniLight3D] = wild_data.get("lantern_lights", []) as Array[OmniLight3D]
	var wild_emissive: Array[StandardMaterial3D] = wild_data.get("emissive_materials", []) as Array[StandardMaterial3D]
	var wild_npcs: Array[Dictionary] = wild_data.get("npc_spawns", []) as Array[Dictionary]
	var wild_enemies: Array[Dictionary] = wild_data.get("enemy_spawns", []) as Array[Dictionary]
	var wild_interactables: Array[Dictionary] = wild_data.get("interactable_spawns", []) as Array[Dictionary]
	var wild_regions: Array[Dictionary] = wild_data.get("subzone_regions", []) as Array[Dictionary]

	_assert(wild_lanterns.size() >= 3, "WildZone should include lantern OmniLight3Ds")
	_assert(wild_npcs.size() >= 1, "WildZone should include Traveling Merchant NPC spawn")
	_assert(wild_regions.size() >= 3, "WildZone should register >= 3 subzone regions")

	var obj_count: int = 0
	var has_warden: bool = false
	for enemy: Dictionary in wild_enemies:
		if bool(enemy.get("is_objective_target", false)):
			obj_count += 1
			if str(enemy.get("enemy_type", "")) == "briar_warden":
				has_warden = true
	_assert(obj_count == 3, "Briar Overlook must have exactly 3 Main Objective targets, got %d" % obj_count)
	_assert(has_warden, "Briar Overlook must include Elite briar_warden objective target")
	_assert(wild_enemies.size() >= 8, "WildZone should include regular + glade + objective enemy spawns")

	var has_camp_wagon: bool = false
	var has_statue_chest: bool = false
	for item: Dictionary in wild_interactables:
		var t: String = str(item.get("type", ""))
		var pos: Vector3 = item.get("position", Vector3.ZERO) as Vector3
		if t == "fast_travel_wagon" and pos.distance_to(Vector3(4.0, 0.0, 41.0)) < 0.1:
			has_camp_wagon = true
		elif t == "treasure_chest" and pos.distance_to(Vector3(-26.0, 0.0, 66.0)) < 0.1:
			has_statue_chest = true
	_assert(has_camp_wagon, "WildZone must mark Caravan Camp fast_travel_wagon at (4.0, 0.0, 41.0)")
	_assert(has_statue_chest, "WildZone must mark Collapsed Statue treasure_chest at (-26.0, 0.0, 66.0)")

	# 3. DayNightCycle transitions
	var cycle: DayNightCycle = DayNightCycle.new()
	cycle.auto_advance = false
	test_root.add_child(cycle)
	cycle.register_lanterns(main_lanterns)
	cycle.register_lanterns(wild_lanterns)
	cycle.register_emissive_materials(main_emissive)
	cycle.register_emissive_materials(wild_emissive)

	cycle.apply_time_of_day(6.0, 0.0)
	_assert(cycle.sun_light != null and cycle.sun_light.shadow_enabled, "DirectionalLight3D must have shadows enabled")
	_assert(cycle.sun_light.light_energy > 0.25, "Dawn sun light should be active")

	cycle.apply_time_of_day(12.0, 0.0)
	var noon_energy: float = cycle.sun_light.light_energy
	_assert(noon_energy > 0.9, "Noon sun light energy should be high (> 0.9), got %.2f" % noon_energy)
	for l: OmniLight3D in cycle.lantern_lights:
		_assert(l.light_energy < 0.02 and not l.visible, "Lanterns must be OFF at noon (12.0)")

	cycle.apply_time_of_day(19.0, 0.5)
	for l: OmniLight3D in cycle.lantern_lights:
		_assert(l.light_energy > 0.5 and l.visible, "Lanterns must fade ON by dusk (19.0)")

	cycle.apply_time_of_day(0.0, 1.0)
	var midnight_energy: float = cycle.sun_light.light_energy
	_assert(midnight_energy < noon_energy * 0.5, "Midnight directional light energy should be lower than noon")
	for l: OmniLight3D in cycle.lantern_lights:
		_assert(l.light_energy > 0.5 and l.visible, "Lanterns must be ON at midnight (0.0)")

	# 4. ZoneManager personal discovery & Fast Travel unlock checks
	var zone_mgr: ZoneManager = ZoneManager.new()
	test_root.add_child(zone_mgr)
	zone_mgr.bind_day_night_cycle(cycle)
	zone_mgr.register_subzone_regions(main_regions)
	zone_mgr.register_subzone_regions(wild_regions)

	var banner_state: Dictionary = {"count": 0, "last_title": ""}
	var banner_cb: Callable = func(title: String, _subtitle: String, _color: Color) -> void:
		banner_state["count"] = int(banner_state["count"]) + 1
		banner_state["last_title"] = title
	event_bus.connect("notification_banner", banner_cb)

	# P0 enters Sunlit Meadow -> Caravan Camp; P1 stays in Main Zone -> Sunlit Plaza
	zone_mgr.update_player_location(1, Vector3(-2.0, 0.2, -2.0))
	zone_mgr.update_player_location(0, Vector3(0.0, 0.0, 42.0))

	var p0: RefCounted = coop.call("get_player", 0) as RefCounted
	var p1: RefCounted = coop.call("get_player", 1) as RefCounted
	_assert(p0 != null and p1 != null, "Both P0 and P1 profiles must exist")

	var p0_zones: Array = p0.get("discovered_zones") as Array
	var p0_subzones: Array = p0.get("discovered_subzones") as Array
	var p0_ft: Array = p0.get("discovered_fast_travel") as Array
	var p1_zones: Array = p1.get("discovered_zones") as Array
	var p1_subzones: Array = p1.get("discovered_subzones") as Array
	var p1_ft: Array = p1.get("discovered_fast_travel") as Array

	_assert(Terms.ZoneId.SUNLIT_MEADOW in p0_zones, "P0 should discover Sunlit Meadow")
	_assert(Terms.SubzoneId.CARAVAN_CAMP in p0_subzones, "P0 should discover Caravan Camp")
	_assert("meadow_caravan_camp" in p0_ft, "P0 should unlock meadow_caravan_camp Fast Travel Point")

	_assert(not (Terms.ZoneId.SUNLIT_MEADOW in p1_zones), "P1 in Main Zone must NOT discover Sunlit Meadow yet")
	_assert(not (Terms.SubzoneId.CARAVAN_CAMP in p1_subzones), "P1 must NOT discover Caravan Camp yet")
	_assert(not ("meadow_caravan_camp" in p1_ft), "P1 must NOT unlock meadow_caravan_camp yet")
	_assert(int(banner_state["count"]) >= 1, "ZoneManager should emit EventBus.notification_banner on first discovery")
	_assert("Sunlit Meadow" in str(banner_state["last_title"]), "Notification banner title should mention Sunlit Meadow")

	# Check subzone coordinate mapping across remaining regions
	var loc_terrace: Dictionary = zone_mgr.resolve_location(Vector3(21.0, 1.4, -4.0))
	_assert(loc_terrace["subzone_id"] == Terms.SubzoneId.CANAL_TERRACE, "Training grounds must resolve to CANAL_TERRACE")
	var loc_gate: Dictionary = zone_mgr.resolve_location(Vector3(0.0, 0.0, 12.0))
	_assert(loc_gate["subzone_id"] == Terms.SubzoneId.ADVENTURERS_GATE, "Gate must resolve to ADVENTURERS_GATE")
	var loc_statue: Dictionary = zone_mgr.resolve_location(Vector3(-24.0, 0.0, 64.0))
	_assert(loc_statue["subzone_id"] == Terms.SubzoneId.COLLAPSED_STATUE, "Glade must resolve to COLLAPSED_STATUE")
	var loc_overlook: Dictionary = zone_mgr.resolve_location(Vector3(0.0, 1.4, 90.0))
	_assert(loc_overlook["subzone_id"] == Terms.SubzoneId.BRIAR_OVERLOOK, "Arena must resolve to BRIAR_OVERLOOK")

	if _failures == 0:
		print("TEST_WORLD_PASS")
		quit(0)
	else:
		print("TEST_WORLD_FAIL: %d failures" % _failures)
		quit(1)
