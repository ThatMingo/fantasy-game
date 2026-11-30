extends SceneTree
## Headless automated test suite for Step (d): Gear, Loot, Gear Rarity,
## Gold, Merchants, Inventory, Bank, SaveManager (5 characters + shared account),
## and InventoryShopUI.
## Run with:
##   HOME=/tmp/godot_home /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_economy_save.gd

var _failures: Array[String] = []
var _coop: Node = null
var _event_bus: Node = null
var _coop_script: GDScript = null


func _new_profile() -> RefCounted:
	return _coop_script.call("create_profile_instance") as RefCounted


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	_coop = root.get_node("CoopSession")
	_event_bus = root.get_node("EventBus")
	_coop_script = load("res://scripts/core/coop_session.gd") as GDScript
	_coop.call("reset_default_couch_session")
	_test_gear_rarities_upgrades_and_godlike()
	_test_cosmetics_passives_and_appearances()
	_test_loot_table_frequencies()
	_test_inventory_capacity_materials_and_equip()
	_test_scrap_and_drop_item_no_duplication()
	_test_shared_bank_limits_and_main_zone()
	_test_merchant_stock_upgrades_and_potion_prices()
	_test_save_manager_five_characters_and_shared_account()
	await _test_inventory_shop_ui_headless()

	if _failures.is_empty():
		print("TEST_ECONOMY_SAVE_PASS")
		quit(0)
	else:
		printerr("TEST_ECONOMY_SAVE_FAIL (%d failures):" % _failures.size())
		for f: String in _failures:
			printerr("  - " + f)
		quit(1)


func _test_gear_rarities_upgrades_and_godlike() -> void:
	var expected_bounds: Dictionary = {
		Terms.GearRarity.COMMON: Vector2i(1, 2),
		Terms.GearRarity.UNCOMMON: Vector2i(1, 3),
		Terms.GearRarity.RARE: Vector2i(2, 4),
		Terms.GearRarity.EPIC: Vector2i(3, 5),
		Terms.GearRarity.LEGENDARY: Vector2i(4, 6),
		Terms.GearRarity.GODLIKE: Vector2i(6, 6),
	}

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242

	for rar_val: int in expected_bounds.keys():
		var rar: Terms.GearRarity = rar_val as Terms.GearRarity
		var bounds: Vector2i = expected_bounds[rar_val]
		for _trial: int in range(25):
			var rolled: GearItem = GearItem.create_weapon_gear("ember_blade", int(rar), -1, rng)
			_assert(
				rolled.max_upgrade_level >= bounds.x and rolled.max_upgrade_level <= bounds.y,
				"Rarity %s max_upgrade_level %d out of bounds [%d..%d]" % [
					Terms.gear_rarity_name(rar), rolled.max_upgrade_level, bounds.x, bounds.y
				]
			)
			if rar == Terms.GearRarity.GODLIKE:
				_assert(rolled.max_upgrade_level == 6, "Godlike max_upgrade_level must ALWAYS be 6")

		# Clamping extremes must also respect rarity bounds
		var low_clamped: GearItem = GearItem.create_weapon_gear("oak_sword", int(rar), 0)
		var high_clamped: GearItem = GearItem.create_weapon_gear("oak_sword", int(rar), 99)
		_assert(low_clamped.max_upgrade_level == bounds.x, "Low clamp failed for %s" % Terms.gear_rarity_name(rar))
		_assert(high_clamped.max_upgrade_level == bounds.y, "High clamp failed for %s" % Terms.gear_rarity_name(rar))

	# Godlike decisively outclasses Legendary in base stats AND upgraded ceiling
	var legendary_sword: GearItem = GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.LEGENDARY), 5)
	var godlike_sword: GearItem = GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.GODLIKE), 6)
	var leg_base: Dictionary = legendary_sword.get_effective_stats()
	var god_base: Dictionary = godlike_sword.get_effective_stats()
	_assert(
		float(god_base.get("damage", 0)) >= float(leg_base.get("damage", 0)) * 1.5,
		"Godlike base damage (%s) must decisively supersede Legendary (%s)" % [
			str(god_base.get("damage", 0)), str(leg_base.get("damage", 0))
		]
	)

	# Upgrades NEVER fail up to max_upgrade_level, never lose/downgrade gear
	var prev_dmg: float = float(god_base.get("damage", 0))
	for step: int in range(6):
		_assert(godlike_sword.can_upgrade(), "Godlike should be upgradable at +%d/6" % step)
		var ok: bool = godlike_sword.upgrade()
		_assert(ok, "Gear upgrade must never fail when under max_upgrade_level")
		_assert(godlike_sword.upgrade_level == step + 1, "Upgrade level should increment cleanly")
		var new_dmg: float = float(godlike_sword.get_effective_stats().get("damage", 0))
		_assert(new_dmg > prev_dmg, "Each upgrade must strictly increase effective stats")
		prev_dmg = new_dmg

	_assert(not godlike_sword.can_upgrade(), "Godlike at 6/6 cannot upgrade further")
	_assert(not godlike_sword.upgrade(), "Upgrading beyond max returns false without losing/downgrading gear")
	_assert(godlike_sword.upgrade_level == 6, "Upgrade level must stay at 6 after capped attempt")

	for _lstep: int in range(legendary_sword.max_upgrade_level):
		_assert(legendary_sword.upgrade(), "Legendary upgrade must succeed")

	var leg_max_dmg: float = float(legendary_sword.get_effective_stats().get("damage", 0))
	var god_max_dmg: float = float(godlike_sword.get_effective_stats().get("damage", 0))
	_assert(
		god_max_dmg >= leg_max_dmg * 1.6,
		"Godlike max upgraded damage (%s) must decisively outclass Legendary max (%s)" % [
			str(god_max_dmg), str(leg_max_dmg)
		]
	)

	# Serialization round-trip
	var serialized: Dictionary = godlike_sword.to_dict()
	var restored: GearItem = GearItem.from_dict(serialized)
	_assert(restored.uid == godlike_sword.uid, "GearItem round-trip preserves uid")
	_assert(restored.rarity == Terms.GearRarity.GODLIKE, "GearItem round-trip preserves rarity")
	_assert(restored.upgrade_level == 6 and restored.max_upgrade_level == 6, "GearItem round-trip preserves 6/6 upgrade")
	_assert(restored.get_effective_stats().get("damage", 0) == godlike_sword.get_effective_stats().get("damage", 0), "GearItem round-trip preserves effective stats")


