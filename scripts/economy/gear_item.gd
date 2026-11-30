class_name GearItem
extends RefCounted
## Equipment, weapon, armor, accessory, and cosmetic item data model
## implementing Gear Rarity (Common -> Godlike), Gear Upgrade Levels (1-6),
## optional Equipment Passive Effects, and Stitching Shop appearance tracking.

const STAT_KEYS: Array[String] = [
	"damage",
	"strength",
	"defense",
	"attack_speed",
	"evasion",
	"critical_chance",
	"critical_damage",
	"stamina",
	"mana",
	"health",
	"health_regen",
	"fire",
	"water",
	"ice",
	"earth",
	"wind",
	"lightning",
]

var uid: String = ""
var template_id: String = ""
var display_name: String = ""
var slot: Terms.EquipmentSlot = Terms.EquipmentSlot.WEAPON
var weapon_id: String = ""
var weapon_category: Terms.WeaponCategory = Terms.WeaponCategory.SWORD
var rarity: Terms.GearRarity = Terms.GearRarity.COMMON
var upgrade_level: int = 0
var max_upgrade_level: int = 1
var base_stats: Dictionary = {}
var equipment_passive: Dictionary = {}
var appearance_id: String = ""
var original_appearance_id: String = ""
var gold_value: int = 10
var is_cosmetic_only: bool = false

static var _uid_counter: int = 0
static var _templates_cache: Dictionary = {}


func _init() -> void:
	uid = _next_uid()


static func _next_uid() -> String:
	_uid_counter += 1
	return "gear_%d_%d" % [Time.get_ticks_usec(), _uid_counter]


static func get_upgrade_bounds(p_rarity: Terms.GearRarity) -> Vector2i:
	match p_rarity:
		Terms.GearRarity.COMMON:
			return Vector2i(1, 2)
		Terms.GearRarity.UNCOMMON:
			return Vector2i(1, 3)
		Terms.GearRarity.RARE:
			return Vector2i(2, 4)
		Terms.GearRarity.EPIC:
			return Vector2i(3, 5)
		Terms.GearRarity.LEGENDARY:
			return Vector2i(4, 6)
		Terms.GearRarity.GODLIKE:
			return Vector2i(6, 6)
	return Vector2i(1, 2)


static func clamp_max_upgrade_level(p_rarity: Terms.GearRarity, requested: int) -> int:
	if p_rarity == Terms.GearRarity.GODLIKE:
		return 6
	var bounds: Vector2i = get_upgrade_bounds(p_rarity)
	return clampi(requested, bounds.x, bounds.y)


static func roll_max_upgrade_level(p_rarity: Terms.GearRarity, rng: RandomNumberGenerator = null) -> int:
	if p_rarity == Terms.GearRarity.GODLIKE:
		return 6
	var bounds: Vector2i = get_upgrade_bounds(p_rarity)
	var baseline: int = Terms.gear_rarity_baseline_upgrades(p_rarity)
	var r: float = rng.randf() if rng != null else randf()
	if r < 0.25:
		return bounds.x
	if r < 0.75:
		return clampi(baseline, bounds.x, bounds.y)
	return bounds.y


static func get_rarity_stat_multiplier(p_rarity: Terms.GearRarity) -> float:
	match p_rarity:
		Terms.GearRarity.COMMON:
			return 1.0
		Terms.GearRarity.UNCOMMON:
			return 1.35
		Terms.GearRarity.RARE:
			return 1.75
		Terms.GearRarity.EPIC:
			return 2.25
		Terms.GearRarity.LEGENDARY:
			return 2.90
		Terms.GearRarity.GODLIKE:
			# Godlike decisively supersedes Legendary in base power & ceiling.
			return 4.85
	return 1.0


static func get_rarity_badge(p_rarity: Terms.GearRarity) -> String:
	match p_rarity:
		Terms.GearRarity.COMMON:
			return "[COMMON]"
		Terms.GearRarity.UNCOMMON:
			return "[UNCOMMON]"
		Terms.GearRarity.RARE:
			return "[RARE]"
		Terms.GearRarity.EPIC:
			return "[EPIC]"
		Terms.GearRarity.LEGENDARY:
			return "[LEGENDARY]"
		Terms.GearRarity.GODLIKE:
			return "[GODLIKE ★]"
	return "[COMMON]"


