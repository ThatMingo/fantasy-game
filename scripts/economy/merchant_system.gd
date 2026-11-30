class_name MerchantSystem
extends RefCounted
## Merchant stock, buying/selling gear, crafting ingredients & Reroll Tokens,
## guaranteed gear upgrading (never fails!), and location-aware Healing Potion refills.

const POTION_PRICE_MAIN_ZONE: int = 8
const POTION_PRICE_FAST_TRAVEL: int = 10
const POTION_PRICE_WILD: int = 22

const REROLL_TOKEN_PRICE: int = 45

const MATERIAL_PRICES: Dictionary = {
	"iron_ingot": 10,
	"oak_timber": 8,
	"briar_fiber": 9,
	"meadow_herb": 6,
	"ember_shard": 24,
	"moon_thread": 22,
	"star_ore": 65,
}

var _stock_cache: Dictionary = {}


func _init() -> void:
	_build_default_stocks()


func _build_default_stocks() -> void:
	_stock_cache.clear()
	_stock_cache["main_zone_merchant"] = _make_merchant_stock(
		"Main Zone Quartermaster",
		"main_zone",
		[
			{"template_id": "oak_sword", "rarity": Terms.GearRarity.COMMON, "price": 24},
			{"template_id": "meadow_hood", "rarity": Terms.GearRarity.UNCOMMON, "price": 42},
			{"template_id": "traveler_tunic", "rarity": Terms.GearRarity.UNCOMMON, "price": 48},
			{"template_id": "sunlit_amulet", "rarity": Terms.GearRarity.RARE, "price": 92},
			{"template_id": "crimson_scarf", "rarity": Terms.GearRarity.UNCOMMON, "price": 30},
		],
		["iron_ingot", "oak_timber", "briar_fiber", "meadow_herb"],
		2
	)
	_stock_cache["blacksmith"] = _make_merchant_stock(
		"Royal Blacksmith",
		"main_zone",
		[
			{"template_id": "ember_blade", "rarity": Terms.GearRarity.UNCOMMON, "price": 52},
			{"template_id": "iron_greatsword", "rarity": Terms.GearRarity.UNCOMMON, "price": 56},
			{"template_id": "frostbite_greatsword", "rarity": Terms.GearRarity.RARE, "price": 115},
			{"template_id": "ironbound_helm", "rarity": Terms.GearRarity.RARE, "price": 86},
			{"template_id": "hearth_gauntlets", "rarity": Terms.GearRarity.UNCOMMON, "price": 46},
		],
		["iron_ingot", "ember_shard", "oak_timber"],
		0
	)
	_stock_cache["caravan_merchant"] = _make_merchant_stock(
		"Caravan Camp Trader",
		"fast_travel",
		[
			{"template_id": "hunters_bow", "rarity": Terms.GearRarity.UNCOMMON, "price": 46},
			{"template_id": "swift_boots", "rarity": Terms.GearRarity.UNCOMMON, "price": 44},
			{"template_id": "briar_signet", "rarity": Terms.GearRarity.RARE, "price": 88},
			{"template_id": "explorer_backpack", "rarity": Terms.GearRarity.UNCOMMON, "price": 32},
		],
		["briar_fiber", "meadow_herb", "oak_timber", "moon_thread"],
		1
	)
	_stock_cache["wild_merchant"] = _make_merchant_stock(
		"Wandering Wild Peddler",
		"wild",
		[
			{"template_id": "venom_dagger", "rarity": Terms.GearRarity.RARE, "price": 110},
			{"template_id": "thunder_grimoire", "rarity": Terms.GearRarity.RARE, "price": 124},
			{"template_id": "ember_pendant", "rarity": Terms.GearRarity.EPIC, "price": 195},
		],
		["meadow_herb", "ember_shard", "moon_thread"],
		1
	)


func _make_merchant_stock(
	title: String,
	location_type: String,
	gear_specs: Array[Dictionary],
	mat_ids: Array[String],
	reroll_token_count: int
) -> Dictionary:
	var gear_entries: Array[Dictionary] = []
	for spec: Dictionary in gear_specs:
		var tmpl_id: String = str(spec.get("template_id", "oak_sword"))
		var rar: Terms.GearRarity = int(spec.get("rarity", int(Terms.GearRarity.COMMON))) as Terms.GearRarity
		var item: GearItem = GearItem.create_from_template(tmpl_id, int(rar))
		gear_entries.append({
			"item": item.to_dict(),
			"price": int(spec.get("price", maxi(15, item.gold_value))),
		})
	var mat_entries: Array[Dictionary] = []
	for m_id: String in mat_ids:
		var base_price: int = int(MATERIAL_PRICES.get(m_id, 10))
		var price: int = int(round(float(base_price) * (1.35 if location_type == "wild" else 1.0)))
		mat_entries.append({
			"material_id": m_id,
			"display_name": m_id.replace("_", " ").capitalize(),
			"price": price,
		})
	return {
		"title": title,
		"location_type": location_type,
		"gear": gear_entries,
		"materials": mat_entries,
		"reroll_tokens": reroll_token_count,
		"reroll_token_price": REROLL_TOKEN_PRICE if location_type != "wild" else REROLL_TOKEN_PRICE + 20,
		"potion_price_per_charge": get_potion_refill_price_per_charge(location_type),
	}


