class_name InventoryManager
extends RefCounted
## Manages Regular Inventory (limited & expandable capacity), unlimited
## Materials Inventory, equipment slots & stat/passive aggregation, Scrapping,
## Drop Item multiplayer exchange, and the Main Zone 10-slot Shared Bank.

signal equipment_changed(player_id: int, slot: int, item_dict: Dictionary)
signal weapon_switched(player_id: int, weapon_id: String)

const DEFAULT_INVENTORY_CAPACITY: int = 24
const MAX_BANK_SLOTS: int = 10
const META_CAPACITY_KEY: String = "inventory_capacity"

static var _drop_seq: int = 0


static func _autoload(node_name: String) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null(node_name)
	return null


static func slot_to_key(slot: Terms.EquipmentSlot) -> String:
	match slot:
		Terms.EquipmentSlot.WEAPON:
			return "weapon"
		Terms.EquipmentSlot.HEAD:
			return "head"
		Terms.EquipmentSlot.CHEST:
			return "chest"
		Terms.EquipmentSlot.HANDS:
			return "hands"
		Terms.EquipmentSlot.FEET:
			return "feet"
		Terms.EquipmentSlot.AMULET:
			return "amulet"
		Terms.EquipmentSlot.RING:
			return "ring"
		Terms.EquipmentSlot.ACCESSORY:
			return "accessory"
	return "weapon"


func get_capacity(profile: RefCounted) -> int:
	if profile == null:
		return DEFAULT_INVENTORY_CAPACITY
	if profile.has_meta(META_CAPACITY_KEY):
		return maxi(1, int(profile.get_meta(META_CAPACITY_KEY)))
	return DEFAULT_INVENTORY_CAPACITY


func set_capacity(profile: RefCounted, new_capacity: int) -> int:
	if profile == null:
		return DEFAULT_INVENTORY_CAPACITY
	var clamped: int = maxi(1, new_capacity)
	profile.set_meta(META_CAPACITY_KEY, clamped)
	return clamped


func expand_capacity(profile: RefCounted, delta: int) -> int:
	if profile == null:
		return DEFAULT_INVENTORY_CAPACITY
	var current: int = get_capacity(profile)
	var updated: int = current + maxi(0, delta)
	profile.set_meta(META_CAPACITY_KEY, updated)
	return updated


func get_used_slots(profile: RefCounted) -> int:
	if profile == null:
		return 0
	return (profile.get("inventory") as Array).size()


func has_inventory_space(profile: RefCounted, count: int = 1) -> bool:
	if profile == null:
		return false
	return (profile.get("inventory") as Array).size() + maxi(0, count) <= get_capacity(profile)


func add_item(profile: RefCounted, item: GearItem) -> bool:
	if profile == null or item == null:
		return false
	return add_item_dict(profile, item.to_dict())


func add_item_dict(profile: RefCounted, item_dict: Dictionary) -> bool:
	if profile == null or item_dict.is_empty():
		return false
	if not has_inventory_space(profile, 1):
		return false
	var copy: Dictionary = item_dict.duplicate(true)
	if str(copy.get("uid", "")).is_empty():
		var normalized: GearItem = GearItem.from_dict(copy)
		copy = normalized.to_dict()
	(profile.get("inventory") as Array).append(copy)
	return true


func get_inventory_items(profile: RefCounted) -> Array[GearItem]:
	var list: Array[GearItem] = []
	if profile == null:
		return list
	for entry: Variant in profile.get("inventory") as Array:
		if entry is Dictionary:
			list.append(GearItem.from_dict(entry as Dictionary))
	return list


func find_item_index(profile: RefCounted, item_uid: String) -> int:
	if profile == null or item_uid.is_empty():
		return -1
	var inv: Array = profile.get("inventory") as Array
	for i: int in range(inv.size()):
		var entry: Variant = inv[i]
		if entry is Dictionary and str((entry as Dictionary).get("uid", "")) == item_uid:
			return i
	return -1


func find_item(profile: RefCounted, item_uid: String) -> GearItem:
	var idx: int = find_item_index(profile, item_uid)
	if idx < 0:
		return null
	var inv: Array = profile.get("inventory") as Array
	return GearItem.from_dict(inv[idx] as Dictionary)


func remove_item(profile: RefCounted, item_uid: String) -> GearItem:
	var idx: int = find_item_index(profile, item_uid)
	if idx < 0:
		return null
	var inv: Array = profile.get("inventory") as Array
	var removed: Dictionary = (inv[idx] as Dictionary).duplicate(true)
	inv.remove_at(idx)
	return GearItem.from_dict(removed)


