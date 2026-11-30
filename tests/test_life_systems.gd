extends SceneTree
## Headless automated test suite for Step (g):
## CraftingSystem, StitchingShop, HousingSystem (including Personal Storage &
## Multiplayer Housing), GuildSystem, ArenaTrainingSystem (PvP Arena & Training
## Grounds), and LifeSystemsUI.
## Run with:
##   HOME=/tmp/godot_home /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_life_systems.gd

var _failures: Array[String] = []
var _coop: Node = null
var _event_bus: Node = null
var _coop_script: GDScript = null


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _new_profile(pid: int = 0) -> RefCounted:
	var p: RefCounted = _coop_script.call("create_profile_instance") as RefCounted
	p.set("player_id", pid)
	p.set("character_slot", pid % 5)
	p.set("display_name", "Tester_%d" % pid)
	p.set("gold", 500)
	return p


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	_coop = root.get_node("CoopSession")
	_event_bus = root.get_node("EventBus")
	_coop_script = load("res://scripts/core/coop_session.gd") as GDScript
	_coop.call("reset_default_couch_session")

	_test_crafting_system()
	_test_stitching_shop()
	_test_housing_and_personal_storage()
	_test_multiplayer_housing()
	_test_guild_system()
	_test_pvp_arena_and_training_grounds()
	await _test_life_systems_ui_headless()

	if _failures.is_empty():
		print("TEST_LIFE_SYSTEMS_PASS")
		quit(0)
	else:
		printerr("TEST_LIFE_SYSTEMS_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _test_crafting_system() -> void:
	var craft: CraftingSystem = CraftingSystem.new()
	var inv_mgr: InventoryManager = InventoryManager.new()

	var all_recipes: Array[CraftingSystem.RecipeDef] = craft.get_all_recipes()
	_assert(all_recipes.size() >= 12, "CraftingSystem must provide 12+ recipes")

	# Verify rarities Common..Legendary are represented and Godlike is NEVER craftable
	var seen_rarities: Dictionary = {}
	var seen_categories: Dictionary = {}
	for rec: CraftingSystem.RecipeDef in all_recipes:
		_assert(rec.rarity != Terms.GearRarity.GODLIKE, "No built-in recipe may be Godlike")
		seen_rarities[int(rec.rarity)] = true
		seen_categories[rec.category] = true
	for req_rar: Terms.GearRarity in [
		Terms.GearRarity.COMMON,
		Terms.GearRarity.UNCOMMON,
		Terms.GearRarity.RARE,
		Terms.GearRarity.EPIC,
		Terms.GearRarity.LEGENDARY,
	]:
		_assert(seen_rarities.has(int(req_rar)), "Missing craftable rarity %s" % Terms.gear_rarity_name(req_rar))
	for req_cat: String in ["weapon", "armor", "accessory", "cosmetic", "consumable", "furnishing"]:
		_assert(seen_categories.has(req_cat), "Missing craftable category %s" % req_cat)

	# Reject Godlike crafting explicitly
	_assert(not CraftingSystem.is_rarity_craftable(Terms.GearRarity.GODLIKE), "Godlike rarity must not be craftable")
	var god_rec: CraftingSystem.RecipeDef = CraftingSystem.RecipeDef.new()
	god_rec.id = "illegal_godlike"
	god_rec.workshop = "blacksmith"
	god_rec.rarity = Terms.GearRarity.GODLIKE
	var god_reg: Dictionary = craft.register_custom_recipe(god_rec)
	_assert(not bool(god_reg.get("success", true)), "Registering Godlike recipe must fail")

	var p1: RefCounted = _new_profile(0)
	var p2: RefCounted = _new_profile(1)

	# Cannot craft unlearned recipe
	inv_mgr.add_material(p1, "iron_ingot", 10)
	inv_mgr.add_material(p1, "oak_timber", 10)
	inv_mgr.add_material(p1, "ember_shard", 10)
	inv_mgr.add_material(p1, "star_ore", 5)
	inv_mgr.add_material(p1, "briar_fiber", 10)
	inv_mgr.add_material(p1, "meadow_herb", 10)

	var unlearned_res: Dictionary = craft.craft_recipe(p1, "recipe_oak_sword", "blacksmith", Terms.ZoneId.MAIN_ZONE)
	_assert(not bool(unlearned_res.get("success", true)) and str(unlearned_res.get("reason", "")) == "recipe_not_learned", "Unlearned recipe must be rejected")

	# Learning is character-specific and CANNOT be transferred via Bank
	var learn_res: Dictionary = craft.learn_recipe(p1, "recipe_oak_sword")
	_assert(bool(learn_res.get("success", false)), "Learning recipe must succeed")
	_assert(craft.has_learned_recipe(p1, "recipe_oak_sword"), "p1 should have learned recipe")
	_assert(not craft.has_learned_recipe(p2, "recipe_oak_sword"), "Learned recipe must NOT leak to p2")
	var bank_rec_res: Dictionary = craft.transfer_recipe_to_bank(p1, "recipe_oak_sword")
	_assert(not bool(bank_rec_res.get("success", true)) and str(bank_rec_res.get("reason", "")) == "recipes_are_character_bound", "Recipes cannot transfer via Bank")

	# Location restrictions: rejected outside MAIN_ZONE and at Fast Travel Points
	var outside_res: Dictionary = craft.craft_recipe(p1, "recipe_oak_sword", "blacksmith", Terms.ZoneId.SUNLIT_MEADOW, false)
	_assert(not bool(outside_res.get("success", true)), "Crafting outside MAIN_ZONE must fail")
	var ft_res: Dictionary = craft.craft_recipe(p1, "recipe_oak_sword", "blacksmith", Terms.ZoneId.MAIN_ZONE, true)
	_assert(not bool(ft_res.get("success", true)), "Crafting at Fast Travel Point must fail")
	var wrong_ws: Dictionary = craft.craft_recipe(p1, "recipe_oak_sword", "tailor", Terms.ZoneId.MAIN_ZONE, false)
	_assert(not bool(wrong_ws.get("success", true)), "Crafting at wrong workshop must fail")

	# Listen for EventBus.crafting_completed and craft Common, Legendary, and Furnishing
	var emitted_events: Array[String] = []
	var cb: Callable = func(_pid: int, recipe_id: String, _item_data: Dictionary) -> void:
		emitted_events.append(recipe_id)
	_event_bus.connect("crafting_completed", cb)

	var iron_before: int = inv_mgr.get_material_count(p1, "iron_ingot")
	var craft_ok: Dictionary = craft.craft_recipe(p1, "recipe_oak_sword", "blacksmith", Terms.ZoneId.MAIN_ZONE, false)
	_assert(bool(craft_ok.get("success", false)), "Crafting Common weapon at Main Zone blacksmith must succeed")
	_assert(inv_mgr.get_material_count(p1, "iron_ingot") == iron_before - 1, "Crafting must consume ingredients")
	_assert((p1.get("inventory") as Array).size() == 1, "Crafted item must be added to Regular Inventory")

	_assert(bool(craft.learn_recipe(p1, "recipe_mythic_ember_blade").get("success", false)), "Learn Legendary recipe")
	var leg_ok: Dictionary = craft.craft_recipe(p1, "recipe_mythic_ember_blade", "blacksmith", Terms.ZoneId.MAIN_ZONE, false)
	_assert(bool(leg_ok.get("success", false)), "Legendary gear must be craftable")
	var leg_item: GearItem = leg_ok.get("item") as GearItem
	_assert(leg_item != null and leg_item.rarity == Terms.GearRarity.LEGENDARY, "Crafted Legendary item rarity check")

	_assert(bool(craft.learn_recipe(p1, "recipe_oak_reading_chair").get("success", false)), "Learn furnishing recipe")
	var furn_ok: Dictionary = craft.craft_recipe(p1, "recipe_oak_reading_chair", "carpenter", Terms.ZoneId.MAIN_ZONE, false)
	_assert(bool(furn_ok.get("success", false)), "Crafting Home furnishing at carpenter must succeed")
	_assert("recipe_oak_sword" in emitted_events and "recipe_mythic_ember_blade" in emitted_events and "recipe_oak_reading_chair" in emitted_events, "EventBus.crafting_completed must emit for crafted items")

	_event_bus.disconnect("crafting_completed", cb)


func _test_stitching_shop() -> void:
	_coop.set("stitching_catalog", {})
	var shop: StitchingShop = StitchingShop.new()
	var inv_mgr: InventoryManager = InventoryManager.new()

	var p1: RefCounted = _new_profile(0)
	var p2: RefCounted = _new_profile(1)
	p1.set("gold", 300)
	p2.set("gold", 300)

	var source_sword: GearItem = GearItem.create_weapon_gear("ember_blade", int(Terms.GearRarity.RARE))
	var target_sword: GearItem = GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.COMMON))
	var greatsword: GearItem = GearItem.create_weapon_gear("iron_greatsword", int(Terms.GearRarity.COMMON))
	var helm: GearItem = GearItem.create_from_template("ironbound_helm", int(Terms.GearRarity.COMMON))
	inv_mgr.add_item(p1, source_sword)
	inv_mgr.add_item(p2, target_sword)
	inv_mgr.add_item(p2, greatsword)
	inv_mgr.add_item(p2, helm)

	# Rejected outside MAIN_ZONE
	var outside_cat: Dictionary = shop.catalog_appearance(p1, source_sword.uid, Terms.ZoneId.SUNLIT_MEADOW)
	_assert(not bool(outside_cat.get("success", true)), "Stitching Shop must reject outside MAIN_ZONE")

	# Catalog destroys physical item + costs Gold + adds to shared CoopSession.stitching_catalog
	var p1_gold_before: int = int(p1.get("gold"))
	var cat_res: Dictionary = shop.catalog_appearance(p1, source_sword.uid, Terms.ZoneId.MAIN_ZONE)
	_assert(bool(cat_res.get("success", false)), "Cataloging valid item in Main Zone must succeed")
	_assert(int(p1.get("gold")) < p1_gold_before, "Cataloging must cost Gold")
	_assert(inv_mgr.find_item(p1, source_sword.uid) == null, "Cataloged physical item must be destroyed")
	var unlocked_id: String = str(cat_res.get("appearance_id", ""))
	_assert(bool(_coop.call("has_stitching_appearance", unlocked_id)), "Appearance must be in CoopSession.stitching_catalog")

	# Another character (p2) can apply the shared appearance to same WeaponCategory (Sword -> Sword) without changing stats
	var sword_stats_before: Dictionary = target_sword.get_effective_stats()
	var p2_gold_before: int = int(p2.get("gold"))
	var apply_ok: Dictionary = shop.apply_appearance(p2, target_sword.uid, unlocked_id, Terms.ZoneId.MAIN_ZONE)
	_assert(bool(apply_ok.get("success", false)), "Applying shared appearance to same WeaponCategory must succeed")
	_assert(int(p2.get("gold")) < p2_gold_before, "Applying appearance must cost Gold each time")
	var updated_sword: GearItem = inv_mgr.find_item(p2, target_sword.uid)
	_assert(updated_sword != null and updated_sword.appearance_id == unlocked_id, "Target weapon appearance_id must update")
	_assert(updated_sword.get_effective_stats() == sword_stats_before, "Stitching must NOT alter item stats")

	# Reject mismatched WeaponCategory (Sword appearance on Greatsword) and mismatched slot (Sword on Head)
	var mismatch_cat: Dictionary = shop.apply_appearance(p2, greatsword.uid, unlocked_id, Terms.ZoneId.MAIN_ZONE)
	_assert(not bool(mismatch_cat.get("success", true)) and str(mismatch_cat.get("reason", "")) == "weapon_category_mismatch", "Must enforce same Weapon Category")
	var mismatch_slot: Dictionary = shop.apply_appearance(p2, helm.uid, unlocked_id, Terms.ZoneId.MAIN_ZONE)
	_assert(not bool(mismatch_slot.get("success", true)) and str(mismatch_slot.get("reason", "")) == "slot_mismatch", "Must enforce same Equipment Slot")

	# Newly equipped gear keeps its own original appearance (no carry-over)
	_assert(inv_mgr.equip_item(p2, updated_sword.uid), "Equip styled sword")
	var fresh_sword: GearItem = GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.UNCOMMON))
	var fresh_orig_app: String = fresh_sword.appearance_id
	inv_mgr.add_item(p2, fresh_sword)
	_assert(inv_mgr.equip_item(p2, fresh_sword.uid), "Equip fresh sword")
	var eq_now: GearItem = inv_mgr.get_equipped_item(p2, Terms.EquipmentSlot.WEAPON)
	_assert(eq_now != null and eq_now.appearance_id == fresh_orig_app and eq_now.appearance_id != unlocked_id, "Newly equipped gear must keep its own original appearance")


