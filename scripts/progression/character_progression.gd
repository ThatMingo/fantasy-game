class_name CharacterProgression
extends RefCounted
## Character creation drafts, weapon-ability compatibility, XP/level progression,
## Main-Zone stat redistribution, free species-changing shop, and derived stats.

const STARTING_STAT_POINTS: int = 10
const STORY_ARC_1_LEVEL_CAP: int = 20
const MAX_CHARACTER_SLOTS: int = 5
const MAX_PARTY_PLAYERS: int = 4
const ABILITY_ROLL_LEVELS: Array[int] = [3, 6, 9, 12, 15, 18]

const STARTER_WEAPON_IDS: Array[String] = [
	"oak_sword",
	"ember_blade",
	"iron_greatsword",
	"shadow_dagger",
	"sun_spear",
	"hunters_bow",
	"iron_crossbow",
	"gale_staff",
	"tide_wand",
]

static var _level_cap_override: int = STORY_ARC_1_LEVEL_CAP


class CreationDraft extends RefCounted:
	var slot_index: int = 0
	var display_name: String = "Adventurer"
	var species: Terms.SpeciesId = Terms.SpeciesId.FOX
	var weapon_id: String = ""
	var active_ability_id: String = ""
	var passive_ability_id: String = ""
	var attributes: Dictionary = {}
	var is_ready: bool = false
	var last_warning: String = ""
	var cleared_incompatible_ability: String = ""

	func _init(p_slot: int = 0) -> void:
		slot_index = clampi(p_slot, 0, MAX_CHARACTER_SLOTS - 1)
		display_name = "Adventurer %d" % (slot_index + 1)
		var available_species: Array[Terms.SpeciesId] = CharacterProgression.get_initial_species()
		if not available_species.is_empty():
			species = available_species[slot_index % available_species.size()]
		attributes = CharacterProgression.create_default_attributes()

	func set_display_name(new_name: String) -> bool:
		if is_ready:
			return false
		var trimmed: String = new_name.strip_edges()
		if trimmed.is_empty():
			return false
		display_name = trimmed
		return true

	func set_species(new_species: Terms.SpeciesId) -> bool:
		if is_ready:
			return false
		if not (new_species in CharacterProgression.get_initial_species()):
			return false
		species = new_species
		return true

	func set_weapon(new_weapon_id: String) -> bool:
		if is_ready:
			return false
		if not CharacterProgression.is_starter_weapon(new_weapon_id):
			return false
		weapon_id = new_weapon_id
		cleared_incompatible_ability = ""
		last_warning = ""

		if not active_ability_id.is_empty() and not CharacterProgression.is_ability_selectable(weapon_id, active_ability_id):
			var cleared_def: CombatTypes.AbilityDef = CombatTypes.get_ability(active_ability_id)
			var cleared_name: String = cleared_def.display_name if cleared_def != null else active_ability_id
			cleared_incompatible_ability = active_ability_id
			active_ability_id = ""
			last_warning = "%s is incompatible with the selected weapon and was cleared." % cleared_name

		if not passive_ability_id.is_empty() and not CharacterProgression.is_ability_selectable(weapon_id, passive_ability_id):
			if cleared_incompatible_ability.is_empty():
				cleared_incompatible_ability = passive_ability_id
			passive_ability_id = ""
		return true

	func set_active_ability(ability_id: String) -> bool:
		if is_ready:
			return false
		if weapon_id.is_empty():
			last_warning = "Select a starting weapon first."
			return false
		var ability: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
		if ability == null or ability.is_passive:
			return false
		if not CharacterProgression.is_ability_selectable(weapon_id, ability_id):
			var weapon_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(weapon_id)
			var w_name: String = weapon_def.display_name if weapon_def != null else weapon_id
			last_warning = "%s cannot be used with %s." % [ability.display_name, w_name]
			return false
		active_ability_id = ability_id
		cleared_incompatible_ability = ""
		last_warning = ""
		return true

	func set_passive_ability(ability_id: String) -> bool:
		if is_ready:
			return false
		var ability: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
		if ability == null or not ability.is_passive:
			return false
		if not weapon_id.is_empty() and not CharacterProgression.is_ability_selectable(weapon_id, ability_id):
			return false
		passive_ability_id = ability_id
		return true

	func get_allocated_points_total() -> int:
		var total: int = 0
		for key: String in Terms.ATTRIBUTE_KEYS:
			total += maxi(0, int(attributes.get(key, 0)))
		return total

	func get_remaining_stat_points() -> int:
		return STARTING_STAT_POINTS - get_allocated_points_total()

	func adjust_attribute(attr_key: String, delta: int) -> bool:
		if is_ready:
			return false
		if not (attr_key in Terms.ATTRIBUTE_KEYS):
			return false
		var current_val: int = int(attributes.get(attr_key, 0))
		var target_val: int = current_val + delta
		if target_val < 0:
			return false
		if delta > 0 and get_remaining_stat_points() < delta:
			return false
		attributes[attr_key] = target_val
		return true

	func set_attribute(attr_key: String, value: int) -> bool:
		var current_val: int = int(attributes.get(attr_key, 0))
		return adjust_attribute(attr_key, value - current_val)

	func reset_attributes() -> bool:
		if is_ready:
			return false
		for key: String in Terms.ATTRIBUTE_KEYS:
			attributes[key] = 0
		return true

	func apply_suggested_defaults(p_slot: int = -1) -> void:
		if is_ready:
			return
		var idx: int = slot_index if p_slot < 0 else p_slot
		var species_pool: Array[Terms.SpeciesId] = CharacterProgression.get_initial_species()
		if not species_pool.is_empty():
			species = species_pool[idx % species_pool.size()]
		reset_attributes()
		match idx % 4:
			0:
				display_name = "Pip"
				set_weapon("ember_blade")
				set_active_ability("flame_arc")
				set_passive_ability("iron_heart")
				attributes["strength"] = 3
				attributes["fire"] = 4
				attributes["wind"] = 2
				attributes["stamina"] = 1
			1:
				display_name = "Clover"
				set_weapon("gale_staff")
				set_active_ability("gale_gust")
				set_passive_ability("arcane_wellspring")
				attributes["wind"] = 4
				attributes["water"] = 2
				attributes["mana"] = 3
				attributes["critical_chance"] = 1
			2:
				display_name = "Bramble"
				set_weapon("iron_greatsword")
				set_active_ability("stone_slam")
				set_passive_ability("living_bark")
				attributes["strength"] = 4
				attributes["defense"] = 3
				attributes["health"] = 2
				attributes["earth"] = 1
			_:
				display_name = "Willow"
				set_weapon("hunters_bow")
				set_active_ability("piercing_volley")
				set_passive_ability("keen_eye")
				attributes["strength"] = 3
				attributes["attack_speed"] = 2
				attributes["critical_chance"] = 3
				attributes["evasion"] = 2

	func validate() -> Dictionary:
		var errors: Array[String] = []
		if not (species in CharacterProgression.get_initial_species()):
			errors.append("Select an unlocked playable species.")
		if weapon_id.is_empty() or not CharacterProgression.is_starter_weapon(weapon_id):
			errors.append("Select a valid starting weapon.")
		if active_ability_id.is_empty():
			errors.append("Select a starting Active Ability.")
		else:
			var act_def: CombatTypes.AbilityDef = CombatTypes.get_ability(active_ability_id)
			if act_def == null or act_def.is_passive:
				errors.append("Selected Active Ability is invalid.")
			elif not weapon_id.is_empty() and not CharacterProgression.is_ability_selectable(weapon_id, active_ability_id):
				errors.append("Selected Active Ability is incompatible with your starting weapon.")
		if passive_ability_id.is_empty():
			errors.append("Select a starting Passive Ability.")
		else:
			var pas_def: CombatTypes.AbilityDef = CombatTypes.get_ability(passive_ability_id)
			if pas_def == null or not pas_def.is_passive:
				errors.append("Selected Passive Ability is invalid.")
			elif not weapon_id.is_empty() and not CharacterProgression.is_ability_selectable(weapon_id, passive_ability_id):
				errors.append("Selected Passive Ability is incompatible with your starting weapon.")
		var total_pts: int = 0
		for key: String in Terms.ATTRIBUTE_KEYS:
			var val: int = int(attributes.get(key, 0))
			if val < 0:
				errors.append("Attribute %s cannot be negative." % key)
			total_pts += val
		if total_pts != STARTING_STAT_POINTS:
			errors.append("Allocate all %d starting Stat Points (%d remaining)." % [
				STARTING_STAT_POINTS,
				STARTING_STAT_POINTS - total_pts,
			])
		return {
			"valid": errors.is_empty(),
			"errors": errors,
		}

	func can_ready() -> bool:
		return bool(validate().get("valid", false))

	func set_ready(ready_state: bool) -> bool:
		if not ready_state:
			is_ready = false
			return true
		var check: Dictionary = validate()
		if not bool(check.get("valid", false)):
			var errs: Array = check.get("errors", []) as Array
			last_warning = str(errs[0]) if not errs.is_empty() else "Character selections are incomplete."
			is_ready = false
			return false
		last_warning = ""
		is_ready = true
		return true