func _test_cosmetics_passives_and_appearances() -> void:
	var scarf: GearItem = GearItem.create_cosmetic("crimson_scarf")
	_assert(scarf.is_cosmetic_only, "Crimson Scarf must be cosmetic_only")
	_assert(scarf.slot == Terms.EquipmentSlot.ACCESSORY, "Scarf uses ACCESSORY slot")
	_assert(scarf.get_effective_stats().is_empty(), "Cosmetic items must provide zero stats")
	_assert(scarf.equipment_passive.is_empty(), "Cosmetic items must have no equipment passive")
	_assert(not scarf.upgrade(), "Cosmetic items cannot be upgraded for stats")

	# Newly equipped gear keeps its own original appearance (no carry-over from previous item)
	var inv: InventoryManager = InventoryManager.new()
	var prof: RefCounted = _new_profile()
	prof.set("passive_ability_ids", ["iron_skin", "quick_step", "mana_flow"] as Array[String])

	var helm_a: GearItem = GearItem.create_from_template("meadow_hood", int(Terms.GearRarity.RARE))
	helm_a.appearance_id = "stitched_golden_crown"
	var helm_b: GearItem = GearItem.create_from_template("ironbound_helm", int(Terms.GearRarity.EPIC))
	var expected_b_app: String = helm_b.original_appearance_id
	_assert(not expected_b_app.is_empty(), "Gear must have original_appearance_id")

	inv.add_item(prof, helm_a)
	inv.add_item(prof, helm_b)
	_assert(inv.equip_item(prof, helm_a.uid), "Equip helm A")
	_assert(inv.equip_item(prof, helm_b.uid), "Equip helm B replacing helm A")
	var equipped_head: GearItem = inv.get_equipped_item(prof, Terms.EquipmentSlot.HEAD)
	_assert(equipped_head != null and equipped_head.appearance_id == expected_b_app, "Newly equipped gear must retain its own original appearance")

	# Equipment Passive Effects remain completely separate from the 3 Passive Ability slots
	var p_slots: Array = prof.get("passive_ability_ids") as Array
	_assert(p_slots.size() == 3, "Equipped gear must not occupy any Passive Ability slots")
	var eq_passives: Array[Dictionary] = inv.get_active_equipment_passives(prof)
	_assert(p_slots == ["iron_skin", "quick_step", "mana_flow"], "Passive ability slots stay untouched")
	_assert(eq_passives.size() <= 1, "At most 1 passive per equipped item")


