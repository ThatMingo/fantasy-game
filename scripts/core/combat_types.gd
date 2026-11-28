class_name CombatTypes
extends RefCounted
## Combat data structures and catalogs for weapons, Active/Passive Abilities,
## Status Effects, Elemental Reactions, Damage Packets, and Ability Synergies.


class WeaponDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var weapon_category: Terms.WeaponCategory = Terms.WeaponCategory.SWORD
	var combat_category: Terms.CombatCategory = Terms.CombatCategory.MELEE
	var damage_type: Terms.DamageType = Terms.DamageType.PHYSICAL
	var base_damage: float = 10.0
	var attack_speed: float = 1.0
	var attack_range: float = 2.0
	var heavy_stamina_cost: float = 20.0
	var heavy_damage_mult: float = 1.65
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
	var required_weapon_categories: Array[int] = []
	var requires_staff: bool = false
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
	var level_scaling_per_rank: float = 0.22
	var final_form_name: String = ""
	var final_form_desc: String = ""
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


class ElementalReactionDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var element_a: Terms.DamageType = Terms.DamageType.FIRE
	var element_b: Terms.DamageType = Terms.DamageType.WATER
	var damage_type: Terms.DamageType = Terms.DamageType.FIRE
	var bonus_damage: float = 14.0
	var radius: float = 3.5
	var applies_status: bool = false
	var status_type: Terms.StatusEffectType = Terms.StatusEffectType.SLOW
	var status_duration: float = 3.0
	var status_magnitude: float = 0.35
	var accent_color: Color = Color(0.88, 0.92, 0.98)
	var description: String = ""


static var _weapons_cache: Dictionary = {}
static var _abilities_cache: Dictionary = {}
static var _synergies_cache: Array[SynergyDef] = []
static var _reactions_cache: Array[ElementalReactionDef] = []


static func _register_weapon(
	id: String,
	display_name: String,
	weapon_category: Terms.WeaponCategory,
	combat_category: Terms.CombatCategory,
	damage_type: Terms.DamageType,
	base_damage: float,
	attack_speed: float,
	attack_range: float,
	rarity: Terms.GearRarity,
	max_upgrades: int,
	accent_color: Color,
	description: String,
	heavy_stamina: float = 20.0,
	heavy_mult: float = 1.65,
	passive_effect: String = ""
) -> void:
	var w: WeaponDef = WeaponDef.new()
	w.id = id
	w.display_name = display_name
	w.weapon_category = weapon_category
	w.combat_category = combat_category
	w.damage_type = damage_type
	w.base_damage = base_damage
	w.attack_speed = attack_speed
	w.attack_range = attack_range
	w.heavy_stamina_cost = heavy_stamina
	w.heavy_damage_mult = heavy_mult
	w.rarity = rarity
	w.max_upgrade_levels = max_upgrades
	w.equipment_passive_effect = passive_effect
	w.accent_color = accent_color
	w.description = description
	_weapons_cache[id] = w