func replace_inventory_item(profile: RefCounted, item: GearItem) -> bool:
	if profile == null or item == null:
		return false
	var idx: int = find_item_index(profile, item.uid)
	if idx < 0:
		return false
	var inv: Array = profile.get("inventory") as Array
	inv[idx] = item.to_dict()
	return true


# ---------------------------------------------------------------------------
# Materials Inventory (Unlimited capacity)
# ---------------------------------------------------------------------------

func add_material(profile: RefCounted, material_id: String, count: int = 1) -> int:
	if profile == null or material_id.is_empty() or count <= 0:
		return 0
	var mats: Dictionary = profile.get("materials_inventory") as Dictionary
	var prev: int = int(mats.get(material_id, 0))
	var updated: int = prev + count
	mats[material_id] = updated
	return updated


func remove_material(profile: RefCounted, material_id: String, count: int = 1) -> bool:
	if profile == null or material_id.is_empty() or count <= 0:
		return false
	var mats: Dictionary = profile.get("materials_inventory") as Dictionary
	var prev: int = int(mats.get(material_id, 0))
	if prev < count:
		return false
	var remaining: int = prev - count
	if remaining <= 0:
		mats.erase(material_id)
	else:
		mats[material_id] = remaining
	return true


func get_material_count(profile: RefCounted, material_id: String) -> int:
	if profile == null or material_id.is_empty():
		return 0
	var mats: Dictionary = profile.get("materials_inventory") as Dictionary
	return int(mats.get(material_id, 0))


func has_materials(profile: RefCounted, required: Dictionary) -> bool:
	if profile == null:
		return false
	for k: Variant in required.keys():
		var mat_id: String = str(k)
		var needed: int = int(required[k])
		if get_material_count(profile, mat_id) < needed:
			return false
	return true


func consume_materials(profile: RefCounted, required: Dictionary) -> bool:
	if not has_materials(profile, required):
		return false
	for k: Variant in required.keys():
		var mat_id: String = str(k)
		var needed: int = int(required[k])
		if needed > 0:
			remove_material(profile, mat_id, needed)
	return true


# ---------------------------------------------------------------------------
# Equipment Slots & Stat / Passive Aggregation
# ---------------------------------------------------------------------------

func _find_equipped_dict(profile: RefCounted, slot: Terms.EquipmentSlot) -> Dictionary:
	if profile == null:
		return {}
	var eq: Dictionary = profile.get("equipped_gear") as Dictionary
	var str_key: String = slot_to_key(slot)
	if eq.has(str_key) and eq[str_key] is Dictionary:
		return eq[str_key] as Dictionary
	var int_str_key: String = str(int(slot))
	if eq.has(int_str_key) and eq[int_str_key] is Dictionary:
		return eq[int_str_key] as Dictionary
	if eq.has(int(slot)) and eq[int(slot)] is Dictionary:
		return eq[int(slot)] as Dictionary
	return {}


func _erase_equipped_slot_keys(profile: RefCounted, slot: Terms.EquipmentSlot) -> void:
	if profile == null:
		return
	var eq: Dictionary = profile.get("equipped_gear") as Dictionary
	eq.erase(slot_to_key(slot))
	eq.erase(str(int(slot)))
	eq.erase(int(slot))


func get_equipped_item(profile: RefCounted, slot: Terms.EquipmentSlot) -> GearItem:
	var raw: Dictionary = _find_equipped_dict(profile, slot)
	if raw.is_empty():
		return null
	return GearItem.from_dict(raw)


func get_all_equipped_items(profile: RefCounted) -> Dictionary:
	var result: Dictionary = {}
	if profile == null:
		return result
	for slot_val: int in range(int(Terms.EquipmentSlot.WEAPON), int(Terms.EquipmentSlot.ACCESSORY) + 1):
		var slot_enum: Terms.EquipmentSlot = slot_val as Terms.EquipmentSlot
		var item: GearItem = get_equipped_item(profile, slot_enum)
		if item != null:
			result[slot_enum] = item
	return result