func _test_loot_table_frequencies() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9001

	# Enemy drops: low gear chance (~18%) to avoid ground clutter
	var enemy_gear_drops: int = 0
	var enemy_trials: int = 1000
	for _i: int in range(enemy_trials):
		var drop: Dictionary = LootTable.roll_enemy_drop("regular", 1, rng)
		_assert(int(drop.get("gold", 0)) > 0, "Enemy drop gives Gold")
		if not (drop.get("gear", []) as Array).is_empty():
			enemy_gear_drops += 1
	var drop_rate: float = float(enemy_gear_drops) / float(enemy_trials)
	_assert(drop_rate >= 0.12 and drop_rate <= 0.25, "Enemy gear drop rate should be ~18%%, got %.3f" % drop_rate)

	# Chests guarantee meaningful gear & occasional Reroll Tokens; Godlike is vastly rarer than Legendary
	var chest_rarities: Dictionary = {}
	var chest_tokens: int = 0
	var chest_trials: int = 2500
	for _j: int in range(chest_trials):
		var chest: Dictionary = LootTable.roll_chest_loot("standard", 2, rng)
		var gear: Array = chest.get("gear", []) as Array
		_assert(gear.size() >= 1, "Treasure Chest guarantees at least 1 gear item")
		_assert(int(chest.get("gold", 0)) > 0, "Treasure Chest grants Gold")
		_assert(not (chest.get("materials", {}) as Dictionary).is_empty(), "Treasure Chest grants materials")
		chest_tokens += int(chest.get("reroll_tokens", 0))
		var first_item: GearItem = gear[0] as GearItem
		chest_rarities[first_item.rarity] = int(chest_rarities.get(first_item.rarity, 0)) + 1

	var leg_count: int = int(chest_rarities.get(Terms.GearRarity.LEGENDARY, 0))
	var god_count: int = int(chest_rarities.get(Terms.GearRarity.GODLIKE, 0))
	_assert(leg_count > god_count, "Godlike (%d) must be vastly rarer than Legendary (%d)" % [god_count, leg_count])
	_assert(god_count <= int(float(chest_trials) * 0.015), "Godlike chest drop rate must remain rare (~0.4%%), got %d/%d" % [god_count, chest_trials])
	_assert(chest_tokens > 0, "Chests occasionally award Reroll Tokens")

	# Boss loot guarantees gear & rich rewards
	var boss_loot: Dictionary = LootTable.roll_boss_loot("briar_warden", true, 2, rng)
	_assert((boss_loot.get("gear", []) as Array).size() >= 2, "Story boss first clear grants 2 gear items")
	_assert(int(boss_loot.get("reroll_tokens", 0)) >= 1, "Story boss grants Reroll Token")