static func get_rarity_value_multiplier(p_rarity: Terms.GearRarity) -> float:
	match p_rarity:
		Terms.GearRarity.COMMON:
			return 1.0
		Terms.GearRarity.UNCOMMON:
			return 1.8
		Terms.GearRarity.RARE:
			return 3.2
		Terms.GearRarity.EPIC:
			return 6.0
		Terms.GearRarity.LEGENDARY:
			return 12.0
		Terms.GearRarity.GODLIKE:
			return 30.0
	return 1.0


func enforce_upgrade_bounds() -> void:
	max_upgrade_level = clamp_max_upgrade_level(rarity, max_upgrade_level)
	upgrade_level = clampi(upgrade_level, 0, max_upgrade_level)


func can_upgrade() -> bool:
	enforce_upgrade_bounds()
	return not is_cosmetic_only and upgrade_level < max_upgrade_level


func get_upgrade_cost() -> Dictionary:
	if not can_upgrade():
		return {"gold": 0, "materials": {}}
	var next_lvl: int = upgrade_level + 1
	var rarity_factor: int = int(rarity) + 1
	var gold_cost: int = (12 + next_lvl * 10) * rarity_factor
	var materials: Dictionary = {}
	match slot:
		Terms.EquipmentSlot.WEAPON:
			materials["iron_ingot"] = maxi(1, next_lvl)
			if int(rarity) >= int(Terms.GearRarity.RARE):
				materials["ember_shard"] = maxi(1, next_lvl - 1)
		Terms.EquipmentSlot.HEAD, Terms.EquipmentSlot.CHEST, Terms.EquipmentSlot.HANDS, Terms.EquipmentSlot.FEET:
			materials["briar_fiber"] = maxi(1, next_lvl)
			materials["iron_ingot"] = maxi(1, int(ceil(float(next_lvl) * 0.5)))
		_:
			materials["moon_thread"] = maxi(1, next_lvl)
			if int(rarity) >= int(Terms.GearRarity.EPIC):
				materials["ember_shard"] = 1
	if rarity == Terms.GearRarity.GODLIKE:
		materials["star_ore"] = maxi(1, int(ceil(float(next_lvl) * 0.5)))
	return {"gold": gold_cost, "materials": materials}


func upgrade() -> bool:
	## Upgrades NEVER fail when requirements are met; gear is never lost or downgraded.
	if not can_upgrade():
		return false
	upgrade_level += 1
	gold_value = maxi(gold_value + 8 * (int(rarity) + 1), int(round(float(gold_value) * 1.18)))
	return true


func get_effective_stats() -> Dictionary:
	if is_cosmetic_only:
		return {}
	enforce_upgrade_bounds()
	var step_per_level: float = 0.22 if rarity == Terms.GearRarity.GODLIKE else 0.16
	var scale: float = 1.0 + float(upgrade_level) * step_per_level
	var effective: Dictionary = {}
	for key: Variant in base_stats.keys():
		var k: String = str(key)
		var raw_val: float = float(base_stats[key])
		if absf(raw_val) < 0.0001:
			continue
		if k in ["attack_speed", "critical_chance", "critical_damage", "health_regen"]:
			var scaled_f: float = raw_val * scale
			if upgrade_level > 0:
				scaled_f = maxf(scaled_f, raw_val + float(upgrade_level) * 0.1)
			effective[k] = snappedf(scaled_f, 0.05)
		else:
			var scaled_i: int = int(round(raw_val * scale))
			if upgrade_level > 0 and raw_val > 0.0:
				scaled_i = maxi(scaled_i, int(round(raw_val)) + upgrade_level)
			effective[k] = scaled_i
	return effective


func reset_to_original_appearance() -> void:
	if original_appearance_id.is_empty():
		original_appearance_id = template_id if not template_id.is_empty() else weapon_id
	appearance_id = original_appearance_id


