extends SceneTree
## Headless automated test suite for Step (b): Character Creation, Attributes,
## Stat Points, Character Level & XP, Main-Zone Stat Redistribution,
## Free Species-Changing Shop, and CharacterCreationUI.

var _failures: Array[String] = []
var _leveled_up_events: Array[Dictionary] = []
var _creation_completed_events: Array[Dictionary] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _assert_approx(a: float, b: float, msg: String, eps: float = 0.01) -> void:
	if absf(a - b) > eps:
		_failures.append("%s (got %.4f, expected %.4f)" % [msg, a, b])
		push_error("ASSERT FAILED: %s (got %.4f, expected %.4f)" % [msg, a, b])


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _on_character_leveled_up(player_id: int, new_level: int, unspent_stat_points: int) -> void:
	_leveled_up_events.append({
		"player_id": player_id,
		"level": new_level,
		"unspent": unspent_stat_points,
	})


func _on_creation_completed(player_id: int, character_slot: int) -> void:
	_creation_completed_events.append({
		"player_id": player_id,
		"slot": character_slot,
	})


func _run_all_tests() -> void:
	var coop: Node = root.get_node("CoopSession")
	var world_state: Node = root.get_node("WorldState")
	var event_bus: Node = root.get_node("EventBus")

	coop.call("reset_default_couch_session")
	world_state.call("reset_state")
	CharacterProgression.reset_level_cap()

	event_bus.connect("character_leveled_up", _on_character_leveled_up)
	event_bus.connect("character_creation_completed", _on_creation_completed)

	_test_catalogs_and_compatibility()
	_test_creation_draft_and_ready_lock()
	_test_derived_stats_and_cosmetic_species(coop)
	_test_level_xp_and_cap(coop, world_state)
	_test_stat_redistribution_and_species_shop(coop)
	_test_character_creation_ui(coop)

	if event_bus.is_connected("character_leveled_up", _on_character_leveled_up):
		event_bus.disconnect("character_leveled_up", _on_character_leveled_up)
	if event_bus.is_connected("character_creation_completed", _on_creation_completed):
		event_bus.disconnect("character_creation_completed", _on_creation_completed)

	if _failures.is_empty():
		print("TEST_CHARACTER_CREATION_PASS")
		quit(0)
	else:
		printerr("TEST_CHARACTER_CREATION_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _test_catalogs_and_compatibility() -> void:
	var species_list: Array[Terms.SpeciesId] = CharacterProgression.get_initial_species()
	_assert(species_list.size() == 8, "Expected 8 initial playable species")

	var active_pool: Array[CombatTypes.AbilityDef] = CharacterProgression.get_all_active_abilities()
	var passive_pool: Array[CombatTypes.AbilityDef] = CharacterProgression.get_all_passive_abilities()
	_assert(active_pool.size() == 10, "Expected 10 Active Abilities in pool")
	_assert(passive_pool.size() == 10, "Expected 10 Passive Abilities in pool")

	var starters: Array[CombatTypes.WeaponDef] = CharacterProgression.get_starter_weapons()
	var has_melee: bool = false
	var has_ranged: bool = false
	var has_magic: bool = false
	for w: CombatTypes.WeaponDef in starters:
		match w.combat_category:
			Terms.CombatCategory.MELEE:
				has_melee = true
			Terms.CombatCategory.RANGED:
				has_ranged = true
			Terms.CombatCategory.MAGIC:
				has_magic = true
	_assert(has_melee and has_ranged and has_magic, "Starter weapons cover Melee, Ranged, and Magic")

	# Compatibility checks
	_assert(CharacterProgression.is_ability_selectable("oak_sword", "flame_arc"), "Flame Arc compatible with Oak Sword")
	_assert(not CharacterProgression.is_ability_selectable("oak_sword", "piercing_volley"), "Piercing Volley incompatible with Oak Sword")
	_assert(not CharacterProgression.is_ability_selectable("oak_sword", "tidal_wave"), "Tidal Wave incompatible with Oak Sword")
	_assert(CharacterProgression.is_ability_selectable("gale_staff", "tidal_wave"), "Tidal Wave compatible with Gale Staff")
	_assert(CharacterProgression.is_ability_selectable("hunters_bow", "piercing_volley"), "Piercing Volley compatible with Hunter's Bow")
	_assert(CharacterProgression.is_ability_selectable("hunters_bow", "spark_bolt"), "Hand-cast Spark Bolt compatible with Hunter's Bow")

	var sword_actives: Array[CombatTypes.AbilityDef] = CharacterProgression.get_compatible_abilities("oak_sword", false)
	var sword_ids: Array[String] = []
	for ab: CombatTypes.AbilityDef in sword_actives:
		sword_ids.append(ab.id)
	_assert("flame_arc" in sword_ids, "get_compatible_abilities includes flame_arc for sword")
	_assert(not ("tidal_wave" in sword_ids), "get_compatible_abilities excludes tidal_wave for sword")

	var sword_passives: Array[CombatTypes.AbilityDef] = CharacterProgression.get_compatible_abilities("oak_sword", true)
	_assert(sword_passives.size() == 10, "All 10 Passive Abilities compatible with starting weapons")


func _test_creation_draft_and_ready_lock() -> void:
	var draft: CharacterProgression.CreationDraft = CharacterProgression.CreationDraft.new(0)
	_assert(draft.get_remaining_stat_points() == 10, "Draft starts with 10 unallocated stat points")
	_assert(not draft.set_ready(true), "Incomplete draft cannot be marked Ready")

	_assert(draft.set_species(Terms.SpeciesId.OWL), "Can select Owl species")
	_assert(draft.set_weapon("gale_staff"), "Can select Gale Staff")
	_assert(draft.set_active_ability("tidal_wave"), "Can select staff-cast Tidal Wave with Gale Staff")
	_assert(not draft.set_active_ability("flame_arc"), "Cannot select melee Flame Arc with Gale Staff")
	_assert(draft.set_passive_ability("arcane_wellspring"), "Can select Arcane Wellspring passive")

	# Switch back to Bow -> Tidal Wave must automatically clear & flag!
	_assert(draft.set_weapon("hunters_bow"), "Can move back and change weapon to Hunter's Bow")
	_assert(draft.active_ability_id.is_empty(), "Incompatible Tidal Wave cleared on weapon change")
	_assert(draft.cleared_incompatible_ability == "tidal_wave", "Cleared incompatible ability recorded")
	_assert(not draft.last_warning.is_empty(), "Warning recorded when incompatible ability cleared")
	_assert(not draft.set_ready(true), "Cannot Ready with cleared active ability")

	# Pick compatible ability and allocate exact 10 Stat Points across 15 attributes
	_assert(draft.set_active_ability("piercing_volley"), "Can select Piercing Volley with Hunter's Bow")
	_assert(not draft.adjust_attribute("strength", -1), "Cannot go negative on attribute")
	_assert(not draft.adjust_attribute("nonexistent", 1), "Cannot allocate unknown attribute")
	_assert(draft.adjust_attribute("strength", 4), "Allocate +4 Strength")
	_assert(draft.adjust_attribute("critical_chance", 3), "Allocate +3 Critical Chance")
	_assert(draft.adjust_attribute("wind", 2), "Allocate +2 Wind")
	_assert(draft.get_remaining_stat_points() == 1, "1 point remaining after allocating 9")
	_assert(not draft.adjust_attribute("health", 2), "Cannot exceed 10 starting Stat Points")
	_assert(not draft.set_ready(true), "Cannot Ready with 1 unspent Stat Point")
	_assert(draft.adjust_attribute("health", 1), "Allocate final Stat Point to Health")
	_assert(draft.get_remaining_stat_points() == 0, "0 points remaining after allocating 10")

	_assert(draft.set_ready(true), "Complete compatible draft marks Ready")
	_assert(draft.is_ready, "is_ready is true")
	_assert(not draft.set_weapon("oak_sword"), "Locked draft prevents edits while Ready")

	# Unlock, tweak, and re-Ready
	_assert(draft.set_ready(false), "Can un-Ready to continue editing")
	_assert(draft.set_species(Terms.SpeciesId.RABBIT), "Can change species after un-Ready")
	_assert(draft.set_ready(true), "Can re-Ready after edit")

	var profile: RefCounted = CharacterProgression.apply_draft_to_profile(draft)
	_assert(profile != null, "apply_draft_to_profile returns PlayerProfile")
	_assert(int(profile.get("species")) == int(Terms.SpeciesId.RABBIT), "Profile preserves species")
	_assert(str(profile.get("weapon_id")) == "hunters_bow", "Profile preserves starting weapon")
	_assert("piercing_volley" in (profile.get("active_ability_ids") as Array), "Profile has active ability")
	_assert("arcane_wellspring" in (profile.get("passive_ability_ids") as Array), "Profile has passive ability")
	_assert(int(profile.get("level")) == 1 and int(profile.get("unspent_stat_points")) == 0, "Profile starts at level 1 with 0 unspent points")
	_assert(int((profile.get("attributes") as Dictionary)["strength"]) == 4, "Profile applied Strength == 4")
	_assert(int((profile.get("attributes") as Dictionary)["health"]) == 1, "Profile applied Health == 1")
	_assert_approx(float(profile.call("get_effective_max_hp")), 110.0, "Effective max HP reflects +1 Health point")
	_assert_approx(float(profile.get("hp")), 110.0, "Initial HP initialized to effective max HP")


func _test_derived_stats_and_cosmetic_species(coop: Node) -> void:
	var coop_script: GDScript = coop.get_script() as GDScript
	var p_fox: RefCounted = coop_script.call("create_profile_instance") as RefCounted
	p_fox.set("species", Terms.SpeciesId.FOX)
	var fox_attrs: Dictionary = p_fox.get("attributes") as Dictionary
	fox_attrs["strength"] = 2
	fox_attrs["fire"] = 3
	fox_attrs["water"] = 1
	fox_attrs["ice"] = 1
	fox_attrs["earth"] = 1
	fox_attrs["wind"] = 1
	fox_attrs["lightning"] = 1
	fox_attrs["defense"] = 4
	fox_attrs["attack_speed"] = 5
	fox_attrs["evasion"] = 5
	fox_attrs["critical_chance"] = 5
	fox_attrs["critical_damage"] = 4

	var s_fox: Dictionary = CharacterProgression.compute_derived_stats(p_fox)
	_assert_approx(float(s_fox["strength"]), 2.0, "+1 Physical damage per Strength point")
	_assert_approx(float(s_fox["fire"]), 3.0, "+1 Fire damage per Fire point")
	_assert_approx(float(s_fox["water"]), 1.0, "+1 Water damage per Water point")
	_assert_approx(float(s_fox["ice"]), 1.0, "+1 Ice damage per Ice point")
	_assert_approx(float(s_fox["earth"]), 1.0, "+1 Earth damage per Earth point")
	_assert_approx(float(s_fox["wind"]), 1.0, "+1 Wind damage per Wind point")
	_assert_approx(float(s_fox["lightning"]), 1.0, "+1 Lightning damage per Lightning point")
	_assert(float(s_fox["defense"]) > 0.0 and float(s_fox["defense"]) < 4.0, "Defense uses balanced diminishing scaling")
	_assert(float(s_fox["attack_speed"]) > 1.0, "Attack speed scales above 1.0x")
	_assert(float(s_fox["evasion"]) > 0.0 and float(s_fox["evasion"]) < 0.45, "Evasion stays under 45% cap")
	_assert(float(s_fox["crit_chance"]) > 0.05, "Crit chance scales above base 5%")
	_assert(float(s_fox["crit_damage"]) > 2.0, "Crit damage scales above base 2.0x")

	# Verify species is strictly cosmetic (zero stat effect)
	var p_bear: RefCounted = coop_script.call("deserialize_profile_dict", p_fox.call("to_dict") as Dictionary) as RefCounted
	p_bear.set("species", Terms.SpeciesId.BEAR)
	var s_bear: Dictionary = CharacterProgression.compute_derived_stats(p_bear)
	for k: String in ["strength", "fire", "defense", "attack_speed", "evasion", "crit_chance", "crit_damage", "max_hp", "max_stamina", "max_mana"]:
		_assert_approx(float(s_fox[k]), float(s_bear[k]), "Species has zero stat effect on " + k)


func _test_level_xp_and_cap(coop: Node, world_state: Node) -> void:
	world_state.call("reset_state")
	_leveled_up_events.clear()

	var coop_script: GDScript = coop.get_script() as GDScript
	var p: RefCounted = coop_script.call("create_profile_instance") as RefCounted
	p.set("player_id", 7)
	p.set("level", 1)
	p.set("xp", 0)
	p.set("unspent_stat_points", 0)

	var xp1: int = CharacterProgression.xp_for_next_level(1)
	var xp2: int = CharacterProgression.xp_for_next_level(2)
	_assert(xp1 > 0 and xp1 < 200, "Level 1 XP threshold is small and readable")
	_assert(xp2 > xp1, "XP thresholds grow cleanly with level")

	# Level up from 1 to 3 (crossing ability roll level 3)
	var res_early: Dictionary = CharacterProgression.grant_xp(p, xp1 + xp2)
	_assert(int(res_early["levels_gained"]) == 2, "Gained 2 levels to level 3")
	_assert(int(p.get("level")) == 3, "Character reached level 3")
	_assert(int(p.get("unspent_stat_points")) == 2, "Gained +1 Stat Point per level")
	_assert(int(res_early["ability_rolls_awarded"]) == 1, "Level 3 awarded 1 Ability Roll")
	_assert(int(world_state.call("get_pending_ability_roll_count", 7)) == 1, "WorldState has 1 pending Ability Roll")
	_assert(_leveled_up_events.size() == 2, "EventBus emitted character_leveled_up twice")

	# Level all the way to STORY_ARC_1_LEVEL_CAP (20) with excess XP
	var total_needed: int = 0
	for lvl: int in range(3, CharacterProgression.STORY_ARC_1_LEVEL_CAP):
		total_needed += CharacterProgression.xp_for_next_level(lvl)
	var res_cap: Dictionary = CharacterProgression.grant_xp(p, total_needed + 9999)
	_assert(int(p.get("level")) == CharacterProgression.STORY_ARC_1_LEVEL_CAP, "Level stops cleanly at cap 20")
	_assert(bool(res_cap["reached_cap"]), "Summary reports reached_cap")
	_assert(int(p.get("unspent_stat_points")) == 19, "Total Stat Points from level 1->20 == 19")
	_assert(int(world_state.call("get_pending_ability_roll_count", 7)) == 6, "All 6 periodic Ability Rolls (3,6,9,12,15,18) awarded")

	# Grant more XP at cap: NO level, NO stat point, NO level-based Ability Roll
	var prev_events: int = _leveled_up_events.size()
	var res_post_cap: Dictionary = CharacterProgression.grant_xp(p, 5000)
	_assert(int(res_post_cap["levels_gained"]) == 0, "No levels gained at cap")
	_assert(int(res_post_cap["stat_points_gained"]) == 0, "No Stat Points gained at cap")
	_assert(int(res_post_cap["ability_rolls_awarded"]) == 0, "No level-based Ability Rolls at cap")
	_assert(int(p.get("unspent_stat_points")) == 19, "Unspent Stat Points unchanged at cap")
	_assert(_leveled_up_events.size() == prev_events, "No level-up event emitted at cap")

	# Non-level Ability Rolls (e.g. Zone Completion / Quest) still work at cap
	world_state.call("award_ability_roll", 7, "Zone Completion at Cap")
	_assert(int(world_state.call("get_pending_ability_roll_count", 7)) == 7, "Non-level Ability Rolls remain open at cap")

	# Configurable level cap for future Story Arcs
	CharacterProgression.set_level_cap(25)
	var res_arc2: Dictionary = CharacterProgression.grant_xp(p, CharacterProgression.xp_for_next_level(20))
	_assert(int(p.get("level")) == 21 and int(res_arc2["levels_gained"]) == 1, "Future Story Arc cap increase allows leveling past 20")
	CharacterProgression.reset_level_cap()


func _test_stat_redistribution_and_species_shop(coop: Node) -> void:
	coop.call("reset_default_couch_session")
	var p: RefCounted = coop.call("get_player", 0) as RefCounted
	p.set("level", 4) # Total earned points = 10 + 3 = 13
	p.set("current_zone", Terms.ZoneId.SUNLIT_MEADOW)

	_assert(not CharacterProgression.can_redistribute_stats(p), "Cannot redistribute stats in Sunlit Meadow")
	_assert(not CharacterProgression.redistribute_stats(p, {"strength": 13}), "redistribute_stats rejected outside Main Zone")
	_assert(not CharacterProgression.change_species(p, Terms.SpeciesId.STAG), "Species shop rejected outside Main Zone")

	# Return to Main Zone
	p.set("current_zone", Terms.ZoneId.MAIN_ZONE)
	_assert(CharacterProgression.can_redistribute_stats(p), "Can redistribute stats in Main Zone")
	_assert(not CharacterProgression.redistribute_stats(p, {"strength": 14}), "Cannot allocate more than earned points (13)")
	_assert(not CharacterProgression.redistribute_stats(p, {"strength": -1}), "Cannot allocate negative points")
	_assert(not CharacterProgression.redistribute_stats(p, {"bogus": 5}), "Cannot allocate unknown attribute")

	_assert(CharacterProgression.redistribute_stats(p, {
		"health": 4,
		"stamina": 3,
		"mana": 2,
		"fire": 2,
	}), "Valid redistribution of 11/13 points succeeds in Main Zone")
	_assert(int((p.get("attributes") as Dictionary)["health"]) == 4, "Health updated to 4")
	_assert(int((p.get("attributes") as Dictionary)["strength"]) == 0, "Previous Strength points cleared on redistribution")
	_assert(int(p.get("unspent_stat_points")) == 2, "Remaining 2 points stored in unspent_stat_points")
	_assert_approx(float(p.get("hp")), float(p.call("get_effective_max_hp")), "Effective HP refreshed after redistribution")
	_assert_approx(float(p.get("stamina")), float(p.call("get_effective_max_stamina")), "Effective Stamina refreshed after redistribution")
	_assert_approx(float(p.get("mana")), float(p.call("get_effective_max_mana")), "Effective Mana refreshed after redistribution")

	# Free species-changing shop in Main Zone
	p.set("gold", 42)
	p.set("weapon_id", "ember_blade")
	var expected_actives: Array[String] = ["flame_arc", "whirl_dash"]
	var expected_passives: Array[String] = ["iron_heart"]
	p.set("active_ability_ids", expected_actives)
	p.set("passive_ability_ids", expected_passives)
	_assert(CharacterProgression.change_species(p, Terms.SpeciesId.STAG), "Free species change succeeds in Main Zone")
	_assert(int(p.get("species")) == int(Terms.SpeciesId.STAG), "Species updated to Stag")
	_assert(int(p.get("gold")) == 42, "Species change is free (Gold unchanged)")
	_assert(int(p.get("level")) == 4 and int((p.get("attributes") as Dictionary)["health"]) == 4, "Attributes and level preserved after species change")
	_assert(str(p.get("weapon_id")) == "ember_blade" and (p.get("active_ability_ids") as Array) == expected_actives and (p.get("passive_ability_ids") as Array) == expected_passives, "Gear and abilities preserved after species change")


func _test_character_creation_ui(coop: Node) -> void:
	coop.call("reset_default_couch_session")
	_creation_completed_events.clear()

	var ui: CharacterCreationUI = CharacterCreationUI.new()
	root.add_child(ui)

	ui.open_creation(4)
	_assert(ui.visible, "CharacterCreationUI visible on open_creation")
	_assert(ui.get_player_count() == 4, "Supports 4 Local Couch Play columns")

	var d0: CharacterProgression.CreationDraft = ui.get_draft(0)
	_assert(d0 != null, "Slot 0 draft exists")
	_assert(d0.set_weapon("oak_sword"), "Set slot 0 weapon to Oak Sword")
	ui.refresh_creation_ui()

	var tidal_btn: Button = ui.get_ability_button(0, "tidal_wave")
	var volley_btn: Button = ui.get_ability_button(0, "piercing_volley")
	var flame_btn: Button = ui.get_ability_button(0, "flame_arc")
	_assert(tidal_btn != null and tidal_btn.disabled, "Incompatible Tidal Wave button is disabled/greyed out for Oak Sword")
	_assert(volley_btn != null and volley_btn.disabled, "Incompatible Piercing Volley button is disabled/greyed out for Oak Sword")
	_assert(flame_btn != null and not flame_btn.disabled, "Compatible Flame Arc button is enabled for Oak Sword")

	_assert(d0.set_species(Terms.SpeciesId.BADGER), "Slot 0 species changed to Badger")
	_assert(d0.set_active_ability("flame_arc"), "Slot 0 active ability set to Flame Arc")
	_assert(d0.set_passive_ability("swift_stride"), "Slot 0 passive ability set to Swift Stride")

	_assert(ui.confirm_all(), "confirm_all completes 4-player creation cleanly")
	_assert(not ui.visible, "UI hides after confirmation")
	_assert(int(coop.call("get_player_count")) == 4, "CoopSession populated with 4 created players")
	_assert(_creation_completed_events.size() == 4, "EventBus emitted character_creation_completed for all 4 players")

	var created_p0: RefCounted = coop.call("get_player", 0) as RefCounted
	_assert(int(created_p0.get("species")) == int(Terms.SpeciesId.BADGER), "Confirmed P0 has Badger species")
	_assert(str(created_p0.get("weapon_id")) == "oak_sword", "Confirmed P0 has Oak Sword")

	# Test UI Stat Redistribution & Species Shop panels in Main Zone vs Sunlit Meadow
	created_p0.set("current_zone", Terms.ZoneId.SUNLIT_MEADOW)
	_assert(not ui.open_stat_redistribution(0), "UI open_stat_redistribution blocked outside Main Zone")
	_assert(not ui.open_species_shop(0), "UI open_species_shop blocked outside Main Zone")

	created_p0.set("current_zone", Terms.ZoneId.MAIN_ZONE)
	_assert(ui.open_stat_redistribution(0), "UI open_stat_redistribution opens in Main Zone")
	_assert(ui.apply_stat_redistribution(), "UI apply_stat_redistribution succeeds in Main Zone")
	_assert(ui.open_species_shop(0), "UI open_species_shop opens in Main Zone")
	_assert(ui.confirm_species_shop(Terms.SpeciesId.FOX), "UI confirm_species_shop updates species in Main Zone")
	_assert(int(created_p0.get("species")) == int(Terms.SpeciesId.FOX), "UI species shop updated P0 species to Fox")

	ui.queue_free()
