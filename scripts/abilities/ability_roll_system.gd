class_name AbilityRollSystem
extends RefCounted
## Manages the permanent Ability Library, Equipped Abilities (2 Active + 3 Passive),
## Zone loadout locking with one-time New-Ability Swap, Ability Rolls (3 options),
## Reroll Tokens, linear Ability Level progression, and Final Form unlocks.

const MAX_ACTIVE_SLOTS: int = 2
const MAX_PASSIVE_SLOTS: int = 3
const OPTIONS_PER_ROLL: int = 3

# Tracks one-time New-Ability Swap eligibility per player_id when discovering
# a new ability outside the Main Zone.
var _pending_zone_swaps: Dictionary = {}


static func get_full_ability_pool() -> Array[CombatTypes.AbilityDef]:
	return CombatTypes.get_all_abilities()


static func get_ability_power_multiplier(profile: RefCounted, ability_id: String) -> float:
	var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if def == null:
		return 1.0
	var level: int = 1
	if profile != null:
		level = clampi(int(profile.call("get_ability_level", ability_id)), 1, def.max_level)
	return 1.0 + float(level - 1) * def.level_scaling_per_rank


static func is_final_form(profile: RefCounted, ability_id: String) -> bool:
	var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if def == null or profile == null:
		return false
	var lib: Array = profile.get("ability_library") as Array
	if not (ability_id in lib):
		return false
	return int(profile.call("get_ability_level", ability_id)) >= def.max_level


static func sync_library_with_equipped(profile: RefCounted) -> void:
	if profile == null:
		return
	for ab_id: Variant in (profile.get("active_ability_ids") as Array):
		_ensure_library_entry(profile, str(ab_id))
	for ab_id: Variant in (profile.get("passive_ability_ids") as Array):
		_ensure_library_entry(profile, str(ab_id))


static func _ensure_library_entry(profile: RefCounted, ability_id: String) -> void:
	if profile == null or ability_id.is_empty():
		return
	var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if def == null:
		return
	var lib: Array[String] = profile.get("ability_library") as Array[String]
	if not (ability_id in lib):
		lib.append(ability_id)
	var levels: Dictionary = profile.get("ability_levels") as Dictionary
	if not levels.has(ability_id):
		levels[ability_id] = 1
	else:
		levels[ability_id] = clampi(int(levels[ability_id]), 1, def.max_level)


func can_change_loadout(profile: RefCounted) -> bool:
	return profile != null and int(profile.get("current_zone")) == int(Terms.ZoneId.MAIN_ZONE)


func has_pending_new_ability_swap(player_id: int) -> bool:
	return _pending_zone_swaps.has(player_id) and not str(_pending_zone_swaps[player_id]).is_empty()


func get_pending_new_ability_swap(player_id: int) -> String:
	return str(_pending_zone_swaps.get(player_id, ""))


func clear_pending_new_ability_swap(player_id: int) -> void:
	_pending_zone_swaps.erase(player_id)


func equip_ability(
	profile: RefCounted,
	ability_id: String,
	slot_idx: int,
	allow_new_ability_swap: bool = false
) -> bool:
	if profile == null:
		return false
	var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if def == null:
		return false
	var lib: Array[String] = profile.get("ability_library") as Array[String]
	if not (ability_id in lib):
		return false

	var in_main_zone: bool = int(profile.get("current_zone")) == int(Terms.ZoneId.MAIN_ZONE)
	if not in_main_zone and not allow_new_ability_swap:
		return false

	var max_slots: int = MAX_PASSIVE_SLOTS if def.is_passive else MAX_ACTIVE_SLOTS
	if slot_idx < 0 or slot_idx >= max_slots:
		return false

	var equipped_list: Array[String] = (profile.get("passive_ability_ids") as Array[String]) if def.is_passive else (profile.get("active_ability_ids") as Array[String])
	var existing_idx: int = equipped_list.find(ability_id)
	var pid: int = int(profile.get("player_id"))

	if existing_idx == slot_idx:
		if not in_main_zone and allow_new_ability_swap:
			_pending_zone_swaps.erase(pid)
		return true

	if existing_idx != -1:
		if slot_idx < equipped_list.size():
			var displaced: String = equipped_list[slot_idx]
			equipped_list[slot_idx] = ability_id
			equipped_list[existing_idx] = displaced
		else:
			equipped_list.remove_at(existing_idx)
			equipped_list.append(ability_id)
	elif slot_idx < equipped_list.size():
		equipped_list[slot_idx] = ability_id
	else:
		if equipped_list.size() >= max_slots:
			return false
		equipped_list.append(ability_id)

	if not in_main_zone and allow_new_ability_swap:
		_pending_zone_swaps.erase(pid)
	return true