static func _get_autoload(autoload_name: String) -> Node:
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		return (main_loop as SceneTree).root.get_node_or_null(autoload_name)
	return null


static func create_default_attributes() -> Dictionary:
	var attrs: Dictionary = {}
	for key: String in Terms.ATTRIBUTE_KEYS:
		attrs[key] = 0
	return attrs


static func get_level_cap() -> int:
	return maxi(1, _level_cap_override)


static func set_level_cap(new_cap: int) -> void:
	_level_cap_override = maxi(1, new_cap)


static func reset_level_cap() -> void:
	_level_cap_override = STORY_ARC_1_LEVEL_CAP


static func get_initial_species() -> Array[Terms.SpeciesId]:
	var result: Array[Terms.SpeciesId] = []
	var coop: Node = _get_autoload("CoopSession")
	if coop != null:
		var unlocked: Variant = coop.get("unlocked_species")
		if unlocked is Array:
			for sp_val: Variant in (unlocked as Array):
				var sp: Terms.SpeciesId = int(sp_val) as Terms.SpeciesId
				if not (sp in result):
					result.append(sp)
	if result.is_empty():
		result = [
			Terms.SpeciesId.FOX,
			Terms.SpeciesId.BEAR,
			Terms.SpeciesId.CAT,
			Terms.SpeciesId.RABBIT,
			Terms.SpeciesId.BADGER,
			Terms.SpeciesId.OWL,
			Terms.SpeciesId.BOAR,
			Terms.SpeciesId.STAG,
		]
	return result