func to_dict() -> Dictionary:
	enforce_upgrade_bounds()
	var orig_app: String = original_appearance_id if not original_appearance_id.is_empty() else appearance_id
	var app: String = appearance_id if not appearance_id.is_empty() else orig_app
	return {
		"type": "gear",
		"uid": uid,
		"template_id": template_id,
		"display_name": display_name,
		"name": display_name,
		"slot": int(slot),
		"weapon_id": weapon_id,
		"weapon_category": int(weapon_category),
		"rarity": int(rarity),
		"upgrade_level": upgrade_level,
		"max_upgrade_level": max_upgrade_level,
		"base_stats": base_stats.duplicate(true),
		"equipment_passive": equipment_passive.duplicate(true),
		"appearance_id": app,
		"original_appearance_id": orig_app,
		"gold_value": gold_value,
		"is_cosmetic_only": is_cosmetic_only,
	}


static func from_dict(data: Dictionary) -> GearItem:
	var item: GearItem = GearItem.new()
	var raw_uid: String = str(data.get("uid", ""))
	if not raw_uid.is_empty():
		item.uid = raw_uid
	item.template_id = str(data.get("template_id", data.get("id", "adventurer_gear")))
	item.display_name = str(data.get("display_name", data.get("name", item.template_id.capitalize())))
	item.slot = clampi(int(data.get("slot", int(Terms.EquipmentSlot.WEAPON))), 0, int(Terms.EquipmentSlot.ACCESSORY)) as Terms.EquipmentSlot
	item.weapon_id = str(data.get("weapon_id", ""))
	item.weapon_category = clampi(int(data.get("weapon_category", int(Terms.WeaponCategory.SWORD))), 0, int(Terms.WeaponCategory.GRIMOIRE)) as Terms.WeaponCategory
	item.rarity = clampi(int(data.get("rarity", int(Terms.GearRarity.COMMON))), 0, int(Terms.GearRarity.GODLIKE)) as Terms.GearRarity
	var default_max: int = Terms.gear_rarity_baseline_upgrades(item.rarity)
	item.max_upgrade_level = clamp_max_upgrade_level(item.rarity, int(data.get("max_upgrade_level", default_max)))
	item.upgrade_level = clampi(int(data.get("upgrade_level", 0)), 0, item.max_upgrade_level)
	item.is_cosmetic_only = bool(data.get("is_cosmetic_only", false))
	if item.is_cosmetic_only:
		item.base_stats = {}
		item.equipment_passive = {}
	else:
		var raw_stats: Variant = data.get("base_stats", {})
		item.base_stats = (raw_stats as Dictionary).duplicate(true) if raw_stats is Dictionary else {}
		var raw_passive: Variant = data.get("equipment_passive", {})
		item.equipment_passive = (raw_passive as Dictionary).duplicate(true) if raw_passive is Dictionary else {}
	var fallback_app: String = item.template_id if not item.template_id.is_empty() else item.weapon_id
	item.original_appearance_id = str(data.get("original_appearance_id", data.get("appearance_id", fallback_app)))
	item.appearance_id = str(data.get("appearance_id", item.original_appearance_id))
	item.gold_value = maxi(1, int(data.get("gold_value", 10)))
	item.enforce_upgrade_bounds()
	return item


