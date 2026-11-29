class_name LootTable
extends RefCounted
## Rarity-weighted loot generator for enemies, chests, secrets, and bosses.
## Regular enemies drop gear occasionally (~18%) to avoid ground clutter, while
## chests/secrets/bosses are primary sources of gear, materials, and Reroll Tokens.
## Godlike gear is vastly rarer (~0.4% chest/boss exceptional drop).

const ENEMY_GEAR_DROP_CHANCE: float = 0.18
const ELITE_GEAR_DROP_CHANCE: float = 0.35
const CHEST_REROLL_TOKEN_CHANCE: float = 0.25
const SECRET_CHEST_REROLL_TOKEN_CHANCE: float = 0.55
const BOSS_REROLL_TOKEN_CHANCE: float = 0.70

const MATERIAL_IDS: Array[String] = [
	"iron_ingot",
	"oak_timber",
	"briar_fiber",
	"meadow_herb",
	"ember_shard",
	"moon_thread",
]

const RARE_MATERIAL_IDS: Array[String] = [
	"ember_shard",
	"moon_thread",
	"star_ore",
]


static func get_rarity_weights(source_type: String) -> Dictionary:
	match source_type:
		"enemy":
			return {
				Terms.GearRarity.COMMON: 0.60,
				Terms.GearRarity.UNCOMMON: 0.27,
				Terms.GearRarity.RARE: 0.10,
				Terms.GearRarity.EPIC: 0.025,
				Terms.GearRarity.LEGENDARY: 0.005,
				Terms.GearRarity.GODLIKE: 0.0,
			}
		"elite":
			return {
				Terms.GearRarity.COMMON: 0.32,
				Terms.GearRarity.UNCOMMON: 0.36,
				Terms.GearRarity.RARE: 0.22,
				Terms.GearRarity.EPIC: 0.08,
				Terms.GearRarity.LEGENDARY: 0.019,
				Terms.GearRarity.GODLIKE: 0.001,
			}
		"chest":
			return {
				Terms.GearRarity.COMMON: 0.26,
				Terms.GearRarity.UNCOMMON: 0.35,
				Terms.GearRarity.RARE: 0.24,
				Terms.GearRarity.EPIC: 0.11,
				Terms.GearRarity.LEGENDARY: 0.036,
				Terms.GearRarity.GODLIKE: 0.004,
			}
		"secret_chest":
			return {
				Terms.GearRarity.COMMON: 0.10,
				Terms.GearRarity.UNCOMMON: 0.28,
				Terms.GearRarity.RARE: 0.34,
				Terms.GearRarity.EPIC: 0.20,
				Terms.GearRarity.LEGENDARY: 0.074,
				Terms.GearRarity.GODLIKE: 0.006,
			}
		"boss":
			return {
				Terms.GearRarity.COMMON: 0.0,
				Terms.GearRarity.UNCOMMON: 0.18,
				Terms.GearRarity.RARE: 0.38,
				Terms.GearRarity.EPIC: 0.30,
				Terms.GearRarity.LEGENDARY: 0.132,
				Terms.GearRarity.GODLIKE: 0.008,
			}
	return get_rarity_weights("chest")


static func roll_rarity(source_type: String = "chest", rng: RandomNumberGenerator = null) -> Terms.GearRarity:
	var weights: Dictionary = get_rarity_weights(source_type)
	var total: float = 0.0
	for k: Variant in weights.keys():
		total += float(weights[k])
	var r: float = (rng.randf() if rng != null else randf()) * total
	var accum: float = 0.0
	var ordered: Array[Terms.GearRarity] = [
		Terms.GearRarity.COMMON,
		Terms.GearRarity.UNCOMMON,
		Terms.GearRarity.RARE,
		Terms.GearRarity.EPIC,
		Terms.GearRarity.LEGENDARY,
		Terms.GearRarity.GODLIKE,
	]
	for rar: Terms.GearRarity in ordered:
		accum += float(weights.get(rar, 0.0))
		if r <= accum:
			return rar
	return Terms.GearRarity.COMMON


static func roll_gear_item(
	source_type: String = "chest",
	forced_rarity: int = -1,
	rng: RandomNumberGenerator = null
) -> GearItem:
	var templates: Array[String] = GearItem.get_template_ids(false)
	var idx: int = rng.randi_range(0, templates.size() - 1) if rng != null else randi_range(0, templates.size() - 1)
	var tmpl_id: String = templates[idx]
	var rar: Terms.GearRarity = (forced_rarity as Terms.GearRarity) if forced_rarity >= 0 else roll_rarity(source_type, rng)
	return GearItem.create_from_template(tmpl_id, int(rar), -1, rng)