func _test_inventory_capacity_materials_and_equip() -> void:
	var inv: InventoryManager = InventoryManager.new()
	var prof: RefCounted = _new_profile()
	_assert(inv.get_capacity(prof) == 24, "Default Regular Inventory capacity must be 24")

	for i: int in range(24):
		var item: GearItem = GearItem.create_from_template("oak_sword", int(Terms.GearRarity.COMMON))
		_assert(inv.add_item(prof, item), "Adding item %d/%d should succeed" % [i + 1, 24])

	var overflow: GearItem = GearItem.create_from_template("oak_sword", int(Terms.GearRarity.COMMON))
	_assert(not inv.add_item(prof, overflow), "25th item must be rejected when capacity is 24")

	var new_cap: int = inv.expand_capacity(prof, 6)
	_assert(new_cap == 30, "expand_capacity(6) should raise capacity to 30")
	_assert(inv.add_item(prof, overflow), "Adding item after expand_capacity must succeed")

	# Materials Inventory is unlimited
	for m_idx: int in range(40):
		inv.add_material(prof, "test_material_%d" % m_idx, 999)
	_assert((prof.get("materials_inventory") as Dictionary).size() == 40, "Materials Inventory must accept unlimited distinct materials")
	_assert(inv.get_material_count(prof, "test_material_0") == 999, "Materials Inventory holds large counts")

	# Equipping weapon updates profile.weapon_id and computes gear stat bonuses + equipment passives
	var storm_pike: GearItem = GearItem.create_weapon_gear("storm_pike", int(Terms.GearRarity.LEGENDARY))
	inv.add_item(prof, storm_pike)
	_assert(inv.equip_item(prof, storm_pike.uid), "Equipping weapon from Regular Inventory succeeds")
	_assert(str(prof.get("weapon_id")) == "storm_pike", "Equipping weapon updates profile.weapon_id")
	var bonuses: Dictionary = inv.compute_gear_stat_bonuses(prof)
	_assert(float(bonuses.get("damage", 0.0)) > 0.0, "Equipped gear contributes stat bonuses")
	var passives: Array[Dictionary] = inv.get_active_equipment_passives(prof)
	_assert(passives.size() == 1, "Equipped Legendary weapon provides its Equipment Passive Effect")


func _test_scrap_and_drop_item_no_duplication() -> void:
	_coop.call("set_couch_player_count", 2)
	var p1: RefCounted = _coop.call("get_player", 0) as RefCounted
	var p2: RefCounted = _coop.call("get_player", 1) as RefCounted
	(p1.get("inventory") as Array).clear()
	(p2.get("inventory") as Array).clear()
	(p1.get("materials_inventory") as Dictionary).clear()

	var inv: InventoryManager = InventoryManager.new()

	# Scrapping destroys item and awards crafting ingredients
	var armor: GearItem = GearItem.create_from_template("briar_brigandine", int(Terms.GearRarity.EPIC))
	inv.add_item(p1, armor)
	var count_before_scrap: int = (p1.get("inventory") as Array).size()
	var mats: Dictionary = inv.scrap_item(p1, armor.uid)
	_assert((p1.get("inventory") as Array).size() == count_before_scrap - 1, "Scrapping removes item from Regular Inventory")
	_assert(int(mats.get("briar_fiber", 0)) > 0, "Scrapping armor awards briar_fiber")
	_assert(int(mats.get("ember_shard", 0)) > 0, "Scrapping Epic gear awards ember_shard")
	_assert(inv.get_material_count(p1, "briar_fiber") == int(mats["briar_fiber"]), "Materials added to materials_inventory")

	# Drop Item transfers item between players with zero duplication
	var bow: GearItem = GearItem.create_weapon_gear("frost_longbow", int(Terms.GearRarity.RARE))
	inv.add_item(p1, bow)

	var drop_events: Array[Dictionary] = []
	var cb: Callable = func(drop_id: String, item_data: Dictionary, _pos: Vector3, dropper_id: int) -> void:
		drop_events.append({"drop_id": drop_id, "item_data": item_data, "dropper_id": dropper_id})
	_event_bus.connect("item_dropped", cb)

	var dropped: Dictionary = inv.drop_item_from_inventory(p1, bow.uid, Vector3(2.0, 0.0, 3.0))
	_event_bus.disconnect("item_dropped", cb)

	_assert(inv.find_item(p1, bow.uid) == null, "Dropper no longer owns dropped item (no duplication)")
	_assert(drop_events.size() == 1 and str(drop_events[0]["drop_id"]) == str(dropped["drop_id"]), "EventBus.item_dropped emitted")

	var picked_ok: bool = inv.pickup_dropped_item(p2, dropped["item_data"] as Dictionary, str(dropped["drop_id"]))
	_assert(picked_ok, "Teammate P2 can pick up dropped gear")
	_assert(inv.find_item(p2, bow.uid) != null, "P2 now owns the exact gear item")
	_assert(inv.find_item(p1, bow.uid) == null, "P1 still does not own the item (total count across party = 1)")

	var dup_picked_ok: bool = inv.pickup_dropped_item(p1, dropped["item_data"] as Dictionary, str(dropped["drop_id"]))
	_assert(not dup_picked_ok, "Second pickup of the same drop_id must be rejected (no duplication)")
	_assert(inv.find_item(p1, bow.uid) == null, "Rejected double pickup leaves dropper inventory empty")

	# Equipped GearItem base_stats.health_regen + equipment_passive.stat_bonuses.health_regen contribute to CombatResolver.compute_effective_regen
	var regen_amulet: GearItem = GearItem.create_from_template("sunlit_amulet", int(Terms.GearRarity.RARE))
	regen_amulet.equipment_passive = {
		"id": "hearth_mending",
		"name": "Hearth Mending",
		"description": "Passively restores extra Health over time.",
		"stat_bonuses": {"health_regen": 0.5},
	}
	regen_amulet.upgrade()
	inv.add_item(p2, regen_amulet)
	_assert(inv.equip_item(p2, regen_amulet.uid), "Can equip Sunlit Amulet with Hearth Mending")
	var eff_regen: float = CombatResolver.compute_effective_regen(p2)
	_assert(eff_regen > float(p2.get("health_regen_per_sec")) + 1.0, "GearItem base_stats & Hearth Mending passive increase effective health regen")