static func _ensure_templates() -> void:
	if not _templates_cache.is_empty():
		return

	# Build weapon templates directly from CombatTypes catalog
	for w: CombatTypes.WeaponDef in CombatTypes.get_all_weapons():
		var stats: Dictionary = {
			"damage": int(round(w.base_damage)),
		}
		match w.combat_category:
			Terms.CombatCategory.MELEE:
				stats["strength"] = maxi(1, int(round(w.base_damage * 0.15)))
			Terms.CombatCategory.RANGED:
				stats["critical_chance"] = 0.03
				stats["attack_speed"] = 0.05
			Terms.CombatCategory.MAGIC:
				stats["mana"] = 8
		if w.damage_type != Terms.DamageType.PHYSICAL:
			var elem_key: String = Terms.damage_type_name(w.damage_type).to_lower()
			stats[elem_key] = 2
		var passive: Dictionary = {}
		if not w.equipment_passive_effect.is_empty():
			passive = {
				"id": w.id + "_passive",
				"name": w.display_name + " Resonance",
				"description": w.equipment_passive_effect,
				"stat_bonuses": {"critical_chance": 0.04},
			}
		_templates_cache[w.id] = {
			"template_id": w.id,
			"display_name": w.display_name,
			"slot": Terms.EquipmentSlot.WEAPON,
			"weapon_id": w.id,
			"weapon_category": w.weapon_category,
			"default_rarity": w.rarity,
			"default_max_upgrades": w.max_upgrade_levels,
			"base_stats": stats,
			"equipment_passive": passive,
			"base_gold_value": 24,
			"is_cosmetic_only": false,
		}

	# Armor & accessory templates across all non-weapon slots
	var armor_defs: Array[Dictionary] = [
		{
			"template_id": "meadow_hood",
			"display_name": "Meadow Hood",
			"slot": Terms.EquipmentSlot.HEAD,
			"base_stats": {"defense": 2, "evasion": 2},
			"base_gold_value": 16,
		},
		{
			"template_id": "ironbound_helm",
			"display_name": "Ironbound Helm",
			"slot": Terms.EquipmentSlot.HEAD,
			"base_stats": {"defense": 4, "health": 8},
			"base_gold_value": 22,
		},
		{
			"template_id": "traveler_tunic",
			"display_name": "Traveler's Tunic",
			"slot": Terms.EquipmentSlot.CHEST,
			"base_stats": {"defense": 3, "health": 12, "stamina": 6},
			"base_gold_value": 24,
		},
		{
			"template_id": "briar_brigandine",
			"display_name": "Briar Brigandine",
			"slot": Terms.EquipmentSlot.CHEST,
			"base_stats": {"defense": 5, "health": 16},
			"base_gold_value": 30,
		},
		{
			"template_id": "ranger_gloves",
			"display_name": "Ranger Gloves",
			"slot": Terms.EquipmentSlot.HANDS,
			"base_stats": {"attack_speed": 0.06, "critical_chance": 0.03},
			"base_gold_value": 18,
		},
		{
			"template_id": "hearth_gauntlets",
			"display_name": "Hearth Gauntlets",
			"slot": Terms.EquipmentSlot.HANDS,
			"base_stats": {"strength": 2, "defense": 2},
			"base_gold_value": 20,
		},
		{
			"template_id": "swift_boots",
			"display_name": "Swift Boots",
			"slot": Terms.EquipmentSlot.FEET,
			"base_stats": {"evasion": 3, "stamina": 8},
			"base_gold_value": 18,
		},
		{
			"template_id": "iron_greaves",
			"display_name": "Iron Greaves",
			"slot": Terms.EquipmentSlot.FEET,
			"base_stats": {"defense": 3, "health": 8},
			"base_gold_value": 20,
		},
		{
			"template_id": "sunlit_amulet",
			"display_name": "Sunlit Amulet",
			"slot": Terms.EquipmentSlot.AMULET,
			"base_stats": {"health": 10, "mana": 10, "health_regen": 0.6},
			"base_gold_value": 26,
		},
		{
			"template_id": "ember_pendant",
			"display_name": "Ember Pendant",
			"slot": Terms.EquipmentSlot.AMULET,
			"base_stats": {"fire": 3, "critical_damage": 0.15},
			"base_gold_value": 28,
		},
		{
			"template_id": "briar_signet",
			"display_name": "Briar Signet Ring",
			"slot": Terms.EquipmentSlot.RING,
			"base_stats": {"critical_chance": 0.04, "evasion": 2},
			"base_gold_value": 22,
		},
		{
			"template_id": "tide_band",
			"display_name": "Tide Band",
			"slot": Terms.EquipmentSlot.RING,
			"base_stats": {"water": 3, "mana": 8},
			"base_gold_value": 22,
		},
	]
	for adef: Dictionary in armor_defs:
		adef["weapon_id"] = ""
		adef["weapon_category"] = Terms.WeaponCategory.SWORD
		adef["default_rarity"] = Terms.GearRarity.COMMON
		adef["equipment_passive"] = {}
		adef["is_cosmetic_only"] = false
		_templates_cache[str(adef["template_id"])] = adef

	# Purely cosmetic accessories (zero stats!)
	var cosmetics: Array[Dictionary] = [
		{"template_id": "crimson_scarf", "display_name": "Crimson Scarf"},
		{"template_id": "meadow_straw_hat", "display_name": "Meadow Straw Hat"},
		{"template_id": "explorer_backpack", "display_name": "Explorer's Backpack"},
		{"template_id": "owl_feather_cap", "display_name": "Owl Feather Cap"},
	]
	for cdef: Dictionary in cosmetics:
		_templates_cache[str(cdef["template_id"])] = {
			"template_id": str(cdef["template_id"]),
			"display_name": str(cdef["display_name"]),
			"slot": Terms.EquipmentSlot.ACCESSORY,
			"weapon_id": "",
			"weapon_category": Terms.WeaponCategory.SWORD,
			"default_rarity": Terms.GearRarity.UNCOMMON,
			"base_stats": {},
			"equipment_passive": {},
			"base_gold_value": 15,
			"is_cosmetic_only": true,
		}


