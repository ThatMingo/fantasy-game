class_name CombatTypes
extends RefCounted
## Combat data structures and starter catalogs for weapons, Active Abilities,
## Status Effects, Damage Packets, and Ability / Cooperative Ability Synergies.


class WeaponDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var weapon_category: String = "sword"
	var combat_category: Terms.CombatCategory = Terms.CombatCategory.MELEE
	var damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL
	var base_damage: float = 10.0
	var attack_speed: float = 1.0
	var attack_range: float = 2.0
	var rarity: Terms.GearRarity = Terms.GearRarity.COMMON
	var max_upgrade_levels: int = 1
	var upgrade_level: int = 0
	var equipment_passive_effect: String = ""
	var accent_color: Color = Color.WHITE
	var description: String = ""


class AbilityDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var combat_category: Terms.CombatCategory = Terms.CombatCategory.MELEE
	var damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL
	var is_healing: bool = false
	var is_passive: bool = false
	var compatible_weapon_categories: Array[String] = []
	var cooldown: float = 4.0
	var mana_cost: float = 12.0
	var stamina_cost: float = 0.0
	var base_power: float = 18.0
	var radius: float = 3.0
	var range_distance: float = 6.0
	var applies_status: bool = false
	var status_type: Terms.StatusEffectType = Terms.StatusEffectType.SLOW
	var status_duration: float = 4.0
	var status_magnitude: float = 0.35
	var max_level: int = 4
	var final_form_description: String = ""
	var accent_color: Color = Color.WHITE
	var description: String = ""


class StatusInstance extends RefCounted:
	var effect_type: Terms.StatusEffectType = Terms.StatusEffectType.POISON
	var duration: float = 4.0
	var remaining: float = 4.0
	var magnitude: float = 3.0
	var source_player_id: int = -1

	func _init(
		p_type: Terms.StatusEffectType = Terms.StatusEffectType.POISON,
		p_duration: float = 4.0,
		p_magnitude: float = 3.0,
		p_source_player_id: int = -1
	) -> void:
		effect_type = p_type
		duration = p_duration
		remaining = p_duration
		magnitude = p_magnitude
		source_player_id = p_source_player_id


class DamagePacket extends RefCounted:
	var attacker_id: int = -1
	var attacker_team: Terms.Team = Terms.Team.PLAYERS
	var combat_category: Terms.CombatCategory = Terms.CombatCategory.MELEE
	var damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL
	var base_amount: float = 10.0
	var crit_chance: float = 0.05
	var crit_multiplier: float = 2.0
	var knockback: Vector3 = Vector3.ZERO
	var status_effects: Array[StatusInstance] = []
	var allow_friendly_fire: bool = false
	var is_healing: bool = false
	var source_ability_id: String = ""
	var hit_position: Vector3 = Vector3.ZERO


class DamageResult extends RefCounted:
	var final_amount: float = 0.0
	var was_crit: bool = false
	var was_evaded: bool = false
	var was_blocked: bool = false
	var was_parried: bool = false
	var was_friendly_blocked: bool = false
	var damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL
	var is_healing: bool = false
	var target_downed: bool = false
	var hit_position: Vector3 = Vector3.ZERO


class SynergyDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var ability_a: String = ""
	var ability_b: String = ""
	var is_cooperative: bool = false
	var combat_category: Terms.CombatCategory = Terms.CombatCategory.MAGIC
	var damage_type: Terms.DamageType = Terms.DamageType.FIRE
	var bonus_damage: float = 28.0
	var radius: float = 4.5
	var combo_window_seconds: float = 2.5
	var accent_color: Color = Color(1.0, 0.56, 0.22)
	var description: String = ""


static var _weapons_cache: Dictionary = {}
static var _abilities_cache: Dictionary = {}
static var _synergies_cache: Array[SynergyDef] = []


