extends SceneTree
## Headless verification suite for Step (e): Rich, Multi-District Main Zone
## (5 interconnected districts, twin arched bridges, <= 28 deg ramps/stairs,
## 12+ lively NPCs, interactables, Training Grounds, PvP Arena, 4 player spawns).

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("ASSERT FAILED: " + msg)


func _collect_static_bodies(node: Node, out: Array[StaticBody3D]) -> void:
	if node is StaticBody3D:
		var sb: StaticBody3D = node as StaticBody3D
		if (sb.collision_layer & Terms.LAYER_WORLD) != 0 and sb.get_child_count() > 0:
			out.append(sb)
	for child: Node in node.get_children():
		_collect_static_bodies(child, out)


func _collect_ramp_angles(node: Node, out_angles: Array[float]) -> void:
	if node is StaticBody3D:
		var sb: StaticBody3D = node as StaticBody3D
		if "Ramp" in sb.name or "Stairs" in (String(sb.get_parent().name) if sb.get_parent() != null else ""):
			var tilt_x: float = absf(rad_to_deg(sb.rotation.x))
			var tilt_z: float = absf(rad_to_deg(sb.rotation.z))
			out_angles.append(maxf(tilt_x, tilt_z))
	for child: Node in node.get_children():
		_collect_ramp_angles(child, out_angles)


