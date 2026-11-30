extends SceneTree
## Headless verification suite for Step (f):
## WildZoneBuilder (6 Subzones, 2 Fast Travel wagons, secrets, hazards, encounters),
## ZoneManager (personal discoveries, Arena/Training tracking, leave+return respawn),
## QuestManager (Main Quest, Side Quests, shared party progress, Helping Friends),
## GroupVoteSystem (1 vote/player, majority wins, tie clears votes & triggers re-vote),
## DialogueUI (SettingsManager subtitles, Skip Dialogue, Group Voting panel),
## and MapUI (Zone/World Map, per-character fog of war, secrets hidden, red dot, Fast Travel, couch pause).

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
	var ws: Node = root.get_node("WorldState")
	var sm: Node = root.get_node("SettingsManager")
	var bus: Node = root.get_node("EventBus")

	coop.call("reset_default_couch_session")
	ws.call("reset_state")
	sm.call("reset_to_defaults")

	var test_root: Node3D = Node3D.new()
	test_root.name = "TestStepFRoot"
	root.add_child(test_root)

	# ------------------------------------------------------------------
	# 1. WildZoneBuilder: 6 Subzones, 2 wagons, secrets, hazards, markers
	# ------------------------------------------------------------------
	var wild_data: Dictionary = WildZoneBuilder.build(test_root)
	var wild_root: Node3D = wild_data.get("root") as Node3D
	_assert(wild_root != null, "WildZoneBuilder returns root Node3D")
	_assert(_count_static_bodies(wild_root) >= 20, "Expanded Sunlit Meadow has >= 20 LAYER_WORLD collision bodies")

	var wild_regions: Array[Dictionary] = wild_data.get("subzone_regions", []) as Array[Dictionary]
	_assert(wild_regions.size() == 6, "WildZoneBuilder registers all 6 Subzones, got %d" % wild_regions.size())

	var seen_subzones: Dictionary = {}
	for reg: Dictionary in wild_regions:
		seen_subzones[int(reg.get("subzone_id", 0))] = true
	for req_sz: Terms.SubzoneId in [
		Terms.SubzoneId.CARAVAN_CAMP,
		Terms.SubzoneId.WHISPERING_ORCHARD,
		Terms.SubzoneId.COLLAPSED_STATUE,
		Terms.SubzoneId.MOSSY_HOLLOW_CAVE,
		Terms.SubzoneId.RIVERSIDE_CAMP,
		Terms.SubzoneId.BRIAR_OVERLOOK,
	]:
		_assert(seen_subzones.has(int(req_sz)), "WildZoneBuilder includes subzone %s" % Terms.subzone_name(req_sz))

	var interactables: Array[Dictionary] = wild_data.get("interactable_spawns", []) as Array[Dictionary]
	var wagon_ids: Array[String] = []
	var has_camp_wagon_pos: bool = false
	var has_statue_chest: bool = false
	for item: Dictionary in interactables:
		var t: String = str(item.get("type", ""))
		var pos: Vector3 = item.get("position", Vector3.ZERO) as Vector3
		var meta: Dictionary = item.get("metadata", {}) as Dictionary
		if t == "fast_travel_wagon":
			wagon_ids.append(str(meta.get("fast_travel_id", item.get("id", ""))))
			if pos.distance_to(Vector3(4.0, 0.0, 41.0)) < 0.1:
				has_camp_wagon_pos = true
		elif t == "treasure_chest" and pos.distance_to(Vector3(-26.0, 0.0, 66.0)) < 0.1:
			has_statue_chest = true

	_assert(wagon_ids.size() == 2, "Sunlit Meadow has 2 Fast Travel wagons, got %d" % wagon_ids.size())
	_assert("meadow_caravan_camp" in wagon_ids and "riverside_camp" in wagon_ids, "Wagons cover meadow_caravan_camp and riverside_camp")
	_assert(has_camp_wagon_pos, "Caravan Camp wagon preserved at (4.0, 0.0, 41.0)")
	_assert(has_statue_chest, "Collapsed Statue chest preserved at (-26.0, 0.0, 66.0)")

	var secrets: Array[Dictionary] = wild_data.get("secret_markers", []) as Array[Dictionary]
	var hazards: Array[Dictionary] = wild_data.get("hazard_markers", []) as Array[Dictionary]
	var encounters: Array[Dictionary] = wild_data.get("encounter_markers", []) as Array[Dictionary]
	_assert(secrets.size() >= 3, "WildZoneBuilder provides hidden secret_markers")
	_assert(hazards.size() >= 2, "WildZoneBuilder provides environmental hazard_markers")
	_assert(encounters.size() >= 2, "WildZoneBuilder provides encounter_markers including reinforcement wave")

	# ------------------------------------------------------------------
	# 2. ZoneManager: personal discoveries, PvP/Training, leave+return respawn
	# ------------------------------------------------------------------
	var zm: ZoneManager = ZoneManager.new()
	test_root.add_child(zm)
	zm.register_subzone_regions(wild_regions)
	zm.register_secret_markers(secrets)

	# Verify all 6 meadow subzone lookups
	_assert(zm.resolve_location(Vector3(0.0, 0.0, 42.0))["subzone_id"] == Terms.SubzoneId.CARAVAN_CAMP, "Resolves CARAVAN_CAMP")
	_assert(zm.resolve_location(Vector3(26.0, 0.0, 56.0))["subzone_id"] == Terms.SubzoneId.WHISPERING_ORCHARD, "Resolves WHISPERING_ORCHARD")
	_assert(zm.resolve_location(Vector3(-24.0, 0.0, 64.0))["subzone_id"] == Terms.SubzoneId.COLLAPSED_STATUE, "Resolves COLLAPSED_STATUE")
	_assert(zm.resolve_location(Vector3(30.0, 0.0, 82.0))["subzone_id"] == Terms.SubzoneId.MOSSY_HOLLOW_CAVE, "Resolves MOSSY_HOLLOW_CAVE")
	_assert(zm.resolve_location(Vector3(-16.0, 0.0, 96.0))["subzone_id"] == Terms.SubzoneId.RIVERSIDE_CAMP, "Resolves RIVERSIDE_CAMP")
	_assert(zm.resolve_location(Vector3(0.0, 1.4, 90.0))["subzone_id"] == Terms.SubzoneId.BRIAR_OVERLOOK, "Resolves BRIAR_OVERLOOK")

	# P0 explores Sunlit Meadow -> Caravan Camp, Collapsed Statue (+ secret), Riverside Camp; P1 stays in Main Zone
	zm.update_player_location(1, Vector3(-2.0, 0.2, -2.0))
	zm.update_player_location(0, Vector3(0.0, 0.0, 42.0))
	zm.update_player_location(0, Vector3(-26.0, 0.0, 66.0))
	zm.update_player_location(0, Vector3(-16.0, 0.0, 96.0))

	var p0: RefCounted = coop.call("get_player", 0) as RefCounted
	var p1: RefCounted = coop.call("get_player", 1) as RefCounted
	_assert("meadow_caravan_camp" in (p0.get("discovered_fast_travel") as Array), "P0 unlocks meadow_caravan_camp")
	_assert("riverside_camp" in (p0.get("discovered_fast_travel") as Array), "P0 unlocks riverside_camp")
	_assert("secret_statue_glade_alcove" in (p0.get("discovered_secrets") as Array), "P0 discovers statue alcove secret")
	_assert(not ("riverside_camp" in (p1.get("discovered_fast_travel") as Array)), "P1 does NOT unlock P0's riverside_camp")
	_assert(not ("secret_statue_glade_alcove" in (p1.get("discovered_secrets") as Array)), "P1 does NOT inherit P0's secret discovery")

	# PvP Arena & Training Grounds state + heal on exit
	var pvp_events: Array[Dictionary] = []
	var pvp_cb: Callable = func(pid: int, in_pvp: bool) -> void:
		pvp_events.append({"pid": pid, "in_pvp": in_pvp})
	bus.connect("pvp_zone_changed", pvp_cb)
	zm.update_player_location(1, Vector3(-34.0, 0.0, -24.0))
	_assert(bool(p1.get("is_in_pvp_arena")), "P1 enters PvP Arena")
	_assert(pvp_events.size() >= 1 and bool(pvp_events[-1]["in_pvp"]), "EventBus.pvp_zone_changed emitted on Arena entry")
	zm.update_player_location(1, Vector3(0.0, 0.0, 0.0))
	_assert(not bool(p1.get("is_in_pvp_arena")), "P1 exits PvP Arena")
	bus.disconnect("pvp_zone_changed", pvp_cb)

	p1.set("hp", 40.0)
	zm.update_player_location(1, Vector3(21.0, 1.4, -4.0))
	_assert(bool(p1.get("is_in_training_grounds")), "P1 enters Training Grounds")
	zm.update_player_location(1, Vector3(0.0, 0.0, 0.0))
	_assert(not bool(p1.get("is_in_training_grounds")), "P1 exits Training Grounds")
	_assert(is_equal_approx(float(p1.get("hp")), float(p1.call("get_effective_max_hp"))), "HP restored to full after leaving Training Grounds")

	# Zone leave/return enemy respawn tracking
	ws.call("register_enemy_zone", "meadow_slime_1", Terms.ZoneId.SUNLIT_MEADOW)
	(ws.get("defeated_enemy_ids") as Dictionary)["meadow_slime_1"] = true
	ws.call("mark_story_boss_defeated", "overlook_briar_warden")
	(ws.get("defeated_enemy_ids") as Dictionary)["overlook_briar_warden"] = true

	# P0 still in meadow while P1 is in Main Zone -> regular enemy stays defeated mid-visit!
	_assert((ws.get("defeated_enemy_ids") as Dictionary).has("meadow_slime_1"), "Regular enemy stays defeated while party is still in Meadow")

	# P0 leaves Meadow back to Main Zone (0 players in Meadow), then re-enters Meadow
	zm.update_player_location(0, Vector3(0.0, 0.0, 12.0))
	_assert((ws.get("defeated_enemy_ids") as Dictionary).has("meadow_slime_1"), "Enemy clears on re-entry, not before re-entry")
	zm.update_player_location(0, Vector3(0.0, 0.0, 26.0))
	_assert(not (ws.get("defeated_enemy_ids") as Dictionary).has("meadow_slime_1"), "Regular enemy respawns when party leaves Sunlit Meadow and returns")
	_assert(bool(ws.call("is_story_boss_defeated", "overlook_briar_warden")), "Story boss stays permanently defeated across Zone returns")

	# ------------------------------------------------------------------
	# 3. QuestManager: shared progression, Gold+XP rewards, Helping Friends
	# ------------------------------------------------------------------
	coop.call("reset_default_couch_session")
	ws.call("reset_state")
	p0 = coop.call("get_player", 0)
	p1 = coop.call("get_player", 1)

	var qm: QuestManager = QuestManager.new()
	_assert(qm.start_quest("msq_1_road_to_meadow"), "Starts Main Story Quest 1")
	var hint: Dictionary = qm.get_objective_hint_area("msq_1_road_to_meadow")
	_assert(bool(hint.get("is_approximate", false)) and float(hint.get("radius", 0.0)) >= 8.0, "Quest guidance returns general objective hint area + radius")

	var p0_gold_before: int = int(p0.get("gold"))
	var p1_gold_before: int = int(p1.get("gold"))

	# Split party: P0 advances meet_scout in Caravan Camp, P1 advances inspect_runes in Collapsed Statue
	qm.advance_objective("msq_1_road_to_meadow", "meet_scout", 1, 0)
	var step2_res: Dictionary = qm.advance_objective("msq_1_road_to_meadow", "inspect_runes", 1, 1)
	_assert(bool(step2_res.get("completed", false)), "Shared progress from P0 and P1 completes msq_1_road_to_meadow")
	_assert("msq_1_road_to_meadow" in (p0.get("completed_quests") as Array), "P0 receives msq_1 completion")
	_assert("msq_1_road_to_meadow" in (p1.get("completed_quests") as Array), "P1 receives msq_1 completion")
	_assert(int(p0.get("gold")) > p0_gold_before and int(p0.get("xp")) > 0, "P0 receives Gold and XP quest rewards")
	_assert(int(p1.get("gold")) > p1_gold_before and int(p1.get("xp")) > 0, "P1 receives Gold and XP quest rewards")
	_assert(str(qm.get_quest_state("msq_2_briar_overlook").get("status", "")) == "active", "Completing msq_1 unlocks msq_2_briar_overlook")

	# Helping friends: P0 already completed sq_lost_crate, P1 has NOT -> P0 helps P1 complete it
	(p0.get("completed_quests") as Array).append("sq_lost_crate")
	var p0_gold_help_before: int = int(p0.get("gold"))
	var p0_xp_help_before: int = int(p0.get("xp"))
	var p1_gold_help_before: int = int(p1.get("gold"))
	qm.start_quest("sq_lost_crate")
	var sq_res: Dictionary = qm.advance_objective("sq_lost_crate", "recover_crate", 1, 0)
	var sq_sum: Dictionary = sq_res.get("completion_summary", {}) as Dictionary
	_assert(bool(sq_res.get("completed", false)), "Side Quest completes while helping friend")
	_assert(int(p0.get("gold")) == p0_gold_help_before and int(p0.get("xp")) == p0_xp_help_before, "Helping friend grants NO duplicate Gold/XP to already-completed character P0")
	_assert(0 in (sq_sum.get("helped_without_rewards", []) as Array), "Summary marks P0 under helped_without_rewards")
	_assert(int(p1.get("gold")) > p1_gold_help_before and ("sq_lost_crate" in (p1.get("completed_quests") as Array)), "Eligible teammate P1 receives rewards and completion")

	# Side quest sq_mossy_relic grants Gold, XP, recipe, and Reroll Token
	var p1_tokens_before: int = int(p1.get("reroll_tokens"))
	qm.start_quest("sq_mossy_relic")
	qm.advance_objective("sq_mossy_relic", "retrieve_carving", 1, 1)
	_assert("recipe_moss_warden_cloak" in (p1.get("learned_recipes") as Array), "sq_mossy_relic teaches crafting recipe")
	_assert(int(p1.get("reroll_tokens")) == p1_tokens_before + 1, "sq_mossy_relic awards Reroll Token")

	# ------------------------------------------------------------------
	# 4. GroupVoteSystem: 1 vote/player, tie triggers re-vote, majority wins
	# ------------------------------------------------------------------
	var gvs: GroupVoteSystem = qm.vote_system
	var resolved_spy: Dictionary = {"count": 0, "winning": -1, "was_tie": false}
	var vote_cb: Callable = func(_vid: String, win_opt: int, was_tie: bool) -> void:
		resolved_spy["count"] = int(resolved_spy["count"]) + 1
		resolved_spy["winning"] = win_opt
		resolved_spy["was_tie"] = was_tie
	bus.connect("story_vote_resolved", vote_cb)

	qm.sync_world_main_objective(3, 3)
	qm.start_story_choice_vote("msq_2_briar_overlook", [0, 1])

	var v0: Dictionary = gvs.cast_vote(0, "purify_shrine")
	_assert(bool(v0.get("accepted", false)), "P0 casts 1st vote")
	var v0_dup: Dictionary = gvs.cast_vote(0, "seal_roots")
	_assert(not bool(v0_dup.get("accepted", false)), "Duplicate vote in same round rejected (1 vote per player)")

	# P1 votes different option -> 1-1 TIE -> clears votes, round_number = 2, same choices!
	var v1_tie: Dictionary = gvs.cast_vote(1, "seal_roots")
	_assert(bool(v1_tie.get("was_tie", false)) and not bool(v1_tie.get("resolved", false)), "1-1 split triggers tie re-vote")
	_assert(gvs.round_number == 2 and gvs.is_tie_revote, "Tie increments round_number to 2 and flags is_tie_revote")
	_assert(gvs.votes.is_empty(), "Tie clears votes for new round")
	_assert(gvs.options.size() == 2 and str(gvs.options[0].get("id")) == "purify_shrine", "Exact same choices preserved for re-vote")

	# Round 2: both vote purify_shrine -> majority wins and finishes msq_2_briar_overlook!
	qm.cast_story_vote("msq_2_briar_overlook", 0, "purify_shrine")
	var v_final: Dictionary = qm.cast_story_vote("msq_2_briar_overlook", 1, "purify_shrine")
	_assert(bool(v_final.get("resolved", false)) and str(v_final.get("story_choice", "")) == "purify_shrine", "Majority wins re-vote and resolves story choice")
	_assert(int(resolved_spy["winning"]) == 0 and not bool(resolved_spy["was_tie"]), "EventBus.story_vote_resolved fired with winning option")
	_assert("msq_2_briar_overlook" in (p0.get("completed_quests") as Array), "msq_2_briar_overlook completes after Overlook Shrine vote")
	bus.disconnect("story_vote_resolved", vote_cb)

	# ------------------------------------------------------------------
	# 5. DialogueUI: SettingsManager subtitles, Skip Dialogue, Vote Panel
	# ------------------------------------------------------------------
	var dlg_ui: DialogueUI = DialogueUI.new()
	test_root.add_child(dlg_ui)

	sm.set("dialogue_speed", 0.0) # Instant
	sm.set("subtitle_speaker_names", true)
	dlg_ui.open_dialogue("Rowan", ["Line one of the meadow.", "Line two about the shrine."], "Caravan Scout")
	_assert(dlg_ui.is_open(), "DialogueUI opens cleanly")
	_assert(dlg_ui.get_displayed_text() == "Line one of the meadow.", "Instant dialogue speed reveals full line immediately")

	sm.set("dialogue_speed", 1.0)
	sm.set("dialogue_auto_advance", true)
	dlg_ui.advance_line()
	_assert(dlg_ui.get_displayed_text().length() < "Line two about the shrine.".length(), "Non-instant speed types line gradually")
	dlg_ui.step_for_test(2.0)
	_assert(dlg_ui.get_displayed_text() == "Line two about the shrine.", "Stepping time completes typewriter reveal")
	dlg_ui.step_for_test(2.0)
	_assert(not dlg_ui.is_open(), "Auto-advance finishes dialogue after line delay")

	# Skip Dialogue action & interactive Group Vote tie banner
	var vote_sys_ui: GroupVoteSystem = GroupVoteSystem.new()
	vote_sys_ui.start_vote("ui_test_vote", "Choose wisely:", ["Purify", "Seal"], [0, 1])
	dlg_ui.open_dialogue("Shrine", ["Ancient whispers...", "Make your choice."], "Monument", {}, vote_sys_ui)
	dlg_ui.skip_dialogue()
	_assert(dlg_ui.is_vote_panel_visible(), "Skip Dialogue jumps straight to interactive Group Vote when vote is pending")
	dlg_ui.cast_player_vote(0, 0)
	dlg_ui.cast_player_vote(1, 1)
	_assert(dlg_ui.get_tie_banner_text().contains("Tie"), "DialogueUI displays Tie Re-Vote banner on tie")
	dlg_ui.cast_player_vote(0, 1)
	dlg_ui.cast_player_vote(1, 1)
	_assert(not dlg_ui.is_vote_panel_visible(), "Vote panel hides once majority resolves vote")
	dlg_ui.close_dialogue()

	# ------------------------------------------------------------------
	# 6. MapUI: per-character fog of war, secrets hidden, red dot, Fast Travel, pause
	# ------------------------------------------------------------------
	coop.call("reset_default_couch_session")
	zm.player_positions.clear()
	zm.update_player_location(1, Vector3(-2.0, 0.2, -2.0))
	zm.update_player_location(0, Vector3(-26.0, 0.0, 66.0)) # P0 discovers Collapsed Statue + secret

	var map_ui: MapUI = MapUI.new()
	test_root.add_child(map_ui)
	map_ui.bind_systems(zm, qm, wild_data)

	# Online/hybrid mode (is_couch_only = false) does NOT pause world
	map_ui.open_map(0, "zone", false)
	_assert(map_ui.is_open() and not bool(ws.get("is_paused")), "Non-couch MapUI does not pause shared world")
	map_ui.close_map()

	# Couch mode (is_couch_only = true) pauses locally and reveals P0 fog + secret
	map_ui.open_map(0, "zone", true)
	_assert(bool(ws.get("is_paused")) and paused, "Couch MapUI pauses WorldState and SceneTree locally")
	_assert(map_ui.is_area_revealed(0, Terms.ZoneId.SUNLIT_MEADOW, Vector3(-24.0, 0.0, 64.0)), "P0 fog of war clears around Collapsed Statue")
	_assert(map_ui.get_visible_secrets(0, Terms.ZoneId.SUNLIT_MEADOW).size() >= 1, "P0 sees discovered secret on Zone Map")

	# P1 has NOT been to Sunlit Meadow -> sees ONLY faded preview and NO secrets!
	_assert(not map_ui.is_area_revealed(1, Terms.ZoneId.SUNLIT_MEADOW, Vector3(-24.0, 0.0, 64.0)), "P1 fog of war remains unrevealed at Collapsed Statue")
	_assert(map_ui.get_visible_secrets(1, Terms.ZoneId.SUNLIT_MEADOW).is_empty(), "P1 sees ZERO undiscovered secrets on Zone Map")
	_assert(map_ui.get_zone_preview_alpha(1, Terms.ZoneId.SUNLIT_MEADOW) < 0.6, "P1 sees faded approximate preview for unexplored Sunlit Meadow")
	_assert(map_ui.get_zone_preview_alpha(0, Terms.ZoneId.WHISPERING_WOODS) < 0.6, "Future Story Arc 1 Zone Whispering Woods shows faded approximate preview")

	var p0_marker: Vector2 = map_ui.get_player_marker_pos(0)
	_assert(p0_marker.x > 0.0 and p0_marker.y > 0.0, "MapUI computes valid red-dot current position marker")
	map_ui.close_map()
	_assert(not bool(ws.get("is_paused")) and not paused, "Closing couch MapUI unpauses cleanly")

	# Caravan Fast Travel selection only allows discovered wagons
	zm.update_player_location(0, Vector3(0.0, 0.0, 42.0)) # P0 unlocks meadow_caravan_camp
	map_ui.open_fast_travel(0, true)
	var p0_ft_pts: Array = map_ui.get_selectable_fast_travel_points(0)
	var p0_ft_ids: Array[String] = []
	for pt_val: Variant in p0_ft_pts:
		var pt: RefCounted = pt_val as RefCounted
		p0_ft_ids.append(str(pt.get("id")))
	_assert("meadow_caravan_camp" in p0_ft_ids, "P0 can select discovered meadow_caravan_camp")
	_assert(not ("riverside_camp" in p0_ft_ids), "P0 cannot select undiscovered riverside_camp")
	var bad_ft: Dictionary = map_ui.select_fast_travel_destination("riverside_camp")
	_assert(not bool(bad_ft.get("success", false)), "Selecting undiscovered wagon fails cleanly")
	var good_ft: Dictionary = map_ui.select_fast_travel_destination("meadow_caravan_camp")
	_assert(bool(good_ft.get("success", false)) and map_ui.is_travel_transition_active(), "Selecting discovered wagon succeeds and activates Caravan Travel Transition overlay")
	map_ui.finish_travel_transition()
	map_ui.close_map()

	# Clean up
	test_root.queue_free()
	await process_frame
	await process_frame
	coop.call("reset_default_couch_session")
	ws.call("reset_state")
	sm.call("reset_to_defaults")

	if _failures == 0:
		print("TEST_ZONE_QUESTS_MAPS_PASS")
		quit(0)
	else:
		print("TEST_ZONE_QUESTS_MAPS_FAIL: %d failures" % _failures)
		quit(1)
