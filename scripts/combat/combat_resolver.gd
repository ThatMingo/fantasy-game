class_name CombatResolver
extends RefCounted
## Pure, deterministic combat math and actor-contract helpers.
## Depends only on scripts/core/* (no entity/world/UI imports).

const MAX_EVASION_CHANCE: float = 0.45
const MAX_CRIT_CHANCE: float = 0.85
const BASE_CRIT_MULTIPLIER: float = 2.0
const BLOCK_DAMAGE_MULTIPLIER: float = 0.35 # 65% damage reduction
const BLOCK_KNOCKBACK_MULTIPLIER: float = 0.5


static func damage_type_to_attribute_key(damage_type: Terms.DamageType) -> String:
	match damage_type:
		Terms.DamageType.PHYSICAL:
			return "strength"
		Terms.DamageType.FIRE:
			return "fire"
		Terms.DamageType.WATER:
			return "water"
		Terms.DamageType.ICE:
			return "ice"
		Terms.DamageType.EARTH:
			return "earth"
		Terms.DamageType.WIND:
			return "wind"
		Terms.DamageType.LIGHTNING:
			return "lightning"
	return "strength"


static func get_attribute_value(stats: Dictionary, attr_key: String) -> float:
	if stats.is_empty():
		return 0.0
	if stats.has("attributes") and stats["attributes"] is Dictionary:
		var attrs: Dictionary = stats["attributes"] as Dictionary
		if attrs.has(attr_key):
			return float(attrs[attr_key])
	if stats.has(attr_key):
		return float(stats[attr_key])
	return 0.0


static func compute_evasion_chance(defender_stats: Dictionary) -> float:
	var chance: float = 0.0
	if defender_stats.has("evasion"):
		var raw: float = float(defender_stats["evasion"])
		if raw >= 1.0:
			chance = raw * 0.03
		else:
			chance = raw
	else:
		var pts: float = get_attribute_value(defender_stats, "evasion")
		chance = pts * 0.03
	return clampf(chance, 0.0, MAX_EVASION_CHANCE)


static func compute_defense_value(defender_stats: Dictionary) -> float:
	if defender_stats.has("defense"):
		return maxf(0.0, float(defender_stats["defense"]))
	return maxf(0.0, get_attribute_value(defender_stats, "defense"))


static func compute_crit_chance(packet: CombatTypes.DamagePacket, attacker_stats: Dictionary) -> float:
	var stats_chance: float = 0.0
	if attacker_stats.has("crit_chance"):
		var raw: float = float(attacker_stats["crit_chance"])
		if raw >= 1.0:
			stats_chance = 0.05 + raw * 0.03
		else:
			stats_chance = raw
	else:
		var pts: float = get_attribute_value(attacker_stats, "critical_chance")
		if pts > 0.0:
			stats_chance = 0.05 + pts * 0.03
	if packet != null and packet.crit_chance >= 1.0:
		return 1.0
	return clampf(maxf(packet.crit_chance, stats_chance), 0.0, MAX_CRIT_CHANCE)


static func compute_crit_multiplier(packet: CombatTypes.DamagePacket, attacker_stats: Dictionary) -> float:
	var bonus: float = 0.0
	if attacker_stats.has("crit_damage"):
		var raw: float = float(attacker_stats["crit_damage"])
		if raw >= BASE_CRIT_MULTIPLIER:
			bonus = raw - BASE_CRIT_MULTIPLIER
		else:
			bonus = maxf(0.0, raw)
	else:
		var pts: float = get_attribute_value(attacker_stats, "critical_damage")
		bonus = pts * 0.15
	return maxf(packet.crit_multiplier, BASE_CRIT_MULTIPLIER + bonus)