func _test_housing_and_personal_storage() -> void:
	_coop.set("shared_bank", [])
	var housing: HousingSystem = HousingSystem.new()
	var inv_mgr: InventoryManager = InventoryManager.new()

	var p: RefCounted = _new_profile(0)
	p.set("gold", 2000)
	housing.ensure_starting_home(p)

	# Starting Home permanently owned & unsellable, indoor only, limit 12
	_assert(housing.owns_home(p, HousingSystem.STARTING_HOME_ID), "Character must start with Starting Home")
	var sell_start: Dictionary = housing.sell_home(p, HousingSystem.STARTING_HOME_ID)
	_assert(not bool(sell_start.get("success", true)) and str(sell_start.get("reason", "")) == "starting_home_cannot_be_sold", "Starting Home cannot be sold")
	var start_outdoor: Dictionary = housing.place_furnishing(p, HousingSystem.STARTING_HOME_ID, "garden_flower_planter", "outdoor")
	_assert(not bool(start_outdoor.get("success", true)) and str(start_outdoor.get("reason", "")) == "no_outdoor_garden", "Starting Home cannot place outdoor items")

	# Preview & Buy higher-tier home with garden; multiple homes owned simultaneously; no structural expansion
	var preview_res: Dictionary = housing.preview_home(p, "cottage_canal")
	_assert(bool(preview_res.get("success", false)) and not bool(preview_res.get("can_modify", true)), "Preview before buying works without edit rights")
	var buy_res: Dictionary = housing.buy_home(p, "cottage_canal")
	_assert(bool(buy_res.get("success", false)), "Buying cottage_canal must succeed")
	_assert(housing.get_owned_homes(p).size() == 2, "Player can own multiple homes simultaneously")
	var expand_res: Dictionary = housing.upgrade_home_structure(p, "cottage_canal")
	_assert(not bool(expand_res.get("success", true)), "Structural expansion must not be allowed")

	# Outdoor placement allowed on cottage_canal (has_garden == true)
	var garden_res: Dictionary = housing.place_furnishing(p, "cottage_canal", "garden_flower_planter", "outdoor", Vector2(4.0, 2.0))
	_assert(bool(garden_res.get("success", false)), "Cottage with garden allows outdoor placement")

	# Placement limit respected on Starting Home (12), while wall/floor/lighting do NOT consume placement limit!
	for _i: int in range(12):
		var pf: Dictionary = housing.place_furnishing(p, HousingSystem.STARTING_HOME_ID, "oak_reading_chair", "indoor")
		_assert(bool(pf.get("success", false)), "Placing up to 12 items in Starting Home must succeed")
	var over_limit: Dictionary = housing.place_furnishing(p, HousingSystem.STARTING_HOME_ID, "oak_reading_chair", "indoor")
	_assert(not bool(over_limit.get("success", true)) and str(over_limit.get("reason", "")) == "placement_limit_reached", "13th item in Starting Home must hit placement limit")
	_assert(housing.get_placed_count(p, HousingSystem.STARTING_HOME_ID) == 12, "Placed count must remain 12")

	_assert(bool(housing.set_wall_style(p, HousingSystem.STARTING_HOME_ID, "stone_hearth").get("success", false)), "Wall style change succeeds even at placement limit")
	_assert(bool(housing.set_floor_style(p, HousingSystem.STARTING_HOME_ID, "herringbone_oak").get("success", false)), "Floor style change succeeds even at placement limit")
	_assert(bool(housing.set_lighting_style(p, HousingSystem.STARTING_HOME_ID, "twilight_soft").get("success", false)), "Lighting style change succeeds even at placement limit")
	_assert(housing.get_placed_count(p, HousingSystem.STARTING_HOME_ID) == 12, "Wall/floor/lighting must NOT count toward placement limit")

	# Selling cottage blocked while furniture is placed; succeeds after manual removal
	var blocked_sell: Dictionary = housing.sell_home(p, "cottage_canal")
	_assert(not bool(blocked_sell.get("success", true)) and str(blocked_sell.get("reason", "")) == "home_contains_furniture", "Cannot sell home containing furniture")
	var garden_uid: String = str(garden_res.get("placed_uid", ""))
	_assert(bool(housing.remove_furnishing(p, "cottage_canal", garden_uid).get("success", false)), "Removing placed garden item succeeds")
	var ok_sell: Dictionary = housing.sell_home(p, "cottage_canal")
	_assert(bool(ok_sell.get("success", false)), "Selling empty home succeeds")

	# Buy townhouse_guild so we test Personal Storage shared across all homes of same character & separate from Bank
	_assert(bool(housing.buy_home(p, "townhouse_guild").get("success", false)), "Buy townhouse_guild")
	var sword: GearItem = GearItem.create_weapon_gear("ember_blade", int(Terms.GearRarity.EPIC))
	inv_mgr.add_item(p, sword)
	var dep_res: Dictionary = housing.deposit_to_personal_storage(p, p, HousingSystem.STARTING_HOME_ID, sword.uid)
	_assert(bool(dep_res.get("success", false)), "Personal Storage deposit works even when Starting Home is at 12/12 placement limit")
	var townhouse_storage: Dictionary = housing.get_personal_storage(p, p, "townhouse_guild")
	_assert(int(townhouse_storage.get("count", 0)) == 1, "Personal Storage is identical across all homes of the same character")
	_assert((_coop.get("shared_bank") as Array).is_empty(), "Personal Storage must remain separate from 10-slot shared Bank")
	var withdraw_res: Dictionary = housing.withdraw_from_personal_storage(p, p, "townhouse_guild", 0)
	_assert(bool(withdraw_res.get("success", false)) and inv_mgr.find_item(p, sword.uid) != null, "Item deposited in Inn Room is withdrawable in Townhouse")