static func _ensure_weapons() -> void:
	if not _weapons_cache.is_empty():
		return

	var ember_blade: WeaponDef = WeaponDef.new()
	ember_blade.id = "ember_blade"
	ember_blade.display_name = "Ember Blade"
	ember_blade.weapon_category = "sword"
	ember_blade.combat_category = Terms.CombatCategory.MELEE
	ember_blade.damage_type = Terms.DamageType.FIRE
	ember_blade.base_damage = 14.0
	ember_blade.attack_speed = 1.15
	ember_blade.attack_range = 2.3
	ember_blade.rarity = Terms.GearRarity.UNCOMMON
	ember_blade.max_upgrade_levels = 2
	ember_blade.accent_color = Color(1.0, 0.48, 0.20)
	ember_blade.description = "A warm hearth-forged blade whose swings trail ember sparks."
	_weapons_cache[ember_blade.id] = ember_blade

	var oak_sword: WeaponDef = WeaponDef.new()
	oak_sword.id = "oak_sword"
	oak_sword.display_name = "Oak Sword"
	oak_sword.weapon_category = "sword"
	oak_sword.combat_category = Terms.CombatCategory.MELEE
	oak_sword.damage_type = Terms.DamageType.PHYSICAL
	oak_sword.base_damage = 13.0
	oak_sword.attack_speed = 1.25
	oak_sword.attack_range = 2.2
	oak_sword.rarity = Terms.GearRarity.COMMON
	oak_sword.max_upgrade_levels = 1
	oak_sword.accent_color = Color(0.76, 0.62, 0.42)
	oak_sword.description = "A dependable Adventurers' Guild training sword carved from iron-oak."
	_weapons_cache[oak_sword.id] = oak_sword

	var gale_staff: WeaponDef = WeaponDef.new()
	gale_staff.id = "gale_staff"
	gale_staff.display_name = "Gale Staff"
	gale_staff.weapon_category = "staff"
	gale_staff.combat_category = Terms.CombatCategory.MAGIC
	gale_staff.damage_type = Terms.DamageType.WIND
	gale_staff.base_damage = 12.0
	gale_staff.attack_speed = 1.10
	gale_staff.attack_range = 8.0
	gale_staff.rarity = Terms.GearRarity.UNCOMMON
	gale_staff.max_upgrade_levels = 2
	gale_staff.accent_color = Color(0.52, 0.90, 0.72)
	gale_staff.description = "A carved willow staff that sends crisp bolts of rushing wind."
	_weapons_cache[gale_staff.id] = gale_staff

	var hunters_bow: WeaponDef = WeaponDef.new()
	hunters_bow.id = "hunters_bow"
	hunters_bow.display_name = "Hunter's Bow"
	hunters_bow.weapon_category = "bow"
	hunters_bow.combat_category = Terms.CombatCategory.RANGED
	hunters_bow.damage_type = Terms.DamageType.PHYSICAL
	hunters_bow.base_damage = 13.0
	hunters_bow.attack_speed = 1.15
	hunters_bow.attack_range = 11.0
	hunters_bow.rarity = Terms.GearRarity.COMMON
	hunters_bow.max_upgrade_levels = 1
	hunters_bow.accent_color = Color(0.72, 0.52, 0.32)
	hunters_bow.description = "A nimble shortbow built for fast movement through meadow clearings."
	_weapons_cache[hunters_bow.id] = hunters_bow


