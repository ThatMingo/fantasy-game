class_name BuildingInteriors
extends RefCounted
## Builds all 9 enterable, cutaway-wall, warmly lit 3D building interiors in
## isolated X-spaced pockets (X = 200, 248, 296, ... at Y = 0.0, Z = 0.0).
## Designed for the fixed isometric CouchCameraRig (yaw = 45 deg, pitch = -42 deg):
## North (-Z) and West (-X) walls are full-height timber/stone with glowing windows,
## hearth fireplaces, banners, and shelves; South (+Z) and East (+X) walls are
## cutaway low sills (~0.42m visible) with invisible LAYER_WORLD containment walls
## and NO opaque roofs so players and furniture are always clearly visible.

const POCKET_START_X: float = 200.0
const POCKET_SPACING_X: float = 48.0

const BUILDING_ORDER: Array[String] = [
	"inn",
	"starting_home",
	"merchant_shop",
	"workshop",
	"adventurers_guild",
	"merchants_guild",
	"tradesfolk_guild",
	"bank",
	"stitching_shop",
]

const BUILDING_LABELS: Dictionary = {
	"inn": "The Hearthstone Inn",
	"starting_home": "Starting Home",
	"merchant_shop": "Sunlit Market & Potions Shop",
	"workshop": "Artisan Crafting Workshop",
	"adventurers_guild": "Adventurers' Guildhall",
	"merchants_guild": "Merchants' Guildhall",
	"tradesfolk_guild": "Tradesfolk Guildhall",
	"bank": "Royal Bank",
	"stitching_shop": "Stitching Shop",
}

const BUILDING_SUBZONES: Dictionary = {
	"inn": Terms.SubzoneId.GUILDHALL_QUARTER,
	"starting_home": Terms.SubzoneId.GUILDHALL_QUARTER,
	"merchant_shop": Terms.SubzoneId.SUNLIT_PLAZA,
	"workshop": Terms.SubzoneId.ARTISAN_TERRACE,
	"adventurers_guild": Terms.SubzoneId.GUILDHALL_QUARTER,
	"merchants_guild": Terms.SubzoneId.GUILDHALL_QUARTER,
	"tradesfolk_guild": Terms.SubzoneId.ARTISAN_TERRACE,
	"bank": Terms.SubzoneId.MARKET_QUARTER,
	"stitching_shop": Terms.SubzoneId.ARTISAN_TERRACE,
}


static func build_all(parent: Node3D = null) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "BuildingInteriors"
	if parent != null:
		parent.add_child(root)

	var lantern_lights: Array[OmniLight3D] = []
	var campfire_lights: Array[OmniLight3D] = []
	var emissive_materials: Array[StandardMaterial3D] = []
	var npc_spawns: Array[Dictionary] = []
	var interactable_spawns: Array[Dictionary] = []
	var interior_regions: Array[Dictionary] = []
	var buildings: Dictionary = {}

	var mat_window_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.80, 0.42), 1.45)
	var mat_ember_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.46, 0.16), 2.3)
	var mat_portal_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(1.0, 0.84, 0.46), 1.65)
	var mat_magic_glow: StandardMaterial3D = MeshFactory.make_emissive_material(Color(0.68, 0.84, 1.0), 1.5)
	emissive_materials.append(mat_window_glow)
	emissive_materials.append(mat_ember_glow)
	emissive_materials.append(mat_portal_glow)

	var shared_mats: Dictionary = {
		"wood_dark": MeshFactory.make_wood_material(Color(0.40, 0.26, 0.16)),
		"wood_warm": MeshFactory.make_wood_material(Color(0.62, 0.42, 0.25)),
		"wood_pine": MeshFactory.make_wood_material(Color(0.76, 0.56, 0.36)),
		"plaster_cream": MeshFactory.make_matte_material(Color(0.93, 0.86, 0.75), 0.90),
		"plaster_peach": MeshFactory.make_matte_material(Color(0.92, 0.78, 0.66), 0.90),
		"plaster_sage": MeshFactory.make_matte_material(Color(0.76, 0.84, 0.74), 0.90),
		"stone_light": MeshFactory.make_stone_material(Color(0.76, 0.71, 0.64)),
		"stone_slate": MeshFactory.make_stone_material(Color(0.46, 0.48, 0.54)),
		"stone_hearth": MeshFactory.make_stone_material(Color(0.54, 0.46, 0.42)),
		"gold_brass": MeshFactory.make_matte_material(Color(0.90, 0.72, 0.28), 0.35, 0.45),
		"iron": MeshFactory.make_matte_material(Color(0.22, 0.23, 0.26), 0.52, 0.42),
		"crimson": MeshFactory.make_matte_material(Color(0.74, 0.20, 0.22), 0.82),
		"azure": MeshFactory.make_matte_material(Color(0.24, 0.46, 0.76), 0.82),
		"emerald": MeshFactory.make_matte_material(Color(0.22, 0.58, 0.36), 0.82),
		"window_glow": mat_window_glow,
		"ember_glow": mat_ember_glow,
		"portal_glow": mat_portal_glow,
		"magic_glow": mat_magic_glow,
	}

	var ctx: Dictionary = {
		"mats": shared_mats,
		"lantern_lights": lantern_lights,
		"campfire_lights": campfire_lights,
		"emissive_materials": emissive_materials,
		"npc_spawns": npc_spawns,
		"interactable_spawns": interactable_spawns,
	}

	for idx: int in range(BUILDING_ORDER.size()):
		var b_id: String = BUILDING_ORDER[idx]
		var origin: Vector3 = Vector3(POCKET_START_X + float(idx) * POCKET_SPACING_X, 0.0, 0.0)
		var b_data: Dictionary = _build_single_interior(root, b_id, origin, ctx)
		buildings[b_id] = b_data

		var half_size: Vector3 = b_data.get("half_size", Vector3(6.0, 3.5, 5.0)) as Vector3
		interior_regions.append({
			"building_id": b_id,
			"subzone_id": BUILDING_SUBZONES.get(b_id, Terms.SubzoneId.SUNLIT_PLAZA),
			"min_pos": origin - Vector3(half_size.x + 2.0, 2.0, half_size.z + 2.0),
			"max_pos": origin + Vector3(half_size.x + 2.0, 8.0, half_size.z + 2.0),
		})

	return {
		"root": root,
		"buildings": buildings,
		"lantern_lights": lantern_lights,
		"campfire_lights": campfire_lights,
		"emissive_materials": emissive_materials,
		"npc_spawns": npc_spawns,
		"interactable_spawns": interactable_spawns,
		"interior_regions": interior_regions,
	}


static func _build_single_interior(
	parent: Node3D,
	building_id: String,
	origin: Vector3,
	ctx: Dictionary
) -> Dictionary:
	match building_id:
		"inn":
			return _build_inn(parent, origin, ctx)
		"starting_home":
			return _build_starting_home(parent, origin, ctx)
		"merchant_shop":
			return _build_merchant_shop(parent, origin, ctx)
		"workshop":
			return _build_workshop(parent, origin, ctx)
		"adventurers_guild":
			return _build_adventurers_guild(parent, origin, ctx)
		"merchants_guild":
			return _build_merchants_guild(parent, origin, ctx)
		"tradesfolk_guild":
			return _build_tradesfolk_guild(parent, origin, ctx)
		"bank":
			return _build_bank(parent, origin, ctx)
		"stitching_shop":
			return _build_stitching_shop(parent, origin, ctx)
	return {}


