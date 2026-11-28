class_name CraftingSystem
extends RefCounted
## Recipe-based Crafting system located exclusively at Main Zone workshops
## (blacksmith, tailor, carpenter). No crafting skill levels exist; learned
## recipes belong permanently to each character and cannot be transferred via Bank.
## Equipment can be crafted from Common through Legendary; Godlike cannot be crafted.

const WORKSHOPS: Array[String] = [
	"blacksmith",
	"tailor",
	"carpenter",
]


class RecipeDef extends RefCounted:
	var id: String = ""
	var display_name: String = ""
	var workshop: String = "blacksmith"
	var category: String = "weapon" # weapon, armor, accessory, cosmetic, consumable, furnishing
	var template_id: String = ""
	var rarity: Terms.GearRarity = Terms.GearRarity.COMMON
	var ingredients: Dictionary = {}
	var description: String = ""
	var furnishing_data: Dictionary = {}
	var consumable_data: Dictionary = {}

	func to_dict() -> Dictionary:
		return {
			"id": id,
			"display_name": display_name,
			"workshop": workshop,
			"category": category,
			"template_id": template_id,
			"rarity": int(rarity),
			"ingredients": ingredients.duplicate(true),
			"description": description,
			"furnishing_data": furnishing_data.duplicate(true),
			"consumable_data": consumable_data.duplicate(true),
		}


var _recipes: Dictionary = {}
var _inv_mgr: InventoryManager = InventoryManager.new()


func _init(inv_mgr: InventoryManager = null) -> void:
	if inv_mgr != null:
		_inv_mgr = inv_mgr
	_build_default_recipes()


static func _autoload(node_name: String) -> Node:
	return InventoryManager._autoload(node_name)


static func is_valid_workshop(workshop_id: String) -> bool:
	return workshop_id in WORKSHOPS


static func is_rarity_craftable(rarity: Terms.GearRarity) -> bool:
	return rarity != Terms.GearRarity.GODLIKE


static func can_craft_at_location(
	zone_id: Terms.ZoneId,
	workshop_id: String,
	at_fast_travel_point: bool = false
) -> bool:
	if zone_id != Terms.ZoneId.MAIN_ZONE:
		return false
	if at_fast_travel_point:
		return false
	return is_valid_workshop(workshop_id)


static func can_transfer_recipe_via_bank() -> bool:
	return false


func _register_recipe(
	p_id: String,
	p_name: String,
	p_workshop: String,
	p_category: String,
	p_template_id: String,
	p_rarity: Terms.GearRarity,
	p_ingredients: Dictionary,
	p_desc: String,
	p_furnishing_data: Dictionary = {},
	p_consumable_data: Dictionary = {}
) -> bool:
	if p_id.is_empty() or not is_valid_workshop(p_workshop):
		return false
	if not is_rarity_craftable(p_rarity):
		return false
	var rec: RecipeDef = RecipeDef.new()
	rec.id = p_id
	rec.display_name = p_name
	rec.workshop = p_workshop
	rec.category = p_category
	rec.template_id = p_template_id
	rec.rarity = p_rarity
	rec.ingredients = p_ingredients.duplicate(true)
	rec.description = p_desc
	rec.furnishing_data = p_furnishing_data.duplicate(true)
	rec.consumable_data = p_consumable_data.duplicate(true)
	_recipes[p_id] = rec
	return true


func register_custom_recipe(recipe: RecipeDef) -> Dictionary:
	if recipe == null or recipe.id.is_empty():
		return {"success": false, "reason": "invalid_recipe"}
	if not is_rarity_craftable(recipe.rarity):
		return {"success": false, "reason": "godlike_cannot_be_crafted"}
	if not is_valid_workshop(recipe.workshop):
		return {"success": false, "reason": "invalid_workshop"}
	_recipes[recipe.id] = recipe
	return {"success": true, "recipe_id": recipe.id}