static func _ensure_abilities() -> void:
	if not _abilities_cache.is_empty():
		return

	var flame_arc: AbilityDef = AbilityDef.new()
	flame_arc.id = "flame_arc"
	flame_arc.display_name = "Flame Arc"
	flame_arc.combat_category = Terms.CombatCategory.MELEE
	flame_arc.damage_type = Terms.DamageType.FIRE
	flame_arc.compatible_weapon_categories = ["sword"]
	flame_arc.cooldown = 3.5
	flame_arc.mana_cost = 14.0
	flame_arc.base_power = 24.0
	flame_arc.radius = 3.2
	flame_arc.range_distance = 3.2
	flame_arc.max_level = 4
	flame_arc.final_form_description = "Leaves a blazing crescent trail that scorches enemies twice."
	flame_arc.accent_color = Color(1.0, 0.45, 0.18)
	flame_arc.description = "Sweep your blade in a wide fiery crescent."
	_abilities_cache[flame_arc.id] = flame_arc

	var whirl_dash: AbilityDef = AbilityDef.new()
	whirl_dash.id = "whirl_dash"
	whirl_dash.display_name = "Whirl Dash"
	whirl_dash.combat_category = Terms.CombatCategory.MELEE
	whirl_dash.damage_type = Terms.DamageType.WIND
	whirl_dash.compatible_weapon_categories = ["sword"]
	whirl_dash.cooldown = 4.0
	whirl_dash.mana_cost = 0.0
	whirl_dash.stamina_cost = 18.0
	whirl_dash.base_power = 18.0
	whirl_dash.radius = 2.6
	whirl_dash.range_distance = 5.5
	whirl_dash.max_level = 4
	whirl_dash.final_form_description = "Spin through foes with a vacuum gust that pulls targets inward."
	whirl_dash.accent_color = Color(0.58, 0.94, 0.72)
	whirl_dash.description = "Spin forward in a swift cyclone slash."
	_abilities_cache[whirl_dash.id] = whirl_dash

	var gale_gust: AbilityDef = AbilityDef.new()
	gale_gust.id = "gale_gust"
	gale_gust.display_name = "Gale Gust"
	gale_gust.combat_category = Terms.CombatCategory.MAGIC
	gale_gust.damage_type = Terms.DamageType.WIND
	gale_gust.compatible_weapon_categories = []
	gale_gust.cooldown = 3.5
	gale_gust.mana_cost = 12.0
	gale_gust.base_power = 20.0
	gale_gust.radius = 3.6
	gale_gust.range_distance = 8.5
	gale_gust.max_level = 4
	gale_gust.final_form_description = "Launches a surging whirlwind that knocks back enemies and fans allies' flames."
	gale_gust.accent_color = Color(0.50, 0.92, 0.78)
	gale_gust.description = "Unleash a surging gust of wind that damages and pushes back foes."
	_abilities_cache[gale_gust.id] = gale_gust

	var mending_bloom: AbilityDef = AbilityDef.new()
	mending_bloom.id = "mending_bloom"
	mending_bloom.display_name = "Mending Bloom"
	mending_bloom.combat_category = Terms.CombatCategory.MAGIC
	mending_bloom.damage_type = Terms.DamageType.WATER
	mending_bloom.is_healing = true
	mending_bloom.compatible_weapon_categories = []
	mending_bloom.cooldown = 6.0
	mending_bloom.mana_cost = 18.0
	mending_bloom.base_power = 26.0
	mending_bloom.radius = 4.5
	mending_bloom.range_distance = 4.5
	mending_bloom.applies_status = true
	mending_bloom.status_type = Terms.StatusEffectType.HEALING_OVER_TIME
	mending_bloom.status_duration = 5.0
	mending_bloom.status_magnitude = 4.0
	mending_bloom.max_level = 4
	mending_bloom.final_form_description = "Creates a radiant meadow ring that restores Health over Time to all nearby friends."
	mending_bloom.accent_color = Terms.healing_color()
	mending_bloom.description = "Bloom warm restorative magic, healing nearby allies and granting Healing over Time."
	_abilities_cache[mending_bloom.id] = mending_bloom

	var frost_lance: AbilityDef = AbilityDef.new()
	frost_lance.id = "frost_lance"
	frost_lance.display_name = "Frost Lance"
	frost_lance.combat_category = Terms.CombatCategory.RANGED
	frost_lance.damage_type = Terms.DamageType.ICE
	frost_lance.compatible_weapon_categories = []
	frost_lance.cooldown = 4.0
	frost_lance.mana_cost = 15.0
	frost_lance.base_power = 22.0
	frost_lance.radius = 1.8
	frost_lance.range_distance = 11.0
	frost_lance.applies_status = true
	frost_lance.status_type = Terms.StatusEffectType.SLOW
	frost_lance.status_duration = 4.0
	frost_lance.status_magnitude = 0.35
	frost_lance.max_level = 4
	frost_lance.final_form_description = "Pierces targets in a line and leaves chilled frost crystals."
	frost_lance.accent_color = Color(0.55, 0.90, 1.0)
	frost_lance.description = "Hurl a crisp shard of ice that damages and inflicts Slow."
	_abilities_cache[frost_lance.id] = frost_lance