func _test_multiplayer_housing() -> void:
	var housing: HousingSystem = HousingSystem.new()
	var inv_mgr: InventoryManager = InventoryManager.new()

	var p0: RefCounted = _new_profile(0)
	var p1: RefCounted = _new_profile(1)
	p0.set("gold", 1000)
	p1.set("gold", 1000)

	# Both players buy the EXACT SAME physical plot_id ("cottage_canal") simultaneously with zero conflict!
	_assert(bool(housing.buy_home(p0, "cottage_canal").get("success", false)), "Player 0 buys cottage_canal")
	_assert(bool(housing.buy_home(p1, "cottage_canal").get("success", false)), "Player 1 also buys cottage_canal simultaneously")

	var p0_music: Dictionary = housing.place_furnishing(p0, "cottage_canal", "music_box_collectible", "indoor", Vector2(2.0, 3.0))
	_assert(bool(p0_music.get("success", false)), "Player 0 places music box in their cottage_canal")
	_assert(housing.get_placed_count(p0, "cottage_canal") == 1, "Player 0 cottage has 1 item")
	_assert(housing.get_placed_count(p1, "cottage_canal") == 0, "Player 1 cottage instance remains independent with 0 items")

	# Deposit item into p0's Personal Storage
	var p0_helm: GearItem = GearItem.create_from_template("ironbound_helm", int(Terms.GearRarity.RARE))
	inv_mgr.add_item(p0, p0_helm)
	_assert(bool(housing.deposit_to_personal_storage(p0, p0, "cottage_canal", p0_helm.uid).get("success", false)), "p0 deposits helm")

	# Invite & visit
	var uninvited: Dictionary = housing.enter_home(p1, p0, "cottage_canal")
	_assert(not bool(uninvited.get("success", true)), "Uninvited visitor cannot enter")
	_assert(bool(housing.invite_visitor(p0, "cottage_canal", 1).get("success", false)), "p0 invites p1")
	var visit_res: Dictionary = housing.enter_home(p1, p0, "cottage_canal")
	_assert(bool(visit_res.get("success", false)), "Invited visitor enters p0's home")
	_assert(not bool(visit_res.get("can_modify_furnishings", true)) and not bool(visit_res.get("can_access_personal_storage", true)), "Visitor flags forbid editing & storage")

	# Visitor CAN interact with permitted decorations
	var music_uid: String = str(p0_music.get("placed_uid", ""))
	var interact_res: Dictionary = housing.interact_with_decoration(p1, p0, "cottage_canal", music_uid)
	_assert(bool(interact_res.get("success", false)) and bool(interact_res.get("visitor_interaction", false)), "Visitor can interact with interactive collectibles")

	# Visitor CANNOT move, remove, place, restyle, or take Personal Storage
	var v_move: Dictionary = housing.move_furnishing(p0, "cottage_canal", music_uid, Vector2(9.0, 9.0), "", p1)
	_assert(not bool(v_move.get("success", true)) and str(v_move.get("reason", "")) == "visitor_modification_forbidden", "Visitor blocked from moving furniture")
	var v_remove: Dictionary = housing.remove_furnishing(p0, "cottage_canal", music_uid, p1)
	_assert(not bool(v_remove.get("success", true)) and str(v_remove.get("reason", "")) == "visitor_modification_forbidden", "Visitor blocked from removing furniture")
	var v_storage: Dictionary = housing.withdraw_from_personal_storage(p1, p0, "cottage_canal", 0)
	_assert(not bool(v_storage.get("success", true)) and str(v_storage.get("reason", "")) == "visitor_storage_forbidden", "Visitor blocked from taking owner Personal Storage")