static func _ensure_weapons() -> void:
	if not _weapons_cache.is_empty():
		return

	# Swords (Melee)
	_register_weapon(
		"ember_blade",
		"Ember Blade",
		Terms.WeaponCategory.SWORD,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.FIRE,
		14.0,
		1.15,
		2.3,
		Terms.GearRarity.UNCOMMON,
		2,
		Color(1.0, 0.48, 0.20),
		"A warm hearth-forged blade whose swings trail ember sparks.",
		18.0,
		1.65
	)
	_register_weapon(
		"oak_sword",
		"Oak Sword",
		Terms.WeaponCategory.SWORD,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.PHYSICAL,
		13.0,
		1.25,
		2.2,
		Terms.GearRarity.COMMON,
		1,
		Color(0.76, 0.62, 0.42),
		"A dependable Adventurers' Guild training sword carved from iron-oak.",
		16.0,
		1.60
	)

	# Greatswords (Melee)
	_register_weapon(
		"iron_greatsword",
		"Iron Greatsword",
		Terms.WeaponCategory.GREATSWORD,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.PHYSICAL,
		20.0,
		0.82,
		2.9,
		Terms.GearRarity.COMMON,
		2,
		Color(0.70, 0.73, 0.78),
		"A broad two-handed blade built for sweeping, heavy cleaves.",
		26.0,
		1.85
	)
	_register_weapon(
		"frostbite_greatsword",
		"Frostbite Greatsword",
		Terms.WeaponCategory.GREATSWORD,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.ICE,
		22.0,
		0.85,
		3.0,
		Terms.GearRarity.RARE,
		3,
		Color(0.54, 0.88, 1.0),
		"A rime-tempered greatsword that leaves frost trails on heavy swings.",
		26.0,
		1.90,
		"Rime Cleave: Heavy swings chill nearby foes."
	)

	# Daggers (Melee)
	_register_weapon(
		"shadow_dagger",
		"Shadow Dagger",
		Terms.WeaponCategory.DAGGER,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.PHYSICAL,
		10.0,
		1.60,
		1.8,
		Terms.GearRarity.UNCOMMON,
		2,
		Color(0.56, 0.54, 0.68),
		"Twin-balanced quicksteel blade favoring rapid strikes and nimble footwork.",
		14.0,
		1.55
	)
	_register_weapon(
		"venom_dagger",
		"Venom Dagger",
		Terms.WeaponCategory.DAGGER,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.EARTH,
		11.0,
		1.55,
		1.8,
		Terms.GearRarity.RARE,
		3,
		Color(0.52, 0.82, 0.34),
		"A mossy forest dirk coated in briar-herb venom.",
		14.0,
		1.60,
		"Briar Tip: Critical hits may inflict Poison."
	)

	# Spears (Melee)
	_register_weapon(
		"sun_spear",
		"Sun Spear",
		Terms.WeaponCategory.SPEAR,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.FIRE,
		15.0,
		1.08,
		3.1,
		Terms.GearRarity.UNCOMMON,
		2,
		Color(0.98, 0.72, 0.28),
		"A gilded halberd-spear with long reach and sunlit warmth.",
		20.0,
		1.70
	)
	_register_weapon(
		"storm_pike",
		"Storm Pike",
		Terms.WeaponCategory.SPEAR,
		Terms.CombatCategory.MELEE,
		Terms.DamageType.LIGHTNING,
		16.0,
		1.05,
		3.2,
		Terms.GearRarity.RARE,
		3,
		Color(0.98, 0.88, 0.32),
		"A copper-threaded longpike humming with gathered stormcharge.",
		22.0,
		1.75
	)

	# Bows (Ranged)
	_register_weapon(
		"hunters_bow",
		"Hunter's Bow",
		Terms.WeaponCategory.BOW,
		Terms.CombatCategory.RANGED,
		Terms.DamageType.PHYSICAL,
		13.0,
		1.15,
		11.0,
		Terms.GearRarity.COMMON,
		1,
		Color(0.72, 0.52, 0.32),
		"A nimble shortbow built for fast movement through meadow clearings.",
		18.0,
		1.65
	)
	_register_weapon(
		"frost_longbow",
		"Frost Longbow",
		Terms.WeaponCategory.BOW,
		Terms.CombatCategory.RANGED,
		Terms.DamageType.ICE,
		16.0,
		1.05,
		13.0,
		Terms.GearRarity.RARE,
		3,
		Color(0.56, 0.90, 1.0),
		"A pale yew longbow that looses frost-tipped arrows across wide clearings.",
		20.0,
		1.75
	)

	# Crossbows (Ranged)
	_register_weapon(
		"iron_crossbow",
		"Iron Crossbow",
		Terms.WeaponCategory.CROSSBOW,
		Terms.CombatCategory.RANGED,
		Terms.DamageType.PHYSICAL,
		18.0,
		0.88,
		12.0,
		Terms.GearRarity.UNCOMMON,
		2,
		Color(0.62, 0.64, 0.68),
		"A sturdy cranked arbalest firing high-impact bolts.",
		22.0,
		1.80
	)

	# Staves, Wands, and Grimoires (Magic)
	_register_weapon(
		"gale_staff",
		"Gale Staff",
		Terms.WeaponCategory.STAFF,
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.WIND,
		12.0,
		1.10,
		8.0,
		Terms.GearRarity.UNCOMMON,
		2,
		Color(0.52, 0.90, 0.72),
		"A carved willow staff that sends crisp bolts of rushing wind.",
		18.0,
		1.60
	)
	_register_weapon(
		"tide_wand",
		"Tide Wand",
		Terms.WeaponCategory.WAND,
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.WATER,
		11.0,
		1.35,
		8.5,
		Terms.GearRarity.UNCOMMON,
		2,
		Color(0.30, 0.68, 0.98),
		"A sea-glass wand channeling swift ripples of living water.",
		16.0,
		1.55
	)
	_register_weapon(
		"thunder_grimoire",
		"Thunder Grimoire",
		Terms.WeaponCategory.GRIMOIRE,
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.LIGHTNING,
		15.0,
		1.02,
		9.5,
		Terms.GearRarity.RARE,
		3,
		Color(1.0, 0.86, 0.28),
		"A brass-bound spellbook whose pages crackle with chained sparks.",
		20.0,
		1.70,
		"Static Margin: Spell casts lightly refresh Mana."
	)