static func _ensure_synergies() -> void:
	if not _synergies_cache.is_empty():
		return

	var ember_cyclone: SynergyDef = SynergyDef.new()
	ember_cyclone.id = "ember_cyclone"
	ember_cyclone.display_name = "Ember Cyclone"
	ember_cyclone.ability_a = "flame_arc"
	ember_cyclone.ability_b = "whirl_dash"
	ember_cyclone.is_cooperative = false
	ember_cyclone.combat_category = Terms.CombatCategory.MELEE
	ember_cyclone.damage_type = Terms.DamageType.FIRE
	ember_cyclone.bonus_damage = 34.0
	ember_cyclone.radius = 4.2
	ember_cyclone.combo_window_seconds = 0.2
	ember_cyclone.accent_color = Color(1.0, 0.50, 0.20)
	ember_cyclone.description = "Ability Synergy: Spin in a blazing whirlwind that ignites nearby foes."
	_synergies_cache.append(ember_cyclone)

	var blazing_tempest: SynergyDef = SynergyDef.new()
	blazing_tempest.id = "blazing_tempest"
	blazing_tempest.display_name = "Blazing Tempest"
	blazing_tempest.ability_a = "flame_arc"
	blazing_tempest.ability_b = "gale_gust"
	blazing_tempest.is_cooperative = true
	blazing_tempest.combat_category = Terms.CombatCategory.MAGIC
	blazing_tempest.damage_type = Terms.DamageType.FIRE
	blazing_tempest.bonus_damage = 42.0
	blazing_tempest.radius = 5.4
	blazing_tempest.combo_window_seconds = 2.5
	blazing_tempest.accent_color = Color(1.0, 0.62, 0.22)
	blazing_tempest.description = "Cooperative Ability Synergy: Wind fans Fire into a roaring Blazing Tempest."
	_synergies_cache.append(blazing_tempest)

	var rime_squall: SynergyDef = SynergyDef.new()
	rime_squall.id = "rime_squall"
	rime_squall.display_name = "Rime Squall"
	rime_squall.ability_a = "frost_lance"
	rime_squall.ability_b = "gale_gust"
	rime_squall.is_cooperative = true
	rime_squall.combat_category = Terms.CombatCategory.MAGIC
	rime_squall.damage_type = Terms.DamageType.ICE
	rime_squall.bonus_damage = 36.0
	rime_squall.radius = 5.0
	rime_squall.combo_window_seconds = 2.5
	rime_squall.accent_color = Color(0.58, 0.92, 1.0)
	rime_squall.description = "Cooperative Ability Synergy: Ice and Wind erupt into a chilling Rime Squall."
	_synergies_cache.append(rime_squall)


static func get_weapon(weapon_id: String) -> WeaponDef:
	_ensure_weapons()
	if _weapons_cache.has(weapon_id):
		var found: WeaponDef = _weapons_cache[weapon_id]
		return found
	return null


static func get_all_weapons() -> Array[WeaponDef]:
	_ensure_weapons()
	var result: Array[WeaponDef] = []
	for key: String in _weapons_cache.keys():
		var w: WeaponDef = _weapons_cache[key]
		result.append(w)
	return result


static func get_ability(ability_id: String) -> AbilityDef:
	_ensure_abilities()
	if _abilities_cache.has(ability_id):
		var found: AbilityDef = _abilities_cache[ability_id]
		return found
	return null


static func get_all_abilities() -> Array[AbilityDef]:
	_ensure_abilities()
	var result: Array[AbilityDef] = []
	for key: String in _abilities_cache.keys():
		var a: AbilityDef = _abilities_cache[key]
		result.append(a)
	return result


static func get_synergies() -> Array[SynergyDef]:
	_ensure_synergies()
	return _synergies_cache.duplicate()


static func find_synergy(ability_a: String, ability_b: String, cooperative: bool) -> SynergyDef:
	_ensure_synergies()
	for syn: SynergyDef in _synergies_cache:
		if syn.is_cooperative != cooperative:
			continue
		var direct_match: bool = (syn.ability_a == ability_a and syn.ability_b == ability_b)
		var reverse_match: bool = (syn.ability_a == ability_b and syn.ability_b == ability_a)
		if direct_match or reverse_match:
			return syn
	return null


static func is_weapon_compatible(weapon_id: String, ability_id: String) -> bool:
	var ability: AbilityDef = get_ability(ability_id)
	if ability == null:
		return false
	if ability.compatible_weapon_categories.is_empty():
		return true
	var weapon: WeaponDef = get_weapon(weapon_id)
	if weapon == null:
		return false
	return weapon.weapon_category in ability.compatible_weapon_categories