func equip_item(profile: RefCounted, item_uid: String) -> bool:
	if profile == null or item_uid.is_empty():
		return false
	var idx: int = find_item_index(profile, item_uid)
	if idx < 0:
		return false
	var inv: Array = profile.get("inventory") as Array
	var new_item: GearItem = GearItem.from_dict(inv[idx] as Dictionary)
	var prev_item: GearItem = get_equipped_item(profile, new_item.slot)

	# Remove new item from inventory first so swap always succeeds even at full bag
	inv.remove_at(idx)
	if prev_item != null:
		inv.append(prev_item.to_dict())

	# Newly equipped gear always displays its own appearance (no carry-over from prev_item)
	_erase_equipped_slot_keys(profile, new_item.slot)
	var eq: Dictionary = profile.get("equipped_gear") as Dictionary
	eq[slot_to_key(new_item.slot)] = new_item.to_dict()

	if new_item.slot == Terms.EquipmentSlot.WEAPON:
		var w_id: String = new_item.weapon_id if not new_item.weapon_id.is_empty() else new_item.template_id
		if not w_id.is_empty():
			profile.set("weapon_id", w_id)
			var carried: Array = profile.get("carried_weapons") as Array
			if not (w_id in carried):
				carried.append(w_id)
			_sync_live_player_weapon(profile, w_id)
			weapon_switched.emit(int(profile.get("player_id")), w_id)
	equipment_changed.emit(int(profile.get("player_id")), int(new_item.slot), new_item.to_dict())
	return true


func unequip_slot(profile: RefCounted, slot: Terms.EquipmentSlot) -> bool:
	if profile == null:
		return false
	var current_item: GearItem = get_equipped_item(profile, slot)
	if current_item == null:
		return false
	if not has_inventory_space(profile, 1):
		return false
	_erase_equipped_slot_keys(profile, slot)
	(profile.get("inventory") as Array).append(current_item.to_dict())
	if slot == Terms.EquipmentSlot.WEAPON:
		var carried: Array = profile.get("carried_weapons") as Array
		var fallback_weapon: String = ""
		for w_val: Variant in carried:
			var w_id: String = str(w_val)
			if w_id != current_item.weapon_id:
				fallback_weapon = w_id
				break
		if not fallback_weapon.is_empty():
			profile.set("weapon_id", fallback_weapon)
			_sync_live_player_weapon(profile, fallback_weapon)
			weapon_switched.emit(int(profile.get("player_id")), fallback_weapon)
	equipment_changed.emit(int(profile.get("player_id")), int(slot), {})
	return true


func compute_gear_stat_bonuses(profile: RefCounted) -> Dictionary:
	var totals: Dictionary = {}
	if profile == null:
		return totals
	var equipped: Dictionary = get_all_equipped_items(profile)
	for slot_key: Variant in equipped.keys():
		var item: GearItem = equipped[slot_key] as GearItem
		if item == null or item.is_cosmetic_only:
			continue
		var stats: Dictionary = item.get_effective_stats()
		for k: Variant in stats.keys():
			var stat_name: String = str(k)
			totals[stat_name] = float(totals.get(stat_name, 0.0)) + float(stats[k])
		# Also include stat bonuses granted by Equipment Passive Effects (separate from Passive Abilities!)
		if not item.equipment_passive.is_empty():
			var passive_stats: Dictionary = item.equipment_passive.get("stat_bonuses", {}) as Dictionary
			for pk: Variant in passive_stats.keys():
				var pstat_name: String = str(pk)
				totals[pstat_name] = float(totals.get(pstat_name, 0.0)) + float(passive_stats[pk])
	return totals


func get_active_equipment_passives(profile: RefCounted) -> Array[Dictionary]:
	## Returns active Equipment Passive Effects from equipped gear.
	## Completely separate from profile.passive_ability_ids (3 Passive Ability slots).
	var passives: Array[Dictionary] = []
	if profile == null:
		return passives
	var equipped: Dictionary = get_all_equipped_items(profile)
	for slot_key: Variant in equipped.keys():
		var item: GearItem = equipped[slot_key] as GearItem
		if item == null or item.is_cosmetic_only:
			continue
		if not item.equipment_passive.is_empty():
			var entry: Dictionary = item.equipment_passive.duplicate(true)
			entry["source_uid"] = item.uid
			entry["source_name"] = item.display_name
			entry["slot"] = int(item.slot)
			passives.append(entry)
	return passives


# ---------------------------------------------------------------------------
# Scrapping
# ---------------------------------------------------------------------------