# ---------------------------------------------------------------------------
# 1. The Hearthstone Inn
# ---------------------------------------------------------------------------
static func _build_inn(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 7.0
	var hd: float = 5.5
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_Inn", origin, hw, hd, 3.4,
		mats["wood_warm"] as Material,
		mats["plaster_peach"] as Material,
		mats["wood_dark"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.84, 0.62), 1.65
	)
	var room: Node3D = shell["room"] as Node3D

	# Hearth fireplace on North-Center wall (-Z)
	_build_hearth_fireplace(room, origin + Vector3(-0.5, 0.0, -hd + 0.55), mats, ctx)

	# Cozy rugs
	_place_prop(room, "furniture", "rugRectangle", origin + Vector3(-0.2, 0.01, -1.6), 2.5, 0.0, false)
	_place_prop(room, "furniture", "rugRound", origin + Vector3(3.4, 0.01, 1.0), 2.2, 0.0, false)

	# Tavern Bar & Kitchen along West wall (-X)
	_place_prop(room, "furniture", "kitchenBar", origin + Vector3(-3.8, 0.0, -1.8), 2.6, 90.0, true)
	_place_prop(room, "furniture", "kitchenBar", origin + Vector3(-3.8, 0.0, -0.4), 2.6, 90.0, true)
	_place_prop(room, "furniture", "stoolBar", origin + Vector3(-2.7, 0.0, -1.9), 2.3, -90.0, true)
	_place_prop(room, "furniture", "stoolBar", origin + Vector3(-2.7, 0.0, -0.5), 2.3, -90.0, true)
	_place_prop(room, "furniture", "kitchenCabinet", origin + Vector3(-5.8, 0.0, -3.5), 2.4, 90.0, true)
	_place_prop(room, "mini-dungeon", "barrel", origin + Vector3(-5.8, 0.0, -1.6), 1.9, 15.0, true)
	_place_prop(room, "mini-dungeon", "barrel", origin + Vector3(-5.8, 0.0, -0.3), 1.9, -20.0, true)
	# Food & mugs on bar
	_place_prop(room, "food", "mug", origin + Vector3(-3.8, 1.08, -2.0), 0.55, 25.0, false)
	_place_prop(room, "food", "mug", origin + Vector3(-3.8, 1.08, -0.8), 0.55, -15.0, false)
	_place_prop(room, "food", "loaf-round", origin + Vector3(-3.8, 1.08, -0.1), 0.52, 10.0, false)
	_place_prop(room, "food", "cheese", origin + Vector3(-5.7, 1.08, -3.5), 0.45, 0.0, false)

	# Two Tavern Dining Tables with chairs & table lanterns
	for t_idx: int in range(2):
		var t_pos: Vector3 = origin + (Vector3(-0.2, 0.0, 1.4) if t_idx == 0 else Vector3(3.4, 0.0, 1.0))
		_place_prop(room, "furniture", "tableRound", t_pos, 2.2, 0.0, true)
		_place_prop(room, "furniture", "chair", t_pos + Vector3(-1.1, 0.0, 0.0), 2.3, 90.0, true)
		_place_prop(room, "furniture", "chair", t_pos + Vector3(1.1, 0.0, 0.0), 2.3, -90.0, true)
		_place_prop(room, "furniture", "lampSquareTable", t_pos + Vector3(0.0, 0.80, 0.0), 1.8, 0.0, false)
		_add_warm_point_light(room, t_pos + Vector3(0.0, 1.35, 0.0), Color(1.0, 0.78, 0.42), 0.95, 5.5, ctx, false)
		_place_prop(room, "food", "pie" if t_idx == 0 else "mug", t_pos + Vector3(0.28, 0.80, 0.15), 0.45, 0.0, false)

	# Lounge corner by fireplace
	_place_prop(room, "furniture", "loungeChair", origin + Vector3(-2.4, 0.0, -3.5), 2.2, 35.0, true)
	_place_prop(room, "furniture", "pottedPlant", origin + Vector3(-6.0, 0.0, 4.0), 2.1, 0.0, true)

	# Wooden staircase in NE corner leading up to Starting Home
	var stair_pos: Vector3 = origin + Vector3(4.8, 0.0, -3.4)
	_place_prop(room, "furniture", "stairs", stair_pos, 1.9, 180.0, true)
	_place_prop(room, "fantasy-town", "lantern", origin + Vector3(2.8, 0.0, -3.8), 1.5, 0.0, true)
	_add_warm_point_light(room, origin + Vector3(2.8, 2.1, -3.8), Color(1.0, 0.82, 0.48), 1.1, 6.0, ctx, true)

	var stair_portal_pos: Vector3 = origin + Vector3(4.3, 0.0, -2.0)

	# Innkeeper NPC behind bar
	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "innkeeper_bram",
		"name": "Bram",
		"role": "Innkeeper",
		"npc_role": "townsfolk",
		"species": Terms.SpeciesId.BEAR,
		"position": origin + Vector3(-4.8, 0.0, -1.2),
		"facing_yaw": 1.57,
		"dialogue": "Welcome to The Hearthstone Inn! Warm stew by the fire, and your cozy room waits right up those stairs.",
		"dialogue_lines": [
			"Welcome to The Hearthstone Inn! Pull up a stool or warm yourself by the hearth.",
			"Head up the northeast stairs anytime to visit your Starting Home and Personal Storage!",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})

	return _finalize_building_data(
		"inn", origin, Vector3(hw, 3.4, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.55),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[{
			"id": "portal_inn_to_home",
			"target_building": "starting_home",
			"position": stair_portal_pos,
			"label": "Upstairs: Starting Home",
		}]
	)


# ---------------------------------------------------------------------------
# 2. Starting Home (Room Above the Inn)
# ---------------------------------------------------------------------------
static func _build_starting_home(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 5.2
	var hd: float = 4.6
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_StartingHome", origin, hw, hd, 3.2,
		mats["wood_pine"] as Material,
		mats["plaster_cream"] as Material,
		mats["wood_warm"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.88, 0.70), 1.6
	)
	var room: Node3D = shell["room"] as Node3D

	# Cozy default room furnishings around perimeter so center floor stays open for housing customization!
	_place_prop(room, "furniture", "rugRound", origin + Vector3(-0.3, 0.01, 0.3), 2.6, 0.0, false)
	_place_prop(room, "furniture", "bedSingle", origin + Vector3(-3.3, 0.0, -2.5), 2.35, 90.0, true)
	_place_prop(room, "furniture", "sideTableDrawers", origin + Vector3(-4.1, 0.0, -0.7), 2.1, 90.0, true)
	_place_prop(room, "furniture", "lampRoundTable", origin + Vector3(-4.1, 0.80, -0.7), 2.0, 0.0, false)
	_add_warm_point_light(room, origin + Vector3(-4.1, 1.3, -0.7), Color(1.0, 0.82, 0.50), 1.0, 5.5, ctx, false)

	_place_prop(room, "furniture", "bookcaseOpen", origin + Vector3(-0.6, 0.0, -3.9), 2.4, 0.0, true)
	_place_prop(room, "furniture", "pottedPlant", origin + Vector3(-4.3, 0.0, 3.2), 2.1, 0.0, true)
	_place_prop(room, "furniture", "coatRackStanding", origin + Vector3(-1.9, 0.0, 3.5), 2.1, 0.0, true)

	# Personal Storage Chest in NE corner (visual rendered by Interactable("personal_storage"))
	var chest_pos: Vector3 = origin + Vector3(2.8, 0.0, -3.0)
	_place_prop(room, "furniture", "rugDoormat", chest_pos + Vector3(0.0, 0.01, 0.0), 1.9, 0.0, false)
	_add_warm_point_light(room, chest_pos + Vector3(0.0, 1.35, 0.2), Color(1.0, 0.84, 0.44), 0.85, 4.5, ctx, false)
	_add_station_label(room, chest_pos + Vector3(0.0, 1.55, 0.0), "Personal Storage", Color(0.98, 0.86, 0.48))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "starting_home_personal_storage",
		"type": "personal_storage",
		"position": chest_pos,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Personal Storage Chest"},
	})

	# Staircase in East alcove back down to The Hearthstone Inn
	var stair_pos: Vector3 = origin + Vector3(3.7, 0.0, 0.4)
	_place_prop(room, "furniture", "stairs", stair_pos, 1.75, -90.0, true)

	# Housing Anchor for dynamically placed player furniture/collectibles
	var housing_anchor: Node3D = Node3D.new()
	housing_anchor.name = "HousingFurnitureAnchor"
	housing_anchor.position = origin + Vector3(0.0, 0.0, 0.2)
	room.add_child(housing_anchor)

	var data: Dictionary = _finalize_building_data(
		"starting_home", origin, Vector3(hw, 3.2, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.45),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[{
			"id": "portal_home_to_inn",
			"target_building": "inn",
			"position": origin + Vector3(2.5, 0.0, 0.4),
			"label": "Downstairs: The Hearthstone Inn",
		}]
	)
	data["housing_anchor"] = housing_anchor
	return data