static func _ensure_abilities() -> void:
	if not _abilities_cache.is_empty():
		return

	# --- 10 Active Abilities (preserving existing 5 untouched in gameplay IDs/stats) ---
	var flame_arc: AbilityDef = AbilityDef.new()
	flame_arc.id = "flame_arc"
	flame_arc.display_name = "Flame Arc"
	flame_arc.combat_category = Terms.CombatCategory.MELEE
	flame_arc.damage_type = Terms.DamageType.FIRE
	flame_arc.compatible_weapon_categories = ["sword"]
	flame_arc.required_weapon_categories = [
		int(Terms.WeaponCategory.SWORD),
		int(Terms.WeaponCategory.GREATSWORD),
		int(Terms.WeaponCategory.DAGGER),
	]
	flame_arc.cooldown = 3.5
	flame_arc.mana_cost = 14.0
	flame_arc.base_power = 24.0
	flame_arc.radius = 3.2
	flame_arc.range_distance = 3.2
	flame_arc.max_level = 4
	flame_arc.level_scaling_per_rank = 0.24
	flame_arc.final_form_name = "Searing Crescent"
	flame_arc.final_form_desc = "Leaves a blazing crescent trail that scorches enemies twice."
	flame_arc.final_form_description = flame_arc.final_form_desc
	flame_arc.accent_color = Color(1.0, 0.45, 0.18)
	flame_arc.description = "Sweep your blade in a wide fiery crescent."
	_abilities_cache[flame_arc.id] = flame_arc

	var whirl_dash: AbilityDef = AbilityDef.new()
	whirl_dash.id = "whirl_dash"
	whirl_dash.display_name = "Whirl Dash"
	whirl_dash.combat_category = Terms.CombatCategory.MELEE
	whirl_dash.damage_type = Terms.DamageType.WIND
	whirl_dash.compatible_weapon_categories = ["sword"]
	whirl_dash.required_weapon_categories = [
		int(Terms.WeaponCategory.SWORD),
		int(Terms.WeaponCategory.GREATSWORD),
		int(Terms.WeaponCategory.DAGGER),
		int(Terms.WeaponCategory.SPEAR),
	]
	whirl_dash.cooldown = 4.0
	whirl_dash.mana_cost = 0.0
	whirl_dash.stamina_cost = 18.0
	whirl_dash.base_power = 18.0
	whirl_dash.radius = 2.6
	whirl_dash.range_distance = 5.5
	whirl_dash.max_level = 4
	whirl_dash.level_scaling_per_rank = 0.22
	whirl_dash.final_form_name = "Vortex Gale"
	whirl_dash.final_form_desc = "Spin through foes with a vacuum gust that pulls targets inward."
	whirl_dash.final_form_description = whirl_dash.final_form_desc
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
	gale_gust.level_scaling_per_rank = 0.22
	gale_gust.final_form_name = "Tempest Surge"
	gale_gust.final_form_desc = "Launches a surging whirlwind that knocks back enemies and fans allies' flames."
	gale_gust.final_form_description = gale_gust.final_form_desc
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
	mending_bloom.level_scaling_per_rank = 0.22
	mending_bloom.final_form_name = "Radiant Sanctuary"
	mending_bloom.final_form_desc = "Creates a radiant meadow ring that restores Health over Time to all nearby friends."
	mending_bloom.final_form_description = mending_bloom.final_form_desc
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
	frost_lance.level_scaling_per_rank = 0.22
	frost_lance.final_form_name = "Glacial Spire"
	frost_lance.final_form_desc = "Pierces targets in a line and leaves chilled frost crystals."
	frost_lance.final_form_description = frost_lance.final_form_desc
	frost_lance.accent_color = Color(0.55, 0.90, 1.0)
	frost_lance.description = "Hurl a crisp shard of ice that damages and inflicts Slow."
	_abilities_cache[frost_lance.id] = frost_lance

	var stone_slam: AbilityDef = AbilityDef.new()
	stone_slam.id = "stone_slam"
	stone_slam.display_name = "Stone Slam"
	stone_slam.combat_category = Terms.CombatCategory.MELEE
	stone_slam.damage_type = Terms.DamageType.EARTH
	stone_slam.required_weapon_categories = [
		int(Terms.WeaponCategory.SWORD),
		int(Terms.WeaponCategory.GREATSWORD),
		int(Terms.WeaponCategory.SPEAR),
	]
	stone_slam.cooldown = 4.5
	stone_slam.mana_cost = 0.0
	stone_slam.stamina_cost = 22.0
	stone_slam.base_power = 26.0
	stone_slam.radius = 3.5
	stone_slam.range_distance = 3.5
	stone_slam.applies_status = true
	stone_slam.status_type = Terms.StatusEffectType.SLOW
	stone_slam.status_duration = 3.0
	stone_slam.status_magnitude = 0.30
	stone_slam.max_level = 5
	stone_slam.level_scaling_per_rank = 0.20
	stone_slam.final_form_name = "Tectonic Rupture"
	stone_slam.final_form_desc = "Shatters the earth in a wider tremor that briefly staggers heavy foes."
	stone_slam.final_form_description = stone_slam.final_form_desc
	stone_slam.accent_color = Terms.damage_type_color(Terms.DamageType.EARTH)
	stone_slam.description = "Drive your melee weapon down to raise a shockwave of earth."
	_abilities_cache[stone_slam.id] = stone_slam

	var piercing_volley: AbilityDef = AbilityDef.new()
	piercing_volley.id = "piercing_volley"
	piercing_volley.display_name = "Piercing Volley"
	piercing_volley.combat_category = Terms.CombatCategory.RANGED
	piercing_volley.damage_type = Terms.DamageType.PHYSICAL
	piercing_volley.required_weapon_categories = [
		int(Terms.WeaponCategory.BOW),
		int(Terms.WeaponCategory.CROSSBOW),
	]
	piercing_volley.cooldown = 4.0
	piercing_volley.mana_cost = 0.0
	piercing_volley.stamina_cost = 18.0
	piercing_volley.base_power = 23.0
	piercing_volley.radius = 2.2
	piercing_volley.range_distance = 12.0
	piercing_volley.max_level = 4
	piercing_volley.level_scaling_per_rank = 0.22
	piercing_volley.final_form_name = "Starfall Fan"
	piercing_volley.final_form_desc = "Fires a five-arrow fan with bonus critical chance."
	piercing_volley.final_form_description = piercing_volley.final_form_desc
	piercing_volley.accent_color = Color(0.92, 0.84, 0.62)
	piercing_volley.description = "Loose a swift fanned volley of precision arrows or bolts."
	_abilities_cache[piercing_volley.id] = piercing_volley

	var spark_bolt: AbilityDef = AbilityDef.new()
	spark_bolt.id = "spark_bolt"
	spark_bolt.display_name = "Spark Bolt"
	spark_bolt.combat_category = Terms.CombatCategory.MAGIC
	spark_bolt.damage_type = Terms.DamageType.LIGHTNING
	spark_bolt.requires_staff = false
	spark_bolt.cooldown = 3.0
	spark_bolt.mana_cost = 12.0
	spark_bolt.base_power = 21.0
	spark_bolt.radius = 2.0
	spark_bolt.range_distance = 10.5
	spark_bolt.max_level = 5
	spark_bolt.level_scaling_per_rank = 0.20
	spark_bolt.final_form_name = "Chain Arc"
	spark_bolt.final_form_desc = "Arcs lightning between up to three nearby targets."
	spark_bolt.final_form_description = spark_bolt.final_form_desc
	spark_bolt.accent_color = Terms.damage_type_color(Terms.DamageType.LIGHTNING)
	spark_bolt.description = "Hand-cast a snapping bolt of lightning toward your target."
	_abilities_cache[spark_bolt.id] = spark_bolt

	var tidal_wave: AbilityDef = AbilityDef.new()
	tidal_wave.id = "tidal_wave"
	tidal_wave.display_name = "Tidal Wave"
	tidal_wave.combat_category = Terms.CombatCategory.MAGIC
	tidal_wave.damage_type = Terms.DamageType.WATER
	tidal_wave.requires_staff = true
	tidal_wave.cooldown = 5.0
	tidal_wave.mana_cost = 18.0
	tidal_wave.base_power = 25.0
	tidal_wave.radius = 4.0
	tidal_wave.range_distance = 8.0
	tidal_wave.applies_status = true
	tidal_wave.status_type = Terms.StatusEffectType.SLOW
	tidal_wave.status_duration = 3.5
	tidal_wave.status_magnitude = 0.30
	tidal_wave.max_level = 4
	tidal_wave.level_scaling_per_rank = 0.24
	tidal_wave.final_form_name = "Deluge Surge"
	tidal_wave.final_form_desc = "Calls a towering crest that washes back enemies and drenches the area."
	tidal_wave.final_form_description = tidal_wave.final_form_desc
	tidal_wave.accent_color = Terms.damage_type_color(Terms.DamageType.WATER)
	tidal_wave.description = "Channel a staff-cast wave of rushing water that slows and pushes foes."
	_abilities_cache[tidal_wave.id] = tidal_wave

	var shadow_lunge: AbilityDef = AbilityDef.new()
	shadow_lunge.id = "shadow_lunge"
	shadow_lunge.display_name = "Briar Lunge"
	shadow_lunge.combat_category = Terms.CombatCategory.MELEE
	shadow_lunge.damage_type = Terms.DamageType.PHYSICAL
	shadow_lunge.required_weapon_categories = [
		int(Terms.WeaponCategory.SWORD),
		int(Terms.WeaponCategory.DAGGER),
		int(Terms.WeaponCategory.SPEAR),
	]
	shadow_lunge.cooldown = 3.5
	shadow_lunge.mana_cost = 0.0
	shadow_lunge.stamina_cost = 16.0
	shadow_lunge.base_power = 20.0
	shadow_lunge.radius = 2.0
	shadow_lunge.range_distance = 6.0
	shadow_lunge.applies_status = true
	shadow_lunge.status_type = Terms.StatusEffectType.POISON
	shadow_lunge.status_duration = 4.0
	shadow_lunge.status_magnitude = 3.5
	shadow_lunge.max_level = 3
	shadow_lunge.level_scaling_per_rank = 0.25
	shadow_lunge.final_form_name = "Viper Thrust"
	shadow_lunge.final_form_desc = "Dash-strike with guaranteed critical accuracy on poisoned targets."
	shadow_lunge.final_form_description = shadow_lunge.final_form_desc
	shadow_lunge.accent_color = Terms.status_effect_color(Terms.StatusEffectType.POISON)
	shadow_lunge.description = "Dart forward with a venomous thrust that inflicts Poison."
	_abilities_cache[shadow_lunge.id] = shadow_lunge

	# --- 10 Passive Abilities ---
	_register_passive(
		"iron_heart",
		"Iron Heart",
		Terms.CombatCategory.MELEE,
		Terms.DamageType.PHYSICAL,
		3,
		"Increases Defense and maximum Health.",
		"Unbreakable Bastion: Grants brief damage resistance after blocking.",
		Color(0.76, 0.78, 0.82)
	)
	_register_passive(
		"swift_stride",
		"Swift Stride",
		Terms.CombatCategory.RANGED,
		Terms.DamageType.WIND,
		3,
		"Improves movement speed and Stamina recovery.",
		"Windrunner: Dodging grants a brief burst of movement speed.",
		Color(0.58, 0.94, 0.72)
	)
	_register_passive(
		"ember_soul",
		"Ember Soul",
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.FIRE,
		4,
		"Boosts Fire damage and ignites basic attacks with extra warmth.",
		"Hearthfire Aura: Fire abilities deal bonus splash damage.",
		Terms.damage_type_color(Terms.DamageType.FIRE)
	)
	_register_passive(
		"keen_eye",
		"Keen Eye",
		Terms.CombatCategory.RANGED,
		Terms.DamageType.PHYSICAL,
		4,
		"Increases Critical Chance and Critical Damage.",
		"Deadeye Focus: Critical hits restore a small amount of Stamina.",
		Color(0.98, 0.82, 0.36)
	)
	_register_passive(
		"arcane_wellspring",
		"Arcane Wellspring",
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.WATER,
		4,
		"Increases maximum Mana and passive Mana regeneration.",
		"Overflowing Font: Casting an Active Ability lowers the other slot's cooldown.",
		Terms.damage_type_color(Terms.DamageType.WATER)
	)
	_register_passive(
		"living_bark",
		"Living Bark",
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.EARTH,
		3,
		"Increases Health Regeneration per second.",
		"Heartwood Bloom: Doubles Health Regeneration while standing still.",
		Color(0.46, 0.86, 0.44)
	)
	_register_passive(
		"nimble_reflex",
		"Nimble Reflex",
		Terms.CombatCategory.MELEE,
		Terms.DamageType.WIND,
		3,
		"Increases Evasion and widens the Parry timing window.",
		"Counterstep: Successful Parries restore Mana and Stamina.",
		Color(0.68, 0.88, 0.96)
	)
	_register_passive(
		"frost_ward",
		"Frost Ward",
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.ICE,
		4,
		"Increases Ice damage and slows attackers who strike you in melee.",
		"Glacial Armor: Periodically pulses a chilling ring around you.",
		Terms.damage_type_color(Terms.DamageType.ICE)
	)
	_register_passive(
		"storm_cadence",
		"Storm Cadence",
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.LIGHTNING,
		5,
		"Increases Attack Speed and Lightning damage.",
		"Tempest Rhythm: Every fourth basic attack crackles with bonus Lightning.",
		Terms.damage_type_color(Terms.DamageType.LIGHTNING)
	)
	_register_passive(
		"companions_bond",
		"Companion's Bond",
		Terms.CombatCategory.MAGIC,
		Terms.DamageType.WATER,
		3,
		"Speeds up ally revives and boosts Cooperative Ability Synergy damage.",
		"Shared Hearth: Healing Potions also restore a portion of nearby allies' Health.",
		Terms.healing_color()
	)