static func get_starter_weapons() -> Array[CombatTypes.WeaponDef]:
	var list: Array[CombatTypes.WeaponDef] = []
	for w_id: String in STARTER_WEAPON_IDS:
		var w_def: CombatTypes.WeaponDef = CombatTypes.get_weapon(w_id)
		if w_def != null:
			list.append(w_def)
	return list


static func is_starter_weapon(weapon_id: String) -> bool:
	return weapon_id in STARTER_WEAPON_IDS and CombatTypes.get_weapon(weapon_id) != null


static func get_all_active_abilities() -> Array[CombatTypes.AbilityDef]:
	var list: Array[CombatTypes.AbilityDef] = []
	for ability: CombatTypes.AbilityDef in CombatTypes.get_all_abilities():
		if not ability.is_passive:
			list.append(ability)
	return list


static func get_all_passive_abilities() -> Array[CombatTypes.AbilityDef]:
	var list: Array[CombatTypes.AbilityDef] = []
	for ability: CombatTypes.AbilityDef in CombatTypes.get_all_abilities():
		if ability.is_passive:
			list.append(ability)
	return list


static func is_ability_selectable(weapon_id: String, ability_id: String) -> bool:
	var ability: CombatTypes.AbilityDef = CombatTypes.get_ability(ability_id)
	if ability == null:
		return false
	if ability.is_passive:
		return true
	if weapon_id.is_empty():
		return false
	return CombatTypes.is_weapon_compatible(weapon_id, ability_id)