# ---------------------------------------------------------------------------
# 3. Sunlit Market & Potions Shop
# ---------------------------------------------------------------------------
static func _build_merchant_shop(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 6.0
	var hd: float = 5.0
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_MerchantShop", origin, hw, hd, 3.3,
		mats["wood_warm"] as Material,
		mats["plaster_cream"] as Material,
		mats["wood_dark"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.90, 0.72), 1.7
	)
	var room: Node3D = shell["room"] as Node3D

	_place_prop(room, "furniture", "rugRectangle", origin + Vector3(0.0, 0.01, 0.5), 2.4, 0.0, false)

	# Stocked Market Shelves & Displays along North & West walls
	_place_prop(room, "mini-shop", "shelf-boxes", origin + Vector3(-3.8, 0.0, -3.6), 1.9, 0.0, true)
	_place_prop(room, "mini-shop", "shelf-bags", origin + Vector3(-1.4, 0.0, -3.6), 1.9, 0.0, true)
	_place_prop(room, "mini-shop", "display-fruit", origin + Vector3(3.6, 0.0, -3.2), 1.8, -35.0, true)
	_place_prop(room, "mini-shop", "display-bread", origin + Vector3(-4.6, 0.0, 0.8), 1.8, 90.0, true)
	_place_prop(room, "mini-shop", "display-flowers", origin + Vector3(4.2, 0.0, 1.6), 1.7, -90.0, true)

	# Potion Rack & Gear Display Table on East-North side
	var potion_tbl: Vector3 = origin + Vector3(1.5, 0.0, -3.2)
	_place_prop(room, "furniture", "table", potion_tbl, 2.1, 0.0, true)
	_place_prop(room, "mini-dungeon", "potion", potion_tbl + Vector3(-0.45, 0.68, 0.0), 1.15, 0.0, false)
	_place_prop(room, "mini-dungeon", "potion", potion_tbl + Vector3(0.0, 0.68, 0.1), 1.25, 45.0, false)
	_place_prop(room, "mini-dungeon", "weapon-sword", potion_tbl + Vector3(0.55, 0.74, 0.0), 1.1, 30.0, false)

	# Shop Counter & Merchant Counter Interactable (flush side-by-side, zero overlap)
	var counter_pos: Vector3 = origin + Vector3(-1.8, 0.0, -0.8)
	_place_prop(room, "furniture", "kitchenBar", counter_pos, 2.6, 0.0, true)
	_place_prop(room, "furniture", "kitchenBar", counter_pos + Vector3(1.15, 0.0, 0.0), 2.6, 0.0, true)
	var register_pos: Vector3 = counter_pos + Vector3(2.15, 0.0, 0.0)
	_add_warm_point_light(room, register_pos + Vector3(0.0, 1.5, 0.2), Color(1.0, 0.86, 0.48), 0.85, 4.5, ctx, false)
	_add_station_label(room, register_pos + Vector3(0.0, 1.70, 0.0), "Merchant Counter", Color(0.98, 0.86, 0.44))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_merchant_counter",
		"type": "merchant_counter",
		"position": register_pos,
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
		"metadata": {"label": "Market Shop Counter"},
	})

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_merchant_pippa",
		"name": "Pippa",
		"role": "Market Merchant",
		"npc_role": "merchant",
		"species": Terms.SpeciesId.FOX,
		"position": counter_pos + Vector3(-0.3, 0.0, -0.95),
		"facing_yaw": 0.0,
		"dialogue": "Step right up! Potions, gear, and fresh travel supplies ready at capital prices.",
		"dialogue_lines": [
			"Step right up! Potions, gear, and fresh travel supplies ready at capital prices.",
			"Refill your Healing Potions here before heading through Adventurers' Gate!",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.SUNLIT_PLAZA,
	})

	return _finalize_building_data(
		"merchant_shop", origin, Vector3(hw, 3.3, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.55),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# 4. Artisan Crafting Workshop (Blacksmith + Tailor + Carpenter)
# ---------------------------------------------------------------------------
static func _build_workshop(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 7.0
	var hd: float = 5.5
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_Workshop", origin, hw, hd, 3.5,
		mats["stone_light"] as Material,
		mats["plaster_cream"] as Material,
		mats["wood_dark"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.82, 0.60), 1.6
	)
	var room: Node3D = shell["room"] as Node3D

	# Station 1 (West): Blacksmith Forge & Glowing Anvil (Interactable("crafting_anvil") renders anvil+rack)
	var forge_pos: Vector3 = origin + Vector3(-5.0, 0.0, -3.5)
	_build_hearth_fireplace(room, forge_pos, mats, ctx, true)
	var anvil_pos: Vector3 = origin + Vector3(-4.2, 0.0, -1.2)
	_place_prop(room, "mini-dungeon", "barrel", origin + Vector3(-5.8, 0.0, 1.0), 1.9, 0.0, true)
	_add_warm_point_light(room, anvil_pos + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.64, 0.28), 1.0, 5.0, ctx, false)
	_add_station_label(room, anvil_pos + Vector3(0.0, 1.70, 0.0), "Blacksmith Forge", Color(1.0, 0.68, 0.34))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_blacksmith_anvil",
		"type": "crafting_anvil",
		"position": anvil_pos,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Blacksmith Forge & Anvil", "workshop": "blacksmith"},
	})

	# Station 2 (Center-North): Tailor's Loom & Table (cleanly spaced craft node)
	var tailor_pos: Vector3 = origin + Vector3(0.2, 0.0, -3.2)
	_place_prop(room, "mini-shop", "clothing-table", tailor_pos, 1.85, 0.0, true)
	_place_prop(room, "mini-shop", "clothing-rack", tailor_pos + Vector3(1.8, 0.0, -0.3), 1.8, 0.0, true)
	_place_prop(room, "mini-shop", "mannequin", tailor_pos + Vector3(-1.6, 0.0, -0.4), 1.9, 15.0, true)
	var tailor_craft_pos: Vector3 = tailor_pos + Vector3(0.0, 0.0, 1.35)
	_add_station_label(room, tailor_craft_pos + Vector3(0.0, 1.65, 0.0), "Tailor's Loom", Color(0.88, 0.72, 0.98))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_tailor_bench",
		"type": "crafting_anvil",
		"position": tailor_craft_pos,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Tailor's Loom & Table", "workshop": "tailor"},
	})

	# Station 3 (East): Carpenter's Bench (cleanly spaced craft node)
	var carp_pos: Vector3 = origin + Vector3(4.9, 0.0, -1.8)
	_place_prop(room, "furniture", "desk", carp_pos, 2.3, -90.0, true)
	_place_prop(room, "fantasy-town", "planks", origin + Vector3(5.6, 0.0, -3.8), 1.4, 90.0, true)
	_place_prop(room, "mini-dungeon", "barrel", origin + Vector3(5.5, 0.0, 1.2), 1.8, 12.0, true)
	var carp_craft_pos: Vector3 = carp_pos + Vector3(-1.45, 0.0, 0.85)
	_add_station_label(room, carp_craft_pos + Vector3(0.0, 1.65, 0.0), "Carpenter's Bench", Color(0.76, 0.90, 0.56))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_carpenter_bench",
		"type": "crafting_anvil",
		"position": carp_craft_pos,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Carpenter's Bench", "workshop": "carpenter"},
	})

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_workshop_ignis",
		"name": "Ignis",
		"role": "Master Blacksmith",
		"npc_role": "blacksmith",
		"species": Terms.SpeciesId.BOAR,
		"position": origin + Vector3(-2.6, 0.0, -2.0),
		"facing_yaw": 0.4,
		"dialogue": "Forge, loom, and workbench—every craft in the capital hums under one roof!",
		"dialogue_lines": [
			"Forge, loom, and workbench—every craft in the capital hums under one roof!",
			"Use any station here to craft gear, furnishings, and consumables from learned recipes.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
	})

	return _finalize_building_data(
		"workshop", origin, Vector3(hw, 3.5, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.55),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# 5. Adventurers' Guildhall
# ---------------------------------------------------------------------------
static func _build_adventurers_guild(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 7.0
	var hd: float = 5.5
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_AdventurersGuild", origin, hw, hd, 3.6,
		mats["stone_light"] as Material,
		mats["stone_light"] as Material,
		mats["wood_dark"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.84, 0.64), 1.65
	)
	var room: Node3D = shell["room"] as Node3D

	# Banners & stone columns
	_place_prop(room, "mini-dungeon", "column", origin + Vector3(-5.8, 0.0, -4.2), 2.3, 0.0, true)
	_place_prop(room, "mini-dungeon", "column", origin + Vector3(5.8, 0.0, -4.2), 2.3, 0.0, true)
	_place_prop(room, "castle", "flag-banner-long", origin + Vector3(-3.6, 1.3, -hd + 0.35), 1.4, -90.0, false)
	_place_prop(room, "castle", "flag-banner-long", origin + Vector3(3.6, 1.3, -hd + 0.35), 1.4, -90.0, false)

	# Cozy hearth on West wall
	_build_hearth_fireplace(room, origin + Vector3(-5.8, 0.0, -0.5), mats, ctx)

	# Contract Board on North wall
	var board_pos: Vector3 = origin + Vector3(0.0, 0.0, -hd + 0.7)
	_build_contract_board_prop(room, board_pos, mats["wood_dark"] as Material, mats["plaster_cream"] as Material, mats["crimson"] as Material)
	_add_station_label(room, board_pos + Vector3(0.0, 2.50, 1.05), "Adventurers' Contracts", Color(1.0, 0.72, 0.42))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_adventurers_guild_board",
		"type": "guild_board",
		"position": board_pos + Vector3(0.0, 0.0, 1.15),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Adventurers' Guild Contract Board", "guild_id": Terms.GuildId.ADVENTURERS_GUILD, "guild": "adventurers"},
	})

	# Trophy Table in center-north + Guildmaster Desk
	_place_prop(room, "furniture", "rugRectangle", origin + Vector3(0.0, 0.01, 0.6), 2.7, 0.0, false)
	var trophy_pos: Vector3 = origin + Vector3(0.0, 0.0, -1.2)
	_place_prop(room, "mini-dungeon", "table", trophy_pos, 2.2, 0.0, true)
	_place_prop(room, "mini-dungeon", "shield-round", trophy_pos + Vector3(-0.4, 0.78, 0.0), 1.2, 0.0, false)
	_place_prop(room, "mini-dungeon", "weapon-sword", trophy_pos + Vector3(0.4, 0.78, 0.0), 1.2, 45.0, false)

	var desk_pos: Vector3 = origin + Vector3(4.2, 0.0, -1.6)
	_place_prop(room, "furniture", "desk", desk_pos, 2.2, -30.0, true)
	_place_prop(room, "furniture", "chairDesk", desk_pos + Vector3(0.4, 0.0, -0.9), 2.1, -30.0, true)

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_adv_guildmaster",
		"name": "Guildmaster Thorne",
		"role": "Adventurers' Guild Steward",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.STAG,
		"position": desk_pos + Vector3(-0.6, 0.0, 0.8),
		"facing_yaw": -0.4,
		"dialogue": "Brave hearts gather here! Check the Contract Board for hunts and field expeditions.",
		"dialogue_lines": [
			"Brave hearts gather here! Check the Contract Board for hunts and field expeditions.",
			"Heed each contract's danger rating—Sunlit Meadow's Briar Overlook is no idle stroll.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})

	return _finalize_building_data(
		"adventurers_guild", origin, Vector3(hw, 3.6, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.55),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# 6. Merchants' Guildhall
# ---------------------------------------------------------------------------
static func _build_merchants_guild(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 6.5
	var hd: float = 5.0
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_MerchantsGuild", origin, hw, hd, 3.4,
		mats["wood_warm"] as Material,
		mats["plaster_cream"] as Material,
		mats["wood_dark"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.88, 0.66), 1.65
	)
	var room: Node3D = shell["room"] as Node3D

	_place_prop(room, "furniture", "rugRectangle", origin + Vector3(0.0, 0.01, 0.4), 2.6, 0.0, false)
	_place_prop(room, "fantasy-town", "banner-red", origin + Vector3(-3.2, 1.4, -hd + 0.35), 1.8, -90.0, false)
	_place_prop(room, "fantasy-town", "banner-red", origin + Vector3(3.2, 1.4, -hd + 0.35), 1.8, -90.0, false)

	# Contract Board
	var board_pos: Vector3 = origin + Vector3(0.0, 0.0, -hd + 0.7)
	_build_contract_board_prop(room, board_pos, mats["wood_dark"] as Material, mats["plaster_cream"] as Material, mats["gold_brass"] as Material)
	_add_station_label(room, board_pos + Vector3(0.0, 2.50, 1.05), "Merchants' Contracts", Color(0.98, 0.84, 0.38))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_merchants_guild_board",
		"type": "guild_board",
		"position": board_pos + Vector3(0.0, 0.0, 1.15),
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
		"metadata": {"label": "Merchants' Guild Contract Board", "guild_id": Terms.GuildId.MERCHANTS_GUILD, "guild": "merchants"},
	})

	# Ledger desks, books, trade crates, coin chest
	_place_prop(room, "furniture", "desk", origin + Vector3(-3.8, 0.0, -2.0), 2.2, 45.0, true)
	_place_prop(room, "furniture", "books", origin + Vector3(-3.8, 0.85, -2.0), 1.8, 15.0, false)
	_place_prop(room, "furniture", "bookcaseClosedDoors", origin + Vector3(-5.6, 0.0, -3.2), 2.4, 90.0, true)

	_place_prop(room, "mini-shop", "shelf-boxes", origin + Vector3(4.5, 0.0, -2.8), 1.85, -90.0, true)
	_place_prop(room, "mini-dungeon", "barrel", origin + Vector3(4.8, 0.0, -0.5), 1.8, 0.0, true)
	_place_prop(room, "mini-dungeon", "chest", origin + Vector3(3.6, 0.0, -3.5), 1.7, 0.0, true)

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_merchants_steward",
		"name": "Steward Aurelia",
		"role": "Merchants' Guild Steward",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.OWL,
		"position": origin + Vector3(-2.4, 0.0, -1.6),
		"facing_yaw": 0.4,
		"dialogue": "Trade keeps every road open! Browse our caravan and supply contracts anytime.",
		"dialogue_lines": [
			"Trade keeps every road open! Browse our caravan and supply contracts anytime.",
			"Guild membership is entirely voluntary—adventurers and merchants prosper as partners.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.GUILDHALL_QUARTER,
	})

	return _finalize_building_data(
		"merchants_guild", origin, Vector3(hw, 3.4, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.5),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# 7. Tradesfolk Guildhall
# ---------------------------------------------------------------------------
static func _build_tradesfolk_guild(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 6.5
	var hd: float = 5.0
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_TradesfolkGuild", origin, hw, hd, 3.4,
		mats["wood_pine"] as Material,
		mats["plaster_sage"] as Material,
		mats["wood_dark"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.88, 0.68), 1.65
	)
	var room: Node3D = shell["room"] as Node3D

	_place_prop(room, "furniture", "rugRound", origin + Vector3(0.0, 0.01, 0.6), 2.5, 0.0, false)
	_place_prop(room, "fantasy-town", "banner-green", origin + Vector3(-3.2, 1.4, -hd + 0.35), 1.8, -90.0, false)
	_place_prop(room, "fantasy-town", "banner-green", origin + Vector3(3.2, 1.4, -hd + 0.35), 1.8, -90.0, false)

	var board_pos: Vector3 = origin + Vector3(0.0, 0.0, -hd + 0.7)
	_build_contract_board_prop(room, board_pos, mats["wood_dark"] as Material, mats["plaster_cream"] as Material, mats["emerald"] as Material)
	_add_station_label(room, board_pos + Vector3(0.0, 2.50, 1.05), "Tradesfolk Contracts", Color(0.56, 0.92, 0.62))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_tradesfolk_guild_board",
		"type": "guild_board",
		"position": board_pos + Vector3(0.0, 0.0, 1.15),
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Tradesfolk Guild Contract Board", "guild_id": Terms.GuildId.TRADESFOLK_GUILD, "guild": "tradesfolk"},
	})

	# Blueprints table & artisan displays
	var bp_pos: Vector3 = origin + Vector3(-3.2, 0.0, -1.6)
	_place_prop(room, "furniture", "table", bp_pos, 2.2, 0.0, true)
	_place_prop(room, "furniture", "books", bp_pos + Vector3(-0.3, 0.72, 0.0), 1.7, 25.0, false)
	_place_prop(room, "furniture", "lampSquareTable", bp_pos + Vector3(0.5, 0.72, 0.0), 1.8, 0.0, false)

	_place_prop(room, "mini-shop", "display-bread", origin + Vector3(4.2, 0.0, -2.8), 1.75, -45.0, true)
	_place_prop(room, "mini-shop", "display-flowers", origin + Vector3(4.4, 0.0, 0.6), 1.65, -90.0, true)
	_place_prop(room, "mini-dungeon", "barrel", origin + Vector3(-5.2, 0.0, -3.2), 1.8, 0.0, true)

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_tradesfolk_steward",
		"name": "Steward Hazel",
		"role": "Tradesfolk Guild Steward",
		"npc_role": "guild_steward",
		"species": Terms.SpeciesId.BADGER,
		"position": origin + Vector3(-1.5, 0.0, -1.5),
		"facing_yaw": 0.3,
		"dialogue": "Bakers, smiths, carpenters, and innkeepers—we keep the capital cozy and thriving!",
		"dialogue_lines": [
			"Bakers, smiths, carpenters, and innkeepers—we keep the capital cozy and thriving!",
			"Take a Tradesfolk Contract whenever you want Gold and crafting supplies.",
		],
		"has_full_dialogue": true,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
	})

	return _finalize_building_data(
		"tradesfolk_guild", origin, Vector3(hw, 3.4, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.5),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# 8. Royal Bank (10 Shared Slots)
# ---------------------------------------------------------------------------
static func _build_bank(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 6.0
	var hd: float = 5.0
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_RoyalBank", origin, hw, hd, 3.6,
		mats["stone_slate"] as Material,
		mats["stone_light"] as Material,
		mats["gold_brass"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.90, 0.72), 1.7
	)
	var room: Node3D = shell["room"] as Node3D

	# Stone pillars & royal carpet runner
	_place_prop(room, "mini-dungeon", "column", origin + Vector3(-4.6, 0.0, -3.8), 2.3, 0.0, true)
	_place_prop(room, "mini-dungeon", "column", origin + Vector3(4.6, 0.0, -3.8), 2.3, 0.0, true)
	_place_prop(room, "mini-dungeon", "column", origin + Vector3(-4.6, 0.0, 2.2), 2.3, 0.0, true)
	_place_prop(room, "furniture", "rugRectangle", origin + Vector3(0.0, 0.01, 0.8), 2.5, 90.0, false)

	# Heavy Vault Gate on North wall
	var vault_pos: Vector3 = origin + Vector3(0.0, 0.0, -hd + 0.65)
	_place_prop(room, "castle", "gate", vault_pos, 2.8, 90.0, true)
	_place_prop(room, "castle", "metal-gate", vault_pos + Vector3(0.0, 0.1, 0.15), 2.7, 90.0, false)
	_add_warm_point_light(room, vault_pos + Vector3(0.0, 2.1, 0.8), Color(1.0, 0.84, 0.44), 1.2, 6.5, ctx, false)

	# Brass-trimmed teller counter + Shared Bank Chest (10 slots)
	var counter_pos: Vector3 = origin + Vector3(-1.4, 0.0, -1.2)
	_place_prop(room, "furniture", "kitchenBar", counter_pos, 2.5, 0.0, true)
	_place_prop(room, "furniture", "kitchenBar", counter_pos + Vector3(1.1, 0.0, 0.0), 2.5, 0.0, true)
	_place_prop(room, "mini-dungeon", "coin", counter_pos + Vector3(0.9, 1.08, 0.0), 1.1, 0.0, false)

	# Shared Bank Chest (10 slots) — visual rendered by Interactable("bank_chest")
	var chest_pos: Vector3 = origin + Vector3(2.8, 0.0, -1.6)
	_place_prop(room, "furniture", "rugDoormat", chest_pos + Vector3(0.0, 0.01, 0.0), 1.9, 0.0, false)
	_add_station_label(room, chest_pos + Vector3(0.0, 1.55, 0.0), "Shared Bank (10 Slots)", Color(1.0, 0.86, 0.36))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_bank_vault_chest",
		"type": "bank_chest",
		"position": chest_pos,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
		"metadata": {"label": "Shared Bank Vault (10 Slots)", "slots": 10},
	})

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_royal_banker",
		"name": "Teller Sterling",
		"role": "Royal Banker",
		"npc_role": "banker",
		"species": Terms.SpeciesId.BADGER,
		"position": counter_pos + Vector3(0.5, 0.0, -1.0),
		"facing_yaw": 0.0,
		"dialogue": "Ten reinforced vault slots, safely shared across all your characters!",
		"dialogue_lines": [
			"Ten reinforced vault slots, safely shared across all your characters!",
			"Your Personal Storage at home stays separate and private to each adventurer.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.MARKET_QUARTER,
	})

	return _finalize_building_data(
		"bank", origin, Vector3(hw, 3.6, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.5),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# 9. Stitching Shop
# ---------------------------------------------------------------------------
static func _build_stitching_shop(parent: Node3D, origin: Vector3, ctx: Dictionary) -> Dictionary:
	var mats: Dictionary = ctx["mats"] as Dictionary
	var hw: float = 6.0
	var hd: float = 5.0
	var shell: Dictionary = _create_room_shell(
		parent, "Interior_StitchingShop", origin, hw, hd, 3.3,
		mats["wood_pine"] as Material,
		mats["plaster_peach"] as Material,
		mats["wood_warm"] as Material,
		mats["window_glow"] as Material,
		ctx,
		Color(1.0, 0.88, 0.78), 1.65
	)
	var room: Node3D = shell["room"] as Node3D

	_place_prop(room, "furniture", "rugRound", origin + Vector3(0.0, 0.01, 0.5), 2.6, 0.0, false)
	_place_prop(room, "mini-shop", "clothing-rack", origin + Vector3(-4.2, 0.0, -3.2), 1.9, 0.0, true)
	_place_prop(room, "mini-shop", "clothing-rack", origin + Vector3(-4.2, 0.0, 0.4), 1.9, 90.0, true)
	_place_prop(room, "mini-shop", "clothing-table", origin + Vector3(-1.4, 0.0, -3.3), 1.8, 0.0, true)
	_place_prop(room, "mini-shop", "mannequin", origin + Vector3(3.8, 0.0, -2.8), 2.0, -30.0, true)
	_place_prop(room, "mini-shop", "mannequin", origin + Vector3(4.2, 0.0, 0.5), 2.0, -60.0, true)
	_place_prop(room, "furniture", "lampRoundFloor", origin + Vector3(-5.0, 0.0, -1.2), 2.0, 0.0, true)

	# Full-length boutique mirror
	_build_boutique_mirror(room, origin + Vector3(1.8, 0.0, -3.9), mats["gold_brass"] as Material, mats["magic_glow"] as Material)

	# Stitching Counter Interactable (Interactable("stitching_counter") renders clothing-table cleanly)
	var counter_pos: Vector3 = origin + Vector3(-0.6, 0.0, -0.7)
	_add_station_label(room, counter_pos + Vector3(0.0, 1.65, 0.0), "Stitching Counter", Color(0.92, 0.74, 1.0))

	(ctx["interactable_spawns"] as Array[Dictionary]).append({
		"id": "interior_stitching_counter",
		"type": "stitching_counter",
		"position": counter_pos,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
		"metadata": {"label": "Stitching Shop Counter"},
	})

	(ctx["npc_spawns"] as Array[Dictionary]).append({
		"id": "interior_stitching_tailor",
		"name": "Velour",
		"role": "Tailor & Stitcher",
		"npc_role": "stitching_shop",
		"species": Terms.SpeciesId.CAT,
		"position": counter_pos + Vector3(0.0, 0.0, -0.95),
		"facing_yaw": 0.0,
		"dialogue": "Catalogue your favorite gear looks here—unlocked styles are shared across every character!",
		"dialogue_lines": [
			"Catalogue your favorite gear looks here—unlocked styles are shared across every character!",
			"Your stats stay completely untouched when we restyle an outfit.",
		],
		"has_full_dialogue": false,
		"subzone_id": Terms.SubzoneId.ARTISAN_TERRACE,
	})

	return _finalize_building_data(
		"stitching_shop", origin, Vector3(hw, 3.3, hd),
		shell,
		origin + Vector3(0.0, 0.0, hd - 1.5),
		origin + Vector3(0.0, 0.0, hd - 0.35),
		[]
	)


# ---------------------------------------------------------------------------
# Housing Furniture Rendering Hook (Starting Home)
# ---------------------------------------------------------------------------
static func render_placed_furniture(
	starting_home_data: Dictionary,
	placed_items: Array,
	customization: Dictionary = {}
) -> void:
	var anchor: Node3D = starting_home_data.get("housing_anchor", null) as Node3D
	if anchor == null or not is_instance_valid(anchor):
		return

	for child: Node in anchor.get_children():
		anchor.remove_child(child)
		child.queue_free()

	# Apply optional wall/floor/lighting style customizations
	var wall_style: String = str(customization.get("wall_style", ""))
	var floor_style: String = str(customization.get("floor_style", ""))
	var lighting_style: String = str(customization.get("lighting_style", ""))
	var wall_tint: Color = _wall_style_color(wall_style)
	var floor_tint: Color = _floor_style_color(floor_style)
	if wall_tint != Color.TRANSPARENT:
		for mi_v: Variant in starting_home_data.get("wall_meshes", []):
			if mi_v is MeshInstance3D:
				var mi: MeshInstance3D = mi_v as MeshInstance3D
				var mat: StandardMaterial3D = MeshFactory.make_matte_material(wall_tint, 0.90)
				mi.material_override = mat
	if floor_tint != Color.TRANSPARENT:
		for mi_v: Variant in starting_home_data.get("floor_meshes", []):
			if mi_v is MeshInstance3D:
				var mi: MeshInstance3D = mi_v as MeshInstance3D
				var mat: StandardMaterial3D = MeshFactory.make_wood_material(floor_tint)
				mi.material_override = mat
	if not lighting_style.is_empty():
		var light_cfg: Dictionary = _lighting_style_config(lighting_style)
		var l_col: Color = light_cfg.get("color", Color(1.0, 0.88, 0.70)) as Color
		var l_energy: float = float(light_cfg.get("energy", 1.6))
		for l_v: Variant in starting_home_data.get("interior_lights", []):
			if l_v is OmniLight3D:
				var l: OmniLight3D = l_v as OmniLight3D
				l.light_color = l_col
				l.light_energy = l_energy

	# Render placed items in the open customizable center floor (clear of bed/chest/stairs/doorway)
	var slot_offsets: Array[Vector3] = [
		Vector3(-1.8, 0.0, 0.2),
		Vector3(0.2, 0.0, -0.4),
		Vector3(-0.6, 0.0, 1.3),
		Vector3(1.1, 0.0, -1.6),
		Vector3(-1.9, 0.0, 1.5),
		Vector3(1.1, 0.0, 1.4),
		Vector3(-0.6, 0.0, -1.8),
		Vector3(0.2, 0.0, -2.1),
		Vector3(-2.3, 0.0, -0.9),
		Vector3(1.3, 0.0, 0.2),
		Vector3(-1.1, 0.0, 0.5),
		Vector3(0.3, 0.0, 1.6),
	]

	for idx: int in range(placed_items.size()):
		var entry_v: Variant = placed_items[idx]
		if not (entry_v is Dictionary):
			continue
		var entry: Dictionary = entry_v as Dictionary
		var item_id: String = str(entry.get("furnishing_id", entry.get("item_id", entry.get("id", ""))))
		var local_pos: Vector3 = slot_offsets[idx % slot_offsets.size()]
		var raw_pos: Variant = entry.get("position", null)
		if raw_pos is Dictionary:
			var px: float = float((raw_pos as Dictionary).get("x", 0.0))
			var py: float = float((raw_pos as Dictionary).get("y", 0.0))
			if absf(px) > 0.05 or absf(py) > 0.05:
				local_pos = Vector3(clampf(px, -2.4, 1.5), 0.0, clampf(py, -2.1, 1.7))
		var rot_deg: float = float(entry.get("rotation_deg", 0.0))
		_spawn_housing_furnishing_prop(anchor, item_id, local_pos, rot_deg)


static func _spawn_housing_furnishing_prop(parent: Node3D, item_id: String, local_pos: Vector3, rot_deg: float) -> void:
	match item_id:
		"oak_reading_chair":
			_place_prop(parent, "furniture", "loungeChair", local_pos, 2.1, rot_deg, true)
		"hearth_woven_rug":
			_place_prop(parent, "furniture", "rugRectangle", local_pos + Vector3(0.0, 0.015, 0.0), 1.9, rot_deg, false)
		"cozy_bookshelf":
			_place_prop(parent, "furniture", "bookcaseOpen", local_pos, 2.2, rot_deg, true)
		"lantern_stand":
			_place_prop(parent, "fantasy-town", "lantern", local_pos, 1.4, rot_deg, true)
			var l: OmniLight3D = OmniLight3D.new()
			l.position = local_pos + Vector3(0.0, 1.9, 0.0)
			l.light_color = Color(1.0, 0.80, 0.44)
			l.light_energy = 1.2
			l.omni_range = 6.0
			parent.add_child(l)
		"wall_tapestry":
			_place_prop(parent, "mini-dungeon", "banner", local_pos + Vector3(0.0, 1.2, 0.0), 1.6, rot_deg, false)
		"music_box_collectible":
			_place_prop(parent, "furniture", "sideTableDrawers", local_pos, 1.8, rot_deg, true)
			_place_prop(parent, "furniture", "radio", local_pos + Vector3(0.0, 0.68, 0.0), 2.0, rot_deg, false)
		"sunlit_trophy_pedestal":
			_place_prop(parent, "mini-dungeon", "column", local_pos, 1.2, rot_deg, true)
			_place_prop(parent, "mini-dungeon", "shield-round", local_pos + Vector3(0.0, 1.45, 0.0), 1.1, rot_deg, false)
		"garden_flower_planter":
			_place_prop(parent, "furniture", "pottedPlant", local_pos, 1.9, rot_deg, true)
		"meadow_oak_bench":
			_place_prop(parent, "furniture", "benchCushion", local_pos, 2.0, rot_deg, true)
		"stone_birdbath":
			_place_prop(parent, "fantasy-town", "fountain-round", local_pos, 0.75, rot_deg, true)
		_:
			_place_prop(parent, "furniture", "pottedPlant", local_pos, 1.8, rot_deg, true)


static func _wall_style_color(style: String) -> Color:
	match style:
		"warm_plaster":
			return Color(0.93, 0.86, 0.75)
		"stone_hearth":
			return Color(0.72, 0.65, 0.59)
		"oak_paneling":
			return Color(0.66, 0.47, 0.30)
		"sunlit_stucco":
			return Color(0.98, 0.88, 0.64)
		"sage_wainscot":
			return Color(0.70, 0.84, 0.72)
	return Color.TRANSPARENT


static func _floor_style_color(style: String) -> Color:
	match style:
		"pine_planks":
			return Color(0.76, 0.56, 0.36)
		"herringbone_oak":
			return Color(0.56, 0.36, 0.20)
		"canal_slate":
			return Color(0.42, 0.48, 0.56)
		"terracotta_tile":
			return Color(0.80, 0.42, 0.28)
		"moss_flagstone":
			return Color(0.50, 0.62, 0.44)
	return Color.TRANSPARENT


static func _lighting_style_config(style: String) -> Dictionary:
	match style:
		"hearth_amber":
			return {"color": Color(1.0, 0.84, 0.58), "energy": 1.65}
		"sunlit_daylight":
			return {"color": Color(1.0, 0.96, 0.88), "energy": 1.85}
		"lantern_warmth":
			return {"color": Color(1.0, 0.76, 0.42), "energy": 1.55}
		"twilight_soft":
			return {"color": Color(0.86, 0.78, 0.98), "energy": 1.45}
	return {"color": Color(1.0, 0.88, 0.70), "energy": 1.60}


# ---------------------------------------------------------------------------
# Room Shell & Reusable Props
# ---------------------------------------------------------------------------
static func _create_room_shell(
	parent: Node3D,
	room_name: String,
	origin: Vector3,
	hw: float,
	hd: float,
	wall_h: float,
	mat_floor: Material,
	mat_wall: Material,
	mat_trim: Material,
	mat_window: Material,
	ctx: Dictionary,
	ambient_color: Color,
	ambient_energy: float
) -> Dictionary:
	var room: Node3D = Node3D.new()
	room.name = room_name
	parent.add_child(room)

	var floor_meshes: Array[MeshInstance3D] = []
	var wall_meshes: Array[MeshInstance3D] = []
	var interior_lights: Array[OmniLight3D] = []

	# Floor slab (top at Y = 0.0, full LAYER_WORLD collision)
	var floor_body: StaticBody3D = _add_static_box(
		room, "FloorSlab",
		origin + Vector3(0.0, -0.30, 0.0),
		Vector3(hw * 2.0 + 0.8, 0.60, hd * 2.0 + 0.8),
		mat_floor
	)
	var floor_mi: MeshInstance3D = floor_body.get_node_or_null("Mesh") as MeshInstance3D
	if floor_mi != null:
		floor_meshes.append(floor_mi)

	# Full-height North (-Z) wall (away from camera)
	var n_wall: StaticBody3D = _add_static_box(
		room, "NorthWall",
		origin + Vector3(0.0, wall_h * 0.5, -hd),
		Vector3(hw * 2.0 + 0.6, wall_h, 0.45),
		mat_wall
	)
	var n_mi: MeshInstance3D = n_wall.get_node_or_null("Mesh") as MeshInstance3D
	if n_mi != null:
		wall_meshes.append(n_mi)

	# Full-height West (-X) wall (away from camera)
	var w_wall: StaticBody3D = _add_static_box(
		room, "WestWall",
		origin + Vector3(-hw, wall_h * 0.5, 0.0),
		Vector3(0.45, wall_h, hd * 2.0 + 0.4),
		mat_wall
	)
	var w_mi: MeshInstance3D = w_wall.get_node_or_null("Mesh") as MeshInstance3D
	if w_mi != null:
		wall_meshes.append(w_mi)

	# Timber wainscoting & top beams on North & West walls
	_add_visual_box(room, "NorthTopBeam", origin + Vector3(0.0, wall_h - 0.14, -hd + 0.24), Vector3(hw * 2.0, 0.28, 0.18), mat_trim)
	_add_visual_box(room, "NorthBaseboard", origin + Vector3(0.0, 0.16, -hd + 0.24), Vector3(hw * 2.0, 0.32, 0.14), mat_trim)
	_add_visual_box(room, "WestTopBeam", origin + Vector3(-hw + 0.24, wall_h - 0.14, 0.0), Vector3(0.18, 0.28, hd * 2.0), mat_trim)
	_add_visual_box(room, "WestBaseboard", origin + Vector3(-hw + 0.24, 0.16, 0.0), Vector3(0.14, 0.32, hd * 2.0), mat_trim)

	# Vertical timber posts along North & West walls + glowing windows
	var post_x_step: float = hw * 0.65
	for px: float in [-post_x_step, 0.0, post_x_step]:
		_add_visual_box(room, "NorthPost", origin + Vector3(px, wall_h * 0.5, -hd + 0.24), Vector3(0.24, wall_h, 0.18), mat_trim)
	for wx: float in [-hw * 0.45, hw * 0.45]:
		_add_glowing_window(room, origin + Vector3(wx, 1.85, -hd + 0.26), false, mat_trim, mat_window)
	_add_glowing_window(room, origin + Vector3(-hw + 0.26, 1.85, 0.5), true, mat_trim, mat_window)

	# Cutaway South (+Z) wall: low 0.38m curb split for center exit gap + invisible 2.8m containment collision!
	var gap_half: float = 1.25
	var seg_w: float = hw - gap_half
	if seg_w > 0.3:
		var sx_left: float = -gap_half - seg_w * 0.5
		var sx_right: float = gap_half + seg_w * 0.5
		_add_visual_box(room, "SouthCutawayLeft", origin + Vector3(sx_left, 0.19, hd), Vector3(seg_w, 0.38, 0.34), mat_trim)
		_add_visual_box(room, "SouthCutawayRight", origin + Vector3(sx_right, 0.19, hd), Vector3(seg_w, 0.38, 0.34), mat_trim)
	_add_static_box(room, "SouthContainment", origin + Vector3(0.0, 1.4, hd + 0.15), Vector3(hw * 2.0 + 0.6, 2.8, 0.40), mat_trim, false)

	# Cutaway East (+X) wall: low 0.38m curb + invisible 2.8m containment collision!
	_add_visual_box(room, "EastCutawayCurb", origin + Vector3(hw, 0.19, 0.0), Vector3(0.34, 0.38, hd * 2.0), mat_trim)
	_add_static_box(room, "EastContainment", origin + Vector3(hw + 0.15, 1.4, 0.0), Vector3(0.40, 2.8, hd * 2.0 + 0.6), mat_trim, false)

	# Exit threshold doormat + flanking brass lanterns on South cutaway gap
	_place_prop(room, "furniture", "rugDoormat", origin + Vector3(0.0, 0.015, hd - 0.32), 2.3, 0.0, false)
	var mats_dict: Dictionary = ctx["mats"] as Dictionary
	var glow_mat: Material = mats_dict["portal_glow"] as Material
	_add_visual_box(room, "ExitThresholdGlow", origin + Vector3(0.0, 0.02, hd - 0.12), Vector3(2.2, 0.04, 0.28), glow_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Always-on warm ambient room fill light (so interiors stay cozy & bright at any hour)
	var fill_light: OmniLight3D = _add_warm_point_light(
		room,
		origin + Vector3(0.0, 3.3, 0.0),
		ambient_color,
		ambient_energy,
		maxf(hw, hd) * 2.3,
		ctx,
		false
	)
	interior_lights.append(fill_light)

	# Corner wall lanterns (registered for extra dusk/night warmth)
	_add_warm_point_light(room, origin + Vector3(-hw + 0.9, 2.3, -hd + 0.9), Color(1.0, 0.78, 0.40), 1.15, 7.5, ctx, true)
	_add_warm_point_light(room, origin + Vector3(hw - 0.9, 2.3, -hd + 0.9), Color(1.0, 0.78, 0.40), 1.15, 7.5, ctx, true)

	return {
		"room": room,
		"floor_meshes": floor_meshes,
		"wall_meshes": wall_meshes,
		"interior_lights": interior_lights,
	}


static func _finalize_building_data(
	building_id: String,
	origin: Vector3,
	half_size: Vector3,
	shell: Dictionary,
	entry_pos: Vector3,
	exit_door_pos: Vector3,
	stairs_portals: Array[Dictionary]
) -> Dictionary:
	return {
		"id": building_id,
		"label": str(BUILDING_LABELS.get(building_id, building_id.capitalize())),
		"origin": origin,
		"half_size": half_size,
		"entry_pos": entry_pos,
		"exit_door_pos": exit_door_pos,
		"stairs_portals": stairs_portals,
		"subzone_id": BUILDING_SUBZONES.get(building_id, Terms.SubzoneId.SUNLIT_PLAZA),
		"room_root": shell["room"],
		"floor_meshes": shell["floor_meshes"],
		"wall_meshes": shell["wall_meshes"],
		"interior_lights": shell["interior_lights"],
	}


static func _place_prop(
	parent: Node3D,
	pack: String,
	filename: String,
	world_pos: Vector3,
	scale_factor: float = 1.0,
	y_rot_deg: float = 0.0,
	add_collision: bool = true
) -> Node3D:
	var wrapper: Node3D = KenneyAssets.instantiate(pack, filename, scale_factor, 0.0, false)
	var model_node: Node3D = wrapper.get_node_or_null("Model") as Node3D
	if model_node != null:
		var aabb: AABB = KenneyAssets.compute_local_aabb(wrapper)
		if aabb.size != Vector3.ZERO:
			var center_offset: Vector3 = Vector3(
				aabb.position.x + aabb.size.x * 0.5,
				aabb.position.y,
				aabb.position.z + aabb.size.z * 0.5
			)
			model_node.position -= center_offset
	wrapper.position = world_pos
	wrapper.rotation_degrees.y = y_rot_deg
	parent.add_child(wrapper)
	if add_collision and not wrapper.has_meta("missing_model"):
		KenneyAssets.add_collision_box(wrapper, Terms.LAYER_WORLD, 0.02, Vector3(0.3, 0.3, 0.3))
	return wrapper


static func _build_hearth_fireplace(
	parent: Node3D,
	pos: Vector3,
	mats: Dictionary,
	ctx: Dictionary,
	is_forge: bool = false
) -> void:
	var mat_stone: Material = mats["stone_hearth"] as Material
	var mat_iron: Material = mats["iron"] as Material
	var mat_ember: Material = mats["ember_glow"] as Material
	var mat_wood: Material = mats["wood_dark"] as Material

	_add_static_box(parent, "HearthBase", pos + Vector3(0.0, 0.85, 0.0), Vector3(2.2, 1.7, 0.95), mat_stone)
	_add_visual_box(parent, "HearthMantel", pos + Vector3(0.0, 1.75, 0.08), Vector3(2.5, 0.22, 1.05), mat_wood)
	_add_visual_box(parent, "HearthChimney", pos + Vector3(0.0, 2.55, -0.05), Vector3(1.2, 1.6, 0.75), mat_stone)
	_add_visual_box(parent, "HearthEmbers", pos + Vector3(0.0, 0.35, 0.35), Vector3(1.05, 0.48, 0.34), mat_ember, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if is_forge:
		_add_visual_box(parent, "ForgeGrate", pos + Vector3(0.0, 0.62, 0.50), Vector3(1.15, 0.08, 0.12), mat_iron)
	else:
		_place_prop(parent, "food", "pot-stew", pos + Vector3(0.0, 0.25, 0.42), 0.72, 0.0, false)

	var fire_light: OmniLight3D = OmniLight3D.new()
	fire_light.name = "HearthFireLight"
	fire_light.position = pos + Vector3(0.0, 0.85, 0.95)
	fire_light.light_color = Color(1.0, 0.56, 0.22)
	fire_light.light_energy = 2.0
	fire_light.omni_range = 7.5
	fire_light.omni_attenuation = 1.35
	parent.add_child(fire_light)
	(ctx["campfire_lights"] as Array[OmniLight3D]).append(fire_light)


static func _build_contract_board_prop(
	parent: Node3D,
	pos: Vector3,
	mat_wood: Material,
	mat_paper: Material,
	mat_accent: Material
) -> void:
	_add_static_box(parent, "BoardPostL", pos + Vector3(-1.1, 1.0, 0.0), Vector3(0.18, 2.0, 0.18), mat_wood)
	_add_static_box(parent, "BoardPostR", pos + Vector3(1.1, 1.0, 0.0), Vector3(0.18, 2.0, 0.18), mat_wood)
	_add_visual_box(parent, "BoardBack", pos + Vector3(0.0, 1.35, 0.0), Vector3(2.2, 1.3, 0.14), mat_wood)
	_add_visual_box(parent, "BoardHeader", pos + Vector3(0.0, 1.92, 0.08), Vector3(1.8, 0.22, 0.06), mat_accent)
	for px: float in [-0.62, 0.0, 0.62]:
		_add_visual_box(parent, "ContractNote", pos + Vector3(px, 1.25, 0.09), Vector3(0.46, 0.62, 0.04), mat_paper)


static func _build_boutique_mirror(parent: Node3D, pos: Vector3, mat_gold: Material, mat_glass: Material) -> void:
	_add_static_box(parent, "MirrorFrame", pos + Vector3(0.0, 1.05, 0.0), Vector3(1.1, 2.1, 0.24), mat_gold)
	_add_visual_box(parent, "MirrorSurface", pos + Vector3(0.0, 1.08, 0.13), Vector3(0.82, 1.72, 0.06), mat_glass, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _add_glowing_window(
	parent: Node3D,
	pos: Vector3,
	on_west_wall: bool,
	mat_frame: Material,
	mat_glow: Material
) -> void:
	var frame_size: Vector3 = Vector3(0.14, 1.15, 1.25) if on_west_wall else Vector3(1.25, 1.15, 0.14)
	var glass_size: Vector3 = Vector3(0.18, 0.88, 0.96) if on_west_wall else Vector3(0.96, 0.88, 0.18)
	_add_visual_box(parent, "WindowFrame", pos, frame_size, mat_frame)
	_add_visual_box(parent, "WindowGlass", pos, glass_size, mat_glow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _add_warm_point_light(
	parent: Node3D,
	pos: Vector3,
	color: Color,
	energy: float,
	omni_range: float,
	ctx: Dictionary,
	register_as_lantern: bool
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = omni_range
	light.omni_attenuation = 1.25
	parent.add_child(light)
	if register_as_lantern:
		(ctx["lantern_lights"] as Array[OmniLight3D]).append(light)
	return light


static func _add_station_label(parent: Node3D, pos: Vector3, text: String, color: Color) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.pixel_size = 0.011
	lbl.modulate = color
	lbl.outline_modulate = Color(0.12, 0.08, 0.06, 0.95)
	lbl.outline_size = 5
	parent.add_child(lbl)


static func _add_static_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	visible_mesh: bool = true
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = center
	body.collision_layer = Terms.LAYER_WORLD
	body.collision_mask = 0
	parent.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape"
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	if visible_mesh:
		var mi: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(size), mat, "Mesh")
		body.add_child(mi)
	return body


static func _add_visual_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshFactory.make_mesh_instance(MeshFactory.create_box(size), mat, node_name, shadow)
	mi.position = center
	parent.add_child(mi)
	return mi