func calculate_scrap_yield(item: GearItem) -> Dictionary:
	if item == null:
		return {}
	if item.is_cosmetic_only:
		return {"briar_fiber": 1, "moon_thread": 1}
	var rar_rank: int = int(item.rarity) + 1
	var level_bonus: int = item.upgrade_level
	var mats: Dictionary = {}
	match item.slot:
		Terms.EquipmentSlot.WEAPON:
			mats["iron_ingot"] = rar_rank + level_bonus
			if Terms.is_magic_weapon_category(item.weapon_category) or Terms.is_ranged_weapon_category(item.weapon_category):
				mats["oak_timber"] = maxi(1, int(ceil(float(rar_rank) * 0.8)))
		Terms.EquipmentSlot.HEAD, Terms.EquipmentSlot.CHEST, Terms.EquipmentSlot.HANDS, Terms.EquipmentSlot.FEET:
			mats["briar_fiber"] = rar_rank + level_bonus
			mats["iron_ingot"] = maxi(1, int(floor(float(rar_rank + level_bonus) * 0.5)))
		_:
			mats["moon_thread"] = rar_rank + level_bonus
	if int(item.rarity) >= int(Terms.GearRarity.RARE):
		mats["ember_shard"] = maxi(1, int(item.rarity) - 1 + int(floor(float(level_bonus) * 0.5)))
	if item.rarity == Terms.GearRarity.GODLIKE:
		mats["star_ore"] = 2 + int(floor(float(level_bonus) * 0.5))
	return mats


func scrap_item(profile: RefCounted, item_uid: String) -> Dictionary:
	if profile == null or item_uid.is_empty():
		return {}
	var item: GearItem = remove_item(profile, item_uid)
	if item == null:
		return {}
	var yielded: Dictionary = calculate_scrap_yield(item)
	for mat_key: Variant in yielded.keys():
		var mat_id: String = str(mat_key)
		var count: int = int(yielded[mat_key])
		add_material(profile, mat_id, count)
	return yielded


# ---------------------------------------------------------------------------
# Drop Item & Personal Loot Exchange (No Duplication)
# ---------------------------------------------------------------------------

func drop_item_from_inventory(
	profile: RefCounted,
	item_uid: String,
	world_pos: Vector3 = Vector3.ZERO
) -> Dictionary:
	if profile == null or item_uid.is_empty():
		return {}
	var item: GearItem = remove_item(profile, item_uid)
	if item == null:
		return {}
	_drop_seq += 1
	var p_id: int = int(profile.get("player_id"))
	var resolved_pos: Vector3 = _resolve_drop_position(profile, world_pos)
	var drop_id: String = "inv_drop_%d_%d" % [p_id, _drop_seq]
	var item_data: Dictionary = item.to_dict()
	var ws: Node = _autoload("WorldState")
	if ws != null:
		(ws.get("active_drops") as Dictionary)[drop_id] = {
			"drop_id": drop_id,
			"item_data": item_data.duplicate(true),
			"world_position": resolved_pos,
			"dropper_id": p_id,
		}
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("item_dropped", drop_id, item_data, resolved_pos, p_id)
	return {
		"drop_id": drop_id,
		"item_data": item_data,
		"world_position": resolved_pos,
		"dropper_id": p_id,
	}


func drop_material_from_inventory(
	profile: RefCounted,
	material_id: String,
	count: int = 1,
	world_pos: Vector3 = Vector3.ZERO
) -> Dictionary:
	if profile == null or not remove_material(profile, material_id, count):
		return {}
	_drop_seq += 1
	var p_id: int = int(profile.get("player_id"))
	var resolved_pos: Vector3 = _resolve_drop_position(profile, world_pos)
	var drop_id: String = "mat_drop_%d_%d" % [p_id, _drop_seq]
	var item_data: Dictionary = {
		"type": "material",
		"id": material_id,
		"name": material_id.replace("_", " ").capitalize(),
		"count": count,
	}
	var ws: Node = _autoload("WorldState")
	if ws != null:
		(ws.get("active_drops") as Dictionary)[drop_id] = {
			"drop_id": drop_id,
			"item_data": item_data.duplicate(true),
			"world_position": resolved_pos,
			"dropper_id": p_id,
		}
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("item_dropped", drop_id, item_data, resolved_pos, p_id)
	return {
		"drop_id": drop_id,
		"item_data": item_data,
		"world_position": resolved_pos,
		"dropper_id": p_id,
	}