func _test_shared_bank_limits_and_main_zone() -> void:
	(_coop.get("shared_bank") as Array).clear()
	var inv: InventoryManager = InventoryManager.new()
	var prof: RefCounted = _new_profile()

	var test_item: GearItem = GearItem.create_from_template("sunlit_amulet", int(Terms.GearRarity.RARE))
	inv.add_item(prof, test_item)

	# Outside Main Zone must be blocked
	_assert(
		not inv.deposit_to_bank(prof, test_item.uid, Terms.ZoneId.SUNLIT_MEADOW),
		"Bank deposit must fail outside Main Zone"
	)
	_assert((_coop.get("shared_bank") as Array).is_empty(), "Bank remains empty after blocked deposit")

	# Fill all 10 slots in Main Zone
	_assert(inv.deposit_to_bank(prof, test_item.uid, Terms.ZoneId.MAIN_ZONE), "Bank deposit 1 succeeds in Main Zone")
	for _i: int in range(9):
		var extra: GearItem = GearItem.create_from_template("oak_sword", int(Terms.GearRarity.COMMON))
		inv.add_item(prof, extra)
		_assert(inv.deposit_to_bank(prof, extra.uid, Terms.ZoneId.MAIN_ZONE), "Bank deposit up to 10 succeeds")

	_assert((_coop.get("shared_bank") as Array).size() == 10, "Shared Bank holds 10 items")

	var item_11: GearItem = GearItem.create_from_template("oak_sword", int(Terms.GearRarity.COMMON))
	inv.add_item(prof, item_11)
	_assert(
		not inv.deposit_to_bank(prof, item_11.uid, Terms.ZoneId.MAIN_ZONE),
		"11th deposit must fail when 10-slot Shared Bank is full"
	)

	# Withdraw blocked outside Main Zone, succeeds inside Main Zone
	_assert(not inv.withdraw_from_bank(prof, 0, Terms.ZoneId.SUNLIT_MEADOW), "Withdraw blocked outside Main Zone")
	_assert(inv.withdraw_from_bank(prof, 0, Terms.ZoneId.MAIN_ZONE), "Withdraw succeeds in Main Zone")
	_assert((_coop.get("shared_bank") as Array).size() == 9, "Shared Bank size decrements after withdraw")


