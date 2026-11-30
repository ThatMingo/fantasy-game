class_name PassiveAbilityEngine
extends RefCounted
## Evaluates a player's up to 3 equipped Passive Abilities (completely separate
## from Equipment Passive Effects) and returns aggregated linear-scaling bonuses
## and Final Form perks.

const ELEMENT_KEYS: Array[String] = [
	"fire",
	"water",
	"ice",
	"earth",
	"wind",
	"lightning",
]


func evaluate(profile: RefCounted) -> Dictionary:
	return evaluate_profile(profile)


static func evaluate_profile(profile: RefCounted) -> Dictionary:
	var elemental_bonuses: Dictionary = {}
	for key: String in ELEMENT_KEYS:
		elemental_bonuses[key] = 0.0

	var modifiers: Dictionary = {
		"bonus_damage_pct": 0.0,
		"bonus_defense": 0.0,
		"bonus_max_hp": 0.0,
		"bonus_max_mana": 0.0,
		"bonus_crit_chance": 0.0,
		"bonus_crit_damage": 0.0,
		"bonus_evasion": 0.0,
		"bonus_parry_window": 0.0,
		"bonus_health_regen": 0.0,
		"bonus_move_speed": 0.0,
		"bonus_attack_speed": 0.0,
		"bonus_stamina_regen": 0.0,
		"bonus_mana_regen": 0.0,
		"bonus_revive_speed": 0.0,
		"bonus_coop_synergy_pct": 0.0,
		"elemental_bonuses": elemental_bonuses,
		"final_form_perks": [] as Array[String],
		"perks": {},
		"evaluated_passives": [] as Array[String],
	}

	if profile == null:
		return modifiers

	var evaluated_count: int = 0
	var seen_ids: Array[String] = []
	var passive_ids: Array = profile.get("passive_ability_ids") as Array
	for raw_id: Variant in passive_ids:
		var ab_id: String = str(raw_id)
		if evaluated_count >= AbilityRollSystem.MAX_PASSIVE_SLOTS:
			break
		if ab_id in seen_ids:
			continue
		var def: CombatTypes.AbilityDef = CombatTypes.get_ability(ab_id)
		if def == null or not def.is_passive:
			continue
		seen_ids.append(ab_id)
		evaluated_count += 1
		(modifiers["evaluated_passives"] as Array[String]).append(ab_id)

		var level: int = clampi(int(profile.call("get_ability_level", ab_id)), 1, def.max_level)
		var mult: float = 1.0 + float(level - 1) * def.level_scaling_per_rank
		var is_final: bool = level >= def.max_level
		_accumulate_passive(modifiers, ab_id, mult, is_final)

	return modifiers