func get_merchant_stock(merchant_type: String) -> Dictionary:
	if not _stock_cache.has(merchant_type):
		return (_stock_cache.get("main_zone_merchant", {}) as Dictionary).duplicate(true)
	return (_stock_cache[merchant_type] as Dictionary).duplicate(true)


static func get_potion_refill_price_per_charge(location_type: String) -> int:
	match location_type:
		"main_zone":
			return POTION_PRICE_MAIN_ZONE
		"fast_travel", "camp", "village":
			return POTION_PRICE_FAST_TRAVEL
		"wild", "unsafe":
			return POTION_PRICE_WILD
	return POTION_PRICE_WILD


static func get_potion_price_for_zone(zone_id: Terms.ZoneId, at_fast_travel_point: bool = false) -> int:
	if zone_id == Terms.ZoneId.MAIN_ZONE:
		return POTION_PRICE_MAIN_ZONE
	if at_fast_travel_point:
		return POTION_PRICE_FAST_TRAVEL
	return POTION_PRICE_WILD


func refill_potions(
	profile: RefCounted,
	location_type: String = "main_zone",
	desired_charges: int = -1
) -> Dictionary:
	if profile == null:
		return {"success": false, "reason": "no_profile", "charges_added": 0, "gold_spent": 0}
	var cur_charges: int = int(profile.get("potion_charges"))
	var max_charges: int = int(profile.get("max_potion_charges"))
	var gold: int = int(profile.get("gold"))
	var missing: int = maxi(0, max_charges - cur_charges)
	if missing == 0:
		return {
			"success": true,
			"reason": "already_full",
			"charges_added": 0,
			"gold_spent": 0,
			"price_per_charge": get_potion_refill_price_per_charge(location_type),
			"potion_charges": cur_charges,
		}
	var price: int = get_potion_refill_price_per_charge(location_type)
	var target: int = missing if desired_charges < 0 else mini(missing, desired_charges)
	var affordable: int = mini(target, int(floor(float(gold) / float(maxi(1, price)))))
	if affordable <= 0:
		return {
			"success": false,
			"reason": "insufficient_gold",
			"charges_added": 0,
			"gold_spent": 0,
			"price_per_charge": price,
			"potion_charges": cur_charges,
		}
	var total_cost: int = affordable * price
	profile.set("gold", gold - total_cost)
	var new_charges: int = mini(max_charges, cur_charges + affordable)
	profile.set("potion_charges", new_charges)
	return {
		"success": true,
		"reason": "refilled",
		"charges_added": affordable,
		"gold_spent": total_cost,
		"price_per_charge": price,
		"potion_charges": new_charges,
	}


func buy_gear(
	profile: RefCounted,
	merchant_type: String,
	stock_index: int,
	inv_mgr: InventoryManager = null
) -> Dictionary:
	if profile == null or not _stock_cache.has(merchant_type):
		return {"success": false, "reason": "invalid_merchant"}
	var mgr: InventoryManager = inv_mgr if inv_mgr != null else InventoryManager.new()
	var stock: Dictionary = _stock_cache[merchant_type] as Dictionary
	var gear_list: Array = stock.get("gear", []) as Array
	if stock_index < 0 or stock_index >= gear_list.size():
		return {"success": false, "reason": "invalid_index"}
	var entry: Dictionary = gear_list[stock_index] as Dictionary
	var price: int = int(entry.get("price", 0))
	var gold: int = int(profile.get("gold"))
	if gold < price:
		return {"success": false, "reason": "insufficient_gold"}
	if not mgr.has_inventory_space(profile, 1):
		return {"success": false, "reason": "inventory_full"}

	var bought_item: GearItem = GearItem.from_dict(entry["item"] as Dictionary)
	bought_item.uid = GearItem._next_uid()
	if not mgr.add_item(profile, bought_item):
		return {"success": false, "reason": "inventory_full"}
	profile.set("gold", gold - price)
	return {
		"success": true,
		"item": bought_item,
		"gold_spent": price,
	}


