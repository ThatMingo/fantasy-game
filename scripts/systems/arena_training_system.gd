class_name ArenaTrainingSystem
extends RefCounted
## Main Zone PvP Arena & Training Grounds:
## - PvP Arena: enables allow_friendly_fire = true inside PVP_ARENA for player-arranged
##   combinations (1v1, 2v2, 3v1, FFA; no enforced teams/formats), downed players stay down
##   until revived by a teammate (normal party-wipe rules apply), and grants 0 Gold/XP/loot/progression.
## - Training Grounds: risk-free combat testing (HP clamped >= 1, full heal on exit),
##   detailed DPS/crit/max-hit telemetry, 0 rewards, and strictly limited to owned equipment/abilities.

const DEFAULT_DPS_WINDOW_SEC: float = 5.0

# player_id (int) -> Dictionary of training stats & rolling hit samples
var _training_sessions: Dictionary = {}


static func _autoload(node_name: String) -> Node:
	return InventoryManager._autoload(node_name)


# ---------------------------------------------------------------------------
# PvP Arena (Main Zone)
# ---------------------------------------------------------------------------

func enter_pvp_arena(
	profile: RefCounted,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null:
		return {"success": false, "reason": "no_profile"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}
	var pid: int = int(profile.get("player_id"))
	var prev: bool = bool(profile.get("is_in_pvp_arena"))
	profile.set("is_in_pvp_arena", true)
	if not prev:
		var eb: Node = _autoload("EventBus")
		if eb != null:
			eb.emit_signal("pvp_zone_changed", pid, true)
	return {"success": true, "in_pvp_arena": true, "allow_friendly_fire": true}


func exit_pvp_arena(profile: RefCounted) -> Dictionary:
	if profile == null:
		return {"success": false, "reason": "no_profile"}
	var pid: int = int(profile.get("player_id"))
	var prev: bool = bool(profile.get("is_in_pvp_arena"))
	profile.set("is_in_pvp_arena", false)
	if prev:
		var eb: Node = _autoload("EventBus")
		if eb != null:
			eb.emit_signal("pvp_zone_changed", pid, false)
	return {"success": true, "in_pvp_arena": false, "allow_friendly_fire": false}


func is_friendly_fire_allowed(attacker_profile: RefCounted, defender_profile: RefCounted) -> bool:
	if attacker_profile == null or defender_profile == null:
		return false
	if attacker_profile == defender_profile:
		return false
	return bool(attacker_profile.get("is_in_pvp_arena")) and bool(defender_profile.get("is_in_pvp_arena"))


func build_pvp_damage_packet(
	attacker_profile: RefCounted,
	base_amount: float = 14.0,
	damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL,
	combat_category: Terms.CombatCategory = Terms.CombatCategory.MELEE
) -> CombatTypes.DamagePacket:
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = int(attacker_profile.get("player_id")) if attacker_profile != null else -1
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = combat_category
	pkt.damage_type = damage_type
	pkt.base_amount = base_amount
	pkt.allow_friendly_fire = bool(attacker_profile.get("is_in_pvp_arena")) if attacker_profile != null else false
	return pkt


func apply_pvp_hit(
	attacker_profile: RefCounted,
	defender_profile: RefCounted,
	packet: CombatTypes.DamagePacket,
	attacker_stats: Dictionary = {},
	defender_stats: Dictionary = {},
	defender_flags_override: Dictionary = {}
) -> Dictionary:
	if attacker_profile == null or defender_profile == null or packet == null:
		return {"success": false, "reason": "invalid_request"}

	var ff_allowed: bool = is_friendly_fire_allowed(attacker_profile, defender_profile)
	var resolved_packet: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	resolved_packet.attacker_id = packet.attacker_id
	resolved_packet.attacker_team = Terms.Team.PLAYERS
	resolved_packet.combat_category = packet.combat_category
	resolved_packet.damage_type = packet.damage_type
	resolved_packet.base_amount = packet.base_amount
	resolved_packet.crit_chance = packet.crit_chance
	resolved_packet.crit_multiplier = packet.crit_multiplier
	resolved_packet.is_healing = packet.is_healing
	resolved_packet.allow_friendly_fire = ff_allowed

	var d_flags: Dictionary = {
		"team": Terms.Team.PLAYERS,
		"is_downed": bool(defender_profile.get("is_downed")),
		"is_blocking": bool(defender_flags_override.get("is_blocking", false)),
		"is_parry_window": bool(defender_flags_override.get("is_parry_window", false)),
		"is_invulnerable": bool(defender_flags_override.get("is_invulnerable", false)),
	}

	var result: CombatTypes.DamageResult = CombatResolver.resolve_hit(
		resolved_packet,
		attacker_stats,
		defender_stats,
		d_flags,
		1.0, # deterministic no random evade unless passed
		1.0
	)

	var newly_downed: bool = false
	if not result.was_friendly_blocked and not result.target_downed and result.final_amount > 0.0:
		var cur_hp: float = float(defender_profile.get("hp"))
		var next_hp: float = maxf(0.0, cur_hp - result.final_amount)
		defender_profile.set("hp", next_hp)
		if next_hp <= 0.0:
			defender_profile.set("is_downed", true)
			newly_downed = true
			var eb: Node = _autoload("EventBus")
			if eb != null:
				eb.emit_signal("player_downed", int(defender_profile.get("player_id")))

	return {
		"success": not result.was_friendly_blocked,
		"allow_friendly_fire": ff_allowed,
		"damage_dealt": result.final_amount,
		"was_friendly_blocked": result.was_friendly_blocked,
		"defender_hp": float(defender_profile.get("hp")),
		"defender_downed": bool(defender_profile.get("is_downed")),
		"newly_downed": newly_downed,
		"gold_reward": 0,
		"xp_reward": 0,
		"loot_rewards": [],
	}


func revive_pvp_player(reviver_profile: RefCounted, downed_profile: RefCounted) -> Dictionary:
	## Downed PvP players stay down until revived by a teammate; normal party-wipe rules apply.
	if reviver_profile == null or downed_profile == null:
		return {"success": false, "reason": "invalid_request"}
	if bool(reviver_profile.get("is_downed")):
		return {"success": false, "reason": "reviver_is_downed"}
	if not bool(downed_profile.get("is_downed")):
		return {"success": false, "reason": "target_not_downed"}

	var max_hp: float = float(downed_profile.call("get_effective_max_hp"))
	downed_profile.set("is_downed", false)
	downed_profile.set("hp", maxf(1.0, max_hp * 0.5))

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("player_revived", int(downed_profile.get("player_id")), int(reviver_profile.get("player_id")))

	return {
		"success": true,
		"revived_player_id": int(downed_profile.get("player_id")),
		"hp": float(downed_profile.get("hp")),
	}


func award_pvp_rewards(_winner_profile: RefCounted = null) -> Dictionary:
	## PvP Arena explicitly provides 0 Gold, 0 XP, 0 loot, and 0 character progression.
	return {
		"gold": 0,
		"xp": 0,
		"loot": [],
		"progression": false,
	}


# ---------------------------------------------------------------------------
# Training Grounds (Main Zone)
# ---------------------------------------------------------------------------

func _ensure_training_session(player_id: int) -> Dictionary:
	if not _training_sessions.has(player_id):
		_training_sessions[player_id] = {
			"total_damage": 0.0,
			"hit_count": 0,
			"crit_count": 0,
			"max_hit": 0.0,
			"last_hit": 0.0,
			"dps": 0.0,
			"crit_rate": 0.0,
			"samples": [], # Array of {"t": float, "dmg": float}
		}
	return _training_sessions[player_id] as Dictionary


func enter_training_grounds(
	profile: RefCounted,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE
) -> Dictionary:
	if profile == null:
		return {"success": false, "reason": "no_profile"}
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return {"success": false, "reason": "not_in_main_zone"}
	profile.set("is_in_training_grounds", true)
	var pid: int = int(profile.get("player_id"))
	reset_training_stats(pid)
	return {"success": true, "in_training_grounds": true}


func exit_training_grounds(profile: RefCounted) -> Dictionary:
	if profile == null:
		return {"success": false, "reason": "no_profile"}
	profile.set("is_in_training_grounds", false)
	profile.set("is_downed", false)
	var full_hp: float = float(profile.call("get_effective_max_hp"))
	var full_stam: float = float(profile.call("get_effective_max_stamina"))
	var full_mana: float = float(profile.call("get_effective_max_mana"))
	profile.set("hp", full_hp)
	profile.set("stamina", full_stam)
	profile.set("mana", full_mana)
	return {
		"success": true,
		"in_training_grounds": false,
		"hp": full_hp,
		"restored_full_hp": true,
	}


func apply_training_damage(profile: RefCounted, incoming_damage: float) -> Dictionary:
	## Training Grounds is strictly risk-free: players may take damage,
	## but HP is clamped >= 1.0 and players cannot die during training.
	if profile == null:
		return {"success": false, "reason": "no_profile"}
	if not bool(profile.get("is_in_training_grounds")):
		return {"success": false, "reason": "not_in_training_grounds"}
	var cur_hp: float = float(profile.get("hp"))
	var dmg: float = maxf(0.0, incoming_damage)
	var next_hp: float = maxf(1.0, cur_hp - dmg)
	profile.set("hp", next_hp)
	profile.set("is_downed", false)
	return {
		"success": true,
		"hp": next_hp,
		"is_downed": false,
		"prevented_death": (cur_hp - dmg) < 1.0,
	}


func can_test_weapon(profile: RefCounted, weapon_id: String) -> bool:
	if profile == null or weapon_id.is_empty():
		return false
	if str(profile.get("weapon_id")) == weapon_id:
		return true
	var carried: Array = profile.get("carried_weapons") as Array
	if weapon_id in carried:
		return true
	var inv_mgr: InventoryManager = InventoryManager.new()
	for item: GearItem in inv_mgr.get_inventory_items(profile):
		if item.slot == Terms.EquipmentSlot.WEAPON and (item.weapon_id == weapon_id or item.template_id == weapon_id):
			return true
	var eq_weapon: GearItem = inv_mgr.get_equipped_item(profile, Terms.EquipmentSlot.WEAPON)
	if eq_weapon != null and (eq_weapon.weapon_id == weapon_id or eq_weapon.template_id == weapon_id):
		return true
	return false


func can_test_ability(profile: RefCounted, ability_id: String) -> bool:
	if profile == null or ability_id.is_empty():
		return false
	var library: Array = profile.get("ability_library") as Array
	if ability_id in library:
		return true
	var actives: Array = profile.get("active_ability_ids") as Array
	if ability_id in actives:
		return true
	var passives: Array = profile.get("passive_ability_ids") as Array
	return ability_id in passives


func can_test_gear(profile: RefCounted, gear_uid: String) -> bool:
	if profile == null or gear_uid.is_empty():
		return false
	var inv_mgr: InventoryManager = InventoryManager.new()
	if inv_mgr.find_item(profile, gear_uid) != null:
		return true
	var equipped: Dictionary = inv_mgr.get_all_equipped_items(profile)
	for slot_key: Variant in equipped.keys():
		var eq: GearItem = equipped[slot_key] as GearItem
		if eq != null and eq.uid == gear_uid:
			return true
	return false


func record_hit(
	player_id: int,
	damage: float,
	was_crit: bool = false,
	timestamp_sec: float = -1.0
) -> Dictionary:
	var stats: Dictionary = _ensure_training_session(player_id)
	var clamped_dmg: float = maxf(0.0, damage)
	var now_sec: float = timestamp_sec if timestamp_sec >= 0.0 else float(Time.get_ticks_msec()) / 1000.0

	stats["total_damage"] = float(stats["total_damage"]) + clamped_dmg
	stats["hit_count"] = int(stats["hit_count"]) + 1
	if was_crit:
		stats["crit_count"] = int(stats["crit_count"]) + 1
	stats["last_hit"] = clamped_dmg
	stats["max_hit"] = maxf(float(stats["max_hit"]), clamped_dmg)

	var hits: int = int(stats["hit_count"])
	var crits: int = int(stats["crit_count"])
	stats["crit_rate"] = float(crits) / float(hits) if hits > 0 else 0.0

	var samples: Array = stats["samples"] as Array
	samples.append({"t": now_sec, "dmg": clamped_dmg})

	# Prune samples outside the rolling DPS window
	var cutoff: float = now_sec - DEFAULT_DPS_WINDOW_SEC
	while not samples.is_empty() and float((samples[0] as Dictionary)["t"]) < cutoff:
		samples.pop_front()

	var window_dmg: float = 0.0
	var earliest_t: float = now_sec
	for s_val: Variant in samples:
		var s: Dictionary = s_val as Dictionary
		window_dmg += float(s["dmg"])
		earliest_t = minf(earliest_t, float(s["t"]))

	var span: float = maxf(1.0, now_sec - earliest_t)
	var dps: float = window_dmg / span
	stats["dps"] = dps

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("training_stats_updated", player_id, dps, float(stats["total_damage"]), crits)

	return get_training_stats(player_id)


func get_training_stats(player_id: int) -> Dictionary:
	var stats: Dictionary = _ensure_training_session(player_id)
	return {
		"total_damage": float(stats["total_damage"]),
		"hit_count": int(stats["hit_count"]),
		"crit_count": int(stats["crit_count"]),
		"crit_rate": float(stats["crit_rate"]),
		"max_hit": float(stats["max_hit"]),
		"last_hit": float(stats["last_hit"]),
		"dps": float(stats["dps"]),
	}


func reset_training_stats(player_id: int) -> void:
	_training_sessions.erase(player_id)
	_ensure_training_session(player_id)
	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("training_stats_updated", player_id, 0.0, 0.0, 0)


func award_training_rewards(_profile: RefCounted = null) -> Dictionary:
	## Training Grounds explicitly provides 0 XP, 0 Gold, 0 loot, and 0 materials.
	return {
		"gold": 0,
		"xp": 0,
		"loot": [],
		"materials": {},
	}