func unequip_ability(profile: RefCounted, is_passive: bool, slot_idx: int) -> bool:
	if profile == null or int(profile.get("current_zone")) != int(Terms.ZoneId.MAIN_ZONE):
		return false
	var equipped_list: Array[String] = (profile.get("passive_ability_ids") as Array[String]) if is_passive else (profile.get("active_ability_ids") as Array[String])
	if slot_idx < 0 or slot_idx >= equipped_list.size():
		return false
	equipped_list.remove_at(slot_idx)
	return true


func open_ability_roll(profile: RefCounted, rng_seed: int = -1) -> Array[Dictionary]:
	if profile == null:
		return []
	sync_library_with_equipped(profile)
	var world_state: Node = _get_world_state()
	var pid: int = int(profile.get("player_id"))
	if world_state != null and world_state.has_method("get_pending_ability_roll_count"):
		if int(world_state.call("get_pending_ability_roll_count", pid)) > 0:
			world_state.call("consume_pending_ability_roll", pid)
	return generate_roll_options(profile, rng_seed)


func generate_roll_options(
	profile: RefCounted,
	rng_seed: int = -1,
	excluded_ids: Array[String] = []
) -> Array[Dictionary]:
	if profile == null:
		return []
	sync_library_with_equipped(profile)

	var candidates: Array[CombatTypes.AbilityDef] = []
	var fresh_candidates: Array[CombatTypes.AbilityDef] = []
	for def: CombatTypes.AbilityDef in get_full_ability_pool():
		if is_final_form(profile, def.id):
			continue
		candidates.append(def)
		if not (def.id in excluded_ids):
			fresh_candidates.append(def)

	if candidates.is_empty():
		return []

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()

	var picked: Array[CombatTypes.AbilityDef] = []
	var primary_pool: Array[CombatTypes.AbilityDef] = fresh_candidates.duplicate()
	_shuffle_defs(primary_pool, rng)
	for def: CombatTypes.AbilityDef in primary_pool:
		if picked.size() >= OPTIONS_PER_ROLL:
			break
		picked.append(def)

	if picked.size() < OPTIONS_PER_ROLL and candidates.size() > picked.size():
		var fallback_pool: Array[CombatTypes.AbilityDef] = candidates.duplicate()
		_shuffle_defs(fallback_pool, rng)
		for def: CombatTypes.AbilityDef in fallback_pool:
			if picked.size() >= OPTIONS_PER_ROLL:
				break
			if not (def in picked):
				picked.append(def)

	var options: Array[Dictionary] = []
	for def: CombatTypes.AbilityDef in picked:
		options.append(_build_option_dict(profile, def))
	return options


func reroll_options(
	profile: RefCounted,
	current_options: Array[Dictionary],
	rng_seed: int = -1
) -> Array[Dictionary]:
	if profile == null or int(profile.get("reroll_tokens")) <= 0:
		return []
	var current_ids: Array[String] = []
	for opt: Dictionary in current_options:
		var ab_id: String = str(opt.get("ability_id", ""))
		if not ab_id.is_empty():
			current_ids.append(ab_id)

	var next_options: Array[Dictionary] = generate_roll_options(profile, rng_seed, current_ids)
	if next_options.is_empty():
		return []
	profile.set("reroll_tokens", int(profile.get("reroll_tokens")) - 1)
	return next_options