func _build_default_recipes() -> void:
	_recipes.clear()

	# --- Blacksmith (Weapons & Metal Armor/Jewelry) ---
	_register_recipe(
		"recipe_oak_sword",
		"Oak Sword",
		"blacksmith",
		"weapon",
		"oak_sword",
		Terms.GearRarity.COMMON,
		{"iron_ingot": 1, "oak_timber": 2},
		"Reliable training blade forged over oak coals."
	)
	_register_recipe(
		"recipe_ember_blade",
		"Ember Blade",
		"blacksmith",
		"weapon",
		"ember_blade",
		Terms.GearRarity.UNCOMMON,
		{"iron_ingot": 2, "ember_shard": 1},
		"Hearth-forged sword imbued with bright ember warmth."
	)
	_register_recipe(
		"recipe_frostbite_greatsword",
		"Frostbite Greatsword",
		"blacksmith",
		"weapon",
		"frostbite_greatsword",
		Terms.GearRarity.RARE,
		{"iron_ingot": 4, "ember_shard": 2, "moon_thread": 1},
		"Heavy chilled greatsword tempered in mountain snowmelt."
	)
	_register_recipe(
		"recipe_storm_pike_epic",
		"Heroic Storm Pike",
		"blacksmith",
		"weapon",
		"storm_pike",
		Terms.GearRarity.EPIC,
		{"iron_ingot": 5, "oak_timber": 3, "ember_shard": 3},
		"Copper-wound halberd humming with storm-charged potency."
	)
	_register_recipe(
		"recipe_mythic_ember_blade",
		"Mythic Ember Blade",
		"blacksmith",
		"weapon",
		"ember_blade",
		Terms.GearRarity.LEGENDARY,
		{"iron_ingot": 6, "ember_shard": 5, "star_ore": 2},
		"Masterwork Legendary blade quenched in starlight embers."
	)
	_register_recipe(
		"recipe_ironbound_helm",
		"Ironbound Helm",
		"blacksmith",
		"armor",
		"ironbound_helm",
		Terms.GearRarity.RARE,
		{"iron_ingot": 3, "briar_fiber": 2},
		"Reinforced open-faced helm shaped for clear field vision."
	)
	_register_recipe(
		"recipe_sunlit_amulet",
		"Sunlit Amulet",
		"blacksmith",
		"accessory",
		"sunlit_amulet",
		Terms.GearRarity.EPIC,
		{"iron_ingot": 2, "moon_thread": 3, "ember_shard": 2},
		"Warm brass medallion that gently steadies vitality and focus."
	)

	# --- Tailor (Armor, Accessories, Cosmetics, Bandages, Tapestries/Rugs) ---
	_register_recipe(
		"recipe_meadow_hood",
		"Meadow Hood",
		"tailor",
		"armor",
		"meadow_hood",
		Terms.GearRarity.COMMON,
		{"briar_fiber": 2},
		"Light woven hood dyed in meadow sage."
	)
	_register_recipe(
		"recipe_traveler_tunic",
		"Traveler's Tunic",
		"tailor",
		"armor",
		"traveler_tunic",
		Terms.GearRarity.UNCOMMON,
		{"briar_fiber": 3, "moon_thread": 1},
		"Sturdy stitched coat tailored for long caravan roads."
	)
	_register_recipe(
		"recipe_mythic_brigandine",
		"Mythic Briar Brigandine",
		"tailor",
		"armor",
		"briar_brigandine",
		Terms.GearRarity.LEGENDARY,
		{"briar_fiber": 6, "moon_thread": 5, "star_ore": 2},
		"Legendary layered brigandine threaded with starlight silk."
	)
	_register_recipe(
		"recipe_crimson_scarf",
		"Crimson Scarf",
		"tailor",
		"cosmetic",
		"crimson_scarf",
		Terms.GearRarity.UNCOMMON,
		{"briar_fiber": 2, "meadow_herb": 2},
		"Purely cosmetic flowing scarf worn with pride in the capital."
	)
	_register_recipe(
		"recipe_field_bandage_kit",
		"Field Bandage Roll",
		"tailor",
		"consumable",
		"field_bandage_kit",
		Terms.GearRarity.COMMON,
		{"briar_fiber": 1, "meadow_herb": 2},
		"Utility cloth wrap infused with soothing meadow herbs.",
		{},
		{"effect": "restore_hp", "amount": 28, "gold_value": 12}
	)
	_register_recipe(
		"recipe_hearth_woven_rug",
		"Hearth Woven Rug",
		"tailor",
		"furnishing",
		"hearth_woven_rug",
		Terms.GearRarity.UNCOMMON,
		{"briar_fiber": 3, "moon_thread": 1},
		"Cozy patterned floor rug crafted for any Home.",
		{"furnishing_id": "hearth_woven_rug", "placement_area": "indoor", "is_interactive": false}
	)

	# --- Carpenter (Ranged/Magic Woodcraft, Utility Kits, Home Furnishings) ---
	_register_recipe(
		"recipe_hunters_bow",
		"Hunter's Bow",
		"carpenter",
		"weapon",
		"hunters_bow",
		Terms.GearRarity.COMMON,
		{"oak_timber": 3, "briar_fiber": 1},
		"Balanced yew-and-oak shortbow strung for nimble archery."
	)
	_register_recipe(
		"recipe_gale_staff",
		"Gale Staff",
		"carpenter",
		"weapon",
		"gale_staff",
		Terms.GearRarity.RARE,
		{"oak_timber": 4, "moon_thread": 2},
		"Hand-carved willow staff resonating with crisp wind currents."
	)
	_register_recipe(
		"recipe_lantern_oil_flask",
		"Lantern Oil Flask",
		"carpenter",
		"consumable",
		"lantern_oil_flask",
		Terms.GearRarity.UNCOMMON,
		{"oak_timber": 1, "meadow_herb": 2, "ember_shard": 1},
		"Utility travel flask providing warm light and crisp stamina recovery.",
		{},
		{"effect": "restore_stamina", "amount": 40, "gold_value": 16}
	)
	_register_recipe(
		"recipe_oak_reading_chair",
		"Oak Reading Chair",
		"carpenter",
		"furnishing",
		"oak_reading_chair",
		Terms.GearRarity.COMMON,
		{"oak_timber": 3, "briar_fiber": 1},
		"Warm oak armchair sized for cozy capital cottages and inn rooms.",
		{"furnishing_id": "oak_reading_chair", "placement_area": "indoor", "is_interactive": true}
	)
	_register_recipe(
		"recipe_garden_flower_planter",
		"Garden Flower Planter",
		"carpenter",
		"furnishing",
		"garden_flower_planter",
		Terms.GearRarity.UNCOMMON,
		{"oak_timber": 2, "meadow_herb": 3},
		"Cedar planter box blooming with Sunlit Meadow wildflowers.",
		{"furnishing_id": "garden_flower_planter", "placement_area": "outdoor", "is_interactive": true}
	)
	_register_recipe(
		"recipe_sunlit_trophy_pedestal",
		"Sunlit Trophy Pedestal",
		"carpenter",
		"furnishing",
		"sunlit_trophy_pedestal",
		Terms.GearRarity.EPIC,
		{"oak_timber": 4, "iron_ingot": 2, "ember_shard": 2},
		"Carved display pedestal for showcasing prized collectibles at Home.",
		{"furnishing_id": "sunlit_trophy_pedestal", "placement_area": "both", "is_interactive": true}
	)