static func _register_passive(
	id: String,
	display_name: String,
	combat_category: Terms.CombatCategory,
	damage_type: Terms.DamageType,
	max_level: int,
	description: String,
	final_form_desc: String,
	accent_color: Color
) -> void:
	var p: AbilityDef = AbilityDef.new()
	p.id = id
	p.display_name = display_name
	p.combat_category = combat_category
	p.damage_type = damage_type
	p.is_passive = true
	p.cooldown = 0.0
	p.mana_cost = 0.0
	p.stamina_cost = 0.0
	p.base_power = 1.0
	p.max_level = clampi(max_level, 3, 5)
	p.level_scaling_per_rank = 0.25
	p.final_form_name = display_name + " Ascendant"
	p.final_form_desc = final_form_desc
	p.final_form_description = final_form_desc
	p.accent_color = accent_color
	p.description = description
	_abilities_cache[id] = p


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

	var seismic_cinder: SynergyDef = SynergyDef.new()
	seismic_cinder.id = "seismic_cinder"
	seismic_cinder.display_name = "Seismic Cinder"
	seismic_cinder.ability_a = "flame_arc"
	seismic_cinder.ability_b = "stone_slam"
	seismic_cinder.is_cooperative = false
	seismic_cinder.combat_category = Terms.CombatCategory.MELEE
	seismic_cinder.damage_type = Terms.DamageType.FIRE
	seismic_cinder.bonus_damage = 38.0
	seismic_cinder.radius = 4.6
	seismic_cinder.combo_window_seconds = 0.2
	seismic_cinder.accent_color = Color(0.96, 0.48, 0.22)
	seismic_cinder.description = "Ability Synergy: Erupt molten stone shards across the shockwave."
	_synergies_cache.append(seismic_cinder)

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

	var storm_surge: SynergyDef = SynergyDef.new()
	storm_surge.id = "storm_surge"
	storm_surge.display_name = "Storm Surge"
	storm_surge.ability_a = "tidal_wave"
	storm_surge.ability_b = "spark_bolt"
	storm_surge.is_cooperative = true
	storm_surge.combat_category = Terms.CombatCategory.MAGIC
	storm_surge.damage_type = Terms.DamageType.LIGHTNING
	storm_surge.bonus_damage = 40.0
	storm_surge.radius = 5.2
	storm_surge.combo_window_seconds = 2.5
	storm_surge.accent_color = Color(0.98, 0.88, 0.32)
	storm_surge.description = "Cooperative Ability Synergy: Electrifies rushing water to shock all caught foes."
	_synergies_cache.append(storm_surge)