static func resolve_hit(
	packet: CombatTypes.DamagePacket,
	attacker_stats: Dictionary,
	defender_stats: Dictionary,
	defender_flags: Dictionary,
	rng_roll_evade: float = -1.0,
	rng_roll_crit: float = -1.0
) -> CombatTypes.DamageResult:
	var result: CombatTypes.DamageResult = CombatTypes.DamageResult.new()
	if packet == null:
		return result

	result.damage_type = packet.damage_type
	result.is_healing = packet.is_healing
	result.hit_position = packet.hit_position

	# Healing bypasses friendly fire, evasion, defense, and block.
	if packet.is_healing:
		var water_bonus: float = get_attribute_value(attacker_stats, "water")
		result.final_amount = maxf(0.0, packet.base_amount + water_bonus)
		return result

	var defender_team: Terms.Team = int(defender_flags.get("team", Terms.Team.ENEMIES)) as Terms.Team

	# No friendly fire unless explicitly allowed (e.g. PvP Arena).
	if packet.attacker_team == defender_team and not packet.allow_friendly_fire:
		result.was_friendly_blocked = true
		result.final_amount = 0.0
		return result

	# Downed targets cannot take further direct hits.
	if bool(defender_flags.get("is_downed", false)):
		result.target_downed = true
		result.final_amount = 0.0
		return result

	# Dodge invulnerability frames: 0 damage, no status.
	if bool(defender_flags.get("is_invulnerable", false)):
		result.final_amount = 0.0
		return result

	# Parry window: 0 damage, marks was_parried so caller staggers attacker.
	if bool(defender_flags.get("is_parry_window", false)):
		result.was_parried = true
		result.final_amount = 0.0
		return result

	# Evasion roll (capped at 45%).
	var evade_chance: float = compute_evasion_chance(defender_stats)
	if evade_chance > 0.0:
		var evade_roll: float = rng_roll_evade if rng_roll_evade >= 0.0 else randf()
		if evade_roll < evade_chance:
			result.was_evaded = true
			result.final_amount = 0.0
			return result

	# Damage scaling: base + matching DamageType attribute (+1 per Stat Point).
	var attr_key: String = damage_type_to_attribute_key(packet.damage_type)
	var attr_bonus: float = get_attribute_value(attacker_stats, attr_key)
	var raw_damage: float = maxf(0.0, packet.base_amount + attr_bonus)

	# Defense mitigation (keeps numbers small & readable).
	var defense_val: float = compute_defense_value(defender_stats)
	var mitigated: float = maxf(1.0, raw_damage - defense_val) if raw_damage > 0.0 else 0.0

	# Critical hit roll.
	var crit_chance: float = compute_crit_chance(packet, attacker_stats)
	if crit_chance > 0.0 and mitigated > 0.0:
		var crit_roll: float = rng_roll_crit if rng_roll_crit >= 0.0 else randf()
		if crit_roll < crit_chance:
			result.was_crit = true
			mitigated *= compute_crit_multiplier(packet, attacker_stats)

	# Block reduces damage by 65%.
	if bool(defender_flags.get("is_blocking", false)):
		result.was_blocked = true
		mitigated *= BLOCK_DAMAGE_MULTIPLIER

	result.final_amount = mitigated
	return result


static func compute_knockback(packet: CombatTypes.DamagePacket, result: CombatTypes.DamageResult) -> Vector3:
	if packet == null or result == null:
		return Vector3.ZERO
	if result.was_friendly_blocked or result.was_evaded or result.was_parried or result.final_amount <= 0.0:
		return Vector3.ZERO
	if result.was_blocked:
		return packet.knockback * BLOCK_KNOCKBACK_MULTIPLIER
	return packet.knockback


static func can_apply_status(result: CombatTypes.DamageResult) -> bool:
	if result == null:
		return false
	if result.is_healing:
		return true
	if result.was_friendly_blocked or result.was_evaded or result.was_parried:
		return false
	return result.final_amount > 0.0


static func get_actor_id(actor: Node) -> int:
	if actor == null:
		return -1
	var raw_id: Variant = actor.get("actor_id")
	if raw_id != null:
		return int(raw_id)
	return actor.get_instance_id()


static func get_actor_team(actor: Node) -> Terms.Team:
	if actor == null:
		return Terms.Team.NEUTRAL
	var raw_team: Variant = actor.get("team")
	if raw_team != null:
		return int(raw_team) as Terms.Team
	return Terms.Team.NEUTRAL


static func get_actor_stats(actor: Node) -> Dictionary:
	if actor != null and actor.has_method("get_combat_stats"):
		var stats: Variant = actor.call("get_combat_stats")
		if stats is Dictionary:
			return stats as Dictionary
	return {}


static func get_defender_flags(actor: Node) -> Dictionary:
	if actor == null:
		return {}
	return {
		"team": get_actor_team(actor),
		"is_blocking": bool(actor.call("is_blocking")) if actor.has_method("is_blocking") else false,
		"is_parry_window": bool(actor.call("is_parry_window")) if actor.has_method("is_parry_window") else false,
		"is_invulnerable": bool(actor.call("is_invulnerable")) if actor.has_method("is_invulnerable") else false,
		"is_downed": bool(actor.call("is_downed")) if actor.has_method("is_downed") else false,
	}


static func is_elemental_damage_type(damage_type: Terms.DamageType) -> bool:
	return damage_type in [
		Terms.DamageType.FIRE,
		Terms.DamageType.WATER,
		Terms.DamageType.ICE,
		Terms.DamageType.EARTH,
		Terms.DamageType.WIND,
		Terms.DamageType.LIGHTNING,
	]


static func compute_heavy_attack_damage(weapon_def: CombatTypes.WeaponDef) -> float:
	if weapon_def == null:
		return 16.5
	return weapon_def.base_damage * maxf(1.1, weapon_def.heavy_damage_mult)


static func compute_weapon_attack_cooldown(
	weapon_def: CombatTypes.WeaponDef,
	attack_speed_attr: float = 0.0,
	is_heavy: bool = false
) -> float:
	var weapon_speed: float = weapon_def.attack_speed if weapon_def != null else 1.0
	var speed_bonus: float = 1.0 + maxf(0.0, attack_speed_attr) * 0.04
	var base_cd: float = 0.56 if is_heavy else 0.34
	return base_cd / maxf(0.5, weapon_speed * speed_bonus)