static func _accumulate_passive(
	modifiers: Dictionary,
	ability_id: String,
	mult: float,
	is_final: bool
) -> void:
	var elem: Dictionary = modifiers["elemental_bonuses"] as Dictionary
	var perks: Dictionary = modifiers["perks"] as Dictionary
	var perk_list: Array[String] = modifiers["final_form_perks"] as Array[String]

	match ability_id:
		"iron_heart":
			modifiers["bonus_defense"] = float(modifiers["bonus_defense"]) + 2.0 * mult
			modifiers["bonus_max_hp"] = float(modifiers["bonus_max_hp"]) + 15.0 * mult
			if is_final:
				modifiers["bonus_defense"] = float(modifiers["bonus_defense"]) + 2.0
				perks["unbreakable_bastion"] = 0.25
				perk_list.append("unbreakable_bastion")

		"swift_stride":
			modifiers["bonus_move_speed"] = float(modifiers["bonus_move_speed"]) + 0.08 * mult
			modifiers["bonus_stamina_regen"] = float(modifiers["bonus_stamina_regen"]) + 3.0 * mult
			if is_final:
				modifiers["bonus_move_speed"] = float(modifiers["bonus_move_speed"]) + 0.06
				perks["windrunner"] = 0.20
				perk_list.append("windrunner")

		"ember_soul":
			elem["fire"] = float(elem["fire"]) + 2.5 * mult
			modifiers["bonus_damage_pct"] = float(modifiers["bonus_damage_pct"]) + 0.04 * mult
			if is_final:
				elem["fire"] = float(elem["fire"]) + 2.0
				perks["hearthfire_aura"] = 0.25
				perk_list.append("hearthfire_aura")

		"keen_eye":
			modifiers["bonus_crit_chance"] = float(modifiers["bonus_crit_chance"]) + 0.05 * mult
			modifiers["bonus_crit_damage"] = float(modifiers["bonus_crit_damage"]) + 0.15 * mult
			if is_final:
				modifiers["bonus_crit_chance"] = float(modifiers["bonus_crit_chance"]) + 0.05
				perks["deadeye_focus"] = 8.0
				perk_list.append("deadeye_focus")

		"arcane_wellspring":
			modifiers["bonus_max_mana"] = float(modifiers["bonus_max_mana"]) + 12.0 * mult
			modifiers["bonus_mana_regen"] = float(modifiers["bonus_mana_regen"]) + 2.0 * mult
			if is_final:
				modifiers["bonus_mana_regen"] = float(modifiers["bonus_mana_regen"]) + 1.5
				perks["overflowing_font"] = 0.8
				perk_list.append("overflowing_font")

		"living_bark":
			modifiers["bonus_health_regen"] = float(modifiers["bonus_health_regen"]) + 1.2 * mult
			if is_final:
				modifiers["bonus_health_regen"] = float(modifiers["bonus_health_regen"]) + 1.0
				perks["heartwood_bloom"] = 2.0
				perk_list.append("heartwood_bloom")

		"nimble_reflex":
			modifiers["bonus_evasion"] = float(modifiers["bonus_evasion"]) + 0.04 * mult
			modifiers["bonus_parry_window"] = float(modifiers["bonus_parry_window"]) + 0.04 * mult
			if is_final:
				modifiers["bonus_evasion"] = float(modifiers["bonus_evasion"]) + 0.04
				perks["counterstep"] = 15.0
				perk_list.append("counterstep")

		"frost_ward":
			elem["ice"] = float(elem["ice"]) + 2.5 * mult
			modifiers["bonus_defense"] = float(modifiers["bonus_defense"]) + 1.0 * mult
			if is_final:
				elem["ice"] = float(elem["ice"]) + 2.0
				perks["glacial_armor"] = true
				perk_list.append("glacial_armor")

		"storm_cadence":
			modifiers["bonus_attack_speed"] = float(modifiers["bonus_attack_speed"]) + 0.08 * mult
			elem["lightning"] = float(elem["lightning"]) + 2.0 * mult
			if is_final:
				modifiers["bonus_attack_speed"] = float(modifiers["bonus_attack_speed"]) + 0.08
				perks["tempest_rhythm"] = 10.0
				perk_list.append("tempest_rhythm")

		"companions_bond":
			modifiers["bonus_revive_speed"] = float(modifiers["bonus_revive_speed"]) + 0.25 * mult
			modifiers["bonus_coop_synergy_pct"] = float(modifiers["bonus_coop_synergy_pct"]) + 0.15 * mult
			if is_final:
				modifiers["bonus_coop_synergy_pct"] = float(modifiers["bonus_coop_synergy_pct"]) + 0.15
				perks["shared_hearth"] = 0.40
				perk_list.append("shared_hearth")


static func get_elemental_bonus(modifiers: Dictionary, damage_type: Terms.DamageType) -> float:
	if modifiers.is_empty():
		return 0.0
	var elem: Dictionary = modifiers.get("elemental_bonuses", {}) as Dictionary
	var key: String = CombatResolver.damage_type_to_attribute_key(damage_type)
	return float(elem.get(key, 0.0))


static func apply_to_combat_stats(profile: RefCounted, base_stats: Dictionary) -> Dictionary:
	var mods: Dictionary = evaluate_profile(profile)
	var merged: Dictionary = base_stats.duplicate(true)
	var raw_attrs: Dictionary = merged.get("attributes", {}) as Dictionary
	var attrs: Dictionary = raw_attrs.duplicate(true)
	var elem: Dictionary = mods.get("elemental_bonuses", {}) as Dictionary
	for elem_key: String in ELEMENT_KEYS:
		attrs[elem_key] = float(attrs.get(elem_key, 0.0)) + float(elem.get(elem_key, 0.0))
	merged["attributes"] = attrs

	var base_def: float = float(merged.get("defense", CombatResolver.get_attribute_value(base_stats, "defense")))
	merged["defense"] = base_def + float(mods.get("bonus_defense", 0.0))

	var base_eva: float = float(merged.get("evasion", CombatResolver.get_attribute_value(base_stats, "evasion") * 0.03))
	if base_eva >= 1.0:
		base_eva *= 0.03
	merged["evasion"] = base_eva + float(mods.get("bonus_evasion", 0.0))

	var base_crit_chance: float = float(merged.get("crit_chance", 0.05 + CombatResolver.get_attribute_value(base_stats, "critical_chance") * 0.03))
	if base_crit_chance >= 1.0:
		base_crit_chance = 0.05 + base_crit_chance * 0.03
	merged["crit_chance"] = base_crit_chance + float(mods.get("bonus_crit_chance", 0.0))

	var base_crit_dmg: float = float(merged.get("crit_damage", CombatResolver.get_attribute_value(base_stats, "critical_damage") * 0.15))
	merged["crit_damage"] = base_crit_dmg + float(mods.get("bonus_crit_damage", 0.0))

	var base_atk_spd: float = float(merged.get("attack_speed", 1.0))
	merged["attack_speed"] = base_atk_spd + float(mods.get("bonus_attack_speed", 0.0))

	merged["passive_modifiers"] = mods
	return merged