static func _ensure_reactions() -> void:
	if not _reactions_cache.is_empty():
		return

	_register_reaction(
		"steam_cloud",
		"Steam Cloud",
		Terms.DamageType.FIRE,
		Terms.DamageType.WATER,
		Terms.DamageType.FIRE,
		14.0,
		4.0,
		true,
		Terms.StatusEffectType.CONFUSION,
		3.0,
		1.0,
		Color(0.86, 0.92, 0.96),
		"Fire meets Water, blanketing enemies in disorienting steam."
	)
	_register_reaction(
		"electro_surge",
		"Electro-Surge",
		Terms.DamageType.WATER,
		Terms.DamageType.LIGHTNING,
		Terms.DamageType.LIGHTNING,
		18.0,
		4.2,
		false,
		Terms.StatusEffectType.SLOW,
		0.0,
		0.0,
		Color(0.74, 0.90, 1.0),
		"Water conducts Lightning into a crackling arc."
	)
	_register_reaction(
		"shatter_freeze",
		"Shatter Freeze",
		Terms.DamageType.WATER,
		Terms.DamageType.ICE,
		Terms.DamageType.ICE,
		16.0,
		3.5,
		true,
		Terms.StatusEffectType.SLOW,
		4.0,
		0.45,
		Color(0.62, 0.94, 1.0),
		"Water crystallizes with Ice, deeply chilling nearby foes."
	)
	_register_reaction(
		"flare_surge",
		"Flare Surge",
		Terms.DamageType.FIRE,
		Terms.DamageType.WIND,
		Terms.DamageType.FIRE,
		17.0,
		4.5,
		false,
		Terms.StatusEffectType.SLOW,
		0.0,
		0.0,
		Color(1.0, 0.62, 0.24),
		"Wind fans Fire into a swift, wide flare."
	)
	_register_reaction(
		"molten_crust",
		"Molten Crust",
		Terms.DamageType.EARTH,
		Terms.DamageType.FIRE,
		Terms.DamageType.EARTH,
		19.0,
		3.2,
		true,
		Terms.StatusEffectType.SLOW,
		3.0,
		0.30,
		Color(0.94, 0.44, 0.18),
		"Earth and Fire fuse into heavy molten slag."
	)
	_register_reaction(
		"brittle_shatter",
		"Brittle Shatter",
		Terms.DamageType.ICE,
		Terms.DamageType.EARTH,
		Terms.DamageType.PHYSICAL,
		20.0,
		3.4,
		false,
		Terms.StatusEffectType.SLOW,
		0.0,
		0.0,
		Color(0.76, 0.86, 0.92),
		"Earth shatters frozen surfaces in a burst of sharp stone."
	)