func _run_tests() -> void:
	var test_root: Node3D = Node3D.new()
	test_root.name = "TestMainZoneRoot"
	root.add_child(test_root)

	var data: Dictionary = MainZoneBuilder.build(test_root)
	var main_root: Node3D = data.get("root") as Node3D
	_assert(main_root != null, "MainZoneBuilder.build() must return root Node3D")

	# 1. Verify all 5 district groups + backdrop exist
	_assert(main_root.get_node_or_null("GroundAndTerraces") != null, "GroundAndTerraces exists")
	_assert(main_root.get_node_or_null("PlazaBuildingsAndMarket") != null, "Sunlit Plaza & Market Quarter exists")
	_assert(main_root.get_node_or_null("CanalAndBridges") != null, "Canal & Bridges exists")
	_assert(main_root.get_node_or_null("ArtisanTerraceWorkshops") != null, "Artisan Terrace Workshops exist")
	_assert(main_root.get_node_or_null("GuildhallAndResidentialQuarter") != null, "Guildhall & Residential Quarter exists")
	_assert(main_root.get_node_or_null("TrainingAndPvPWard") != null, "Training & PvP Ward exists")
	_assert(main_root.get_node_or_null("AdventurersGate") != null, "Adventurers' Gate exists")
	_assert(main_root.get_node_or_null("CapitalCityBackdrop") != null, "Distant Capital City Backdrop exists")

	# Twin arched bridges
	var bridges_parent: Node = main_root.get_node_or_null("CanalAndBridges")
	_assert(bridges_parent != null and bridges_parent.get_node_or_null("ArchedBridgeSouth") != null, "South Arched Stone Bridge exists")
	_assert(bridges_parent != null and bridges_parent.get_node_or_null("ArchedBridgeNorth") != null, "North Arched Stone Bridge exists")

	# 2. Verify LAYER_WORLD StaticBody3D collisions and gentle ramp angles (<= 28 deg)
	var bodies: Array[StaticBody3D] = []
	_collect_static_bodies(main_root, bodies)
	_assert(bodies.size() >= 45, "Multi-district Main Zone should have >= 45 LAYER_WORLD StaticBody3Ds, got %d" % bodies.size())

	var ramp_angles: Array[float] = []
	_collect_ramp_angles(main_root, ramp_angles)
	_assert(ramp_angles.size() >= 6, "Expected >= 6 bridge/stair ramp StaticBody3Ds, got %d" % ramp_angles.size())
	for deg: float in ramp_angles:
		_assert(deg <= 28.0, "Ramp/stair slope %.2f deg exceeds 28 deg limit" % deg)

	# 3. Verify all 8 Main Zone subzone_regions + exact bounds
	var regions: Array[Dictionary] = data.get("subzone_regions", []) as Array[Dictionary]
	var expected_subzones: Array[Terms.SubzoneId] = [
		Terms.SubzoneId.SUNLIT_PLAZA,
		Terms.SubzoneId.MARKET_QUARTER,
		Terms.SubzoneId.CANAL_TERRACE,
		Terms.SubzoneId.ARTISAN_TERRACE,
		Terms.SubzoneId.GUILDHALL_QUARTER,
		Terms.SubzoneId.TRAINING_GROUNDS,
		Terms.SubzoneId.PVP_ARENA,
		Terms.SubzoneId.ADVENTURERS_GATE,
	]
	var seen_subzones: Array[int] = []
	for reg: Dictionary in regions:
		seen_subzones.append(int(reg.get("subzone_id", -1)))
	for req_sz: Terms.SubzoneId in expected_subzones:
		_assert(int(req_sz) in seen_subzones, "subzone_regions missing %s" % Terms.subzone_name(req_sz))

	var pvp_bounds: Variant = data.get("pvp_arena_bounds", null)
	var tg_bounds: Variant = data.get("training_grounds_bounds", null)
	_assert(pvp_bounds is AABB and (pvp_bounds as AABB).has_volume(), "pvp_arena_bounds must be a valid non-empty AABB")
	_assert(tg_bounds is AABB and (tg_bounds as AABB).has_volume(), "training_grounds_bounds must be a valid non-empty AABB")

	# 4. Verify 4 player spawns in Sunlit Plaza
	var player_spawns: Array[Vector3] = data.get("player_spawns", []) as Array[Vector3]
	_assert(player_spawns.size() == 4, "Main Zone must provide 4 player spawns for 1-4 Local Couch Play, got %d" % player_spawns.size())

	# 5. Verify 12+ NPCs covering all required roles, dialogue lines & patrol waypoints
	var npcs: Array[Dictionary] = data.get("npc_spawns", []) as Array[Dictionary]
	_assert(npcs.size() >= 12, "Main Zone must have >= 12 NPCs, got %d" % npcs.size())
	var required_roles: Array[String] = [
		"merchant",
		"blacksmith",
		"stitching_shop",
		"species_shop",
		"banker",
		"real_estate",
		"guild_steward",
		"merchants_guild",
		"tradesfolk_guild",
		"townsfolk",
	]
	var seen_roles: Dictionary = {}
	var full_dialogue_count: int = 0
	var patrol_npc_count: int = 0
	for npc: Dictionary in npcs:
		var r: String = str(npc.get("npc_role", ""))
		seen_roles[r] = true
		var lines: Array = npc.get("dialogue_lines", []) as Array
		_assert(not lines.is_empty(), "NPC %s must have non-empty dialogue_lines" % str(npc.get("id", "?")))
		if bool(npc.get("has_full_dialogue", false)):
			full_dialogue_count += 1
		var wps: Array = npc.get("patrol_waypoints", []) as Array
		if wps.size() >= 2:
			patrol_npc_count += 1
	for req_role: String in required_roles:
		_assert(seen_roles.has(req_role), "npc_spawns missing npc_role '%s'" % req_role)
	_assert(full_dialogue_count >= 4, "Expected >= 4 NPCs with has_full_dialogue=true")
	_assert(patrol_npc_count >= 1, "Expected >= 1 strolling townsfolk NPC with patrol_waypoints")

	# 6. Verify interactables & practice enemy marker
	var interactables: Array[Dictionary] = data.get("interactable_spawns", []) as Array[Dictionary]
	var counts: Dictionary = {}
	var has_compat_dummy: bool = false
	var has_main_wagon: bool = false
	var guild_boards: Dictionary = {}
	var home_doors: Array[String] = []
	for item: Dictionary in interactables:
		var t: String = str(item.get("type", ""))
		counts[t] = int(counts.get(t, 0)) + 1
		var pos: Vector3 = item.get("position", Vector3.ZERO) as Vector3
		var meta: Dictionary = item.get("metadata", {}) as Dictionary
		if t == "training_dummy" and pos.distance_to(Vector3(21.0, 1.4, -4.0)) < 0.1:
			has_compat_dummy = true
		elif t == "fast_travel_wagon" and pos.distance_to(Vector3(4.5, 0.0, 11.5)) < 0.1:
			has_main_wagon = true
		elif t == "guild_board":
			guild_boards[int(meta.get("guild_id", -1))] = true
		elif t == "home_door":
			home_doors.append(str(meta.get("home_id", "")))

	_assert(has_compat_dummy, "Backwards-compatible training_dummy at (21.0, 1.4, -4.0) preserved")
	_assert(has_main_wagon, "Fast Travel Wagon at (4.5, 0.0, 11.5) preserved")
	_assert(int(counts.get("training_dummy", 0)) >= 3, "Expected >= 3 training dummies across Terrace + Training Grounds")
	_assert(int(counts.get("crafting_anvil", 0)) >= 1, "Expected Blacksmith crafting_anvil interactable")
	_assert(int(counts.get("stitching_counter", 0)) >= 1, "Expected Stitching Shop stitching_counter interactable")
	_assert(int(counts.get("bank_chest", 0)) >= 1, "Expected Bank bank_chest interactable")
	_assert(int(counts.get("species_mirror", 0)) >= 1, "Expected Species Shop species_mirror interactable")
	_assert(guild_boards.has(int(Terms.GuildId.ADVENTURERS_GUILD)), "Adventurers' Guild board exists")
	_assert(guild_boards.has(int(Terms.GuildId.MERCHANTS_GUILD)), "Merchants' Guild board exists")
	_assert(guild_boards.has(int(Terms.GuildId.TRADESFOLK_GUILD)), "Tradesfolk Guild board exists")
	_assert(home_doors.size() >= 4, "Expected 4 physical home_door interactables (Starting Inn + 3 Homes), got %d" % home_doors.size())

	var enemies: Array[Dictionary] = data.get("enemy_spawns", []) as Array[Dictionary]
	var has_practice_enemy: bool = false
	for en: Dictionary in enemies:
		if bool(en.get("is_practice_enemy", false)):
			var epos: Vector3 = en.get("position", Vector3.ZERO) as Vector3
			if (tg_bounds as AABB).has_point(epos):
				has_practice_enemy = true
	_assert(has_practice_enemy, "Training Grounds must include a practice-enemy spawn marker (is_practice_enemy: true) inside training_grounds_bounds")

	# 7. Verify lantern lights + emissive materials + DayNightCycle binding
	var lanterns: Array[OmniLight3D] = data.get("lantern_lights", []) as Array[OmniLight3D]
	var emissives: Array[StandardMaterial3D] = data.get("emissive_materials", []) as Array[StandardMaterial3D]
	_assert(lanterns.size() >= 15, "Expected >= 15 lantern/brazier/forge OmniLight3Ds across 5 districts, got %d" % lanterns.size())
	_assert(emissives.size() >= 3, "Expected >= 3 emissive materials (windows, lanterns, forge embers)")

	var cycle: DayNightCycle = DayNightCycle.new()
	cycle.auto_advance = false
	test_root.add_child(cycle)
	cycle.register_lanterns(lanterns)
	cycle.register_emissive_materials(emissives)
	cycle.apply_time_of_day(21.0, 0.0)
	for l: OmniLight3D in lanterns:
		_assert(l.visible and l.light_energy > 0.4, "Lanterns should illuminate Main Zone at night")

	if _failures == 0:
		print("TEST_MAIN_ZONE_PASS")
		quit(0)
	else:
		print("TEST_MAIN_ZONE_FAIL: %d failures" % _failures)
		quit(1)