static func get_template_ids(include_cosmetics: bool = true) -> Array[String]:
	_ensure_templates()
	var ids: Array[String] = []
	for key: String in _templates_cache.keys():
		var t: Dictionary = _templates_cache[key]
		if not include_cosmetics and bool(t.get("is_cosmetic_only", false)):
			continue
		ids.append(key)
	ids.sort()
	return ids


static func _pick_optional_passive(p_slot: Terms.EquipmentSlot, p_rarity: Terms.GearRarity, rng: RandomNumberGenerator = null) -> Dictionary:
	var roll_chance: float = 0.0
	match p_rarity:
		Terms.GearRarity.COMMON:
			roll_chance = 0.10
		Terms.GearRarity.UNCOMMON:
			roll_chance = 0.30
		Terms.GearRarity.RARE:
			roll_chance = 0.60
		Terms.GearRarity.EPIC:
			roll_chance = 0.85
		Terms.GearRarity.LEGENDARY:
			roll_chance = 1.0
		Terms.GearRarity.GODLIKE:
			roll_chance = 1.0
	var r: float = rng.randf() if rng != null else randf()
	if r > roll_chance:
		return {}

	var pool: Array[Dictionary] = [
		{
			"id": "hearth_mending",
			"name": "Hearth Mending",
			"description": "Passively restores extra Health over time.",
			"stat_bonuses": {"health_regen": 1.2 if p_rarity == Terms.GearRarity.GODLIKE else 0.5},
		},
		{
			"id": "keen_edge",
			"name": "Keen Insight",
			"description": "Sharpens strike precision.",
			"stat_bonuses": {"critical_chance": 0.08 if p_rarity == Terms.GearRarity.GODLIKE else 0.03},
		},
		{
			"id": "wind_stride",
			"name": "Wind Stride",
			"description": "Lightens footwork and evasion.",
			"stat_bonuses": {"evasion": 6 if p_rarity == Terms.GearRarity.GODLIKE else 2},
		},
		{
			"id": "iron_resolve",
			"name": "Iron Resolve",
			"description": "Bolsters resilience against incoming blows.",
			"stat_bonuses": {"defense": 6 if p_rarity == Terms.GearRarity.GODLIKE else 2},
		},
		{
			"id": "arcane_well",
			"name": "Arcane Wellspring",
			"description": "Expands Mana reserves for spells.",
			"stat_bonuses": {"mana": 20 if p_rarity == Terms.GearRarity.GODLIKE else 8},
		},
	]
	if p_slot == Terms.EquipmentSlot.WEAPON:
		pool.append({
			"id": "battle_fervor",
			"name": "Battle Fervor",
			"description": "Hastens basic weapon swings.",
			"stat_bonuses": {"attack_speed": 0.16 if p_rarity == Terms.GearRarity.GODLIKE else 0.06},
		})
	var idx: int = rng.randi_range(0, pool.size() - 1) if rng != null else randi_range(0, pool.size() - 1)
	return pool[idx].duplicate(true)