func buy_material(
	profile: RefCounted,
	merchant_type: String,
	material_id: String,
	count: int = 1,
	inv_mgr: InventoryManager = null
) -> Dictionary:
	if profile == null or count <= 0:
		return {"success": false, "reason": "invalid_request"}
	var mgr: InventoryManager = inv_mgr if inv_mgr != null else InventoryManager.new()
	var stock: Dictionary = get_merchant_stock(merchant_type)
	var unit_price: int = -1
	for entry_val: Variant in stock.get("materials", []):
		if entry_val is Dictionary and str((entry_val as Dictionary).get("material_id", "")) == material_id:
			unit_price = int((entry_val as Dictionary).get("price", 10))
			break
	if unit_price < 0:
		return {"success": false, "reason": "not_in_stock"}
	var total_cost: int = unit_price * count
	var gold: int = int(profile.get("gold"))
	if gold < total_cost:
		return {"success": false, "reason": "insufficient_gold"}
	profile.set("gold", gold - total_cost)
	mgr.add_material(profile, material_id, count)
	return {
		"success": true,
		"material_id": material_id,
		"count": count,
		"gold_spent": total_cost,
	}


func buy_reroll_token(
	profile: RefCounted,
	merchant_type: String,
	count: int = 1
) -> Dictionary:
	if profile == null or count <= 0 or not _stock_cache.has(merchant_type):
		return {"success": false, "reason": "invalid_request"}
	var stock: Dictionary = _stock_cache[merchant_type] as Dictionary
	var available: int = int(stock.get("reroll_tokens", 0))
	if available < count:
		return {"success": false, "reason": "out_of_stock"}
	var unit_price: int = int(stock.get("reroll_token_price", REROLL_TOKEN_PRICE))
	var total_cost: int = unit_price * count
	var gold: int = int(profile.get("gold"))
	if gold < total_cost:
		return {"success": false, "reason": "insufficient_gold"}
	profile.set("gold", gold - total_cost)
	var new_tokens: int = int(profile.get("reroll_tokens")) + count
	profile.set("reroll_tokens", new_tokens)
	stock["reroll_tokens"] = available - count
	return {
		"success": true,
		"tokens_bought": count,
		"gold_spent": total_cost,
		"reroll_tokens": new_tokens,
	}


func get_sell_price(item: GearItem) -> int:
	if item == null:
		return 0
	return maxi(1, int(round(float(item.gold_value) * 0.55)))


func sell_gear(
	profile: RefCounted,
	item_uid: String,
	inv_mgr: InventoryManager = null
) -> int:
	if profile == null or item_uid.is_empty():
		return 0
	var mgr: InventoryManager = inv_mgr if inv_mgr != null else InventoryManager.new()
	var item: GearItem = mgr.remove_item(profile, item_uid)
	if item == null:
		return 0
	var sell_gold: int = get_sell_price(item)
	profile.set("gold", int(profile.get("gold")) + sell_gold)
	return sell_gold


func upgrade_gear(
	profile: RefCounted,
	item_uid: String,
	inv_mgr: InventoryManager = null,
	_merchant_type: String = "blacksmith"
) -> Dictionary:
	## Upgrades gear in inventory or equipped slots. NEVER fails when requirements are met!
	if profile == null or item_uid.is_empty():
		return {"success": false, "reason": "invalid_request"}
	var mgr: InventoryManager = inv_mgr if inv_mgr != null else InventoryManager.new()

	var is_equipped: bool = false
	var target_item: GearItem = mgr.find_item(profile, item_uid)
	if target_item == null:
		var equipped: Dictionary = mgr.get_all_equipped_items(profile)
		for slot_key: Variant in equipped.keys():
			var eq: GearItem = equipped[slot_key] as GearItem
			if eq != null and eq.uid == item_uid:
				target_item = eq
				is_equipped = true
				break

	if target_item == null:
		return {"success": false, "reason": "item_not_found"}
	if not target_item.can_upgrade():
		return {
			"success": false,
			"reason": "max_upgrade_reached",
			"new_level": target_item.upgrade_level,
			"max_level": target_item.max_upgrade_level,
		}

	var cost: Dictionary = target_item.get_upgrade_cost()
	var gold_cost: int = int(cost.get("gold", 0))
	var mat_cost: Dictionary = cost.get("materials", {}) as Dictionary
	var gold: int = int(profile.get("gold"))
	if gold < gold_cost:
		return {"success": false, "reason": "insufficient_gold"}
	if not mgr.has_materials(profile, mat_cost):
		return {"success": false, "reason": "insufficient_materials"}

	profile.set("gold", gold - gold_cost)
	mgr.consume_materials(profile, mat_cost)
	var upgraded: bool = target_item.upgrade()
	if not upgraded:
		return {"success": false, "reason": "upgrade_blocked"}

	if is_equipped:
		(profile.get("equipped_gear") as Dictionary)[InventoryManager.slot_to_key(target_item.slot)] = target_item.to_dict()
	else:
		mgr.replace_inventory_item(profile, target_item)

	return {
		"success": true,
		"reason": "upgraded",
		"new_level": target_item.upgrade_level,
		"max_level": target_item.max_upgrade_level,
		"gold_spent": gold_cost,
		"materials_spent": mat_cost,
		"item": target_item,
	}