static func roll_enemy_drop(
	enemy_tier: String = "regular",
	zone_level: int = 1,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var is_elite: bool = (enemy_tier == "elite")
	var drop_chance: float = ELITE_GEAR_DROP_CHANCE if is_elite else ENEMY_GEAR_DROP_CHANCE
	var gold: int = (rng.randi_range(8, 16) if rng != null else randi_range(8, 16)) * maxi(1, zone_level)
	if is_elite:
		gold = int(round(float(gold) * 2.2))

	var materials: Dictionary = {}
	var mat_roll: float = rng.randf() if rng != null else randf()
	if is_elite or mat_roll < 0.65:
		var mat_idx: int = rng.randi_range(0, 3) if rng != null else randi_range(0, 3)
		var mat_id: String = MATERIAL_IDS[mat_idx]
		materials[mat_id] = 2 if is_elite else 1

	var gear_items: Array[GearItem] = []
	var gear_roll: float = rng.randf() if rng != null else randf()
	if gear_roll < drop_chance:
		var source_key: String = "elite" if is_elite else "enemy"
		gear_items.append(roll_gear_item(source_key, -1, rng))

	return {
		"source": "enemy",
		"enemy_tier": enemy_tier,
		"gold": gold,
		"xp": (36 if is_elite else 14) * maxi(1, zone_level),
		"materials": materials,
		"gear": gear_items,
		"reroll_tokens": 0,
	}


static func roll_chest_loot(
	chest_tier: String = "standard",
	zone_level: int = 1,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var is_secret: bool = (chest_tier == "secret")
	var source_key: String = "secret_chest" if is_secret else "chest"
	var gold_min: int = 35 if is_secret else 18
	var gold_max: int = 65 if is_secret else 34
	var gold: int = (rng.randi_range(gold_min, gold_max) if rng != null else randi_range(gold_min, gold_max)) * maxi(1, zone_level)

	var materials: Dictionary = {}
	var mat_count: int = 2 if is_secret else 1
	for _i: int in range(mat_count + 1):
		var m_idx: int = rng.randi_range(0, MATERIAL_IDS.size() - 1) if rng != null else randi_range(0, MATERIAL_IDS.size() - 1)
		var mat_id: String = MATERIAL_IDS[m_idx]
		materials[mat_id] = int(materials.get(mat_id, 0)) + (rng.randi_range(1, 3) if rng != null else randi_range(1, 3))

	var gear_items: Array[GearItem] = []
	gear_items.append(roll_gear_item(source_key, -1, rng))
	if is_secret:
		gear_items.append(roll_gear_item(source_key, -1, rng))

	# Occasional purely cosmetic item from chests
	var cosmetic_roll: float = rng.randf() if rng != null else randf()
	if cosmetic_roll < (0.25 if is_secret else 0.12):
		var cosmetics: Array[String] = ["crimson_scarf", "meadow_straw_hat", "explorer_backpack", "owl_feather_cap"]
		var c_idx: int = rng.randi_range(0, cosmetics.size() - 1) if rng != null else randi_range(0, cosmetics.size() - 1)
		gear_items.append(GearItem.create_cosmetic(cosmetics[c_idx]))

	var token_chance: float = SECRET_CHEST_REROLL_TOKEN_CHANCE if is_secret else CHEST_REROLL_TOKEN_CHANCE
	var token_roll: float = rng.randf() if rng != null else randf()
	var tokens: int = 1 if token_roll < token_chance else 0

	return {
		"source": source_key,
		"chest_tier": chest_tier,
		"gold": gold,
		"xp": (45 if is_secret else 24) * maxi(1, zone_level),
		"materials": materials,
		"gear": gear_items,
		"reroll_tokens": tokens,
	}


static func roll_boss_loot(
	boss_id: String = "",
	is_story_first_clear: bool = true,
	zone_level: int = 1,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var gold: int = (rng.randi_range(75, 120) if rng != null else randi_range(75, 120)) * maxi(1, zone_level)
	var materials: Dictionary = {
		"iron_ingot": 3,
		"ember_shard": 2,
		"moon_thread": 2,
	}
	var gear_items: Array[GearItem] = []
	var guaranteed_count: int = 2 if is_story_first_clear else 1
	for _i: int in range(guaranteed_count):
		gear_items.append(roll_gear_item("boss", -1, rng))

	var token_roll: float = rng.randf() if rng != null else randf()
	var tokens: int = 1 if (is_story_first_clear or token_roll < BOSS_REROLL_TOKEN_CHANCE) else 0

	return {
		"source": "boss",
		"boss_id": boss_id,
		"gold": gold,
		"xp": (120 if is_story_first_clear else 70) * maxi(1, zone_level),
		"materials": materials,
		"gear": gear_items,
		"reroll_tokens": tokens,
	}


static func grant_loot_bundle(profile: RefCounted, bundle: Dictionary, inv_mgr: InventoryManager = null) -> Dictionary:
	if profile == null:
		return {"gold": 0, "xp": 0, "reroll_tokens": 0, "materials": {}, "gear_added": 0, "gear_overflow": 0}
	var mgr: InventoryManager = inv_mgr if inv_mgr != null else InventoryManager.new()
	var gold: int = int(bundle.get("gold", 0))
	var xp: int = int(bundle.get("xp", 0))
	var tokens: int = int(bundle.get("reroll_tokens", 0))
	profile.set("gold", int(profile.get("gold")) + gold)
	if xp > 0:
		if ResourceLoader.exists("res://scripts/progression/character_progression.gd"):
			var prog_script: GDScript = load("res://scripts/progression/character_progression.gd") as GDScript
			if prog_script != null:
				prog_script.call("grant_xp", profile, xp)
			else:
				profile.set("xp", int(profile.get("xp")) + xp)
		else:
			profile.set("xp", int(profile.get("xp")) + xp)
	profile.set("reroll_tokens", int(profile.get("reroll_tokens")) + tokens)

	var mats_added: Dictionary = {}
	var raw_mats: Dictionary = bundle.get("materials", {}) as Dictionary
	for m_key: Variant in raw_mats.keys():
		var m_id: String = str(m_key)
		var count: int = int(raw_mats[m_key])
		if count > 0:
			mgr.add_material(profile, m_id, count)
			mats_added[m_id] = count

	var added_count: int = 0
	var overflow_count: int = 0
	var gear_list: Array = bundle.get("gear", []) as Array
	for g_val: Variant in gear_list:
		var item: GearItem = g_val as GearItem
		if item == null and g_val is Dictionary:
			item = GearItem.from_dict(g_val as Dictionary)
		if item != null:
			if mgr.add_item(profile, item):
				added_count += 1
			else:
				overflow_count += 1

	return {
		"gold": gold,
		"xp": xp,
		"reroll_tokens": tokens,
		"materials": mats_added,
		"gear_added": added_count,
		"gear_overflow": overflow_count,
	}