func _test_merchant_stock_upgrades_and_potion_prices() -> void:
	var inv: InventoryManager = InventoryManager.new()
	var merch: MerchantSystem = MerchantSystem.new()

	var main_stock: Dictionary = merch.get_merchant_stock("main_zone_merchant")
	var smith_stock: Dictionary = merch.get_merchant_stock("blacksmith")
	var camp_stock: Dictionary = merch.get_merchant_stock("caravan_merchant")
	var wild_stock: Dictionary = merch.get_merchant_stock("wild_merchant")
	_assert(not (main_stock.get("gear", []) as Array).is_empty(), "Main zone merchant stocks gear")
	_assert(not (smith_stock.get("materials", []) as Array).is_empty(), "Blacksmith stocks materials")
	_assert(int(camp_stock.get("reroll_tokens", 0)) >= 1, "Caravan merchant stocks Reroll Token")
	_assert(not (wild_stock.get("gear", []) as Array).is_empty(), "Wild merchant stocks gear")

	# Healing Potion refills are cheaper in Main Zone and Fast Travel Points than unsafe wild areas
	var p_main: int = MerchantSystem.get_potion_refill_price_per_charge("main_zone")
	var p_camp: int = MerchantSystem.get_potion_refill_price_per_charge("fast_travel")
	var p_wild: int = MerchantSystem.get_potion_refill_price_per_charge("wild")
	_assert(p_main < p_wild and p_camp < p_wild, "Potion refills in Main Zone (%dg) & Fast Travel (%dg) must be cheaper than Wild (%dg)" % [p_main, p_camp, p_wild])

	var prof: RefCounted = _new_profile()
	prof.set("gold", 500)
	prof.set("potion_charges", 1)
	prof.set("max_potion_charges", 3)
	var refill_res: Dictionary = merch.refill_potions(prof, "main_zone")
	_assert(bool(refill_res.get("success", false)), "Potion refill succeeds")
	_assert(int(refill_res.get("charges_added", 0)) == 2, "Refills missing 2 charges")
	_assert(int(refill_res.get("gold_spent", 0)) == 2 * p_main, "Main zone potion refill costs 2 * %dg" % p_main)
	_assert(int(prof.get("potion_charges")) == 3, "Potions filled to max_potion_charges")

	# Buy gear, buy Reroll Token, buy materials, upgrade gear (never fails), sell gear
	var buy_res: Dictionary = merch.buy_gear(prof, "main_zone_merchant", 0, inv)
	_assert(bool(buy_res.get("success", false)), "Buying gear from merchant succeeds")
	var bought_gear: GearItem = buy_res["item"] as GearItem

	var tok_res: Dictionary = merch.buy_reroll_token(prof, "main_zone_merchant", 1)
	_assert(bool(tok_res.get("success", false)) and int(prof.get("reroll_tokens")) == 1, "Buying Reroll Token succeeds")

	var cost: Dictionary = bought_gear.get_upgrade_cost()
	for mat_k: Variant in (cost.get("materials", {}) as Dictionary).keys():
		inv.add_material(prof, str(mat_k), 10)
	var up_res: Dictionary = merch.upgrade_gear(prof, bought_gear.uid, inv, "blacksmith")
	_assert(bool(up_res.get("success", false)) and int(up_res.get("new_level", 0)) == 1, "Merchant gear upgrade succeeds 100%%")

	var gold_before_sell: int = int(prof.get("gold"))
	var gained: int = merch.sell_gear(prof, bought_gear.uid, inv)
	_assert(gained > 0 and int(prof.get("gold")) == gold_before_sell + gained, "Selling gear awards Gold")
	_assert(inv.find_item(prof, bought_gear.uid) == null, "Sold gear removed from inventory")