static func get_compatible_abilities(weapon_id: String, is_passive: bool) -> Array[CombatTypes.AbilityDef]:
	var compatible: Array[CombatTypes.AbilityDef] = []
	for ability: CombatTypes.AbilityDef in CombatTypes.get_all_abilities():
		if ability.is_passive != is_passive:
			continue
		if is_ability_selectable(weapon_id, ability.id):
			compatible.append(ability)
	return compatible


static func _new_player_profile() -> Variant:
	var coop: Node = _get_autoload("CoopSession")
	if coop != null and coop.get_script() != null:
		var coop_script: GDScript = coop.get_script() as GDScript
		return coop_script.PlayerProfile.new()
	var fallback_script: GDScript = load("res://scripts/core/coop_session.gd") as GDScript
	return fallback_script.PlayerProfile.new()


static func apply_draft_to_profile(
	draft: CreationDraft,
	profile: Variant = null
) -> Variant:
	if draft == null or not draft.is_ready or not draft.can_ready():
		return null

	var target: Variant = profile
	if target == null:
		target = _new_player_profile()
		target.player_id = draft.slot_index
		target.peer_id = 1
		target.local_slot = draft.slot_index
		target.is_local = true
		target.character_slot = clampi(draft.slot_index, 0, MAX_CHARACTER_SLOTS - 1)

	target.display_name = draft.display_name
	target.species = draft.species
	target.accent_color = Terms.species_default_color(draft.species)
	target.weapon_id = draft.weapon_id
	target.carried_weapons.clear()
	target.carried_weapons.append(draft.weapon_id)
	target.active_ability_ids.clear()
	target.active_ability_ids.append(draft.active_ability_id)
	target.passive_ability_ids.clear()
	target.passive_ability_ids.append(draft.passive_ability_id)
	target.ability_library.clear()
	target.ability_library.append(draft.active_ability_id)
	target.ability_library.append(draft.passive_ability_id)
	target.ability_levels = {
		draft.active_ability_id: 1,
		draft.passive_ability_id: 1,
	}
	target.level = 1
	target.xp = 0
	target.unspent_stat_points = 0
	target.current_zone = Terms.ZoneId.MAIN_ZONE
	target.current_subzone = Terms.SubzoneId.SUNLIT_PLAZA
	target.discovered_zones.clear()
	target.discovered_zones.append(Terms.ZoneId.MAIN_ZONE)
	target.discovered_subzones.clear()
	target.discovered_subzones.append(Terms.SubzoneId.SUNLIT_PLAZA)
	target.discovered_fast_travel.clear()
	target.discovered_fast_travel.append("main_zone_gate")

	target.attributes = create_default_attributes()
	for key: String in Terms.ATTRIBUTE_KEYS:
		target.attributes[key] = maxi(0, int(draft.attributes.get(key, 0)))

	target.is_downed = false
	target.hp = target.get_effective_max_hp()
	target.stamina = target.get_effective_max_stamina()
	target.mana = target.get_effective_max_mana()
	return target


static func xp_for_next_level(level: int) -> int:
	if level >= get_level_cap():
		return 0
	return 50 + maxi(0, level - 1) * 25


