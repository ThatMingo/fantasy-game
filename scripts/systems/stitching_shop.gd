class_name StitchingShop
extends RefCounted
## Main Zone Stitching Shop: permanently catalogs equipment appearances into
## CoopSession.stitching_catalog (shared across all characters) by consuming
## Gold and destroying the source physical item, and applies cataloged
## appearances to compatible gear for Gold without altering stats.

signal appearance_cataloged(player_id: int, appearance_id: String, entry: Dictionary)
signal appearance_applied(player_id: int, target_item_uid: String, appearance_id: String)

const BASE_CATALOG_COST: int = 15
const BASE_APPLY_COST: int = 12

var _inv_mgr: InventoryManager = InventoryManager.new()


func _init(inv_mgr: InventoryManager = null) -> void:
	if inv_mgr != null:
		_inv_mgr = inv_mgr


static func _autoload(node_name: String) -> Node:
	return InventoryManager._autoload(node_name)


static func get_catalog_cost(item: GearItem) -> int:
	if item == null:
		return BASE_CATALOG_COST
	return BASE_CATALOG_COST + int(item.rarity) * 8


static func get_apply_cost(item: GearItem) -> int:
	if item == null:
		return BASE_APPLY_COST
	return BASE_APPLY_COST + int(item.rarity) * 5


func get_catalog_entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return list
	var catalog: Dictionary = coop.get("stitching_catalog") as Dictionary
	for key: Variant in catalog.keys():
		var val: Variant = catalog[key]
		if val is Dictionary:
			list.append((val as Dictionary).duplicate(true))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("display_name", "")) < str(b.get("display_name", ""))
	)
	return list


func has_appearance(appearance_id: String) -> bool:
	var coop: Node = _autoload("CoopSession")
	if coop == null or appearance_id.is_empty():
		return false
	return bool(coop.call("has_stitching_appearance", appearance_id))


func catalog_appearance(
	profile: RefCounted,
	item_uid: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or item_uid.is_empty():
		return {"success": false, "reason": "invalid_request"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}

	var item: GearItem = _inv_mgr.find_item(profile, item_uid)
	if item == null:
		return {"success": false, "reason": "item_not_in_inventory"}

	var cost: int = get_catalog_cost(item)
	var gold: int = int(profile.get("gold"))
	if gold < cost:
		return {"success": false, "reason": "insufficient_gold", "cost": cost}

	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return {"success": false, "reason": "no_session"}

	var app_id: String = item.original_appearance_id if not item.original_appearance_id.is_empty() else item.appearance_id
	if app_id.is_empty():
		app_id = item.template_id if not item.template_id.is_empty() else item.uid

	# Destroy the physical item and deduct Gold to permanently unlock in shared catalog
	var removed: GearItem = _inv_mgr.remove_item(profile, item_uid)
	if removed == null:
		return {"success": false, "reason": "item_not_in_inventory"}

	profile.set("gold", gold - cost)
	var entry: Dictionary = {
		"appearance_id": app_id,
		"id": app_id,
		"slot": int(removed.slot),
		"weapon_category": int(removed.weapon_category),
		"display_name": removed.display_name,
		"template_id": removed.template_id,
		"rarity": int(removed.rarity),
		"is_cosmetic_only": removed.is_cosmetic_only,
	}
	coop.call("unlock_stitching_appearance", app_id, entry)
	var pid: int = int(profile.get("player_id"))
	appearance_cataloged.emit(pid, app_id, entry.duplicate(true))
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("sfx_requested", "ui_confirm", Vector3.ZERO)

	return {
		"success": true,
		"reason": "cataloged",
		"appearance_id": app_id,
		"entry": entry,
		"gold_spent": cost,
		"destroyed_item_uid": item_uid,
	}


func apply_appearance(
	profile: RefCounted,
	target_item_uid: String,
	appearance_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null or target_item_uid.is_empty() or appearance_id.is_empty():
		return {"success": false, "reason": "invalid_request"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}

	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return {"success": false, "reason": "no_session"}
	var catalog: Dictionary = coop.get("stitching_catalog") as Dictionary
	if not catalog.has(appearance_id):
		return {"success": false, "reason": "appearance_not_unlocked"}

	var entry: Dictionary = catalog[appearance_id] as Dictionary
	var target_item: GearItem = _inv_mgr.find_item(profile, target_item_uid)
	var is_equipped: bool = false
	if target_item == null:
		var equipped: Dictionary = _inv_mgr.get_all_equipped_items(profile)
		for slot_key: Variant in equipped.keys():
			var eq: GearItem = equipped[slot_key] as GearItem
			if eq != null and eq.uid == target_item_uid:
				target_item = eq
				is_equipped = true
				break

	if target_item == null:
		return {"success": false, "reason": "item_not_found"}

	if int(entry.get("slot", -1)) != int(target_item.slot):
		return {"success": false, "reason": "slot_mismatch"}

	if target_item.slot == Terms.EquipmentSlot.WEAPON:
		if int(entry.get("weapon_category", -1)) != int(target_item.weapon_category):
			return {"success": false, "reason": "weapon_category_mismatch"}

	var cost: int = get_apply_cost(target_item)
	var gold: int = int(profile.get("gold"))
	if gold < cost:
		return {"success": false, "reason": "insufficient_gold", "cost": cost}

	profile.set("gold", gold - cost)
	# Apply appearance WITHOUT altering base_stats, rarity, upgrade_level, or passives
	target_item.appearance_id = appearance_id

	if is_equipped:
		(profile.get("equipped_gear") as Dictionary)[InventoryManager.slot_to_key(target_item.slot)] = target_item.to_dict()
		_inv_mgr.equipment_changed.emit(int(profile.get("player_id")), int(target_item.slot), target_item.to_dict())
	else:
		_inv_mgr.replace_inventory_item(profile, target_item)

	appearance_applied.emit(int(profile.get("player_id")), target_item.uid, appearance_id)
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("sfx_requested", "ui_confirm", Vector3.ZERO)

	return {
		"success": true,
		"reason": "applied",
		"appearance_id": appearance_id,
		"gold_spent": cost,
		"item": target_item,
		"is_equipped": is_equipped,
	}