func _test_guild_system() -> void:
	var guild: GuildSystem = GuildSystem.new()
	var inv_mgr: InventoryManager = InventoryManager.new()
	var p: RefCounted = _new_profile(0)
	p.set("gold", 10)
	p.set("xp", 0)

	_assert(guild.get_all_guilds().size() == 3, "Three main guilds exist")
	_assert(guild.get_minor_guilds_lore().size() >= 3, "Minor specialized guilds lore entries exist")
	_assert(GuildSystem.can_practice_profession_without_guild(), "Professions open without guild membership")

	# Voluntary join & leave
	_assert(bool(guild.join_guild(p, Terms.GuildId.ADVENTURERS_GUILD).get("success", false)), "Join Adventurers' Guild")
	_assert(guild.is_guild_member(p, Terms.GuildId.ADVENTURERS_GUILD), "Membership recorded")
	_assert(bool(guild.leave_guild(p, Terms.GuildId.ADVENTURERS_GUILD).get("success", false)), "Leave Adventurers' Guild")
	_assert(not guild.is_guild_member(p, Terms.GuildId.ADVENTURERS_GUILD), "Membership removed")

	# Contracts have credible in-world advisor difficulty assessments & repeatable rewards
	var contracts: Array[Dictionary] = guild.get_available_contracts(Terms.GuildId.NONE, Terms.ZoneId.MAIN_ZONE)
	_assert(contracts.size() >= 6, "Multiple guild contracts available")
	for c: Dictionary in contracts:
		var assessment: String = str(c.get("difficulty_assessment", ""))
		_assert(assessment.length() >= 30 and "Advisor" in assessment, "Contract must provide credible in-world advisor assessment")

	var acc: Dictionary = guild.accept_contract(p, "adv_meadow_patrol", Terms.ZoneId.MAIN_ZONE)
	_assert(bool(acc.get("success", false)), "Accept Guild Contract in Main Zone")
	_assert(bool(guild.advance_contract_progress(p, "adv_meadow_patrol", 3).get("ready_to_turn_in", false)), "Advance contract progress to target")
	var turn_in: Dictionary = guild.turn_in_contract(p, "adv_meadow_patrol", Terms.ZoneId.MAIN_ZONE)
	_assert(bool(turn_in.get("success", false)), "Turn in completed Guild Contract")
	_assert(int(turn_in.get("gold_gained", 0)) > 0 and int(turn_in.get("xp_gained", 0)) > 0, "Guild Contract grants Gold & XP")
	_assert(inv_mgr.get_material_count(p, "meadow_herb") >= 2, "Guild Contract grants material rewards")

	# Repeatable: can accept the exact same contract again!
	var repeat_acc: Dictionary = guild.accept_contract(p, "adv_meadow_patrol", Terms.ZoneId.MAIN_ZONE)
	_assert(bool(repeat_acc.get("success", false)), "Guild Contract must be repeatable")


