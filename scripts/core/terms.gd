class_name Terms
extends RefCounted
## Official glossary enums, physics layer constants, and display/color helpers
## aligned with design/terms.md and design/gameplay-spec.md.

enum CombatCategory {
	MELEE,
	RANGED,
	MAGIC,
}

enum DamageType {
	PHYSICAL,
	FIRE,
	WATER,
	ICE,
	EARTH,
	WIND,
	LIGHTNING,
}

enum StatusEffectType {
	POISON,
	SLOW,
	CONFUSION,
	HEALING_OVER_TIME,
}

enum GearRarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
	GODLIKE,
}

enum ZoneId {
	MAIN_ZONE,
	SUNLIT_MEADOW,
}

enum SubzoneId {
	NONE,
	SUNLIT_PLAZA,
	CANAL_TERRACE,
	ADVENTURERS_GATE,
	CARAVAN_CAMP,
	COLLAPSED_STATUE,
	BRIAR_OVERLOOK,
}

enum DifficultyMode {
	NORMAL,
}

enum SpeciesId {
	FOX,
	BEAR,
	CAT,
	RABBIT,
	BADGER,
	OWL,
	BOAR,
	STAG,
}

enum SprintMode {
	HOLD,
	TOGGLE,
}

enum DamageNumberMode {
	ALL,
	CRITS_ONLY,
	OFF,
}

enum HudLayoutMode {
	FULL,
	MINIMAL,
}

enum Team {
	PLAYERS = 0,
	ENEMIES = 1,
	NEUTRAL = 2,
}

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_ENEMY: int = 4
const LAYER_HURTBOX: int = 8
const LAYER_HITBOX: int = 16
const LAYER_INTERACTABLE: int = 32

const ATTRIBUTE_KEYS: Array[String] = [
	"strength",
	"defense",
	"attack_speed",
	"evasion",
	"critical_chance",
	"critical_damage",
	"stamina",
	"mana",
	"health",
	"fire",
	"water",
	"ice",
	"earth",
	"wind",
	"lightning",
]


static func combat_category_name(category: CombatCategory) -> String:
	match category:
		CombatCategory.MELEE:
			return "Melee"
		CombatCategory.RANGED:
			return "Ranged"
		CombatCategory.MAGIC:
			return "Magic"
	return "Melee"


static func damage_type_name(damage_type: DamageType) -> String:
	match damage_type:
		DamageType.PHYSICAL:
			return "Physical"
		DamageType.FIRE:
			return "Fire"
		DamageType.WATER:
			return "Water"
		DamageType.ICE:
			return "Ice"
		DamageType.EARTH:
			return "Earth"
		DamageType.WIND:
			return "Wind"
		DamageType.LIGHTNING:
			return "Lightning"
	return "Physical"


static func damage_type_color(damage_type: DamageType) -> Color:
	match damage_type:
		DamageType.PHYSICAL:
			return Color(0.95, 0.94, 0.90)
		DamageType.FIRE:
			return Color(1.0, 0.45, 0.20)
		DamageType.WATER:
			return Color(0.28, 0.65, 0.98)
		DamageType.ICE:
			return Color(0.55, 0.90, 1.0)
		DamageType.EARTH:
			return Color(0.76, 0.56, 0.34)
		DamageType.WIND:
			return Color(0.58, 0.94, 0.72)
		DamageType.LIGHTNING:
			return Color(1.0, 0.88, 0.28)
	return Color.WHITE


static func healing_color() -> Color:
	return Color(0.38, 0.92, 0.48)


static func status_effect_name(status_type: StatusEffectType) -> String:
	match status_type:
		StatusEffectType.POISON:
			return "Poison"
		StatusEffectType.SLOW:
			return "Slow"
		StatusEffectType.CONFUSION:
			return "Confusion"
		StatusEffectType.HEALING_OVER_TIME:
			return "Healing over Time"
	return "Status Effect"


static func status_effect_color(status_type: StatusEffectType) -> Color:
	match status_type:
		StatusEffectType.POISON:
			return Color(0.58, 0.86, 0.28)
		StatusEffectType.SLOW:
			return Color(0.52, 0.82, 0.98)
		StatusEffectType.CONFUSION:
			return Color(0.84, 0.48, 0.94)
		StatusEffectType.HEALING_OVER_TIME:
			return Color(0.42, 0.94, 0.56)
	return Color.WHITE


static func gear_rarity_name(rarity: GearRarity) -> String:
	match rarity:
		GearRarity.COMMON:
			return "Common"
		GearRarity.UNCOMMON:
			return "Uncommon"
		GearRarity.RARE:
			return "Rare"
		GearRarity.EPIC:
			return "Epic"
		GearRarity.LEGENDARY:
			return "Legendary"
		GearRarity.GODLIKE:
			return "Godlike"
	return "Common"