static func _register_reaction(
	id: String,
	display_name: String,
	element_a: Terms.DamageType,
	element_b: Terms.DamageType,
	damage_type: Terms.DamageType,
	bonus_damage: float,
	radius: float,
	applies_status: bool,
	status_type: Terms.StatusEffectType,
	status_duration: float,
	status_magnitude: float,
	accent_color: Color,
	description: String
) -> void:
	var r: ElementalReactionDef = ElementalReactionDef.new()
	r.id = id
	r.display_name = display_name
	r.element_a = element_a
	r.element_b = element_b
	r.damage_type = damage_type
	r.bonus_damage = bonus_damage
	r.radius = radius
	r.applies_status = applies_status
	r.status_type = status_type
	r.status_duration = status_duration
	r.status_magnitude = status_magnitude
	r.accent_color = accent_color
	r.description = description
	_reactions_cache.append(r)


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


static func get_active_abilities() -> Array[AbilityDef]:
	_ensure_abilities()
	var result: Array[AbilityDef] = []
	for key: String in _abilities_cache.keys():
		var a: AbilityDef = _abilities_cache[key]
		if not a.is_passive:
			result.append(a)
	return result


static func get_passive_abilities() -> Array[AbilityDef]:
	_ensure_abilities()
	var result: Array[AbilityDef] = []
	for key: String in _abilities_cache.keys():
		var a: AbilityDef = _abilities_cache[key]
		if a.is_passive:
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