func _test_save_manager_five_characters_and_shared_account() -> void:
	var temp_dir: String = "/tmp/test_saves_economy_%d" % Time.get_ticks_usec()
	var sm: SaveManager = SaveManager.new(temp_dir)
	var inv: InventoryManager = InventoryManager.new()

	# Setup shared account state (10-slot Bank, unlocked species, Stitching catalog)
	(_coop.get("shared_bank") as Array).clear()
	(_coop.get("unlocked_species") as Array).clear()
	_coop.call("_ensure_starter_species")
	(_coop.get("stitching_catalog") as Dictionary).clear()

	var bank_relic: GearItem = GearItem.create_weapon_gear("ember_blade", int(Terms.GearRarity.GODLIKE), 6)
	bank_relic.upgrade()
	_assert(bool(_coop.call("deposit_to_bank", bank_relic.to_dict())), "Deposit Godlike relic to Shared Bank")
	_coop.call("unlock_species", Terms.SpeciesId.OWL)
	_coop.call("unlock_stitching_appearance", "royal_crimson_cloak", {"slot": int(Terms.EquipmentSlot.CHEST), "name": "Royal Crimson Cloak"})

	# Create and save all 5 separate character slots (0..4)
	for slot: int in range(SaveManager.MAX_CHARACTER_SLOTS):
		var ch: RefCounted = _new_profile()
		ch.set("character_slot", slot)
		ch.set("player_id", slot)
		ch.set("display_name", "HeroSlot%d" % slot)
		ch.set("species", (slot % 8) as Terms.SpeciesId)
		ch.set("level", 3 + slot)
		ch.set("gold", 100 * (slot + 1))
		(ch.get("attributes") as Dictionary)["strength"] = 2 + slot
		ch.set("active_ability_ids", ["flame_arc" if slot % 2 == 0 else "gale_gust"] as Array[String])
		ch.set("learned_recipes", ["recipe_slot_%d" % slot] as Array[String])
		ch.set("owned_homes", ["cottage_%d" % slot] as Array[String])
		ch.set("completed_quests", ["quest_%d" % slot] as Array[String])
		var dz: Array[Terms.ZoneId] = [Terms.ZoneId.MAIN_ZONE]
		if slot >= 2:
			dz.append(Terms.ZoneId.SUNLIT_MEADOW)
		ch.set("discovered_zones", dz)
		inv.expand_capacity(ch, slot * 4)
		inv.add_material(ch, "iron_ingot", 5 + slot)
		var personal_item: GearItem = GearItem.create_from_template("sunlit_amulet", int(Terms.GearRarity.RARE))
		(ch.get("personal_storage") as Array).append(personal_item.to_dict())
		var bag_item: GearItem = GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.UNCOMMON))
		inv.add_item(ch, bag_item)

		_assert(sm.save_character(ch), "Saving character slot %d succeeds" % slot)

	_assert(sm.save_account(), "Saving shared account file succeeds")

	var listed: Array[Dictionary] = sm.list_slots()
	_assert(listed.size() == 5, "list_slots returns all 5 slots")
	for slot: int in range(5):
		_assert(bool(listed[slot]["exists"]), "Slot %d marked as existing" % slot)

	# Wipe shared account in memory, reload account + verify all 5 characters remain isolated while sharing account data
	(_coop.get("shared_bank") as Array).clear()
	(_coop.get("stitching_catalog") as Dictionary).clear()
	_assert(sm.load_account(), "Reloading shared account succeeds")
	_assert((_coop.get("shared_bank") as Array).size() == 1, "Shared Bank item persisted across reload")
	_assert(bool(_coop.call("has_stitching_appearance", "royal_crimson_cloak")), "Stitching catalog persisted across reload")
	_assert(bool(_coop.call("is_species_unlocked", Terms.SpeciesId.OWL)), "Unlocked species persisted across reload")

	for slot: int in range(5):
		var loaded: RefCounted = sm.load_character(slot)
		_assert(loaded != null, "Loading character slot %d succeeds" % slot)
		_assert(str(loaded.get("display_name")) == "HeroSlot%d" % slot, "Character slot %d keeps own name" % slot)
		_assert(int(loaded.get("level")) == 3 + slot, "Character slot %d keeps own level" % slot)
		_assert(int(loaded.get("gold")) == 100 * (slot + 1), "Character slot %d keeps own gold" % slot)
		_assert((loaded.get("learned_recipes") as Array) == ["recipe_slot_%d" % slot], "Character slot %d keeps own learned recipes" % slot)
		_assert((loaded.get("owned_homes") as Array) == ["cottage_%d" % slot], "Character slot %d keeps own homes" % slot)
		_assert((loaded.get("completed_quests") as Array) == ["quest_%d" % slot], "Character slot %d keeps own quests" % slot)
		_assert((loaded.get("personal_storage") as Array).size() == 1, "Character slot %d keeps own Personal Storage" % slot)
		_assert(inv.get_capacity(loaded) == 24 + slot * 4, "Character slot %d preserves expanded inventory capacity" % slot)
		_assert(inv.get_material_count(loaded, "iron_ingot") == 5 + slot, "Character slot %d preserves materials_inventory" % slot)

	# Auto-save & Manual-save checks + EventBus.save_completed
	var save_signals: Array[Dictionary] = []
	var sig_cb: Callable = func(c_slot: int, is_auto: bool, success: bool) -> void:
		save_signals.append({"slot": c_slot, "is_auto": is_auto, "success": success})
	_event_bus.connect("save_completed", sig_cb)

	var p0: RefCounted = sm.load_character(0)
	_assert(not SaveManager.manual_save([p0], Terms.ZoneId.SUNLIT_MEADOW, false, temp_dir), "Manual save blocked in unsafe wild area")
	_assert(SaveManager.manual_save([p0], Terms.ZoneId.SUNLIT_MEADOW, true, temp_dir), "Manual save allowed at Fast Travel camp")
	_assert(SaveManager.manual_save([p0], Terms.ZoneId.MAIN_ZONE, false, temp_dir), "Manual save allowed in Main Zone")
	_assert(SaveManager.auto_save([p0], temp_dir), "Auto-save succeeds anywhere")
	_event_bus.disconnect("save_completed", sig_cb)
	_assert(save_signals.size() == 4, "EventBus.save_completed emitted for each save call")

	# Clean up temp save files
	for slot: int in range(SaveManager.MAX_CHARACTER_SLOTS):
		sm.delete_character(slot)
	var acc_path: String = SaveManager.get_account_file_path(temp_dir)
	if FileAccess.file_exists(acc_path):
		DirAccess.remove_absolute(acc_path)
	DirAccess.remove_absolute(temp_dir)