static func is_ability_roll_level(level: int) -> bool:
	var cap: int = get_level_cap()
	if level >= cap:
		return false
	if level in ABILITY_ROLL_LEVELS:
		return true
	return level > STORY_ARC_1_LEVEL_CAP and (level % 3 == 0)


static func grant_xp(profile: Variant, amount: int) -> Dictionary:
	var summary: Dictionary = {
		"xp_added": 0,
		"levels_gained": 0,
		"new_level": int(profile.level) if profile != null else 1,
		"stat_points_gained": 0,
		"ability_rolls_awarded": 0,
		"reached_cap": false,
	}
	if profile == null or amount <= 0:
		return summary

	var cap: int = get_level_cap()
	if int(profile.level) >= cap:
		profile.xp = 0
		summary["new_level"] = int(profile.level)
		summary["reached_cap"] = true
		return summary

	profile.xp = int(profile.xp) + amount
	summary["xp_added"] = amount

	var world_state: Node = _get_autoload("WorldState")
	var event_bus: Node = _get_autoload("EventBus")

	while int(profile.level) < cap:
		var threshold: int = xp_for_next_level(int(profile.level))
		if threshold <= 0 or int(profile.xp) < threshold:
			break
		profile.xp = int(profile.xp) - threshold
		profile.level = int(profile.level) + 1
		profile.unspent_stat_points = int(profile.unspent_stat_points) + 1
		summary["levels_gained"] = int(summary["levels_gained"]) + 1
		summary["stat_points_gained"] = int(summary["stat_points_gained"]) + 1

		if not bool(profile.is_downed):
			profile.hp = profile.get_effective_max_hp()
			profile.stamina = profile.get_effective_max_stamina()
			profile.mana = profile.get_effective_max_mana()

		if is_ability_roll_level(int(profile.level)):
			summary["ability_rolls_awarded"] = int(summary["ability_rolls_awarded"]) + 1
			if world_state != null:
				world_state.call("award_ability_roll", int(profile.player_id), "Level %d Milestone" % int(profile.level))

		if event_bus != null:
			event_bus.emit_signal(
				"character_leveled_up",
				int(profile.player_id),
				int(profile.level),
				int(profile.unspent_stat_points)
			)

	if int(profile.level) >= cap:
		profile.xp = 0
		summary["reached_cap"] = true

	summary["new_level"] = int(profile.level)
	return summary


static func can_redistribute_stats(profile: Variant) -> bool:
	return profile != null and int(profile.current_zone) == int(Terms.ZoneId.MAIN_ZONE)


static func get_total_earned_stat_points(profile: Variant) -> int:
	if profile == null:
		return 0
	return STARTING_STAT_POINTS + maxi(0, int(profile.level) - 1)


static func redistribute_stats(profile: Variant, new_allocation: Dictionary) -> bool:
	if not can_redistribute_stats(profile):
		return false

	for raw_key: Variant in new_allocation.keys():
		var key: String = str(raw_key)
		if not (key in Terms.ATTRIBUTE_KEYS):
			return false

	var parsed: Dictionary = create_default_attributes()
	var total_points: int = 0
	for key: String in Terms.ATTRIBUTE_KEYS:
		if new_allocation.has(key):
			var raw_val: Variant = new_allocation[key]
			var val_type: int = typeof(raw_val)
			if val_type != TYPE_INT and val_type != TYPE_FLOAT:
				return false
			if val_type == TYPE_FLOAT and not is_equal_approx(float(raw_val), floor(float(raw_val))):
				return false
			var int_val: int = int(raw_val)
			if int_val < 0:
				return false
			parsed[key] = int_val
			total_points += int_val

	var max_points: int = get_total_earned_stat_points(profile)
	if total_points > max_points:
		return false

	profile.attributes = parsed
	profile.unspent_stat_points = max_points - total_points

	if not bool(profile.is_downed):
		profile.hp = profile.get_effective_max_hp()
		profile.stamina = profile.get_effective_max_stamina()
		profile.mana = profile.get_effective_max_mana()
	else:
		profile.hp = clampf(float(profile.hp), 0.0, float(profile.get_effective_max_hp()))
		profile.stamina = clampf(float(profile.stamina), 0.0, float(profile.get_effective_max_stamina()))
		profile.mana = clampf(float(profile.mana), 0.0, float(profile.get_effective_max_mana()))
	return true