static func create_from_template(
	p_template_id: String,
	p_rarity: int = -1,
	p_max_upgrades: int = -1,
	rng: RandomNumberGenerator = null
) -> GearItem:
	_ensure_templates()
	var tmpl: Dictionary = _templates_cache.get(p_template_id, {})
	if tmpl.is_empty():
		tmpl = _templates_cache.get("oak_sword", {})

	var item: GearItem = GearItem.new()
	item.template_id = str(tmpl.get("template_id", p_template_id))
	item.slot = int(tmpl.get("slot", int(Terms.EquipmentSlot.WEAPON))) as Terms.EquipmentSlot
	item.weapon_id = str(tmpl.get("weapon_id", ""))
	item.weapon_category = int(tmpl.get("weapon_category", int(Terms.WeaponCategory.SWORD))) as Terms.WeaponCategory
	item.is_cosmetic_only = bool(tmpl.get("is_cosmetic_only", false))

	var resolved_rarity: Terms.GearRarity = int(tmpl.get("default_rarity", int(Terms.GearRarity.COMMON))) as Terms.GearRarity
	if p_rarity >= int(Terms.GearRarity.COMMON) and p_rarity <= int(Terms.GearRarity.GODLIKE):
		resolved_rarity = p_rarity as Terms.GearRarity
	item.rarity = resolved_rarity

	if item.is_cosmetic_only:
		item.display_name = str(tmpl.get("display_name", item.template_id.capitalize()))
		item.max_upgrade_level = 1
		item.upgrade_level = 0
		item.base_stats = {}
		item.equipment_passive = {}
		item.gold_value = int(tmpl.get("base_gold_value", 15))
		item.reset_to_original_appearance()
		return item

	var raw_max: int = p_max_upgrades
	if raw_max < 0:
		if p_rarity == -1 and tmpl.has("default_max_upgrades"):
			raw_max = int(tmpl["default_max_upgrades"])
		else:
			raw_max = roll_max_upgrade_level(item.rarity, rng)
	item.max_upgrade_level = clamp_max_upgrade_level(item.rarity, raw_max)
	item.upgrade_level = 0

	var rarity_prefix: String = ""
	match item.rarity:
		Terms.GearRarity.UNCOMMON:
			rarity_prefix = "Fine "
		Terms.GearRarity.RARE:
			rarity_prefix = "Gleaming "
		Terms.GearRarity.EPIC:
			rarity_prefix = "Heroic "
		Terms.GearRarity.LEGENDARY:
			rarity_prefix = "Mythic "
		Terms.GearRarity.GODLIKE:
			rarity_prefix = "Godlike "
	var base_name: String = str(tmpl.get("display_name", item.template_id.capitalize()))
	item.display_name = (rarity_prefix + base_name) if (p_rarity != -1 and not base_name.begins_with(rarity_prefix)) else base_name

	var mult: float = get_rarity_stat_multiplier(item.rarity)
	var raw_base: Dictionary = tmpl.get("base_stats", {}) as Dictionary
	var scaled_stats: Dictionary = {}
	for k: Variant in raw_base.keys():
		var key_str: String = str(k)
		var v: float = float(raw_base[k])
		if key_str in ["attack_speed", "critical_chance", "critical_damage", "health_regen"]:
			scaled_stats[key_str] = snappedf(v * mult, 0.02)
		else:
			scaled_stats[key_str] = maxi(1, int(round(v * mult)))
	item.base_stats = scaled_stats

	var tmpl_passive: Dictionary = tmpl.get("equipment_passive", {}) as Dictionary
	if not tmpl_passive.is_empty():
		item.equipment_passive = tmpl_passive.duplicate(true)
	else:
		item.equipment_passive = _pick_optional_passive(item.slot, item.rarity, rng)

	var base_val: int = int(tmpl.get("base_gold_value", 20))
	item.gold_value = maxi(5, int(round(float(base_val) * get_rarity_value_multiplier(item.rarity))))
	item.original_appearance_id = item.template_id + "_" + Terms.gear_rarity_name(item.rarity).to_lower()
	item.appearance_id = item.original_appearance_id
	item.enforce_upgrade_bounds()
	return item


static func create_weapon_gear(
	p_weapon_id: String,
	p_rarity: int = -1,
	p_max_upgrades: int = -1,
	rng: RandomNumberGenerator = null
) -> GearItem:
	return create_from_template(p_weapon_id, p_rarity, p_max_upgrades, rng)


static func create_cosmetic(p_template_id: String) -> GearItem:
	return create_from_template(p_template_id, int(Terms.GearRarity.UNCOMMON), 1)