func get_recipe(recipe_id: String) -> RecipeDef:
	if _recipes.has(recipe_id):
		return _recipes[recipe_id] as RecipeDef
	return null


func get_all_recipes() -> Array[RecipeDef]:
	var list: Array[RecipeDef] = []
	for key: String in _recipes.keys():
		list.append(_recipes[key] as RecipeDef)
	list.sort_custom(func(a: RecipeDef, b: RecipeDef) -> bool:
		if int(a.rarity) != int(b.rarity):
			return int(a.rarity) < int(b.rarity)
		return a.display_name < b.display_name
	)
	return list


func get_recipes_for_workshop(workshop_id: String) -> Array[RecipeDef]:
	var list: Array[RecipeDef] = []
	for rec: RecipeDef in get_all_recipes():
		if rec.workshop == workshop_id:
			list.append(rec)
	return list


func has_learned_recipe(profile: RefCounted, recipe_id: String) -> bool:
	if profile == null or recipe_id.is_empty():
		return false
	var learned: Array = profile.get("learned_recipes") as Array
	return recipe_id in learned


func learn_recipe(profile: RefCounted, recipe_id: String) -> Dictionary:
	if profile == null or recipe_id.is_empty():
		return {"success": false, "reason": "invalid_request"}
	var rec: RecipeDef = get_recipe(recipe_id)
	if rec == null:
		return {"success": false, "reason": "unknown_recipe"}
	if not is_rarity_craftable(rec.rarity):
		return {"success": false, "reason": "godlike_cannot_be_crafted"}
	var learned: Array = profile.get("learned_recipes") as Array
	if recipe_id in learned:
		return {"success": true, "already_learned": true, "recipe_id": recipe_id}
	learned.append(recipe_id)
	return {"success": true, "already_learned": false, "recipe_id": recipe_id}


func transfer_recipe_to_bank(_profile: RefCounted, _recipe_id: String) -> Dictionary:
	## Learned recipes belong permanently to an individual character and
	## cannot be transferred to another character, including through the Bank.
	return {
		"success": false,
		"reason": "recipes_are_character_bound",
	}