static func gear_rarity_color(rarity: GearRarity) -> Color:
	match rarity:
		GearRarity.COMMON:
			return Color(0.82, 0.82, 0.82)
		GearRarity.UNCOMMON:
			return Color(0.36, 0.84, 0.44)
		GearRarity.RARE:
			return Color(0.32, 0.62, 0.98)
		GearRarity.EPIC:
			return Color(0.72, 0.42, 0.96)
		GearRarity.LEGENDARY:
			return Color(0.98, 0.64, 0.18)
		GearRarity.GODLIKE:
			return Color(1.0, 0.88, 0.34)
	return Color.WHITE


static func gear_rarity_baseline_upgrades(rarity: GearRarity) -> int:
	match rarity:
		GearRarity.COMMON:
			return 1
		GearRarity.UNCOMMON:
			return 2
		GearRarity.RARE:
			return 3
		GearRarity.EPIC:
			return 4
		GearRarity.LEGENDARY:
			return 5
		GearRarity.GODLIKE:
			return 6
	return 1


static func zone_name(zone_id: ZoneId) -> String:
	match zone_id:
		ZoneId.MAIN_ZONE:
			return "Main Zone"
		ZoneId.SUNLIT_MEADOW:
			return "Sunlit Meadow"
	return "Zone"


static func subzone_name(subzone_id: SubzoneId) -> String:
	match subzone_id:
		SubzoneId.NONE:
			return ""
		SubzoneId.SUNLIT_PLAZA:
			return "Sunlit Plaza"
		SubzoneId.CANAL_TERRACE:
			return "Canal Terrace"
		SubzoneId.ADVENTURERS_GATE:
			return "Adventurers' Gate"
		SubzoneId.CARAVAN_CAMP:
			return "Caravan Camp"
		SubzoneId.COLLAPSED_STATUE:
			return "Collapsed Statue"
		SubzoneId.BRIAR_OVERLOOK:
			return "Briar Overlook"
	return ""


static func species_name(species_id: SpeciesId) -> String:
	match species_id:
		SpeciesId.FOX:
			return "Fox"
		SpeciesId.BEAR:
			return "Bear"
		SpeciesId.CAT:
			return "Cat"
		SpeciesId.RABBIT:
			return "Rabbit"
		SpeciesId.BADGER:
			return "Badger"
		SpeciesId.OWL:
			return "Owl"
		SpeciesId.BOAR:
			return "Boar"
		SpeciesId.STAG:
			return "Stag"
	return "Fox"


static func species_default_color(species_id: SpeciesId) -> Color:
	match species_id:
		SpeciesId.FOX:
			return Color(0.92, 0.48, 0.22)
		SpeciesId.BEAR:
			return Color(0.54, 0.36, 0.24)
		SpeciesId.CAT:
			return Color(0.42, 0.74, 0.70)
		SpeciesId.RABBIT:
			return Color(0.88, 0.82, 0.76)
		SpeciesId.BADGER:
			return Color(0.45, 0.46, 0.50)
		SpeciesId.OWL:
			return Color(0.74, 0.62, 0.48)
		SpeciesId.BOAR:
			return Color(0.48, 0.34, 0.28)
		SpeciesId.STAG:
			return Color(0.68, 0.46, 0.28)
	return Color.WHITE


static func difficulty_name(mode: DifficultyMode) -> String:
	match mode:
		DifficultyMode.NORMAL:
			return "Normal"
	return "Normal"


static func sprint_mode_name(mode: SprintMode) -> String:
	match mode:
		SprintMode.HOLD:
			return "Hold"
		SprintMode.TOGGLE:
			return "Toggle"
	return "Hold"


static func damage_number_mode_name(mode: DamageNumberMode) -> String:
	match mode:
		DamageNumberMode.ALL:
			return "All damage"
		DamageNumberMode.CRITS_ONLY:
			return "Critical hits only"
		DamageNumberMode.OFF:
			return "Off"
	return "All damage"


static func hud_layout_name(mode: HudLayoutMode) -> String:
	match mode:
		HudLayoutMode.FULL:
			return "Full"
		HudLayoutMode.MINIMAL:
			return "Minimal"
	return "Full"


static func attribute_display_name(attribute_key: String) -> String:
	match attribute_key:
		"strength":
			return "Strength"
		"defense":
			return "Defense"
		"attack_speed":
			return "Attack Speed"
		"evasion":
			return "Evasion"
		"critical_chance":
			return "Critical Chance"
		"critical_damage":
			return "Critical Damage"
		"stamina":
			return "Stamina"
		"mana":
			return "Mana"
		"health":
			return "Health"
		"fire":
			return "Fire"
		"water":
			return "Water"
		"ice":
			return "Ice"
		"earth":
			return "Earth"
		"wind":
			return "Wind"
		"lightning":
			return "Lightning"
	return attribute_key.capitalize()