static func build_weapon_damage_packet(
	weapon_def: CombatTypes.WeaponDef,
	attacker_id: int,
	attacker_stats: Dictionary,
	is_heavy: bool = false,
	combo_step: int = 1,
	allow_friendly_fire: bool = false
) -> CombatTypes.DamagePacket:
	var w_def: CombatTypes.WeaponDef = weapon_def if weapon_def != null else CombatTypes.get_weapon("oak_sword")
	var pkt: CombatTypes.DamagePacket = CombatTypes.DamagePacket.new()
	pkt.attacker_id = attacker_id
	pkt.attacker_team = Terms.Team.PLAYERS
	pkt.combat_category = w_def.combat_category
	pkt.damage_type = w_def.damage_type
	if is_heavy:
		pkt.base_amount = compute_heavy_attack_damage(w_def)
		pkt.source_ability_id = "heavy_attack"
	else:
		pkt.base_amount = w_def.base_damage * (1.28 if combo_step == 3 else 1.0)
	pkt.crit_chance = compute_crit_chance(pkt, attacker_stats)
	pkt.crit_multiplier = compute_crit_multiplier(pkt, attacker_stats)
	pkt.allow_friendly_fire = allow_friendly_fire

	# Optional weapon passive flourishes (e.g., Frostbite Greatsword heavy chill)
	if is_heavy and w_def.id == "frostbite_greatsword":
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.SLOW, 3.0, 0.35, attacker_id)
		)
	elif w_def.id == "venom_dagger" and (is_heavy or combo_step == 3):
		pkt.status_effects.append(
			CombatTypes.StatusInstance.new(Terms.StatusEffectType.POISON, 3.5, 2.5, attacker_id)
		)
	return pkt


static func compute_effective_regen(profile: RefCounted, is_standing_still: bool = false) -> float:
	if profile == null:
		return 0.0
	var total_regen: float = maxf(0.0, float(profile.get("health_regen_per_sec")))

	# Gear bonuses on equipped_gear items
	var equipped_gear_raw: Variant = profile.get("equipped_gear")
	if equipped_gear_raw is Dictionary:
		var gear_dict: Dictionary = equipped_gear_raw as Dictionary
		for slot_key: Variant in gear_dict.keys():
			var item_val: Variant = gear_dict[slot_key]
			if item_val is Dictionary:
				var item: Dictionary = item_val as Dictionary
				if bool(item.get("is_cosmetic_only", false)):
					continue
				total_regen += maxf(0.0, float(item.get("health_regen", 0.0)))
				var stats_val: Variant = item.get("stats", null)
				if stats_val is Dictionary:
					var st: Dictionary = stats_val as Dictionary
					total_regen += maxf(0.0, float(st.get("health_regen", 0.0)))
					total_regen += maxf(0.0, float(st.get("health_regen_per_sec", 0.0)))
				var base_stats_val: Variant = item.get("base_stats", null)
				if base_stats_val is Dictionary:
					var bst: Dictionary = base_stats_val as Dictionary
					var base_regen: float = maxf(0.0, float(bst.get("health_regen", 0.0))) + maxf(0.0, float(bst.get("health_regen_per_sec", 0.0)))
					if base_regen > 0.0:
						var upg_lvl: int = maxi(0, int(item.get("upgrade_level", 0)))
						if upg_lvl > 0:
							var rarity_int: int = int(item.get("rarity", int(Terms.GearRarity.COMMON)))
							var step_per_level: float = 0.22 if rarity_int == int(Terms.GearRarity.GODLIKE) else 0.16
							var scaled: float = maxf(base_regen * (1.0 + float(upg_lvl) * step_per_level), base_regen + float(upg_lvl) * 0.1)
							total_regen += snappedf(scaled, 0.05)
						else:
							total_regen += base_regen
				var eq_passive_val: Variant = item.get("equipment_passive", null)
				if eq_passive_val is Dictionary:
					var sb_val: Variant = (eq_passive_val as Dictionary).get("stat_bonuses", null)
					if sb_val is Dictionary:
						var sb: Dictionary = sb_val as Dictionary
						total_regen += maxf(0.0, float(sb.get("health_regen", 0.0)))
						total_regen += maxf(0.0, float(sb.get("health_regen_per_sec", 0.0)))
				var passive_str: String = str(item.get("equipment_passive_effect", item.get("passive_effect", ""))).to_lower()
				if "regen" in passive_str or "mending" in passive_str:
					total_regen += 0.75

	# Passive ability bonus: Living Bark
	var passives_raw: Variant = profile.get("passive_ability_ids")
	if passives_raw is Array:
		var passives: Array = passives_raw as Array
		if "living_bark" in passives:
			var bark_lvl: int = 1
			var ab_levels_raw: Variant = profile.get("ability_levels")
			if ab_levels_raw is Dictionary:
				bark_lvl = maxi(1, int((ab_levels_raw as Dictionary).get("living_bark", 1)))
			total_regen += 0.8 * float(bark_lvl)
			var bark_def: CombatTypes.AbilityDef = CombatTypes.get_ability("living_bark")
			if is_standing_still and bark_def != null and bark_lvl >= bark_def.max_level:
				total_regen *= 2.0

	return total_regen