func pickup_dropped_item(
	picker_profile: RefCounted,
	item_data: Dictionary,
	drop_id: String = ""
) -> bool:
	if picker_profile == null or item_data.is_empty():
		return false
	if not drop_id.is_empty():
		var ws_guard: Node = _autoload("WorldState")
		if ws_guard != null:
			var active_drops: Dictionary = ws_guard.get("active_drops") as Dictionary
			if not active_drops.has(drop_id):
				return false
	var item_type: String = str(item_data.get("type", "gear"))
	if item_type != "material" and item_type != "currency":
		if not has_inventory_space(picker_profile, 1):
			return false

	var p_id: int = int(picker_profile.get("player_id"))
	var coop: Node = _autoload("CoopSession")
	var eb: Node = _autoload("EventBus")
	var ok: bool = false
	if coop != null and coop.call("get_player", p_id) == picker_profile:
		ok = bool(coop.call("award_personal_loot", p_id, item_data))
	else:
		if item_type == "material":
			add_material(picker_profile, str(item_data.get("id", "herb")), int(item_data.get("count", 1)))
			ok = true
		else:
			ok = add_item_dict(picker_profile, item_data)
		if ok and eb != null:
			eb.emit_signal("loot_picked_up", p_id, item_data)

	if ok and not drop_id.is_empty():
		var ws: Node = _autoload("WorldState")
		if ws != null:
			(ws.get("active_drops") as Dictionary).erase(drop_id)
	return ok


# ---------------------------------------------------------------------------
# Shared Bank (Main Zone Only, 10 Shared Slots, Player characters only — NO Guests)
# ---------------------------------------------------------------------------

func can_use_bank(
	profile: RefCounted,
	current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> bool:
	if profile == null:
		return false
	if bool(profile.get("is_guest")):
		return false
	return current_zone == Terms.ZoneId.MAIN_ZONE


func deposit_to_bank(
	profile: RefCounted,
	item_uid: String,
	current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> bool:
	if profile == null or item_uid.is_empty():
		return false
	if not can_use_bank(profile, current_zone):
		return false
	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return false
	var bank: Array = coop.get("shared_bank") as Array
	if bank.size() >= MAX_BANK_SLOTS:
		return false
	var idx: int = find_item_index(profile, item_uid)
	if idx < 0:
		return false
	var inv: Array = profile.get("inventory") as Array
	var item_dict: Dictionary = (inv[idx] as Dictionary).duplicate(true)
	if not bool(coop.call("deposit_to_bank", item_dict)):
		return false
	inv.remove_at(idx)
	return true


func withdraw_from_bank(
	profile: RefCounted,
	bank_slot_index: int,
	current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> bool:
	if not can_use_bank(profile, current_zone):
		return false
	var coop: Node = _autoload("CoopSession")
	if coop == null:
		return false
	var bank: Array = coop.get("shared_bank") as Array
	if bank_slot_index < 0 or bank_slot_index >= bank.size():
		return false
	if not has_inventory_space(profile, 1):
		return false
	var item_dict: Dictionary = coop.call("withdraw_from_bank", bank_slot_index) as Dictionary
	if item_dict.is_empty():
		return false
	(profile.get("inventory") as Array).append(item_dict)
	return true


func switch_carried_weapon(profile: RefCounted, weapon_id: String) -> bool:
	if profile == null or weapon_id.is_empty():
		return false
	var carried: Array = profile.get("carried_weapons") as Array
	if not (weapon_id in carried):
		return false
	profile.set("weapon_id", weapon_id)
	_sync_live_player_weapon(profile, weapon_id)
	weapon_switched.emit(int(profile.get("player_id")), weapon_id)
	return true


func _sync_live_player_weapon(profile: RefCounted, weapon_id: String) -> void:
	if profile == null or weapon_id.is_empty():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var pid: int = int(profile.get("player_id"))
	for node: Node in tree.get_nodes_in_group("players"):
		if not is_instance_valid(node):
			continue
		var raw_pid: Variant = node.get("player_id")
		if raw_pid != null and int(raw_pid) == pid and node.has_method("set_weapon"):
			node.call("set_weapon", weapon_id)
			break


func _resolve_drop_position(profile: RefCounted, world_pos: Vector3) -> Vector3:
	if world_pos != Vector3.ZERO or profile == null:
		return world_pos
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return world_pos
	var pid: int = int(profile.get("player_id"))
	for node: Node in tree.get_nodes_in_group("players"):
		if node is Node3D and is_instance_valid(node):
			var raw_pid: Variant = node.get("player_id")
			if raw_pid != null and int(raw_pid) == pid:
				var p3d: Node3D = node as Node3D
				var facing: Vector3 = (p3d.call("get_facing_dir") as Vector3) if p3d.has_method("get_facing_dir") else Vector3.FORWARD
				return p3d.global_position + facing * 0.9
	return world_pos