func _test_inventory_shop_ui_headless() -> void:
	var ui: InventoryShopUI = InventoryShopUI.new()
	root.add_child(ui)
	await process_frame

	var inv: InventoryManager = InventoryManager.new()
	var prof: RefCounted = _new_profile()
	prof.set("display_name", "Pip")
	prof.set("gold", 250)
	inv.add_item(prof, GearItem.create_weapon_gear("ember_blade", int(Terms.GearRarity.EPIC)))
	inv.add_item(prof, GearItem.create_cosmetic("crimson_scarf"))
	inv.add_material(prof, "iron_ingot", 6)

	# Inventory mode has ONLY 3 tabs: Equipment (0), Bag (1), Materials (2) — no Merchant/Bank tabs!
	ui.open_inventory(prof, InventoryShopUI.TabIndex.EQUIPMENT, Terms.ZoneId.MAIN_ZONE)
	_assert(ui.is_open() and ui.get_screen_mode() == InventoryShopUI.ScreenMode.INVENTORY, "InventoryShopUI opens in INVENTORY mode")
	_assert(ui.get_visible_tab_count() == 3, "Inventory screen has strictly 3 tabs (Equipment, Bag, Materials)")
	await process_frame

	for tab_idx: int in range(3):
		ui.select_tab(tab_idx)
		_assert(ui.get_current_tab() == tab_idx, "Inventory switches to tab %d" % tab_idx)
		await process_frame

	# Dedicated Merchant trade mode (opened only via merchant NPC)
	ui.open_merchant(prof, "caravan_merchant", Terms.ZoneId.SUNLIT_MEADOW)
	_assert(ui.get_screen_mode() == InventoryShopUI.ScreenMode.MERCHANT and ui.get_visible_tab_count() == 0, "Merchant trade opens as dedicated screen without Inventory/Bank tabs")
	await process_frame

	# Dedicated Bank mode (opened only at Main Zone Bank; Guests blocked)
	ui.open_bank(prof, Terms.ZoneId.MAIN_ZONE)
	_assert(ui.get_screen_mode() == InventoryShopUI.ScreenMode.BANK and ui.get_visible_tab_count() == 0, "Bank opens as dedicated screen without Inventory/Merchant tabs")
	await process_frame

	var guest_prof: RefCounted = _new_profile()
	guest_prof.set("is_guest", true)
	guest_prof.set("guest_slot", 0)
	var guest_gear: GearItem = GearItem.create_weapon_gear("oak_sword", int(Terms.GearRarity.COMMON))
	inv.add_item(guest_prof, guest_gear)
	_assert(not inv.can_use_bank(guest_prof, Terms.ZoneId.MAIN_ZONE), "Guest characters cannot use the shared Bank")
	_assert(not inv.deposit_to_bank(guest_prof, guest_gear.uid, Terms.ZoneId.MAIN_ZONE), "Guest deposit to Bank rejected")
	ui.open_bank(guest_prof, Terms.ZoneId.MAIN_ZONE)
	await process_frame

	ui.close_ui()
	_assert(not ui.is_open(), "InventoryShopUI closes cleanly")
	ui.queue_free()
	await process_frame