func can_craft(
	profile: RefCounted,
	recipe_id: String,
	workshop_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE,
	at_fast_travel_point: bool = false
) -> Dictionary:
	if profile == null or recipe_id.is_empty():
		return {"can_craft": false, "reason": "invalid_request"}
	if zone_id != Terms.ZoneId.MAIN_ZONE or at_fast_travel_point:
		return {"can_craft": false, "reason": "not_in_main_zone_workshop"}
	if not is_valid_workshop(workshop_id):
		return {"can_craft": false, "reason": "invalid_workshop"}

	var rec: RecipeDef = get_recipe(recipe_id)
	if rec == null:
		return {"can_craft": false, "reason": "unknown_recipe"}
	if not is_rarity_craftable(rec.rarity):
		return {"can_craft": false, "reason": "godlike_cannot_be_crafted"}
	if rec.workshop != workshop_id:
		return {"can_craft": false, "reason": "wrong_workshop"}
	if not has_learned_recipe(profile, recipe_id):
		return {"can_craft": false, "reason": "recipe_not_learned"}
	if not _inv_mgr.has_materials(profile, rec.ingredients):
		return {"can_craft": false, "reason": "insufficient_materials"}
	if not _inv_mgr.has_inventory_space(profile, 1):
		return {"can_craft": false, "reason": "inventory_full"}
	return {"can_craft": true, "reason": "ready"}


func craft_recipe(
	profile: RefCounted,
	recipe_id: String,
	workshop_id: String,
	zone_id: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE,
	at_fast_travel_point: bool = false
) -> Dictionary:
	var check: Dictionary = can_craft(profile, recipe_id, workshop_id, zone_id, at_fast_travel_point)
	if not bool(check.get("can_craft", false)):
		return {
			"success": false,
			"reason": str(check.get("reason", "cannot_craft")),
		}

	var rec: RecipeDef = get_recipe(recipe_id)
	if not is_rarity_craftable(rec.rarity):
		return {"success": false, "reason": "godlike_cannot_be_crafted"}

	if not _inv_mgr.consume_materials(profile, rec.ingredients):
		return {"success": false, "reason": "insufficient_materials"}

	var crafted_item: GearItem = null
	var item_dict: Dictionary = {}
	match rec.category:
		"weapon", "armor", "accessory":
			crafted_item = GearItem.create_from_template(rec.template_id, int(rec.rarity))
			crafted_item.display_name = rec.display_name
			item_dict = crafted_item.to_dict()
		"cosmetic":
			crafted_item = GearItem.create_cosmetic(rec.template_id)
			crafted_item.display_name = rec.display_name
			item_dict = crafted_item.to_dict()
		"furnishing":
			var f_id: String = str(rec.furnishing_data.get("furnishing_id", rec.template_id))
			item_dict = {
				"type": "furnishing",
				"uid": "furn_%d_%s" % [Time.get_ticks_usec(), f_id],
				"furnishing_id": f_id,
				"template_id": rec.template_id,
				"display_name": rec.display_name,
				"name": rec.display_name,
				"rarity": int(rec.rarity),
				"placement_area": str(rec.furnishing_data.get("placement_area", "indoor")),
				"is_interactive": bool(rec.furnishing_data.get("is_interactive", false)),
				"gold_value": 15 + int(rec.rarity) * 10,
			}
		"consumable":
			item_dict = {
				"type": "consumable",
				"uid": "cons_%d_%s" % [Time.get_ticks_usec(), rec.template_id],
				"template_id": rec.template_id,
				"display_name": rec.display_name,
				"name": rec.display_name,
				"rarity": int(rec.rarity),
				"effect": str(rec.consumable_data.get("effect", "restore_hp")),
				"amount": int(rec.consumable_data.get("amount", 25)),
				"gold_value": int(rec.consumable_data.get("gold_value", 12)),
			}

	var added: bool = _inv_mgr.add_item_dict(profile, item_dict)
	if not added:
		# Refund materials if inventory unexpectedly rejected
		for m_key: Variant in rec.ingredients.keys():
			_inv_mgr.add_material(profile, str(m_key), int(rec.ingredients[m_key]))
		return {"success": false, "reason": "inventory_full"}

	var eb: Node = _autoload("EventBus")
	if eb != null:
		eb.emit_signal("crafting_completed", int(profile.get("player_id")), recipe_id, item_dict.duplicate(true))

	return {
		"success": true,
		"reason": "crafted",
		"recipe_id": recipe_id,
		"workshop": workshop_id,
		"item_data": item_dict,
		"item": crafted_item,
	}