func _test_pvp_arena_and_training_grounds() -> void:
	var arena: ArenaTrainingSystem = ArenaTrainingSystem.new()
	var p1: RefCounted = _new_profile(0)
	var p2: RefCounted = _new_profile(1)
	p1.set("gold", 100)
	p1.set("xp", 20)
	p2.set("gold", 100)
	p2.set("xp", 20)
	p2.set("hp", 30.0)

	# Outside PvP Arena, friendly fire is blocked
	var normal_pkt: CombatTypes.DamagePacket = arena.build_pvp_damage_packet(p1, 20.0)
	var blocked_hit: Dictionary = arena.apply_pvp_hit(p1, p2, normal_pkt)
	_assert(bool(blocked_hit.get("was_friendly_blocked", false)) and float(blocked_hit.get("damage_dealt", 0.0)) == 0.0, "Friendly fire blocked outside PvP Arena")

	# Inside PvP Arena, allow_friendly_fire = true, player-arranged fighting works, 0 rewards
	_assert(bool(arena.enter_pvp_arena(p1, Terms.ZoneId.MAIN_ZONE).get("success", false)), "p1 enters PvP Arena")
	_assert(bool(arena.enter_pvp_arena(p2, Terms.ZoneId.MAIN_ZONE).get("success", false)), "p2 enters PvP Arena")
	_assert(arena.is_friendly_fire_allowed(p1, p2), "Friendly fire enabled inside PvP Arena")

	var pvp_pkt: CombatTypes.DamagePacket = arena.build_pvp_damage_packet(p1, 40.0)
	var pvp_hit: Dictionary = arena.apply_pvp_hit(p1, p2, pvp_pkt)
	_assert(bool(pvp_hit.get("success", false)) and float(pvp_hit.get("damage_dealt", 0.0)) > 0.0, "PvP hit deals damage")
	_assert(bool(p2.get("is_downed")) and float(p2.get("hp")) == 0.0, "Defeated PvP player stays downed until revived")
	_assert(int(p1.get("gold")) == 100 and int(p1.get("xp")) == 20, "PvP Arena grants 0 Gold and 0 XP")
	var pvp_rw: Dictionary = arena.award_pvp_rewards(p1)
	_assert(int(pvp_rw.get("gold", -1)) == 0 and int(pvp_rw.get("xp", -1)) == 0 and (pvp_rw.get("loot", []) as Array).is_empty(), "PvP rewards are strictly 0")

	# Revive by teammate works
	_assert(bool(arena.revive_pvp_player(p1, p2).get("success", false)), "Teammate can revive downed PvP player")
	_assert(not bool(p2.get("is_downed")) and float(p2.get("hp")) > 0.0, "Revived player is standing")
	arena.exit_pvp_arena(p1)
	arena.exit_pvp_arena(p2)

	# Training Grounds: risk-free (cannot die + heals on exit), DPS/crit telemetry, 0 rewards, owned gear/abilities only
	_assert(bool(arena.enter_training_grounds(p1, Terms.ZoneId.MAIN_ZONE).get("success", false)), "p1 enters Training Grounds")
	var lethal_res: Dictionary = arena.apply_training_damage(p1, 9999.0)
	_assert(float(p1.get("hp")) >= 1.0 and not bool(p1.get("is_downed")) and bool(lethal_res.get("prevented_death", false)), "Training Grounds prevents death (HP clamped >= 1)")

	arena.record_hit(0, 25.0, false, 1.0)
	arena.record_hit(0, 50.0, true, 2.0)
	var stats: Dictionary = arena.get_training_stats(0)
	_assert(is_equal_approx(float(stats.get("total_damage", 0.0)), 75.0), "Training total damage tracked")
	_assert(int(stats.get("crit_count", 0)) == 1 and is_equal_approx(float(stats.get("crit_rate", 0.0)), 0.5), "Training crit count and rate tracked")
	_assert(float(stats.get("dps", 0.0)) > 0.0 and is_equal_approx(float(stats.get("max_hit", 0.0)), 50.0), "Training DPS and max hit tracked")

	# Owned-only equipment/ability enforcement
	p1.set("weapon_id", "ember_blade")
	var cw: Array[String] = ["ember_blade"]
	var al: Array[String] = ["flame_arc"]
	p1.set("carried_weapons", cw)
	p1.set("ability_library", al)
	_assert(arena.can_test_weapon(p1, "ember_blade") and not arena.can_test_weapon(p1, "frostbite_greatsword"), "Training allows owned weapon only")
	_assert(arena.can_test_ability(p1, "flame_arc") and not arena.can_test_ability(p1, "frost_lance"), "Training allows owned ability only")

	var tr_rw: Dictionary = arena.award_training_rewards(p1)
	_assert(int(tr_rw.get("gold", -1)) == 0 and int(tr_rw.get("xp", -1)) == 0 and (tr_rw.get("loot", []) as Array).is_empty(), "Training Grounds grants 0 rewards")

	var exit_res: Dictionary = arena.exit_training_grounds(p1)
	_assert(bool(exit_res.get("restored_full_hp", false)) and is_equal_approx(float(p1.get("hp")), float(p1.call("get_effective_max_hp"))), "Exiting Training Grounds restores full HP")


func _test_life_systems_ui_headless() -> void:
	var ui: LifeSystemsUI = LifeSystemsUI.new()
	root.add_child(ui)
	await process_frame

	var p: RefCounted = _new_profile(0)
	ui.open_ui(p, LifeSystemsUI.TabIndex.CRAFTING, Terms.ZoneId.MAIN_ZONE)
	await process_frame
	_assert(ui.is_open() and ui.get_tab_count() == 5, "LifeSystemsUI opens with 5 tabs")

	for tab_idx: int in range(5):
		ui.select_tab(tab_idx)
		await process_frame
		_assert(ui.get_current_tab() == tab_idx, "LifeSystemsUI switches cleanly to tab %d" % tab_idx)

	ui.close_ui()
	_assert(not ui.is_open(), "LifeSystemsUI closes cleanly")
	ui.queue_free()
	await process_frame