static func can_change_species(profile: Variant, new_species: Terms.SpeciesId) -> bool:
	if profile == null or int(profile.current_zone) != int(Terms.ZoneId.MAIN_ZONE):
		return false
	var coop: Node = _get_autoload("CoopSession")
	if coop == null:
		return false
	return bool(coop.call("is_species_unlocked", new_species))


static func change_species(profile: Variant, new_species: Terms.SpeciesId) -> bool:
	if not can_change_species(profile, new_species):
		return false
	profile.species = new_species
	profile.accent_color = Terms.species_default_color(new_species)
	return true


static func compute_derived_stats(profile: Variant) -> Dictionary:
	if profile == null:
		return {}

	var attrs: Dictionary = (profile.attributes as Dictionary).duplicate(true)
	var str_pts: float = maxf(0.0, float(profile.get_attribute("strength")))
	var def_pts: float = maxf(0.0, float(profile.get_attribute("defense")))
	var spd_pts: float = maxf(0.0, float(profile.get_attribute("attack_speed")))
	var eva_pts: float = maxf(0.0, float(profile.get_attribute("evasion")))
	var cc_pts: float = maxf(0.0, float(profile.get_attribute("critical_chance")))
	var cd_pts: float = maxf(0.0, float(profile.get_attribute("critical_damage")))
	var fire_pts: float = maxf(0.0, float(profile.get_attribute("fire")))
	var water_pts: float = maxf(0.0, float(profile.get_attribute("water")))
	var ice_pts: float = maxf(0.0, float(profile.get_attribute("ice")))
	var earth_pts: float = maxf(0.0, float(profile.get_attribute("earth")))
	var wind_pts: float = maxf(0.0, float(profile.get_attribute("wind")))
	var lightning_pts: float = maxf(0.0, float(profile.get_attribute("lightning")))

	# Diminishing, readable scaling for non-damage attributes
	var defense_val: float = 12.0 * (def_pts / (def_pts + 12.0)) if def_pts > 0.0 else 0.0
	var attack_speed_mult: float = 1.0 + (0.65 * (spd_pts / (spd_pts + 10.0)) if spd_pts > 0.0 else 0.0)
	var evasion_chance: float = minf(0.45, 0.45 * (eva_pts / (eva_pts + 15.0))) if eva_pts > 0.0 else 0.0
	var crit_chance: float = 0.05 + (0.55 * (cc_pts / (cc_pts + 15.0)) if cc_pts > 0.0 else 0.0)
	var crit_multiplier: float = 2.0 + (1.5 * (cd_pts / (cd_pts + 12.0)) if cd_pts > 0.0 else 0.0)

	return {
		"attributes": attrs,
		# +1 base Physical/elemental damage per Stat Point
		"strength": str_pts,
		"fire": fire_pts,
		"water": water_pts,
		"ice": ice_pts,
		"earth": earth_pts,
		"wind": wind_pts,
		"lightning": lightning_pts,
		# Balanced secondary/resource stats
		"defense": defense_val,
		"attack_speed": attack_speed_mult,
		"evasion": evasion_chance,
		"crit_chance": crit_chance,
		"crit_damage": crit_multiplier,
		"max_hp": float(profile.get_effective_max_hp()),
		"max_stamina": float(profile.get_effective_max_stamina()),
		"max_mana": float(profile.get_effective_max_mana()),
		"health_regen_per_sec": float(profile.health_regen_per_sec),
	}