func select_roll_option(profile: RefCounted, ability_id: String) -> Dictionary:
	if profile == null:
		return { "ok": false, "reason": "no_profile" }
	var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if def == null:
		return { "ok": false, "reason": "unknown_ability", "ability_id": ability_id }

	sync_library_with_equipped(profile)

	var lib: Array[String] = profile.get("ability_library") as Array[String]
	var levels: Dictionary = profile.get("ability_levels") as Dictionary
	var pid: int = int(profile.get("player_id"))

	if not (ability_id in lib):
		lib.append(ability_id)
		levels[ability_id] = 1
		var can_swap: bool = int(profile.get("current_zone")) != int(Terms.ZoneId.MAIN_ZONE)
		if can_swap:
			_pending_zone_swaps[pid] = ability_id
		return {
			"ok": true,
			"ability_id": ability_id,
			"is_passive": def.is_passive,
			"newly_discovered": true,
			"is_upgrade": false,
			"previous_level": 0,
			"new_level": 1,
			"max_level": def.max_level,
			"is_final_form": false,
			"can_swap_in_zone": can_swap,
		}

	var cur_level: int = clampi(int(profile.call("get_ability_level", ability_id)), 1, def.max_level)
	if cur_level >= def.max_level:
		return {
			"ok": false,
			"reason": "already_max_level",
			"ability_id": ability_id,
			"is_passive": def.is_passive,
			"newly_discovered": false,
			"is_upgrade": false,
			"previous_level": cur_level,
			"new_level": cur_level,
			"max_level": def.max_level,
			"is_final_form": true,
			"can_swap_in_zone": false,
		}

	var next_level: int = mini(def.max_level, cur_level + 1)
	levels[ability_id] = next_level
	var final_reached: bool = next_level >= def.max_level

	var bus: Node = _get_event_bus()
	if bus != null:
		bus.emit_signal("ability_upgraded", pid, ability_id, next_level, final_reached)

	return {
		"ok": true,
		"ability_id": ability_id,
		"is_passive": def.is_passive,
		"newly_discovered": false,
		"is_upgrade": true,
		"previous_level": cur_level,
		"new_level": next_level,
		"max_level": def.max_level,
		"is_final_form": final_reached,
		"can_swap_in_zone": false,
	}


func _build_option_dict(profile: RefCounted, def: CombatTypes.AbilityDef) -> Dictionary:
	var lib: Array[String] = profile.get("ability_library") as Array[String]
	var owned: bool = def.id in lib
	var cur_level: int = clampi(int(profile.call("get_ability_level", def.id)), 1, def.max_level) if owned else 0
	var next_level: int = mini(def.max_level, cur_level + 1) if owned else 1
	var final_form: bool = next_level >= def.max_level
	var weapon_id: String = str(profile.get("weapon_id"))
	return {
		"ability_id": def.id,
		"display_name": def.display_name,
		"description": def.description,
		"is_passive": def.is_passive,
		"is_healing": def.is_healing,
		"is_upgrade": owned,
		"current_level": cur_level,
		"next_level": next_level,
		"max_level": def.max_level,
		"is_final_form": final_form,
		"final_form_name": def.final_form_name,
		"final_form_desc": def.final_form_desc,
		"combat_category": def.combat_category,
		"damage_type": def.damage_type,
		"is_weapon_compatible": CombatTypes.is_weapon_compatible(weapon_id, def.id),
		"accent_color": def.accent_color,
	}


func _shuffle_defs(list: Array[CombatTypes.AbilityDef], rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: CombatTypes.AbilityDef = list[i]
		list[i] = list[j]
		list[j] = tmp


func _get_world_state() -> Node:
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null("WorldState")
	return null


func _get_event_bus() -> Node:
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null("EventBus")
	return null