static func get_elemental_reactions() -> Array[ElementalReactionDef]:
	_ensure_reactions()
	return _reactions_cache.duplicate()


static func find_elemental_reaction(elem_a: Terms.DamageType, elem_b: Terms.DamageType) -> ElementalReactionDef:
	_ensure_reactions()
	for reaction: ElementalReactionDef in _reactions_cache:
		var direct: bool = (reaction.element_a == elem_a and reaction.element_b == elem_b)
		var reverse: bool = (reaction.element_a == elem_b and reaction.element_b == elem_a)
		if direct or reverse:
			return reaction
	return null


static func is_weapon_compatible(weapon_id: String, ability_id: String) -> bool:
	var ability: AbilityDef = get_ability(ability_id)
	if ability == null:
		return false
	if ability.is_passive:
		return true
	var weapon: WeaponDef = get_weapon(weapon_id)
	if weapon == null:
		return false
	if ability.requires_staff and not Terms.is_magic_weapon_category(weapon.weapon_category):
		return false
	if not ability.required_weapon_categories.is_empty():
		return int(weapon.weapon_category) in ability.required_weapon_categories
	if not ability.compatible_weapon_categories.is_empty():
		var cat_key: String = Terms.weapon_category_key(weapon.weapon_category)
		return cat_key in ability.compatible_weapon_categories
	return true
